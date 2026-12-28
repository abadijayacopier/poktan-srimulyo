import 'package:flutter/material.dart';
import '../services/weather_service.dart';

class SmartFarmWeatherCard extends StatelessWidget {
  final WeatherData weather;
  final VoidCallback? onRefresh;

  const SmartFarmWeatherCard({
    super.key,
    required this.weather,
    this.onRefresh,
  });

  IconData _iconForCode(int code) {
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code <= 3) return Icons.wb_cloudy_rounded;
    if (code == 45 || code == 48) return Icons.foggy;
    if (code >= 51 && code <= 82) return Icons.grain_rounded;
    if (code >= 95) return Icons.thunderstorm_rounded;
    return Icons.cloud_rounded;
  }

  Color _iconColorForCode(int code) {
    if (code == 0) return const Color(0xFFFFD54F);
    if (code <= 3) return const Color(0xFFFFE082);
    if (code >= 51) return const Color(0xFF81D4FA);
    return Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  _iconForCode(weather.weatherCode),
                  color: _iconColorForCode(weather.weatherCode),
                  size: 32,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${weather.tempC}°C',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          margin: const EdgeInsets.only(top: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            weather.conditionText,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.water_drop_outlined, size: 13, color: Colors.white70),
                        const SizedBox(width: 3),
                        Text('${weather.humidity}%', style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 12),
                        const Icon(Icons.air_rounded, size: 13, color: Colors.white70),
                        const SizedBox(width: 3),
                        Text('${weather.windKmh} km/j', style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600)),
                        const Spacer(),
                        if (weather.isLive)
                          const Text('● Live', style: TextStyle(fontSize: 10, color: Color(0xFF86EFAC), fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (weather.daily.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: weather.daily.map((d) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(d.dayLabel, style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 5),
                      Icon(_iconForCode(d.code), size: 15, color: _iconColorForCode(d.code)),
                      const SizedBox(width: 4),
                      Text('${d.tempMax}°/${d.tempMin}°', style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w700)),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.eco_rounded, size: 14, color: Color(0xFF86EFAC)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  weather.farmingAdvice,
                  style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
