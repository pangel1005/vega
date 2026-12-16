// La pantalla de Vega con aspecto «Cristal», dibujada con Flutter dentro de la app de Android (ver `ui3/FlutterBridge.kt`).

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'ambiente.dart';
import 'bento.dart';
import 'gastos.dart';
import 'home.dart';
import 'ios.dart';
import 'led.dart';
import 'link.dart';
import 'moodle.dart';
import 'morph.dart';
import 'paginas.dart';
import 'peek.dart';
import 'settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Prepara los sombreadores del cristal líquido antes del primer cuadro (si no, el primer cristal parpadea).
  await LiquidGlassWidgets.initialize();
  runApp(
    LiquidGlassWidgets.wrap(
      // Baja la calidad del cristal solo si el teléfono se calienta o no llega a tiempo a cada cuadro.
      adaptiveQuality: true,
      respectSystemAccessibility: true,
      child: VegaApp(link: Link()),
    ),
  );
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
          // Encima de todas las pantallas, la pompa del inicio «Ambiente» (para que pueda irse a la isla de arriba).
          // ignore: deprecated_member_use
          builder: (context, child) => CupertinoUiCompatibilityBridge(
            child: Stack(
              children: [
                child!,
                PompaStage(link: link),
                // Con el «Bento», la carita de Vega arriba en las pantallas que se abren.
                VegaPeek(link: link),
              ],
            ),
          ),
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

  /// Mientras hay algo encima (una pantalla o Ajustes), el inicio se congela en una foto: la transición solo mueve
  /// imágenes y la gráfica no recalcula el cristal ni la cara en cada cuadro. Así va fluida en el Redmi.
  final _snapshot = SnapshotController();
  int _covers = 0;

  void _cover() {
    _covers++;
    stage.covers = _covers;
    stage.poke();
    if (_covers == 1) {
      _snapshot.allowSnapshotting = true;
      setState(() {});
    }
  }

  void _uncover() {
    if (_covers == 0) return;
    _covers--;
    stage.covers = _covers;
    stage.poke();
    if (_covers == 0) {
      _snapshot.allowSnapshotting = false;
      setState(() {});
    }
  }

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    // Empieza sin nada encima (la capa de la pompa lo lleva en `stage`).
    stage.covers = 0;
    stage.noting.value = false;
    link.addListener(_sync);
  }

  @override
  void dispose() {
    link.removeListener(_sync);
    _snapshot.dispose();
    super.dispose();
  }

  /// La pantalla abierta encima del inicio («gastos», «moodle»), como en Kotlin.
  String _page = '';

  /// Las pantallas (Gastos, Moodle) también las abre y cierra Kotlin. Entran con la transición de iOS: llegan desde la
  /// derecha y se vuelve deslizando desde el borde izquierdo (o con el botón redondo de «atrás»).
  void _syncPage() {
    final want = link.state.s('page');
    if (want == _page) return;
    final nav = Navigator.of(context);
    if (_page.isNotEmpty) nav.popUntil((r) => r.isFirst);
    _page = want;
    final Widget? page = switch (want) {
      'gastos' => GastosPage(link: link),
      'moodle' => MoodlePage(link: link),
      'avisos' => AvisosPage(link: link),
      'musica' => MusicaPage(link: link),
      'juego' => JuegoPage(link: link),
      'mesa' => MesaPage(link: link),
      'chat' => ChatPage(link: link),
      'estudio' => EstudioPage(link: link),
      'gimnasio' => GimnasioPage(link: link),
      _ => null,
    };
    if (page == null) return;
    _cover();
    // Con el «Bento», la pantalla crece desde el bloque que se tocó; si no, llega desde la derecha como en iOS.
    final from = link.state.o('settings')?.s('home') == 'bento' ? Morph.take() : null;
    final PageRoute<void> route = from == null
        ? CupertinoPageRoute<void>(builder: (_) => page)
        : MorphRoute<void>(builder: (_) => page, from: from.$1, color: from.$2);
    nav.push(route).then((_) {
      _uncover();
      if (_page == want) {
        _page = '';
        // Se cerró aquí (atrás o deslizando): Kotlin tiene que saberlo.
        if (link.state.s('page') == want) link.act('close');
      }
    });
  }

  /// La hoja de Ajustes la abre y la cierra Kotlin (para que el botón «atrás» de Android también la cierre).
  void _sync() {
    _syncPage();
    final want = link.state.b('sheet');
    if (want && !_sheetOpen) {
      _sheetOpen = true;
      _cover();
      // Una hoja de iOS: sube, y el inicio se encoge detrás con las esquinas redondeadas.
      Navigator.of(context).push(CupertinoSheetRoute<void>(scrollableBuilder: (_, _) => Settings(link: link))).then((_) {
        _uncover();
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
        child: Opacity(
          opacity: (1 - link.state.d('fade')).clamp(0, 1),
          // Tapado: sin relojes (la cara se queda quieta) y pintado como una foto.
          child: TickerMode(
            enabled: _covers == 0,
            child: SnapshotWidget(
              controller: _snapshot,
              // El «Bento» (por defecto), el «Panel LED», «Ambiente» o el panel de tarjetas, según Ajustes.
              child: link.state.o('settings')?.s('home') == 'led'
                  ? LedHome(link: link)
                  : link.state.o('settings')?.s('home') == 'bento'
                  ? BentoHome(link: link)
                  : link.state.o('settings')?.b('standby') ?? true
                  ? Ambiente(link: link)
                  : Home(link: link, p: p),
            ),
          ),
        ),
      ),
    );
  }
}
