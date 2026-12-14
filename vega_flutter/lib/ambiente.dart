// El inicio «Ambiente»: Vega es la luz de la habitación.
//
//   ┌──────────────────────┬──────────────────────────────┐
//   │                      │ Domingo 13 de diciembre      │  todo negro salvo Vega; las tarjetas reciben su luz
//   │       ( Pompa )      │ 22:15        ← los números    │  en el filo que mira hacia ella, del color de su ánimo
//   │                      │                 ruedan       │
//   │   lo que dice Vega   │ ┌ pila de tarjetas ──────┐ • │  música, juego, temporizador, el PC, avisos, fichas:
//   │                      │ └────────────────────────┘ ○ │  se pasan deslizando en vertical
//   │                      │ 📅 Mañana 9:00 · Entrega …    │  lo siguiente que tienes
//   └──────────────────────┴──────────────────────────────┘
//
// La pompa no está dentro de esta pantalla: vive en una capa encima de todo (`PompaStage`, en el `builder` de la app).
// Así puede salir volando a la isla negra de arriba cuando llega un aviso o cuando se abre otra pantalla, y seguir viva
// allí (con la cuenta atrás o la música al lado). En el inicio se coloca en el hueco que le deja esta pantalla.
// Te mira cuando tocas la pantalla, se puede arrastrar (se estira y vuelve con un rebote) y tiembla si la tocas.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'face.dart';
import 'home.dart';
import 'ios.dart';
import 'link.dart';
import 'paginas.dart' show AppBadge, appColor;
import 'pompa.dart';

/// Lo que la pantalla de inicio y la capa de la pompa se cuentan.
class AmbienteStage {
  /// Si el inicio es «Ambiente» (si no, la pompa de la capa no sale: el panel tiene su propia cara).
  bool on = false;

  /// Cuántas pantallas hay encima del inicio (entonces la pompa vive en la isla).
  int covers = 0;

  /// El hueco de la pompa en el inicio, en coordenadas de la pantalla.
  Rect? slot;

  /// Dónde está la pompa ahora (para el filo de luz de las tarjetas) y de qué color es su luz.
  final light = ValueNotifier<Offset?>(null);

  /// Mientras la isla cuenta un aviso (el inicio se atenúa detrás).
  final noting = ValueNotifier<bool>(false);
  final color = ValueNotifier<Color>(const Color(0xFF64B4FF));

  /// Despierta la capa de la pompa (su reloj se para cuando está quieta): cambió el hueco o hay algo encima.
  VoidCallback? wake;
  void poke() => wake?.call();
}

final stage = AmbienteStage();

/// La curva de los muelles de Apple: rápida al principio, sin apenas rebote al final.
class _Spring extends Curve {
  const _Spring();
  @override
  double transformInternal(double t) {
    const z = .82, w = 2 * math.pi / .56;
    final wd = w * math.sqrt(1 - z * z), x = t * .62;
    return 1 - math.exp(-z * w * x) * (math.cos(wd * x) + z * w / wd * math.sin(wd * x));
  }
}

const spring = _Spring();

// ───────────────────────── el inicio ─────────────────────────

class Ambiente extends StatefulWidget {
  const Ambiente({super.key, required this.link});
  final Link link;

  @override
  State<Ambiente> createState() => _AmbienteState();
}

class _AmbienteState extends State<Ambiente> {
  late final PageController stack;
  int page = 0;
  bool dock = false;
  Timer? hide;
  String lastNow = '';
  final slotKey = GlobalKey();

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    stage.on = true;
    link.addListener(_follow);
    lastNow = link.state.s('now');
    page = link.state.i('standbyPage');
    stack = PageController(initialPage: page);
    dock = link.state.s('pendingId').isNotEmpty;
  }

  @override
  void dispose() {
    stage.on = false;
    stage.slot = null;
    link.removeListener(_follow);
    hide?.cancel();
    stack.dispose();
    super.dispose();
  }

  /// Si empieza la música o un juego, la pila se va sola a esa tarjeta; mientras se confirma algo, el dock se ve.
  void _follow() {
    final now = link.state.s('now');
    if (now != lastNow) {
      lastNow = now;
      if ((now == 'music' || now == 'game') && stack.hasClients && page != 0) {
        stack.animateToPage(0, duration: const Duration(milliseconds: 600), curve: spring);
      }
    }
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

  /// Dice a la capa de la pompa dónde está su hueco (después de pintar, cuando ya se sabe).
  void _measure(Duration _) {
    final box = slotKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final slot = box.localToGlobal(Offset.zero) & box.size;
    if (slot != stage.slot) {
      stage.slot = slot;
      stage.poke();
    }
  }

  @override
  Widget build(BuildContext context) {
    const p = Ios.dark;
    final s = link.state;
    final inset = s.safe(context);
    final rail = s.d('railInset');
    final mood = s.s('mood');
    final confirming = s.b('confirming');
    final sleep = mood == 'SLEEP';
    final light = pompaLight(mood, confirming: confirming);
    SchedulerBinding.instance.addPostFrameCallback(_measure);
    final cards = _cards(s);
    if (page >= cards.length) page = math.max(0, cards.length - 1);
    final asleep = s.o('sleep');
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // Dormida a mano, cualquier toque la despierta.
      onTap: asleep?.b('manual') ?? false ? () => link.act('wake') : null,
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
              padding: EdgeInsets.fromLTRB(inset.left + 8, inset.top + 16, inset.right + 12 + rail, inset.bottom + 20),
              child: LayoutBuilder(
                builder: (context, box) {
                  final h = box.maxHeight, w = box.maxWidth;
                  // Las piezas, iguales en horizontal (en la mesilla) y en vertical (en la mano, fuera de casa).
                  Widget halo(double cx, double cy, double slot) => Positioned(
                    left: cx - slot * .85,
                    top: cy - slot * .85,
                    width: slot * 1.7,
                    height: slot * 1.7,
                    child: IgnorePointer(
                      child: TweenAnimationBuilder<Color?>(
                        tween: ColorTween(end: light),
                        duration: const Duration(milliseconds: 900),
                        builder: (_, c, _) => AnimatedOpacity(
                          duration: const Duration(milliseconds: 900),
                          opacity: sleep ? .35 : 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                colors: [c!.withValues(alpha: .24), c.withValues(alpha: .07), c.withValues(alpha: 0)],
                                stops: const [0, .38, 1],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                  // El hueco de la pompa (la pompa la pone la capa de encima).
                  Widget hole(double cx, double cy, double slot) => Positioned(
                    left: cx - slot / 2,
                    top: cy - slot / 2,
                    width: slot,
                    height: slot,
                    child: SizedBox(key: slotKey),
                  );
                  Widget dimmed(Widget child) => ValueListenableBuilder<bool>(
                    valueListenable: stage.noting,
                    builder: (_, n, child) =>
                        AnimatedOpacity(duration: const Duration(milliseconds: 350), opacity: n ? .25 : 1, child: child),
                    child: child,
                  );
                  Widget clock(double height, Alignment align) => SizedBox(
                    height: height,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: align,
                      child: RollingClock(text: s.s('clock'), size: 120, color: sleep ? const Color(0x99FF3B30) : const Color(0xFFFFFFFF)),
                    ),
                  );
                  Widget deck() => Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 900),
                        opacity: asleep == null ? 0 : 1,
                        child: asleep == null ? const SizedBox() : _Asleep(link: link, info: asleep),
                      ),
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 600),
                        opacity: sleep ? 0 : 1,
                        child: IgnorePointer(
                          ignoring: sleep,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: ClipRSuperellipse(
                                  borderRadius: BorderRadius.circular(30),
                                  child: PageView(
                                    controller: stack,
                                    scrollDirection: Axis.vertical,
                                    physics: const BouncingScrollPhysics(),
                                    onPageChanged: (i) {
                                      HapticFeedback.selectionClick();
                                      setState(() => page = i);
                                    },
                                    children: [for (final c in cards) _card(c, p)],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (var i = 0; i < cards.length; i++)
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 400),
                                      curve: spring,
                                      margin: const EdgeInsets.symmetric(vertical: 2.5),
                                      width: 5,
                                      height: i == page ? 14 : 5,
                                      decoration: BoxDecoration(
                                        color: i == page ? const Color(0xFFFFFFFF) : const Color(0xFF48484A),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );

                  if (h > w) {
                    // En vertical, como la pantalla de bloqueo: la fecha y la hora arriba, Vega en medio con lo que dice,
                    // y abajo las tarjetas y lo próximo.
                    final slot = math.min(w * .74, h * .33) * (dock ? .62 : 1);
                    final cy = h * (dock ? .31 : .39);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        halo(w / 2, cy, slot),
                        hole(w / 2, cy, slot),
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: dimmed(
                            Column(
                              children: [
                                _Date(link: link, p: p, sleep: sleep),
                                clock(h * .14, Alignment.center),
                              ],
                            ),
                          ),
                        ),
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 500),
                          curve: spring,
                          left: 12,
                          right: 12,
                          top: cy + slot * .5 + 4,
                          child: _Caption(link: link, p: p, short: dock),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 26,
                          height: h * .26,
                          child: dimmed(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [Expanded(child: deck())],
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  final side = math.min(h * 1.04, w * .46);
                  // Con el dock fuera, la pompa sube y se encoge un poco para dejar sitio a lo que dice.
                  final slot = math.min(side, h * .98) * (dock ? .74 : 1);
                  final cy = h * (dock ? .36 : .41);
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // La luz de Vega en la habitación: un halo muy suave detrás de ella.
                      halo(side / 2, cy, slot),
                      hole(side / 2, cy, slot),
                      // Debajo, lo que dice (o lo que está haciendo).
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 500),
                        curve: spring,
                        left: 8,
                        width: side - 16,
                        top: cy + slot * .34,
                        child: _Caption(link: link, p: p, short: dock),
                      ),
                      Positioned(
                        left: side + 4,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: dimmed(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Date(link: link, p: p, sleep: sleep),
                              clock(h * .34, Alignment.centerLeft),
                              SizedBox(height: h * .02),
                              Expanded(child: deck()),
                              SizedBox(height: h * .05),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            // La raya de abajo: tocarla o deslizar hacia arriba saca el dock.
            Positioned(
              left: 0,
              right: rail,
              bottom: inset.bottom,
              height: 22,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _show,
                child: Center(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: dock ? 0 : 1,
                    child: Container(
                      width: 134,
                      height: 5,
                      decoration: BoxDecoration(color: const Color(0x80FFFFFF), borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 600),
              curve: dock ? spring : Curves.easeInCubic,
              left: 0,
              right: rail,
              bottom: dock ? inset.bottom + 12 : -320,
              child: Center(
                child: StandByDock(link: link, p: p, onUse: _show),
              ),
            ),
            IgnorePointer(child: SiriEdge(mood: mood)),
          ],
        ),
      ),
    );
  }

  /// Las tarjetas de la pila: primero lo que pasa ahora; luego el temporizador, el PC, los avisos y las fichas.
  List<String> _cards(J s) => [
    if (s.s('now') == 'music') 'music',
    if (s.s('now') == 'game') 'game',
    if (s.s('timer').isNotEmpty) 'timer',
    if (s.o('pc') != null) 'pc',
    'notes',
    if (s.list('fichas').isNotEmpty) 'fichas',
  ];

  Widget _card(String k, Ios p) => switch (k) {
    'music' => _MusicCard(link: link, p: p),
    'game' => _GameCard(link: link, p: p),
    'timer' => _TimerCard(link: link, p: p),
    'pc' => _PcCard(link: link, p: p),
    'fichas' => _FichasCard(link: link, p: p),
    _ => _NotesCard(link: link, p: p),
  };
}

class _Date extends StatelessWidget {
  const _Date({required this.link, required this.p, required this.sleep});
  final Link link;
  final Ios p;
  final bool sleep;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final status = s.s('link');
    final date = s.s('date');
    // «Domingo 13 dic»: el día en rojo (como en el calendario) y lo demás en gris.
    final sp = date.indexOf(' ');
    final red = sleep ? const Color(0x80FF3B30) : p.red;
    final gray = sleep ? const Color(0x80FF3B30) : p.label2;
    if (status.isNotEmpty) return Text(status, maxLines: 1, style: t(18, p.yellow, weight: FontWeight.w600));
    // Lo próximo va en la misma línea, como el widget de una línea de la pantalla de bloqueo del iPhone:
    // «Lunes 14 dic  📅 7:59 Examen…». Dormida no se ve (solo la fecha, en rojo).
    final next = sleep ? null : nextUp(s);
    final style = t(18, gray, weight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.only(left: 3),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: next == null ? null : () => next.moodle ? link.act('ficha', 'moodle') : link.act('notes'),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: sp < 0 ? date : date.substring(0, sp),
                style: t(18, red, weight: FontWeight.w600),
              ),
              if (sp >= 0) TextSpan(text: date.substring(sp), style: style),
              if (next != null) ...[
                const TextSpan(text: '  '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(CupertinoIcons.calendar, size: 16, color: gray),
                ),
                TextSpan(
                  text: ' ${next.when} ',
                  style: t(16, gray, weight: FontWeight.w600),
                ),
                TextSpan(
                  text: next.what,
                  style: t(16, p.label, weight: FontWeight.w600),
                ),
              ],
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// Lo próximo (un recordatorio o la entrega de Moodle más cercana): cuándo, en corto y sin segundos que corren, y qué.
({String when, String what, bool moodle})? nextUp(J s, [DateTime? now]) {
  final up = s.list('upcoming').where((u) => u.s('kind') != 'timer' && u.s('text').isNotEmpty).toList();
  if (up.isNotEmpty) {
    final u = up.first;
    final left = u.m['leftS'] is num ? (u.m['leftS'] as num).toInt() : null;
    return (
      when: left == null ? 'en ${u.s('left')}' : whenText(left, now ?? DateTime.now()),
      what: cleanReminder(u.s('text')),
      moodle: false,
    );
  }
  final tasks = s.list('tasks');
  if (tasks.isNotEmpty) return (when: tasks.first.s('left'), what: tasks.first.s('title'), moodle: true);
  return null;
}

/// «en 25 min», «7:59», «mañana 7:59», «vie 7:59»: como lo diría el calendario, no una cuenta atrás.
String whenText(int leftS, DateTime now) {
  if (leftS < 60) return 'ahora';
  final min = (leftS + 59) ~/ 60;
  if (min < 60) return 'en $min min';
  final due = now.add(Duration(seconds: leftS));
  final hm = '${due.hour}:${due.minute.toString().padLeft(2, '0')}';
  final days = DateTime(due.year, due.month, due.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days == 0) return hm;
  if (days == 1) return 'mañana $hm';
  const week = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
  return '${week[due.weekday - 1]} $hm';
}

/// «tu entrega «Examen…» vence…» → «Examen…»; lo demás, con mayúscula.
String cleanReminder(String text) {
  final m = RegExp('«(.+?)»').firstMatch(text);
  final x = m?.group(1) ?? text;
  return x.isEmpty ? x : '${x[0].toUpperCase()}${x.substring(1)}';
}

/// Debajo de la pompa: lo que dice, o lo que está haciendo (te escucha, piensa, confirma…).
class _Caption extends StatelessWidget {
  const _Caption({required this.link, required this.p, this.short = false});
  final Link link;
  final Ios p;

  /// Con el dock fuera: una sola línea (encima del dock).
  final bool short;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final mood = s.s('mood');
    final reply = s.o('reply') ?? const J({});
    final confirming = s.b('confirming');
    final (String label, Color color) = confirming
        ? ('Confirma · ${s.i('secondsLeft')} s', p.red)
        : switch (mood) {
            'LISTEN' => (s.s('moodLabel'), p.orange),
            'THINK' => (s.s('moodLabel'), p.purple),
            'SLEEP' => ('', p.label2),
            _ => (
              reply.s('line').isEmpty
                  ? s.s('moodLabel')
                  : reply.s('who').isEmpty
                  ? s.s('assistant')
                  : reply.s('who'),
              p.label2,
            ),
          };
    final line = mood == 'SLEEP' || mood == 'THINK' ? '' : reply.s('line');
    return GestureDetector(
      onTap: () => link.act('chat'),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: Column(
          key: ValueKey('$label|$line'),
          children: [
            if (label.isNotEmpty)
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t(13, color, weight: FontWeight.w600),
              ),
            if (line.isNotEmpty)
              Text(
                line,
                maxLines: short ? 1 : 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: t(15, reply.b('bad') ? p.red : p.label, weight: FontWeight.w600, height: 20),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lo siguiente que tienes: lo próximo del PC (recordatorios, calendario) o la entrega de Moodle más cercana.
/// Dormida (con el PC apagado o a mano): en lugar de las tarjetas, por qué duerme, lo próximo, «Encender PC» si se puede y
/// la batería. Todo en rojo tenue, como el modo noche de StandBy: no deslumbra en la mesilla.
class _Asleep extends StatelessWidget {
  const _Asleep({required this.link, required this.info});
  final Link link;
  final J info;

  static const _red = Color(0xCCFF453A);
  static const _dim = Color(0x80FF453A);

  @override
  Widget build(BuildContext context) {
    final next = info.s('next');
    final battery = info.i('battery');
    final note = info.s('wakeNote');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(info.s('message'), maxLines: 2, style: t(17, _red, weight: FontWeight.w500)),
        if (next.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(CupertinoIcons.alarm, size: 17, color: _dim),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  next,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t(16, _red, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
        if (info.b('canWakePc')) ...[
          const SizedBox(height: 14),
          Press(
            onTap: () => link.act('wakePc'),
            child: Container(
              height: 46,
              padding: const EdgeInsets.fromLTRB(8, 0, 18, 0),
              decoration: const ShapeDecoration(color: Color(0x26FF453A), shape: StadiumBorder()),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Color(0x33FF453A), shape: BoxShape.circle),
                    child: const Icon(CupertinoIcons.power, size: 17, color: _red),
                  ),
                  const SizedBox(width: 10),
                  Text('Encender PC', style: t(16, _red, weight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          if (note.isNotEmpty) ...[const SizedBox(height: 6), Text(note, maxLines: 2, style: t(13, _dim))],
        ],
        if (battery >= 0) ...[
          const SizedBox(height: 10),
          Text('Teléfono $battery %${info.b('charging') ? ' · cargando' : ''}', style: t(13, _dim)),
        ],
      ],
    );
  }
}

// ───────────────────────── el reloj que rueda ─────────────────────────

/// La hora en grande; al cambiar un número, rueda hasta el nuevo (como un contador de iOS).
class RollingClock extends StatelessWidget {
  const RollingClock({super.key, required this.text, required this.size, required this.color});
  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = t(
      size,
      color,
      weight: FontWeight.w700,
      height: size,
    ).copyWith(letterSpacing: -size * .055, fontFeatures: const [ui.FontFeature.tabularFigures()]);
    // Todas las cifras miden lo mismo (cifras tabulares): se mide una y cada columna de cifras tiene ese ancho.
    final tp = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final ch in text.split(''))
          if (int.tryParse(ch) case final d?) _Digit(d: d, style: style, w: w, h: size) else Text(ch, style: style),
      ],
    );
  }
}

class _Digit extends StatelessWidget {
  const _Digit({required this.d, required this.style, required this.w, required this.h});
  final int d;
  final TextStyle style;
  final double w, h;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: w,
    height: h,
    child: ClipRect(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: d.toDouble()),
        duration: const Duration(milliseconds: 700),
        curve: spring,
        builder: (_, v, child) => OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: w,
          maxWidth: w,
          minHeight: h * 10,
          maxHeight: h * 10,
          child: Transform.translate(offset: Offset(0, -v * h), child: child),
        ),
        child: Column(
          children: [
            for (var i = 0; i < 10; i++)
              SizedBox(
                height: h,
                child: Center(
                  child: Text('$i', style: style, softWrap: false, overflow: TextOverflow.visible),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

// ───────────────────────── tarjetas con la luz de Vega ─────────────────────────

/// Una tarjeta lisa (gris casi negro) que recibe la luz de Vega: un filo del color de su ánimo por el lado que mira a la
/// pompa, y un poco de luz dentro. Si la pompa se mueve, la luz la sigue.
class LitCard extends StatefulWidget {
  const LitCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.fromLTRB(14, 12, 18, 12), this.radius = 30});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;

  @override
  State<LitCard> createState() => _LitCardState();
}

class _LitCardState extends State<LitCard> {
  Offset? local() {
    final g = stage.light.value;
    final box = context.findRenderObject() as RenderBox?;
    if (g == null || box == null || !box.attached || !box.hasSize) return null;
    return box.globalToLocal(g);
  }

  @override
  Widget build(BuildContext context) => Press(
    onTap: widget.onTap,
    scale: .97,
    child: CustomPaint(
      painter: _Rim(local, widget.radius),
      child: Padding(padding: widget.padding, child: widget.child),
    ),
  );
}

class _Rim extends CustomPainter {
  _Rim(this.local, this.radius) : super(repaint: Listenable.merge([stage.light, stage.color]));
  final Offset? Function() local;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = squircle(radius).getOuterPath(rect);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1E1E21), Color(0xFF19191B)],
        ).createShader(rect),
    );
    final at = local();
    if (at == null) return;
    final c = stage.color.value;
    // Luz dentro, muy suave…
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [c.withValues(alpha: .15), c.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: at, radius: 420)),
    );
    // …y el filo, fuerte por el lado de Vega y apagándose hacia el otro.
    canvas.drawPath(
      squircle(radius).getOuterPath(rect.deflate(.6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = RadialGradient(
          colors: [c, c.withValues(alpha: .35), const Color(0x0FFFFFFF)],
          stops: const [0, .45, .75],
        ).createShader(Rect.fromCircle(center: at, radius: 420)),
    );
  }

  @override
  bool shouldRepaint(_Rim old) => old.radius != radius;
}

/// La etiqueta de arriba de una tarjeta: un icono y una palabra en su color.
Widget _tag(IconData icon, String text, Color c) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(icon, size: 13, color: c),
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

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  static const color = Color(0xFF2C2C2E), ink = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    scale: .88,
    child: Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(icon, size: 20, color: ink),
    ),
  );
}

class _MusicCard extends StatelessWidget {
  const _MusicCard({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final m = link.state.o('media') ?? const J({});
    final pos = m.d('pos'), dur = m.d('dur');
    final playing = m.b('playing');
    final accent = Color(m.i('accent') == 0 ? 0xFFFF2D55 : m.i('accent'));
    return LitCard(
      onTap: () => link.act('music'),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Cover(image: link.image(m.m['art'] as String?), accent: accent, icon: 'note', size: math.min(box.maxHeight, 92)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tag(CupertinoIcons.music_note, 'En el PC', p.pink),
                  Text(
                    m.s('title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t(18, p.label, weight: FontWeight.w600),
                  ),
                  Text(m.s('artist'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(15, p.label2)),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: dur > 0 ? (pos / dur).clamp(0, 1) : 0),
                    duration: Duration(milliseconds: playing ? 1000 : 200),
                    builder: (_, f, _) => Bar(f: f, color: const Color(0xFFFFFFFF), track: const Color(0xFF3A3A3C)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _RoundButton(
              icon: playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
              onTap: () => link.act('media', 'play_pause'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final g = link.state.o('game') ?? const J({});
    final accent = Color(g.i('accent') == 0 ? 0xFF30D158 : g.i('accent'));
    final gpu = g.inull('gpu');
    final detail = [g.s('score'), g.s('session')].where((x) => x.isNotEmpty).join(' · ');
    return LitCard(
      onTap: () => link.act('game'),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Cover(image: link.image(g.m['art'] as String?), accent: accent, icon: 'gamepad', size: math.min(box.maxHeight, 92)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tag(CupertinoIcons.game_controller_solid, g.s('source').isEmpty ? 'Jugando' : g.s('source'), p.green),
                  Text(
                    g.s('name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t(18, p.label, weight: FontWeight.w600),
                  ),
                  Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(15, p.label2)),
                  if (gpu != null) ...[const SizedBox(height: 8), Bar(f: gpu / 100, color: p.green, track: const Color(0xFF3A3A3C))],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) => LitCard(
    child: Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: p.orange.withValues(alpha: .18), shape: BoxShape.circle),
          child: Icon(CupertinoIcons.timer, size: 32, color: p.orange),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _tag(CupertinoIcons.timer, 'Temporizador', p.orange),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  link.state.s('timer'),
                  style: t(
                    44,
                    p.label,
                    weight: FontWeight.w700,
                    height: 46,
                  ).copyWith(letterSpacing: -1.6, fontFeatures: const [ui.FontFeature.tabularFigures()]),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PcCard extends StatelessWidget {
  const _PcCard({required this.link, required this.p});
  final Link link;
  final Ios p;

  Color level(double f) => f >= 0.9
      ? p.red
      : f >= 0.75
      ? p.orange
      : p.green;

  Widget ring(double? f, String value, String label) => Expanded(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 46,
          height: 46,
          child: CustomPaint(painter: Ring(f ?? 0, f == null ? p.gray : level(f), const Color(0x1FFFFFFF), width: 6)),
        ),
        const SizedBox(height: 4),
        Text(value, maxLines: 1, style: t(15, p.label, weight: FontWeight.w600, height: 16)),
        Text(label, maxLines: 1, style: t(11, p.label2, height: 13)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pc = link.state.o('pc') ?? const J({});
    final load = pc.inull('load');
    final temp = pc.inull('temp');
    final ram = pc.dn('ram');
    final tf = temp == null ? null : ((temp - 30) / 60).clamp(0.0, 1.0);
    final calm = pc.b('calm') || (load ?? 0) < 75 && (temp ?? 0) < 78;
    return LitCard(
      onTap: () => link.act('mesa'),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _tag(CupertinoIcons.desktopcomputer, 'El PC', calm ? p.green : p.orange),
                Text(calm ? 'Va bien' : 'Va cargado', maxLines: 1, style: t(18, p.label, weight: FontWeight.w600)),
              ],
            ),
          ),
          ring(load == null ? null : load / 100, load == null ? '—' : '$load %', 'procesador'),
          ring(tf, temp == null ? '—' : '$temp°', 'gráfica'),
          ring(ram, ram == null ? '—' : '${(ram * 100).round()} %', 'memoria'),
        ],
      ),
    );
  }
}

class _NotesCard extends StatelessWidget {
  const _NotesCard({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final n = s.i('notes');
    final list = s.list('noteList');
    return LitCard(
      onTap: () => link.act('notes'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _tag(
            CupertinoIcons.bell_fill,
            n == 0
                ? 'Sin avisos'
                : n == 1
                ? '1 aviso'
                : '$n avisos',
            n == 0 ? p.label2 : p.red,
          ),
          const SizedBox(height: 4),
          if (list.isEmpty) Text('Todo al día', style: t(18, p.label, weight: FontWeight.w600)),
          for (final a in list.take(2))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  AppBadge(app: a.s('app'), image: link.image(a.m['icon'] as String?), color: appColor(a.s('app'), p), size: 22),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: a.s('app').isEmpty ? a.s('title') : a.s('app'),
                            style: t(16, p.label, weight: FontWeight.w600),
                          ),
                          TextSpan(text: ' · ${a.s('app').isEmpty ? a.s('body') : a.s('title')}', style: t(16, p.label2)),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

class _FichasCard extends StatelessWidget {
  const _FichasCard({required this.link, required this.p});
  final Link link;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final fichas = link.state.list('fichas').take(4).toList();
    return LitCard(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Row(
        children: [
          for (final f in fichas)
            Expanded(
              child: Press(
                onTap: () => link.act('ficha', f.s('key')),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: fichaColor(f.s('key'), p), shape: BoxShape.circle),
                      child: Center(child: Glyph(symbol(f.s('icon')), size: 17, color: const Color(0xFFFFFFFF), weight: .8)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      f.s('value'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(15, p.label, weight: FontWeight.w600, height: 17),
                    ),
                    Text(f.s('name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(11, p.label2, height: 13)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── la capa de la pompa (y la isla) ─────────────────────────

/// Un muelle de verdad (para la posición y el tamaño de la pompa).
class _Sp {
  _Sp(this.x) : t = x;
  double x, t, v = 0, k = 210, c = 25;
  void step(double dt) {
    final a = k * (t - x) - c * v;
    v += a * dt;
    x += v * dt;
  }

  bool get still => (t - x).abs() < .05 && v.abs() < .5;
}

/// Encima de todas las pantallas: la pompa (en su hueco del inicio, o en la isla) y la isla negra de arriba.
class PompaStage extends StatefulWidget {
  const PompaStage({super.key, required this.link});
  final Link link;

  @override
  State<PompaStage> createState() => _PompaStageState();
}

enum _Isle { none, pill, compact, open }

class _PompaStageState extends State<PompaStage> with SingleTickerProviderStateMixin {
  late final Ticker ticker;
  final pose = PompaPose();
  final x = _Sp(0), y = _Sp(0), size = _Sp(0);
  bool placed = false;
  Duration? last;
  double now = 0;

  /// Cuando todo está quieto el reloj se para (si no, Flutter dibujaría 60 cuadros por segundo para nada); lo despiertan un
  /// toque, un cambio de estado, el hueco o las pantallas de encima, o la próxima mirada suelta.
  Timer? glanceTimer;

  // mirada
  final lx = _Sp(0)
    ..k = 60
    ..c = 14;
  final ly = _Sp(0)
    ..k = 60
    ..c = 14;
  Offset? finger;
  double fingerAt = -10, glanceAt = 0;
  final rnd = math.Random(7);

  // arrastre
  Offset? grab;
  bool dragging = false;

  /// Si se está moviendo (volando a la isla, volviendo, arrastrada).
  bool moving = false;

  // la isla
  _Isle isle = _Isle.none;
  J? note;
  int shown = 0;
  Timer? noteTimer;
  bool noting = false;

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    ticker = createTicker(_tick)..start();
    stage.wake = _wake;
    link.addListener(_notes);
    // Si al abrir ya hay uno recién llegado, también se anuncia.
    WidgetsBinding.instance.addPostFrameCallback((_) => _notes());
  }

  @override
  void dispose() {
    link.removeListener(_notes);
    if (stage.wake == _wake) stage.wake = null;
    glanceTimer?.cancel();
    ticker.dispose();
    noteTimer?.cancel();
    super.dispose();
  }

  J? _fresh() {
    for (final n in link.state.list('noteList')) {
      if (n.b('fresh')) return n;
    }
    return null;
  }

  /// Llega un aviso nuevo: la pompa sube, se hace isla y lo cuenta unos segundos.
  void _notes() {
    final f = _fresh();
    if (f == null || f.i('id') == shown || !stage.on) return;
    shown = f.i('id');
    note = f;
    HapticFeedback.lightImpact();
    noteTimer?.cancel();
    stage.noting.value = true;
    setState(() {
      noting = true;
      isle = isle == _Isle.none ? _Isle.pill : _Isle.open;
    });
    noteTimer = Timer(const Duration(milliseconds: 330), () {
      if (!mounted) return;
      setState(() => isle = _Isle.open);
      noteTimer = Timer(const Duration(milliseconds: 4800), _endNote);
    });
  }

  void _endNote() {
    if (!mounted) return;
    stage.noting.value = false;
    setState(() {
      noting = false;
      isle = stage.covers > 0 ? _Isle.compact : _Isle.pill;
    });
    if (isle == _Isle.pill) {
      noteTimer = Timer(const Duration(milliseconds: 380), () {
        if (mounted && !noting && stage.covers == 0) setState(() => isle = _Isle.none);
      });
    }
  }

  /// La isla: centrada arriba (sin contar la barra de la derecha).
  Rect _isleRect(Size screen) {
    final s = link.state;
    final inset = s.safe(context);
    final cx = (screen.width - s.d('railInset')) / 2;
    // En vertical la isla abraza la cámara, arriba del todo (como la de verdad); en horizontal va bajo el borde.
    final portrait = screen.height > screen.width;
    final top = portrait ? 5.0 : inset.top + 9;
    final (double w, double h) = switch (isle) {
      _Isle.open => (math.min(470.0, screen.width - (portrait ? 16 : 60)), 74.0),
      _Isle.compact => (portrait ? 200.0 : 232.0, 36.0),
      _ => (36.0, 36.0),
    };
    return Rect.fromLTWH(cx - w / 2, top, w, h);
  }

  void _wake() {
    glanceTimer?.cancel();
    if (!ticker.isActive) {
      last = null;
      ticker.start();
    }
  }

  void _tick(Duration _) {
    final t = SchedulerBinding.instance.currentFrameTimeStamp;
    final dt = last == null ? 1 / 60 : math.min((t - last!).inMicroseconds / 1e6, .05);
    last = t;
    now += dt;
    if (!mounted) return;
    if (!stage.on) {
      // Con el panel (sin «Ambiente») la capa no hace nada: el reloj, parado.
      ticker.stop();
      return;
    }
    final screen = MediaQuery.sizeOf(context);
    // ¿Dónde tiene que estar la pompa?
    if (!noting && stage.covers > 0 && isle != _Isle.compact && stage.on) setState(() => isle = _Isle.compact);
    if (!noting && stage.covers == 0 && isle == _Isle.compact) {
      setState(() => isle = _Isle.pill);
      noteTimer = Timer(const Duration(milliseconds: 300), () {
        if (mounted && !noting && stage.covers == 0) setState(() => isle = _Isle.none);
      });
    }
    final slot = stage.slot;
    final r = _isleRect(screen);
    Offset? c;
    double? sz;
    switch (isle) {
      case _Isle.none:
        if (slot != null) {
          c = slot.center;
          sz = slot.width;
        }
      case _Isle.pill:
        c = r.center;
        sz = 62;
      case _Isle.compact:
        c = Offset(r.left + 19, r.center.dy);
        sz = 52;
      case _Isle.open:
        c = Offset(r.left + 38, r.center.dy);
        sz = 84;
    }
    if (c == null || sz == null) return;
    if (!dragging) {
      x.t = c.dx;
      y.t = c.dy;
    }
    size.t = sz;
    if (!placed) {
      x.x = x.t;
      y.x = y.t;
      size.x = size.t;
      placed = true;
      setState(() {});
    }
    final before = (x.x, y.x, size.x);
    x.step(dt);
    y.step(dt);
    size.step(dt);
    // Te mira: al dedo si acabas de tocar; si no, miradas sueltas de vez en cuando.
    final f = finger;
    if (f != null && now - fingerAt < 2) {
      lx.t = ((f.dx - x.x) / 300).clamp(-1, 1);
      ly.t = (-(f.dy - y.x) / 200).clamp(-1, 1);
    } else if (now > glanceAt) {
      glanceAt = now + 2.5 + rnd.nextDouble() * 3.5;
      final g = rnd.nextDouble() < .45;
      lx.t = g ? (rnd.nextDouble() * 2 - 1) * .7 : 0;
      ly.t = g ? (rnd.nextDouble() * 2 - 1) * .4 : 0;
    }
    lx.step(dt);
    ly.step(dt);
    pose.lookX = lx.x;
    pose.lookY = ly.x;
    // Arrastrada (o volviendo): se estira con la velocidad y se inclina hacia donde va.
    final sp = math.sqrt(x.v * x.v + y.v * y.v);
    pose.squash = isle == _Isle.none ? math.max(-.16, -sp * .00035) : 0;
    pose.tilt = isle == _Isle.none ? (x.v * -.0005).clamp(-.25, .25) : 0;
    // La luz de las tarjetas solo se mueve si la pompa se movió de verdad (medio píxel): si no, se repintarían todas en cada cuadro.
    final light = isle == _Isle.none ? Offset(x.x, y.x) : null;
    final was = stage.light.value;
    if (light == null || was == null || (light - was).distanceSquared > .25) stage.light.value = light;
    final nowMoving = dragging || !x.still || !y.still || !size.still || pose.squash < -.01;
    if (nowMoving != moving) setState(() => moving = nowMoving);
    if ((before.$1 - x.x).abs() > .05 || (before.$2 - y.x).abs() > .05 || (before.$3 - size.x).abs() > .05) setState(() {});
    // Todo quieto: se para el reloj hasta la próxima mirada (o hasta que algo la despierte).
    if (!nowMoving && lx.still && ly.still && now - fingerAt > 2.2) {
      ticker.stop();
      glanceTimer?.cancel();
      glanceTimer = Timer(Duration(milliseconds: math.max(50, ((glanceAt - now) * 1000).round())), _wake);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    // Algo cambió (el estado, la isla): que la pompa vaya a su sitio.
    _wake();
    if (!stage.on) return const SizedBox.shrink();
    if (!placed) return const SizedBox.shrink();
    final mood = s.s('mood');
    final confirming = s.b('confirming');
    stage.color.value = pompaLight(mood, confirming: confirming);
    final screen = MediaQuery.sizeOf(context);
    final r = _isleRect(screen);
    final home = isle == _Isle.none;
    final bubble = size.x * .62;
    return Opacity(
      opacity: (1 - s.d('fade')).clamp(0, 1),
      child: Stack(
        children: [
          // Para mirarte: ve los toques de toda la pantalla sin quitárselos a nadie.
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (e) {
                _wake();
                finger = e.position;
                fingerAt = now;
              },
              onPointerMove: (e) {
                _wake();
                finger = e.position;
                fingerAt = now;
              },
            ),
          ),
          // La isla.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 600),
            curve: spring,
            left: r.left,
            top: r.top,
            width: r.width,
            height: r.height,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: isle == _Isle.none ? 0 : 1,
              child: IgnorePointer(
                ignoring: isle == _Isle.none,
                child: GestureDetector(
                  onTap: () {
                    if (isle == _Isle.open) {
                      noteTimer?.cancel();
                      _endNote();
                      link.act('notes');
                    } else if (isle == _Isle.compact) {
                      // Tocar la isla con otra pantalla abierta vuelve al inicio.
                      if (s.b('sheet')) link.act('more', false);
                      if (s.s('page').isNotEmpty) link.act('close');
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 600),
                    curve: spring,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: const Color(0xFF000000),
                      borderRadius: BorderRadius.circular(r.height / 2),
                      border: Border.all(color: const Color(0x17FFFFFF)),
                      boxShadow: const [BoxShadow(color: Color(0xB3000000), blurRadius: 40, offset: Offset(0, 12))],
                    ),
                    child: _IsleContent(link: link, isle: isle, note: note),
                  ),
                ),
              ),
            ),
          ),
          // La pompa.
          Positioned(
            left: x.x - size.x / 2,
            top: y.x - size.x / 2,
            width: size.x,
            height: size.x,
            child: IgnorePointer(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 900),
                opacity: mood == 'SLEEP' ? .6 : 1,
                child: Pompa(
                  mood: mood,
                  confirming: confirming,
                  background: const Color(0xFF000000),
                  pose: pose,
                  // 60 cuadros mientras vuela o se arrastra; quieta (en su hueco o en la isla), 30.
                  fps: moving ? 60 : 30,
                  fallback: Face(
                    mood: mood,
                    ink: pompaLight(mood, confirming: confirming),
                    night: true,
                    hot: false,
                    low: false,
                    game: false,
                    outfit: 'NONE',
                    bob: false,
                    pulse: link.pulse,
                    glance: link.glance,
                  ),
                ),
              ),
            ),
          ),
          // En el inicio, la pompa se toca (tiembla) y se arrastra (y vuelve a su sitio con un rebote).
          if (home)
            Positioned(
              left: x.x - bubble / 2,
              top: y.x - bubble / 2,
              width: bubble,
              height: bubble,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  pose.pokes++;
                  link.act('face');
                },
                onPanStart: (d) {
                  HapticFeedback.selectionClick();
                  dragging = true;
                  grab = d.globalPosition - Offset(x.x, y.x);
                  x.k = y.k = 900;
                  x.c = y.c = 50;
                },
                onPanUpdate: (d) {
                  final g = grab ?? Offset.zero;
                  x.t = d.globalPosition.dx - g.dx;
                  y.t = d.globalPosition.dy - g.dy;
                },
                onPanEnd: (_) {
                  dragging = false;
                  grab = null;
                  // Suelta: vuelve con un rebote y tiembla.
                  x.k = y.k = 210;
                  x.c = y.c = 14;
                  pose.pokes++;
                  HapticFeedback.mediumImpact();
                  Timer(const Duration(milliseconds: 900), () => x.c = y.c = 25);
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Lo que se ve dentro de la isla: el aviso (abierta) o lo que pasa en vivo (pequeña, con otra pantalla abierta).
class _IsleContent extends StatelessWidget {
  const _IsleContent({required this.link, required this.isle, required this.note});
  final Link link;
  final _Isle isle;
  final J? note;

  @override
  Widget build(BuildContext context) {
    const p = Ios.dark;
    final s = link.state;
    if (isle == _Isle.open && note != null) {
      final n = note!;
      return Padding(
        padding: const EdgeInsets.fromLTRB(76, 0, 22, 0),
        child: Row(
          children: [
            AppBadge(app: n.s('app'), image: link.image(n.m['icon'] as String?), color: appColor(n.s('app'), p), size: 34),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.s('app').isEmpty ? n.s('title') : n.s('app'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t(15, p.label, weight: FontWeight.w600),
                  ),
                  Text(
                    n.s('app').isEmpty ? n.s('body') : n.s('title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t(15, p.label2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text('ahora', style: t(13, p.label3)),
          ],
        ),
      );
    }
    if (isle == _Isle.compact) {
      final timer = s.s('timer');
      final Widget live = timer.isNotEmpty
          ? Text(
              timer,
              style: t(16, p.orange, weight: FontWeight.w600).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]),
            )
          : s.s('now') == 'music'
          ? _Eq(color: p.pink, on: (s.o('media') ?? const J({})).b('playing'))
          : s.s('now') == 'game'
          ? Icon(CupertinoIcons.game_controller_solid, size: 18, color: p.green)
          : const SizedBox.shrink();
      return Align(
        alignment: Alignment.centerRight,
        child: Padding(padding: const EdgeInsets.only(right: 16), child: live),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Unas barritas que bailan (la música que suena), como en la isla del iPhone.
class _Eq extends StatefulWidget {
  const _Eq({required this.color, required this.on});
  final Color color;
  final bool on;

  @override
  State<_Eq> createState() => _EqState();
}

class _EqState extends State<_Eq> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (_, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final ph in const [0.0, .2, .45, .1])
          Container(
            width: 3,
            height: widget.on ? 5 + 13 * (.5 + .5 * math.sin((c.value + ph) * 2 * math.pi)) : 4,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(2)),
          ),
      ],
    ),
  );
}

// ───────────────────────── el dock ─────────────────────────

class StandByDock extends StatelessWidget {
  const StandByDock({super.key, required this.link, required this.p, required this.onUse});
  final Link link;
  final Ios p;

  /// Cada toque vuelve a contar los segundos para esconderlo.
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final cam = s.o('camera') ?? const J({});
    final pending = s.s('pendingId');
    final mic = CircleButton(
      icon: 'mic',
      on: s.b('mic'),
      color: p.orange,
      onTap: () => link.act('mic'),
      label: s.b('mic') ? 'Apagar micrófono' : 'Encender micrófono',
    );
    final camera = cam.b('available')
        ? CircleButton(
            icon: 'camera',
            on: cam.b('on'),
            color: p.green,
            onTap: () => link.act('camera'),
            label: cam.b('on') ? 'Apagar cámara' : 'Encender cámara',
          )
        : null;
    // Un toque basta: el dock ya está escondido (hay que sacarlo a propósito), no hace falta mantener pulsado.
    // Antes era un GestureDetector sobre un botón con IgnorePointer, y nunca le llegaba el dedo.
    final sleep = CircleButton(
      icon: 'sleep',
      on: false,
      color: const Color(0xFF8E8E93),
      onTap: () {
        HapticFeedback.mediumImpact();
        link.act('sleep');
      },
      label: 'Dormir',
    );
    final quick = [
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
    ];
    final apps = [
      HomeIcon(p: p, label: 'Avisos', icon: 'bell', color: p.red, size: 52, onTap: () => link.act('notes')),
      HomeIcon(p: p, label: 'Mesa', icon: 'sliders', color: p.indigo, size: 52, onTap: () => link.act('mesa')),
      HomeIcon(p: p, label: 'Ajustes', icon: 'gear', color: const Color(0xFF8E8E93), size: 52, onTap: () => link.act('more', true)),
    ];
    final size = MediaQuery.sizeOf(context);
    final portrait = size.height > size.width;
    return Container(
      width: portrait ? size.width - 24 : null,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: portrait ? 14 : 10),
      decoration: ShapeDecoration(
        color: const Color(0xF02C2C2E),
        shape: squircle(34),
        shadows: const [BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 10))],
      ),
      // En vertical no cabe en una fila: arriba los controles y las apps; debajo, los botones del PC.
      child: portrait
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [mic, ?camera, sleep, ...apps]),
                if (quick.isNotEmpty) ...[
                  Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 6), color: const Color(0xFF48484A)),
                  Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: quick),
                ],
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                mic,
                const SizedBox(width: 8),
                if (camera != null) ...[camera, const SizedBox(width: 8)],
                sleep,
                Container(width: 1, height: 40, margin: const EdgeInsets.symmetric(horizontal: 10), color: const Color(0xFF48484A)),
                ...quick,
                Container(width: 1, height: 40, margin: const EdgeInsets.symmetric(horizontal: 6), color: const Color(0xFF48484A)),
                ...apps,
              ],
            ),
    );
  }
}
