import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/farmer.dart';
import '../models/kloter.dart';

class PdfService {
  /// Ekspor Laporan Penyaluran Pupuk ke berkas PDF
  static Future<File> generateLaporanPdf({
    required List<Farmer> farmers,
    required String filterStatus,
    required String filterKloter,
  }) async {
    final pdf = pw.Document();

    int totalUrea = 0;
    int totalNpk = 0;
    int totalOrg = 0;
    double totalHa = 0.0;

    for (final f in farmers) {
      totalUrea += int.tryParse(f.ureaSak) ?? 0;
      totalNpk += int.tryParse(f.npkSak) ?? 0;
      totalOrg += int.tryParse(f.organikSak) ?? 0;
      totalHa += f.effectiveLahan;
    }

    final now = DateTime.now();
    final tglCetak = '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';

    // Buat multi-page document dengan Kop Resmi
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
              'Halaman ${context.pageNumber} dari ${context.pagesCount} · Sistem Mobile Poktan Sri Mulyo (Developer: Abadi Jaya Copier)',
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey500),
            ),
          );
        },
        build: (pw.Context context) => [
          // Tabel Data Petani
          pw.TableHelper.fromTextArray(
            headers: [
              'No',
              'NIK',
              'Nama Petani',
              'Lahan (Ha)',
              'Urea (Sak)',
              'NPK (Sak)',
              'Org (Sak)',
              'Total Sak',
              'Status Kios',
            ],
            data: farmers.map((f) {
              final u = int.tryParse(f.ureaSak) ?? 0;
              final n = int.tryParse(f.npkSak) ?? 0;
              final o = int.tryParse(f.organikSak) ?? 0;
              return [
                f.no,
                f.maskedNik,
                f.nama,
                f.effectiveLahan.toStringAsFixed(2),
                '$u',
                '$n',
                '$o',
                '${u + n + o}',
                f.status.contains('SUDAH') ? 'SUDAH' : 'BELUM',
              ];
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

          // Ringkasan Rekapitulasi Box
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Total Petani: ${farmers.length} Orang', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Total Lahan: ${totalHa.toStringAsFixed(2)} Ha', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('• Urea (50kg)  : $totalUrea Sak (${totalUrea * 50} kg)', style: const pw.TextStyle(fontSize: 8)),
                    pw.Text('• NPK Phonska  : $totalNpk Sak (${totalNpk * 50} kg)', style: const pw.TextStyle(fontSize: 8)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('• Petroganik   : $totalOrg Sak (${totalOrg * 40} kg)', style: const pw.TextStyle(fontSize: 8)),
                    pw.Text('• Total Seluruh: ${totalUrea + totalNpk + totalOrg} Sak', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                  ],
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
  static Future<File> generateKloterPdf(KloterGroup kloter) async {
    final pdf = pw.Document();

    int totalUrea = 0;
    int totalNpk = 0;
    int totalOrg = 0;

    for (final f in kloter.members) {
      totalUrea += int.tryParse(f.ureaSak) ?? 0;
      totalNpk += int.tryParse(f.npkSak) ?? 0;
      totalOrg += int.tryParse(f.organikSak) ?? 0;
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
          // Identitas Penerima Kuasa
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('PENERIMA KUASA RESMI:', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 2),
                pw.Text('Nama Lengkap : SUPRIYANTO (Ketua Poktan Sri Mulyo)', style: const pw.TextStyle(fontSize: 8)),
                pw.Text('NIK          : 3520033010900002', style: const pw.TextStyle(fontSize: 8)),
                pw.Text('Alamat       : Dsn. Selungguh RT 006 RW 001 Ds. Kediren, Kec. Lembeyan, Magetan', style: const pw.TextStyle(fontSize: 8)),
                pw.Text('Pemberi Kuasa: ${kloter.pemberiKuasa.isNotEmpty ? kloter.pemberiKuasa : "-"} (${kloter.members.length} Petani Anggota)', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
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
              headers: ['No', 'Nama Petani', 'NIK', 'Lahan (Ha)', 'Urea (Sak)', 'NPK (Sak)', 'Total Sak', 'Paraf / Tanda Tangan'],
              data: kloter.members.asMap().entries.map((e) {
                final idx = e.key + 1;
                final f = e.value;
                final u = int.tryParse(f.ureaSak) ?? 0;
                final n = int.tryParse(f.npkSak) ?? 0;
                return [
                  '$idx',
                  f.nama,
                  f.nik,
                  f.effectiveLahan.toStringAsFixed(2),
                  '$u',
                  '$n',
                  '${u + n}',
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
                pw.Text('$totalUrea Sak Urea • $totalNpk Sak NPK Phonska • $totalOrg Sak Organik (Total: ${totalUrea + totalNpk + totalOrg} Sak)', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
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

  /// Ekspor Kartu Jatah Alokasi Petani ke format PDF Resmi (Ukuran A5) - Murni Data Google Sheets
  static Future<File> generateFarmerPdf(Farmer farmer, {String? kloterNama}) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    final tglCetak = '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
    final uSak = farmer.ureaSakInt;
    final nSak = farmer.npkSakInt;
    final oSak = farmer.organikSakInt;
    final totalSak = uSak + nSak + oSak;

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

              // Identitas Petani
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('NAMA PETANI : ${farmer.nama}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        if (farmer.no.isNotEmpty)
                          pw.Text('No. Urut: ${farmer.no}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                      ],
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text('NIK         : ${farmer.nik.isNotEmpty ? farmer.nik : "-"}', style: const pw.TextStyle(fontSize: 9)),
                    if (farmer.ibuKandung.isNotEmpty)
                      pw.Text('Ibu Kandung : ${farmer.ibuKandung.toUpperCase()}', style: const pw.TextStyle(fontSize: 8.5)),
                    pw.Text('Alamat      : ${farmer.displayAlamat}', style: const pw.TextStyle(fontSize: 8.5)),
                    pw.Text(
                      farmer.effectiveLahan > 0
                          ? 'Luas Lahan  : ${farmer.effectiveLahan.toStringAsFixed(2)} Ha (${(farmer.effectiveLahan * 700).toStringAsFixed(0)} Ru)'
                          : 'Luas Lahan  : ${farmer.displayLahanErdkk}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text('Kloter      : ${kloterNama ?? "Kloter e-RDKK Poktan Sri Mulyo"}', style: const pw.TextStyle(fontSize: 9)),
                    pw.Text('Status Kios : ${farmer.status.isNotEmpty ? farmer.status : "-"}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: farmer.isSudahAmbil ? PdfColors.green900 : PdfColors.orange800)),
                    if (farmer.hasUang)
                      pw.Text('Nominal     : ${farmer.uang}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                    if (farmer.ket.isNotEmpty)
                      pw.Text('Catatan     : ${farmer.ket}', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800)),
                  ],
                ),
              ),

              pw.SizedBox(height: 12),

              // Tabel Jatah Pupuk (Murni Kolom G-L Sheet ALOKASI PEMBAGIAN)
              pw.Text('RINCIAN KUOTA PUPUK BERSUBSIDI (SHEET ALOKASI PEMBAGIAN):', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headers: ['Jenis Pupuk', 'Alokasi (Kg)', 'Jatah Fisik (Sak)'],
                data: [
                  ['Urea (50 kg)', farmer.urea.isEmpty ? '-' : '${farmer.urea} kg', '$uSak Sak'],
                  ['NPK Phonska (50 kg)', farmer.npk.isEmpty ? '-' : '${farmer.npk} kg', '$nSak Sak'],
                  ['Organik (40 kg)', farmer.organik.isEmpty ? '-' : '${farmer.organik} kg', '$oSak Sak'],
                  ['TOTAL KESELURUHAN', '-', '$totalSak Sak'],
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
