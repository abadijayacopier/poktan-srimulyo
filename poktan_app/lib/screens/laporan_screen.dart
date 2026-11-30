import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../models/farmer.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../services/pdf_service.dart';
import '../services/update_service.dart';

class LaporanScreen extends StatefulWidget {
  const LaporanScreen({super.key});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();

  String _filterStatus = 'SEMUA';
  String _filterKloter = 'SEMUA';
  final TextEditingController _searchController = TextEditingController();

  void _unduhLaporanPdf() async {
    final list = _filteredList;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada data petani pada filter saat ini.'), backgroundColor: Colors.orange),
      );
      return;
    }

    try {
      final file = await PdfService.generateLaporanPdf(
        farmers: list,
        filterStatus: _filterStatus,
        filterKloter: _filterKloter,
        showSak: _authService.isAdmin,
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
                  Text('Laporan PDF Resmi Siap', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Dokumen resmi dengan KOP dan tanda tangan telah disimpan di:\n${file.path}',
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
                    final messenger = ScaffoldMessenger.of(context);
                    Navigator.pop(ctx);
                    final opened = await UpdateService.openPdfFile(file.path);
                    if (!opened && mounted) {
                      Clipboard.setData(ClipboardData(text: file.path));
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Lokasi berkas PDF disalin ke papan klip!'), backgroundColor: GojekColors.primaryDark),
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

  List<Farmer> get _filteredList {
    final farmers = _dataService.farmers;
    final query = _searchController.text.trim().toLowerCase();

    return farmers.where((f) {
      if (query.isNotEmpty) {
        final matches = f.nama.toLowerCase().contains(query) || f.nik.contains(query);
        if (!matches) return false;
      }

      // Filter Status
      if (_filterStatus == 'SUDAH' && !f.isSudahAmbil) return false;
      if (_filterStatus == 'BELUM' && !f.isBelumAmbil) return false;
      if (_filterStatus == 'KTP' && !f.hasSetorKtp) return false;
      if (_filterStatus == 'KUASA' && !f.hasSuratKuasa) return false;

      // Filter Kloter (berdasarkan data live REKAP_KLOTER_CETAK)
      if (_filterKloter != 'SEMUA') {
        final realKloter = _dataService.getKloterStatusForNik(f.nik).trim().toUpperCase();
        if (realKloter != _filterKloter.toUpperCase()) return false;
      }

      return true;
    }).toList();
  }

  void _salinLaporan() {
    final list = _filteredList;
    final showSak = _authService.isAdmin;
    int totalUreaSak = 0;
    int totalNpkSak = 0;
    int totalOrgSak = 0;
    int totalUreaKg = 0;
    int totalNpkKg = 0;
    int totalOrgKg = 0;
    double totalHa = 0.0;

    for (final f in list) {
      totalUreaSak += f.ureaSakInt;
      totalNpkSak += f.npkSakInt;
      totalOrgSak += f.organikSakInt;
      totalUreaKg += f.ureaKgInt;
      totalNpkKg += f.npkKgInt;
      totalOrgKg += f.organikKgInt;
      totalHa += f.effectiveLahan;
    }

    final rekapLines = showSak
        ? '''• Urea (50kg)   : $totalUreaSak Sak ($totalUreaKg kg)
• NPK Phonska   : $totalNpkSak Sak ($totalNpkKg kg)
• Petroganik    : $totalOrgSak Sak ($totalOrgKg kg)
• Total Seluruh : ${totalUreaSak + totalNpkSak + totalOrgSak} Sak'''
        : '''• Urea (50kg)   : $totalUreaKg kg
• NPK Phonska   : $totalNpkKg kg
• Petroganik    : $totalOrgKg kg
• Total Seluruh : ${totalUreaKg + totalNpkKg + totalOrgKg} kg''';

    final text = '''*LAPORAN RESMI PENYALURAN PUPUK BERSUBSIDI*
*POKTAN "SRI MULYO" DESA KEDIREN - MT3 2026*
===========================================
Filter Status   : $_filterStatus
Filter Kloter   : $_filterKloter
Jumlah Petani   : ${list.length} Petani
Total Luas Lahan: ${totalHa.toStringAsFixed(2)} Ha
-------------------------------------------
REKAPITULASI REALISASI PUPUK:
$rekapLines
===========================================
Laporan dibuat otomatis via Sistem Mobile Poktan Sri Mulyo
Kecamatan Lembeyan, Kabupaten Magetan''';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ringkasan laporan resmi berhasil disalin! Siap dikirim ke WhatsApp pengurus.'),
        backgroundColor: GojekColors.primaryDark,
      ),
    );
  }

  Future<void> _unduhRekapLaporanCsv() async {
    final list = _filteredList;
    final showSak = _authService.isAdmin;
    final buffer = StringBuffer();
    buffer.writeln(
      showSak
          ? 'No,NIK,Nama Petani,Luas Lahan (Ha),Urea (Sak),NPK Phonska (Sak),Petroganik (Sak),Total Alokasi (Sak),Status Kios,Alamat'
          : 'No,NIK,Nama Petani,Luas Lahan (Ha),Urea (Kg),NPK Phonska (Kg),Petroganik (Kg),Total Alokasi (Kg),Status Kios,Alamat',
    );

    int totalUrea = 0;
    int totalNpk = 0;
    int totalOrg = 0;
    double totalHa = 0.0;

    for (final f in list) {
      final u = showSak ? f.ureaSakInt : f.ureaKgInt;
      final n = showSak ? f.npkSakInt : f.npkKgInt;
      final o = showSak ? f.organikSakInt : f.organikKgInt;
      totalUrea += u;
      totalNpk += n;
      totalOrg += o;
      totalHa += f.effectiveLahan;

      buffer.writeln('${f.no},"${f.nik}","${f.nama}",${f.effectiveLahan},$u,$n,$o,${u + n + o},"${f.status}","${f.alamat}"');
    }
    buffer.writeln('"TOTAL",-,"Total Keseluruhan",${totalHa.toStringAsFixed(2)},$totalUrea,$totalNpk,$totalOrg,${totalUrea + totalNpk + totalOrg},"-","-"');

    final csvContent = buffer.toString();
    String savedLocation = '';

    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        final file = File('${downloadDir.path}/rekap_laporan_poktan_srimulyo.csv');
        await file.writeAsString(csvContent);
        savedLocation = file.path;
      } else {
        final internalDir = Directory('/data/data/com.example.poktan_srimulyo/files');
        if (!await internalDir.exists()) {
          await internalDir.create(recursive: true);
        }
        final file = File('${internalDir.path}/rekap_laporan_poktan_srimulyo.csv');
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
                Text('Rekap Laporan CSV Siap Diunduh', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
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
                      content: Text('Data CSV Laporan berhasil disalin! Siap dibuka di Excel / Spreadsheet.'),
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
                  _salinLaporan();
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredList;
    final showSak = _authService.isAdmin;

    int totalUrea = 0;
    int totalNpk = 0;
    int totalOrg = 0;
    double totalHa = 0.0;

    for (final f in list) {
      totalUrea += showSak ? f.ureaSakInt : f.ureaKgInt;
      totalNpk += showSak ? f.npkSakInt : f.npkKgInt;
      totalOrg += showSak ? f.organikSakInt : f.organikKgInt;
      totalHa += f.effectiveLahan;
    }
    final unit = showSak ? 'Sak' : 'kg';

    return Scaffold(
      backgroundColor: GojekColors.background,
      appBar: AppBar(
        title: const Text('GoLaporan · Dokumen Laporan Resmi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf, color: GojekColors.primary),
            tooltip: 'Unduh Laporan PDF Resmi',
            onPressed: _unduhLaporanPdf,
          ),
        ],
      ),
      body: Column(
        children: [
          // Header Filter Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              children: [
                // Search Input
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari nama atau NIK di laporan...',
                    prefixIcon: const Icon(Icons.search, color: GojekColors.primary, size: 20),
                    filled: true,
                    fillColor: GojekColors.background,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),

                // Filters Row
                Row(
                  children: [
                    // Status Filter
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _filterStatus,
                        decoration: InputDecoration(
                          labelText: 'Status Kios',
                          filled: true,
                          fillColor: GojekColors.background,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: GojekColors.border)),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'SEMUA', child: Text('Semua Status', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'SUDAH', child: Text('Sudah Ambil', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'BELUM', child: Text('Belum Ambil', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'KTP', child: Text('Setor KTP', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'KUASA', child: Text('Surat Kuasa', style: TextStyle(fontSize: 12))),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _filterStatus = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Kloter Filter
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _filterKloter,
                        decoration: InputDecoration(
                          labelText: 'Kloter',
                          filled: true,
                          fillColor: GojekColors.background,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: GojekColors.border)),
                        ),
                        items: [
                          const DropdownMenuItem(value: 'SEMUA', child: Text('Semua Kloter', style: TextStyle(fontSize: 12))),
                          ...List.generate(10, (i) => DropdownMenuItem(value: 'Kloter ${i + 1}', child: Text('Kloter ${i + 1}', style: const TextStyle(fontSize: 12)))),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _filterKloter = v);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Ringkasan Statistik Laporan Card
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: GojekColors.border),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Hasil Filter: ${list.length} Petani Terpilih', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
                    Text('Lahan: ${totalHa.toStringAsFixed(2)} Ha', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.primaryDark)),
                  ],
                ),
                const SizedBox(height: 10),
                Container(height: 1, color: GojekColors.divider),
                const SizedBox(height: 10),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatCol('Urea', '$totalUrea $unit', Colors.green),
                    _buildStatCol('NPK', '$totalNpk $unit', Colors.orange),
                    _buildStatCol('Organik', '$totalOrg $unit', Colors.brown),
                    _buildStatCol(showSak ? 'Total Sak' : 'Total Kg', '${totalUrea + totalNpk + totalOrg} $unit', GojekColors.primaryDark),
                  ],
                ),

                const SizedBox(height: 12),

                // Button Unduh PDF Resmi, Rekap CSV, dan Salin Laporan WA
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: SizedBox(
                        height: 38,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GojekColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.picture_as_pdf, size: 16),
                          label: const Text('Unduh PDF Resmi', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                          onPressed: _unduhLaporanPdf,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 4,
                      child: SizedBox(
                        height: 38,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: GojekColors.primary),
                            foregroundColor: GojekColors.primary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.file_download, size: 15),
                          label: const Text('Rekap CSV', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                          onPressed: _unduhRekapLaporanCsv,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 4,
                      child: SizedBox(
                        height: 38,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF25D366)),
                            foregroundColor: const Color(0xFF25D366),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.chat, size: 15),
                          label: const Text('Format WA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                          onPressed: _salinLaporan,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Daftar Petani Terfilter
          Expanded(
            child: list.isEmpty
                ? const Center(child: Text('Tidak ada data petani yang sesuai filter', style: TextStyle(color: GojekColors.textSecondary)))
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final f = list[i];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: GojekColors.border),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: GojekColors.primarySoft,
                              radius: 18,
                              child: Text(f.no, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.primaryDark)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(f.nama, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: GojekColors.textPrimary)),
                                  Text('NIK: ${f.maskedNik} • Lahan: ${f.effectiveLahan} Ha', style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
                                  const SizedBox(height: 2),
                                  Text(
                                    showSak
                                        ? 'Alokasi: ${f.ureaSakInt} Urea • ${f.npkSakInt} NPK • ${f.organikSakInt} Org (${f.totalSak} Sak)'
                                        : 'Alokasi: ${f.ureaKgInt} kg Urea • ${f.npkKgInt} kg NPK • ${f.organikKgInt} kg Org',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.primaryDark),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: f.isSudahAmbil ? GojekColors.primarySoft : GojekColors.orangeSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                f.isSudahAmbil ? 'SUDAH' : 'BELUM',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: f.isSudahAmbil ? GojekColors.primaryDark : GojekColors.orange,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCol(String label, String val, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: GojekColors.textSecondary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(val, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }
}
