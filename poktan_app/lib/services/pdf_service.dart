import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/farmer.dart';
import '../models/kloter.dart';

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
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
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
          // Tabel Data Petani (Admin: Sak, Giarno: Kg)
          pw.TableHelper.fromTextArray(
            headers: showSak
                ? [
                    'No',
                    'NIK',
                    'Nama Petani',
                    'Lahan (Ha)',
                    'Urea (Sak)',
                    'NPK (Sak)',
                    'Org (Sak)',
                    'Total Sak',
                    'Status Kios',
                  ]
                : [
                    'No',
                    'NIK',
                    'Nama Petani',
                    'Lahan (Ha)',
                    'Urea (Kg)',
                    'NPK (Kg)',
                    'Org (Kg)',
                    'Total (Kg)',
                    'Status Kios',
                  ],
            data: farmers.map((f) {
              if (showSak) {
                final u = f.ureaSakInt;
                final n = f.npkSakInt;
                final o = f.organikSakInt;
                return [
                  f.no,
                  f.maskedNik,
                  f.nama,
                  f.effectiveLahan.toStringAsFixed(2),
                  '$u',
                  '$n',
                  '$o',
                  '${u + n + o}',
                  f.isSudahAmbil ? 'SUDAH' : 'BELUM',
                ];
              } else {
                final u = f.ureaKgInt;
                final n = f.npkKgInt;
                final o = f.organikKgInt;
                return [
                  f.no,
                  f.maskedNik,
                  f.nama,
                  f.effectiveLahan.toStringAsFixed(2),
                  '$u',
                  '$n',
                  '$o',
                  '${u + n + o}',
                  f.isSudahAmbil ? 'SUDAH' : 'BELUM',
                ];
              }
            }).toList(),
            headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.green800),
            cellStyle: const pw.TextStyle(fontSize: 7),
            cellAlignment: pw.Alignment.centerLeft,
            cellAlignments: {
              0: pw.Alignment.center,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.center,
              5: pw.Alignment.center,
              6: pw.Alignment.center,
              7: pw.Alignment.center,
              8: pw.Alignment.center,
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
