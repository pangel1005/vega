// La cara de Vega (la misma que `ui2/Face2.kt`, pasada a Dart): dos ojos de cápsula y una boca que se mueven con suavidad
// hacia las medidas de cada ánimo. Las medidas van en «unidades de cara»: la cara mide 1,0 de ancho y 0,62 de alto.

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class FaceState {
  // Los ojos empiezan cerrados: al aparecer se abren con un rebote.
  double ew = 0.17, eh = 0.02, gap = 0.23, ey = 0.27;
  double tiltL = 0, tiltR = 0, ehL = 1, ehR = 1;
  double smile = 0.35, open = 0, mw = 0.14, arch = 0, cross = 0;
  double listen = 0, think = 0, sleep = 0, visor = 0, sweat = 0;
  double lookX = 0, lookY = 0, blink = 0, level = 0;

  /// Lo nuevo: aplastarse al tocarla (con rebote), los ojos «> <», el rubor, la cabeza ladeada (en grados) y los
  /// corazones que suben al acariciarla (cuándo nació cada uno y en qué x).
  double squash = 0, squint = 0, blush = 0, head = 0;
  final hearts = <(double, double)>[];

  double _nextBlink = 2, _blinkT = -1, _goalX = 0, _goalY = 0, _lookTimer = 1;
  bool _again = false;
  int _heartN = 0; // cada corazón sale en otro sitio (sin azar: así se ve igual en las pruebas)
  final _rnd = math.Random();
  final _vel = <String, double>{};

  // Una reacción en curso (poke, pet, notice) y los gestos sueltos de cuando está tranquila.
  String _react = '', _idle = '';
  double _reactT = 0, _nextHeart = 0, _idleT = 8, _idleLeft = 0;

  /// Algo le pasa a Vega: «poke» (un toque: se aplasta y cierra los ojos «> <»), «pet» (se la acaricia: ojos felices,
  /// rubor y corazones) o «notice» (llega un aviso: abre mucho los ojos).
  void react(String kind) {
    _react = kind;
    _reactT = 0;
    _nextHeart = 0;
    _idle = '';
    _vel['sq'] =
        (_vel['sq'] ?? 0) +
        switch (kind) {
          'poke' => 9.0,
          'notice' || 'wow' => -7.0,
          'welcome' => -5.0,
          _ => 4.0,
        };
  }

  /// Un muelle: va hacia la meta pasándose un poco y volviendo (más vivo que acercarse sin más).
  double _spring(String key, double cur, double goal, double dt, {double stiff = 240, double damp = 15}) {
    var v = _vel[key] ?? 0;
    final n = (dt / (1 / 120)).ceil().clamp(1, 12);
    final h = dt / n;
    for (var i = 0; i < n; i++) {
      v += (goal - cur) * stiff * h;
      v *= math.exp(-damp * h);
      cur += v * h;
    }
    _vel[key] = v;
    return cur;
  }

  void glance(double x, double y) {
    _goalX = x.clamp(-1, 1);
    _goalY = y.clamp(-1, 1);
    _lookTimer = 1.3;
  }

  /// `scene`: lo que pasa en el PC (ver `faceScene` en bento.dart): music, game, strain, offline, focus, break, nervous,
  /// sleepy, code, typing, browse, chat, video, bored, away o vacío. Solo cambia la cara en reposo.
  void step(double dt, double t, String mood, bool hot, bool low, bool game, {String scene = ''}) {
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
    var tsq = 0.0, tbl = 0.0, thead = 0.0, sceneHead = 0.0;
    // Lo que pasa en el PC: solo en reposo y sin una reacción en curso.
    final calm = mood == 'IDLE' && _react.isEmpty;
    if (calm) {
      switch (scene) {
        case 'music': // disfruta: ojos relajados, sonrisa y la cabeza al ritmo
          teh *= .72;
          tsm = .6;
          sceneHead = 7 * math.sin(t * math.pi * 2 * 1.75);
        case 'game': // concentrada en la partida
          tew *= 1.05;
          teh *= .78;
          tsm = .15;
        case 'strain': // el PC va a tope: cara de esfuerzo y un temblor
          teh *= .55;
          ttL = -9;
          ttR = 9;
          tsm = -.3;
          tmw = .1;
          sceneHead = 1.5 * math.sin(t * 45);
        case 'offline': // sin el PC, triste
          teh *= .7;
          tey += .03;
          tsm = -.4;
          tmw = .1;
        case 'focus' || 'code' || 'typing': // seria, trabajando
          teh *= .85;
          tsm = .05;
          tmw = .1;
        case 'break':
          tsm = .5;
        case 'nervous': // se acerca una entrega
          tsm = -.12;
          tmw = .1;
          tsw = math.max(tsw, .7);
        case 'sleepy':
          teh *= .45;
          tey += .02;
          tsm = 0;
        case 'browse':
          tsm = .35;
        case 'chat':
          tsm = .65;
          tmw = .17;
        case 'video':
          tsm = .3;
          teh *= 1.05;
        case 'bored':
          teh *= .7;
          tsm = -.1;
          tmw = .1;
        case 'away': // te fuiste: se va quedando dormida
          teh = .03;
          tsm = 0;
          tmw = .06;
          tsl = .7;
      }
    }
    if (_react.isNotEmpty) {
      _reactT += dt;
      switch (_react) {
        case 'poke' when _reactT < .65:
          tsq = 1;
          tsm = .6;
          tmw = .12;
          top = 0;
        case 'pet' when _reactT < 2.3:
          tar = 1;
          tsm = .9;
          tmw = .2;
          tbl = 1;
          thead = 7 * math.sin(_reactT * 4);
          if (_reactT < 1.6 && _reactT >= _nextHeart) {
            hearts.add((t, .2 + (_heartN++ * .37) % 1 * .6));
            _nextHeart += .3;
          }
        case 'notice' when _reactT < 1.1:
          tew *= 1.12;
          teh *= 1.3;
          tsm = 0;
          tmw = .06;
          top = .16;
        case 'wow' when _reactT < 1.3: // ¡gol!
          tew *= 1.15;
          teh *= 1.35;
          tsm = 0;
          tmw = .1;
          top = .35;
          thead = 5 * math.sin(_reactT * 9);
        case 'meh' when _reactT < 1.4: // otro correo…: pone los ojos en blanco
          teh *= .5;
          tsm = -.15;
          tmw = .1;
          _goalX = .35;
          _goalY = -.9;
          _lookTimer = .3;
        case 'welcome' when _reactT < 1.5: // ¡volviste!
          tar = 1;
          tsm = .9;
          tmw = .2;
          tew *= 1.08;
          thead = 6 * math.sin(_reactT * 6);
        default:
          _react = '';
      }
    } else if (mood == 'IDLE' && !game && !low && !hot) {
      // De vez en cuando hace algo por su cuenta: parpadea dos veces, ladea la cabeza con curiosidad, mira a un lado y
      // al otro, o sonríe un momento.
      _idleT -= dt;
      if (_idleT <= 0 && _idle.isEmpty) {
        // Lo que hace depende de lo que pase: con sueño o aburrida bosteza; navegando, curiosea; con la música o
        // concentrada, casi nada (solo parpadea).
        final pool = switch (scene) {
          'sleepy' || 'break' || 'bored' => const ['yawn', 'look', 'double'],
          'browse' => const ['curious', 'look', 'curious', 'double'],
          'chat' => const ['smile', 'double', 'curious'],
          'music' || 'video' || 'game' || 'focus' || 'code' || 'typing' || 'away' || 'strain' || 'nervous' => const ['double'],
          _ => const ['double', 'curious', 'look', 'smile'],
        };
        _idle = pool[_rnd.nextInt(pool.length)];
        _idleLeft = switch (_idle) {
          'double' => 0,
          'yawn' => 2.2,
          _ => 1.6,
        };
        _idleT = (scene == 'bored' ? 3 : 6) + _rnd.nextDouble() * (scene == 'bored' ? 4 : 9);
        if (_idle == 'double') {
          _blinkT = 0;
          _again = true;
        }
      }
      if (_idle.isNotEmpty) {
        _idleLeft -= dt;
        switch (_idle) {
          case 'curious':
            thead = 10;
            tehR = 1.18;
            tehL = .86;
            _goalX = .5;
            _goalY = -.25;
            _lookTimer = .4;
          case 'look':
            _goalX = _idleLeft > .8 ? -.95 : .95;
            _goalY = .1;
            _lookTimer = .4;
          case 'smile':
            tsm = .8;
            teh *= .8;
            tmw = .17;
          case 'yawn':
            top = (.55 * math.sin(math.pi * (1 - _idleLeft / 2.2))).clamp(0, 1);
            tmw = .12;
            teh *= .4;
            thead = -4;
        }
        if (_idleLeft <= 0) _idle = '';
      }
    } else {
      _idle = '';
    }
    if (calm && _idle.isEmpty) thead += sceneHead;
    final k = math.min(1.0, dt * 9);
    double go(double cur, double tgt) => cur + (tgt - cur) * k;
    // Las medidas de los ojos y la sonrisa van con muelle: al cambiar de ánimo rebotan un poco.
    ew = _spring('ew', ew, tew, dt);
    eh = _spring('eh', eh, teh, dt, stiff: 300, damp: 16);
    gap = go(gap, tgap);
    ey = _spring('ey', ey, tey, dt);
    squash = _spring('sq', squash, 0, dt, stiff: 320, damp: 11).clamp(-.6, .6);
    squint = go(squint, tsq);
    blush = go(blush, tbl);
    head = _spring('head', head, thead, dt, stiff: 120, damp: 10);
    hearts.removeWhere((h) => t - h.$1 > 1.5);
    tiltL = go(tiltL, ttL);
    tiltR = go(tiltR, ttR);
    ehL = go(ehL, tehL);
    ehR = go(ehR, tehR);
    smile = _spring('smile', smile, tsm, dt, stiff: 200, damp: 14);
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
      // Hacia dónde mira según lo que pase en el PC.
      if (mood == 'IDLE') {
        switch (scene) {
          case 'video' || 'game': // fija en la pantalla
            _goalX = (_rnd.nextDouble() - .5) * .3;
            _goalY = -.15;
            _lookTimer = 2 + _rnd.nextDouble() * 2;
          case 'focus': // al libro
            _goalX = (_rnd.nextDouble() - .5) * .4;
            _goalY = .45;
          case 'typing': // al teclado, siguiendo lo que escribes
            _goalX = (_rnd.nextDouble() - .5) * .7;
            _goalY = .6;
            _lookTimer = .25 + _rnd.nextDouble() * .4;
          case 'code':
            _goalX = (_rnd.nextDouble() - .5) * .6;
            _goalY = .2;
          case 'nervous': // los ojos van de un lado a otro
            _goalX = _rnd.nextDouble() * 2 - 1;
            _goalY = _rnd.nextDouble() - .5;
            _lookTimer = .25 + _rnd.nextDouble() * .4;
          case 'bored':
            _lookTimer = 2.5 + _rnd.nextDouble() * 3;
          case 'away' || 'sleepy' || 'offline':
            _goalX = 0;
            _goalY = .4;
        }
      }
    }
    if (mood == 'THINK') {
      _goalX = 0.7;
      _goalY = -0.7;
    }
    lookX += (_goalX - lookX) * math.min(1.0, dt * 10);
    lookY += (_goalY - lookY) * math.min(1.0, dt * 10);

    // Parpadeo.
    _nextBlink -= dt;
    if (_nextBlink <= 0 && _blinkT < 0 && mood != 'SLEEP' && mood != 'OFFLINE' && mood != 'ERROR') {
      _nextBlink = 2.2 + _rnd.nextDouble() * 3.4;
      _blinkT = 0;
    }
    if (_blinkT >= 0) {
      _blinkT += dt;
      if (_blinkT > 0.17) {
        _blinkT = -1;
        blink = 0;
        if (_again) {
          _again = false;
          _nextBlink = .12;
        }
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
    this.react,
    this.look,
    this.scene = '',
  });

  final String mood;
  final Color ink;
  final bool night, hot, low, game, bob;
  final String outfit;
  final ValueListenable<double>? pulse;
  final ValueListenable<(int, double, double)>? glance;

  /// Reacciones (un número que cambia cada vez y su tipo: poke, pet, notice).
  final ValueListenable<(int, String)>? react;

  /// Dónde está el dedo (de -1 a 1 en cada eje) mientras arrastra sobre ella, para seguirlo con los ojos.
  final ValueListenable<Offset?>? look;

  /// Lo que pasa en el PC (la escena), para cambiar la cara en reposo.
  final String scene;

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
    widget.react?.addListener(_onReact);
  }

  void _onReact() => st.react(widget.react!.value.$2);

  @override
  void didUpdateWidget(Face old) {
    super.didUpdateWidget(old);
    // Volviste al PC después de un rato: se alegra de verte.
    const gone = {'away', 'bored'};
    if (gone.contains(old.scene) && !gone.contains(widget.scene) && widget.scene != 'offline') st.react('welcome');
  }

  void _onPulse() => st.level = math.max(st.level, widget.pulse!.value);
  void _onGlance() => st.glance(widget.glance!.value.$2, widget.glance!.value.$3);

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 0.016 : math.min(0.1, (now - _last).inMicroseconds / 1e6);
    _last = now;
    st.level *= math.exp(-dt * 5);
    final t = now.inMicroseconds / 1e6;
    final finger = widget.look?.value;
    if (finger != null) st.glance(finger.dx, finger.dy);
    st.step(dt, t, widget.mood, widget.hot, widget.low, widget.game, scene: widget.scene);
    _repaint.value = t;
  }

  @override
  void dispose() {
    widget.pulse?.removeListener(_onPulse);
    widget.glance?.removeListener(_onGlance);
    widget.react?.removeListener(_onReact);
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
    // Respira: los ojos crecen y bajan un poquito, más despacio y hondo si duerme.
    final breath = st.sleep > .5 ? math.sin(t * .9) : math.sin(t * 1.7);
    // La cabeza se ladea (y se mueve un poco al hablar, con la voz).
    final tilt = st.head + st.level * math.sin(t * 9) * 3;
    canvas.save();
    canvas.translate(px(0.5), py(0.32));
    canvas.rotate(tilt * math.pi / 180);
    canvas.translate(-px(0.5), -py(0.32) - breath * 0.004 * s);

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
      // Al parpadear y al aplastarse los ojos se ensanchan lo que pierden de alto.
      final w = st.ew * (1 + st.squash * .25 + st.blink * .12);
      final h = math.max(0.01, st.eh * hMul * (1 - st.blink * 0.93) * (1 - st.squash * .3) * (1 + breath * .025));
      final f = (1 - st.arch) * (1 - st.cross) * (1 - st.squint);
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
      // Ojos apretados «> <» al tocarla.
      if (st.squint > 0.02) {
        final d = -sg.toDouble(), l = st.ew * .42;
        final path = Path()
          ..moveTo(px(cx - d * l * .8), py(cy - l))
          ..lineTo(px(cx + d * l * .8), py(cy))
          ..lineTo(px(cx - d * l * .8), py(cy + l));
        canvas.drawPath(path, stroke(a(st.squint), st.ew * s * .3));
      }
      final blushA = math.max(st.arch > 0.3 ? 0.32 * st.arch : 0.0, .45 * st.blush);
      if (blushA > 0.01) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(px(0.5 + sg * 0.31), py(0.42)), width: .11 * s, height: .07 * s),
          fill(const Color(0xFFFF6B8A).withValues(alpha: blushA)),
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

    canvas.restore();

    // Corazones que suben y se desvanecen cuando se la acaricia.
    for (final (born, hx) in st.hearts) {
      final ph = ((t - born) / 1.5).clamp(0.0, 1.0);
      final x = px(hx + math.sin(ph * 7 + hx * 9) * .03), y = py(0.12 - ph * 0.42), z = (0.13 + ph * .05) * s;
      final heart = Path()
        ..moveTo(x, y + z * .35)
        ..cubicTo(x - z * .6, y - z * .05, x - z * .35, y - z * .55, x, y - z * .22)
        ..cubicTo(x + z * .35, y - z * .55, x + z * .6, y - z * .05, x, y + z * .35)
        ..close();
      canvas.drawPath(heart, fill(const Color(0xFFFF6B8A).withValues(alpha: (1 - ph) * (ph < .1 ? ph * 10 : 1))));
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
