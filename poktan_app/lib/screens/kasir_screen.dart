import '../widgets/admin_only_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';
import '../models/farmer.dart';
import '../services/activity_log_service.dart';
import '../services/auth_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/data_service.dart';
import '../services/notification_service.dart';
import '../widgets/status_badge.dart';
import 'printer_settings_screen.dart';

class KasirScreen extends StatefulWidget {
  const KasirScreen({super.key});

  @override
  State<KasirScreen> createState() => _KasirScreenState();
}

class _KasirScreenState extends State<KasirScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DataService _dataService = DataService();
  final AuthService _authService = AuthService();
  final BluetoothPrinterService _printer = BluetoothPrinterService();

  // State Transaksi Kasir
  Farmer? _selectedFarmer;
  final TextEditingController _manualNamaCtrl = TextEditingController();
  final TextEditingController _bayarCtrl = TextEditingController();
  final TextEditingController _catatanCtrl = TextEditingController();

  // Qty & Harga Satuan (Default persis rumus Code.gs: Urea 105rb, NPK 110rb, Organik 35rb -> 1+1+1 = Rp 250.000)
  int _qtyUrea = 0;
  int _qtyNpk = 0;
  int _qtyOrg = 0;
  int _hargaUrea = 105000;
  int _hargaNpk = 110000;
  int _hargaOrg = 35000;

  // Tambahan item bebas (misal ongkos / obat / lainnya)
  final TextEditingController _extraNamaCtrl = TextEditingController();
  final TextEditingController _extraHargaCtrl = TextEditingController();

  // Sinkronisasi otomatis ke Google Sheet ALOKASI PEMBAGIAN
  bool _syncToSheet = true;
  final Set<String> _statusForSheet = {'SUDAH AMBIL', 'SETOR KTP', 'SUDAH BAYAR'};
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _manualNamaCtrl.dispose();
    _bayarCtrl.dispose();
    _catatanCtrl.dispose();
    _extraNamaCtrl.dispose();
    _extraHargaCtrl.dispose();
    super.dispose();
  }

  int get _extraAmount => int.tryParse(_extraHargaCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  int get _totalBayar =>
      (_qtyUrea * _hargaUrea) + (_qtyNpk * _hargaNpk) + (_qtyOrg * _hargaOrg) + _extraAmount;

  int get _uangDiterima => int.tryParse(_bayarCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  int get _kembalian => _uangDiterima > 0 ? (_uangDiterima - _totalBayar) : 0;

  void _selectFarmer(Farmer farmer) {
    setState(() {
      _selectedFarmer = farmer;
      _manualNamaCtrl.text = farmer.nama;
      _qtyUrea = farmer.ureaSakInt;
      _qtyNpk = farmer.npkSakInt;
      _qtyOrg = farmer.organikSakInt;
      _catatanCtrl.text = farmer.ket;
      // Pre-fill uang pas
      final total = _totalBayar;
      _bayarCtrl.text = total > 0 ? '$total' : '';
      // Pertahankan status lama jika ada, tambahkan SUDAH AMBIL
      _statusForSheet
        ..clear()
        ..addAll(farmer.statusTags.map((e) => e.toUpperCase()).where((e) => e != 'BELUM AMBIL'))
        ..add('SUDAH AMBIL');
      if (!_statusForSheet.contains('SETOR KTP') && !_statusForSheet.contains('BELUM SETOR KTP') && !_statusForSheet.contains('FOTO DI KIOS')) {
        _statusForSheet.add('SETOR KTP');
      }
    });
  }

  void _resetForm() {
    setState(() {
      _selectedFarmer = null;
      _manualNamaCtrl.clear();
      _bayarCtrl.clear();
      _catatanCtrl.clear();
      _extraNamaCtrl.clear();
      _extraHargaCtrl.clear();
      _qtyUrea = 0;
      _qtyNpk = 0;
      _qtyOrg = 0;
      _statusForSheet
        ..clear()
        ..addAll(['SUDAH AMBIL', 'SETOR KTP', 'SUDAH BAYAR']);
    });
  }

  void _openFarmerPicker() {
    final searchCtrl = TextEditingController();
    bool onlyBelumAmbil = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final all = _dataService.allFarmers.where((f) {
            if (onlyBelumAmbil && !f.isBelumAmbil) return false;
            if (q.isEmpty) return true;
            return f.nama.toLowerCase().contains(q) || f.nik.contains(q) || f.no.contains(q);
          }).toList();

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Pilih Petani (Live Google Sheets)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Ketik nama petani atau NIK...',
                      prefixIcon: const Icon(Icons.search, color: GojekColors.primary),
                      filled: true,
                      fillColor: GojekColors.background,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: [
                      FilterChip(
                        selected: onlyBelumAmbil,
                        label: const Text('Hanya Belum Ambil', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        selectedColor: GojekColors.orangeSoft,
                        onSelected: (v) => setModalState(() => onlyBelumAmbil = v),
                      ),
                      const Spacer(),
                      Text('${all.length} Petani', style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    itemCount: all.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: GojekColors.divider),
                    itemBuilder: (c, idx) {
                      final f = all[idx];
                      return ListTile(
                        title: Text(f.nama, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${f.nik.isNotEmpty ? f.maskedNik : "Non-eRDKK"} · Urea ${f.ureaSakInt} · NPK ${f.npkSakInt} · Org ${f.organikSakInt} Sak',
                              style: const TextStyle(fontSize: 11),
                            ),
                            const SizedBox(height: 3),
                            StatusChipsWrap(tags: f.statusTags, fontSize: 9),
                          ],
                        ),
                        trailing: const Icon(Icons.add_circle, color: GojekColors.primary),
                        onTap: () {
                          Navigator.pop(ctx);
                          _selectFarmer(f);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openEditHargaDialog() {
    final uCtrl = TextEditingController(text: '$_hargaUrea');
    final nCtrl = TextEditingController(text: '$_hargaNpk');
    final oCtrl = TextEditingController(text: '$_hargaOrg');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Atur Harga Satuan Pupuk / Sak', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: uCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga Urea / Sak (Rp)')),
            const SizedBox(height: 8),
            TextField(controller: nCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga NPK Phonska / Sak (Rp)')),
            const SizedBox(height: 8),
            TextField(controller: oCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga Organik / Sak (Rp)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: GojekColors.primary, foregroundColor: Colors.white),
            onPressed: () {
              setState(() {
                _hargaUrea = int.tryParse(uCtrl.text.trim()) ?? _hargaUrea;
                _hargaNpk = int.tryParse(nCtrl.text.trim()) ?? _hargaNpk;
                _hargaOrg = int.tryParse(oCtrl.text.trim()) ?? _hargaOrg;
              });
              Navigator.pop(ctx);
            },
            child: const Text('Simpan Harga'),
          ),
        ],
      ),
    );
  }

  Future<void> _prosesTransaksi() async {
    final namaPembeli = _manualNamaCtrl.text.trim().isNotEmpty
        ? _manualNamaCtrl.text.trim().toUpperCase()
        : (_selectedFarmer?.nama ?? '');

    if (namaPembeli.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih petani atau masukkan nama pembeli terlebih dahulu!'), backgroundColor: Colors.red),
      );
      return;
    }

    final List<KasirNotaItem> items = [];
    if (_qtyUrea > 0) items.add(KasirNotaItem(nama: 'Pupuk Urea (50kg)', qty: _qtyUrea, satuan: 'Sak', hargaSatuan: _hargaUrea));
    if (_qtyNpk > 0) items.add(KasirNotaItem(nama: 'Pupuk NPK Phonska', qty: _qtyNpk, satuan: 'Sak', hargaSatuan: _hargaNpk));
    if (_qtyOrg > 0) items.add(KasirNotaItem(nama: 'Pupuk Organik (40kg)', qty: _qtyOrg, satuan: 'Sak', hargaSatuan: _hargaOrg));
    if (_extraAmount > 0) {
      items.add(KasirNotaItem(
        nama: _extraNamaCtrl.text.trim().isEmpty ? 'Biaya / Item Tambahan' : _extraNamaCtrl.text.trim(),
        qty: 1,
        satuan: 'Pkt',
        hargaSatuan: _extraAmount,
      ));
    }

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal pilih 1 item pupuk atau nominal transaksi!'), backgroundColor: Colors.orange),
      );
      return;
    }

    final total = _totalBayar;
    final bayar = _uangDiterima > 0 ? _uangDiterima : total;
    final kembalian = bayar - total;

    if (kembalian < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Uang diterima kurang ${BluetoothPrinterService.formatRp(kembalian.abs())}!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);

    bool syncedSheet = false;
    String? sheetWarning;
    final statusStr = _statusForSheet.join(', ');

    // 1. Jika petani dipilih & switch sinkron Google Sheets aktif & Admin punya token server -> tulis langsung ke sheet!
    if (_selectedFarmer != null && _syncToSheet && _authService.isAdmin) {
      final updatedFarmer = _selectedFarmer!.copyWith(
        status: statusStr,
        ureaSak: '$_qtyUrea',
        npkSak: '$_qtyNpk',
        organikSak: '$_qtyOrg',
        uang: BluetoothPrinterService.formatRp(total),
        ket: _catatanCtrl.text.trim(),
      );
      final saveRes = await _dataService.saveFarmerToSheet(updatedFarmer);
      if (saveRes['sukses'] == true) {
        syncedSheet = true;
      } else {
        sheetWarning = saveRes['pesan']?.toString();
      }
    }

    // 2. Buat objek Nota Transaksi
    final now = DateTime.now();
    final noNota = 'SM-${now.year % 100}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final tglStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final tx = KasirTransaction(
      noNota: noNota,
      tanggal: tglStr,
      kasir: _authService.displayName,
      namaPetani: namaPembeli,
      nik: _selectedFarmer?.nik ?? '',
      sheetRow: _selectedFarmer?.sheetRow ?? 0,
      items: items,
      total: total,
      bayar: bayar,
      kembalian: kembalian,
      statusPenebusan: statusStr,
      catatan: _catatanCtrl.text.trim(),
      syncedToSheet: syncedSheet,
    );

    await _printer.addTransaction(tx);

    // 3. Catat ke Log Aktivitas & Pusat Notifikasi
    ActivityLogService().record(
      aktivitas: 'Transaksi Kasir',
      detail: 'Nota $noNota · $namaPembeli · Total ${BluetoothPrinterService.formatRp(total)} (U:$_qtyUrea N:$_qtyNpk O:$_qtyOrg Sak)${syncedSheet ? " · Sinkron Sheet" : ""}',
    );
    NotificationService().addNotification(
      id: 'kasir_$noNota',
      title: 'Nota Kasir $noNota Selesai',
      message: '$namaPembeli membayar ${BluetoothPrinterService.formatRp(total)}.',
      icon: Icons.point_of_sale,
      color: const Color(0xFF00AA13),
      actionRoute: 'kasir',
    );

    // 4. Jika auto-print aktif & printer sudah tersimpan, langsung cetak!
    if (_printer.autoPrintAfterSale && _printer.savedAddress != null) {
      await _printer.printKasirNota(tx);
    }

    if (!mounted) return;
    setState(() => _isProcessing = false);

    // Tampilkan Pratinjau Struk Thermal & Tombol Cetak Printer Bluetooth
    _showReceiptPreviewModal(tx, sheetWarning: sheetWarning);
    _resetForm();
  }

  void _showReceiptPreviewModal(KasirTransaction tx, {String? sheetWarning}) {
    bool isPrinting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.88,
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.check_circle, color: GojekColors.primary, size: 22),
                          SizedBox(width: 8),
                          Text('Pratinjau Nota Thermal', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                ),

                if (tx.syncedToSheet)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: GojekColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: GojekColors.primary.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_done, size: 16, color: GojekColors.primaryDark),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Status & Nominal otomatis tersimpan ke Google Sheets (Baris #${tx.sheetRow})!',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.primaryDark),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (sheetWarning != null)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: Text(
                      'Nota tersimpan lokal (Sheet belum terupdate: $sheetWarning)',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.amber.shade900),
                    ),
                  ),

                // Kertas Struk Virtual bergaya Thermal Printer
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 12, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _printer.kiosTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                          Text(
                            _printer.kiosAddress,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 10.5, color: Colors.black54),
                          ),
                          Text(
                            _printer.kiosPhone,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.black54),
                          ),
                          const Divider(height: 18, thickness: 1.2),
                          const Text(
                            'NOTA PENEBUSAN PUPUK SUBSIDI',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                          const Divider(height: 16),
                          _receiptLine('No. Nota', tx.noNota),
                          _receiptLine('Tanggal', tx.tanggal),
                          _receiptLine('Kasir', tx.kasir),
                          const Divider(height: 16),
                          _receiptLine('Petani', tx.namaPetani, bold: true),
                          if (tx.nik.isNotEmpty) _receiptLine('NIK', tx.nik),
                          if (tx.statusPenebusan.isNotEmpty) _receiptLine('Status', tx.statusPenebusan),
                          const Divider(height: 16),
                          ...tx.items.map(
                            (it) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(it.nama, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w800, fontSize: 11.5)),
                                  _receiptLine(
                                    '  ${it.qty} ${it.satuan} x ${BluetoothPrinterService.formatRp(it.hargaSatuan)}',
                                    BluetoothPrinterService.formatRp(it.subtotal),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Divider(height: 16, thickness: 1.2),
                          _receiptLine('TOTAL BAYAR', BluetoothPrinterService.formatRp(tx.total), bold: true, size: 13),
                          _receiptLine('TUNAI / BAYAR', BluetoothPrinterService.formatRp(tx.bayar)),
                          _receiptLine('KEMBALIAN', BluetoothPrinterService.formatRp(tx.kembalian)),
                          if (tx.catatan.isNotEmpty) ...[
                            const Divider(height: 14),
                            Text('Catatan: ${tx.catatan}', style: const TextStyle(fontFamily: 'monospace', fontSize: 10.5)),
                          ],
                          const Divider(height: 18, thickness: 1.2),
                          Text(
                            _printer.footerNote,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Footer Buttons: Cetak Bluetooth, Atur Printer, Salin WA
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                  color: Colors.white,
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GojekColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          icon: isPrinting
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.print, size: 20),
                          label: Text(
                            isPrinting
                                ? 'Mencetak ke Printer Bluetooth...'
                                : _printer.savedName != null
                                    ? 'Cetak Nota ke ${_printer.savedName}'
                                    : 'Cetak ke Printer Bluetooth',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                          onPressed: isPrinting
                              ? null
                              : () async {
                                  if (_printer.savedAddress == null) {
                                    Navigator.pop(ctx);
                                    Navigator.push(context, MaterialPageRoute(builder: (_) => const PrinterSettingsScreen()));
                                    return;
                                  }
                                  final messenger = ScaffoldMessenger.of(context);
                                  setModalState(() => isPrinting = true);
                                  final res = await _printer.printKasirNota(tx);
                                  if (ctx.mounted) {
                                    setModalState(() => isPrinting = false);
                                  }
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(res['pesan']?.toString() ?? ''),
                                      backgroundColor: res['sukses'] == true ? GojekColors.primaryDark : Colors.red.shade700,
                                    ),
                                  );
                                },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFF25D366)),
                                foregroundColor: const Color(0xFF25D366),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.chat, size: 16),
                              label: const Text('Salin Nota WA', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: _printer.buildWhatsappNotaText(tx)));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Teks nota disalin! Siap kirim ke WhatsApp petani.'), backgroundColor: Color(0xFF25D366)),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: GojekColors.blueDark),
                                foregroundColor: GojekColors.blueDark,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.settings_bluetooth, size: 16),
                              label: const Text('Atur Printer', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                              onPressed: () {
                                Navigator.push(context, MaterialPageRoute(builder: (_) => const PrinterSettingsScreen()));
                              },
                            ),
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
      ),
    );
  }

  Widget _receiptLine(String left, String right, {bool bold = false, double size = 11}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            left,
            style: TextStyle(fontFamily: 'monospace', fontSize: size, fontWeight: bold ? FontWeight.w900 : FontWeight.w500),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              right,
              textAlign: TextAlign.end,
              style: TextStyle(fontFamily: 'monospace', fontSize: size, fontWeight: bold ? FontWeight.w900 : FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService().isAdmin) return const AdminOnlyView(fitur: 'GoKasir');
    return ListenableBuilder(
      listenable: _printer,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: GojekColors.background,
          appBar: AppBar(
            title: const Text('GoKasir · Kasir & Nota Thermal'),
            actions: [
              IconButton(
                icon: Icon(
                  _printer.isConnected ? Icons.print : Icons.print_outlined,
                  color: _printer.isConnected ? GojekColors.primary : GojekColors.textSecondary,
                ),
                tooltip: 'Pengaturan Printer Bluetooth',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrinterSettingsScreen())),
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              labelColor: GojekColors.primaryDark,
              unselectedLabelColor: GojekColors.textSecondary,
              indicatorColor: GojekColors.primary,
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              tabs: [
                const Tab(icon: Icon(Icons.point_of_sale, size: 18), text: 'Kasir Baru'),
                Tab(icon: const Icon(Icons.history, size: 18), text: 'Riwayat (${_printer.transactions.length})'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildKasirFormTab(),
              _buildHistoryTab(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildKasirFormTab() {
    final total = _totalBayar;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Status Printer Banner Mini
        InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrinterSettingsScreen())),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _printer.isConnected ? GojekColors.primarySoft : Colors.amber.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _printer.isConnected ? GojekColors.primary.withValues(alpha: 0.35) : Colors.amber.shade300,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _printer.isConnected ? Icons.bluetooth_connected : Icons.bluetooth_searching,
                  color: _printer.isConnected ? GojekColors.primaryDark : Colors.amber.shade900,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _printer.isConnected
                        ? 'Printer Siap: ${_printer.savedName} (${_printer.paperMm}mm)'
                        : _printer.savedName != null
                            ? 'Printer Tersimpan: ${_printer.savedName} (Ketuk untuk sambungkan)'
                            : 'Printer Bluetooth belum diatur · Ketuk untuk atur',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: _printer.isConnected ? GojekColors.primaryDark : Colors.amber.shade900,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 1. PILIH PETANI / PEMBELI
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: GojekColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('1. Data Petani / Pembeli', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900)),
                  TextButton.icon(
                    onPressed: _openFarmerPicker,
                    icon: const Icon(Icons.person_search, size: 17),
                    label: const Text('Pilih Petani', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                ],
              ),
              TextField(
                controller: _manualNamaCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: 'Pilih dari daftar e-RDKK atau ketik nama...',
                  prefixIcon: const Icon(Icons.person_outline, color: GojekColors.primary),
                  suffixIcon: _selectedFarmer != null
                      ? IconButton(icon: const Icon(Icons.clear, size: 18), onPressed: _resetForm)
                      : null,
                  filled: true,
                  fillColor: GojekColors.background,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
                ),
              ),
              if (_selectedFarmer != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: GojekColors.primarySoft.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NIK: ${_selectedFarmer!.nik.isNotEmpty ? _selectedFarmer!.nik : "-"} · Baris Sheet #${_selectedFarmer!.sheetRow}',
                        style: const TextStyle(fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.w700, color: GojekColors.primaryDark),
                      ),
                      const SizedBox(height: 4),
                      StatusChipsWrap(tags: _selectedFarmer!.statusTags, fontSize: 9.5),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 2. KERANJANG PUPUK (UREA, NPK, ORGANIK)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: GojekColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('2. Rincian Pupuk Ditebus', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900)),
                  TextButton.icon(
                    onPressed: _openEditHargaDialog,
                    icon: const Icon(Icons.edit, size: 14),
                    label: const Text('Ubah Harga', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _buildQtyRow(
                title: 'Urea (50 kg)',
                price: _hargaUrea,
                qty: _qtyUrea,
                color: Colors.green.shade700,
                onChanged: (v) => setState(() => _qtyUrea = v),
              ),
              const Divider(height: 16),
              _buildQtyRow(
                title: 'NPK Phonska (50 kg)',
                price: _hargaNpk,
                qty: _qtyNpk,
                color: Colors.orange.shade800,
                onChanged: (v) => setState(() => _qtyNpk = v),
              ),
              const Divider(height: 16),
              _buildQtyRow(
                title: 'Organik (40 kg)',
                price: _hargaOrg,
                qty: _qtyOrg,
                color: Colors.brown.shade700,
                onChanged: (v) => setState(() => _qtyOrg = v),
              ),
              const Divider(height: 18),
              // Item tambahan opsional
              Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: TextField(
                      controller: _extraNamaCtrl,
                      decoration: InputDecoration(
                        hintText: 'Item tambahan (opsional)',
                        filled: true,
                        fillColor: GojekColors.background,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: GojekColors.border)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: TextField(
                      controller: _extraHargaCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: 'Rp 0',
                        filled: true,
                        fillColor: GojekColors.background,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: GojekColors.border)),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. PEMBAYARAN & SINKRON GOOGLE SHEETS
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: GojekColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('3. Pembayaran & Status Kios', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),

              // Total Box
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('TOTAL TAGIHAN', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white70)),
                        Text('Pupuk Subsidi MT3', style: TextStyle(fontSize: 11, color: Colors.white54)),
                      ],
                    ),
                    Text(
                      BluetoothPrinterService.formatRp(total),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF4ADE80), fontFamily: 'monospace'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              TextField(
                controller: _bayarCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Uang Diterima (Rp)',
                  prefixIcon: const Icon(Icons.payments_outlined, color: GojekColors.primary),
                  filled: true,
                  fillColor: GojekColors.background,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),

              // Tombol Pecahan Cepat
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _quickPayChip('Uang Pas', () => setState(() => _bayarCtrl.text = '$total'), highlight: true),
                  _quickPayChip('Rp 150.000', () => setState(() => _bayarCtrl.text = '150000')),
                  _quickPayChip('Rp 250.000', () => setState(() => _bayarCtrl.text = '250000')),
                  _quickPayChip('Rp 300.000', () => setState(() => _bayarCtrl.text = '300000')),
                  _quickPayChip('Rp 500.000', () => setState(() => _bayarCtrl.text = '500000')),
                ],
              ),

              if (_uangDiterima > 0) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _kembalian >= 0 ? GojekColors.primarySoft : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _kembalian >= 0 ? 'Kembalian' : 'Kurang Bayar',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _kembalian >= 0 ? GojekColors.primaryDark : Colors.red.shade800),
                      ),
                      Text(
                        BluetoothPrinterService.formatRp(_kembalian.abs()),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, fontFamily: 'monospace', color: _kembalian >= 0 ? GojekColors.primaryDark : Colors.red.shade800),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              TextField(
                controller: _catatanCtrl,
                decoration: InputDecoration(
                  labelText: 'Catatan Nota / Kios (Opsional)',
                  filled: true,
                  fillColor: GojekColors.background,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
                ),
              ),

              if (_selectedFarmer != null && _authService.isAdmin) ...[
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: GojekColors.primary,
                  title: const Text('Update otomatis ke Google Sheets', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  subtitle: Text('Simpan Status & Uang ke Baris #${_selectedFarmer!.sheetRow} ALOKASI PEMBAGIAN', style: const TextStyle(fontSize: 10.5)),
                  value: _syncToSheet,
                  onChanged: (v) => setState(() => _syncToSheet = v),
                ),
                if (_syncToSheet) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: ['SUDAH AMBIL', 'SETOR KTP', 'BELUM SETOR KTP', 'FOTO DI KIOS', 'SURAT KUASA', 'SUDAH BAYAR'].map((opt) {
                      final active = _statusForSheet.contains(opt);
                      final st = StatusBadgeStyle.forLabel(opt);
                      return FilterChip(
                        selected: active,
                        label: Text(opt, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: active ? st.fg : GojekColors.textSecondary)),
                        selectedColor: st.bg,
                        checkmarkColor: st.fg,
                        onSelected: (val) {
                          setState(() {
                            if (val) {
                              if (opt == 'SETOR KTP') _statusForSheet.remove('BELUM SETOR KTP');
                              if (opt == 'BELUM SETOR KTP') _statusForSheet.remove('SETOR KTP');
                              _statusForSheet.add(opt);
                            } else {
                              _statusForSheet.remove(opt);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // TOMBOL BAYAR & BUAT NOTA
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: GojekColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
            icon: _isProcessing
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.receipt_long, size: 22),
            label: Text(
              _isProcessing ? 'Memproses Transaksi...' : 'Bayar & Cetak Nota (${BluetoothPrinterService.formatRp(total)})',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
            onPressed: _isProcessing ? null : _prosesTransaksi,
          ),
        ),

        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildQtyRow({
    required String title,
    required int price,
    required int qty,
    required Color color,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
              Text(
                '${BluetoothPrinterService.formatRp(price)} / Sak · Subtotal: ${BluetoothPrinterService.formatRp(qty * price)}',
                style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary),
              ),
            ],
          ),
        ),
        Row(
          children: [
            _stepBtn(Icons.remove, () {
              if (qty > 0) onChanged(qty - 1);
            }),
            SizedBox(
              width: 34,
              child: Text(
                '$qty',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
            ),
            _stepBtn(Icons.add, () => onChanged(qty + 1), primary: true),
          ],
        ),
      ],
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback onTap, {bool primary = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: primary ? GojekColors.primary : GojekColors.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: primary ? GojekColors.primary : GojekColors.border),
        ),
        child: Icon(icon, size: 17, color: primary ? Colors.white : GojekColors.textPrimary),
      ),
    );
  }

  Widget _quickPayChip(String label, VoidCallback onTap, {bool highlight = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: highlight ? GojekColors.primary : GojekColors.primarySoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: highlight ? Colors.white : GojekColors.primaryDark,
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryTab() {
    final txs = _printer.transactions;
    final totalOmzet = txs.fold<int>(0, (sum, t) => sum + t.total);

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF007A11), Color(0xFF00AA13)]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Transaksi Kasir', style: TextStyle(fontSize: 11, color: Colors.white70)),
                  Text('${txs.length} Nota Tercatat', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Total Pemasukan', style: TextStyle(fontSize: 11, color: Colors.white70)),
                  Text(
                    BluetoothPrinterService.formatRp(totalOmzet),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white, fontFamily: 'monospace'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: txs.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.receipt_long_outlined, size: 52, color: GojekColors.textMuted),
                      SizedBox(height: 10),
                      Text('Belum ada riwayat transaksi kasir', style: TextStyle(fontWeight: FontWeight.w800, color: GojekColors.textSecondary)),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: txs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) {
                    final tx = txs[idx];
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: GojekColors.border),
                      ),
                      child: ListTile(
                        title: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Text(tx.namaPetani, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5))),
                            Text(
                              BluetoothPrinterService.formatRp(tx.total),
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: GojekColors.primaryDark, fontFamily: 'monospace'),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          '${tx.noNota} · ${tx.tanggal}${tx.syncedToSheet ? " · ✓ Sheet" : ""}',
                          style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.print, color: GojekColors.primary),
                          tooltip: 'Cetak Ulang Nota',
                          onPressed: () => _showReceiptPreviewModal(tx),
                        ),
                        onTap: () => _showReceiptPreviewModal(tx),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
