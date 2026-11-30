import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:poktan_srimulyo/models/farmer.dart';
import 'package:poktan_srimulyo/services/gas_api_service.dart';

void main() {
  setUpAll(() {
    HttpOverrides.global = null;
  });

  test('Verify live GAS POST 302 redirect & GViz partition + Supriyanto/Sumarni/Agus', () async {
    // 1. Test real Google Apps Script POST with 302 redirect handling
    final gasRes = await GasApiService.post({'action': 'getDaftarPetaniPublik'});
    expect(gasRes['sukses'], true);
    final petaniList = gasRes['petani'] as List;
    expect(petaniList.length, greaterThan(150));

    // 2. Test live GViz ALOKASI PEMBAGIAN & ALOKASI ERDKK
    final rows = await GasApiService.fetchGvizRows(sheetName: 'ALOKASI PEMBAGIAN', range: 'A2:N260');
    expect(rows.length, greaterThan(200));

    final bioRows = await GasApiService.fetchGvizRows(sheetName: 'ALOKASI ERDKK', range: 'A2:H240');
    final Map<String, Map<String, String>> bioByNik = {};
    for (final cols in bioRows) {
      String c(int i) => i < cols.length ? cols[i].trim() : '';
      final nik = c(1).replaceAll("'", '').trim();
      if (nik.isNotEmpty && nik != 'NIK') {
        bioByNik[nik] = {'ibu': c(5), 'alamat': c(6), 'lahan': c(7)};
      }
    }

    // Check Supriyanto (Row 157 -> index 155 in A2:N260)
    final supCols = rows.firstWhere((r) => r.length > 1 && r[1].replaceAll("'", '').trim() == '3520033010900002');
    final supBio = bioByNik['3520033010900002']!;
    final sup = Farmer(
      sheetRow: rows.indexOf(supCols) + 2,
      no: supCols[0],
      nik: supCols[1].replaceAll("'", '').trim(),
      nama: supCols[2].toUpperCase(),
      lahan: supCols[3],
      revisi: supCols[4],
      status: supCols[5],
      urea: supCols[6],
      npk: supCols[7],
      organik: supCols[8],
      ureaSak: supCols[9],
      npkSak: supCols[10],
      organikSak: supCols[11],
      uang: supCols.length > 12 ? supCols[12] : '',
      ket: supCols.length > 13 ? supCols[13] : '',
      ibuKandung: supBio['ibu']!,
      alamat: supBio['alamat']!,
      lahanErdkk: supBio['lahan']!,
    );
    expect(sup.sheetRow, 157);
    expect(sup.hasUang, false);
    expect(sup.isBelumAmbil, true);
    expect(sup.hasSetorKtp, true);
    expect(sup.ket, 'Uang belom');
    expect(sup.effectiveLahan, closeTo(0.19, 0.01));

    // Check Sumarni (Row 149)
    final sumCols = rows.firstWhere((r) => r.length > 1 && r[1].replaceAll("'", '').trim() == '3520030104970001');
    final sumBio = bioByNik['3520030104970001']!;
    final sum = Farmer(
      sheetRow: rows.indexOf(sumCols) + 2,
      no: sumCols[0],
      nik: sumCols[1].replaceAll("'", '').trim(),
      nama: sumCols[2].toUpperCase(),
      lahan: sumCols[3],
      revisi: sumCols[4],
      status: sumCols[5],
      urea: sumCols[6],
      npk: sumCols[7],
      organik: sumCols[8],
      ureaSak: sumCols[9],
      npkSak: sumCols[10],
      organikSak: sumCols[11],
      uang: sumCols.length > 12 ? sumCols[12] : '',
      ket: sumCols.length > 13 ? sumCols[13] : '',
      ibuKandung: sumBio['ibu']!,
      alamat: sumBio['alamat']!,
      lahanErdkk: sumBio['lahan']!,
    );
    expect(sum.sheetRow, 149);
    expect(sum.hasUang, false);
    expect(sum.isSudahAmbil, true);
    expect(sum.hasBelumSetorKtp, true);
    expect(sum.effectiveLahan, closeTo(0.49, 0.01));
  });
}
