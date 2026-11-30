import '../widgets/admin_only_view.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../services/activity_log_service.dart';
import '../services/auth_service.dart';

class LogAktivitasScreen extends StatefulWidget {
  const LogAktivitasScreen({super.key});

  @override
  State<LogAktivitasScreen> createState() => _LogAktivitasScreenState();
}

class _LogAktivitasScreenState extends State<LogAktivitasScreen> {
  final ActivityLogService _logService = ActivityLogService();
  final AuthService _authService = AuthService();
  final TextEditingController _searchCtrl = TextEditingController();

  String _selectedCategory = 'SEMUA';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _logService.fetchLogsFromServer();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ActivityLogItem> get _filteredLogs {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _logService.logs.where((log) {
      if (_selectedCategory != 'SEMUA') {
        final act = log.aktivitas.toUpperCase();
        if (_selectedCategory == 'ALOKASI' && !act.contains('ALOKASI') && !act.contains('NON-ERDKK')) return false;
        if (_selectedCategory == 'KLOTER' && !act.contains('KLOTER')) return false;
        if (_selectedCategory == 'KASIR' && !act.contains('KASIR') && !act.contains('NOTA')) return false;
        if (_selectedCategory == 'LOGIN' && !act.contains('LOGIN') && !act.contains('MASUK') && !act.contains('KELUAR')) return false;
      }
      if (q.isEmpty) return true;
      return log.aktivitas.toLowerCase().contains(q) ||
          log.detail.toLowerCase().contains(q) ||
          log.username.toLowerCase().contains(q) ||
          log.timestamp.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _exportCsv() async {
    final logs = _filteredLogs;
    final buf = StringBuffer();
    buf.writeln('Timestamp,Username,Role,Aktivitas,Detail,Perangkat,Lokasi,Status');
    for (final l in logs) {
      buf.writeln('"${l.timestamp}","${l.username}","${l.role}","${l.aktivitas}","${l.detail.replaceAll('"', '""')}","${l.perangkat}","${l.lokasi}","${l.status}"');
    }
    final csv = buf.toString();
    String savedPath = 'Papan Klip (Clipboard)';
    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        final f = File('${downloadDir.path}/log_aktivitas_poktan_srimulyo.csv');
        await f.writeAsString(csv);
        savedPath = f.path;
      }
    } catch (_) {}

    Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Log CSV (${logs.length} baris) disimpan ke $savedPath & disalin ke clipboard!'),
        backgroundColor: GojekColors.primaryDark,
      ),
    );
  }

  Color _activityColor(String aktivitas) {
    final a = aktivitas.toUpperCase();
    if (a.contains('KASIR') || a.contains('BAYAR')) return const Color(0xFF00AA13);
    if (a.contains('KLOTER')) return const Color(0xFF0081A0);
    if (a.contains('ALOKASI') || a.contains('UBAH')) return const Color(0xFF7C3AED);
    if (a.contains('HAPUS') || a.contains('GAGAL')) return const Color(0xFFDC2626);
    if (a.contains('LOGIN') || a.contains('MASUK')) return const Color(0xFFEA580C);
    return const Color(0xFF334155);
  }

  IconData _activityIcon(String aktivitas) {
    final a = aktivitas.toUpperCase();
    if (a.contains('KASIR')) return Icons.point_of_sale;
    if (a.contains('KLOTER')) return Icons.group_add;
    if (a.contains('ALOKASI') || a.contains('UBAH')) return Icons.edit_note;
    if (a.contains('LOGIN') || a.contains('MASUK')) return Icons.login;
    if (a.contains('KUASA')) return Icons.description;
    return Icons.history;
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService().isAdmin) return const AdminOnlyView(fitur: 'Log Aktivitas');
    return ListenableBuilder(
      listenable: _logService,
      builder: (context, _) {
        final list = _filteredLogs;
        return Scaffold(
          backgroundColor: GojekColors.background,
          appBar: AppBar(
            title: const Text('Log Aktivitas & Audit Sistem'),
            actions: [
              IconButton(
                icon: const Icon(Icons.file_download, color: GojekColors.primary),
                tooltip: 'Ekspor Log CSV',
                onPressed: _exportCsv,
              ),
              IconButton(
                icon: _logService.isLoading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primary))
                    : const Icon(Icons.refresh, color: GojekColors.primary),
                tooltip: 'Segarkan Log Server',
                onPressed: _logService.isLoading ? null : () => _logService.fetchLogsFromServer(),
              ),
            ],
          ),
          body: Column(
            children: [
              // Hero Dark Forensic Header (mirip log-aktivitas.html)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF064E3B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.radar, size: 12, color: Color(0xFF34D399)),
                              const SizedBox(width: 5),
                              Text(
                                _logService.syncedFromServer ? 'LIVE GOOGLE SHEETS LOG' : 'LOG LOKAL PERANGKAT',
                                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFF6EE7B7)),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${_logService.logs.length} Catatan',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Audit Aktivitas & Keamanan Poktan',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Akun Aktif: ${_authService.displayName} · Tab Sheet: LOG_AKTIVITAS',
                      style: const TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                    if (_logService.lastError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _logService.lastError!,
                        style: const TextStyle(fontSize: 10.5, color: Colors.amberAccent, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),

              // Search & Filter Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Cari aktivitas, nama petani, atau user...',
                    prefixIcon: const Icon(Icons.search, color: GojekColors.primary, size: 20),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),

              const SizedBox(height: 8),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _chip('SEMUA', 'Semua'),
                    _chip('ALOKASI', 'Alokasi'),
                    _chip('KLOTER', 'Kloter'),
                    _chip('KASIR', 'Kasir'),
                    _chip('LOGIN', 'Login'),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Daftar Timeline Log
              Expanded(
                child: RefreshIndicator(
                  color: GojekColors.primary,
                  onRefresh: () => _logService.fetchLogsFromServer(),
                  child: list.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 80),
                            Center(
                              child: Column(
                                children: [
                                  Icon(Icons.history_toggle_off, size: 52, color: GojekColors.textMuted),
                                  SizedBox(height: 10),
                                  Text('Belum ada catatan aktivitas', style: TextStyle(fontWeight: FontWeight.w800, color: GojekColors.textSecondary)),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: list.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (ctx, idx) {
                            final log = list[idx];
                            final color = _activityColor(log.aktivitas);
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: GojekColors.border),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(_activityIcon(log.aktivitas), color: color, size: 19),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                log.aktivitas,
                                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: color),
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: log.status.toLowerCase().contains('gagal') ? Colors.red.shade50 : GojekColors.primarySoft,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                log.status,
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: log.status.toLowerCase().contains('gagal') ? Colors.red.shade700 : GojekColors.primaryDark,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          log.detail,
                                          style: const TextStyle(fontSize: 11.5, color: GojekColors.textPrimary, height: 1.3),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Icon(Icons.person, size: 11, color: GojekColors.textMuted),
                                            const SizedBox(width: 3),
                                            Text(
                                              '${log.username} (${log.role})',
                                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: GojekColors.textSecondary),
                                            ),
                                            const SizedBox(width: 8),
                                            const Icon(Icons.schedule, size: 11, color: GojekColors.textMuted),
                                            const SizedBox(width: 3),
                                            Expanded(
                                              child: Text(
                                                log.timestamp,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 10, color: GojekColors.textMuted, fontFamily: 'monospace'),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(String key, String label) {
    final active = _selectedCategory == key;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        selected: active,
        label: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: active ? Colors.white : GojekColors.textSecondary)),
        selectedColor: GojekColors.primary,
        backgroundColor: Colors.white,
        onSelected: (_) => setState(() => _selectedCategory = key),
      ),
    );
  }
}
