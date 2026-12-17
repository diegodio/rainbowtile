import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../game/rainbow_color.dart';

/// Desenha a cidade da tela inicial e o arco-íris por cima dela, inteiramente
/// com formas geométricas.
///
/// Cada elemento pertence a uma das sete cores. Enquanto a fase daquela cor
/// não foi vencida, ele aparece em tons de cinza; [levels] vai de 0 (cinza) a
/// 1 (colorido) por cor, e anima de 0 a 1 quando a cor é conquistada.
///
/// O que cada cor pinta:
/// - vermelho: prédios de tijolo, telhados, carro vermelho, flores vermelhas
/// - laranja: casas, troncos das árvores, luz dos postes, toldos
/// - amarelo: sol, janelas acesas, táxi, faixas da rua, prédios amarelos
/// - verde: árvores, grama, ônibus verde
/// - azul: céu, torres de vidro, carro azul, vidros dos carros
/// - anil: montanhas do fundo, prédios distantes, prédios anil, scooter
/// - violeta: montanhas da frente, prédios violeta, flores violeta
class CityPainter extends CustomPainter {
  CityPainter({required this.levels, required this.time})
      : super(repaint: Listenable.merge([levels, time]));

  /// Uma posição por cor, na ordem de [RainbowColor.values], de 0 a 1.
  final ValueListenable<List<double>> levels;

  /// Segundos desde o início, para nuvens, carros e janelas.
  final ValueListenable<double> time;

  static _CityLayout? _cache;

  double _lv(RainbowColor c) => levels.value[c.index];
  Color _c(RainbowColor c, Color base) => reveal(base, _lv(c));

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final layout = _cache != null && _cache!.size == size ? _cache! : (_cache = _CityLayout(size));
    final t = time.value;
    final p = Paint()..isAntiAlias = true;

    _sky(canvas, layout, p);
    _sun(canvas, layout, p, t);
    _clouds(canvas, layout, p, t, far: true);
    _mountains(canvas, layout, p);
    _rainbow(canvas, layout, p);
    _clouds(canvas, layout, p, t, far: false);
    _farSkyline(canvas, layout, p);
    _buildings(canvas, layout, p, t);
    _street(canvas, layout, p);
    _trees(canvas, layout, p, t);
    _lamps(canvas, layout, p, t);
    _cars(canvas, layout, p, t);
    _grass(canvas, layout, p);
    _birds(canvas, layout, p, t);
  }

  // ---- céu, sol e nuvens -------------------------------------------------

  void _sky(Canvas canvas, _CityLayout l, Paint p) {
    final rect = Offset.zero & l.size;
    p.shader = ui.Gradient.linear(
      rect.topCenter,
      Offset(0, l.groundY),
      [
        _c(RainbowColor.blue, const Color(0xFF4F9EEB)),
        _c(RainbowColor.blue, const Color(0xFFBFE1FF)),
      ],
    );
    canvas.drawRect(rect, p);
    p.shader = null;
  }

  void _sun(Canvas canvas, _CityLayout l, Paint p, double t) {
    final c = l.sunCenter;
    final r = l.sunRadius;
    final yellow = _c(RainbowColor.yellow, const Color(0xFFFFD43B));
    p.color = yellow.withValues(alpha: 0.22);
    canvas.drawCircle(c, r * 1.9, p);
    p.color = yellow.withValues(alpha: 0.35);
    canvas.drawCircle(c, r * 1.4, p);
    p
      ..color = yellow
      ..strokeWidth = r * 0.12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 + t * 0.15;
      final d = Offset(cos(a), sin(a));
      canvas.drawLine(c + d * r * 1.25, c + d * r * 1.6, p);
    }
    p.style = PaintingStyle.fill;
    canvas.drawCircle(c, r, p);
    p.color = _c(RainbowColor.yellow, const Color(0xFFFFF3A6));
    canvas.drawCircle(c - Offset(r * 0.3, r * 0.3), r * 0.35, p);
  }

  void _clouds(Canvas canvas, _CityLayout l, Paint p, double t, {required bool far}) {
    for (final cloud in l.clouds) {
      if (cloud.far != far) continue;
      final span = l.size.width + cloud.width * 2;
      final x = (cloud.x + t * cloud.speed) % span - cloud.width;
      p.color = const Color(0xFFFFFFFF).withValues(alpha: far ? 0.7 : 0.92);
      for (final (offset, radius) in cloud.puffs) {
        canvas.drawCircle(Offset(x + offset.dx, cloud.y + offset.dy), radius, p);
      }
    }
  }

  // ---- fundo: montanhas, arco-íris, prédios distantes --------------------

  void _mountains(Canvas canvas, _CityLayout l, Paint p) {
    p.color = _c(RainbowColor.indigo, const Color(0xFF9EA3EA));
    canvas.drawPath(l.mountainsBack, p);
    p.color = _c(RainbowColor.violet, const Color(0xFFB083DD));
    canvas.drawPath(l.mountainsFront, p);
    // neve nos picos
    p.color = const Color(0xFFF4F4F6);
    canvas.drawPath(l.snowCaps, p);
  }

  /// Uma faixa só, pintada com um degradê radial: cada cor se mistura com a
  /// vizinha, e as bordas de dentro e de fora somem aos poucos.
  void _rainbow(Canvas canvas, _CityLayout l, Paint p) {
    final outer = l.rainbowRadius;
    final count = RainbowColor.values.length;
    final width = l.rainbowBand * count;
    final inner = outer - width;
    final feather = l.rainbowBand * 0.9;
    final colors = <Color>[];
    final stops = <double>[];
    Color band(RainbowColor c) {
      final level = _lv(c);
      return reveal(c.color, level).withValues(alpha: 0.38 + 0.5 * level);
    }

    // de dentro (violeta) para fora (vermelho)
    final ordered = RainbowColor.values.reversed.toList();
    colors.add(band(ordered.first).withValues(alpha: 0));
    stops.add((inner - feather) / (outer + feather));
    for (var i = 0; i < count; i++) {
      colors.add(band(ordered[i]));
      stops.add((inner + l.rainbowBand * (i + 0.5)) / (outer + feather));
    }
    colors.add(band(ordered.last).withValues(alpha: 0));
    stops.add(1.0);

    p
      ..shader = ui.Gradient.radial(l.rainbowCenter, outer + feather, colors, stops)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width + feather * 2
      ..strokeCap = StrokeCap.butt
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    final radius = (inner + outer) / 2;
    canvas.drawArc(Rect.fromCircle(center: l.rainbowCenter, radius: radius), pi, pi, false, p);
    p
      ..shader = null
      ..maskFilter = null
      ..style = PaintingStyle.fill;
  }

  void _farSkyline(Canvas canvas, _CityLayout l, Paint p) {
    p.color = _c(RainbowColor.indigo, const Color(0xFFA9ADE6));
    for (final r in l.farBuildings) {
      canvas.drawRect(r, p);
    }
    p.color = _c(RainbowColor.indigo, const Color(0xFFCDD0F5));
    for (final r in l.farWindows) {
      canvas.drawRect(r, p);
    }
  }

  // ---- prédios -----------------------------------------------------------

  void _buildings(Canvas canvas, _CityLayout l, Paint p, double t) {
    final lit = _c(RainbowColor.yellow, const Color(0xFFFFE27A));
    final twinkleStep = (t / 4).floor();
    for (final b in l.buildings) {
      final facade = _c(b.category, b.facade);
      final shade = Color.lerp(facade, const Color(0xFF000000), 0.18)!;
      p.color = facade;
      canvas.drawRect(b.rect, p);
      // sombra do lado direito, dá volume
      p.color = shade;
      canvas.drawRect(Rect.fromLTRB(b.rect.right - b.rect.width * 0.12, b.rect.top, b.rect.right, b.rect.bottom), p);

      if (b.roof != null) {
        p.color = _c(RainbowColor.red, const Color(0xFFC8423C));
        canvas.drawPath(b.roof!, p);
      } else {
        // platibanda
        p.color = shade;
        canvas.drawRect(Rect.fromLTWH(b.rect.left - 2, b.rect.top - 4, b.rect.width + 4, 5), p);
      }

      final unlit = Color.lerp(facade, const Color(0xFF1E2430), 0.55)!;
      for (var i = 0; i < b.windows.length; i++) {
        final w = b.windows[i];
        final on = b.glass ? false : (_hash(b.seed + i * 31) < 0.5) != (_hash(b.seed * 7 + i + twinkleStep * 131) < 0.06);
        if (b.glass) {
          p.color = _c(RainbowColor.blue, i.isEven ? const Color(0xFFA9D6FF) : const Color(0xFF7DB9F2));
        } else {
          p.color = on ? lit : unlit;
        }
        canvas.drawRect(w, p);
      }

      if (b.awning != null) {
        final a = b.awning!;
        final stripes = 6;
        final sw = a.width / stripes;
        for (var s = 0; s < stripes; s++) {
          p.color = s.isEven ? _c(RainbowColor.orange, const Color(0xFFF08A3C)) : const Color(0xFFF7F7F7);
          canvas.drawRect(Rect.fromLTWH(a.left + s * sw, a.top, sw + 0.5, a.height), p);
        }
      }

      // porta
      p.color = const Color(0xFF3B3F47);
      canvas.drawRect(b.door, p);
    }
  }

  // ---- rua, árvores, postes, carros, grama -------------------------------

  void _street(Canvas canvas, _CityLayout l, Paint p) {
    final w = l.size.width;
    p.color = const Color(0xFFD6D6D6);
    canvas.drawRect(Rect.fromLTRB(0, l.groundY, w, l.streetTop), p);
    p.color = const Color(0xFFB9B9B9);
    canvas.drawRect(Rect.fromLTRB(0, l.streetTop - 3, w, l.streetTop), p);
    p.color = const Color(0xFF575B63);
    canvas.drawRect(Rect.fromLTRB(0, l.streetTop, w, l.streetBottom), p);
    p.color = _c(RainbowColor.yellow, const Color(0xFFFFD43B));
    final mid = (l.streetTop + l.streetBottom) / 2;
    final dash = max(18.0, w * 0.04);
    for (var x = -dash / 2; x < w; x += dash * 2) {
      canvas.drawRect(Rect.fromLTWH(x, mid - 2, dash, 4), p);
    }
    p.color = const Color(0xFFCFCFCF);
    canvas.drawRect(Rect.fromLTRB(0, l.streetBottom, w, l.streetBottom + 4), p);
  }

  void _trees(Canvas canvas, _CityLayout l, Paint p, double t) {
    final trunk = _c(RainbowColor.orange, const Color(0xFF9A6434));
    final leafDark = _c(RainbowColor.green, const Color(0xFF3E9A4E));
    final leafLight = _c(RainbowColor.green, const Color(0xFF64C26A));
    for (final tree in l.trees) {
      final sway = sin(t * 1.3 + tree.phase) * tree.radius * 0.06;
      p.color = trunk;
      canvas.drawRect(
          Rect.fromLTWH(tree.base.dx - tree.radius * 0.14, tree.base.dy - tree.radius * 1.6, tree.radius * 0.28, tree.radius * 1.6), p);
      final top = tree.base - Offset(-sway, tree.radius * 2.1);
      p.color = leafDark;
      canvas.drawCircle(top + Offset(-tree.radius * 0.55, tree.radius * 0.25), tree.radius * 0.75, p);
      canvas.drawCircle(top + Offset(tree.radius * 0.55, tree.radius * 0.25), tree.radius * 0.75, p);
      p.color = leafLight;
      canvas.drawCircle(top, tree.radius, p);
      p.color = Color.lerp(leafLight, const Color(0xFFFFFFFF), 0.25)!;
      canvas.drawCircle(top - Offset(tree.radius * 0.3, tree.radius * 0.35), tree.radius * 0.3, p);
    }
  }

  void _lamps(Canvas canvas, _CityLayout l, Paint p, double t) {
    final glow = _c(RainbowColor.orange, const Color(0xFFFFB347));
    for (final lamp in l.lamps) {
      p.color = const Color(0xFF4A4E57);
      canvas.drawRect(Rect.fromLTWH(lamp.dx - 1.5, lamp.dy - l.lampHeight, 3, l.lampHeight), p);
      canvas.drawRect(Rect.fromLTWH(lamp.dx - 6, lamp.dy - l.lampHeight - 3, 12, 4), p);
      final bulb = Offset(lamp.dx, lamp.dy - l.lampHeight + 4);
      final pulse = 0.25 + 0.08 * sin(t * 2 + lamp.dx);
      p.color = glow.withValues(alpha: pulse);
      canvas.drawCircle(bulb, 11, p);
      p.color = glow;
      canvas.drawCircle(bulb, 4, p);
    }
  }

  void _cars(Canvas canvas, _CityLayout l, Paint p, double t) {
    final glass = _c(RainbowColor.blue, const Color(0xFFBFE3FF));
    for (final car in l.cars) {
      final span = l.size.width + car.length * 2;
      var x = (car.x + t * car.speed) % span - car.length;
      if (car.speed < 0) x = span - ((car.x - t * car.speed) % span) - car.length;
      final body = _c(car.category, car.color);
      final h = car.length * (car.bus ? 0.42 : 0.3);
      final bottom = car.laneY;
      final rect = Rect.fromLTWH(x, bottom - h, car.length, h * 0.62);
      p.color = body;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(h * 0.18)), p);
      if (car.bus) {
        final cabin = Rect.fromLTWH(x + 2, bottom - h * 1.32, car.length - 4, h * 0.75);
        canvas.drawRRect(RRect.fromRectAndRadius(cabin, Radius.circular(h * 0.15)), p);
        p.color = glass;
        final n = 5;
        final ww = (car.length - 12) / n;
        for (var i = 0; i < n; i++) {
          canvas.drawRect(Rect.fromLTWH(x + 6 + i * ww, bottom - h * 1.2, ww - 4, h * 0.38), p);
        }
      } else {
        final dir = car.speed >= 0 ? 1.0 : -1.0;
        final cabin = Path()
          ..moveTo(x + car.length * (dir > 0 ? 0.18 : 0.22), bottom - h)
          ..lineTo(x + car.length * (dir > 0 ? 0.3 : 0.32), bottom - h * 1.55)
          ..lineTo(x + car.length * (dir > 0 ? 0.68 : 0.7), bottom - h * 1.55)
          ..lineTo(x + car.length * (dir > 0 ? 0.82 : 0.78), bottom - h)
          ..close();
        canvas.drawPath(cabin, p);
        p.color = glass;
        canvas.drawRect(Rect.fromLTWH(x + car.length * 0.33, bottom - h * 1.45, car.length * 0.15, h * 0.4), p);
        canvas.drawRect(Rect.fromLTWH(x + car.length * 0.52, bottom - h * 1.45, car.length * 0.15, h * 0.4), p);
        if (car.taxi) {
          p.color = const Color(0xFF2B2B2B);
          canvas.drawRect(Rect.fromLTWH(x + car.length * 0.42, bottom - h * 1.75, car.length * 0.16, h * 0.2), p);
        }
      }
      p.color = const Color(0xFF26282C);
      final r = h * 0.24;
      canvas.drawCircle(Offset(x + car.length * 0.22, bottom - r * 0.6), r, p);
      canvas.drawCircle(Offset(x + car.length * 0.78, bottom - r * 0.6), r, p);
      p.color = const Color(0xFF9A9A9A);
      canvas.drawCircle(Offset(x + car.length * 0.22, bottom - r * 0.6), r * 0.4, p);
      canvas.drawCircle(Offset(x + car.length * 0.78, bottom - r * 0.6), r * 0.4, p);
    }
  }

  void _grass(Canvas canvas, _CityLayout l, Paint p) {
    final w = l.size.width;
    final top = l.streetBottom + 4;
    p.shader = ui.Gradient.linear(
      Offset(0, top),
      Offset(0, l.size.height),
      [_c(RainbowColor.green, const Color(0xFF7ACB6E)), _c(RainbowColor.green, const Color(0xFF4E9F4C))],
    );
    canvas.drawRect(Rect.fromLTRB(0, top, w, l.size.height), p);
    p.shader = null;
    for (final f in l.flowers) {
      p.color = const Color(0xFF3F7F3F);
      canvas.drawRect(Rect.fromLTWH(f.pos.dx - 0.75, f.pos.dy, 1.5, f.size * 2), p);
      p.color = _c(f.category, f.color);
      for (var k = 0; k < 5; k++) {
        final a = k * 2 * pi / 5;
        canvas.drawCircle(f.pos + Offset(cos(a), sin(a)) * f.size * 0.6, f.size * 0.5, p);
      }
      p.color = _c(RainbowColor.yellow, const Color(0xFFFFE066));
      canvas.drawCircle(f.pos, f.size * 0.35, p);
    }
  }

  void _birds(Canvas canvas, _CityLayout l, Paint p, double t) {
    p
      ..color = const Color(0xFF3A3F4A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final b in l.birds) {
      final span = l.size.width + 80;
      final x = (b.dx + t * 22) % span - 40;
      final y = b.dy + sin(t * 0.8 + b.dx) * 6;
      final flap = sin(t * 7 + b.dx) * 3;
      final path = Path()
        ..moveTo(x - 7, y - 2 + flap)
        ..quadraticBezierTo(x - 3, y - 4 + flap, x, y)
        ..quadraticBezierTo(x + 3, y - 4 + flap, x + 7, y - 2 + flap);
      canvas.drawPath(path, p);
    }
    p.style = PaintingStyle.fill;
  }

  static double _hash(int n) {
    var x = (n * 374761393 + 668265263) & 0x7fffffff;
    x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff;
    return (x & 0xffff) / 0xffff;
  }

  @override
  bool shouldRepaint(CityPainter oldDelegate) =>
      oldDelegate.levels != levels || oldDelegate.time != time;
}

// ---- geometria da cidade, calculada uma vez por tamanho de tela ----------

class _Building {
  _Building({
    required this.rect,
    required this.category,
    required this.facade,
    required this.windows,
    required this.door,
    required this.seed,
    this.roof,
    this.awning,
    this.glass = false,
  });

  final Rect rect;
  final RainbowColor category;
  final Color facade;
  final List<Rect> windows;
  final Rect door;
  final int seed;
  final Path? roof;
  final Rect? awning;
  final bool glass;
}

class _Cloud {
  _Cloud(this.x, this.y, this.width, this.speed, this.puffs, this.far);
  final double x, y, width, speed;

  /// Centro de cada bolinha (relativo à nuvem) e raio.
  final List<(Offset, double)> puffs;
  final bool far;
}

class _Tree {
  _Tree(this.base, this.radius, this.phase);
  final Offset base;
  final double radius, phase;
}

class _Car {
  _Car({
    required this.x,
    required this.laneY,
    required this.length,
    required this.speed,
    required this.category,
    required this.color,
    this.bus = false,
    this.taxi = false,
  });
  final double x, laneY, length, speed;
  final RainbowColor category;
  final Color color;
  final bool bus, taxi;
}

class _Flower {
  _Flower(this.pos, this.size, this.category, this.color);
  final Offset pos;
  final double size;
  final RainbowColor category;
  final Color color;
}

class _CityLayout {
  _CityLayout(this.size) {
    final rng = Random(2024);
    final w = size.width;
    final h = size.height;
    final unit = min(w, h);
    final portrait = h > w;
    // Alturas dos prédios e montanhas acompanham a largura em telas em pé,
    // senão eles escondem o arco-íris.
    final hs = min(h, w * 1.2);

    groundY = portrait ? h * 0.63 : h * 0.72;
    streetTop = groundY + h * 0.035;
    streetBottom = streetTop + max(36.0, h * 0.075);

    sunCenter = Offset(w * 0.82, h * 0.15);
    sunRadius = unit * 0.055;

    rainbowCenter = Offset(w * 0.5, groundY + h * 0.02);
    rainbowRadius = min(w * (portrait ? 0.62 : 0.47), groundY * 0.8);
    rainbowBand = rainbowRadius * 0.05;

    // nuvens
    for (var i = 0; i < 6; i++) {
      final far = i.isEven;
      final cw = unit * (far ? 0.16 : 0.22) * (0.8 + rng.nextDouble() * 0.5);
      final puffs = <(Offset, double)>[];
      for (var k = 0; k < 4; k++) {
        final r = cw * (0.18 + rng.nextDouble() * 0.12);
        puffs.add((Offset(cw * (k / 3) - cw * 0.1, -r * 0.4 * (k == 1 || k == 2 ? 1.4 : 0.6)), r));
      }
      clouds.add(_Cloud(
        rng.nextDouble() * (w + cw * 2),
        h * (0.06 + rng.nextDouble() * 0.28),
        cw,
        (far ? 4 : 9) + rng.nextDouble() * 5,
        puffs,
        far,
      ));
    }

    // montanhas
    mountainsBack = _ridge(rng, groundY, hs * 0.30, w, 5, peaks: true);
    mountainsFront = _ridge(rng, groundY, hs * 0.22, w, 7);
    snowCaps = Path();
    for (final peak in _peaks) {
      final s = hs * 0.025;
      snowCaps.addPath(
        Path()
          ..moveTo(peak.dx, peak.dy)
          ..lineTo(peak.dx - s * 1.2, peak.dy + s)
          ..lineTo(peak.dx + s * 1.2, peak.dy + s)
          ..close(),
        Offset.zero,
      );
    }

    // prédios do fundo
    var fx = -10.0;
    while (fx < w + 10) {
      final bw = max(26.0, w * (0.04 + rng.nextDouble() * 0.05));
      final bh = hs * (0.16 + rng.nextDouble() * 0.2);
      final r = Rect.fromLTWH(fx, groundY - bh, bw, bh);
      farBuildings.add(r);
      for (var y = r.top + 8; y < r.bottom - 10; y += 14) {
        for (var x = r.left + 5; x < r.right - 8; x += 10) {
          if (rng.nextDouble() < 0.35) farWindows.add(Rect.fromLTWH(x, y, 4, 6));
        }
      }
      fx += bw + rng.nextDouble() * 6;
    }

    // prédios da frente: a sequência garante que todas as cores aparecem
    const sequence = [
      RainbowColor.red, RainbowColor.blue, RainbowColor.orange, RainbowColor.violet,
      RainbowColor.yellow, RainbowColor.indigo, RainbowColor.red, RainbowColor.blue,
      RainbowColor.orange, RainbowColor.violet, RainbowColor.yellow, RainbowColor.indigo,
    ];
    var x = -w * 0.01;
    var i = 0;
    while (x < w) {
      final category = sequence[i % sequence.length];
      final bw = (w * (0.075 + rng.nextDouble() * 0.05)).clamp(48.0, 150.0);
      final isHouse = category == RainbowColor.orange && i % 2 == 0;
      final glass = category == RainbowColor.blue;
      final bh = isHouse
          ? hs * (0.1 + rng.nextDouble() * 0.04)
          : glass
              ? hs * (0.28 + rng.nextDouble() * 0.12)
              : hs * (0.15 + rng.nextDouble() * 0.12);
      final rect = Rect.fromLTWH(x, groundY - bh, bw, bh);
      buildings.add(_makeBuilding(rng, rect, category, isHouse: isHouse, glass: glass, seed: i * 97 + 13));
      x += bw + (rng.nextDouble() < 0.4 ? w * 0.03 : 2);
      i++;
    }

    // árvores e postes nos espaços da calçada
    final sidewalkY = groundY + (streetTop - groundY) * 0.6;
    final treeR = max(10.0, h * 0.026);
    for (var tx = w * 0.06; tx < w; tx += max(70.0, w * 0.14)) {
      trees.add(_Tree(Offset(tx + rng.nextDouble() * 20, sidewalkY), treeR * (0.85 + rng.nextDouble() * 0.35), rng.nextDouble() * 6));
    }
    lampHeight = max(40.0, h * 0.08);
    for (var lx = w * 0.13; lx < w; lx += max(110.0, w * 0.2)) {
      lamps.add(Offset(lx, sidewalkY + 2));
    }

    // carros
    final carLen = (w * 0.085).clamp(46.0, 110.0);
    final laneA = streetTop + (streetBottom - streetTop) * 0.45;
    final laneB = streetBottom - 3;
    cars.addAll([
      _Car(x: 0, laneY: laneA, length: carLen, speed: 46, category: RainbowColor.red, color: const Color(0xFFE5484D)),
      _Car(x: w * 0.5, laneY: laneA, length: carLen, speed: 40, category: RainbowColor.yellow, color: const Color(0xFFFFC928), taxi: true),
      _Car(x: w * 0.2, laneY: laneB, length: carLen * 1.7, speed: -30, category: RainbowColor.green, color: const Color(0xFF3FAE5A), bus: true),
      _Car(x: w * 0.75, laneY: laneB, length: carLen, speed: -52, category: RainbowColor.blue, color: const Color(0xFF3D7FE0)),
      _Car(x: w * 0.95, laneY: laneA, length: carLen * 0.9, speed: 36, category: RainbowColor.indigo, color: const Color(0xFF4F55C9)),
    ]);

    // flores na grama
    const flowerColors = [
      (RainbowColor.red, Color(0xFFEF5350)),
      (RainbowColor.violet, Color(0xFFB27BE6)),
      (RainbowColor.orange, Color(0xFFFF9F43)),
    ];
    final grassTop = streetBottom + 10;
    if (h - grassTop > 12) {
      for (var k = 0; k < (w / 26).round(); k++) {
        final (cat, color) = flowerColors[k % flowerColors.length];
        flowers.add(_Flower(
          Offset(rng.nextDouble() * w, grassTop + rng.nextDouble() * (h - grassTop - 8)),
          3 + rng.nextDouble() * 2.5,
          cat,
          color,
        ));
      }
    }

    // pássaros
    for (var k = 0; k < 4; k++) {
      birds.add(Offset(rng.nextDouble() * w, h * (0.12 + rng.nextDouble() * 0.2)));
    }
  }

  final Size size;
  late final double groundY, streetTop, streetBottom;
  late final Offset sunCenter;
  late final double sunRadius;
  late final Offset rainbowCenter;
  late final double rainbowRadius, rainbowBand;
  late final Path mountainsBack, mountainsFront;
  late final Path snowCaps;
  late final double lampHeight;
  final List<Offset> _peaks = [];
  final List<_Cloud> clouds = [];
  final List<Rect> farBuildings = [];
  final List<Rect> farWindows = [];
  final List<_Building> buildings = [];
  final List<_Tree> trees = [];
  final List<Offset> lamps = [];
  final List<_Car> cars = [];
  final List<_Flower> flowers = [];
  final List<Offset> birds = [];

  Path _ridge(Random rng, double base, double height, double w, int count, {bool peaks = false}) {
    final path = Path()..moveTo(0, base);
    final step = w / count;
    for (var i = 0; i <= count; i++) {
      final px = i * step + (rng.nextDouble() - 0.5) * step * 0.4;
      final py = base - height * (0.55 + rng.nextDouble() * 0.45);
      final vx = px + step / 2;
      final vy = base - height * (0.15 + rng.nextDouble() * 0.25);
      path.lineTo(px, py);
      path.lineTo(vx, vy);
      if (peaks) _peaks.add(Offset(px, py));
    }
    path
      ..lineTo(w, base)
      ..close();
    return path;
  }

  _Building _makeBuilding(Random rng, Rect r, RainbowColor category,
      {required bool isHouse, required bool glass, required int seed}) {
    const facades = {
      RainbowColor.red: Color(0xFFD9574E),
      RainbowColor.orange: Color(0xFFF4A25B),
      RainbowColor.yellow: Color(0xFFF6D46A),
      RainbowColor.blue: Color(0xFF5B9BE0),
      RainbowColor.indigo: Color(0xFF6E74D6),
      RainbowColor.violet: Color(0xFFAE7EDF),
      RainbowColor.green: Color(0xFF6CC07A),
    };
    final windows = <Rect>[];
    final doorW = min(r.width * 0.22, 18.0);
    final doorH = min(r.height * 0.22, 26.0);
    final door = Rect.fromLTWH(r.left + r.width * 0.5 - doorW / 2, r.bottom - doorH, doorW, doorH);
    Path? roof;
    Rect? awning;

    if (glass) {
      // faixas de vidro verticais
      final cols = max(3, (r.width / 14).floor());
      final cw = (r.width - 10) / cols;
      for (var c = 0; c < cols; c++) {
        windows.add(Rect.fromLTWH(r.left + 5 + c * cw + 1.5, r.top + 8, cw - 3, r.height - doorH - 14));
      }
    } else {
      final cols = max(2, (r.width / 20).floor());
      final cellW = (r.width - 8) / cols;
      final top = r.top + (isHouse ? 10 : 12);
      final bottom = r.bottom - doorH - 6;
      final rows = max(1, ((bottom - top) / 22).floor());
      final cellH = (bottom - top) / rows;
      for (var row = 0; row < rows; row++) {
        for (var c = 0; c < cols; c++) {
          windows.add(Rect.fromLTWH(
            r.left + 4 + c * cellW + cellW * 0.22,
            top + row * cellH + cellH * 0.2,
            cellW * 0.56,
            cellH * 0.6,
          ));
        }
      }
    }
    if (isHouse) {
      roof = Path()
        ..moveTo(r.left - 5, r.top + 1)
        ..lineTo(r.center.dx, r.top - r.width * 0.42)
        ..lineTo(r.right + 5, r.top + 1)
        ..close();
    } else if (category == RainbowColor.yellow || category == RainbowColor.violet) {
      awning = Rect.fromLTWH(r.left + 3, r.bottom - doorH - 8, r.width - 6, 7);
    }
    return _Building(
      rect: r,
      category: category,
      facade: facades[category]!,
      windows: windows,
      door: door,
      seed: seed + rng.nextInt(1000),
      roof: roof,
      awning: awning,
      glass: glass,
    );
  }
}
