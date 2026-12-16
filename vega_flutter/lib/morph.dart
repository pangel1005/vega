// Los bloques del inicio «Bento» que se abren: al tocar uno, su pantalla crece desde el propio bloque hasta llenarlo todo
// (como abrir una app en el iPhone) y, al volver, se encoge otra vez hasta su sitio. Desde el borde izquierdo se puede
// arrastrar hacia la derecha para cerrarla con el dedo: se va haciendo pequeña camino del bloque.

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cupertino_ui/cupertino_ui.dart';

/// De dónde sale la próxima pantalla: el bloque que se acaba de tocar (su sitio en la pantalla y su color).
class Morph {
  static Rect? _rect;
  static Color _color = const Color(0xFF151517);
  static DateTime _at = DateTime(2000);

  /// Lo apunta el bloque al tocarlo.
  static void from(BuildContext context, Color color) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _rect = box.localToGlobal(Offset.zero) & box.size;
    _color = color;
    _at = DateTime.now();
  }

  /// El bloque tocado hace poco (la pantalla la abre Kotlin un momento después), una sola vez.
  static (Rect, Color)? take() {
    final r = _rect;
    _rect = null;
    if (r == null || DateTime.now().difference(_at) > const Duration(milliseconds: 1500)) return null;
    return (r, _color);
  }
}

/// La pantalla que crece desde un bloque.
class MorphRoute<T> extends PageRoute<T> {
  MorphRoute({required this.builder, required this.from, required this.color});
  final WidgetBuilder builder;
  final Rect from;
  final Color color;

  @override
  bool get opaque => false;
  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 520);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 420);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => builder(context);

  // ── cerrar con el dedo desde el borde izquierdo ──
  double _dragW = 1;

  void _dragStart(DragStartDetails _) {
    navigator?.didStartUserGesture();
  }

  void _dragUpdate(DragUpdateDetails e) {
    controller!.value = (controller!.value - e.delta.dx / _dragW).clamp(0.0, 1.0);
  }

  void _dragEnd(DragEndDetails e) {
    final c = controller!;
    final v = e.velocity.pixelsPerSecond.dx;
    if (v > 600 || (v > -300 && c.value < .7)) {
      navigator?.pop();
    } else {
      c.animateTo(1, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    }
    navigator?.didStopUserGesture();
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final size = MediaQuery.sizeOf(context);
    _dragW = size.width * .8;
    final full = Offset.zero & size;
    // Al abrir, rápido al principio y suave al final; al cerrar, directo a su sitio.
    final curved = CurvedAnimation(parent: animation, curve: Curves.fastEaseInToSlowEaseOut, reverseCurve: Curves.easeInOutCubic);
    return Stack(
      children: [
        // El inicio se oscurece un poco detrás.
        IgnorePointer(
          child: FadeTransition(
            opacity: animation.drive(Tween(begin: 0, end: .55)),
            child: const ColoredBox(color: Color(0xFF000000), child: SizedBox.expand()),
          ),
        ),
        AnimatedBuilder(
          animation: curved,
          builder: (context, child) {
            final raw = animation.value;
            final v = curved.value;
            final rect = Rect.lerp(from, full, v.clamp(0, 1))!;
            final r = lerpDouble(22, 0, math.min(1, raw * 1.4))!;
            final content = ((raw - .12) / .45).clamp(0.0, 1.0);
            return Positioned.fromRect(
              rect: rect,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(r),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: color),
                    // La pantalla, a su tamaño de verdad y escalada para caber en el bloque mientras crece.
                    Opacity(
                      opacity: content,
                      child: FittedBox(
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                        child: SizedBox.fromSize(size: size, child: child),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          child: child,
        ),
        // El borde para arrastrar.
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 22,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: _dragStart,
            onHorizontalDragUpdate: _dragUpdate,
            onHorizontalDragEnd: _dragEnd,
          ),
        ),
      ],
    );
  }
}
