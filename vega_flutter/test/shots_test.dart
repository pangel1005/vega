// Capturas del aspecto «Cristal» de Flutter a 800 × 360 dp (el tamaño del teléfono de Vega en horizontal), con las letras y
// los símbolos de verdad. Se guardan en `test/capturas/` con `flutter test --update-goldens`.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:vega_flutter/link.dart';
import 'package:vega_flutter/main.dart';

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

/// Un logo redondo de prueba (como los que manda el PC para Discord o Spotify): un círculo de color con un dibujo blanco.
Future<Uint8List> _logo(Color color) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawCircle(const Offset(48, 48), 48, Paint()..color = color);
  c.drawRRect(RRect.fromLTRBR(26, 34, 70, 62, const Radius.circular(12)), Paint()..color = const Color(0xFFFFFFFF));
  final img = await rec.endRecording().toImage(96, 96);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Map<String, dynamic> _base({bool night = false}) => {
      'night': night,
      'clock': night ? '21:48' : '14:05',
      'date': 'Jueves 22 oct',
      'mood': 'IDLE',
      'moodLabel': 'Di «Vega»',
      'assistant': 'Vega',
      'canAct': true,
      'mic': true,
      'linked': true,
      'timer': '',
      'link': '',
      'notes': 3,
      'camera': {'available': true, 'on': false, 'busy': false, 'facing': 'front', 'torch': false, 'zoom': 1.0},
      'reply': {'who': 'Tú: ¿Cómo está el PC?', 'line': 'El PC va bien: procesador al 21 %, la gráfica a 62 grados y con 7 de 8 GB de memoria.', 'bad': false},
      'face': {'outfit': 'NONE', 'hot': false, 'low': false, 'game': false, 'bob': false, 'accent': null},
      'pc': {'load': 21, 'temp': 62, 'ram': 0.73, 'calm': true},
      'now': 'alerts',
      'upcoming': [
        {'kind': 'timer', 'text': '', 'left': '4:58'},
        {'kind': 'reminder', 'text': 'llamar a mamá', 'left': '59:59'},
        {'kind': 'reminder', 'text': 'sacar la basura', 'left': '1:59:59'},
      ],
      'fichas': [
        {'key': 'moodle', 'name': 'Moodle', 'icon': 'cap', 'value': 'mañana', 'sub': 'Práctica 3', 'alert': false},
        {'key': 'gastos', 'name': 'Gastos', 'icon': 'wallet', 'value': '124 €', 'sub': '7 días: 31 €', 'alert': false},
        {'key': 'estudio', 'name': 'Estudio', 'icon': 'book', 'value': '1 h 20', 'sub': 'hoy', 'alert': false},
        {'key': 'gym', 'name': 'Gimnasio', 'icon': 'flame', 'value': '6 días', 'sub': 'racha', 'alert': false},
      ],
      'quick': [
        {'id': 'spotify', 'label': 'Spotify', 'icon': 'app', 'color': 'green', 'art': 'logo_verde'},
        {'id': 'off', 'label': 'Apagar PC', 'icon': 'power', 'color': 'red'},
        {'id': 'rec', 'label': 'Grabar', 'icon': 'record', 'color': 'red'},
        {'id': 'discord', 'label': 'Discord', 'icon': 'app', 'color': 'orange', 'art': 'logo_morado'},
        {'id': 'play', 'label': 'Play / pausa', 'icon': 'play', 'color': 'orange'},
        {'id': 'mute', 'label': 'Silenciar', 'icon': 'mute', 'color': 'orange'},
      ],
      'groups': [
        {
          'name': 'Equipo',
          'items': [
            {'id': 'off', 'label': 'Apagar PC', 'icon': 'power', 'color': 'red'},
            {'id': 'restart', 'label': 'Reiniciar', 'icon': 'restart', 'color': 'red'},
            {'id': 'sleep', 'label': 'Suspender', 'icon': 'sleep', 'color': 'amber'},
            {'id': 'lock', 'label': 'Bloquear', 'icon': 'lock', 'color': 'amber'},
          ],
        },
        {
          'name': 'Sonido',
          'items': [
            {'id': 'mute', 'label': 'Silenciar', 'icon': 'mute', 'color': 'orange'},
            {'id': 'vd', 'label': 'Bajar volumen', 'icon': 'volume-down', 'color': 'teal'},
            {'id': 'vu', 'label': 'Subir volumen', 'icon': 'volume-up', 'color': 'teal'},
            {'id': 'play', 'label': 'Play / pausa', 'icon': 'play', 'color': 'orange'},
          ],
        },
      ],
      'settings': {
        'brainOnPhone': false,
        'brainStatus': '',
        'voice': 'Elvira',
        'touch': 'Suave',
        'dress': true,
        'theme': 0,
        'tiles': ['moodle', 'gastos', 'estudio', 'gym'],
        'allTiles': [
          {'key': 'moodle', 'label': 'Moodle'},
          {'key': 'gastos', 'label': 'Gastos'},
          {'key': 'estudio', 'label': 'Estudio'},
          {'key': 'gym', 'label': 'Gimnasio'},
          {'key': 'pc', 'label': 'El PC'},
        ],
      },
    };

void main() {
  setUpAll(() async {
    await LiquidGlassWidgets.initialize();
    await _font('Inter', 'assets/fonts/Inter.ttf');
    await _font('packages/cupertino_icons/CupertinoIcons', _pubFile('cupertino_icons', 'assets/CupertinoIcons.ttf'));
  });

  Future<void> shot(WidgetTester tester, String name, Map<String, dynamic> state, {bool sheet = false}) async {
    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final link = Link()..set(state);
    await tester.runAsync(() async {
      for (final (key, color) in [('logo_verde', const Color(0xFF1ED760)), ('logo_morado', const Color(0xFF5865F2))]) {
        final bytes = await _logo(color);
        link.images[key] = MemoryImage(bytes);
        link.imageColors[key] = (await Link.edgeColor(bytes))!;
      }
    });
    await tester.pumpWidget(LiquidGlassWidgets.wrap(child: VegaApp(link: link)));
    // Las imágenes se descodifican fuera del reloj falso de la prueba.
    final ctx = tester.element(find.byType(VegaApp));
    await tester.runAsync(() async {
      for (final img in link.images.values) {
        await precacheImage(img, ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 500));
    if (sheet) {
      link.set({...state, 'sheet': true});
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(VegaApp), matchesGoldenFile('capturas/$name.png'));
  }

  testWidgets('inicio de día', (t) => shot(t, 'F_inicio_dia', _base()));
  testWidgets('inicio de noche', (t) => shot(t, 'F_inicio_noche', _base(night: true)));
  testWidgets('música de noche', (t) => shot(t, 'F_musica_noche', {
        ..._base(night: true),
        'now': 'music',
        'face': {'outfit': 'HEADPHONES', 'accent': 0xFF6E5BFF},
        'media': {'title': 'Costa Azul', 'artist': 'Luces de Neón', 'playing': true, 'pos': 197.0, 'dur': 293.0, 'accent': 0xFF6E5BFF},
      }));
  testWidgets('escuchando de día', (t) => shot(t, 'F_escuchando_dia', {..._base(), 'mood': 'LISTEN', 'moodLabel': 'Te escucho', 'timer': '5:00'}));
  testWidgets('jugando de noche', (t) => shot(t, 'F_juego_noche', {
        ..._base(night: true),
        'now': 'game',
        'face': {'outfit': 'HEADSET', 'game': true, 'accent': 0xFFE0475B},
        'pc': {'load': 96, 'temp': 71, 'ram': 0.73},
        'game': {'name': 'Counter-Strike 2', 'source': 'Steam', 'session': '1:06:30', 'score': '', 'match': '', 'gpu': 96, 'gpuTemp': 71, 'accent': 0xFFE0475B},
      }));
  testWidgets('confirmar de día', (t) => shot(t, 'F_confirmar_dia', {
        ..._base(),
        'mood': 'ALERT',
        'confirming': true,
        'pendingId': 'off',
        'secondsLeft': 13,
        'reply': {'who': 'Confirma', 'line': 'Voy a apagar el PC. Toca la tecla otra vez o di «sí».', 'bad': true},
      }));
  testWidgets('sin conexión de noche', (t) => shot(t, 'F_reconectando_noche', {
        ..._base(night: true),
        'mood': 'OFFLINE',
        'moodLabel': 'Sin conexión',
        'linked': false,
        'canAct': false,
        'link': 'Reconectando…',
        'pc': null,
        'notes': 0,
        'upcoming': [],
        'reply': {'who': '', 'line': 'El PC no responde. ¿Está Vega encendida en el PC? · reintento en 4 s', 'bad': true},
      }));
  testWidgets('ajustes de día', (t) => shot(t, 'F_ajustes_dia', _base(), sheet: true));
  testWidgets('ajustes de noche', (t) => shot(t, 'F_ajustes_noche', _base(night: true), sheet: true));
}
