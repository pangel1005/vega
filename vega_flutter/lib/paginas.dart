// Las pantallas que se abren desde el inicio «Ambiente» (Avisos, Música, Juego, Mesa y la conversación), con su estilo:
// negro, tarjetas lisas casi negras y los colores del sistema. Nada de cristal: mientras la Pompa se mueve en la isla, el
// cristal se recalcula en cada cuadro y el Redmi no llega (medido: Gastos con cristal iba a 30 cuadros por segundo).
//
// Las abre y cierra Kotlin (`page` en el estado); `main.dart` las mete con la transición de iOS.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import 'ambiente.dart' show spring;
import 'ios.dart';
import 'link.dart';
import 'page.dart';

const _card = Color(0xFF151517);
const _card2 = Color(0xFF2C2C2E);

/// Un bloque de las pantallas, como los del inicio «Bento»: casi negro, borde fino y esquinas continuas. Con `tint`, arriba
/// a la izquierda lleva un poco de ese color.
class Tile extends StatelessWidget {
  const Tile({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.radius = 22, this.color = _card, this.tint});
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color color;
  final Color? tint;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: ShapeDecoration(
      color: tint == null ? color : null,
      gradient: tint == null
          ? null
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(tint, color, .72)!, color],
              stops: const [0, .6],
            ),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: color == _card && tint == null ? const Color(0xFF232326) : const Color(0x00000000)),
      ),
    ),
    child: child,
  );
}

/// El título de un bloque, como en el inicio «Bento»: un símbolo (si lo hay) y unas palabras en su color.
Widget caps(String text, Ios p, {Color? color, IconData? icon}) => blockLabel(icon, text, color ?? p.label2);

/// Una cápsula que se toca (un botón de texto de iOS).
class Pill extends StatelessWidget {
  const Pill({super.key, required this.text, required this.onTap, this.color = _card2, this.ink, this.icon, this.height = 40});
  final String text;
  final VoidCallback? onTap;
  final Color color;
  final Color? ink;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? const Color(0x4DEBEBF5) : ink ?? const Color(0xFFFFFFFF);
    return Press(
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 16, color: c), const SizedBox(width: 7)],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t(15, c, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lo de arriba de las pantallas a pantalla completa (Música, Juego): atrás y una etiqueta pequeña con un punto de color.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.p, required this.label, required this.dot, this.trailing});
  final Ios p;
  final String label;
  final Color dot;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          RoundIcon(p: p, icon: CupertinoIcons.chevron_back, iconSize: 20, onTap: () => Navigator.of(context).maybePop(), label: 'Atrás'),
          const SizedBox(width: 14),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tall(context) ? box.maxWidth - 130 : (box.maxWidth / 2 - 210).clamp(100, 2000)),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t(15, p.label2, weight: FontWeight.w600),
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    ),
  );
}

/// El marco de las pantallas a pantalla completa: negro (o el fondo que se le dé), márgenes seguros y la barra de arriba.
Widget _frame(BuildContext context, Link link, {required Widget top, required Widget body, Widget? background}) {
  final s = link.state;
  final inset = s.safe(context);
  return ColoredBox(
    color: const Color(0xFF000000),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ?background,
        Padding(
          padding: EdgeInsets.fromLTRB(inset.left + 16, inset.top + 10, inset.right + 16 + s.d('railInset'), inset.bottom + 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              top,
              const SizedBox(height: 10),
              Expanded(child: body),
            ],
          ),
        ),
      ],
    ),
  );
}

/// La imagen si llegó; si no, lo de repuesto.
Widget _img(ImageProvider? img, Widget Function(ImageProvider img) build, Widget fallback) => img == null ? fallback : build(img);

Color _accent(J o, Color fallback) => o.i('accent') == 0 ? fallback : Color(o.i('accent'));

// ───────────────────────── Avisos ─────────────────────────

/// Un color por app (el mismo siempre), para su icono cuando el PC no mandó el suyo.
Color appColor(String app, Ios p) {
  final a = app.toLowerCase();
  if (a.contains('whatsapp')) return const Color(0xFF25D366);
  if (a.contains('discord')) return const Color(0xFF5865F2);
  if (a.contains('gmail') || a.contains('correo') || a.contains('outlook')) return const Color(0xFFEA4335);
  if (a.contains('telegram')) return const Color(0xFF29A9EB);
  if (a.contains('steam')) return const Color(0xFF66C0F4);
  if (a.contains('nvidia') || a.contains('geforce')) return const Color(0xFF76B900);
  final colors = [p.orange, p.purple, p.teal, p.pink, p.indigo];
  return colors[app.codeUnits.fold<int>(0, (h, c) => (h * 31 + c) & 0xFFFFFF) % colors.length];
}

/// El icono de una app: el del PC si llegó; si no, su inicial sobre su color.
class AppBadge extends StatelessWidget {
  const AppBadge({super.key, required this.app, required this.image, required this.color, this.size = 26});
  final String app;
  final ImageProvider? image;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    decoration: ShapeDecoration(color: image == null ? color : const Color(0x00000000), shape: squircle(size * .26)),
    child: image != null
        ? Image(image: image!, fit: BoxFit.cover)
        : Center(
            child: Text(
              app.isEmpty ? '?' : app.substring(0, 1).toUpperCase(),
              style: t(size * .5, const Color(0xFFFFFFFF), weight: FontWeight.w700),
            ),
          ),
  );
}

/// Apps de mensajes: sus avisos son de una persona (el título es quien escribe).
const _chatApps = {
  'whatsapp',
  'whatsapp business',
  'telegram',
  'signal',
  'messenger',
  'instagram',
  'discord',
  'mensajes',
  'messages',
  'imessage',
  'teams',
  'microsoft teams',
  'slack',
  'snapchat',
};

/// El aviso es de una persona: trae su foto o viene de una app de mensajes con un nombre como título.
/// Los de un canal o un grupo de servidor («#general», «Servidor del grupo») no son de una persona.
bool fromPerson(J n, String app) {
  if (n.m['photo'] != null) return true;
  final title = n.s('title');
  if (!_chatApps.contains(app.toLowerCase()) || title.isEmpty || title == app) return false;
  return !'$title ${n.s('body')}'.contains('#') && !RegExp(r'\b(servidor|server|canal|channel)\b', caseSensitive: false).hasMatch(title);
}

/// El texto es solo emojis (y como mucho 8): se enseña en grande, como en las apps de mensajes.
bool onlyEmoji(String s) {
  final x = s.trim();
  if (x.isEmpty || x.runes.length > 16 || RegExp(r'[0-9A-Za-z#*]').hasMatch(x)) return false;
  return RegExp(r'^(?:\p{Extended_Pictographic}|\p{Emoji_Component}|\u200d|\ufe0f|\s)+$', unicode: true).hasMatch(x) &&
      RegExp(r'\p{Extended_Pictographic}', unicode: true).allMatches(x).length <= 8;
}

/// Un color propio para cada persona (sale de su nombre, siempre el mismo).
Color personColor(String name) {
  const colors = [
    Color(0xFFFF6B6B),
    Color(0xFFFF9F43),
    Color(0xFFF7B731),
    Color(0xFF2ED573),
    Color(0xFF1ABC9C),
    Color(0xFF45AAF2),
    Color(0xFF5F7CFF),
    Color(0xFFA55EEA),
    Color(0xFFFF6FB5),
  ];
  var h = 0;
  for (final r in name.toLowerCase().runes) {
    h = (h * 31 + r) & 0x7fffffff;
  }
  return colors[h % colors.length];
}

/// Las iniciales de un nombre («Ana López» → «AL»; un emoji o un número se deja tal cual).
String initials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  String first(String w) => String.fromCharCode(w.runes.first).toUpperCase();
  return words.length == 1 ? first(words[0]) : first(words[0]) + first(words[1]);
}

/// La cara de quien te escribe: su foto (si el aviso la trae) o un círculo de su color con sus iniciales, y en la esquina
/// el icono de la app.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.name, this.photo, this.app = '', this.appIcon, this.appTint, this.size = 40, this.ring});
  final String name;
  final ImageProvider? photo;
  final String app;
  final ImageProvider? appIcon;
  final Color? appTint;
  final double size;

  /// Color del borde que separa la insignia de la app del fondo (el del bloque donde va).
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final col = personColor(name);
    final badge = size * .42;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: photo != null
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color.lerp(col, const Color(0xFFFFFFFF), .18)!, col],
                    ),
            ),
            child: photo != null
                ? Image(image: photo!, fit: BoxFit.cover, filterQuality: FilterQuality.medium)
                : Center(
                    child: Text(initials(name), style: t(size * .38, const Color(0xFFFFFFFF), weight: FontWeight.w700)),
                  ),
          ),
          if (app.isNotEmpty)
            Positioned(
              right: -size * .06,
              bottom: -size * .06,
              child: Container(
                padding: EdgeInsets.all(size * .035),
                decoration: ShapeDecoration(color: ring ?? const Color(0xFF1C1C1E), shape: squircle(badge * .34)),
                child: AppBadge(app: app, image: appIcon, color: appTint ?? const Color(0xFF3A3A3C), size: badge),
              ),
            ),
        ],
      ),
    );
  }
}

/// Todos los avisos del PC, en columnas por app (como el centro de notificaciones de iOS, pero tumbado). Cada uno se quita con su
/// «×»; «Borrar todos» pide un segundo toque.
class AvisosPage extends StatefulWidget {
  const AvisosPage({super.key, required this.link});
  final Link link;

  @override
  State<AvisosPage> createState() => _AvisosPageState();
}

class _AvisosPageState extends State<AvisosPage> {
  bool armed = false;
  Timer? disarm;

  Link get link => widget.link;

  @override
  void dispose() {
    disarm?.cancel();
    super.dispose();
  }

  void _clear() {
    if (armed) {
      HapticFeedback.mediumImpact();
      disarm?.cancel();
      setState(() => armed = false);
      link.act('dismissNote');
      return;
    }
    setState(() => armed = true);
    disarm?.cancel();
    disarm = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => armed = false);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: link,
    builder: (context, _) {
      final s = link.state;
      final groups = s.list('noteGroups');
      final n = groups.fold<int>(0, (a, g) => a + g.list('notes').length);
      final linked = s.b('pcLink');
      return AppPage(
        link: link,
        title: 'Avisos',
        subtitle: n == 0 ? '' : '$n ${n == 1 ? 'aviso' : 'avisos'} · ${groups.length} ${groups.length == 1 ? 'app' : 'apps'}',
        offline: offlineNote(s, 'notifications'),
        trailing: n > 0 && linked
            ? Pill(text: armed ? '¿Borrar los $n?' : 'Borrar todos', color: armed ? Ios.dark.red : _card2, onTap: _clear)
            : null,
        body: (context, p) {
          if (groups.isEmpty) {
            return Tile(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CupertinoIcons.bell_slash_fill, size: 40, color: p.label3),
                    const SizedBox(height: 10),
                    Text(linked ? 'Todo leído' : 'Sin conexión con el PC', style: t(20, p.label, weight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                      linked ? 'No hay avisos en el PC.' : 'Los avisos llegan cuando Vega está encendida en el PC.',
                      style: t(15, p.label2),
                    ),
                  ],
                ),
              ),
            );
          }
          // En vertical, una sola lista con un apartado por app (como el centro de notificaciones del iPhone).
          if (tall(context)) {
            return ListView(
              padding: const EdgeInsets.only(top: 6),
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              children: [
                for (final g in groups) ...[
                  _AppHeader(link: link, g: g, p: p),
                  for (final n in g.list('notes'))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _NoteCard(link: link, n: n, p: p, linked: linked, app: g.s('app')),
                    ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          }
          // Hasta tres columnas reparten el ancho; con más, cada una mide lo mismo y se desliza de lado.
          Widget column(J g) => _AppColumn(link: link, g: g, p: p, linked: linked);
          if (groups.length <= 3) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < groups.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: column(groups[i]))],
              ],
            );
          }
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: groups.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => SizedBox(width: 250, child: column(groups[i])),
          );
        },
      );
    },
  );
}

class _AppColumn extends StatelessWidget {
  const _AppColumn({required this.link, required this.g, required this.p, required this.linked});
  final Link link;
  final J g;
  final Ios p;
  final bool linked;

  @override
  Widget build(BuildContext context) {
    final notes = g.list('notes');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AppHeader(link: link, g: g, p: p),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.zero,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            itemCount: notes.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _NoteCard(link: link, n: notes[i], p: p, linked: linked, app: g.s('app')),
          ),
        ),
      ],
    );
  }
}

/// El nombre de la app con su icono y cuántos avisos tiene.
class _AppHeader extends StatelessWidget {
  const _AppHeader({required this.link, required this.g, required this.p});
  final Link link;
  final J g;
  final Ios p;

  @override
  Widget build(BuildContext context) {
    final app = g.s('app');
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 6, 8),
      child: Row(
        children: [
          AppBadge(app: app, image: link.image(g.m['icon'] as String?), color: appColor(app, p)),
          const SizedBox(width: 9),
          Expanded(child: caps(app, p, color: p.label)),
          Text('${g.list('notes').length}', style: t(15, p.label2, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.link, required this.n, required this.p, required this.linked, this.app = ''});
  final Link link;
  final J n;
  final Ios p;
  final bool linked;
  final String app;

  @override
  Widget build(BuildContext context) {
    final fresh = n.b('fresh');
    final body = n.s('body');
    final person = fromPerson(n, app);
    return Tile(
      padding: EdgeInsets.fromLTRB(person ? 11 : 14, 11, 8, 12),
      radius: 20,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (person) ...[
            PersonAvatar(name: n.s('title'), photo: link.image(n.m['photo'] as String?), size: 40),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (fresh) ...[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: p.blue, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        n.s('title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(15, p.label, weight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(n.s('ago'), style: t(13, fresh ? p.blue : p.label3, weight: fresh ? FontWeight.w600 : FontWeight.w400)),
                  ],
                ),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  onlyEmoji(body)
                      ? Text(body, maxLines: 1, style: const TextStyle(fontSize: 30, height: 1.2))
                      : Text(body, maxLines: 3, overflow: TextOverflow.ellipsis, style: t(14, p.label2, height: 19)),
                ],
              ],
            ),
          ),
          if (linked)
            Press(
              onTap: () => link.act('dismissNote', n.i('id')),
              scale: .85,
              child: SizedBox(
                width: 34,
                height: 30,
                child: Center(
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(color: _card2, shape: BoxShape.circle),
                    child: Icon(CupertinoIcons.xmark, size: 11, color: p.label2),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── Música ─────────────────────────

String _mmss(double secs) {
  final s = secs.isFinite ? secs.round().clamp(0, 359999) : 0;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, r = s % 60;
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:${r.toString().padLeft(2, '0')}' : '$m:${r.toString().padLeft(2, '0')}';
}

/// Lo que suena en el PC, como «Ahora suena» de Apple Música tumbado: la portada grande, la luz de su color de fondo, la barra
/// que se arrastra para saltar y, si hay letra, la letra que avanza sola con la canción.
class MusicaPage extends StatefulWidget {
  const MusicaPage({super.key, required this.link});
  final Link link;

  @override
  State<MusicaPage> createState() => _MusicaPageState();
}

class _MusicaPageState extends State<MusicaPage> {
  bool lyricsOn = false;
  double? scrub;
  (double, DateTime)? held;

  // La posición: la última que mandó Kotlin y cuándo llegó (entre una y otra, se cuenta aquí).
  double lastPos = -1;
  DateTime lastAt = DateTime.now();
  Timer? tick;
  final lyricKeys = <GlobalKey>[];
  int shownLine = -1;
  final lyricScroll = ScrollController();

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final m = link.state.o('media');
      // Solo hace falta contar aquí si suena y se ve la letra (la barra ya avanza con lo que manda Kotlin cada segundo).
      if (mounted && m != null && m.b('playing') && lyricsOn) setState(() {});
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    lyricScroll.dispose();
    super.dispose();
  }

  double _live(J m) {
    final pos = m.d('pos');
    if (pos != lastPos) {
      lastPos = pos;
      lastAt = DateTime.now();
    }
    final dur = m.d('dur');
    var live = m.b('playing') ? pos + DateTime.now().difference(lastAt).inMilliseconds / 1000 : pos;
    if (dur > 0) live = math.min(live, dur);
    final h = held;
    if (h != null && DateTime.now().difference(h.$2).inMilliseconds < 2500 && (live - h.$1).abs() > 3) return h.$1;
    return live;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: link,
    builder: (context, _) {
      const p = Ios.dark;
      final s = link.state;
      final m = s.o('media') ?? const J({});
      final more = s.o('mediaMore') ?? const J({});
      final accent = _accent(m, p.pink);
      final lyrics = s.o('lyrics');
      final hasLyrics = lyrics != null && (lyrics.list('lines').isNotEmpty || lyrics.b('instrumental'));
      final showLyrics = lyricsOn && hasLyrics;
      final playing = m.b('playing');
      final dur = m.d('dur');
      final pos = scrub != null ? scrub! * dur : _live(m);
      final app = more.s('app');
      return _frame(
        context,
        link,
        top: _TopBar(
          p: p,
          dot: playing ? accent : p.gray,
          label: playing ? (app.isEmpty ? 'Sonando en el PC' : 'Sonando en $app') : 'En pausa',
          trailing: hasLyrics
              ? RoundIcon(
                  p: p,
                  icon: CupertinoIcons.quote_bubble_fill,
                  iconSize: 19,
                  color: showLyrics ? const Color(0xFFFFFFFF) : const Color(0x33FFFFFF),
                  ink: showLyrics ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
                  onTap: () => setState(() => lyricsOn = !lyricsOn),
                  label: 'Letra',
                )
              : null,
        ),
        body: LayoutBuilder(
          builder: (context, box) {
            // En vertical, como «Ahora suena» del iPhone: la portada arriba y lo demás debajo (con la letra, solo la letra).
            final portrait = box.maxHeight > box.maxWidth;
            final side = portrait ? math.min(box.maxWidth, box.maxHeight * .5) : math.min(box.maxHeight, box.maxWidth * .42);
            // La portada, grande, con la sombra de su color.
            final cover = AnimatedScale(
              scale: playing ? 1 : .9,
              duration: const Duration(milliseconds: 600),
              curve: spring,
              child: Container(
                width: side,
                height: side,
                clipBehavior: Clip.antiAlias,
                decoration: ShapeDecoration(
                  color: accent,
                  shape: squircle(side * .07),
                  shadows: [BoxShadow(color: accent.withValues(alpha: .45), blurRadius: 40, offset: const Offset(0, 14))],
                ),
                child: _img(
                  link.image(m.m['art'] as String?),
                  (img) => Image(image: img, fit: BoxFit.cover, gaplessPlayback: true),
                  Icon(CupertinoIcons.music_note_2, size: side * .4, color: const Color(0xCCFFFFFF)),
                ),
              ),
            );
            final panel = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: showLyrics
                        ? _lyrics(lyrics, pos, accent)
                        : Column(
                            key: const ValueKey('info'),
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.s('title'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t(28, p.label, weight: FontWeight.w700, height: 32),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                m.s('artist'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t(20, p.label2, weight: FontWeight.w500),
                              ),
                              if (more.s('album').isNotEmpty)
                                Text(more.s('album'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(15, p.label3)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                _Scrubber(
                  f: dur > 0 ? (pos / dur).clamp(0, 1) : 0,
                  dragging: scrub != null,
                  onDrag: dur > 0 ? (f) => setState(() => scrub = f) : null,
                  onEnd: () {
                    final f = scrub;
                    if (f == null) return;
                    link.act('seek', f * dur);
                    setState(() {
                      held = (f * dur, DateTime.now());
                      scrub = null;
                    });
                  },
                ),
                Row(
                  children: [
                    Text(_mmss(pos), style: t(13, p.label2, weight: FontWeight.w500)),
                    const Spacer(),
                    Text(dur > 0 ? '−${_mmss(dur - pos)}' : '', style: t(13, p.label2, weight: FontWeight.w500)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Glyph(icon: CupertinoIcons.backward_fill, size: 34, onTap: () => link.act('media', 'previous')),
                    const SizedBox(width: 44),
                    _Glyph(
                      icon: playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                      size: 46,
                      onTap: () => link.act('media', 'play_pause'),
                    ),
                    const SizedBox(width: 44),
                    _Glyph(icon: CupertinoIcons.forward_fill, size: 34, onTap: () => link.act('media', 'next')),
                  ],
                ),
              ],
            );
            if (portrait) {
              return Column(
                children: [
                  if (!showLyrics) ...[Center(child: cover), const SizedBox(height: 28)],
                  Expanded(
                    child: Tile(tint: accent, padding: const EdgeInsets.fromLTRB(20, 14, 20, 10), child: panel),
                  ),
                ],
              );
            }
            return Row(
              children: [
                cover,
                const SizedBox(width: 28),
                Expanded(
                  child: Tile(tint: accent, padding: const EdgeInsets.fromLTRB(20, 14, 20, 10), child: panel),
                ),
              ],
            );
          },
        ),
      );
    },
  );

  Widget _lyrics(J lyrics, double pos, Color accent) {
    const p = Ios.dark;
    if (lyrics.b('instrumental')) {
      return Center(
        key: const ValueKey('instr'),
        child: Text('Instrumental ♪', style: t(26, p.label2, weight: FontWeight.w700)),
      );
    }
    final lines = lyrics.list('lines');
    final synced = lyrics.b('synced');
    var current = -1;
    if (synced) {
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].d('t') <= pos + .25) current = i;
      }
    }
    while (lyricKeys.length < lines.length) {
      lyricKeys.add(GlobalKey());
    }
    if (current != shownLine) {
      shownLine = current;
      if (current >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final c = lyricKeys[current].currentContext;
          if (c != null) Scrollable.ensureVisible(c, alignment: .3, duration: const Duration(milliseconds: 600), curve: spring);
        });
      }
    }
    return ShaderMask(
      key: const ValueKey('lyrics'),
      // Las líneas se desvanecen arriba y abajo, como en Apple Música.
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        stops: [0, .15, .85, 1],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: SingleChildScrollView(
        controller: lyricScroll,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < lines.length; i++)
              Padding(
                key: lyricKeys[i],
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 300),
                  style: t(
                    24,
                    !synced
                        ? p.label2
                        : i == current
                        ? const Color(0xFFFFFFFF)
                        : const Color(0x59FFFFFF),
                    weight: FontWeight.w700,
                    height: 30,
                  ),
                  child: Text(lines[i].s('text').isEmpty ? '♪' : lines[i].s('text')),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// La barra de la canción: fina; al tocarla o arrastrarla engorda y sigue al dedo.
class _Scrubber extends StatelessWidget {
  const _Scrubber({required this.f, required this.dragging, required this.onDrag, required this.onEnd});
  final double f;
  final bool dragging;
  final ValueChanged<double>? onDrag;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      double at(double x) => (x / box.maxWidth).clamp(0.0, 1.0);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: onDrag == null ? null : (d) => onDrag!(at(d.localPosition.dx)),
        onHorizontalDragUpdate: onDrag == null ? null : (d) => onDrag!(at(d.localPosition.dx)),
        onHorizontalDragEnd: onDrag == null ? null : (_) => onEnd(),
        onTapDown: onDrag == null ? null : (d) => onDrag!(at(d.localPosition.dx)),
        onTapUp: onDrag == null ? null : (_) => onEnd(),
        child: SizedBox(
          height: 26,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: spring,
              height: dragging ? 12 : 7,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(6)),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: f,
                  heightFactor: 1,
                  child: ColoredBox(color: dragging ? const Color(0xFFFFFFFF) : const Color(0xD9FFFFFF)),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Un símbolo grande que se toca (los controles de la música, como en iOS: sin círculo alrededor).
class _Glyph extends StatelessWidget {
  const _Glyph({required this.icon, required this.size, required this.onTap});
  final IconData icon;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    scale: .82,
    child: SizedBox(
      width: size + 22,
      height: size + 14,
      child: Icon(icon, size: size, color: const Color(0xFFFFFFFF)),
    ),
  );
}

// ───────────────────────── Juego ─────────────────────────

/// El juego abierto en el PC: la carátula, lo que llevas jugado y, al lado, la partida, la sesión (GPU y temperatura), el
/// juego y lo que hace la gente; abajo, los botones de jugar (captura, grabar…).
class JuegoPage extends StatefulWidget {
  const JuegoPage({super.key, required this.link});
  final Link link;

  @override
  State<JuegoPage> createState() => _JuegoPageState();
}

class _JuegoPageState extends State<JuegoPage> {
  String? chosen;
  Link get link => widget.link;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: link,
    builder: (context, _) {
      const p = Ios.dark;
      final s = link.state;
      final g = s.o('game') ?? const J({});
      final more = s.o('gameMore') ?? const J({});
      final accent = _accent(g, p.green);
      final match = more.o('match');
      final sections = <String, String>{
        if (match != null) 'match': 'Partida',
        'session': 'Sesión',
        'game': 'Juego',
        if (more.s('players').isNotEmpty || more.s('friends').isNotEmpty || more.strings('news').isNotEmpty) 'people': 'Gente',
        if (more.inull('achievements') != null) 'ach': 'Logros',
      };
      final shown = sections.containsKey(chosen) ? chosen! : sections.keys.first;
      final totals = [
        if (more.s('hours').isNotEmpty) '${more.s('hours')} en total',
        if (more.s('size').isNotEmpty) more.s('size'),
      ].join(' · ');
      final by = [more.s('developer'), more.s('released')].where((x) => x.isNotEmpty).join(' · ');
      final actions = more.list('actions');
      return _frame(
        context,
        link,
        top: _TopBar(p: p, dot: p.red, label: g.s('source').isEmpty ? 'Jugando' : 'Jugando en ${g.s('source')}'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Builder(
                builder: (context) {
                  final art = AspectRatio(
                    aspectRatio: tall(context) ? 2.14 : 2.4,
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: ShapeDecoration(
                        color: accent,
                        shape: squircle(18),
                        shadows: [BoxShadow(color: accent.withValues(alpha: .4), blurRadius: 30, offset: const Offset(0, 10))],
                      ),
                      child: _img(
                        link.image(g.m['art'] as String?),
                        (img) => Image(image: img, fit: BoxFit.cover, gaplessPlayback: true),
                        const Icon(CupertinoIcons.game_controller_solid, size: 44, color: Color(0xCCFFFFFF)),
                      ),
                    ),
                  );
                  final left = Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      art,
                      const SizedBox(height: 10),
                      caps('En esta sesión', p, color: p.green, icon: CupertinoIcons.clock_fill),
                      Text(
                        g.s('session'),
                        maxLines: 1,
                        style: t(
                          44,
                          accent,
                          weight: FontWeight.w700,
                          height: 48,
                        ).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]),
                      ),
                      if (totals.isNotEmpty) Text(totals, maxLines: 2, style: t(14, p.label2)),
                    ],
                  );
                  final right = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        g.s('name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(28, p.label, weight: FontWeight.w700),
                      ),
                      if (by.isNotEmpty) Text(by, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(15, p.label2)),
                      const SizedBox(height: 10),
                      if (sections.length > 1)
                        CupertinoSlidingSegmentedControl<String>(
                          groupValue: shown,
                          backgroundColor: p.fill,
                          thumbColor: const Color(0xFF636366),
                          onValueChanged: (v) => setState(() => chosen = v),
                          children: {
                            for (final e in sections.entries)
                              e.key: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: Text(e.value, style: t(14, p.label, weight: e.key == shown ? FontWeight.w600 : FontWeight.w500)),
                              ),
                          },
                        ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: KeyedSubtree(
                            key: ValueKey(shown),
                            child: switch (shown) {
                              'match' => _MatchPart(m: match ?? const J({}), p: p, accent: accent),
                              'session' => _SessionPart(more: more, p: p, accent: accent),
                              'people' => _PeoplePart(more: more, p: p, accent: accent),
                              'ach' => _AchPart(more: more, p: p, accent: accent),
                              _ => _GamePart(more: more, p: p, accent: accent),
                            },
                          ),
                        ),
                      ),
                    ],
                  );
                  if (!tall(context)) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 270,
                          child: Tile(tint: accent, padding: const EdgeInsets.all(12), child: left),
                        ),
                        const SizedBox(width: 26),
                        Expanded(child: right),
                      ],
                    );
                  }
                  // En vertical: la carátula y el tiempo de la sesión arriba, en una fila; debajo, lo demás.
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          SizedBox(width: 150, child: art),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                caps('En esta sesión', p, color: p.green, icon: CupertinoIcons.clock_fill),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    g.s('session'),
                                    maxLines: 1,
                                    style: t(
                                      40,
                                      accent,
                                      weight: FontWeight.w700,
                                      height: 44,
                                    ).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]),
                                  ),
                                ),
                                if (totals.isNotEmpty) Text(totals, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(13, p.label2)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Expanded(child: right),
                    ],
                  );
                },
              ),
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final a in actions) ...[
                    Pill(
                      text: a.s('label'),
                      icon: symbol(a.s('icon')),
                      ink: const Color(0xFFFFFFFF),
                      height: 38,
                      onTap: s.b('canAct') ? () => link.act('press', a.s('id')) : null,
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ],
          ],
        ),
      );
    },
  );
}

Color _hex(String s, Color fallback) {
  final v = int.tryParse(s.replaceFirst('#', ''), radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}

class _MatchPart extends StatelessWidget {
  const _MatchPart({required this.m, required this.p, required this.accent});
  final J m;
  final Ios p;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final stats = m.list('stats');
    if (m.s('score').isEmpty && stats.isEmpty) {
      return Text(m.s('hint').isEmpty ? 'Sin datos de la partida todavía.' : m.s('hint'), style: t(16, p.label2, height: 22));
    }
    final parts = m.s('score').split(' – ');
    final colors = m.strings('colors');
    return ListView(
      padding: EdgeInsets.zero,
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < parts.length; i++) ...[
              if (i > 0) Text(' – ', style: t(40, p.label3, weight: FontWeight.w700)),
              Text(parts[i], style: t(40, i < colors.length ? _hex(colors[i], p.label) : p.label, weight: FontWeight.w700, height: 44)),
            ],
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.s('title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(15, p.label2, weight: FontWeight.w600),
                    ),
                    if (m.s('clock').isNotEmpty) Text(m.s('clock'), style: t(14, p.label3)),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (stats.isNotEmpty) ...[
          const SizedBox(height: 10),
          Tile(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            radius: 20,
            child: Row(
              children: [
                for (final st in stats)
                  Expanded(
                    child: Column(
                      children: [
                        Text(st.s('value'), maxLines: 1, style: t(18, p.label, weight: FontWeight.w700)),
                        Text(st.s('label'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(11, p.label2)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        for (final f in m.strings('feed'))
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(f, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, p.label2)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SessionPart extends StatelessWidget {
  const _SessionPart({required this.more, required this.p, required this.accent});
  final J more;
  final Ios p;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final raw = (more.m['samples'] as List?) ?? const [];
    final gpu = <double?>[], temp = <double?>[];
    for (final r in raw) {
      if (r is List && r.length == 2) {
        final a = (r[0] as num).toDouble(), b = (r[1] as num).toDouble();
        gpu.add(a < 0 ? null : a);
        temp.add(b < 0 ? null : b);
      }
    }
    final gs = gpu.whereType<double>().toList(), ts = temp.whereType<double>().toList();
    final avg = gs.isEmpty ? null : (gs.reduce((a, b) => a + b) / gs.length).round();
    final hot = ts.isEmpty ? null : ts.reduce(math.max).round();
    Widget key(Color c, String label, String value) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text('$label ', style: t(13, p.label2, weight: FontWeight.w600)),
        Text(value, style: t(13, p.label, weight: FontWeight.w700)),
      ],
    );
    return Tile(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              key(accent, 'Gráfica media', avg == null ? '—' : '$avg %'),
              const SizedBox(width: 16),
              key(p.yellow, 'Temperatura máx.', hot == null ? '—' : '$hot°'),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: gs.length < 2
                ? Center(child: Text('Juntando lecturas…', style: t(14, p.label3)))
                : CustomPaint(size: Size.infinite, painter: _Chart(gpu, temp, accent, p.yellow)),
          ),
        ],
      ),
    );
  }
}

/// La gráfica de la sesión: la GPU (relleno suave de su color) y la temperatura (línea amarilla), de 0 a 100.
class _Chart extends CustomPainter {
  _Chart(this.gpu, this.temp, this.a, this.b);
  final List<double?> gpu, temp;
  final Color a, b;

  Path _line(List<double?> v, Size size) {
    final path = Path();
    var started = false;
    for (var i = 0; i < v.length; i++) {
      final y = v[i];
      if (y == null) continue;
      final o = Offset(size.width * i / math.max(1, v.length - 1), size.height * (1 - (y / 100).clamp(0.0, 1.0)));
      if (started) {
        path.lineTo(o.dx, o.dy);
      } else {
        path.moveTo(o.dx, o.dy);
        started = true;
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x1FFFFFFF)
      ..strokeWidth = 1;
    for (final f in [.25, .5, .75]) {
      canvas.drawLine(Offset(0, size.height * f), Offset(size.width, size.height * f), grid);
    }
    final g = _line(gpu, size);
    final fill = Path.from(g)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [a.withValues(alpha: .35), a.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      g,
      stroke
        ..color = a
        ..strokeWidth = 2.5,
    );
    canvas.drawPath(
      _line(temp, size),
      stroke
        ..color = b
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_Chart old) => old.gpu.length != gpu.length || old.a != a || old.gpu.lastOrNull != gpu.lastOrNull;
}

class _GamePart extends StatelessWidget {
  const _GamePart({required this.more, required this.p, required this.accent});
  final J more;
  final Ios p;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final rating = more.inull('rating');
    final chips = more.strings('chips');
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rating != null || chips.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (rating != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: ShapeDecoration(
                      color: rating >= 75
                          ? p.green
                          : rating >= 50
                          ? p.yellow
                          : p.red,
                      shape: const StadiumBorder(),
                    ),
                    child: Text('$rating', style: t(14, const Color(0xFF000000), weight: FontWeight.w700)),
                  ),
                for (final c in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: const ShapeDecoration(color: _card2, shape: StadiumBorder()),
                    child: Text(c, style: t(13, p.label2, weight: FontWeight.w500)),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Text(
            more.s('summary').isEmpty ? 'Sin descripción (la tienda de Steam no está activada o no contestó).' : more.s('summary'),
            style: t(15, more.s('summary').isEmpty ? p.label3 : p.label2, height: 21),
          ),
        ],
      ),
    );
  }
}

class _PeoplePart extends StatelessWidget {
  const _PeoplePart({required this.more, required this.p, required this.accent});
  final J more;
  final Ios p;
  final Color accent;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    physics: const BouncingScrollPhysics(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (more.s('players').isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(more.s('players'), style: t(38, accent, weight: FontWeight.w700, height: 42)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text('jugando ahora mismo', style: t(15, p.label2)),
              ),
            ],
          ),
        if (more.s('friends').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(more.s('friends'), maxLines: 2, style: t(15, p.green, weight: FontWeight.w600)),
        ],
        if (more.strings('news').isNotEmpty) ...[
          const SizedBox(height: 12),
          caps('Novedades', p, color: p.blue, icon: CupertinoIcons.news_solid),
          for (final n in more.strings('news'))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(15, p.label)),
            ),
        ],
      ],
    ),
  );
}

class _AchPart extends StatelessWidget {
  const _AchPart({required this.more, required this.p, required this.accent});
  final J more;
  final Ios p;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final total = more.inull('achievements') ?? 0;
    final mine = more.inull('achUnlocked');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(mine == null ? '$total' : '$mine', style: t(38, accent, weight: FontWeight.w700, height: 42)),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(mine == null ? 'logros en total' : 'de $total logros', style: t(15, p.label2)),
            ),
          ],
        ),
        if (mine != null && total > 0) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 7,
              child: Stack(
                children: [
                  const Positioned.fill(child: ColoredBox(color: Color(0x33FFFFFF))),
                  FractionallySizedBox(
                    widthFactor: (mine / total).clamp(0.0, 1.0),
                    child: ColoredBox(color: accent),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (more.strings('achRecent').isNotEmpty) ...[
          const SizedBox(height: 12),
          caps('Últimos desbloqueados', p, color: p.yellow, icon: CupertinoIcons.rosette),
          for (final a in more.strings('achRecent'))
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text('★  $a', maxLines: 1, overflow: TextOverflow.ellipsis, style: t(15, p.label)),
            ),
        ],
      ],
    );
  }
}

// ───────────────────────── Mesa ─────────────────────────

/// La «Mesa» del PC: el volumen de cada programa, el fondo de pantalla y la cámara del teléfono para Windows.
class MesaPage extends StatefulWidget {
  const MesaPage({super.key, required this.link});
  final Link link;

  @override
  State<MesaPage> createState() => _MesaPageState();
}

class _MesaPageState extends State<MesaPage> {
  /// El volumen mientras se arrastra (para que el dedo no espere al PC).
  final dragging = <String, double>{};
  Link get link => widget.link;

  @override
  Widget build(BuildContext context) => AppPage(
    link: link,
    title: 'Mesa',
    body: (context, p) {
      final s = link.state;
      final desk = s.o('desk');
      final linked = s.b('pcLink');
      final cam = s.o('camera') ?? const J({});
      Widget empty(String text) => Center(
        child: Text(text, textAlign: TextAlign.center, style: t(15, p.label2)),
      );
      return Flex(
        direction: tall(context) ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 105,
            child: Tile(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  caps('Volumen', p, color: p.teal, icon: CupertinoIcons.speaker_2_fill),
                  Expanded(
                    child: desk == null
                        ? empty(linked ? 'Leyendo el PC…' : 'Sin conexión con el PC.')
                        : desk.list('apps').isEmpty
                        ? empty('Nada suena en el PC ahora mismo.\nPon algo y aparecerá aquí.')
                        : ListView(
                            padding: EdgeInsets.zero,
                            physics: const BouncingScrollPhysics(),
                            children: [for (final a in desk.list('apps')) _volume(a, p)],
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox.square(dimension: 12),
          Expanded(
            flex: 100,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _wallpaper(desk, linked, p)),
                if (cam.b('available')) ...[
                  const SizedBox(height: 10),
                  Tile(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      children: [
                        caps('Cámara', p, color: p.green, icon: CupertinoIcons.videocam_fill),
                        const SizedBox(width: 12),
                        Pill(
                          text: cam.b('busy')
                              ? '…'
                              : cam.b('on')
                              ? 'Apagar'
                              : 'Encender',
                          color: cam.b('on') ? p.green : _card2,
                          height: 36,
                          onTap: cam.b('busy') ? null : () => link.act('camera'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CupertinoSlidingSegmentedControl<String>(
                            groupValue: cam.s('facing') == 'back' ? 'back' : 'front',
                            backgroundColor: p.fill,
                            thumbColor: const Color(0xFF636366),
                            onValueChanged: (v) {
                              if (v != null) link.act('facing', v);
                            },
                            children: {
                              'front': Text('Frontal', style: t(14, p.label, weight: FontWeight.w500)),
                              'back': Text('Trasera', style: t(14, p.label, weight: FontWeight.w500)),
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _volume(J a, Ios p) {
    final key = a.s('key');
    final muted = a.b('muted');
    final v = dragging[key] ?? a.d('volume');
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              a.s('label'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t(15, muted ? p.label3 : p.label, weight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: CupertinoSlider(
              value: v.clamp(0.0, 1.0),
              activeColor: muted ? p.gray : p.blue,
              onChanged: (x) {
                setState(() => dragging[key] = x);
                link.act('deskVolume', {'key': key, 'level': x, 'final': false});
              },
              onChangeEnd: (x) {
                link.act('deskVolume', {'key': key, 'level': x, 'final': true});
                // Se suelta y se queda un momento el del dedo, hasta que el PC lo confirma.
                Timer(const Duration(milliseconds: 1500), () {
                  if (mounted) setState(() => dragging.remove(key));
                });
              },
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              '${(v * 100).round()}',
              textAlign: TextAlign.end,
              style: t(15, muted ? p.label3 : p.label2, weight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          RoundIcon(
            p: p,
            size: 34,
            iconSize: 16,
            icon: muted ? CupertinoIcons.speaker_slash_fill : CupertinoIcons.speaker_2_fill,
            color: muted ? p.red : _card2,
            ink: const Color(0xFFFFFFFF),
            onTap: () => link.act('deskMute', {'key': key, 'muted': !muted}),
            label: muted ? 'Quitar silencio' : 'Silenciar',
          ),
        ],
      ),
    );
  }

  Widget _wallpaper(J? desk, bool linked, Ios p) {
    Widget body;
    if (desk == null) {
      body = Center(child: Text(linked ? 'Leyendo el PC…' : 'Sin conexión con el PC.', style: t(15, p.label2)));
    } else if (!desk.b('wallAvailable')) {
      body = Center(child: Text('Wallpaper Engine no está en el PC.', style: t(15, p.label2)));
    } else {
      final list = desk.list('suggestions');
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            desk.s('wallpaper').isEmpty ? 'Toca uno para ponerlo' : desk.s('wallpaper'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t(15, desk.s('wallpaper').isEmpty ? p.label2 : p.label, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: i >= list.length
                        ? const SizedBox.shrink()
                        : Press(
                            onTap: () => link.act('deskWallpaper', list[i].s('id')),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AspectRatio(
                                  aspectRatio: 16 / 9,
                                  child: Container(
                                    clipBehavior: Clip.antiAlias,
                                    decoration: ShapeDecoration(color: _card2, shape: squircle(12)),
                                    child: _img(
                                      link.image(list[i].m['thumb'] as String?),
                                      (img) => Image(image: img, fit: BoxFit.cover),
                                      Icon(CupertinoIcons.photo, size: 20, color: p.label3),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(list[i].s('title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(13, p.label2)),
                              ],
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Pill(text: 'Otros', height: 38, onTap: () => link.act('deskMore')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Pill(text: 'Al azar', height: 38, onTap: () => link.act('deskRandom')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Pill(
                  text: desk.b('paused') ? 'Seguir' : 'Pausa',
                  height: 38,
                  color: desk.b('paused') ? const Color(0xFFFFFFFF) : _card2,
                  ink: desk.b('paused') ? const Color(0xFF000000) : null,
                  onTap: () => link.act('deskPause', !desk.b('paused')),
                ),
              ),
            ],
          ),
        ],
      );
    }
    return Tile(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          caps('Fondo de pantalla', p, color: p.purple, icon: CupertinoIcons.photo_fill),
          const SizedBox(height: 6),
          Expanded(child: body),
        ],
      ),
    );
  }
}

// ───────────────────────── la conversación ─────────────────────────

/// Lo último que habéis hablado, como Mensajes: lo tuyo a la derecha en azul y lo de Vega a la izquierda en gris.
class ChatPage extends StatelessWidget {
  const ChatPage({super.key, required this.link});
  final Link link;

  @override
  Widget build(BuildContext context) => AppPage(
    link: link,
    // Como en Mensajes: arriba, con quién hablas.
    title: link.state.s('assistant').isEmpty ? 'Vega' : link.state.s('assistant'),
    body: (context, p) {
      final s = link.state;
      final list = s.list('chat');
      final vega = s.s('assistant').isEmpty ? 'Vega' : s.s('assistant');
      if (list.isEmpty) {
        return Center(
          child: Text('Todavía no hemos hablado.', style: t(20, p.label2, weight: FontWeight.w600)),
        );
      }
      final items = list.reversed.toList();
      return LayoutBuilder(
        builder: (context, box) => ListView.builder(
          reverse: true,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          itemCount: items.length,
          itemBuilder: (_, i) {
            final m = items[i];
            final role = m.s('role');
            final mine = role == 'USER';
            final error = role == 'ERROR';
            final prev = i + 1 < items.length ? items[i + 1].s('role') : '';
            final first = prev != role;
            return Align(
              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(top: first ? 12 : 3),
                child: Column(
                  crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    if (first && !mine)
                      Padding(
                        padding: const EdgeInsets.only(left: 14, bottom: 3),
                        child: Text(error ? 'Error' : vega, style: t(12, p.label3, weight: FontWeight.w600)),
                      ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * .68),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                        decoration: BoxDecoration(
                          color: error
                              ? p.red
                              : mine
                              ? p.blue
                              : const Color(0xFF26262A),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(m.s('text') + (m.b('streaming') ? ' …' : ''), style: t(17, const Color(0xFFFFFFFF), height: 22)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

// ───────────────────────── Estudio ─────────────────────────

String _minutes(int n) => n < 60 ? '$n min' : '${n ~/ 60} h${n % 60 > 0 ? ' ${n % 60} min' : ''}';

/// El modo estudio (un Pomodoro que lleva el PC), como el temporizador del iPhone: un aro grande que se vacía con la cuenta
/// atrás y los botones redondos con su nombre. Sin estudio en marcha, qué estudiar y a qué ritmo. A la derecha, lo de hoy.
class EstudioPage extends StatefulWidget {
  const EstudioPage({super.key, required this.link});
  final Link link;

  @override
  State<EstudioPage> createState() => _EstudioPageState();
}

class _EstudioPageState extends State<EstudioPage> {
  String course = '';
  bool long = false;
  int lastLeft = -1;
  DateTime leftAt = DateTime.now();
  Timer? tick;

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final ph = link.state.o('study')?.s('phase');
      if (mounted && (ph == 'focus' || ph == 'break')) setState(() {});
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  int _left(J st) {
    final left = st.i('left');
    if (left != lastLeft) {
      lastLeft = left;
      leftAt = DateTime.now();
    }
    final running = st.s('phase') == 'focus' || st.s('phase') == 'break';
    return running ? math.max(0, left - DateTime.now().difference(leftAt).inSeconds) : left;
  }

  void _send(String op, J st, {String? c}) =>
      link.act('study', {'op': op, 'course': c ?? '', 'focus': st.i('focusMin'), 'break': st.i('breakMin')});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: link,
    builder: (context, _) {
      final st = link.state.o('study') ?? const J({'phase': 'idle'});
      final phase = st.s('phase');
      const p = Ios.dark;
      final (String label, Color accent) = switch (phase) {
        'focus' => ('Enfoque', p.orange),
        'break' => ('Descanso', p.green),
        'paused' => ('En pausa', p.gray),
        _ => ('', p.orange),
      };
      return AppPage(
        link: link,
        title: 'Estudio',
        body: (context, p) => Flex(
          direction: tall(context) ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 125,
              child: Tile(
                padding: const EdgeInsets.all(18),
                radius: 28,
                child: phase == 'idle' ? _start(st, p) : _timer(st, p, accent, label),
              ),
            ),
            const SizedBox.square(dimension: 12),
            Expanded(flex: 100, child: _stats(st, p)),
          ],
        ),
      );
    },
  );

  Widget _timer(J st, Ios p, Color accent, String label) {
    final left = _left(st);
    final length = st.i('length');
    final paused = st.s('phase') == 'paused';
    Widget button(String text, Color bg, Color ink, VoidCallback onTap) => Press(
      onTap: onTap,
      scale: .9,
      child: Container(
        width: 64,
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: bg.withValues(alpha: .55), width: 2.5, strokeAlign: BorderSide.strokeAlignOutside),
        ),
        child: Text(text, style: t(14, ink, weight: FontWeight.w600)),
      ),
    );
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final side = math.min(box.maxWidth, box.maxHeight);
              return Center(
                child: SizedBox(
                  width: side,
                  height: side,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: length > 0 ? left / length : 0),
                    duration: const Duration(milliseconds: 900),
                    builder: (_, f, child) => CustomPaint(painter: _Ring(f, accent), child: child),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(label.toUpperCase(), style: t(13, accent, weight: FontWeight.w700).copyWith(letterSpacing: 1.2)),
                          Text(
                            '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
                            style: t(
                              side * .24,
                              p.label,
                              weight: FontWeight.w300,
                            ).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]),
                          ),
                          Text(
                            [
                              st.s('course'),
                              st.s('phase') == 'break' ? 'luego ${st.i('focusMin')} min más' : 'de ${length ~/ 60} min',
                            ].where((x) => x.isNotEmpty).join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t(14, p.label2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 18),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            button(paused ? 'Seguir' : 'Pausa', accent.withValues(alpha: .25), accent, () => _send(paused ? 'resume' : 'pause', st)),
            const SizedBox(height: 10),
            button('Saltar', _card2, p.label, () => _send('skip', st)),
            const SizedBox(height: 10),
            button('Terminar', _card2, p.label, () => _send('stop', st)),
          ],
        ),
      ],
    );
  }

  Widget _start(J st, Ios p) {
    final linked = link.state.b('pcLink');
    final courses = [...st.strings('courses'), 'Sin materia'];
    final chosen = course.isEmpty ? 'Sin materia' : course;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('¿Qué estudias?', style: t(22, p.label, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in courses)
                  Pill(
                    text: c,
                    height: 38,
                    color: c == chosen ? const Color(0xFFFFFFFF) : _card2,
                    ink: c == chosen ? const Color(0xFF000000) : null,
                    onTap: () => setState(() => course = c == 'Sin materia' ? '' : c),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            caps('Ritmo', p, color: p.orange, icon: CupertinoIcons.timer),
            const SizedBox(width: 12),
            Expanded(
              child: CupertinoSlidingSegmentedControl<bool>(
                groupValue: long,
                backgroundColor: p.fill,
                thumbColor: const Color(0xFF636366),
                onValueChanged: (v) => setState(() => long = v ?? false),
                children: {
                  false: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text('25 · 5', style: t(14, p.label, weight: FontWeight.w600)),
                  ),
                  true: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text('50 · 10', style: t(14, p.label, weight: FontWeight.w600)),
                  ),
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Press(
          onTap: linked
              ? () => link.act('study', {'op': 'start', 'course': course, 'focus': long ? 50 : 25, 'break': long ? 10 : 5})
              : null,
          child: Container(
            height: 52,
            alignment: Alignment.center,
            decoration: ShapeDecoration(color: linked ? p.orange : _card2, shape: const StadiumBorder()),
            child: Text(
              linked ? 'Empezar' : 'Sin conexión con el PC',
              style: t(17, linked ? const Color(0xFFFFFFFF) : p.label3, weight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stats(J st, Ios p) {
    final by = st.list('byCourse');
    final top = by.fold<int>(1, (a, c) => math.max(a, c.i('min')));
    Widget stat(String label, String value) => Expanded(
      child: Tile(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            caps(label, p),
            Text(value, maxLines: 1, style: t(24, p.label, weight: FontWeight.w700)),
          ],
        ),
      ),
    );
    final streak = st.i('streak');
    final today = st.b('streakToday');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [stat('Hoy', _minutes(st.i('todayMin'))), const SizedBox(width: 10), stat('Semana', _minutes(st.i('weekMin')))]),
        const SizedBox(height: 10),
        Tile(
          padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
          radius: 20,
          child: Row(
            children: [
              SizedBox(width: 28, height: 34, child: CustomPaint(painter: FlamePainter(streak == 0 ? 0 : (today ? 1 : .55)))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      streak > 0 ? '$streak ${streak == 1 ? 'día' : 'días'} de racha' : 'Sin racha de estudio',
                      style: t(16, p.label, weight: FontWeight.w600),
                    ),
                    Text(
                      today ? 'Hoy ya ardió (25 min o más)' : 'Estudia 25 min hoy para encenderla',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(13, p.label2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Tile(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            radius: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                caps('Esta semana por materia', p, color: p.indigo, icon: CupertinoIcons.book_fill),
                const SizedBox(height: 6),
                if (by.isEmpty) Text('Aún nada esta semana.', style: t(15, p.label2)),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      for (final c in by)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(c.s('course'), maxLines: 1, overflow: TextOverflow.ellipsis, style: t(14, p.label)),
                                  ),
                                  Text(_minutes(c.i('min')), style: t(14, p.label2)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: SizedBox(
                                  height: 6,
                                  child: Stack(
                                    children: [
                                      const Positioned.fill(child: ColoredBox(color: _card2)),
                                      FractionallySizedBox(
                                        widthFactor: c.i('min') / top,
                                        child: ColoredBox(color: p.orange),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// El aro del temporizador: la pista gris y lo que queda, de su color, con las puntas redondas.
class _Ring extends CustomPainter {
  _Ring(this.f, this.c);
  final double f;
  final Color c;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.shortestSide * .065;
    final r = Offset.zero & size;
    final rect = r.deflate(w / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = _card2,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * f.clamp(0, 1),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = c,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.f != f || old.c != c;
}

// ───────────────────────── la llama ─────────────────────────

/// Una llama dibujada (original): tres capas, roja, naranja y amarilla, con el corazón claro. `heat` (0–1) dice lo viva que
/// está: a 1 arde alta; con poco, brasas bajas; a 0, apagada (solo el contorno).
class FlamePainter extends CustomPainter {
  FlamePainter(this.heat);
  final double heat;

  Path _flame(Size s, double scale, double lean) {
    final w = s.width * scale, h = s.height * scale;
    final x0 = (s.width - w) / 2, y0 = s.height - h;
    Offset o(double fx, double fy) => Offset(x0 + w * fx, y0 + h * fy);
    return Path()
      ..moveTo(o(.5, 1).dx, o(.5, 1).dy)
      ..cubicTo(o(.06, 1).dx, o(.06, 1).dy, o(-.02, .64).dx, o(-.02, .64).dy, o(.2, .42).dx, o(.2, .42).dy)
      ..cubicTo(o(.3, .32).dx, o(.3, .32).dy, o(.3 + lean, .18).dx, o(.3 + lean, .18).dy, o(.44 + lean, 0).dx, o(.44 + lean, 0).dy)
      ..cubicTo(o(.6, .2).dx, o(.6, .2).dy, o(.84, .3).dx, o(.84, .3).dy, o(.9, .54).dx, o(.9, .54).dy)
      ..cubicTo(o(1.0, .78).dx, o(1.0, .78).dy, o(.88, 1).dx, o(.88, 1).dy, o(.5, 1).dx, o(.5, 1).dy)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (heat < .05) {
      canvas.drawPath(
        _flame(size, .9, 0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, size.width * .04)
          ..color = const Color(0x40FFFFFF),
      );
      return;
    }
    final k = .55 + .45 * heat.clamp(0.0, 1.0);
    final rect = Offset.zero & size;
    LinearGradient g(List<Color> c) => LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: c);
    canvas.drawPath(_flame(size, k, 0), Paint()..shader = g(const [Color(0xFFFF6A1A), Color(0xFFE0261B)]).createShader(rect));
    canvas.drawPath(_flame(size, k * .72, -.04), Paint()..shader = g(const [Color(0xFFFFC23A), Color(0xFFFF7A1A)]).createShader(rect));
    canvas.drawPath(_flame(size, k * .42, .02), Paint()..color = const Color(0xFFFFF1C4));
  }

  @override
  bool shouldRepaint(FlamePainter old) => old.heat != heat;
}

// ───────────────────────── Gimnasio ─────────────────────────

/// La racha del gimnasio: una llama grande (tocarla al volver del gimnasio la enciende), los días seguidos en grande, lo que
/// toca hacer y la semana, donde cada día se enciende o se apaga con un toque.
class GimnasioPage extends StatelessWidget {
  const GimnasioPage({super.key, required this.link});
  final Link link;

  static const _days = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: link,
    builder: (context, _) {
      const p = Ios.dark;
      final s = link.state;
      final st = s.o('streak');
      final lit = st?.b('today') ?? false;
      // La llama se enciende también sin el PC: se guarda y se manda al volver.
      final count = st?.i('count') ?? 0;
      final heat = lit ? 1.0 : (st?.d('heat') ?? 0);
      final warn = !lit && (st?.b('alive') ?? false) && st?.i('restLeft') == 0;
      final chip = lit
          ? p.orange
          : warn
          ? p.red
          : p.indigo;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final on = (st?.strings('days') ?? const <String>[]).toSet();
      return _frame(
        context,
        link,
        top: _TopBar(p: p, dot: lit ? p.orange : p.gray, label: 'Racha del gimnasio'),
        body: Flex(
          direction: tall(context) ? Axis.vertical : Axis.horizontal,
          children: [
            Expanded(
              child: Tile(
                tint: lit ? p.orange : p.indigo,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Press(
                        onTap: !lit ? () => link.act('streakLight') : null,
                        scale: .92,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: heat),
                          duration: const Duration(milliseconds: 1400),
                          curve: Curves.easeOutBack,
                          builder: (_, h, _) => AspectRatio(
                            aspectRatio: .78,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: const Alignment(0, .25),
                                  radius: .5,
                                  colors: [
                                    const Color(0xFFFF6A1A).withValues(alpha: .32 * h.clamp(0, 1)),
                                    const Color(0xFFFF6A1A).withValues(alpha: 0),
                                  ],
                                ),
                              ),
                              child: CustomPaint(painter: FlamePainter(h)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      lit ? '¡Encendida hoy!' : 'Toca la llama al volver del gimnasio',
                      style: t(15, lit ? p.orange : p.label2, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox.square(dimension: 10),
            Expanded(
              child: Tile(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('$count', style: t(80, p.label, weight: FontWeight.w800, height: 80)),
                        const SizedBox(width: 10),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(count == 1 ? 'día' : 'días', style: t(22, p.label, weight: FontWeight.w700)),
                              Text('seguidos', style: t(15, p.label2)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: ShapeDecoration(color: chip.withValues(alpha: .2), shape: const StadiumBorder()),
                            child: Text(
                              st?.s('status') ?? 'Leyendo tu racha…',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t(14, const Color(0xFFFFFFFF), weight: FontWeight.w600),
                            ),
                          ),
                        ),
                        if (lit) ...[
                          const SizedBox(width: 6),
                          Press(
                            onTap: () => link.act('streakOut'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                              child: Text('Apagar hoy', style: t(14, p.label2, weight: FontWeight.w500)),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    caps('Esta semana', p, color: p.orange, icon: CupertinoIcons.flame_fill),
                    const SizedBox(height: 6),
                    Tile(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                      radius: 18,
                      color: const Color(0xFF1F1F22),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var i = 0; i < 7; i++)
                            Builder(
                              builder: (_) {
                                final day = monday.add(Duration(days: i));
                                final iso = _iso(day);
                                final isOn = on.contains(iso);
                                final isToday = day == today;
                                final future = day.isAfter(today);
                                return Press(
                                  onTap: future ? null : () => link.act(isOn ? 'streakOut' : 'streakLight', iso),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isOn ? const Color(0x38FF7A1A) : Color.fromRGBO(255, 255, 255, future ? .03 : .07),
                                          border: isToday ? Border.all(color: isOn ? p.orange : const Color(0xB3FFFFFF), width: 2) : null,
                                        ),
                                        child: isOn
                                            ? Padding(
                                                padding: const EdgeInsets.fromLTRB(9, 6, 9, 7),
                                                child: CustomPaint(painter: FlamePainter(1)),
                                              )
                                            : null,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        _days[i],
                                        style: t(11, isToday ? p.label : p.label2, weight: isToday ? FontWeight.w700 : FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: 'Mejor ', style: t(14, p.label2)),
                          TextSpan(
                            text: '${st?.i('best') ?? 0} ${(st?.i('best') ?? 0) == 1 ? 'día' : 'días'}',
                            style: t(14, p.label, weight: FontWeight.w700),
                          ),
                          TextSpan(text: '  ·  ', style: t(14, p.label3)),
                          TextSpan(
                            text: '${st?.i('total') ?? 0} ',
                            style: t(14, p.label, weight: FontWeight.w700),
                          ),
                          TextSpan(text: (st?.i('total') ?? 0) == 1 ? 'entreno' : 'entrenos', style: t(14, p.label2)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
