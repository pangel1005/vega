// Las piezas de iOS que usa todo el aspecto «Cristal»: colores del sistema, la letra, los símbolos, el material de los widgets
// (desenfoque de verdad del fondo) y el icono de app con esquinas continuas.

import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'link.dart';

/// Los colores del sistema de iOS, de día o de noche.
class Ios {
  const Ios._(this.night);
  final bool night;

  static const day = Ios._(false);
  static const dark = Ios._(true);

  Color get label => night ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  Color get label2 => night ? const Color(0x99EBEBF5) : const Color(0xB83C3C43);
  Color get label3 => night ? const Color(0x4DEBEBF5) : const Color(0x733C3C43);
  Color get separator => night ? const Color(0x5C545458) : const Color(0x333C3C43);
  Color get fill => night ? const Color(0x3D787880) : const Color(0x29767680);

  /// El velo de los widgets de la pantalla de inicio: casi opaco, sobre el fondo desenfocado.
  Color get widget => night ? const Color(0x8C1C1C1E) : const Color(0xB8FFFFFF);

  /// Los paneles de contenido (widgets, notificación): casi opacos, sin desenfoque.
  Color get panel => night ? const Color(0xD91C1C1E) : const Color(0xE6F7F7FA);

  /// El fondo de una lista agrupada (Ajustes) y sus tarjetas.
  Color get grouped => night ? const Color(0xFF000000) : const Color(0xFFF2F2F7);

  /// De noche, el gris de los bloques del inicio «Bento».
  Color get card => night ? const Color(0xFF151517) : const Color(0xFFFFFFFF);

  /// El borde fino de los bloques (solo de noche: de día no hace falta).
  Color get edge => night ? const Color(0xFF232326) : const Color(0x00000000);

  Color get blue => night ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);
  Color get green => night ? const Color(0xFF30D158) : const Color(0xFF34C759);
  Color get orange => night ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);
  Color get red => night ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
  Color get yellow => night ? const Color(0xFFFFD60A) : const Color(0xFFFFCC00);
  Color get purple => night ? const Color(0xFFBF5AF2) : const Color(0xFFAF52DE);
  Color get pink => night ? const Color(0xFFFF375F) : const Color(0xFFFF2D55);
  Color get teal => night ? const Color(0xFF40C8E0) : const Color(0xFF30B0C7);
  Color get indigo => night ? const Color(0xFF5E5CE6) : const Color(0xFF5856D6);
  Color get gray => const Color(0xFF8E8E93);

  /// El color de un botón según el nombre que lleva en la configuración del PC.
  Color tone(String name) => switch (name) {
    'red' => red,
    'amber' => yellow,
    'green' => green,
    'teal' => teal,
    _ => orange,
  };
}

/// La letra: Inter (libre, la más parecida a la de Apple), con su tamaño óptico: los titulares más apretados.
TextStyle t(double size, Color color, {FontWeight weight = FontWeight.w400, double? height, bool shadow = false}) {
  final w = weight.value.toDouble();
  final track = size >= 40
      ? -0.022
      : size >= 20
      ? -0.018
      : size >= 15
      ? -0.012
      : 0.0;
  return TextStyle(
    fontFamily: 'Inter',
    fontSize: size,
    color: color,
    fontWeight: weight,
    fontVariations: [ui.FontVariation('wght', w), ui.FontVariation('opsz', size >= 20 ? 32 : 14)],
    letterSpacing: size * track,
    height: height == null ? null : height / size,
    shadows: shadow ? const [Shadow(color: Color(0x40000000), offset: Offset(0, 1.5), blurRadius: 10)] : null,
  );
}

/// Los símbolos de iOS (de `cupertino_icons`, con licencia MIT) para cada icono que manda el PC.
IconData symbol(String name) => switch (name) {
  'power' => CupertinoIcons.power,
  'restart' => CupertinoIcons.arrow_clockwise,
  'sleep' => CupertinoIcons.moon_fill,
  'lock' => CupertinoIcons.lock_fill,
  'record' => CupertinoIcons.largecircle_fill_circle,
  'screenshot' => CupertinoIcons.viewfinder,
  'mute' => CupertinoIcons.speaker_slash_fill,
  'volume-up' => CupertinoIcons.speaker_3_fill,
  'volume-down' => CupertinoIcons.speaker_1_fill,
  'play' => CupertinoIcons.playpause_fill,
  'play-solid' => CupertinoIcons.play_fill,
  'pause' => CupertinoIcons.pause_fill,
  'prev' => CupertinoIcons.backward_fill,
  'next' => CupertinoIcons.forward_fill,
  'mic' => CupertinoIcons.mic_fill,
  'camera' => CupertinoIcons.video_camera_solid,
  'gear' => CupertinoIcons.gear_alt_fill,
  'sliders' => CupertinoIcons.slider_horizontal_3,
  'chip' => CupertinoIcons.desktopcomputer,
  'cap' => CupertinoIcons.doc_text_fill,
  'wallet' => CupertinoIcons.creditcard_fill,
  'book' => CupertinoIcons.book_fill,
  'flame' => CupertinoIcons.flame_fill,
  'check' => CupertinoIcons.checkmark_alt,
  'note' => CupertinoIcons.music_note_2,
  'pad' => CupertinoIcons.game_controller_solid,
  'app' => CupertinoIcons.square_grid_2x2_fill,
  'more' => CupertinoIcons.ellipsis,
  'cancel' => CupertinoIcons.xmark,
  'stop' => CupertinoIcons.stop_fill,
  'timer' => CupertinoIcons.timer,
  'bell' => CupertinoIcons.bell_fill,
  'thermo' => CupertinoIcons.thermometer,
  'memory' => CupertinoIcons.square_stack_3d_up_fill,
  'cpu' => CupertinoIcons.gauge,
  'pencil' => CupertinoIcons.pencil,
  _ => CupertinoIcons.circle_fill,
};

/// Esquinas continuas de iOS (la curva que no se nota dónde empieza).
ShapeBorder squircle(double r) => RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r));

/// Un bloque del estilo «Bento»: esquinas continuas de 22 y, de noche, un borde fino.
ShapeBorder block(Ios p, [double r = 22]) => RoundedSuperellipseBorder(
  borderRadius: BorderRadius.circular(r),
  side: BorderSide(color: p.edge),
);

/// La etiqueta de arriba de un bloque «Bento»: un símbolo y unas palabras en su color.
Widget blockLabel(IconData? icon, String text, Color c) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    if (icon != null) ...[Icon(icon, size: 14, color: c), const SizedBox(width: 5)],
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

/// El material de iOS 26. Como manda Apple, el cristal líquido (`liquid_glass_widgets`, que refracta lo de detrás) va solo en
/// lo que flota: el dock, la cápsula de estado, los botones. El contenido (widgets, notificación) va en un panel casi opaco,
/// sin desenfoque: así se lee mejor y, sobre todo, no obliga a la gráfica a recalcular el cristal de media pantalla en cada
/// cuadro (en el Redmi eso hacía que todo fuera a tirones).
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.p,
    required this.child,
    this.radius = 24,
    this.color,
    this.padding,
    this.premium = false,
    this.liquid = false,
  });
  final Ios p;
  final Widget child;
  final double radius;
  final Color? color;
  final EdgeInsets? padding;

  /// La calidad alta (refracción con dispersión): solo para el dock.
  final bool premium;

  /// Cristal líquido de verdad (si no, panel casi opaco).
  final bool liquid;

  @override
  Widget build(BuildContext context) {
    if (premium || liquid) {
      return GlassContainer(
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        quality: premium ? GlassQuality.premium : GlassQuality.standard,
        settings: LiquidGlassSettings(glassColor: color ?? p.widget, blur: 14, thickness: 18, saturation: 1.6, lightIntensity: 0.6),
        padding: padding,
        child: child,
      );
    }
    return Container(
      padding: padding,
      decoration: ShapeDecoration(
        color: color ?? p.panel,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
          // El filo de luz de los widgets de iOS 26, muy fino.
          side: BorderSide(color: p.night ? const Color(0x1FFFFFFF) : const Color(0x66FFFFFF), width: 0.8),
        ),
        shadows: p.night ? null : const [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: child,
    );
  }
}

Color lighter(Color c, [double f = 0.22]) => Color.lerp(c, const Color(0xFFFFFFFF), f)!;

/// Un icono de app: un degradado suave de su color con esquinas continuas y el símbolo en blanco (o la imagen de la app).
class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.icon, required this.color, this.size = 54, this.image, this.imageColor});
  final String icon;
  final Color color;
  final double size;
  final ImageProvider? image;

  /// El color del borde del dibujo de la app: rellena las esquinas para que el logo llegue al borde, como un icono de verdad.
  final Color? imageColor;

  @override
  Widget build(BuildContext context) {
    final art = image != null;
    final base = art ? (imageColor ?? const Color(0xFF1C1C1E)) : color;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        shape: squircle(size * 0.225),
        // Los iconos de iOS: un degradado suave de arriba (algo más claro) a abajo; los logos, planos.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: art ? [base, base] : [lighter(color), color],
        ),
        shadows: const [BoxShadow(color: Color(0x2E000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      foregroundDecoration: ShapeDecoration(
        // El brillo de los iconos de iOS 26: un filo de luz fino arriba que se apaga hacia abajo y una luz suave en la esquina.
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(size * 0.225),
          side: BorderSide(color: const Color(0x40FFFFFF), width: size / 70),
        ),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x2EFFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x10000000)],
          stops: [0, 0.4, 0.7, 1],
        ),
      ),
      child: art
          ? Image(image: image!, fit: BoxFit.cover, gaplessPlayback: true, filterQuality: FilterQuality.medium)
          : icon == 'vega'
          ? CustomPaint(painter: VegaEyes(const Color(0xFFFFFFFF)))
          : Center(
              child: Glyph(symbol(icon), size: size * 0.52, color: const Color(0xFFFFFFFF), weight: size / 42),
            ),
    );
  }
}

/// Un símbolo con el grosor de los de iOS. Los de `cupertino_icons` son finos (están pensados para barras); en un icono de
/// app iOS usa los gruesos. Se engorda el trazo con un contorno redondeado del mismo color, y lleva una sombra muy suave.
class Glyph extends StatelessWidget {
  const Glyph(this.icon, {super.key, required this.size, required this.color, this.weight = 1.6, this.shadow = true});
  final IconData icon;
  final double size;
  final Color color;

  /// Cuánto se engorda el trazo (en puntos).
  final double weight;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    TextStyle style(Paint? paint, {List<Shadow>? shadows}) => TextStyle(
      inherit: false,
      fontFamily: icon.fontFamily,
      package: icon.fontPackage,
      fontSize: size,
      height: 1,
      foreground: paint,
      color: paint == null ? color : null,
      shadows: shadows,
    );
    final text = String.fromCharCode(icon.codePoint);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            text,
            style: style(
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = weight
                ..strokeJoin = StrokeJoin.round
                ..color = color,
              shadows: shadow ? const [Shadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1))] : null,
            ),
          ),
          Text(text, style: style(null)),
        ],
      ),
    );
  }
}

/// Los ojos de Vega (dos cápsulas), para su icono.
class VegaEyes extends CustomPainter {
  VegaEyes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, paint = Paint()..color = color;
    final ew = w * 0.17, eh = w * 0.36;
    for (final x in [0.27, 0.56]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * x, w * 0.27, ew, eh), Radius.circular(ew / 2)), paint);
    }
  }

  @override
  bool shouldRepaint(VegaEyes old) => old.color != color;
}

/// Al tocar, se encoge un poco con un muelle y vuelve (como los iconos y los widgets de iOS).
class Press extends StatefulWidget {
  const Press({super.key, required this.child, this.onTap, this.onLong, this.scale = 0.94, this.dim = false});
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLong;
  final double scale;

  /// Además se oscurece un poco (los iconos de app).
  final bool dim;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool down = false;

  bool get live => widget.onTap != null || widget.onLong != null;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: live ? (_) => setState(() => down = true) : null,
      onTapUp: live ? (_) => setState(() => down = false) : null,
      onTapCancel: live ? () => setState(() => down = false) : null,
      // Un toque leve en la mano al pulsar, como los botones del iPhone.
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLong == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              widget.onLong!();
            },
      child: AnimatedScale(
        scale: down ? widget.scale : 1,
        duration: Duration(milliseconds: down ? 90 : 380),
        // Al soltar vuelve con un muelle (se pasa un poco y se asienta), como en iOS.
        curve: down ? Curves.easeOut : const ElasticOutCurve(0.9),
        child: AnimatedOpacity(opacity: widget.dim && down ? 0.75 : 1, duration: const Duration(milliseconds: 90), child: widget.child),
      ),
    );
  }
}

/// Un botón redondo liso (gris de iOS, o de un color), para las cabeceras de las pantallas. Sin cristal: el cristal se vuelve a
/// calcular en cada cuadro mientras algo se mueve en pantalla (la Pompa de la isla), y en el Redmi eso bajaba a 30 cuadros.
class RoundIcon extends StatelessWidget {
  const RoundIcon({
    super.key,
    required this.p,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.iconSize = 19,
    this.color,
    this.ink,
    this.label,
  });
  final Ios p;
  final IconData icon;
  final VoidCallback? onTap;
  final double size, iconSize;
  final Color? color, ink;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Press(
      onTap: onTap,
      scale: .9,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color ?? (p.night ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA)), shape: BoxShape.circle),
        child: Icon(icon, size: iconSize, color: ink ?? p.label),
      ),
    ),
  );
}

/// Si la pantalla está en vertical (el teléfono en la mano, fuera de casa): entonces lo que va lado a lado se apila.
bool tall(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.height > s.width;
}

/// Sin el PC (en la calle): de cuándo es lo guardado de `kind` (tasks, expenses, streak, notifications) y lo que espera a
/// mandarse; vacío con el PC conectado.
String offlineNote(J s, String kind, {bool queue = false}) {
  if (s.b('pcLink')) return '';
  final ago = s.o('savedAgo')?.s(kind) ?? '';
  final n = s.i('queued');
  return [
    ago.isEmpty ? 'sin PC' : 'sin PC · guardado ${ago.startsWith('hace') || ago == 'ahora' ? ago : 'el $ago'}',
    if (queue && n > 0) '$n por mandar',
  ].join(' · ');
}
