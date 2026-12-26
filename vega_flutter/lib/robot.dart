// La cara «Robot» de Vega: una cabeza de plástico blanco lacado con un visor de cristal negro y los ojos de luz detrás,
// en 3D de verdad (`shaders/robot.frag`). Gira la cabeza cuando mira, salta de alegría, se agacha al tocarla…
//
// El comportamiento es el de la cara de siempre (`FaceState` en face.dart: el parpadeo, la mirada, lo que pasa en el PC,
// los toques, las caricias); aquí se pasa a la cabeza en 3D. Encima se pintan los extras (los puntos al pensar, las zetas,
// los corazones, la gota de sudor).
//
// Para no cargar el teléfono, como la Pompa: se dibuja a 1,5 veces la resolución lógica (menos píxeles que la pantalla) y se amplía,
// como mucho 30 veces por segundo, y se para cuando no está en pantalla. Si el sombreador no carga, `fallback`.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'face.dart';

class Robot extends StatefulWidget {
  const Robot({
    super.key,
    required this.mood,
    required this.color,
    required this.fallback,
    this.scene = '',
    this.hot = false,
    this.low = false,
    this.game = false,
    this.outfit = 'NONE',
    this.pulse,
    this.glance,
    this.react,
    this.look,
    this.fps = 30,
  });

  final String mood;

  /// El color de su ánimo (el de los ojos).
  final Color color;

  /// Lo que se ve si el sombreador no carga.
  final Widget fallback;
  final String scene, outfit;
  final bool hot, low, game;
  final ValueListenable<double>? pulse;
  final ValueListenable<(int, double, double)>? glance;
  final ValueListenable<(int, String)>? react;
  final ValueListenable<Offset?>? look;
  final int fps;

  /// Carga el sombreador por adelantado (las pruebas lo esperan antes de la primera captura).
  static Future<void> preload() => _RobotState.preload();

  @override
  State<Robot> createState() => _RobotState();
}

class _RobotState extends State<Robot> with SingleTickerProviderStateMixin {
  static Future<ui.FragmentProgram>? _program;
  static ui.FragmentProgram? _loaded;
  static Future<ui.FragmentProgram> preload() => _program ??= ui.FragmentProgram.fromAsset('shaders/robot.frag').then((p) => _loaded = p);

  final st = FaceState();
  ui.FragmentShader? shader;
  bool failed = false;
  late final Ticker ticker;
  final frame = ValueNotifier<int>(0);
  final held = _Held();
  Duration? lastTick;
  double time = 0;
  Timer? wake;

  /// El salto (en medias anchuras de cabeza) y lo apagada que está (dormida, sin el PC).
  double lift = 0, liftV = 0, dim = 1;

  @override
  void initState() {
    super.initState();
    ticker = createTicker(_tick)..start();
    widget.pulse?.addListener(_onPulse);
    widget.glance?.addListener(_onGlance);
    widget.react?.addListener(_onReact);
    if (_loaded case final p?) {
      shader = p.fragmentShader();
    } else {
      preload().then(
        (p) {
          if (mounted) setState(() => shader = p.fragmentShader());
        },
        onError: (_) {
          if (mounted) setState(() => failed = true);
        },
      );
    }
  }

  void _onPulse() => st.level = math.max(st.level, widget.pulse!.value);
  void _onGlance() => st.glance(widget.glance!.value.$2, widget.glance!.value.$3);
  void _onReact() {
    final kind = widget.react!.value.$2;
    st.react(kind);
    // Al tocarla se agacha; con una buena noticia, salta.
    liftV += switch (kind) {
      'poke' => -.8,
      'wow' || 'welcome' || 'notice' => 1.4,
      _ => .6,
    };
  }

  @override
  void didUpdateWidget(Robot old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) {
      // Coge impulso y salta (contenta, sorprendida), se yergue al escuchar, se deja caer al dormirse.
      liftV += switch (widget.mood) {
        'HAPPY' => 1.6,
        'ALERT' => 1.3,
        'LISTEN' => .6,
        'SLEEP' || 'OFFLINE' => -.4,
        _ => .25,
      };
    }
    const gone = {'away', 'bored'};
    if (gone.contains(old.scene) && !gone.contains(widget.scene) && widget.scene != 'offline') {
      st.react('welcome');
      liftV += 1.2;
    }
  }

  @override
  void dispose() {
    widget.pulse?.removeListener(_onPulse);
    widget.glance?.removeListener(_onGlance);
    widget.react?.removeListener(_onReact);
    wake?.cancel();
    ticker.dispose();
    shader?.dispose();
    held.image?.dispose();
    frame.dispose();
    super.dispose();
  }

  void _tick(Duration _) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final dt = lastTick == null ? 0.0 : math.min((now - lastTick!).inMicroseconds / 1e6, 0.1);
    lastTick = now;
    time += dt;
    st.level *= math.exp(-dt * 5);
    final finger = widget.look?.value;
    if (finger != null) st.glance(finger.dx, finger.dy);
    st.step(dt, time, widget.mood, widget.hot, widget.low, widget.game, scene: widget.scene);
    // El salto: un muelle con poco freno (rebota).
    final rest = switch (widget.mood) {
      'LISTEN' => .04,
      'HAPPY' => .03,
      'SLEEP' || 'OFFLINE' => -.06,
      _ => 0.0,
    };
    final n = (dt / (1 / 120)).ceil().clamp(1, 12);
    for (var i = 0; i < n; i++) {
      final h = dt / n;
      liftV += ((rest - lift) * 90 - liftV * 9) * h;
      lift += liftV * h;
    }
    final dimGoal = switch (widget.mood) {
      'SLEEP' => .45,
      'OFFLINE' => .5,
      _ => 1.0,
    };
    dim += (dimGoal - dim) * math.min(1.0, dt * 3);
    frame.value++;
    if (widget.fps < 55) {
      ticker.stop();
      wake?.cancel();
      wake = Timer(Duration(microseconds: (1e6 / widget.fps).round() - 6000), () {
        if (mounted && !ticker.isActive) ticker.start();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (failed) return widget.fallback;
    final s = shader;
    if (s == null) return const SizedBox.expand();
    return RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _RobotPainter(s, this, held, frame)),
    );
  }
}

class _Held {
  ui.Image? image;
}

class _RobotPainter extends CustomPainter {
  _RobotPainter(this.shader, this.r, this.held, Listenable repaint) : super(repaint: repaint);

  final ui.FragmentShader shader;
  final _RobotState r;
  final _Held held;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final st = r.st, t = r.time, w = r.widget;
    // A 1,5 veces la resolución lógica: con menos se ven dientes en el borde de la cabeza (es pequeña: sale barato).
    const q = 1.5;
    final pw = (size.width * q).ceil(), ph = (size.height * q).ceil();
    // La cabeza: su media anchura (S) y su centro.
    final S = math.min(size.width * .36, size.height * .34);
    final cx = size.width / 2, cy = size.height * .47;
    final breath = st.sleep > .5 ? math.sin(t * .9) : math.sin(t * 1.7);
    final lift = r.lift + .025 * breath;
    final eye = Color.lerp(w.color, const Color(0xFFA0EBFF), .4)!;
    final rad = math.pi / 180;
    final headDeg = st.head + st.level * math.sin(t * 9) * 3;

    final eyes = <List<double>>[];
    for (final sg in [-1.0, 1.0]) {
      final hMul = sg < 0 ? st.ehL : st.ehR;
      final tilt = sg < 0 ? st.tiltL : st.tiltR;
      final ew = st.ew * .68 * (1 + st.squash * .25 + st.blink * .12);
      final eh = math.max(.006, st.eh * .65 * hMul * (1 - st.blink * .93) * (1 - st.squash * .3) * (1 + breath * .025));
      final lid = (tilt.abs() / 10 * .2 + st.cross * .45).clamp(0.0, .6);
      final lidA = -tilt * rad * sg + st.cross * .35;
      final happy = math.max(st.arch, st.squint).clamp(0.0, 1.0);
      eyes
        ..add([sg * st.gap / 2 * 2.6 + st.lookX * .07, .05 - (st.ey - .27) * 2.6 - st.lookY * .05, ew, eh])
        ..add([lid, lidA, happy, 0]);
    }
    final outfit = switch (w.outfit) {
      'HEADPHONES' => 1.0,
      'HEADSET' => 2.0,
      _ => 0.0,
    };
    final f = <double>[
      pw.toDouble(), ph.toDouble(), //
      cx * q, cy * q, S * q, -.84 - .18, // dónde está y el suelo
      st.lookX * .42, st.lookY * .24, -headDeg * rad, lift,
      1 + st.squash * .12 - .008 * breath, 1 - st.squash * .15 + .012 * breath, 1, r.dim,
      ...eyes[0], ...eyes[2], ...eyes[1], ...eyes[3],
      st.lookX * .04, -.27 - st.lookY * .03, st.mw * .8 * (.8 + .4 * st.open), st.smile * 1.25,
      st.open * .8, 1, 1 + st.level * .5 + st.listen * .15, outfit,
      eye.r, eye.g, eye.b,
    ];
    for (var i = 0; i < f.length; i++) {
      shader.setFloat(i, f[i]);
    }
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()), Paint()..shader = shader);
    final pic = rec.endRecording();
    final img = pic.toImageSync(pw, ph);
    pic.dispose();
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    held.image?.dispose();
    held.image = img;
    _extras(canvas, Offset(cx, cy - lift * S), S, eye, t);
  }

  /// Lo de alrededor de la cabeza: los puntos al pensar, las zetas al dormir, los corazones y la gota de sudor.
  void _extras(Canvas canvas, Offset c, double S, Color eye, double t) {
    final st = r.st;
    Paint fill(Color col) => Paint()..color = col;
    if (st.think > .02) {
      for (var i = 0; i < 3; i++) {
        final b = math.max(0.0, math.sin((t * 2.4 - i * .4) * math.pi / 1.6));
        canvas.drawCircle(
          c + Offset(S * (.78 + i * .17), -S * (1.0 + .08 * b)),
          S * .055,
          fill(eye.withValues(alpha: st.think * (.35 + .65 * b))),
        );
      }
    }
    if (st.sleep > .02) {
      for (var k = 0; k < 2; k++) {
        final ph = (t * .35 + k * .5) % 1;
        final o = c + Offset(S * (.85 + k * .22), -S * (.75 + ph * .55));
        final z = S * (.13 + k * .06);
        final path = Path()
          ..moveTo(o.dx, o.dy)
          ..lineTo(o.dx + z, o.dy)
          ..lineTo(o.dx, o.dy + z)
          ..lineTo(o.dx + z, o.dy + z);
        canvas.drawPath(
          path,
          Paint()
            ..color = eye.withValues(alpha: (1 - ph) * st.sleep)
            ..style = PaintingStyle.stroke
            ..strokeWidth = S * .04
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
    }
    for (final (born, hx) in st.hearts) {
      final ph = ((t - born) / 1.5).clamp(0.0, 1.0);
      final x = c.dx + (hx - .5) * 2.2 * S + math.sin(ph * 7 + hx * 9) * S * .08, y = c.dy - S * (.7 + ph * 1.1), z = S * (.32 + ph * .12);
      final heart = Path()
        ..moveTo(x, y + z * .35)
        ..cubicTo(x - z * .6, y - z * .05, x - z * .35, y - z * .55, x, y - z * .22)
        ..cubicTo(x + z * .35, y - z * .55, x + z * .6, y - z * .05, x, y + z * .35)
        ..close();
      canvas.drawPath(heart, fill(const Color(0xFFFF6B8A).withValues(alpha: (1 - ph) * (ph < .1 ? ph * 10 : 1))));
    }
    if (st.sweat > .02) {
      final ph = (t * .4) % 1;
      final o = c + Offset(S * 1.02, -S * (.55 - ph * .7));
      final col = const Color(0xFF6CC2FF).withValues(alpha: st.sweat * (1 - ph * .6));
      canvas.drawCircle(o, S * .05, fill(col));
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, o.dy - S * .12)
          ..lineTo(o.dx - S * .042, o.dy - S * .02)
          ..lineTo(o.dx + S * .042, o.dy - S * .02)
          ..close(),
        fill(col),
      );
    }
  }

  @override
  bool shouldRepaint(_RobotPainter old) => old.shader != shader;
}
