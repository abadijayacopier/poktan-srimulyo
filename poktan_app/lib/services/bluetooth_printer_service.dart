import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class BluetoothDeviceItem {
  final String name;
  final String address;

  BluetoothDeviceItem({required this.name, required this.address});

  factory BluetoothDeviceItem.fromMap(Map<dynamic, dynamic> map) {
    return BluetoothDeviceItem(
      name: map['name']?.toString() ?? 'Perangkat Bluetooth',
      address: map['address']?.toString() ?? '',
    );
  }
}

/// Builder perintah standar ESC/POS untuk Printer Thermal Bluetooth 58mm (32 kolom) & 80mm (48 kolom)
class EscPosBuilder {
  final int lineWidth;
  final List<int> _bytes = [];

  EscPosBuilder({this.lineWidth = 32}) {
    // ESC @ (Reset / Initialize Printer)
    _bytes.addAll([0x1B, 0x40]);
  }

  void alignLeft() => _bytes.addAll([0x1B, 0x61, 0x00]);
  void alignCenter() => _bytes.addAll([0x1B, 0x61, 0x01]);
  void alignRight() => _bytes.addAll([0x1B, 0x61, 0x02]);

  void bold(bool on) => _bytes.addAll([0x1B, 0x45, on ? 0x01 : 0x00]);

  /// Normal = 0x00, Double Height = 0x01, Double Width = 0x10, Double Both = 0x11
  void textSize({bool doubleHeight = false, bool doubleWidth = false}) {
    int mode = 0x00;
    if (doubleHeight) mode |= 0x01;
    if (doubleWidth) mode |= 0x10;
    _bytes.addAll([0x1D, 0x21, mode]);
  }

  void text(String str) {
    // Pastikan karakter aman untuk ASCII/Latin thermal printer
    final sanitized = str
        .replaceAll('•', '-')
        .replaceAll('·', '-')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E]'), '?');
    _bytes.addAll(latin1.encode(sanitized));
    _bytes.add(0x0A); // LF
  }

  void divider({String char = '-'}) {
    alignLeft();
    bold(false);
    textSize();
    text(char * lineWidth);
  }

  /// Baris 2 kolom rata kiri & kanan (contoh: "Urea 1 Sak         Rp 105.000")
  void leftRight(String left, String right) {
    alignLeft();
    final l = left.trim();
    final r = right.trim();
    final spaceCount = lineWidth - l.length - r.length;
    if (spaceCount >= 1) {
      text('$l${' ' * spaceCount}$r');
    } else {
      text(l);
      alignRight();
      text(r);
      alignLeft();
    }
  }

  void feed([int lines = 3]) {
    for (int i = 0; i < lines; i++) {
      _bytes.add(0x0A);
    }
  }

  void cut() {
    // GS V B 0 (Partial Cut jika printer mendukung auto-cutter)
    _bytes.addAll([0x1D, 0x56, 0x42, 0x00]);
  }

  Uint8List build() => Uint8List.fromList(_bytes);
}

class KasirNotaItem {
  final String nama;
  final int qty;
  final String satuan;
  final int hargaSatuan;

  KasirNotaItem({
    required this.nama,
    required this.qty,
    required this.satuan,
    required this.hargaSatuan,
  });

  int get subtotal => qty * hargaSatuan;

  Map<String, dynamic> toJson() => {
        'nama': nama,
        'qty': qty,
        'satuan': satuan,
        'hargaSatuan': hargaSatuan,
      };

  factory KasirNotaItem.fromJson(Map<String, dynamic> j) => KasirNotaItem(
        nama: j['nama']?.toString() ?? '',
        qty: int.tryParse(j['qty']?.toString() ?? '0') ?? 0,
        satuan: j['satuan']?.toString() ?? 'Sak',
        hargaSatuan: int.tryParse(j['hargaSatuan']?.toString() ?? '0') ?? 0,
      );
}

class KasirTransaction {
  final String noNota;
  final String tanggal;
  final String kasir;
  final String namaPetani;
  final String nik;
  final int sheetRow;
  final List<KasirNotaItem> items;
  final int total;
  final int bayar;
  final int kembalian;
  final String statusPenebusan;
  final String catatan;
  final bool syncedToSheet;

  KasirTransaction({
    required this.noNota,
    required this.tanggal,
    required this.kasir,
    required this.namaPetani,
    required this.nik,
    this.sheetRow = 0,
    required this.items,
    required this.total,
    required this.bayar,
    required this.kembalian,
    required this.statusPenebusan,
    this.catatan = '',
    this.syncedToSheet = false,
  });

  Map<String, dynamic> toJson() => {
        'noNota': noNota,
        'tanggal': tanggal,
        'kasir': kasir,
        'namaPetani': namaPetani,
        'nik': nik,
        'sheetRow': sheetRow,
        'items': items.map((e) => e.toJson()).toList(),
        'total': total,
        'bayar': bayar,
        'kembalian': kembalian,
        'statusPenebusan': statusPenebusan,
        'catatan': catatan,
        'syncedToSheet': syncedToSheet,
      };

  factory KasirTransaction.fromJson(Map<String, dynamic> j) => KasirTransaction(
        noNota: j['noNota']?.toString() ?? '',
        tanggal: j['tanggal']?.toString() ?? '',
        kasir: j['kasir']?.toString() ?? '',
        namaPetani: j['namaPetani']?.toString() ?? '',
        nik: j['nik']?.toString() ?? '',
        sheetRow: int.tryParse(j['sheetRow']?.toString() ?? '0') ?? 0,
        items: (j['items'] as List? ?? []).map((e) => KasirNotaItem.fromJson(e as Map<String, dynamic>)).toList(),
        total: int.tryParse(j['total']?.toString() ?? '0') ?? 0,
        bayar: int.tryParse(j['bayar']?.toString() ?? '0') ?? 0,
        kembalian: int.tryParse(j['kembalian']?.toString() ?? '0') ?? 0,
        statusPenebusan: j['statusPenebusan']?.toString() ?? '',
        catatan: j['catatan']?.toString() ?? '',
        syncedToSheet: j['syncedToSheet'] == true,
      );
}

class BluetoothPrinterService extends ChangeNotifier {
  static final BluetoothPrinterService _instance = BluetoothPrinterService._internal();
  factory BluetoothPrinterService() => _instance;
  BluetoothPrinterService._internal();

  static const MethodChannel _channel = MethodChannel('com.poktan.srimulyo/printer');
  static const String _configFile = 'poktan_printer_config.json';
  static const String _historyFile = 'poktan_kasir_history.json';

  String? _savedAddress;
  String? _savedName;
  bool _isConnected = false;
  bool _isBusy = false;

  // Pengaturan Printer & Header Nota
  int _paperMm = 58; // 58 atau 80
  String _kiosTitle = 'KIOS RESMI POKTAN SRI MULYO';
  String _kiosAddress = 'Dsn. Selungguh RT 006/001 Kediren';
  String _kiosPhone = 'Kec. Lembeyan, Magetan · 085655620979';
  String _footerNote = 'Terima kasih. Simpan nota ini sebagai bukti sah penebusan pupuk.';
  bool _autoPrintAfterSale = false;
  bool _enableAutoCut = false;

  List<BluetoothDeviceItem> _pairedDevices = [];
  List<KasirTransaction> _transactions = [];

  String? get savedAddress => _savedAddress;
  String? get savedName => _savedName;
  bool get isConnected => _isConnected;
  bool get isBusy => _isBusy;
  int get paperMm => _paperMm;
  int get lineWidth => _paperMm >= 80 ? 48 : 32;
  String get kiosTitle => _kiosTitle;
  String get kiosAddress => _kiosAddress;
  String get kiosPhone => _kiosPhone;
  String get footerNote => _footerNote;
  bool get autoPrintAfterSale => _autoPrintAfterSale;
  bool get enableAutoCut => _enableAutoCut;
  List<BluetoothDeviceItem> get pairedDevices => _pairedDevices;
  List<KasirTransaction> get transactions => _transactions;

  File? _getLocalFile(String filename) {
    try {
      final candidates = [
        '/data/user/0/com.poktan.srimulyo.poktan_srimulyo/files',
        '/data/data/com.poktan.srimulyo.poktan_srimulyo/files',
        Directory.systemTemp.path,
      ];
      for (final p in candidates) {
        final dir = Directory(p);
        if (dir.existsSync()) return File('${dir.path}/$filename');
      }
      return File('${Directory.systemTemp.path}/$filename');
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    try {
      final f = _getLocalFile(_configFile);
      if (f != null && f.existsSync()) {
        final data = json.decode(await f.readAsString()) as Map<String, dynamic>;
        _savedAddress = data['address']?.toString();
        _savedName = data['name']?.toString();
        _paperMm = int.tryParse(data['paperMm']?.toString() ?? '58') ?? 58;
        _kiosTitle = data['kiosTitle']?.toString() ?? _kiosTitle;
        _kiosAddress = data['kiosAddress']?.toString() ?? _kiosAddress;
        _kiosPhone = data['kiosPhone']?.toString() ?? _kiosPhone;
        _footerNote = data['footerNote']?.toString() ?? _footerNote;
        _autoPrintAfterSale = data['autoPrintAfterSale'] == true;
        _enableAutoCut = data['enableAutoCut'] == true;
      }

      final hf = _getLocalFile(_historyFile);
      if (hf != null && hf.existsSync()) {
        final list = json.decode(await hf.readAsString()) as List<dynamic>;
        _transactions = list.map((e) => KasirTransaction.fromJson(e as Map<String, dynamic>)).toList();
      }

      await refreshConnectionStatus();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> saveSettings({
    int? paperMm,
    String? kiosTitle,
    String? kiosAddress,
    String? kiosPhone,
    String? footerNote,
    bool? autoPrintAfterSale,
    bool? enableAutoCut,
  }) async {
    if (paperMm != null) _paperMm = paperMm;
    if (kiosTitle != null) _kiosTitle = kiosTitle;
    if (kiosAddress != null) _kiosAddress = kiosAddress;
    if (kiosPhone != null) _kiosPhone = kiosPhone;
    if (footerNote != null) _footerNote = footerNote;
    if (autoPrintAfterSale != null) _autoPrintAfterSale = autoPrintAfterSale;
    if (enableAutoCut != null) _enableAutoCut = enableAutoCut;
    await _persistConfig();
    notifyListeners();
  }

  Future<void> _persistConfig() async {
    try {
      final f = _getLocalFile(_configFile);
      if (f != null) {
        await f.writeAsString(
          json.encode({
            'address': _savedAddress,
            'name': _savedName,
            'paperMm': _paperMm,
            'kiosTitle': _kiosTitle,
            'kiosAddress': _kiosAddress,
            'kiosPhone': _kiosPhone,
            'footerNote': _footerNote,
            'autoPrintAfterSale': _autoPrintAfterSale,
            'enableAutoCut': _enableAutoCut,
          }),
          flush: true,
        );
      }
    } catch (_) {}
  }

  Future<void> addTransaction(KasirTransaction tx) async {
    _transactions.insert(0, tx);
    if (_transactions.length > 200) {
      _transactions = _transactions.sublist(0, 200);
    }
    try {
      final hf = _getLocalFile(_historyFile);
      if (hf != null) {
        await hf.writeAsString(
          json.encode(_transactions.map((e) => e.toJson()).toList()),
          flush: true,
        );
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<bool> requestPermission() async {
    try {
      final ok = await _channel.invokeMethod<bool>('requestBluetoothPermission');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isBluetoothEnabled() async {
    try {
      final ok = await _channel.invokeMethod<bool>('isBluetoothEnabled');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> openBluetoothSettings() async {
    try {
      await _channel.invokeMethod('openBluetoothSettings');
    } catch (_) {}
  }

  Future<void> refreshConnectionStatus() async {
    try {
      final dev = await _channel.invokeMethod<Map<dynamic, dynamic>>('getConnectedDevice');
      if (dev != null) {
        _isConnected = true;
        _savedName = dev['name']?.toString() ?? _savedName;
        _savedAddress = dev['address']?.toString() ?? _savedAddress;
      } else {
        _isConnected = false;
      }
      notifyListeners();
    } catch (_) {
      _isConnected = false;
    }
  }

  Future<Map<String, dynamic>> loadPairedDevices() async {
    _isBusy = true;
    notifyListeners();
    try {
      final perm = await requestPermission();
      if (!perm) {
        _isBusy = false;
        notifyListeners();
        return {'sukses': false, 'pesan': 'Izin Bluetooth diperlukan untuk memindai printer.'};
      }
      final enabled = await isBluetoothEnabled();
      if (!enabled) {
        _isBusy = false;
        notifyListeners();
        return {'sukses': false, 'pesan': 'Bluetooth HP belum aktif. Silakan nyalakan Bluetooth terlebih dahulu.'};
      }

      final rawList = await _channel.invokeMethod<List<dynamic>>('getPairedDevices') ?? [];
      _pairedDevices = rawList
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => BluetoothDeviceItem.fromMap(e))
          .toList();

      await refreshConnectionStatus();
      _isBusy = false;
      notifyListeners();
      return {
        'sukses': true,
        'count': _pairedDevices.length,
        'pesan': _pairedDevices.isEmpty
            ? 'Belum ada perangkat Bluetooth terpasang (paired). Pasangkan printer di Pengaturan Bluetooth HP.'
            : 'Ditemukan ${_pairedDevices.length} perangkat Bluetooth terpasang.',
      };
    } catch (e) {
      _isBusy = false;
      notifyListeners();
      return {'sukses': false, 'pesan': 'Gagal memuat perangkat Bluetooth: $e'};
    }
  }

  Future<Map<String, dynamic>> connect(BluetoothDeviceItem device) async {
    _isBusy = true;
    notifyListeners();
    try {
      final perm = await requestPermission();
      if (!perm) {
        _isBusy = false;
        notifyListeners();
        return {'sukses': false, 'pesan': 'Izin Bluetooth ditolak.'};
      }
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('connect', {'address': device.address});
      final ok = res?['sukses'] == true;
      if (ok) {
        _isConnected = true;
        _savedAddress = device.address;
        _savedName = device.name;
        await _persistConfig();
      } else {
        _isConnected = false;
      }
      _isBusy = false;
      notifyListeners();
      return {
        'sukses': ok,
        'pesan': res?['pesan']?.toString() ?? (ok ? 'Terhubung ke ${device.name}' : 'Gagal menghubungkan printer'),
      };
    } catch (e) {
      _isConnected = false;
      _isBusy = false;
      notifyListeners();
      return {'sukses': false, 'pesan': 'Error koneksi printer: $e'};
    }
  }

  Future<void> disconnect() async {
    try {
      await _channel.invokeMethod('disconnect');
    } catch (_) {}
    _isConnected = false;
    notifyListeners();
  }

  static String formatRp(int amount) {
    final s = amount.abs().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]}.',
        );
    return amount < 0 ? '-Rp $s' : 'Rp $s';
  }

  /// Cetak struk uji coba (Test Print)
  Future<Map<String, dynamic>> printTestReceipt() async {
    final now = DateTime.now();
    final tgl = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final b = EscPosBuilder(lineWidth: lineWidth);
    b.alignCenter();
    b.bold(true);
    b.textSize(doubleHeight: true);
    b.text(_kiosTitle);
    b.textSize();
    b.bold(false);
    b.text(_kiosAddress);
    b.text(_kiosPhone);
    b.divider(char: '=');
    b.alignCenter();
    b.bold(true);
    b.text('TES CETAK PRINTER BERHASIL');
    b.bold(false);
    b.divider();
    b.leftRight('Printer', _savedName ?? 'Bluetooth Thermal');
    b.leftRight('Kertas', '${_paperMm}mm ($lineWidth kolom)');
    b.leftRight('Waktu', tgl);
    b.divider();
    b.alignCenter();
    b.text('Poktan Sri Mulyo Mobile v1.6.0');
    b.text('Dev: Supriyanto Abadi Jaya');
    b.feed(3);
    if (_enableAutoCut) b.cut();

    return _sendBytes(b.build());
  }

  /// Cetak Struk / Nota Transaksi Kasir Kios Pupuk ke Printer Bluetooth Thermal
  Future<Map<String, dynamic>> printKasirNota(KasirTransaction tx) async {
    final b = EscPosBuilder(lineWidth: lineWidth);
    b.alignCenter();
    b.bold(true);
    b.textSize(doubleHeight: true);
    b.text(_kiosTitle);
    b.textSize();
    b.bold(false);
    b.text(_kiosAddress);
    b.text(_kiosPhone);
    b.divider(char: '=');

    b.alignCenter();
    b.bold(true);
    b.text('NOTA PENEBUSAN PUPUK SUBSIDI');
    b.bold(false);
    b.divider();

    b.leftRight('No. Nota', tx.noNota);
    b.leftRight('Tanggal', tx.tanggal);
    b.leftRight('Kasir', tx.kasir);
    b.divider();

    b.alignLeft();
    b.bold(true);
    b.text('Petani : ${tx.namaPetani}');
    b.bold(false);
    if (tx.nik.isNotEmpty) {
      b.text('NIK    : ${tx.nik}');
    }
    if (tx.statusPenebusan.isNotEmpty) {
      b.text('Status : ${tx.statusPenebusan}');
    }
    b.divider();

    // Rincian Item Pupuk
    for (final item in tx.items) {
      b.alignLeft();
      b.bold(true);
      b.text(item.nama);
      b.bold(false);
      b.leftRight(
        '${item.qty} ${item.satuan} x ${formatRp(item.hargaSatuan)}',
        formatRp(item.subtotal),
      );
    }

    b.divider();
    b.bold(true);
    b.leftRight('TOTAL BAYAR', formatRp(tx.total));
    b.bold(false);
    b.leftRight('TUNAI / BAYAR', formatRp(tx.bayar));
    b.leftRight('KEMBALIAN', formatRp(tx.kembalian));

    if (tx.catatan.trim().isNotEmpty) {
      b.divider();
      b.alignLeft();
      b.text('Catatan: ${tx.catatan}');
    }

    b.divider(char: '=');
    b.alignCenter();
    b.text(_footerNote);
    b.text('e-RDKK MT3 2026 · Poktan Sri Mulyo');
    b.feed(4);
    if (_enableAutoCut) b.cut();

    return _sendBytes(b.build());
  }

  /// Format teks nota untuk disalin / dikirim via WhatsApp
  String buildWhatsappNotaText(KasirTransaction tx) {
    final buf = StringBuffer();
    buf.writeln('*$_kiosTitle*');
    buf.writeln(_kiosAddress);
    buf.writeln('================================');
    buf.writeln('*NOTA PENEBUSAN PUPUK SUBSIDI*');
    buf.writeln('No. Nota : ${tx.noNota}');
    buf.writeln('Tanggal  : ${tx.tanggal}');
    buf.writeln('Kasir    : ${tx.kasir}');
    buf.writeln('--------------------------------');
    buf.writeln('Petani   : *${tx.namaPetani}*');
    if (tx.nik.isNotEmpty) buf.writeln('NIK      : ${tx.nik}');
    if (tx.statusPenebusan.isNotEmpty) buf.writeln('Status   : ${tx.statusPenebusan}');
    buf.writeln('--------------------------------');
    for (final item in tx.items) {
      buf.writeln('• ${item.nama}');
      buf.writeln('  ${item.qty} ${item.satuan} x ${formatRp(item.hargaSatuan)} = ${formatRp(item.subtotal)}');
    }
    buf.writeln('--------------------------------');
    buf.writeln('*TOTAL BAYAR : ${formatRp(tx.total)}*');
    buf.writeln('Bayar Tunai  : ${formatRp(tx.bayar)}');
    buf.writeln('Kembalian    : ${formatRp(tx.kembalian)}');
    if (tx.catatan.trim().isNotEmpty) buf.writeln('Catatan      : ${tx.catatan}');
    buf.writeln('================================');
    buf.writeln(_footerNote);
    return buf.toString();
  }

  Future<Map<String, dynamic>> _sendBytes(Uint8List bytes) async {
    _isBusy = true;
    notifyListeners();
    try {
      final perm = await requestPermission();
      if (!perm) {
        _isBusy = false;
        notifyListeners();
        return {'sukses': false, 'pesan': 'Izin Bluetooth belum diberikan.'};
      }
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('printBytes', {
        'bytes': bytes,
        'address': _savedAddress,
      });
      final ok = res?['sukses'] == true;
      if (ok) _isConnected = true;
      _isBusy = false;
      notifyListeners();
      return {
        'sukses': ok,
        'pesan': res?['pesan']?.toString() ?? (ok ? 'Berhasil mencetak!' : 'Gagal mencetak.'),
      };
    } catch (e) {
      _isBusy = false;
      notifyListeners();
      return {'sukses': false, 'pesan': 'Gagal mencetak: $e'};
    }
  }
}
