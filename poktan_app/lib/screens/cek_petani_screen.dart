import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../models/farmer.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../widgets/farmer_card.dart';
import '../widgets/gojek_search_bar.dart';
import '../widgets/status_badge.dart';

class CekPetaniScreen extends StatefulWidget {
  final String? initialQuery;
  final String? initialFilter;

  const CekPetaniScreen({super.key, this.initialQuery, this.initialFilter});

  @override
  State<CekPetaniScreen> createState() => _CekPetaniScreenState();
}

class _CekPetaniScreenState extends State<CekPetaniScreen> {
  final TextEditingController _searchController = TextEditingController();
  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();

  bool _isNonErdkkTab = false;
  String _selectedFilter = 'SEMUA';
  List<Farmer> _filteredFarmers = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null) {
      _searchController.text = widget.initialQuery!;
    }
    if (widget.initialFilter != null && widget.initialFilter!.isNotEmpty) {
      _selectedFilter = widget.initialFilter!;
    }
    _dataService.addListener(_onDataChanged);
    _authService.addListener(_onDataChanged);
    _applyFilter();

    // Otomatis tarik data terbaru dari Google Sheets jika belum pernah sync online
    if (!_dataService.hasOnlineSynced && !_dataService.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _dataService.syncOnline();
      });
    }
  }

  @override
  void dispose() {
    _dataService.removeListener(_onDataChanged);
    _authService.removeListener(_onDataChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onDataChanged() {
    if (mounted) {
      _applyFilter();
    }
  }

  void _applyFilter() {
    setState(() {
      if (_authService.isPetani) {
        final currentF = _authService.currentFarmer;
        _filteredFarmers = currentF != null ? [currentF] : [];
      } else {
        _filteredFarmers = _dataService.search(
          _searchController.text,
          statusFilter: _selectedFilter,
          isNonErdkk: _isNonErdkkTab,
        );
      }
    });
  }

  String _formatRupiahInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    // Jika hanya angka murni (misal 250000), format menjadi "Rp 250.000" agar rapi di sheet
    if (RegExp(r'^\d+$').hasMatch(trimmed)) {
      final numVal = int.tryParse(trimmed) ?? 0;
      if (numVal == 0) return '';
      final formatted = numVal.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]}.',
      );
      return 'Rp $formatted';
    }
    return trimmed;
  }

  // =========================================================================
  // MODAL EDIT ALOKASI (PERSIS APLIKASI WEB index.html + SIMPAN KE GOOGLE SHEETS)
  // =========================================================================
  void _showEditAlokasiModal(Farmer existing) {
    final isNonErdkk = existing.isNonErdkk;
    final options = isNonErdkk ? Farmer.statusOptionsNonErdkk : Farmer.statusOptionsErdkk;

    // Multi-pilihan status (bisa centang 2 atau lebih, misal: SUDAH AMBIL + SETOR KTP)
    final Set<String> selectedStatuses = existing.statusTags
        .map((e) => e.toUpperCase())
        .toSet();

    final colDCtrl = TextEditingController(text: existing.lahan);
    final colECtrl = TextEditingController(text: existing.revisi);
    final uangCtrl = TextEditingController(text: existing.uang);
    final sakUreaCtrl = TextEditingController(text: existing.ureaSak);
    final sakNpkCtrl = TextEditingController(text: existing.npkSak);
    final sakOrgCtrl = TextEditingController(text: existing.organikSak);
    final ketCtrl = TextEditingController(text: existing.ket);

    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.92,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                // Header Gelap seperti Web App
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                  decoration: const BoxDecoration(
                    color: Color(0xFF0F172A),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.edit_note, color: Colors.amber, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Edit Data: ${existing.nama}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                            Text(
                              'Sheet ALOKASI PEMBAGIAN · Baris #${existing.sheetRow} (${isNonErdkk ? "Non-eRDKK" : "e-RDKK"})',
                              style: const TextStyle(fontSize: 11, color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70),
                        onPressed: isSaving ? null : () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),

                // Form Scrollable
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      16,
                      20,
                      MediaQuery.of(ctx).viewInsets.bottom + 24,
                    ),
                    children: [
                      // 1. MULTI-PILIHAN STATUS PENEBUSAN / KIOS (Kolom F)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'STATUS PENEBUSAN / KIOS',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: GojekColors.primarySoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Bisa pilih lebih dari 1 · Kolom F',
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: GojekColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: GojekColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: options.map((opt) {
                                final checked = selectedStatuses.contains(opt);
                                final style = StatusBadgeStyle.forLabel(opt);
                                return FilterChip(
                                  selected: checked,
                                  label: Text(
                                    opt,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: checked ? style.fg : GojekColors.textSecondary,
                                    ),
                                  ),
                                  selectedColor: style.bg,
                                  checkmarkColor: style.fg,
                                  backgroundColor: Colors.white,
                                  side: BorderSide(
                                    color: checked ? style.fg.withValues(alpha: 0.5) : GojekColors.border,
                                    width: checked ? 1.3 : 1,
                                  ),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  onSelected: (val) {
                                    setModalState(() {
                                      if (val) {
                                        // Otomatis hapus lawan kata agar tidak bentrok kecuali user ingin menggabung
                                        if (opt == 'SUDAH AMBIL') selectedStatuses.remove('BELUM AMBIL');
                                        if (opt == 'BELUM AMBIL') selectedStatuses.remove('SUDAH AMBIL');
                                        if (opt == 'SETOR KTP') selectedStatuses.remove('BELUM SETOR KTP');
                                        if (opt == 'BELUM SETOR KTP') selectedStatuses.remove('SETOR KTP');
                                        selectedStatuses.add(opt);
                                      } else {
                                        selectedStatuses.remove(opt);
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: GojekColors.divider),
                              ),
                              child: Text(
                                selectedStatuses.isEmpty
                                    ? 'Hasil Status: (Kosong)'
                                    : 'Hasil Status: ${selectedStatuses.join(', ')}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: GojekColors.primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 2. LUAS LAHAN KOLOM D & REVISI LAHAN ASLI KOLOM E
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(
                                  isNonErdkk ? 'BLOK SAWAH / ALAMAT' : 'LUAS ALOKASI ERDKK',
                                  'Kolom D',
                                ),
                                const SizedBox(height: 5),
                                TextField(
                                  controller: colDCtrl,
                                  decoration: _formDeco(isNonErdkk ? 'Contoh: MBAMBUNG' : 'Contoh: 0,14'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(
                                  isNonErdkk ? 'LUAS LAHAN ASLI (Ha)' : 'REVISI LAHAN ASLI',
                                  'Kolom E',
                                ),
                                const SizedBox(height: 5),
                                TextField(
                                  controller: colECtrl,
                                  decoration: _formDeco('Contoh: 0,28'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // 3. JUMLAH UANG / PEMBAYARAN (Kolom M)
                      _buildFieldLabel('JUMLAH UANG / PEMBAYARAN', 'Kolom M'),
                      const SizedBox(height: 5),
                      TextField(
                        controller: uangCtrl,
                        decoration: _formDeco('Kosongkan jika belum bayar (cth: Rp 250.000)').copyWith(
                          prefixIcon: const Icon(Icons.payments_outlined, color: GojekColors.primary, size: 20),
                          suffixIcon: uangCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () => setModalState(() => uangCtrl.clear()),
                                )
                              : null,
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                      const SizedBox(height: 8),
                      // Tombol cepat isi nominal uang (sesuai nominal umum di sheet)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildMoneyQuickChip('Rp 105.000', () => setModalState(() => uangCtrl.text = 'Rp 105.000')),
                          _buildMoneyQuickChip('Rp 145.000', () => setModalState(() => uangCtrl.text = 'Rp 145.000')),
                          _buildMoneyQuickChip('Rp 250.000', () => setModalState(() => uangCtrl.text = 'Rp 250.000')),
                          _buildMoneyQuickChip('Rp 500.000', () => setModalState(() => uangCtrl.text = 'Rp 500.000')),
                          _buildMoneyQuickChip('Kosongkan', () => setModalState(() => uangCtrl.clear()), isClear: true),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // 4. ALOKASI FISIK (SAK) - KOLOM J, K, L
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: GojekColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: GojekColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildFieldLabel('ALOKASI PUPUK FISIK (SAK)', 'Kolom J, K, L'),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: sakUreaCtrl,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    decoration: _formDeco('Sak Urea').copyWith(labelText: 'Sak Urea'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: sakNpkCtrl,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    decoration: _formDeco('Sak Phonska').copyWith(labelText: 'Sak Phonska'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: sakOrgCtrl,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    decoration: _formDeco('Sak Organik').copyWith(labelText: 'Sak Organik'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 5. CATATAN / KETERANGAN (Kolom N)
                      _buildFieldLabel('CATATAN / KETERANGAN KIOS', 'Kolom N'),
                      const SizedBox(height: 5),
                      TextField(
                        controller: ketCtrl,
                        decoration: _formDeco('Contoh: Uang belom, SDH AMBIL, atau catatan lain'),
                      ),

                      const SizedBox(height: 16),

                      // Info Sinkronisasi Langsung
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: GojekColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: GojekColors.primary.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.cloud_upload_outlined, size: 18, color: GojekColors.primaryDark),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _authService.hasValidServerToken
                                    ? 'Tersambung ke Google Apps Script. Perubahan otomatis tersimpan ke sheet ALOKASI PEMBAGIAN baris #${existing.sheetRow}.'
                                    : 'Perhatian: Akun admin masuk dalam mode offline. Keluar dan login ulang saat internet aktif agar tersimpan ke Google Sheets.',
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: GojekColors.primaryDark),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Tombol Simpan ke Google Sheets
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GojekColors.primaryDark,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                          icon: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.save, size: 18),
                          label: Text(
                            isSaving ? 'Menyimpan ke Google Sheets...' : 'Simpan Perubahan ke Google Sheets',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  setModalState(() => isSaving = true);

                                  final formattedUang = _formatRupiahInput(uangCtrl.text);
                                  final updatedFarmer = existing.copyWith(
                                    lahan: colDCtrl.text.trim(),
                                    revisi: colECtrl.text.trim(),
                                    status: selectedStatuses.join(', '),
                                    ureaSak: sakUreaCtrl.text.trim(),
                                    npkSak: sakNpkCtrl.text.trim(),
                                    organikSak: sakOrgCtrl.text.trim(),
                                    uang: formattedUang,
                                    ket: ketCtrl.text.trim(),
                                  );

                                  final res = await _dataService.saveFarmerToSheet(updatedFarmer);

                                  if (!ctx.mounted) return;
                                  setModalState(() => isSaving = false);

                                  if (res['sukses'] == true) {
                                    Navigator.pop(ctx);
                                    if (mounted) {
                                      _showSaveSuccessDialog(updatedFarmer, res['pesan']?.toString() ?? '');
                                    }
                                  } else {
                                    final needRelogin = res['needRelogin'] == true;
                                    showDialog(
                                      context: ctx,
                                      builder: (dCtx) => AlertDialog(
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                        title: const Row(
                                          children: [
                                            Icon(Icons.error_outline, color: Colors.red),
                                            SizedBox(width: 8),
                                            Expanded(child: Text('Gagal Menyimpan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900))),
                                          ],
                                        ),
                                        content: Text(
                                          res['pesan']?.toString() ?? 'Gagal menyimpan ke Google Sheets.',
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(dCtx),
                                            child: const Text('Tutup'),
                                          ),
                                          if (needRelogin)
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(backgroundColor: GojekColors.primary, foregroundColor: Colors.white),
                                              onPressed: () {
                                                Navigator.pop(dCtx);
                                                Navigator.pop(ctx);
                                                Navigator.of(context).popUntil((r) => r.isFirst);
                                                _authService.logout();
                                              },
                                              child: const Text('Login Ulang Admin'),
                                            ),
                                        ],
                                      ),
                                    );
                                  }
                                },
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

  void _showSaveSuccessDialog(Farmer farmer, String serverMsg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: GojekColors.primary, size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Tersimpan di Google Sheets!',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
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
                border: Border.all(color: GojekColors.primary.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          farmer.nama,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: GojekColors.primaryDark),
                        ),
                      ),
                      Text(
                        'Baris #${farmer.sheetRow}',
                        style: const TextStyle(fontSize: 10, fontFamily: 'monospace', fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  StatusChipsWrap(tags: farmer.statusTags, fontSize: 9.5),
                  const SizedBox(height: 8),
                  Text(
                    'Sak: Urea ${farmer.ureaSakInt} · NPK ${farmer.npkSakInt} · Org ${farmer.organikSakInt}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  if (farmer.hasUang && _authService.isAdmin)
                    Text('Uang: ${farmer.uang}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.primaryDark)),
                  if (farmer.ket.isNotEmpty)
                    Text('Ket: ${farmer.ket}', style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            if (serverMsg.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(serverMsg, style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showEditAlokasiModal(farmer);
            },
            child: const Text('Edit Lagi'),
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

  // =========================================================================
  // MODAL TAMBAH PETANI NON-eRDKK BARU (PERSIS add-alokasi-modal di index.html)
  // =========================================================================
  void _showAddNonErdkkModal() {
    final namaCtrl = TextEditingController();
    final nikCtrl = TextEditingController();
    final blokCtrl = TextEditingController();
    final lahanCtrl = TextEditingController();
    final sakUreaCtrl = TextEditingController(text: '1');
    final sakNpkCtrl = TextEditingController(text: '0');
    final sakOrgCtrl = TextEditingController(text: '0');
    final uangCtrl = TextEditingController();
    final ketCtrl = TextEditingController();
    final Set<String> selectedStatuses = {'BELUM AMBIL', 'PENGAJUAN DATA BARU'};
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.90,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                  decoration: const BoxDecoration(
                    color: GojekColors.primaryDark,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.person_add, color: Colors.white, size: 22),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Tambah Petani Non-eRDKK Baru', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                            Text('Disisipkan otomatis di bawah TRI WAHYUNI pada Google Sheets', style: TextStyle(fontSize: 10.5, color: Colors.white70)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70),
                        onPressed: isSaving ? null : () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
                    children: [
                      TextField(
                        controller: namaCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: _formDeco('Nama Lengkap Petani *').copyWith(labelText: 'Nama Petani *'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: nikCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 16,
                        decoration: _formDeco('16 digit NIK (opsional)').copyWith(labelText: 'NIK (Opsional)'),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: blokCtrl,
                              decoration: _formDeco('Cth: MBAMBUNG').copyWith(labelText: 'Blok Sawah / Alamat'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: lahanCtrl,
                              decoration: _formDeco('Cth: 0,14').copyWith(labelText: 'Luas Lahan Asli (Ha)'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text('STATUS USULAN & PENEBUSAN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: Farmer.statusOptionsNonErdkk.map((opt) {
                          final checked = selectedStatuses.contains(opt);
                          final style = StatusBadgeStyle.forLabel(opt);
                          return FilterChip(
                            selected: checked,
                            label: Text(opt, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: checked ? style.fg : GojekColors.textSecondary)),
                            selectedColor: style.bg,
                            checkmarkColor: style.fg,
                            onSelected: (val) {
                              setModalState(() {
                                if (val) {
                                  selectedStatuses.add(opt);
                                } else {
                                  selectedStatuses.remove(opt);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: sakUreaCtrl, keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: _formDeco('0').copyWith(labelText: 'Sak Urea'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: sakNpkCtrl, keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: _formDeco('0').copyWith(labelText: 'Sak Phonska'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: sakOrgCtrl, keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: _formDeco('0').copyWith(labelText: 'Sak Organik'))),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: uangCtrl,
                        decoration: _formDeco('Kosongkan jika belum bayar (cth: Rp 250.000)').copyWith(labelText: 'Jumlah Uang (Rp)'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: ketCtrl,
                        decoration: _formDeco('Contoh: SAWAH KULON OMAH').copyWith(labelText: 'Keterangan / Lokasi'),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GojekColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                          icon: isSaving
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.cloud_upload, size: 18),
                          label: Text(isSaving ? 'Menyimpan ke Google Sheets...' : 'Simpan Petani ke Google Sheets', style: const TextStyle(fontWeight: FontWeight.w900)),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final nama = namaCtrl.text.trim().toUpperCase();
                                  if (nama.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Nama Petani wajib diisi!'), backgroundColor: Colors.red),
                                    );
                                    return;
                                  }
                                  setModalState(() => isSaving = true);
                                  final newFarmer = Farmer(
                                    isNonErdkk: true,
                                    no: '',
                                    nik: nikCtrl.text.trim(),
                                    nama: nama,
                                    lahan: blokCtrl.text.trim(),
                                    revisi: lahanCtrl.text.trim(),
                                    status: selectedStatuses.join(', '),
                                    urea: '',
                                    npk: '',
                                    organik: '',
                                    ureaSak: sakUreaCtrl.text.trim(),
                                    npkSak: sakNpkCtrl.text.trim(),
                                    organikSak: sakOrgCtrl.text.trim(),
                                    uang: _formatRupiahInput(uangCtrl.text),
                                    ket: ketCtrl.text.trim(),
                                  );
                                  final res = await _dataService.addNonErdkkToSheet(newFarmer);
                                  if (!ctx.mounted) return;
                                  setModalState(() => isSaving = false);
                                  if (res['sukses'] == true) {
                                    Navigator.pop(ctx);
                                    if (mounted) {
                                      setState(() {
                                        _isNonErdkkTab = true;
                                        _selectedFilter = 'SEMUA';
                                        _applyFilter();
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(res['pesan']?.toString() ?? 'Berhasil ditambahkan ke Google Sheets!'),
                                          backgroundColor: GojekColors.primaryDark,
                                        ),
                                      );
                                    }
                                  } else if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(res['pesan']?.toString() ?? 'Gagal menambah petani'), backgroundColor: Colors.red),
                                    );
                                  }
                                },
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

  Widget _buildFieldLabel(String title, String badge) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: GojekColors.textPrimary)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: GojekColors.border),
          ),
          child: Text(badge, style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace', fontWeight: FontWeight.w700, color: GojekColors.textSecondary)),
        ),
      ],
    );
  }

  Widget _buildMoneyQuickChip(String label, VoidCallback onTap, {bool isClear = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isClear ? Colors.red.shade50 : GojekColors.primarySoft,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isClear ? Colors.red.shade200 : GojekColors.primary.withValues(alpha: 0.3)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: isClear ? Colors.red.shade700 : GojekColors.primaryDark,
          ),
        ),
      ),
    );
  }

  InputDecoration _formDeco(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: GojekColors.textMuted),
      filled: true,
      fillColor: GojekColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.primary, width: 1.5)),
    );
  }

  // =========================================================================
  // MODAL DETAIL PETANI
  // =========================================================================
  void _showDetailBottomSheet(Farmer farmer) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.88,
          minChildSize: 0.5,
          maxChildSize: 0.96,
          builder: (ctx, scrollController) => Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: ListView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 36,
              ),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: GojekColors.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.person, color: GojekColors.primaryDark, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            farmer.nama,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            farmer.nik.isNotEmpty
                                ? 'NIK: ${farmer.nik} · Baris #${farmer.sheetRow}'
                                : 'Non-eRDKK · Baris #${farmer.sheetRow}',
                            style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: GojekColors.textSecondary, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    if (farmer.nik.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.copy, size: 20, color: GojekColors.primary),
                        tooltip: 'Salin NIK',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: farmer.nik));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('NIK ${farmer.nama} berhasil disalin!'),
                              backgroundColor: GojekColors.primaryDark,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                  ],
                ),

                const SizedBox(height: 12),

                // Status & Tagihan (persis detail modal index.html)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GojekColors.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: GojekColors.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('STATUS PENEBUSAN', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: GojekColors.textMuted)),
                            const SizedBox(height: 6),
                            StatusChipsWrap(tags: farmer.statusTags, fontSize: 10),
                          ],
                        ),
                      ),
                      if (farmer.hasUang && _authService.isAdmin) ...[
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('NOMINAL UANG', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: GojekColors.textMuted)),
                            const SizedBox(height: 4),
                            Text(
                              farmer.uang,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: GojekColors.primaryDark, fontFamily: 'monospace'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                if (farmer.ket.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.sticky_note_2_outlined, size: 16, color: Color(0xFFB45309)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Catatan Kios: ${farmer.ket}',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // Rincian Alokasi Pupuk (Admin: Sak & Kg, Giarno/Petani: Kg Saja tanpa Sak)
                Text(
                  _authService.isAdmin
                      ? 'Alokasi Pupuk Subsidi (Kolom G–L Sheet)'
                      : 'Alokasi Pupuk Subsidi Resmi (Kg)',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildDetailBox(
                        title: 'Urea (50kg)',
                        sak: '${farmer.ureaSakInt}',
                        kg: farmer.urea.isEmpty ? '-' : '${farmer.ureaKgInt}',
                        color: Colors.green.shade800,
                        bg: Colors.green.shade50,
                        showSak: _authService.isAdmin,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildDetailBox(
                        title: 'NPK Phonska',
                        sak: '${farmer.npkSakInt}',
                        kg: farmer.npk.isEmpty ? '-' : '${farmer.npkKgInt}',
                        color: Colors.orange.shade800,
                        bg: Colors.orange.shade50,
                        showSak: _authService.isAdmin,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildDetailBox(
                        title: 'Organik',
                        sak: '${farmer.organikSakInt}',
                        kg: farmer.organik.isEmpty ? '-' : '${farmer.organikKgInt}',
                        color: Colors.brown.shade800,
                        bg: Colors.brown.shade50,
                        showSak: _authService.isAdmin,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Biodata Petani e-RDKK Card (jika ada)
                if (farmer.tempatLahir.isNotEmpty || farmer.ibuKandung.isNotEmpty || farmer.alamat.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: GojekColors.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: GojekColors.primary.withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('BIODATA RESMI SHEET ALOKASI ERDKK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: GojekColors.primaryDark)),
                        const SizedBox(height: 8),
                        if (farmer.tempatLahir.isNotEmpty || farmer.tanggalLahir.isNotEmpty)
                          _buildBioRow(Icons.cake_outlined, 'Tempat, Tgl Lahir', [farmer.tempatLahir, farmer.tanggalLahir].where((e) => e.isNotEmpty).join(', ')),
                        if (farmer.ibuKandung.isNotEmpty)
                          _buildBioRow(Icons.family_restroom, 'Ibu Kandung', farmer.ibuKandung.toUpperCase()),
                        _buildBioRow(Icons.home_outlined, 'Alamat Domisili', farmer.displayAlamat),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Detail Lahan Kolom D & Kolom E
                _buildInfoRow(
                  farmer.isNonErdkk ? 'Blok Sawah (Kolom D)' : 'Luas Alokasi ERDKK (Kolom D)',
                  farmer.isNonErdkk ? (farmer.lahan.isNotEmpty ? farmer.lahan : '-') : '${farmer.displayLahanErdkk} Ha',
                ),
                if (farmer.revisi.isNotEmpty)
                  _buildInfoRow(
                    farmer.isNonErdkk ? 'Luas Lahan Asli (Kolom E)' : 'Revisi Lahan Asli (Kolom E)',
                    farmer.revisi,
                  ),
                _buildInfoRow('Kelompok Tani', 'Poktan Sri Mulyo, Ds. Kediren'),

                const SizedBox(height: 14),

                // Panel Aksi Admin: Edit Langsung ke Google Sheets!
                if (_authService.canManageCrud) ...[
                  SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.edit_note, size: 20, color: Colors.amber),
                      label: const Text('Edit Data & Simpan ke Google Sheets', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showEditAlokasiModal(farmer);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // Tombol Salin Bukti & WA
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          side: const BorderSide(color: GojekColors.primary),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.copy, size: 16, color: GojekColors.primary),
                        label: const Text('Salin Bukti', style: TextStyle(color: GojekColors.primary, fontWeight: FontWeight.w800, fontSize: 12)),
                        onPressed: () {
                          final uangLine = farmer.hasUang && _authService.isAdmin ? '\nNominal     : ${farmer.uang}' : '';
                          final ketLine = farmer.ket.isNotEmpty ? '\nCatatan     : ${farmer.ket}' : '';
                          final showSak = _authService.isAdmin;
                          final pupukLines = showSak
                              ? '''• Urea      : ${farmer.ureaSakInt} Sak (${farmer.ureaKgInt} kg)
• NPK       : ${farmer.npkSakInt} Sak (${farmer.npkKgInt} kg)
• Organik   : ${farmer.organikSakInt} Sak (${farmer.organikKgInt} kg)'''
                              : '''• Urea      : ${farmer.ureaKgInt} kg
• NPK       : ${farmer.npkKgInt} kg
• Organik   : ${farmer.organikKgInt} kg''';
                          final text = '''BUKTI ALOKASI PUPUK BERSUBSIDI MT3 2026
KELOMPOK TANI "SRI MULYO" DESA KEDIREN
==================================
Nama Petani : ${farmer.nama}
NIK KTP     : ${farmer.nik.isNotEmpty ? farmer.nik : '-'}
Luas Lahan  : ${farmer.displayLahanErdkk} Ha
----------------------------------
Alokasi Pupuk:
$pupukLines
----------------------------------
Status Kios : ${farmer.status}$uangLine$ketLine
==================================
Titik Serah: Kios Poktan Sri Mulyo, Kediren''';
                          Clipboard.setData(ClipboardData(text: text));
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Rincian bukti alokasi resmi berhasil disalin!'),
                              backgroundColor: GojekColors.primaryDark,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF25D366),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.chat, size: 16, color: Colors.white),
                        label: const Text('Hubungi WA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                        onPressed: () {
                          Navigator.pop(ctx);
                          final text = 'Halo Pengurus Poktan Sri Mulyo, konfirmasi alokasi pupuk atas nama ${farmer.nama} (NIK: ${farmer.nik}).';
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Pesan WA disalin! Kontak Kios: 0856-5562-0979'),
                              backgroundColor: Color(0xFF25D366),
                            ),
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
      },
    );
  }

  Widget _buildBioRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: GojekColors.primaryDark),
          const SizedBox(width: 6),
          Text('$label: ', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GojekColors.textSecondary)),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailBox({
    required String title,
    required String sak,
    required String kg,
    required Color color,
    required Color bg,
    bool showSak = true,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 4),
          if (showSak) ...[
            Text('$sak Sak', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color)),
            Text(kg == '-' ? '-' : '$kg kg', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color.withValues(alpha: 0.8))),
          ] else
            Text(kg == '-' ? '-' : '$kg kg', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: GojekColors.textSecondary)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: GojekColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final erdkkCount = _dataService.farmers.length;
    final nonErdkkCount = _dataService.nonErdkkFarmers.length;

    final filterItems = _isNonErdkkTab
        ? const [
            {'key': 'SEMUA', 'label': 'Semua'},
            {'key': 'SUDAH AMBIL', 'label': 'Sudah Ambil'},
            {'key': 'BELUM AMBIL', 'label': 'Belum Ambil'},
            {'key': 'SUDAH MASUK USULAN', 'label': 'Masuk Usulan'},
            {'key': 'PENGAJUAN DATA BARU', 'label': 'Pengajuan Baru'},
            {'key': 'BELUM USULAN', 'label': 'Belum Usulan'},
            {'key': 'SETOR KTP', 'label': 'Setor KTP'},
            {'key': 'SUDAH BAYAR', 'label': 'Sudah Bayar'},
          ]
        : const [
            {'key': 'SEMUA', 'label': 'Semua'},
            {'key': 'SUDAH AMBIL', 'label': 'Sudah Ambil'},
            {'key': 'BELUM AMBIL', 'label': 'Belum Ambil'},
            {'key': 'SETOR KTP', 'label': 'Setor KTP'},
            {'key': 'BELUM SETOR KTP', 'label': 'Belum Setor KTP'},
            {'key': 'SURAT KUASA', 'label': 'Surat Kuasa'},
            {'key': 'FOTO DI KIOS', 'label': 'Foto di Kios'},
            {'key': 'SUDAH BAYAR', 'label': 'Sudah Bayar'},
          ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _authService.isPetani
              ? 'Alokasi Pupuk Saya'
              : _authService.isGiarno
                  ? 'Distribusi Pupuk (Giarno)'
                  : 'GoTani · Alokasi Pembagian',
        ),
        actions: [
          IconButton(
            icon: _dataService.isLoading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: GojekColors.primary))
                : const Icon(Icons.sync, color: GojekColors.primary),
            tooltip: 'Sinkronkan Live Google Sheets',
            onPressed: _dataService.isLoading
                ? null
                : () async {
                    final messenger = ScaffoldMessenger.of(context);
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Menarik data live dari Google Sheets...'), duration: Duration(seconds: 1)),
                    );
                    final ok = await _dataService.syncOnline();
                    if (mounted) {
                      _applyFilter();
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(ok
                              ? 'Sinkronisasi berhasil! (${_dataService.farmers.length} e-RDKK · ${_dataService.nonErdkkFarmers.length} Non-eRDKK)'
                              : 'Gagal terhubung ke internet, menggunakan data tersimpan.'),
                          backgroundColor: ok ? GojekColors.primaryDark : GojekColors.orange,
                        ),
                      );
                    }
                  },
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_authService.isPetani) ...[
            // Search, Tab e-RDKK / Non-eRDKK, & Filter Header (persis Web App)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  // Tab Toggle: e-RDKK vs Non-eRDKK (khusus Admin; Giarno fokus e-RDKK tanpa Sak)
                  if (_authService.isAdmin) ...[
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: GojekColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: GojekColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _isNonErdkkTab = false;
                                  _selectedFilter = 'SEMUA';
                                  _applyFilter();
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: !_isNonErdkkTab ? GojekColors.primaryDark : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'e-RDKK ($erdkkCount)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: !_isNonErdkkTab ? Colors.white : GojekColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _isNonErdkkTab = true;
                                  _selectedFilter = 'SEMUA';
                                  _applyFilter();
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: _isNonErdkkTab ? GojekColors.blueDark : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Non-eRDKK ($nonErdkkCount)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: _isNonErdkkTab ? Colors.white : GojekColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  GojekSearchBar(
                    controller: _searchController,
                    hintText: _isNonErdkkTab
                        ? 'Cari nama, blok sawah, atau keterangan...'
                        : 'Cari nama petani, NIK, atau no urut...',
                    onChanged: (_) => _applyFilter(),
                    onClear: () => _applyFilter(),
                  ),

                  const SizedBox(height: 10),

                  // Multi-status Filter Chips (Identik dengan Web App)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: filterItems.map((item) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _buildFilterChip(item['key']!, item['label']!),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            // Total Count & Live Status Banner
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Menampilkan ${_filteredFarmers.length} Petani',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: GojekColors.textSecondary),
                  ),
                  Flexible(
                    child: Text(
                      _dataService.syncSource,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: GojekColors.primaryDark),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // List of Farmers
          Expanded(
            child: RefreshIndicator(
              color: GojekColors.primary,
              onRefresh: () async {
                await _dataService.syncOnline();
              },
              child: _filteredFarmers.isEmpty
                  ? ListView(
                      children: [
                        SizedBox(height: MediaQuery.of(context).size.height * 0.18),
                        Center(
                          child: Column(
                            children: [
                              Icon(Icons.search_off, size: 58, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text(
                                'Petani tidak ditemukan',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: GojekColors.textSecondary),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Coba ubah kata kunci atau filter status di atas',
                                style: TextStyle(fontSize: 12, color: GojekColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 90),
                      itemCount: _filteredFarmers.length,
                      itemBuilder: (ctx, idx) {
                        final farmer = _filteredFarmers[idx];
                        return FarmerCard(
                          farmer: farmer,
                          showSak: _authService.isAdmin,
                          onTap: () => _showDetailBottomSheet(farmer),
                          onEdit: _authService.canManageCrud ? () => _showEditAlokasiModal(farmer) : null,
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: _authService.canManageCrud
          ? FloatingActionButton.extended(
              backgroundColor: GojekColors.primary,
              elevation: 4,
              icon: const Icon(Icons.person_add_alt_1, color: Colors.white),
              label: const Text(
                'Tambah Non-eRDKK',
                style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 12.5),
              ),
              onPressed: _showAddNonErdkkModal,
            )
          : null,
    );
  }

  Widget _buildFilterChip(String filterKey, String label) {
    final isSelected = _selectedFilter == filterKey;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = filterKey;
          _applyFilter();
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? GojekColors.primary : GojekColors.background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? GojekColors.primary : GojekColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : GojekColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
