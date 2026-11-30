import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'auth_service.dart';
import 'gas_api_service.dart';

class ActivityLogItem {
  final int id;
  final String timestamp;
  final String username;
  final String role;
  final String aktivitas;
  final String detail;
  final String ip;
  final String lokasi;
  final String perangkat;
  final String status;

  ActivityLogItem({
    required this.id,
    required this.timestamp,
    required this.username,
    required this.role,
    required this.aktivitas,
    required this.detail,
    this.ip = '-',
    this.lokasi = 'Magetan, Jatim',
    this.perangkat = 'Aplikasi Mobile Android',
    this.status = 'Sukses',
  });

  factory ActivityLogItem.fromJson(Map<String, dynamic> j) {
    return ActivityLogItem(
      id: int.tryParse(j['id']?.toString() ?? '0') ?? 0,
      timestamp: j['timestamp']?.toString() ?? '-',
      username: j['username']?.toString() ?? 'Anonim',
      role: j['role']?.toString() ?? '-',
      aktivitas: j['aktivitas']?.toString() ?? '-',
      detail: j['detail']?.toString() ?? '-',
      ip: j['ip']?.toString() ?? '-',
      lokasi: j['lokasi']?.toString() ?? '-',
      perangkat: j['perangkat']?.toString() ?? '-',
      status: j['status']?.toString() ?? 'Sukses',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp,
        'username': username,
        'role': role,
        'aktivitas': aktivitas,
        'detail': detail,
        'ip': ip,
        'lokasi': lokasi,
        'perangkat': perangkat,
        'status': status,
      };
}

/// Layanan Log Aktivitas & Audit Keamanan (tersinkron 2-arah ke tab LOG_AKTIVITAS Google Sheets via Code.gs)
class ActivityLogService extends ChangeNotifier {
  static final ActivityLogService _instance = ActivityLogService._internal();
  factory ActivityLogService() => _instance;
  ActivityLogService._internal();

  static const String _localLogFile = 'poktan_local_activity_logs.json';

  List<ActivityLogItem> _logs = [];
  bool _isLoading = false;
  bool _syncedFromServer = false;
  String? _lastError;

  List<ActivityLogItem> get logs => _logs;
  bool get isLoading => _isLoading;
  bool get syncedFromServer => _syncedFromServer;
  String? get lastError => _lastError;

  File? _getFile() {
    try {
      final candidates = [
        '/data/user/0/com.poktan.srimulyo.poktan_srimulyo/files',
        '/data/data/com.poktan.srimulyo.poktan_srimulyo/files',
        Directory.systemTemp.path,
      ];
      for (final p in candidates) {
        final d = Directory(p);
        if (d.existsSync()) return File('${d.path}/$_localLogFile');
      }
      return File('${Directory.systemTemp.path}/$_localLogFile');
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    try {
      final f = _getFile();
      if (f != null && f.existsSync()) {
        final raw = json.decode(await f.readAsString()) as List<dynamic>;
        _logs = raw.map((e) => ActivityLogItem.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
  }

  Future<void> _persistLocal() async {
    try {
      final f = _getFile();
      if (f != null) {
        await f.writeAsString(
          json.encode(_logs.take(200).map((e) => e.toJson()).toList()),
          flush: true,
        );
      }
    } catch (_) {}
  }

  /// Muat log real-time dari tab LOG_AKTIVITAS di Google Sheets (khusus Admin)
  Future<bool> fetchLogsFromServer() async {
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    final auth = AuthService();
    if (!auth.isAdmin || !auth.hasValidServerToken) {
      _isLoading = false;
      _syncedFromServer = false;
      _lastError = auth.isAdmin
          ? 'Sesi Google Apps Script belum aktif. Login ulang online sebagai admin untuk memuat log server.'
          : 'Menampilkan riwayat aktivitas lokal perangkat.';
      notifyListeners();
      return false;
    }

    try {
      final res = await GasApiService.post({
        'action': 'getLogs',
        'token': auth.token,
      }, timeout: const Duration(seconds: 18));

      if (res['sukses'] == true && res['logs'] is List) {
        final serverLogs = (res['logs'] as List)
            .map((e) => ActivityLogItem.fromJson(e as Map<String, dynamic>))
            .toList();
        _logs = serverLogs;
        _syncedFromServer = true;
        await _persistLocal();
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _lastError = res['pesan']?.toString() ?? 'Gagal memuat log dari server.';
      }
    } catch (e) {
      _lastError = 'Tidak dapat terhubung ke server log: $e';
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// Catat aktivitas baru (disimpan lokal DAN langsung dikirim ke Google Sheets LOG_AKTIVITAS)
  Future<void> record({
    required String aktivitas,
    required String detail,
    String status = 'Sukses',
  }) async {
    final now = DateTime.now();
    final ts = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')} WIB';

    final auth = AuthService();
    final uname = auth.username ?? auth.displayName;
    final roleStr = auth.role.name;

    final item = ActivityLogItem(
      id: now.millisecondsSinceEpoch,
      timestamp: ts,
      username: uname,
      role: roleStr,
      aktivitas: aktivitas,
      detail: detail,
      ip: 'Mobile App',
      lokasi: 'Desa Kediren, Magetan',
      perangkat: 'Android · Poktan Mobile v1.6.0',
      status: status,
    );

    _logs.insert(0, item);
    await _persistLocal();
    notifyListeners();

    // Kirim ke server Google Sheets LOG_AKTIVITAS di latar belakang bila memiliki token server
    if (auth.hasValidServerToken) {
      try {
        await GasApiService.post({
          'action': 'recordLog',
          'token': auth.token,
          'username': uname,
          'logData': {
            'aktivitas': aktivitas,
            'detail': detail,
            'ip': 'Mobile App',
            'lokasi': 'Kediren, Magetan',
            'perangkat': 'Android Mobile v1.6.0',
            'status': status,
          },
        }, timeout: const Duration(seconds: 10));
      } catch (_) {}
    }
  }
}
