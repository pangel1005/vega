// La cara de Vega (la misma que `ui2/Face2.kt`, pasada a Dart): dos ojos de cápsula y una boca que se mueven con suavidad
// hacia las medidas de cada ánimo. Las medidas van en «unidades de cara»: la cara mide 1,0 de ancho y 0,62 de alto.

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class FaceState {
  double ew = 0.17, eh = 0.29, gap = 0.23, ey = 0.27;
  double tiltL = 0, tiltR = 0, ehL = 1, ehR = 1;
  double smile = 0.35, open = 0, mw = 0.14, arch = 0, cross = 0;
  double listen = 0, think = 0, sleep = 0, visor = 0, sweat = 0;
  double lookX = 0, lookY = 0, blink = 0, level = 0;

  double _nextBlink = 2, _blinkT = -1, _goalX = 0, _goalY = 0, _lookTimer = 1;
  final _rnd = math.Random();

  void glance(double x, double y) {
    _goalX = x.clamp(-1, 1);
    _goalY = y.clamp(-1, 1);
    _lookTimer = 1.3;
  }

  void step(double dt, double t, String mood, bool hot, bool low, bool game) {
    var tew = 0.17, teh = 0.29, tgap = 0.23, tey = 0.27;
    var ttL = 0.0, ttR = 0.0, tehL = 1.0, tehR = 1.0;
    var tsm = 0.35, top = 0.0, tmw = 0.14, tar = 0.0, tcr = 0.0;
    var tl = 0.0, tth = 0.0, tsl = 0.0, tvi = 0.0, tsw = 0.0;
    switch (mood) {
      case 'LISTEN':
        tew = 0.19;
        teh = 0.35;
        tey = 0.25;
        tsm = 0;
        top = 0.2;
        tmw = 0.05;
        tl = 1;
      case 'THINK':
        tehL = 0.45;
        tey = 0.26;
        tsm = -0.05;
        tmw = 0.08;
        ttL = -10;
        ttR = 6;
        tth = 1;
      case 'TALK':
        tsm = 0.25;
        tmw = 0.16;
        top = (level * 0.9 + 0.1 * (0.5 + 0.5 * math.sin(t * 12))).clamp(0, 1);
      case 'HAPPY':
        tar = 1;
        tsm = 0.9;
        tmw = 0.2;
        teh = 0.18;
      case 'SLEEP':
        teh = 0.025;
        tsm = 0;
        tmw = 0.05;
        tsl = 1;
        tey = 0.3;
      case 'ERROR':
        tcr = 1;
        tsm = -0.7;
        tmw = 0.16;
      case 'ALERT':
        tew = 0.19;
        teh = 0.34;
        top = 0.18;
        tmw = 0.05;
        tsm = 0;
      case 'OFFLINE':
        teh = 0.04;
        tsm = 0;
        tmw = 0.1;
    }
    if (mood == 'IDLE' || mood == 'TALK') {
      if (low) {
        teh *= 0.6;
        tey += 0.03;
        tsm = -0.25;
        tmw = 0.12;
      }
      if (hot) {
        teh *= 0.85;
        tsw = 1;
      }
      if (game) {
        teh *= 0.45;
        tvi = 1;
      }
    }
    final k = math.min(1.0, dt * 9);
    double go(double cur, double tgt) => cur + (tgt - cur) * k;
    ew = go(ew, tew);
    eh = go(eh, teh);
    gap = go(gap, tgap);
    ey = go(ey, tey);
    tiltL = go(tiltL, ttL);
    tiltR = go(tiltR, ttR);
    ehL = go(ehL, tehL);
    ehR = go(ehR, tehR);
    smile = go(smile, tsm);
    open = go(open, top);
    mw = go(mw, tmw);
    arch = go(arch, tar);
    cross = go(cross, tcr);
    listen = go(listen, tl);
    think = go(think, tth);
    sleep = go(sleep, tsl);
    visor = go(visor, tvi);
    sweat = go(sweat, tsw);

    // Mirada: pasea la vista; al pensar mira arriba a un lado.
    _lookTimer -= dt;
    if (_lookTimer <= 0) {
      _lookTimer = 0.8 + _rnd.nextDouble() * 2.6;
      final wander = mood == 'IDLE' || mood == 'HAPPY' || mood == 'TALK' || mood == 'ALERT';
      _goalX = wander && _rnd.nextDouble() < 0.7 ? _rnd.nextDouble() * 2 - 1 : 0;
      _goalY = wander && _rnd.nextDouble() < 0.5 ? _rnd.nextDouble() - 0.5 : 0;
    }
    if (mood == 'THINK') {
      _goalX = 0.7;
      _goalY = -0.7;
    }
    lookX += (_goalX - lookX) * math.min(1.0, dt * 10);
    lookY += (_goalY - lookY) * math.min(1.0, dt * 10);

    // Parpadeo.
    _nextBlink -= dt;
    if (_nextBlink <= 0 && mood != 'SLEEP' && mood != 'OFFLINE' && mood != 'ERROR') {
      _nextBlink = 2.2 + _rnd.nextDouble() * 3.4;
      _blinkT = 0;
    }
    if (_blinkT >= 0) {
      _blinkT += dt;
      if (_blinkT > 0.17) {
        _blinkT = -1;
        blink = 0;
      } else {
        blink = math.sin(math.pi * _blinkT / 0.17);
      }
    } else {
      blink = 0;
    }
  }
}

/// La cara viva: avanza en cada cuadro de la pantalla con su propio reloj.
class Face extends StatefulWidget {
  const Face({
    super.key,
    required this.mood,
    required this.ink,
    required this.night,
    this.hot = false,
    this.low = false,
    this.game = false,
    this.outfit = 'NONE',
    this.bob = false,
    this.pulse,
    this.glance,
  });

  final String mood;
  final Color ink;
  final bool night, hot, low, game, bob;
  final String outfit;
  final ValueListenable<double>? pulse;
  final ValueListenable<(int, double, double)>? glance;

  @override
  State<Face> createState() => _FaceState();
}

class _FaceState extends State<Face> with SingleTickerProviderStateMixin {
  final st = FaceState();
  late final Ticker _ticker;
  final _repaint = ValueNotifier<double>(0);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    widget.pulse?.addListener(_onPulse);
    widget.glance?.addListener(_onGlance);
  }

  void _onPulse() => st.level = math.max(st.level, widget.pulse!.value);
  void _onGlance() => st.glance(widget.glance!.value.$2, widget.glance!.value.$3);

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 0.016 : math.min(0.1, (now - _last).inMicroseconds / 1e6);
    _last = now;
    st.level *= math.exp(-dt * 5);
    final t = now.inMicroseconds / 1e6;
    st.step(dt, t, widget.mood, widget.hot, widget.low, widget.game);
    _repaint.value = t;
  }

  @override
  void dispose() {
    widget.pulse?.removeListener(_onPulse);
    widget.glance?.removeListener(_onGlance);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _FacePainter(st, _repaint, widget.ink, widget.night, widget.outfit, widget.bob), size: Size.infinite),
  );
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.st, this.clock, this.ink, this.night, this.outfit, this.bob) : super(repaint: clock);
  final FaceState st;
  final ValueNotifier<double> clock;
  final Color ink;
  final bool night, bob;
  final String outfit;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    if (bob) {
      final ph = math.sin(t * 2 * math.pi / 0.9);
      canvas.save();
      final c = Offset(size.width / 2, size.height * 0.6);
      canvas.translate(c.dx, c.dy + ph.abs() * 2);
      canvas.rotate(ph * 3 * math.pi / 180);
      canvas.translate(-c.dx, -c.dy);
      _face(canvas, size, t);
      _outfit(canvas, size, t);
      canvas.restore();
    } else {
      _face(canvas, size, t);
      _outfit(canvas, size, t);
    }
  }

  void _face(Canvas canvas, Size size, double t) {
    final s = math.min(size.width * 1.08, size.height / 0.58);
    final ox = (size.width - s) / 2, oy = (size.height - s * 0.58) / 2;
    double px(double v) => ox + v * s;
    double py(double v) => oy + v * s;
    Paint fill(Color c) => Paint()..color = c;
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Color a(double alpha) => ink.withValues(alpha: (ink.a * alpha).clamp(0, 1));
    const sweatBlue = Color(0xFF6CC2FF);

    // Al escuchar, unos aros se abren desde la cara.
    if (st.listen > 0.02) {
      for (var k = 0; k < 3; k++) {
        final ph = (t * 0.7 + k / 3) % 1;
        canvas.drawCircle(Offset(px(0.5), py(0.29)), (0.14 + ph * 0.3) * s, stroke(a((1 - ph) * 0.22 * st.listen), 0.012 * s));
      }
    }
    // El visor del juego.
    if (st.visor > 0.02) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(px(0.2), py(st.ey - 0.08), 0.6 * s, 0.16 * s), Radius.circular(0.08 * s)),
        fill(a(0.14 * st.visor)),
      );
      final vx = 0.24 + 0.52 * (math.sin(t * 1.8) * 0.5 + 0.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(px(vx), py(st.ey - 0.075), 0.012 * s, 0.15 * s), Radius.circular(0.006 * s)),
        fill(a(0.5 * st.visor)),
      );
    }

    // Ojos.
    for (final sg in [-1, 1]) {
      final hMul = sg < 0 ? st.ehL : st.ehR;
      final tilt = sg < 0 ? st.tiltL : st.tiltR;
      final cx = 0.5 + sg * st.gap / 2 + st.lookX * 0.028;
      final cy = st.ey + st.lookY * 0.02;
      final w = st.ew;
      final h = st.eh * hMul * (1 - st.blink * 0.93);
      final f = (1 - st.arch) * (1 - st.cross);
      if (f > 0.02) {
        canvas.save();
        canvas.translate(px(cx), py(cy));
        canvas.rotate(tilt * math.pi / 180);
        canvas.translate(-px(cx), -py(cy));
        if (night) {
          final g = 0.014;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(px(cx - w / 2 - g), py(cy - h / 2 - g), (w + 2 * g) * s, (h + 2 * g) * s),
              Radius.circular(math.min(w, h) * s / 2 + g * s),
            ),
            fill(a(0.16 * f)),
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(px(cx - w / 2), py(cy - h / 2), w * s, h * s), Radius.circular(math.min(w, h) * s / 2)),
          fill(a(f)),
        );
        if (h > 0.08) {
          canvas.drawCircle(
            Offset(px(cx + w * 0.16 + st.lookX * 0.01), py(cy - h * 0.27)),
            w * s * 0.15,
            fill(Color.fromRGBO(255, 255, 255, 0.85 * f)),
          );
        }
        canvas.restore();
      }
      if (st.arch > 0.02) {
        canvas.drawArc(
          Rect.fromLTWH(px(cx - w * 0.62), py(cy - w * 0.1), w * 1.24 * s, w * 1.1 * s),
          200 * math.pi / 180,
          140 * math.pi / 180,
          false,
          stroke(a(st.arch), w * s * 0.42),
        );
      }
      if (st.cross > 0.02) {
        final l = w * 0.7;
        final p = stroke(a(st.cross), w * s * 0.28);
        canvas.drawLine(Offset(px(cx - l / 2), py(cy - l / 2)), Offset(px(cx + l / 2), py(cy + l / 2)), p);
        canvas.drawLine(Offset(px(cx + l / 2), py(cy - l / 2)), Offset(px(cx - l / 2), py(cy + l / 2)), p);
      }
      if (st.arch > 0.3) {
        canvas.drawCircle(
          Offset(px(0.5 + sg * 0.31), py(0.42)),
          0.045 * s,
          fill(const Color(0xFFFF6B8A).withValues(alpha: 0.32 * st.arch)),
        );
      }
    }

    // Boca: una sonrisa que se abre con la voz.
    final my = 0.52 + st.lookY * 0.01, mx = 0.5 + st.lookX * 0.015;
    final openA = (st.open * 7).clamp(0.0, 1.0);
    if (openA > 0.02) {
      final mh = 0.02 + st.open * 0.13, mwid = st.mw * (0.8 + 0.4 * st.open);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(px(mx - mwid / 2), py(my - mh / 2), mwid * s, mh * s),
          Radius.circular(math.min(mwid, mh) * s / 2),
        ),
        fill(a(openA)),
      );
    }
    if (openA < 0.98) {
      final path = Path()
        ..moveTo(px(mx - st.mw / 2), py(my))
        ..quadraticBezierTo(px(mx), py(my + st.smile * 0.16), px(mx + st.mw / 2), py(my));
      canvas.drawPath(path, stroke(a(1 - openA), 0.026 * s));
    }

    // Pensando: tres puntos que rebotan.
    if (st.think > 0.02) {
      for (var i = 0; i < 3; i++) {
        final ph = t * 2.4 - i * 0.4;
        final b = math.max(0.0, math.sin(ph * math.pi / 1.6));
        canvas.drawCircle(Offset(px(0.8 + i * 0.055), py(0.07 - 0.025 * b)), 0.014 * s, fill(a(st.think * (0.35 + 0.65 * b))));
      }
    }
    // Dormida: unas zetas que suben.
    if (st.sleep > 0.02) {
      for (var k = 0; k < 2; k++) {
        final ph = (t * 0.35 + k * 0.5) % 1;
        final x = px(0.8 + k * 0.07), y = py(0.2 - ph * 0.18), z = (0.04 + k * 0.02) * s;
        final path = Path()
          ..moveTo(x, y)
          ..lineTo(x + z, y)
          ..lineTo(x, y + z)
          ..lineTo(x + z, y + z);
        canvas.drawPath(path, stroke(a((1 - ph) * st.sleep), 0.012 * s));
      }
    }
    // Gota de sudor con la gráfica caliente.
    if (st.sweat > 0.02) {
      final ph = (t * 0.4) % 1;
      final x = px(0.5 + st.gap / 2 + st.ew / 2 + 0.04), y = py(0.1 + ph * 0.28);
      final c = sweatBlue.withValues(alpha: st.sweat * (1 - ph * 0.6));
      canvas.drawCircle(Offset(x, y), 0.018 * s, fill(c));
      canvas.drawPath(
        Path()
          ..moveTo(x, y - 0.045 * s)
          ..lineTo(x - 0.015 * s, y - 0.008 * s)
          ..lineTo(x + 0.015 * s, y - 0.008 * s)
          ..close(),
        fill(c),
      );
    }
  }

  void _outfit(Canvas canvas, Size size, double t) {
    if (outfit == 'NONE') return;
    final s = math.min(size.width * 1.08, size.height / 0.58);
    final ox = (size.width - s) / 2, oy = (size.height - s * 0.58) / 2;
    double px(double v) => ox + v * s;
    double py(double v) => oy + v * s;
    void rr(Color c, double x, double y, double w, double h, double r) =>
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(px(x), py(y), w * s, h * s), Radius.circular(r * s)), Paint()..color = c);
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void band(double x0, double x1, double top, double bottom, double width) {
      const r = 0.16;
      final path = Path()
        ..moveTo(px(x0), py(bottom))
        ..lineTo(px(x0), py(top + r))
        ..arcTo(Rect.fromLTRB(px(x0), py(top), px(x1), py(top + 2 * r)), math.pi, math.pi, false)
        ..lineTo(px(x1), py(bottom));
      canvas.drawPath(path, line(ink, width));
    }

    switch (outfit) {
      case 'HEADPHONES':
        band(0.18, 0.82, 0.0, 0.26, 0.04);
        rr(ink, 0.12, 0.21, 0.13, 0.27, 0.065);
        rr(ink, 0.75, 0.21, 0.13, 0.27, 0.065);
        rr(const Color(0xFFFFE7A0), 0.205, 0.26, 0.032, 0.17, 0.016);
        rr(const Color(0xFFFFE7A0), 0.763, 0.26, 0.032, 0.17, 0.016);
      case 'HEADSET':
        band(0.19, 0.81, 0.01, 0.24, 0.03);
        rr(ink, 0.12, 0.21, 0.13, 0.23, 0.05);
        rr(ink, 0.75, 0.21, 0.13, 0.23, 0.05);
        canvas.drawCircle(
          Offset(px(0.18), py(0.275)),
          0.025 * s,
          Paint()..color = const Color(0xFF5BFFB0).withValues(alpha: 0.65 + 0.35 * math.sin(t * 3)),
        );
        final boom = Path()
          ..moveTo(px(0.185), py(0.43))
          ..lineTo(px(0.185), py(0.46))
          ..quadraticBezierTo(px(0.185), py(0.53), px(0.25), py(0.53))
          ..lineTo(px(0.31), py(0.53));
        canvas.drawPath(boom, line(ink, 0.02));
        rr(ink, 0.3, 0.5, 0.065, 0.055, 0.027);
      case 'GLASSES':
        for (final x in [0.27, 0.5]) {
          rr(const Color(0x38FFFFFF), x, 0.09, 0.23, 0.36, 0.1);
          final w = 0.025 * s;
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(px(x) + w / 2, py(0.09) + w / 2, 0.23 * s - w, 0.36 * s - w), Radius.circular(0.1 * s)),
            Paint()
              ..color = ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = w,
          );
        }
        canvas.drawLine(Offset(px(0.15), py(0.2)), Offset(px(0.27), py(0.2)), line(ink, 0.025));
        canvas.drawLine(Offset(px(0.73), py(0.2)), Offset(px(0.85), py(0.2)), line(ink, 0.025));
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.ink != ink || old.night != night || old.outfit != outfit || old.bob != bob;
}
