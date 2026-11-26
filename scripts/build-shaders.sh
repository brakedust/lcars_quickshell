#!/usr/bin/env bash
# Compile the GLSL shaders in shell/shaders/ to Qt's .qsb format.
# Qt 6 doesn't compile shaders at runtime: ShaderEffect loads a .qsb that
# bundles SPIR-V plus GLSL/HLSL/MSL translations made by `qsb`.
# The .qsb files are committed, so this is only needed after editing a shader.
set -euo pipefail
QSB="$(command -v qsb || echo /usr/lib64/qt6/bin/qsb)"
cd "$(dirname "$0")/../shell/shaders"
for f in *.frag *.vert; do
  [ -e "$f" ] || continue
  echo "run: $QSB --qt6 -o $f.qsb $f"
  "$QSB" --qt6 -o "$f.qsb" "$f"
done
