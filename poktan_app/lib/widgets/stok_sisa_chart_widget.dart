import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../constants/theme.dart';
import '../models/drop_stok_models.dart';

/// Grafik Stok Sisa Pupuk Subsidi (Live Google Sheets: LAPORAN_TARGET_SISA & REKAP_KLOTER_CETAK)
/// Ditempatkan di Halaman Beranda tepat di bawah Informasi & Pintasan Cepat
class StokSisaPupukChartWidget extends StatefulWidget {
  final StokSisaPupukData stokSisa;
  final DropGudangSummary dropGudang;
  final bool isAdmin;
  final VoidCallback? onTapDetail;
  final VoidCallback? onTapDrop;

  const StokSisaPupukChartWidget({
    super.key,
    required this.stokSisa,
    required this.dropGudang,
    this.isAdmin = true,
    this.onTapDetail,
    this.onTapDrop,
  });

  @override
  State<StokSisaPupukChartWidget> createState() => _StokSisaPupukChartWidgetState();
}

class _StokSisaPupukChartWidgetState extends State<StokSisaPupukChartWidget> {
  int _activeTab = 0; // 0: Stok Sisa Cadangan, 1: Drop Kios & Sisa Kirim

  String _formatRupiah(num value) {
    final isNeg = value < 0;
    final str = value.abs().toStringAsFixed(0);
    final buf = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buf.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) buf.write('.');
    }
    return '${isNeg ? '-' : ''}Rp ${buf.toString().split('').reversed.join()}';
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

  @override
  Widget build(BuildContext context) {
    final s = widget.stokSisa;
    final d = widget.dropGudang;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: GojekColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: GojekColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.bar_chart_rounded, color: GojekColors.primaryDark, size: 18),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Grafik Stok Sisa Pupuk',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                    ),
                    Text(
                      'Monitoring cadangan & sisa pengiriman kios',
                      style: TextStyle(fontSize: 10.5, color: GojekColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: (s.isLive || d.isLive) ? GojekColors.primarySoft : Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: (s.isLive || d.isLive) ? GojekColors.primary.withValues(alpha: 0.3) : Colors.amber.shade300,
                  ),
                ),
                child: Text(
                  (s.isLive || d.isLive) ? '● Live Sheet' : '● Snapshot',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: (s.isLive || d.isLive) ? GojekColors.primaryDark : Colors.amber.shade900,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Tab Selector
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: GojekColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GojekColors.border),
            ),
            child: Row(
              children: [
                _buildTabBtn(0, widget.isAdmin ? 'Stok Sisa (${s.totalFinalSisaSak} Sak)' : 'Stok Sisa (${_formatNumber(s.totalFinalSisaKg)} kg)'),
                _buildTabBtn(1, widget.isAdmin ? 'Drop Kios (${d.totalSisaSak} Belum)' : 'Drop & DP Kios'),
              ],
            ),
          ),

          const SizedBox(height: 14),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: _activeTab == 0 ? _buildStokSisaBars(s) : _buildDropKiosBars(d),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBtn(int index, String label) {
    final active = _activeTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 7.5),
          decoration: BoxDecoration(
            color: active ? GojekColors.primaryDark : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : GojekColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  /// Tab 0: Grafik Batang Bertumpuk (Stacked Vertical Bars) Stok Sisa Pupuk
  /// Komponen A (Sisa Pengajuan PPL) + Komponen B (Sisa Hasil Pembagian) = Stok Sisa Akhir
  Widget _buildStokSisaBars(StokSisaPupukData s) {
    final maxVal = math.max(
      1,
      math.max(s.finalSisaUrea, math.max(s.finalSisaNpk, s.finalSisaOrganik)),
    );

    final items = [
      (
        label: 'Urea',
        sub: '50 kg/sak',
        total: s.finalSisaUrea,
        compA: s.sisaPplUrea,
        compB: s.sisaBagiUrea,
        kg: s.finalSisaUreaKg,
        colorTop: const Color(0xFF059669),
        colorBottom: const Color(0xFF34D399),
        bg: const Color(0xFFECFDF5),
      ),
      (
        label: 'NPK Phonska',
        sub: '50 kg/sak',
        total: s.finalSisaNpk,
        compA: s.sisaPplNpk,
        compB: s.sisaBagiNpk,
        kg: s.finalSisaNpkKg,
        colorTop: const Color(0xFFEA580C),
        colorBottom: const Color(0xFFFB923C),
        bg: const Color(0xFFFFF7ED),
      ),
      (
        label: 'Organik',
        sub: '40 kg/sak',
        total: s.finalSisaOrganik,
        compA: s.sisaPplOrganik,
        compB: s.sisaBagiOrganik,
        kg: s.finalSisaOrganikKg,
        colorTop: const Color(0xFF78350F),
        colorBottom: const Color(0xFFB45309),
        bg: const Color(0xFFFEF3C7),
      ),
    ];

    return Column(
      key: const ValueKey('stok_sisa_tab'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Ringkasan Hero Mini
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF064E3B), Color(0xFF047857)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TOTAL STOK SISA PUPUK',
                      style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white70, letterSpacing: 0.4),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.isAdmin ? '${s.totalFinalSisaSak} SAK  (${_formatNumber(s.totalFinalSisaKg)} kg)' : '${_formatNumber(s.totalFinalSisaKg)} kg',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Est. Nilai HET', style: TextStyle(fontSize: 8.5, color: Colors.white70)),
                    Text(
                      _formatRupiah(s.estimasiNilaiRp),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.lightGreenAccent),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3 Vertical Stacked Bars
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: items.map((item) {
              final totalRatio = (item.total / maxVal).clamp(0.0, 1.0);
              final ratioA = item.total > 0 ? (item.compA / item.total) : 0.0;
              const double maxBarHeight = 86.0;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        widget.isAdmin ? '${item.total} Sak' : '${_formatNumber(item.kg)} kg',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: item.colorTop),
                      ),
                      Text(
                        '${_formatNumber(item.kg)} kg',
                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: GojekColors.textMuted),
                      ),
                      const SizedBox(height: 5),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: totalRatio),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        builder: (ctx, animVal, _) {
                          final fullH = math.max(12.0, animVal * maxBarHeight);
                          final hA = fullH * ratioA;
                          final hB = fullH - hA;
                          return Container(
                            width: 44,
                            height: fullH,
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                              boxShadow: [
                                BoxShadow(
                                  color: item.colorTop.withValues(alpha: 0.2),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                if (hB > 0)
                                  Container(
                                    height: hB,
                                    color: item.colorBottom,
                                  ),
                                if (hA > 0)
                                  Container(
                                    height: hA,
                                    color: item.colorTop,
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                      ),
                      Text(
                        'A:${item.compA} + B:${item.compB}',
                        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: GojekColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 12),

        // Legend + Detail Link
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: GojekColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.isAdmin ? 'A: Sisa PPL (${s.totalSisaPplSak}) · B: Sisa Bagi (${s.totalSisaBagiSak})' : 'A: Sisa PPL · B: Sisa Bagi',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: GojekColors.textSecondary),
                ),
              ),
              if (widget.onTapDetail != null) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onTapDetail,
                  child: const Text(
                    'Rincian →',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Tab 1: Grafik Pengiriman Kios vs Sisa Belum Kirim + Ringkasan DP & Lebih/Kurang Bayar
  Widget _buildDropKiosBars(DropGudangSummary d) {
    return Column(
      key: const ValueKey('drop_kios_tab'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...d.items.map((item) {
          final Color barColor = item.shortJenis.toLowerCase().contains('urea')
              ? const Color(0xFF059669)
              : item.shortJenis.toLowerCase().contains('npk')
                  ? const Color(0xFFEA580C)
                  : const Color(0xFF78350F);
          final ratio = item.alokasiSak > 0 ? (item.terkirimSak / item.alokasiSak).clamp(0.0, 1.0) : 0.0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.shortJenis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                    ),
                    Text(
                      'Terkirim ${item.terkirimSak}/${item.alokasiSak} Sak · Sisa ${item.sisaSak}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: barColor),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 11,
                    child: Stack(
                      children: [
                        Container(color: Colors.amber.shade100),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: ratio),
                          duration: const Duration(milliseconds: 650),
                          curve: Curves.easeOutCubic,
                          builder: (ctx, val, _) => FractionallySizedBox(
                            widthFactor: val,
                            child: Container(
                              decoration: BoxDecoration(
                                color: barColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }),

        // Mini Banner DP & Sisa Lebih / Kurang Bayar Kios
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: d.isLebihBayar ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: d.isLebihBayar ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DP Kios: ${_formatRupiah(d.dpDisetor)}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      d.isLebihBayar
                          ? 'Sisa Lebih Uang di Kios: ${_formatRupiah(d.sisaLebihUangKios)}'
                          : 'Sisa Kurang Bayar Kios: ${_formatRupiah(d.kekuranganBayar)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: d.isLebihBayar ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onTapDrop != null) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onTapDrop,
                  child: const Text(
                    'GoDrop →',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: GojekColors.primaryDark),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
