// La pantalla de Vega con aspecto «Cristal», dibujada con Flutter dentro de la app de Android (ver `ui3/FlutterBridge.kt`).

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'home.dart';
import 'ios.dart';
import 'link.dart';
import 'settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Prepara los sombreadores del cristal líquido antes del primer cuadro (si no, el primer cristal parpadea).
  await LiquidGlassWidgets.initialize();
  runApp(LiquidGlassWidgets.wrap(
    // Baja la calidad del cristal solo si el teléfono se calienta o no llega a tiempo a cada cuadro.
    adaptiveQuality: true,
    respectSystemAccessibility: true,
    child: VegaApp(link: Link()),
  ));
}

class VegaApp extends StatelessWidget {
  const VegaApp({super.key, required this.link});
  final Link link;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: link,
      builder: (context, _) {
        final night = link.state.b('night');
        return CupertinoApp(
          debugShowCheckedModeBanner: false,
          title: 'Vega',
          theme: CupertinoThemeData(
            brightness: night ? Brightness.dark : Brightness.light,
            textTheme: CupertinoTextThemeData(textStyle: t(17, night ? const Color(0xFFFFFFFF) : const Color(0xFF000000))),
          ),
          // Para que los controles de cristal lean los colores de `cupertino_ui` (lo pide `liquid_glass_widgets` mientras
          // sigue con el Cupertino de Flutter).
          // ignore: deprecated_member_use
          builder: (context, child) => CupertinoUiCompatibilityBridge(child: child!),
          home: HomePage(link: link),
        );
      },
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.link});
  final Link link;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _sheetOpen = false;

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    link.addListener(_sync);
  }

  @override
  void dispose() {
    link.removeListener(_sync);
    super.dispose();
  }

  /// La hoja de Ajustes la abre y la cierra Kotlin (para que el botón «atrás» de Android también la cierre).
  void _sync() {
    final want = link.state.b('sheet');
    if (want && !_sheetOpen) {
      _sheetOpen = true;
      // Una hoja de iOS: sube, y el inicio se encoge detrás con las esquinas redondeadas.
      Navigator.of(context).push(CupertinoSheetRoute<void>(scrollableBuilder: (_, _) => Settings(link: link))).then((_) {
        _sheetOpen = false;
        // Se cerró aquí (deslizando hacia abajo u «OK»): Kotlin tiene que saberlo.
        if (link.state.b('sheet')) link.act('more', false);
      });
    } else if (!want && _sheetOpen) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = link.state.b('night') ? Ios.dark : Ios.day;
    return ListenableBuilder(
      listenable: link,
      builder: (context, _) => CupertinoPageScaffold(
        backgroundColor: const Color(0xFF000000),
        child: Opacity(opacity: (1 - link.state.d('fade')).clamp(0, 1), child: Home(link: link, p: p)),
      ),
    );
  }
}
