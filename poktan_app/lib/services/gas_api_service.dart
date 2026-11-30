import 'dart:convert';
import 'dart:io';

/// Client HTTP resmi untuk Google Apps Script (POST + 302 Redirect) & Google Sheets GViz Live API
class GasApiService {
  static const String spreadsheetId = '1c7R1klPcFSZ7W1PLaZyayZxBUOrVyLh-Lwc24Cf6CEY';
  static const String gasApiUrl =
      'https://script.google.com/macros/s/AKfycbyoJtATgF_5ESUILhf4gZvxVBdEnkTJ7qaWqmbWN8esgYTwtMJJR6bAptLuebR58zaZ/exec';

  /// Kirim POST JSON ke Google Apps Script Web App dan ikuti redirect 302 -> GET secara penuh
  static Future<Map<String, dynamic>> post(
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 22),
  }) async {
    final client = HttpClient();
    client.connectionTimeout = timeout;

    try {
      final uri = Uri.parse(gasApiUrl);
      final req = await client.postUrl(uri).timeout(timeout);
      req.followRedirects = false;
      req.headers.set(HttpHeaders.contentTypeHeader, 'text/plain; charset=utf-8');
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final bodyBytes = utf8.encode(json.encode(payload));
      req.add(bodyBytes);

      var response = await req.close().timeout(timeout);

      // Google Apps Script selalu membalas POST dengan HTTP 302 ke script.googleusercontent.com
      int redirectCount = 0;
      while ((response.statusCode == 301 ||
              response.statusCode == 302 ||
              response.statusCode == 303 ||
              response.statusCode == 307 ||
              response.statusCode == 308) &&
          redirectCount < 5) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (location == null || location.isEmpty) {
          throw Exception('Redirect tanpa alamat tujuan dari server Google.');
        }
        final nextUri = uri.resolve(location);
        final getReq = await client.getUrl(nextUri).timeout(timeout);
        getReq.followRedirects = false;
        getReq.headers.set(HttpHeaders.acceptHeader, 'application/json');
        response = await getReq.close().timeout(timeout);
        redirectCount++;
      }

      final respText = await response.transform(utf8.decoder).join().timeout(timeout);
      if (response.statusCode != 200) {
        throw Exception('Server Google mengembalikan status HTTP ${response.statusCode}');
      }

      final trimmed = respText.trim();
      if (trimmed.isEmpty || (!trimmed.startsWith('{') && !trimmed.startsWith('['))) {
        throw Exception('Respons server bukan JSON yang valid.');
      }

      final decoded = json.decode(trimmed);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return {'sukses': false, 'pesan': 'Format respons server tidak dikenali.'};
    } finally {
      client.close(force: true);
    }
  }

  /// Ambil data live langsung dari Google Sheets GViz API (dengan cache-buster agar selalu real-time)
  static Future<List<List<String>>> fetchGvizRows({
    required String sheetName,
    required String range,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final client = HttpClient();
    client.connectionTimeout = timeout;

    try {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final encodedSheet = Uri.encodeComponent(sheetName);
      final encodedRange = Uri.encodeComponent(range);
      final url = Uri.parse(
        'https://docs.google.com/spreadsheets/d/$spreadsheetId/gviz/tq?tqx=out:json&sheet=$encodedSheet&range=$encodedRange&headers=0&_=$ts',
      );

      final request = await client.getUrl(url).timeout(timeout);
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close().timeout(timeout);

      if (response.statusCode != 200) {
        throw Exception('GViz HTTP ${response.statusCode}');
      }

      final text = await response.transform(utf8.decoder).join().timeout(timeout);
      final startIdx = text.indexOf('{');
      final endIdx = text.lastIndexOf('}');
      if (startIdx == -1 || endIdx == -1 || endIdx <= startIdx) {
        throw Exception('Format respons GViz tidak valid');
      }

      final cleanJson = text.substring(startIdx, endIdx + 1);
      final data = json.decode(cleanJson) as Map<String, dynamic>;

      final table = data['table'] as Map<String, dynamic>?;
      final rows = table?['rows'] as List<dynamic>? ?? [];

      final List<List<String>> result = [];
      for (final r in rows) {
        final c = (r as Map<String, dynamic>)['c'] as List<dynamic>? ?? [];
        final List<String> cols = [];
        for (final cell in c) {
          if (cell == null) {
            cols.add('');
          } else {
            final map = cell as Map<String, dynamic>;
            if (map['f'] != null && map['f'].toString().trim().isNotEmpty) {
              cols.add(map['f'].toString().trim());
            } else if (map['v'] != null) {
              cols.add(map['v'].toString().trim());
            } else {
              cols.add('');
            }
          }
        }
        result.add(cols);
      }
      return result;
    } finally {
      client.close(force: true);
    }
  }
}
