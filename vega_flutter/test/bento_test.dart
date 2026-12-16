// Capturas del inicio «Bento» a 800 × 360 dp (en la mesilla) y 360 × 800 (en la mano), con datos inventados: en reposo, con
// un aviso que acaba de llegar (el bloque del color de la app), con el «+» abierto y dormida; y que sus toques llegan a Kotlin.
// Se guardan en `test/capturas/` con `flutter test --update-goldens`.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:vega_flutter/link.dart';
import 'package:vega_flutter/main.dart';
import 'package:vega_flutter/pompa.dart';

Future<void> _font(String family, String path) async {
  final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

String _pubFile(String package, String rel) {
  final config = File('.dart_tool/package_config.json').readAsStringSync();
  final m = RegExp('"name": "$package",\\s*"rootUri": "([^"]+)"').firstMatch(config)!;
  var root = m.group(1)!;
  root = root.startsWith('file:///') ? Uri.parse(root).toFilePath() : '.dart_tool/$root';
  return '$root/$rel';
}

Map<String, dynamic> _base() => {
  'night': true,
  'clock': '21:48',
  'date': 'Jueves 22 oct',
  'mood': 'IDLE',
  'moodLabel': 'Di «Vega»',
  'assistant': 'Vega',
  'canAct': true,
  'mic': true,
  'linked': true,
  'pcLink': true,
  'timer': '',
  'link': '',
  'safe': [0, 0, 47, 0],
  'railInset': 0.0,
  'notes': 3,
  'noteList': [
    {'id': 3, 'app': 'Discord', 'title': 'Ana', 'body': '¿jugamos esta noche?', 'fresh': false},
    {'id': 2, 'app': 'Correo', 'title': 'Tu pedido ha salido', 'body': '', 'fresh': false},
    {'id': 1, 'app': 'Discord', 'title': 'Luis', 'body': 'Ya subí la partida', 'fresh': false},
  ],
  'camera': {'available': true, 'on': false},
  'reply': {'who': '', 'line': '', 'bad': false},
  'pc': {'load': 21, 'temp': 62, 'ram': 0.73, 'calm': true},
  'now': 'music',
  'media': {'title': 'Costa Azul', 'artist': 'Luces de Neón', 'playing': true, 'pos': 97.0, 'dur': 213.0},
  'upcoming': [
    {'kind': 'reminder', 'text': 'tu entrega «Práctica 3: árboles binarios» vence pronto', 'left': '0:40:00', 'leftS': 2400},
  ],
  'tasks': [
    {
      'uid': 't1',
      'title': 'Práctica 3: árboles binarios',
      'course': 'Estructuras de datos',
      'lane': 'today',
      'left': 'hoy 22:59',
      'big': '',
    },
  ],
  'fichas': [
    {'key': 'gym', 'name': 'Racha', 'icon': 'flame', 'value': '4 días', 'sub': 'Hoy toca pierna', 'alert': false},
  ],
  'quick': [
    {'id': 'off', 'label': 'Apagar PC', 'icon': 'power', 'color': 'red'},
    {'id': 'mute', 'label': 'Silenciar', 'icon': 'mute', 'color': 'orange'},
  ],
  'settings': {'home': 'bento', 'standby': true, 'tiles': <String>[], 'allTiles': <Map<String, dynamic>>[]},
};

void main() {
  setUpAll(() async {
    await LiquidGlassWidgets.initialize();
    await Pompa.preload();
    await _font('Inter', 'assets/fonts/Inter.ttf');
    await _font('packages/cupertino_icons/CupertinoIcons', _pubFile('cupertino_icons', 'assets/CupertinoIcons.ttf'));
  });

  Future<Link> show(WidgetTester tester, Map<String, dynamic> state, {bool portrait = false}) async {
    tester.view.physicalSize = portrait ? const Size(720, 1600) : const Size(1600, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final link = Link()
      ..set({
        ...state,
        if (portrait) 'safe': [0, 37, 0, 0],
      });
    await tester.pumpWidget(LiquidGlassWidgets.wrap(child: VegaApp(link: link)));
    await tester.pump(const Duration(milliseconds: 600));
    return link;
  }

  Future<void> both(WidgetTester tester, String name, Map<String, dynamic> state, {Future<void> Function(Link)? then}) async {
    for (final portrait in [false, true]) {
      final link = await show(tester, state, portrait: portrait);
      if (then != null) await then(link);
      await expectLater(find.byType(VegaApp), matchesGoldenFile('capturas/${portrait ? 'V' : 'F'}_bento_$name.png'));
      await tester.pumpWidget(const SizedBox());
      // Que acaben los relojes de los avisos.
      await tester.pump(const Duration(seconds: 6));
    }
  }

  Future<void> arrive(WidgetTester t, Link link) async {
    link.set({
      ...link.state.m,
      'notes': 4,
      'noteList': [
        {'id': 9, 'app': 'WhatsApp', 'title': 'Marta', 'body': 'Hola, ¿vienes luego?', 'fresh': true},
        ...(_base()['noteList'] as List),
      ],
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 900));
  }

  testWidgets('reposo', (t) => both(t, 'reposo', _base()));
  testWidgets(
    'hablando',
    (t) => both(t, 'habla', {
      ..._base(),
      'mood': 'TALK',
      'reply': {'who': '', 'line': 'El PC va bien: procesador al 21 %.', 'bad': false},
    }),
  );
  testWidgets('llega un aviso', (t) => both(t, 'aviso', _base(), then: (link) => arrive(t, link)));
  testWidgets(
    'el «+» abierto',
    (t) => both(
      t,
      'mas',
      _base(),
      then: (link) async {
        await t.tap(find.bySemanticsLabel('Más acciones'));
        await t.pump(const Duration(milliseconds: 400));
      },
    ),
  );
  testWidgets(
    'acariciar a Vega',
    (t) => both(
      t,
      'carino',
      _base(),
      then: (link) async {
        await t.longPress(find.bySemanticsLabel('Hablar con Vega'));
        await t.pump(const Duration(milliseconds: 700));
      },
    ),
  );
  testWidgets(
    'dormida',
    (t) => both(t, 'dormida', {
      ..._base(),
      'mood': 'SLEEP',
      'sleep': {'message': 'Dormida · toca la pantalla para despertarme', 'manual': true, 'next': 'Práctica 3 · 22:59', 'canWakePc': false},
    }),
  );

  testWidgets('el aviso vuelve a «avisos» a los 5 s', (t) async {
    final link = await show(t, _base());
    await arrive(t, link);
    expect(find.text('WhatsApp'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(milliseconds: 500));
    // En grande ya no (el nombre de la app solo sale ahí); el aviso queda como el último, debajo de «4 avisos».
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Hola, ¿vienes luego?'), findsOneWidget);
    expect(find.text('4 avisos'), findsOneWidget);
  });

  testWidgets('los toques llegan a Kotlin', (tester) async {
    final calls = <(String, Object?)>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('vega/ui'), (call) async {
      final a = call.arguments;
      if (call.method == 'act' && a is Map) calls.add((a['name'] as String, a['arg']));
      return null;
    });
    await show(tester, _base());
    await tester.tap(find.bySemanticsLabel('Hablar con Vega'));
    await tester.tap(find.bySemanticsLabel(RegExp('^El PC: Va bien')));
    await tester.tap(find.bySemanticsLabel('Racha: 4 días'));
    await tester.tap(find.bySemanticsLabel('3 avisos'));
    await tester.tap(find.bySemanticsLabel('Más acciones'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.bySemanticsLabel('Gastos'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls.map((c) => c.$1), containsAllInOrder(['face', 'mesa', 'open', 'notes', 'open']));
    expect(calls.where((c) => c.$1 == 'open').map((c) => c.$2), ['gimnasio', 'gastos']);
  });

  testWidgets('la música: deslizar cambia de canción y dejar el dedo pausa', (tester) async {
    final calls = <(String, Object?)>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('vega/ui'), (call) async {
      final a = call.arguments;
      if (call.method == 'act' && a is Map) calls.add((a['name'] as String, a['arg']));
      return null;
    });
    await show(tester, _base());
    final title = find.text('Costa Azul');
    await tester.drag(title, const Offset(-90, 0));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.drag(title, const Offset(90, 0));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.longPress(title);
    await tester.pump(const Duration(milliseconds: 500));
    expect(calls.where((c) => c.$1 == 'media').map((c) => c.$2), ['next', 'previous', 'play_pause']);
    // Ni tocar ni acariciar a Vega con el dedo encima la manda a hablar.
    calls.clear();
    await tester.longPress(find.bySemanticsLabel('Hablar con Vega'));
    await tester.pump(const Duration(seconds: 3));
    expect(calls, isEmpty);
  });
}
