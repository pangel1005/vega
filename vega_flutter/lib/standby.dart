// El inicio «StandBy», como un iPhone tumbado en su soporte: fondo negro y dos widgets grandes.
//
//   ┌───────────────────┬────────────────────────────┬─┐
//   │ ◉ Di «Vega»       │                            │•│  a la derecha, una pila de widgets que se pasa
//   │                   │   14:05                    │○│  deslizando hacia arriba o abajo (los puntos dicen
//   │     la cara       │   Jueves 22 oct            │○│  en cuál estás): la hora, lo que pasa ahora (música,
//   │                   │                            │○│  juego o avisos), el PC y las fichas. Si empieza la
//   │ lo que dice Vega  │                            │ │  música o un juego, la pila se va sola a «ahora».
//   └───────────────────┴────────────────────────────┴─┘
//                         ───  ← deslizar hacia arriba (o tocar la raya) saca el dock de cristal con los
//                                botones, el micrófono, la cámara, dormir, la Mesa y Ajustes.
//
// Siempre en oscuro, como StandBy. Pensado para lo que es el teléfono de Vega: una pantalla en un soporte.

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import 'face.dart';
import 'home.dart';
import 'ios.dart';
import 'link.dart';
import 'pompa.dart';

/// El fondo de los widgets de StandBy: gris casi negro, sobre negro.
const _tile = Color(0xFF161618);

class StandBy extends StatefulWidget {
  const StandBy({super.key, required this.link});
  final Link link;

  @override
  State<StandBy> createState() => _StandByState();
}

class _StandByState extends State<StandBy> {
  late final PageController stack;
  int page = 0;
  bool dock = false;
  Timer? hide;
  String lastNow = '';

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    link.addListener(_follow);
    lastNow = link.state.s('now');
    // Si ya suena música o hay un juego, se empieza por «ahora»; si hay algo por confirmar, con el dock fuera.
    // (las pruebas pueden empezar en otra página)
    page = link.state.i('standbyPage');
    stack = PageController(initialPage: page);
    dock = link.state.s('pendingId').isNotEmpty;
  }

  @override
  void dispose() {
    link.removeListener(_follow);
    hide?.cancel();
    stack.dispose();
    super.dispose();
  }

  /// Si empieza la música o un juego, la pila se va sola a «ahora» (como la rotación inteligente de iOS).
  void _follow() {
    final now = link.state.s('now');
    if (now != lastNow) {
      lastNow = now;
      if ((now == 'music' || now == 'game') && stack.hasClients && page != 0) {
        stack.animateToPage(0, duration: const Duration(milliseconds: 520), curve: Curves.easeInOutCubic);
      }
    }
    // Mientras se confirma algo, el dock tiene que verse (el botón lleva la cuenta atrás).
    if (link.state.s('pendingId').isNotEmpty && !dock) _show();
  }

  void _show() {
    HapticFeedback.lightImpact();
    setState(() => dock = true);
    hide?.cancel();
    hide = Timer(const Duration(seconds: 8), () {
      if (mounted && link.state.s('pendingId').isEmpty) setState(() => dock = false);
    });
  }

  void _hide() {
    hide?.cancel();
    setState(() => dock = false);
  }

  @override
  Widget build(BuildContext context) {
    const p = Ios.dark;
    final s = link.state;
    final inset = s.safe(context);
    final rail = s.d('railInset');
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // Deslizar hacia arriba saca el dock; hacia abajo, lo esconde.
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -250) _show();
        if (v > 250) _hide();
      },
      child: ColoredBox(
        color: const Color(0xFF000000),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(inset.left + 14, inset.top + 14, inset.right + 10 + rail, inset.bottom + 24),
              child: LayoutBuilder(
                builder: (context, box) {
                  final side = box.maxHeight;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: side * 0.88,
                        child: _VegaTile(link: link, p: p),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Arriba, siempre a la vista: la hora grande y el PC.
                            // (con el hueco de los puntos de la pila, para que los bordes coincidan)
                            Padding(
                              padding: const EdgeInsets.only(right: 13),
                              child: SizedBox(
                                height: side * 0.40,
                                child: _ClockTile(link: link, p: p),
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Abajo, una pila que se pasa en vertical: lo que pasa ahora y las fichas.
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: ClipRSuperellipse(
                                      borderRadius: BorderRadius.circular(34),
                                      child: PageView(
                                        controller: stack,
                                        scrollDirection: Axis.vertical,
                                        physics: const BouncingScrollPhysics(),
                                        onPageChanged: (i) {
                                          HapticFeedback.selectionClick();
                                          setState(() => page = i);
                                        },
                                        children: [
                                          _NowTile(link: link, p: p),
                                          _FichasTile(link: link, p: p),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  // Los puntos de la pila, en vertical, como en StandBy.
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (var i = 0; i < 2; i++)
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 250),
                                          margin: const EdgeInsets.symmetric(vertical: 3),
                                          width: 6,
                                          height: i == page ? 16 : 6,
                                          decoration: BoxDecoration(
                                            color: i == page ? const Color(0xFFFFFFFF) : const Color(0x4DFFFFFF),
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            // La raya de abajo (como la de inicio del iPhone): tocarla o deslizar hacia arriba saca el dock.
            Positioned(
              left: 0,
              right: rail,
              bottom: inset.bottom,
              height: 24,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _show,
                child: Center(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: dock ? 0 : 1,
                    child: Container(
                      width: 120,
                      height: 5,
                      decoration: BoxDecoration(color: const Color(0x66FFFFFF), borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ),
              ),
            ),
            // El dock: sube desde abajo con un muelle.
            AnimatedPositioned(
              duration: Duration(milliseconds: dock ? 520 : 300),
              curve: dock ? const ElasticOutCurve(1.1) : Curves.easeInCubic,
              left: 0,
              right: rail,
              bottom: dock ? inset.bottom + 12 : -130,
              child: Center(
                child: _StandByDock(link: link, p: p, onUse: _show),
              ),
            ),
            IgnorePointer(child: SiriEdge(mood: s.s('mood'))),
          ],
        ),
      ),
    );
  }
}

/// Un widget de StandBy: gris casi negro con esquinas muy redondas.
class _Tile extends StatelessWidget {
  const _Tile({required this.child, this.padding = const EdgeInsets.all(20), this.color = _tile});
  final Widget child;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: ShapeDecoration(color: color, shape: squircle(40)),
    child: child,
  );
}

// ───────────────────────── Vega ─────────────────────────

class _VegaTile extends StatelessWidget {
  const _VegaTile({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final face = s.o('face') ?? const J({});
    final base = face.inull('accent') == null ? null : Color(face.inull('accent')!);
    final mood = s.s('mood');
    final confirming = s.b('confirming');
    final glow = confirming ? p.red : moodColor(mood, p, base);
    final reply = s.o('reply') ?? const J({});
    final hat = face.s('outfit') == 'HEADPHONES' || face.s('outfit') == 'HEADSET';
    final timer = s.s('timer');
    return _Tile(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Arriba, lo que hace: una palabra en su color, con ondas al oír o hablar y puntos al pensar.
          Row(
            children: [
              VegaMini(
                color: confirming
                    ? p.red
                    : mood == 'IDLE'
                    ? p.blue
                    : glow,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  confirming ? 'Confirma · ${s.i('secondsLeft')}' : s.s('moodLabel'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t(16, mood == 'IDLE' && !confirming ? p.label2 : glow, weight: FontWeight.w600),
                ),
              ),
              if (mood == 'LISTEN' || mood == 'TALK') ...[Bars(color: mood == 'LISTEN' ? p.orange : p.blue)],
              if (mood == 'THINK') ...[Dots(color: p.purple)],
              if (timer.isNotEmpty) ...[const SizedBox(width: 8), Text(timer, style: t(16, p.orange, weight: FontWeight.w600))],
              if (s.b('mic')) ...[
                const SizedBox(width: 8),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: p.orange, shape: BoxShape.circle),
                ),
              ],
            ],
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                link.act('face');
              },
              child: Padding(
                padding: EdgeInsets.zero,
                // La pompa en 3D (si la gráfica no puede, la cara de siempre).
                child: Pompa(
                  mood: mood,
                  confirming: confirming,
                  background: _tile,
                  fallback: Padding(
                    padding: EdgeInsets.fromLTRB(18, hat ? 22 : 10, 18, 8),
                    child: Face(
                      mood: mood,
                      ink: glow,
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
          ),
          // Abajo, lo último que dijo (tocar abre la conversación).
          if (reply.s('line').isNotEmpty)
            GestureDetector(
              onTap: () => link.act('chat'),
              child: Text(
                reply.s('line'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t(15, reply.b('bad') ? p.red : p.label2, height: 20),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── la pila ─────────────────────────

/// La hora grande con la fecha en rojo (como el reloj de StandBy) y, a la derecha, el PC en tres anillos.
class _ClockTile extends StatelessWidget {
  const _ClockTile({required this.link, required this.p});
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
    final status = s.s('link');
    return _Tile(
      padding: const EdgeInsets.fromLTRB(22, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.isNotEmpty ? status : s.s('date'),
                  maxLines: 1,
                  style: t(17, status.isNotEmpty ? p.yellow : p.red, weight: FontWeight.w600),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(s.s('clock'), style: t(96, p.label, weight: FontWeight.w700, height: 96)),
                  ),
                ),
              ],
            ),
          ),
          Container(width: 0.5, margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), color: p.separator),
          GestureDetector(
            onTap: () => link.act('mesa'),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  children: [
                    Gauge(
                      f: load == null ? null : load / 100,
                      color: load == null ? p.gray : level(load / 100),
                      icon: 'cpu',
                      value: load == null ? '—' : '$load %',
                      p: p,
                    ),
                    const SizedBox(width: 10),
                    Gauge(f: tf, color: tf == null ? p.gray : level(tf), icon: 'thermo', value: temp == null ? '—' : '$temp°', p: p),
                    const SizedBox(width: 10),
                    Gauge(
                      f: ram,
                      color: ram == null ? p.gray : level(ram),
                      icon: 'memory',
                      value: ram == null ? '—' : '${(ram * 100).round()} %',
                      p: p,
                    ),
                  ],
                ),
                if (notes > 0)
                  Positioned(
                    right: -8,
                    top: -6,
                    child: GestureDetector(
                      onTap: () => link.act('notes'),
                      child: Badge(n: notes, p: p),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo que pasa ahora: la música o el juego en grande; si no hay nada, los avisos.
class _NowTile extends StatelessWidget {
  const _NowTile({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    return switch (s.s('now')) {
      'music' => _MusicTile(link: link, p: p),
      'game' => _GameTile(link: link, p: p),
      _ => _Tile(
        padding: const EdgeInsets.all(8),
        child: NowAlerts(link: link, p: p),
      ),
    };
  }
}

class _MusicTile extends StatelessWidget {
  const _MusicTile({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final m = link.state.o('media') ?? const J({});
    final pos = m.d('pos'), dur = m.d('dur');
    final playing = m.b('playing');
    final accent = Color(m.i('accent') == 0 ? 0xFFFF2D55 : m.i('accent'));
    return GestureDetector(
      onTap: () => link.act('music'),
      child: _Tile(
        // El fondo toma el color de la portada, oscurecido, como el widget de Música.
        color: Color.lerp(_tile, accent, 0.3)!,
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Cover(image: link.image(m.m['art'] as String?), accent: accent, icon: 'note', size: box.maxHeight),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.s('title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(20, p.label, weight: FontWeight.w700),
                    ),
                    Text(
                      m.s('artist'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(16, p.label2, weight: FontWeight.w500),
                    ),
                    const Spacer(),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: dur > 0 ? (pos / dur).clamp(0, 1) : 0),
                      duration: Duration(milliseconds: playing ? 1000 : 200),
                      builder: (_, f, _) => Bar(f: f, color: const Color(0xE6FFFFFF), track: const Color(0x33FFFFFF), h: 6),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _Ctl(icon: CupertinoIcons.backward_fill, size: 26, onTap: () => link.act('media', 'previous')),
                        _Ctl(
                          icon: playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                          size: 34,
                          onTap: () => link.act('media', 'play_pause'),
                        ),
                        _Ctl(icon: CupertinoIcons.forward_fill, size: 26, onTap: () => link.act('media', 'next')),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ctl extends StatelessWidget {
  const _Ctl({required this.icon, required this.size, required this.onTap});
  final IconData icon;
  final double size;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    scale: 0.8,
    child: SizedBox(
      width: 48,
      height: 44,
      child: Icon(icon, size: size, color: const Color(0xFFFFFFFF)),
    ),
  );
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final g = link.state.o('game') ?? const J({});
    final accent = Color(g.i('accent') == 0 ? 0xFFFF375F : g.i('accent'));
    final gpu = g.inull('gpu'), temp = g.inull('gpuTemp');
    final score = g.s('score');
    return GestureDetector(
      onTap: () => link.act('game'),
      child: _Tile(
        color: Color.lerp(_tile, accent, 0.25)!,
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Cover(image: link.image(g.m['art'] as String?), accent: accent, icon: 'pad', size: box.maxHeight),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(g.s('source').toUpperCase(), style: t(13, accent, weight: FontWeight.w700)),
                              Text(
                                g.s('name'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t(20, p.label, weight: FontWeight.w700, height: 24),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(score.isNotEmpty ? score : g.s('session'), style: t(26, p.label, weight: FontWeight.w700)),
                            Text(score.isNotEmpty ? g.s('match') : 'de partida', style: t(13, p.label2)),
                          ],
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Text('Gráfica', style: t(14, p.label2)),
                        const Spacer(),
                        Text(
                          '${gpu == null ? '—' : '$gpu %'}${temp == null ? '' : ' · $temp°'}',
                          style: t(14, p.label, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Bar(f: (gpu ?? 0) / 100, color: accent, track: const Color(0x26FFFFFF), h: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Las fichas (Moodle, Gastos…) en una rejilla de 2 × 2: su icono redondo, el nombre en su color, el valor grande y una nota.
class _FichasTile extends StatelessWidget {
  const _FichasTile({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final fichas = link.state.list('fichas').take(4).toList();
    Widget cell(J f) {
      final color = fichaColor(f.s('key'), p);
      return Expanded(
        child: Press(
          onTap: () => link.act('ficha', f.s('key')),
          scale: 0.96,
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            decoration: ShapeDecoration(color: const Color(0xFF232326), shape: squircle(22)),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighter(color), color]),
                  ),
                  child: Center(child: Glyph(symbol(f.s('icon')), size: 19, color: const Color(0xFFFFFFFF), weight: 0.8)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.s('name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(13, color, weight: FontWeight.w600),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(f.s('value'), maxLines: 1, style: t(21, p.label, weight: FontWeight.w700, height: 25)),
                      ),
                      if (f.s('sub').isNotEmpty)
                        Text(f.s('sub'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(12, f.b('alert') ? p.red : p.label2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return _Tile(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          for (var i = 0; i < fichas.length; i += 2)
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final f in fichas.skip(i).take(2)) cell(f)]),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── el dock ─────────────────────────

class _StandByDock extends StatelessWidget {
  const _StandByDock({required this.link, required this.p, required this.onUse});
  final Link link;
  final Ios p;

  /// Cada toque vuelve a contar los segundos para esconderlo.
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final cam = s.o('camera') ?? const J({});
    final pending = s.s('pendingId');
    return Glass(
      p: p,
      liquid: true,
      radius: 34,
      color: const Color(0x401C1C1E),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleButton(
            icon: 'mic',
            on: s.b('mic'),
            color: p.orange,
            onTap: () => link.act('mic'),
            label: s.b('mic') ? 'Apagar micrófono' : 'Encender micrófono',
          ),
          const SizedBox(width: 8),
          if (cam.b('available')) ...[
            CircleButton(
              icon: 'camera',
              on: cam.b('on'),
              color: p.green,
              onTap: () => link.act('camera'),
              label: cam.b('on') ? 'Apagar cámara' : 'Encender cámara',
            ),
            const SizedBox(width: 8),
          ],
          GestureDetector(
            onLongPress: () {
              HapticFeedback.mediumImpact();
              link.act('sleep');
            },
            child: const IgnorePointer(
              child: CircleButton(icon: 'sleep', on: false, color: Color(0xFF8E8E93), label: 'Dormir (mantén pulsado)'),
            ),
          ),
          Container(width: 1, height: 40, margin: const EdgeInsets.symmetric(horizontal: 10), color: const Color(0x26FFFFFF)),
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
              size: 52,
              onTap: () {
                onUse();
                link.act('press', a.s('id'));
              },
              onEdit: () => link.act('edit', a.s('id')),
            ),
          Container(width: 1, height: 40, margin: const EdgeInsets.symmetric(horizontal: 6), color: const Color(0x26FFFFFF)),
          HomeIcon(p: p, label: 'Mesa', icon: 'sliders', color: p.indigo, size: 52, onTap: () => link.act('mesa')),
          HomeIcon(p: p, label: 'Ajustes', icon: 'gear', color: const Color(0xFF8E8E93), size: 52, onTap: () => link.act('more', true)),
        ],
      ),
    );
  }
}
