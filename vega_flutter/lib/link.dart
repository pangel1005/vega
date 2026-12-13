// El enlace con la app de Kotlin: llega el estado ya calculado (JSON), las imágenes (PNG) y los pulsos de la voz; salen los
// toques. Flutter no sabe nada del PC ni del micrófono: solo dibuja lo que le cuentan.

import 'dart:convert';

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
        images[a['key'] as String] = MemoryImage(a['bytes'] as Uint8List);
        notifyListeners();
      case 'pulse':
        pulse.value = (call.arguments as num).toDouble();
      case 'glance':
        final l = call.arguments as List;
        glance.value = (glance.value.$1 + 1, (l[0] as num).toDouble(), (l[1] as num).toDouble());
    }
    return null;
  }

  ImageProvider? image(String? key) => key == null ? null : images[key];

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
