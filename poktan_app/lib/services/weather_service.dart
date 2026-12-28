import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

class DailyForecast {
  final String dayLabel;
  final int code;
  final int tempMax;
  final int tempMin;

  const DailyForecast({
    required this.dayLabel,
    required this.code,
    required this.tempMax,
    required this.tempMin,
  });
}

class WeatherData {
  final int tempC;
  final int humidity;
  final int windKmh;
  final int weatherCode;
  final bool isLive;
  final List<DailyForecast> daily;

  const WeatherData({
    required this.tempC,
    required this.humidity,
    required this.windKmh,
    required this.weatherCode,
    required this.isLive,
    required this.daily,
  });

  String get conditionText {
    if (weatherCode == 0) return 'Cerah';
    if (weatherCode <= 3) return 'Cerah Berawan';
    if (weatherCode == 45 || weatherCode == 48) return 'Berkabut';
    if (weatherCode >= 51 && weatherCode <= 67) return 'Hujan Ringan';
    if (weatherCode >= 80 && weatherCode <= 82) return 'Hujan Sedang';
    if (weatherCode >= 95) return 'Hujan Petir';
    return 'Berawan';
  }

  String get farmingAdvice {
    if (weatherCode >= 51) {
      return 'Potensi hujan — tunda pemupukan tabur agar pupuk tidak larut.';
    }
    if (tempC >= 33) {
      return 'Suhu cukup terik — lakukan pemupukan pagi atau sore hari.';
    }
    return 'Cuaca mendukung — ideal untuk pemupukan & perawatan tanaman.';
  }
}

class WeatherService extends ChangeNotifier {
  static final WeatherService _instance = WeatherService._internal();
  factory WeatherService() => _instance;
  WeatherService._internal();

  // Koordinat Desa Kediren, Kec. Lembeyan, Kab. Magetan
  static const _url =
      'https://api.open-meteo.com/v1/forecast?latitude=-7.734&longitude=111.425'
      '&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m'
      '&daily=weather_code,temperature_2m_max,temperature_2m_min'
      '&timezone=Asia%2FJakarta&forecast_days=4';

  WeatherData _data = const WeatherData(
    tempC: 29,
    humidity: 72,
    windKmh: 11,
    weatherCode: 2,
    isLive: false,
    daily: [
      DailyForecast(dayLabel: 'Besok', code: 2, tempMax: 31, tempMin: 23),
      DailyForecast(dayLabel: 'Lusa', code: 61, tempMax: 29, tempMin: 22),
      DailyForecast(dayLabel: 'H+3', code: 1, tempMax: 31, tempMin: 23),
    ],
  );

  WeatherData get data => _data;

  Future<void> fetchWeather() async {
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
      final req = await client.getUrl(Uri.parse(_url));
      final res = await req.close().timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return;
      final body = await res.transform(utf8.decoder).join();
      client.close(force: true);
      final json = jsonDecode(body) as Map<String, dynamic>;
      final cur = json['current'] as Map<String, dynamic>?;
      final daily = json['daily'] as Map<String, dynamic>?;
      if (cur == null) return;

      final List<DailyForecast> forecast = [];
      if (daily != null) {
        final times = (daily['time'] as List?) ?? [];
        final codes = (daily['weather_code'] as List?) ?? [];
        final maxs = (daily['temperature_2m_max'] as List?) ?? [];
        final mins = (daily['temperature_2m_min'] as List?) ?? [];
        const labels = ['Hari Ini', 'Besok', 'Lusa', 'H+3'];
        for (int i = 1; i < times.length && i < 4; i++) {
          forecast.add(DailyForecast(
            dayLabel: labels[i],
            code: (codes[i] as num?)?.toInt() ?? 2,
            tempMax: (maxs[i] as num?)?.round() ?? 30,
            tempMin: (mins[i] as num?)?.round() ?? 22,
          ));
        }
      }

      _data = WeatherData(
        tempC: (cur['temperature_2m'] as num?)?.round() ?? 29,
        humidity: (cur['relative_humidity_2m'] as num?)?.round() ?? 72,
        windKmh: (cur['wind_speed_10m'] as num?)?.round() ?? 11,
        weatherCode: (cur['weather_code'] as num?)?.toInt() ?? 2,
        isLive: true,
        daily: forecast.isNotEmpty ? forecast : _data.daily,
      );
      notifyListeners();
    } catch (_) {
      // Keep fallback quietly
    }
  }
}
