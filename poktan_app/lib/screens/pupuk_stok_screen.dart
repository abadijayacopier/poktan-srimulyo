import 'package:flutter/material.dart';
import '../constants/theme.dart';
import '../services/data_service.dart';

class PupukStokScreen extends StatefulWidget {
  const PupukStokScreen({super.key});

  @override
  State<PupukStokScreen> createState() => _PupukStokScreenState();
}

class _PupukStokScreenState extends State<PupukStokScreen> {
  final DataService _dataService = DataService();
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_dataService.stokSisa.isLive) {
        _refresh(silent: true);
      }
    });
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _dataService.syncDropAndStok();
    if (mounted) {
      setState(() => _isSyncing = false);
      if (!silent) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Data Stok Sisa Pupuk tersinkron live dari LAPORAN_TARGET_SISA!'
                  : 'Gagal terhubung ke Google Sheets, menampilkan data tersimpan.',
            ),
            backgroundColor: ok ? GojekColors.primaryDark : GojekColors.orange,
          ),
        );
      }
    }
  }

  String _formatNumber(int value) {
    final str = value.toString();
    final buf = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buf.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) buf.write('.');
    }
    return buf.toString().split('').reversed.join();
  }

  String _formatRupiah(int value) => 'Rp ${_formatNumber(value)}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _dataService,
      builder: (context, _) {
        final stats = _dataService.getStats();
        final s = _dataService.stokSisa;
        final totalPetani = stats['total'] as int? ?? 194;
        final sudahAmbil = stats['sudah'] as int? ?? 164;
        final belumAmbil = stats['belum'] as int? ?? 30;
        final persen = stats['persen'] as double? ?? 84.5;

        final sakUrea = stats['sakUrea'] as int? ?? 0;
        final sakNpk = stats['sakNpk'] as int? ?? 0;
        final sakOrganik = stats['sakOrganik'] as int? ?? 0;

        return Scaffold(
          backgroundColor: GojekColors.background,
          appBar: AppBar(
            title: const Text('GoPupuk · Stok & Sisa Pupuk'),
            actions: [
              IconButton(
                icon: _isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primary),
                      )
                    : const Icon(Icons.sync, color: GojekColors.primary),
                tooltip: 'Sinkronkan Live LAPORAN_TARGET_SISA',
                onPressed: _isSyncing ? null : () => _refresh(),
              ),
            ],
          ),
          body: RefreshIndicator(
            color: GojekColors.primary,
            onRefresh: () => _refresh(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Hero Status Card (Live dari LAPORAN_TARGET_SISA)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00AA13), Color(0xFF007A0E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: GojekColors.primary.withValues(alpha: 0.3),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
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
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                s.isLive ? '● Live Sheet TARGET_SISA' : 'Sisa Pupuk Cadangan',
                                style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                            const Text(
                              'MT3 2026',
                              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '${s.totalFinalSisaSak} SAK',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Total target sisa cadangan (${_formatNumber(s.totalFinalSisaKg)} kg · Est. HET ${_formatRupiah(s.estimasiNilaiRp)})',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Komp. A (Sisa PPL)', style: TextStyle(color: Colors.white70, fontSize: 9.5)),
                                    Text('${s.totalSisaPplSak} Sak', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Komp. B (Sisa Bagi)', style: TextStyle(color: Colors.white70, fontSize: 9.5)),
                                    Text('${s.totalSisaBagiSak} Sak', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Non-eRDKK', style: TextStyle(color: Colors.white70, fontSize: 9.5)),
                                    Text('${s.totalNonErdkkSak} Sak', style: const TextStyle(color: Colors.lightGreenAccent, fontSize: 13, fontWeight: FontWeight.w900)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Realisasi Penyaluran e-RDKK',
                                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '${persen.toStringAsFixed(1)}%',
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (persen / 100).clamp(0.0, 1.0),
                                backgroundColor: Colors.white.withValues(alpha: 0.25),
                                valueColor: const AlwaysStoppedAnimation<Color>(Colors.lightGreenAccent),
                                minHeight: 8,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 3 Kartu Pupuk Subsidi Live
                  const Text(
                    'Rincian Stok Sisa 3 Komoditas Pupuk',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                  ),
                  const SizedBox(height: 12),

                  _buildStokCard(
                    title: 'Urea Bersubsidi (50 kg)',
                    sisaSak: s.finalSisaUrea,
                    pengajuanSak: s.pengajuanUrea,
                    pembagianSak: s.pembagianUrea,
                    tertebusSak: sakUrea,
                    formula: '= ${s.sisaPplUrea} Sak Sisa PPL + ${s.sisaBagiUrea} Sak Sisa Bagi (${_formatNumber(s.finalSisaUreaKg)} kg)',
                    hetPrice: 'Rp 2.250 / kg (Rp 112.500 / Sak)',
                    color: Colors.green.shade700,
                    bgColor: Colors.green.shade50,
                    icon: Icons.grain,
                  ),
                  const SizedBox(height: 10),

                  _buildStokCard(
                    title: 'NPK Phonska (50 kg)',
                    sisaSak: s.finalSisaNpk,
                    pengajuanSak: s.pengajuanNpk,
                    pembagianSak: s.pembagianNpk,
                    tertebusSak: sakNpk,
                    formula: '= ${s.sisaPplNpk} Sak Sisa PPL + ${s.sisaBagiNpk} Sak Sisa Bagi (${_formatNumber(s.finalSisaNpkKg)} kg)',
                    hetPrice: 'Rp 2.300 / kg (Rp 115.000 / Sak)',
                    color: Colors.orange.shade800,
                    bgColor: Colors.orange.shade50,
                    icon: Icons.eco,
                  ),
                  const SizedBox(height: 10),

                  _buildStokCard(
                    title: 'Petroganik Organik (40 kg)',
                    sisaSak: s.finalSisaOrganik,
                    pengajuanSak: s.pengajuanOrganik,
                    pembagianSak: s.pembagianOrganik,
                    tertebusSak: sakOrganik,
                    formula: '= ${s.sisaPplOrganik} Sak Sisa PPL + ${s.sisaBagiOrganik} Sak Sisa Bagi (${_formatNumber(s.finalSisaOrganikKg)} kg)',
                    hetPrice: 'Rp 800 / kg (Rp 32.000 / Sak)',
                    color: Colors.brown.shade700,
                    bgColor: Colors.brown.shade50,
                    icon: Icons.yard,
                  ),

                  const SizedBox(height: 20),

                  // Rekap Petani Card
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
                        const Text(
                          'Status Rekapitulasi Petani MT3',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMiniStat('Total Petani', '$totalPetani', GojekColors.primary),
                            ),
                            Container(width: 1, height: 40, color: GojekColors.divider),
                            Expanded(
                              child: _buildMiniStat('Sudah Ambil', '$sudahAmbil', Colors.green.shade700),
                            ),
                            Container(width: 1, height: 40, color: GojekColors.divider),
                            Expanded(
                              child: _buildMiniStat('Belum Ambil', '$belumAmbil', GojekColors.orange),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStokCard({
    required String title,
    required int sisaSak,
    required int pengajuanSak,
    required int pembagianSak,
    required int tertebusSak,
    required String formula,
    required String hetPrice,
    required Color color,
    required Color bgColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GojekColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$sisaSak SAK',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color),
                  ),
                  const Text(
                    'Sisa Cadangan',
                    style: TextStyle(fontSize: 10, color: GojekColors.textMuted),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: GojekColors.divider),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Pengajuan PPL / Kuota Bagi:', style: TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
              Text('$pengajuanSak Sak / $pembagianSak Sak', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.textPrimary)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Sudah Tertebus Petani:', style: TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
              Text('$tertebusSak Sak', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.textPrimary)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('HET Resmi Pemerintah:', style: TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
              Text(hetPrice, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(color: GojekColors.background, borderRadius: BorderRadius.circular(6)),
            child: Text(
              formula,
              style: const TextStyle(fontSize: 10.5, fontFamily: 'monospace', fontWeight: FontWeight.w700, color: GojekColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
