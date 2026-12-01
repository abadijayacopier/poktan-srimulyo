import 'package:flutter/material.dart';
import '../constants/theme.dart';
import '../models/farmer.dart';
import 'status_badge.dart';

class FarmerCard extends StatefulWidget {
  final Farmer farmer;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final bool showSak;

  const FarmerCard({
    super.key,
    required this.farmer,
    required this.onTap,
    this.onEdit,
    this.showSak = true,
  });

  @override
  State<FarmerCard> createState() => _FarmerCardState();
}

class _FarmerCardState extends State<FarmerCard> {
  bool _showFullNik = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.farmer;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GojekColors.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: No / Row, Name, Quick Edit button
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (f.no.isNotEmpty || f.isNonErdkk)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        margin: const EdgeInsets.only(right: 8, top: 1),
                        decoration: BoxDecoration(
                          color: f.isNonErdkk ? GojekColors.blueSoft : GojekColors.background,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: f.isNonErdkk ? GojekColors.blue.withValues(alpha: 0.3) : GojekColors.border,
                          ),
                        ),
                        child: Text(
                          f.isNonErdkk ? 'Non' : '#${f.no}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: f.isNonErdkk ? GojekColors.blueDark : GojekColors.textSecondary,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.nama,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: GojekColors.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (f.nik.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _showFullNik = !_showFullNik;
                                });
                              },
                              child: Row(
                                children: [
                                  Text(
                                    _showFullNik ? f.nik : f.maskedNik,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontFamily: 'monospace',
                                      color: GojekColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    _showFullNik ? Icons.visibility_off : Icons.visibility,
                                    size: 13,
                                    color: GojekColors.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ] else if (f.isNonErdkk && f.lahan.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Blok: ${f.lahan}',
                              style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (widget.onEdit != null)
                      InkWell(
                        onTap: widget.onEdit,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: GojekColors.blueSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: GojekColors.blue.withValues(alpha: 0.3)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.edit_note, size: 15, color: GojekColors.blueDark),
                              SizedBox(width: 3),
                              Text(
                                'Edit',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.blueDark),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 8),

                // Multi-badge status (bisa tampil 2 atau lebih chip: misal SUDAH AMBIL + SETOR KTP)
                StatusChipsWrap(tags: f.statusTags, fontSize: 9.5),

                if (f.ket.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.sticky_note_2_outlined, size: 12, color: Colors.amber),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Ket: ${f.ket}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 10),
                Container(height: 1, color: GojekColors.divider),
                const SizedBox(height: 10),

                // Fertilizer Allocation Badges
                Row(
                  children: [
                    Expanded(
                      child: _buildFertilizerBadge(
                        title: 'Urea',
                        sak: '${f.ureaSakInt}',
                        kg: f.urea.isEmpty ? '-' : f.urea,
                        color: Colors.green.shade700,
                        bgColor: Colors.green.shade50,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildFertilizerBadge(
                        title: 'NPK',
                        sak: '${f.npkSakInt}',
                        kg: f.npk.isEmpty ? '-' : f.npk,
                        color: Colors.orange.shade800,
                        bgColor: Colors.orange.shade50,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildFertilizerBadge(
                        title: 'Organik',
                        sak: '${f.organikSakInt}',
                        kg: f.organik.isEmpty ? '-' : f.organik,
                        color: Colors.brown.shade700,
                        bgColor: Colors.brown.shade50,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // Bottom details: Lahan, Uang (HANYA jika terisi di sheet!), Detail Link
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.landscape, size: 14, color: GojekColors.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          f.effectiveLahan > 0
                              ? 'Lahan: ${f.effectiveLahan.toStringAsFixed(2)} Ha'
                              : (f.isNonErdkk && f.revisi.isNotEmpty ? 'Lahan: ${f.revisi} Ha' : 'Lahan: -'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: GojekColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    if (f.hasUang && widget.showSak)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: GojekColors.primarySoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          f.uang,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: GojekColors.primaryDark,
                          ),
                        ),
                      ),
                    const Row(
                      children: [
                        Text(
                          'Rincian',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: GojekColors.primary,
                          ),
                        ),
                        Icon(Icons.chevron_right, size: 16, color: GojekColors.primary),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFertilizerBadge({
    required String title,
    required String sak,
    required String kg,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.showSak
                ? (kg == '-' ? '$sak Sak' : '$sak Sak ($kg kg)')
                : (kg == '-' ? '-' : '$kg kg'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
