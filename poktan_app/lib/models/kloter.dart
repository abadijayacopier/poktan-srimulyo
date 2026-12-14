import 'farmer.dart';

class KloterGroup {
  final int nomor;
  final String nama;
  final String tanggal;
  final String lokasi;
  final String status;
  final String pemberiKuasa;
  final String penerimaKuasa;
  final List<Farmer> members;
  final int rekapUreaKg;
  final int rekapNpkKg;
  final int rekapOrganikKg;

  KloterGroup({
    required this.nomor,
    required this.nama,
    required this.tanggal,
    required this.lokasi,
    required this.status,
    this.pemberiKuasa = '-',
    this.penerimaKuasa = 'SUPRIYANTO',
    required this.members,
    this.rekapUreaKg = 0,
    this.rekapNpkKg = 0,
    this.rekapOrganikKg = 0,
  });

  int get totalPetani => members.length;
  int get totalSudahAmbil => members.where((m) => m.isSudahAmbil).length;
  int get totalBelumAmbil => totalPetani - totalSudahAmbil;
  double get persentase => totalPetani == 0 ? 0.0 : (totalSudahAmbil / totalPetani);
  bool get isKosong => members.isEmpty;

  int get totalUreaKg => rekapUreaKg > 0 ? rekapUreaKg : members.fold(0, (s, m) => s + m.ureaKgInt);
  int get totalNpkKg => rekapNpkKg > 0 ? rekapNpkKg : members.fold(0, (s, m) => s + m.npkKgInt);
  int get totalOrganikKg => rekapOrganikKg > 0 ? rekapOrganikKg : members.fold(0, (s, m) => s + m.organikKgInt);
  int get totalKg => totalUreaKg + totalNpkKg + totalOrganikKg;

  int get totalUreaSak => members.fold(0, (s, m) => s + m.ureaSakInt);
  int get totalNpkSak => members.fold(0, (s, m) => s + m.npkSakInt);
  int get totalOrganikSak => members.fold(0, (s, m) => s + m.organikSakInt);
  int get totalSak => totalUreaSak + totalNpkSak + totalOrganikSak;
}

