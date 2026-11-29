import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/farmer.dart';
import 'data_service.dart';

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
  bool get isPengurus => _role == UserRole.admin; // Kompatibilitas mundur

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
        '/data/data/com.example.poktan_srimulyo/files',
        '/data/user/0/com.example.poktan_srimulyo/files',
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
            _token = data['token'];
          } else if (savedRoleStr == 'giarno') {
            _role = UserRole.giarno;
            _username = data['username'] ?? 'GIARNO (OPERATOR)';
            _token = data['token'];
          } else if (savedRoleStr == 'petani') {
            final nik = data['nik']?.toString() ?? '';
            final dataService = DataService();
            await dataService.init();
            final matched = dataService.farmers.cast<Farmer?>().firstWhere(
                  (f) => f != null && f.nik.replaceAll(RegExp(r'\s+'), '') == nik.replaceAll(RegExp(r'\s+'), ''),
                  orElse: () => null,
                );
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

  /// 1. LOGIN PETANI: Berdasarkan NIK 16 digit saja
  Farmer? loginByNik(String nikInput) {
    final cleanNik = nikInput.replaceAll(RegExp(r'\s+'), '').trim();
    if (cleanNik.isEmpty) return null;

    final dataService = DataService();
    Farmer? matched = dataService.farmers.cast<Farmer?>().firstWhere(
          (f) => f != null && f.nik.replaceAll(RegExp(r'\s+'), '') == cleanNik,
          orElse: () => null,
        );

    if (matched != null) {
      _role = UserRole.petani;
      _currentFarmer = matched;
      _username = matched.nama;
      _token = 'token-petani-$cleanNik';
      _saveSession();
      notifyListeners();
      return matched;
    }
    return null;
  }

  /// 2. LOGIN USER WEB: Username & Password (admin/admin123, giarno/giarno123)
  Future<Map<String, dynamic>> loginWithUserPass(String username, String password) async {
    final u = username.trim().toLowerCase();
    final p = password.trim();

    if (u.isEmpty || p.isEmpty) {
      return {'sukses': false, 'pesan': 'Silakan masukkan username dan password.'};
    }

    // 1. Cek kredensial lokal resmi web (offline & cepat)
    if ((u == 'admin' || u == 'supriyanto') && p == 'admin123') {
      _role = UserRole.admin;
      _username = 'SUPRIYANTO (ADMIN)';
      _token = 'local-admin-${DateTime.now().millisecondsSinceEpoch}';
      _currentFarmer = null;
      await _saveSession();
      notifyListeners();
      return {'sukses': true, 'role': 'admin', 'username': 'admin'};
    }

    if (u == 'giarno' && p == 'giarno123') {
      _role = UserRole.giarno;
      _username = 'GIARNO (OPERATOR)';
      _token = 'local-giarno-${DateTime.now().millisecondsSinceEpoch}';
      _currentFarmer = null;
      await _saveSession();
      notifyListeners();
      return {'sukses': true, 'role': 'giarno', 'username': 'giarno'};
    }

    // 2. Coba API Google Apps Script jika terhubung online
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final url = Uri.parse(
        'https://script.google.com/macros/s/AKfycbyoJtATgF_5ESUILhf4gZvxVBdEnkTJ7qaWqmbWN8esgYTwtMJJR6bAptLuebR58zaZ/exec',
      );
      final request = await client.postUrl(url);
      request.headers.set('Content-Type', 'text/plain;charset=utf-8');
      request.write(json.encode({'action': 'login', 'username': u, 'password': p}));
      final response = await request.close();
      if (response.statusCode == 200) {
        final respText = await response.transform(utf8.decoder).join();
        final res = json.decode(respText);
        if (res['sukses'] == true) {
          final resRole = res['role']?.toString().toLowerCase();
          if (resRole == 'admin') {
            _role = UserRole.admin;
            _username = 'SUPRIYANTO (ADMIN)';
          } else {
            _role = UserRole.giarno;
            _username = 'GIARNO (OPERATOR)';
          }
          _token = res['token'] ?? 'gas-token';
          _currentFarmer = null;
          await _saveSession();
          notifyListeners();
          return {'sukses': true, 'role': _role.name, 'username': u};
        }
      }
    } catch (_) {}

    return {
      'sukses': false,
      'pesan': 'Username atau password salah!\nGunakan admin / admin123 atau giarno / giarno123.',
    };
  }

  /// Kompatibilitas verifikasi PIN cepat untuk dialog Admin
  bool loginAsAdmin(String pin) {
    final cleanPin = pin.trim().toLowerCase();
    if (cleanPin == '1234' || cleanPin == 'admin123' || cleanPin == '2026' || cleanPin == 'srimulyo') {
      _role = UserRole.admin;
      _username = 'SUPRIYANTO (ADMIN)';
      _currentFarmer = null;
      _saveSession();
      notifyListeners();
      return true;
    }
    return false;
  }

  void logout() {
    _role = UserRole.unauthenticated;
    _currentFarmer = null;
    _username = null;
    _token = null;
    _clearSession();
    notifyListeners();
  }
}
