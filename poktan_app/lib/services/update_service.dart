import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import 'notification_service.dart';

class AppUpdateInfo {
  final String version;
  final int versionCode;
  final String apkUrl;
  final List<String> changelog;
  final String updatedAt;

  AppUpdateInfo({
    required this.version,
    required this.versionCode,
    required this.apkUrl,
    required this.changelog,
    required this.updatedAt,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    final rawLog = json['changelog'];
    final List<String> logList = [];
    if (rawLog is List) {
      for (final item in rawLog) {
        logList.add(item.toString());
      }
    }
    return AppUpdateInfo(
      version: json['version']?.toString() ?? '1.8.0',
      versionCode: int.tryParse(json['versionCode']?.toString() ?? '0') ?? 0,
      apkUrl: json['apkUrl']?.toString() ??
          'https://github.com/abadijayacopier/poktan-srimulyo/raw/main/poktan-srimulyo-release.apk',
      changelog: logList,
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }
}

/// Layanan Pembaruan Aplikasi Otomatis (OTA Update) + Progress Download + Direct Install APK
class UpdateService {
  static const MethodChannel _channel = MethodChannel('com.poktan.srimulyo/updater');
  static const String versionJsonUrl =
      'https://raw.githubusercontent.com/abadijayacopier/poktan-srimulyo/main/version.json';

  static const String fallbackVersionName = '1.8.0';
  static const int fallbackVersionCode = 10;

  static bool _hasCheckedThisLaunch = false;

  /// Ambil versi aplikasi yang terpasang di perangkat Android
  static Future<Map<String, dynamic>> getInstalledVersion() async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('getAppVersion');
      if (res != null) {
        return {
          'versionName': res['versionName']?.toString() ?? fallbackVersionName,
          'versionCode': int.tryParse(res['versionCode']?.toString() ?? '') ?? fallbackVersionCode,
        };
      }
    } catch (_) {}
    return {'versionName': fallbackVersionName, 'versionCode': fallbackVersionCode};
  }

  /// Buka berkas PDF secara langsung menggunakan FileProvider bawaan
  static Future<bool> openPdfFile(String filePath) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openFile', {
        'path': filePath,
        'mimeType': 'application/pdf',
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// Periksa apakah ada versi lebih baru di GitHub version.json
  static Future<AppUpdateInfo?> checkForUpdate() async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 10);
    try {
      final installed = await getInstalledVersion();
      final currentCode = installed['versionCode'] as int;

      final ts = DateTime.now().millisecondsSinceEpoch;
      final uri = Uri.parse('$versionJsonUrl?t=$ts');
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 10));
      req.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final resp = await req.close().timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200) return null;
      final body = await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
      final data = json.decode(body) as Map<String, dynamic>;
      final remote = AppUpdateInfo.fromJson(data);

      if (remote.versionCode > currentCode) {
        return remote;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Cek update otomatis saat buka aplikasi (atau manual dari Profil) dan tampilkan dialog pembaruan
  static Future<void> checkAndPromptUpdate(
    BuildContext context, {
    bool isManualCheck = false,
  }) async {
    if (!isManualCheck && _hasCheckedThisLaunch) return;
    _hasCheckedThisLaunch = true;

    final updateInfo = await checkForUpdate();
    if (!context.mounted) return;

    if (updateInfo == null) {
      if (isManualCheck) {
        final installed = await getInstalledVersion();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Aplikasi sudah versi terbaru (v${installed['versionName']}).'),
            backgroundColor: GojekColors.primaryDark,
          ),
        );
      }
      return;
    }

    NotificationService().addNotification(
      id: 'app_update_${updateInfo.versionCode}',
      title: 'Pembaruan Tersedia (v${updateInfo.version})',
      message: 'Versi terbaru Poktan Sri Mulyo siap diunduh dan dipasang langsung dari aplikasi.',
      icon: Icons.system_update,
      color: const Color(0xFF1565C0),
      actionRoute: 'update',
    );

    _showUpdateDialog(context, updateInfo);
  }

  static void _showUpdateDialog(BuildContext context, AppUpdateInfo info) {
    bool isDownloading = false;
    bool downloadDone = false;
    bool needPermission = false;
    double progress = 0.0;
    int receivedBytes = 0;
    int totalBytes = 0;
    String? downloadedPath;
    String? errorMsg;
    HttpClient? activeClient;

    String formatMb(int bytes) {
      if (bytes <= 0) return '0.0 MB';
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }

    Future<void> triggerInstall(StateSetter setDialogState) async {
      if (downloadedPath == null) return;
      try {
        final status = await _channel.invokeMethod<String>('installApk', {'path': downloadedPath});
        if (status == 'NEED_PERMISSION') {
          setDialogState(() {
            needPermission = true;
            errorMsg = 'Mohon aktifkan izin "Izinkan dari sumber ini" pada pengaturan Android yang terbuka, lalu kembali dan tekan Pasang Sekarang.';
          });
        } else if (status == 'STARTED') {
          setDialogState(() {
            needPermission = false;
            errorMsg = null;
          });
        }
      } catch (e) {
        setDialogState(() {
          errorMsg = 'Gagal membuka pemasang APK: $e';
        });
      }
    }

    Future<void> startDownload(StateSetter setDialogState) async {
      setDialogState(() {
        isDownloading = true;
        downloadDone = false;
        needPermission = false;
        progress = 0.0;
        receivedBytes = 0;
        totalBytes = 0;
        errorMsg = null;
      });

      final client = HttpClient();
      activeClient = client;
      client.connectionTimeout = const Duration(seconds: 20);

      try {
        final dirPath = await _channel.invokeMethod<String>('getUpdateDir') ?? Directory.systemTemp.path;
        final apkFile = File('$dirPath/poktan_srimulyo_v${info.version}.apk');
        if (await apkFile.exists()) {
          await apkFile.delete();
        }

        final req = await client.getUrl(Uri.parse(info.apkUrl));
        final resp = await req.close();

        if (resp.statusCode != 200) {
          throw Exception('Server mengembalikan kode HTTP ${resp.statusCode}');
        }

        final contentLen = resp.contentLength;
        setDialogState(() {
          totalBytes = contentLen > 0 ? contentLen : 0;
        });

        final sink = apkFile.openWrite();
        int downloaded = 0;
        DateTime lastUiUpdate = DateTime.now();

        await for (final chunk in resp) {
          sink.add(chunk);
          downloaded += chunk.length;

          final now = DateTime.now();
          if (now.difference(lastUiUpdate).inMilliseconds >= 120) {
            lastUiUpdate = now;
            setDialogState(() {
              receivedBytes = downloaded;
              if (contentLen > 0) {
                progress = (downloaded / contentLen).clamp(0.0, 1.0);
              }
            });
          }
        }

        await sink.flush();
        await sink.close();

        setDialogState(() {
          receivedBytes = downloaded;
          if (totalBytes <= 0) totalBytes = downloaded;
          progress = 1.0;
          isDownloading = false;
          downloadDone = true;
          downloadedPath = apkFile.path;
        });

        // Selesai unduh -> langsung jalankan installer Android!
        await triggerInstall(setDialogState);
      } catch (e) {
        setDialogState(() {
          isDownloading = false;
          errorMsg = 'Gagal mengunduh pembaruan: $e';
        });
      } finally {
        client.close(force: true);
        activeClient = null;
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final pctText = '${(progress * 100).toStringAsFixed(0)}%';

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            title: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: GojekColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.system_update, color: GojekColors.primaryDark, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Pembaruan Tersedia!',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                      ),
                      Text(
                        'Poktan Sri Mulyo v${info.version}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: GojekColors.primaryDark),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isDownloading && !downloadDone) ...[
                    const Text(
                      'Versi baru aplikasi Poktan Sri Mulyo telah tersedia. Perbarui langsung tanpa perlu mengunduh manual:',
                      style: TextStyle(fontSize: 12, color: GojekColors.textSecondary, height: 1.4),
                    ),
                    if (info.changelog.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: GojekColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: GojekColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Yang Baru:',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            ...info.changelog.map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  '• $item',
                                  style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, height: 1.3),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],

                  // Progress Download UI
                  if (isDownloading || downloadDone) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: GojekColors.primarySoft.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: GojekColors.primary.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                downloadDone ? 'Unduhan Selesai!' : 'Mengunduh Pembaruan...',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                              ),
                              Text(
                                pctText,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: GojekColors.primaryDark),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: totalBytes > 0 || downloadDone ? progress : null,
                              minHeight: 10,
                              backgroundColor: Colors.white,
                              color: GojekColors.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            totalBytes > 0
                                ? '${formatMb(receivedBytes)} / ${formatMb(totalBytes)}'
                                : '${formatMb(receivedBytes)} terunduh',
                            style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: GojekColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: needPermission ? Colors.amber.shade50 : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: needPermission ? Colors.amber.shade300 : Colors.red.shade200),
                      ),
                      child: Text(
                        errorMsg!,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: needPermission ? Colors.amber.shade900 : Colors.red.shade800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              if (!isDownloading)
                TextButton(
                  onPressed: () {
                    activeClient?.close(force: true);
                    Navigator.pop(dialogCtx);
                  },
                  child: Text(
                    downloadDone ? 'Tutup' : 'Nanti Saja',
                    style: const TextStyle(color: GojekColors.textSecondary, fontWeight: FontWeight.w700),
                  ),
                ),
              if (!isDownloading && !downloadDone)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GojekColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.download, size: 18),
                  label: const Text('Perbarui Sekarang', style: TextStyle(fontWeight: FontWeight.w800)),
                  onPressed: () => startDownload(setDialogState),
                ),
              if (downloadDone)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GojekColors.primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.install_mobile, size: 18),
                  label: const Text('Pasang Sekarang', style: TextStyle(fontWeight: FontWeight.w800)),
                  onPressed: () => triggerInstall(setDialogState),
                ),
            ],
          );
        },
      ),
    );
  }
}
