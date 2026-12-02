import '../widgets/developer_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../services/auth_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/data_service.dart';
import '../services/update_service.dart';
import 'kasir_screen.dart';
import 'log_aktivitas_screen.dart';
import 'login_screen.dart';
import 'printer_settings_screen.dart';

class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();
  final BluetoothPrinterService _printerService = BluetoothPrinterService();
  bool _isSyncing = false;

  void _syncData() async {
    setState(() => _isSyncing = true);
    final ok = await _dataService.syncOnline();
    if (mounted) {
      setState(() => _isSyncing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? 'Data Google Sheets berhasil diperbarui!' : 'Gagal terhubung, mode offline tetap aktif.'),
          backgroundColor: ok ? GojekColors.primaryDark : GojekColors.orange,
        ),
      );
    }
  }

  void _openLogin() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    ).then((_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_authService, _printerService]),
      builder: (context, _) {
        final isPetani = _authService.isPetani;
        final isPengurus = _authService.isPengurus;
        final farmer = _authService.currentFarmer;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Akun & Profil Poktan'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // User Account Card (Gojek Profile Card)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: GojekColors.border),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 3)),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: isPetani
                              ? GojekColors.primary
                              : isPengurus
                                  ? GojekColors.primaryDark
                                  : GojekColors.background,
                          child: Icon(
                            isPetani
                                ? Icons.person
                                : isPengurus
                                    ? Icons.admin_panel_settings
                                    : Icons.person_outline,
                            color: isPetani || isPengurus ? Colors.white : GojekColors.textSecondary,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isPetani
                                      ? GojekColors.primarySoft
                                      : _authService.isAdmin
                                          ? GojekColors.blue.withValues(alpha: 0.15)
                                          : _authService.isGiarno
                                              ? Colors.orange.withValues(alpha: 0.15)
                                              : GojekColors.background,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _authService.roleBadgeTitle,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: isPetani
                                        ? GojekColors.primaryDark
                                        : _authService.isAdmin
                                            ? GojekColors.blueDark
                                            : _authService.isGiarno
                                                ? Colors.orange.shade900
                                                : GojekColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _authService.displayName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: GojekColors.textPrimary,
                                ),
                              ),
                              if (isPetani && farmer != null)
                                Text(
                                  'NIK: ${farmer.maskedNik} • Lahan: ${farmer.effectiveLahan} Ha',
                                  style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isPetani && farmer != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: GojekColors.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildQuotaItem('Urea', '${farmer.ureaKgInt} kg'),
                            Container(height: 24, width: 1, color: GojekColors.border),
                            _buildQuotaItem('NPK', '${farmer.npkKgInt} kg'),
                            Container(height: 24, width: 1, color: GojekColors.border),
                            _buildQuotaItem('Organik', '${farmer.organikKgInt} kg'),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: _authService.isLoggedIn
                          ? OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).popUntil((route) => route.isFirst);
                                _authService.logout();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Berhasil keluar dari akun.')),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: GojekColors.red,
                                side: const BorderSide(color: GojekColors.red),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.logout, size: 18),
                              label: const Text('Keluar / Ganti Akun', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            )
                          : ElevatedButton.icon(
                              onPressed: _openLogin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: GojekColors.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              icon: const Icon(Icons.login, size: 18),
                              label: const Text('Masuk / Login Akun Petani', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            ),
                    ),
                  ],
                ),
              ),

              if (_authService.isAdmin) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: GojekColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Perangkat Kios & Audit', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      _buildContactTile(
                        icon: Icons.point_of_sale,
                        title: 'Kasir & Nota Pupuk (GoKasir)',
                        subtitle: 'Transaksi kios, hitung kembalian & cetak struk',
                        color: const Color(0xFF00AA13),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KasirScreen())),
                      ),
                      const SizedBox(height: 8),
                      _buildContactTile(
                        icon: _printerService.isConnected ? Icons.bluetooth_connected : Icons.print,
                        title: 'Pengaturan Printer Bluetooth',
                        subtitle: _printerService.isConnected
                            ? 'Terhubung: ${_printerService.savedName ?? "Printer Thermal"} (${_printerService.paperMm}mm)'
                            : (_printerService.savedName != null
                                ? 'Tersimpan: ${_printerService.savedName} · Ketuk untuk hubungkan'
                                : 'Atur printer thermal 58mm/80mm & kop nota'),
                        color: _printerService.isConnected ? GojekColors.primary : const Color(0xFF1565C0),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrinterSettingsScreen())),
                      ),
                      const SizedBox(height: 8),
                      _buildContactTile(
                        icon: Icons.history_edu,
                        title: 'Log Aktivitas & Audit Sistem',
                        subtitle: 'Rekam jejak login, kasir, ubah alokasi & kloter',
                        color: const Color(0xFF334155),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LogAktivitasScreen())),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Profil Poktan Header Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: GojekColors.border),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 3)),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(color: GojekColors.primary.withValues(alpha: 0.2), blurRadius: 10, offset: const Offset(0, 4)),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/icon/app_icon.png',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: GojekColors.primary,
                          child: const Icon(Icons.agriculture, color: Colors.white, size: 40),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Kelompok Tani "Sri Mulyo"',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Desa Kediren, Kec. Lembeyan, Kab. Magetan, Jawa Timur',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: GojekColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: GojekColors.primarySoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Program Pupuk Bersubsidi MT3 2026',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                      ),
                    ),
                  ],
                ),
              ),

          const SizedBox(height: 16),

          // Pengurus & Kontak WA
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: GojekColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Pengurus & Layanan Bantuan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                _buildContactTile(
                  icon: Icons.person,
                  title: 'Ketua Poktan Sri Mulyo',
                  subtitle: 'Desa Kediren, Lembeyan',
                ),
                const SizedBox(height: 8),
                _buildContactTile(
                  icon: Icons.chat,
                  title: 'WhatsApp Center Pengurus',
                  subtitle: '0856-5562-0979 (Klik untuk salin)',
                  color: const Color(0xFF25D366),
                  onTap: () {
                    Clipboard.setData(const ClipboardData(text: '085655620979'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Nomor WA 0856-5562-0979 disalin!'),
                        backgroundColor: Color(0xFF25D366),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                _buildContactTile(
                  icon: Icons.business,
                  title: 'PPL BPP Kec. Lembeyan',
                  subtitle: 'Balai Penyuluhan Pertanian Kab. Magetan',
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Sinkronisasi & Status Sistem
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: GojekColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Sinkronisasi Data Spreadsheet', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  'Sumber Data: ${_dataService.syncSource}',
                  style: const TextStyle(fontSize: 12, color: GojekColors.textSecondary),
                ),
                if (_authService.isAdmin) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        _authService.hasValidServerToken ? Icons.verified_user : Icons.cloud_off,
                        size: 14,
                        color: _authService.hasValidServerToken ? GojekColors.primaryDark : Colors.orange.shade800,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _authService.hasValidServerToken
                              ? 'Sesi Google Apps Script Aktif (Edit langsung ke Sheet aktif)'
                              : 'Sesi Mode Offline (Login ulang online agar bisa menyimpan ke Sheet)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _authService.hasValidServerToken ? GojekColors.primaryDark : Colors.orange.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GojekColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    icon: _isSyncing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.sync, color: Colors.white),
                    label: Text(
                      _isSyncing ? 'Sedang Menyinkronkan...' : 'Sinkronkan Google Sheets Sekarang',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    onPressed: _isSyncing ? null : _syncData,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: GojekColors.blueDark),
                      foregroundColor: GojekColors.blueDark,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.system_update, size: 18),
                    label: const Text(
                      'Cek Pembaruan Aplikasi (Auto-Update)',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                    ),
                    onPressed: () {
                      UpdateService.checkAndPromptUpdate(context, isManualCheck: true);
                    },
                  ),
                ),
                if (_authService.canManageCrud) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.red.shade300),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: Icon(Icons.restore, size: 16, color: Colors.red.shade700),
                      label: Text(
                        'Muat Ulang Total dari Google Sheets',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.red.shade700),
                      ),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            title: const Row(
                              children: [
                                Icon(Icons.warning_amber_rounded, color: Colors.orange),
                                SizedBox(width: 8),
                                Text('Muat Ulang Cache?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                              ],
                            ),
                            content: const Text(
                              'Bersihkan cache lokal dan tarik ulang seluruh data terbaru dari Google Sheets ALOKASI PEMBAGIAN?',
                              style: TextStyle(fontSize: 13, color: GojekColors.textSecondary),
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: GojekColors.primary),
                                onPressed: () async {
                                  Navigator.pop(ctx);
                                  await _dataService.resetToDefaultSeed();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Seluruh data berhasil dimuat ulang dari Google Sheets!'), backgroundColor: GojekColors.primaryDark),
                                    );
                                  }
                                },
                                child: const Text('Ya, Muat Ulang', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Bersih: Footer Pengembang / Developer (Bukan Gojek)
          Center(
            child: Column(
              children: [
                Container(height: 1, width: 120, color: GojekColors.divider),
                const SizedBox(height: 12),
                const Text(
                  'Poktan Sri Mulyo Mobile v1.7.2',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Dikembangkan oleh Developer: Supriyanto Abadi Jaya',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.primaryDark),
                ),
                    const DeveloperLink(),
                const SizedBox(height: 2),
                const Text(
                  'Kelompok Tani Sri Mulyo · Desa Kediren, Kec. Lembeyan, Kab. Magetan',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: GojekColors.textMuted),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  },
);
}

  Widget _buildContactTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Color color = GojekColors.primary,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: GojekColors.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: GojekColors.textPrimary)),
                  const SizedBox(height: 1),
                  Text(subtitle, style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right, size: 18, color: GojekColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildQuotaItem(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: GojekColors.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: GojekColors.primaryDark),
        ),
      ],
    );
  }
}
