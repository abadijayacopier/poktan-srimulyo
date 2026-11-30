import '../services/auth_service.dart';
import '../widgets/admin_only_view.dart';
import 'package:flutter/material.dart';
import '../constants/theme.dart';
import '../services/bluetooth_printer_service.dart';

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  final BluetoothPrinterService _printer = BluetoothPrinterService();

  late TextEditingController _titleCtrl;
  late TextEditingController _addrCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _footerCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: _printer.kiosTitle);
    _addrCtrl = TextEditingController(text: _printer.kiosAddress);
    _phoneCtrl = TextEditingController(text: _printer.kiosPhone);
    _footerCtrl = TextEditingController(text: _printer.footerNote);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _printer.loadPairedDevices();
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _addrCtrl.dispose();
    _phoneCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  void _showMsg(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : GojekColors.primaryDark,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService().isAdmin) return const AdminOnlyView(fitur: 'Printer Bluetooth');
    return ListenableBuilder(
      listenable: _printer,
      builder: (context, _) {
        final isConn = _printer.isConnected;
        return Scaffold(
          backgroundColor: GojekColors.background,
          appBar: AppBar(
            title: const Text('Pengaturan Printer Bluetooth'),
            actions: [
              IconButton(
                icon: const Icon(Icons.settings_bluetooth, color: GojekColors.primary),
                tooltip: 'Buka Pengaturan Bluetooth HP',
                onPressed: () => _printer.openBluetoothSettings(),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 1. KARTU STATUS KONEKSI PRINTER
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isConn
                        ? [const Color(0xFF007A11), const Color(0xFF00AA13)]
                        : [const Color(0xFF1E293B), const Color(0xFF334155)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: (isConn ? GojekColors.primary : Colors.black).withValues(alpha: 0.16),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            isConn ? Icons.print : Icons.print_disabled,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  isConn ? '● PRINTER TERHUBUNG' : '● BELUM TERHUBUNG',
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _printer.savedName ?? 'Belum ada printer dipilih',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                              if (_printer.savedAddress != null)
                                Text(
                                  'MAC: ${_printer.savedAddress} · Kertas ${_printer.paperMm}mm',
                                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: Colors.white70),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: isConn ? GojekColors.primaryDark : const Color(0xFF0F172A),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 0,
                            ),
                            icon: _printer.isBusy
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.receipt_long, size: 17),
                            label: const Text('Tes Cetak Struk', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                            onPressed: _printer.isBusy
                                ? null
                                : () async {
                                    final res = await _printer.printTestReceipt();
                                    _showMsg(res['pesan']?.toString() ?? '', isError: res['sukses'] != true);
                                  },
                          ),
                        ),
                        if (isConn) ...[
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.white70),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.link_off, size: 16),
                            label: const Text('Putus', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                            onPressed: () async {
                              await _printer.disconnect();
                              _showMsg('Koneksi printer Bluetooth diputuskan.');
                            },
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 2. DAFTAR PERANGKAT BLUETOOTH TERPASANG (PAIRED)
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
                        const Row(
                          children: [
                            Icon(Icons.bluetooth_searching, color: GojekColors.blueDark, size: 20),
                            SizedBox(width: 8),
                            Text('Perangkat Bluetooth Terpasang', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: _printer.isBusy
                              ? null
                              : () async {
                                  final res = await _printer.loadPairedDevices();
                                  _showMsg(res['pesan']?.toString() ?? '', isError: res['sukses'] != true);
                                },
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Pindai', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    const Text(
                      'Pasangkan printer thermal (RPP02N, Eppos, Panda, VSC, MPT-II, dll.) melalui Pengaturan Bluetooth HP, lalu ketuk untuk menghubungkan:',
                      style: TextStyle(fontSize: 11, color: GojekColors.textSecondary, height: 1.35),
                    ),
                    const SizedBox(height: 10),

                    if (_printer.pairedDevices.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: GojekColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: GojekColors.border),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.bluetooth_disabled, size: 34, color: GojekColors.textMuted),
                            const SizedBox(height: 8),
                            const Text(
                              'Belum ada printer Bluetooth terdeteksi',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Pastikan Bluetooth HP aktif dan printer sudah dipasangkan (Paired).',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: () => _printer.openBluetoothSettings(),
                              icon: const Icon(Icons.bluetooth, size: 16),
                              label: const Text('Buka Pengaturan Bluetooth HP', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                      )
                    else
                      ..._printer.pairedDevices.map((dev) {
                        final isSelected = _printer.savedAddress == dev.address;
                        final isThisConnected = isSelected && _printer.isConnected;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: isThisConnected ? GojekColors.primarySoft : GojekColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isThisConnected ? GojekColors.primary : GojekColors.border,
                              width: isThisConnected ? 1.5 : 1,
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              backgroundColor: isThisConnected ? GojekColors.primary : GojekColors.blueSoft,
                              radius: 18,
                              child: Icon(
                                Icons.print,
                                size: 18,
                                color: isThisConnected ? Colors.white : GojekColors.blueDark,
                              ),
                            ),
                            title: Text(
                              dev.name,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                            subtitle: Text(
                              dev.address,
                              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                            ),
                            trailing: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isThisConnected ? GojekColors.primaryDark : GojekColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                elevation: 0,
                              ),
                              onPressed: _printer.isBusy
                                  ? null
                                  : () async {
                                      final res = await _printer.connect(dev);
                                      _showMsg(res['pesan']?.toString() ?? '', isError: res['sukses'] != true);
                                    },
                              child: Text(
                                isThisConnected ? 'Terhubung' : 'Sambungkan',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 3. PENGATURAN KERTAS & FORMAT NOTA STRUK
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
                    const Row(
                      children: [
                        Icon(Icons.tune, color: GojekColors.primaryDark, size: 20),
                        SizedBox(width: 8),
                        Text('Pengaturan Kertas & Kop Nota', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Ukuran Kertas 58mm / 80mm
                    const Text('Lebar Kertas Thermal', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 58, label: Text('58 mm (32 Karakter)'), icon: Icon(Icons.receipt, size: 16)),
                          ButtonSegment(value: 80, label: Text('80 mm (48 Karakter)'), icon: Icon(Icons.receipt_long, size: 16)),
                        ],
                        selected: {_printer.paperMm},
                        onSelectionChanged: (s) {
                          _printer.saveSettings(paperMm: s.first);
                        },
                      ),
                    ),

                    const SizedBox(height: 14),
                    TextField(
                      controller: _titleCtrl,
                      decoration: _deco('Judul Kop Nota (Nama Kios)'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _addrCtrl,
                      decoration: _deco('Alamat Kios (Baris 1)'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _phoneCtrl,
                      decoration: _deco('Kecamatan / Nomor WA (Baris 2)'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _footerCtrl,
                      maxLines: 2,
                      decoration: _deco('Catatan Kaki Nota (Footer)'),
                    ),

                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: GojekColors.primary,
                      title: const Text('Cetak Otomatis Setelah Bayar', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      subtitle: const Text('Langsung kirim struk ke printer saat transaksi kasir selesai', style: TextStyle(fontSize: 11)),
                      value: _printer.autoPrintAfterSale,
                      onChanged: (v) => _printer.saveSettings(autoPrintAfterSale: v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: GojekColors.primary,
                      title: const Text('Aktifkan Perintah Potong Kertas (Auto-Cut)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      subtitle: const Text('Khusus printer kasir 80mm yang memiliki pisau potong otomatis', style: TextStyle(fontSize: 11)),
                      value: _printer.enableAutoCut,
                      onChanged: (v) => _printer.saveSettings(enableAutoCut: v),
                    ),

                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: GojekColors.primaryDark,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.save, size: 18),
                        label: const Text('Simpan Pengaturan Nota', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        onPressed: () async {
                          await _printer.saveSettings(
                            kiosTitle: _titleCtrl.text.trim(),
                            kiosAddress: _addrCtrl.text.trim(),
                            kiosPhone: _phoneCtrl.text.trim(),
                            footerNote: _footerCtrl.text.trim(),
                          );
                          _showMsg('Pengaturan header & footer nota berhasil disimpan!');
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  InputDecoration _deco(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: GojekColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GojekColors.primary, width: 1.5)),
    );
  }
}
