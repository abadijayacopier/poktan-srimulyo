import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/theme.dart';
import '../models/buku_kas_models.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../services/pdf_service.dart';
import '../services/update_service.dart';

class BukuKasScreen extends StatefulWidget {
  const BukuKasScreen({super.key});

  @override
  State<BukuKasScreen> createState() => _BukuKasScreenState();
}

class _BukuKasScreenState extends State<BukuKasScreen> with SingleTickerProviderStateMixin {
  static const String _sheetUrl =
      'https://docs.google.com/spreadsheets/d/1c7R1klPcFSZ7W1PLaZyayZxBUOrVyLh-Lwc24Cf6CEY/edit#gid=1149810512';

  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();
  final TextEditingController _searchController = TextEditingController();
  late TabController _tabController;

  String _filterKategori = 'SEMUA';
  String _filterJenis = 'SEMUA';
  bool _isSyncing = false;
  bool _isGeneratingPdf = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _dataService.addListener(_onDataChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshKas(silent: true);
    });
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

  String _fmtRp(int n) => n < 0 ? '-Rp ${_fmtNum(n.abs())}' : 'Rp ${_fmtNum(n)}';

  String _todayDmy() {
    final now = DateTime.now();
    return '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
  }

  Future<void> _refreshKas({bool silent = false}) async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final ok = await _dataService.syncBukuKas();
    if (!mounted) return;
    setState(() => _isSyncing = false);
    if (!silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? 'Buku Kas Umum berhasil disinkronkan dari Google Sheets!'
              : 'Gagal sinkronisasi, menampilkan data tersimpan.'),
          backgroundColor: ok ? GojekColors.primaryDark : Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _bukaSheetKas() async {
    final uri = Uri.parse(_sheetUrl);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak dapat membuka Google Sheets.'), backgroundColor: Colors.orange),
        );
      }
    }
  }

  Future<void> _bukaFormModalAwal() async {
    final ma = _dataService.bukuKas.modalAwalEntry;
    final nominalCtrl = TextEditingController(text: '${ma?.pemasukan ?? 0}');
    final tglCtrl = TextEditingController(text: (ma != null && ma.tanggal.isNotEmpty) ? ma.tanggal : '01/11/2026');
    final ketCtrl = TextEditingController(
      text: (ma != null && ma.keterangan.isNotEmpty) ? ma.keterangan : 'Modal Awal / Dana Talangan Kas Poktan',
    );
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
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
                  const SizedBox(height: 14),
                  const Row(
                    children: [
                      Icon(Icons.savings_rounded, color: Color(0xFFD97706), size: 22),
                      SizedBox(width: 8),
                      Text('Atur Modal Awal Kas / Pupuk', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Dicatat di baris pertama Buku Kas Umum (baris 12) dan langsung menambah Total Pemasukan & Saldo Kas Akhir.',
                    style: TextStyle(fontSize: 11.5, color: GojekColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nominalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Nominal Modal Awal (Rp)',
                      prefixText: 'Rp ',
                      filled: true,
                      fillColor: GojekColors.background,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: tglCtrl,
                          decoration: InputDecoration(
                            labelText: 'Tanggal (dd/mm/yyyy)',
                            filled: true,
                            fillColor: GojekColors.background,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: ketCtrl,
                          decoration: InputDecoration(
                            labelText: 'Keterangan',
                            filled: true,
                            fillColor: GojekColors.background,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      icon: saving
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save, size: 18),
                      label: Text(saving ? 'Menyimpan...' : 'Simpan Modal Awal', style: const TextStyle(fontWeight: FontWeight.w900)),
                      onPressed: saving
                          ? null
                          : () async {
                              final nominal = int.tryParse(nominalCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                              setModalState(() => saving = true);
                              final res = await _dataService.saveModalAwal(
                                nominal: nominal,
                                tanggal: tglCtrl.text.trim(),
                                keterangan: ketCtrl.text.trim(),
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(res['pesan']?.toString() ?? 'Selesai'),
                                  backgroundColor: res['sukses'] == true ? GojekColors.primaryDark : Colors.red,
                                ),
                              );
                            },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _bukaFormTransaksi({BukuKasEntry? editEntry}) async {
    final isEdit = editEntry != null;
    String jenis = isEdit ? (editEntry.pemasukan > 0 ? 'MASUK' : 'KELUAR') : 'KELUAR';
    final categories = BukuKasData.manualCategories;
    String kategori = isEdit && categories.contains(editEntry.kategori)
        ? editEntry.kategori
        : 'Bongkar Muat & Transport';
    final tglCtrl = TextEditingController(text: isEdit ? editEntry.tanggal : _todayDmy());
    final uraianCtrl = TextEditingController(text: isEdit ? editEntry.uraian : '');
    final nominalCtrl = TextEditingController(
      text: isEdit ? '${editEntry.pemasukan > 0 ? editEntry.pemasukan : editEntry.pengeluaran}' : '',
    );
    final buktiCtrl = TextEditingController(text: isEdit ? editEntry.noBukti : '');
    final ketCtrl = TextEditingController(text: isEdit ? editEntry.keterangan : '');
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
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
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(isEdit ? Icons.edit_note_rounded : Icons.add_circle_rounded, color: GojekColors.primary, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        isEdit ? 'Edit Transaksi (Baris ${editEntry.sheetRow})' : 'Tambah Transaksi Buku Kas',
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: jenis,
                          decoration: InputDecoration(
                            labelText: 'Jenis',
                            filled: true,
                            fillColor: GojekColors.background,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'KELUAR', child: Text('Pengeluaran', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                            DropdownMenuItem(value: 'MASUK', child: Text('Pemasukan', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            setModalState(() {
                              jenis = v;
                              if (jenis == 'MASUK' && !['Setoran Pupuk Petani', 'Kas Masuk Lainnya'].contains(kategori)) {
                                kategori = 'Kas Masuk Lainnya';
                              } else if (jenis == 'KELUAR' && ['Setoran Pupuk Petani', 'Kas Masuk Lainnya'].contains(kategori)) {
                                kategori = 'Operasional & ATK / Fotokopi';
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: tglCtrl,
                          decoration: InputDecoration(
                            labelText: 'Tanggal',
                            filled: true,
                            fillColor: GojekColors.background,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: uraianCtrl,
                    decoration: InputDecoration(
                      labelText: 'Uraian Transaksi *',
                      hintText: 'Contoh: Ongkos bongkar muat pupuk',
                      filled: true,
                      fillColor: GojekColors.background,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: kategori,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Kategori *',
                      filled: true,
                      fillColor: GojekColors.background,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12.5), overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => kategori = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: TextField(
                          controller: nominalCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Nominal (Rp) *',
                            prefixText: 'Rp ',
                            filled: true,
                            fillColor: GojekColors.background,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 4,
                        child: TextField(
                          controller: buktiCtrl,
                          decoration: InputDecoration(
                            labelText: 'No. Bukti',
                            hintText: 'Auto',
                            filled: true,
                            fillColor: GojekColors.background,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ketCtrl,
                    decoration: InputDecoration(
                      labelText: 'Penanggung Jawab / Keterangan',
                      filled: true,
                      fillColor: GojekColors.background,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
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
                      icon: saving
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save, size: 18),
                      label: Text(saving ? 'Menyimpan ke Sheet...' : 'Simpan Transaksi', style: const TextStyle(fontWeight: FontWeight.w900)),
                      onPressed: saving
                          ? null
                          : () async {
                              final uraian = uraianCtrl.text.trim();
                              final nominal = int.tryParse(nominalCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
                              if (uraian.isEmpty || nominal <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Uraian dan nominal (> 0) wajib diisi!'), backgroundColor: Colors.orange),
                                );
                                return;
                              }
                              setModalState(() => saving = true);
                              final res = isEdit
                                  ? await _dataService.updateBukuKas(
                                      row: editEntry.sheetRow,
                                      tanggal: tglCtrl.text.trim(),
                                      noBukti: buktiCtrl.text.trim(),
                                      uraian: uraian,
                                      kategori: kategori,
                                      pemasukan: jenis == 'MASUK' ? nominal : 0,
                                      pengeluaran: jenis == 'KELUAR' ? nominal : 0,
                                      keterangan: ketCtrl.text.trim(),
                                    )
                                  : await _dataService.addBukuKas(
                                      tanggal: tglCtrl.text.trim(),
                                      noBukti: buktiCtrl.text.trim(),
                                      uraian: uraian,
                                      kategori: kategori,
                                      pemasukan: jenis == 'MASUK' ? nominal : 0,
                                      pengeluaran: jenis == 'KELUAR' ? nominal : 0,
                                      keterangan: ketCtrl.text.trim(),
                                    );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(res['pesan']?.toString() ?? 'Selesai'),
                                  backgroundColor: res['sukses'] == true ? GojekColors.primaryDark : Colors.red,
                                ),
                              );
                            },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _konfirmasiHapus(BukuKasEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi?', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        content: Text('Transaksi "${entry.uraian}" akan dihapus dari sheet BUKU_KAS_UMUM.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final res = await _dataService.deleteBukuKas(entry.sheetRow);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['pesan']?.toString() ?? 'Selesai'),
        backgroundColor: res['sukses'] == true ? GojekColors.primaryDark : Colors.red,
      ),
    );
  }

  Future<void> _unduhPdfKas() async {
    if (_isGeneratingPdf) return;
    setState(() => _isGeneratingPdf = true);
    try {
      final file = await PdfService.generateBukuKasPdf(_dataService.bukuKas);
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
                  Expanded(
                    child: Text('PDF Buku Kas Umum (A4) Siap', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Berkas tersimpan di:\n${file.path}',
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
                  label: const Text('Buka / Cetak PDF Sekarang', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    Navigator.pop(ctx);
                    final opened = await UpdateService.openPdfFile(file.path);
                    if (!opened && mounted) {
                      Clipboard.setData(ClipboardData(text: file.path));
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Lokasi berkas PDF disalin ke clipboard!'), backgroundColor: GojekColors.primaryDark),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat PDF Buku Kas: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  void _salinWaKas() {
    final data = _dataService.bukuKas;
    final activeCats = data.categoryRecaps.where((c) => c.jumlahTransaksi > 0).toList();
    final catLines = activeCats
        .map((c) => '• ${c.kategori} (${c.jumlahTransaksi}x): Masuk ${_fmtRp(c.totalPemasukan)} | Keluar ${_fmtRp(c.totalPengeluaran)}')
        .join('\n');

    final text = '''*LAPORAN BUKU KAS UMUM & PENGELUARAN*
*POKTAN "SRI MULYO" - DESA KEDIREN (MT III 2026)*
Tanggal: ${_todayDmy()}
========================================
• Modal Awal Kas / Pupuk    : ${_fmtRp(data.modalAwal)}
• Total Pemasukan (Debit)   : ${_fmtRp(data.totalPemasukan)}
• Total Pengeluaran (Kredit): ${_fmtRp(data.totalPengeluaran)}
• *SALDO KAS AKHIR*          : *${_fmtRp(data.saldoAkhir)}* (${data.isSurplus ? 'Surplus / Aman' : 'Defisit'})
• Jumlah Transaksi          : ${data.entries.length} Baris${activeCats.isNotEmpty ? '\n----------------------------------------\n*REKAP PER KATEGORI:*\n$catLines' : ''}
========================================
Sumber: Aplikasi Mobile Poktan Sri Mulyo''';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ringkasan Buku Kas berhasil disalin! Siap kirim ke WhatsApp.'),
        backgroundColor: GojekColors.primaryDark,
      ),
    );
  }

  List<BukuKasEntry> _filteredEntries(BukuKasData data) {
    final q = _searchController.text.trim().toLowerCase();
    return data.entries.where((e) {
      if (_filterKategori != 'SEMUA' && e.kategori.trim().toUpperCase() != _filterKategori.toUpperCase()) {
        return false;
      }
      if (_filterJenis == 'MASUK' && !e.isPemasukan) return false;
      if (_filterJenis == 'KELUAR' && !e.isPengeluaran) return false;
      if (q.isNotEmpty) {
        final hay = '${e.tanggal} ${e.noBukti} ${e.uraian} ${e.kategori} ${e.keterangan}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final data = _dataService.bukuKas;
    final isAdmin = _authService.isAdmin;

    return Scaffold(
      backgroundColor: GojekColors.background,
      appBar: AppBar(
        title: const Text('GoKas · Buku Kas Umum'),
        actions: [
          IconButton(
            icon: _isSyncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primary))
                : const Icon(Icons.sync, color: GojekColors.primary),
            tooltip: 'Sinkronkan BUKU_KAS_UMUM',
            onPressed: _isSyncing ? null : () => _refreshKas(),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf, color: Colors.redAccent),
            tooltip: 'Unduh PDF A4 Buku Kas',
            onPressed: _isGeneratingPdf ? null : _unduhPdfKas,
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
            Tab(icon: Icon(Icons.receipt_long_rounded, size: 18), text: 'Buku Kas & Transaksi'),
            Tab(icon: Icon(Icons.pie_chart_outline_rounded, size: 18), text: 'Rekap per Kategori'),
          ],
        ),
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _bukaFormTransaksi(),
              backgroundColor: GojekColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Transaksi', style: TextStyle(fontWeight: FontWeight.w900)),
            )
          : null,
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTransaksiTab(data, isAdmin),
          _buildKategoriTab(data, isAdmin),
        ],
      ),
    );
  }

  Widget _buildSummaryHeader(BukuKasData data, bool isAdmin) {
    final isSurplus = data.isSurplus;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isSurplus
              ? const [Color(0xFF0F4C81), Color(0xFF1565C0)]
              : const [Color(0xFF991B1B), Color(0xFFDC2626)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('SALDO KAS AKHIR', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                child: Text(
                  isSurplus ? 'SURPLUS / AMAN' : 'DEFISIT',
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(_fmtRp(data.saldoAkhir), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Modal Awal: ${_fmtRp(data.modalAwal)}',
                style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11.5, fontWeight: FontWeight.w800),
              ),
              if (isAdmin)
                InkWell(
                  onTap: _bukaFormModalAwal,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(8)),
                    child: const Row(
                      children: [
                        Icon(Icons.edit, size: 11, color: Colors.black87),
                        SizedBox(width: 3),
                        Text('Atur Modal', style: TextStyle(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Pemasukan (Debit)', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(_fmtRp(data.totalPemasukan), style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Pengeluaran (Kredit)', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(_fmtRp(data.totalPengeluaran), style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: SizedBox(
                  height: 38,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0F4C81),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      elevation: 0,
                    ),
                    icon: _isGeneratingPdf
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.picture_as_pdf, size: 16, color: Colors.redAccent),
                    label: Text(_isGeneratingPdf ? 'Menyusun...' : 'Cetak / PDF A4', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                    onPressed: _isGeneratingPdf ? null : _unduhPdfKas,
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
                      side: const BorderSide(color: Colors.white, width: 1.2),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.table_chart_outlined, size: 15),
                    label: const Text('Buka Sheet', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                    onPressed: _bukaSheetKas,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 38,
                width: 42,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    side: const BorderSide(color: Colors.white, width: 1.2),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _salinWaKas,
                  child: const Icon(Icons.chat, size: 17),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTransaksiTab(BukuKasData data, bool isAdmin) {
    final filtered = _filteredEntries(data);
    final categories = data.allCategories;

    return RefreshIndicator(
      onRefresh: () => _refreshKas(),
      color: GojekColors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
        children: [
          _buildSummaryHeader(data, isAdmin),
          const SizedBox(height: 12),

          // Filter Box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: GojekColors.border),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari uraian, no. bukti, penanggung jawab...',
                    prefixIcon: const Icon(Icons.search, color: GojekColors.primary, size: 19),
                    filled: true,
                    fillColor: GojekColors.background,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: DropdownButtonFormField<String>(
                        initialValue: categories.contains(_filterKategori) ? _filterKategori : 'SEMUA',
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Kategori',
                          filled: true,
                          fillColor: GojekColors.background,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: GojekColors.border)),
                        ),
                        items: [
                          const DropdownMenuItem(value: 'SEMUA', child: Text('Semua Kategori', style: TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
                          ...categories.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis))),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _filterKategori = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: DropdownButtonFormField<String>(
                        initialValue: _filterJenis,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Jenis',
                          filled: true,
                          fillColor: GojekColors.background,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: GojekColors.border)),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'SEMUA', child: Text('Semua', style: TextStyle(fontSize: 11.5))),
                          DropdownMenuItem(value: 'MASUK', child: Text('Pemasukan', style: TextStyle(fontSize: 11.5))),
                          DropdownMenuItem(value: 'KELUAR', child: Text('Pengeluaran', style: TextStyle(fontSize: 11.5))),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _filterJenis = v);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: GojekColors.border),
              ),
              child: const Column(
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 42, color: GojekColors.textSecondary),
                  SizedBox(height: 10),
                  Text('Tidak ada transaksi yang sesuai filter', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                ],
              ),
            )
          else
            ...filtered.map((e) {
              final isMasuk = e.pemasukan >= e.pengeluaran && (e.pemasukan > 0 || e.isModalAwal);
              final cardBg = e.isModalAwal
                  ? const Color(0xFFFFFBEB)
                  : (e.isAuto ? const Color(0xFFF0FDF4) : Colors.white);
              final cardBorder = e.isModalAwal
                  ? const Color(0xFFFCD34D)
                  : (e.isAuto ? const Color(0xFF86EFAC) : GojekColors.border);

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: e.isModalAwal
                                ? const Color(0xFFFEF3C7)
                                : (isMasuk ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            e.isModalAwal
                                ? Icons.savings_rounded
                                : (isMasuk ? Icons.south_west_rounded : Icons.north_east_rounded),
                            size: 18,
                            color: e.isModalAwal
                                ? const Color(0xFFB45309)
                                : (isMasuk ? GojekColors.primaryDark : Colors.red.shade700),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(e.uraian, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.8, color: GojekColors.textPrimary)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${e.tanggal.isEmpty ? "-" : e.tanggal}${e.noBukti.isNotEmpty ? " · ${e.noBukti}" : ""} · ${e.kategori}',
                                style: const TextStyle(fontSize: 10.8, color: GojekColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (e.pemasukan > 0 || e.isModalAwal)
                              Text('+${_fmtRp(e.pemasukan)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: e.isModalAwal ? const Color(0xFFB45309) : GojekColors.primaryDark)),
                            if (e.pengeluaran > 0)
                              Text('-${_fmtRp(e.pengeluaran)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Colors.red.shade700)),
                            const SizedBox(height: 2),
                            Text('Saldo: ${_fmtRp(e.saldoBerjalan)}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: GojekColors.textSecondary)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              if (e.isModalAwal)
                                _buildMiniPill('MODAL AWAL', const Color(0xFFFEF3C7), const Color(0xFF92400E))
                              else if (e.isAuto)
                                _buildMiniPill('OTOMATIS SHEET', const Color(0xFFDCFCE7), const Color(0xFF166534)),
                              if (e.keterangan.isNotEmpty) ...[
                                if (e.isModalAwal || e.isAuto) const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    e.keterangan,
                                    style: const TextStyle(fontSize: 10.5, color: GojekColors.textSecondary),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (isAdmin && e.isModalAwal)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.edit, size: 13, color: Color(0xFFB45309)),
                            label: const Text('Ubah', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFB45309))),
                            onPressed: _bukaFormModalAwal,
                          )
                        else if (isAdmin && e.isEditableManual)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () => _bukaFormTransaksi(editEntry: e),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(7)),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.edit, size: 12, color: Color(0xFF1D4ED8)),
                                      SizedBox(width: 3),
                                      Text('Edit', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8))),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () => _konfirmasiHapus(e),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(7)),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.delete_outline, size: 12, color: Color(0xFFB91C1C)),
                                      SizedBox(width: 3),
                                      Text('Hapus', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFB91C1C))),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildMiniPill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: fg)),
    );
  }

  Widget _buildKategoriTab(BukuKasData data, bool isAdmin) {
    final recaps = data.categoryRecaps;
    final grandKeluar = data.totalPengeluaran;

    return RefreshIndicator(
      onRefresh: () => _refreshKas(),
      color: GojekColors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
        children: [
          _buildSummaryHeader(data, isAdmin),
          const SizedBox(height: 14),
          const Text(
            'REKAPITULASI PER KATEGORI TRANSAKSI',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
          ),
          const SizedBox(height: 8),
          ...recaps.map((r) {
            final pct = grandKeluar > 0 ? (r.totalPengeluaran / grandKeluar) : 0.0;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: GojekColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(r.kategori, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: GojekColors.background, borderRadius: BorderRadius.circular(12)),
                        child: Text('${r.jumlahTransaksi}x', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textSecondary)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Masuk: ${_fmtRp(r.totalPemasukan)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: GojekColors.primaryDark)),
                      Text('Keluar: ${_fmtRp(r.totalPengeluaran)}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.red.shade700)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: pct.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: GojekColors.background,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.red.shade400),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Netto: ${_fmtRp(r.netto)}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: GojekColors.textPrimary)),
                      Text('Porsi Pengeluaran: ${(pct * 100).toStringAsFixed(1)}%', style: const TextStyle(fontSize: 10.5, color: GojekColors.textSecondary)),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
