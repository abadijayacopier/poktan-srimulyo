import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../models/farmer.dart';
import '../models/kloter.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../services/pdf_service.dart';
import '../widgets/farmer_card.dart';
import '../widgets/gojek_search_bar.dart';
import '../widgets/gojek_service_icon.dart';
import '../widgets/gojek_wallet_card.dart';
import 'cek_petani_screen.dart';
import 'drop_gudang_screen.dart';
import 'kalkulator_lep_screen.dart';
import 'kloter_screen.dart';
import 'kuasa_penggarap_screen.dart';
import 'laporan_screen.dart';
import 'panduan_tani_screen.dart';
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

  @override
  void initState() {
    super.initState();
    // Otomatis sinkron online di latar belakang saat aplikasi dibuka
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_dataService.lastSync == null) {
        _dataService.syncOnline();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _unduhKartuAlokasiPdf(Farmer farmer, String? kloterNama) async {
    try {
      final file = await PdfService.generateFarmerPdf(farmer, kloterNama: kloterNama);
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
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Salin Lokasi Berkas PDF', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: file.path));
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Lokasi berkas PDF berhasil disalin!'),
                        backgroundColor: GojekColors.primaryDark,
                      ),
                    );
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
      listenable: Listenable.merge([_authService, _dataService]),
      builder: (context, _) {
        final isPetani = _authService.isPetani;
        final farmer = _authService.currentFarmer;
        final isAdminOrOperator = _authService.isAdmin || _authService.isGiarno;
        final stats = _dataService.getStats();
        final totalPetani = stats['total'] as int? ?? 195;
        final persenPenyaluran = stats['persen'] as double? ?? 88.0;
        final recentFarmers = _dataService.farmers.take(4).toList();

        return Scaffold(
          backgroundColor: GojekColors.background,
          body: SafeArea(
            child: RefreshIndicator(
              color: GojekColors.primary,
              onRefresh: () async {
                await _dataService.syncOnline();
                if (mounted) setState(() {});
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Header
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Baris Profil & Sinkronisasi
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Image.asset(
                                      'assets/icon/app_icon.png',
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        color: GojekColors.primary,
                                        child: const Icon(Icons.agriculture, color: Colors.white, size: 22),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'POKTAN SRI MULYO',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: GojekColors.textPrimary,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                      Text(
                                        isPetani && farmer != null
                                            ? 'Halo, ${farmer.nama}'
                                            : _authService.displayName,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: isPetani ? FontWeight.w800 : FontWeight.w600,
                                          color: isPetani ? GojekColors.primaryDark : GojekColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              // Tombol Akun / Keluar
                              InkWell(
                                onTap: () {
                                  if (_authService.isLoggedIn) {
                                    widget.onTabChange(isPetani ? 2 : 3); // Ke Profil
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

                          const SizedBox(height: 10),

                          // Indikator Sinkronisasi Google Sheets
                          InkWell(
                            onTap: () async {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Menyinkronkan data langsung dengan Google Sheets...'),
                                  duration: Duration(seconds: 1),
                                ),
                              );
                              await _dataService.syncOnline();
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: GojekColors.primarySoft.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: GojekColors.primary.withValues(alpha: 0.2)),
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
                                    const Icon(Icons.sync, size: 12, color: GojekColors.primaryDark),
                                  const SizedBox(width: 6),
                                  Text(
                                    _dataService.isLoading
                                        ? 'Sinkronisasi Google Sheets...'
                                        : '● Google Sheets: Tersinkron (${_dataService.farmers.length} Petani)',
                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: GojekColors.primaryDark),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.refresh, size: 11, color: GojekColors.primaryDark),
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
                    // TAMPILAN 1: KHUSUS PETANI ANGGOTA
                    // Menu admin / grid tidak tampil, hanya alokasi petani tsb
                    // ========================================================
                    if (isPetani && farmer != null) ...[
                      _buildPortalPetani(farmer),
                    ] else if (isAdminOrOperator) ...[
                      // ========================================================
                      // TAMPILAN 2: ADMIN & OPERATOR (GIARNO)
                      // Tampilkan Dashboard Lengkap (Kantong Tani & 8-Grid Menu)
                      // ========================================================
                      _buildAdminDashboard(stats, totalPetani, persenPenyaluran, recentFarmers),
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
  // WIDGET PORTAL PETANI (HANYA MENAMPILKAN DATA PETANI LOGIN)
  // ==========================================================
  Widget _buildPortalPetani(Farmer farmer) {
    final uSak = int.tryParse(farmer.ureaSak) ?? 0;
    final nSak = int.tryParse(farmer.npkSak) ?? 0;
    final oSak = int.tryParse(farmer.organikSak) ?? 0;
    final totalSak = uSak + nSak + oSak;
    final estimasiBiaya = (uSak * 112500) + (nSak * 115000) + (oSak * 32000);

    // Cari kloter petani
    final kloters = _dataService.getKloters();
    KloterGroup? myKloter;
    for (final k in kloters) {
      if (k.members.any((m) => m.nik == farmer.nik || m.nama.toUpperCase() == farmer.nama.toUpperCase())) {
        myKloter = k;
        break;
      }
    }

    final isSudahAmbil = farmer.isSudahAmbil;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),

          // 1. KARTU STATUS PENEBUSAN & KTP
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isSudahAmbil ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSudahAmbil ? const Color(0xFF81C784) : const Color(0xFFFFB74D),
                width: 1.5,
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
                      isSudahAmbil ? Icons.verified : Icons.error_outline,
                      color: isSudahAmbil ? GojekColors.primaryDark : Colors.deepOrange,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSudahAmbil ? 'STATUS: SUDAH DIAMBIL / SELESAI' : 'STATUS: BELUM DIAMBIL (SETOR KTP)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: isSudahAmbil ? GojekColors.primaryDark : Colors.deepOrange.shade900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isSudahAmbil
                                ? 'Alokasi pupuk bersubsidi MT3 2026 Anda telah diserahkan di Kios Poktan Sri Mulyo.'
                                : 'Silakan datang ke Kios Poktan Sri Mulyo di Dusun Selungguh RT 006 dengan membawa KTP Asli / Surat Kuasa untuk verifikasi penebusan.',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: isSudahAmbil ? Colors.green.shade900 : Colors.deepOrange.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (farmer.ket.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, size: 14, color: Colors.blueGrey),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Catatan Kios: ${farmer.ket}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.black87),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2. KARTU RINCIAN JATAH ALOKASI RESMI (e-RDKK MT3 2026)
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
                  'NIK: ${farmer.nik} · Luas Lahan: ${farmer.effectiveLahan} Ha (${(farmer.effectiveLahan * 700).toStringAsFixed(0)} Ru)',
                  style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                ),
                const SizedBox(height: 14),
                Container(height: 1, color: GojekColors.divider),
                const SizedBox(height: 14),

                // 3 Kolom Pupuk: Urea, NPK, Petroganik
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildPupukBox('Urea (50kg)', '${farmer.urea} kg', '$uSak Sak', Colors.green),
                    _buildPupukBox('NPK (50kg)', '${farmer.npk} kg', '$nSak Sak', Colors.orange),
                    _buildPupukBox('Organik (40kg)', '${farmer.organik} kg', '$oSak Sak', Colors.brown),
                  ],
                ),

                const SizedBox(height: 14),
                Container(height: 1, color: GojekColors.divider),
                const SizedBox(height: 12),

                // Total Sak & Estimasi Biaya HET
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Pupuk Diterima', style: TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
                        Text('$totalSak Sak Pupuk', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Estimasi Biaya HET', style: TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
                        Text(
                          farmer.uang.isNotEmpty ? farmer.uang : 'Rp ${estimasiBiaya.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.primaryDark),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '* Sesuai HET Pemerintah: Urea Rp 112.500/sak (Rp 2.250/kg) • NPK Rp 115.000/sak (Rp 2.300/kg) • Organik Rp 32.000/sak (Rp 800/kg)',
                  style: TextStyle(fontSize: 9.5, color: GojekColors.textMuted, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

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

          const SizedBox(height: 18),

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
                const waPesan = 'Halo Pengurus Poktan Sri Mulyo, saya ingin menanyakan penebusan pupuk bersubsidi MT3.';
                Clipboard.setData(const ClipboardData(text: waPesan));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Nomor Kios Poktan: +62 856-5562-0979 (Teks disalin ke papan klip)'),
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

  Widget _buildPupukBox(String label, String kg, String sak, Color color) {
    return Container(
      width: 95,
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
  Widget _buildAdminDashboard(Map<String, dynamic> stats, int totalPetani, double persenPenyaluran, List<Farmer> recentFarmers) {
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
            onCekKuota: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
            onStokPupuk: () {
              if (_authService.isGiarno) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const DropGudangScreen()));
              } else {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PupukStokScreen()));
              }
            },
            onKloter: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KloterScreen())),
            onSuratKuasa: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KuasaPenggarapScreen())),
          ),
        ),

        const SizedBox(height: 18),

        // Gojek 8-Icon Grid Menu
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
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
          child: Column(
            children: [
              // Row 1 of 4 Services (Distribusi, Kloter, Drop Gudang DP, Laporan)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  GojekServiceIcon(
                    title: 'GoTani',
                    icon: Icons.search,
                    backgroundColor: const Color(0xFF00AA13),
                    badgeText: 'Distribusi',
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
                    icon: Icons.warehouse,
                    backgroundColor: const Color(0xFF009688),
                    badgeText: 'DP Kios',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DropGudangScreen())),
                  ),
                  GojekServiceIcon(
                    title: 'GoLaporan',
                    icon: Icons.pie_chart,
                    backgroundColor: const Color(0xFFEE2737),
                    badgeText: 'PDF/CSV',
                    onTap: () {
                      if (_authService.isGiarno) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Operator Giarno berfokus pada: Data Distribusi Petani, 10 Kloter, dan Drop Gudang (DP).'),
                            backgroundColor: GojekColors.primaryDark,
                          ),
                        );
                      }
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const LaporanScreen()));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // Row 2 of 4 Services
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  GojekServiceIcon(
                    title: 'GoPupuk',
                    icon: Icons.inventory_2,
                    backgroundColor: const Color(0xFFFF6B00),
                    badgeText: 'Gudang',
                    onTap: () {
                      if (_authService.isGiarno) {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const DropGudangScreen()));
                      } else {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const PupukStokScreen()));
                      }
                    },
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

        const SizedBox(height: 20),

        // Promo / Information Feed Cards
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Informasi Poktan Sri Mulyo',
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
            children: [
              _buildPromoCard(
                title: 'Penebusan Pupuk MT3 Dibuka',
                desc: 'Bawa KTP Asli atau Surat Kuasa ke Kios Poktan Sri Mulyo.',
                badge: 'Wajib KTP',
                color: const Color(0xFF00AA13),
                icon: Icons.verified_user,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
              ),
              const SizedBox(width: 12),
              _buildPromoCard(
                title: 'Kalkulator LEP Sawah',
                desc: 'Hitung durasi dan biaya sewa diesel pompa air sawah.',
                badge: 'Jam Mulai / Durasi',
                color: const Color(0xFF0081A0),
                icon: Icons.calculate,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KalkulatorLepScreen())),
              ),
              const SizedBox(width: 12),
              _buildPromoCard(
                title: 'Waspada Wereng Batang Coklat',
                desc: 'Cek gejala awal dan SOP penyemprotan bahan aktif Buprofezin.',
                badge: 'Pencegahan',
                color: const Color(0xFFFF6B00),
                icon: Icons.bug_report,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PanduanTaniScreen())),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Daftar Petani Preview
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Data Petani e-RDKK MT3',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: GojekColors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
                child: const Row(
                  children: [
                    Text('Lihat Semua', style: TextStyle(color: GojekColors.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                    Icon(Icons.chevron_right, size: 16, color: GojekColors.primary),
                  ],
                ),
              ),
            ],
          ),
        ),

        ...recentFarmers.map(
          (f) => FarmerCard(
            farmer: f,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CekPetaniScreen())),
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
