// La cara «Robot» de Vega: una cabeza de plástico blanco lacado con un visor de cristal negro y los ojos de luz (LED)
// detrás del cristal. Es 3D de verdad (raymarching): la cabeza gira cuando mira, con luz de estudio, sombras suaves y
// oclusión, y una sombra en el suelo de la tarjeta. Con auriculares (de música o de juego) si toca.
//
// Las expresiones y los movimientos llegan ya calculados desde Dart (robot.dart); aquí solo se dibujan.

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform vec4 uView; // centro x, y (px, y hacia abajo), escala (px por unidad: media anchura de la cabeza), suelo (unidades)
uniform vec4 uRot;  // giro (y), cabeceo (x), ladeo (z), elevación
uniform vec4 uSq;   // aplastado x, y, z, brillo de los ojos (1 normal, menos dormida)
uniform vec4 uEL;   // ojo izquierdo: x, y, media anchura, media altura
uniform vec4 uER;
uniform vec4 uPL;   // párpado, ángulo del párpado, alegría (ojo «^»), —
uniform vec4 uPR;
uniform vec4 uM;    // boca: x, y, media anchura, sonrisa
uniform vec4 uX;    // boca abierta, se ve la boca, intensidad del halo, accesorio (0 nada, 1 auriculares, 2 con micro)
uniform vec3 uEye;  // el color de los ojos

out vec4 fragColor;

mat3 Minv;
float sMin;

mat3 rX(float a) { float c = cos(a), s = sin(a); return mat3(1, 0, 0, 0, c, s, 0, -s, c); }
mat3 rY(float a) { float c = cos(a), s = sin(a); return mat3(c, 0, -s, 0, 1, 0, s, 0, c); }
mat3 rZ(float a) { float c = cos(a), s = sin(a); return mat3(c, s, 0, -s, c, 0, 0, 0, 1); }

float sdRB2(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float sdRB3(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float sdCap(vec3 p, vec3 a, vec3 b, float r) { vec3 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * h) - r; }

float visor2(vec2 p) { return sdRB2(p - vec2(0.0, 0.03), vec2(0.70, 0.50), 0.44); }

float headL(vec3 q) {
  float d = sdRB3(q, vec3(1.0, 0.84, 0.74), 0.70);
  float g = max(abs(visor2(q.xy)) - 0.012, 0.52 - q.z); // la junta entre la carcasa y el visor
  return max(d, -g);
}

float phonesL(vec3 q) {
  if (uX.w < 0.5) return 9.0;
  // la diadema por encima y las dos orejeras
  float r = length(q.xy - vec2(0.0, -0.05));
  float band = max(max(abs(r - 1.08) - 0.045, abs(q.z) - 0.09), 0.18 - q.y) - 0.012;
  float cup = sdRB3(vec3(abs(q.x) - 1.0, q.y + 0.02, q.z), vec3(0.12, 0.33, 0.30), 0.12);
  float d = min(band, cup);
  if (uX.w > 1.5) d = min(d, sdCap(q, vec3(-1.08, -0.22, 0.12), vec3(-0.52, -0.62, 0.72), 0.035));
  return d;
}

vec3 toL(vec3 p) { return Minv * (p - vec3(0.0, uRot.w, 0.0)) / uSq.xyz; }
float map(vec3 p) { vec3 q = toL(p); return min(headL(q), phonesL(q)) * sMin; }

vec3 nor(vec3 p) {
  vec2 e = vec2(0.0015, -0.0015);
  return normalize(e.xyy * map(p + e.xyy) + e.yyx * map(p + e.yyx) + e.yxy * map(p + e.yxy) + e.xxx * map(p + e.xxx));
}

float soft(vec3 ro, vec3 rd) {
  float r = 1.0, t = 0.02;
  for (int i = 0; i < 20; i++) {
    float h = map(ro + rd * t);
    r = min(r, 9.0 * h / t);
    t += clamp(h, 0.03, 0.3);
    if (r < 0.002 || t > 4.0) break;
  }
  return clamp(r, 0.0, 1.0);
}

float occl(vec3 p, vec3 n) {
  float o = 0.0, s = 1.0;
  for (int i = 1; i <= 4; i++) {
    float h = 0.04 * float(i);
    o += (h - map(p + n * h)) * s;
    s *= 0.7;
  }
  return clamp(1.0 - 2.2 * o, 0.0, 1.0);
}

// Un estudio de fotografía: suelo oscuro, techo claro, una caja de luz arriba a la izquierda, una tira a la derecha y
// un contraluz.
vec3 env(vec3 r) {
  vec3 c = mix(vec3(0.012), vec3(0.05, 0.052, 0.056), smoothstep(-0.25, 0.25, r.y));
  c = mix(c, vec3(0.22, 0.23, 0.25), smoothstep(0.25, 1.0, r.y));
  c += vec3(5.0) * smoothstep(0.955, 0.975, dot(r, normalize(vec3(-0.55, 0.62, 0.55))));
  c += vec3(1.3, 1.35, 1.45) * smoothstep(0.975, 0.99, dot(r, normalize(vec3(0.92, 0.15, 0.35))));
  c += vec3(0.6) * smoothstep(0.985, 0.995, dot(r, normalize(vec3(0.1, 0.2, -1.0))));
  return c;
}

float eye(vec2 p, vec4 E, vec4 P, float side) {
  p -= E.xy;
  float w = E.z, h = max(E.w, 0.006);
  float d = sdRB2(p, vec2(w, h), min(w, h) * 0.98);
  float a = P.y * side, ly = h - 2.0 * h * P.x;
  d = max(d, (p.y - ly) * cos(a) - p.x * sin(a));
  if (P.z > 0.001) {
    float ra = w * 1.05, rb = w * 0.36;
    vec2 sc = vec2(sin(1.05), cos(1.05));
    vec2 a2 = p - vec2(0.0, -ra * 0.35);
    a2.x = abs(a2.x);
    float da = ((sc.y * a2.x > sc.x * a2.y) ? length(a2 - sc * ra) : abs(length(a2) - ra)) - rb;
    d = mix(d, da, P.z);
  }
  return d;
}

float mouth(vec2 p) {
  p -= uM.xy;
  float w = max(uM.z, 0.01), th = 0.021;
  float x = clamp(p.x, -w, w);
  float y = uM.w * 0.075 * (x * x / (w * w) - 0.45);
  float dl = length(vec2(p.x - x, p.y - y)) - th;
  float o = smoothstep(0.0, 0.12, uX.x);
  float hy = th + uX.x * 0.075, hx = w * 0.8 + th * 0.3;
  return mix(dl, sdRB2(p, vec2(hx, hy), min(hx, hy)), o);
}

float face(vec2 uv) { return min(min(eye(uv, uEL, uPL, -1.0), eye(uv, uER, uPR, 1.0)), mix(9.0, mouth(uv), uX.y)); }

vec3 aces(vec3 x) { return clamp(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }

void main() {
  Minv = rY(-uRot.x) * rX(-uRot.y) * rZ(-uRot.z);
  sMin = min(uSq.x, min(uSq.y, uSq.z));
  vec2 fc = FlutterFragCoord().xy;
  fc.y = uSize.y - fc.y;
  vec2 c = vec2(uView.x, uSize.y - uView.y);
  float D = 7.0;
  vec3 ro = vec3(0.0, 0.0, D);
  vec3 rd = normalize(vec3((fc - c) / (uView.z * D), -1.0));
  vec3 Lk = normalize(vec3(-0.55, 0.62, 0.55));
  vec3 col = vec3(0.0);
  float al = 0.0;

  // Solo se recorre dentro de una esfera que envuelve la cabeza (y los auriculares).
  vec3 oc = ro - vec3(0.0, uRot.w, 0.0);
  float b = dot(oc, rd), cc = dot(oc, oc) - 1.85 * 1.85, hd = b * b - cc;
  float t = 0.0;
  bool hit = false;
  if (hd > 0.0) {
    t = max(0.0, -b - sqrt(hd));
    for (int i = 0; i < 64; i++) {
      float d = map(ro + rd * t);
      if (d < 0.0008) { hit = true; break; }
      t += d;
      if (t > 12.0) break;
    }
  }
  if (hit) {
    vec3 p = ro + rd * t, n = nor(p), v = -rd;
    vec3 q = toL(p);
    vec3 nl = Minv * n;
    float ndv = max(dot(n, v), 0.0);
    float sh = soft(p + n * 0.004, Lk);
    float ao = occl(p, n);
    vec3 rf = reflect(rd, n);
    float F = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
    float s2 = visor2(q.xy);
    if (phonesL(q) < headL(q)) {
      // auriculares: grafito satinado, con un aro de luz del color de Vega en las orejeras
      vec3 alb = vec3(0.035, 0.037, 0.042);
      vec3 cl = alb * (2.2 * max(dot(n, Lk), 0.0) * sh + env(n) * 0.8) * ao;
      cl += env(rf) * (0.05 + 0.6 * F) * ao;
      cl += vec3(1.5) * pow(max(dot(rf, Lk), 0.0), 40.0) * sh;
      float ring = smoothstep(0.02, 0.0, abs(length(q.yz - vec2(-0.02, 0.0)) - 0.2)) * step(1.1, abs(q.x));
      cl += uEye * ring * 1.3 * uSq.w;
      col = cl;
    } else if (s2 < -0.013 && nl.z > 0.2) {
      // el visor: cristal negro, con los ojos LED debajo (un poco hundidos: se desplazan al girar la cabeza)
      vec3 vl = Minv * rd;
      vec2 uv = q.xy + vl.xy * (0.045 / max(-vl.z, 0.2));
      float e = face(uv);
      float pxu = 1.2 / uView.z;
      float core = smoothstep(pxu, -pxu, e);
      float cell = 0.024;
      vec2 gq = fract(uv / cell) - 0.5;
      float grid = mix(1.0, 0.55 + 0.45 * smoothstep(0.48, 0.25, length(gq)), smoothstep(2.5, 6.0, cell * uView.z));
      vec3 ec = uEye * uSq.w;
      vec3 em = ec * (exp(-max(e, 0.0) / 0.06) * 0.22 + exp(-max(e, 0.0) / 0.016) * 0.35) * uX.z + mix(ec, vec3(uSq.w), 0.12) * core * 1.15 * grid;
      vec3 glass = vec3(0.004, 0.005, 0.007) * (0.5 + 0.5 * ao);
      glass += em * (1.0 - F);
      glass += env(rf) * F * 1.2 * mix(0.4, 1.0, sh);
      glass += vec3(6.0) * pow(max(dot(rf, Lk), 0.0), 400.0) * sh;
      col = glass;
    } else {
      // la carcasa: plástico blanco lacado
      vec3 alb = vec3(0.80, 0.80, 0.82);
      float dif = max(dot(n, Lk), 0.0);
      float wrap = max((dot(n, Lk) + 0.35) / 1.35, 0.0);
      vec3 Lf = normalize(vec3(0.8, 0.1, 0.5));
      vec3 cl = alb * (vec3(1.0, 0.98, 0.95) * 1.7 * dif * sh + vec3(1.0, 0.97, 0.94) * 0.25 * wrap + env(n) * 0.65 + vec3(0.5, 0.55, 0.6) * 0.25 * max(dot(n, Lf), 0.0)) * ao;
      cl += env(rf) * F * (0.6 + 0.4 * sh) * ao;
      cl += vec3(1.0) * pow(max(dot(rf, Lk), 0.0), 140.0) * 3.0 * sh;
      cl += uEye * uSq.w * 0.18 * exp(-max(s2, 0.0) / 0.06) * step(0.2, nl.z) * uX.z; // la luz de los ojos en el borde
      col = cl;
    }
    al = 1.0;
  } else if (rd.y < 0.0) {
    // el suelo de la tarjeta: solo la sombra (y un poco de la luz de los ojos)
    float tf = (uView.w - ro.y) / rd.y;
    vec3 pf = ro + rd * tf;
    float sh = soft(pf + vec3(0.0, 0.002, 0.0), normalize(Lk + vec3(0.0, 0.6, 0.0)));
    float dd = map(pf);
    float contact = clamp(1.0 - dd / 0.55, 0.0, 1.0);
    al = (1.0 - sh) * 0.35 + contact * contact * 0.55;
    vec2 dxz = pf.xz;
    vec3 glow = uEye * uSq.w * 0.06 * exp(-dot(dxz, dxz) / 0.5) * uX.z;
    fragColor = vec4(glow, min(al + length(glow), 1.0));
    return;
  } else {
    fragColor = vec4(0.0);
    return;
  }
  fragColor = vec4(pow(aces(col * 1.05), vec3(1.0 / 2.2)), 1.0);
}
