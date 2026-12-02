import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Animasi pembuka sebelum halaman login: matahari terbit di atas sawah,
/// padi bergoyang, logo Poktan muncul memantul, lalu judul & progress.
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;
  const SplashScreen({super.key, required this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
  late final AnimationController _sway =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _intro.forward().whenComplete(() {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _sway.dispose();
    super.dispose();
  }

  Animation<double> _seg(double a, double b, [Curve c = Curves.easeOut]) =>
      CurvedAnimation(parent: _intro, curve: Interval(a, b, curve: c));

  @override
  Widget build(BuildContext context) {
    final sunRise = _seg(0.0, 0.45, Curves.easeOutCubic);
    final logo = _seg(0.25, 0.6, Curves.elasticOut);
    final title = _seg(0.5, 0.8);
    final progress = _seg(0.55, 1.0, Curves.easeInOut);

    return Scaffold(
      body: AnimatedBuilder(
        animation: Listenable.merge([_intro, _sway]),
        builder: (context, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _SawahPainter(sunRise.value, _sway.value)),
              SafeArea(
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    Transform.scale(
                      scale: logo.value.clamp(0.0, 1.2),
                      child: Container(
                        width: 128,
                        height: 128,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 10)),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(32),
                          child: Image.asset('assets/icon/app_icon.png', fit: BoxFit.cover),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Opacity(
                      opacity: title.value,
                      child: Transform.translate(
                        offset: Offset(0, 20 * (1 - title.value)),
                        child: const Column(
                          children: [
                            Text('POKTAN SRI MULYO',
                                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2,
                                    shadows: [Shadow(color: Colors.black38, blurRadius: 8)])),
                            SizedBox(height: 6),
                            Text('Kelompok Tani · Desa Kediren',
                                style: TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(flex: 4),
                    Opacity(
                      opacity: title.value,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 80),
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: progress.value,
                                minHeight: 6,
                                backgroundColor: Colors.white24,
                                valueColor: const AlwaysStoppedAnimation(Color(0xFFFFC425)),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text('Menyiapkan data alokasi pupuk...',
                                style: TextStyle(fontSize: 11, color: Colors.white70)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SawahPainter extends CustomPainter {
  final double rise; // 0..1 matahari terbit
  final double sway; // 0..1 goyangan padi
  _SawahPainter(this.rise, this.sway);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Langit fajar -> pagi
    final sky = Color.lerp(const Color(0xFF0B3D2E), const Color(0xFF00AA13), rise)!;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky, Color.lerp(const Color(0xFF1B5E20), const Color(0xFFFFD54F), rise * 0.6)!],
        ).createShader(Offset.zero & size),
    );

    // Matahari terbit
    final sunY = h * (0.78 - 0.3 * rise);
    final sunC = Offset(w / 2, sunY);
    canvas.drawCircle(sunC, w * 0.42, Paint()..color = const Color(0xFFFFE082).withValues(alpha: 0.25 * rise));
    canvas.drawCircle(sunC, w * 0.22, Paint()..color = const Color(0xFFFFC425));
    final ray = Paint()
      ..color = const Color(0xFFFFE082).withValues(alpha: rise)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8 + rise * 0.6;
      canvas.drawLine(sunC + Offset(math.cos(a), math.sin(a)) * w * 0.26,
          sunC + Offset(math.cos(a), math.sin(a)) * w * 0.31, ray);
    }

    // Sawah berundak
    final layers = [
      (0.70, const Color(0xFF8BC34A)),
      (0.78, const Color(0xFF4CAF50)),
      (0.87, const Color(0xFF2E7D32)),
    ];
    for (final (y, c) in layers) {
      final p = Path()
        ..moveTo(0, h * y)
        ..quadraticBezierTo(w / 2, h * (y - 0.06), w, h * y)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(p, Paint()..color = c);
    }

    // Batang padi bergoyang
    final stalk = Paint()
      ..color = const Color(0xFF9CCC65)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final grain = Paint()..color = const Color(0xFFFFCA28);
    final rnd = math.Random(7);
    for (var i = 0; i < 26; i++) {
      final x = rnd.nextDouble() * w;
      final base = h * (0.9 + rnd.nextDouble() * 0.1);
      final len = 50 + rnd.nextDouble() * 40;
      final bend = (sway - 0.5) * 24 + rnd.nextDouble() * 6;
      final tip = Offset(x + bend, base - len);
      final path = Path()
        ..moveTo(x, base)
        ..quadraticBezierTo(x, base - len * 0.6, tip.dx, tip.dy);
      canvas.drawPath(path, stalk);
      for (var g = 0; g < 4; g++) {
        canvas.drawOval(Rect.fromCenter(center: tip + Offset(bend * 0.1 * g, g * 7.0), width: 6, height: 9), grain);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SawahPainter old) => old.rise != rise || old.sway != sway;
}
