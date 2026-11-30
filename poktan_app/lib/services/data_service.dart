import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/farmer.dart';
import '../models/kloter.dart';
import '../models/penggarap.dart';
import 'auth_service.dart';
import 'gas_api_service.dart';

class DataService extends ChangeNotifier {
  static final DataService _instance = DataService._internal();
  factory DataService() => _instance;
  DataService._internal();

  static const String _farmersFilename = 'poktan_live_erdkk_v2.json';
  static const String _nonErdkkFilename = 'poktan_live_non_erdkk_v2.json';
  static const String _penggarapFilename = 'poktan_custom_penggarap.json';

  List<Farmer> _erdkkFarmers = [];
  List<Farmer> _nonErdkkFarmers = [];
  List<Penggarap> _penggaraps = [];
  List<KloterGroup> _kloters = [];
  bool _isLoading = false;
  bool _hasOnlineSynced = false;
  DateTime? _lastSync;
  String _syncSource = 'Memuat data...';

  List<Farmer> get farmers => _erdkkFarmers;
  List<Farmer> get nonErdkkFarmers => _nonErdkkFarmers;
  List<Farmer> get allFarmers => [..._erdkkFarmers, ..._nonErdkkFarmers];
  List<Penggarap> get penggaraps => _penggaraps;
  List<KloterGroup> get kloters => _kloters;
  bool get isLoading => _isLoading;
  bool get hasOnlineSynced => _hasOnlineSynced;
  DateTime? get lastSync => _lastSync;
  String get syncSource => _syncSource;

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

      // 4. Perbarui Kloter agar menunjuk ke objek petani live terbaru
      await _loadKloterSeed();

      if (success) {
        _hasOnlineSynced = true;
        _lastSync = DateTime.now();
        _syncSource = 'Live Google Sheets (${_erdkkFarmers.length} e-RDKK · ${_nonErdkkFarmers.length} Non)';
        AuthService().refreshCurrentFarmer();
      }
    } catch (_) {
      // Offline fallback aman
    }

    _isLoading = false;
    notifyListeners();
    return success;
  }

  // =========================================================================
  // TULIS LANGSUNG KE GOOGLE SHEETS (saveAlokasi & addAlokasi via Code.gs)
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
        // Perbarui list di memori secara instan
        if (updatedFarmer.isNonErdkk) {
          final idx = _nonErdkkFarmers.indexWhere((f) => f.sheetRow == updatedFarmer.sheetRow);
          if (idx >= 0) _nonErdkkFarmers[idx] = updatedFarmer;
        } else {
          final idx = _erdkkFarmers.indexWhere((f) => f.sheetRow == updatedFarmer.sheetRow);
          if (idx >= 0) _erdkkFarmers[idx] = updatedFarmer;
        }
        await _saveFarmersToFile();
        await _loadKloterSeed();
        AuthService().refreshCurrentFarmer();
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
        // Sinkron ulang dari sheet agar nomor baris seluruh Non-eRDKK terbaru akurat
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
  // PENCARIAN & STATISTIK (IDENTIK DENGAN WEB APP)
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

    int totalSakUrea = 0;
    int totalSakNpk = 0;
    int totalSakOrganik = 0;

    for (final f in _erdkkFarmers) {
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
      'persen': persen,
      'sakUrea': totalSakUrea,
      'sakNpk': totalSakNpk,
      'sakOrganik': totalSakOrganik,
      'totalSak': totalSakUrea + totalSakNpk + totalSakOrganik,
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
