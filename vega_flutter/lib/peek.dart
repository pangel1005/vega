// Con el inicio «Bento», Vega no se queda en el inicio cuando se abre otra pantalla: baja una píldora negra arriba en el
// centro con su esfera pequeña (la misma cara, que reacciona igual) y lo que está haciendo. Un toque le habla; dejar el
// dedo encima la acaricia.

import 'package:cupertino_ui/cupertino_ui.dart';

import 'bento.dart' show faceScene;
import 'face.dart';
import 'home.dart' show moodColor;
import 'ios.dart';
import 'link.dart';

class VegaPeek extends StatefulWidget {
  const VegaPeek({super.key, required this.link});
  final Link link;

  @override
  State<VegaPeek> createState() => _VegaPeekState();
}

class _VegaPeekState extends State<VegaPeek> {
  final react = ValueNotifier<(int, String)>((0, ''));

  void poke(String kind) => react.value = (react.value.$1 + 1, kind);

  @override
  void dispose() {
    react.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.link,
    builder: (context, _) {
      final link = widget.link;
      final s = link.state;
      final mood = s.s('mood');
      final on = s.o('settings')?.s('home') == 'bento' && s.s('page').isNotEmpty && mood != 'SLEEP';
      final size = MediaQuery.sizeOf(context);
      final portrait = size.height > size.width;
      final inset = s.safe(context);
      const p = Ios.dark;
      final glow = s.b('confirming') ? p.red : moodColor(mood, p, null);
      final face = s.o('face') ?? const J({});
      final text = switch (mood) {
        'LISTEN' => 'Te escucho',
        'THINK' => 'Pensando…',
        _ => s.s('moodLabel').isEmpty ? 'Vega' : s.s('moodLabel'),
      };
      return Positioned(
        left: 0,
        right: s.d('railInset'),
        top: inset.top + (portrait ? 12 : 14),
        child: Align(
          alignment: Alignment.topCenter,
          // Fuera de las pantallas se esconde hacia arriba.
          child: Builder(
            builder: (context) => IgnorePointer(
              ignoring: !on,
              child: AnimatedSlide(
                offset: on ? Offset.zero : const Offset(0, -1.8),
                duration: Duration(milliseconds: on ? 650 : 300),
                curve: on ? Curves.easeOutBack : Curves.easeIn,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 250),
                  opacity: on ? 1 : 0,
                  child: Semantics(
                    button: true,
                    label: 'Vega: $text',
                    excludeSemantics: true,
                    child: Press(
                      onTap: () {
                        poke('poke');
                        link.act('face');
                      },
                      onLong: () => poke('pet'),
                      child: Container(
                        height: 40,
                        constraints: const BoxConstraints(maxWidth: 240),
                        padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
                        decoration: ShapeDecoration(
                          color: const Color(0xFF000000),
                          shape: const StadiumBorder(side: BorderSide(color: Color(0xFF2C2C2E))),
                          shadows: [BoxShadow(color: glow.withValues(alpha: .25), blurRadius: 18)],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              width: 32,
                              height: 32,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  center: const Alignment(-.3, -.35),
                                  colors: [lighter(glow, .45), glow, Color.lerp(glow, const Color(0xFF000000), .55)!],
                                  stops: const [0, .45, 1],
                                ),
                              ),
                              // Escondida, la cara se para (pero la píldora sí puede animarse al irse).
                              child: TickerMode(
                                enabled: on,
                                child: Face(
                                  mood: mood,
                                  scene: faceScene(s),
                                  ink: const Color(0xFFFFFFFF),
                                  night: true,
                                  hot: face.b('hot'),
                                  low: face.b('low'),
                                  game: face.b('game'),
                                  pulse: link.pulse,
                                  glance: link.glance,
                                  react: react,
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Flexible(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                child: Text(
                                  text,
                                  key: ValueKey(text),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t(13, const Color(0xFFE5E5EA), weight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ],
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
  );
}
