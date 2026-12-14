class BukuKasEntry {
  final int urut;
  final int sheetRow;
  final String tanggal;
  final String noBukti;
  final String uraian;
  final String kategori;
  final int pemasukan;
  final int pengeluaran;
  final int saldoBerjalan;
  final String keterangan;
  final bool isModalAwal;
  final bool isAuto;

  const BukuKasEntry({
    required this.urut,
    this.sheetRow = 0,
    required this.tanggal,
    required this.noBukti,
    required this.uraian,
    required this.kategori,
    required this.pemasukan,
    required this.pengeluaran,
    required this.saldoBerjalan,
    required this.keterangan,
    this.isModalAwal = false,
    this.isAuto = false,
  });

  bool get isPemasukan => pemasukan > 0;
  bool get isPengeluaran => pengeluaran > 0;
  bool get isEditableManual => !isModalAwal && !isAuto && sheetRow >= 16 && sheetRow <= 111;

  Map<String, dynamic> toJson() => {
        'urut': urut,
        'sheetRow': sheetRow,
        'tanggal': tanggal,
        'noBukti': noBukti,
        'uraian': uraian,
        'kategori': kategori,
        'pemasukan': pemasukan,
        'pengeluaran': pengeluaran,
        'saldoBerjalan': saldoBerjalan,
        'keterangan': keterangan,
        'isModalAwal': isModalAwal,
        'isAuto': isAuto,
      };

  factory BukuKasEntry.fromJson(Map<String, dynamic> j) => BukuKasEntry(
        urut: int.tryParse(j['urut']?.toString() ?? '0') ?? 0,
        sheetRow: int.tryParse((j['sheetRow'] ?? j['row'])?.toString() ?? '0') ?? 0,
        tanggal: j['tanggal']?.toString() ?? '',
        noBukti: j['noBukti']?.toString() ?? '',
        uraian: j['uraian']?.toString() ?? '',
        kategori: j['kategori']?.toString() ?? '',
        pemasukan: int.tryParse(j['pemasukan']?.toString() ?? '0') ?? 0,
        pengeluaran: int.tryParse(j['pengeluaran']?.toString() ?? '0') ?? 0,
        saldoBerjalan: int.tryParse(j['saldoBerjalan']?.toString() ?? '0') ?? 0,
        keterangan: j['keterangan']?.toString() ?? '',
        isModalAwal: j['isModalAwal'] == true,
        isAuto: j['isAuto'] == true,
      );
}

class BukuKasCategoryRecap {
  final String kategori;
  final int jumlahTransaksi;
  final int totalPemasukan;
  final int totalPengeluaran;

  const BukuKasCategoryRecap({
    required this.kategori,
    required this.jumlahTransaksi,
    required this.totalPemasukan,
    required this.totalPengeluaran,
  });

  int get netto => totalPemasukan - totalPengeluaran;
}

class BukuKasData {
  static const List<String> defaultCategories = [
    'Modal Awal Pupuk / Kas Poktan',
    'Setoran Pupuk Petani',
    'Setoran Kios / DP Pupuk',
    'Bongkar Muat & Transport',
    'Operasional & ATK / Fotokopi',
    'Materai & Administrasi Kuasa',
    'Rapat & Konsumsi',
    'Perawatan Gudang / Irigasi',
    'Kas Masuk Lainnya',
    'Pengeluaran Lainnya',
  ];

  static List<String> get manualCategories =>
      defaultCategories.where((c) => c != 'Modal Awal Pupuk / Kas Poktan').toList();

  final List<BukuKasEntry> entries;
  final bool isLive;
  final String sourceLabel;

  const BukuKasData({
    required this.entries,
    this.isLive = false,
    this.sourceLabel = 'Sheet BUKU_KAS_UMUM',
  });

  factory BukuKasData.empty() => const BukuKasData(
        entries: [],
        isLive: false,
        sourceLabel: 'Ketuk Sinkron untuk memuat BUKU_KAS_UMUM',
      );

  BukuKasEntry? get modalAwalEntry {
    for (final e in entries) {
      if (e.isModalAwal) return e;
    }
    return null;
  }

  int get modalAwal => modalAwalEntry?.pemasukan ?? 0;
  int get totalPemasukan => entries.fold(0, (s, e) => s + e.pemasukan);
  int get totalPengeluaran => entries.fold(0, (s, e) => s + e.pengeluaran);
  int get saldoAkhir => totalPemasukan - totalPengeluaran;
  bool get isSurplus => saldoAkhir >= 0;

  List<String> get allCategories {
    final set = <String>{...defaultCategories};
    for (final e in entries) {
      if (e.kategori.trim().isNotEmpty) set.add(e.kategori.trim());
    }
    return set.toList();
  }

  List<BukuKasCategoryRecap> get categoryRecaps {
    return allCategories.map((cat) {
      final list = entries.where((e) => e.kategori.trim().toUpperCase() == cat.toUpperCase()).toList();
      final m = list.fold<int>(0, (s, e) => s + e.pemasukan);
      final k = list.fold<int>(0, (s, e) => s + e.pengeluaran);
      return BukuKasCategoryRecap(
        kategori: cat,
        jumlahTransaksi: list.length,
        totalPemasukan: m,
        totalPengeluaran: k,
      );
    }).toList();
  }

  Map<String, dynamic> toJson() => {
        'entries': entries.map((e) => e.toJson()).toList(),
        'isLive': isLive,
        'sourceLabel': sourceLabel,
      };

  factory BukuKasData.fromJson(Map<String, dynamic> j) => BukuKasData(
        entries: (j['entries'] as List? ?? [])
            .map((e) => BukuKasEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
        isLive: j['isLive'] == true,
        sourceLabel: j['sourceLabel']?.toString() ?? 'Cache BUKU_KAS_UMUM',
      );
}
