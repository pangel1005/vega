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
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';

import 'ambiente.dart' show nextUp;
import 'face.dart';
import 'robot.dart';
import 'morph.dart';
import 'home.dart' show Cover, fichaColor, moodColor;
import 'ios.dart';
import 'led.dart' show DockBar, MoreActions, burnShift;
import 'link.dart';
import 'paginas.dart' show AppBadge, PersonAvatar, appColor, fromPerson, onlyEmoji;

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

class _BentoHomeState extends State<BentoHome> with SingleTickerProviderStateMixin {
  bool open = false;

  /// Editando el inicio: los bloques tiemblan, se arrastran unos sobre otros y se tocan para cambiar lo que enseñan.
  bool editing = false;
  int? picking;
  List<String>? mine;
  late final AnimationController jiggle = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));

  void _edit(bool on) {
    if (on) HapticFeedback.mediumImpact();
    setState(() {
      editing = on;
      open = false;
      picking = null;
    });
    on ? jiggle.repeat() : jiggle.stop();
  }

  void _save(List<String> l) {
    HapticFeedback.selectionClick();
    setState(() => mine = l);
    link.act('bento', l.join(','));
  }

  void _swap(List<String> cur, int a, int b) {
    if (a == b) return;
    final l = [...cur];
    final t = l[a];
    l[a] = l[b];
    l[b] = t;
    _save(l);
  }

  void _choose(List<String> cur, int i, String kind) {
    final j = cur.indexOf(kind);
    if (j >= 0) {
      _swap(cur, i, j);
    } else {
      _save([...cur]..[i] = kind);
    }
    setState(() => picking = null);
  }

  /// El aviso que acaba de llegar (su bloque lo enseña en grande).
  J? flash;
  int shownNote = -1;

  /// Los buenos días que se están enseñando (y el último ya visto, para no repetirlos al volver a abrir la app).
  String? morning;
  int shownMorning = -1;
  Timer? morningTimer;
  Timer? flashTimer, lookTimer;
  bool portrait = false;

  /// Lo que le pasa a la cara (toque, caricia, aviso) y dónde mira cuando se la arrastra o llega algo.
  final react = ValueNotifier<(int, String)>((0, ''));
  final look = ValueNotifier<Offset?>(null);

  void poke(String kind) => react.value = (react.value.$1 + 1, kind);

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    link.addListener(_sync);
    final first = link.state.list('noteList');
    if (first.isNotEmpty) shownNote = first.first.i('id');
    shownMorning = link.state.o('morning')?.i('id') ?? -1;
  }

  @override
  void dispose() {
    link.removeListener(_sync);
    flashTimer?.cancel();
    lookTimer?.cancel();
    morningTimer?.cancel();
    jiggle.dispose();
    react.dispose();
    look.dispose();
    super.dispose();
  }

  int goals = -1;

  void _sync() {
    // ¡Gol! (en cualquier lado del marcador): Vega abre mucho los ojos y la boca.
    final score = link.state.o('matchNow')?.s('score') ?? '';
    final g = RegExp(r'\d+').allMatches(score).fold(0, (a, m) => a + int.parse(m.group(0)!));
    if (score.isNotEmpty && goals >= 0 && g > goals) poke('wow');
    goals = score.isEmpty ? -1 : g;
    final m = link.state.o('morning');
    if (m != null && m.i('id') != shownMorning) {
      shownMorning = m.i('id');
      setState(() => morning = m.s('text'));
      poke('pet');
      morningTimer?.cancel();
      morningTimer = Timer(const Duration(seconds: 60), () {
        if (mounted) setState(() => morning = null);
      });
    }
    final notes = link.state.list('noteList');
    if (notes.isEmpty) return;
    final f = notes.first;
    if (f.b('fresh') && f.i('id') != shownNote) {
      shownNote = f.i('id');
      HapticFeedback.lightImpact();
      setState(() => flash = f);
      // Vega se sorprende y mira hacia el bloque de los avisos (con el correo, pone los ojos en blanco).
      poke(RegExp('correo|gmail|outlook|mail', caseSensitive: false).hasMatch(f.s('app')) ? 'meh' : 'notice');
      look.value = portrait ? const Offset(0, 1) : const Offset(1, .6);
      lookTimer?.cancel();
      lookTimer = Timer(const Duration(milliseconds: 1400), () => look.value = null);
      flashTimer?.cancel();
      flashTimer = Timer(flashTime, () {
        if (mounted) setState(() => flash = null);
      });
    }
  }

  void _do(String act, [Object? arg]) {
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
    final portrait = this.portrait = size.height > size.width;
    if (s.s('mood') == 'SLEEP') return _Asleep(link: link, inset: inset);
    const barH = 52.0, gap = 8.0;
    final barBottom = inset.bottom + (portrait ? 26 : 12);

    final saved = bentoLayout(s.o('settings')?.s('bento') ?? '');
    if (mine != null && mine!.join(',') == saved.join(',')) mine = null;
    final chosen = mine ?? saved;
    // Según el momento: con un Pomodoro en marcha, su bloque pasa al hueco grande y Vega a donde estaba «lo próximo».
    final studying = s.o('studyNow') != null && !editing;
    final layout = editing ? chosen : [...chosen];
    if (studying) {
      final was = layout[1];
      layout[1] = 'study';
      if (was == 'vega') {
        final j = [layout.indexOf('next'), layout.indexOf('f:estudio'), layout.indexOf('clock')].firstWhere((x) => x > 1, orElse: () => 0);
        layout[j] = 'vega';
      }
    }
    void edit() => _edit(true);

    Widget make(String kind, int i) => switch (kind) {
      'clock' => _ClockTile(s: s, big: portrait && i == 0, onLong: edit),
      'vega' => _VegaTile(
        link: link,
        react: react,
        look: look,
        onTap: () {
          poke('poke');
          _do('face');
        },
        onPet: () => poke('pet'),
      ),
      'next' => _NextTile(s: s, p: p, onTap: _do, onLong: edit),
      'now' => _NowTile(link: link, p: p, onTap: _do),
      'pc' => _PcTile(s: s, p: p, onTap: () => _do('mesa'), onLong: edit),
      'avisos' => _AvisosTile(link: link, p: p, flash: flash, wide: portrait && i == 6, onTap: () => _do('notes'), onLong: edit),
      'camera' => _CameraTile(s: s, p: p, onTap: _do, onLong: edit),
      'study' => _StudyTile(s: s, p: p, big: !portrait || i == 1, onTap: () => _do('open', 'estudio')),
      _ => _FichaTile(s: s, p: p, onTap: _do, want: kind.startsWith('f:') ? kind.substring(2) : 'gym', onLong: edit),
    };

    // Cada hueco: su bloque, que al abrir entra uno detrás de otro (de la hora a los avisos). Editando, tiembla, se arrastra
    // sobre otro para cambiarlos de sitio, se toca para elegir qué enseña y la flechita lo pasa al hueco grande.
    Widget slot(int i) => LayoutBuilder(
      builder: (context, box) {
        final kind = layout[i];
        final tile = _Enter(order: i, child: make(kind, i));
        final shaking = AnimatedBuilder(
          animation: jiggle,
          builder: (_, c) =>
              Transform.rotate(angle: editing ? (i.isEven ? 1 : -1) * .013 * math.sin(jiggle.value * math.pi * 2) : 0, child: c),
          child: AbsorbPointer(absorbing: editing, child: tile),
        );
        return DragTarget<int>(
          onWillAcceptWithDetails: (d) => d.data != i,
          onAcceptWithDetails: (d) => _swap(chosen, d.data, i),
          builder: (context, over, _) => AnimatedScale(
            scale: over.isNotEmpty ? .93 : 1,
            duration: const Duration(milliseconds: 160),
            child: Draggable<int>(
              data: i,
              maxSimultaneousDrags: editing ? 1 : 0,
              onDragStarted: HapticFeedback.selectionClick,
              feedback: SizedBox(
                width: box.maxWidth,
                height: box.maxHeight,
                child: Transform.scale(scale: 1.05, child: AbsorbPointer(child: make(kind, i))),
              ),
              childWhenDragging: Opacity(opacity: .25, child: AbsorbPointer(child: make(kind, i))),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: editing && kind != 'vega' ? () => setState(() => picking = i) : null,
                child: Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    shaking,
                    if (editing && i != 1)
                      Positioned(
                        top: -6,
                        left: -6,
                        child: _PopIn(
                          child: _RoundButton(
                            icon: CupertinoIcons.arrow_up_left_arrow_down_right,
                            label: 'Agrandar',
                            onTap: () => _swap(chosen, i, 1),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    final clock = slot(0), vega = slot(1), next = slot(2), now = slot(3), ficha = slot(4), pc = slot(5), avisos = slot(6);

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
                                extra: [(CupertinoIcons.square_grid_2x2_fill, 'Editar inicio', () => _edit(true))],
                              ),
                            )
                          : const SizedBox(),
                    ),
                    // Editando, en vez de la barra, «Listo».
                    if (editing)
                      _PopIn(
                        child: Semantics(
                          button: true,
                          label: 'Listo',
                          excludeSemantics: true,
                          child: Press(
                            onTap: () => _edit(false),
                            child: Container(
                              height: barH,
                              padding: const EdgeInsets.symmetric(horizontal: 40),
                              decoration: const ShapeDecoration(color: _white, shape: StadiumBorder()),
                              child: Center(
                                widthFactor: 1,
                                child: Text('Listo', style: t(17, const Color(0xFF000000), weight: FontWeight.w700)),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      DockBar(link: link, open: open, accent: p.red, onPlus: () => setState(() => open = !open)),
                  ],
                ),
              ),
              // Los buenos días: una tarjeta con el resumen de la mañana, hasta que se toca (o pasa un minuto).
              if (morning != null)
                Positioned.fill(
                  child: _Morning(
                    text: morning!,
                    onClose: () {
                      morningTimer?.cancel();
                      setState(() => morning = null);
                    },
                  ),
                ),
              // Encima de todo (también de la barra): elegir qué enseña un bloque.
              if (picking != null)
                Positioned.fill(
                  child: _Picker(
                    current: chosen[picking!],
                    shown: chosen,
                    onPick: (k) => _choose(chosen, picking!, k),
                    onClose: () => setState(() => picking = null),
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
  const _Tile({required this.label, required this.child, this.onTap, this.onLong, this.gradient, this.padding});
  final String label;
  final Widget child;
  final VoidCallback? onTap, onLong;
  final Gradient? gradient;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: label,
    excludeSemantics: true,
    child: Press(
      // Apunta de dónde sale la pantalla que se abra (para que crezca desde este bloque).
      onTap: onTap == null
          ? null
          : () {
              Morph.from(context, _tile);
              onTap!();
            },
      onLong: onLong,
      scale: .96,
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
Widget _lab(IconData icon, String text, Color c, {bool live = false}) => Row(
  children: [
    if (live) _Flicker(child: Icon(icon, size: 14, color: c)) else Icon(icon, size: 14, color: c),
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
Widget _big(String text, double size, {Color color = _white, bool colon = false}) => FittedBox(
  fit: BoxFit.scaleDown,
  alignment: Alignment.bottomLeft,
  child: _Roll(
    text,
    colon: colon,
    style: t(size, color, weight: FontWeight.w700, height: size * 1.05),
  ),
);

/// Un texto cuyas letras ruedan al cambiar: la que cambia sale hacia arriba y la nueva sube desde abajo (como un
/// marcador). Las que no cambian se quedan quietas.
class _Roll extends StatelessWidget {
  const _Roll(this.text, {required this.style, this.colon = false});
  final String text;
  final TextStyle style;

  /// Los dos puntos laten despacio, como un reloj que corre.
  final bool colon;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, ch) in text.split('').indexed)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, a) {
            final incoming = child.key == ValueKey('$i$ch');
            return ClipRect(
              child: SlideTransition(
                position: Tween(begin: Offset(0, incoming ? .7 : -.7), end: Offset.zero).animate(a),
                child: FadeTransition(opacity: a, child: child),
              ),
            );
          },
          layoutBuilder: (cur, prev) => Stack(alignment: Alignment.center, children: [...prev, ?cur]),
          child: colon && ch == ':'
              ? _Beat(
                  key: ValueKey('$i$ch'),
                  child: Text(ch, style: style),
                )
              : Text(ch, key: ValueKey('$i$ch'), style: style),
        ),
    ],
  );
}

/// Un botón redondo pequeño (la flechita de «agrandar» al editar).
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Press(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(
          color: Color(0xFF3A3A3C),
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 6)],
        ),
        child: Icon(icon, size: 14, color: _white),
      ),
    ),
  );
}

/// Elegir qué enseña un bloque: todo lo que puede ir en él; si ya está en otro, se cambian de sitio.
class _Picker extends StatelessWidget {
  const _Picker({required this.current, required this.shown, required this.onPick, required this.onClose});
  final String current;
  final List<String> shown;
  final void Function(String) onPick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onClose,
    child: ColoredBox(
      color: const Color(0xC0000000),
      child: Center(
        child: _PopIn(
          child: GestureDetector(
            onTap: () {},
            child: Container(
              width: 430,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              decoration: ShapeDecoration(
                color: const Color(0xFF1C1C1E),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(26),
                  side: const BorderSide(color: _edge),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('¿Qué enseña este bloque?', style: t(17, _white, weight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Si ya está en otro, se cambian de sitio.', style: t(13, _dim)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (key, icon, name) in _kinds)
                        Semantics(
                          button: true,
                          selected: key == current,
                          label: name,
                          excludeSemantics: true,
                          child: Press(
                            onTap: key == current ? onClose : () => onPick(key),
                            child: Container(
                              height: 38,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: ShapeDecoration(
                                color: key == current ? _accent : const Color(0xFF2C2C2E),
                                shape: const StadiumBorder(),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(icon, size: 15, color: _white),
                                  const SizedBox(width: 6),
                                  Text(name, style: t(14, _white, weight: FontWeight.w600)),
                                  if (shown.contains(key) && key != current) ...[
                                    const SizedBox(width: 6),
                                    const Icon(CupertinoIcons.arrow_2_squarepath, size: 12, color: _dim),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Un Pomodoro en marcha: concentración o descanso, la materia y lo que queda, con un anillo que se va vaciando.
/// Cuenta él solo cada segundo desde lo que mandó el PC.
class _StudyTile extends StatelessWidget {
  const _StudyTile({required this.s, required this.p, required this.big, required this.onTap});
  final J s;
  final Ios p;
  final bool big;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final st = s.o('studyNow') ?? const J({});
    final rest = st.s('phase') == 'break';
    final c = rest ? p.green : p.orange;
    final left = st.i('left'), length = math.max(1, st.i('length'));
    String mmss(int v) => '${v ~/ 60}:${(v % 60).toString().padLeft(2, '0')}';
    return _Tile(
      label: '${rest ? 'Descanso' : 'Concentración'}: ${mmss(left)}',
      onTap: onTap,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(c, _tile, .72)!, _tile],
        stops: const [0, .8],
      ),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(left),
        tween: Tween(begin: left.toDouble(), end: 0),
        duration: Duration(seconds: left),
        builder: (context, v, _) {
          final secs = v.ceil();
          return LayoutBuilder(
            builder: (context, box) {
              final d = math.min(box.maxHeight - 50, box.maxWidth * .62).clamp(40.0, 220.0);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _lab(rest ? CupertinoIcons.leaf_arrow_circlepath : CupertinoIcons.timer, rest ? 'Descanso' : 'Concentración', c),
                  if (st.s('course').isNotEmpty)
                    Text(
                      st.s('course'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(12, _dim, weight: FontWeight.w600),
                    ),
                  Expanded(
                    child: Center(
                      child: SizedBox.square(
                        dimension: d,
                        child: CustomPaint(
                          painter: _GaugePainter((secs / length).clamp(0.0, 1.0), c),
                          child: Center(
                            child: Padding(
                              padding: EdgeInsets.all(d * .16),
                              child: FittedBox(
                                child: _Roll(mmss(secs), style: t(big ? 44 : 30, _white, weight: FontWeight.w700)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// La partida en juego en el bloque del juego: el marcador grande con los colores de cada lado, qué partida es y su reloj.
class _MatchTile extends StatelessWidget {
  const _MatchTile({required this.match, required this.name, required this.accent, required this.onTap});
  final J match;
  final String name;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final parts = match.s('score').split(' – ');
    final colors = match.strings('colors');
    Color col(int i) {
      final v = i < colors.length ? int.tryParse(colors[i].replaceFirst('#', ''), radix: 16) : null;
      return v == null ? _white : Color(0xFF000000 | v);
    }

    return _Tile(
      label: '$name: ${match.s('score')}',
      onTap: onTap,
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
              Expanded(child: _lab(CupertinoIcons.game_controller_solid, name, lighter(accent, .35))),
              if (match.s('clock').isNotEmpty) Text(match.s('clock'), style: t(12, _dim, weight: FontWeight.w600)),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < parts.length; i++) ...[
                  if (i > 0) Text(' – ', style: t(30, _dim, weight: FontWeight.w700)),
                  _PopIn(
                    key: ValueKey('$i${parts[i]}'),
                    child: _Roll(parts[i], style: t(34, col(i), weight: FontWeight.w700, height: 38)),
                  ),
                ],
              ],
            ),
          ),
          if (match.s('title').isNotEmpty)
            Text(match.s('title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(12, const Color(0xFFAAAAAA))),
        ],
      ),
    );
  }
}

/// Los buenos días: el resumen de la mañana frase a frase, cada una con su símbolo, entrando una detrás de otra.
class _Morning extends StatelessWidget {
  const _Morning({required this.text, required this.onClose});
  final String text;
  final VoidCallback onClose;

  static (IconData, Color) _look(String line, Ios p) {
    final l = line.toLowerCase();
    if (l.startsWith('hoy es')) return (CupertinoIcons.calendar, p.red);
    if (l.contains('entrega')) return (CupertinoIcons.book_fill, p.indigo);
    if (l.contains('racha') || l.contains('gimnasio')) return (CupertinoIcons.flame_fill, p.orange);
    if (l.contains('°') || l.contains('grados') || l.contains('llov') || l.contains('sol') || l.contains('nubl')) {
      return (CupertinoIcons.sun_max_fill, p.yellow);
    }
    if (l.contains('nota')) return (CupertinoIcons.doc_text_fill, p.teal);
    if (l.contains('aviso')) return (CupertinoIcons.bell_fill, p.red);
    if (l.contains('recordatorio') || l.contains('tienes')) return (CupertinoIcons.checkmark_circle_fill, p.green);
    return (CupertinoIcons.sparkles, p.blue);
  }

  @override
  Widget build(BuildContext context) {
    const p = Ios.dark;
    final lines = text.split(RegExp(r'(?<=[.!?])\s+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (lines.isNotEmpty && lines.first.toLowerCase().startsWith('buenos d')) lines.removeAt(0);
    return GestureDetector(
      onTap: onClose,
      child: ColoredBox(
        color: const Color(0xC8000000),
        child: Center(
          child: _PopIn(
            child: Semantics(
              label: 'Buenos días',
              child: Container(
                width: 520,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                decoration: ShapeDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF3A2A12), Color(0xFF151517)],
                    stops: [0, .7],
                  ),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(28),
                    side: const BorderSide(color: _edge),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const _Flicker(child: Icon(CupertinoIcons.sun_max_fill, size: 22, color: Color(0xFFFFD60A))),
                        const SizedBox(width: 8),
                        Text('Buenos días', style: t(22, _white, weight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (i, line) in lines.indexed)
                              _Enter(
                                order: i + 2,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        decoration: ShapeDecoration(color: _look(line, p).$2.withValues(alpha: .18), shape: squircle(8)),
                                        child: Icon(_look(line, p).$1, size: 15, color: _look(line, p).$2),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Text(line, style: t(15, const Color(0xFFE5E5EA), weight: FontWeight.w500, height: 20)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Text('Toca para cerrar', style: t(12, _dim)),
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

/// La cámara del teléfono: encenderla con un toque.
class _CameraTile extends StatelessWidget {
  const _CameraTile({required this.s, required this.p, required this.onTap, this.onLong});
  final J s;
  final Ios p;
  final void Function(String, [Object?]) onTap;
  final VoidCallback? onLong;

  @override
  Widget build(BuildContext context) {
    final on = (s.o('camera') ?? const J({})).b('on');
    return _Tile(
      label: on ? 'Cámara encendida' : 'Cámara',
      onTap: () => onTap('camera'),
      onLong: onLong,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lab(CupertinoIcons.videocam_fill, 'Cámara', p.green),
          const Spacer(),
          Row(
            children: [
              _Pulse(
                on: on,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(color: on ? p.red : const Color(0xFF3A3A3C), shape: BoxShape.circle),
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(on ? 'Encendida' : 'Toca para verla', maxLines: 1, style: t(15, on ? _white : _dim, weight: FontWeight.w600)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Algo que aparece con un saltito (un icono nuevo, la burbuja que cambia de número).
class _PopIn extends StatelessWidget {
  const _PopIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 550),
    curve: Curves.elasticOut,
    builder: (_, v, child) => Transform.scale(scale: .4 + .6 * v, child: child),
    child: child,
  );
}

/// Al cambiar `id`, lo viejo sale hacia arriba y lo nuevo entra desde abajo.
class _Swap extends StatelessWidget {
  const _Swap({required this.id, required this.child});
  final Object id;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 420),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (cur, prev) => Stack(alignment: Alignment.bottomLeft, children: [...prev, ?cur]),
    transitionBuilder: (child, a) {
      final incoming = child.key == ValueKey(id);
      return FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: Offset(0, incoming ? .5 : -.5), end: Offset.zero).animate(a),
          child: child,
        ),
      );
    },
    child: KeyedSubtree(key: ValueKey(id), child: child),
  );
}

/// Un latido que se repite: crece un poco y vuelve (el reloj de algo que corre prisa, el punto del PC cargado).
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child, this.on = true});
  final Widget child;
  final bool on;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    if (widget.on) c.repeat();
  }

  @override
  void didUpdateWidget(_Pulse old) {
    super.didUpdateWidget(old);
    if (widget.on && !c.isAnimating) c.repeat();
    if (!widget.on && c.isAnimating) c.animateTo(0, duration: const Duration(milliseconds: 200));
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    // Dos golpes y una pausa, como un corazón.
    builder: (_, child) {
      final v = c.value;
      final k = v < .15 ? math.sin(v / .15 * math.pi) : (v > .22 && v < .37 ? .6 * math.sin((v - .22) / .15 * math.pi) : 0.0);
      return Transform.scale(scale: 1 + .22 * k, child: child);
    },
    child: widget.child,
  );
}

/// Los dos puntos de la hora: se apagan y encienden despacio cada segundo.
class _Beat extends StatefulWidget {
  const _Beat({super.key, required this.child});
  final Widget child;

  @override
  State<_Beat> createState() => _BeatState();
}

class _BeatState extends State<_Beat> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: c.drive(
      TweenSequence([
        TweenSequenceItem(tween: ConstantTween(1.0), weight: 45),
        TweenSequenceItem(tween: Tween(begin: 1.0, end: .3).chain(CurveTween(curve: Curves.easeInOut)), weight: 10),
        TweenSequenceItem(tween: ConstantTween(.3), weight: 35),
        TweenSequenceItem(tween: Tween(begin: .3, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 10),
      ]),
    ),
    child: widget.child,
  );
}

/// Una llama que tiembla: se estira y se ladea un poco, sin parar.
class _Flicker extends StatefulWidget {
  const _Flicker({required this.child});
  final Widget child;

  @override
  State<_Flicker> createState() => _FlickerState();
}

class _FlickerState extends State<_Flicker> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (_, child) {
      final a = c.value * math.pi * 2;
      return Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..rotateZ(.08 * math.sin(a * 3) + .04 * math.sin(a * 7))
          ..scaleByDouble(1 - .05 * math.sin(a * 5), 1 + .1 * math.sin(a * 4 + 1), 1, 1),
        child: child,
      );
    },
    child: widget.child,
  );
}

/// La esfera de Vega, que tiembla como gelatina cuando le pasa algo (un toque, una caricia, un aviso).
class _Jelly extends StatefulWidget {
  const _Jelly({required this.react, required this.child});
  final ValueListenable<(int, String)> react;
  final Widget child;

  @override
  State<_Jelly> createState() => _JellyState();
}

class _JellyState extends State<_Jelly> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800), value: 1);

  @override
  void initState() {
    super.initState();
    widget.react.addListener(_go);
  }

  void _go() => c.forward(from: 0);

  @override
  void dispose() {
    widget.react.removeListener(_go);
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (_, child) {
      final v = c.value;
      final w = math.sin(v * math.pi * 3.5) * (1 - v) * .09;
      return Transform(alignment: Alignment.bottomCenter, transform: Matrix4.diagonal3Values(1 + w, 1 - w, 1), child: child);
    },
    child: widget.child,
  );
}

/// Deslizar el dedo a un lado sobre la música: el contenido le sigue un poco y, si se pasa de la raya, salta a la
/// siguiente (a la izquierda) o a la anterior (a la derecha).
class _Swipe extends StatefulWidget {
  const _Swipe({required this.child, required this.onNext, required this.onBack, this.enabled = true});
  final Widget child;
  final VoidCallback onNext, onBack;
  final bool enabled;

  @override
  State<_Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<_Swipe> {
  double dx = 0;
  bool held = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return GestureDetector(
      onHorizontalDragStart: (_) => setState(() => held = true),
      onHorizontalDragUpdate: (e) => setState(() => dx = (dx + e.delta.dx).clamp(-60.0, 60.0)),
      onHorizontalDragEnd: (_) {
        if (dx.abs() > 36) {
          HapticFeedback.selectionClick();
          dx < 0 ? widget.onNext() : widget.onBack();
        }
        setState(() {
          dx = 0;
          held = false;
        });
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: held ? 0 : 380),
        curve: Curves.easeOutBack,
        transform: Matrix4.translationValues(dx * .6, 0, 0),
        child: Opacity(opacity: 1 - (dx.abs() / 60) * .5, child: widget.child),
      ),
    );
  }
}

/// La entrada de un bloque al abrir el inicio: sube un poco y aparece, cada uno un poco después del anterior.
class _Enter extends StatelessWidget {
  const _Enter({required this.order, required this.child});
  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = order * .07;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Interval(start, math.min(1, start + .58), curve: Curves.easeOutCubic),
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, (1 - v) * 16),
          child: Transform.scale(scale: .96 + .04 * v, child: child),
        ),
      ),
      child: child,
    );
  }
}

/// Lo que pasa en el PC, para la cara de Vega en reposo (ver `FaceState.step`): sin el PC, jugando, estudiando, te fuiste,
/// aburrida, el PC a tope, una entrega muy cerca, la música, el programa que tienes delante o de madrugada.
String faceScene(J s) {
  if (!s.b('pcLink')) return 'offline';
  if (s.s('now') == 'game') return 'game';
  final st = s.o('studyNow');
  if (st != null) return st.s('phase') == 'break' ? 'break' : 'focus';
  final a = s.o('activity') ?? const J({});
  final kind = a.s('kind');
  final idle = a.m['idle'] is num ? (a.m['idle'] as num).toInt() : 0;
  if (kind == 'locked' || idle >= 600) return 'away';
  if (idle >= 120) return 'bored';
  if ((s.o('pc')?.d('load') ?? 0) >= 85) return 'strain';
  final soon = RegExp(r'(\d+)\s*min').firstMatch(nextUp(s)?.when ?? '');
  if (soon != null && int.parse(soon.group(1)!) <= 30) return 'nervous';
  if ((s.o('media') ?? const J({})).b('playing')) return 'music';
  switch (kind) {
    case 'code' || 'work':
      return idle < 3 ? 'typing' : 'code';
    case 'browser':
      return 'browse';
    case 'chat':
      return 'chat';
    case 'video':
      return 'video';
  }
  final h = int.tryParse(s.s('clock').split(':').first.trim()) ?? 12;
  if (h < 6) return 'sleepy';
  return '';
}

/// El accesorio según la escena (si en Ajustes se viste): cascos con la música, auriculares con micro jugando, gafas
/// estudiando o programando.
String outfitFor(String scene, J s) {
  if (!(s.o('settings')?.b('dress') ?? true)) return 'NONE';
  return switch (scene) {
    'music' => 'HEADPHONES',
    'game' => 'HEADSET',
    'focus' || 'code' || 'typing' => 'GLASSES',
    _ => 'NONE',
  };
}

/// Lo que puede enseñar un bloque: su clave, su símbolo y su nombre.
const _kinds = <(String, IconData, String)>[
  ('clock', CupertinoIcons.clock_fill, 'Hora'),
  ('vega', CupertinoIcons.smiley_fill, 'Vega'),
  ('next', CupertinoIcons.calendar, 'Lo próximo'),
  ('now', CupertinoIcons.music_note, 'Música'),
  ('pc', CupertinoIcons.desktopcomputer, 'El PC'),
  ('avisos', CupertinoIcons.bell_fill, 'Avisos'),
  ('f:gym', CupertinoIcons.flame_fill, 'Gimnasio'),
  ('f:gastos', CupertinoIcons.money_dollar_circle_fill, 'Gastos'),
  ('f:moodle', CupertinoIcons.book_fill, 'Moodle'),
  ('f:estudio', CupertinoIcons.timer, 'Estudio'),
  ('camera', CupertinoIcons.videocam_fill, 'Cámara'),
];

/// Los bloques de siempre, hueco por hueco: la hora, Vega (el grande), lo próximo, la música, la racha, el PC y los avisos.
const bentoDefault = ['clock', 'vega', 'next', 'now', 'f:gym', 'pc', 'avisos'];

/// Lo guardado en el teléfono («clock,vega,…»), si vale: 7 bloques conocidos, sin repetir y con Vega.
List<String> bentoLayout(String saved) {
  final l = saved.split(',').map((e) => e.trim()).toList();
  final known = {for (final k in _kinds) k.$1};
  final ok = l.length == 7 && l.every(known.contains) && l.toSet().length == 7 && l.contains('vega');
  return ok ? l : bentoDefault;
}

// ───────────────────────── los bloques ─────────────────────────

class _ClockTile extends StatelessWidget {
  const _ClockTile({required this.s, required this.big, this.onLong});
  final J s;
  final bool big;
  final VoidCallback? onLong;

  @override
  Widget build(BuildContext context) => _Tile(
    label: '${s.s('date')}, ${s.s('clock')}',
    onLong: onLong,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.s('date'), maxLines: 1, style: t(13, _dim, weight: FontWeight.w500)),
        const Spacer(),
        _big(s.s('clock'), big ? 60 : 50, colon: true),
      ],
    ),
  );
}

/// Vega: una esfera de luz del color de su estado, con su cara, y debajo lo que dice o hace.
class _VegaTile extends StatelessWidget {
  const _VegaTile({required this.link, required this.react, required this.look, required this.onTap, required this.onPet});
  final Link link;
  final ValueNotifier<(int, String)> react;
  final ValueNotifier<Offset?> look;
  final VoidCallback onTap, onPet;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final p = Ios.dark;
    final mood = s.s('mood');
    final face = s.o('face') ?? const J({});
    final scene = faceScene(s);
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
      // Dejar el dedo encima es acariciarla.
      onLong: onPet,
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
                // Arrastrar el dedo por encima: los ojos lo siguen y la esfera se inclina un poco hacia él.
                void follow(Offset at) {
                  final c = Offset(box.maxWidth / 2, box.maxHeight / 2);
                  look.value = Offset(((at.dx - c.dx) / (d / 2)).clamp(-1.0, 1.0), ((at.dy - c.dy) / (d / 2)).clamp(-1.0, 1.0));
                }

                return GestureDetector(
                  onPanStart: (e) => follow(e.localPosition),
                  onPanUpdate: (e) => follow(e.localPosition),
                  onPanEnd: (_) => look.value = null,
                  onPanCancel: () => look.value = null,
                  child: ValueListenableBuilder<Offset?>(
                    valueListenable: look,
                    builder: (context, at, child) => TweenAnimationBuilder<Offset>(
                      tween: Tween(end: at ?? Offset.zero),
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutBack,
                      builder: (_, o, child) => Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, .0015)
                          ..translateByDouble(o.dx * d * .05, o.dy * d * .05, 0, 1)
                          ..rotateY(o.dx * .25)
                          ..rotateX(-o.dy * .25),
                        child: child,
                      ),
                      child: child,
                    ),
                    child: Center(
                      child: _Jelly(
                        react: react,
                        child: AnimatedScale(
                          scale: switch (mood) {
                            'LISTEN' => 1.08,
                            'TALK' || 'HAPPY' => 1.04,
                            'THINK' => .96,
                            _ => 1,
                          },
                          duration: const Duration(milliseconds: 600),
                          curve: Curves.easeOutBack,
                          // La cabeza en 3D (si la gráfica no puede, la esfera de luz con la cara de siempre).
                          child: SizedBox(
                            width: math.min(box.maxWidth, d * 1.7),
                            height: box.maxHeight,
                            child: Robot(
                              mood: s.b('confirming') ? 'ALERT' : mood,
                              color: glow,
                              scene: scene,
                              outfit: outfitFor(scene, s),
                              hot: face.b('hot'),
                              low: face.b('low'),
                              game: face.b('game'),
                              pulse: link.pulse,
                              glance: link.glance,
                              react: react,
                              look: look,
                              fallback: Center(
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
                                    scene: scene,
                                    outfit: outfitFor(scene, s),
                                    hot: face.b('hot'),
                                    low: face.b('low'),
                                    game: face.b('game'),
                                    pulse: link.pulse,
                                    glance: link.glance,
                                    react: react,
                                    look: look,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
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
  const _NextTile({required this.s, required this.p, required this.onTap, this.onLong});
  final VoidCallback? onLong;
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
      onLong: onLong,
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
                if (n.when.contains('min'))
                  const _Pulse(child: Icon(CupertinoIcons.clock_fill, size: 14, color: c))
                else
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
    final match = game ? s.o('matchNow') : null;
    if (match != null && match.s('score').isNotEmpty) {
      return _MatchTile(match: match, name: title, accent: accent, onTap: () => onTap('game'));
    }
    return _Tile(
      label: '$title, $sub',
      onTap: () => onTap(game ? 'game' : 'music'),
      // Dejar el dedo: pausa o sigue.
      onLong: game ? null : () => link.act('media', 'play_pause'),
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
          // Deslizar a un lado: la canción siguiente o la anterior. Al cambiar, la nueva entra desde abajo.
          _Swipe(
            enabled: !game,
            onNext: () => link.act('media', 'next'),
            onBack: () => link.act('media', 'previous'),
            child: _Swap(
              id: title,
              child: Row(
                children: [
                  // En pausa, la portada se encoge un poco.
                  AnimatedScale(
                    scale: game || playing ? 1 : .88,
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutBack,
                    child: Cover(image: art, accent: accent, icon: game ? 'gamepad' : 'note', size: 44),
                  ),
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
            ),
          ),
          if (!game && dur > 0) ...[
            const SizedBox(height: 8),
            Container(
              height: 3,
              decoration: const ShapeDecoration(color: Color(0x33FFFFFF), shape: StadiumBorder()),
              alignment: Alignment.centerLeft,
              // Mientras suena, la barra avanza sola entre una noticia del PC y la siguiente.
              child: TweenAnimationBuilder<double>(
                key: ValueKey((pos, playing)),
                tween: Tween(begin: (pos / dur).clamp(0.0, 1.0), end: playing ? 1 : (pos / dur).clamp(0.0, 1.0)),
                duration: Duration(milliseconds: playing ? ((dur - pos).clamp(0, 3600) * 1000).round() : 0),
                builder: (_, v, _) => FractionallySizedBox(
                  widthFactor: v,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(color: c, shape: const StadiumBorder()),
                  ),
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
class _Eq extends StatefulWidget {
  const _Eq({required this.color});
  final Color color;

  @override
  State<_Eq> createState() => _EqState();
}

class _EqState extends State<_Eq> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: c,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, f) in const [(0, 1.0), (1, 1.7), (2, 1.3)])
            Container(
              width: 3,
              // Cada barrita sube y baja a su ritmo.
              height: 4 + 9 * (.5 + .5 * math.sin(c.value * math.pi * 2 * f + i * 1.9)).abs(),
              margin: const EdgeInsets.only(left: 2),
              decoration: ShapeDecoration(color: widget.color, shape: const StadiumBorder()),
            ),
        ],
      ),
    ),
  );
}

/// Una de las fichas elegidas (la del gimnasio si está): su nombre, su valor grande y lo de debajo.
class _FichaTile extends StatelessWidget {
  const _FichaTile({required this.s, required this.p, required this.onTap, this.want = 'gym', this.onLong});
  final J s;
  final Ios p;
  final void Function(String, [Object?]) onTap;

  /// Qué ficha enseña (gym, gastos, moodle, estudio…).
  final String want;
  final VoidCallback? onLong;

  @override
  Widget build(BuildContext context) {
    // Todas las fichas (aunque no estén elegidas en Ajustes); si no llegan, las elegidas.
    final all = [...s.list('fichasAll'), ...s.list('fichas')];
    final f = all.where((e) => e.s('key') == want).firstOrNull ?? (want == 'gym' ? s.list('fichas').firstOrNull : null);
    final key = f?.s('key') ?? want;
    final c = f != null && f.b('alert') ? p.red : fichaColor(key, p);
    final page = switch (key) {
      'gym' => 'gimnasio',
      'pc' => 'mesa',
      _ => key,
    };
    final name = _kinds.where((k) => k.$1 == 'f:$want').firstOrNull?.$3 ?? 'Gimnasio';
    return _Tile(
      onLong: onLong,
      label: f == null ? name : '${f.s('name')}: ${f.s('value')}',
      onTap: () => page == 'mesa' ? onTap('mesa') : onTap('open', page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lab(
            f == null ? _kinds.firstWhere((k) => k.$1 == 'f:$want', orElse: () => _kinds[6]).$2 : symbol(f.s('icon')),
            f?.s('name') ?? name,
            c,
            live: (f?.s('icon') ?? '') == 'flame' || (f == null && want == 'gym'),
          ),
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
  const _PcTile({required this.s, required this.p, required this.onTap, this.onLong});
  final VoidCallback? onLong;
  final J s;
  final Ios p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pc = s.o('pc');
    final on = s.b('pcLink') && pc != null;
    final load = pc?.d('load') ?? 0, temp = pc?.d('temp') ?? 0, ram = (pc?.d('ram') ?? 0) * 100;
    final calm = on && pc.b('calm');
    final (state, dot) = !on
        ? ('Sin conexión', p.gray)
        : calm
        ? ('Va bien', p.green)
        : ('Va cargado', p.orange);
    // La gráfica cambia de color con el calor.
    final hot = temp >= 80
        ? p.red
        : temp >= 68
        ? p.orange
        : p.green;
    final rings = [
      (load / 100, '${load.round()}%', 'CPU', p.blue),
      (temp / 100, '${temp.round()}°', 'GPU', hot),
      (ram / 100, '${ram.round()}%', 'RAM', p.purple),
    ];
    return _Tile(
      onLong: onLong,
      label: on ? 'El PC: $state. Procesador ${load.round()} %, gráfica ${temp.round()} grados, memoria ${ram.round()} %' : 'El PC: $state',
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _lab(CupertinoIcons.desktopcomputer, 'El PC', p.teal)),
              // Cómo va, con un punto de color (verde, naranja si va cargado, gris sin conexión); si va cargado, late.
              _Pulse(
                on: on && !calm,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: dot,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: dot.withValues(alpha: .6), blurRadius: 6)],
                  ),
                ),
              ),
              const SizedBox(width: 5),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  state,
                  key: ValueKey(state),
                  style: t(12, on ? const Color(0xFFC7C7CC) : _dim, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final d = [54.0, (box.maxWidth - 12) / 3, box.maxHeight - 22].reduce(math.min);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (v, text, name, c) in rings)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Gauge(
                            value: on ? v.clamp(0.0, 1.0) : 0,
                            color: on ? c : const Color(0xFF3A3A3C),
                            size: d,
                            text: on ? text : '—',
                          ),
                          const SizedBox(height: 4),
                          Text(name, style: t(10, _dim, weight: FontWeight.w600)),
                        ],
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Un anillo que se llena (despacio, al cambiar) con el valor dentro.
class _Gauge extends StatelessWidget {
  const _Gauge({required this.value, required this.color, required this.size, required this.text});
  final double value, size;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value),
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _GaugePainter(v, color),
        child: Center(
          child: _Roll(text, style: t(size * .26, _white, weight: FontWeight.w700)),
        ),
      ),
    ),
  );
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * .11;
    final r = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = color.withValues(alpha: .18);
    canvas.drawArc(r, 0, math.pi * 2, false, track);
    if (v <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: [color.withValues(alpha: .55), color],
        stops: [0, v.clamp(.01, 1)],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(r);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, arc);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.v != v || old.color != color;
}

/// Los avisos: cuántos hay y de qué apps. Cuando llega uno, el bloque se pone del color de la app y lo enseña en grande
/// (la app, quién y qué dice) hasta que vuelve solo; una rayita abajo se va acortando.
class _AvisosTile extends StatelessWidget {
  const _AvisosTile({required this.link, required this.p, required this.flash, required this.wide, required this.onTap, this.onLong});
  final Link link;
  final Ios p;
  final J? flash;
  final bool wide;
  final VoidCallback onTap;
  final VoidCallback? onLong;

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
      final person = fromPerson(f, f.s('app'));
      final emoji = onlyEmoji(what);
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
                  if (person) SizedBox(width: wide ? 44 : 50),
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
              if (emoji)
                Text(what, maxLines: 1, style: TextStyle(fontSize: wide ? 34 : 38, height: 1.15))
              else
                Text(
                  what.isEmpty ? who : what,
                  maxLines: wide ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: t(wide ? 20 : 19, _white, weight: FontWeight.w600, height: wide ? 24 : 22),
                ),
            ],
          ),
          // La cara de quien te escribe, arriba a la derecha.
          if (person)
            Positioned(
              right: -4,
              top: -4,
              child: _PopIn(
                child: Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(color: Color(0x40FFFFFF), shape: BoxShape.circle),
                  child: PersonAvatar(name: who, photo: link.image(f.m['photo'] as String?), size: wide ? 40 : 46),
                ),
              ),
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
            _PopIn(
              key: ValueKey(a.s('app')),
              child: _AppIcon(link: link, p: p, note: a, size: wide ? 26 : 28, count: count[a.s('app')] ?? 0),
            ),
          ],
        ],
      );
      Widget preview(double big) => latest == null
          ? Text('Todo al día', style: t(15, _dim, weight: FontWeight.w600))
          : _Swap(
              id: latest.i('id'),
              child: Row(
                children: [
                  if (fromPerson(latest, latest.s('app')))
                    PersonAvatar(
                      name: latest.s('title'),
                      photo: link.image(latest.m['photo'] as String?),
                      app: latest.s('app'),
                      appIcon: link.image(latest.m['icon'] as String?),
                      appTint: appColor(latest.s('app'), p),
                      ring: _tile,
                      size: big + 4,
                    )
                  else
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
              ),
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
      onLong: onLong,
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
            // La burbuja salta cuando cambia el número.
            child: _PopIn(
              key: ValueKey(count),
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
