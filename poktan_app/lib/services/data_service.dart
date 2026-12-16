import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/buku_kas_models.dart';
import '../models/drop_stok_models.dart';
import '../models/farmer.dart';
import '../models/kloter.dart';
import '../models/penggarap.dart';
import 'activity_log_service.dart';
import 'auth_service.dart';
import 'gas_api_service.dart';
import 'notification_service.dart';

class DataService extends ChangeNotifier {
  static final DataService _instance = DataService._internal();
  factory DataService() => _instance;
  DataService._internal();

  static const String _farmersFilename = 'poktan_live_erdkk_v2.json';
  static const String _nonErdkkFilename = 'poktan_live_non_erdkk_v2.json';
  static const String _penggarapFilename = 'poktan_custom_penggarap.json';
  static const String _dropGudangFilename = 'poktan_drop_gudang_v1.json';
  static const String _stokSisaFilename = 'poktan_stok_sisa_v1.json';
  static const String _bukuKasFilename = 'poktan_buku_kas_v1.json';

  List<Farmer> _erdkkFarmers = [];
  List<Farmer> _nonErdkkFarmers = [];
  List<Penggarap> _penggaraps = [];
  List<KloterGroup> _kloters = [];
  Map<String, String> _farmerKloterMap = {}; // nik -> 'Kloter 4' / 'Mandiri / Belum'
  DropGudangSummary _dropGudang = DropGudangSummary.defaultSnapshot();
  StokSisaPupukData _stokSisa = StokSisaPupukData.defaultSnapshot();
  BukuKasData _bukuKas = BukuKasData.empty();
  bool _isLoading = false;
  bool _hasOnlineSynced = false;
  DateTime? _lastSync;
  String _syncSource = 'Memuat data...';

  List<Farmer> get farmers => _erdkkFarmers;
  List<Farmer> get nonErdkkFarmers => _nonErdkkFarmers;
  List<Farmer> get allFarmers => [..._erdkkFarmers, ..._nonErdkkFarmers];
  List<Penggarap> get penggaraps => _penggaraps;
  List<KloterGroup> get kloters => _kloters;
  Map<String, String> get farmerKloterMap => _farmerKloterMap;
  DropGudangSummary get dropGudang => _dropGudang;
  StokSisaPupukData get stokSisa => _stokSisa;
  BukuKasData get bukuKas => _bukuKas;
  bool get isLoading => _isLoading;
  bool get hasOnlineSynced => _hasOnlineSynced;
  DateTime? get lastSync => _lastSync;
  String get syncSource => _syncSource;

  /// Cek status kloter seorang petani berdasar NIK (misal 'Kloter 7' atau 'Mandiri / Belum')
  String getKloterStatusForNik(String nik) {
    final clean = nik.replaceAll(RegExp(r'\s+'), '').replaceAll("'", '').trim();
    if (_farmerKloterMap.containsKey(clean)) {
      return _farmerKloterMap[clean]!;
    }
    for (final k in _kloters) {
      if (k.members.any((m) => m.nik.replaceAll("'", '').trim() == clean)) {
        return k.nama;
      }
    }
    return 'Mandiri / Belum';
  }

  File? _getLocalFile(String filename) {
    try {
      final candidates = [
        '/data/user/0/com.poktan.srimulyo.poktan_srimulyo/files',
        '/data/data/com.poktan.srimulyo.poktan_srimulyo/files',
        '/data/data/com.example.poktan_srimulyo/files',
        Directory.systemTemp.path,
      ];
      for (final path in candidates) {
        final dir = Directory(path);
        if (dir.existsSync()) {
          return File('${dir.path}/$filename');
        }
      }
      return File('${Directory.systemTemp.path}/$filename');
    } catch (_) {
      return null;
    }
  }

  /// Cari petani berdasarkan NIK di e-RDKK maupun Non-eRDKK
  Farmer? findFarmerByNik(String nikInput) {
    final clean = nikInput.replaceAll(RegExp(r'\s+'), '').replaceAll("'", '').trim();
    if (clean.isEmpty) return null;
    for (final f in allFarmers) {
      if (f.nik.replaceAll(RegExp(r'\s+'), '').replaceAll("'", '').trim() == clean) {
        return f;
      }
    }
    return null;
  }

  /// Inisialisasi cepat dari cache lokal / seed (selalu dilanjutkan syncOnline otomatis)
  Future<void> init() async {
    if (_erdkkFarmers.isNotEmpty && _kloters.isNotEmpty) return;
    try {
      final fFile = _getLocalFile(_farmersFilename);
      if (fFile != null && fFile.existsSync()) {
        final content = await fFile.readAsString();
        if (content.isNotEmpty) {
          final List<dynamic> list = json.decode(content);
          _erdkkFarmers = list.map((item) => Farmer.fromJson(item)).toList();
          _syncSource = 'Cache Google Sheets (${_erdkkFarmers.length} Petani)';
        }
      }

      final nonFile = _getLocalFile(_nonErdkkFilename);
      if (nonFile != null && nonFile.existsSync()) {
        final content = await nonFile.readAsString();
        if (content.isNotEmpty) {
          final List<dynamic> list = json.decode(content);
          _nonErdkkFarmers = list.map((item) => Farmer.fromJson(item)).toList();
        }
      }

      if (_erdkkFarmers.isEmpty) {
        final jsonString = await rootBundle.loadString('assets/data/farmers_seed.json');
        final List<dynamic> list = json.decode(jsonString);
        _erdkkFarmers = list.asMap().entries.map((entry) {
          final f = Farmer.fromJson(entry.value as Map<String, dynamic>);
          return f.sheetRow == 0 ? f.copyWith(sheetRow: entry.key + 2) : f;
        }).toList();
        _syncSource = 'Data Bawaan (${_erdkkFarmers.length} Petani · Belum Sinkron)';
      }

      // Load Penggarap
      final pFile = _getLocalFile(_penggarapFilename);
      if (pFile != null && pFile.existsSync()) {
        final pContent = await pFile.readAsString();
        if (pContent.isNotEmpty) {
          final List<dynamic> pList = json.decode(pContent);
          _penggaraps = pList.map((item) => Penggarap.fromJson(item)).toList();
        }
      }

      if (_penggaraps.isEmpty) {
        try {
          final penggarapStr = await rootBundle.loadString('assets/data/penggarap_seed.json');
          final List<dynamic> pList = json.decode(penggarapStr);
          _penggaraps = pList.map((item) => Penggarap.fromJson(item)).toList();
        } catch (_) {}
      }

      // Load cache Drop Gudang & Stok Sisa Pupuk
      try {
        final dFile = _getLocalFile(_dropGudangFilename);
        if (dFile != null && dFile.existsSync()) {
          final dContent = await dFile.readAsString();
          if (dContent.isNotEmpty) {
            _dropGudang = DropGudangSummary.fromJson(json.decode(dContent) as Map<String, dynamic>);
          }
        }
      } catch (_) {}

      try {
        final sFile = _getLocalFile(_stokSisaFilename);
        if (sFile != null && sFile.existsSync()) {
          final sContent = await sFile.readAsString();
          if (sContent.isNotEmpty) {
            _stokSisa = StokSisaPupukData.fromJson(json.decode(sContent) as Map<String, dynamic>);
          }
        }
      } catch (_) {}

      try {
        final bFile = _getLocalFile(_bukuKasFilename);
        if (bFile != null && bFile.existsSync()) {
          final bContent = await bFile.readAsString();
          if (bContent.isNotEmpty) {
            _bukuKas = BukuKasData.fromJson(json.decode(bContent) as Map<String, dynamic>);
          }
        }
      } catch (_) {}

      await _loadKloterSeed();
    } catch (_) {
      _erdkkFarmers = _generateFallbackSeed();
      _syncSource = 'Data Bawaan Poktan';
    }
  }

  Future<void> _loadKloterSeed() async {
    try {
      final kloterStr = await rootBundle.loadString('assets/data/kloter_real_seed.json');
      final List<dynamic> kloterList = json.decode(kloterStr);
      final List<KloterGroup> parsed = [];

      for (final item in kloterList) {
        final nomor = item['nomor'] as int? ?? 1;
        final nama = item['nama']?.toString() ?? 'Kloter $nomor';
        final tanggal = item['tanggal']?.toString() ?? '-';
        final pemberiKuasa = item['pemberiKuasa']?.toString() ?? '-';
        final penerimaKuasa = item['penerimaKuasa']?.toString() ?? 'SUPRIYANTO';
        final status = item['status']?.toString() ?? (nomor == 10 ? 'Kosong / Cadangan' : 'Selesai Distribusi');
        final rawMembers = item['members'] as List<dynamic>? ?? [];

        final List<Farmer> members = [];
        for (final m in rawMembers) {
          final mNik = m['nik']?.toString().trim() ?? '';
          final mNama = m['nama']?.toString().trim() ?? '';
          final matched = _erdkkFarmers.cast<Farmer?>().firstWhere(
            (f) => f != null && ((mNik.isNotEmpty && f.nik == mNik) || f.nama.toUpperCase() == mNama.toUpperCase()),
            orElse: () => null,
          );

          if (matched != null) {
            members.add(matched);
          } else {
            members.add(Farmer(
              no: m['no']?.toString() ?? '${members.length + 1}',
              nik: mNik,
              nama: mNama,
              lahan: '',
              status: 'SUDAH AMBIL, SURAT KUASA',
              urea: m['urea']?.toString() ?? '0',
              npk: m['npk']?.toString() ?? '0',
              organik: m['organik']?.toString() ?? '0',
              ureaSak: '1',
              npkSak: '1',
              organikSak: '0',
            ));
          }
        }

        parsed.add(KloterGroup(
          nomor: nomor,
          nama: nama,
          tanggal: tanggal,
          lokasi: 'Kios Resmi Poktan Sri Mulyo, Kediren',
          status: status,
          pemberiKuasa: pemberiKuasa,
          penerimaKuasa: penerimaKuasa,
          members: members,
        ));
      }

      if (parsed.isNotEmpty) {
        _kloters = parsed;
      }
    } catch (_) {}
  }

  Future<void> _saveFarmersToFile() async {
    try {
      final fFile = _getLocalFile(_farmersFilename);
      if (fFile != null) {
        final encoded = json.encode(_erdkkFarmers.map((f) => f.toJson()).toList());
        await fFile.writeAsString(encoded, flush: true);
      }
      final nonFile = _getLocalFile(_nonErdkkFilename);
      if (nonFile != null) {
        final encoded = json.encode(_nonErdkkFarmers.map((f) => f.toJson()).toList());
        await nonFile.writeAsString(encoded, flush: true);
      }
    } catch (_) {}
  }

  Future<void> _savePenggarapToFile() async {
    try {
      final pFile = _getLocalFile(_penggarapFilename);
      if (pFile != null) {
        final encoded = json.encode(_penggaraps.map((p) => p.toJson()).toList());
        await pFile.writeAsString(encoded, flush: true);
      }
    } catch (_) {}
  }

  // =========================================================================
  // SINKRONISASI LIVE 2-ARAH DENGAN GOOGLE SHEETS (ALOKASI PEMBAGIAN + ERDKK)
  // =========================================================================

  /// Tarik data live dari Google Sheets (prioritas Apps Script getAlokasi untuk admin, lalu GViz cache-busted)
  Future<bool> syncOnline() async {
    if (_isLoading) return false;
    _isLoading = true;
    notifyListeners();
    bool success = false;

    try {
      final List<Map<String, dynamic>> rawRows = []; // {row: int, values: List<String>}

      // 1A. Jika Admin punya token server asli, tarik langsung dari Apps Script getAlokasi (0-delay real-time)
      final auth = AuthService();
      if (auth.isAdmin && auth.hasValidServerToken) {
        try {
          final gasRes = await GasApiService.post(
            {'action': 'getAlokasi', 'token': auth.token},
            timeout: const Duration(seconds: 10),
          );
          if (gasRes['sukses'] == true && gasRes['rows'] is List) {
            for (final item in (gasRes['rows'] as List)) {
              final map = item as Map<String, dynamic>;
              final rowNum = int.tryParse(map['row']?.toString() ?? '0') ?? 0;
              final vals = (map['values'] as List? ?? []).map((e) => e?.toString().trim() ?? '').toList();
              if (rowNum >= 2) {
                rawRows.add({'row': rowNum, 'values': vals});
              }
            }
          }
        } catch (_) {
          // Fallback ke GViz live
        }
      }

      // 1B. Jika belum terisi, tarik live dari Google Sheets GViz (dengan cache-buster timestamp)
      if (rawRows.isEmpty) {
        final gvizRows = await GasApiService.fetchGvizRows(
          sheetName: 'ALOKASI PEMBAGIAN',
          range: 'A2:N260',
        );
        for (int i = 0; i < gvizRows.length; i++) {
          rawRows.add({'row': i + 2, 'values': gvizRows[i]});
        }
      }

      if (rawRows.isNotEmpty) {
        // 2. Partisi baris PERSIS seperti applyAlokasiPartition() di index.html:
        //    - e-RDKK: baris 2 s/d sebelum baris TOTAL / TIDAK MASUK ERDKK
        //    - Non-eRDKK: 2 baris setelah TIDAK MASUK ERDKK s/d sebelum baris TOTAL berikutnya
        int nonHdrRow = -1;
        int erdkkEndRow = 195;

        for (final r in rawRows) {
          final rowNum = r['row'] as int;
          final vals = r['values'] as List<String>;
          final colC = vals.length > 2 ? vals[2].toUpperCase().trim() : '';

          if (colC.contains('TIDAK MASUK ERDKK')) {
            nonHdrRow = rowNum;
            break;
          }
          if (rowNum > 10 && colC.startsWith('TOTAL')) {
            erdkkEndRow = rowNum - 1;
          }
        }

        final int nonStartRow = nonHdrRow > 0 ? nonHdrRow + 2 : 200;
        int nonEndRow = 250;
        for (final r in rawRows) {
          final rowNum = r['row'] as int;
          final vals = r['values'] as List<String>;
          final colC = vals.length > 2 ? vals[2].toUpperCase().trim() : '';
          if (rowNum >= nonStartRow && colC.startsWith('TOTAL')) {
            nonEndRow = rowNum - 1;
            break;
          }
        }

        String cellAt(List<String> vals, int idx) => idx < vals.length ? vals[idx].trim() : '';

        final List<Farmer> parsedErdkk = [];
        final List<Farmer> parsedNonErdkk = [];

        for (final r in rawRows) {
          final rowNum = r['row'] as int;
          final vals = r['values'] as List<String>;
          final no = cellAt(vals, 0);
          final nik = cellAt(vals, 1).replaceAll("'", '').trim();
          final nama = cellAt(vals, 2).toUpperCase().trim();

          if (nama.isEmpty && nik.isEmpty) continue;
          if (nik == 'NIK' || nama == 'NAMA' || nama.startsWith('TOTAL') || nama.contains('TIDAK MASUK ERDKK')) {
            continue;
          }

          final isErdkkRow = rowNum >= 2 && rowNum <= erdkkEndRow && (nonHdrRow < 0 || rowNum < nonHdrRow);
          final isNonRow = rowNum >= nonStartRow && rowNum <= nonEndRow;

          if (!isErdkkRow && !isNonRow) continue;

          final farmer = Farmer(
            sheetRow: rowNum,
            isNonErdkk: isNonRow,
            no: no,
            nik: nik,
            nama: nama,
            lahan: cellAt(vals, 3),
            revisi: cellAt(vals, 4),
            status: cellAt(vals, 5),
            urea: cellAt(vals, 6),
            npk: cellAt(vals, 7),
            organik: cellAt(vals, 8),
            ureaSak: cellAt(vals, 9),
            npkSak: cellAt(vals, 10),
            organikSak: cellAt(vals, 11),
            uang: cellAt(vals, 12),
            ket: cellAt(vals, 13),
          );

          if (isErdkkRow) {
            parsedErdkk.add(farmer);
          } else {
            parsedNonErdkk.add(farmer);
          }
        }

        if (parsedErdkk.isNotEmpty) {
          // 3. Tarik Biodata Resmi & Luas Lahan Asli dari sheet "ALOKASI ERDKK"
          final Map<String, Map<String, String>> bioByNik = {};
          final Map<String, Map<String, String>> bioByNama = {};
          try {
            final bioRows = await GasApiService.fetchGvizRows(
              sheetName: 'ALOKASI ERDKK',
              range: 'A2:H240',
            );
            for (final cols in bioRows) {
              String bCell(int i) => i < cols.length ? cols[i].trim() : '';
              final bNik = bCell(1).replaceAll("'", '').trim();
              final bNama = bCell(2).toUpperCase().trim();
              if (bNik.isEmpty && bNama.isEmpty) continue;
              if (bNik == 'NIK' || bNama == 'NAMA') continue;
              final bio = {
                'tempatLahir': bCell(3),
                'tanggalLahir': bCell(4),
                'ibuKandung': bCell(5),
                'alamat': bCell(6),
                'lahanErdkk': bCell(7),
              };
              if (bNik.isNotEmpty) bioByNik[bNik] = bio;
              if (bNama.isNotEmpty) bioByNama[bNama] = bio;
            }
          } catch (_) {}

          // Gabungkan biodata ke petani e-RDKK & Non-eRDKK
          Farmer attachBio(Farmer f) {
            final bio = (f.nik.isNotEmpty ? bioByNik[f.nik] : null) ?? bioByNama[f.nama];
            if (bio == null) return f;
            return f.copyWith(
              tempatLahir: bio['tempatLahir'] ?? '',
              tanggalLahir: bio['tanggalLahir'] ?? '',
              ibuKandung: bio['ibuKandung'] ?? '',
              alamat: bio['alamat'] ?? '',
              lahanErdkk: bio['lahanErdkk'] ?? '',
            );
          }

          _erdkkFarmers = parsedErdkk.map(attachBio).toList();
          _nonErdkkFarmers = parsedNonErdkk.map(attachBio).toList();
          await _saveFarmersToFile();
          success = true;
        }
      }

      // 4. Tarik Live Kloter 1-10, Drop Gudang & DP Kios, Stok Sisa Pupuk, Buku Kas Umum, dan Surat Kuasa Penggarap secara paralel
      final results = await Future.wait([
        _syncLiveKloters(),
        _syncLiveDropGudang(),
        _syncLiveStokSisa(),
        _syncLiveBukuKas(),
        _syncLivePenggarap(),
      ]);
      final kloterOk = results[0];
      if (!kloterOk) {
        await _loadKloterSeed();
      }

      if (success) {
        _hasOnlineSynced = true;
        _lastSync = DateTime.now();
        _syncSource = 'Live Google Sheets (${_erdkkFarmers.length} e-RDKK · ${_nonErdkkFarmers.length} Non)';
        AuthService().refreshCurrentFarmer();
        _populateNotifications();
      }
    } catch (_) {
      // Offline fallback aman
    }

    _isLoading = false;
    notifyListeners();
    return success;
  }

  /// Sinkronisasi cepat khusus Drop Gudang (DP Kios) & Stok Sisa Pupuk
  Future<bool> syncDropAndStok() async {
    final res = await Future.wait([
      _syncLiveDropGudang(),
      _syncLiveStokSisa(),
    ]);
    notifyListeners();
    return res[0] || res[1];
  }

  /// Sinkronisasi cepat khusus Buku Kas Umum (sheet BUKU_KAS_UMUM)
  Future<bool> syncBukuKas() async {
    final ok = await _syncLiveBukuKas();
    notifyListeners();
    return ok;
  }

  void _applyBukuKasFromGasRows(List<dynamic> gasRows) {
    final entries = <BukuKasEntry>[];
    int running = 0;
    for (final item in gasRows) {
      final map = item as Map<String, dynamic>;
      final pemasukan = int.tryParse(map['pemasukan']?.toString() ?? '0') ?? 0;
      final pengeluaran = int.tryParse(map['pengeluaran']?.toString() ?? '0') ?? 0;
      running += (pemasukan - pengeluaran);
      entries.add(BukuKasEntry(
        urut: entries.length + 1,
        sheetRow: int.tryParse(map['row']?.toString() ?? '0') ?? 0,
        tanggal: map['tanggal']?.toString() ?? '',
        noBukti: map['noBukti']?.toString() ?? '',
        uraian: map['uraian']?.toString() ?? '-',
        kategori: map['kategori']?.toString() ?? 'Pengeluaran Lainnya',
        pemasukan: pemasukan,
        pengeluaran: pengeluaran,
        saldoBerjalan: running,
        keterangan: map['keterangan']?.toString() ?? '',
        isModalAwal: map['isModalAwal'] == true,
        isAuto: map['isAuto'] == true,
      ));
    }
    _bukuKas = BukuKasData(
      entries: entries,
      isLive: true,
      sourceLabel: 'Live Apps Script BUKU_KAS_UMUM (${entries.length} baris)',
    );
    try {
      final f = _getLocalFile(_bukuKasFilename);
      if (f != null) f.writeAsStringSync(json.encode(_bukuKas.toJson()));
    } catch (_) {}
    notifyListeners();
  }

  Future<Map<String, dynamic>> _postBukuKasAction(Map<String, dynamic> body) async {
    final auth = AuthService();
    if (!auth.isAdmin || !auth.hasValidServerToken) {
      return {'sukses': false, 'pesan': 'Akses ditolak: wajib login sebagai Admin untuk mengubah Buku Kas Umum.'};
    }
    try {
      final res = await GasApiService.post(
        {...body, 'token': auth.token},
        timeout: const Duration(seconds: 20),
      );
      if (res['sukses'] == true) {
        if (res['data'] is List) {
          _applyBukuKasFromGasRows(res['data'] as List);
        } else {
          await syncBukuKas();
        }
        return {'sukses': true, 'pesan': res['pesan']?.toString() ?? 'Berhasil disimpan!'};
      }
      final msg = res['pesan']?.toString() ?? 'Gagal menyimpan ke Google Sheets.';
      if (msg.contains('Action tidak dikenali')) {
        return {
          'sukses': false,
          'pesan': 'Backend Apps Script (Code.gs) belum di-update dengan endpoint Buku Kas. Update Code.gs & Deploy versi baru di Apps Script.',
        };
      }
      return {'sukses': false, 'pesan': msg};
    } catch (e) {
      return {'sukses': false, 'pesan': 'Koneksi gagal: $e'};
    }
  }

  Future<Map<String, dynamic>> saveModalAwal({
    required int nominal,
    String tanggal = '01/11/2026',
    String keterangan = 'Modal Awal / Dana Talangan Kas Poktan',
  }) =>
      _postBukuKasAction({
        'action': 'saveModalAwal',
        'nominal': nominal,
        'tanggal': tanggal,
        'keterangan': keterangan,
      });

  Future<Map<String, dynamic>> addBukuKas({
    required String tanggal,
    String noBukti = '',
    required String uraian,
    required String kategori,
    int pemasukan = 0,
    int pengeluaran = 0,
    String keterangan = '',
  }) =>
      _postBukuKasAction({
        'action': 'addBukuKas',
        'tanggal': tanggal,
        'noBukti': noBukti,
        'uraian': uraian,
        'kategori': kategori,
        'pemasukan': pemasukan,
        'pengeluaran': pengeluaran,
        'keterangan': keterangan,
      });

  Future<Map<String, dynamic>> updateBukuKas({
    required int row,
    required String tanggal,
    String noBukti = '',
    required String uraian,
    required String kategori,
    int pemasukan = 0,
    int pengeluaran = 0,
    String keterangan = '',
  }) =>
      _postBukuKasAction({
        'action': 'updateBukuKas',
        'row': row,
        'tanggal': tanggal,
        'noBukti': noBukti,
        'uraian': uraian,
        'kategori': kategori,
        'pemasukan': pemasukan,
        'pengeluaran': pengeluaran,
        'keterangan': keterangan,
      });

  Future<Map<String, dynamic>> deleteBukuKas(int row) =>
      _postBukuKasAction({'action': 'deleteBukuKas', 'row': row});

  Future<bool> _syncLiveBukuKas() async {
    // 1. Coba tarik langsung via Apps Script jika punya token (mendapat nomor baris presisi 12..111)
    try {
      final auth = AuthService();
      if (auth.hasValidServerToken) {
        final gasRes = await GasApiService.post(
          {'action': 'getBukuKas', 'token': auth.token},
          timeout: const Duration(seconds: 10),
        );
        if (gasRes['sukses'] == true && gasRes['rows'] is List) {
          _applyBukuKasFromGasRows(gasRes['rows'] as List);
          return true;
        }
      }
    } catch (_) {}

    // 2. Fallback live GViz (hanya rentang data transaksi A12:I111 agar baris TOTAL/Rekap tidak ikut terbaca)
    try {
      final rows = await GasApiService.fetchGvizRows(
        sheetName: 'BUKU_KAS_UMUM',
        range: 'A12:I111',
      );
      if (rows.isEmpty) return false;

      String c(List<String> cols, int idx) => idx < cols.length ? cols[idx].trim() : '';

      final entries = <BukuKasEntry>[];
      int runningSaldo = 0;

      for (int k = 0; k < rows.length; k++) {
        final cols = rows[k];
        final colA = c(cols, 0).toUpperCase();
        final colD = c(cols, 3);
        if (colA.startsWith('TOTAL')) break;
        final noNum = int.tryParse(colA.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        final sheetRow = (noNum >= 1 && noNum <= 100) ? (11 + noNum) : (12 + k);

        final tanggal = c(cols, 1);
        final noBukti = c(cols, 2);
        final kategori = c(cols, 4);
        final pemasukan = _parsePositiveInt(c(cols, 5));
        final pengeluaran = _parsePositiveInt(c(cols, 6));
        final keterangan = c(cols, 8);
        final isModalAwal = noBukti.toUpperCase() == 'MODAL-01' || sheetRow == 12;
        final isAuto = noBukti.toUpperCase().startsWith('AUTO-') || (sheetRow >= 13 && sheetRow <= 15);

        if (!isModalAwal && !isAuto && colD.isEmpty && pemasukan == 0 && pengeluaran == 0) continue;

        runningSaldo += (pemasukan - pengeluaran);
        entries.add(BukuKasEntry(
          urut: entries.length + 1,
          sheetRow: sheetRow,
          tanggal: tanggal,
          noBukti: noBukti,
          uraian: colD.isEmpty ? '-' : colD,
          kategori: kategori.isEmpty ? 'Pengeluaran Lainnya' : kategori,
          pemasukan: pemasukan,
          pengeluaran: pengeluaran,
          saldoBerjalan: runningSaldo,
          keterangan: keterangan,
          isModalAwal: isModalAwal,
          isAuto: isAuto,
        ));
      }

      _bukuKas = BukuKasData(
        entries: entries,
        isLive: true,
        sourceLabel: 'Live Sheet BUKU_KAS_UMUM (${entries.length} baris)',
      );

      try {
        final f = _getLocalFile(_bukuKasFilename);
        if (f != null) await f.writeAsString(json.encode(_bukuKas.toJson()));
      } catch (_) {}

      return true;
    } catch (_) {
      return false;
    }
  }

  static int _parseSignedMoneyOrInt(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return 0;
    final isNeg = s.contains('-') || (s.startsWith('(') && s.endsWith(')'));
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    final val = int.tryParse(digits) ?? 0;
    return isNeg ? -val : val;
  }

  static int _parsePositiveInt(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return int.tryParse(digits) ?? 0;
  }

  /// Tarik data REAL-TIME Drop Pengiriman Kios ke Gudang Poktan + DP / Sisa Bayar / Sisa Lebih Uang
  /// dari sheet REKAP_KLOTER_CETAK (range A25:J35)
  Future<bool> _syncLiveDropGudang() async {
    try {
      final rows = await GasApiService.fetchGvizRows(
        sheetName: 'REKAP_KLOTER_CETAK',
        range: 'A25:J35',
      );
      if (rows.isEmpty) return false;

      DropGudangItem? ureaItem;
      DropGudangItem? npkItem;
      DropGudangItem? orgItem;
      int? sheetTotalTagihan;
      int? sheetDpDisetor;
      int? sheetSisaBayar;

      String cellAt(List<String> cols, int idx) => idx < cols.length ? cols[idx].trim() : '';

      for (final cols in rows) {
        final joinedUpper = cols.join(' ').toUpperCase();
        final colC = cellAt(cols, 2).toUpperCase();
        final colB = cellAt(cols, 1).toUpperCase();

        // Baris komoditas: col[1] nomor (1/2/3), col[2] jenis, col[3] alokasi, col[4] terkirim, col[5] belum, col[6] status, col[7] harga, col[8] tagihan
        if (colC.contains('UREA') && !colB.contains('TOTAL')) {
          final alokasi = _parsePositiveInt(cellAt(cols, 3));
          final terkirim = _parsePositiveInt(cellAt(cols, 4));
          final sisaRaw = _parsePositiveInt(cellAt(cols, 5));
          final sisa = sisaRaw > 0 || alokasi <= terkirim ? sisaRaw : (alokasi - terkirim);
          final harga = _parsePositiveInt(cellAt(cols, 7));
          final total = _parsePositiveInt(cellAt(cols, 8));
          final statusTxt = cellAt(cols, 6).isNotEmpty
              ? cellAt(cols, 6)
              : (sisa > 0 ? 'Kurang $sisa Sak' : 'Lengkap');
          ureaItem = DropGudangItem(
            jenis: 'Urea Bersubsidi (50 kg)',
            shortJenis: 'Urea',
            kemasanKg: 50,
            alokasiSak: alokasi,
            terkirimSak: terkirim,
            sisaSak: sisa,
            statusDrop: statusTxt,
            harga: harga > 0 ? harga : 95000,
            totalTagihan: total > 0 ? total : terkirim * (harga > 0 ? harga : 95000),
          );
        } else if ((colC.contains('NPK') || colC.contains('PHONSKA')) && !colB.contains('TOTAL')) {
          final alokasi = _parsePositiveInt(cellAt(cols, 3));
          final terkirim = _parsePositiveInt(cellAt(cols, 4));
          final sisaRaw = _parsePositiveInt(cellAt(cols, 5));
          final sisa = sisaRaw > 0 || alokasi <= terkirim ? sisaRaw : (alokasi - terkirim);
          final harga = _parsePositiveInt(cellAt(cols, 7));
          final total = _parsePositiveInt(cellAt(cols, 8));
          final statusTxt = cellAt(cols, 6).isNotEmpty
              ? cellAt(cols, 6)
              : (sisa > 0 ? 'Kurang $sisa Sak' : 'Lengkap');
          npkItem = DropGudangItem(
            jenis: 'NPK Phonska (50 kg)',
            shortJenis: 'NPK Phonska',
            kemasanKg: 50,
            alokasiSak: alokasi,
            terkirimSak: terkirim,
            sisaSak: sisa,
            statusDrop: statusTxt,
            harga: harga > 0 ? harga : 97000,
            totalTagihan: total > 0 ? total : terkirim * (harga > 0 ? harga : 97000),
          );
        } else if (colC.contains('ORGANIK') && !colB.contains('TOTAL')) {
          final alokasi = _parsePositiveInt(cellAt(cols, 3));
          final terkirim = _parsePositiveInt(cellAt(cols, 4));
          final sisaRaw = _parsePositiveInt(cellAt(cols, 5));
          final sisa = sisaRaw > 0 || alokasi <= terkirim ? sisaRaw : (alokasi - terkirim);
          final harga = _parsePositiveInt(cellAt(cols, 7));
          final total = _parsePositiveInt(cellAt(cols, 8));
          final statusTxt = cellAt(cols, 6).isNotEmpty
              ? cellAt(cols, 6)
              : (sisa > 0 ? 'Kurang $sisa Sak' : 'Lengkap');
          orgItem = DropGudangItem(
            jenis: 'Petroganik Organik (40 kg)',
            shortJenis: 'Organik',
            kemasanKg: 40,
            alokasiSak: alokasi,
            terkirimSak: terkirim,
            sisaSak: sisa,
            statusDrop: statusTxt,
            harga: harga > 0 ? harga : 30000,
            totalTagihan: total > 0 ? total : terkirim * (harga > 0 ? harga : 30000),
          );
        } else if (joinedUpper.contains('TOTAL PENGIRIMAN')) {
          // Cari nilai Rupiah di kolom kanan (biasanya index 8)
          for (int idx = cols.length - 1; idx >= 0; idx--) {
            final v = cellAt(cols, idx);
            if (v.toUpperCase().contains('RP') || _parsePositiveInt(v) >= 1000000) {
              sheetTotalTagihan = _parsePositiveInt(v);
              break;
            }
          }
        } else if (joinedUpper.contains('DITITIPKAN') || joinedUpper.contains('DISETOR KE KIOS')) {
          for (int idx = cols.length - 1; idx >= 0; idx--) {
            final v = cellAt(cols, idx);
            if (v.toUpperCase().contains('RP') || _parsePositiveInt(v) >= 100000) {
              sheetDpDisetor = _parsePositiveInt(v);
              break;
            }
          }
        } else if (joinedUpper.contains('KEKURANGAN PEMBAYARAN') || joinedUpper.contains('SISA TAGIHAN')) {
          for (int idx = cols.length - 1; idx >= 0; idx--) {
            final v = cellAt(cols, idx);
            if (v.toUpperCase().contains('RP') || v.contains('-')) {
              sheetSisaBayar = _parseSignedMoneyOrInt(v);
              break;
            }
          }
        }
      }

      final parsedItems = [ureaItem, npkItem, orgItem].whereType<DropGudangItem>().toList();
      if (parsedItems.isEmpty) return false;

      final totalAlokasi = parsedItems.fold<int>(0, (s, e) => s + e.alokasiSak);
      final totalTerkirim = parsedItems.fold<int>(0, (s, e) => s + e.terkirimSak);
      final totalSisa = parsedItems.fold<int>(0, (s, e) => s + e.sisaSak);
      final computedTagihan = parsedItems.fold<int>(0, (s, e) => s + e.totalTagihan);
      final finalTagihan = (sheetTotalTagihan != null && sheetTotalTagihan > 0) ? sheetTotalTagihan : computedTagihan;
      final finalDp = sheetDpDisetor ?? _dropGudang.dpDisetor;
      final finalSisaBayar = sheetSisaBayar ?? (finalTagihan - finalDp);

      _dropGudang = DropGudangSummary(
        items: parsedItems,
        totalAlokasiSak: totalAlokasi,
        totalTerkirimSak: totalTerkirim,
        totalSisaSak: totalSisa,
        totalTagihan: finalTagihan,
        dpDisetor: finalDp,
        sisaBayarRaw: finalSisaBayar,
        isLive: true,
        sourceLabel: 'Live Sheet REKAP_KLOTER_CETAK',
      );

      try {
        final dFile = _getLocalFile(_dropGudangFilename);
        if (dFile != null) {
          await dFile.writeAsString(json.encode(_dropGudang.toJson()), flush: true);
        }
      } catch (_) {}

      return true;
    } catch (_) {
      return false;
    }
  }

  /// Tarik data REAL-TIME Stok Sisa Pupuk dari LAPORAN_TARGET_SISA (persis sisa-pupuk.html & laporan.html)
  Future<bool> _syncLiveStokSisa() async {
    try {
      final rows = await GasApiService.fetchGvizRows(
        sheetName: 'LAPORAN_TARGET_SISA',
        range: 'A1:I32',
      );
      if (rows.isEmpty) return false;

      int? pU, pN, pO;
      int? bU, bN, bO;
      int? spU, spN, spO;
      int? sbU, sbN, sbO;
      int? neU, neN, neO;
      int? fU, fN, fO;
      int? estRp;

      String cellAt(List<String> cols, int idx) => idx < cols.length ? cols[idx].trim() : '';

      for (final cols in rows) {
        final label = cellAt(cols, 1).toUpperCase();
        if (label.isEmpty) continue;

        if (label.contains('1. PENGAJUAN ALOKASI KE PPL')) {
          pU = _parsePositiveInt(cellAt(cols, 3));
          pN = _parsePositiveInt(cellAt(cols, 4));
          pO = _parsePositiveInt(cellAt(cols, 5));
        } else if (label.contains('2. PEMBAGIAN PUPUK')) {
          bU = _parsePositiveInt(cellAt(cols, 3));
          bN = _parsePositiveInt(cellAt(cols, 4));
          bO = _parsePositiveInt(cellAt(cols, 5));
        } else if (label.contains('TARGET SISA PENGAJUAN PPL')) {
          spU = _parsePositiveInt(cellAt(cols, 3));
          spN = _parsePositiveInt(cellAt(cols, 4));
          spO = _parsePositiveInt(cellAt(cols, 5));
        } else if (label.contains('ALOKASI CADANGAN UNTUK PETANI NON')) {
          neU = _parsePositiveInt(cellAt(cols, 3));
          neN = _parsePositiveInt(cellAt(cols, 4));
          neO = _parsePositiveInt(cellAt(cols, 5));
        } else if (label.contains('SISA SEMUA PUPUK HASIL PEMBAGIAN') ||
            label.contains('SISA SEMUA PUPUK DARI HASIL PEMBAGIAN')) {
          sbU = _parsePositiveInt(cellAt(cols, 3));
          sbN = _parsePositiveInt(cellAt(cols, 4));
          sbO = _parsePositiveInt(cellAt(cols, 5));
        } else if (label.contains('TOTAL TARGET SISA PUPUK')) {
          fU = _parsePositiveInt(cellAt(cols, 3));
          fN = _parsePositiveInt(cellAt(cols, 4));
          fO = _parsePositiveInt(cellAt(cols, 5));
        } else if (label.contains('ESTIMASI NILAI NOMINAL HET')) {
          estRp = _parsePositiveInt(cellAt(cols, 6));
        }
      }

      if (fU == null && spU != null && sbU != null) {
        fU = spU + sbU;
        fN = (spN ?? 0) + (sbN ?? 0);
        fO = (spO ?? 0) + (sbO ?? 0);
      }

      if (fU != null && fN != null && fO != null) {
        _stokSisa = StokSisaPupukData(
          pengajuanUrea: pU ?? _stokSisa.pengajuanUrea,
          pengajuanNpk: pN ?? _stokSisa.pengajuanNpk,
          pengajuanOrganik: pO ?? _stokSisa.pengajuanOrganik,
          pembagianUrea: bU ?? _stokSisa.pembagianUrea,
          pembagianNpk: bN ?? _stokSisa.pembagianNpk,
          pembagianOrganik: bO ?? _stokSisa.pembagianOrganik,
          sisaPplUrea: spU ?? _stokSisa.sisaPplUrea,
          sisaPplNpk: spN ?? _stokSisa.sisaPplNpk,
          sisaPplOrganik: spO ?? _stokSisa.sisaPplOrganik,
          sisaBagiUrea: sbU ?? _stokSisa.sisaBagiUrea,
          sisaBagiNpk: sbN ?? _stokSisa.sisaBagiNpk,
          sisaBagiOrganik: sbO ?? _stokSisa.sisaBagiOrganik,
          nonErdkkUrea: neU ?? _stokSisa.nonErdkkUrea,
          nonErdkkNpk: neN ?? _stokSisa.nonErdkkNpk,
          nonErdkkOrganik: neO ?? _stokSisa.nonErdkkOrganik,
          finalSisaUrea: fU,
          finalSisaNpk: fN,
          finalSisaOrganik: fO,
          estimasiNilaiRp: (estRp != null && estRp > 0) ? estRp : _stokSisa.estimasiNilaiRp,
          isLive: true,
          sourceLabel: 'Live Sheet LAPORAN_TARGET_SISA',
        );

        try {
          final sFile = _getLocalFile(_stokSisaFilename);
          if (sFile != null) {
            await sFile.writeAsString(json.encode(_stokSisa.toJson()), flush: true);
          }
        } catch (_) {}

        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Tarik data Surat Kuasa Penggarap secara live dari sheet SURAT KUASA PENGGARAP (A5:R40)
  Future<bool> _syncLivePenggarap() async {
    try {
      final rows = await GasApiService.fetchGvizRows(
        sheetName: 'SURAT KUASA PENGGARAP',
        range: 'A5:R40',
      );
      if (rows.length < 2) return false;

      // Map alamat fallback dari _erdkkFarmers
      final Map<String, String> addrByNik = {};
      for (final f in _erdkkFarmers) {
        if (f.nik.isNotEmpty && f.alamat.isNotEmpty) {
          addrByNik[f.nik] = f.alamat;
        }
      }

      String c(List<String> cols, int idx) => idx < cols.length ? cols[idx].trim() : '';
      final List<Penggarap> liveList = [];

      for (int i = 1; i < rows.length; i++) {
        final cols = rows[i];
        final nikPemilik = c(cols, 1).replaceAll("'", '').trim();
        final namaPemilik = c(cols, 2).toUpperCase().trim();
        if (nikPemilik.isEmpty || namaPemilik.isEmpty || namaPemilik == '#ERROR!') continue;

        String alamatPemilik = c(cols, 3);
        if ((alamatPemilik.isEmpty || alamatPemilik == '#ERROR!') && addrByNik.containsKey(nikPemilik)) {
          alamatPemilik = addrByNik[nikPemilik]!;
        }
        final nikPenggarap = c(cols, 5).replaceAll("'", '').trim();
        final namaPenggarap = c(cols, 6).toUpperCase().trim();
        final alamatPenggarap = c(cols, 7);

        liveList.add(Penggarap(
          no: c(cols, 0).isNotEmpty ? c(cols, 0) : '${liveList.length + 1}',
          nikPemilik: nikPemilik,
          namaPemilik: namaPemilik,
          alamatPemilik: alamatPemilik.isNotEmpty ? alamatPemilik : '-',
          luasLahan: c(cols, 4).isNotEmpty ? c(cols, 4) : '0,14',
          nikPenggarap: (nikPenggarap.isNotEmpty && nikPenggarap != '-') ? nikPenggarap : '-',
          namaPenggarap: namaPenggarap.isNotEmpty ? namaPenggarap : '-',
          alamatPenggarap: alamatPenggarap.isNotEmpty ? alamatPenggarap : '-',
          statusGarap: c(cols, 8).isNotEmpty ? c(cols, 8) : 'Petani Penggarap',
          ureaKg: c(cols, 9).isNotEmpty ? c(cols, 9) : '0',
          phonskaKg: c(cols, 10).isNotEmpty ? c(cols, 10) : '0',
          organikKg: c(cols, 11).isNotEmpty ? c(cols, 11) : '0',
          sakUrea: c(cols, 12).isNotEmpty ? c(cols, 12) : '0',
          sakPhonska: c(cols, 13).isNotEmpty ? c(cols, 13) : '0',
          sakOrganik: c(cols, 14).isNotEmpty ? c(cols, 14) : '0',
          totalBiaya: c(cols, 15),
          statusPenebusan: c(cols, 16).isNotEmpty ? c(cols, 16) : 'SUDAH AMBIL',
          statusBerkas: c(cols, 17).isNotEmpty ? c(cols, 17) : 'Lengkap',
        ));
      }

      if (liveList.isNotEmpty) {
        final customEntries = _penggaraps.where((p) => p.no == 'NEW').toList();
        _penggaraps = [...customEntries, ...liveList];
        await _savePenggarapToFile();
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Tarik data Kloter 1–10 secara live dari sheet REKAP_KLOTER_CETAK (B14:I23 & B36:I235)
  Future<bool> _syncLiveKloters() async {
    try {
      final metaRows = await GasApiService.fetchGvizRows(
        sheetName: 'REKAP_KLOTER_CETAK',
        range: 'B14:I23',
      );
      final memberRows = await GasApiService.fetchGvizRows(
        sheetName: 'REKAP_KLOTER_CETAK',
        range: 'B36:I235',
      );
      if (metaRows.isEmpty) return false;

      final Map<String, List<Farmer>> grouped = {};
      final Map<String, String> kloterStatusMap = {};

      for (final cols in memberRows) {
        String c(int i) => i < cols.length ? cols[i].trim() : '';
        final nik = c(1).replaceAll("'", '').trim();
        final nama = c(2).toUpperCase().trim();
        final statusKloter = c(3).trim();
        if (nik.isEmpty || nik == 'NIK' || nama == 'NAMA PETANI') continue;

        kloterStatusMap[nik] = statusKloter.isEmpty ? 'Mandiri / Belum' : statusKloter;

        if (statusKloter.toLowerCase().contains('kloter')) {
          final key = statusKloter.toUpperCase();
          final matched = _erdkkFarmers.cast<Farmer?>().firstWhere(
                (f) => f != null && (f.nik == nik || f.nama.toUpperCase() == nama),
                orElse: () => null,
              );
          final memberObj = matched ??
              Farmer(
                no: c(0),
                nik: nik,
                nama: nama,
                lahan: '',
                status: 'SUDAH AMBIL, SURAT KUASA',
                urea: c(5),
                npk: c(6),
                organik: c(7),
                ureaSak: '1',
                npkSak: '1',
                organikSak: '0',
              );
          grouped.putIfAbsent(key, () => []).add(memberObj);
        }
      }

      final tanggalList = [
        'Senin, 02 Nov 2026',
        'Selasa, 03 Nov 2026',
        'Rabu, 04 Nov 2026',
        'Kamis, 05 Nov 2026',
        'Jumat, 06 Nov 2026',
        'Sabtu, 07 Nov 2026',
        'Senin, 09 Nov 2026',
        'Selasa, 10 Nov 2026',
        'Rabu, 11 Nov 2026',
        'Kamis, 12 Nov 2026',
      ];

      final List<KloterGroup> parsed = [];
      for (int i = 0; i < metaRows.length; i++) {
        final cols = metaRows[i];
        String c(int idx) => idx < cols.length ? cols[idx].trim() : '';
        final nomor = int.tryParse(c(0).replaceAll(RegExp(r'[^0-9]'), '')) ?? (i + 1);
        final nama = c(1).isNotEmpty ? c(1) : 'Kloter $nomor';
        final pemberi = c(2).isNotEmpty ? c(2) : '-';
        final penerima = c(3).isNotEmpty ? c(3) : 'SUPRIYANTO';
        final members = grouped[nama.toUpperCase()] ?? <Farmer>[];

        String statusLabel;
        if (members.isEmpty) {
          statusLabel = 'Kosong / Cadangan';
        } else if (members.length >= 20) {
          statusLabel = 'Penuh (20/20)';
        } else if (nomor <= 7) {
          statusLabel = 'Selesai Distribusi';
        } else {
          statusLabel = 'Terbuka (${members.length}/20)';
        }

        int parseKgCol(String raw) {
          final cleaned = raw.trim().replaceAll('.', '').replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), '');
          if (cleaned.isEmpty) return 0;
          return double.tryParse(cleaned)?.round() ?? 0;
        }

        parsed.add(KloterGroup(
          nomor: nomor,
          nama: nama,
          tanggal: i < tanggalList.length ? tanggalList[i] : 'Jadwal Penebusan',
          lokasi: 'Kios Resmi Poktan Sri Mulyo, Kediren',
          status: statusLabel,
          pemberiKuasa: pemberi,
          penerimaKuasa: penerima,
          members: members,
          rekapUreaKg: parseKgCol(c(5)),
          rekapNpkKg: parseKgCol(c(6)),
          rekapOrganikKg: parseKgCol(c(7)),
        ));
      }

      if (parsed.isNotEmpty) {
        _kloters = parsed;
        _farmerKloterMap = kloterStatusMap;
        return true;
      }
    } catch (_) {}
    return false;
  }

  void _populateNotifications() {
    final notif = NotificationService();
    final auth = AuthService();

    notif.addNotification(
      id: 'sync_live',
      title: 'Sinkronisasi Google Sheets Aktif',
      message: 'Data terbaru tersinkron: ${_erdkkFarmers.length} Petani e-RDKK & ${_nonErdkkFarmers.length} Non-eRDKK.',
      icon: Icons.cloud_done,
      color: const Color(0xFF00AA13),
    );

    if (auth.isAdmin || auth.isGiarno) {
      final belumAmbil = _erdkkFarmers.where((f) => f.isBelumAmbil).length;
      final belumKtp = _erdkkFarmers.where((f) => f.hasBelumSetorKtp).length;
      if (belumAmbil > 0) {
        notif.addNotification(
          id: 'belum_ambil_alert',
          title: '$belumAmbil Petani Belum Ambil Pupuk',
          message: 'Terdapat $belumAmbil petani e-RDKK yang belum mengambil jatah MT3 2026 ($belumKtp belum setor KTP). Ketuk untuk lihat daftar.',
          icon: Icons.pending_actions,
          color: const Color(0xFFFF6B00),
          actionRoute: 'gotani_belum',
        );
      }
      final belumKloter = _erdkkFarmers.where((f) => !getKloterStatusForNik(f.nik).toLowerCase().contains('kloter')).length;
      if (belumKloter > 0) {
        notif.addNotification(
          id: 'kloter_open_alert',
          title: auth.isAdmin ? 'Kloter 8, 9 & 10 Siap Diisi' : 'Status Kloter 1–10',
          message: auth.isAdmin
              ? 'Masih ada $belumKloter petani belum masuk Surat Kuasa Kloter. Ketuk untuk tambah kloter.'
              : 'Tercatat $belumKloter petani masih penebusan mandiri. Ketuk untuk melihat data kloter.',
          icon: Icons.groups,
          color: const Color(0xFF0081A0),
          actionRoute: 'kloter',
        );
      }
    } else if (auth.isPetani && auth.currentFarmer != null) {
      final f = auth.currentFarmer!;
      notif.addNotification(
        id: 'petani_status_${f.nik}',
        title: f.isSudahAmbil ? 'Alokasi Pupuk Sudah Ditebus' : 'Jatah Pupuk Siap Ditebus',
        message: f.ket.isNotEmpty
            ? 'Status: ${f.status} · Catatan Kios: ${f.ket}'
            : 'Status Anda saat ini: ${f.status} (Urea ${f.ureaKgInt} kg · NPK ${f.npkKgInt} kg · Organik ${f.organikKgInt} kg).',
        icon: f.isSudahAmbil ? Icons.verified : Icons.notifications_active,
        color: f.isSudahAmbil ? const Color(0xFF00AA13) : const Color(0xFFFF6B00),
      );
    }
  }

  // =========================================================================
  // TULIS LANGSUNG KE GOOGLE SHEETS (saveAlokasi, addAlokasi, tambahKloter)
  // =========================================================================

  /// Simpan perubahan data petani (Edit Alokasi) LANGSUNG ke baris sheet ALOKASI PEMBAGIAN
  Future<Map<String, dynamic>> saveFarmerToSheet(Farmer updatedFarmer) async {
    final auth = AuthService();
    if (!auth.isAdmin) {
      return {'sukses': false, 'pesan': 'Akses ditolak. Hanya administrator dapat mengubah alokasi.'};
    }
    if (!auth.hasValidServerToken) {
      return {
        'sukses': false,
        'needRelogin': true,
        'pesan': 'Sesi admin belum terhubung ke server Google Sheets (mode offline). Silakan keluar lalu login ulang dengan akun admin saat internet aktif.',
      };
    }
    if (updatedFarmer.sheetRow < 2) {
      return {
        'sukses': false,
        'pesan': 'Nomor baris Google Sheets belum terdeteksi. Silakan tekan tombol Sinkronkan terlebih dahulu.',
      };
    }

    try {
      final res = await GasApiService.post({
        'action': 'saveAlokasi',
        'token': auth.token,
        'row': updatedFarmer.sheetRow,
        'values': updatedFarmer.toSheetValues(),
      }, timeout: const Duration(seconds: 22));

      if (res['sukses'] == true) {
        if (updatedFarmer.isNonErdkk) {
          final idx = _nonErdkkFarmers.indexWhere((f) => f.sheetRow == updatedFarmer.sheetRow);
          if (idx >= 0) _nonErdkkFarmers[idx] = updatedFarmer;
        } else {
          final idx = _erdkkFarmers.indexWhere((f) => f.sheetRow == updatedFarmer.sheetRow);
          if (idx >= 0) _erdkkFarmers[idx] = updatedFarmer;
        }
        await _saveFarmersToFile();
        AuthService().refreshCurrentFarmer();
        ActivityLogService().record(
          aktivitas: 'Ubah Alokasi',
          detail: 'Update ${updatedFarmer.nama} (Baris #${updatedFarmer.sheetRow}) · Status: ${updatedFarmer.status}${updatedFarmer.hasUang ? " · ${updatedFarmer.uang}" : ""}',
        );
        NotificationService().addNotification(
          id: 'edit_${updatedFarmer.sheetRow}_${DateTime.now().millisecondsSinceEpoch}',
          title: 'Alokasi ${updatedFarmer.nama} Diperbarui',
          message: 'Baris #${updatedFarmer.sheetRow} tersimpan ke Google Sheets (${updatedFarmer.status}).',
          icon: Icons.check_circle,
          color: const Color(0xFF00AA13),
        );
        notifyListeners();
        return {
          'sukses': true,
          'pesan': res['pesan']?.toString() ?? 'Data berhasil diperbarui langsung di Google Sheets (Baris #${updatedFarmer.sheetRow})!',
          'row': updatedFarmer.sheetRow,
        };
      } else {
        final msg = res['pesan']?.toString() ?? 'Gagal menyimpan ke Google Sheets.';
        final isSessionErr = msg.toLowerCase().contains('sesi');
        return {'sukses': false, 'needRelogin': isSessionErr, 'pesan': msg};
      }
    } catch (e) {
      return {
        'sukses': false,
        'pesan': 'Gagal menghubungi Google Sheets: $e. Periksa koneksi internet Anda.',
      };
    }
  }

  /// Tambah petani Non-eRDKK baru LANGSUNG ke Google Sheets (disisipkan di bawah TRI WAHYUNI)
  Future<Map<String, dynamic>> addNonErdkkToSheet(Farmer newFarmer) async {
    final auth = AuthService();
    if (!auth.isAdmin) {
      return {'sukses': false, 'pesan': 'Akses ditolak. Hanya administrator dapat menambah alokasi.'};
    }
    if (!auth.hasValidServerToken) {
      return {
        'sukses': false,
        'needRelogin': true,
        'pesan': 'Sesi admin belum terhubung ke server Google Sheets. Silakan keluar lalu login ulang dengan akun admin.',
      };
    }

    try {
      final res = await GasApiService.post({
        'action': 'addAlokasi',
        'token': auth.token,
        'values': newFarmer.toSheetValues(),
      }, timeout: const Duration(seconds: 22));

      if (res['sukses'] == true) {
        ActivityLogService().record(
          aktivitas: 'Tambah Non-eRDKK',
          detail: 'Menambahkan ${newFarmer.nama} di bawah TRI WAHYUNI (Baris #${res['insertedRow'] ?? "-"})',
        );
        await syncOnline();
        return {
          'sukses': true,
          'pesan': res['pesan']?.toString() ?? 'Petani Non-eRDKK berhasil ditambahkan ke Google Sheets!',
          'insertedRow': res['insertedRow'],
        };
      } else {
        final msg = res['pesan']?.toString() ?? 'Gagal menambah petani ke Google Sheets.';
        final isSessionErr = msg.toLowerCase().contains('sesi');
        return {'sukses': false, 'needRelogin': isSessionErr, 'pesan': msg};
      }
    } catch (e) {
      return {
        'sukses': false,
        'pesan': 'Gagal menghubungi Google Sheets: $e',
      };
    }
  }

  /// Tambah Petani ke Kloter Surat Kuasa LANGSUNG ke Google Sheets (persis prosesSimpanKloter di index.html & Code.gs)
  Future<Map<String, dynamic>> tambahPetaniKeKloter({
    required String nik,
    required String namaPetani,
    required String kloterTujuan,
  }) async {
    final auth = AuthService();
    if (!auth.isAdmin) {
      return {'sukses': false, 'pesan': 'Akses ditolak. Hanya administrator yang dapat menambahkan anggota kloter.'};
    }
    if (!auth.hasValidServerToken) {
      return {
        'sukses': false,
        'needRelogin': true,
        'pesan': 'Sesi admin Google Sheets belum aktif. Silakan keluar dan login ulang online sebagai admin.',
      };
    }

    try {
      final res = await GasApiService.post({
        'action': 'tambahKloter',
        'token': auth.token,
        'nik': nik.trim(),
        'kloterTujuan': kloterTujuan.trim(),
      }, timeout: const Duration(seconds: 25));

      if (res['sukses'] == true) {
        ActivityLogService().record(
          aktivitas: 'Tambah Kloter',
          detail: 'Menambahkan $namaPetani ($nik) ke $kloterTujuan (Urutan #${res['urutan'] ?? "-"}, Sheet ${res['sheet'] ?? kloterTujuan})',
        );
        NotificationService().addNotification(
          id: 'kloter_add_${nik}_${DateTime.now().millisecondsSinceEpoch}',
          title: 'Anggota Baru di $kloterTujuan',
          message: '$namaPetani berhasil dimasukkan ke $kloterTujuan (Urutan #${res['urutan'] ?? "-"}) di Google Sheets.',
          icon: Icons.group_add,
          color: const Color(0xFF0081A0),
          actionRoute: 'kloter',
        );
        // Tarik ulang Kloter live dari REKAP_KLOTER_CETAK agar langsung ter-update!
        await _syncLiveKloters();
        notifyListeners();
        return {
          'sukses': true,
          'pesan': res['pesan']?.toString() ?? 'Berhasil menambahkan $namaPetani ke $kloterTujuan!',
          'sheet': res['sheet'],
          'baris': res['baris'],
          'urutan': res['urutan'],
        };
      } else {
        final msg = res['pesan']?.toString() ?? 'Gagal menambahkan petani ke kloter.';
        final isSessionErr = msg.toLowerCase().contains('sesi');
        return {'sukses': false, 'needRelogin': isSessionErr, 'pesan': msg};
      }
    } catch (e) {
      return {
        'sukses': false,
        'pesan': 'Gagal terhubung ke Google Sheets: $e',
      };
    }
  }

  // =========================================================================
  // OPERASI PENGGARAP
  // =========================================================================

  Future<void> addPenggarap(Penggarap penggarap) async {
    _penggaraps.insert(0, penggarap);
    await _savePenggarapToFile();
    notifyListeners();
  }

  Future<void> deletePenggarap(int index) async {
    if (index >= 0 && index < _penggaraps.length) {
      _penggaraps.removeAt(index);
      await _savePenggarapToFile();
      notifyListeners();
    }
  }

  /// RESET: Bersihkan cache lokal lalu tarik ulang live dari Google Sheets
  Future<void> resetToDefaultSeed() async {
    try {
      final fFile = _getLocalFile(_farmersFilename);
      if (fFile != null && fFile.existsSync()) await fFile.delete();
      final nonFile = _getLocalFile(_nonErdkkFilename);
      if (nonFile != null && nonFile.existsSync()) await nonFile.delete();
      final pFile = _getLocalFile(_penggarapFilename);
      if (pFile != null && pFile.existsSync()) await pFile.delete();
    } catch (_) {}
    _erdkkFarmers.clear();
    _nonErdkkFarmers.clear();
    _penggaraps.clear();
    _hasOnlineSynced = false;
    await init();
    await syncOnline();
    notifyListeners();
  }

  // =========================================================================
  // PENCARIAN & STATISTIK (IDENTIK DENGAN WEB APP + DATA GRAFIK UTAMA)
  // =========================================================================

  List<Farmer> search(
    String query, {
    String statusFilter = 'SEMUA',
    bool isNonErdkk = false,
  }) {
    final q = query.trim().toLowerCase();
    final source = isNonErdkk ? _nonErdkkFarmers : _erdkkFarmers;
    return source.where((f) {
      final matchesQuery = q.isEmpty ||
          f.nama.toLowerCase().contains(q) ||
          f.nik.toLowerCase().contains(q) ||
          f.no.toLowerCase().contains(q) ||
          f.lahan.toLowerCase().contains(q) ||
          f.ket.toLowerCase().contains(q);

      if (!matchesQuery) return false;
      return f.matchesStatusFilter(statusFilter);
    }).toList();
  }

  Map<String, dynamic> getStats() {
    final total = _erdkkFarmers.length;
    final sudah = _erdkkFarmers.where((f) => f.isSudahAmbil).length;
    final belum = total - sudah;
    final setorKtp = _erdkkFarmers.where((f) => f.hasSetorKtp).length;
    final belumSetorKtp = _erdkkFarmers.where((f) => f.hasBelumSetorKtp).length;
    final suratKuasa = _erdkkFarmers.where((f) => f.hasSuratKuasa).length;
    final fotoKios = _erdkkFarmers.where((f) => f.hasFotoDiKios).length;

    int totalSakUrea = 0;
    int totalSakNpk = 0;
    int totalSakOrganik = 0;

    int allocUrea = 0;
    int allocNpk = 0;
    int allocOrganik = 0;

    for (final f in _erdkkFarmers) {
      allocUrea += f.ureaSakInt;
      allocNpk += f.npkSakInt;
      allocOrganik += f.organikSakInt;
      if (f.isSudahAmbil) {
        totalSakUrea += f.ureaSakInt;
        totalSakNpk += f.npkSakInt;
        totalSakOrganik += f.organikSakInt;
      }
    }

    final persen = total == 0 ? 0.0 : (sudah / total) * 100;

    return {
      'total': total,
      'totalNonErdkk': _nonErdkkFarmers.length,
      'sudah': sudah,
      'belum': belum,
      'setorKtp': setorKtp,
      'belumSetorKtp': belumSetorKtp,
      'suratKuasa': suratKuasa,
      'fotoKios': fotoKios,
      'persen': persen,
      'sakUrea': totalSakUrea,
      'sakNpk': totalSakNpk,
      'sakOrganik': totalSakOrganik,
      'allocUrea': allocUrea,
      'allocNpk': allocNpk,
      'allocOrganik': allocOrganik,
      'totalSak': totalSakUrea + totalSakNpk + totalSakOrganik,
      'totalAllocSak': allocUrea + allocNpk + allocOrganik,
    };
  }

  List<KloterGroup> getKloters() {
    if (_kloters.isNotEmpty) {
      return _kloters;
    }

    return [
      KloterGroup(
        nomor: 1,
        nama: 'Kloter 1',
        tanggal: 'Senin, 02 Nov 2026',
        lokasi: 'Kios Resmi Poktan Sri Mulyo, Kediren',
        status: 'Selesai Distribusi',
        pemberiKuasa: 'RINI BUDI LESTARI',
        members: _erdkkFarmers.take(20).toList(),
      ),
      KloterGroup(
        nomor: 10,
        nama: 'Kloter 10',
        tanggal: 'Kamis, 12 Nov 2026',
        lokasi: 'Kios Resmi Poktan Sri Mulyo, Kediren',
        status: 'Kosong / Cadangan',
        pemberiKuasa: '-',
        members: [],
      ),
    ];
  }

  List<Farmer> _generateFallbackSeed() {
    return [
      Farmer(
        sheetRow: 2,
        no: '1',
        nik: '3520032402810001',
        nama: 'AGUS JAENURI',
        lahan: '0,32',
        status: 'SUDAH AMBIL, SETOR KTP',
        urea: '80',
        npk: '75',
        organik: '59',
        ureaSak: '1',
        npkSak: '1',
        organikSak: '1',
        uang: 'Rp 250.000',
      ),
    ];
  }
}
