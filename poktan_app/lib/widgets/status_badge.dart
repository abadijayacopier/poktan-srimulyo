import 'package:flutter/material.dart';

/// Warna lencana status persis seperti aplikasi web index.html (`alStatusColor`)
class StatusBadgeStyle {
  final Color bg;
  final Color fg;
  final Color border;

  const StatusBadgeStyle({required this.bg, required this.fg, required this.border});

  static StatusBadgeStyle forLabel(String label) {
    final x = label.toUpperCase();
    if (x.contains('SUDAH AMBIL') || x.contains('SDH AMBIL')) {
      return const StatusBadgeStyle(
        bg: Color(0xFFDBEAFE), // blue-100
        fg: Color(0xFF1E40AF), // blue-800
        border: Color(0xFFBFDBFE),
      );
    }
    if (x.contains('BELUM AMBIL')) {
      return const StatusBadgeStyle(
        bg: Color(0xFFFEE2E2), // red-100
        fg: Color(0xFF991B1B), // red-800
        border: Color(0xFFFECACA),
      );
    }
    if (x.contains('SUDAH MASUK USULAN')) {
      return const StatusBadgeStyle(
        bg: Color(0xFFEDE9FE), // violet-100
        fg: Color(0xFF5B21B6), // violet-800
        border: Color(0xFFDDD6FE),
      );
    }
    if (x.contains('PENGAJUAN')) {
      return const StatusBadgeStyle(
        bg: Color(0xFFFEF3C7), // amber-100
        fg: Color(0xFF92400E), // amber-800
        border: Color(0xFFFDE68A),
      );
    }
    if (x.contains('BELUM USULAN')) {
      return const StatusBadgeStyle(
        bg: Color(0xFFCCFBF1), // teal-100
        fg: Color(0xFF115E59), // teal-800
        border: Color(0xFF99F6E4),
      );
    }
    if (x.contains('SETOR KTP')) {
      if (x.contains('BELUM')) {
        return const StatusBadgeStyle(
          bg: Color(0xFFFFEDD5), // orange-100
          fg: Color(0xFF9A3412), // orange-800
          border: Color(0xFFFED7AA),
        );
      }
      return const StatusBadgeStyle(
        bg: Color(0xFFEDE9FE), // violet-100
        fg: Color(0xFF5B21B6), // violet-800
        border: Color(0xFFDDD6FE),
      );
    }
    if (x.contains('FOTO')) {
      return const StatusBadgeStyle(
        bg: Color(0xFFD1FAE5), // emerald-100
        fg: Color(0xFF065F46), // emerald-800
        border: Color(0xFFA7F3D0),
      );
    }
    if (x.contains('SURAT')) {
      return const StatusBadgeStyle(
        bg: Color(0xFFE0F2FE), // sky-100
        fg: Color(0xFF075985), // sky-800
        border: Color(0xFFBAE6FD),
      );
    }
    if (x.contains('SUDAH BAYAR')) {
      return const StatusBadgeStyle(
        bg: Color(0xFFDCFCE7), // green-100
        fg: Color(0xFF166534), // green-800
        border: Color(0xFFBBF7D0),
      );
    }
    return const StatusBadgeStyle(
      bg: Color(0xFFF1F5F9),
      fg: Color(0xFF334155),
      border: Color(0xFFE2E8F0),
    );
  }
}

/// Widget menampilkan 1 atau lebih chip status (hasil pecah koma, misal: SUDAH AMBIL + SETOR KTP)
class StatusChipsWrap extends StatelessWidget {
  final List<String> tags;
  final double fontSize;

  const StatusChipsWrap({
    super.key,
    required this.tags,
    this.fontSize = 10,
  });

  @override
  Widget build(BuildContext context) {
    final displayTags = tags.isEmpty ? ['BELUM ADA STATUS'] : tags;
    return Wrap(
      spacing: 5,
      runSpacing: 4,
      children: displayTags.map((tag) {
        final style = StatusBadgeStyle.forLabel(tag);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: style.bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: style.border, width: 0.8),
          ),
          child: Text(
            tag,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: style.fg,
            ),
          ),
        );
      }).toList(),
    );
  }
}
