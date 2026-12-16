// Inicio «Bento»: la pantalla es una rejilla de bloques (la hora, Vega, lo próximo, lo que suena, una ficha, el PC y los
// avisos). Cuando llega un aviso, su bloque entero se pone del color de la app y lo enseña en grande unos segundos.
//
//   Tumbado (800 × 360 dp)                         De pie (360 × 800 dp)
//   ┌───────┬──────────┬────────┬────────┐          ┌──────────────────┐
//   │ hora  │          │próximo │ suena  │          │ hora             │
//   ├───────┤   Vega   ├────────┼────────┤          │ Vega             │
//   │ ficha │          │ el PC  │ avisos │          │ próximo │ suena  │
//   └───────┴──────────┴────────┴────────┘          │ ficha   │ el PC  │
//               [ barra ]  (+)                      │ avisos           │
//                                                   └──────────────────┘

import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import 'ambiente.dart' show nextUp;
import 'face.dart';
import 'home.dart' show Cover, fichaColor, moodColor;
import 'ios.dart';
import 'led.dart' show DockBar, MoreActions, burnShift;
import 'link.dart';
import 'paginas.dart' show AppBadge, appColor;

const _tile = Color(0xFF151517);
const _edge = Color(0xFF232326);
const _dim = Color(0xFF8E8E93);
const _white = Color(0xFFFFFFFF);
const _accent = Color(0xFF0A84FF);

/// Lo que dura en grande un aviso que acaba de llegar.
const flashTime = Duration(seconds: 5);

class BentoHome extends StatefulWidget {
  const BentoHome({super.key, required this.link});
  final Link link;

  @override
  State<BentoHome> createState() => _BentoHomeState();
}

class _BentoHomeState extends State<BentoHome> {
  bool open = false;

  /// El aviso que acaba de llegar (su bloque lo enseña en grande).
  J? flash;
  int shownNote = -1;
  Timer? flashTimer;

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    link.addListener(_sync);
    final first = link.state.list('noteList');
    if (first.isNotEmpty) shownNote = first.first.i('id');
  }

  @override
  void dispose() {
    link.removeListener(_sync);
    flashTimer?.cancel();
    super.dispose();
  }

  void _sync() {
    final notes = link.state.list('noteList');
    if (notes.isEmpty) return;
    final f = notes.first;
    if (f.b('fresh') && f.i('id') != shownNote) {
      shownNote = f.i('id');
      HapticFeedback.lightImpact();
      setState(() => flash = f);
      flashTimer?.cancel();
      flashTimer = Timer(flashTime, () {
        if (mounted) setState(() => flash = null);
      });
    }
  }

  void _do(String act, [Object? arg]) {
    HapticFeedback.selectionClick();
    if (act == 'notes') {
      flashTimer?.cancel();
      setState(() => flash = null);
    }
    link.act(act, arg);
  }

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final p = Ios.dark;
    final inset = s.safe(context);
    final rail = s.d('railInset');
    final size = MediaQuery.sizeOf(context);
    final portrait = size.height > size.width;
    if (s.s('mood') == 'SLEEP') return _Asleep(link: link, inset: inset);
    const barH = 52.0, gap = 8.0;
    final barBottom = inset.bottom + (portrait ? 26 : 12);

    final clock = _ClockTile(s: s, big: portrait);
    final vega = _VegaTile(link: link, onTap: () => _do('face'));
    final next = _NextTile(s: s, p: p, onTap: _do);
    final now = _NowTile(link: link, p: p, onTap: _do);
    final ficha = _FichaTile(s: s, p: p, onTap: _do);
    final pc = _PcTile(s: s, p: p, onTap: () => _do('mesa'));
    final avisos = _AvisosTile(link: link, p: p, flash: flash, wide: portrait, onTap: () => _do('notes'));

    Widget col(List<(int, Widget)> kids) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (flex, w)) in kids.indexed) ...[if (i > 0) const SizedBox(height: gap), Expanded(flex: flex, child: w)],
      ],
    );
    Widget row(List<(int, Widget)> kids) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (flex, w)) in kids.indexed) ...[if (i > 0) const SizedBox(width: gap), Expanded(flex: flex, child: w)],
      ],
    );

    final grid = portrait
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 108, child: clock),
              const SizedBox(height: gap),
              Expanded(
                child: col([
                  (13, vega),
                  (11, row([(1, next), (1, now)])),
                  (10, row([(1, ficha), (1, pc)])),
                  (8, avisos),
                ]),
              ),
            ],
          )
        : row([
            (115, col([(1, clock), (1, ficha)])),
            (140, vega),
            (100, col([(1, next), (1, pc)])),
            (100, col([(1, now), (1, avisos)])),
          ]);

    return ColoredBox(
      color: const Color(0xFF000000),
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset.left, inset.top, inset.right + rail, 0),
        child: Transform.translate(
          // Para que no se marque nada en la pantalla: todo se mueve unos pocos dp cada 3 minutos.
          offset: burnShift(s),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(padding: EdgeInsets.fromLTRB(12, portrait ? 10 : 12, 12, barBottom + barH + 12), child: grid),
              if (open)
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () => setState(() => open = false),
                    child: const ColoredBox(color: Color(0xB3000000)),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: barBottom,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutBack,
                      transitionBuilder: (c, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(a), alignment: Alignment.bottomCenter, child: c),
                      ),
                      child: open
                          ? Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: MoreActions(
                                link: link,
                                portrait: portrait,
                                accent: _accent,
                                onDone: () => setState(() => open = false),
                              ),
                            )
                          : const SizedBox(),
                    ),
                    DockBar(link: link, open: open, accent: p.red, onPlus: () => setState(() => open = !open)),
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

// ───────────────────────── el bloque ─────────────────────────

/// Un bloque: esquinas continuas, un borde fino y lo que lleva dentro. Se toca entero.
class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.child, this.onTap, this.gradient, this.padding});
  final String label;
  final Widget child;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOut,
        clipBehavior: Clip.antiAlias,
        padding: padding ?? const EdgeInsets.fromLTRB(13, 12, 13, 12),
        decoration: ShapeDecoration(
          color: gradient == null ? _tile : null,
          gradient: gradient,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: gradient == null ? _edge : const Color(0x00000000)),
          ),
        ),
        child: child,
      ),
    ),
  );
}

/// La etiqueta de arriba de un bloque: un símbolo y una palabra en su color.
Widget _lab(IconData icon, String text, Color c) => Row(
  children: [
    Icon(icon, size: 14, color: c),
    const SizedBox(width: 5),
    Flexible(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: t(13, c, weight: FontWeight.w600),
      ),
    ),
  ],
);

/// Un número grande que se encoge si no cabe.
Widget _big(String text, double size, {Color color = _white}) => FittedBox(
  fit: BoxFit.scaleDown,
  alignment: Alignment.bottomLeft,
  child: Text(
    text,
    maxLines: 1,
    style: t(size, color, weight: FontWeight.w700, height: size * 1.05),
  ),
);

// ───────────────────────── los bloques ─────────────────────────

class _ClockTile extends StatelessWidget {
  const _ClockTile({required this.s, required this.big});
  final J s;
  final bool big;

  @override
  Widget build(BuildContext context) => _Tile(
    label: '${s.s('date')}, ${s.s('clock')}',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.s('date'), maxLines: 1, style: t(13, _dim, weight: FontWeight.w500)),
        const Spacer(),
        _big(s.s('clock'), big ? 60 : 50),
      ],
    ),
  );
}

/// Vega: una esfera de luz del color de su estado, con su cara, y debajo lo que dice o hace.
class _VegaTile extends StatelessWidget {
  const _VegaTile({required this.link, required this.onTap});
  final Link link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final p = Ios.dark;
    final mood = s.s('mood');
    final face = s.o('face') ?? const J({});
    final glow = s.b('confirming') ? p.red : moodColor(mood, p, null);
    final reply = s.o('reply') ?? const J({});
    final caption = s.b('confirming')
        ? '${reply.s('line')} · ${s.i('secondsLeft')} s'
        : switch (mood) {
            'LISTEN' || 'THINK' => s.s('moodLabel'),
            _ => reply.s('line').isNotEmpty ? reply.s('line') : s.s('moodLabel'),
          };
    return _Tile(
      label: 'Hablar con Vega',
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      gradient: const RadialGradient(
        center: Alignment(0, -.1),
        radius: .9,
        colors: [Color(0xFF1B2A55), Color(0xFF0D1124), Color(0xFF0A0A0C)],
        stops: [0, .5, 1],
      ),
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final d = math.min(box.maxWidth * .72, box.maxHeight * .92);
                return Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    width: d,
                    height: d,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(-.3, -.35),
                        colors: [lighter(glow, .45), glow, Color.lerp(glow, const Color(0xFF000000), .55)!],
                        stops: const [0, .45, 1],
                      ),
                      boxShadow: [BoxShadow(color: glow.withValues(alpha: .45), blurRadius: d * .35)],
                    ),
                    padding: EdgeInsets.all(d * .2),
                    child: Face(
                      mood: mood,
                      ink: _white,
                      night: true,
                      hot: face.b('hot'),
                      low: face.b('low'),
                      game: face.b('game'),
                      pulse: link.pulse,
                      glance: link.glance,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Text(
              caption,
              key: ValueKey(caption),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: t(13, reply.b('bad') ? p.red : const Color(0xFFC7C7CC), weight: FontWeight.w500, height: 17),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo próximo: la entrega de Moodle o el recordatorio más cercano.
class _NextTile extends StatelessWidget {
  const _NextTile({required this.s, required this.p, required this.onTap});
  final J s;
  final Ios p;
  final void Function(String, [Object?]) onTap;

  @override
  Widget build(BuildContext context) {
    final n = nextUp(s);
    const c = Color(0xFFFF6961);
    final course = n == null ? '' : courseOf(s, n.what);
    final school = n != null && (n.moodle || course.isNotEmpty);
    // Arriba, la materia (si es una entrega) o qué es; en medio, el título entero; abajo, cuándo.
    final head = course.isNotEmpty
        ? course
        : school
        ? 'Entrega'
        : n == null
        ? 'Entregas'
        : 'Recordatorio';
    return _Tile(
      label: n == null ? 'Nada pendiente' : '${course.isEmpty ? '' : '$course: '}${n.what}, ${n.when}',
      onTap: () => n != null && n.moodle ? onTap('open', 'moodle') : onTap('notes'),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF3A1414), _tile],
        stops: [0, .6],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // La materia entera (en dos líneas si hace falta).
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(school || n == null ? CupertinoIcons.book_fill : CupertinoIcons.bell_fill, size: 14, color: c),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  head,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t(13, c, weight: FontWeight.w600, height: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Expanded(
            child: n == null
                ? Align(
                    alignment: Alignment.bottomLeft,
                    child: Text('Todo al día', style: t(18, _white, weight: FontWeight.w600)),
                  )
                : LayoutBuilder(
                    // Tantas líneas del título como quepan (así no se corta en una sola ni deja hueco).
                    builder: (context, box) => Text(
                      n.what,
                      maxLines: math.max(1, (box.maxHeight / 18).floor()),
                      overflow: TextOverflow.ellipsis,
                      style: t(15, _white, weight: FontWeight.w600, height: 18),
                    ),
                  ),
          ),
          if (n != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(CupertinoIcons.clock_fill, size: 14, color: c),
                const SizedBox(width: 5),
                Flexible(child: _big(n.when, 20)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// La materia de una entrega: la de la tarea de Moodle con ese título (los recordatorios solo traen el título).
String courseOf(J s, String what) {
  final w = what.toLowerCase();
  for (final task in s.list('tasks')) {
    final title = task.s('title').toLowerCase();
    if (title.isNotEmpty && (title == w || w.contains(title) || title.contains(w))) return task.s('course');
  }
  return '';
}

/// Lo que pasa en el PC ahora: la canción o el juego.
class _NowTile extends StatelessWidget {
  const _NowTile({required this.link, required this.p, required this.onTap});
  final Link link;
  final Ios p;
  final void Function(String, [Object?]) onTap;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final game = s.s('now') == 'game';
    final o = (game ? s.o('game') : s.o('media')) ?? const J({});
    final accent = o.i('accent') == 0 ? (game ? p.green : p.orange) : Color(o.i('accent'));
    final title = game ? o.s('name') : o.s('title');
    final sub = game ? o.s('session') : o.s('artist');
    final art = link.image(o.m['art'] as String?);
    final playing = !game && o.b('playing');
    final dur = o.d('dur'), pos = o.d('pos');
    const soft = Color(0xFFAAAAAA);
    if (title.isEmpty) {
      return _Tile(
        label: 'Música',
        onTap: () => onTap('music'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _lab(CupertinoIcons.music_note, 'En el PC', p.orange),
            const Spacer(),
            Text('Nada suena', style: t(15, _dim, weight: FontWeight.w600)),
          ],
        ),
      );
    }
    final c = lighter(accent, .35);
    return _Tile(
      label: '$title, $sub',
      onTap: () => onTap(game ? 'game' : 'music'),
      // Un poco del color de la portada arriba, como las demás tarjetas de color.
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(accent, _tile, .6)!, _tile],
        stops: const [0, .75],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _lab(game ? CupertinoIcons.game_controller_solid : CupertinoIcons.music_note, game ? 'Jugando' : 'En el PC', c),
              ),
              if (playing) _Eq(color: c) else if (!game) Icon(CupertinoIcons.pause_fill, size: 13, color: c),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Cover(image: art, accent: accent, icon: game ? 'gamepad' : 'note', size: 44),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t(14, _white, weight: FontWeight.w700, height: 17),
                    ),
                    if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(12, soft)),
                  ],
                ),
              ),
            ],
          ),
          if (!game && dur > 0) ...[
            const SizedBox(height: 8),
            Container(
              height: 3,
              decoration: const ShapeDecoration(color: Color(0x33FFFFFF), shape: StadiumBorder()),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (pos / dur).clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: ShapeDecoration(color: c, shape: const StadiumBorder()),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Tres barritas de ecualizador (está sonando).
class _Eq extends StatelessWidget {
  const _Eq({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (final h in const [7.0, 12.0, 9.0]) ...[
        Container(
          width: 3,
          height: h,
          margin: const EdgeInsets.only(left: 2),
          decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
        ),
      ],
    ],
  );
}

/// Una de las fichas elegidas (la del gimnasio si está): su nombre, su valor grande y lo de debajo.
class _FichaTile extends StatelessWidget {
  const _FichaTile({required this.s, required this.p, required this.onTap});
  final J s;
  final Ios p;
  final void Function(String, [Object?]) onTap;

  @override
  Widget build(BuildContext context) {
    final all = s.list('fichas');
    final f = all.where((e) => e.s('key') == 'gym').firstOrNull ?? all.firstOrNull;
    final key = f?.s('key') ?? 'gym';
    final c = f != null && f.b('alert') ? p.red : fichaColor(key, p);
    final page = switch (key) {
      'gym' => 'gimnasio',
      'pc' => 'mesa',
      _ => key,
    };
    return _Tile(
      label: f == null ? 'Gimnasio' : '${f.s('name')}: ${f.s('value')}',
      onTap: () => page == 'mesa' ? onTap('mesa') : onTap('open', page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lab(symbol(f?.s('icon') ?? 'flame'), f?.s('name') ?? 'Gimnasio', c),
          const Spacer(),
          _big(f?.s('value') ?? '—', 26),
          if ((f?.s('sub') ?? '').isNotEmpty) Text(f!.s('sub'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(12, _dim)),
        ],
      ),
    );
  }
}

/// El PC: si va bien y tres barras (procesador, temperatura de la gráfica y memoria).
class _PcTile extends StatelessWidget {
  const _PcTile({required this.s, required this.p, required this.onTap});
  final J s;
  final Ios p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pc = s.o('pc');
    final on = s.b('pcLink') && pc != null;
    final load = (pc?.d('load') ?? 0) / 100, temp = (pc?.d('temp') ?? 0) / 100, ram = pc?.d('ram') ?? 0;
    final state = !on
        ? 'Sin conexión'
        : pc.b('calm')
        ? 'Va bien'
        : 'Va cargado';
    final bars = [(load, p.blue, 'procesador'), (temp, p.orange, 'gráfica'), (ram, p.purple, 'memoria')];
    return _Tile(
      label: 'El PC: $state',
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lab(CupertinoIcons.desktopcomputer, 'El PC', p.teal),
          const SizedBox(height: 2),
          Text(state, style: t(13, on ? _white : _dim, weight: FontWeight.w600)),
          const Spacer(),
          SizedBox(
            height: 40,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, (v, c, _)) in bars.indexed) ...[
                  if (i > 0) const SizedBox(width: 5),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOut,
                      height: on ? 6 + 34 * v.clamp(0.0, 1.0) : 6,
                      decoration: ShapeDecoration(color: on ? c : const Color(0xFF2C2C2E), shape: squircle(4)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Los avisos: cuántos hay y de qué apps. Cuando llega uno, el bloque se pone del color de la app y lo enseña en grande
/// (la app, quién y qué dice) hasta que vuelve solo; una rayita abajo se va acortando.
class _AvisosTile extends StatelessWidget {
  const _AvisosTile({required this.link, required this.p, required this.flash, required this.wide, required this.onTap});
  final Link link;
  final Ios p;
  final J? flash;
  final bool wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final f = flash;
    final Widget child;
    Gradient? gradient;
    String label;
    if (f != null) {
      final col = appColor(f.s('app'), p);
      gradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [col, Color.lerp(col, const Color(0xFF000000), .38)!],
      );
      final who = f.s('title'), what = f.s('body');
      label = 'Aviso de ${f.s('app')}: $who. $what';
      child = Stack(
        key: ValueKey('flash${f.i('id')}'),
        clipBehavior: Clip.none,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppBadge(app: f.s('app'), image: link.image(f.m['icon'] as String?), color: Color.lerp(col, _white, .2)!, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      f.s('app'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(13, _white, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              if (who.isNotEmpty && what.isNotEmpty)
                Text(
                  who,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t(15, _white, weight: FontWeight.w700),
                ),
              Text(
                what.isEmpty ? who : what,
                maxLines: wide ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: t(wide ? 20 : 19, _white, weight: FontWeight.w600, height: wide ? 24 : 22),
              ),
            ],
          ),
          // Lo que le queda en grande.
          Positioned(
            left: -13,
            right: -13,
            bottom: -12,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: flashTime,
              builder: (_, v, _) => Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: v,
                  child: Container(height: 3, color: const Color(0xB3FFFFFF)),
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      final n = s.i('notes');
      final list = s.list('noteList');
      // Las apps, de la más reciente a la más vieja, con cuántos avisos tiene cada una.
      final count = <String, int>{};
      final first = <String, J>{};
      for (final a in list) {
        count[a.s('app')] = (count[a.s('app')] ?? 0) + 1;
        first.putIfAbsent(a.s('app'), () => a);
      }
      final apps = first.values.take(wide ? 6 : 4).toList();
      final latest = list.firstOrNull;
      label = n == 0 ? 'Sin avisos' : '$n avisos';
      final head = _lab(
        CupertinoIcons.bell_fill,
        n == 0
            ? 'Sin avisos'
            : n == 1
            ? '1 aviso'
            : '$n avisos',
        n == 0 ? _dim : p.red,
      );
      final icons = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, a) in apps.indexed) ...[
            if (i > 0) SizedBox(width: wide ? 8 : 6),
            _AppIcon(link: link, p: p, note: a, size: wide ? 26 : 28, count: count[a.s('app')] ?? 0),
          ],
        ],
      );
      Widget preview(double big) => latest == null
          ? Text('Todo al día', style: t(15, _dim, weight: FontWeight.w600))
          : Row(
              children: [
                _AppIcon(link: link, p: p, note: latest, size: big, count: 0),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        latest.s('title').isEmpty ? latest.s('app') : latest.s('title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(13, _white, weight: FontWeight.w600),
                      ),
                      if (latest.s('body').isNotEmpty)
                        Text(latest.s('body'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(12, _dim)),
                    ],
                  ),
                ),
              ],
            );
      child = wide
          ? Column(
              key: const ValueKey('avisos'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: head),
                    icons,
                  ],
                ),
                const Spacer(),
                preview(32),
              ],
            )
          : Column(
              key: const ValueKey('avisos'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [head, const SizedBox(height: 8), preview(24), const Spacer(), icons],
            );
    }
    return _Tile(
      label: label,
      onTap: onTap,
      gradient: gradient,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .12), end: Offset.zero).animate(a),
            child: c,
          ),
        ),
        layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
        child: child,
      ),
    );
  }
}

/// El icono de una app en un azulejo oscuro (los iconos del PC vienen pequeños y con aire alrededor), con cuántos avisos
/// tiene en una burbuja roja.
class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.link, required this.p, required this.note, required this.size, required this.count});
  final Link link;
  final Ios p;
  final J note;
  final double size;
  final int count;

  @override
  Widget build(BuildContext context) {
    final app = note.s('app');
    final img = link.image(note.m['icon'] as String?);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(img == null ? 0 : size * .14),
          decoration: ShapeDecoration(color: img == null ? appColor(app, p) : const Color(0xFF2C2C2E), shape: squircle(size * .28)),
          child: img != null
              ? Image(image: img, fit: BoxFit.contain, filterQuality: FilterQuality.medium)
              : Center(
                  child: Text(app.isEmpty ? '?' : app.substring(0, 1).toUpperCase(), style: t(size * .46, _white, weight: FontWeight.w700)),
                ),
        ),
        if (count > 1)
          Positioned(
            right: -5,
            top: -5,
            child: Container(
              constraints: const BoxConstraints(minWidth: 16),
              height: 16,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: ShapeDecoration(
                color: p.red,
                shape: const StadiumBorder(side: BorderSide(color: _tile, width: 1.5)),
              ),
              alignment: Alignment.center,
              child: Text('$count', style: t(10, _white, weight: FontWeight.w700, height: 12)),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── dormida ─────────────────────────

/// Dormida: la hora en rojo apagado sobre negro. Si se durmió a mano, un toque la despierta.
class _Asleep extends StatelessWidget {
  const _Asleep({required this.link, required this.inset});
  final Link link;
  final EdgeInsets inset;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final sleep = s.o('sleep') ?? const J({});
    return Semantics(
      button: sleep.b('manual'),
      label: 'Vega duerme',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: sleep.b('manual') ? () => link.act('wake') : null,
        child: ColoredBox(
          color: const Color(0xFF000000),
          child: Padding(
            padding: inset,
            child: Center(
              child: Transform.translate(
                offset: burnShift(s) * 4,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(s.s('clock'), style: t(96, const Color(0x99FF453A), weight: FontWeight.w700, height: 100)),
                    const SizedBox(height: 6),
                    Text(
                      sleep.s('message').isEmpty ? 'Vega duerme' : sleep.s('message'),
                      textAlign: TextAlign.center,
                      style: t(14, const Color(0x66FF453A), weight: FontWeight.w500),
                    ),
                    if (sleep.s('next').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(sleep.s('next'), style: t(13, const Color(0x4DFF453A))),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
