// El inicio «Panel LED»: toda la pantalla es un único panel de puntos, como un letrero de LEDs. A la izquierda, la cara de
// Vega hecha de puntos; a la derecha, el reloj, un punto rojo por aviso y una cinta que pasa con lo que importa (la
// próxima entrega, la canción, el PC…). Lo que dice Vega pasa por esa misma cinta. Abajo, una barra con «+» para el resto.
//
// Los textos se pasan a puntos dibujándolos una vez en una imagen diminuta (cada píxel encendido es un LED) y se guardan.

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'ambiente.dart' show nextUp;
import 'ios.dart';
import 'link.dart';

const _red = Color(0xFFFF2D2D);
const _line = Color(0xFF2C2C2E);
const _dim = Color(0xFF8E8E93);

/// Separación entre puntos (dp). En el teléfono tumbado salen 160 × 72 puntos.
const pitch = 5.0;

// ───────────────────────── los textos, en puntos ─────────────────────────

class DotText {
  DotText(this.w, this.h, this.on, this.top, this.bot, this.l, this.r);
  final int w, h, top, bot, l, r;
  final Uint8List on;
  int get ww => r - l + 1;
  int get hh => bot - top + 1;
}

/// Los textos ya pasados a puntos. El primero que se pide sale en el cuadro siguiente (se dibuja aparte).
class DotFont {
  static final _cache = <String, DotText>{};
  static final _busy = <String, Future<void>>{};
  static final ready = ValueNotifier<int>(0);

  /// Lo que falta por dibujar (las pruebas lo esperan antes de hacer la foto).
  static Iterable<Future<void>> get pending => _busy.values;

  static DotText? get(String text, double px, {int weight = 800}) {
    final key = '$text|$px|$weight';
    final hit = _cache[key];
    if (hit != null || _busy.containsKey(key)) return hit;
    if (_cache.length > 400) _cache.clear();
    // Fuera de la zona de quien pinta (en las pruebas, del reloj falso), para que termine siempre.
    _busy[key] = Zone.root.run(() => _raster(key, text, px, weight)).whenComplete(() => _busy.remove(key));
    return null;
  }

  static Future<void> _raster(String key, String text, double px, int weight) async {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: px,
          fontWeight: FontWeight.values[((weight ~/ 100) - 1).clamp(0, 8)],
          fontVariations: [ui.FontVariation('wght', weight.toDouble()), const ui.FontVariation('opsz', 14)],
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = math.max(1, tp.width.ceil() + 2), h = (px * 1.3).ceil();
    final rec = ui.PictureRecorder();
    tp.paint(Canvas(rec), Offset(1, (h - tp.height) / 2));
    final img = await rec.endRecording().toImage(w, h);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    if (data == null) return;
    final on = Uint8List(w * h);
    var top = h, bot = 0, l = w, r = 0;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (data.getUint8((y * w + x) * 4 + 3) > 115) {
          on[y * w + x] = 1;
          top = math.min(top, y);
          bot = math.max(bot, y);
          l = math.min(l, x);
          r = math.max(r, x);
        }
      }
    }
    if (bot < top) top = bot = l = r = 0;
    _cache[key] = DotText(w, h, on, top, bot, l, r);
    ready.value++;
  }
}

// ───────────────────────── la letra de LED ─────────────────────────

/// Letra de letrero: 5 × 7 puntos, con los rabitos (g, j, p, q, y) en una fila más y las tildes arriba. Cada fila es un
/// número de 5 bits (el bit 4 es la columna de la izquierda). Hecha a mano para Vega.
const _glyphs = <String, List<int>>{
  '0': [14, 17, 19, 21, 25, 17, 14, 0],
  '1': [4, 12, 4, 4, 4, 4, 14, 0],
  '2': [14, 17, 1, 2, 4, 8, 31, 0],
  '3': [31, 2, 4, 2, 1, 17, 14, 0],
  '4': [2, 6, 10, 18, 31, 2, 2, 0],
  '5': [31, 16, 30, 1, 1, 17, 14, 0],
  '6': [6, 8, 16, 30, 17, 17, 14, 0],
  '7': [31, 1, 2, 4, 8, 8, 8, 0],
  '8': [14, 17, 17, 14, 17, 17, 14, 0],
  '9': [14, 17, 17, 15, 1, 2, 12, 0],
  'a': [0, 0, 14, 1, 15, 17, 15, 0],
  'b': [16, 16, 22, 25, 17, 17, 30, 0],
  'c': [0, 0, 14, 16, 16, 17, 14, 0],
  'd': [1, 1, 13, 19, 17, 17, 15, 0],
  'e': [0, 0, 14, 17, 31, 16, 14, 0],
  'f': [6, 9, 8, 28, 8, 8, 8, 0],
  'g': [0, 0, 15, 17, 17, 15, 1, 14],
  'h': [16, 16, 22, 25, 17, 17, 17, 0],
  'i': [4, 0, 12, 4, 4, 4, 14, 0],
  'j': [2, 0, 6, 2, 2, 2, 18, 12],
  'k': [16, 16, 18, 20, 24, 20, 18, 0],
  'l': [12, 4, 4, 4, 4, 4, 14, 0],
  'm': [0, 0, 26, 21, 21, 21, 21, 0],
  'n': [0, 0, 22, 25, 17, 17, 17, 0],
  'o': [0, 0, 14, 17, 17, 17, 14, 0],
  'p': [0, 0, 30, 17, 17, 30, 16, 16],
  'q': [0, 0, 15, 17, 17, 15, 1, 1],
  'r': [0, 0, 22, 25, 16, 16, 16, 0],
  's': [0, 0, 14, 16, 14, 1, 30, 0],
  't': [8, 8, 28, 8, 8, 9, 6, 0],
  'u': [0, 0, 17, 17, 17, 19, 13, 0],
  'v': [0, 0, 17, 17, 17, 10, 4, 0],
  'w': [0, 0, 17, 17, 21, 21, 10, 0],
  'x': [0, 0, 17, 10, 4, 10, 17, 0],
  'y': [0, 0, 17, 17, 17, 15, 1, 14],
  'z': [0, 0, 31, 2, 4, 8, 31, 0],
  'á': [2, 4, 14, 1, 15, 17, 15, 0],
  'é': [2, 4, 14, 17, 31, 16, 14, 0],
  'í': [2, 4, 12, 4, 4, 4, 14, 0],
  'ó': [2, 4, 14, 17, 17, 17, 14, 0],
  'ú': [2, 4, 17, 17, 17, 19, 13, 0],
  'ü': [10, 0, 17, 17, 17, 19, 13, 0],
  'ñ': [13, 22, 22, 25, 17, 17, 17, 0],
  'A': [14, 17, 17, 31, 17, 17, 17, 0],
  'B': [30, 17, 17, 30, 17, 17, 30, 0],
  'C': [14, 17, 16, 16, 16, 17, 14, 0],
  'D': [28, 18, 17, 17, 17, 18, 28, 0],
  'E': [31, 16, 16, 30, 16, 16, 31, 0],
  'F': [31, 16, 16, 30, 16, 16, 16, 0],
  'G': [14, 17, 16, 23, 17, 17, 15, 0],
  'H': [17, 17, 17, 31, 17, 17, 17, 0],
  'I': [14, 4, 4, 4, 4, 4, 14, 0],
  'J': [7, 2, 2, 2, 2, 18, 12, 0],
  'K': [17, 18, 20, 24, 20, 18, 17, 0],
  'L': [16, 16, 16, 16, 16, 16, 31, 0],
  'M': [17, 27, 21, 21, 17, 17, 17, 0],
  'N': [17, 17, 25, 21, 19, 17, 17, 0],
  'O': [14, 17, 17, 17, 17, 17, 14, 0],
  'P': [30, 17, 17, 30, 16, 16, 16, 0],
  'Q': [14, 17, 17, 17, 21, 18, 13, 0],
  'R': [30, 17, 17, 30, 20, 18, 17, 0],
  'S': [15, 16, 16, 14, 1, 1, 30, 0],
  'T': [31, 4, 4, 4, 4, 4, 4, 0],
  'U': [17, 17, 17, 17, 17, 17, 14, 0],
  'V': [17, 17, 17, 17, 17, 10, 4, 0],
  'W': [17, 17, 17, 21, 21, 21, 10, 0],
  'X': [17, 17, 10, 4, 10, 17, 17, 0],
  'Y': [17, 17, 17, 10, 4, 4, 4, 0],
  'Z': [31, 1, 2, 4, 8, 16, 31, 0],
  'Ñ': [13, 22, 17, 25, 21, 19, 17, 0],
  '.': [0, 0, 0, 0, 0, 0, 16, 0],
  ',': [0, 0, 0, 0, 0, 8, 8, 16],
  ':': [0, 0, 16, 0, 0, 16, 0, 0],
  ';': [0, 0, 8, 0, 0, 8, 8, 16],
  '·': [0, 0, 0, 16, 0, 0, 0, 0],
  '-': [0, 0, 0, 28, 0, 0, 0, 0],
  '—': [0, 0, 0, 31, 0, 0, 0, 0],
  '_': [0, 0, 0, 0, 0, 0, 0, 31],
  '%': [25, 26, 2, 4, 8, 22, 19, 0],
  '°': [8, 20, 8, 0, 0, 0, 0, 0],
  '«': [0, 0, 5, 10, 20, 10, 5, 0],
  '»': [0, 0, 20, 10, 5, 10, 20, 0],
  '?': [14, 17, 1, 2, 4, 0, 4, 0],
  '¿': [4, 0, 4, 8, 16, 17, 14, 0],
  '!': [16, 16, 16, 16, 16, 0, 16, 0],
  '¡': [16, 0, 16, 16, 16, 16, 16, 0],
  '♪': [6, 5, 4, 4, 12, 28, 8, 0],
  '▶': [16, 24, 28, 30, 28, 24, 16, 0],
  '/': [1, 2, 2, 4, 8, 8, 16, 0],
  '(': [8, 16, 16, 16, 16, 16, 8, 0],
  ')': [16, 8, 8, 8, 8, 8, 16, 0],
  '+': [0, 4, 4, 31, 4, 4, 0, 0],
  '=': [0, 0, 31, 0, 31, 0, 0, 0],
  '\'': [16, 16, 0, 0, 0, 0, 0, 0],
  '"': [20, 20, 0, 0, 0, 0, 0, 0],
  '…': [0, 0, 0, 0, 0, 0, 21, 0],
  '&': [12, 18, 20, 8, 21, 18, 13, 0],
  '\$': [4, 15, 20, 14, 5, 30, 4, 0],
  '*': [0, 4, 21, 14, 21, 4, 0, 0],
  '|': [16, 16, 16, 16, 16, 16, 16, 0],
  '@': [14, 17, 23, 21, 23, 16, 14, 0],
  '#': [10, 31, 10, 10, 31, 10, 0, 0],
};

const _plain = {
  'Á': 'A',
  'À': 'A',
  'Ä': 'A',
  'Â': 'A',
  'É': 'E',
  'È': 'E',
  'Ë': 'E',
  'Ê': 'E',
  'Í': 'I',
  'Ì': 'I',
  'Ï': 'I',
  'Î': 'I',
  'Ó': 'O',
  'Ò': 'O',
  'Ö': 'O',
  'Ô': 'O',
  'Ú': 'U',
  'Ù': 'U',
  'Ü': 'U',
  'Û': 'U',
  'à': 'á',
  'ä': 'a',
  'â': 'a',
  'è': 'é',
  'ë': 'e',
  'ê': 'e',
  'ì': 'í',
  'ï': 'i',
  'î': 'i',
  'ò': 'ó',
  'ö': 'o',
  'ô': 'o',
  'ù': 'ú',
  'û': 'u',
  'ç': 'c',
  'Ç': 'C',
  '“': '"',
  '”': '"',
  '‘': "'",
  '’': "'",
  '–': '-',
  '•': '·',
  '×': 'x',
  '€': 'E',
  '\n': ' ',
  '\t': ' ',
};

final _pix = <String, DotText>{};

/// Un texto en la letra de LED: 8 filas de alto, cada letra con su ancho y un punto de aire entre letras.
DotText pixelText(String text) {
  final hit = _pix[text];
  if (hit != null) return hit;
  if (_pix.length > 300) _pix.clear();
  final cols = <List<int>>[]; // columnas encendidas: para cada columna, las filas
  for (final rune in text.runes) {
    var c = String.fromCharCode(rune);
    if (c == ' ') {
      cols.addAll([[], [], []]);
      continue;
    }
    final g = _glyphs[c] ?? _glyphs[_plain[c] ?? ''] ?? _glyphs['?']!;
    final mask = g.fold<int>(0, (a, b) => a | b);
    if (mask == 0) continue;
    var l = 0, r = 4;
    while ((mask >> (4 - l)) & 1 == 0) {
      l++;
    }
    while ((mask >> (4 - r)) & 1 == 0) {
      r--;
    }
    for (var x = l; x <= r; x++) {
      cols.add([
        for (var y = 0; y < 8; y++)
          if ((g[y] >> (4 - x)) & 1 == 1) y,
      ]);
    }
    cols.add([]);
  }
  if (cols.isNotEmpty) cols.removeLast();
  final w = math.max(1, cols.length);
  final on = Uint8List(w * 8);
  for (var x = 0; x < cols.length; x++) {
    for (final y in cols[x]) {
      on[y * w + x] = 1;
    }
  }
  return _pix[text] = DotText(w, 8, on, 0, 7, 0, w - 1);
}

// ───────────────────────── la rejilla ─────────────────────────

class DotGrid {
  DotGrid(this.cols, this.rows) : lit = Float32List(cols * rows), red = Uint8List(cols * rows);
  final int cols, rows;
  final Float32List lit;
  final Uint8List red;

  void put(num x, num y, double v, [bool isRed = false]) {
    final xi = x.floor(), yi = y.floor();
    if (xi < 0 || yi < 0 || xi >= cols || yi >= rows) return;
    final i = yi * cols + xi;
    if (v > lit[i]) {
      lit[i] = v;
      red[i] = isRed ? 1 : 0;
    }
  }

  /// Un texto con su esquina en (x0, y0). `top` alinea varios textos por la misma línea.
  void text(DotText? t, int x0, int y0, {bool isRed = false, double v = 1, int cx0 = 0, int? cx1, int? top}) {
    if (t == null) return;
    final end = cx1 ?? cols, tp = top ?? t.top;
    for (var y = 0; y < t.h; y++) {
      for (var x = 0; x < t.w; x++) {
        if (t.on[y * t.w + x] == 0) continue;
        final xx = x0 + x;
        if (xx >= cx0 && xx < end) put(xx, y0 + y - tp, v, isRed);
      }
    }
  }

  void paint(Canvas canvas, Offset o, double cell, {double bright = 1}) {
    final r = cell * .72;
    final groups = <int, List<double>>{};
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final i = y * cols + x, v = lit[i];
        if (v < 0) continue;
        // 0 = apagado; 1–10 = blanco a medias o entero; 11–20 = rojo.
        final level = v <= 0 ? 0 : (math.min(1.0, v) * 10).round().clamp(1, 10) + (red[i] == 1 ? 10 : 0);
        (groups[level] ??= []).addAll([o.dx + (x + .5) * cell, o.dy + (y + .5) * cell]);
      }
    }
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r;
    for (final e in groups.entries) {
      final k = e.key;
      paint.color = k == 0
          ? Color.fromRGBO(255, 255, 255, .07 * bright)
          : k > 10
          ? _red.withValues(alpha: (k - 10) / 10 * bright)
          : Color.fromRGBO(255, 255, 255, k / 10 * bright);
      canvas.drawRawPoints(ui.PointMode.points, Float32List.fromList(e.value), paint);
    }
  }
}

// ───────────────────────── la cara ─────────────────────────

/// Lo que la cara recuerda entre cuadros: hacia dónde mira (y hacia dónde va) y cuándo parpadea.
class FaceState {
  Offset look = Offset.zero, target = Offset.zero;
  double lastT = 0, nextGlance = 2.5, nextBlink = 3, fingerUntil = -1;
  final _rnd = math.Random(7);

  /// Un dedo en la pantalla: mira hacia él un par de segundos. `dir` va de -1 a 1 en cada eje.
  void touch(Offset dir, double t) {
    target = Offset(dir.dx.clamp(-1.0, 1.0), dir.dy.clamp(-1.0, 1.0));
    fingerUntil = t + 2.2;
    nextGlance = t + 2.2;
  }

  /// Avanza hasta `t`: vistazos sueltos cuando está tranquila y un muelle suave hacia donde quiere mirar.
  void step(double t, String mood) {
    final dt = (t - lastT).clamp(0.0, .1);
    lastT = t;
    if (t > fingerUntil && t > nextGlance) {
      final calm = mood == 'IDLE' || mood == 'HAPPY';
      target = calm && _rnd.nextDouble() < .6 ? Offset(_rnd.nextDouble() * 1.6 - .8, _rnd.nextDouble() * 1.0 - .5) : Offset.zero;
      nextGlance = t + 2 + _rnd.nextDouble() * 4;
    }
    if (mood == 'THINK') target = const Offset(.7, -.8);
    if (mood == 'LISTEN' || mood == 'TALK') target = t < fingerUntil ? target : Offset.zero;
    final k = 1 - math.exp(-dt * 14);
    look += (target - look) * k;
  }

  /// Parpadea cada 3–6 s (unas 0,15 s con los ojos cerrados).
  bool blink(double t) {
    if (t > nextBlink + .15) nextBlink = t + 3 + _rnd.nextDouble() * 3;
    return t >= nextBlink && t < nextBlink + .15;
  }
}

/// La cara de Vega en un círculo de radio `r` (en puntos) con centro en (cx, cy). Dibujada en unidades de una cara de
/// 17 puntos y escalada, así se ve igual de grande o de pequeña. `t` son segundos que corren.
void dotFace(DotGrid g, double cx, double cy, double r, String mood, double t, {bool confirming = false, FaceState? face}) {
  face?.step(t, mood);
  final look = face?.look ?? Offset.zero;
  final blink = mood != 'SLEEP' && (face?.blink(t) ?? false);
  final frame = t * 60;
  final redEyes = mood == 'LISTEN' || mood == 'ALERT' || mood == 'ERROR' || confirming;
  final dimAll = mood == 'OFFLINE';
  final k = 8.5 / r;
  // Los ojos: dónde están y su medio alto (el ancho es fijo: 1,15).
  final ex = look.dx * 1.1, ey = -.7 + look.dy * .9;
  var eh = switch (mood) {
    'LISTEN' => 3.1,
    'THINK' => 1.5,
    'ALERT' => 1.8,
    'OFFLINE' => .55,
    _ => 2.5,
  };
  if (mood == 'TALK') eh = 2.3 + math.sin(frame * .12) * .15;
  if (blink) eh = .55;
  bool eye(double ux, double uy) {
    switch (mood) {
      case 'HAPPY': // «^ ^»: media luna de arriba
        final d = math.sqrt(ux * ux + (uy - 1) * (uy - 1));
        return uy < 1 && d > 1.2 && d < 2.3;
      case 'SLEEP': // cerrados, como una sonrisa pequeña: «‿ ‿»
        final d = math.sqrt(ux * ux + (uy + 1.4) * (uy + 1.4));
        return uy > -.6 && d > 1.3 && d < 2.2;
      case 'ERROR': // «× ×»
        return ((ux.abs() - uy.abs()).abs() < .65) && math.max(ux.abs(), uy.abs()) < 1.7;
      case 'ALERT': // redondos, muy abiertos
        return math.sqrt(ux * ux + uy * uy) < 1.75;
    }
    final ay = math.max(0.0, uy.abs() - math.max(0.0, eh - 1.15));
    return math.sqrt(ux * ux + ay * ay) < 1.15 && uy.abs() < eh + .2;
  }

  for (var y = (cy - r).floor(); y <= cy + r; y++) {
    for (var x = (cx - r).floor(); x <= cx + r; x++) {
      final dx = (x + .5 - cx) * k, dy = (y + .5 - cy) * k, d = math.sqrt(dx * dx + dy * dy);
      if (d > 8.3) continue;
      var on = 0.0;
      final rim = d > 7.2;
      if (rim) on = .2;
      if (mood == 'THINK' && rim) {
        final q = ((math.atan2(dy, dx) + math.pi) / (2 * math.pi) * 24 + frame * .25) % 24;
        if (q < 6) on = 1;
      }
      // Escuchando: ondas que salen del centro y llegan al borde.
      if (mood == 'LISTEN' && rim) on = math.sin(frame * .25 + math.atan2(dy, dx) * 3) > 0 ? 1 : .3;
      if ((confirming || mood == 'ALERT') && rim) on = (frame ~/ 20).isEven ? 1 : .3;
      for (final side in const [-2.5, 2.5]) {
        if (eye(dx - side - ex, dy - ey)) on = 1;
      }
      // La boca (va un poco con la mirada).
      final mx = dx - look.dx * .5, my = dy - look.dy * .4;
      switch (mood) {
        case 'IDLE':
          if (my > 3.4 && my < 4.4 && mx.abs() < 2.2 - (my - 3.9).abs() * 1.4) on = .9;
          if (my > 3.0 && my < 3.9 && mx.abs() > 1.5 && mx.abs() < 2.4) on = .9;
        case 'HAPPY':
          final dm = math.sqrt(mx * mx + (my - 2.2) * (my - 2.2));
          if (my > 2.6 && dm > 1.6 && dm < 2.6) on = 1;
        case 'TALK':
          final open = .4 + (math.sin(frame * .35) * math.sin(frame * .13 + 1)).abs() * 1.8;
          if ((mx * mx) / 4.4 + ((my - 3.9) * (my - 3.9)) / (open * open) < 1) on = 1;
        case 'ERROR' || 'OFFLINE':
          if (my > 3.6 && my < 4.4 && mx.abs() < 1.8) on = 1;
        case 'ALERT':
          if (math.sqrt(mx * mx + (my - 3.9) * (my - 3.9)) < .9) on = 1;
      }
      if (dimAll) on *= .45;
      g.put(x, y, on, redEyes && on >= 1 && !rim || (redEyes && rim && on >= 1));
    }
  }
  // Dormida: «z» de puntos que suben y se apagan.
  if (mood == 'SLEEP') {
    for (var i = 0; i < 3; i++) {
      final p = ((t * .35) + i / 3) % 1;
      final zx = cx + r * (.55 + p * .35), zy = cy - r * (.35 + p * .6), s = (r / 8.5 * (.8 + p)).roundToDouble().clamp(1.0, 4.0);
      final v = (1 - p) * .6;
      for (var j = 0; j <= s * 2; j++) {
        g.put(zx - s + j, zy - s, v, true);
        g.put(zx - s + j, zy + s, v, true);
        g.put(zx + s - j, zy - s + j, v, true);
      }
    }
  }
}

// ───────────────────────── la cinta ─────────────────────────

/// Un trozo de la cinta: el texto y qué hace al tocarlo.
class Seg {
  const Seg(this.text, {this.red = false, this.act, this.arg});
  final String text;
  final bool red;
  final String? act;
  final Object? arg;
}

String _lower(String s) => s.toLowerCase();

/// Lo que pasa por la cinta ahora: lo que dice o hace Vega, un aviso que acaba de llegar o, si no, lo de siempre.
List<Seg> tickerSegs(J s, {J? fresh, DateTime? now}) {
  final mood = s.s('mood');
  final reply = s.o('reply') ?? const J({});
  if (mood == 'SLEEP') {
    final sl = s.o('sleep') ?? const J({});
    return [
      Seg(_lower(sl.s('message').split(' · ').first), red: true, act: sl.b('canWakePc') ? 'wakePc' : (sl.b('manual') ? 'wake' : null)),
      if (sl.s('next').isNotEmpty) Seg(_lower(sl.s('next')), red: true),
    ];
  }
  if (s.b('confirming')) {
    return [Seg('${_lower(reply.s('line'))} · ${s.i('secondsLeft')} s', red: true, act: 'press', arg: s.s('pendingId'))];
  }
  if (fresh != null) {
    final body = fresh.s('body');
    return [Seg('${_lower(fresh.s('app'))} · ${fresh.s('title')}${body.isEmpty ? '' : ': $body'}', red: true, act: 'notes')];
  }
  switch (mood) {
    case 'LISTEN':
      return [Seg(_lower(s.s('moodLabel')), red: true, act: 'chat')];
    case 'THINK':
      final heard = reply.s('who').startsWith('Tú') ? '«${reply.s('line')}»' : _lower(s.s('moodLabel'));
      return [Seg(heard, act: 'chat')];
    case 'TALK':
      return [Seg(reply.s('line'), act: 'chat')];
  }
  final out = <Seg>[];
  if (s.s('link').isNotEmpty) out.add(Seg(_lower(s.s('link')), red: true, act: 'face'));
  if (reply.b('bad') && reply.s('line').isNotEmpty) out.add(Seg(reply.s('line'), red: true, act: 'chat'));
  if (s.m.containsKey('pcLink') && !s.b('pcLink')) {
    final ago = (s.o('savedAgo')?.m.values.whereType<String>().toList() ?? const <String>[]);
    out.add(Seg(ago.isEmpty ? 'sin pc' : 'sin pc · guardado ${ago.first}', red: true));
  }
  final next = nextUp(s, now);
  if (next != null) {
    out.add(Seg('${_lower(next.what)} · ${next.when}', red: next.moodle, act: next.moodle ? 'open' : 'notes', arg: 'moodle'));
  }
  if (s.s('timer').isNotEmpty) out.add(Seg('temporizador ${s.s('timer')}', red: true));
  if (s.s('now') == 'music') {
    final m = s.o('media') ?? const J({});
    out.add(Seg('♪ ${_lower(m.s('title'))}${m.s('artist').isEmpty ? '' : ' — ${_lower(m.s('artist'))}'}', act: 'music'));
  } else if (s.s('now') == 'game') {
    final g = s.o('game') ?? const J({});
    out.add(Seg('▶ ${_lower(g.s('name'))}${g.s('session').isEmpty ? '' : ' · ${g.s('session')}'}', act: 'game'));
  }
  final n = s.i('notes');
  if (n > 0) out.add(Seg(n == 1 ? '1 aviso' : '$n avisos', red: true, act: 'notes'));
  final pc = s.o('pc');
  if (pc != null) {
    final temp = pc.dn('temp');
    out.add(Seg('pc ${pc.i('load')} %${temp == null ? '' : ' · ${temp.round()}°'}', act: 'mesa'));
  }
  if (s.b('update')) out.add(const Seg('hay una versión nueva', act: 'update'));
  if (reply.s('line').isNotEmpty && !reply.b('bad') && !reply.s('who').startsWith('Tú')) out.add(Seg(reply.s('line'), act: 'chat'));
  if (out.isEmpty) out.add(Seg(_lower(s.s('date')), act: 'chat'));
  return out;
}

/// La cinta recuerda qué enseña y desde cuándo, y dónde quedó (para saber qué se toca).
class TickerState {
  String key = '';
  double t0 = 0;
  int page = 0;
  final spans = <(double, double, Seg)>[];
}

/// La cinta, por páginas: cada cosa aparece entera con una cortinilla de puntos, se queda unos segundos y deja paso a la
/// siguiente. Lo que no cabe se queda un momento al principio y luego corre hasta que se ve el final.
void drawTicker(DotGrid g, TickerState st, List<Seg> segs, int x0, int x1, int y, double speed, double t) {
  segs = [
    for (final e in segs)
      if (e.text.trim().isNotEmpty) e,
  ];
  if (segs.isEmpty) {
    st.spans.clear();
    return;
  }
  final key = segs.map((e) => e.text).join('|');
  if (key != st.key) {
    // Si solo cambia un dato de lo mismo (los minutos, el %), sigue en la misma página.
    final same = st.key.split('|').length == segs.length;
    st.key = key;
    if (!same) {
      st.page = 0;
      st.t0 = t;
    }
  }
  final w = x1 - x0;
  const wipe = .35, hold = 4.0, lead = 1.2, tail = 1.4;
  double length(DotText td) => td.w <= w ? hold : lead + (td.w - w) / speed + tail;
  // Avanza las páginas que ya acabaron (con una sola cosa, vuelve a empezar la misma).
  var td = pixelText(segs[st.page % segs.length].text);
  while (t - st.t0 > wipe + length(td)) {
    st.t0 += wipe + length(td);
    st.page = (st.page + 1) % segs.length;
    td = pixelText(segs[st.page].text);
  }
  final seg = segs[st.page % segs.length];
  final local = t - st.t0;
  final scroll = td.w <= w ? 0.0 : ((local - wipe - lead) * speed).clamp(0.0, (td.w - w).toDouble());
  final base = (x0 - scroll).round();
  // La cortinilla: se descubre de izquierda a derecha con un borde de puntos encendidos.
  final edge = local < wipe ? x0 + (local / wipe * (w + 2)).round() : x1 + 2;
  g.text(td, base, y, isRed: seg.red, cx0: x0, cx1: math.min(x1, edge));
  if (edge < x1) {
    for (var yy = -1; yy < 9; yy++) {
      g.put(edge, y + yy, .8, seg.red);
      g.put(edge - 1, y + yy, .3, seg.red);
    }
  }
  // Varias cosas: unos puntitos debajo dicen cuál es.
  if (segs.length > 1) {
    final dots = math.min(segs.length, 8);
    for (var i = 0; i < dots; i++) {
      g.put(x0 + i * 3, y + 11, i == st.page % dots ? .9 : .25, i == st.page % dots && seg.red);
    }
  }
  st.spans
    ..clear()
    ..add((x0.toDouble(), x1.toDouble(), seg));
}

// ───────────────────────── el panel ─────────────────────────

/// Dónde quedaron la cara y la cinta (en dp), para los toques.
class PanelHits {
  Rect face = Rect.zero, ticker = Rect.zero;
  int tickerCols = 1;
  double tickerX0 = 0;
}

class _PanelPainter extends CustomPainter {
  _PanelPainter({
    required this.s,
    required this.time,
    required this.st,
    required this.hits,
    required this.fresh,
    required this.bottom,
    required this.face,
  }) : super(repaint: Listenable.merge([time, DotFont.ready]));
  final J s;
  final ValueNotifier<double> time;
  final TickerState st;
  final PanelHits hits;
  final J? fresh;
  final FaceState face;

  /// Lo que tapa la barra de abajo (dp).
  final double bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final cols = (size.width / pitch).floor(), rows = (size.height / pitch).floor();
    final g = DotGrid(cols, rows);
    final o = Offset((size.width - cols * pitch) / 2, (size.height - rows * pitch) / 2) + burnShift(s);
    final portrait = size.height > size.width;
    final mood = fresh != null ? 'ALERT' : s.s('mood');
    final sleep = mood == 'SLEEP';
    final clock = s.s('clock').split(':');
    final hh = clock.isNotEmpty ? clock.first.padLeft(2, '0') : '', mm = clock.length > 1 ? clock[1] : '';
    final colon = (t % 2) < 1;
    final dateTxt = _lower(s.s('date'));
    final n = s.i('notes');
    final segs = tickerSegs(s, fresh: fresh);
    final usable = rows - (bottom / pitch).ceil();
    final clockV = sleep ? .45 : 1.0;
    if (!portrait) {
      final r = math.min((usable - 8) / 2, cols * .16).floorToDouble();
      final cx = r + 6, cy = math.max(r + 4, usable / 2 + 1);
      dotFace(g, cx, cy, r, mood, t, confirming: s.b('confirming'), face: face);
      hits.face = Rect.fromCircle(center: o + Offset(cx * pitch, cy * pitch), radius: (r + 2) * pitch);
      final x0 = (cx + r + 10).round(), x1 = cols - 2, w = x1 - x0;
      final px = (30 * w / 94).clamp(18, 34).roundToDouble();
      final date = pixelText(dateTxt);
      g.text(date, x0, 6, v: .5);
      for (var i = 0; i < n.clamp(0, 8); i++) {
        g.put(x1 - 1 - i * 3, 9, 1, true);
      }
      final h = DotFont.get(hh, px), m = DotFont.get(mm, px), c = DotFont.get(':', px);
      if (h != null && m != null && c != null) {
        final y = 17;
        var x = x0;
        g.text(h, x - h.l, y, v: clockV, isRed: sleep);
        x += h.ww + 3;
        if (colon || sleep) g.text(c, x - c.l, y, v: clockV, isRed: sleep, top: h.top);
        x += c.ww + 3;
        g.text(m, x - m.l, y, v: clockV, isRed: sleep);
        final ty = y + h.hh + 6;
        for (var i = x0; i < x1; i += 2) {
          g.put(i, ty - 3, .22);
        }
        drawTicker(g, st, segs, x0, x1, ty, 16, t);
        hits.ticker = Rect.fromLTWH(o.dx + x0 * pitch, o.dy + (ty - 3) * pitch, w * pitch, 14 * pitch);
        hits.tickerX0 = o.dx;
      }
    } else {
      final date = pixelText(dateTxt);
      g.text(date, ((cols - date.ww) / 2).round() - date.l, 6, v: .5);
      final nn = n.clamp(0, 8);
      for (var i = 0; i < nn; i++) {
        g.put(cols / 2 - (nn - 1) * 1.5 + i * 3, 15, 1, true);
      }
      final px = (40 * cols / 72).clamp(28, 48).roundToDouble();
      final h = DotFont.get(hh, px), m = DotFont.get(mm, px);
      if (h != null && m != null) {
        g.text(h, ((cols - h.ww) / 2).round() - h.l, 20, v: clockV, isRed: sleep);
        final my = 24 + h.hh;
        g.text(m, ((cols - m.ww) / 2).round() - m.l, my, v: clockV, isRed: sleep);
        final ty = my + m.hh + 8;
        drawTicker(g, st, segs, 2, cols - 2, ty, 16, t);
        hits.ticker = Rect.fromLTWH(o.dx, o.dy + (ty - 3) * pitch, size.width, 14 * pitch);
        hits.tickerX0 = o.dx;
        final top = ty + 12, r = math.min(cols * .25, (usable - top - 3) / 2).floorToDouble();
        if (r > 4) {
          final cy = top + r + 1;
          dotFace(g, cols / 2, cy, r, mood, t, confirming: s.b('confirming'), face: face);
          hits.face = Rect.fromCircle(center: o + Offset(cols / 2 * pitch, cy * pitch), radius: (r + 2) * pitch);
        }
      }
    }
    // De noche, los LEDs bajan (y la pantalla sufre menos).
    g.paint(canvas, o, pitch, bright: s.b('night') ? .72 : 1);
  }

  @override
  bool shouldRepaint(_PanelPainter old) => true;
}

/// Para que no se queden marcados el reloj ni la cara: todo se mueve unos pocos dp cada 3 minutos (no se nota).
Offset burnShift(J s) {
  final parts = s.s('clock').split(':');
  final step = (parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0) ~/ 3;
  return Offset((step * 2 % 5) - 2.0, (step * 3 % 5) - 2.0);
}

// ───────────────────────── el inicio ─────────────────────────

class LedHome extends StatefulWidget {
  const LedHome({super.key, required this.link});
  final Link link;

  @override
  State<LedHome> createState() => _LedHomeState();
}

class _LedHomeState extends State<LedHome> with SingleTickerProviderStateMixin {
  final time = ValueNotifier<double>(0);
  final st = TickerState();
  final hits = PanelHits();
  final face = FaceState();
  late final Ticker _ticker;
  bool open = false;

  /// El aviso que acaba de llegar (pasa en rojo por la cinta unos segundos).
  J? fresh;
  int shownNote = -1;
  Timer? freshTimer;

  Link get link => widget.link;

  @override
  void initState() {
    super.initState();
    // Unos 30 cuadros por segundo bastan para la cinta y la cara (y gastan la mitad).
    _ticker = createTicker((e) {
      final s = e.inMicroseconds / 1e6;
      if (s - time.value >= 1 / 31) time.value = s;
    })..start();
    link.addListener(_sync);
    final first = link.state.list('noteList');
    if (first.isNotEmpty) shownNote = first.first.i('id');
  }

  @override
  void dispose() {
    link.removeListener(_sync);
    freshTimer?.cancel();
    _ticker.dispose();
    time.dispose();
    super.dispose();
  }

  void _sync() {
    final notes = link.state.list('noteList');
    if (notes.isEmpty) return;
    final f = notes.first;
    if (f.b('fresh') && f.i('id') != shownNote) {
      shownNote = f.i('id');
      HapticFeedback.lightImpact();
      setState(() => fresh = f);
      freshTimer?.cancel();
      freshTimer = Timer(const Duration(seconds: 9), () {
        if (mounted) setState(() => fresh = null);
      });
    }
  }

  void _do(String? act, [Object? arg]) {
    if (act == null) return;
    HapticFeedback.selectionClick();
    if (act == 'notes') {
      freshTimer?.cancel();
      setState(() => fresh = null);
    }
    link.act(act, arg);
  }

  void _tap(TapUpDetails d) {
    final s = link.state;
    final p = d.localPosition;
    if (s.s('mood') == 'SLEEP') {
      if (hits.ticker.contains(p)) {
        final seg = st.spans.isEmpty ? null : st.spans.first.$3;
        if (seg?.act != null) return _do(seg!.act, seg.arg);
      }
      if ((s.o('sleep') ?? const J({})).b('manual')) _do('wake');
      return;
    }
    if (hits.face.contains(p)) return _do('face');
    if (hits.ticker.contains(p)) {
      final col = (p.dx - hits.tickerX0) / pitch;
      for (final (a, b, seg) in st.spans) {
        if (col >= a - 3 && col <= b + 3) return _do(seg.act, seg.arg);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final inset = s.safe(context);
    final rail = s.d('railInset');
    final sleep = s.s('mood') == 'SLEEP';
    final size = MediaQuery.sizeOf(context);
    final portrait = size.height > size.width;
    const barH = 52.0;
    final barBottom = inset.bottom + (portrait ? 26 : 12);
    return ColoredBox(
      color: const Color(0xFF000000),
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset.left, inset.top, inset.right + rail, 0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              // Vega mira hacia donde tocas.
              onPointerDown: (e) {
                final c = hits.face.center, half = math.max(1.0, hits.face.width / 2);
                face.touch((e.localPosition - c) / (half * 1.5), time.value);
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: _tap,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _PanelPainter(
                      s: s,
                      time: time,
                      st: st,
                      hits: hits,
                      fresh: fresh,
                      face: face,
                      bottom: sleep ? 0 : barH + barBottom + 4,
                    ),
                  ),
                ),
              ),
            ),
            if (!sleep && open)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() => open = false),
                  child: const ColoredBox(color: Color(0xB3000000)),
                ),
              ),
            if (!sleep)
              Positioned(
                left: 0,
                right: 0,
                bottom: barBottom,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutBack,
                      transitionBuilder: (c, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(a), alignment: Alignment.bottomCenter, child: c),
                      ),
                      child: open
                          ? Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: MoreActions(link: link, portrait: portrait, onDone: () => setState(() => open = false)),
                            )
                          : const SizedBox(),
                    ),
                    Transform.translate(
                      offset: burnShift(s),
                      child: DockBar(link: link, open: open, onPlus: () => setState(() => open = !open)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── la barra y el «+» ─────────────────────────

/// La barra de abajo (conversación, música, avisos, mesa) y el «+». También la usa el inicio «Bento».
class DockBar extends StatelessWidget {
  const DockBar({super.key, required this.link, required this.open, required this.onPlus, this.accent = _red});
  final Link link;
  final bool open;
  final VoidCallback onPlus;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    const h = 52.0;
    Widget item(IconData icon, String label, String act, {bool dot = false, bool selected = false}) => Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          link.act(act);
        },
        child: Container(
          width: 58,
          height: h - 10,
          decoration: ShapeDecoration(color: selected ? const Color(0xFF1C1C1E) : null, shape: const StadiumBorder()),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 20, color: selected ? const Color(0xFFFFFFFF) : _dim),
              if (dot)
                Positioned(
                  left: 34,
                  top: 9,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: h,
          padding: const EdgeInsets.all(5),
          decoration: const ShapeDecoration(
            color: Color(0xFF000000),
            shape: StadiumBorder(side: BorderSide(color: _line)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              item(CupertinoIcons.chat_bubble_fill, 'Conversación', 'chat'),
              item(CupertinoIcons.music_note, 'Música', 'music'),
              item(CupertinoIcons.bell_fill, 'Avisos', 'notes', dot: s.i('notes') > 0),
              item(CupertinoIcons.slider_horizontal_3, 'Mesa del PC', 'mesa'),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: open ? 'Cerrar' : 'Más acciones',
          child: GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              onPlus();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: h,
              height: h,
              decoration: BoxDecoration(
                color: open ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
                shape: BoxShape.circle,
                border: Border.all(color: open ? _line : const Color(0x00000000)),
              ),
              child: AnimatedRotation(
                duration: const Duration(milliseconds: 250),
                turns: open ? .125 : 0,
                child: Icon(CupertinoIcons.add, size: 22, color: open ? const Color(0xFFFFFFFF) : const Color(0xFF000000)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// El panel del «+»: lo de Vega (dormir, cámara, micro), las pantallas y los botones del PC.
class MoreActions extends StatelessWidget {
  const MoreActions({
    super.key,
    required this.link,
    required this.portrait,
    required this.onDone,
    this.accent = _red,
    this.extra = const [],
  });
  final Link link;

  /// Botones de más que hacen algo aquí mismo (como «Editar inicio» del Bento).
  final List<(IconData, String, VoidCallback)> extra;
  final bool portrait;
  final VoidCallback onDone;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final s = link.state;
    final cam = s.o('camera') ?? const J({});
    final pending = s.s('pendingId');
    // (icono, nombre, encendido, acción, argumento, cierra el panel)
    final items = <(IconData, String, bool, String, Object?, bool)>[
      (CupertinoIcons.moon_fill, 'Dormir', false, 'sleep', null, true),
      if (cam.b('available')) (CupertinoIcons.videocam_fill, 'Cámara', cam.b('on'), 'camera', null, false),
      (CupertinoIcons.mic_fill, 'Micro', s.b('mic'), 'mic', null, false),
      (CupertinoIcons.timer, 'Estudio', false, 'open', 'estudio', true),
      (CupertinoIcons.money_dollar_circle_fill, 'Gastos', false, 'open', 'gastos', true),
      (CupertinoIcons.book_fill, 'Moodle', false, 'open', 'moodle', true),
      (CupertinoIcons.flame_fill, 'Gimnasio', false, 'open', 'gimnasio', true),
      if (s.s('now') == 'game') (CupertinoIcons.game_controller_solid, 'Juego', false, 'game', null, true),
      (CupertinoIcons.gear_solid, 'Ajustes', false, 'more', true, true),
      for (final a in s.list('quick')) (symbol(a.s('icon')), a.s('label'), pending == a.s('id'), 'press', a.s('id'), false),
      for (final (i, e) in extra.indexed) (e.$1, e.$2, false, '', i, true),
    ];
    final cols = portrait ? 4 : math.min(items.length, 8);
    return Container(
      width: cols * 70.0 + 24,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      decoration: ShapeDecoration(
        color: const Color(0xFF0E0E10),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: _line),
        ),
      ),
      child: Wrap(
        runSpacing: 10,
        children: [
          for (final (icon, label, on, act, arg, closes) in items)
            Semantics(
              button: true,
              label: label,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (act.isEmpty) {
                    extra[arg! as int].$3();
                  } else {
                    link.act(act, arg);
                  }
                  if (closes) onDone();
                },
                child: SizedBox(
                  width: 70,
                  child: Column(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: ShapeDecoration(color: on ? accent : const Color(0xFF1C1C1E), shape: squircle(14)),
                        child: Icon(icon, size: 20, color: const Color(0xFFFFFFFF)),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(11, _dim, weight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
