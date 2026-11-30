/// Model Real-Time Drop Pengiriman Pupuk dari Kios ke Gudang Poktan & Keuangan DP Kios
/// Disinkronkan langsung dari sheet REKAP_KLOTER_CETAK (Bagian II: Status Drop & DP Kios)
class DropGudangItem {
  final String jenis;
  final String shortJenis;
  final int kemasanKg;
  final int alokasiSak;
  final int terkirimSak;
  final int sisaSak;
  final String statusDrop;
  final int harga;
  final int totalTagihan;

  const DropGudangItem({
    required this.jenis,
    required this.shortJenis,
    required this.kemasanKg,
    required this.alokasiSak,
    required this.terkirimSak,
    required this.sisaSak,
    required this.statusDrop,
    required this.harga,
    required this.totalTagihan,
  });

  double get persenTerkirim => alokasiSak > 0 ? (terkirimSak / alokasiSak) * 100.0 : 0.0;
  int get nilaiBelumKirim => sisaSak * harga;

  Map<String, dynamic> toJson() => {
        'jenis': jenis,
        'shortJenis': shortJenis,
        'kemasanKg': kemasanKg,
        'alokasiSak': alokasiSak,
        'terkirimSak': terkirimSak,
        'sisaSak': sisaSak,
        'statusDrop': statusDrop,
        'harga': harga,
        'totalTagihan': totalTagihan,
      };

  factory DropGudangItem.fromJson(Map<String, dynamic> j) => DropGudangItem(
        jenis: j['jenis']?.toString() ?? '',
        shortJenis: j['shortJenis']?.toString() ?? '',
        kemasanKg: int.tryParse(j['kemasanKg']?.toString() ?? '50') ?? 50,
        alokasiSak: int.tryParse(j['alokasiSak']?.toString() ?? '0') ?? 0,
        terkirimSak: int.tryParse(j['terkirimSak']?.toString() ?? '0') ?? 0,
        sisaSak: int.tryParse(j['sisaSak']?.toString() ?? '0') ?? 0,
        statusDrop: j['statusDrop']?.toString() ?? '',
        harga: int.tryParse(j['harga']?.toString() ?? '0') ?? 0,
        totalTagihan: int.tryParse(j['totalTagihan']?.toString() ?? '0') ?? 0,
      );
}

class DropGudangSummary {
  final List<DropGudangItem> items;
  final int totalAlokasiSak;
  final int totalTerkirimSak;
  final int totalSisaSak;
  final int totalTagihan;
  final int dpDisetor;
  final int sisaBayarRaw; // totalTagihan - dpDisetor (negatif = Sisa Lebih Uang / Deposit di Kios!)
  final bool isLive;
  final String sourceLabel;

  const DropGudangSummary({
    required this.items,
    required this.totalAlokasiSak,
    required this.totalTerkirimSak,
    required this.totalSisaSak,
    required this.totalTagihan,
    required this.dpDisetor,
    required this.sisaBayarRaw,
    this.isLive = false,
    this.sourceLabel = 'Cache REKAP_KLOTER_CETAK',
  });

  double get persenTerkirim => totalAlokasiSak > 0 ? (totalTerkirimSak / totalAlokasiSak) * 100.0 : 0.0;

  /// Positif jika Poktan masih kurang bayar ke kios; 0 jika sudah lunas / lebih bayar
  int get kekuranganBayar => sisaBayarRaw > 0 ? sisaBayarRaw : 0;

  /// Positif jika DP / titipan uang ke kios MELEBIHI tagihan pupuk terkirim (deposit / sisa lebih uang di kios)
  int get sisaLebihUangKios => sisaBayarRaw < 0 ? sisaBayarRaw.abs() : 0;

  bool get isLebihBayar => sisaBayarRaw < 0;
  bool get isLunas => sisaBayarRaw <= 0;

  int get nilaiBelumKirim => items.fold(0, (s, e) => s + e.nilaiBelumKirim);
  int get estimasiTagihanPenuh => items.fold(0, (s, e) => s + (e.alokasiSak * e.harga));

  /// Jika semua sisa sak (belum kirim) dikirim penuh ke gudang, berapa selisih terhadap DP saat ini
  int get estimasiSisaJikaPenuh => estimasiTagihanPenuh - dpDisetor;

  /// Nilai default sesuai snapshot terbaru sheet REKAP_KLOTER_CETAK (langsung diganti saat syncOnline!)
  factory DropGudangSummary.defaultSnapshot() {
    const items = [
      DropGudangItem(
        jenis: 'Urea Bersubsidi (50 kg)',
        shortJenis: 'Urea',
        kemasanKg: 50,
        alokasiSak: 287,
        terkirimSak: 250,
        sisaSak: 37,
        statusDrop: 'Kurang 37 Sak',
        harga: 95000,
        totalTagihan: 23750000,
      ),
      DropGudangItem(
        jenis: 'NPK Phonska (50 kg)',
        shortJenis: 'NPK Phonska',
        kemasanKg: 50,
        alokasiSak: 261,
        terkirimSak: 225,
        sisaSak: 36,
        statusDrop: 'Kurang 36 Sak',
        harga: 97000,
        totalTagihan: 21825000,
      ),
      DropGudangItem(
        jenis: 'Petroganik Organik (40 kg)',
        shortJenis: 'Organik',
        kemasanKg: 40,
        alokasiSak: 255,
        terkirimSak: 230,
        sisaSak: 25,
        statusDrop: 'Kurang 25 Sak',
        harga: 30000,
        totalTagihan: 6900000,
      ),
    ];
    return const DropGudangSummary(
      items: items,
      totalAlokasiSak: 803,
      totalTerkirimSak: 705,
      totalSisaSak: 98,
      totalTagihan: 52475000,
      dpDisetor: 54000000,
      sisaBayarRaw: -1525000,
      isLive: false,
      sourceLabel: 'Data Tersimpan · Ketuk Sinkronkan',
    );
  }

  Map<String, dynamic> toJson() => {
        'items': items.map((e) => e.toJson()).toList(),
        'totalAlokasiSak': totalAlokasiSak,
        'totalTerkirimSak': totalTerkirimSak,
        'totalSisaSak': totalSisaSak,
        'totalTagihan': totalTagihan,
        'dpDisetor': dpDisetor,
        'sisaBayarRaw': sisaBayarRaw,
        'isLive': isLive,
        'sourceLabel': sourceLabel,
      };

  factory DropGudangSummary.fromJson(Map<String, dynamic> j) => DropGudangSummary(
        items: (j['items'] as List? ?? [])
            .map((e) => DropGudangItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        totalAlokasiSak: int.tryParse(j['totalAlokasiSak']?.toString() ?? '0') ?? 0,
        totalTerkirimSak: int.tryParse(j['totalTerkirimSak']?.toString() ?? '0') ?? 0,
        totalSisaSak: int.tryParse(j['totalSisaSak']?.toString() ?? '0') ?? 0,
        totalTagihan: int.tryParse(j['totalTagihan']?.toString() ?? '0') ?? 0,
        dpDisetor: int.tryParse(j['dpDisetor']?.toString() ?? '0') ?? 0,
        sisaBayarRaw: int.tryParse(j['sisaBayarRaw']?.toString() ?? '0') ?? 0,
        isLive: j['isLive'] == true,
        sourceLabel: j['sourceLabel']?.toString() ?? 'Cache REKAP_KLOTER_CETAK',
      );
}

/// Model Real-Time Stok Sisa Pupuk Subsidi (Live Google Sheets: LAPORAN_TARGET_SISA & ALOKASI PEMBAGIAN)
class StokSisaPupukData {
  // 1. Pengajuan ke PPL (Sak)
  final int pengajuanUrea;
  final int pengajuanNpk;
  final int pengajuanOrganik;

  // 2. Pembagian Pupuk / Kuota Kios (Sak)
  final int pembagianUrea;
  final int pembagianNpk;
  final int pembagianOrganik;

  // 3. Komponen A: Target Sisa Pengajuan PPL (Pengajuan - Pembagian)
  final int sisaPplUrea;
  final int sisaPplNpk;
  final int sisaPplOrganik;

  // 4. Komponen B: Sisa Semua Pupuk Hasil Pembagian Petani
  final int sisaBagiUrea;
  final int sisaBagiNpk;
  final int sisaBagiOrganik;

  // 5. Cadangan Non-eRDKK
  final int nonErdkkUrea;
  final int nonErdkkNpk;
  final int nonErdkkOrganik;

  // 6. Total Akhir Stok Sisa Pupuk (Komponen A + Komponen B)
  final int finalSisaUrea;
  final int finalSisaNpk;
  final int finalSisaOrganik;

  final int estimasiNilaiRp;
  final bool isLive;
  final String sourceLabel;

  const StokSisaPupukData({
    required this.pengajuanUrea,
    required this.pengajuanNpk,
    required this.pengajuanOrganik,
    required this.pembagianUrea,
    required this.pembagianNpk,
    required this.pembagianOrganik,
    required this.sisaPplUrea,
    required this.sisaPplNpk,
    required this.sisaPplOrganik,
    required this.sisaBagiUrea,
    required this.sisaBagiNpk,
    required this.sisaBagiOrganik,
    required this.nonErdkkUrea,
    required this.nonErdkkNpk,
    required this.nonErdkkOrganik,
    required this.finalSisaUrea,
    required this.finalSisaNpk,
    required this.finalSisaOrganik,
    this.estimasiNilaiRp = 6045825,
    this.isLive = false,
    this.sourceLabel = 'Cache LAPORAN_TARGET_SISA',
  });

  int get totalPengajuanSak => pengajuanUrea + pengajuanNpk + pengajuanOrganik;
  int get totalPembagianSak => pembagianUrea + pembagianNpk + pembagianOrganik;
  int get totalSisaPplSak => sisaPplUrea + sisaPplNpk + sisaPplOrganik;
  int get totalSisaBagiSak => sisaBagiUrea + sisaBagiNpk + sisaBagiOrganik;
  int get totalNonErdkkSak => nonErdkkUrea + nonErdkkNpk + nonErdkkOrganik;
  int get totalFinalSisaSak => finalSisaUrea + finalSisaNpk + finalSisaOrganik;

  int get finalSisaUreaKg => finalSisaUrea * 50;
  int get finalSisaNpkKg => finalSisaNpk * 50;
  int get finalSisaOrganikKg => finalSisaOrganik * 40;
  int get totalFinalSisaKg => finalSisaUreaKg + finalSisaNpkKg + finalSisaOrganikKg;

  /// Nilai default sesuai snapshot terbaru sheet LAPORAN_TARGET_SISA & ALOKASI PEMBAGIAN
  factory StokSisaPupukData.defaultSnapshot() {
    return const StokSisaPupukData(
      pengajuanUrea: 287,
      pengajuanNpk: 261,
      pengajuanOrganik: 255,
      pembagianUrea: 270,
      pembagianNpk: 253,
      pembagianOrganik: 250,
      sisaPplUrea: 17,
      sisaPplNpk: 8,
      sisaPplOrganik: 5,
      sisaBagiUrea: 6,
      sisaBagiNpk: 19,
      sisaBagiOrganik: 16,
      nonErdkkUrea: 15,
      nonErdkkNpk: 10,
      nonErdkkOrganik: 11,
      finalSisaUrea: 23,
      finalSisaNpk: 27,
      finalSisaOrganik: 21,
      estimasiNilaiRp: 6045825,
      isLive: false,
      sourceLabel: 'Data Tersimpan · Ketuk Sinkronkan',
    );
  }

  Map<String, dynamic> toJson() => {
        'pengajuanUrea': pengajuanUrea,
        'pengajuanNpk': pengajuanNpk,
        'pengajuanOrganik': pengajuanOrganik,
        'pembagianUrea': pembagianUrea,
        'pembagianNpk': pembagianNpk,
        'pembagianOrganik': pembagianOrganik,
        'sisaPplUrea': sisaPplUrea,
        'sisaPplNpk': sisaPplNpk,
        'sisaPplOrganik': sisaPplOrganik,
        'sisaBagiUrea': sisaBagiUrea,
        'sisaBagiNpk': sisaBagiNpk,
        'sisaBagiOrganik': sisaBagiOrganik,
        'nonErdkkUrea': nonErdkkUrea,
        'nonErdkkNpk': nonErdkkNpk,
        'nonErdkkOrganik': nonErdkkOrganik,
        'finalSisaUrea': finalSisaUrea,
        'finalSisaNpk': finalSisaNpk,
        'finalSisaOrganik': finalSisaOrganik,
        'estimasiNilaiRp': estimasiNilaiRp,
        'isLive': isLive,
        'sourceLabel': sourceLabel,
      };

  factory StokSisaPupukData.fromJson(Map<String, dynamic> j) => StokSisaPupukData(
        pengajuanUrea: int.tryParse(j['pengajuanUrea']?.toString() ?? '0') ?? 0,
        pengajuanNpk: int.tryParse(j['pengajuanNpk']?.toString() ?? '0') ?? 0,
        pengajuanOrganik: int.tryParse(j['pengajuanOrganik']?.toString() ?? '0') ?? 0,
        pembagianUrea: int.tryParse(j['pembagianUrea']?.toString() ?? '0') ?? 0,
        pembagianNpk: int.tryParse(j['pembagianNpk']?.toString() ?? '0') ?? 0,
        pembagianOrganik: int.tryParse(j['pembagianOrganik']?.toString() ?? '0') ?? 0,
        sisaPplUrea: int.tryParse(j['sisaPplUrea']?.toString() ?? '0') ?? 0,
        sisaPplNpk: int.tryParse(j['sisaPplNpk']?.toString() ?? '0') ?? 0,
        sisaPplOrganik: int.tryParse(j['sisaPplOrganik']?.toString() ?? '0') ?? 0,
        sisaBagiUrea: int.tryParse(j['sisaBagiUrea']?.toString() ?? '0') ?? 0,
        sisaBagiNpk: int.tryParse(j['sisaBagiNpk']?.toString() ?? '0') ?? 0,
        sisaBagiOrganik: int.tryParse(j['sisaBagiOrganik']?.toString() ?? '0') ?? 0,
        nonErdkkUrea: int.tryParse(j['nonErdkkUrea']?.toString() ?? '0') ?? 0,
        nonErdkkNpk: int.tryParse(j['nonErdkkNpk']?.toString() ?? '0') ?? 0,
        nonErdkkOrganik: int.tryParse(j['nonErdkkOrganik']?.toString() ?? '0') ?? 0,
        finalSisaUrea: int.tryParse(j['finalSisaUrea']?.toString() ?? '0') ?? 0,
        finalSisaNpk: int.tryParse(j['finalSisaNpk']?.toString() ?? '0') ?? 0,
        finalSisaOrganik: int.tryParse(j['finalSisaOrganik']?.toString() ?? '0') ?? 0,
        estimasiNilaiRp: int.tryParse(j['estimasiNilaiRp']?.toString() ?? '0') ?? 0,
        isLive: j['isLive'] == true,
        sourceLabel: j['sourceLabel']?.toString() ?? 'Cache LAPORAN_TARGET_SISA',
      );
}
