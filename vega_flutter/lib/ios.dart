// Las piezas de iOS que usa todo el aspecto «Cristal»: colores del sistema, la letra, los símbolos, el material de los widgets
// (desenfoque de verdad del fondo) y el icono de app con esquinas continuas.

import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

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

  /// El fondo de una lista agrupada (Ajustes) y sus tarjetas.
  Color get grouped => night ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
  Color get card => night ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);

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
  final track = size >= 40 ? -0.022 : size >= 20 ? -0.018 : size >= 15 ? -0.012 : 0.0;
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

/// El material de los widgets de iOS 26: cristal líquido (`liquid_glass_widgets`, calibrado contra iOS 26/27) con un velo
/// encima para que el texto se lea: refracta el fondo y lleva el brillo del borde.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.p, required this.child, this.radius = 24, this.color, this.padding, this.premium = false});
  final Ios p;
  final Widget child;
  final double radius;
  final Color? color;
  final EdgeInsets? padding;

  /// La calidad alta (refracción con dispersión): solo para lo que flota, como el dock.
  final bool premium;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      shape: LiquidRoundedSuperellipse(borderRadius: radius),
      quality: premium ? GlassQuality.premium : GlassQuality.standard,
      settings: LiquidGlassSettings(glassColor: color ?? p.widget, blur: 14, thickness: 18, saturation: 1.6, lightIntensity: 0.6),
      padding: padding,
      child: child,
    );
  }
}

Color lighter(Color c, [double f = 0.22]) => Color.lerp(c, const Color(0xFFFFFFFF), f)!;

/// Un icono de app: un degradado suave de su color con esquinas continuas y el símbolo en blanco (o la imagen de la app).
class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.icon, required this.color, this.size = 54, this.image});
  final String icon;
  final Color color;
  final double size;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        shape: squircle(size * 0.225),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [lighter(color), color]),
        shadows: const [BoxShadow(color: Color(0x24000000), blurRadius: 6, offset: Offset(0, 1.5))],
      ),
      foregroundDecoration: ShapeDecoration(
        // El brillo de los iconos de iOS 26: un filo de luz arriba a la izquierda que se apaga hacia abajo.
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(size * 0.225),
          side: BorderSide(color: const Color(0x59FFFFFF), width: size / 54),
        ),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x38FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x14000000)],
          stops: [0, 0.45, 0.7, 1],
        ),
      ),
      child: image != null
          ? Image(image: image!, fit: BoxFit.cover, gaplessPlayback: true)
          : icon == 'vega'
              ? CustomPaint(painter: VegaEyes(const Color(0xFFFFFFFF)))
              : Icon(symbol(icon), color: const Color(0xFFFFFFFF), size: size * 0.54, shadows: const [Shadow(color: Color(0x26000000), blurRadius: 3, offset: Offset(0, 1))]),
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

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => down = true),
      onTapUp: (_) => setState(() => down = false),
      onTapCancel: () => setState(() => down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLong,
      child: AnimatedScale(
        scale: down ? widget.scale : 1,
        duration: Duration(milliseconds: down ? 90 : 320),
        curve: down ? Curves.easeOut : Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: widget.dim && down ? 0.75 : 1,
          duration: const Duration(milliseconds: 90),
          child: widget.child,
        ),
      ),
    );
  }
}
