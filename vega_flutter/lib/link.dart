// El enlace con la app de Kotlin: llega el estado ya calculado (JSON), las imágenes (PNG) y los pulsos de la voz; salen los
// toques. Flutter no sabe nada del PC ni del micrófono: solo dibuja lo que le cuentan.

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Un mapa JSON con lecturas cómodas (sin reventar si falta algo).
class J {
  const J(this.m);
  final Map<String, dynamic> m;

  String s(String k) => (m[k] as String?) ?? '';
  bool b(String k) => m[k] == true;
  int i(String k) => (m[k] as num?)?.toInt() ?? 0;
  double d(String k) => (m[k] as num?)?.toDouble() ?? 0;
  double? dn(String k) => (m[k] as num?)?.toDouble();
  int? inull(String k) => (m[k] as num?)?.toInt();
  J? o(String k) => m[k] is Map ? J((m[k] as Map).cast<String, dynamic>()) : null;
  List<J> list(String k) => ((m[k] as List?) ?? const []).whereType<Map>().map((e) => J(e.cast<String, dynamic>())).toList();
  List<String> strings(String k) => ((m[k] as List?) ?? const []).whereType<String>().toList();

  /// Los márgenes seguros que manda Kotlin (la vista de Flutter dentro de Compose no los recibe), o los de Flutter si son mayores.
  EdgeInsets safe(BuildContext context) {
    final mine = MediaQuery.paddingOf(context);
    final l = ((m['safe'] as List?) ?? const []).whereType<num>().map((e) => e.toDouble()).toList();
    if (l.length < 4) return mine;
    return EdgeInsets.fromLTRB(
      math.max(l[0], mine.left),
      math.max(l[1], mine.top),
      math.max(l[2], mine.right),
      math.max(l[3], mine.bottom),
    );
  }
}

class Link extends ChangeNotifier {
  Link() {
    _channel.setMethodCallHandler(_on);
    // Kotlin vuelve a mandar todo (por si Dart arrancó después que él).
    _call('hello');
  }

  static const _channel = MethodChannel('vega/ui');

  J state = J(_demo);
  final images = <String, ImageProvider>{};

  /// Los pulsos de la voz (la boca) y hacia dónde mirar: los lee la cara en su propio reloj.
  final pulse = ValueNotifier<double>(0);
  final glance = ValueNotifier<(int, double, double)>((0, 0, 0));

  Future<dynamic> _on(MethodCall call) async {
    switch (call.method) {
      case 'state':
        state = J((jsonDecode(call.arguments as String) as Map).cast<String, dynamic>());
        notifyListeners();
      case 'image':
        final a = (call.arguments as Map).cast<String, dynamic>();
        final key = a['key'] as String;
        final bytes = a['bytes'] as Uint8List;
        images[key] = MemoryImage(bytes);
        notifyListeners();
        final edge = await edgeColor(bytes);
        if (edge != null) {
          imageColors[key] = edge;
          notifyListeners();
        }
      case 'pulse':
        pulse.value = (call.arguments as num).toDouble();
      case 'glance':
        final l = call.arguments as List;
        glance.value = (glance.value.$1 + 1, (l[0] as num).toDouble(), (l[1] as num).toDouble());
    }
    return null;
  }

  ImageProvider? image(String? key) => key == null ? null : images[key];

  /// El color del borde de cada dibujo (para rellenar las esquinas del icono con él).
  final imageColors = <String, Color>{};
  Color? imageColor(String? key) => key == null ? null : imageColors[key];

  /// El color de un dibujo cerca de su borde de arriba (dentro del círculo, si el logo es redondo): con él se rellenan las
  /// esquinas del icono, como en los iconos de verdad de Discord o Spotify, en vez de un círculo sobre otro color.
  static Future<Color?> edgeColor(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 48, targetHeight: 48);
      final image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      codec.dispose();
      if (data == null) return null;
      Color at(int x, int y) {
        final i = (y * 48 + x) * 4;
        return Color.fromARGB(data.getUint8(i + 3), data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
      }

      // Arriba, abajo, izquierda y derecha, un poco hacia dentro; se queda con el más repetido que no sea transparente.
      final probes = [at(24, 5), at(24, 42), at(5, 24), at(42, 24)].where((c) => c.a > 0.9).toList();
      if (probes.isEmpty) return null;
      probes.sort((a, b) => probes.where((c) => _near(c, b)).length.compareTo(probes.where((c) => _near(c, a)).length));
      return probes.first.withValues(alpha: 1);
    } catch (_) {
      return null;
    }
  }

  static bool _near(Color a, Color b) => (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs() < 0.12;

  /// Un toque: Kotlin sabe qué hacer con él.
  void act(String name, [Object? arg]) => _call('act', {'name': name, 'arg': arg});

  /// Sin Kotlin al otro lado (las pruebas) no pasa nada.
  static void _call(String method, [Object? args]) => _channel.invokeMethod(method, args).catchError((Object _) => null);

  /// Para las pruebas (capturas): pone un estado a mano.
  @visibleForTesting
  void set(Map<String, dynamic> m) {
    state = J(m);
    notifyListeners();
  }
}

/// Un estado de ejemplo hasta que Kotlin mande el de verdad (y para ver la pantalla sin el teléfono).
const Map<String, dynamic> _demo = {
  'night': false,
  'clock': '14:05',
  'date': 'Jueves 22 oct',
  'mood': 'IDLE',
  'moodLabel': 'Di «Vega»',
  'assistant': 'Vega',
  'canAct': true,
  'mic': true,
  'linked': true,
  'timer': '',
  'link': '',
  'camera': {'available': true, 'on': false, 'facing': 'front', 'zoom': 1.0},
  'reply': {'who': 'Tú: ¿Cómo está el PC?', 'line': 'El PC va bien: procesador al 21 %, la gráfica a 62 grados.', 'bad': false},
  'face': {'outfit': 'NONE'},
  'pc': {'load': 21, 'temp': 62, 'ram': 0.73, 'calm': true},
  'now': 'alerts',
  'upcoming': [],
  'fichas': [],
  'quick': [],
  'groups': [],
  'settings': {'allTiles': [], 'tiles': []},
};
