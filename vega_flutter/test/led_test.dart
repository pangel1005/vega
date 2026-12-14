// Capturas del inicio «Panel LED» a 800 × 360 dp (en la mesilla) y 360 × 800 (en la mano), con datos inventados, y que sus
// toques llegan a Kotlin. Se guardan en `test/capturas/` con `flutter test --update-goldens`.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:vega_flutter/led.dart';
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
  ],
  'camera': {'available': true, 'on': false},
  'reply': {'who': '', 'line': '', 'bad': false},
  'pc': {'load': 21, 'temp': 62, 'ram': 0.73, 'calm': true},
  'now': 'music',
  'media': {'title': 'Costa Azul', 'artist': 'Luces de Neón', 'playing': true, 'pos': 97.0, 'dur': 213.0},
  'upcoming': [
    {'kind': 'reminder', 'text': 'tu entrega «Práctica 3: árboles binarios» vence pronto', 'left': '1:11:00', 'leftS': 4260},
  ],
  'quick': [
    {'id': 'off', 'label': 'Apagar PC', 'icon': 'power', 'color': 'red'},
    {'id': 'mute', 'label': 'Silenciar', 'icon': 'mute', 'color': 'orange'},
  ],
  'settings': {'home': 'led', 'standby': true, 'tiles': <String>[], 'allTiles': <Map<String, dynamic>>[]},
};

void main() {
  setUpAll(() async {
    await LiquidGlassWidgets.initialize();
    await Pompa.preload();
    await _font('Inter', 'assets/fonts/Inter.ttf');
    await _font('packages/cupertino_icons/CupertinoIcons', _pubFile('cupertino_icons', 'assets/CupertinoIcons.ttf'));
  });

  /// Los textos se pasan a puntos fuera del reloj falso de la prueba: se espera a que estén y se vuelve a pintar.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future.wait(DotFont.pending.toList()).timeout(const Duration(seconds: 5), onTimeout: () => []));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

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
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    return link;
  }

  Future<void> both(WidgetTester tester, String name, Map<String, dynamic> state, {Future<void> Function(Link)? then}) async {
    for (final portrait in [false, true]) {
      final link = await show(tester, state, portrait: portrait);
      if (then != null) {
        await then(link);
        await settle(tester);
      }
      // Que la cinta acabe su cortinilla.
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(find.byType(VegaApp), matchesGoldenFile('capturas/${portrait ? 'V' : 'F'}_led_$name.png'));
      await tester.pumpWidget(const SizedBox());
    }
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
  testWidgets('escuchando', (t) => both(t, 'escucha', {..._base(), 'mood': 'LISTEN', 'moodLabel': 'Te escucho'}));
  testWidgets(
    'llega un aviso',
    (t) => both(
      t,
      'aviso',
      _base(),
      then: (link) async {
        link.set({
          ...link.state.m,
          'notes': 4,
          'noteList': [
            {'id': 9, 'app': 'WhatsApp', 'title': 'Marta', 'body': '¿Vienes?', 'fresh': true},
            ...(_base()['noteList'] as List),
          ],
        });
        await t.pump();
      },
    ),
  );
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
    'dormida',
    (t) => both(t, 'dormida', {
      ..._base(),
      'mood': 'SLEEP',
      'sleep': {'message': 'Dormida · toca la pantalla para despertarme', 'manual': true, 'next': 'Práctica 3 · 22:59', 'canWakePc': false},
    }),
  );

  testWidgets('los toques llegan a Kotlin', (tester) async {
    final calls = <(String, Object?)>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('vega/ui'), (call) async {
      final a = call.arguments;
      if (call.method == 'act' && a is Map) calls.add((a['name'] as String, a['arg']));
      return null;
    });
    await show(tester, _base());
    // La cara: hablar con Vega.
    await tester.tapAt(const Offset(150, 150));
    await tester.tap(find.bySemanticsLabel('Avisos'));
    await tester.tap(find.bySemanticsLabel('Más acciones'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.bySemanticsLabel('Gastos'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.bySemanticsLabel('Más acciones'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.bySemanticsLabel('Dormir'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls.map((c) => c.$1), containsAllInOrder(['face', 'notes', 'open', 'sleep']));
    expect(calls.firstWhere((c) => c.$1 == 'open').$2, 'gastos');
  });
}
