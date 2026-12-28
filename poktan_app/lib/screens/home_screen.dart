import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../models/farmer.dart';
import '../models/kloter.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../services/notification_service.dart';
import '../services/pdf_service.dart';
import '../services/update_service.dart';
import '../services/weather_service.dart';
import '../widgets/dashboard_charts_widget.dart';
import '../widgets/gojek_search_bar.dart';
import '../widgets/gojek_service_icon.dart';
import '../widgets/gojek_wallet_card.dart';
import '../widgets/smart_farm_weather_card.dart';
import '../widgets/status_badge.dart';
import '../widgets/stok_sisa_chart_widget.dart';
import 'buku_kas_screen.dart';
import 'cek_petani_screen.dart';
import 'drop_gudang_screen.dart';
import 'kalkulator_lep_screen.dart';
import 'kasir_screen.dart';
import 'kloter_screen.dart';
import 'kuasa_penggarap_screen.dart';
import 'laporan_screen.dart';
import 'log_aktivitas_screen.dart';
import 'panduan_tani_screen.dart';
import 'printer_settings_screen.dart';
import 'pupuk_stok_screen.dart';

class HomeScreen extends StatefulWidget {
  final Function(int) onTabChange;

  const HomeScreen({super.key, required this.onTabChange});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();
  final NotificationService _notificationService = NotificationService();
  final WeatherService _weatherService = WeatherService();

  @override
  void initState() {
    super.initState();
    // Otomatis sinkron live Google Sheets & cek pembaruan aplikasi saat dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_dataService.hasOnlineSynced && !_dataService.isLoading) {
        _dataService.syncOnline();
      }
      _weatherService.fetchWeather();
      if (mounted) {
        UpdateService.checkAndPromptUpdate(context);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m $h:$min';
  }

  void _showNotificationsSheet() {
    final isPetani = _authService.isPetani;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ListenableBuilder(
        listenable: _notificationService,
        builder: (ctx, _) {
          final items = _notificationService.items;
          final unread = _notificationService.unreadCount;

          return Container(
            height: MediaQuery.of(context).size.height * 0.72,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(color: GojekColors.border, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: GojekColors.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.notifications_active, color: GojekColors.primaryDark, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      'Pusat Notifikasi',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                                    ),
                                    if (unread > 0) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade600,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          '$unread baru',
                                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const Text(
                                  'Info sinkronisasi, distribusi kios & kloter live',
                                  style: TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          if (unread > 0)
                            TextButton(
                              onPressed: () => _notificationService.markAllRead(),
                              child: const Text(
                                'Tandai Dibaca',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(height: 1, color: GojekColors.divider),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.notifications_none, size: 52, color: Colors.grey.shade400),
                                const SizedBox(height: 10),
                                const Text(
                                  'Belum Ada Notifikasi Baru',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Tarik sinkronisasi Google Sheets untuk mendapatkan pembaruan terkini.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, color: GojekColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, idx) {
                            final item = items[idx];
                            return InkWell(
                              onTap: () {
                                _notificationService.markAsRead(item.id);
                                Navigator.pop(ctx);
                                if (isPetani) return;
                                switch (item.actionRoute) {
                                  case 'gotani_belum':
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const CekPetaniScreen(initialFilter: 'BELUM AMBIL')),
                                    );
                                    break;
                                  case 'kloter':
                                    Navigator.push(context, MaterialPageRoute(builder: (_) => const KloterScreen()));
                                    break;
                                  case 'kasir':
                                    if (_authService.isAdmin) {
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => const KasirScreen()));
                                    }
                                    break;
                                  case 'log':
                                    if (_authService.isAdmin) {
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => const LogAktivitasScreen()));
                                    }
                                    break;
                                  case 'update':
                                    UpdateService.checkAndPromptUpdate(context, isManualCheck: true);
                                    break;
                                  default:
                                    break;
                                }
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: item.isRead ? Colors.white : GojekColors.primarySoft.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: item.isRead ? GojekColors.border : GojekColors.primary.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: item.color.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Icon(item.icon, size: 20, color: item.color),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.title,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: item.isRead ? FontWeight.w700 : FontWeight.w900,
                                                    color: GojekColors.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              if (!item.isRead)
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration: const BoxDecoration(
                                                    color: GojekColors.primary,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.message,
                                            style: const TextStyle(fontSize: 11.5, color: GojekColors.textSecondary, height: 1.35),
                                          ),
                                          const SizedBox(height: 5),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                _formatRelativeTime(item.timestamp),
                                                style: const TextStyle(fontSize: 10, color: GojekColors.textMuted, fontWeight: FontWeight.w600),
                                              ),
                                              if (!isPetani && item.actionRoute != null)
                                                const Text(
                                                  'Ketuk untuk buka →',
                                                  style: TextStyle(fontSize: 10, color: GojekColors.primaryDark, fontWeight: FontWeight.w800),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _unduhKartuAlokasiPdf(Farmer farmer, String? kloterNama) async {
    try {
      final file = await PdfService.generateFarmerPdf(
        farmer,
        kloterNama: kloterNama,
        showSak: false, // Portal Petani / Cek NIK hanya menampilkan Kg, tanpa jumlah Sak
      );
      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
          padding: const EdgeInsets.all(22),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: GojekColors.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(Icons.check_circle, color: GojekColors.primary, size: 24),
                  SizedBox(width: 10),
                  Text('Kartu Alokasi PDF Siap', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Berkas PDF resmi telah disimpan di:\n${file.path}',
                style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, fontFamily: 'monospace'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GojekColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Buka Berkas PDF Sekarang', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final opened = await UpdateService.openPdfFile(file.path);
                    if (!opened && mounted) {
                      Clipboard.setData(ClipboardData(text: file.path));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Lokasi berkas PDF disalin ke papan klip.'),
                          backgroundColor: GojekColors.primaryDark,
                        ),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat PDF: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_authService, _dataService, _notificationService, _weatherService]),
      builder: (context, _) {
        final isPetani = _authService.isPetani;
        final farmer = _authService.currentFarmer;
        final isAdminOrOperator = _authService.isAdmin || _authService.isGiarno;
        final stats = _dataService.getStats();
        final totalPetani = stats['total'] as int? ?? 194;
        final persenPenyaluran = stats['persen'] as double? ?? 84.0;
        final unreadCount = _notificationService.unreadCount;

        return Scaffold(
          backgroundColor: const Color(0xFFF3F7F4),
          body: SafeArea(
            child: RefreshIndicator(
              color: const Color(0xFF146C43),
              onRefresh: () async {
                await Future.wait([
                  _dataService.syncOnline(),
                  _weatherService.fetchWeather(),
                ]);
                if (mounted) setState(() {});
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Smart Farm Modern Hero Header + Live Weather
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF0B3B2E), Color(0xFF146C43), Color(0xFF1E8449)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Baris Profil, Lokasi, Lonceng Notifikasi & Akun
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Image.asset(
                                        'assets/icon/app_icon.png',
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) => Container(
                                          color: const Color(0xFF1E8449),
                                          child: const Icon(Icons.agriculture, color: Colors.white, size: 22),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isPetani && farmer != null
                                                ? 'Halo, ${farmer.nama}'
                                                : 'Halo, ${_authService.displayName}',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Row(
                                            children: [
                                              Icon(Icons.location_on, size: 12, color: Color(0xFF86EFAC)),
                                              SizedBox(width: 3),
                                              Flexible(
                                                child: Text(
                                                  'Poktan Sri Mulyo · Kediren, Magetan',
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.white70,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Ikon Lonceng Notifikasi dengan Badge Merah
                                  InkWell(
                                    onTap: _showNotificationsSheet,
                                    borderRadius: BorderRadius.circular(20),
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: unreadCount > 0 ? GojekColors.primarySoft : GojekColors.background,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: unreadCount > 0 ? GojekColors.primary.withValues(alpha: 0.5) : GojekColors.border,
                                            ),
                                          ),
                                          child: Icon(
                                            unreadCount > 0 ? Icons.notifications_active : Icons.notifications_outlined,
                                            size: 19,
                                            color: unreadCount > 0 ? GojekColors.primaryDark : GojekColors.textPrimary,
                                          ),
                                        ),
                                        if (unreadCount > 0)
                                          Positioned(
                                            top: -2,
                                            right: -2,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                              constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEE2737),
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(color: Colors.white, width: 1.5),
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                unreadCount > 9 ? '9+' : '$unreadCount',
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w900,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Tombol Akun
                                  InkWell(
                                    onTap: () {
                                      if (_authService.isLoggedIn) {
                                        widget.onTabChange(isPetani ? 2 : 3);
                                      } else {
                                        _authService.logout();
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: _authService.isLoggedIn ? GojekColors.primarySoft : GojekColors.background,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: _authService.isLoggedIn ? GojekColors.primary : GojekColors.border,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            _authService.isLoggedIn ? Icons.account_circle : Icons.login,
                                            size: 16,
                                            color: _authService.isLoggedIn ? GojekColors.primaryDark : GojekColors.textPrimary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            _authService.isLoggedIn ? 'Akun' : 'Masuk',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: _authService.isLoggedIn ? GojekColors.primaryDark : GojekColors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // Smart Farm Live Weather & Advisory Card
                          SmartFarmWeatherCard(weather: _weatherService.data),

                          const SizedBox(height: 12),

                          // Indikator Sinkronisasi Live Google Sheets
                          InkWell(
                            onTap: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text('Menyinkronkan data live langsung dengan Google Sheets...'),
                                  duration: Duration(seconds: 1),
                                ),
                              );
                              final ok = await _dataService.syncOnline();
                              if (mounted) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(ok
                                        ? 'Sinkronisasi Google Sheets berhasil!'
                                        : 'Gagal terhubung ke Google Sheets, menggunakan data tersimpan.'),
                                    backgroundColor: ok ? GojekColors.primaryDark : GojekColors.orange,
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: _dataService.hasOnlineSynced
                                    ? GojekColors.primarySoft.withValues(alpha: 0.7)
                                    : Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _dataService.hasOnlineSynced
                                      ? GojekColors.primary.withValues(alpha: 0.25)
                                      : Colors.amber.shade300,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_dataService.isLoading)
                                    const SizedBox(
                                      width: 10,
                                      height: 10,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primaryDark),
                                    )
                                  else
                                    Icon(
                                      _dataService.hasOnlineSynced ? Icons.cloud_done : Icons.sync,
                                      size: 13,
                                      color: _dataService.hasOnlineSynced ? GojekColors.primaryDark : Colors.amber.shade900,
                                    ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      _dataService.isLoading
                                          ? 'Menyinkronkan Google Sheets...'
                                          : _dataService.hasOnlineSynced
                                              ? '● Live Google Sheets (${_dataService.farmers.length} e-RDKK)'
                                              : '● Ketuk untuk Sinkron Google Sheets',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: _dataService.hasOnlineSynced ? GojekColors.primaryDark : Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.refresh,
                                    size: 11,
                                    color: _dataService.hasOnlineSynced ? GojekColors.primaryDark : Colors.amber.shade900,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // BILA ADMIN ATAU OPERATOR: Tampilkan Search Bar
                          if (isAdminOrOperator) ...[
                            const SizedBox(height: 12),
                            GojekSearchBar(
                              controller: _searchController,
                              hintText: 'Cari nama petani, NIK, atau pupuk...',
                              onChanged: (query) {
                                if (query.isNotEmpty) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => CekPetaniScreen(initialQuery: query),
                                    ),
                                  );
                                  _searchController.clear();
                                }
                              },
                            ),
                          ],
                        ],
                      ),
                    ),

                    // ========================================================
                    // TAMPILAN 1: KHUSUS PETANI ANGGOTA (MURNI DATA SHEET PETANI)
                    // ========================================================
                    if (isPetani && farmer != null) ...[
                      _buildPortalPetani(farmer),
                    ] else if (isAdminOrOperator) ...[
                      // ========================================================
                      // TAMPILAN 2: ADMIN & OPERATOR (GIARNO)
                      // ========================================================
                      _buildAdminDashboard(stats, totalPetani, persenPenyaluran),
                    ] else ...[
                      _buildBelumMasukView(),
                    ],

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // PORTAL PETANI: 100% SESUAI DATA SHEET ALOKASI PEMBAGIAN
  // Hanya menampilkan alokasi Kg (TANPA jumlah Sak), Nominal uang HANYA jika terisi di Sheet!
  // ==========================================================
  Widget _buildPortalPetani(Farmer farmer) {
    final uKg = farmer.ureaKgInt;
    final nKg = farmer.npkKgInt;
    final oKg = farmer.organikKgInt;
    final totalKg = farmer.totalKg;

    // Cari kloter petani
    final kloters = _dataService.getKloters();
    KloterGroup? myKloter;
    for (final k in kloters) {
      if (k.members.any((m) => (farmer.nik.isNotEmpty && m.nik == farmer.nik) || m.nama.toUpperCase() == farmer.nama.toUpperCase())) {
        myKloter = k;
        break;
      }
    }

    final isSudahAmbil = farmer.isSudahAmbil;
    final hasTtl = farmer.tempatLahir.isNotEmpty || farmer.tanggalLahir.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),

          // 1. KARTU STATUS PENEBUSAN (MURNI DARI KOLOM F & N GOOGLE SHEET)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isSudahAmbil ? const Color(0xFFE8F5E9) : const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSudahAmbil ? const Color(0xFF81C784) : const Color(0xFFFDBA74),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isSudahAmbil ? Colors.green : Colors.orange).withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      isSudahAmbil ? Icons.verified : Icons.schedule,
                      color: isSudahAmbil ? GojekColors.primaryDark : const Color(0xFFC2410C),
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSudahAmbil ? 'STATUS PENEBUSAN: SUDAH AMBIL' : 'STATUS PENEBUSAN: BELUM AMBIL',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: isSudahAmbil ? GojekColors.primaryDark : const Color(0xFF9A3412),
                            ),
                          ),
                          const SizedBox(height: 6),
                          // Tampilkan SEMUA status chip dari Kolom F Google Sheet secara akurat
                          StatusChipsWrap(tags: farmer.statusTags, fontSize: 10),
                          const SizedBox(height: 8),
                          Text(
                            isSudahAmbil
                                ? 'Alokasi pupuk bersubsidi MT3 2026 Anda tercatat sudah ditebus di Kios Poktan Sri Mulyo.'
                                : 'Silakan datang ke Kios Poktan Sri Mulyo di Dusun Selungguh RT 006 dengan membawa KTP Asli / Surat Kuasa untuk verifikasi penebusan.',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: isSudahAmbil ? Colors.green.shade900 : const Color(0xFF9A3412),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (farmer.ket.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.sticky_note_2_outlined, size: 15, color: Color(0xFFB45309)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Catatan Kios: ${farmer.ket}',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.black87),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2. KARTU RINCIAN JATAH ALOKASI RESMI (100% SESUAI GOOGLE SHEET ALOKASI PEMBAGIAN)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: GojekColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Jatah Alokasi Pupuk Resmi',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                    ),
                    if (farmer.no.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: GojekColors.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'No. Urut: ${farmer.no}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  farmer.effectiveLahan > 0
                      ? 'NIK: ${farmer.nik} · Luas Lahan: ${farmer.effectiveLahan.toStringAsFixed(2)} Ha (${(farmer.effectiveLahan * 700).toStringAsFixed(0)} Ru)'
                      : 'NIK: ${farmer.nik} · Luas Lahan: ${farmer.displayLahanErdkk}',
                  style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                ),

                // Biodata e-RDKK dari sheet ALOKASI ERDKK (jika ada)
                if (hasTtl || farmer.ibuKandung.isNotEmpty || farmer.alamat.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: GojekColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: GojekColors.border),
                    ),
                    child: Column(
                      children: [
                        if (hasTtl)
                          _buildMiniRow(
                            'Tempat, Tgl Lahir',
                            [farmer.tempatLahir, farmer.tanggalLahir].where((e) => e.isNotEmpty).join(', '),
                          ),
                        if (farmer.ibuKandung.isNotEmpty)
                          _buildMiniRow('Nama Ibu Kandung', farmer.ibuKandung.toUpperCase()),
                        _buildMiniRow('Alamat Domisili', farmer.displayAlamat),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),
                Container(height: 1, color: GojekColors.divider),
                const SizedBox(height: 14),

                // 3 Kolom Pupuk: Urea, NPK, Organik (KHUSUS KG - TANPA SAK untuk Cek NIK Petani)
                Row(
                  children: [
                    Expanded(
                      child: _buildPupukBox(
                        'Urea',
                        'Kemasan 50 kg',
                        farmer.urea.isEmpty ? '-' : '$uKg kg',
                        Colors.green.shade700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildPupukBox(
                        'NPK Phonska',
                        'Kemasan 50 kg',
                        farmer.npk.isEmpty ? '-' : '$nKg kg',
                        Colors.orange.shade800,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildPupukBox(
                        'Organik',
                        'Kemasan 40 kg',
                        farmer.organik.isEmpty ? '-' : '$oKg kg',
                        Colors.brown.shade700,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),
                Container(height: 1, color: GojekColors.divider),
                const SizedBox(height: 12),

                // Total Kg + Nominal Uang HANYA MUNCUL JIKA ADA DI SHEET ALOKASI PEMBAGIAN (Kolom M)!
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Alokasi Pupuk', style: TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
                        Text('$totalKg kg Pupuk', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
                      ],
                    ),
                    if (farmer.hasUang)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Nominal Pembayaran (Kios)', style: TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
                          Text(
                            farmer.uang,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.primaryDark, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                  ],
                ),

                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: GojekColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.gavel, size: 13, color: GojekColors.primaryDark),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Alokasi resmi dari Kementerian Pertanian berdasarkan luas lahan e-RDKK MT3 2026. Data ditampilkan murni sesuai sheet ALOKASI PEMBAGIAN Poktan Sri Mulyo.',
                          style: TextStyle(fontSize: 9.5, color: GojekColors.textSecondary, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 3. KARTU INFO KLOTER PENEBUSAN
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: GojekColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.group, size: 18, color: GojekColors.primary),
                    const SizedBox(width: 8),
                    Text(
                      myKloter != null ? 'Terdaftar di ${myKloter.nama}' : 'Penebusan Mandiri di Kios',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '• Penerima Kuasa: SUPRIYANTO (Ketua Poktan Sri Mulyo)\n• Perwakilan Kloter: ${myKloter?.pemberiKuasa.isNotEmpty == true ? myKloter!.pemberiKuasa : "-"}\n• Titik Pengambilan: Kios Resmi Poktan Sri Mulyo, Dsn. Selungguh RT 006 Kediren',
                  style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, height: 1.45),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. TOMBOL AKSI PETANI
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: GojekColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              icon: const Icon(Icons.picture_as_pdf, size: 18),
              label: const Text('Unduh Kartu Alokasi Petani (PDF)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              onPressed: () => _unduhKartuAlokasiPdf(farmer, myKloter?.nama),
            ),
          ),

          const SizedBox(height: 10),

          SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF25D366)),
                foregroundColor: const Color(0xFF25D366),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.chat, size: 18),
              label: const Text('Hubungi Kios / Admin WhatsApp', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              onPressed: () {
                final waPesan = 'Halo Pengurus Poktan Sri Mulyo, saya ${farmer.nama} (NIK: ${farmer.nik}) ingin menanyakan penebusan pupuk bersubsidi MT3.';
                Clipboard.setData(ClipboardData(text: waPesan));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Nomor Kios Poktan: 0856-5562-0979 (Pesan disalin ke papan klip)'),
                    backgroundColor: Color(0xFF25D366),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 10),

          SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red),
                foregroundColor: Colors.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Keluar dari Akun NIK', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                _authService.logout();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Anda telah keluar dari akun NIK.'), backgroundColor: GojekColors.primaryDark),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 10.5, color: GojekColors.textSecondary)),
          Flexible(
            child: Text(
              val,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPupukBox(String label, String kg, String sak, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 4),
          Text(sak, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color)),
          Text(kg, style: const TextStyle(fontSize: 10, color: GojekColors.textSecondary)),
        ],
      ),
    );
  }

  // ==========================================================
  // WIDGET DASHBOARD ADMIN & OPERATOR (GIARNO)
  // ==========================================================
  Widget _buildAdminDashboard(Map<String, dynamic> stats, int totalPetani, double persenPenyaluran) {
    final isAdmin = _authService.isAdmin;
    final isGiarno = _authService.isGiarno;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),

        // Gojek GoPay-style "Kantong Tani" Wallet Card
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GojekWalletCard(
            totalPetani: totalPetani,
            persenPenyaluran: persenPenyaluran,
            secondLabel: isGiarno ? 'Drop & DP' : 'Stok Pupuk',
            secondIcon: isGiarno ? Icons.local_shipping : Icons.inventory_2,
            fourthLabel: isGiarno ? 'Laporan' : 'Kuasa Tani',
            fourthIcon: isGiarno ? Icons.pie_chart : Icons.description,
            onCekKuota: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
            onStokPupuk: () {
              if (isGiarno) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const DropGudangScreen()));
              } else {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PupukStokScreen()));
              }
            },
            onKloter: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KloterScreen())),
            onSuratKuasa: () {
              if (isGiarno) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const LaporanScreen()));
              } else {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const KuasaPenggarapScreen()));
              }
            },
          ),
        ),

        const SizedBox(height: 16),

        // Menu Layanan: Admin (12 Ikon Lengkap) vs Giarno (Hanya 4 Ikon Baca-Saja: GoTani, GoKloter, GoDrop, GoLaporan)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: GojekColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: isGiarno
              ? Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        GojekServiceIcon(
                          title: 'GoTani',
                          icon: Icons.search,
                          backgroundColor: const Color(0xFF00AA13),
                          badgeText: 'Alokasi Kg',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoKloter',
                          icon: Icons.groups,
                          backgroundColor: const Color(0xFF0081A0),
                          badgeText: '10 Kloter',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KloterScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoDrop',
                          icon: Icons.local_shipping,
                          backgroundColor: const Color(0xFF009688),
                          badgeText: 'Drop & DP',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DropGudangScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoLaporan',
                          icon: Icons.pie_chart,
                          backgroundColor: const Color(0xFFEE2737),
                          badgeText: 'PDF/CSV',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LaporanScreen())),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_user_outlined, size: 15, color: Colors.amber.shade900),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Mode Operator Giarno (Baca-Saja): Distribusi Petani (Kg), Kloter 1–10, dan Drop & DP Kios.',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.amber.shade900),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        GojekServiceIcon(
                          title: 'GoTani',
                          icon: Icons.search,
                          backgroundColor: const Color(0xFF00AA13),
                          badgeText: 'Alokasi',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoKloter',
                          icon: Icons.groups,
                          backgroundColor: const Color(0xFF0081A0),
                          badgeText: '10 Kloter',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KloterScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoKasir',
                          icon: Icons.point_of_sale,
                          backgroundColor: const Color(0xFF00880F),
                          badgeText: 'Nota BT',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KasirScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoDrop',
                          icon: Icons.local_shipping,
                          backgroundColor: const Color(0xFF009688),
                          badgeText: 'Drop & DP',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DropGudangScreen())),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        GojekServiceIcon(
                          title: 'GoLaporan',
                          icon: Icons.pie_chart,
                          backgroundColor: const Color(0xFFEE2737),
                          badgeText: 'PDF/CSV',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LaporanScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoPupuk',
                          icon: Icons.inventory_2,
                          backgroundColor: const Color(0xFFFF6B00),
                          badgeText: 'Sisa Stok',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PupukStokScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoKuasa',
                          icon: Icons.description,
                          backgroundColor: const Color(0xFF8E44AD),
                          badgeText: 'Penggarap',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KuasaPenggarapScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoLEP',
                          icon: Icons.water_drop,
                          backgroundColor: const Color(0xFF00B0FF),
                          badgeText: 'Pompa',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KalkulatorLepScreen())),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        GojekServiceIcon(
                          title: 'GoPrinter',
                          icon: Icons.print,
                          backgroundColor: const Color(0xFF1565C0),
                          badgeText: 'Bluetooth',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrinterSettingsScreen())),
                        ),
                        GojekServiceIcon(
                          title: 'GoLog',
                          icon: Icons.history_edu,
                          backgroundColor: const Color(0xFF334155),
                          badgeText: 'Audit',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LogAktivitasScreen())),
                        ),
                        GojekServiceIcon(
                          title: '+Kloter',
                          icon: Icons.group_add,
                          backgroundColor: const Color(0xFF0F766E),
                          badgeText: 'Tambah',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const KloterScreen(openTambahModalOnStart: true)),
                          ),
                        ),
                        GojekServiceIcon(
                          title: 'GoPanduan',
                          icon: Icons.menu_book,
                          backgroundColor: const Color(0xFFFFB800),
                          badgeText: 'Dosis',
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PanduanTaniScreen())),
                        ),
                      ],
                    ),
                  ],
                ),
        ),

        const SizedBox(height: 18),

        // Kartu Pintasan Cepat Buku Kas Umum (GoKas) untuk Admin / Pengurus
        if (isAdmin) ...[
          InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BukuKasScreen())),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F4C81), Color(0xFF1565C0)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(color: const Color(0xFF1565C0).withValues(alpha: 0.22), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'GoKas · Buku Kas Umum',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pemasukan, Pengeluaran & PDF A4 (${_dataService.bukuKas.entries.length} Transaksi)',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 15),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Grafik Analitik Interaktif di Halaman Utama (Giarno tidak melihat Tab Pupuk Sak!)
        DashboardChartsWidget(
          stats: stats,
          kloters: _dataService.getKloters(),
          showSakTab: isAdmin,
          onTapDistribusi: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
          onTapKloter: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KloterScreen())),
        ),

        const SizedBox(height: 20),

        // Promo / Information Feed Cards (disesuaikan hak akses role)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Informasi & Pintasan Cepat',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: GojekColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(height: 10),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: isGiarno
                ? [
                    _buildPromoCard(
                      title: 'Pengiriman Kios & Rincian DP',
                      desc: 'Cek pengiriman pupuk dari kios ke Poktan, total DP disetor, & sisa lebih uang di kios.',
                      badge: 'GoDrop Live',
                      color: const Color(0xFF009688),
                      icon: Icons.local_shipping,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DropGudangScreen())),
                    ),
                    const SizedBox(width: 12),
                    _buildPromoCard(
                      title: 'Data Distribusi Petani (Kg)',
                      desc: 'Pantau status penebusan, KTP, dan jatah pupuk resmi e-RDKK MT3 2026.',
                      badge: 'GoTani Live',
                      color: const Color(0xFF00AA13),
                      icon: Icons.agriculture,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
                    ),
                    const SizedBox(width: 12),
                    _buildPromoCard(
                      title: 'Rekap Kloter 1–10',
                      desc: 'Lihat jadwal dan daftar anggota Kloter 1 s/d 10 secara real-time.',
                      badge: '10 Kloter',
                      color: const Color(0xFF0081A0),
                      icon: Icons.groups,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KloterScreen())),
                    ),
                  ]
                : [
                    _buildPromoCard(
                      title: 'Kasir Kios & Nota Thermal BT',
                      desc: 'Pilih petani e-RDKK, hitung kembalian, cetak struk Bluetooth & update Google Sheets otomatis.',
                      badge: 'GoKasir Baru',
                      color: const Color(0xFF00AA13),
                      icon: Icons.point_of_sale,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KasirScreen())),
                    ),
                    const SizedBox(width: 12),
                    _buildPromoCard(
                      title: 'Drop Kios & Sisa Lebih Uang',
                      desc: 'Pantau pengiriman fisik kios ke Poktan, DP disetor Rp 54 Jt, & sisa saldo di kios.',
                      badge: 'GoDrop Live',
                      color: const Color(0xFF009688),
                      icon: Icons.local_shipping,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DropGudangScreen())),
                    ),
                    const SizedBox(width: 12),
                    _buildPromoCard(
                      title: 'Tambah Kloter Surat Kuasa',
                      desc: 'Masukkan petani ke Kloter 8, 9, atau 10 langsung ke Google Sheets dengan validasi NIK.',
                      badge: 'Live Sheets',
                      color: const Color(0xFF0081A0),
                      icon: Icons.group_add,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const KloterScreen(openTambahModalOnStart: true)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _buildPromoCard(
                      title: 'Log Aktivitas & Audit Sistem',
                      desc: 'Pantau seluruh riwayat login, transaksi kasir, edit alokasi, & kloter secara transparan.',
                      badge: 'Audit Live',
                      color: const Color(0xFF334155),
                      icon: Icons.history_edu,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LogAktivitasScreen())),
                    ),
                  ],
          ),
        ),

        const SizedBox(height: 20),

        // REVISI #1: Ganti tampilan Data Petani di bawah Informasi & Pintasan dengan Grafik Stok Sisa Pupuk!
        // Giarno: tidak menampilkan stok sisa pupuk & nominal uang
        if (isAdmin) StokSisaPupukChartWidget(
          stokSisa: _dataService.stokSisa,
          dropGudang: _dataService.dropGudang,
          isAdmin: isAdmin,
          onTapDetail: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => isAdmin ? const PupukStokScreen() : const DropGudangScreen()),
          ),
          onTapDrop: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DropGudangScreen()),
          ),
        ),
      ],
    );
  }

  Widget _buildPromoCard({
    required String title,
    required String desc,
    required String badge,
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 250,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: GojekColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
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
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
                  ),
                ),
                Icon(icon, color: color, size: 22),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              desc,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, height: 1.3),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBelumMasukView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 60, color: GojekColors.primary),
            const SizedBox(height: 16),
            const Text(
              'Silakan Masuk ke Akun Anda',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
            ),
            const SizedBox(height: 8),
            const Text(
              'Akses sistem Poktan Sri Mulyo memerlukan login dengan NIK Petani atau Akun Pengurus.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: GojekColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: GojekColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.login),
                label: const Text('Masuk ke Halaman Login', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                onPressed: () {
                  _authService.logout();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
