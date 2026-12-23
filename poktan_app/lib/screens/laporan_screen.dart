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

class _LaporanScreenState extends State<LaporanScreen> with SingleTickerProviderStateMixin {
  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();

  late TabController _tabController;
  String _filterStatus = 'SEMUA';
  String _filterKloter = 'SEMUA';
  final TextEditingController _searchController = TextEditingController();
  bool _isSyncing = false;
  bool _isGeneratingKiosPdf = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _dataService.addListener(_onDataChanged);
  }

  @override
  void dispose() {
    _dataService.removeListener(_onDataChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshLive() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final ok = await _dataService.syncOnline();
    if (!mounted) return;
    setState(() => _isSyncing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Data Laporan Kios berhasil disinkronkan dari Google Sheets!'
            : 'Gagal sinkronisasi, menampilkan data tersimpan.'),
        backgroundColor: ok ? GojekColors.primaryDark : Colors.orange,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _fmtNum(int n) {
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

  String _fmtRp(int n) => 'Rp ${_fmtNum(n)}';

  /// Hitung seluruh metrik 5 poin Laporan Ringkasan ke Kios (identik dengan web laporan.html)
  Map<String, dynamic> _computeKiosSummary() {
    final farmers = _dataService.farmers;

    KiosCategoryRecap sumList(List<Farmer> list) {
      int uSak = 0, pSak = 0, oSak = 0;
      int uKg = 0, pKg = 0, oKg = 0;
      for (final f in list) {
        uSak += f.ureaSakInt;
        pSak += f.npkSakInt;
        oSak += f.organikSakInt;
        uKg += f.ureaKgInt;
        pKg += f.npkKgInt;
        oKg += f.organikKgInt;
      }
      return KiosCategoryRecap(
        orang: list.length,
        ureaSak: uSak,
        npkSak: pSak,
        organikSak: oSak,
        ureaKg: uKg,
        npkKg: pKg,
        organikKg: oKg,
      );
    }

    // 1. STATUS SURAT KUASA (Tag SURAT KUASA pada kolom Status ALOKASI PEMBAGIAN)
    final listStatusKuasa = farmers.where((f) => f.status.toUpperCase().contains('SURAT KUASA')).toList();
    final statusSuratKuasa = sumList(listStatusKuasa);

    // 2. FOTO KIOS (Tag FOTO DI KIOS / FOTO pada kolom Status ALOKASI PEMBAGIAN)
    final listFotoKios = farmers.where((f) => f.status.toUpperCase().contains('FOTO')).toList();
    final fotoKios = sumList(listFotoKios);

    // 3. SURAT KUASA (Rombongan Kloter 1–10 dari REKAP_KLOTER_CETAK)
    final kloters = _dataService.kloters;
    int klOrang = 0, klTerisi = 0;
    int klUKg = 0, klPKg = 0, klOKg = 0;
    int klSakRiil = 0;
    final Set<String> kloterNikSet = {};

    for (final k in kloters) {
      if (k.members.isNotEmpty) klTerisi++;
      klOrang += k.totalPetani;
      klUKg += k.totalUreaKg;
      klPKg += k.totalNpkKg;
      klOKg += k.totalOrganikKg;
      klSakRiil += k.totalSak;
      for (final m in k.members) {
        final clean = m.nik.replaceAll("'", '').trim();
        if (clean.isNotEmpty) kloterNikSet.add(clean);
      }
    }

    final klUSakEq = (klUKg / 50.0).round();
    final klPSakEq = (klPKg / 50.0).round();
    final klOSakEq = (klOKg / 40.0).round();

    final suratKuasaKloter = KiosCategoryRecap(
      orang: klOrang,
      ureaSak: klUSakEq,
      npkSak: klPSakEq,
      organikSak: klOSakEq,
      ureaKg: klUKg,
      npkKg: klPKg,
      organikKg: klOKg,
    );

    final overlapFoto = listFotoKios.where((f) => kloterNikSet.contains(f.nik.replaceAll("'", '').trim())).length;
    final overlapStatus = listStatusKuasa.where((f) => kloterNikSet.contains(f.nik.replaceAll("'", '').trim())).length;
    final notes = <String>[];
    if (overlapFoto > 0) notes.add('$overlapFoto petani Foto Kios juga terdaftar di Kloter 1-10');
    if (overlapStatus > 0) notes.add('$overlapStatus petani Status Surat Kuasa juga terdaftar di Kloter 1-10');

    // 4 & 5. Pupuk Masuk Poktan & Uang DP / Lebih / Kurang Bayar
    final dropGudang = _dataService.dropGudang;
    final totMasukKg = dropGudang.items.fold<int>(0, (s, d) => s + (d.terkirimSak * d.kemasanKg));
    final selisih = dropGudang.totalTagihan - dropGudang.dpDisetor;

    return {
      'statusSuratKuasa': statusSuratKuasa,
      'fotoKios': fotoKios,
      'suratKuasaKloter': suratKuasaKloter,
      'kloterTerisi': klTerisi,
      'kloterTotalCount': kloters.isEmpty ? 10 : kloters.length,
      'kloterSakRiil': klSakRiil,
      'overlapNote': notes.join('; '),
      'dropGudang': dropGudang,
      'totMasukKg': totMasukKg,
      'selisih': selisih,
    };
  }

  Future<void> _unduhLaporanKiosPdf() async {
    if (_isGeneratingKiosPdf) return;
    setState(() => _isGeneratingKiosPdf = true);
    try {
      final data = _computeKiosSummary();
      final file = await PdfService.generateLaporanKiosPdf(
        statusSuratKuasa: data['statusSuratKuasa'] as KiosCategoryRecap,
        fotoKios: data['fotoKios'] as KiosCategoryRecap,
        suratKuasaKloter: data['suratKuasaKloter'] as KiosCategoryRecap,
        kloterTerisi: data['kloterTerisi'] as int,
        kloterTotalCount: data['kloterTotalCount'] as int,
        kloterSakRiil: data['kloterSakRiil'] as int,
        dropGudang: data['dropGudang'],
        overlapNote: data['overlapNote'] as String,
      );

      if (!mounted) return;
      _showPdfReadySheet(
        title: 'Laporan Ringkasan Kios (A4) Siap',
        subtitle: 'Dokumen PDF A4 lengkap 5 poin (Status Surat Kuasa, Foto Kios, Surat Kuasa Kloter, Pupuk Masuk Poktan, & Keuangan DP/Lebih/Kurang Bayar) tersimpan di:\n${file.path}',
        file: file,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat PDF Laporan Kios: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingKiosPdf = false);
    }
  }

  void _salinLaporanKiosWA() {
    final data = _computeKiosSummary();
    final s1 = data['statusSuratKuasa'] as KiosCategoryRecap;
    final s2 = data['fotoKios'] as KiosCategoryRecap;
    final s3 = data['suratKuasaKloter'] as KiosCategoryRecap;
    final klTerisi = data['kloterTerisi'] as int;
    final drop = _dataService.dropGudang;
    final totMasukKg = data['totMasukKg'] as int;
    final selisih = data['selisih'] as int;
    final statusTxt = selisih == 0
        ? 'LUNAS'
        : (selisih < 0 ? 'LEBIH BAYAR (DEPOSIT DI KIOS)' : 'KURANG BAYAR (SISA TAGIHAN)');

    final now = DateTime.now();
    final tgl = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final dropLines = drop.items
        .map((d) => '   • ${d.shortJenis}: ${_fmtNum(d.terkirimSak)} Sak (${_fmtNum(d.terkirimSak * d.kemasanKg)} Kg) = ${_fmtRp(d.totalTagihan)}')
        .join('\n');

    final text = '''*LAPORAN RINGKASAN PENEBUSAN & KEUANGAN KE KIOS*
*POKTAN "SRI MULYO" - DESA KEDIREN (MT III 2026)*
Tanggal: $tgl
========================================
1. *STATUS SURAT KUASA* : ${s1.orang} Orang | ${_fmtNum(s1.totalSak)} Sak | ${_fmtNum(s1.totalKg)} Kg
   (Urea: ${s1.ureaSak} Sak/${_fmtNum(s1.ureaKg)} Kg · NPK: ${s1.npkSak} Sak/${_fmtNum(s1.npkKg)} Kg · Org: ${s1.organikSak} Sak/${_fmtNum(s1.organikKg)} Kg)
2. *FOTO KIOS* : ${s2.orang} Orang | ${_fmtNum(s2.totalSak)} Sak | ${_fmtNum(s2.totalKg)} Kg
   (Urea: ${s2.ureaSak} Sak/${_fmtNum(s2.ureaKg)} Kg · NPK: ${s2.npkSak} Sak/${_fmtNum(s2.npkKg)} Kg · Org: ${s2.organikSak} Sak/${_fmtNum(s2.organikKg)} Kg)
3. *SURAT KUASA (KLOTER 1-10)* : ${s3.orang} Orang ($klTerisi Kloter) | ${_fmtNum(s3.totalSak)} Sak | ${_fmtNum(s3.totalKg)} Kg
   (Urea: ${s3.ureaSak} Sak/${_fmtNum(s3.ureaKg)} Kg · NPK: ${s3.npkSak} Sak/${_fmtNum(s3.npkKg)} Kg · Org: ${s3.organikSak} Sak/${_fmtNum(s3.organikKg)} Kg)
----------------------------------------
4. *JUMLAH PUPUK MASUK KE POKTAN* : *${_fmtNum(drop.totalTerkirimSak)} Sak* (*${_fmtNum(totMasukKg)} Kg*)
$dropLines
----------------------------------------
5. *REKAP KEUANGAN & UANG DP KIOS*
   • Total Tagihan Pupuk Masuk : ${_fmtRp(drop.totalTagihan)}
   • Jumlah Uang DP Disetor    : ${_fmtRp(drop.dpDisetor)}
   • Status Pembayaran         : *$statusTxt ${_fmtRp(selisih.abs())}*
========================================
Sumber: Aplikasi Mobile Poktan Sri Mulyo''';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ringkasan Laporan Kios berhasil disalin! Siap kirim ke WhatsApp Kios.'),
        backgroundColor: GojekColors.primaryDark,
      ),
    );
  }

  void _showPdfReadySheet({
    required String title,
    required String subtitle,
    required File file,
  }) {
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
            Row(
              children: [
                const Icon(Icons.check_circle, color: GojekColors.primary, size: 24),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900))),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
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
                label: const Text('Buka / Cetak Berkas PDF Sekarang', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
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
  }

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
      _showPdfReadySheet(
        title: 'Laporan PDF Resmi Siap',
        subtitle: 'Dokumen resmi dengan KOP dan tanda tangan telah disimpan di:\n${file.path}',
        file: file,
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
    final farmers = _dataService.allFarmers;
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
      if (_filterStatus == 'BELUM_KTP' && !f.hasBelumSetorKtp) return false;
      if (_filterStatus == 'KUASA' && !f.hasSuratKuasa) return false;
      if (_filterStatus == 'FOTO' && !f.hasFotoDiKios) return false;
      if (_filterStatus == 'SUDAH_BAYAR' && !f.hasSudahBayar) return false;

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
        final internalDir = Directory('/data/user/0/com.poktan.srimulyo.poktan_srimulyo/files');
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
    final isKiosTab = _tabController.index == 0;

    return Scaffold(
      backgroundColor: GojekColors.background,
      appBar: AppBar(
        title: const Text('GoLaporan · Dokumen Laporan Resmi'),
        actions: [
          IconButton(
            icon: _isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primary),
                  )
                : const Icon(Icons.sync, color: GojekColors.primary),
            tooltip: 'Sinkronkan Google Sheets',
            onPressed: _isSyncing ? null : _refreshLive,
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf, color: Colors.redAccent),
            tooltip: isKiosTab ? 'Unduh PDF A4 Laporan Kios' : 'Unduh Laporan PDF Filter',
            onPressed: isKiosTab ? _unduhLaporanKiosPdf : _unduhLaporanPdf,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: GojekColors.primaryDark,
          unselectedLabelColor: GojekColors.textSecondary,
          indicatorColor: GojekColors.primary,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
          tabs: const [
            Tab(icon: Icon(Icons.storefront_rounded, size: 18), text: 'Ringkasan Kios (A4)'),
            Tab(icon: Icon(Icons.filter_alt_rounded, size: 18), text: 'Filter Petani'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildRingkasanKiosTab(),
          _buildFilterPetaniTab(),
        ],
      ),
    );
  }

  Widget _buildRingkasanKiosTab() {
    final data = _computeKiosSummary();
    final s1 = data['statusSuratKuasa'] as KiosCategoryRecap;
    final s2 = data['fotoKios'] as KiosCategoryRecap;
    final s3 = data['suratKuasaKloter'] as KiosCategoryRecap;
    final klTerisi = data['kloterTerisi'] as int;
    final klTotal = data['kloterTotalCount'] as int;
    final klSakRiil = data['kloterSakRiil'] as int;
    final overlapNote = data['overlapNote'] as String;
    final drop = _dataService.dropGudang;
    final totMasukKg = data['totMasukKg'] as int;
    final selisih = data['selisih'] as int;
    final isLebihBayar = selisih < 0;
    final isLunas = selisih == 0;
    final nominalSelisih = selisih.abs();

    final gabOrang = s1.orang + s2.orang + s3.orang;
    final gabTotSak = s1.totalSak + s2.totalSak + s3.totalSak;
    final gabTotKg = s1.totalKg + s2.totalKg + s3.totalKg;

    final Color statusColor = isLunas
        ? GojekColors.primaryDark
        : (isLebihBayar ? const Color(0xFF1565C0) : const Color(0xFFC62828));
    final Color statusBg = isLunas
        ? const Color(0xFFE8F5E9)
        : (isLebihBayar ? const Color(0xFFE3F2FD) : const Color(0xFFFFEBEE));
    final String statusLabel = isLunas
        ? 'LUNAS'
        : (isLebihBayar ? 'LEBIH BAYAR (DEPOSIT DI KIOS)' : 'KURANG BAYAR (SISA TAGIHAN)');

    return RefreshIndicator(
      onRefresh: _refreshLive,
      color: GojekColors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // Banner Aksi Utama: Unduh PDF A4 & Salin WA Kios
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF007A3D), Color(0xFF00AA13)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(color: GojekColors.primary.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 4)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Laporan Ringkasan ke Kios',
                            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
                          ),
                          Text(
                            drop.isLive ? 'Sinkron Live Google Sheets · Format A4' : 'Data Tersimpan · Tarik ke bawah untuk sinkron',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: SizedBox(
                        height: 40,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: GojekColors.primaryDark,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                            elevation: 0,
                          ),
                          icon: _isGeneratingKiosPdf
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primaryDark),
                                )
                              : const Icon(Icons.picture_as_pdf, size: 17, color: Colors.redAccent),
                          label: Text(
                            _isGeneratingKiosPdf ? 'Menyusun PDF...' : 'Cetak / PDF A4 Kios',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                          ),
                          onPressed: _isGeneratingKiosPdf ? null : _unduhLaporanKiosPdf,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: SizedBox(
                        height: 40,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white, width: 1.4),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                          ),
                          icon: const Icon(Icons.chat, size: 16),
                          label: const Text('Salin WA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          onPressed: _salinLaporanKiosWA,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // POIN 1: STATUS SURAT KUASA
          _buildKiosCategoryCard(
            number: '1',
            title: 'STATUS SURAT KUASA',
            subtitle: 'Petani bertanda status "Surat Kuasa" (Alokasi Pembagian)',
            accentColor: const Color(0xFFE65100),
            bgTint: const Color(0xFFFFF3E0),
            recap: s1,
          ),

          const SizedBox(height: 10),

          // POIN 2: FOTO KIOS
          _buildKiosCategoryCard(
            number: '2',
            title: 'FOTO KIOS',
            subtitle: 'Petani bertanda status "Foto di Kios" (Alokasi Pembagian)',
            accentColor: const Color(0xFF0277BD),
            bgTint: const Color(0xFFE1F5FE),
            recap: s2,
          ),

          const SizedBox(height: 10),

          // POIN 3: SURAT KUASA (KLOTER 1-10)
          _buildKiosCategoryCard(
            number: '3',
            title: 'SURAT KUASA (KLOTER 1–$klTotal)',
            subtitle: '$klTerisi Kloter terisi • Ekuiv. Sak 50/50/40 Kg (Riil pembagian: ${_fmtNum(klSakRiil)} Sak)',
            accentColor: const Color(0xFF6A1B9A),
            bgTint: const Color(0xFFF3E5F5),
            recap: s3,
          ),

          const SizedBox(height: 10),

          // Total Akumulasi Poin 1+2+3
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('TOTAL AKUMULASI (POIN 1+2+3)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
                    Text('$gabOrang Orang', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: GojekColors.primaryDark)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${_fmtNum(gabTotSak)} Sak  •  ${_fmtNum(gabTotKg)} Kg',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                ),
                if (overlapNote.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('* Catatan: $overlapNote', style: const TextStyle(fontSize: 10.5, color: GojekColors.textSecondary, fontStyle: FontStyle.italic)),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // POIN 4: JUMLAH PUPUK MASUK KE POKTAN
          Container(
            padding: const EdgeInsets.all(15),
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
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: GojekColors.primarySoft, borderRadius: BorderRadius.circular(8)),
                      child: const Text('4', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: GojekColors.primaryDark)),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('JUMLAH PUPUK MASUK KE POKTAN', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
                          Text('Realisasi kiriman / drop gudang dari Kios', style: TextStyle(fontSize: 10.5, color: GojekColors.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...drop.items.map((d) {
                  final kg = d.terkirimSak * d.kemasanKg;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: GojekColors.background,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: GojekColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${d.shortJenis} (${d.kemasanKg} kg)', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                              const SizedBox(height: 2),
                              Text(
                                'Alokasi: ${d.alokasiSak} Sak · Belum kirim: ${d.sisaSak} Sak',
                                style: const TextStyle(fontSize: 10.5, color: GojekColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${_fmtNum(d.terkirimSak)} Sak (${_fmtNum(kg)} Kg)',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: GojekColors.primaryDark),
                            ),
                            const SizedBox(height: 2),
                            Text(_fmtRp(d.totalTagihan), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.textPrimary)),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: GojekColors.primarySoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('TOTAL MASUK POKTAN', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: GojekColors.primaryDark)),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${_fmtNum(drop.totalTerkirimSak)} Sak  (${_fmtNum(totMasukKg)} Kg)',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: GojekColors.primaryDark),
                          ),
                          Text(
                            'Tagihan: ${_fmtRp(drop.totalTagihan)}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.textPrimary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // POIN 5: JUMLAH UANG DP / LEBIH / KURANG BAYAR
          Container(
            padding: const EdgeInsets.all(15),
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
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(8)),
                      child: Text('5', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: statusColor)),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('JUMLAH UANG DP / LEBIH / KURANG BAYAR', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
                          Text('Rekapitulasi pembayaran Poktan ke Kios Resmi', style: TextStyle(fontSize: 10.5, color: GojekColors.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildMoneyRow('Total Tagihan Pupuk Masuk', _fmtRp(drop.totalTagihan), GojekColors.textPrimary),
                const SizedBox(height: 6),
                _buildMoneyRow('Jumlah Uang DP / Setoran ke Kios', _fmtRp(drop.dpDisetor), GojekColors.primaryDark),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          statusLabel,
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: statusColor),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _fmtRp(nominalSelisih),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: statusColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoneyRow(String label, String value, Color valColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12, color: GojekColors.textSecondary, fontWeight: FontWeight.w600))),
        Text(value, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: valColor)),
      ],
    );
  }

  Widget _buildKiosCategoryCard({
    required String number,
    required String title,
    required String subtitle,
    required Color accentColor,
    required Color bgTint,
    required KiosCategoryRecap recap,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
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
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: bgTint, borderRadius: BorderRadius.circular(8)),
                child: Text(number, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: accentColor)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
                    Text(subtitle, style: const TextStyle(fontSize: 10.5, color: GojekColors.textSecondary)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: bgTint, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  '${recap.orang} Orang',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: accentColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: GojekColors.divider),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildPupukMiniBox('Urea (50kg)', '${_fmtNum(recap.ureaSak)} Sak', '${_fmtNum(recap.ureaKg)} Kg', Colors.green.shade800)),
              const SizedBox(width: 6),
              Expanded(child: _buildPupukMiniBox('NPK (50kg)', '${_fmtNum(recap.npkSak)} Sak', '${_fmtNum(recap.npkKg)} Kg', Colors.orange.shade800)),
              const SizedBox(width: 6),
              Expanded(child: _buildPupukMiniBox('Organik (40kg)', '${_fmtNum(recap.organikSak)} Sak', '${_fmtNum(recap.organikKg)} Kg', Colors.brown.shade700)),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(color: bgTint.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('TOTAL PUPUK', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accentColor)),
                Text(
                  '${_fmtNum(recap.totalSak)} Sak   •   ${_fmtNum(recap.totalKg)} Kg',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: accentColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPupukMiniBox(String title, String sak, String kg, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: GojekColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GojekColors.border),
      ),
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: GojekColors.textSecondary), overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(sak, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color)),
          Text(kg, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: GojekColors.textPrimary)),
        ],
      ),
    );
  }

  Widget _buildFilterPetaniTab() {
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

    return Column(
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
                        DropdownMenuItem(value: 'BELUM_KTP', child: Text('Belum Setor KTP', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 'KUASA', child: Text('Surat Kuasa', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 'FOTO', child: Text('Foto di Kios', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 'SUDAH_BAYAR', child: Text('Sudah Bayar', style: TextStyle(fontSize: 12))),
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
