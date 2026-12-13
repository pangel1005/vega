// El inicio del aspecto «Cristal» (800 × 360 dp), con las piezas de la pantalla de inicio de iOS:
//
//   ┌──────────────────┬─────────────────────────────────┐
//   │ ◉ Di «Vega»  🎥🎙☾ │ Jueves 22 oct        ┌◯ ◯ ◯────┐ │   la fecha y la hora como en la pantalla de bloqueo;
//   │                  │ 14:05                └─────────┘ │   el PC como el widget «Baterías»
//   │     la cara      ├─────────────────────────────────┤
//   │                  │ ahora: música, juego o avisos     │   como una actividad en directo
//   │ ┌notificación──┐ ├────────┬────────┬────────┬───────┤
//   │ └──────────────┘ │ widget │ widget │ widget │ widget│   widgets pequeños
//   ├──────────────────┴────────┴────────┴────────┴───────┤
//   │  iconos de app sobre el fondo (mantener: menú de iOS) │
//   └─────────────────────────────────────────────────────┘

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'face.dart';
import 'ios.dart';
import 'link.dart';

class Home extends StatelessWidget {
  const Home({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  J get s => link.state;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Wallpaper(p: p, accent: _accent(s)),
        Padding(
          padding: EdgeInsets.fromLTRB(inset.left + 12, inset.top + 10, inset.right + 12 + s.d('railInset'), inset.bottom + 4),
          child: Column(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 40, child: FaceWidget(link: link, p: p)),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 60,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 76,
                            child: Row(
                              children: [
                                Expanded(child: LockClock(link: link, p: p)),
                                SizedBox(width: 212, child: PcWidget(link: link, p: p)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Expanded(child: NowWidget(link: link, p: p)),
                          const SizedBox(height: 10),
                          SizedBox(height: 62, child: SmallWidgets(link: link, p: p)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 82, child: HomeIcons(link: link, p: p)),
            ],
          ),
        ),
        IgnorePointer(child: SiriEdge(mood: s.s('mood'))),
      ],
    );
  }
}

Color? _accent(J s) => switch (s.s('now')) {
      'game' => Color(s.o('game')?.i('accent') ?? 0xFFFF375F),
      'music' => Color(s.o('media')?.i('accent') ?? 0xFFFF9F0A),
      _ => null,
    };

/// El color de Vega según su ánimo, con los colores de iOS (naranja al escuchar, como el punto del micrófono).
Color moodColor(String mood, Ios p, Color? base) => switch (mood) {
      'LISTEN' => p.orange,
      'THINK' => p.purple,
      'HAPPY' => p.green,
      'ERROR' || 'ALERT' => p.red,
      'SLEEP' || 'OFFLINE' => p.gray,
      _ => base ?? (p.night ? const Color(0xFF64D2FF) : p.blue),
    };

// ───────────────────────── el fondo ─────────────────────────

/// Un fondo de pantalla de manchas de color muy desenfocadas (como los de iOS), que se tiñe con la música o el juego.
class Wallpaper extends StatelessWidget {
  const Wallpaper({super.key, required this.p, this.accent});
  final Ios p;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final tone = accent ?? (p.night ? const Color(0xFF3B5BFF) : const Color(0xFFFF8A4C));
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: tone),
      duration: const Duration(milliseconds: 1200),
      builder: (_, c, _) => CustomPaint(painter: _WallPainter(p.night, c ?? tone)),
    );
  }
}

class _WallPainter extends CustomPainter {
  _WallPainter(this.night, this.tone);
  final bool night;
  final Color tone;

  void _blob(Canvas canvas, Color c, Offset at, double r, double a) {
    canvas.drawCircle(
      at,
      r,
      Paint()..shader = RadialGradient(colors: [c.withValues(alpha: a), c.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: at, radius: r)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, rect = Offset.zero & size;
    if (night) {
      canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF050814), Color(0xFF0B1433), Color(0xFF060A1C)]).createShader(rect));
      _blob(canvas, const Color(0xFF1E4BFF), Offset(0.18 * w, 1.05 * h), 0.62 * w, 0.85);
      _blob(canvas, const Color(0xFF6D35E8), Offset(0.72 * w, 0.05 * h), 0.45 * w, 0.55);
      _blob(canvas, tone, Offset(0.98 * w, 0.92 * h), 0.42 * w, 0.6);
      _blob(canvas, const Color(0xFF38BDF8), Offset(0.42 * w, 0.55 * h), 0.22 * w, 0.18);
    } else {
      canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6E9BFF), Color(0xFF3D63F0), Color(0xFF2846C9)]).createShader(rect));
      _blob(canvas, const Color(0xFF9FE3FF), Offset(0.06 * w, -0.05 * h), 0.5 * w, 0.95);
      _blob(canvas, const Color(0xFFB57CFF), Offset(0.66 * w, 0.25 * h), 0.36 * w, 0.55);
      _blob(canvas, tone, Offset(1.0 * w, 1.08 * h), 0.55 * w, 0.95);
      _blob(canvas, const Color(0xFFFF6FA8), Offset(0.45 * w, 1.1 * h), 0.3 * w, 0.5);
    }
  }

  @override
  bool shouldRepaint(_WallPainter old) => old.night != night || old.tone != tone;
}

// ───────────────────────── la cara ─────────────────────────

class FaceWidget extends StatelessWidget {
  const FaceWidget({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final face = s.o('face') ?? const J({});
    final base = face.inull('accent')?.let(Color.new);
    final mood = s.s('mood');
    final glow = moodColor(mood, p, base);
    final reply = s.o('reply') ?? const J({});
    final cam = s.o('camera') ?? const J({});
    return Glass(
      p: p,
      child: Stack(
        children: [
          // De noche, la luz del color de Vega detrás de la cara.
          if (p.night)
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.15), radius: 0.75, colors: [glow.withValues(alpha: 0.3), glow.withValues(alpha: 0)])),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _Status(s: s, p: p)),
                    if (cam.b('available')) ...[
                      Opacity(
                        opacity: cam.b('busy') ? 0.45 : 1,
                        child: RoundToggle(icon: 'camera', on: cam.b('on'), color: p.green, p: p, onTap: () => link.act('camera')),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Opacity(
                      opacity: s.b('linked') ? 1 : 0.4,
                      child: RoundToggle(icon: 'mic', on: s.b('mic'), color: p.orange, p: p, onTap: () => link.act('mic')),
                    ),
                    const SizedBox(width: 6),
                    // Dormir pide mantener el dedo (un roce no duerme a Vega).
                    Press(
                      onLong: () => link.act('sleep'),
                      scale: 0.88,
                      child: RoundToggle(icon: 'sleep', on: false, color: p.gray, p: p),
                    ),
                  ],
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => link.act('face'),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(10, face.s('outfit') == 'HEADPHONES' || face.s('outfit') == 'HEADSET' ? 16 : 2, 10, 4),
                      child: Face(
                        mood: mood,
                        ink: p.night ? glow : const Color(0xFF1C1C1E),
                        night: p.night,
                        hot: face.b('hot'),
                        low: face.b('low'),
                        game: face.b('game'),
                        outfit: face.s('outfit'),
                        bob: face.b('bob'),
                        pulse: link.pulse,
                        glance: link.glance,
                      ),
                    ),
                  ),
                ),
                if (reply.s('line').isNotEmpty)
                  Notice(p: p, name: s.s('assistant'), who: reply.s('who'), line: reply.s('line'), bad: reply.b('bad'), onTap: () => link.act('chat')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

/// Lo que hace Vega, como el título de un widget: su icono y una palabra en su color; ondas al oír o hablar, puntos al pensar.
class _Status extends StatelessWidget {
  const _Status({required this.s, required this.p});
  final J s;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final mood = s.s('mood');
    final confirming = s.b('confirming');
    final color = confirming ? p.red : mood == 'IDLE' ? p.label : moodColor(mood, p, null);
    final timer = s.s('timer');
    return Row(
      children: [
        VegaMini(color: confirming ? p.red : mood == 'IDLE' ? p.blue : moodColor(mood, p, null), size: 22),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            confirming ? 'Confirma · ${s.i('secondsLeft')}' : s.s('moodLabel'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t(15, color, weight: FontWeight.w600),
          ),
        ),
        if (mood == 'LISTEN' || mood == 'TALK') ...[const SizedBox(width: 7), Bars(color: mood == 'LISTEN' ? p.orange : p.blue)],
        if (mood == 'THINK') ...[const SizedBox(width: 7), Dots(color: p.purple)],
        if (timer.isNotEmpty && !confirming) ...[const SizedBox(width: 8), Text(timer, style: t(15, p.orange, weight: FontWeight.w600))],
      ],
    );
  }
}

/// Un botón redondo de cristal (cámara, micrófono, dormir): encendido se llena de su color, como en el Centro de control.
class RoundToggle extends StatelessWidget {
  const RoundToggle({super.key, required this.icon, required this.on, required this.color, required this.p, this.onTap, this.size = 30});
  final String icon;
  final bool on;
  final Color color;
  final Ios p;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final body = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on ? color : p.label.withValues(alpha: p.night ? 0.14 : 0.07)),
      child: Icon(symbol(icon), size: size * 0.5, color: on ? const Color(0xFFFFFFFF) : p.label),
    );
    return onTap == null ? body : Press(onTap: onTap, scale: 0.88, child: body);
  }
}

/// Cuatro barras que suben y bajan (oír o hablar).
class Bars extends StatefulWidget {
  const Bars({super.key, required this.color});
  final Color color;
  @override
  State<Bars> createState() => _BarsState();
}

class _BarsState extends State<Bars> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 17,
        height: 14,
        child: CustomPaint(
          painter: _Painter(c, (canvas, size) {
            final bw = size.width / 7;
            for (var i = 0; i < 4; i++) {
              final v = 0.3 + 0.7 * math.sin((c.value + i * 0.27) * 2 * math.pi).abs();
              final bh = size.height * v;
              canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(i * bw * 2, (size.height - bh) / 2, bw, bh), Radius.circular(bw / 2)), Paint()..color = widget.color);
            }
          }),
        ),
      );
}

/// Tres puntos que se encienden por turnos (pensar).
class Dots extends StatefulWidget {
  const Dots({super.key, required this.color});
  final Color color;
  @override
  State<Dots> createState() => _DotsState();
}

class _DotsState extends State<Dots> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 20,
        height: 8,
        child: CustomPaint(
          painter: _Painter(c, (canvas, size) {
            final r = size.height / 2, ph = c.value * 3;
            for (var i = 0; i < 3; i++) {
              final on = 1 - math.min(1.0, (ph - i - 0.5).abs());
              canvas.drawCircle(Offset(r + i * (size.width - 2 * r) / 2, r), r, Paint()..color = widget.color.withValues(alpha: 0.35 + 0.65 * on));
            }
          }),
        ),
      );
}

class _Painter extends CustomPainter {
  _Painter(Listenable l, this.draw) : super(repaint: l);
  final void Function(Canvas, Size) draw;
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_Painter old) => true;
}

/// La luz de colores del borde de la pantalla (como la de Siri), mientras Vega te oye, piensa o habla.
class SiriEdge extends StatefulWidget {
  const SiriEdge({super.key, required this.mood});
  final String mood;
  @override
  State<SiriEdge> createState() => _SiriEdgeState();
}

class _SiriEdgeState extends State<SiriEdge> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));

  bool get active => widget.mood == 'LISTEN' || widget.mood == 'THINK' || widget.mood == 'TALK';

  @override
  void initState() {
    super.initState();
    if (active) c.repeat();
  }

  @override
  void didUpdateWidget(SiriEdge old) {
    super.didUpdateWidget(old);
    if (active && !c.isAnimating) c.repeat();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  static const _colors = [Color(0xFFFF9F0A), Color(0xFFFF375F), Color(0xFFBF5AF2), Color(0xFF0A84FF), Color(0xFF64D2FF), Color(0xFFFF9F0A)];

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: active ? 1 : 0),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOut,
      onEnd: () {
        if (!active) c.stop();
      },
      builder: (_, k, _) => k < 0.01
          ? const SizedBox.expand()
          : CustomPaint(
              size: Size.infinite,
              painter: _Painter(c, (canvas, size) {
                final rect = Offset.zero & size;
                final shape = RSuperellipse.fromRectAndRadius(rect, const Radius.circular(26));
                final shader = SweepGradient(colors: _colors, transform: GradientRotation(c.value * 2 * math.pi)).createShader(rect);
                canvas.save();
                canvas.clipRSuperellipse(shape);
                for (final (w, a) in [(34.0, 0.25), (14.0, 0.5), (5.0, 1.0)]) {
                  canvas.drawRSuperellipse(
                    shape,
                    Paint()
                      ..shader = shader
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = w
                      ..color = Color.fromRGBO(255, 255, 255, a * k),
                  );
                }
                canvas.restore();
              }),
            ),
    );
  }
}

/// Lo que dice Vega, como una notificación de iOS: su icono, su nombre, «ahora» y el texto.
class Notice extends StatelessWidget {
  const Notice({super.key, required this.p, required this.name, required this.who, required this.line, required this.bad, this.onTap});
  final Ios p;
  final String name, who, line;
  final bool bad;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Press(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
        decoration: ShapeDecoration(shape: squircle(18), color: p.night ? const Color(0x17FFFFFF) : const Color(0x1A767680)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                VegaMini(color: bad ? p.red : p.blue, size: 18),
                const SizedBox(width: 7),
                Expanded(child: Text(name, maxLines: 1, style: t(13, p.label, weight: FontWeight.w600))),
                Text('ahora', style: t(12, p.label2)),
              ],
            ),
            const SizedBox(height: 3),
            if (who.isNotEmpty) Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, bad ? p.red : p.label, weight: FontWeight.w600)),
            Text(line, maxLines: who.isEmpty ? 3 : 2, overflow: TextOverflow.ellipsis, style: t(14, p.label, height: 18)),
          ],
        ),
      ),
    );
  }
}

/// El icono de Vega en pequeño: sus dos ojos de cápsula sobre su color.
class VegaMini extends StatelessWidget {
  const VegaMini({super.key, required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: size,
        height: size,
        decoration: ShapeDecoration(shape: squircle(size * 0.225), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighter(color), color])),
        child: CustomPaint(painter: VegaEyes(const Color(0xFFFFFFFF))),
      );
}

// ───────────────────────── la hora y el PC ─────────────────────────

/// La fecha encima de la hora, como en la pantalla de bloqueo.
class LockClock extends StatelessWidget {
  const LockClock({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Text(s.s('date'), style: t(15, const Color(0xEBFFFFFF), weight: FontWeight.w600, shadow: true)),
              if (s.s('link').isNotEmpty) ...[const SizedBox(width: 8), Text(s.s('link'), style: t(14, p.yellow, weight: FontWeight.w600, shadow: true))],
              if (s.b('update')) ...[
                const SizedBox(width: 8),
                CupertinoButton.filled(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 22),
                  borderRadius: BorderRadius.circular(11),
                  onPressed: () => link.act('update'),
                  child: Text('Actualizar', style: t(12, const Color(0xFFFFFFFF), weight: FontWeight.w600)),
                ),
              ],
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(s.s('clock'), style: t(54, const Color(0xFFFFFFFF), weight: FontWeight.w700, height: 56, shadow: true)),
          ),
        ],
      ),
    );
  }
}

/// El PC como el widget «Baterías» de iOS: tres anillos (carga, temperatura de la gráfica, memoria) con su cifra debajo.
class PcWidget extends StatelessWidget {
  const PcWidget({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  Color level(double f) => f >= 0.9 ? p.red : f >= 0.75 ? p.orange : p.green;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final pc = s.o('pc');
    final load = pc?.inull('load');
    final temp = pc?.inull('temp');
    final ram = pc?.dn('ram');
    final tf = temp == null ? null : ((temp - 30) / 60).clamp(0.0, 1.0);
    final notes = s.i('notes');
    return Press(
      onTap: () => link.act('mesa'),
      scale: 0.96,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Glass(
              p: p,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Gauge(f: load == null ? null : load / 100, color: load == null ? p.gray : level(load / 100), icon: 'cpu', value: load == null ? '—' : '$load %', p: p),
                  Gauge(f: tf, color: tf == null ? p.gray : level(tf), icon: 'thermo', value: temp == null ? '—' : '$temp°', p: p),
                  Gauge(f: ram, color: ram == null ? p.gray : level(ram), icon: 'memory', value: ram == null ? '—' : '${(ram * 100).round()} %', p: p),
                ],
              ),
            ),
          ),
          if (notes > 0)
            Positioned(
              right: -4,
              top: -4,
              child: GestureDetector(onTap: () => link.act('notes'), child: Badge(n: notes, p: p)),
            ),
        ],
      ),
    );
  }
}

class Badge extends StatelessWidget {
  const Badge({super.key, required this.n, required this.p});
  final int n;
  final Ios p;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 22),
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.red, borderRadius: BorderRadius.circular(11)),
        child: Text(n > 99 ? '99+' : '$n', style: t(13, const Color(0xFFFFFFFF), weight: FontWeight.w600)),
      );
}

class Gauge extends StatelessWidget {
  const Gauge({super.key, required this.f, required this.color, required this.icon, required this.value, required this.p});
  final double? f;
  final Color color;
  final String icon, value;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: (f ?? 0).clamp(0, 1)),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (_, v, child) => CustomPaint(
            painter: _Ring(v, color, p.label.withValues(alpha: 0.1)),
            child: child,
          ),
          child: SizedBox(width: 42, height: 42, child: Icon(symbol(icon), size: 18, color: p.label)),
        ),
        const SizedBox(height: 3),
        Text(value, style: t(12, p.label, weight: FontWeight.w600)),
      ],
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.v, this.color, this.track);
  final double v;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 4.0;
    final r = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    canvas.drawArc(r, 0, 2 * math.pi, false, Paint()..color = track..style = PaintingStyle.stroke..strokeWidth = w);
    if (v > 0) {
      canvas.drawArc(r, -math.pi / 2, 2 * math.pi * math.max(v, 0.03), false, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = w..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.v != v || old.color != color || old.track != track;
}

// ───────────────────────── ahora ─────────────────────────

/// Lo que pasa ahora, como una actividad en directo de iOS: el juego, la música o los avisos que vienen.
class NowWidget extends StatelessWidget {
  const NowWidget({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final now = link.state.s('now');
    return Glass(
      p: p,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: KeyedSubtree(
          key: ValueKey(now),
          child: switch (now) {
            'game' => _NowGame(link: link, p: p),
            'music' => _NowMusic(link: link, p: p),
            _ => _NowAlerts(link: link, p: p),
          },
        ),
      ),
    );
  }
}

/// La portada (o un degradado de su color con un símbolo), con esquinas continuas y una sombra suave.
class Cover extends StatelessWidget {
  const Cover({super.key, this.image, required this.accent, required this.icon, this.size = 76});
  final ImageProvider? image;
  final Color accent;
  final String icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: ShapeDecoration(
          shape: squircle(12),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighter(accent, 0.3), accent]),
          shadows: const [BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: image != null ? Image(image: image!, fit: BoxFit.cover, gaplessPlayback: true) : Icon(symbol(icon), color: const Color(0xFFFFFFFF), size: size * 0.42),
      );
}

/// El título de un widget de iOS: un símbolo y una palabra en el color del widget.
class WidgetTitle extends StatelessWidget {
  const WidgetTitle({super.key, required this.icon, required this.text, required this.color});
  final String icon, text;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(symbol(icon), size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(13, color, weight: FontWeight.w600))),
        ],
      );
}

String _clock(double seconds) {
  final s = seconds.floor().clamp(0, 359999);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class _NowMusic extends StatelessWidget {
  const _NowMusic({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final m = link.state.o('media') ?? const J({});
    final pos = m.d('pos'), dur = m.d('dur');
    final playing = m.b('playing');
    return Press(
      onTap: () => link.act('music'),
      scale: 0.98,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Cover(image: link.image(m.m['art'] as String?), accent: Color(m.i('accent')), icon: 'note'),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.s('title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(17, p.label, weight: FontWeight.w600)),
                  Text(m.s('artist'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(15, p.label2)),
                  const SizedBox(height: 9),
                  // La barra avanza sola entre lectura y lectura.
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: dur > 0 ? (pos / dur).clamp(0, 1) : 0),
                    duration: Duration(milliseconds: playing ? 1000 : 200),
                    builder: (_, f, _) => Bar(f: f, color: p.label.withValues(alpha: 0.8), track: p.label.withValues(alpha: 0.13)),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(_clock(pos), style: t(11, p.label2, weight: FontWeight.w500)),
                      const Spacer(),
                      Text('-${_clock(dur - pos)}', style: t(11, p.label2, weight: FontWeight.w500)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            _Glyph(icon: 'prev', color: p.label, size: 24, onTap: () => link.act('media', 'previous')),
            _Glyph(icon: playing ? 'pause' : 'play-solid', color: p.label, size: 30, onTap: () => link.act('media', 'play_pause')),
            _Glyph(icon: 'next', color: p.label, size: 24, onTap: () => link.act('media', 'next')),
          ],
        ),
      ),
    );
  }
}

class Bar extends StatelessWidget {
  const Bar({super.key, required this.f, required this.color, required this.track, this.h = 5});
  final double f, h;
  final Color color, track;
  @override
  Widget build(BuildContext context) => Container(
        height: h,
        decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(h / 2)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: f.clamp(0, 1),
          child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(h / 2))),
        ),
      );
}

class _Glyph extends StatelessWidget {
  const _Glyph({required this.icon, required this.color, required this.size, required this.onTap});
  final String icon;
  final Color color;
  final double size;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Press(
        onTap: onTap,
        scale: 0.82,
        child: SizedBox(width: 44, height: 44, child: Icon(symbol(icon), color: color, size: size)),
      );
}

class _NowGame extends StatelessWidget {
  const _NowGame({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final g = link.state.o('game') ?? const J({});
    final gpu = g.inull('gpu'), temp = g.inull('gpuTemp');
    final score = g.s('score');
    return Press(
      onTap: () => link.act('game'),
      scale: 0.98,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Cover(image: link.image(g.m['art'] as String?), accent: Color(g.i('accent')), icon: 'pad'),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WidgetTitle(icon: 'pad', text: g.s('source'), color: p.red),
                  Text(g.s('name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(17, p.label, weight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text('Gráfica', style: t(12, p.label2)),
                      const Spacer(),
                      Text('${gpu == null ? '—' : '$gpu %'}${temp == null ? '' : ' · $temp°'}', style: t(12, p.label, weight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Bar(f: (gpu ?? 0) / 100, color: Color(g.i('accent')), track: p.label.withValues(alpha: 0.13)),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(score.isNotEmpty ? score : g.s('session'), style: t(30, p.label, weight: FontWeight.w600)),
                Text(score.isNotEmpty ? g.s('match') : 'de partida', style: t(12, p.label2)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NowAlerts extends StatelessWidget {
  const _NowAlerts({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final list = s.list('upcoming');
    final next = list.isEmpty ? null : list.first;
    final local = s.s('timer');
    final isTimer = next == null || next.s('kind') == 'timer';
    final title = next == null && local.isEmpty ? 'Avisos' : isTimer ? 'Temporizador' : 'Recordatorio';
    Widget big(String a, String b) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a, maxLines: 1, style: t(24, p.label, weight: FontWeight.w600)),
            Text(b, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, p.label2)),
          ],
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WidgetTitle(icon: isTimer ? 'timer' : 'bell', text: title, color: p.orange),
                const Spacer(),
                if (next != null || local.isNotEmpty) ...[
                  Text(next?.s('left') ?? local, style: t(38, p.label, weight: FontWeight.w600)),
                  if (next != null && next.s('kind') != 'timer') Text(next.s('text'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, p.label2)),
                ] else if (!s.b('linked'))
                  big('Sin conexión', 'Los avisos vuelven con el PC')
                else
                  big('Nada pendiente', 'Pídeme un temporizador o un aviso'),
              ],
            ),
          ),
          if (list.length > 1) ...[
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (i, u) in list.skip(1).take(2).indexed) ...[
                    if (i > 0) Padding(padding: const EdgeInsets.only(left: 22), child: Container(height: 0.5, color: p.separator)),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: u.s('kind') == 'timer' ? p.orange : p.blue, width: 1.6)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(u.s('kind') == 'timer' ? 'Temporizador' : u.s('text'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, p.label))),
                          const SizedBox(width: 8),
                          Text(u.s('left'), style: t(14, p.label2)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────── widgets pequeños ─────────────────────────

Color fichaColor(String key, Ios p) => switch (key) {
      'moodle' => p.blue,
      'gastos' => p.green,
      'estudio' => p.indigo,
      'gym' => p.orange,
      _ => p.teal,
    };

/// Las fichas elegidas, como widgets pequeños de iOS: el título en su color arriba y el valor grande debajo.
class SmallWidgets extends StatelessWidget {
  const SmallWidgets({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final fichas = link.state.list('fichas');
    return Row(
      children: [
        for (final (i, f) in fichas.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Press(
              onTap: () => link.act('ficha', f.s('key')),
              scale: 0.95,
              child: Glass(
                p: p,
                radius: 18,
                padding: const EdgeInsets.fromLTRB(11, 8, 8, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WidgetTitle(icon: f.s('icon'), text: f.s('name'), color: fichaColor(f.s('key'), p)),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(f.s('value'), maxLines: 1, style: t(17, p.label, weight: FontWeight.w600)),
                        if (f.s('sub').isNotEmpty) ...[
                          const SizedBox(width: 5),
                          Expanded(child: Text(f.s('sub'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(12, f.b('alert') ? p.red : p.label2))),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ───────────────────────── iconos ─────────────────────────

/// Los botones rápidos como iconos de app sobre el fondo, con su nombre en blanco. Mantener pulsado abre el menú de iOS.
class HomeIcons extends StatelessWidget {
  const HomeIcons({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final pending = s.s('pendingId');
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final a in s.list('quick'))
          HomeIcon(
            p: p,
            label: a.s('label'),
            icon: a.s('icon'),
            color: p.tone(a.s('color')),
            image: link.image(a.m['art'] as String?),
            enabled: s.b('canAct'),
            confirming: pending == a.s('id'),
            secondsLeft: s.i('secondsLeft'),
            onTap: () => link.act('press', a.s('id')),
            onEdit: () => link.act('edit', a.s('id')),
          ),
        HomeIcon(p: p, label: 'Mesa', icon: 'sliders', color: p.indigo, onTap: () => link.act('mesa')),
        HomeIcon(p: p, label: 'Ajustes', icon: 'gear', color: const Color(0xFF8E8E93), onTap: () => link.act('more', true)),
      ],
    );
  }
}

class HomeIcon extends StatelessWidget {
  const HomeIcon({
    super.key,
    required this.p,
    required this.label,
    required this.icon,
    required this.color,
    this.image,
    this.enabled = true,
    this.confirming = false,
    this.secondsLeft = 0,
    required this.onTap,
    this.onEdit,
    this.size = 54,
    this.dark = false,
  });

  final Ios p;
  final String label, icon;
  final Color color;
  final ImageProvider? image;
  final bool enabled, confirming;
  final int secondsLeft;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final double size;

  /// El nombre en el color del texto (en Ajustes) en vez de en blanco sobre el fondo.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final picture = confirming
        ? Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: ShapeDecoration(shape: squircle(size * 0.225), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighter(p.red), p.red])),
            child: Text('$secondsLeft', style: t(24, const Color(0xFFFFFFFF), weight: FontWeight.w600)),
          )
        : AppIcon(icon: icon, color: color, size: size, image: image);
    final name = Text(
      confirming ? '¿Seguro?' : label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: dark ? t(11, confirming ? p.red : p.label, weight: FontWeight.w500) : t(12, const Color(0xFFFFFFFF), weight: confirming ? FontWeight.w700 : FontWeight.w500, shadow: true),
    );
    // Mantener pulsado: el icono se levanta, el resto se desenfoca y sale el menú (como en iOS).
    final canTap = enabled || confirming;
    final lifted = onEdit == null
        ? Press(onTap: canTap ? onTap : null, scale: 0.86, dim: true, child: picture)
        : CupertinoContextMenu.builder(
            enableHapticFeedback: true,
            actions: [
              CupertinoContextMenuAction(
                trailingIcon: CupertinoIcons.pencil,
                onPressed: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  onEdit!();
                },
                child: const Text('Editar botón'),
              ),
              CupertinoContextMenuAction(
                trailingIcon: symbol(icon),
                onPressed: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  onTap();
                },
                child: Text(label),
              ),
            ],
            // El toque normal va dentro: si no, el menú se lo queda.
            builder: (_, _) => GestureDetector(onTap: canTap ? onTap : null, child: picture),
          );
    return Opacity(
      opacity: enabled || confirming ? 1 : 0.45,
      child: SizedBox(
        width: 84,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            lifted,
            const SizedBox(height: 5),
            name,
          ],
        ),
      ),
    );
  }
}
