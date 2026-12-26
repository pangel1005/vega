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
  'pcLink': true,
  'timer': '',
  'link': '',
  'notes': 3,
  'noteList': [
    {'id': 3, 'app': 'Discord', 'title': 'Ana: ¿jugamos esta noche?', 'body': '', 'fresh': false},
    {'id': 2, 'app': 'Correo', 'title': 'Tu pedido ha salido', 'body': '', 'fresh': false},
  ],
  'camera': {'available': true, 'on': false, 'busy': false, 'facing': 'front', 'torch': false, 'zoom': 1.0},
  'reply': {
    'who': 'Tú: ¿Cómo está el PC?',
    'line': 'El PC va bien: procesador al 21 %, la gráfica a 62 grados y con 7 de 8 GB de memoria.',
    'bad': false,
  },
  'face': {'outfit': 'NONE', 'hot': false, 'low': false, 'game': false, 'bob': false, 'accent': null},
  'pc': {'load': 21, 'temp': 62, 'ram': 0.73, 'calm': true},
  'now': 'alerts',
  'upcoming': [
    {'kind': 'timer', 'text': '', 'left': '4:58'},
    {'kind': 'reminder', 'text': 'tu entrega «Práctica 3: árboles binarios» vence en 25 min', 'left': '24:10', 'leftS': 1450},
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

/// Datos de ejemplo de Gastos y Moodle (inventados).
Map<String, dynamic> _paginas({bool night = false}) => {
  ..._base(night: night),
  'safe': [0, 0, 47, 0],
  'expenses': {
    'label': 'diciembre 2026',
    'total': 12480.5,
    'week': 3150.0,
    'categories': ['comida', 'transporte', 'universidad', 'ocio', 'compras', 'salud', 'servicios', 'otros'],
    'byCategory': [
      {'category': 'comida', 'amount': 5200.0},
      {'category': 'transporte', 'amount': 2900.0},
      {'category': 'universidad', 'amount': 2100.0},
      {'category': 'ocio', 'amount': 1480.5},
      {'category': 'servicios', 'amount': 800.0},
    ],
    'pending': [
      {'id': 91, 'amount': 845.0, 'category': 'comida', 'note': 'Supermercado', 'at': 1797200000},
    ],
    'recent': [
      {'id': 12, 'amount': 350.0, 'category': 'transporte', 'note': 'Uber', 'at': 1797190000},
      {'id': 11, 'amount': 1250.5, 'category': 'comida', 'note': '', 'at': 1797100000},
      {'id': 10, 'amount': 2100.0, 'category': 'universidad', 'note': 'Libro de cálculo', 'at': 1797000000},
      {'id': 9, 'amount': 480.0, 'category': 'ocio', 'note': 'Cine', 'at': 1796900000},
    ],
  },
  'tasks': [
    {
      'uid': 'a',
      'title': 'Práctica 2: listas enlazadas',
      'course': 'Estructuras de datos',
      'lane': 'overdue',
      'left': 'hace 2 h',
      'big': 'vencida',
    },
    {'uid': 'b', 'title': 'Cuestionario del tema 4', 'course': 'Cálculo II', 'lane': 'today', 'left': 'en 3 h', 'big': '3 h'},
    {
      'uid': 'c',
      'title': 'Práctica 3: árboles binarios de búsqueda',
      'course': 'Estructuras de datos',
      'lane': 'week',
      'left': 'vie 18 · 23:59',
      'big': '4 d',
    },
    {'uid': 'd', 'title': 'Ensayo sobre ética profesional', 'course': 'Ética', 'lane': 'week', 'left': 'dom 20 · 23:59', 'big': '6 d'},
    {'uid': 'e', 'title': 'Proyecto final', 'course': 'Bases de datos', 'lane': 'later', 'left': 'mar 12 ene · 23:59', 'big': '29 d'},
  ],
};

void main() {
  setUpAll(() async {
    await LiquidGlassWidgets.initialize();
    await Pompa.preload();
    await Robot.preload();
    await _font('Inter', 'assets/fonts/Inter.ttf');
    await _font('packages/cupertino_icons/CupertinoIcons', _pubFile('cupertino_icons', 'assets/CupertinoIcons.ttf'));
  });

  Future<void> render(
    WidgetTester tester,
    String name,
    Map<String, dynamic> state, {
    bool sheet = false,
    String page = '',
    Size size = const Size(1600, 720),
  }) async {
    tester.view.physicalSize = size;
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
    if (page.isNotEmpty) {
      link.set({...state, 'page': page});
      await tester.pump();
      // Cuadro a cuadro, para que la Pompa (que va con muelles) llegue a la isla.
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    if (sheet) {
      link.set({...state, 'sheet': true});
      await tester.pump();
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(VegaApp), matchesGoldenFile('capturas/$name.png'));
  }

  Future<void> shot(WidgetTester tester, String name, Map<String, dynamic> state, {bool sheet = false, String page = ''}) async {
    await render(tester, name, state, sheet: sheet, page: page);
    // Lo del estilo «Ambiente» (fondo negro) también en vertical, como se ve el teléfono en la mano fuera de casa: 360 × 800,
    // con el hueco de la cámara arriba y sin la barra de la derecha.
    final ambiente = (state['settings'] as Map?)?['standby'] == true;
    if (ambiente) {
      await tester.pumpWidget(const SizedBox());
      await render(
        tester,
        'V_${name.substring(2)}',
        {
          ...state,
          'safe': [0, 37, 0, 0],
          'railInset': 0.0,
        },
        sheet: sheet,
        page: page,
        size: const Size(720, 1600),
      );
    }
  }

  testWidgets('inicio de día', (t) => shot(t, 'F_inicio_dia', _base()));
  testWidgets('inicio de noche', (t) => shot(t, 'F_inicio_noche', _base(night: true)));
  testWidgets(
    'música de noche',
    (t) => shot(t, 'F_musica_noche', {
      ..._base(night: true),
      'now': 'music',
      'face': {'outfit': 'HEADPHONES', 'accent': 0xFF6E5BFF},
      'media': {'title': 'Costa Azul', 'artist': 'Luces de Neón', 'playing': true, 'pos': 197.0, 'dur': 293.0, 'accent': 0xFF6E5BFF},
    }),
  );
  testWidgets(
    'escuchando de día',
    (t) => shot(t, 'F_escuchando_dia', {..._base(), 'mood': 'LISTEN', 'moodLabel': 'Te escucho', 'timer': '5:00'}),
  );
  testWidgets(
    'jugando de noche',
    (t) => shot(t, 'F_juego_noche', {
      ..._base(night: true),
      'now': 'game',
      'face': {'outfit': 'HEADSET', 'game': true, 'accent': 0xFFE0475B},
      'pc': {'load': 96, 'temp': 71, 'ram': 0.73},
      'game': {
        'name': 'Counter-Strike 2',
        'source': 'Steam',
        'session': '1:06:30',
        'score': '',
        'match': '',
        'gpu': 96,
        'gpuTemp': 71,
        'accent': 0xFFE0475B,
      },
    }),
  );
  testWidgets(
    'confirmar de día',
    (t) => shot(t, 'F_confirmar_dia', {
      ..._base(),
      'mood': 'ALERT',
      'confirming': true,
      'pendingId': 'off',
      'secondsLeft': 13,
      'reply': {'who': 'Confirma', 'line': 'Voy a apagar el PC. Toca la tecla otra vez o di «sí».', 'bad': true},
    }),
  );
  testWidgets(
    'sin conexión de noche',
    (t) => shot(t, 'F_reconectando_noche', {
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
    }),
  );
  testWidgets('gastos de día', (t) => shot(t, 'F_gastos_dia', _paginas(), page: 'gastos'));
  testWidgets('gastos de noche', (t) => shot(t, 'F_gastos_noche', _paginas(night: true), page: 'gastos'));
  testWidgets('moodle de día', (t) => shot(t, 'F_moodle_dia', _paginas(), page: 'moodle'));
  testWidgets('moodle de noche', (t) => shot(t, 'F_moodle_noche', _paginas(night: true), page: 'moodle'));
  // El inicio StandBy (el de por defecto).
  Map<String, dynamic> sb(Map<String, dynamic> m) => {
    ...m,
    'safe': [0, 0, 47, 0],
    'settings': {...(m['settings'] as Map<String, dynamic>), 'standby': true},
  };
  testWidgets('ambiente', (t) => shot(t, 'F_ambiente', sb(_base(night: true))));
  testWidgets(
    'ambiente escuchando',
    (t) => shot(t, 'F_ambiente_escucha', sb({..._base(), 'mood': 'LISTEN', 'moodLabel': 'Te escucho', 'timer': '5:00'})),
  );
  testWidgets(
    'ambiente con música',
    (t) => shot(
      t,
      'F_ambiente_musica',
      sb({
        ..._base(night: true),
        'now': 'music',
        'face': {'outfit': 'HEADPHONES', 'accent': 0xFF6E5BFF},
        'media': {'title': 'Costa Azul', 'artist': 'Luces de Neón', 'playing': true, 'pos': 197.0, 'dur': 293.0, 'accent': 0xFF6E5BFF},
      }),
    ),
  );
  testWidgets(
    'ambiente jugando',
    (t) => shot(
      t,
      'F_ambiente_juego',
      sb({
        ..._base(night: true),
        'now': 'game',
        'face': {'outfit': 'HEADSET', 'game': true, 'accent': 0xFFE0475B},
        'pc': {'load': 96, 'temp': 71, 'ram': 0.73},
        'game': {
          'name': 'Counter-Strike 2',
          'source': 'Steam',
          'session': '1:06:30',
          'score': '',
          'match': '',
          'gpu': 96,
          'gpuTemp': 71,
          'accent': 0xFFE0475B,
        },
      }),
    ),
  );
  testWidgets('ambiente, otra tarjeta', (t) => shot(t, 'F_ambiente_tarjetas', sb({..._base(night: true), 'standbyPage': 1})));
  testWidgets(
    'ambiente, llega un aviso',
    (t) => shot(
      t,
      'F_ambiente_aviso',
      sb({
        ..._base(night: true),
        'notes': 4,
        'noteList': [
          {'id': 9, 'app': 'Universidad', 'title': 'Entrega del trabajo mañana a las 9:00', 'body': '', 'fresh': true},
          {'id': 8, 'app': 'PC', 'title': 'La descarga ha terminado', 'body': '', 'fresh': false},
        ],
      }),
    ),
  );
  testWidgets(
    'ambiente dormida',
    (t) => shot(t, 'F_ambiente_dormida', sb({..._base(night: true), 'mood': 'SLEEP', 'moodLabel': 'Dormida'})),
  );
  testWidgets(
    'ambiente confirmando',
    (t) => shot(
      t,
      'F_ambiente_confirmar',
      sb({
        ..._base(),
        'mood': 'ALERT',
        'confirming': true,
        'pendingId': 'off',
        'secondsLeft': 13,
        'reply': {'who': 'Confirma', 'line': 'Voy a apagar el PC. Toca la tecla otra vez o di «sí».', 'bad': true},
      }),
    ),
  );
  testWidgets('ajustes de día', (t) => shot(t, 'F_ajustes_dia', _base(), sheet: true));
  testWidgets('ajustes de noche', (t) => shot(t, 'F_ajustes_noche', _base(night: true), sheet: true));
  // Las pantallas del estilo «Ambiente» (datos inventados).
  final amb = sb(_paginas(night: true));
  testWidgets(
    'ambiente: avisos',
    (t) => shot(t, 'F_pag_avisos', {
      ...amb,
      'noteGroups': [
        {
          'app': 'Discord',
          'notes': [
            {'id': 1, 'title': 'Marta', 'body': '¿Jugamos esta noche? Llevo el portátil', 'ago': 'ahora', 'fresh': true},
            {'id': 2, 'title': 'Servidor del grupo', 'body': 'Nuevo mensaje en #general', 'ago': 'hace 12 min', 'fresh': false},
          ],
        },
        {
          'app': 'Correo',
          'notes': [
            {
              'id': 3,
              'title': 'Universidad',
              'body': 'Recordatorio: la entrega del trabajo es mañana a las 9:00.',
              'ago': 'hace 1 h',
              'fresh': false,
            },
          ],
        },
        {
          'app': 'Steam',
          'notes': [
            {'id': 4, 'title': 'Descarga terminada', 'body': 'Ya puedes jugar.', 'ago': 'hace 3 h', 'fresh': false},
          ],
        },
      ],
    }, page: 'avisos'),
  );
  testWidgets('ambiente: avisos vacío', (t) => shot(t, 'F_pag_avisos_vacio', {...amb, 'noteGroups': []}, page: 'avisos'));
  final musica = {
    ...amb,
    'now': 'music',
    'media': {'title': 'Costa Azul', 'artist': 'Luces de Neón', 'playing': true, 'pos': 64.0, 'dur': 213.0, 'accent': 0xFF6E5BFF},
    'mediaMore': {'app': 'Spotify', 'album': 'Verano en la ciudad'},
    'lyrics': {
      'synced': true,
      'lines': [
        for (final (i, l) in [
          'Las luces de la avenida',
          'se apagan cuando llegas',
          'y el mar se queda quieto',
          'mirando cómo te vas',
          '',
          'Costa azul, costa azul',
          'quédate un rato más',
        ].indexed)
          {'t': 40.0 + i * 8, 'text': l},
      ],
    },
  };
  testWidgets('ambiente: música', (t) => shot(t, 'F_pag_musica', musica, page: 'musica'));
  testWidgets(
    'ambiente: juego',
    (t) => shot(t, 'F_pag_juego', {
      ...amb,
      'now': 'game',
      'game': {'name': 'Rocket League', 'source': 'Steam', 'session': '0:42:10', 'accent': 0xFF2E8BFF},
      'gameMore': {
        'developer': 'Psyonix',
        'released': '2015',
        'hours': '312 h',
        'size': '24,1 GB',
        'match': {
          'title': 'Clasificatoria 3 contra 3',
          'score': '3 – 2',
          'colors': ['#2E8BFF', '#FF8A1F'],
          'clock': '3:12',
          'stats': [
            {'label': 'goles', 'value': '2'},
            {'label': 'paradas', 'value': '4'},
            {'label': 'asistencias', 'value': '1'},
            {'label': 'puntos', 'value': '540'},
          ],
          'feed': ['¡Gol! Marcaste de volea', 'Parada épica'],
        },
        'samples': [
          for (var i = 0; i < 60; i++) [70 + (i * 7) % 25, 62 + (i * 3) % 12],
        ],
        'actions': [
          {'id': 'captura', 'label': 'Captura', 'icon': 'camera'},
          {'id': 'grabar', 'label': 'Grabar', 'icon': 'record'},
        ],
      },
    }, page: 'juego'),
  );
  testWidgets(
    'ambiente: mesa',
    (t) => shot(t, 'F_pag_mesa', {
      ...amb,
      'camera': {'available': true, 'on': false, 'facing': 'front'},
      'desk': {
        'apps': [
          {'key': 'spotify', 'label': 'Spotify', 'volume': 0.62, 'muted': false},
          {'key': 'chrome', 'label': 'Navegador', 'volume': 0.35, 'muted': false},
          {'key': 'discord', 'label': 'Discord', 'volume': 0.8, 'muted': true},
        ],
        'wallAvailable': true,
        'wallpaper': 'Lluvia en la ciudad',
        'paused': false,
        'suggestions': [
          {'id': 'a', 'title': 'Bosque'},
          {'id': 'b', 'title': 'Océano'},
          {'id': 'c', 'title': 'Montañas'},
        ],
      },
    }, page: 'mesa'),
  );
  testWidgets(
    'ambiente: conversación',
    (t) => shot(t, 'F_pag_chat', {
      ...amb,
      'chat': [
        {'role': 'USER', 'text': '¿Cómo está el PC?'},
        {'role': 'ASSISTANT', 'text': 'El PC va bien: procesador al 21 %, la gráfica a 62 grados.'},
        {'role': 'USER', 'text': 'Pon música tranquila'},
        {'role': 'ASSISTANT', 'text': 'Hecho, suena «Costa Azul».'},
      ],
    }, page: 'chat'),
  );

  testWidgets('ambiente: gastos', (t) => shot(t, 'F_amb_gastos', amb, page: 'gastos'));
  testWidgets('ambiente: moodle', (t) => shot(t, 'F_amb_moodle', amb, page: 'moodle'));
  // En la calle, sin el PC: lo guardado con su hora y lo apuntado esperando.
  final calle = {
    ...amb,
    'pcLink': false,
    'queued': 2,
    'savedAgo': {'expenses': 'hace 3 h', 'tasks': 'hace 3 h', 'notifications': 'hace 3 h'},
  };
  testWidgets('sin PC: gastos', (t) => shot(t, 'F_calle_gastos', calle, page: 'gastos'));
  testWidgets('sin PC: moodle', (t) => shot(t, 'F_calle_moodle', calle, page: 'moodle'));
  testWidgets('ambiente: ajustes', (t) => shot(t, 'F_amb_ajustes', amb, sheet: true));
  testWidgets(
    'ambiente: estudio en marcha',
    (t) => shot(t, 'F_pag_estudio', {
      ...amb,
      'study': {
        'phase': 'focus',
        'course': 'Cálculo II',
        'left': 1122,
        'length': 1500,
        'round': 2,
        'focusMin': 25,
        'breakMin': 5,
        'todayMin': 75,
        'weekMin': 310,
        'streak': 4,
        'streakToday': true,
        'byCourse': [
          {'course': 'Cálculo II', 'min': 140},
          {'course': 'Física I', 'min': 95},
          {'course': 'Programación', 'min': 75},
        ],
        'courses': ['Cálculo II', 'Física I', 'Programación'],
      },
    }, page: 'estudio'),
  );
  testWidgets(
    'ambiente: estudio sin empezar',
    (t) => shot(t, 'F_pag_estudio_elegir', {
      ...amb,
      'study': {
        'phase': 'idle',
        'todayMin': 0,
        'weekMin': 120,
        'streak': 3,
        'streakToday': false,
        'focusMin': 25,
        'breakMin': 5,
        'byCourse': [
          {'course': 'Física I', 'min': 120},
        ],
        'courses': ['Cálculo II', 'Física I', 'Programación', 'Inglés técnico'],
      },
    }, page: 'estudio'),
  );
  testWidgets(
    'ambiente: gimnasio',
    (t) => shot(t, 'F_pag_gimnasio', {
      ...amb,
      'streak': {
        'count': 6,
        'best': 11,
        'total': 42,
        'today': false,
        'alive': true,
        'restLeft': 1,
        'heat': .6,
        'status': 'Puedes descansar 1 día más',
        'days': <String>[],
      },
    }, page: 'gimnasio'),
  );
  testWidgets(
    'ambiente: dormida con el PC apagado',
    (t) => shot(t, 'F_ambiente_pc_apagado', {
      ...sb(_base(night: true)),
      'mood': 'SLEEP',
      'sleep': {
        'message': 'El PC está apagado · me despierto cuando lo enciendas',
        'manual': false,
        'next': 'Alarma mañana 07:00',
        'canWakePc': true,
        'wakeNote': '',
        'battery': 64,
        'charging': true,
      },
    }),
  );
}
