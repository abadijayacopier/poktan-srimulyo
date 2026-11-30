import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/farmer.dart';
import 'activity_log_service.dart';
import 'data_service.dart';
import 'gas_api_service.dart';

enum UserRole {
  unauthenticated,
  petani,
  giarno,
  admin,
}

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const String _sessionFilename = 'poktan_auth_session.json';

  UserRole _role = UserRole.unauthenticated;
  Farmer? _currentFarmer;
  String? _username;
  String? _token;

  UserRole get role => _role;
  Farmer? get currentFarmer => _currentFarmer;
  String? get username => _username;
  String? get token => _token;

  bool get isLoggedIn => _role != UserRole.unauthenticated;
  bool get isPetani => _role == UserRole.petani && _currentFarmer != null;
  bool get isGiarno => _role == UserRole.giarno;
  bool get isAdmin => _role == UserRole.admin;
  bool get isPengurus => _role == UserRole.admin;

  /// Cek apakah memiliki token sesi asli dari Google Apps Script (bukan lokal offline)
  bool get hasValidServerToken =>
      _token != null && _token!.isNotEmpty && !_token!.startsWith('local-') && !_token!.startsWith('token-petani-');

  // Hak akses berdasar peran
  bool get canManageCrud => _role == UserRole.admin;
  bool get canViewDistribusi => _role == UserRole.admin || _role == UserRole.giarno;
  bool get canViewKloter => _role == UserRole.admin || _role == UserRole.giarno;
  bool get canViewDropGudang => _role == UserRole.admin || _role == UserRole.giarno;
  bool get canViewSisaPupuk => _role == UserRole.admin;

  String get displayName {
    if (isPetani) {
      return _currentFarmer!.nama;
    } else if (isAdmin) {
      return _username ?? 'SUPRIYANTO (ADMIN)';
    } else if (isGiarno) {
      return _username ?? 'GIARNO (DISTRIBUSI)';
    } else {
      return 'Belum Masuk';
    }
  }

  String get roleBadgeTitle {
    switch (_role) {
      case UserRole.admin:
        return 'PENGURUS / ADMIN';
      case UserRole.giarno:
        return 'PETUGAS DISTRIBUSI (GIARNO)';
      case UserRole.petani:
        return 'PETANI ANGGOTA';
      case UserRole.unauthenticated:
        return 'BELUM MASUK';
    }
  }

  File? _getLocalFile(String filename) {
    try {
      final candidates = [
        '/data/user/0/com.poktan.srimulyo.poktan_srimulyo/files',
        '/data/data/com.poktan.srimulyo.poktan_srimulyo/files',
        '/data/data/com.example.poktan_srimulyo/files',
        Directory.systemTemp.path,
      ];
      for (final path in candidates) {
        final dir = Directory(path);
        if (dir.existsSync()) {
          return File('${dir.path}/$filename');
        }
      }
      return File('${Directory.systemTemp.path}/$filename');
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    try {
      final file = _getLocalFile(_sessionFilename);
      if (file != null && file.existsSync()) {
        final content = await file.readAsString();
        if (content.isNotEmpty) {
          final data = json.decode(content);
          final savedRoleStr = data['role']?.toString() ?? '';
          if (savedRoleStr == 'admin') {
            _role = UserRole.admin;
            _username = data['username'] ?? 'SUPRIYANTO (ADMIN)';
            _token = data['token']?.toString();
          } else if (savedRoleStr == 'giarno') {
            _role = UserRole.giarno;
            _username = data['username'] ?? 'GIARNO (OPERATOR)';
            _token = data['token']?.toString();
          } else if (savedRoleStr == 'petani') {
            final nik = data['nik']?.toString() ?? '';
            final dataService = DataService();
            await dataService.init();
            final matched = dataService.findFarmerByNik(nik);
            if (matched != null) {
              _role = UserRole.petani;
              _currentFarmer = matched;
              _username = matched.nama;
            }
          }
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  /// Segarkan data petani yang sedang login setelah sinkronisasi live Google Sheets selesai
  void refreshCurrentFarmer() {
    if (_role == UserRole.petani && _currentFarmer != null) {
      final matched = DataService().findFarmerByNik(_currentFarmer!.nik);
      if (matched != null) {
        _currentFarmer = matched;
        _username = matched.nama;
        notifyListeners();
      }
    }
  }

  Future<void> _saveSession() async {
    try {
      final file = _getLocalFile(_sessionFilename);
      if (file != null) {
        final data = {
          'role': _role.name,
          'username': _username,
          'token': _token,
          'nik': _currentFarmer?.nik,
        };
        await file.writeAsString(json.encode(data), flush: true);
      }
    } catch (_) {}
  }

  Future<void> _clearSession() async {
    try {
      final file = _getLocalFile(_sessionFilename);
      if (file != null && file.existsSync()) {
        await file.delete();
      }
    } catch (_) {}
  }

  /// 1. LOGIN PETANI: Berdasarkan NIK 16 digit (mencari di e-RDKK & Non-eRDKK)
  Farmer? loginByNik(String nikInput) {
    final cleanNik = nikInput.replaceAll(RegExp(r'\s+'), '').trim();
    if (cleanNik.isEmpty) return null;

    final matched = DataService().findFarmerByNik(cleanNik);
    if (matched != null) {
      _role = UserRole.petani;
      _currentFarmer = matched;
      _username = matched.nama;
      _token = 'token-petani-$cleanNik';
      _saveSession();
      ActivityLogService().record(
        aktivitas: 'Login Petani',
        detail: 'Petani ${matched.nama} masuk via NIK (${matched.maskedNik})',
      );
      notifyListeners();
      return matched;
    }
    return null;
  }

  /// 2. LOGIN PENGURUS / PETUGAS: Prioritas penuh ke API Google Apps Script (Code.gs) agar dapat token asli untuk edit Google Sheets
  Future<Map<String, dynamic>> loginWithUserPass(String username, String password) async {
    final u = username.trim().toLowerCase();
    final p = password.trim();

    if (u.isEmpty || p.isEmpty) {
      return {'sukses': false, 'pesan': 'Silakan masukkan username dan password.'};
    }

    // 1. Autentikasi langsung ke server Google Apps Script (mendapatkan token resmi untuk saveAlokasi/addAlokasi)
    try {
      final res = await GasApiService.post({
        'action': 'login',
        'username': u,
        'password': p,
      }, timeout: const Duration(seconds: 15));

      if (res['sukses'] == true) {
        final resRole = res['role']?.toString().toLowerCase() ?? '';
        if (resRole == 'admin') {
          _role = UserRole.admin;
          _username = 'SUPRIYANTO (ADMIN)';
        } else {
          _role = UserRole.giarno;
          _username = 'GIARNO (OPERATOR)';
        }
        _token = res['token']?.toString() ?? '';
        _currentFarmer = null;
        await _saveSession();
        ActivityLogService().record(
          aktivitas: 'Login Mobile',
          detail: '$_username berhasil masuk via Google Apps Script (Live)',
        );
        notifyListeners();
        return {
          'sukses': true,
          'role': _role.name,
          'username': u,
          'serverAuth': true,
        };
      } else {
        // Server secara eksplisit menolak kredensial (password salah atau akun terkunci)
        return {
          'sukses': false,
          'pesan': res['pesan']?.toString() ?? 'Username atau password salah. Silakan periksa kembali akun Anda.',
        };
      }
    } catch (_) {
      // Hanya jika benar-benar OFFLINE / gagal koneksi jaringan, gunakan fallback baca-saja lokal
      if ((u == 'admin' || u == 'supriyanto') && p == 'admin123') {
        _role = UserRole.admin;
        _username = 'SUPRIYANTO (ADMIN · OFFLINE)';
        _token = 'local-admin-${DateTime.now().millisecondsSinceEpoch}';
        _currentFarmer = null;
        await _saveSession();
        ActivityLogService().record(
          aktivitas: 'Login Offline',
          detail: '$_username masuk dalam mode offline',
        );
        notifyListeners();
        return {'sukses': true, 'role': 'admin', 'username': 'admin', 'serverAuth': false};
      }

      if (u == 'giarno' && p == 'giarno123') {
        _role = UserRole.giarno;
        _username = 'GIARNO (OPERATOR · OFFLINE)';
        _token = 'local-giarno-${DateTime.now().millisecondsSinceEpoch}';
        _currentFarmer = null;
        await _saveSession();
        ActivityLogService().record(
          aktivitas: 'Login Offline',
          detail: '$_username masuk dalam mode offline',
        );
        notifyListeners();
        return {'sukses': true, 'role': 'giarno', 'username': 'giarno', 'serverAuth': false};
      }

      return {
        'sukses': false,
        'pesan': 'Tidak dapat terhubung ke server Google Sheets. Periksa koneksi internet Anda.',
      };
    }
  }

  /// Validasi token sesi ke server jika diperlukan
  Future<bool> validateServerSession() async {
    if (!hasValidServerToken) return false;
    try {
      final res = await GasApiService.post({
        'action': 'validateSession',
        'token': _token,
      }, timeout: const Duration(seconds: 10));
      return res['sukses'] == true;
    } catch (_) {
      return false;
    }
  }

  void logout() {
    final oldToken = _token;
    if (oldToken != null && !oldToken.startsWith('local-') && !oldToken.startsWith('token-petani-')) {
      // Beri tahu server di latar belakang tanpa memblokir UI
      GasApiService.post({'action': 'logout', 'token': oldToken}).catchError((_) => <String, dynamic>{});
    }
    _role = UserRole.unauthenticated;
    _currentFarmer = null;
    _username = null;
    _token = null;
    _clearSession();
    notifyListeners();
  }
}
