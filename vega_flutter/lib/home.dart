// El inicio del aspecto «Cristal», con el lenguaje de iOS 26 (cristal líquido de `liquid_glass_widgets`):
//
//   ┌─────────────────────┬──────────────────────────────────┐
//   │ (◉ Di «Vega» ≀≀)  ◯ ◯ ◯ │ Jueves 22 oct       ┌◯ ◯ ◯─────┐ │  arriba a la izquierda, lo que hace Vega en una
//   │                     │ 14:05               └──────────┘ │  cápsula de cristal y los botones redondos de cristal
//   │      la cara        ├──────────────────────────────────┤  (cámara, micrófono, dormir)
//   │  (sobre el fondo)   │ ahora: música, juego o avisos      │  la cara va sobre el fondo, sin tarjeta, como la hora
//   │ ┌notificación────┐  ├────────┬────────┬────────┬───────┤  de la pantalla de bloqueo
//   │ └────────────────┘  │ widget │ widget │ widget │ widget│
//   ├─────────────────────┴──────────────────────────────────┤
//   │        ┌ dock de cristal: iconos sin nombre ┐            │  mantener un icono: menú de iOS
//   └─────────────────────────────────────────────────────────┘
//
// Como manda Apple para iOS 26: el cristal va en lo que flota (dock, botones, notificación, widgets); el fondo es de color.

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:mesh/mesh.dart';

import 'face.dart';
import 'ios.dart';
import 'link.dart';
import 'pompa.dart';

class Home extends StatelessWidget {
  const Home({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  J get s => link.state;

  @override
  Widget build(BuildContext context) {
    final inset = s.safe(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Wallpaper(p: p, accent: _accent(s)),
        Padding(
          padding: EdgeInsets.fromLTRB(inset.left + 14, inset.top + 12, inset.right + 14 + s.d('railInset'), inset.bottom + 8),
          child: Column(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 40,
                      child: FaceSide(link: link, p: p),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 60,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 74,
                            child: Row(
                              children: [
                                Expanded(
                                  child: LockClock(link: link, p: p),
                                ),
                                SizedBox(
                                  width: 206,
                                  child: PcWidget(link: link, p: p),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Expanded(
                            child: NowWidget(link: link, p: p),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 60,
                            child: SmallWidgets(link: link, p: p),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Dock(link: link, p: p),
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

/// El fondo: un degradado de malla (como los fondos de iOS 26), que se tiñe con la música o el juego.
class Wallpaper extends StatefulWidget {
  const Wallpaper({super.key, required this.p, this.accent});
  final Ios p;
  final Color? accent;

  @override
  State<Wallpaper> createState() => _WallpaperState();
}

class _WallpaperState extends State<Wallpaper> {
  @override
  Widget build(BuildContext context) {
    final night = widget.p.night;
    final tone = widget.accent ?? (night ? const Color(0xFF3B4BFF) : const Color(0xFFFF8F5C));
    // Quieto: un fondo que se mueve obliga a redibujar todo el cristal de encima en cada cuadro. Solo cambia de tono (en un
    // segundo) cuando empieza la música o un juego.
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: tone),
      duration: const Duration(milliseconds: 1200),
      builder: (_, t, _) {
        final colors = night
            ? [
                const Color(0xFF070A1F), const Color(0xFF101A4A), const Color(0xFF1B0F3D), //
                const Color(0xFF0E1F6B), t ?? tone, const Color(0xFF3A1670), //
                const Color(0xFF050716), const Color(0xFF0B1442), const Color(0xFF120A2E),
              ]
            : [
                const Color(0xFF9CC8FF), const Color(0xFF6F8BFF), const Color(0xFFB38CFF), //
                const Color(0xFF4C6BF5), t ?? tone, const Color(0xFF8A5CF0), //
                const Color(0xFF3550D8), const Color(0xFFFF7BAC), const Color(0xFF5B3FD9),
              ];
        return RepaintBoundary(
          child: OMeshGradient(
            mesh: OMeshRect(
              width: 3,
              height: 3,
              vertices: [
                (0.0, 0.0).v, (0.5, 0.0).v, (1.0, 0.0).v, //
                (0.0, 0.55).v, (0.58, 0.52).v, (1.0, 0.42).v, //
                (0.0, 1.0).v, (0.42, 1.0).v, (1.0, 1.0).v,
              ],
              colors: colors,
            ),
          ),
        );
      },
    );
  }
}

// ───────────────────────── la cara ─────────────────────────

/// La cara de Vega sobre el fondo (sin tarjeta), con lo que hace arriba y lo que dice abajo como una notificación.
class FaceSide extends StatelessWidget {
  const FaceSide({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final face = s.o('face') ?? const J({});
    final base = face.inull('accent') == null ? null : Color(face.inull('accent')!);
    final mood = s.s('mood');
    final glow = moodColor(mood, p, base);
    final reply = s.o('reply') ?? const J({});
    final cam = s.o('camera') ?? const J({});
    final hat = face.s('outfit') == 'HEADPHONES' || face.s('outfit') == 'HEADSET';
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: StatusPill(s: s, p: p),
              ),
            ),
            const SizedBox(width: 8),
            if (cam.b('available')) ...[
              Opacity(
                opacity: cam.b('busy') ? 0.45 : 1,
                child: CircleButton(
                  icon: 'camera',
                  on: cam.b('on'),
                  color: p.green,
                  onTap: () => link.act('camera'),
                  label: cam.b('on') ? 'Apagar cámara' : 'Encender cámara',
                ),
              ),
              const SizedBox(width: 6),
            ],
            Opacity(
              opacity: s.b('linked') ? 1 : 0.45,
              child: CircleButton(
                icon: 'mic',
                on: s.b('mic'),
                color: p.orange,
                onTap: () => link.act('mic'),
                label: s.b('mic') ? 'Apagar micrófono' : 'Encender micrófono',
              ),
            ),
            const SizedBox(width: 6),
            // Mantener el dedo (un roce no duerme a Vega). `opaque`: el botón de dentro no recibe toques y,
            // sin él, el detector tampoco (nunca se dormía).
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: () => link.act('sleep'),
              child: const IgnorePointer(
                child: CircleButton(icon: 'sleep', on: false, color: Color(0xFF8E8E93), label: 'Dormir (mantén pulsado)'),
              ),
            ),
          ],
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => link.act('face'),
            // La pompa en 3D sobre el fondo (si la gráfica no puede, la cara de siempre).
            child: Pompa(
              mood: mood,
              confirming: s.b('confirming'),
              // Lo que hay detrás es el fondo de colores: un tono medio suyo, para lo que se ve a través de la pompa.
              background: p.night ? const Color(0xFF101A4A) : const Color(0xFF3550D8),
              fallback: Padding(
                padding: EdgeInsets.fromLTRB(14, hat ? 18 : 6, 14, 6),
                child: Face(
                  mood: mood,
                  // Sobre el fondo, la cara es luz: blanca de día y de su color de noche.
                  ink: p.night ? glow : const Color(0xFFFFFFFF),
                  night: true,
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
        ),
        if (reply.s('line').isNotEmpty)
          Notice(
            p: p,
            name: s.s('assistant'),
            who: reply.s('who'),
            line: reply.s('line'),
            bad: reply.b('bad'),
            onTap: () => link.act('chat'),
          ),
      ],
    );
  }
}

/// Lo que hace Vega en una cápsula de cristal: su icono, una palabra en su color, ondas al oír o hablar, puntos al pensar.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.s, required this.p});
  final J s;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final mood = s.s('mood');
    final confirming = s.b('confirming');
    final color = confirming
        ? p.red
        : mood == 'IDLE'
        ? p.label
        : moodColor(mood, p, null);
    final timer = s.s('timer');
    return Glass(
      p: p,
      liquid: true,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VegaMini(
            color: confirming
                ? p.red
                : mood == 'IDLE'
                ? p.blue
                : moodColor(mood, p, null),
            size: 26,
          ),
          const SizedBox(width: 8),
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
          // El temporizador, solo cuando no hay ondas ni puntos (no caben los dos; también sale en los avisos).
          if (timer.isNotEmpty && !confirming && mood != 'LISTEN' && mood != 'TALK' && mood != 'THINK') ...[
            const SizedBox(width: 8),
            Text(timer, style: t(15, p.orange, weight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}

/// Un botón redondo de cristal líquido (como los de la pantalla de bloqueo de iOS 26): encendido, de su color.
class CircleButton extends StatelessWidget {
  const CircleButton({super.key, required this.icon, required this.on, required this.color, this.onTap, required this.label});
  final String icon;
  final bool on;
  final Color color;
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) => GlassIconButton(
    icon: Icon(symbol(icon)),
    onPressed: onTap ?? () {},
    size: 36,
    iconSize: 17,
    iconColor: on ? const Color(0xFFFFFFFF) : null,
    style: on ? GlassButtonStyle.prominent : GlassButtonStyle.filled,
    tintColor: on ? color : null,
    semanticLabel: label,
  );
}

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
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(i * bw * 2, (size.height - bh) / 2, bw, bh), Radius.circular(bw / 2)),
            Paint()..color = widget.color,
          );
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
          canvas.drawCircle(
            Offset(r + i * (size.width - 2 * r) / 2, r),
            r,
            Paint()..color = widget.color.withValues(alpha: 0.35 + 0.65 * on),
          );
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

/// Lo que dice Vega, como una notificación de iOS 26: una tarjeta de cristal con su icono, su nombre, «ahora» y el texto.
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
      child: Glass(
        p: p,
        radius: 24,
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VegaMini(color: bad ? p.red : p.blue, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          who.isNotEmpty ? who : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t(14, bad ? p.red : p.label, weight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text('ahora', style: t(12, p.label2)),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: t(14, p.label, height: 18)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VegaMini extends StatelessWidget {
  const VegaMini({super.key, required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 300),
    width: size,
    height: size,
    decoration: ShapeDecoration(
      shape: squircle(size * 0.225),
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighter(color), color]),
    ),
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
              Text(s.s('date'), style: t(16, const Color(0xF2FFFFFF), weight: FontWeight.w600, shadow: true)),
              if (s.s('link').isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(s.s('link'), style: t(14, p.yellow, weight: FontWeight.w600, shadow: true)),
              ],
              if (s.b('update')) ...[
                const SizedBox(width: 8),
                GlassButton.custom(
                  onTap: () => link.act('update'),
                  label: 'Actualizar',
                  width: 96,
                  height: 28,
                  style: GlassButtonStyle.prominent,
                  tintColor: p.blue,
                  child: Text('Actualizar', style: t(13, const Color(0xFFFFFFFF), weight: FontWeight.w600)),
                ),
              ],
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(s.s('clock'), style: t(54, const Color(0xFFFFFFFF), weight: FontWeight.w700, height: 54, shadow: true)),
          ),
        ],
      ),
    );
  }
}

class PcWidget extends StatelessWidget {
  const PcWidget({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  Color level(double f) => f >= 0.9
      ? p.red
      : f >= 0.75
      ? p.orange
      : p.green;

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
                  Gauge(
                    f: load == null ? null : load / 100,
                    color: load == null ? p.gray : level(load / 100),
                    icon: 'cpu',
                    value: load == null ? '—' : '$load %',
                    p: p,
                  ),
                  Gauge(f: tf, color: tf == null ? p.gray : level(tf), icon: 'thermo', value: temp == null ? '—' : '$temp°', p: p),
                  Gauge(
                    f: ram,
                    color: ram == null ? p.gray : level(ram),
                    icon: 'memory',
                    value: ram == null ? '—' : '${(ram * 100).round()} %',
                    p: p,
                  ),
                ],
              ),
            ),
          ),
          if (notes > 0)
            Positioned(
              right: -4,
              top: -4,
              child: GestureDetector(
                onTap: () => link.act('notes'),
                child: Badge(n: notes, p: p),
              ),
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
          builder: (_, v, child) => CustomPaint(painter: Ring(v, color, p.label.withValues(alpha: 0.1)), child: child),
          child: SizedBox(width: 42, height: 42, child: Icon(symbol(icon), size: 18, color: p.label)),
        ),
        const SizedBox(height: 3),
        Text(value, style: t(12, p.label, weight: FontWeight.w600)),
      ],
    );
  }
}

class Ring extends CustomPainter {
  Ring(this.v, this.color, this.track, {this.width = 4});
  final double v, width;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final w = width;
    final r = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    canvas.drawArc(
      r,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = w,
    );
    if (v > 0) {
      canvas.drawArc(
        r,
        -math.pi / 2,
        2 * math.pi * math.max(v, 0.03),
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(Ring old) => old.v != v || old.color != color || old.track != track;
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
            _ => NowAlerts(link: link, p: p),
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
    child: image != null
        ? Image(image: image!, fit: BoxFit.cover, gaplessPlayback: true)
        : Icon(symbol(icon), color: const Color(0xFFFFFFFF), size: size * 0.42),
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
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t(13, color, weight: FontWeight.w600),
        ),
      ),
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
                  Text(
                    m.s('title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t(17, p.label, weight: FontWeight.w600),
                  ),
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
      child: Container(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(h / 2)),
      ),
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
    child: SizedBox(
      width: 44,
      height: 44,
      child: Icon(symbol(icon), color: color, size: size),
    ),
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
                  Text(
                    g.s('name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t(17, p.label, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text('Gráfica', style: t(12, p.label2)),
                      const Spacer(),
                      Text(
                        '${gpu == null ? '—' : '$gpu %'}${temp == null ? '' : ' · $temp°'}',
                        style: t(12, p.label, weight: FontWeight.w600),
                      ),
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

class NowAlerts extends StatelessWidget {
  const NowAlerts({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final list = s.list('upcoming');
    final next = list.isEmpty ? null : list.first;
    final local = s.s('timer');
    final isTimer = next == null || next.s('kind') == 'timer';
    final title = next == null && local.isEmpty
        ? 'Avisos'
        : isTimer
        ? 'Temporizador'
        : 'Recordatorio';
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
                  if (next != null && next.s('kind') != 'timer')
                    Text(next.s('text'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, p.label2)),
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
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 22),
                        child: Container(height: 0.5, color: p.separator),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: u.s('kind') == 'timer' ? p.orange : p.blue, width: 1.6),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              u.s('kind') == 'timer' ? 'Temporizador' : u.s('text'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t(14, p.label),
                            ),
                          ),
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
                          // Entero o nada: un «UD …» cortado se ve descuidado (los widgets de iOS no cortan así).
                          Expanded(child: WholeOrNothing(f.s('sub'), style: t(12, f.b('alert') ? p.red : p.label2))),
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

// ───────────────────────── el dock ─────────────────────────

/// Los botones rápidos en un dock de cristal líquido, como el de iOS 26: iconos sin nombre. Mantener uno abre el menú de iOS
/// (con su nombre, «Editar botón» y pulsarlo).
class Dock extends StatelessWidget {
  const Dock({super.key, required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final pending = s.s('pendingId');
    return Glass(
      p: p,
      // Cristal líquido normal (no el «premium» con dispersión): el Redmi no da para más a 60 cuadros por segundo.
      liquid: true,
      radius: 32,
      color: p.night ? const Color(0x331C1C1E) : const Color(0x40FFFFFF),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final a in s.list('quick'))
            HomeIcon(
              p: p,
              label: a.s('label'),
              icon: a.s('icon'),
              color: p.tone(a.s('color')),
              image: link.image(a.m['art'] as String?),
              imageColor: link.imageColor(a.m['art'] as String?),
              enabled: s.b('canAct'),
              confirming: pending == a.s('id'),
              secondsLeft: s.i('secondsLeft'),
              onTap: () => link.act('press', a.s('id')),
              onEdit: () => link.act('edit', a.s('id')),
            ),
          // Una raya separa lo del PC de lo de Vega (como las apps recientes del dock del iPad).
          Container(width: 1, height: 40, margin: const EdgeInsets.symmetric(horizontal: 6), color: p.label.withValues(alpha: 0.15)),
          HomeIcon(p: p, label: 'Mesa', icon: 'sliders', color: p.indigo, onTap: () => link.act('mesa'), tag: 'dock-mesa'),
          HomeIcon(
            p: p,
            label: 'Ajustes',
            icon: 'gear',
            color: const Color(0xFF8E8E93),
            onTap: () => link.act('more', true),
            tag: 'dock-mas',
          ),
        ],
      ),
    );
  }
}

/// Un icono de app. En el dock va sin nombre; en Ajustes, con su nombre debajo.
class HomeIcon extends StatelessWidget {
  const HomeIcon({
    super.key,
    required this.p,
    required this.label,
    required this.icon,
    required this.color,
    this.image,
    this.imageColor,
    this.enabled = true,
    this.confirming = false,
    this.secondsLeft = 0,
    required this.onTap,
    this.onEdit,
    this.size = 54,
    this.showLabel = false,
    this.tag,
  });

  final Ios p;
  final String label, icon;
  final Color color;
  final ImageProvider? image;
  final Color? imageColor;
  final bool enabled, confirming, showLabel;
  final int secondsLeft;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final double size;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final picture = confirming
        ? Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              shape: squircle(size * 0.225),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighter(p.red), p.red]),
            ),
            child: Text('$secondsLeft', style: t(24, const Color(0xFFFFFFFF), weight: FontWeight.w600)),
          )
        : AppIcon(icon: icon, color: color, size: size, image: image, imageColor: imageColor);
    final canTap = enabled || confirming;
    Widget body = Press(onTap: canTap ? onTap : null, scale: 0.86, dim: true, child: picture);
    if (onEdit != null) {
      // Mantener pulsado: el icono se levanta, el fondo se desenfoca y sale el menú de cristal (como en iOS 26).
      body = GlassContextMenu(
        actions: [
          GlassContextMenuAction(icon: Icon(symbol(icon)), onPressed: canTap ? onTap : null, child: Text(label)),
          GlassContextMenuAction(icon: const Icon(CupertinoIcons.pencil), onPressed: onEdit, child: const Text('Editar botón')),
        ],
        child: body,
      );
    }
    return Semantics(
      label: confirming ? '$label: ¿seguro? $secondsLeft' : label,
      button: true,
      child: Opacity(
        opacity: canTap ? 1 : 0.45,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: showLabel ? 0 : 5),
          child: showLabel
              ? SizedBox(
                  width: 86,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      body,
                      const SizedBox(height: 5),
                      Text(
                        confirming ? '¿Seguro?' : label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(11, confirming ? p.red : p.label, weight: FontWeight.w500),
                      ),
                    ],
                  ),
                )
              : KeyedSubtree(key: tag == null ? null : ValueKey(tag), child: body),
        ),
      ),
    );
  }
}

/// Un texto de una línea que se muestra entero o no se muestra.
class WholeOrNothing extends StatelessWidget {
  const WholeOrNothing(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout();
      final fits = tp.width <= box.maxWidth;
      tp.dispose();
      return fits ? Text(text, maxLines: 1, style: style) : const SizedBox.shrink();
    },
  );
}
