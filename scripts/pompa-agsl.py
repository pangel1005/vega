"""Genera el sombreador de la cara «Pompa» para Android (AGSL) a partir del de Flutter.

Uso:  python scripts/pompa-agsl.py
Lee  vega_flutter/shaders/pompa.frag  y escribe  android/app/src/main/res/raw/pompa.agsl.
Así hay un solo sombreador que tocar: el de Flutter.
"""
import pathlib
import re

root = pathlib.Path(__file__).resolve().parent.parent
src = (root / "vega_flutter/shaders/pompa.frag").read_text(encoding="utf-8")

out = src
out = re.sub(r"^#version.*\n", "", out, flags=re.M)
out = re.sub(r"^#include.*\n", "", out, flags=re.M)
out = re.sub(r"^precision .*\n", "", out, flags=re.M)
out = re.sub(r"^out vec4 fragColor;\n", "", out, flags=re.M)
for a, b in [("vec2", "float2"), ("vec3", "float3"), ("vec4", "float4"), ("mat2", "float2x2")]:
    out = re.sub(rf"\b{a}\b", b, out)
out = out.replace("void main() {", "half4 main(float2 fragCoord) {")
out = out.replace("FlutterFragCoord().xy", "fragCoord")
out = re.sub(r"fragColor = (.*?);\n(\s*)return;", r"return half4(\1);", out)
out = re.sub(r"fragColor = (.*?);", r"return half4(\1);", out)
assert "fragColor" not in out and "Flutter" not in out.replace("Flutter.", ""), "quedó algo de Flutter"

head = "// GENERADO por scripts/pompa-agsl.py desde vega_flutter/shaders/pompa.frag: no editar a mano.\n"
dst = root / "android/app/src/main/res/raw/pompa.agsl"
dst.parent.mkdir(parents=True, exist_ok=True)
dst.write_text(head + out, encoding="utf-8")
print("escrito", dst)
