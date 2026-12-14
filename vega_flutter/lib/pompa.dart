// La cara «Pompa» de Vega: una pompa de jabón en 3D con la cara de luz dentro, dibujada por la gráfica con un sombreador
// (`shaders/pompa.frag`).
//
// Aquí se decide la expresión según el ánimo de Vega y se suaviza el paso de una a otra (los ojos se curvan, la boca se
// abre, la cabeza se inclina…). Para no cargar el teléfono:
//   · se dibuja a la mitad de resolución de la pantalla y se amplía (es una pompa borrosa por naturaleza: no se nota),
//   · como mucho 30 veces por segundo,
//   · y se para sola cuando algo la tapa (TickerMode) o no está en pantalla.
// Si el sombreador no carga, se ve la cara de siempre (`fallback`).

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';

/// Una expresión: lo que el sombreador necesita (ojos, mirada y cabeza, boca, extras y color).
class Expr {
  const Expr(this.v);

  /// alto de ojo, ancho, alegría, — · mirada x, y, inclinación, aplastado · curva de la boca, abierta, «o», ancho ·
  /// mofletes, —, energía, dormida · color (r, g, b).
  final List<double> v;

  static const reposo = Expr([.13, .075, 0, 0, 0, 0, 0, 0, .5, 0, 0, .15, 0, 0, .3, 0, .4, .75, 1]);
  static const feliz = Expr([.1, .085, 1, 0, 0, .02, .07, .05, 1, .28, 0, .2, 1, 0, .8, 0, 1, .78, .3]);
  static const escucho = Expr([.17, .082, 0, 0, 0, .02, -.13, -.03, .2, 0, .55, .1, 0, 0, .75, 0, 1, .58, .15]);
  static const pensando = Expr([.1, .075, 0, 0, .07, .08, .1, 0, 0, 0, 0, .07, 0, 0, .6, 0, .72, .45, 1]);
  static const hablando = Expr([.13, .078, 0, 0, 0, 0, .03, 0, .5, .3, 0, .15, 0, 0, .7, 0, .35, .6, 1]);
  static const sorpresa = Expr([.2, .1, 0, 0, 0, .03, 0, -.09, 0, 0, 1, .1, 0, 0, 1, 0, 1, .4, .6]);
  static const alerta = Expr([.19, .095, 0, 0, 0, .02, 0, -.06, -.2, 0, .6, .1, 0, 0, 1, 0, 1, .27, .23]);
  static const triste = Expr([.1, .07, 0, 0, 0, -.06, -.06, .04, -.9, 0, 0, .13, 0, 0, .2, 0, .45, .55, .85]);
  static const dormida = Expr([.012, .09, 0, 0, 0, -.03, .05, .05, .3, 0, 0, .07, 0, 0, .1, 1, .45, .45, .9]);

  /// La expresión de cada ánimo de Vega (los de `Mood` en Kotlin).
  static Expr of(String mood, {bool confirming = false}) {
    if (confirming) return alerta;
    return switch (mood) {
      'LISTEN' => escucho,
      'THINK' => pensando,
      'TALK' => hablando,
      'HAPPY' => feliz,
      'SLEEP' => dormida,
      'ALERT' => sorpresa,
      'ERROR' => alerta,
      'OFFLINE' => triste,
      _ => reposo,
    };
  }
}

/// Lo que se le pide a la pompa desde fuera, encima de su expresión: a dónde mira (−1…1), cuánto se estira o se inclina
/// (al arrastrarla) y los toques (cada uno la hace temblar). Se lee en cada cuadro: cambiarlo no reconstruye nada.
class PompaPose {
  double lookX = 0, lookY = 0, squash = 0, tilt = 0;
  int pokes = 0;
}

/// La luz de Vega, del color de su ánimo (la de la habitación y la del filo de las tarjetas).
Color pompaLight(String mood, {bool confirming = false}) {
  if (confirming) return const Color(0xFFFF453A);
  return switch (mood) {
    'LISTEN' => const Color(0xFFFF9628),
    'THINK' => const Color(0xFFAF73FF),
    'TALK' => const Color(0xFF5A9BFF),
    'HAPPY' => const Color(0xFFFFC45A),
    'ALERT' => const Color(0xFFFF6EAA),
    'ERROR' => const Color(0xFFFF453A),
    'OFFLINE' => const Color(0xFF6E7DB4),
    'SLEEP' => const Color(0xFF5A50AA),
    _ => const Color(0xFF64B4FF),
  };
}

class Pompa extends StatefulWidget {
  const Pompa({
    super.key,
    required this.mood,
    this.confirming = false,
    required this.background,
    required this.fallback,
    this.pose,
    this.fps = 30,
  });

  final String mood;
  final bool confirming;

  /// El color de lo que hay detrás (la tarjeta), para que el borde no se note.
  final Color background;

  /// Lo que se ve si el sombreador no carga.
  final Widget fallback;

  /// Mirada, estirones y toques desde fuera (la pompa del inicio «Ambiente»).
  final PompaPose? pose;

  /// Cuántas veces por segundo se dibuja como mucho (60 mientras se arrastra: si no, va a tirones).
  final int fps;

  /// Carga el sombreador por adelantado (las pruebas lo esperan antes de la primera captura).
  static Future<void> preload() => _PompaState.preload();

  @override
  State<Pompa> createState() => _PompaState();
}

class _PompaState extends State<Pompa> with SingleTickerProviderStateMixin {
  static Future<ui.FragmentProgram>? _program;

  /// Carga el sombreador antes de que haga falta (en las pruebas, para que la primera captura ya lo tenga).
  static Future<ui.FragmentProgram> preload() => _program ??= ui.FragmentProgram.fromAsset('shaders/pompa.frag').then((p) => _loaded = p);

  /// El sombreador ya cargado: una pompa nueva (al cambiar de pantalla) sale dibujada desde el primer cuadro.
  static ui.FragmentProgram? _loaded;

  ui.FragmentShader? shader;
  bool failed = false;
  late final Ticker ticker;
  final frame = ValueNotifier<int>(0);
  Duration? lastTick;
  double time = 0;

  /// Entre cuadro y cuadro el reloj se para y lo vuelve a arrancar este temporizador: un reloj de animación en marcha hace que
  /// Flutter dibuje la pantalla entera 60 veces por segundo aunque nada cambie (medido en el Redmi: 60 cuadros y ~80 % de
  /// procesador con el inicio quieto). Así se dibujan solo los cuadros de la Pompa.
  Timer? wake;

  /// La expresión de ahora (va camino de la del ánimo) y lo que se le suma al animar.
  final cur = List<double>.of(Expr.reposo.v);
  final held = _Held();
  final out = List<double>.filled(19, 0);

  /// El temblor al tocarla (se apaga solo) y los toques ya vistos.
  double wob = 0;
  int pokes = 0;

  @override
  void initState() {
    super.initState();
    ticker = createTicker(_tick)..start();
    if (_loaded case final p?) {
      shader = p.fragmentShader();
      return;
    }
    preload().then(
      (p) {
        if (mounted) setState(() => shader = p.fragmentShader());
      },
      onError: (_) {
        if (mounted) setState(() => failed = true);
      },
    );
  }

  @override
  void dispose() {
    wake?.cancel();
    ticker.dispose();
    shader?.dispose();
    held.image?.dispose();
    frame.dispose();
    super.dispose();
  }

  void _tick(Duration _) {
    // La hora del cuadro (no la del reloj, que se reinicia al pararlo); en las pruebas, la del reloj falso.
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final dt = lastTick == null ? 0.0 : math.min((now - lastTick!).inMicroseconds / 1e6, 0.1);
    lastTick = now;
    time += dt;
    final pose = widget.pose;
    if (pose != null && pose.pokes != pokes) {
      pokes = pose.pokes;
      wob = 1;
    }
    wob *= math.exp(-dt * 3.2);
    // Hacia la expresión del ánimo, suave (como un muelle amortiguado).
    final target = Expr.of(widget.mood, confirming: widget.confirming).v;
    final k = math.min(1.0, dt * 7);
    for (var i = 0; i < cur.length; i++) {
      cur[i] += (target[i] - cur[i]) * k;
    }
    _animate();
    frame.value++;
    // Como mucho `fps` cuadros por segundo (30 de sobra para una cara): para el reloj hasta el siguiente.
    if (widget.fps < 55) {
      ticker.stop();
      wake?.cancel();
      wake = Timer(Duration(microseconds: (1e6 / widget.fps).round() - 6000), () {
        if (mounted && !ticker.isActive) ticker.start();
      });
    }
  }

  /// Lo que se mueve solo encima de la expresión: el bote, la respiración, la boca al hablar, la mirada al pensar…
  void _animate() {
    final t = time;
    for (var i = 0; i < 19; i++) {
      out[i] = cur[i];
    }
    final mood = widget.confirming ? 'CONFIRM' : widget.mood;
    out[13] = math.sin(t * 1.6) * .03 * (1 + cur[14]);
    out[7] += math.sin(t * 2.1) * .012;
    switch (mood) {
      case 'HAPPY':
        out[7] += (math.sin(t * 6)).abs() * .05 - .025;
      case 'TALK':
        out[9] = .12 + .32 * (math.sin(t * 9) * math.sin(t * 3.7 + 1)).abs();
      case 'THINK':
        out[4] = .05 * math.cos(t * .9) + .03;
        out[5] = .08 + .02 * math.sin(t * 1.3);
      case 'LISTEN':
        out[6] += math.sin(t * 2.4) * .02;
    }
    final pose = widget.pose;
    if (pose != null) {
      // Mira hacia donde se le dice (salvo pensando o dormida, que miran a lo suyo) y gira un poco la cabeza.
      if (mood != 'THINK' && mood != 'SLEEP') {
        out[4] += pose.lookX * .07;
        out[5] += pose.lookY * .05;
        out[6] -= pose.lookX * .06;
      }
      out[7] += pose.squash;
      out[6] += pose.tilt;
    }
    if (wob > .002) {
      out[7] += math.sin(t * 24) * .09 * wob;
      out[6] += math.sin(t * 15) * .06 * wob;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (failed) return widget.fallback;
    final s = shader;
    if (s == null) return const SizedBox.expand();
    return RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _PompaPainter(s, out, () => time, widget.background, held, frame)),
    );
  }
}

/// La imagen del cuadro anterior: se suelta al pintar el siguiente.
class _Held {
  ui.Image? image;
}

class _PompaPainter extends CustomPainter {
  _PompaPainter(this.shader, this.v, this.time, this.background, this.held, Listenable repaint) : super(repaint: repaint);

  final ui.FragmentShader shader;
  final List<double> v;
  final double Function() time;
  final Color background;
  final _Held held;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // A la mitad de resolución de la pantalla (en puntos lógicos, que en el Redmi es ~la mitad de los píxeles).
    final w = size.width.ceil(), h = size.height.ceil();
    var i = 0;
    shader
      ..setFloat(i++, w.toDouble())
      ..setFloat(i++, h.toDouble())
      ..setFloat(i++, time());
    for (final x in v.take(16)) {
      shader.setFloat(i++, x);
    }
    for (final x in v.skip(16)) {
      shader.setFloat(i++, x);
    }
    shader
      ..setFloat(i++, background.r)
      ..setFloat(i++, background.g)
      ..setFloat(i++, background.b);
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..shader = shader);
    final pic = rec.endRecording();
    final img = pic.toImageSync(w, h);
    pic.dispose();
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    held.image?.dispose();
    held.image = img;
  }

  @override
  bool shouldRepaint(_PompaPainter old) => old.shader != shader || old.background != background;
}
