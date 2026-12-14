// La cara «Pompa» de Vega: una pompa de jabón con la cara de luz flotando dentro.
//
// La pompa se calcula de una vez (es una esfera, algo aplastada o inclinada según la expresión) y solo la cara se
// recorre a pasos (raymarching), y solo dentro de la pompa: así le cuesta poco al teléfono.
//
// Las expresiones llegan ya suavizadas desde Dart (pompa.dart); aquí solo se dibujan.

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uT;
uniform vec4 uE1; // ojos: alto, ancho, alegría (ojos «^ ^»), —
uniform vec4 uE2; // mirada x, mirada y, inclinación de la cabeza, aplastado (negativo: estirado)
uniform vec4 uM;  // boca: curva (+ sonrisa, − triste), abierta, «o», ancho
uniform vec4 uX;  // mofletes, bote, energía, dormida
uniform vec3 uC;  // el color del ánimo
uniform vec3 uBg; // el color del fondo (el de la tarjeta), tal cual se ve

out vec4 fragColor;

const float RAD = 0.88; // la pompa
const float ZF = 0.32;  // la cara, dentro

mat2 rot(float a) {
  float c = cos(a), s = sin(a);
  return mat2(c, -s, s, c);
}

float rb2(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Un trazo plano (2D) con grosor y bordes redondos.
float ext(float d2, float z, float h, float r) {
  vec2 w = vec2(d2, abs(z) - h);
  return min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - r;
}

float ell2(vec2 p, vec2 r) {
  float k0 = length(p / r);
  float k1 = length(p / (r * r));
  return k0 * (k0 - 1.0) / max(k1, 1e-4);
}

float blink() {
  // (x·x y no pow(x, 2): pow con base negativa no da número en algunas gráficas)
  float x = (mod(uT, 4.7) - 4.4) * 13.0;
  float b = 1.0 - 0.92 * exp(-x * x);
  return mix(b, 1.0, max(uE1.z, uX.w));
}

float eye2(vec2 q) {
  q -= uE2.xy;
  float h = max(uE1.x * blink(), 0.012);
  float w = uE1.y;
  float dB = rb2(q, vec2(w, h), min(w, h));
  vec2 a = q - vec2(0.0, -0.03);
  float an = clamp(atan(a.x, a.y), -1.15, 1.15);
  vec2 cp = vec2(0.0, -0.03) + w * 1.25 * vec2(sin(an), cos(an));
  float dA = length(q - cp) - 0.032;
  return mix(dB, dA, uE1.z);
}

float mouth2(vec2 q) {
  float w = uM.w;
  float xc = clamp(q.x, -w, w);
  float y = uM.x * 0.09 * ((xc * xc) / (w * w) - 0.5);
  float dC = length(q - vec2(xc, y)) - 0.03;
  vec2 r = vec2(mix(w * 0.75, 0.06, uM.z), uM.y * 0.11 + uM.z * 0.065 + 0.001);
  float dE = ell2(q - vec2(0.0, -uM.y * 0.035), r);
  return mix(dC, dE, clamp((uM.y + uM.z) * 3.0, 0.0, 1.0));
}

float face(vec3 q) {
  q.z -= ZF;
  vec2 e = vec2(abs(q.x) - 0.27, q.y - 0.1);
  float d = ext(eye2(e), q.z, 0.03, 0.02);
  return min(d, ext(mouth2(q.xy - vec2(0.0, -0.2)), q.z, 0.03, 0.02));
}

// Del mundo a la cabeza (bote, inclinación y aplastado). Es afín: vale para puntos y, sin el bote, para direcciones.
vec3 toHead(vec3 p, float point) {
  p.y -= uX.y * point;
  p.xy *= rot(uE2.z);
  float s = uE2.w;
  p.y /= (1.0 - s);
  p.xz /= (1.0 + s * 0.5);
  return p;
}

vec3 env(vec3 d) {
  vec3 c = mix(vec3(0.02, 0.02, 0.035), vec3(0.16, 0.17, 0.24), clamp(d.y * 0.5 + 0.5, 0.0, 1.0));
  c += vec3(1.6) * smoothstep(0.93, 0.985, dot(d, normalize(vec3(-0.55, 0.75, 0.5))));
  c += vec3(0.8, 0.9, 1.0) * 0.8 * smoothstep(0.86, 0.97, dot(d, normalize(vec3(0.85, 0.2, 0.45))));
  c += uC * 0.9 * smoothstep(0.5, 1.0, dot(d, normalize(vec3(0.2, -0.7, -0.6))));
  c += vec3(1.0, 0.5, 0.8) * 0.25 * smoothstep(0.7, 1.0, dot(d, normalize(vec3(-0.9, -0.2, 0.2))));
  return c;
}

float blob(vec2 p, vec2 c, float k) {
  vec2 d = p - c;
  return exp(-k * dot(d, d));
}

// Lo que se ve a través de la pompa: manchas de color suaves que se mueven (como el fondo de iOS) y el color del ánimo.
vec3 inside(vec2 p) {
  vec3 c = vec3(0.0);
  c += vec3(0.2, 0.18, 0.75) * blob(p, vec2(-0.7 + 0.15 * sin(uT * 0.3), 0.5), 2.4);
  c += vec3(0.7, 0.14, 0.45) * blob(p, vec2(0.7, -0.5 + 0.15 * cos(uT * 0.25)), 2.2);
  c += vec3(0.08, 0.5, 0.65) * blob(p, vec2(0.6, 0.65), 2.8);
  c += uC * 0.4 * blob(p, vec2(-0.4, -0.7), 3.0);
  return c;
}

// El halo suave del color del ánimo detrás de la pompa (lo demás es transparente: se ve la tarjeta tal cual).
float halo(vec2 uv) {
  // …y se apaga del todo antes de los bordes, para que no se vea el recuadro.
  float ax = uSize.x / uSize.y;
  float fade = (1.0 - smoothstep(0.6, 0.97, abs(uv.y))) * (1.0 - smoothstep(0.6 * ax, 0.97 * ax, abs(uv.x)));
  return (0.07 + 0.05 * uX.z) * exp(-dot(uv, uv) * 1.6) * fade;
}

void main() {
  vec2 uv = (FlutterFragCoord().xy * 2.0 - uSize) / uSize.y;
  uv.y = -uv.y;
  float hl = halo(uv);
  vec4 bgOut = vec4(uC * hl, hl); // premultiplicado
  vec3 bg = uBg * (1.0 - hl) + uC * hl;

  vec3 ro = vec3(0.0, 0.0, 3.4);
  vec3 rd = normalize(vec3(uv, -2.4));
  vec3 lo = toHead(ro, 1.0);
  vec3 ld = toHead(rd, 0.0);

  // La pompa: dónde la toca el rayo.
  float a = dot(ld, ld);
  float b = dot(lo, ld);
  float c = dot(lo, lo) - RAD * RAD;
  float h = b * b - a * c;
  if (h <= 0.0) {
    fragColor = bgOut;
    return;
  }
  float t = (-b - sqrt(h)) / a;
  vec3 lp = lo + ld * t;
  vec3 n = normalize(lp);
  n.xy *= rot(-uE2.z);

  float cv = max(dot(-rd, n), 0.0);
  float fr = 0.04 + 0.96 * pow(1.0 - cv, 5.0);
  vec3 rf = env(reflect(rd, n));

  // La cara, dentro: se recorre a pasos solo aquí.
  vec3 ldn = normalize(ld);
  float tt = 0.02;
  float glow = 0.0;
  float hit = 0.0;
  for (int i = 0; i < 48; i++) {
    float d = face(lp + ldn * tt);
    glow += exp(-d * 24.0) * 0.011;
    if (d < 0.001) {
      hit = 1.0;
      break;
    }
    tt += d * 0.9;
    if (tt > 1.9) {
      break;
    }
  }

  // La cara es luz; sobre un fondo claro (el día de «Vega viva») sería invisible: entonces es tinta oscura de su color.
  float light = step(0.5, dot(uBg, vec3(0.299, 0.587, 0.114)));
  vec3 ec = mix(mix(vec3(1.0), uC, 0.4) * 1.7, uC * 0.12, light) * (1.0 - 0.55 * uX.w);
  vec3 tr = pow(bg, vec3(2.2)) + inside(uv * 1.25) * 0.55;
  if (hit > 0.5) {
    tr = ec;
  }
  // Los mofletes, sonrojados, en el plano de la cara.
  if (uX.x > 0.01) {
    float tp = (ZF - lp.z) / ldn.z;
    vec2 q = (lp + ldn * tp).xy;
    vec2 k = vec2(abs(q.x) - 0.45, q.y + 0.12);
    tr += vec3(1.0, 0.3, 0.45) * uX.x * 0.5 * exp(-dot(k, k) * 30.0);
  }
  tr += ec * glow * 0.45;

  // El irisado de la pompa de jabón, que se mueve despacio.
  float th = fr * 3.0 + dot(n, vec3(0.3, 0.6, 0.2)) * 2.0 + uT * 0.15;
  vec3 ir = 0.5 + 0.5 * cos(6.2831 * (vec3(0.0, 0.33, 0.67) + th));
  vec3 col = tr * 0.93 + rf * ir * (fr * 1.7 + 0.07) + rf * fr * 0.5;

  col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
  col = pow(clamp(col, 0.0, 1.0), vec3(0.4545));

  // Borde suave (sin dientes de sierra).
  float aa = smoothstep(0.0, 0.14, sqrt(h) / a);
  fragColor = mix(bgOut, vec4(col, 1.0), aa);
}
