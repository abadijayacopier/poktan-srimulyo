import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../models/farmer.dart';
import '../models/kloter.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../services/pdf_service.dart';
import '../services/update_service.dart';
import '../widgets/farmer_card.dart';

class KloterScreen extends StatefulWidget {
  final bool openTambahModalOnStart;

  const KloterScreen({super.key, this.openTambahModalOnStart = false});

  @override
  State<KloterScreen> createState() => _KloterScreenState();
}

class _KloterScreenState extends State<KloterScreen> {
  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();
  int _selectedKloterIndex = 0;
  bool _isSyncing = false;
  bool _showKomparasiDetail = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_dataService.hasOnlineSynced && !_dataService.isLoading) {
        _dataService.syncOnline();
      }
      if (widget.openTambahModalOnStart && _authService.isAdmin && mounted) {
        _showTambahKloterModal();
      }
    });
  }

  void _unduhKloterPdf(KloterGroup kloter) async {
    if (kloter.isKosong) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kloter 10 masih kosong / cadangan, belum ada anggota untuk dicetak.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    try {
      final file = await PdfService.generateKloterPdf(kloter, showSak: _authService.isAdmin);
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
              Row(
                children: [
                  const Icon(Icons.check_circle, color: GojekColors.primary, size: 24),
                  const SizedBox(width: 10),
                  Text('PDF Surat Kuasa ${kloter.nama} Siap', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Berkas PDF resmi (Format F4/Folio) telah dibuat di:\n${file.path}',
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

  void _showSuratKuasaModal(KloterGroup kloter) {
    final showSak = _authService.isAdmin;
    int totalUrea = 0;
    int totalNpk = 0;
    int totalOrg = 0;

    for (final f in kloter.members) {
      totalUrea += showSak ? f.ureaSakInt : f.ureaKgInt;
      totalNpk += showSak ? f.npkSakInt : f.npkKgInt;
      totalOrg += showSak ? f.organikSakInt : f.organikKgInt;
    }
    final unit = showSak ? 'Sak' : 'kg';

    final memberLines = kloter.members.asMap().entries.map((e) {
      final f = e.value;
      return showSak
          ? '${e.key + 1}. ${f.nama} (NIK: ${f.nik}) - Urea: ${f.ureaSakInt} Sak, NPK: ${f.npkSakInt} Sak'
          : '${e.key + 1}. ${f.nama} (NIK: ${f.nik}) - Urea: ${f.ureaKgInt} kg, NPK: ${f.npkKgInt} kg';
    }).join('\n');

    final draft = '''SURAT KUASA PENEBUSAN PUPUK BERSUBSIDI
KELOMPOK TANI "SRI MULYO" DESA KEDIREN
FORMAT RESMI F4 - ${kloter.nama.toUpperCase()} (MT3 2026)
===================================================

PENERIMA KUASA:
Nama Lengkap : SUPRIYANTO
NIK          : 3520033010900002
Kelompok     : POKTAN SRI MULYO
Alamat       : DSN SELUNGGUH RT 006 RW 001 DESA KEDIREN, KEC. LEMBEYAN, KAB. MAGETAN

PEMBERI KUASA (${kloter.members.length} Petani Anggota ${kloter.nama}):
$memberLines

---------------------------------------------------
TOTAL ALOKASI ${kloter.nama.toUpperCase()}:
• Total Urea    : $totalUrea $unit
• Total NPK     : $totalNpk $unit
• Total Organik : $totalOrg $unit
• Total Pupuk   : ${totalUrea + totalNpk + totalOrg} $unit
===================================================
Titik Serah : Kios Resmi Poktan Sri Mulyo, Kediren
Tanggal     : ${kloter.tanggal}''';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: GojekColors.border, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Surat Kuasa ${kloter.nama}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: GojekColors.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: GojekColors.border),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    draft,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: GojekColors.textPrimary, height: 1.4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: GojekColors.primary),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.copy, size: 18, color: GojekColors.primary),
                    label: const Text('Salin Teks', style: TextStyle(color: GojekColors.primary, fontWeight: FontWeight.w700)),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: draft));
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Surat kuasa kloter berhasil disalin!'), backgroundColor: GojekColors.primaryDark),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.chat, size: 18, color: Colors.white),
                    label: const Text('Bagikan WA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: draft));
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Teks siap dibagikan ke grup WhatsApp Kloter!'), backgroundColor: Color(0xFF25D366)),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _unduhRekapKloterCsv({bool allKloters = true}) async {
    final kloters = _dataService.getKloters();
    final showSak = _authService.isAdmin;
    final buffer = StringBuffer();
    buffer.writeln(
      showSak
          ? 'Kloter,No,NIK,Nama Petani,Luas Lahan (Ha),Urea (Sak),NPK Phonska (Sak),Petroganik (Sak),Total Alokasi (Sak),Status Kios,Penerima Kuasa'
          : 'Kloter,No,NIK,Nama Petani,Luas Lahan (Ha),Urea (Kg),NPK Phonska (Kg),Petroganik (Kg),Total Alokasi (Kg),Status Kios,Penerima Kuasa',
    );

    final targetKloters = allKloters
        ? kloters
        : (_selectedKloterIndex < kloters.length ? [kloters[_selectedKloterIndex]] : kloters);

    int grandUrea = 0;
    int grandNpk = 0;
    int grandOrg = 0;
    int grandPetani = 0;

    for (final k in targetKloters) {
      for (final f in k.members) {
        final u = showSak ? f.ureaSakInt : f.ureaKgInt;
        final n = showSak ? f.npkSakInt : f.npkKgInt;
        final o = showSak ? f.organikSakInt : f.organikKgInt;
        grandUrea += u;
        grandNpk += n;
        grandOrg += o;
        grandPetani++;

        buffer.writeln('"${k.nama}",${f.no},"${f.nik}","${f.nama}",${f.effectiveLahan},$u,$n,$o,${u + n + o},"${f.status}","SUPRIYANTO"');
      }
    }
    buffer.writeln('"TOTAL REKAP",-,$grandPetani Petani,"Semua Anggota",-,$grandUrea,$grandNpk,$grandOrg,${grandUrea + grandNpk + grandOrg},"-","SUPRIYANTO"');

    final csvContent = buffer.toString();
    final filename = allKloters ? 'rekap_10_kloter_poktan_srimulyo.csv' : 'rekap_${targetKloters.first.nama.toLowerCase().replaceAll(" ", "_")}_srimulyo.csv';
    String savedLocation = '';

    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        final file = File('${downloadDir.path}/$filename');
        await file.writeAsString(csvContent);
        savedLocation = file.path;
      } else {
        final internalDir = Directory('/data/data/com.example.poktan_srimulyo/files');
        if (!await internalDir.exists()) {
          await internalDir.create(recursive: true);
        }
        final file = File('${internalDir.path}/$filename');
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
            Row(
              children: [
                const Icon(Icons.check_circle, color: GojekColors.primary, size: 24),
                const SizedBox(width: 10),
                Text(
                  allKloters ? 'Rekap 10 Kloter (CSV) Siap' : 'Rekap ${targetKloters.first.nama} (CSV) Siap',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Lokasi File: $savedLocation\nTotal: $grandPetani Petani · Penerima Kuasa: SUPRIYANTO',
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
                      content: Text('Data CSV Kloter berhasil disalin! Siap dibuka di Excel / Google Sheets.'),
                      backgroundColor: GojekColors.primaryDark,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            if (!allKloters)
              SizedBox(
                width: double.infinity,
                height: 42,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: GojekColors.primary),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.download, size: 18, color: GojekColors.primary),
                  label: const Text('Unduh Seluruh 10 Kloter (195 Petani)', style: TextStyle(color: GojekColors.primary, fontWeight: FontWeight.w800, fontSize: 12)),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _unduhRekapKloterCsv(allKloters: true);
                  },
                ),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _syncKloterOnline() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _dataService.syncOnline();
    if (mounted) {
      setState(() => _isSyncing = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(ok
              ? 'Data Kloter 1–10 berhasil disinkronkan dari Google Sheets!'
              : 'Gagal terhubung ke Google Sheets, menampilkan data tersimpan.'),
          backgroundColor: ok ? GojekColors.primaryDark : GojekColors.orange,
        ),
      );
    }
  }

  /// Modal Tambah Anggota Kloter persis aplikasi web (openModalKloter & prosesSimpanKloter di index.html & Code.gs)
  void _showTambahKloterModal({KloterGroup? preferredKloter}) {
    if (!_authService.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akses dibatasi: hanya Administrator yang dapat menambah anggota kloter.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final kloters = _dataService.getKloters();
    if (kloters.isEmpty) return;

    // Pilih kloter default: preferred -> kloter aktif jika < 20 -> kloter pertama yang < 20 -> kloter terakhir
    int targetKloterIdx = 0;
    if (preferredKloter != null) {
      final idx = kloters.indexWhere((k) => k.nomor == preferredKloter.nomor);
      if (idx >= 0) targetKloterIdx = idx;
    } else if (_selectedKloterIndex < kloters.length && kloters[_selectedKloterIndex].members.length < 20) {
      targetKloterIdx = _selectedKloterIndex;
    } else {
      final openIdx = kloters.indexWhere((k) => k.members.length < 20);
      targetKloterIdx = openIdx >= 0 ? openIdx : kloters.length - 1;
    }

    final searchCtrl = TextEditingController();
    bool onlyNotInKloter = true;
    Farmer? selectedFarmer;
    bool isSaving = false;
    String? modalError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final liveKloters = _dataService.getKloters();
          final safeTargetIdx = targetKloterIdx < liveKloters.length ? targetKloterIdx : 0;
          final targetKloter = liveKloters[safeTargetIdx];
          final isTargetFull = targetKloter.members.length >= 20;

          final allErdkk = _dataService.farmers;
          final query = searchCtrl.text.trim().toLowerCase();

          final eligibleCount = allErdkk.where((f) {
            final st = _dataService.getKloterStatusForNik(f.nik).toLowerCase();
            return !st.contains('kloter');
          }).length;

          final filteredFarmers = allErdkk.where((f) {
            final st = _dataService.getKloterStatusForNik(f.nik);
            final inKloter = st.toLowerCase().contains('kloter');
            if (onlyNotInKloter && inKloter) return false;
            if (query.isEmpty) return true;
            return f.nama.toLowerCase().contains(query) ||
                f.nik.toLowerCase().contains(query) ||
                f.no.toLowerCase().contains(query);
          }).toList();

          String? existingKloterOfSelected;
          bool selectedAlreadyInKloter = false;
          if (selectedFarmer != null) {
            final st = _dataService.getKloterStatusForNik(selectedFarmer!.nik);
            if (st.toLowerCase().contains('kloter')) {
              selectedAlreadyInKloter = true;
              existingKloterOfSelected = st;
            }
          }

          final canSubmit = selectedFarmer != null &&
              selectedFarmer!.nik.trim().isNotEmpty &&
              !isTargetFull &&
              !selectedAlreadyInKloter &&
              !isSaving;

          return Container(
            height: MediaQuery.of(context).size.height * 0.90,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle & Title Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(color: GojekColors.border, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: GojekColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.group_add, color: GojekColors.primaryDark, size: 22),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tambah Petani ke Kloter',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                                ),
                                Text(
                                  'Tulis langsung ke Sheet KLOTER & REKAP_KLOTER_CETAK',
                                  style: TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: isSaving ? null : () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Container(height: 1, color: GojekColors.divider),

                // Step 1: Pilih Kloter Tujuan
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '1. Pilih Kloter Tujuan (Maks 20/Kloter)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isTargetFull ? Colors.red.shade50 : GojekColors.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isTargetFull
                              ? 'PENUH (${targetKloter.members.length}/20)'
                              : 'Sisa ${20 - targetKloter.members.length} Slot',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: isTargetFull ? Colors.red.shade700 : GojekColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(
                  height: 44,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: liveKloters.length,
                    itemBuilder: (_, idx) {
                      final k = liveKloters[idx];
                      final isSelected = idx == safeTargetIdx;
                      final full = k.members.length >= 20;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${k.nama} (${k.members.length}/20)'),
                          selected: isSelected,
                          selectedColor: full ? Colors.red.shade600 : GojekColors.primary,
                          backgroundColor: full ? Colors.grey.shade100 : GojekColors.background,
                          labelStyle: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isSelected
                                ? Colors.white
                                : (full ? GojekColors.textMuted : GojekColors.textPrimary),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: isSelected
                                  ? (full ? Colors.red.shade600 : GojekColors.primary)
                                  : GojekColors.border,
                            ),
                          ),
                          onSelected: (_) {
                            setModalState(() {
                              targetKloterIdx = idx;
                              modalError = null;
                            });
                          },
                        ),
                      );
                    },
                  ),
                ),

                // Step 2: Pilih Petani e-RDKK
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '2. Pilih Petani Anggota e-RDKK',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                      ),
                      GestureDetector(
                        onTap: () {
                          setModalState(() {
                            onlyNotInKloter = !onlyNotInKloter;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: onlyNotInKloter ? GojekColors.primarySoft : GojekColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: onlyNotInKloter ? GojekColors.primary : GojekColors.border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                onlyNotInKloter ? Icons.check_box : Icons.check_box_outline_blank,
                                size: 14,
                                color: onlyNotInKloter ? GojekColors.primaryDark : GojekColors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Belum Kloter ($eligibleCount)',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: onlyNotInKloter ? GojekColors.primaryDark : GojekColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setModalState(() {}),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Cari nama petani, NIK, atau no urut...',
                      hintStyle: const TextStyle(fontSize: 12.5, color: GojekColors.textMuted),
                      prefixIcon: const Icon(Icons.search, size: 18, color: GojekColors.textSecondary),
                      suffixIcon: searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                searchCtrl.clear();
                                setModalState(() {});
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: GojekColors.background,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: GojekColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: GojekColors.border),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // Daftar Petani
                Expanded(
                  child: filteredFarmers.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.person_search, size: 42, color: Colors.grey.shade400),
                                const SizedBox(height: 8),
                                Text(
                                  onlyNotInKloter
                                      ? 'Tidak ada petani belum masuk kloter yang cocok.'
                                      : 'Data petani tidak ditemukan.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12.5, color: GojekColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          itemCount: filteredFarmers.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final f = filteredFarmers[idx];
                            final isPicked = selectedFarmer != null &&
                                ((f.nik.isNotEmpty && selectedFarmer!.nik == f.nik) ||
                                    (f.sheetRow > 0 && selectedFarmer!.sheetRow == f.sheetRow));
                            final statusKloter = _dataService.getKloterStatusForNik(f.nik);
                            final inKloter = statusKloter.toLowerCase().contains('kloter');

                            return InkWell(
                              onTap: () {
                                setModalState(() {
                                  selectedFarmer = f;
                                  modalError = null;
                                });
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: isPicked ? GojekColors.primarySoft.withValues(alpha: 0.7) : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isPicked ? GojekColors.primary : GojekColors.border,
                                    width: isPicked ? 1.6 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isPicked ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                      size: 20,
                                      color: isPicked ? GojekColors.primary : GojekColors.textMuted,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${f.no.isNotEmpty ? "#${f.no} · " : ""}${f.nama}',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: GojekColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'NIK: ${f.nik} · ${f.totalSak} Sak (U:${f.ureaSakInt} N:${f.npkSakInt} O:${f.organikSakInt})',
                                            style: const TextStyle(fontSize: 10.5, color: GojekColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: inKloter ? Colors.orange.shade50 : GojekColors.primarySoft,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: Text(
                                        inKloter ? statusKloter : 'Tersedia',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: inKloter ? Colors.orange.shade900 : GojekColors.primaryDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),

                // Panel Validasi Live & Tombol Simpan
                Container(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 14 + MediaQuery.of(ctx).viewInsets.bottom),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: const Border(top: BorderSide(color: GojekColors.border)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (modalError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.red.shade300),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  modalError!,
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.red.shade900),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (selectedFarmer != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: (isTargetFull || selectedAlreadyInKloter)
                                ? Colors.red.shade50
                                : const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: (isTargetFull || selectedAlreadyInKloter)
                                  ? Colors.red.shade300
                                  : GojekColors.primary,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                (isTargetFull || selectedAlreadyInKloter)
                                    ? Icons.block
                                    : Icons.verified,
                                size: 20,
                                color: (isTargetFull || selectedAlreadyInKloter)
                                    ? Colors.red.shade700
                                    : GojekColors.primaryDark,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isTargetFull
                                      ? 'KAPASITAS PENUH: ${targetKloter.nama} sudah 20/20 petani. Silakan pilih kloter lain yang masih tersedia.'
                                      : selectedAlreadyInKloter
                                          ? 'NIK SUDAH TERDAFTAR: ${selectedFarmer!.nama} sudah masuk di $existingKloterOfSelected! Tidak boleh ganda.'
                                          : 'TERSEDIA — SIAP MASUK ${targetKloter.nama.toUpperCase()} (Urutan #${targetKloter.members.length + 1}/20)\n${selectedFarmer!.nama} · NIK ${selectedFarmer!.nik}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.35,
                                    color: (isTargetFull || selectedAlreadyInKloter)
                                        ? Colors.red.shade900
                                        : GojekColors.primaryDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GojekColors.primary,
                            disabledBackgroundColor: Colors.grey.shade300,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          icon: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.cloud_upload, size: 19),
                          label: Text(
                            isSaving
                                ? 'Menyimpan ke Google Sheets...'
                                : selectedFarmer == null
                                    ? 'Pilih Petani Terlebih Dahulu'
                                    : 'Simpan ke ${targetKloter.nama} (Live Sheets)',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                          onPressed: canSubmit
                              ? () async {
                                  final farmerToAdd = selectedFarmer!;
                                  final kloterTujuan = targetKloter.nama;
                                  setModalState(() {
                                    isSaving = true;
                                    modalError = null;
                                  });
                                  final res = await _dataService.tambahPetaniKeKloter(
                                    nik: farmerToAdd.nik,
                                    namaPetani: farmerToAdd.nama,
                                    kloterTujuan: kloterTujuan,
                                  );
                                  if (!ctx.mounted) return;
                                  if (res['sukses'] == true) {
                                    Navigator.pop(ctx);
                                    if (mounted) {
                                      setState(() {
                                        _selectedKloterIndex = safeTargetIdx;
                                      });
                                      _showTambahKloterSuccessDialog(
                                        namaPetani: farmerToAdd.nama,
                                        nik: farmerToAdd.nik,
                                        kloterTujuan: kloterTujuan,
                                        sheetName: res['sheet']?.toString() ?? kloterTujuan.toUpperCase(),
                                        baris: res['baris']?.toString() ?? '-',
                                        urutan: res['urutan']?.toString() ?? '-',
                                        pesan: res['pesan']?.toString() ?? '',
                                      );
                                    }
                                  } else {
                                    setModalState(() {
                                      isSaving = false;
                                      modalError = res['pesan']?.toString() ?? 'Gagal menambahkan petani ke kloter.';
                                    });
                                  }
                                }
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showTambahKloterSuccessDialog({
    required String namaPetani,
    required String nik,
    required String kloterTujuan,
    required String sheetName,
    required String baris,
    required String urutan,
    required String pesan,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: GojekColors.primary, size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text('Berhasil Masuk Kloter!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GojekColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(namaPetani, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: GojekColors.primaryDark)),
                  const SizedBox(height: 2),
                  Text('NIK: $nik', style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: GojekColors.textSecondary)),
                  const SizedBox(height: 8),
                  Text('Kloter Tujuan : $kloterTujuan', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  Text('Sheet Google  : $sheetName (Baris #$baris · Urutan #$urutan)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            if (pesan.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(pesan, style: const TextStyle(fontSize: 11.5, color: GojekColors.textSecondary)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showTambahKloterModal();
            },
            child: const Text('Tambah Lagi'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: GojekColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Selesai', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_dataService, _authService]),
      builder: (context, _) {
        final kloters = _dataService.getKloters();
        final safeIdx = kloters.isNotEmpty && _selectedKloterIndex < kloters.length ? _selectedKloterIndex : 0;
        final activeKloter = kloters.isNotEmpty ? kloters[safeIdx] : null;
        final isAdmin = _authService.isAdmin;

        int totalUrea = 0;
        int totalNpk = 0;
        int totalOrg = 0;
        if (activeKloter != null) {
          for (final f in activeKloter.members) {
            totalUrea += isAdmin ? f.ureaSakInt : f.ureaKgInt;
            totalNpk += isAdmin ? f.npkSakInt : f.npkKgInt;
            totalOrg += isAdmin ? f.organikSakInt : f.organikKgInt;
          }
        }
        final unitLabel = isAdmin ? 'Sak' : 'kg';

        return Scaffold(
          backgroundColor: GojekColors.background,
          appBar: AppBar(
            title: const Text('GoKloter · Jadwal & Surat Kuasa F4'),
            actions: [
              IconButton(
                icon: _isSyncing || _dataService.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primary),
                      )
                    : const Icon(Icons.sync, color: GojekColors.primary),
                tooltip: 'Sinkronkan Live Kloter Google Sheets',
                onPressed: _isSyncing ? null : _syncKloterOnline,
              ),
              IconButton(
                icon: const Icon(Icons.file_download, color: GojekColors.primary),
                tooltip: 'Unduh Rekap 10 Kloter (CSV)',
                onPressed: () => _unduhRekapKloterCsv(allKloters: true),
              ),
            ],
          ),
          floatingActionButton: isAdmin
              ? FloatingActionButton.extended(
                  onPressed: () => _showTambahKloterModal(
                    preferredKloter: activeKloter != null && activeKloter.members.length < 20 ? activeKloter : null,
                  ),
                  backgroundColor: GojekColors.primaryDark,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.group_add),
                  label: const Text('Tambah Kloter', style: TextStyle(fontWeight: FontWeight.w800)),
                )
              : null,
          body: Column(
            children: [
              // Horizontal Kloter Selector Chips (Kloter 1 s/d 10)
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: List.generate(kloters.length, (idx) {
                      final k = kloters[idx];
                      final isSelected = safeIdx == idx;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${k.nama} (${k.members.length}/20)'),
                          selected: isSelected,
                          selectedColor: GojekColors.primary,
                          backgroundColor: GojekColors.background,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : GojekColors.textSecondary,
                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: isSelected ? GojekColors.primary : GojekColors.border,
                            ),
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _selectedKloterIndex = idx;
                              });
                            }
                          },
                        ),
                      );
                    }),
                  ),
                ),
              ),

              // Konten utama (Panel Komparasi Kebutuhan vs Kios + Header Kloter Aktif + Daftar Anggota)
              Expanded(
                child: ListView(
                  padding: EdgeInsets.only(bottom: isAdmin ? 84 : 24),
                  children: [
                    // Panel Selisih Pupuk: Total Kebutuhan (Kloter + Surat Kuasa + Foto Kios) vs Kiriman Kios
                    _buildKomparasiKebutuhanKiosPanel(kloters),

                    // Kloter Header Info Card
                    if (activeKloter != null)
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: GojekColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: GojekColors.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.groups, color: GojekColors.primaryDark, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                activeKloter.nama,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: activeKloter.isKosong
                                  ? Colors.amber.shade50
                                  : (activeKloter.members.length >= 20 ? GojekColors.primarySoft : GojekColors.orangeSoft),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              activeKloter.status,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: activeKloter.isKosong
                                    ? Colors.amber.shade900
                                    : (activeKloter.members.length >= 20 ? GojekColors.primaryDark : GojekColors.orange),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Pemberi & Penerima Kuasa Info (Sesuai cetak-kloter.html & Google Sheets)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: GojekColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: GojekColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.person_pin, size: 14, color: GojekColors.primary),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Pemberi Kuasa (Perwakilan): ${activeKloter.pemberiKuasa.isNotEmpty ? activeKloter.pemberiKuasa : "-"}',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(Icons.badge, size: 14, color: GojekColors.primary),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Penerima Kuasa: ${activeKloter.penerimaKuasa} (Ketua Poktan)',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GojekColors.textSecondary),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (activeKloter.isKosong) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.amber.shade300),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline, color: Colors.amber.shade800, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${activeKloter.nama} saat ini masih kosong / cadangan (0 Petani). ${isAdmin ? "Tekan tombol Tambah Kloter untuk mengisi anggota langsung ke Google Sheets." : "Disiapkan untuk alokasi susulan sesuai Google Sheets."}',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.amber.shade900),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 13, color: GojekColors.textMuted),
                          const SizedBox(width: 6),
                          Text(
                            'Jadwal: ${activeKloter.tanggal}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GojekColors.textSecondary),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      Container(height: 1, color: GojekColors.divider),
                      const SizedBox(height: 8),

                      // Kuota Kloter (Admin: Sak, Giarno: Kg)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildKloterQuota('Petani', '${activeKloter.totalPetani}/20'),
                          _buildKloterQuota('Urea', '$totalUrea $unitLabel'),
                          _buildKloterQuota('NPK', '$totalNpk $unitLabel'),
                          _buildKloterQuota('Organik', '$totalOrg $unitLabel'),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Action Buttons: Unduh PDF F4, Format WA, Unduh Rekap CSV
                      Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: SizedBox(
                              height: 40,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: activeKloter.isKosong ? Colors.grey : GojekColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  elevation: 0,
                                ),
                                icon: const Icon(Icons.picture_as_pdf, size: 16),
                                label: const Text('Unduh PDF F4', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                                onPressed: () => _unduhKloterPdf(activeKloter),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 4,
                            child: SizedBox(
                              height: 40,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Color(0xFF25D366)),
                                  foregroundColor: const Color(0xFF25D366),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.chat, size: 15),
                                label: const Text('Format WA', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                                onPressed: () => _showSuratKuasaModal(activeKloter),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 4,
                            child: SizedBox(
                              height: 40,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: GojekColors.primary),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.file_download, size: 15, color: GojekColors.primary),
                                label: const Text('Rekap CSV', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: GojekColors.primary)),
                                onPressed: () => _unduhRekapKloterCsv(allKloters: false),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                    // Member List of active Kloter
                    if (activeKloter == null || activeKloter.members.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 48, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              '${activeKloter?.nama ?? "Kloter"} Masih Kosong / Cadangan',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: GojekColors.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Belum ada anggota petani yang dialokasikan di ${activeKloter?.nama ?? "kloter ini"} (Sesuai Google Sheets REKAP_KLOTER_CETAK).',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12, color: GojekColors.textSecondary),
                            ),
                            if (isAdmin && activeKloter != null) ...[
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: GojekColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  elevation: 0,
                                ),
                                icon: const Icon(Icons.group_add, size: 18),
                                label: Text(
                                  'Tambah Anggota ke ${activeKloter.nama}',
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                                ),
                                onPressed: () => _showTambahKloterModal(preferredKloter: activeKloter),
                              ),
                            ],
                          ],
                        ),
                      )
                    else
                      ...activeKloter.members.map(
                        (farmer) => FarmerCard(
                          farmer: farmer,
                          showSak: isAdmin,
                          onTap: () {},
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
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

  Widget _buildKomparasiKebutuhanKiosPanel(List<KloterGroup> kloters) {
    // 1. Kloter Masuk (1-10)
    int klOrang = 0, klU = 0, klP = 0, klO = 0;
    for (final k in kloters) {
      klOrang += k.totalPetani;
      klU += k.totalUreaKg;
      klP += k.totalNpkKg;
      klO += k.totalOrganikKg;
    }

    // 2. Status Surat Kuasa & 3. Foto di Kios (dari ALOKASI PEMBAGIAN)
    int skOrang = 0, skU = 0, skP = 0, skO = 0;
    int fkOrang = 0, fkU = 0, fkP = 0, fkO = 0;
    for (final f in _dataService.farmers) {
      final st = f.status.toUpperCase();
      if (st.contains('SURAT KUASA')) {
        skOrang++;
        skU += f.ureaKgInt;
        skP += f.npkKgInt;
        skO += f.organikKgInt;
      }
      if (st.contains('FOTO')) {
        fkOrang++;
        fkU += f.ureaKgInt;
        fkP += f.npkKgInt;
        fkO += f.organikKgInt;
      }
    }

    // Total Kebutuhan = Kloter Masuk + Surat Kuasa + Foto Kios
    final kebOrang = klOrang + skOrang + fkOrang;
    final kebUKg = klU + skU + fkU;
    final kebPKg = klP + skP + fkP;
    final kebOKg = klO + skO + fkO;

    final kebUSak = (kebUKg / 50.0).round();
    final kebPSak = (kebPKg / 50.0).round();
    final kebOSak = (kebOKg / 40.0).round();
    final kebTotSak = kebUSak + kebPSak + kebOSak;

    // Kiriman dari Kios (Drop Gudang)
    int kiosU = 0, kiosP = 0, kiosO = 0;
    for (final d in _dataService.dropGudang.items) {
      final j = d.jenis.toUpperCase();
      if (j.contains('UREA')) {
        kiosU = d.terkirimSak;
      } else if (j.contains('NPK') || j.contains('PHONSKA')) {
        kiosP = d.terkirimSak;
      } else if (j.contains('ORGANIK') || j.contains('PETRO')) {
        kiosO = d.terkirimSak;
      }
    }
    final kiosTot = kiosU + kiosP + kiosO;

    final diffU = kiosU - kebUSak;
    final diffP = kiosP - kebPSak;
    final diffO = kiosO - kebOSak;
    final diffTot = kiosTot - kebTotSak;
    final isAman = diffTot >= 0;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF064E3B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _showKomparasiDetail = !_showKomparasiDetail),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.balance_rounded, color: Color(0xFF6EE7B7), size: 20),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Selisih Pupuk: Total Kebutuhan vs Kios',
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        'Kebutuhan = Kloter + Surat Kuasa + Foto Kios',
                        style: TextStyle(color: Color(0xFFA7F3D0), fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
                Icon(
                  _showKomparasiDetail ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: Colors.white70,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Status Badge Total
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: isAman ? const Color(0xFF10B981).withValues(alpha: 0.2) : const Color(0xFFF43F5E).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isAman ? const Color(0xFF34D399).withValues(alpha: 0.5) : const Color(0xFFFB7185).withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isAman ? Icons.check_circle_rounded : Icons.error_rounded,
                  size: 15,
                  color: isAman ? const Color(0xFF6EE7B7) : const Color(0xFFFDA4AF),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    isAman
                        ? 'Kirim Kios Lebih +${_fmtNum(diffTot)} Sak dari Total Kebutuhan (Aman)'
                        : 'Kirim Kios Kurang ${_fmtNum(diffTot.abs())} Sak dari Total Kebutuhan',
                    style: TextStyle(
                      color: isAman ? const Color(0xFFA7F3D0) : const Color(0xFFFECDD3),
                      fontSize: 11.2,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Kloter $klOrang + Surat Kuasa $skOrang + Foto Kios $fkOrang = $kebOrang Org (${_fmtNum(kebTotSak)} Sak)',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 10.5, fontWeight: FontWeight.w700),
          ),
          if (_showKomparasiDetail) ...[
            const SizedBox(height: 10),
            _buildDiffItemTile(
              title: 'UREA (50 KG/SAK)',
              titleColor: const Color(0xFF6EE7B7),
              kebSak: kebUSak,
              kebKg: kebUKg,
              breakdown: 'Kloter ${_fmtNum(klU)} + Kuasa ${_fmtNum(skU)} + Foto ${_fmtNum(fkU)}',
              kiosSak: kiosU,
              kiosKg: kiosU * 50,
              diffSak: diffU,
            ),
            const SizedBox(height: 8),
            _buildDiffItemTile(
              title: 'NPK PHONSKA (50 KG/SAK)',
              titleColor: const Color(0xFF93C5FD),
              kebSak: kebPSak,
              kebKg: kebPKg,
              breakdown: 'Kloter ${_fmtNum(klP)} + Kuasa ${_fmtNum(skP)} + Foto ${_fmtNum(fkP)}',
              kiosSak: kiosP,
              kiosKg: kiosP * 50,
              diffSak: diffP,
            ),
            const SizedBox(height: 8),
            _buildDiffItemTile(
              title: 'ORGANIK (40 KG/SAK)',
              titleColor: const Color(0xFFFCD34D),
              kebSak: kebOSak,
              kebKg: kebOKg,
              breakdown: 'Kloter ${_fmtNum(klO)} + Kuasa ${_fmtNum(skO)} + Foto ${_fmtNum(fkO)}',
              kiosSak: kiosO,
              kiosKg: kiosO * 40,
              diffSak: diffO,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDiffItemTile({
    required String title,
    required Color titleColor,
    required int kebSak,
    required int kebKg,
    required String breakdown,
    required int kiosSak,
    required int kiosKg,
    required int diffSak,
  }) {
    final isLebih = diffSak >= 0;
    final badgeText = diffSak > 0
        ? 'LEBIH $diffSak SAK'
        : (diffSak < 0 ? 'KURANG ${diffSak.abs()} SAK' : 'PAS');
    final diffText = diffSak > 0
        ? '+${_fmtNum(diffSak)} Sak (Lebih)'
        : (diffSak < 0 ? '-${_fmtNum(diffSak.abs())} Sak (Kurang)' : '0 Sak (Pas)');

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(color: titleColor, fontSize: 11, fontWeight: FontWeight.w900)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: isLebih ? const Color(0xFFD1FAE5) : const Color(0xFFFFE4E6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    color: isLebih ? const Color(0xFF065F46) : const Color(0xFF9F1239),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total Kebutuhan:', style: TextStyle(color: Colors.white60, fontSize: 10)),
                    Text('${_fmtNum(kebSak)} Sak', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900)),
                    Text('(${_fmtNum(kebKg)} Kg)', style: const TextStyle(color: Colors.white70, fontSize: 10)),
                    Text(breakdown, style: TextStyle(color: titleColor.withValues(alpha: 0.8), fontSize: 9)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kirim dari Kios:', style: TextStyle(color: Colors.white60, fontSize: 10)),
                    Text('${_fmtNum(kiosSak)} Sak', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900)),
                    Text('(${_fmtNum(kiosKg)} Kg)', style: const TextStyle(color: Colors.white70, fontSize: 10)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.1)),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Selisih (Kios - Kebutuhan):', style: TextStyle(color: Colors.white70, fontSize: 10.8, fontWeight: FontWeight.w700)),
              Text(
                diffText,
                style: TextStyle(
                  color: isLebih ? titleColor : const Color(0xFFFDA4AF),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKloterQuota(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: GojekColors.textSecondary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: GojekColors.primaryDark)),
      ],
    );
  }
}
