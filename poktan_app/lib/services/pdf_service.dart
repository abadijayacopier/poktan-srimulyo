import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/buku_kas_models.dart';
import '../models/drop_stok_models.dart';
import '../models/farmer.dart';
import '../models/kloter.dart';
import '../models/penggarap.dart';

class KiosCategoryRecap {
  final int orang;
  final int ureaSak;
  final int npkSak;
  final int organikSak;
  final int ureaKg;
  final int npkKg;
  final int organikKg;
  final String note;

  const KiosCategoryRecap({
    required this.orang,
    required this.ureaSak,
    required this.npkSak,
    required this.organikSak,
    required this.ureaKg,
    required this.npkKg,
    required this.organikKg,
    this.note = '',
  });

  int get totalSak => ureaSak + npkSak + organikSak;
  int get totalKg => ureaKg + npkKg + organikKg;
}

class PdfService {
  /// Helper baris Key : Value dengan titik dua (:) rata vertikal presisi (tidak bergeser pada font proporsional)
  static pw.Widget _pdfColonRow(
    String label,
    String value, {
    double labelWidth = 82,
    double fontSize = 8.8,
    bool boldLabel = false,
    bool boldValue = false,
    PdfColor? labelColor,
    PdfColor? valueColor,
    pw.Widget? trailing,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: labelWidth,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: fontSize,
                fontWeight: boldLabel ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: labelColor ?? PdfColors.grey800,
              ),
            ),
          ),
          pw.SizedBox(
            width: 8,
            child: pw.Text(
              ':',
              style: pw.TextStyle(
                fontSize: fontSize,
                fontWeight: pw.FontWeight.bold,
                color: labelColor ?? PdfColors.grey800,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: fontSize,
                fontWeight: boldValue ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: valueColor ?? PdfColors.black,
              ),
            ),
          ),
          if (trailing != null) ...[
            pw.SizedBox(width: 8),
            trailing,
          ],
        ],
      ),
    );
  }

  /// Ekspor Laporan Penyaluran Pupuk ke berkas PDF
  static Future<File> generateLaporanPdf({
    required List<Farmer> farmers,
    required String filterStatus,
    required String filterKloter,
    bool showSak = true,
  }) async {
    final pdf = pw.Document();

    int totalUreaSak = 0;
    int totalNpkSak = 0;
    int totalOrgSak = 0;
    int totalUreaKg = 0;
    int totalNpkKg = 0;
    int totalOrgKg = 0;
    double totalHa = 0.0;

    for (final f in farmers) {
      totalUreaSak += f.ureaSakInt;
      totalNpkSak += f.npkSakInt;
      totalOrgSak += f.organikSakInt;
      totalUreaKg += f.ureaKgInt;
      totalNpkKg += f.npkKgInt;
      totalOrgKg += f.organikKgInt;
      totalHa += f.effectiveLahan;
    }

    final now = DateTime.now();
    final tglCetak = '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        header: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                'KELOMPOK TANI "SRI MULYO"',
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'DESA KEDIREN, KECAMATAN LEMBEYAN, KABUPATEN MAGETAN',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
              ),
              pw.SizedBox(height: 1),
              pw.Text(
                'Sekretariat: Dsn. Selungguh RT 006 RW 001 Ds. Kediren, Kec. Lembeyan, Magetan - Jawa Timur 63383',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
              pw.SizedBox(height: 6),
              pw.Container(height: 2, color: PdfColors.green800),
              pw.SizedBox(height: 1),
              pw.Container(height: 0.5, color: PdfColors.green800),
              pw.SizedBox(height: 12),
              pw.Text(
                'LAPORAN RESMI REALISASI PENYALURAN PUPUK BERSUBSIDI',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
              ),
              pw.Text(
                'PROGRAM e-RDKK MT3 TAHUN 2026',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.green800),
              ),
              pw.SizedBox(height: 8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Filter Status: $filterStatus | Kloter: $filterKloter', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                  pw.Text('Tanggal Cetak: $tglCetak', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                ],
              ),
              pw.SizedBox(height: 8),
            ],
          );
        },
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 10),
            child: pw.Text(
              'Halaman ${context.pageNumber} dari ${context.pagesCount} · Sistem Mobile Poktan Sri Mulyo (Developer: Supriyanto Abadi Jaya)',
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey500),
            ),
          );
        },
        build: (pw.Context context) => [
          // Tabel Data Petani A4 Landscape (Proporsional & Anti-Potong)
          pw.TableHelper.fromTextArray(
            headers: showSak
                ? [
                    'No',
                    'NIK',
                    'Nama Petani',
                    'TTL',
                    'Ibu Kandung',
                    'Alamat',
                    'Status Kios',
                    'Urea',
                    'NPK',
                    'Org',
                    'Tot Sak',
                    'Tagihan',
                  ]
                : [
                    'No',
                    'NIK',
                    'Nama Petani',
                    'TTL',
                    'Ibu Kandung',
                    'Alamat',
                    'Status Kios',
                    'Urea (Kg)',
                    'NPK (Kg)',
                    'Org (Kg)',
                    'Tot Kg',
                  ],
            columnWidths: showSak
                ? const {
                    0: pw.FlexColumnWidth(0.5),
                    1: pw.FlexColumnWidth(1.55),
                    2: pw.FlexColumnWidth(1.65),
                    3: pw.FlexColumnWidth(1.35),
                    4: pw.FlexColumnWidth(1.2),
                    5: pw.FlexColumnWidth(1.7),
                    6: pw.FlexColumnWidth(1.8),
                    7: pw.FlexColumnWidth(0.55),
                    8: pw.FlexColumnWidth(0.55),
                    9: pw.FlexColumnWidth(0.55),
                    10: pw.FlexColumnWidth(0.7),
                    11: pw.FlexColumnWidth(1.1),
                  }
                : const {
                    0: pw.FlexColumnWidth(0.5),
                    1: pw.FlexColumnWidth(1.6),
                    2: pw.FlexColumnWidth(1.75),
                    3: pw.FlexColumnWidth(1.4),
                    4: pw.FlexColumnWidth(1.25),
                    5: pw.FlexColumnWidth(1.8),
                    6: pw.FlexColumnWidth(1.9),
                    7: pw.FlexColumnWidth(0.75),
                    8: pw.FlexColumnWidth(0.75),
                    9: pw.FlexColumnWidth(0.75),
                    10: pw.FlexColumnWidth(0.8),
                  },
            data: List.generate(farmers.length, (idx) {
              final f = farmers[idx];
              final ttl = [f.tempatLahir, f.tanggalLahir].where((e) => e.trim().isNotEmpty).join(', ');
              final namaDisplay = f.isNonErdkk ? '${f.nama} (Non-eRDKK)' : f.nama;
              final statusDisplay = f.status.isNotEmpty ? f.status : (f.isSudahAmbil ? 'SUDAH AMBIL' : 'BELUM AMBIL');
              if (showSak) {
                final u = f.ureaSakInt;
                final n = f.npkSakInt;
                final o = f.organikSakInt;
                return [
                  '${idx + 1}',
                  f.nik.isNotEmpty ? f.nik : '-',
                  namaDisplay,
                  ttl.isNotEmpty ? ttl : '-',
                  f.ibuKandung.isNotEmpty ? f.ibuKandung.toUpperCase() : '-',
                  f.displayAlamat,
                  statusDisplay,
                  '$u',
                  '$n',
                  '$o',
                  '${u + n + o}',
                  f.hasUang ? f.uang : '-',
                ];
              } else {
                final u = f.ureaKgInt;
                final n = f.npkKgInt;
                final o = f.organikKgInt;
                return [
                  '${idx + 1}',
                  f.maskedNik,
                  namaDisplay,
                  ttl.isNotEmpty ? ttl : '-',
                  f.ibuKandung.isNotEmpty ? f.ibuKandung.toUpperCase() : '-',
                  f.displayAlamat,
                  statusDisplay,
                  '$u',
                  '$n',
                  '$o',
                  '${u + n + o}',
                ];
              }
            }),
            headerStyle: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.green800),
            cellStyle: const pw.TextStyle(fontSize: 6.8),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
            cellAlignment: pw.Alignment.centerLeft,
            cellAlignments: {
              0: pw.Alignment.center,
              7: pw.Alignment.centerRight,
              8: pw.Alignment.centerRight,
              9: pw.Alignment.centerRight,
              10: pw.Alignment.centerRight,
              11: pw.Alignment.centerRight,
            },
            rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.5))),
          ),

          pw.SizedBox(height: 14),

          // Ringkasan Rekapitulasi Box (titik dua rata!)
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _pdfColonRow('Total Petani', '${farmers.length} Orang', labelWidth: 64, fontSize: 8, boldLabel: true, boldValue: true),
                      _pdfColonRow('Total Lahan', '${totalHa.toStringAsFixed(2)} Ha', labelWidth: 64, fontSize: 8, boldLabel: true, boldValue: true),
                    ],
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: showSak
                        ? [
                            _pdfColonRow('Urea (50kg)', '$totalUreaSak Sak ($totalUreaKg kg)', labelWidth: 64, fontSize: 8),
                            _pdfColonRow('NPK Phonska', '$totalNpkSak Sak ($totalNpkKg kg)', labelWidth: 64, fontSize: 8),
                          ]
                        : [
                            _pdfColonRow('Urea (50kg)', '$totalUreaKg kg', labelWidth: 64, fontSize: 8),
                            _pdfColonRow('NPK Phonska', '$totalNpkKg kg', labelWidth: 64, fontSize: 8),
                          ],
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: showSak
                        ? [
                            _pdfColonRow('Petroganik', '$totalOrgSak Sak ($totalOrgKg kg)', labelWidth: 64, fontSize: 8),
                            _pdfColonRow(
                              'Total Pupuk',
                              '${totalUreaSak + totalNpkSak + totalOrgSak} Sak',
                              labelWidth: 64,
                              fontSize: 8,
                              boldLabel: true,
                              boldValue: true,
                              valueColor: PdfColors.green900,
                            ),
                          ]
                        : [
                            _pdfColonRow('Petroganik', '$totalOrgKg kg', labelWidth: 64, fontSize: 8),
                            _pdfColonRow(
                              'Total Pupuk',
                              '${totalUreaKg + totalNpkKg + totalOrgKg} kg',
                              labelWidth: 64,
                              fontSize: 8,
                              boldLabel: true,
                              boldValue: true,
                              valueColor: PdfColors.green900,
                            ),
                          ],
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 20),

          // Tanda Tangan
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                children: [
                  pw.Text('Petugas Distribusi,', style: const pw.TextStyle(fontSize: 8)),
                  pw.SizedBox(height: 40),
                  pw.Text('GIARNO', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Operator Lapangan', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                ],
              ),
              pw.Column(
                children: [
                  pw.Text('Mengetahui / PPL Desa Kediren,', style: const pw.TextStyle(fontSize: 8)),
                  pw.SizedBox(height: 40),
                  pw.Text('IIS SUGIARTI, SP', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.Text('NIP. 19810425 201001 2 020', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                ],
              ),
              pw.Column(
                children: [
                  pw.Text('Kediren, $tglCetak', style: const pw.TextStyle(fontSize: 8)),
                  pw.Text('Ketua Poktan Sri Mulyo,', style: const pw.TextStyle(fontSize: 8)),
                  pw.SizedBox(height: 32),
                  pw.Text('SUPRIYANTO', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Penanggung Jawab', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    return _savePdfFile('laporan_resmi_poktan_srimulyo.pdf', bytes);
  }

  /// Ekspor Surat Kuasa & Rekap Kloter ke format PDF resmi F4/Folio
  static Future<File> generateKloterPdf(KloterGroup kloter, {bool showSak = true}) async {
    final pdf = pw.Document();

    int totalUreaSak = 0;
    int totalNpkSak = 0;
    int totalOrgSak = 0;
    int totalUreaKg = 0;
    int totalNpkKg = 0;
    int totalOrgKg = 0;

    for (final f in kloter.members) {
      totalUreaSak += f.ureaSakInt;
      totalNpkSak += f.npkSakInt;
      totalOrgSak += f.organikSakInt;
      totalUreaKg += f.ureaKgInt;
      totalNpkKg += f.npkKgInt;
      totalOrgKg += f.organikKgInt;
    }

    final now = DateTime.now();
    final tglCetak = '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.standard,
        margin: const pw.EdgeInsets.all(30),
        header: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                'SURAT KUASA PENEBUSAN PUPUK BERSUBSIDI (FORMAT RESMI F4)',
                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                'KELOMPOK TANI "SRI MULYO" - ${kloter.nama.toUpperCase()}',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
              ),
              pw.Text(
                'Desa Kediren, Kecamatan Lembeyan, Kabupaten Magetan · MT3 2026',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
              pw.SizedBox(height: 4),
              pw.Container(height: 1, color: PdfColors.black),
              pw.SizedBox(height: 10),
            ],
          );
        },
        build: (pw.Context context) => [
          // Identitas Penerima Kuasa (titik dua rata!)
          pw.Container(
            padding: const pw.EdgeInsets.all(9),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('PENERIMA KUASA RESMI:', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                _pdfColonRow('Nama Lengkap', 'SUPRIYANTO (Ketua Poktan Sri Mulyo)', labelWidth: 76, fontSize: 8),
                _pdfColonRow('NIK', '3520033010900002', labelWidth: 76, fontSize: 8),
                _pdfColonRow('Alamat', 'Dsn. Selungguh RT 006 RW 001 Ds. Kediren, Kec. Lembeyan, Magetan', labelWidth: 76, fontSize: 8),
                _pdfColonRow(
                  'Pemberi Kuasa',
                  '${kloter.pemberiKuasa.isNotEmpty ? kloter.pemberiKuasa : "-"} (${kloter.members.length} Petani Anggota)',
                  labelWidth: 76,
                  fontSize: 8,
                  boldValue: true,
                  valueColor: PdfColors.green900,
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 12),

          if (kloter.isKosong)
            pw.Container(
              padding: const pw.EdgeInsets.all(20),
              alignment: pw.Alignment.center,
              child: pw.Text(
                'Kloter ini masih kosong / cadangan. Belum ada anggota petani yang dialokasikan.',
                style: pw.TextStyle(fontSize: 10, fontStyle: pw.FontStyle.italic, color: PdfColors.grey600),
              ),
            )
          else ...[
            pw.Text(
              'DAFTAR ANGGOTA PEMBERI KUASA (${kloter.members.length} PETANI):',
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: showSak
                  ? ['No', 'Nama Petani', 'NIK', 'Lahan (Ha)', 'Urea (Sak)', 'NPK (Sak)', 'Org (Sak)', 'Paraf / Tanda Tangan']
                  : ['No', 'Nama Petani', 'NIK', 'Lahan (Ha)', 'Urea (Kg)', 'NPK (Kg)', 'Org (Kg)', 'Paraf / Tanda Tangan'],
              data: kloter.members.asMap().entries.map((e) {
                final idx = e.key + 1;
                final f = e.value;
                return [
                  '$idx',
                  f.nama,
                  f.nik,
                  f.effectiveLahan.toStringAsFixed(2),
                  showSak ? '${f.ureaSakInt}' : '${f.ureaKgInt}',
                  showSak ? '${f.npkSakInt}' : '${f.npkKgInt}',
                  showSak ? '${f.organikSakInt}' : '${f.organikKgInt}',
                  '$idx. ................',
                ];
              }).toList(),
              headerStyle: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.green800),
              cellStyle: const pw.TextStyle(fontSize: 6.5),
              cellAlignments: {
                0: pw.Alignment.center,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.center,
                5: pw.Alignment.center,
                6: pw.Alignment.center,
                7: pw.Alignment.centerLeft,
              },
            ),
          ],

          pw.SizedBox(height: 10),

          // Total Alokasi
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: PdfColors.grey200,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL ALOKASI ${kloter.nama.toUpperCase()}:', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                pw.Text(
                  showSak
                      ? '$totalUreaSak Sak Urea • $totalNpkSak Sak NPK • $totalOrgSak Sak Organik (Total: ${totalUreaSak + totalNpkSak + totalOrgSak} Sak)'
                      : '$totalUreaKg kg Urea • $totalNpkKg kg NPK • $totalOrgKg kg Organik (Total: ${totalUreaKg + totalNpkKg + totalOrgKg} kg)',
                  style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 20),

          // Tanda Tangan F4
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                children: [
                  pw.Text('A.n Seluruh Pemberi Kuasa,', style: const pw.TextStyle(fontSize: 8)),
                  pw.SizedBox(height: 35),
                  pw.Text(kloter.pemberiKuasa.isNotEmpty ? kloter.pemberiKuasa : '-', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                  pw.Text('(Materai Rp 10.000)', style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey600)),
                ],
              ),
              pw.Column(
                children: [
                  pw.Text('Mengetahui / PPL Desa Kediren,', style: const pw.TextStyle(fontSize: 8)),
                  pw.SizedBox(height: 35),
                  pw.Text('IIS SUGIARTI, SP', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                  pw.Text('NIP. 19810425 201001 2 020', style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey600)),
                ],
              ),
              pw.Column(
                children: [
                  pw.Text('Kediren, $tglCetak', style: const pw.TextStyle(fontSize: 8)),
                  pw.Text('Penerima Kuasa Resmi,', style: const pw.TextStyle(fontSize: 8)),
                  pw.SizedBox(height: 27),
                  pw.Text('SUPRIYANTO', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Ketua Poktan Sri Mulyo', style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey600)),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    return _savePdfFile('surat_kuasa_${kloter.nama.toLowerCase().replaceAll(' ', '_')}.pdf', bytes);
  }

  /// Ekspor Kartu Jatah Alokasi Petani ke format PDF Resmi (Ukuran A5)
  /// Semua titik dua (:) rata vertikal presisi; default showSak=false (Cek NIK Petani hanya menampilkan Kg)
  static Future<File> generateFarmerPdf(
    Farmer farmer, {
    String? kloterNama,
    bool showSak = false,
  }) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    final tglCetak = '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
    final uSak = farmer.ureaSakInt;
    final nSak = farmer.npkSakInt;
    final oSak = farmer.organikSakInt;
    final totalSak = uSak + nSak + oSak;

    final uKg = farmer.ureaKgInt;
    final nKg = farmer.npkKgInt;
    final oKg = farmer.organikKgInt;
    final totalKg = uKg + nKg + oKg;

    final hasTtl = farmer.tempatLahir.isNotEmpty || farmer.tanggalLahir.isNotEmpty;
    final ttlStr = [farmer.tempatLahir, farmer.tanggalLahir].where((e) => e.isNotEmpty).join(', ');

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Kop Surat
              pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 8),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: PdfColors.green800, width: 2)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('KELOMPOK TANI "SRI MULYO"', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                    pw.Text('DESA KEDIREN, KEC. LEMBEYAN, KAB. MAGETAN', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    pw.Text('KARTU RESMI ALOKASI PUPUK BERSUBSIDI e-RDKK MT3 2026', style: pw.TextStyle(fontSize: 8, color: PdfColors.green800, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),

              // Identitas Petani — SEMUA TITIK DUA (:) RATA LURUS VERTIKAL
              pw.Container(
                padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _pdfColonRow(
                      'Nama Petani',
                      farmer.nama,
                      labelWidth: 80,
                      fontSize: 9.2,
                      boldLabel: true,
                      boldValue: true,
                      labelColor: PdfColors.black,
                      trailing: farmer.no.isNotEmpty
                          ? pw.Container(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.green50,
                                borderRadius: pw.BorderRadius.circular(4),
                                border: pw.Border.all(color: PdfColors.green300, width: 0.6),
                              ),
                              child: pw.Text(
                                'No. Urut: ${farmer.no}',
                                style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
                              ),
                            )
                          : null,
                    ),
                    _pdfColonRow(
                      'NIK',
                      farmer.nik.isNotEmpty ? farmer.nik : '-',
                      labelWidth: 80,
                      fontSize: 8.8,
                    ),
                    if (hasTtl)
                      _pdfColonRow(
                        'Tempat, Tgl Lahir',
                        ttlStr,
                        labelWidth: 80,
                        fontSize: 8.5,
                      ),
                    if (farmer.ibuKandung.isNotEmpty)
                      _pdfColonRow(
                        'Ibu Kandung',
                        farmer.ibuKandung.toUpperCase(),
                        labelWidth: 80,
                        fontSize: 8.5,
                      ),
                    _pdfColonRow(
                      'Alamat',
                      farmer.displayAlamat,
                      labelWidth: 80,
                      fontSize: 8.5,
                    ),
                    _pdfColonRow(
                      'Luas Lahan',
                      farmer.effectiveLahan > 0
                          ? '${farmer.effectiveLahan.toStringAsFixed(2)} Ha (${(farmer.effectiveLahan * 700).toStringAsFixed(0)} Ru)'
                          : farmer.displayLahanErdkk,
                      labelWidth: 80,
                      fontSize: 8.8,
                    ),
                    _pdfColonRow(
                      'Kloter',
                      kloterNama ?? 'Penebusan Mandiri di Kios',
                      labelWidth: 80,
                      fontSize: 8.8,
                    ),
                    _pdfColonRow(
                      'Status Kios',
                      farmer.status.isNotEmpty ? farmer.status : '-',
                      labelWidth: 80,
                      fontSize: 8.8,
                      boldValue: true,
                      valueColor: farmer.isSudahAmbil ? PdfColors.green900 : PdfColors.orange800,
                    ),
                    if (farmer.hasUang)
                      _pdfColonRow(
                        'Nominal Bayar',
                        farmer.uang,
                        labelWidth: 80,
                        fontSize: 8.8,
                        boldValue: true,
                        valueColor: PdfColors.green900,
                      ),
                    if (farmer.ket.isNotEmpty)
                      _pdfColonRow(
                        'Catatan',
                        farmer.ket,
                        labelWidth: 80,
                        fontSize: 8.5,
                        valueColor: PdfColors.grey800,
                      ),
                  ],
                ),
              ),

              pw.SizedBox(height: 12),

              // Tabel Jatah Pupuk (Tanpa Kolom Sak untuk Cek NIK Petani & Giarno!)
              pw.Text(
                'RINCIAN ALOKASI PUPUK BERSUBSIDI (SHEET ALOKASI PEMBAGIAN):',
                style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headers: showSak
                    ? ['Jenis Pupuk', 'Alokasi (Kg)', 'Jatah Fisik (Sak)']
                    : ['Jenis Pupuk', 'Kemasan Resmi', 'Alokasi Kuota (Kg)'],
                data: showSak
                    ? [
                        ['Urea (50 kg)', farmer.urea.isEmpty ? '-' : '$uKg kg', '$uSak Sak'],
                        ['NPK Phonska (50 kg)', farmer.npk.isEmpty ? '-' : '$nKg kg', '$nSak Sak'],
                        ['Organik (40 kg)', farmer.organik.isEmpty ? '-' : '$oKg kg', '$oSak Sak'],
                        ['TOTAL KESELURUHAN', '$totalKg kg', '$totalSak Sak'],
                      ]
                    : [
                        ['Urea Bersubsidi', '50 kg / sak', farmer.urea.isEmpty ? '-' : '$uKg kg'],
                        ['NPK Phonska', '50 kg / sak', farmer.npk.isEmpty ? '-' : '$nKg kg'],
                        ['Organik (Petroganik)', '40 kg / sak', farmer.organik.isEmpty ? '-' : '$oKg kg'],
                        ['TOTAL ALOKASI PUPUK', '-', '$totalKg kg'],
                      ],
                headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.green800),
                cellStyle: const pw.TextStyle(fontSize: 8),
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.center,
                  2: pw.Alignment.center,
                },
              ),

              pw.SizedBox(height: 12),

              // Catatan Pengambilan
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('ALOKASI RESMI DARI KEMENTERIAN PERTANIAN:', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 2),
                    pw.Text('1. Wajib membawa KTP Asli / Surat Kuasa saat penebusan di Kios Poktan Sri Mulyo.', style: const pw.TextStyle(fontSize: 7)),
                    pw.Text('2. Alokasi dihitung resmi dari luas lahan e-RDKK MT3 2026.', style: const pw.TextStyle(fontSize: 7)),
                    pw.Text('3. Kios berlokasi di Dusun Selungguh RT 006 RW 001 Desa Kediren (Ketua Poktan: SUPRIYANTO).', style: const pw.TextStyle(fontSize: 7)),
                  ],
                ),
              ),

              pw.Spacer(),

              // Tanda Tangan
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('Petani Penerima,', style: const pw.TextStyle(fontSize: 7.5)),
                      pw.SizedBox(height: 26),
                      pw.Text(farmer.nama, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('Kediren, $tglCetak', style: const pw.TextStyle(fontSize: 7.5)),
                      pw.Text('Pengurus / Petugas Kios,', style: const pw.TextStyle(fontSize: 7.5)),
                      pw.SizedBox(height: 26),
                      pw.Text('SUPRIYANTO / GIARNO', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    final bytes = await pdf.save();
    return _savePdfFile('kartu_alokasi_${farmer.nama.toLowerCase().replaceAll(' ', '_')}.pdf', bytes);
  }

  static String _fmtNum(int n) {
    final neg = n < 0;
    final s = n.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final rem = s.length - i;
      buf.write(s[i]);
      if (rem > 1 && rem % 3 == 1) buf.write('.');
    }
    return neg ? '-${buf.toString()}' : buf.toString();
  }

  static String _fmtRp(int n) => 'Rp ${_fmtNum(n)}';

  /// Ekspor Laporan Ringkasan untuk KIOS (5 Poin) dalam layout A4 Portrait resmi
  static Future<File> generateLaporanKiosPdf({
    required KiosCategoryRecap statusSuratKuasa,
    required KiosCategoryRecap fotoKios,
    required KiosCategoryRecap suratKuasaKloter,
    required int kloterTerisi,
    required int kloterTotalCount,
    required int kloterSakRiil,
    required DropGudangSummary dropGudang,
    String overlapNote = '',
  }) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    const bulan = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    final tglCetak = '${now.day} ${bulan[now.month - 1]} ${now.year}';

    final gabOrang = statusSuratKuasa.orang + fotoKios.orang + suratKuasaKloter.orang;
    final gabUSak = statusSuratKuasa.ureaSak + fotoKios.ureaSak + suratKuasaKloter.ureaSak;
    final gabPSak = statusSuratKuasa.npkSak + fotoKios.npkSak + suratKuasaKloter.npkSak;
    final gabOSak = statusSuratKuasa.organikSak + fotoKios.organikSak + suratKuasaKloter.organikSak;
    final gabTotSak = gabUSak + gabPSak + gabOSak;
    final gabUKg = statusSuratKuasa.ureaKg + fotoKios.ureaKg + suratKuasaKloter.ureaKg;
    final gabPKg = statusSuratKuasa.npkKg + fotoKios.npkKg + suratKuasaKloter.npkKg;
    final gabOKg = statusSuratKuasa.organikKg + fotoKios.organikKg + suratKuasaKloter.organikKg;
    final gabTotKg = gabUKg + gabPKg + gabOKg;

    final totMasukKg = dropGudang.items.fold<int>(0, (s, d) => s + (d.terkirimSak * d.kemasanKg));
    final selisih = dropGudang.totalTagihan - dropGudang.dpDisetor;
    final isLebihBayar = selisih < 0;
    final isLunas = selisih == 0;
    final nominalSelisih = selisih.abs();
    final statusLabel = isLunas
        ? 'LUNAS'
        : (isLebihBayar ? 'LEBIH BAYAR (DEPOSIT DI KIOS)' : 'KURANG BAYAR (SISA TAGIHAN)');
    final statusBg = isLunas
        ? PdfColors.green50
        : (isLebihBayar ? PdfColors.blue50 : PdfColors.red50);
    final statusFg = isLunas
        ? PdfColors.green900
        : (isLebihBayar ? PdfColors.blue900 : PdfColors.red900);

    pw.Widget cell(
      String text, {
      pw.Alignment align = pw.Alignment.centerLeft,
      bool bold = false,
      double fontSize = 7.5,
      PdfColor? color,
      PdfColor? bg,
      pw.EdgeInsets padding = const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    }) {
      return pw.Container(
        alignment: align,
        color: bg,
        padding: padding,
        child: pw.Text(
          text,
          textAlign: align == pw.Alignment.center
              ? pw.TextAlign.center
              : (align == pw.Alignment.centerRight ? pw.TextAlign.right : pw.TextAlign.left),
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? PdfColors.black,
          ),
        ),
      );
    }

    pw.Widget kpiBox(String title, String mainVal, String subVal, PdfColor valColor) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400, width: 0.6),
            color: PdfColors.grey50,
          ),
          child: pw.Column(
            children: [
              pw.Text(title, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
              pw.SizedBox(height: 2),
              pw.Text(mainVal, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: valColor)),
              pw.SizedBox(height: 1),
              pw.Text(subVal, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700)),
            ],
          ),
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        build: (pw.Context context) => [
          // KOP RESMI
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text('KELOMPOK TANI "SRI MULYO"', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                pw.SizedBox(height: 1.5),
                pw.Text('DESA KEDIREN, KECAMATAN LEMBEYAN, KABUPATEN MAGETAN', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                pw.SizedBox(height: 4),
                pw.Container(height: 1.8, color: PdfColors.black),
                pw.SizedBox(height: 1),
                pw.Container(height: 0.5, color: PdfColors.black),
                pw.SizedBox(height: 6),
                pw.Text(
                  'LAPORAN RINGKASAN PENEBUSAN PUPUK & KEUANGAN UNTUK KIOS',
                  style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),

          // METADATA
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              border: pw.Border.all(color: PdfColors.grey400, width: 0.6),
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Column(
                    children: [
                      _pdfColonRow('Kepada Yth.', 'Pemilik Kios Resmi Pupuk Bersubsidi (PPTS)', labelWidth: 62, fontSize: 7.5, boldValue: true),
                      _pdfColonRow('Kelompok Tani', 'POKTAN "SRI MULYO" (Ds. Kediren, Lembeyan)', labelWidth: 62, fontSize: 7.5, boldValue: true),
                    ],
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Column(
                    children: [
                      _pdfColonRow('Musim Tanam', 'Musim Tanam III Tahun 2026 (e-RDKK)', labelWidth: 64, fontSize: 7.5, boldValue: true),
                      _pdfColonRow('Tanggal Cetak', tglCetak, labelWidth: 64, fontSize: 7.5, boldValue: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),

          // 5 KPI STRIP
          pw.Row(
            children: [
              kpiBox('1. STATUS KUASA', '${statusSuratKuasa.orang} Orang', '${_fmtNum(statusSuratKuasa.totalSak)} Sak | ${_fmtNum(statusSuratKuasa.totalKg)} Kg', PdfColors.orange900),
              kpiBox('2. FOTO KIOS', '${fotoKios.orang} Orang', '${_fmtNum(fotoKios.totalSak)} Sak | ${_fmtNum(fotoKios.totalKg)} Kg', PdfColors.blue900),
              kpiBox('3. KUASA KLOTER', '${suratKuasaKloter.orang} Orang', '${_fmtNum(suratKuasaKloter.totalSak)} Sak | ${_fmtNum(suratKuasaKloter.totalKg)} Kg', PdfColors.purple900),
              kpiBox('4. MASUK POKTAN', '${_fmtNum(dropGudang.totalTerkirimSak)} Sak', '${_fmtNum(totMasukKg)} Kg', PdfColors.green900),
              kpiBox(isLunas ? '5. LUNAS' : (isLebihBayar ? '5. LEBIH BAYAR' : '5. KURANG BAYAR'), _fmtRp(nominalSelisih), 'DP: ${_fmtRp(dropGudang.dpDisetor)}', statusFg),
            ],
          ),
          pw.SizedBox(height: 10),

          // BAGIAN I: STATUS SURAT KUASA, FOTO KIOS, SURAT KUASA KLOTER
          pw.Text(
            'I. REKAPITULASI PENEBUSAN PER KATEGORI (STATUS SURAT KUASA, FOTO KIOS & SURAT KUASA KLOTER)',
            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
          ),
          pw.SizedBox(height: 4),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.6),
            columnWidths: {
              0: const pw.FixedColumnWidth(18),
              1: const pw.FlexColumnWidth(2.6),
              2: const pw.FixedColumnWidth(36),
              3: const pw.FixedColumnWidth(32),
              4: const pw.FixedColumnWidth(38),
              5: const pw.FixedColumnWidth(32),
              6: const pw.FixedColumnWidth(38),
              7: const pw.FixedColumnWidth(32),
              8: const pw.FixedColumnWidth(38),
              9: const pw.FixedColumnWidth(40),
              10: const pw.FixedColumnWidth(46),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  cell('No', align: pw.Alignment.center, bold: true, fontSize: 7),
                  cell('Kategori Laporan', bold: true, fontSize: 7),
                  cell('Petani', align: pw.Alignment.center, bold: true, fontSize: 7),
                  cell('Urea\n(Sak)', align: pw.Alignment.centerRight, bold: true, fontSize: 6.8),
                  cell('Urea\n(Kg)', align: pw.Alignment.centerRight, bold: true, fontSize: 6.8),
                  cell('NPK\n(Sak)', align: pw.Alignment.centerRight, bold: true, fontSize: 6.8),
                  cell('NPK\n(Kg)', align: pw.Alignment.centerRight, bold: true, fontSize: 6.8),
                  cell('Org\n(Sak)', align: pw.Alignment.centerRight, bold: true, fontSize: 6.8),
                  cell('Org\n(Kg)', align: pw.Alignment.centerRight, bold: true, fontSize: 6.8),
                  cell('Tot\nSak', align: pw.Alignment.centerRight, bold: true, fontSize: 7, bg: PdfColors.grey300),
                  cell('Tot\nKg', align: pw.Alignment.centerRight, bold: true, fontSize: 7, bg: PdfColors.grey300),
                ],
              ),
              pw.TableRow(children: [
                cell('1', align: pw.Alignment.center, bold: true),
                cell('STATUS SURAT KUASA\n(Tag Status di Alokasi Pembagian)', bold: true, fontSize: 7),
                cell('${statusSuratKuasa.orang} Org', align: pw.Alignment.center, bold: true),
                cell(_fmtNum(statusSuratKuasa.ureaSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(statusSuratKuasa.ureaKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(statusSuratKuasa.npkSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(statusSuratKuasa.npkKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(statusSuratKuasa.organikSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(statusSuratKuasa.organikKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(statusSuratKuasa.totalSak), align: pw.Alignment.centerRight, bold: true, bg: PdfColors.grey100),
                cell(_fmtNum(statusSuratKuasa.totalKg), align: pw.Alignment.centerRight, bold: true, bg: PdfColors.grey100),
              ]),
              pw.TableRow(children: [
                cell('2', align: pw.Alignment.center, bold: true),
                cell('FOTO KIOS\n(Tag Foto di Kios di Alokasi Pembagian)', bold: true, fontSize: 7),
                cell('${fotoKios.orang} Org', align: pw.Alignment.center, bold: true),
                cell(_fmtNum(fotoKios.ureaSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(fotoKios.ureaKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(fotoKios.npkSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(fotoKios.npkKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(fotoKios.organikSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(fotoKios.organikKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(fotoKios.totalSak), align: pw.Alignment.centerRight, bold: true, bg: PdfColors.grey100),
                cell(_fmtNum(fotoKios.totalKg), align: pw.Alignment.centerRight, bold: true, bg: PdfColors.grey100),
              ]),
              pw.TableRow(children: [
                cell('3', align: pw.Alignment.center, bold: true),
                cell('SURAT KUASA (KLOTER 1-$kloterTotalCount)\n($kloterTerisi Kloter terisi; Riil pembagian: ${_fmtNum(kloterSakRiil)} Sak)', bold: true, fontSize: 7),
                cell('${suratKuasaKloter.orang} Org', align: pw.Alignment.center, bold: true, color: PdfColors.purple900),
                cell(_fmtNum(suratKuasaKloter.ureaSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(suratKuasaKloter.ureaKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(suratKuasaKloter.npkSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(suratKuasaKloter.npkKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(suratKuasaKloter.organikSak), align: pw.Alignment.centerRight),
                cell(_fmtNum(suratKuasaKloter.organikKg), align: pw.Alignment.centerRight),
                cell(_fmtNum(suratKuasaKloter.totalSak), align: pw.Alignment.centerRight, bold: true, color: PdfColors.purple900, bg: PdfColors.purple50),
                cell(_fmtNum(suratKuasaKloter.totalKg), align: pw.Alignment.centerRight, bold: true, color: PdfColors.purple900, bg: PdfColors.purple50),
              ]),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  cell('', align: pw.Alignment.center),
                  cell('TOTAL AKUMULASI (POIN 1 + 2 + 3)', bold: true, fontSize: 7.2),
                  cell('$gabOrang Org', align: pw.Alignment.center, bold: true),
                  cell(_fmtNum(gabUSak), align: pw.Alignment.centerRight, bold: true),
                  cell(_fmtNum(gabUKg), align: pw.Alignment.centerRight, bold: true),
                  cell(_fmtNum(gabPSak), align: pw.Alignment.centerRight, bold: true),
                  cell(_fmtNum(gabPKg), align: pw.Alignment.centerRight, bold: true),
                  cell(_fmtNum(gabOSak), align: pw.Alignment.centerRight, bold: true),
                  cell(_fmtNum(gabOKg), align: pw.Alignment.centerRight, bold: true),
                  cell(_fmtNum(gabTotSak), align: pw.Alignment.centerRight, bold: true, bg: PdfColors.grey300),
                  cell(_fmtNum(gabTotKg), align: pw.Alignment.centerRight, bold: true, bg: PdfColors.grey300),
                ],
              ),
            ],
          ),
          if (overlapNote.isNotEmpty) ...[
            pw.SizedBox(height: 3),
            pw.Text('* Catatan: $overlapNote', style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700)),
          ],
          pw.SizedBox(height: 11),

          // BAGIAN II: JUMLAH PUPUK MASUK KE POKTAN
          pw.Text(
            'II. JUMLAH PUPUK MASUK KE POKTAN (REALISASI KIRIMAN / DROP DARI KIOS)',
            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
          ),
          pw.SizedBox(height: 4),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.6),
            columnWidths: {
              0: const pw.FixedColumnWidth(20),
              1: const pw.FlexColumnWidth(2.4),
              2: const pw.FixedColumnWidth(42),
              3: const pw.FixedColumnWidth(48),
              4: const pw.FixedColumnWidth(54),
              5: const pw.FixedColumnWidth(56),
              6: const pw.FixedColumnWidth(48),
              7: const pw.FixedColumnWidth(58),
              8: const pw.FixedColumnWidth(72),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  cell('No', align: pw.Alignment.center, bold: true, fontSize: 7.2),
                  cell('Jenis Pupuk Subsidi', bold: true, fontSize: 7.2),
                  cell('Kemasan', align: pw.Alignment.center, bold: true, fontSize: 7.2),
                  cell('Alokasi\n(Sak)', align: pw.Alignment.centerRight, bold: true, fontSize: 7),
                  cell('Masuk\n(Sak)', align: pw.Alignment.centerRight, bold: true, fontSize: 7, bg: PdfColors.green50),
                  cell('Masuk\n(Kg)', align: pw.Alignment.centerRight, bold: true, fontSize: 7, bg: PdfColors.green50),
                  cell('Belum\n(Sak)', align: pw.Alignment.centerRight, bold: true, fontSize: 7),
                  cell('Harga / Sak', align: pw.Alignment.centerRight, bold: true, fontSize: 7),
                  cell('Nilai Tagihan', align: pw.Alignment.centerRight, bold: true, fontSize: 7),
                ],
              ),
              ...dropGudang.items.asMap().entries.map((e) {
                final idx = e.key + 1;
                final d = e.value;
                return pw.TableRow(children: [
                  cell('$idx', align: pw.Alignment.center, bold: true),
                  cell(d.jenis, bold: true),
                  cell('${d.kemasanKg} Kg', align: pw.Alignment.center),
                  cell(_fmtNum(d.alokasiSak), align: pw.Alignment.centerRight),
                  cell(_fmtNum(d.terkirimSak), align: pw.Alignment.centerRight, bold: true, color: PdfColors.green900, bg: PdfColors.green50),
                  cell(_fmtNum(d.terkirimSak * d.kemasanKg), align: pw.Alignment.centerRight, bold: true, color: PdfColors.green900, bg: PdfColors.green50),
                  cell(_fmtNum(d.sisaSak), align: pw.Alignment.centerRight, color: PdfColors.orange900),
                  cell(_fmtRp(d.harga), align: pw.Alignment.centerRight),
                  cell(_fmtRp(d.totalTagihan), align: pw.Alignment.centerRight, bold: true),
                ]);
              }),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  cell('', align: pw.Alignment.center),
                  cell('TOTAL PUPUK MASUK KE POKTAN', bold: true, fontSize: 7.5),
                  cell('-', align: pw.Alignment.center),
                  cell('${_fmtNum(dropGudang.totalAlokasiSak)} Sak', align: pw.Alignment.centerRight, bold: true),
                  cell('${_fmtNum(dropGudang.totalTerkirimSak)} Sak', align: pw.Alignment.centerRight, bold: true, color: PdfColors.green900, bg: PdfColors.green100),
                  cell('${_fmtNum(totMasukKg)} Kg', align: pw.Alignment.centerRight, bold: true, color: PdfColors.green900, bg: PdfColors.green100),
                  cell('${_fmtNum(dropGudang.totalSisaSak)} Sak', align: pw.Alignment.centerRight, bold: true, color: PdfColors.orange900),
                  cell('-', align: pw.Alignment.centerRight),
                  cell(_fmtRp(dropGudang.totalTagihan), align: pw.Alignment.centerRight, bold: true),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 11),

          // BAGIAN III: KEUANGAN KIOS (DP / LEBIH / KURANG BAYAR)
          pw.Text(
            'III. REKAPITULASI KEUANGAN KIOS (UANG DP / LEBIH BAYAR / KURANG BAYAR)',
            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
          ),
          pw.SizedBox(height: 4),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.7),
            columnWidths: {
              0: const pw.FlexColumnWidth(3),
              1: const pw.FlexColumnWidth(1.4),
            },
            children: [
              pw.TableRow(children: [
                cell('Total Nilai Tagihan Pupuk Masuk ke Poktan (${_fmtNum(dropGudang.totalTerkirimSak)} Sak / ${_fmtNum(totMasukKg)} Kg)', bold: true, fontSize: 8, padding: const pw.EdgeInsets.all(6)),
                cell(_fmtRp(dropGudang.totalTagihan), align: pw.Alignment.centerRight, bold: true, fontSize: 8.5, padding: const pw.EdgeInsets.all(6)),
              ]),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.green50),
                children: [
                  cell('Jumlah Uang DP / Titipan Pembayaran Disetor ke Kios', bold: true, fontSize: 8, color: PdfColors.green900, padding: const pw.EdgeInsets.all(6)),
                  cell(_fmtRp(dropGudang.dpDisetor), align: pw.Alignment.centerRight, bold: true, fontSize: 8.5, color: PdfColors.green900, padding: const pw.EdgeInsets.all(6)),
                ],
              ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: statusBg),
                children: [
                  cell('SELISIH PEMBAYARAN - $statusLabel', bold: true, fontSize: 8.2, color: statusFg, padding: const pw.EdgeInsets.all(6.5)),
                  cell(_fmtRp(nominalSelisih), align: pw.Alignment.centerRight, bold: true, fontSize: 9.5, color: statusFg, padding: const pw.EdgeInsets.all(6.5)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            isLunas
                ? 'Keterangan: Status keuangan dengan Kios telah LUNAS sesuai volume pupuk yang masuk ke gudang Poktan.'
                : (isLebihBayar
                    ? 'Keterangan: Terdapat LEBIH BAYAR (Sisa Deposit Uang Poktan di Kios) sebesar ${_fmtRp(nominalSelisih)} untuk pengiriman tahap berikutnya.'
                    : 'Keterangan: Terdapat KURANG BAYAR (Sisa Tagihan Poktan ke Kios) sebesar ${_fmtRp(nominalSelisih)} atas pupuk yang telah diterima.'),
            style: const pw.TextStyle(fontSize: 7.2, color: PdfColors.grey800),
          ),
          pw.SizedBox(height: 22),

          // BLOK TANDA TANGAN 3 KOLOM
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Text('Mengetahui,', style: const pw.TextStyle(fontSize: 7.8)),
                    pw.Text('Penerima Kuasa / Pengelola', style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Poktan "SRI MULYO"', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                    pw.SizedBox(height: 36),
                    pw.Text('( SUPRIYANTO )', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Text(' ', style: const pw.TextStyle(fontSize: 7.8)),
                    pw.Text('Ketua Kelompok Tani', style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Poktan "SRI MULYO"', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                    pw.SizedBox(height: 36),
                    pw.Text('( SAMSI )', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Text('Kediren, $tglCetak', style: const pw.TextStyle(fontSize: 7.8)),
                    pw.Text('Pemilik Kios / PPTS', style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Kios Pupuk Bersubsidi', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                    pw.SizedBox(height: 36),
                    pw.Text('( .............................. )', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    return _savePdfFile('laporan_ringkasan_kios_poktan_srimulyo.pdf', bytes);
  }

  /// Ekspor Laporan Buku Kas Umum & Pengeluaran Operasional ke berkas PDF A4 Portrait
  static Future<File> generateBukuKasPdf(BukuKasData data) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    const bulan = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    final tglCetak = '${now.day} ${bulan[now.month - 1]} ${now.year}';
    final recaps = data.categoryRecaps;
    final grandKeluar = data.totalPengeluaran;

    pw.Widget cell(
      String text, {
      pw.Alignment align = pw.Alignment.centerLeft,
      bool bold = false,
      double fontSize = 7.4,
      PdfColor? color,
      PdfColor? bg,
      pw.EdgeInsets padding = const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
    }) {
      return pw.Container(
        alignment: align,
        color: bg,
        padding: padding,
        child: pw.Text(
          text,
          textAlign: align == pw.Alignment.center
              ? pw.TextAlign.center
              : (align == pw.Alignment.centerRight ? pw.TextAlign.right : pw.TextAlign.left),
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? PdfColors.black,
          ),
        ),
      );
    }

    pw.Widget kpiBox(String title, String val, String sub, PdfColor valColor, PdfColor bg) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: pw.BoxDecoration(
            color: bg,
            border: pw.Border.all(color: PdfColors.grey400, width: 0.6),
          ),
          child: pw.Column(
            children: [
              pw.Text(title, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
              pw.SizedBox(height: 2),
              pw.Text(val, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: valColor)),
              pw.SizedBox(height: 1),
              pw.Text(sub, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey700)),
            ],
          ),
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        build: (pw.Context context) => [
          // KOP RESMI
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text('KELOMPOK TANI "SRI MULYO"', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                pw.SizedBox(height: 1.5),
                pw.Text('DESA KEDIREN, KECAMATAN LEMBEYAN, KABUPATEN MAGETAN', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                pw.SizedBox(height: 4),
                pw.Container(height: 1.8, color: PdfColors.green900),
                pw.SizedBox(height: 1),
                pw.Container(height: 0.5, color: PdfColors.green900),
                pw.SizedBox(height: 6),
                pw.Text(
                  'BUKU KAS UMUM & LAPORAN PENGELUARAN OPERASIONAL (MT III 2026)',
                  style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),

          // 4 KPI STRIP
          pw.Row(
            children: [
              kpiBox('MODAL AWAL KAS', _fmtRp(data.modalAwal), '${data.entries.length} Baris · $tglCetak', PdfColors.orange900, PdfColors.amber50),
              kpiBox('TOTAL PEMASUKAN', _fmtRp(data.totalPemasukan), 'Modal Awal + Setoran', PdfColors.green900, PdfColors.green50),
              kpiBox('TOTAL PENGELUARAN', _fmtRp(data.totalPengeluaran), 'Setoran Kios + Ops.', PdfColors.red900, PdfColors.red50),
              kpiBox('SALDO KAS AKHIR', _fmtRp(data.saldoAkhir), data.isSurplus ? 'Surplus / Aman' : 'Defisit', data.isSurplus ? PdfColors.blue900 : PdfColors.red900, data.isSurplus ? PdfColors.blue50 : PdfColors.red50),
            ],
          ),
          pw.SizedBox(height: 10),

          // I. RINCIAN TRANSAKSI
          pw.Text('I. RINCIAN TRANSAKSI BUKU KAS UMUM', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(20),
              1: const pw.FixedColumnWidth(52),
              2: const pw.FixedColumnWidth(44),
              3: const pw.FlexColumnWidth(2.4),
              4: const pw.FlexColumnWidth(1.5),
              5: const pw.FixedColumnWidth(62),
              6: const pw.FixedColumnWidth(62),
              7: const pw.FixedColumnWidth(66),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.green900),
                children: [
                  cell('No', align: pw.Alignment.center, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Tanggal', align: pw.Alignment.center, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('No. Bukti', align: pw.Alignment.center, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Uraian Transaksi', bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Kategori', bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Pemasukan', align: pw.Alignment.centerRight, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Pengeluaran', align: pw.Alignment.centerRight, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Saldo', align: pw.Alignment.centerRight, bold: true, color: PdfColors.white, fontSize: 7),
                ],
              ),
              if (data.entries.isEmpty)
                pw.TableRow(children: [
                  cell('-', align: pw.Alignment.center),
                  cell('-', align: pw.Alignment.center),
                  cell('-', align: pw.Alignment.center),
                  cell('Belum ada transaksi tercatat di sheet BUKU_KAS_UMUM', color: PdfColors.grey700),
                  cell('-'),
                  cell('-', align: pw.Alignment.centerRight),
                  cell('-', align: pw.Alignment.centerRight),
                  cell(_fmtRp(0), align: pw.Alignment.centerRight, bold: true),
                ])
              else
                ...data.entries.map((e) => pw.TableRow(children: [
                      cell('${e.urut}', align: pw.Alignment.center),
                      cell(e.tanggal.isEmpty ? '-' : e.tanggal, align: pw.Alignment.center),
                      cell(e.noBukti.isEmpty ? '-' : e.noBukti, align: pw.Alignment.center),
                      cell(e.uraian, bold: true),
                      cell(e.kategori, fontSize: 6.8),
                      cell(e.pemasukan > 0 ? _fmtRp(e.pemasukan) : '-', align: pw.Alignment.centerRight, color: PdfColors.green900),
                      cell(e.pengeluaran > 0 ? _fmtRp(e.pengeluaran) : '-', align: pw.Alignment.centerRight, color: PdfColors.red900),
                      cell(_fmtRp(e.saldoBerjalan), align: pw.Alignment.centerRight, bold: true, bg: PdfColors.grey100),
                    ])),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  cell('', align: pw.Alignment.center),
                  cell('', align: pw.Alignment.center),
                  cell('', align: pw.Alignment.center),
                  cell('TOTAL PEMASUKAN, PENGELUARAN & SALDO AKHIR', bold: true, fontSize: 7.2),
                  cell(data.isSurplus ? 'SURPLUS' : 'DEFISIT', align: pw.Alignment.center, bold: true, color: data.isSurplus ? PdfColors.green900 : PdfColors.red900),
                  cell(_fmtRp(data.totalPemasukan), align: pw.Alignment.centerRight, bold: true, color: PdfColors.green900),
                  cell(_fmtRp(data.totalPengeluaran), align: pw.Alignment.centerRight, bold: true, color: PdfColors.red900),
                  cell(_fmtRp(data.saldoAkhir), align: pw.Alignment.centerRight, bold: true, bg: PdfColors.blue50, color: PdfColors.blue900),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 11),

          // II. REKAP PER KATEGORI
          pw.Text('II. REKAPITULASI PEMASUKAN & PENGELUARAN PER KATEGORI', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(20),
              1: const pw.FlexColumnWidth(2.6),
              2: const pw.FixedColumnWidth(46),
              3: const pw.FixedColumnWidth(72),
              4: const pw.FixedColumnWidth(72),
              5: const pw.FixedColumnWidth(72),
              6: const pw.FixedColumnWidth(48),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
                children: [
                  cell('No', align: pw.Alignment.center, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Kategori Transaksi', bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Transaksi', align: pw.Alignment.center, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Pemasukan', align: pw.Alignment.centerRight, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Pengeluaran', align: pw.Alignment.centerRight, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Selisih / Netto', align: pw.Alignment.centerRight, bold: true, color: PdfColors.white, fontSize: 7),
                  cell('Porsi', align: pw.Alignment.centerRight, bold: true, color: PdfColors.white, fontSize: 7),
                ],
              ),
              ...recaps.asMap().entries.map((entry) {
                final idx = entry.key + 1;
                final r = entry.value;
                final pct = grandKeluar > 0 ? (r.totalPengeluaran / grandKeluar) * 100.0 : 0.0;
                return pw.TableRow(children: [
                  cell('$idx', align: pw.Alignment.center),
                  cell(r.kategori, bold: true),
                  cell('${r.jumlahTransaksi}', align: pw.Alignment.center),
                  cell(_fmtRp(r.totalPemasukan), align: pw.Alignment.centerRight),
                  cell(_fmtRp(r.totalPengeluaran), align: pw.Alignment.centerRight),
                  cell(_fmtRp(r.netto), align: pw.Alignment.centerRight, bold: true),
                  cell('${pct.toStringAsFixed(1)}%', align: pw.Alignment.centerRight),
                ]);
              }),
            ],
          ),
          pw.SizedBox(height: 22),

          // TANDA TANGAN 3 KOLOM
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Text('Mengetahui,', style: const pw.TextStyle(fontSize: 7.8)),
                    pw.Text('Ketua Kelompok Tani', style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Poktan "SRI MULYO"', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                    pw.SizedBox(height: 36),
                    pw.Text('( SAMSI )', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Text(' ', style: const pw.TextStyle(fontSize: 7.8)),
                    pw.Text('Pengelola / Penerima Kuasa', style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Poktan "SRI MULYO"', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                    pw.SizedBox(height: 36),
                    pw.Text('( SUPRIYANTO )', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  children: [
                    pw.Text('Kediren, $tglCetak', style: const pw.TextStyle(fontSize: 7.8)),
                    pw.Text('Bendahara Kelompok Tani', style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Poktan "SRI MULYO"', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
                    pw.SizedBox(height: 36),
                    pw.Text('( SUTIKNO )', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    return _savePdfFile('buku_kas_umum_poktan_srimulyo.pdf', bytes);
  }

  /// Ekspor Surat Kuasa Penggarap Format Resmi F4 (215 x 330 mm), Teks Vektor, Tanpa Materai
  static Future<File> generateSuratKuasaPenggarapPdf({
    required List<Penggarap> penggaraps,
    String titikSerah = 'UD Bumi Subur',
  }) async {
    final pdf = pw.Document();
    const f4Format = PdfPageFormat(215 * PdfPageFormat.mm, 330 * PdfPageFormat.mm);
    final titik = titikSerah.trim().isNotEmpty ? titikSerah.trim() : '...........................';

    pw.Widget idRow(String label, String val, {bool bold = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2.5),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 130,
              child: pw.Text(label, style: pw.TextStyle(font: pw.Font.times(), fontSize: 11)),
            ),
            pw.SizedBox(
              width: 12,
              child: pw.Text(':', style: pw.TextStyle(font: pw.Font.times(), fontSize: 11)),
            ),
            pw.Expanded(
              child: pw.Text(
                val.isNotEmpty ? val : '',
                style: pw.TextStyle(
                  font: bold ? pw.Font.timesBold() : pw.Font.times(),
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      );
    }

    for (final p in penggaraps) {
      pdf.addPage(
        pw.Page(
          pageFormat: f4Format,
          margin: const pw.EdgeInsets.fromLTRB(56, 42, 56, 36),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Center(
                    child: pw.Text(
                      'SURAT KUASA',
                      style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 14),
                    ),
                  ),
                  pw.SizedBox(height: 18),
                  pw.Text('Yang bertanda tangan di bawah ini:', style: pw.TextStyle(font: pw.Font.times(), fontSize: 11)),
                  pw.SizedBox(height: 6),
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 6),
                    child: pw.Column(
                      children: [
                        idRow('Nama', p.namaPemilik.toUpperCase(), bold: true),
                        idRow('Alamat', p.alamatPemilik, bold: true),
                        idRow('NIK', p.nikPemilik, bold: true),
                        idRow('No. HP', ''),
                        idRow('Nama Kelompok Tani', 'SRI MULYO', bold: true),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 12),
                  pw.Text('Bersama ini memberikan kuasa kepada:', style: pw.TextStyle(font: pw.Font.times(), fontSize: 11)),
                  pw.SizedBox(height: 6),
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 6),
                    child: pw.Column(
                      children: [
                        idRow('Nama', p.namaPenggarap.toUpperCase(), bold: true),
                        idRow('Alamat', p.alamatPenggarap),
                        idRow('NIK', p.nikPenggarap),
                        idRow('No. HP', ''),
                        idRow('Nama Kelompok Tani', 'SRI MULYO', bold: true),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text(
                    'Selanjutnya disebut sebagai Penerima Kuasa.',
                    style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 11),
                  ),
                  pw.SizedBox(height: 14),
                  pw.Text(
                    'Dengan ini saya selaku Pemberi Kuasa memberikan kuasa kepada Penerima Kuasa selaku Petani penggarap lahan yang saya miliki (jika pemberi kuasa Petani pemilik)/Petani yang menggantikan saya sebagai penggarap (jika pemberi kuasa penggarap lama) agar dapat melakukan penebusan Pupuk Bersubsidi di Titik Serah $titik hingga bulan Desember pada tahun berjalan.',
                    textAlign: pw.TextAlign.justify,
                    style: pw.TextStyle(font: pw.Font.times(), fontSize: 11, lineSpacing: 4),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'Demikian surat pernyataan ini saya buat dengan penuh kesadaran dan tanpa ada paksaan dari pihak manapun serta dapat digunakan sebagaimana mestinya.',
                    textAlign: pw.TextAlign.justify,
                    style: pw.TextStyle(font: pw.Font.times(), fontSize: 11, lineSpacing: 4),
                  ),
                ],
              ),
              pw.Column(
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text('Pihak Pertama', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                            pw.SizedBox(height: 44),
                            pw.Text('( ${p.namaPemilik.toUpperCase()} )', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                          ],
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text('Pihak Kedua', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                            pw.SizedBox(height: 44),
                            pw.Text('( ${p.namaPenggarap.toUpperCase()} )', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 16),
                  pw.Column(
                    children: [
                      pw.Text('Disetujui,', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                      pw.Text('Ketua', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                      pw.Text('Kelompok Tani SRI MULYO', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                      pw.SizedBox(height: 36),
                      pw.Text('( SAMSI )', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                    ],
                  ),
                  pw.SizedBox(height: 12),
                  pw.Text('Mengetahui', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                  pw.SizedBox(height: 6),
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text('Koordinator Penyuluh*)', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                            pw.Text('Kecamatan Lembeyan', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                            pw.SizedBox(height: 38),
                            pw.Text('( IIS SUGIARTI, SP )', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                            pw.Text('NIP. 19810425 201001 2 020', style: pw.TextStyle(font: pw.Font.times(), fontSize: 9.5)),
                          ],
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text('Aparat Pemerintah Daerah', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                            pw.Text('setempat (Kades/Lurah/Pejabat', style: pw.TextStyle(font: pw.Font.times(), fontSize: 9.5)),
                            pw.Text('terkait yang berwenang)', style: pw.TextStyle(font: pw.Font.times(), fontSize: 9.5)),
                            pw.SizedBox(height: 30),
                            pw.Text('( ..................................... )', style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 10.5)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final fileName = penggaraps.length == 1
        ? 'surat_kuasa_penggarap_${penggaraps.first.namaPemilik.replaceAll(RegExp(r'\s+'), '_')}_f4.pdf'
        : 'surat_kuasa_semua_penggarap_f4.pdf';
    final bytes = await pdf.save();
    return _savePdfFile(fileName, bytes);
  }

  static Future<File> _savePdfFile(String filename, Uint8List bytes) async {
    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        final file = File('${downloadDir.path}/$filename');
        await file.writeAsBytes(bytes);
        return file;
      }
    } catch (_) {}

    // Fallback ke penyimpanan internal aplikasi yang terdaftar di FileProvider
    final candidates = [
      '/data/user/0/com.poktan.srimulyo.poktan_srimulyo/files',
      '/data/data/com.poktan.srimulyo.poktan_srimulyo/files',
      Directory.systemTemp.path,
    ];
    for (final path in candidates) {
      try {
        final dir = Directory(path);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final file = File('${dir.path}/$filename');
        await file.writeAsBytes(bytes);
        return file;
      } catch (_) {}
    }

    final file = File('${Directory.systemTemp.path}/$filename');
    await file.writeAsBytes(bytes);
    return file;
  }
}
