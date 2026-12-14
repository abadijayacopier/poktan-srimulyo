/**
 * ============================================================================
 * BACKEND GOOGLE APPS SCRIPT - POKTAN "SRI MULYO"
 * Autentikasi server-side + role admin/read-only.
 * ============================================================================
 */

const SESSION_TTL_SECONDS = 21600; // 6 jam

function doGet(e) {
  const action = (e && e.parameter && e.parameter.action) ? String(e.parameter.action) : '';
  if (action === 'getData' || action === 'tambahKloter' || (e && e.parameter && e.parameter.format === 'json')) {
    return createJsonResponse({ sukses: false, pesan: 'Akses API wajib melalui sesi login.' });
  }
  try {
    return HtmlService.createTemplateFromFile('Index')
      .evaluate()
      .setTitle('Dashboard RDKK MT3 2026 - POKTAN SRI MULYO')
      .addMetaTag('viewport', 'width=device-width, initial-scale=1')
      .setXFrameOptionsMode(HtmlService.XFrameOptionsMode.ALLOWALL);
  } catch (err) {
    return createJsonResponse({ sukses: false, pesan: 'Dashboard tersedia melalui portal Vercel.' });
  }
}

function doPost(e) {
  try {
    const payload = JSON.parse((e && e.postData && e.postData.contents) || '{}');
    const action = String(payload.action || '');

    if (action === 'login') {
      return createJsonResponse(loginUser_(payload.username, payload.password));
    }

    if (action === 'validateSession') {
      const role = getSessionRole_(payload.token);
      return createJsonResponse(role
        ? { sukses: true, role: role }
        : { sukses: false, pesan: 'Sesi login sudah berakhir.' });
    }

    if (action === 'logout') {
      if (payload.token) CacheService.getScriptCache().remove('poktan_session_' + payload.token);
      return createJsonResponse({ sukses: true });
    }

    // Aksi Publik (Akses Terbuka untuk Petani Tanpa Perlu Login)
    if (action === 'getDaftarPetaniPublik') {
      return createJsonResponse(getDaftarPetaniPublik_());
    }

    if (action === 'simpanRencanaTani') {
      return createJsonResponse(simpanRencanaTani_(payload));
    }

    if (action === 'getRencanaTani') {
      return createJsonResponse(getRencanaTani_());
    }

    if (action === 'getKuasaPenggarapPublik') {
      return createJsonResponse(getKuasaPenggarap_());
    }

    const role = getSessionRole_(payload.token);
    if (!role) return createJsonResponse({ sukses: false, pesan: 'Sesi login tidak valid atau sudah berakhir. Silakan login kembali.' });

    if (action === 'getKuasaPenggarap') {
      return createJsonResponse(getKuasaPenggarap_());
    }
    if (action === 'saveKuasaPenggarap') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator dapat mengubah data kuasa penggarap.' });
      return createJsonResponse(saveKuasaPenggarap_(payload.row, payload.values));
    }
    if (action === 'addKuasaPenggarap') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator dapat menambah data kuasa penggarap.' });
      return createJsonResponse(addKuasaPenggarap_(payload));
    }

    if (action === 'getData') {
      return createJsonResponse({ sukses: true, role: role, data: getDashboardData() });
    }

    if (action === 'getAlokasi') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Halaman Alokasi khusus administrator.' });
      return createJsonResponse(getAlokasiPembagian_());
    }
    if (action === 'saveAlokasi') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator dapat mengubah alokasi.' });
      return createJsonResponse(saveAlokasiPembagian_(payload.row, payload.values));
    }
    if (action === 'addAlokasi') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator dapat menambah alokasi.' });
      return createJsonResponse(addAlokasi(payload));
    }

    if (action === 'tambahKloter') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator yang dapat mengubah data.' });
      return createJsonResponse(tambahPetaniKeKloter(payload.nik, payload.kloterTujuan));
    }

    // CRUD BUKU KAS UMUM (Sheet: BUKU_KAS_UMUM)
    if (action === 'getBukuKas') {
      return createJsonResponse(getBukuKas_());
    }
    if (action === 'saveModalAwal') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator dapat mengubah Modal Awal.' });
      return createJsonResponse(saveModalAwal_(payload));
    }
    if (action === 'addBukuKas') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator dapat menambah transaksi Buku Kas.' });
      return createJsonResponse(addBukuKas_(payload));
    }
    if (action === 'updateBukuKas') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator dapat mengubah transaksi Buku Kas.' });
      return createJsonResponse(updateBukuKas_(payload));
    }
    if (action === 'deleteBukuKas') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Hanya administrator dapat menghapus transaksi Buku Kas.' });
      return createJsonResponse(deleteBukuKas_(payload));
    }

    if (action === 'getLogs') {
      if (role !== 'admin') return createJsonResponse({ sukses: false, pesan: 'Akses ditolak. Log sistem hanya untuk administrator.' });
      return createJsonResponse(getSystemLogs_());
    }

    if (action === 'recordLog') {
      const logData = payload.logData || {};
      const username = payload.username || (role ? (role === 'admin' ? 'admin' : 'giarno') : 'Pengunjung');
      logToSheet_(
        logData.aktivitas,
        logData.detail,
        logData.ip,
        logData.lokasi,
        logData.perangkat,
        logData.status,
        username,
        role || '-'
      );
      return createJsonResponse({ sukses: true });
    }

    return createJsonResponse({ sukses: false, pesan: 'Action tidak dikenali.' });
  } catch (err) {
    return createJsonResponse({ sukses: false, pesan: err.message || String(err) });
  }
}

function createJsonResponse(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

// ========================================================
// FUNGSI TAMBAH PETANI NON-eRDKK (DI BAWAH TRI WAHYUNI)
// ========================================================
function addAlokasi(payload) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName("ALOKASI PEMBAGIAN");
    if (!sheet) throw new Error("Tab 'ALOKASI PEMBAGIAN' tidak ditemukan.");
    const values = payload.values || [];
    if (!Array.isArray(values) || values.length !== 14) throw new Error('Format data harus 14 kolom.');

    // Cari posisi baris nama "TRI WAHYUNI" di Kolom C
    const lastRow = Math.max(sheet.getLastRow(), 240);
    const colC = sheet.getRange(1, 3, lastRow, 1).getValues();
    let triWahyuniRow = -1;
    for (let i = 0; i < colC.length; i++) {
      const val = String(colC[i][0] || "").toUpperCase().trim();
      if (val.includes("TRI WAHYUNI")) {
        triWahyuniRow = i + 1;
        break;
      }
    }

    // Jika tidak terdeteksi, gunakan baris 215/223
    if (triWahyuniRow === -1) {
      triWahyuniRow = 215;
    }

    const insertRowIndex = triWahyuniRow + 1;

    // Sisipkan baris baru tepat di bawah TRI WAHYUNI
    sheet.insertRowAfter(triWahyuniRow);

    // Pastikan NIK disimpan sebagai teks dengan petik awal jika ada
    const safe = values.map((v, i) => i === 1 ? (v ? "'" + String(v).trim() : '') : (v == null ? '' : v));

    // Tulis data input petani baru ke baris yang baru disisipkan
    const targetRange = sheet.getRange(insertRowIndex, 1, 1, 14);
    targetRange.setValues([safe]);
    SpreadsheetApp.flush();

    return {
      sukses: true,
      pesan: "Data petani Non-eRDKK berhasil disisipkan tepat di bawah TRI WAHYUNI",
      insertedRow: insertRowIndex
    };
  } finally {
    lock.releaseLock();
  }
}

/**
 * Jalankan SATU KALI dari Apps Script editor jika perlu reset login.
 */
function setupLoginCredentials() {
  const ui = SpreadsheetApp.getUi();
  const adminPrompt = ui.prompt('Setup akun administrator', 'Masukkan password untuk username admin:', ui.ButtonSet.OK_CANCEL);
  if (adminPrompt.getSelectedButton() !== ui.Button.OK) return;
  const adminPassword = adminPrompt.getResponseText();
  if (!adminPassword || adminPassword.length < 8) throw new Error('Password admin minimal 8 karakter.');

  const readPrompt = ui.prompt('Setup akun read-only', 'Masukkan password untuk username giarno:', ui.ButtonSet.OK_CANCEL);
  if (readPrompt.getSelectedButton() !== ui.Button.OK) return;
  const readPassword = readPrompt.getResponseText();
  if (!readPassword || readPassword.length < 8) throw new Error('Password giarno minimal 8 karakter.');

  const props = PropertiesService.getScriptProperties();
  savePasswordHash_(props, 'ADMIN', adminPassword);
  savePasswordHash_(props, 'GIARNO', readPassword);
  CacheService.getScriptCache().removeAll(['poktan_login_fail_admin', 'poktan_login_fail_giarno']);
  ui.alert('Berhasil', 'Hash password admin dan giarno sudah tersimpan. Silakan deploy ulang Web App.', ui.ButtonSet.OK);
}

function savePasswordHash_(props, key, password) {
  const salt = Utilities.getUuid() + Utilities.getUuid();
  const digest = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, salt + ':' + password, Utilities.Charset.UTF_8);
  props.setProperties({
    ['POKTAN_' + key + '_SALT']: salt,
    ['POKTAN_' + key + '_HASH']: Utilities.base64Encode(digest)
  }, false);
}

function loginUser_(username, password) {
  const user = String(username || '').trim().toLowerCase();
  const normalizedUser = user === 'supriyanto' ? 'admin' : user;
  const pass = String(password || '');
  const config = {
    admin: { key: 'ADMIN', role: 'admin' },
    giarno: { key: 'GIARNO', role: 'readonly' }
  }[normalizedUser];
  if (!config || !pass) return { sukses: false, pesan: 'Username atau password salah.' };

  const cache = CacheService.getScriptCache();
  const failKey = 'poktan_login_fail_' + user;
  const failures = Number(cache.get(failKey) || 0);
  if (failures >= 8) return { sukses: false, pesan: 'Terlalu banyak percobaan. Coba lagi setelah 10 menit.' };

  const props = PropertiesService.getScriptProperties();
  const salt = props.getProperty('POKTAN_' + config.key + '_SALT');
  const expected = props.getProperty('POKTAN_' + config.key + '_HASH');
  if (!salt || !expected) return { sukses: false, pesan: 'Akun belum diaktifkan. Administrator perlu menjalankan setupLoginCredentials() di Apps Script.' };

  const digest = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, salt + ':' + pass, Utilities.Charset.UTF_8);
  const actual = Utilities.base64Encode(digest);
  if (actual !== expected) {
    cache.put(failKey, String(failures + 1), 600);
    return { sukses: false, pesan: 'Username atau password salah.' };
  }

  cache.remove(failKey);
  const token = Utilities.getUuid() + '-' + Utilities.getUuid();
  cache.put('poktan_session_' + token, config.role, SESSION_TTL_SECONDS);
  return { sukses: true, token: token, username: user, role: config.role, expiresIn: SESSION_TTL_SECONDS };
}

function getSessionRole_(token) {
  if (!token || String(token).length > 100) return null;
  const role = CacheService.getScriptCache().get('poktan_session_' + token);
  return role === 'admin' || role === 'readonly' ? role : null;
}

/**
 * Mengambil seluruh data Dashboard secara dinamis dari sheet REKAP_KLOTER_CETAK
 */
function getDashboardData() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const sheet = ss.getSheetByName('REKAP_KLOTER_CETAK');

  if (!sheet) {
    throw new Error("Sheet 'REKAP_KLOTER_CETAK' tidak ditemukan.");
  }

  const kloterRange = sheet.getRange("B14:I23").getValues();
  const lastRow = Math.max(sheet.getLastRow(), 230);
  const numRows = lastRow - 36;
  const petaniRange = sheet.getRange(37, 2, numRows, 8).getValues();

  const listPetani = [];
  let totalUreaKg = 0, totalNpkKg = 0, totalOrganikKg = 0;
  let totalMasukKloter = 0, totalMandiri = 0;

  const hitungKloter = {};

  petaniRange.forEach((row, index) => {
    const nik = String(row[1] || '').trim();
    const nama = String(row[2] || '').trim();

    if (nik && nama) {
      const status = String(row[3] || 'Mandiri / Belum').trim();
      const penerimaKuasa = String(row[4] || '-').trim();
      const urea = Number(row[5]) || 0;
      const npk = Number(row[6]) || 0;
      const organik = Number(row[7]) || 0;

      const keyKloter = status.toUpperCase();
      if (!hitungKloter[keyKloter]) {
        hitungKloter[keyKloter] = { jumlahPetani: 0, urea: 0, npk: 0, organik: 0 };
      }
      hitungKloter[keyKloter].jumlahPetani += 1;
      hitungKloter[keyKloter].urea += urea;
      hitungKloter[keyKloter].npk += npk;
      hitungKloter[keyKloter].organik += organik;

      if (status.toLowerCase().includes('kloter')) {
        totalMasukKloter++;
      } else {
        totalMandiri++;
      }

      totalUreaKg += urea;
      totalNpkKg += npk;
      totalOrganikKg += organik;

      listPetani.push({
        barisSheet: 37 + index,
        no: row[0],
        nik: nik,
        nama: nama,
        status: status,
        penerimaKuasa: penerimaKuasa,
        urea: urea,
        npk: npk,
        organik: organik
      });
    }
  });

  const listKloter = kloterRange.map((row, idx) => {
    const namaKloter = String(row[1] || '').trim();
    const key = namaKloter.toUpperCase();
    const dataHitung = hitungKloter[key];

    const jumlahPetani = dataHitung ? dataHitung.jumlahPetani : (Number(row[4]) || 0);
    const urea = dataHitung ? dataHitung.urea : (Number(row[5]) || 0);
    const npk = dataHitung ? dataHitung.npk : (Number(row[6]) || 0);
    const organik = dataHitung ? dataHitung.organik : (Number(row[7]) || 0);

    // Default dari sheet REKAP_KLOTER_CETAK
    let pemberi = String(row[2] || '').trim();
    let penerima = String(row[3] || '').trim();

    // Periksa langsung ke tab sheet KLOTER spesifik agar dinamis saat nama diubah di spreadsheet
    try {
      const sheetKloter = ss.getSheetByName(namaKloter.toUpperCase()) || ss.getSheetByName('KLOTER ' + (idx + 1));
      if (sheetKloter) {
        const headerVals = sheetKloter.getRange("A1:C12").getValues();
        let namaCount = 0;
        let foundPemberi = '';
        let foundPenerima = '';
        for (let r = 0; r < headerVals.length; r++) {
          const c0 = String(headerVals[r][0] || '').toUpperCase();
          let c2 = String(headerVals[r][2] || headerVals[r][1] || '').replace(/^:\s*/, '').trim();
          if (c0.includes('NAMA')) {
            namaCount++;
            if (namaCount === 1) foundPemberi = c2;
            else if (namaCount === 2) foundPenerima = c2;
          }
        }
        if (foundPemberi) pemberi = foundPemberi;
        if (foundPenerima) penerima = foundPenerima;
      }
    } catch (e) {
      // Fallback ke nilai baris rekap
    }

    if (jumlahPetani === 0) pemberi = '-';
    if (!penerima) penerima = 'SUPRIYANTO';
    if (!pemberi) pemberi = '-';

    return {
      no: row[0],
      kloter: namaKloter,
      pemberiKuasa: pemberi,
      penerimaKuasa: penerima,
      jumlahPetani: jumlahPetani,
      urea: urea,
      npk: npk,
      organik: organik
    };
  });

  const ureaAlokasi = Math.ceil(Number(sheet.getRange("D28").getValue()) || 286.7);
  const ureaTerkirim = Number(sheet.getRange("E28").getValue()) || 210;
  const ureaSisa = ureaAlokasi - ureaTerkirim;

  const npkAlokasi = Math.ceil(Number(sheet.getRange("D29").getValue()) || 260.62);
  const npkTerkirim = Number(sheet.getRange("E29").getValue()) || 195;
  const npkSisa = npkAlokasi - npkTerkirim;

  const orgAlokasi = Math.ceil(Number(sheet.getRange("D30").getValue()) || 254.975);
  const orgTerkirim = Number(sheet.getRange("E30").getValue()) || 220;
  const orgSisa = orgAlokasi - orgTerkirim;

  const dropGudang = [
    {
      jenis: 'Urea',
      alokasiSak: ureaAlokasi,
      terkirimSak: ureaTerkirim,
      sisaSak: ureaSisa,
      statusDrop: sheet.getRange("G28").getValue() || (ureaSisa > 0 ? `Kurang ${ureaSisa} Sak` : 'Lengkap'),
      harga: Number(sheet.getRange("H28").getValue()) || 95000,
      total: Number(sheet.getRange("I28").getValue()) || (ureaTerkirim * 95000)
    },
    {
      jenis: 'NPK Phonska',
      alokasiSak: npkAlokasi,
      terkirimSak: npkTerkirim,
      sisaSak: npkSisa,
      statusDrop: sheet.getRange("G29").getValue() || (npkSisa > 0 ? `Kurang ${npkSisa} Sak` : 'Lengkap'),
      harga: Number(sheet.getRange("H29").getValue()) || 97000,
      total: Number(sheet.getRange("I29").getValue()) || (npkTerkirim * 97000)
    },
    {
      jenis: 'Organik',
      alokasiSak: orgAlokasi,
      terkirimSak: orgTerkirim,
      sisaSak: orgSisa,
      statusDrop: sheet.getRange("G30").getValue() || (orgSisa > 0 ? `Kurang ${orgSisa} Sak` : 'Lengkap'),
      harga: Number(sheet.getRange("H30").getValue()) || 30000,
      total: Number(sheet.getRange("I30").getValue()) || (orgTerkirim * 30000)
    }
  ];

  const totalAlokasiSak = ureaAlokasi + npkAlokasi + orgAlokasi;
  const totalTerkirimSak = ureaTerkirim + npkTerkirim + orgTerkirim;
  const totalSisaSak = ureaSisa + npkSisa + orgSisa;

  const valTagihan = sheet.getRange("I31").getValue();
  const totalTagihan = (valTagihan !== "" && !isNaN(valTagihan))
    ? Number(valTagihan)
    : dropGudang.reduce((sum, item) => sum + item.total, 0);

  const valDp = sheet.getRange("I32").getValue();
  const dpDisetor = (valDp !== "" && !isNaN(valDp)) ? Number(valDp) : 45000000;

  const sisaBayar = totalTagihan - dpDisetor;

  return {
    ringkasan: {
      totalPetani: listPetani.length,
      totalMasukKloter: totalMasukKloter,
      totalMandiri: totalMandiri,
      persenKloter: listPetani.length > 0 ? Math.round((totalMasukKloter / listPetani.length) * 100) : 0,
      totalUreaKg: totalUreaKg,
      totalNpkKg: totalNpkKg,
      totalOrganikKg: totalOrganikKg,
      totalAlokasiSak: totalAlokasiSak,
      totalTerkirimSak: totalTerkirimSak,
      totalSisaSak: totalSisaSak,
      totalTagihan: totalTagihan,
      dpDisetor: dpDisetor,
      sisaBayar: sisaBayar
    },
    kloter: listKloter,
    dropGudang: dropGudang,
    petani: listPetani
  };
}

const KLOTER_API_VERSION = 3;

/**
 * Mencari tab sheet kloter dengan normalisasi nama ("Kloter 8", "KLOTER  8 " -> "KLOTER 8")
 */
function cariSheetKloter_(ss, namaKloter) {
  const norm = s => String(s || '').replace(/\s+/g, ' ').trim().toUpperCase();
  const target = norm(namaKloter);
  const sheets = ss.getSheets();
  for (let i = 0; i < sheets.length; i++) {
    if (norm(sheets[i].getName()) === target) return sheets[i];
  }
  const angka = (target.match(/\d+/) || [''])[0];
  if (angka) {
    for (let i = 0; i < sheets.length; i++) {
      if (norm(sheets[i].getName()) === 'KLOTER ' + angka) return sheets[i];
    }
  }
  return null;
}

/**
 * Mendeteksi letak tabel anggota di sheet kloter (standar KLOTER 1-10: baris 23-42 / C23:C42).
 * Di sheet KLOTER 1-10, header tabel menggunakan 2 baris yang di-merge vertikal:
 * - Baris 21: No | Nama Petani | NIK | Komoditas | Jumlah Penebusan (Kg) | ... | Tanda Tangan
 * - Baris 22: (merged) | (merged) | (merged) | (merged) | Urea | NPK | NPK Formula Khusus | ZA | Organik
 * Sehingga baris data anggota dimulai di Baris 23 (bukan 22) sampai sebelum baris "Total" (Baris 42).
 */
function deteksiTabelKloter_(sheet) {
  const maxScan = Math.min(Math.max(sheet.getLastRow(), 60), 120);
  const vals = sheet.getRange(1, 1, maxScan, 6).getDisplayValues();
  let headerRow = -1;
  for (let r = 0; r < vals.length; r++) {
    const a = String(vals[r][0] || '').trim().toLowerCase();
    const b = String(vals[r][1] || '').trim().toLowerCase();
    const c = String(vals[r][2] || '').trim().toLowerCase();
    if ((a === 'no' || b.indexOf('nama') !== -1) && c.indexOf('nik') !== -1) {
      headerRow = r + 1;
      break;
    }
  }
  if (headerRow === -1) {
    return { startRow: 23, jumlahSlot: 20 };
  }

  let startRow = headerRow + 1;
  // Lewati baris sub-header (baris ke-2 header yang berisi "Urea"/"NPK" atau sel C yang masih ter-merge dengan header)
  while (startRow <= vals.length) {
    const row = vals[startRow - 1] || [];
    const c = String(row[2] || '').trim().toLowerCase();
    const d = String(row[3] || '').trim().toLowerCase();
    const e = String(row[4] || '').trim().toLowerCase();
    const f = String(row[5] || '').trim().toLowerCase();

    const isSubHeader = (e.indexOf('urea') !== -1 || f.indexOf('npk') !== -1 || c.indexOf('nik') !== -1 || d.indexOf('komoditas') !== -1);
    let isMergedHeader = false;
    try {
      isMergedHeader = sheet.getRange(startRow, 3).isPartOfMerge();
    } catch (err) {}

    if (isSubHeader || isMergedHeader) {
      startRow++;
    } else {
      break;
    }
  }

  let jumlahSlot = 0;
  for (let r = startRow - 1; r < vals.length && jumlahSlot < 20; r++) {
    const a = String(vals[r][0] || '').trim().toLowerCase();
    const b = String(vals[r][1] || '').trim().toLowerCase();
    if (a === 'total' || b === 'total') break;
    jumlahSlot++;
  }
  if (jumlahSlot === 0) return { startRow: 23, jumlahSlot: 20 };
  return { startRow: startRow, jumlahSlot: jumlahSlot };
}

/**
 * Menambahkan petani ke Kloter tertentu
 */
function tambahPetaniKeKloter(nik, kloterTujuan) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheetRekap = ss.getSheetByName('REKAP_KLOTER_CETAK');
    if (!sheetRekap) throw new Error("Sheet 'REKAP_KLOTER_CETAK' tidak ditemukan.");

    const targetNik = String(nik || '').trim();
    const targetKloter = String(kloterTujuan || '').trim();

    if (!targetNik || !targetKloter) throw new Error("NIK dan Kloter tujuan wajib diisi.");

    // Cari tab sheet Kloter secara presisi (normalisasi spasi & huruf besar), misal "Kloter 8" -> "KLOTER 8"
    const sheetKloter = cariSheetKloter_(ss, targetKloter);
    if (!sheetKloter) {
      throw new Error("Sheet tab untuk '" + targetKloter + "' tidak ditemukan di spreadsheet.");
    }

    // Ambil metadata ketua kloter (penerima kuasa)
    const kloterMeta = sheetRekap.getRange("B14:E23").getValues();
    let penerimaKuasaDefault = 'SUPRIYANTO';
    kloterMeta.forEach(r => {
      if (String(r[1] || '').trim().toUpperCase() === targetKloter.toUpperCase()) {
        penerimaKuasaDefault = String(r[3] || 'SUPRIYANTO').trim();
      }
    });

    // Validasi data petani dari REKAP_KLOTER_CETAK
    const lastRow = Math.max(sheetRekap.getLastRow(), 230);
    const numRows = lastRow - 36;
    const petaniRange = sheetRekap.getRange(37, 2, numRows, 8).getValues();

    let foundRowIndex = -1;
    let foundPetani = null;

    petaniRange.forEach((row, idx) => {
      const rowNik = String(row[1] || '').replace(/^'/, '').trim();
      const rowNama = String(row[2] || '').trim();
      const rowStatus = String(row[3] || '').trim();

      if (rowNik === targetNik) {
        foundRowIndex = 37 + idx;
        foundPetani = { nik: rowNik, nama: rowNama, status: rowStatus };
      }
    });

    if (!foundPetani) throw new Error("NIK " + targetNik + " tidak ditemukan di daftar e-RDKK.");

    if (foundPetani.status.toLowerCase().includes('kloter')) {
      throw new Error("DITOLAK! Petani " + foundPetani.nama + " sudah terdaftar di " + foundPetani.status);
    }

    // Deteksi letak tabel anggota di sheet Kloter (C23:C42) setelah melewati 2 baris header (baris 21-22)
    const tabel = deteksiTabelKloter_(sheetKloter);
    const slotValues = sheetKloter.getRange(tabel.startRow, 3, tabel.jumlahSlot, 1).getDisplayValues();
    let slotKosongIndex = -1;
    let jumlahTerisi = 0;

    for (let i = 0; i < slotValues.length; i++) {
      const val = String(slotValues[i][0] || '').replace(/^'/, '').trim();
      if (val === targetNik) {
        throw new Error("Petani " + foundPetani.nama + " sudah terdaftar di " + targetKloter + ".");
      }
      if (val !== '') {
        jumlahTerisi++;
      } else if (slotKosongIndex === -1) {
        slotKosongIndex = i;
      }
    }

    if (slotKosongIndex === -1 || jumlahTerisi >= 20) {
      throw new Error("DITOLAK! " + targetKloter + " sudah penuh (maksimal 20 petani).");
    }

    // Tulis NIK dengan awalan apostrophe (') agar tersimpan sebagai teks 16 digit & cocok dengan rumus VLOOKUP
    const targetRowKloter = tabel.startRow + slotKosongIndex;
    const cellNik = sheetKloter.getRange(targetRowKloter, 3);
    cellNik.setValue("'" + targetNik);
    SpreadsheetApp.flush();

    // VERIFIKASI: pastikan NIK benar-benar tersimpan di sheet sebelum mengubah status rekap
    const nikTersimpan = String(cellNik.getDisplayValue() || cellNik.getValue() || '').replace(/^'/, '').trim();
    if (nikTersimpan !== targetNik) {
      throw new Error("GAGAL VERIFIKASI: NIK tidak tersimpan di " + sheetKloter.getName() + " baris " + targetRowKloter + ". Periksa proteksi sheet.");
    }

    // Jika di REKAP_KLOTER_CETAK kolom status bukan formula (misal data statis), perbarui juga nilainya
    if (foundRowIndex > 0) {
      const cellStatus = sheetRekap.getRange(foundRowIndex, 5);
      const cellPenerima = sheetRekap.getRange(foundRowIndex, 6);
      if (!cellStatus.getFormula()) cellStatus.setValue(targetKloter);
      if (!cellPenerima.getFormula()) cellPenerima.setValue(penerimaKuasaDefault);
      SpreadsheetApp.flush();
    }

    const statusRekap = foundRowIndex > 0 ? String(sheetRekap.getRange(foundRowIndex, 5).getDisplayValue() || '').trim() : '';

    logToSheet_('Tambah Kloter', 'Menambahkan ' + foundPetani.nama + ' ke ' + targetKloter + ' (Urutan ke-' + (slotKosongIndex + 1) + ', ' + sheetKloter.getName() + '!C' + targetRowKloter + ')', '-', 'Sistem', 'Dashboard', 'Sukses', 'admin', 'admin');

    return {
      sukses: true,
      versi: KLOTER_API_VERSION,
      sheet: sheetKloter.getName(),
      baris: targetRowKloter,
      urutan: slotKosongIndex + 1,
      statusRekap: statusRekap,
      pesan: "Berhasil menambahkan " + foundPetani.nama + " ke " + targetKloter + " (Urutan ke-" + (slotKosongIndex + 1) + ", baris " + targetRowKloter + ")!",
      dataTerbaru: getDashboardData()
    };
  } finally {
    lock.releaseLock();
  }
}

/**
 * Modul Alokasi Pembagian
 */
function getAlokasiPembagian_() {
  const sheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('ALOKASI PEMBAGIAN');
  if (!sheet) throw new Error("Tab 'ALOKASI PEMBAGIAN' tidak ditemukan.");
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) return { sukses: true, rows: [] };
  const values = sheet.getRange(2, 1, lastRow - 1, 14).getDisplayValues();
  const rows = values.map((row, i) => ({ row: i + 2, values: row })).filter(item => item.values.some(v => String(v).trim() !== ''));
  return { sukses: true, rows: rows };
}

function saveAlokasiPembagian_(rowNumber, values) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const sheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('ALOKASI PEMBAGIAN');
    if (!sheet) throw new Error("Tab 'ALOKASI PEMBAGIAN' tidak ditemukan.");
    const row = Number(rowNumber);
    if (!Number.isInteger(row) || row < 2 || row > sheet.getLastRow()) throw new Error('Nomor baris tidak valid.');
    if (!Array.isArray(values) || values.length !== 14) throw new Error('Format data harus 14 kolom (A:N).');
    const safe = values.map((v, i) => {
      const value = String(v == null ? '' : v).trim();
      return i === 1 ? (value ? "'" + value : '') : value;
    });
    sheet.getRange(row, 1, 1, 14).setValues([safe]);
    SpreadsheetApp.flush();
    logToSheet_('Ubah Alokasi', 'Memperbarui baris ke-' + rowNumber, '-', 'Sistem', 'Dashboard', 'Sukses', 'admin', 'admin');
    return { sukses: true, pesan: 'Data alokasi berhasil diperbarui.', row: row };
  } finally { lock.releaseLock(); }
}

/**
 * Modul Surat Kuasa Penggarap (Sinkronisasi Otomatis dengan ALOKASI ERDKK & ALOKASI PEMBAGIAN)
 */
function getKuasaPenggarap_() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const sheet = ss.getSheetByName('SURAT KUASA PENGGARAP');
  if (!sheet) return { sukses: true, rows: [] };
  const lastRow = sheet.getLastRow();
  if (lastRow < 6) return { sukses: true, rows: [] };
  const values = sheet.getRange(6, 1, lastRow - 5, 18).getDisplayValues();
  const rows = values.map((r, i) => ({
    row: i + 6,
    no: r[0],
    nikPemilik: String(r[1] || '').trim(),
    namaPemilik: String(r[2] || '').trim(),
    alamatPemilik: String(r[3] || '').trim(),
    luasLahan: String(r[4] || '').trim(),
    nikPenggarap: String(r[5] || '').trim(),
    namaPenggarap: String(r[6] || '').trim(),
    alamatPenggarap: String(r[7] || '').trim(),
    statusGarap: String(r[8] || '').trim(),
    ureaKg: Number(r[9]) || 0,
    phonskaKg: Number(r[10]) || 0,
    organikKg: Number(r[11]) || 0,
    sakUrea: Number(r[12]) || 0,
    sakPhonska: Number(r[13]) || 0,
    sakOrganik: Number(r[14]) || 0,
    totalBiaya: Number(r[15]) || 0,
    statusPenebusan: String(r[16] || '').trim(),
    statusBerkas: String(r[17] || '').trim()
  })).filter(x => x.nikPemilik || x.namaPenggarap);
  return { sukses: true, rows: rows };
}

function saveKuasaPenggarap_(rowNumber, values) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const sheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('SURAT KUASA PENGGARAP');
    if (!sheet) throw new Error("Tab 'SURAT KUASA PENGGARAP' tidak ditemukan.");
    const row = Number(rowNumber);
    if (!Number.isInteger(row) || row < 6 || row > sheet.getLastRow()) throw new Error('Nomor baris tidak valid.');
    if (!Array.isArray(values) || values.length !== 18) throw new Error('Format data harus 18 kolom (A:R).');
    const safe = values.map((v, i) => {
      const value = String(v == null ? '' : v).trim();
      return (i === 1 || i === 5) ? (value ? "'" + value : '') : value;
    });
    sheet.getRange(row, 1, 1, 18).setValues([safe]);
    SpreadsheetApp.flush();
    logToSheet_('Ubah Kuasa Penggarap', 'Memperbarui baris ke-' + rowNumber, '-', 'Sistem', 'Dashboard', 'Sukses', 'admin', 'admin');
    return { sukses: true, pesan: 'Data Kuasa Penggarap berhasil diperbarui.', row: row };
  } finally { lock.releaseLock(); }
}

function addKuasaPenggarap_(payload) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const sheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('SURAT KUASA PENGGARAP');
    if (!sheet) throw new Error("Tab 'SURAT KUASA PENGGARAP' tidak ditemukan.");
    const nextRow = Math.max(sheet.getLastRow() + 1, 6);
    const p = payload.data || payload;
    const nikPemilik = String(p.nikPemilik || '').trim();
    const nikPenggarap = String(p.nikPenggarap || '-').trim();
    const namaPenggarap = String(p.namaPenggarap || '').trim();
    const alamatPenggarap = String(p.alamatPenggarap || '').trim();
    const statusGarap = String(p.statusGarap || 'Penggarap Sawah').trim();
    const statusBerkas = String(p.statusBerkas || 'Lengkap').trim();

    // Kolom rumus otomatis yang tersinkronisasi dengan ALOKASI ERDKK & ALOKASI PEMBAGIAN
    const formulaNo = `=IF(B${nextRow}<>""; ROW()-5; "")`;
    const formulaNama = `=IF(B${nextRow}=""; ""; IFERROR(INDEX('ALOKASI ERDKK'!$C$2:$C$250; MATCH(B${nextRow}; 'ALOKASI ERDKK'!$B$2:$B$250; 0)); "NIK TIDAK TERDAFTAR"))`;
    const formulaAlamat = `=IF(B${nextRow}=""; ""; IFERROR(INDEX('ALOKASI ERDKK'!$G$2:$G$250; MATCH(B${nextRow}; 'ALOKASI ERDKK'!$B$2:$B$250; 0)); ""))`;
    const formulaLuas = `=IF(B${nextRow}=""; ""; IFERROR(INDEX('ALOKASI ERDKK'!$H$2:$H$250; MATCH(B${nextRow}; 'ALOKASI ERDKK'!$B$2:$B$250; 0)); 0))`;
    const formulaUrea = `=IF(B${nextRow}=""; 0; IFERROR(INDEX('ALOKASI ERDKK'!$K$2:$K$250; MATCH(B${nextRow}; 'ALOKASI ERDKK'!$B$2:$B$250; 0)); 0))`;
    const formulaPhonska = `=IF(B${nextRow}=""; 0; IFERROR(INDEX('ALOKASI ERDKK'!$N$2:$N$250; MATCH(B${nextRow}; 'ALOKASI ERDKK'!$B$2:$B$250; 0)); 0))`;
    const formulaOrganik = `=IF(B${nextRow}=""; 0; IFERROR(INDEX('ALOKASI ERDKK'!$Q$2:$Q$250; MATCH(B${nextRow}; 'ALOKASI ERDKK'!$B$2:$B$250; 0)); 0))`;
    const formulaSakUrea = `=IF(J${nextRow}=0; 0; ROUNDUP(J${nextRow}/50))`;
    const formulaSakPhonska = `=IF(K${nextRow}=0; 0; ROUNDUP(K${nextRow}/50))`;
    const formulaSakOrganik = `=IF(L${nextRow}=0; 0; ROUNDUP(L${nextRow}/40))`;
    const formulaTotal = `=(M${nextRow}*105000)+(N${nextRow}*110000)+(O${nextRow}*35000)`;
    const formulaStatusPenebusan = `=IF(B${nextRow}=""; ""; IFERROR(INDEX('ALOKASI PEMBAGIAN'!$F$2:$F$250; MATCH(B${nextRow}; 'ALOKASI PEMBAGIAN'!$B$2:$B$250; 0)); "BELUM AMBIL"))`;

    const newRowValues = [
      formulaNo,
      "'" + nikPemilik,
      formulaNama,
      formulaAlamat,
      formulaLuas,
      nikPenggarap ? ("'" + nikPenggarap) : '-',
      namaPenggarap,
      alamatPenggarap,
      statusGarap,
      formulaUrea,
      formulaPhonska,
      formulaOrganik,
      formulaSakUrea,
      formulaSakPhonska,
      formulaSakOrganik,
      formulaTotal,
      formulaStatusPenebusan,
      statusBerkas
    ];

    sheet.getRange(nextRow, 1, 1, 18).setValues([newRowValues]);
    SpreadsheetApp.flush();
    logToSheet_('Tambah Kuasa Penggarap', 'Menambahkan penggarap untuk NIK ' + nikPemilik, '-', 'Sistem', 'Dashboard', 'Sukses', 'admin', 'admin');
    return { sukses: true, pesan: 'Berhasil menambahkan Surat Kuasa Penggarap baru!', row: nextRow };
  } finally { lock.releaseLock(); }
}

/**
 * Modul Audit Log Aktivitas Sistem
 */
function logToSheet_(aktivitas, detail, ip, lokasi, perangkat, status, username, role) {
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    let sheet = ss.getSheetByName('LOG_AKTIVITAS');
    if (!sheet) {
      sheet = ss.insertSheet('LOG_AKTIVITAS');
      sheet.appendRow(['Timestamp', 'Username', 'Role', 'Aktivitas', 'Detail', 'IP Address', 'Lokasi', 'Perangkat', 'Status']);
      sheet.getRange(1, 1, 1, 9).setFontWeight('bold').setBackground('#065f46').setFontColor('#ffffff');
      sheet.setFrozenRows(1);
    }
    const now = Utilities.formatDate(new Date(), 'Asia/Jakarta', 'yyyy-MM-dd HH:mm:ss') + ' WIB';
    sheet.appendRow([
      now,
      String(username || 'Anonim'),
      String(role || '-'),
      String(aktivitas || '-'),
      String(detail || '-'),
      String(ip || '-'),
      String(lokasi || '-'),
      String(perangkat || '-'),
      String(status || 'Sukses')
    ]);
  } catch (err) {
    console.error('Gagal mencatat log aktivitas:', err);
  }
}

function getSystemLogs_() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const sheet = ss.getSheetByName('LOG_AKTIVITAS');
  if (!sheet) return { sukses: true, logs: [] };
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) return { sukses: true, logs: [] };
  const startRow = Math.max(2, lastRow - 299);
  const numRows = lastRow - startRow + 1;
  const values = sheet.getRange(startRow, 1, numRows, 9).getDisplayValues();
  const logs = values.map((r, idx) => ({
    id: startRow + idx,
    timestamp: r[0],
    username: r[1],
    role: r[2],
    aktivitas: r[3],
    detail: r[4],
    ip: r[5],
    lokasi: r[6],
    perangkat: r[7],
    status: r[8]
  })).reverse();
  return { sukses: true, logs: logs };
}

/**
 * ========================================================
 * MODUL PUBLIK: KONSULTASI RENCANA TANAM & LAPORAN BPP
 * ========================================================
 */
function getDaftarPetaniPublik_() {
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName('ALOKASI PEMBAGIAN') || ss.getSheetByName('ALOKASI ERDKK');
    if (!sheet) return { sukses: true, petani: [] };
    const lastRow = sheet.getLastRow();
    if (lastRow < 2) return { sukses: true, petani: [] };
    const values = sheet.getRange(2, 1, lastRow - 1, 14).getDisplayValues();
    const list = [];
    values.forEach(r => {
      const nik = String(r[1] || '').trim();
      const nama = String(r[2] || '').trim();
      let luas = String(r[3] || '').trim() || String(r[4] || '').trim();
      luas = luas.replace(',', '.').replace(/[^0-9.]/g, '');
      const urea = String(r[6] || '').trim().replace(/[^0-9]/g, '');
      const npk = String(r[7] || '').trim().replace(/[^0-9]/g, '');
      if (nik && nama && !nama.includes('TOTAL') && !nama.includes('TIDAK MASUK') && nik !== 'NIK') {
        list.push({ nik: nik, nama: nama, luas: luas || '0.25', urea: urea || '0', npk: npk || '0' });
      }
    });
    return { sukses: true, petani: list };
  } catch (err) {
    return { sukses: false, pesan: err.message || String(err) };
  }
}

function simpanRencanaTani_(payload) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    let sheet = ss.getSheetByName('KONSULTASI_PETANI');
    if (!sheet) {
      sheet = ss.insertSheet('KONSULTASI_PETANI');
      sheet.appendRow([
        'Timestamp', 'NIK', 'Nama Petani', 'Musim Tanam', 'Komoditas',
        'Varietas Benih', 'Luas Lahan (Ha)', 'Tanggal Tanam', 'Perkiraan Panen',
        'Urea (Kg)', 'NPK (Kg)', 'Catatan Hama', 'Status'
      ]);
      sheet.getRange(1, 1, 1, 13).setFontWeight('bold').setBackground('#065f46').setFontColor('#ffffff');
      sheet.setFrozenRows(1);
    }

    const p = payload.data || payload;
    const now = Utilities.formatDate(new Date(), 'Asia/Jakarta', 'dd/MM/yyyy HH:mm:ss') + ' WIB';
    const nik = String(p.nik || '-').trim();
    const nama = String(p.nama || 'Petani Anonim').trim();
    const musim = String(p.musim || 'MT 3 (2026)').trim();
    const komoditas = String(p.komoditas || 'Padi').trim();
    const varietas = String(p.varietas || '-').trim();
    const luas = String(p.luas || '0').trim();
    const tglTanam = String(p.tglTanam || '-').trim();
    const estimasiPanen = String(p.estimasiPanen || '-').trim();
    const urea = String(p.urea || '0').trim();
    const npk = String(p.npk || '0').trim();
    const catatan = String(p.catatan || '-').trim();
    const status = 'Terverifikasi Poktan';

    sheet.appendRow([
      now, "'" + nik, nama, musim, komoditas,
      varietas, luas, tglTanam, estimasiPanen,
      urea, npk, catatan, status
    ]);

    logToSheet_('Rencana Tanam', 'Petani ' + nama + ' mendaftarkan rencana ' + komoditas + ' ' + varietas, '-', 'Magetan', 'Portal Publik', 'Sukses', nama, 'Petani');

    return {
      sukses: true,
      pesan: 'Rencana tanam dan estimasi pupuk berhasil disimpan ke sistem Poktan Sri Mulyo!',
      id: sheet.getLastRow(),
      timestamp: now
    };
  } catch (err) {
    return { sukses: false, pesan: err.message || String(err) };
  } finally {
    lock.releaseLock();
  }
}

function getRencanaTani_() {
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName('KONSULTASI_PETANI');
    if (!sheet) return { sukses: true, rows: [] };
    const lastRow = sheet.getLastRow();
    if (lastRow < 2) return { sukses: true, rows: [] };
    const values = sheet.getRange(2, 1, lastRow - 1, 13).getDisplayValues();
    const rows = values.map((r, i) => ({
      no: i + 1,
      timestamp: r[0],
      nik: r[1],
      nama: r[2],
      musim: r[3],
      komoditas: r[4],
      varietas: r[5],
      luas: r[6],
      tglTanam: r[7],
      estimasiPanen: r[8],
      urea: r[9],
      npk: r[10],
      catatan: r[11],
      status: r[12]
    })).filter(x => x.nama);
    return { sukses: true, rows: rows };
  } catch (err) {
    return { sukses: false, pesan: err.message || String(err) };
  }
}

// ========================================================
// CRUD BUKU KAS UMUM & MODAL AWAL (Sheet: BUKU_KAS_UMUM)
// Baris 12      : Modal Awal Pupuk / Kas Poktan (Editable)
// Baris 13 - 15 : Setoran e-RDKK, Non-eRDKK & DP Kios (Otomatis Rumus Sheet)
// Baris 16 - 111: Transaksi Manual CRUD (96 slot, rumus A & H dijaga)
// ========================================================
function parseMoneyInt_(val) {
  if (typeof val === 'number' && !isNaN(val)) return Math.round(val);
  const s = String(val || '').replace(/[^0-9-]/g, '');
  const n = parseInt(s, 10);
  return isNaN(n) ? 0 : Math.abs(n);
}

function getBukuKas_() {
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName('BUKU_KAS_UMUM');
    if (!sheet) return { sukses: false, pesan: "Sheet 'BUKU_KAS_UMUM' tidak ditemukan." };

    const startRow = 12;
    const count = 100; // rows 12..111
    const rawVals = sheet.getRange(startRow, 1, count, 9).getValues();
    const dispVals = sheet.getRange(startRow, 1, count, 9).getDisplayValues();
    const rows = [];

    for (let i = 0; i < count; i++) {
      const sheetRow = startRow + i;
      const d = dispVals[i];
      const r = rawVals[i];
      const uraian = String(d[3] || '').trim();
      const pemasukan = parseMoneyInt_(r[5] !== '' ? r[5] : d[5]);
      const pengeluaran = parseMoneyInt_(r[6] !== '' ? r[6] : d[6]);
      const noBukti = String(d[2] || '').trim();
      const isModalAwal = sheetRow === 12 || noBukti.toUpperCase() === 'MODAL-01';
      const isAuto = (sheetRow >= 13 && sheetRow <= 15) || noBukti.toUpperCase().indexOf('AUTO-') === 0;

      if (!isModalAwal && !isAuto && !uraian && pemasukan === 0 && pengeluaran === 0) continue;

      rows.push({
        row: sheetRow,
        tanggal: String(d[1] || '').trim(),
        noBukti: noBukti,
        uraian: uraian || '-',
        kategori: String(d[4] || '').trim() || 'Pengeluaran Lainnya',
        pemasukan: pemasukan,
        pengeluaran: pengeluaran,
        saldoBerjalan: (typeof r[7] === 'number' && !isNaN(r[7])) ? Math.round(r[7]) : parseMoneyInt_(d[7]),
        keterangan: String(d[8] || '').trim(),
        isModalAwal: isModalAwal,
        isAuto: isAuto
      });
    }

    return { sukses: true, rows: rows };
  } catch (err) {
    return { sukses: false, pesan: err.message || String(err) };
  }
}

function saveModalAwal_(payload) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName('BUKU_KAS_UMUM');
    if (!sheet) throw new Error("Sheet 'BUKU_KAS_UMUM' tidak ditemukan.");

    const nominal = parseMoneyInt_(payload.nominal);
    const tanggal = String(payload.tanggal || '01/11/2026').trim();
    const uraian = String(payload.uraian || 'Modal Awal Pupuk / Kas Poktan Sri Mulyo').trim();
    const keterangan = String(payload.keterangan || 'Modal Awal / Dana Talangan Kas Poktan').trim();

    sheet.getRange(12, 2, 1, 6).setValues([[
      tanggal,
      'MODAL-01',
      uraian,
      'Modal Awal Pupuk / Kas Poktan',
      nominal,
      ''
    ]]);
    sheet.getRange(12, 9).setValue(keterangan);
    SpreadsheetApp.flush();

    logToSheet_('Update Modal Awal', 'Modal Awal Kas Poktan diubah menjadi Rp ' + nominal.toLocaleString('id-ID'), '-', 'Magetan', 'Buku Kas Umum', 'Sukses', 'admin', 'admin');
    return { sukses: true, pesan: 'Modal Awal Pupuk / Kas Poktan berhasil disimpan!', nominal: nominal, data: getBukuKas_().rows };
  } catch (err) {
    return { sukses: false, pesan: err.message || String(err) };
  } finally {
    lock.releaseLock();
  }
}

function addBukuKas_(payload) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName('BUKU_KAS_UMUM');
    if (!sheet) throw new Error("Sheet 'BUKU_KAS_UMUM' tidak ditemukan.");

    const uraian = String(payload.uraian || '').trim();
    const kategori = String(payload.kategori || 'Pengeluaran Lainnya').trim();
    const pemasukan = parseMoneyInt_(payload.pemasukan);
    const pengeluaran = parseMoneyInt_(payload.pengeluaran);
    const tanggal = String(payload.tanggal || Utilities.formatDate(new Date(), 'Asia/Jakarta', 'dd/MM/yyyy')).trim();
    const noBukti = String(payload.noBukti || '').trim();
    const keterangan = String(payload.keterangan || '').trim();

    if (!uraian) throw new Error('Uraian transaksi wajib diisi.');
    if (pemasukan === 0 && pengeluaran === 0) throw new Error('Nominal pemasukan atau pengeluaran harus lebih dari 0.');

    // Cari baris kosong pertama di rentang manual 16..111
    const scanVals = sheet.getRange(16, 4, 96, 4).getValues(); // D..G
    let targetRow = -1;
    for (let i = 0; i < scanVals.length; i++) {
      const d = String(scanVals[i][0] || '').trim();
      const f = String(scanVals[i][2] || '').trim();
      const g = String(scanVals[i][3] || '').trim();
      if (!d && !f && !g) {
        targetRow = 16 + i;
        break;
      }
    }
    if (targetRow === -1) throw new Error('Slot baris Buku Kas (baris 16-111) sudah penuh.');

    const autoBukti = noBukti || ((pemasukan > 0 ? 'KM-' : 'KK-') + String(targetRow - 11).padStart(3, '0'));
    sheet.getRange(targetRow, 2, 1, 6).setValues([[
      tanggal,
      autoBukti,
      uraian,
      kategori,
      pemasukan > 0 ? pemasukan : '',
      pengeluaran > 0 ? pengeluaran : ''
    ]]);
    sheet.getRange(targetRow, 9).setValue(keterangan);
    SpreadsheetApp.flush();

    logToSheet_('Tambah Buku Kas', uraian + ' (' + kategori + ') - Masuk: ' + pemasukan + ', Keluar: ' + pengeluaran, '-', 'Magetan', 'Buku Kas Umum', 'Sukses', 'admin', 'admin');
    return { sukses: true, pesan: 'Transaksi Buku Kas berhasil ditambahkan di baris ' + targetRow + '!', row: targetRow, data: getBukuKas_().rows };
  } catch (err) {
    return { sukses: false, pesan: err.message || String(err) };
  } finally {
    lock.releaseLock();
  }
}

function updateBukuKas_(payload) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const row = parseInt(payload.row, 10);
    if (isNaN(row) || row < 16 || row > 111) {
      throw new Error('Hanya transaksi manual (baris 16–111) yang dapat diubah. Baris otomatis disinkronkan dari sheet sumber.');
    }
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName('BUKU_KAS_UMUM');
    if (!sheet) throw new Error("Sheet 'BUKU_KAS_UMUM' tidak ditemukan.");

    const uraian = String(payload.uraian || '').trim();
    const kategori = String(payload.kategori || 'Pengeluaran Lainnya').trim();
    const pemasukan = parseMoneyInt_(payload.pemasukan);
    const pengeluaran = parseMoneyInt_(payload.pengeluaran);
    const tanggal = String(payload.tanggal || '').trim();
    const noBukti = String(payload.noBukti || '').trim();
    const keterangan = String(payload.keterangan || '').trim();

    if (!uraian) throw new Error('Uraian transaksi wajib diisi.');
    if (pemasukan === 0 && pengeluaran === 0) throw new Error('Nominal pemasukan atau pengeluaran harus lebih dari 0.');

    sheet.getRange(row, 2, 1, 6).setValues([[
      tanggal,
      noBukti,
      uraian,
      kategori,
      pemasukan > 0 ? pemasukan : '',
      pengeluaran > 0 ? pengeluaran : ''
    ]]);
    sheet.getRange(row, 9).setValue(keterangan);
    SpreadsheetApp.flush();

    logToSheet_('Edit Buku Kas', 'Baris ' + row + ': ' + uraian + ' - Masuk: ' + pemasukan + ', Keluar: ' + pengeluaran, '-', 'Magetan', 'Buku Kas Umum', 'Sukses', 'admin', 'admin');
    return { sukses: true, pesan: 'Transaksi Buku Kas berhasil diperbarui!', row: row, data: getBukuKas_().rows };
  } catch (err) {
    return { sukses: false, pesan: err.message || String(err) };
  } finally {
    lock.releaseLock();
  }
}

function deleteBukuKas_(payload) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const row = parseInt(payload.row, 10);
    if (isNaN(row) || row < 16 || row > 111) {
      throw new Error('Baris Modal Awal dan baris Setoran Otomatis tidak dapat dihapus.');
    }
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = ss.getSheetByName('BUKU_KAS_UMUM');
    if (!sheet) throw new Error("Sheet 'BUKU_KAS_UMUM' tidak ditemukan.");

    const oldUraian = String(sheet.getRange(row, 4).getDisplayValue() || '').trim();

    // Ambil semua baris manual 16..111, buang baris yg dihapus, rapatkan ke atas tanpa menghapus struktur baris sheet
    const bToG = sheet.getRange(16, 2, 96, 6).getValues();
    const colI = sheet.getRange(16, 9, 96, 1).getValues();
    const keptBG = [];
    const keptI = [];
    for (let i = 0; i < 96; i++) {
      const curRow = 16 + i;
      if (curRow === row) continue;
      const d = String(bToG[i][2] || '').trim();
      const f = String(bToG[i][4] || '').trim();
      const g = String(bToG[i][5] || '').trim();
      if (!d && !f && !g) continue;
      keptBG.push(bToG[i]);
      keptI.push(colI[i]);
    }
    while (keptBG.length < 96) {
      keptBG.push(['', '', '', '', '', '']);
      keptI.push(['']);
    }
    sheet.getRange(16, 2, 96, 6).setValues(keptBG);
    sheet.getRange(16, 9, 96, 1).setValues(keptI);
    SpreadsheetApp.flush();

    logToSheet_('Hapus Buku Kas', 'Menghapus transaksi baris ' + row + ': ' + oldUraian, '-', 'Magetan', 'Buku Kas Umum', 'Sukses', 'admin', 'admin');
    return { sukses: true, pesan: 'Transaksi Buku Kas berhasil dihapus!', data: getBukuKas_().rows };
  } catch (err) {
    return { sukses: false, pesan: err.message || String(err) };
  } finally {
    lock.releaseLock();
  }
}
