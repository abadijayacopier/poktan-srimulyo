import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../models/drop_stok_models.dart';
import '../services/data_service.dart';

class DropGudangScreen extends StatefulWidget {
  const DropGudangScreen({super.key});

  @override
  State<DropGudangScreen> createState() => _DropGudangScreenState();
}

class _DropGudangScreenState extends State<DropGudangScreen> {
  final DataService _dataService = DataService();
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_dataService.dropGudang.isLive) {
        _refreshData(silent: true);
      }
    });
  }

  Future<void> _refreshData({bool silent = false}) async {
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
                  ? 'Data Drop Gudang & DP Kios berhasil disinkronkan langsung dari Google Sheets!'
                  : 'Gagal terhubung ke Google Sheets, menampilkan data tersimpan.',
            ),
            backgroundColor: ok ? GojekColors.primaryDark : GojekColors.orange,
          ),
        );
      }
    }
  }

  String _formatRupiah(num value) {
    final isNeg = value < 0;
    final str = value.abs().toStringAsFixed(0);
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write('.');
      }
    }
    return '${isNeg ? '-' : ''}Rp ${buffer.toString().split('').reversed.join()}';
  }

  void _salinRingkasanWa(DropGudangSummary d) {
    final itemLines = StringBuffer();
    for (int i = 0; i < d.items.length; i++) {
      final item = d.items[i];
      itemLines.writeln('${i + 1}. ${item.jenis}:');
      itemLines.writeln('   - Alokasi BPP : ${item.alokasiSak} Sak');
      itemLines.writeln('   - Terkirim    : ${item.terkirimSak} Sak (${item.persenTerkirim.toStringAsFixed(1)}%)');
      itemLines.writeln('   - Belum Kirim : ${item.statusDrop}');
      itemLines.writeln('   - Tagihan     : ${_formatRupiah(item.totalTagihan)} (@${_formatRupiah(item.harga)})');
      if (i < d.items.length - 1) itemLines.writeln();
    }

    final statusKeuangan = d.isLebihBayar
        ? 'LEBIH BAYAR / SISA UANG DI KIOS: ${_formatRupiah(d.sisaLebihUangKios)}'
        : d.isLunas
            ? 'LUNAS (Sisa Bayar Rp 0)'
            : 'SISA KEKURANGAN BAYAR KE KIOS: ${_formatRupiah(d.kekuranganBayar)}';

    final text = '''*MONITORING REALISASI DROP GUDANG & DP KIOS*
*POKTAN "SRI MULYO" DESA KEDIREN - MT3 2026*
===========================================
Sumber Data      : ${d.sourceLabel}
Gudang Bongkar   : Kios Poktan Sri Mulyo, Ds. Kediren
Penanggung Jawab : SUPRIYANTO / GIARNO
-------------------------------------------
RINCIAN PENGIRIMAN KIOS KE GUDANG POKTAN:
$itemLines-------------------------------------------
TOTAL REKAPITULASI PENGIRIMAN:
- Total Alokasi  : ${d.totalAlokasiSak} Sak
- Sudah Terkirim : ${d.totalTerkirimSak} Sak (${d.persenTerkirim.toStringAsFixed(1)}% Terpenuhi)
- Sisa Belum     : ${d.totalSisaSak} Sak
-------------------------------------------
RINCIAN DP & SALDO KEUANGAN KIOS:
- Total Tagihan Terkirim : ${_formatRupiah(d.totalTagihan)}
- Total DP / Titipan     : ${_formatRupiah(d.dpDisetor)}
- Sisa Kekurangan Bayar  : ${_formatRupiah(d.kekuranganBayar)}
- Sisa Lebih Uang Kios   : ${_formatRupiah(d.sisaLebihUangKios)}
- Status Pembayaran      : $statusKeuangan
===========================================
Laporan Resmi Poktan Sri Mulyo Mobile
Kecamatan Lembeyan, Kabupaten Magetan''';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ringkasan Live Drop Gudang & DP Kios berhasil disalin ke WhatsApp!'),
        backgroundColor: GojekColors.primaryDark,
      ),
    );
  }

  Future<void> _unduhRekapCsv(DropGudangSummary d) async {
    final buffer = StringBuffer();
    buffer.writeln('No,Komoditas,Kemasan,Alokasi (Sak),Terkirim (Sak),Belum Kirim (Sak),Status Pengiriman,Harga Satuan (Rp),Total Tagihan (Rp)');
    for (int i = 0; i < d.items.length; i++) {
      final item = d.items[i];
      buffer.writeln(
        '${i + 1},"${item.jenis}","${item.kemasanKg} kg",${item.alokasiSak},${item.terkirimSak},${item.sisaSak},"${item.statusDrop}",${item.harga},${item.totalTagihan}',
      );
    }
    buffer.writeln(
      '"TOTAL","Semua Komoditas","-",${d.totalAlokasiSak},${d.totalTerkirimSak},${d.totalSisaSak},"${d.persenTerkirim.toStringAsFixed(1)}% Terpenuhi",-,${d.totalTagihan}',
    );
    buffer.writeln('');
    buffer.writeln('"RINCIAN DP & KEUANGAN KIOS","Nominal (Rp)"');
    buffer.writeln('"Total Tagihan Pupuk Terkirim",${d.totalTagihan}');
    buffer.writeln('"Total DP / Uang Disetor ke Kios",${d.dpDisetor}');
    buffer.writeln('"Sisa Kekurangan Bayar ke Kios",${d.kekuranganBayar}');
    buffer.writeln('"Sisa Lebih Uang / Deposit di Kios",${d.sisaLebihUangKios}');

    final csvContent = buffer.toString();
    String savedLocation = '';

    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        final file = File('${downloadDir.path}/rekap_drop_gudang_dp_poktan_srimulyo.csv');
        await file.writeAsString(csvContent);
        savedLocation = file.path;
      } else {
        final internalDir = Directory('/data/user/0/com.poktan.srimulyo.poktan_srimulyo/files');
        if (!await internalDir.exists()) {
          await internalDir.create(recursive: true);
        }
        final file = File('${internalDir.path}/rekap_drop_gudang_dp_poktan_srimulyo.csv');
        await file.writeAsString(csvContent);
        savedLocation = file.path;
      }
    } catch (_) {
      savedLocation = 'Tersimpan di memori perangkat';
    }

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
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
                Text('Rekap Drop Gudang & DP (CSV) Siap', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Lokasi File: $savedLocation',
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
                label: const Text('Salin Seluruh Data CSV ke Clipboard', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: csvContent));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Data CSV Drop Gudang & DP berhasil disalin!'),
                      backgroundColor: GojekColors.primaryDark,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF25D366)),
                  foregroundColor: const Color(0xFF25D366),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.chat, size: 18),
                label: const Text('Kirim Format Ringkasan WhatsApp', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                onPressed: () {
                  Navigator.pop(ctx);
                  _salinRingkasanWa(d);
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  ({Color color, Color bg, IconData icon}) _styleForItem(DropGudangItem item) {
    final lower = item.shortJenis.toLowerCase();
    if (lower.contains('urea')) {
      return (color: Colors.green.shade700, bg: Colors.green.shade50, icon: Icons.grain);
    }
    if (lower.contains('npk') || lower.contains('phonska')) {
      return (color: Colors.orange.shade800, bg: Colors.orange.shade50, icon: Icons.eco);
    }
    return (color: Colors.brown.shade700, bg: Colors.brown.shade50, icon: Icons.yard);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _dataService,
      builder: (context, _) {
        final d = _dataService.dropGudang;
        final double persenKirim = d.persenTerkirim;

        return Scaffold(
          backgroundColor: GojekColors.background,
          appBar: AppBar(
            title: const Text('GoDrop · Pengiriman & DP Kios'),
            actions: [
              IconButton(
                icon: _isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primary),
                      )
                    : const Icon(Icons.sync, color: GojekColors.primary),
                tooltip: 'Sinkronkan Live Google Sheets',
                onPressed: _isSyncing ? null : () => _refreshData(),
              ),
            ],
          ),
          body: RefreshIndicator(
            color: GojekColors.primary,
            onRefresh: () => _refreshData(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Indikator Sumber Data Real Google Sheets
                  InkWell(
                    onTap: _isSyncing ? null : () => _refreshData(),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: d.isLive ? GojekColors.primarySoft : Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: d.isLive ? GojekColors.primary.withValues(alpha: 0.35) : Colors.amber.shade300,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            d.isLive ? Icons.cloud_done : Icons.sync,
                            size: 15,
                            color: d.isLive ? GojekColors.primaryDark : Colors.amber.shade900,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              d.isLive
                                  ? '● Data Real Live · Sheet REKAP_KLOTER_CETAK (Pengiriman Kios → Poktan)'
                                  : '● Ketuk untuk Sinkron Live Sheet REKAP_KLOTER_CETAK',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: d.isLive ? GojekColors.primaryDark : Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 1. Hero Realisasi Pengiriman Pupuk dari Kios ke Gudang Poktan
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF007A0E), Color(0xFF00AA13)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: GojekColors.primary.withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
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
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.local_shipping, color: Colors.white, size: 14),
                                  SizedBox(width: 6),
                                  Text('DROP KIOS → GUDANG POKTAN', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                            const Text(
                              'MT3 2026',
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '${d.totalTerkirimSak} / ${d.totalAlokasiSak} SAK',
                          style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -0.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Sudah Dikirim Kios: ${d.totalTerkirimSak} Sak (${persenKirim.toStringAsFixed(1)}%) · Belum Kirim: ${d.totalSisaSak} Sak',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 11),
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (persenKirim / 100).clamp(0.0, 1.0),
                            backgroundColor: Colors.white.withValues(alpha: 0.25),
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.lightGreenAccent),
                            minHeight: 8,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Total Nilai Tagihan Terkirim:', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                              Text(_formatRupiah(d.totalTagihan), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, fontFamily: 'monospace')),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. KARTU RINCIAN DP, SISA BAYAR & SISA LEBIH UANG DI KIOS (LIVE SHEET!)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: d.isLebihBayar ? GojekColors.primary.withValues(alpha: 0.45) : Colors.red.shade200,
                        width: 1.3,
                      ),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 3)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.account_balance_wallet, color: GojekColors.primaryDark, size: 19),
                                SizedBox(width: 7),
                                Text(
                                  'Rincian DP & Keuangan Kios',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: d.isLebihBayar
                                    ? const Color(0xFFECFDF5)
                                    : d.isLunas
                                        ? GojekColors.primarySoft
                                        : const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                d.isLebihBayar
                                    ? 'LEBIH UANG DI KIOS'
                                    : d.isLunas
                                        ? 'LUNAS'
                                        : 'KURANG BAYAR',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: d.isLebihBayar || d.isLunas ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Baris Total Tagihan vs DP Disetor
                        _buildFinanceLine(
                          label: 'Total Tagihan Pupuk Terkirim (${d.totalTerkirimSak} Sak)',
                          value: _formatRupiah(d.totalTagihan),
                          valueColor: GojekColors.textPrimary,
                        ),
                        const SizedBox(height: 7),
                        _buildFinanceLine(
                          label: 'Total DP / Uang Dititipkan ke Kios',
                          value: _formatRupiah(d.dpDisetor),
                          valueColor: GojekColors.primaryDark,
                          bold: true,
                        ),

                        const SizedBox(height: 12),
                        Container(height: 1, color: GojekColors.divider),
                        const SizedBox(height: 12),

                        // 2 Box Highlight: Sisa Kekurangan Bayar vs Sisa Lebih Uang di Kios
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: d.kekuranganBayar > 0 ? const Color(0xFFFEF2F2) : GojekColors.background,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: d.kekuranganBayar > 0 ? const Color(0xFFFCA5A5) : GojekColors.border,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Sisa Kekurangan Bayar',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: d.kekuranganBayar > 0 ? const Color(0xFFB91C1C) : GojekColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      d.kekuranganBayar > 0 ? _formatRupiah(d.kekuranganBayar) : 'Rp 0 (Lunas)',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                        fontFamily: 'monospace',
                                        color: d.kekuranganBayar > 0 ? const Color(0xFFB91C1C) : GojekColors.primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: d.sisaLebihUangKios > 0 ? const Color(0xFFECFDF5) : GojekColors.background,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: d.sisaLebihUangKios > 0 ? const Color(0xFF6EE7B7) : GojekColors.border,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Sisa Lebih Uang di Kios',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: d.sisaLebihUangKios > 0 ? const Color(0xFF047857) : GojekColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatRupiah(d.sisaLebihUangKios),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                        fontFamily: 'monospace',
                                        color: d.sisaLebihUangKios > 0 ? const Color(0xFF047857) : GojekColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: GojekColors.background,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              _buildMiniFootnote(
                                'Nilai Sisa Belum Kirim (${d.totalSisaSak} Sak)',
                                _formatRupiah(d.nilaiBelumKirim),
                              ),
                              const SizedBox(height: 3),
                              _buildMiniFootnote(
                                'Estimasi Tagihan Penuh 100% (${d.totalAlokasiSak} Sak)',
                                _formatRupiah(d.estimasiTagihanPenuh),
                              ),
                              const SizedBox(height: 3),
                              _buildMiniFootnote(
                                d.estimasiSisaJikaPenuh > 0
                                    ? 'Perkiraan Tambahan Bayar Jika 100% Kirim'
                                    : 'Sisa Lebih Uang Jika 100% Kirim',
                                _formatRupiah(d.estimasiSisaJikaPenuh.abs()),
                                highlight: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 3. Tombol Unduh CSV & Salin WA
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GojekColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.file_download, size: 18),
                          label: const Text('Unduh Rekap CSV', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          onPressed: () => _unduhRekapCsv(d),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF25D366)),
                            foregroundColor: const Color(0xFF25D366),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          icon: const Icon(Icons.chat, size: 18),
                          label: const Text('Salin Ringkasan WA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          onPressed: () => _salinRingkasanWa(d),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 4. Rincian Komoditas Pengiriman Kios -> Gudang Poktan
                  const Text(
                    'Rincian Komoditas Pengiriman Kios → Poktan',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                  ),
                  const SizedBox(height: 12),

                  ...d.items.map((item) {
                    final style = _styleForItem(item);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: GojekColors.border),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(color: style.bg, borderRadius: BorderRadius.circular(10)),
                                child: Icon(style.icon, color: style.color, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item.jenis,
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: item.sisaSak == 0 ? GojekColors.primarySoft : GojekColors.orangeSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.statusDrop,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: item.sisaSak == 0 ? GojekColors.primaryDark : GojekColors.orange,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (item.persenTerkirim / 100).clamp(0.0, 1.0),
                              backgroundColor: style.bg,
                              valueColor: AlwaysStoppedAnimation<Color>(style.color),
                              minHeight: 7,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildMiniCol('Alokasi BPP', '${item.alokasiSak} Sak', GojekColors.textPrimary),
                              _buildMiniCol('Sudah Kirim', '${item.terkirimSak} Sak', GojekColors.primaryDark),
                              _buildMiniCol('Belum Kirim', '${item.sisaSak} Sak', Colors.red.shade700),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: GojekColors.background,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Harga Kios: ${_formatRupiah(item.harga)} / Sak',
                                  style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  'Subtotal: ${_formatRupiah(item.totalTagihan)}',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: GojekColors.textPrimary, fontFamily: 'monospace'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFinanceLine({
    required String label,
    required String value,
    required Color valueColor,
    bool bold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: GojekColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            fontFamily: 'monospace',
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildMiniFootnote(String label, String value, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              color: GojekColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 11,
            fontWeight: highlight ? FontWeight.w900 : FontWeight.w700,
            fontFamily: 'monospace',
            color: highlight ? GojekColors.primaryDark : GojekColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildMiniCol(String label, String value, Color valColor) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: GojekColors.textSecondary)),
        const SizedBox(height: 3),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: valColor)),
      ],
    );
  }
}
