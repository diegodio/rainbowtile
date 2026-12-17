import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../game/rainbow_color.dart';
import 'city_painter.dart';

/// A cidade animada (nuvens, carros, janelas). Com [animate] falso ela fica
/// parada, mas continua mudando de cor quando [levels] muda.
class CityScene extends StatefulWidget {
  const CityScene({super.key, required this.levels, this.animate = true});

  final ValueListenable<List<double>> levels;
  final bool animate;

  @override
  State<CityScene> createState() => _CitySceneState();
}

class _CitySceneState extends State<CityScene> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(8);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final dt = (elapsed - _last).inMicroseconds / 1e6;
      _last = elapsed;
      // Um quadro longo (aba em segundo plano) não faz os carros saltarem.
      _time.value += dt.clamp(0.0, 0.1);
    });
    if (widget.animate) _ticker.start();
  }

  @override
  void didUpdateWidget(CityScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!widget.animate && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: CityPainter(levels: widget.levels, time: _time),
        size: Size.infinite,
      ),
    );
  }
}

/// Partículas que caem sobre a cidade quando ela ganha uma cor.
class ColorBurst extends StatelessWidget {
  const ColorBurst({super.key, required this.progress, required this.color});

  /// 0 a 1, do começo ao fim da animação.
  final Animation<double> progress;
  final RainbowColor color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _BurstPainter(progress, color.color),
        size: Size.infinite,
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  static const int _count = 70;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    final rng = Random(color.toARGB32());
    final paint = Paint();
    for (var i = 0; i < _count; i++) {
      final start = rng.nextDouble() * 0.45;
      final life = 0.4 + rng.nextDouble() * 0.15;
      final local = ((t - start) / life);
      final x0 = rng.nextDouble() * size.width;
      final drift = (rng.nextDouble() - 0.5) * 60;
      final r = 2.5 + rng.nextDouble() * 4;
      final light = rng.nextBool();
      if (local <= 0 || local >= 1) continue;
      final eased = Curves.easeOutCubic.transform(local);
      final y = size.height * (0.05 + 0.65 * eased);
      final fade = local < 0.2 ? local / 0.2 : 1 - (local - 0.2) / 0.8;
      paint.color = (light ? Color.lerp(color, Colors.white, 0.6)! : color).withValues(alpha: fade.clamp(0.0, 1.0));
      final pos = Offset(x0 + drift * eased + sin(local * 8 + i) * 6, y);
      // estrelinha de quatro pontas
      final path = Path()
        ..moveTo(pos.dx, pos.dy - r * 2)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx + r * 2, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy + r * 2)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx - r * 2, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy - r * 2)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.progress != progress || old.color != color;
}
