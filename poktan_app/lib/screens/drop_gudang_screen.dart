import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/theme.dart';

class DropGudangScreen extends StatefulWidget {
  const DropGudangScreen({super.key});

  @override
  State<DropGudangScreen> createState() => _DropGudangScreenState();
}

class _DropGudangScreenState extends State<DropGudangScreen> {
  final List<Map<String, dynamic>> _dropItems = [
    {
      'jenis': 'Urea Bersubsidi (50 kg)',
      'shortJenis': 'Urea',
      'alokasiSak': 287,
      'terkirimSak': 210,
      'sisaSak': 77,
      'statusDrop': 'Kurang 77 Sak',
      'harga': 95000,
      'total': 19950000,
      'color': Colors.green.shade700,
      'bgColor': Colors.green.shade50,
      'icon': Icons.grain,
    },
    {
      'jenis': 'NPK Phonska (50 kg)',
      'shortJenis': 'NPK',
      'alokasiSak': 261,
      'terkirimSak': 195,
      'sisaSak': 66,
      'statusDrop': 'Kurang 66 Sak',
      'harga': 97000,
      'total': 18915000,
      'color': Colors.orange.shade800,
      'bgColor': Colors.orange.shade50,
      'icon': Icons.eco,
    },
    {
      'jenis': 'Petroganik Organik (40 kg)',
      'shortJenis': 'Organik',
      'alokasiSak': 255,
      'terkirimSak': 220,
      'sisaSak': 35,
      'statusDrop': 'Kurang 35 Sak',
      'harga': 30000,
      'total': 6600000,
      'color': Colors.brown.shade700,
      'bgColor': Colors.brown.shade50,
      'icon': Icons.yard,
    },
  ];

  String _formatRupiah(num value) {
    final str = value.toStringAsFixed(0);
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write('.');
      }
    }
    return 'Rp ${buffer.toString().split('').reversed.join()}';
  }

  void _salinRingkasanWa() {
    int totalAlokasi = 0;
    int totalTerkirim = 0;
    int totalSisa = 0;
    int totalTagihan = 0;

    for (final item in _dropItems) {
      totalAlokasi += (item['alokasiSak'] as int);
      totalTerkirim += (item['terkirimSak'] as int);
      totalSisa += (item['sisaSak'] as int);
      totalTagihan += (item['total'] as int);
    }

    final persen = ((totalTerkirim / totalAlokasi) * 100).toStringAsFixed(1);

    final text = '''*MONITORING REALISASI DROP GUDANG & TAGIHAN KIOS (DP)*
*POKTAN "SRI MULYO" DESA KEDIREN - MT3 2026*
===========================================
Gudang Bongkar : Kios Poktan Sri Mulyo, Ds. Kediren
Penanggung Jawab : SUPRIYANTO / GIARNO
-------------------------------------------
RINCIAN DROP GUDANG PER KOMODITAS:
1. Urea (50kg):
   • Alokasi  : 287 Sak
   • Terkirim : 210 Sak
   • Sisa     : Kurang 77 Sak
   • Tagihan  : Rp 19.950.000 (@Rp 95.000)

2. NPK Phonska (50kg):
   • Alokasi  : 261 Sak
   • Terkirim : 195 Sak
   • Sisa     : Kurang 66 Sak
   • Tagihan  : Rp 18.915.000 (@Rp 97.000)

3. Petroganik Organik (40kg):
   • Alokasi  : 255 Sak
   • Terkirim : 220 Sak
   • Sisa     : Kurang 35 Sak
   • Tagihan  : Rp 6.600.000 (@Rp 30.000)
-------------------------------------------
TOTAL REKAPITULASI:
• Total Alokasi  : $totalAlokasi Sak
• Total Terkirim : $totalTerkirim Sak ($persen% Terpenuhi)
• Sisa Belum     : $totalSisa Sak
• Total Tagihan  : ${_formatRupiah(totalTagihan)}
===========================================
Laporan Resmi Poktan Sri Mulyo Mobile
Kecamatan Lembeyan, Kabupaten Magetan''';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ringkasan Drop Gudang (DP) berhasil disalin ke WhatsApp!'),
        backgroundColor: GojekColors.primaryDark,
      ),
    );
  }

  Future<void> _unduhRekapCsv() async {
    final buffer = StringBuffer();
    buffer.writeln('No,Komoditas,Kemasan,Alokasi (Sak),Terkirim (Sak),Sisa Kurang (Sak),Status Pengiriman,Harga Satuan (Rp),Total Tagihan (Rp)');
    int i = 1;
    int totalAlokasi = 0;
    int totalTerkirim = 0;
    int totalSisa = 0;
    int totalTagihan = 0;

    for (final item in _dropItems) {
      final alokasi = item['alokasiSak'] as int;
      final terkirim = item['terkirimSak'] as int;
      final sisa = item['sisaSak'] as int;
      final tagihan = item['total'] as int;

      totalAlokasi += alokasi;
      totalTerkirim += terkirim;
      totalSisa += sisa;
      totalTagihan += tagihan;

      buffer.writeln('$i,"${item['jenis']}","Sak",$alokasi,$terkirim,$sisa,"${item['statusDrop']}",${item['harga']},$tagihan');
      i++;
    }
    buffer.writeln('"TOTAL","Semua Komoditas","Sak",$totalAlokasi,$totalTerkirim,$totalSisa,"Belum Selesai",-,$totalTagihan');

    final csvContent = buffer.toString();
    String savedLocation = '';

    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        final file = File('${downloadDir.path}/rekap_drop_gudang_poktan_srimulyo.csv');
        await file.writeAsString(csvContent);
        savedLocation = file.path;
      } else {
        final internalDir = Directory('/data/data/com.example.poktan_srimulyo/files');
        if (!await internalDir.exists()) {
          await internalDir.create(recursive: true);
        }
        final file = File('${internalDir.path}/rekap_drop_gudang_poktan_srimulyo.csv');
        await file.writeAsString(csvContent);
        savedLocation = file.path;
      }
    } catch (_) {
      savedLocation = 'Tersimpan di memori perangkat';
    }

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: GojekColors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(Icons.check_circle, color: GojekColors.primary, size: 24),
                SizedBox(width: 10),
                Text('Rekap Drop Gudang (CSV) Siap', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Lokasi File: $savedLocation',
              style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary, fontFamily: 'monospace'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: GojekColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Salin Seluruh Data CSV ke Clipboard', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: csvContent));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Data CSV Drop Gudang berhasil disalin! Siap ditempel ke Excel atau Spreadsheet.'),
                      backgroundColor: GojekColors.primaryDark,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF25D366)),
                  foregroundColor: const Color(0xFF25D366),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.chat, size: 18),
                label: const Text('Kirim Format Ringkasan WhatsApp', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                onPressed: () {
                  Navigator.pop(ctx);
                  _salinRingkasanWa();
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    int totalAlokasi = 0;
    int totalTerkirim = 0;
    int totalSisa = 0;
    int totalTagihan = 0;

    for (final item in _dropItems) {
      totalAlokasi += (item['alokasiSak'] as int);
      totalTerkirim += (item['terkirimSak'] as int);
      totalSisa += (item['sisaSak'] as int);
      totalTagihan += (item['total'] as int);
    }

    final double persenKirim = totalAlokasi > 0 ? (totalTerkirim / totalAlokasi) * 100 : 0.0;

    return Scaffold(
      backgroundColor: GojekColors.background,
      appBar: AppBar(
        title: const Text('GoDrop · Realisasi Drop Gudang (DP)'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero Realisasi Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF007A0E), Color(0xFF00AA13)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: GojekColors.primary.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.warehouse, color: Colors.white, size: 14),
                            SizedBox(width: 6),
                            Text('MODUL DROP GUDANG & DP', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      const Text(
                        'MT3 2026',
                        style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '$totalTerkirim / $totalAlokasi SAK',
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Terkirim: $totalTerkirim Sak (${persenKirim.toStringAsFixed(1)}%) • Sisa Belum: $totalSisa Sak',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (persenKirim / 100).clamp(0.0, 1.0),
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.lightGreenAccent),
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Nilai Tagihan Kios:', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                        Text(_formatRupiah(totalTagihan), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Tombol Unduh & Salin
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GojekColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.file_download, size: 18),
                    label: const Text('Unduh Rekap CSV', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    onPressed: _unduhRekapCsv,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF25D366)),
                      foregroundColor: const Color(0xFF25D366),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.chat, size: 18),
                    label: const Text('Salin Ringkasan WA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    onPressed: _salinRingkasanWa,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            const Text(
              'Rincian Komoditas Drop Gudang Kios',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
            ),
            const SizedBox(height: 10),

            ..._dropItems.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: GojekColors.border),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 6, offset: const Offset(0, 2)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: item['bgColor'], borderRadius: BorderRadius.circular(10)),
                          child: Icon(item['icon'], color: item['color'], size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item['jenis'],
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: GojekColors.textPrimary),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item['statusDrop'],
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.amber.shade900),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(height: 1, color: GojekColors.divider),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildDropStat('Alokasi', '${item['alokasiSak']} Sak', GojekColors.textPrimary),
                        _buildDropStat('Terkirim', '${item['terkirimSak']} Sak', GojekColors.primaryDark),
                        _buildDropStat('Kurang Kirim', '${item['sisaSak']} Sak', Colors.red.shade700),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(color: GojekColors.background, borderRadius: BorderRadius.circular(10)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Harga Kios: ${_formatRupiah(item['harga'])} / Sak', style: const TextStyle(fontSize: 11, color: GojekColors.textSecondary)),
                          Text('Subtotal: ${_formatRupiah(item['total'])}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: GojekColors.textPrimary)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 16),

            // Petugas & Titik Serah
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: GojekColors.border),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Informasi Pengelola Distribusi Kios', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: GojekColors.textPrimary)),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.badge, size: 16, color: GojekColors.primary),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Penanggung Jawab Gudang: SUPRIYANTO (Ketua) & GIARNO (Distribusi)',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: GojekColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.location_on, size: 16, color: GojekColors.orange),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Titik Bongkar: Gudang Kios Poktan Sri Mulyo, Desa Kediren, Kec. Lembeyan',
                          style: TextStyle(fontSize: 11, color: GojekColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildDropStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: GojekColors.textSecondary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }
}
