class Farmer {
  /// Opsi status resmi e-RDKK (persis aplikasi web index.html)
  static const List<String> statusOptionsErdkk = [
    'SUDAH AMBIL',
    'BELUM AMBIL',
    'SETOR KTP',
    'BELUM SETOR KTP',
    'FOTO DI KIOS',
    'SURAT KUASA',
    'SUDAH BAYAR',
  ];

  /// Opsi status resmi Non-eRDKK (persis aplikasi web index.html)
  static const List<String> statusOptionsNonErdkk = [
    'SUDAH AMBIL',
    'BELUM AMBIL',
    'SUDAH MASUK USULAN',
    'PENGAJUAN DATA BARU',
    'BELUM USULAN',
    'SETOR KTP',
    'SUDAH BAYAR',
  ];

  final int sheetRow; // Baris asli di Google Sheet "ALOKASI PEMBAGIAN" (mulai baris 2)
  final bool isNonErdkk; // True jika berada di bawah bagian "TIDAK MASUK ERDKK"

  final String no;
  final String nik;
  final String nama;
  final String lahan; // Kolom D: Luas Alokasi ERDKK (atau Blok Sawah untuk Non-eRDKK)
  final String revisi; // Kolom E: Revisi Lahan Asli (atau Luas Lahan Asli untuk Non-eRDKK)
  final String status; // Kolom F: Status (bisa gabungan koma, misal: "SUDAH AMBIL, SETOR KTP")
  final String urea; // Kolom G: Urea (kg)
  final String npk; // Kolom H: NPK Phonska (kg)
  final String organik; // Kolom I: Organik (kg)
  final String ureaSak; // Kolom J: Sak Urea
  final String npkSak; // Kolom K: Sak NPK
  final String organikSak; // Kolom L: Sak Organik
  final String uang; // Kolom M: Jumlah Uang / Pembayaran sesuai sheet
  final String ket; // Kolom N: Keterangan / Catatan Kios

  // Biodata tambahan dari sheet "ALOKASI ERDKK"
  final String tempatLahir;
  final String tanggalLahir;
  final String ibuKandung;
  final String alamat;
  final String lahanErdkk; // Luas lahan dari Kolom H sheet ALOKASI ERDKK

  Farmer({
    this.sheetRow = 0,
    this.isNonErdkk = false,
    required this.no,
    required this.nik,
    required this.nama,
    required this.lahan,
    this.revisi = '',
    required this.status,
    required this.urea,
    required this.npk,
    required this.organik,
    required this.ureaSak,
    required this.npkSak,
    required this.organikSak,
    this.uang = '',
    this.ket = '',
    this.tempatLahir = '',
    this.tanggalLahir = '',
    this.ibuKandung = '',
    this.alamat = '',
    this.lahanErdkk = '',
  });

  factory Farmer.fromJson(Map<String, dynamic> json) {
    return Farmer(
      sheetRow: json['sheetRow'] is int
          ? json['sheetRow'] as int
          : int.tryParse(json['sheetRow']?.toString() ?? '0') ?? 0,
      isNonErdkk: json['isNonErdkk'] == true,
      no: json['no']?.toString() ?? '',
      nik: json['nik']?.toString().replaceAll("'", '').trim() ?? '',
      nama: json['nama']?.toString().toUpperCase().trim() ?? '',
      lahan: json['lahan']?.toString().trim() ?? '',
      revisi: json['revisi']?.toString().trim() ?? '',
      status: json['status']?.toString().trim() ?? '',
      urea: json['urea']?.toString().trim() ?? '0',
      npk: json['npk']?.toString().trim() ?? '0',
      organik: json['organik']?.toString().trim() ?? '0',
      ureaSak: json['urea_sak']?.toString().trim() ?? json['ureaSak']?.toString().trim() ?? '',
      npkSak: json['npk_sak']?.toString().trim() ?? json['npkSak']?.toString().trim() ?? '',
      organikSak: json['organik_sak']?.toString().trim() ?? json['organikSak']?.toString().trim() ?? '',
      uang: json['uang']?.toString().trim() ?? '',
      ket: json['ket']?.toString().trim() ?? '',
      tempatLahir: json['tempatLahir']?.toString().trim() ?? '',
      tanggalLahir: json['tanggalLahir']?.toString().trim() ?? '',
      ibuKandung: json['ibuKandung']?.toString().trim() ?? '',
      alamat: json['alamat']?.toString().trim() ?? '',
      lahanErdkk: json['lahanErdkk']?.toString().trim() ?? '',
    );
  }

  Farmer copyWith({
    int? sheetRow,
    bool? isNonErdkk,
    String? no,
    String? nik,
    String? nama,
    String? lahan,
    String? revisi,
    String? status,
    String? urea,
    String? npk,
    String? organik,
    String? ureaSak,
    String? npkSak,
    String? organikSak,
    String? uang,
    String? ket,
    String? tempatLahir,
    String? tanggalLahir,
    String? ibuKandung,
    String? alamat,
    String? lahanErdkk,
  }) {
    return Farmer(
      sheetRow: sheetRow ?? this.sheetRow,
      isNonErdkk: isNonErdkk ?? this.isNonErdkk,
      no: no ?? this.no,
      nik: nik ?? this.nik,
      nama: nama ?? this.nama,
      lahan: lahan ?? this.lahan,
      revisi: revisi ?? this.revisi,
      status: status ?? this.status,
      urea: urea ?? this.urea,
      npk: npk ?? this.npk,
      organik: organik ?? this.organik,
      ureaSak: ureaSak ?? this.ureaSak,
      npkSak: npkSak ?? this.npkSak,
      organikSak: organikSak ?? this.organikSak,
      uang: uang ?? this.uang,
      ket: ket ?? this.ket,
      tempatLahir: tempatLahir ?? this.tempatLahir,
      tanggalLahir: tanggalLahir ?? this.tanggalLahir,
      ibuKandung: ibuKandung ?? this.ibuKandung,
      alamat: alamat ?? this.alamat,
      lahanErdkk: lahanErdkk ?? this.lahanErdkk,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sheetRow': sheetRow,
      'isNonErdkk': isNonErdkk,
      'no': no,
      'nik': nik,
      'nama': nama,
      'lahan': lahan,
      'revisi': revisi,
      'status': status,
      'urea': urea,
      'npk': npk,
      'organik': organik,
      'urea_sak': ureaSak,
      'npk_sak': npkSak,
      'organik_sak': organikSak,
      'uang': uang,
      'ket': ket,
      'tempatLahir': tempatLahir,
      'tanggalLahir': tanggalLahir,
      'ibuKandung': ibuKandung,
      'alamat': alamat,
      'lahanErdkk': lahanErdkk,
    };
  }

  /// Konversi ke 14 kolom array A:N sesuai format saveAlokasi / addAlokasi di Code.gs
  List<String> toSheetValues() {
    return [
      no,
      nik,
      nama,
      lahan,
      revisi,
      status,
      urea,
      npk,
      organik,
      ureaSak,
      npkSak,
      organikSak,
      uang,
      ket,
    ];
  }

  /// Pecah status gabungan koma menjadi list tag (persis alStatusList di index.html)
  List<String> get statusTags {
    return status
        .split(RegExp(r'[,;|]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String get _s5 => status.toUpperCase();
  String get _s13 => ket.toUpperCase();
  String get _combined => '$_s5 $_s13';

  bool get isSudahAmbil =>
      _s5.contains('SUDAH AMBIL') || _s13.contains('SDH AMBIL') || _s13.contains('SUDAH AMBIL');

  bool get isBelumAmbil => !isSudahAmbil;

  bool get hasBelumSetorKtp => _combined.contains('BELUM SETOR KTP');

  bool get hasSetorKtp => _combined.contains('SETOR KTP') && !hasBelumSetorKtp;

  bool get hasSuratKuasa => _combined.contains('SURAT KUASA');

  bool get hasFotoDiKios => _combined.contains('FOTO');

  bool get hasSudahBayar => _combined.contains('SUDAH BAYAR');

  /// Filter status lengkap persis matchStatusFilter di aplikasi web index.html
  bool matchesStatusFilter(String filterKey) {
    final target = filterKey.trim().toUpperCase();
    if (target.isEmpty || target == 'SEMUA') return true;
    if (target == 'SUDAH' || target == 'SUDAH AMBIL') return isSudahAmbil;
    if (target == 'BELUM' || target == 'BELUM AMBIL') {
      if (isSudahAmbil) return false;
      return _s5.contains('BELUM AMBIL') || _s13.contains('BELUM AMBIL') || isNonErdkk;
    }
    if (target == 'KTP' || target == 'SETOR KTP') return hasSetorKtp;
    if (target == 'BELUM SETOR KTP') return hasBelumSetorKtp;
    if (target == 'SURAT KUASA') return hasSuratKuasa;
    if (target == 'FOTO DI KIOS') return hasFotoDiKios;
    if (target == 'SUDAH BAYAR') return hasSudahBayar;
    if (target == 'SUDAH MASUK USULAN') {
      return _combined.contains('SUDAH MASUK USULAN') || _combined.contains('MASUK USULAN');
    }
    if (target == 'PENGAJUAN DATA BARU') {
      return _combined.contains('PENGAJUAN DATA BARU') || _combined.contains('PENGAJUAN');
    }
    if (target == 'BELUM USULAN') return _combined.contains('BELUM USULAN');
    return _combined.contains(target);
  }

  /// Sensor NIK: 352003******0001
  String get maskedNik {
    if (nik.isEmpty) return '-';
    if (nik.length <= 8) return nik;
    final prefix = nik.substring(0, 6);
    final suffix = nik.substring(nik.length - 4);
    return '$prefix******$suffix';
  }

  int get ureaSakInt => int.tryParse(ureaSak.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  int get npkSakInt => int.tryParse(npkSak.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  int get organikSakInt => int.tryParse(organikSak.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  int get totalSak => ureaSakInt + npkSakInt + organikSakInt;

  static int _parseKg(String raw) {
    final cleaned = raw.trim().replaceAll('.', '').replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), '');
    if (cleaned.isEmpty) return 0;
    return double.tryParse(cleaned)?.round() ?? 0;
  }

  int get ureaKgInt => _parseKg(urea);
  int get npkKgInt => _parseKg(npk);
  int get organikKgInt => _parseKg(organik);
  int get totalKg => ureaKgInt + npkKgInt + organikKgInt;

  /// Cek apakah nominal uang di sheet terisi (bukan kosong / strip)
  bool get hasUang {
    final cleaned = uang.trim();
    return cleaned.isNotEmpty && cleaned != '-' && cleaned != '0' && cleaned != 'Rp 0';
  }

  static double? _parseArea(String raw) {
    final clean = raw.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), '');
    if (clean.isEmpty) return null;
    final val = double.tryParse(clean);
    if (val == null || val <= 0 || val > 50) return null; // Lindungi dari angka salah input (misal nominal uang 500000 di kolom revisi)
    return val;
  }

  /// Luas lahan efektif (Ha)
  double get effectiveLahan {
    if (isNonErdkk) {
      return _parseArea(revisi) ?? _parseArea(lahan) ?? 0.0;
    }
    final colD = _parseArea(lahan);
    if (colD != null) return colD;
    final erdkk = _parseArea(lahanErdkk);
    if (erdkk != null) return erdkk;
    final colE = _parseArea(revisi);
    if (colE != null) return colE;
    return 0.0;
  }

  /// Tampilan Luas Lahan e-RDKK (prioritas Kolom D, fallback Kolom H ALOKASI ERDKK)
  String get displayLahanErdkk {
    if (lahan.trim().isNotEmpty) return lahan.trim();
    if (lahanErdkk.trim().isNotEmpty) return lahanErdkk.trim();
    return '-';
  }

  /// Tampilan Alamat lengkap
  String get displayAlamat {
    if (alamat.trim().isEmpty) return 'Desa Kediren, Kec. Lembeyan';
    if (alamat.toLowerCase().contains('kediren') || alamat.toLowerCase().contains('lembeyan')) {
      return alamat.trim();
    }
    return '${alamat.trim()}, Ds. Kediren';
  }
}
