// Capturas del inicio «Bento» a 800 × 360 dp (en la mesilla) y 360 × 800 (en la mano), con datos inventados: en reposo, con
// un aviso que acaba de llegar (el bloque del color de la app), con el «+» abierto y dormida; y que sus toques llegan a Kotlin.
// Se guardan en `test/capturas/` con `flutter test --update-goldens`.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:vega_flutter/paginas.dart' show fromPerson, initials, onlyEmoji, personColor;
import 'package:vega_flutter/bento.dart' show bentoDefault, bentoLayout, faceScene;
import 'package:vega_flutter/link.dart';
import 'package:vega_flutter/main.dart';
import 'package:vega_flutter/pompa.dart';
import 'package:vega_flutter/robot.dart';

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
  'settings': {'home': 'bento', 'standby': true, 'dress': true, 'tiles': <String>[], 'allTiles': <Map<String, dynamic>>[]},
};

void main() {
  setUpAll(() async {
    await LiquidGlassWidgets.initialize();
    await Pompa.preload();
    await Robot.preload();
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
    // Varios cuadros (no uno largo): la cara anima paso a paso, como en el teléfono.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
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

  testWidgets('el bloque se abre hasta ser su pantalla, con Vega arriba', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('vega/ui'), (call) async => null);
    for (final portrait in [false, true]) {
      final link = await show(tester, _base(), portrait: portrait);
      final v = portrait ? 'V' : 'F';
      await tester.tap(find.bySemanticsLabel(RegExp('^El PC')));
      // Lo que haría Kotlin al recibir «mesa».
      link.set({...link.state.m, 'page': 'mesa'});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      await expectLater(find.byType(VegaApp), matchesGoldenFile('capturas/${v}_bento_abre.png'));
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.bySemanticsLabel(RegExp('^Vega: ')), findsOneWidget);
      await expectLater(find.byType(VegaApp), matchesGoldenFile('capturas/${v}_bento_abierta.png'));
      // Kotlin la cierra (el «atrás» de Android): vuelve a encogerse hasta el bloque.
      link.set({...link.state.m, 'page': ''});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Mesa'), findsNothing);
      // Y la píldora de Vega se va con ella.
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester
            .widget<AnimatedOpacity>(find.ancestor(of: find.bySemanticsLabel(RegExp('^Vega: ')), matching: find.byType(AnimatedOpacity)))
            .opacity,
        0,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    }
  });

  testWidgets(
    'editar el inicio',
    (t) => both(
      t,
      'editar',
      _base(),
      then: (link) async {
        await t.longPress(find.bySemanticsLabel(RegExp('^Jueves')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
      },
    ),
  );
  testWidgets(
    'elegir qué enseña un bloque',
    (t) => both(
      t,
      'elegir',
      _base(),
      then: (link) async {
        await t.longPress(find.bySemanticsLabel(RegExp('^Jueves')));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.bySemanticsLabel(RegExp('^El PC')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
      },
    ),
  );
  testWidgets('editando: cambiar, agrandar y arrastrar se guarda en Kotlin', (tester) async {
    final saved = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('vega/ui'), (call) async {
      final a = call.arguments;
      if (call.method == 'act' && a is Map && a['name'] == 'bento') saved.add(a['arg'] as String);
      return null;
    });
    await show(tester, _base());
    await tester.longPress(find.bySemanticsLabel(RegExp('^Jueves')));
    await tester.pump(const Duration(milliseconds: 400));
    // El PC pasa a ser Gastos.
    await tester.tap(find.bySemanticsLabel(RegExp('^El PC')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.bySemanticsLabel('Gastos'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(saved.last, 'clock,vega,next,now,f:gym,f:gastos,avisos');
    // Elegir Vega para la hora: se cambian de sitio.
    await tester.tap(find.bySemanticsLabel(RegExp('^Jueves')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.bySemanticsLabel('Vega'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(saved.last, 'vega,clock,next,now,f:gym,f:gastos,avisos');
    // Arrastrar la música sobre los avisos.
    final from = tester.getCenter(find.bySemanticsLabel(RegExp('^Costa Azul')));
    final to = tester.getCenter(find.bySemanticsLabel('3 avisos'));
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 50));
    await g.moveBy(const Offset(0, 20));
    await tester.pump();
    await g.moveTo(to);
    await tester.pump();
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(saved.last, 'vega,clock,next,avisos,f:gym,f:gastos,now');
    await tester.tap(find.bySemanticsLabel('Listo'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.bySemanticsLabel('Listo'), findsNothing);
    expect(bentoLayout('basura'), bentoDefault);
  });

  testWidgets(
    'estudiando: el Pomodoro pasa al bloque grande',
    (t) => both(t, 'estudio', {
      ..._base(),
      'studyNow': {'phase': 'focus', 'course': 'Estructuras de datos', 'left': 1103, 'length': 1500},
    }),
  );
  testWidgets(
    'jugando: el marcador de la partida',
    (t) => both(t, 'partida', {
      ..._base(),
      'now': 'game',
      'game': {'name': 'Rocket League', 'session': '0:42:10'},
      'matchNow': {
        'title': 'Clasificatoria 3 contra 3',
        'score': '3 – 2',
        'colors': ['#2E86FF', '#FF8A00'],
        'clock': '3:12',
      },
    }),
  );
  testWidgets(
    'los buenos días',
    (t) => both(
      t,
      'buenosdias',
      _base(),
      then: (link) async {
        link.set({
          ...link.state.m,
          'morning': {
            'id': 7,
            'text':
                'Buenos días. Hoy es jueves 22 de octubre. Hoy tienes: llamar al dentista a las 10:00. '
                'Entregas próximas: «Práctica 3: árboles binarios», hoy a las 23:59. Llevas 4 días de racha en el gimnasio: hoy toca pierna. '
                'Hoy 29 grados y sol, sin lluvia. Y 3 avisos sin leer en el PC.',
          },
        });
        await t.pump();
        await t.pump(const Duration(milliseconds: 900));
      },
    ),
  );

  testWidgets(
    'Vega programando contigo (gafas, mira al teclado)',
    (t) => both(t, 'escena_codigo', {
      ..._base(),
      'media': {'title': 'Costa Azul', 'artist': 'Luces de Neón', 'playing': false, 'pos': 97.0, 'dur': 213.0},
      'activity': {'kind': 'code', 'idle': 1},
    }),
  );
  test('qué escena ve Vega en el PC', () {
    J st(Map<String, dynamic> extra) => J({..._base(), ...extra});
    const quiet = {'playing': false, 'title': 'x'};
    expect(faceScene(st({'pcLink': false})), 'offline');
    expect(faceScene(st({})), 'music');
    expect(
      faceScene(
        st({
          'media': quiet,
          'activity': {'kind': 'browser', 'idle': 5},
        }),
      ),
      'browse',
    );
    expect(
      faceScene(
        st({
          'media': quiet,
          'activity': {'kind': 'code', 'idle': 1},
        }),
      ),
      'typing',
    );
    expect(
      faceScene(
        st({
          'media': quiet,
          'activity': {'kind': 'code', 'idle': 200},
        }),
      ),
      'bored',
    );
    expect(
      faceScene(
        st({
          'activity': {'kind': 'locked', 'idle': 0},
        }),
      ),
      'away',
    );
    expect(faceScene(st({'now': 'game'})), 'game');
    expect(
      faceScene(
        st({
          'studyNow': {'phase': 'break'},
        }),
      ),
      'break',
    );
    expect(
      faceScene(
        st({
          'pc': {'load': 97, 'temp': 60, 'ram': .5, 'calm': false},
        }),
      ),
      'strain',
    );
    expect(faceScene(st({'media': quiet, 'clock': '03:10'})), 'sleepy');
  });
  test('la cara de quien escribe y los emojis', () {
    expect(onlyEmoji('😂'), isTrue);
    expect(onlyEmoji('❤️❤️ 👍🏽'), isTrue);
    expect(onlyEmoji('👨‍👩‍👧'), isTrue);
    expect(onlyEmoji('jaja 😂'), isFalse);
    expect(onlyEmoji('123'), isFalse);
    expect(onlyEmoji(''), isFalse);
    expect(initials('Ana López'), 'AL');
    expect(initials('marta'), 'M');
    expect(personColor('Ana'), personColor('ana'));
    expect(fromPerson(J({'title': 'Marta'}), 'WhatsApp'), isTrue);
    expect(fromPerson(J({'title': 'WhatsApp'}), 'WhatsApp'), isFalse);
    expect(fromPerson(J({'title': 'Nuevo vídeo'}), 'YouTube'), isFalse);
    expect(fromPerson(J({'title': 'Luis', 'photo': 'note:x'}), 'Correo'), isTrue);
  });
}
