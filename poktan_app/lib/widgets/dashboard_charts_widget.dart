import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../constants/theme.dart';
import '../models/kloter.dart';

/// Widget Grafik Analitik Interaktif di Halaman Utama:
/// Tab 1: Ring / Donut Realisasi Penebusan e-RDKK
/// Tab 2: Grafik Batang Komparasi Alokasi vs Realisasi Pupuk (Urea, NPK, Organik)
/// Tab 3: Grafik Kapasitas Kloter 1 s/d 10
class DashboardChartsWidget extends StatefulWidget {
  final Map<String, dynamic> stats;
  final List<KloterGroup> kloters;
  final bool showSakTab;
  final VoidCallback? onTapDistribusi;
  final VoidCallback? onTapKloter;

  const DashboardChartsWidget({
    super.key,
    required this.stats,
    required this.kloters,
    this.showSakTab = true,
    this.onTapDistribusi,
    this.onTapKloter,
  });

  @override
  State<DashboardChartsWidget> createState() => _DashboardChartsWidgetState();
}

class _DashboardChartsWidgetState extends State<DashboardChartsWidget> {
  int _activeTab = 0; // 0: Realisasi, 1: Pupuk Sak (Admin only), 2: Kloter 1-10

  @override
  Widget build(BuildContext context) {
    final effectiveTab = (!widget.showSakTab && _activeTab == 1) ? 0 : _activeTab;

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
          // Header + Tab Switcher
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.insights, color: GojekColors.primaryDark, size: 20),
                  SizedBox(width: 6),
                  Text(
                    'Analitik Live Poktan',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: GojekColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'MT3 2026',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Pill Tab Switcher
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: GojekColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GojekColors.border),
            ),
            child: Row(
              children: [
                _buildTabPill(0, 'Realisasi', effectiveTab),
                if (widget.showSakTab) _buildTabPill(1, 'Pupuk (Sak)', effectiveTab),
                _buildTabPill(2, 'Kloter 1–10', effectiveTab),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Konten Grafik Terpilih
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: effectiveTab == 0
                ? _buildRealisasiDonutView()
                : effectiveTab == 1
                    ? _buildPupukBarView()
                    : _buildKloterBarView(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPill(int idx, String label, int activeTab) {
    final active = activeTab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = idx),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: active ? GojekColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: GojekColors.primary.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w900 : FontWeight.w600,
              color: active ? Colors.white : GojekColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // GRAFIK 1: DONUT / RING PROGRES REALISASI e-RDKK
  // =========================================================================
  Widget _buildRealisasiDonutView() {
    final total = (widget.stats['total'] as int?) ?? 0;
    final sudah = (widget.stats['sudah'] as int?) ?? 0;
    final belum = (widget.stats['belum'] as int?) ?? 0;
    final setorKtp = (widget.stats['setorKtp'] as int?) ?? 0;
    final belumKtp = (widget.stats['belumSetorKtp'] as int?) ?? 0;
    final fotoKios = (widget.stats['fotoKios'] as int?) ?? 0;
    final persen = (widget.stats['persen'] as double?) ?? 0.0;

    return Column(
      key: const ValueKey('tab_realisasi'),
      children: [
        Row(
          children: [
            // Animated Donut Chart
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (persen / 100).clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, val, _) {
                return SizedBox(
                  width: 122,
                  height: 122,
                  child: CustomPaint(
                    painter: _DonutRingPainter(
                      progress: val,
                      primaryColor: const Color(0xFF00AA13),
                      secondaryColor: const Color(0xFFFF6B00),
                      trackColor: const Color(0xFFF1F5F9),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${(val * 100).toStringAsFixed(1)}%',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: GojekColors.textPrimary,
                            ),
                          ),
                          const Text(
                            'Terealisasi',
                            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: GojekColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(width: 16),
            // Legenda Detail
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLegendRow(const Color(0xFF00AA13), 'Sudah Ambil', '$sudah Petani'),
                  const SizedBox(height: 6),
                  _buildLegendRow(const Color(0xFFFF6B00), 'Belum Ambil', '$belum Petani'),
                  const SizedBox(height: 6),
                  _buildLegendRow(const Color(0xFF7C3AED), 'Setor KTP', '$setorKtp Petani'),
                  const SizedBox(height: 6),
                  _buildLegendRow(const Color(0xFFE11D48), 'Belum Setor KTP', '$belumKtp Petani'),
                  const SizedBox(height: 6),
                  _buildLegendRow(const Color(0xFF0284C7), 'Foto di Kios', '$fotoKios Petani'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: GojekColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Petani e-RDKK: $total Orang',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
              ),
              if (widget.onTapDistribusi != null)
                GestureDetector(
                  onTap: widget.onTapDistribusi,
                  child: const Text(
                    'Buka GoTani →',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegendRow(Color color, String label, String value) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(label, style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, fontWeight: FontWeight.w600)),
        ),
        Text(value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
      ],
    );
  }

  // =========================================================================
  // GRAFIK 2: BAR CHART REALISASI VS ALOKASI 3 PUPUK (SAK)
  // =========================================================================
  Widget _buildPupukBarView() {
    final uReal = (widget.stats['sakUrea'] as int?) ?? 0;
    final nReal = (widget.stats['sakNpk'] as int?) ?? 0;
    final oReal = (widget.stats['sakOrganik'] as int?) ?? 0;

    final uAlloc = math.max((widget.stats['allocUrea'] as int?) ?? 1, 1);
    final nAlloc = math.max((widget.stats['allocNpk'] as int?) ?? 1, 1);
    final oAlloc = math.max((widget.stats['allocOrganik'] as int?) ?? 1, 1);

    return Column(
      key: const ValueKey('tab_pupuk'),
      children: [
        _buildFertilizerProgressBar(
          label: 'UREA (50 kg)',
          realisasi: uReal,
          alokasi: uAlloc,
          startColor: const Color(0xFF059669),
          endColor: const Color(0xFF10B981),
        ),
        const SizedBox(height: 12),
        _buildFertilizerProgressBar(
          label: 'NPK PHONSKA (50 kg)',
          realisasi: nReal,
          alokasi: nAlloc,
          startColor: const Color(0xFFEA580C),
          endColor: const Color(0xFFF59E0B),
        ),
        const SizedBox(height: 12),
        _buildFertilizerProgressBar(
          label: 'ORGANIK (40 kg)',
          realisasi: oReal,
          alokasi: oAlloc,
          startColor: const Color(0xFF78350F),
          endColor: const Color(0xFFB45309),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: GojekColors.primarySoft.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total Pupuk Sudah Ditebus', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.primaryDark)),
              Text(
                '${uReal + nReal + oReal} / ${uAlloc + nAlloc + oAlloc} Sak',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: GojekColors.primaryDark),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFertilizerProgressBar({
    required String label,
    required int realisasi,
    required int alokasi,
    required Color startColor,
    required Color endColor,
  }) {
    final pct = (realisasi / alokasi).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: GojekColors.textPrimary)),
            Text(
              '$realisasi / $alokasi Sak (${(pct * 100).toStringAsFixed(0)}%)',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: startColor),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: pct),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (ctx, val, _) {
            return Container(
              height: 14,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: val,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [startColor, endColor]),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // =========================================================================
  // GRAFIK 3: BAR CHART KAPASITAS KLOTER 1 S/D 10 (MAX 20 PETANI)
  // =========================================================================
  Widget _buildKloterBarView() {
    final kloters = widget.kloters;
    final totalDalamKloter = kloters.fold<int>(0, (acc, k) => acc + k.totalPetani);

    return Column(
      key: const ValueKey('tab_kloter'),
      children: [
        SizedBox(
          height: 126,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: kloters.map((k) {
              final count = k.totalPetani;
              final ratio = (count / 20.0).clamp(0.0, 1.0);
              final barColor = count == 0
                  ? Colors.grey.shade300
                  : count >= 20
                      ? const Color(0xFF00AA13)
                      : const Color(0xFF0081A0);

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: count == 0 ? GojekColors.textMuted : barColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: ratio),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        builder: (ctx, val, _) {
                          return Container(
                            height: math.max(6, val * 84),
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'K${k.nomor}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: GojekColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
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
                  'Total Masuk Kloter: $totalDalamKloter Petani (Max 20/kloter)',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                ),
              ),
              if (widget.onTapKloter != null) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onTapKloter,
                  child: const Text(
                    'Kelola →',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.blueDark),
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

class _DonutRingPainter extends CustomPainter {
  final double progress;
  final Color primaryColor;
  final Color secondaryColor;
  final Color trackColor;

  _DonutRingPainter({
    required this.progress,
    required this.primaryColor,
    required this.secondaryColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 14.0;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Background track (Belum Ambil)
    final trackPaint = Paint()
      ..color = secondaryColor.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    // Active arc (Sudah Ambil)
    final sweepAngle = 2 * math.pi * progress;
    final activePaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 1.5 * math.pi,
        colors: [primaryColor, const Color(0xFF10B981)],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    if (sweepAngle > 0) {
      canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, activePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutRingPainter oldDelegate) => oldDelegate.progress != progress;
}
