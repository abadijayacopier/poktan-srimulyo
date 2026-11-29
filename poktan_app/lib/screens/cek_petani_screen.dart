import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../models/farmer.dart';
import '../services/auth_service.dart';
import '../services/data_service.dart';
import '../widgets/farmer_card.dart';
import '../widgets/gojek_search_bar.dart';

class CekPetaniScreen extends StatefulWidget {
  final String? initialQuery;

  const CekPetaniScreen({super.key, this.initialQuery});

  @override
  State<CekPetaniScreen> createState() => _CekPetaniScreenState();
}

class _CekPetaniScreenState extends State<CekPetaniScreen> {
  final TextEditingController _searchController = TextEditingController();
  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();

  String _selectedFilter = 'SEMUA';
  List<Farmer> _filteredFarmers = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null) {
      _searchController.text = widget.initialQuery!;
    }
    _dataService.addListener(_onDataChanged);
    _authService.addListener(_onDataChanged);
    _applyFilter();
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
      _filteredFarmers = _dataService.search(
        _searchController.text,
        statusFilter: _selectedFilter,
      );
    });
  }

  // Verifikasi Hak Akses Pengurus (Admin Poktan)
  void _ensurePengurusAccess(VoidCallback onGranted) {
    if (_authService.isPengurus) {
      onGranted();
      return;
    }

    final pinController = TextEditingController();
    bool obscure = true;
    String? errorText;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.lock_outline, color: GojekColors.primary),
              SizedBox(width: 8),
              Text('Akses Pengurus Poktan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Fitur Tambah, Edit, Hapus, dan Ubah Status data hanya untuk Pengurus Poktan Sri Mulyo.',
                style: TextStyle(fontSize: 12, color: GojekColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                obscureText: obscure,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'PIN Pengurus (Default: 1234)',
                  errorText: errorText,
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility : Icons.visibility_off, size: 18),
                    onPressed: () => setDialogState(() => obscure = !obscure),
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: GojekColors.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: GojekColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                final pin = pinController.text.trim();
                final ok = _authService.loginAsAdmin(pin);
                if (ok) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Akses Pengurus Poktan aktif!'),
                      backgroundColor: GojekColors.primaryDark,
                    ),
                  );
                  onGranted();
                } else {
                  setDialogState(() {
                    errorText = 'PIN salah! Gunakan PIN default 1234';
                  });
                }
              },
              child: const Text('Buka Akses', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  // UPDATE CEPAT STATUS
  void _toggleFarmerStatus(Farmer farmer) async {
    await _dataService.toggleFarmerStatus(farmer.nik);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Status ${farmer.nama} berhasil diubah!'),
          backgroundColor: GojekColors.primaryDark,
        ),
      );
    }
  }

  // DELETE PETANI
  void _confirmDeleteFarmer(Farmer farmer) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: Colors.red),
            SizedBox(width: 8),
            Text('Hapus Petani?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus data petani "${farmer.nama}" (NIK: ${farmer.nik}) dari sistem Poktan Sri Mulyo?',
          style: const TextStyle(fontSize: 13, color: GojekColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: GojekColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await _dataService.deleteFarmer(farmer.nik);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Data ${farmer.nama} berhasil dihapus.'),
                    backgroundColor: Colors.red.shade700,
                  ),
                );
              }
            },
            child: const Text('Ya, Hapus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  // CREATE / UPDATE MODAL FORM
  void _showFarmerFormModal({Farmer? existing}) {
    final isEdit = existing != null;
    final namaCtrl = TextEditingController(text: existing?.nama ?? '');
    final nikCtrl = TextEditingController(text: existing?.nik ?? '');
    final lahanCtrl = TextEditingController(text: existing?.lahan ?? '0.25');
    final ureaSakCtrl = TextEditingController(text: existing?.ureaSak ?? '1');
    final ureaKgCtrl = TextEditingController(text: existing?.urea ?? '50');
    final npkSakCtrl = TextEditingController(text: existing?.npkSak ?? '1');
    final npkKgCtrl = TextEditingController(text: existing?.npk ?? '50');
    final organikSakCtrl = TextEditingController(text: existing?.organikSak ?? '1');
    final organikKgCtrl = TextEditingController(text: existing?.organik ?? '40');
    final tempatLahirCtrl = TextEditingController(text: existing?.tempatLahir ?? 'MAGETAN');
    final tglLahirCtrl = TextEditingController(text: existing?.tanggalLahir ?? '01-01-1970');
    final ibuKandungCtrl = TextEditingController(text: existing?.ibuKandung ?? '');
    final alamatCtrl = TextEditingController(text: existing?.alamat ?? 'Dsn. Kediren RT 001 RW 001, Ds. Kediren');
    String statusVal = existing?.status ?? 'BELUM AMBIL';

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
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(color: GojekColors.border, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isEdit ? 'Edit Data Petani' : 'Tambah Petani Baru',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: GojekColors.textPrimary),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: GojekColors.divider),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Text('1. Data Identitas Petani', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: GojekColors.textPrimary)),
                      const SizedBox(height: 10),
                      TextField(
                        controller: namaCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: _formDeco('Nama Lengkap Sesuai KTP'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: nikCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 16,
                        enabled: !isEdit,
                        decoration: _formDeco('Nomor Induk Kependudukan (NIK 16 Digit)'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: lahanCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _formDeco('Luas Lahan e-RDKK (Hektar)'),
                      ),
                      const SizedBox(height: 10),
                      InputDecorator(
                        decoration: _formDeco('Status Penebusan Kios'),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: statusVal,
                            isDense: true,
                            items: const [
                              DropdownMenuItem(value: 'BELUM AMBIL', child: Text('BELUM AMBIL')),
                              DropdownMenuItem(value: 'SUDAH AMBIL, SETOR KTP', child: Text('SUDAH AMBIL, SETOR KTP')),
                              DropdownMenuItem(value: 'SUDAH AMBIL, SURAT KUASA', child: Text('SUDAH AMBIL, SURAT KUASA')),
                            ],
                            onChanged: (val) {
                              if (val != null) setModalState(() => statusVal = val);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text('2. Alokasi Kuota Pupuk Bersubsidi', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: GojekColors.textPrimary)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: ureaSakCtrl, keyboardType: TextInputType.number, decoration: _formDeco('Sak Urea'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: ureaKgCtrl, keyboardType: TextInputType.number, decoration: _formDeco('Kg Urea'))),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: npkSakCtrl, keyboardType: TextInputType.number, decoration: _formDeco('Sak NPK'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: npkKgCtrl, keyboardType: TextInputType.number, decoration: _formDeco('Kg NPK'))),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: organikSakCtrl, keyboardType: TextInputType.number, decoration: _formDeco('Sak Org'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: organikKgCtrl, keyboardType: TextInputType.number, decoration: _formDeco('Kg Org'))),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text('3. Biodata Tambahan e-RDKK', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: GojekColors.textPrimary)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: tempatLahirCtrl, textCapitalization: TextCapitalization.characters, decoration: _formDeco('Tempat Lahir'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: tglLahirCtrl, decoration: _formDeco('Tgl Lahir (DD-MM-YYYY)'))),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: ibuKandungCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: _formDeco('Nama Ibu Kandung'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: alamatCtrl,
                        decoration: _formDeco('Alamat Lengkap / RT RW Kediren'),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GojekColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                          onPressed: () async {
                            final nama = namaCtrl.text.trim().toUpperCase();
                            final nik = nikCtrl.text.trim();
                            if (nama.isEmpty || nik.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Nama dan NIK wajib diisi!'), backgroundColor: Colors.red),
                              );
                              return;
                            }

                            final farmerObj = Farmer(
                              no: isEdit ? existing.no : '${_dataService.farmers.length + 1}',
                              nik: nik,
                              nama: nama,
                              lahan: lahanCtrl.text.trim(),
                              status: statusVal,
                              urea: ureaKgCtrl.text.trim(),
                              npk: npkKgCtrl.text.trim(),
                              organik: organikKgCtrl.text.trim(),
                              ureaSak: ureaSakCtrl.text.trim(),
                              npkSak: npkSakCtrl.text.trim(),
                              organikSak: organikSakCtrl.text.trim(),
                              tempatLahir: tempatLahirCtrl.text.trim(),
                              tanggalLahir: tglLahirCtrl.text.trim(),
                              ibuKandung: ibuKandungCtrl.text.trim(),
                              alamat: alamatCtrl.text.trim(),
                            );

                            if (isEdit) {
                              await _dataService.updateFarmer(existing.nik, farmerObj);
                              if (ctx.mounted) {
                                Navigator.pop(ctx);
                              }
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Data $nama berhasil diperbarui!'), backgroundColor: GojekColors.primaryDark),
                                );
                              }
                            } else {
                              final success = await _dataService.addFarmer(farmerObj);
                              if (success) {
                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                }
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Petani baru $nama berhasil ditambahkan!'), backgroundColor: GojekColors.primaryDark),
                                  );
                                }
                              } else {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('NIK sudah terdaftar sebelumnya!'), backgroundColor: Colors.red),
                                  );
                                }
                              }
                            }
                          },
                          child: Text(isEdit ? 'Simpan Perubahan' : 'Tambah Petani', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                        ),
                      ),
                      const SizedBox(height: 20),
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

  InputDecoration _formDeco(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: GojekColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.primary, width: 1.5)),
    );
  }

  void _showDetailBottomSheet(Farmer farmer) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: GojekColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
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
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: GojekColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'NIK: ${farmer.nik}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontFamily: 'monospace',
                            color: GojekColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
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
              const SizedBox(height: 16),
              Container(height: 1, color: GojekColors.divider),
              const SizedBox(height: 14),

              // Rincian Alokasi Pupuk
              const Text(
                'Alokasi Pupuk Subsidi MT3 2026',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: GojekColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildDetailBox(
                      title: 'Urea (50kg)',
                      sak: farmer.ureaSak,
                      kg: farmer.urea,
                      color: Colors.green.shade800,
                      bg: Colors.green.shade50,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildDetailBox(
                      title: 'NPK Phonska',
                      sak: farmer.npkSak,
                      kg: farmer.npk,
                      color: Colors.orange.shade800,
                      bg: Colors.orange.shade50,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildDetailBox(
                      title: 'Petroganik',
                      sak: farmer.organikSak,
                      kg: farmer.organik,
                      color: Colors.brown.shade800,
                      bg: Colors.brown.shade50,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Biodata Petani e-RDKK Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: GojekColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: GojekColors.primary.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.cake_outlined, size: 15, color: GojekColors.primaryDark),
                        const SizedBox(width: 6),
                        const Text('Tempat, Tgl Lahir: ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GojekColors.textSecondary)),
                        Expanded(
                          child: Text(
                            '${farmer.tempatLahir}, ${farmer.tanggalLahir}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.family_restroom, size: 15, color: GojekColors.primaryDark),
                        const SizedBox(width: 6),
                        const Text('Nama Ibu Kandung: ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GojekColors.textSecondary)),
                        Expanded(
                          child: Text(
                            farmer.ibuKandung.toUpperCase(),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.home_outlined, size: 15, color: GojekColors.primaryDark),
                        const SizedBox(width: 6),
                        const Text('Alamat Domisili: ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GojekColors.textSecondary)),
                        Expanded(
                          child: Text(
                            farmer.alamat,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Detail Informasi Tambahan
              _buildInfoRow('Luas Lahan e-RDKK', '${farmer.lahan} Hektar (Ha)'),
              if (farmer.revisi.isNotEmpty)
                _buildInfoRow('Luas Lahan Revisi Fisik', '${farmer.revisi} Hektar (Ha)'),
              _buildInfoRow('Status Penebusan Kios', farmer.status),
              if (farmer.uang.isNotEmpty)
                _buildInfoRow('Nominal Pembayaran', farmer.uang),
              if (farmer.ket.isNotEmpty)
                _buildInfoRow('Catatan Khusus Kios', farmer.ket),
              _buildInfoRow('Kelompok Tani', 'Poktan Sri Mulyo, Ds. Kediren, Lembeyan'),

              const SizedBox(height: 12),

              // Disclaimer Resmi Kementerian Pertanian
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: GojekColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: GojekColors.border),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.gavel, size: 16, color: GojekColors.primaryDark),
                    SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alokasi Resmi Dari Kementerian Pertanian',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Dihitung dari luas lahan e-RDKK, bukan wewenang pengurus kelompok tani atau kios merubah alokasi tersebut tanpa dasar regulasi pusat.',
                            style: TextStyle(fontSize: 10, color: GojekColors.textSecondary, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Tombol Tindakan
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
                      label: const Text('Salin Bukti', style: TextStyle(color: GojekColors.primary, fontWeight: FontWeight.w700)),
                      onPressed: () {
                        final text = '''BUKTI ALOKASI PUPUK BERSUBSIDI MT3 2026
KELOMPOK TANI "SRI MULYO" DESA KEDIREN
==================================
Nama Petani : ${farmer.nama}
NIK KTP     : ${farmer.nik}
Ibu Kandung : ${farmer.ibuKandung}
Alamat      : ${farmer.alamat}
Luas Lahan  : ${farmer.lahan} Ha
----------------------------------
Alokasi Pupuk:
• Urea      : ${farmer.ureaSak} Sak (${farmer.urea} kg)
• NPK       : ${farmer.npkSak} Sak (${farmer.npk} kg)
• Organik   : ${farmer.organikSak} Sak (${farmer.organik} kg)
----------------------------------
Status Kios : ${farmer.status}
Nominal     : ${farmer.uang.isNotEmpty ? farmer.uang : '-'}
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: GojekColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.chat, size: 18, color: Colors.white),
                      label: const Text('Hubungi WA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showWaConfirmation(farmer);
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Panel Aksi Kelola Data Petani (CRUD Pengurus)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: GojekColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: GojekColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.admin_panel_settings, size: 16, color: GojekColors.primaryDark),
                            SizedBox(width: 6),
                            Text(
                              'Kelola Data (Fitur CRUD)',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: GojekColors.primarySoft, borderRadius: BorderRadius.circular(6)),
                          child: const Text('Admin Poktan', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: GojekColors.primaryDark)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        // 1. Ubah Status Cepat
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: farmer.isSudahAmbil ? GojekColors.orange : GojekColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.swap_horiz, size: 16),
                            label: Text(
                              farmer.isSudahAmbil ? 'Tandai Belum' : 'Tandai Sudah',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _ensurePengurusAccess(() => _toggleFarmerStatus(farmer));
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        // 2. Edit Data
                        IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: GojekColors.blue.withValues(alpha: 0.12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.edit, size: 18, color: GojekColors.blueDark),
                          tooltip: 'Edit Data Petani',
                          onPressed: () {
                            Navigator.pop(ctx);
                            _ensurePengurusAccess(() => _showFarmerFormModal(existing: farmer));
                          },
                        ),
                        const SizedBox(width: 4),
                        // 3. Hapus Petani
                        IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.red.withValues(alpha: 0.12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                          tooltip: 'Hapus Petani',
                          onPressed: () {
                            Navigator.pop(ctx);
                            _ensurePengurusAccess(() => _confirmDeleteFarmer(farmer));
                          },
                        ),
                      ],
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

  void _showWaConfirmation(Farmer farmer) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.chat, color: Color(0xFF25D366)),
            SizedBox(width: 8),
            Text('Konfirmasi WhatsApp', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hubungi Pengurus Poktan Sri Mulyo (0856-5562-0979) via WhatsApp untuk penebusan pupuk:',
              style: TextStyle(fontSize: 13, color: GojekColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GojekColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: GojekColors.border),
              ),
              child: Text(
                'Halo Pengurus Poktan Sri Mulyo, saya ingin konfirmasi alokasi pupuk atas nama ${farmer.nama} (NIK: ${farmer.nik}). Mohon info jadwal pengambilan.',
                style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: GojekColors.textPrimary),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup', style: TextStyle(color: GojekColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              final text = 'Halo Pengurus Poktan Sri Mulyo, saya ingin konfirmasi alokasi pupuk atas nama ${farmer.nama} (NIK: ${farmer.nik}).';
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Pesan WA telah disalin! Silakan kirim ke 0856-5562-0979'),
                  backgroundColor: Color(0xFF25D366),
                ),
              );
            },
            child: const Text('Salin Pesan WA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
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
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 4),
          Text('$sak Sak', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color)),
          Text('$kg kg', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color.withValues(alpha: 0.8))),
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
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: GojekColors.textPrimary)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GoTani · Cek Kuota Pupuk'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync, color: GojekColors.primary),
            tooltip: 'Sinkronkan Google Sheets',
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              messenger.showSnackBar(
                const SnackBar(content: Text('Menghubungkan ke Google Sheets...'), duration: Duration(seconds: 1)),
              );
              final ok = await _dataService.syncOnline();
              if (mounted) {
                _applyFilter();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(ok ? 'Sinkronisasi berhasil!' : 'Mode offline aktif (menggunakan data lokal)'),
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
          // Search & Filter Header
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                GojekSearchBar(
                  controller: _searchController,
                  onChanged: (_) => _applyFilter(),
                  onClear: () => _applyFilter(),
                ),
                const SizedBox(height: 12),
                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('SEMUA', 'Semua (${_dataService.farmers.length})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('SUDAH', 'Sudah Ambil'),
                      const SizedBox(width: 8),
                      _buildFilterChip('BELUM', 'Belum Ambil'),
                      const SizedBox(width: 8),
                      _buildFilterChip('KTP', 'Setor KTP'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Total Count Banner
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_filteredFarmers.length} Petani Terdata',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: GojekColors.textSecondary,
                  ),
                ),
                Text(
                  _dataService.syncSource,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: GojekColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),

          // List of Farmers
          Expanded(
            child: _filteredFarmers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'Petani tidak ditemukan',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: GojekColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Pastikan NIK atau Nama dieja dengan benar',
                          style: TextStyle(fontSize: 12, color: GojekColors.textMuted),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: _filteredFarmers.length,
                    itemBuilder: (ctx, idx) {
                      final farmer = _filteredFarmers[idx];
                      return FarmerCard(
                        farmer: farmer,
                        onTap: () => _showDetailBottomSheet(farmer),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: GojekColors.primary,
        elevation: 4,
        icon: const Icon(Icons.person_add_alt_1, color: Colors.white),
        label: const Text(
          'Tambah Petani',
          style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 13),
        ),
        onPressed: () => _ensurePengurusAccess(() => _showFarmerFormModal()),
      ),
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
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : GojekColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
