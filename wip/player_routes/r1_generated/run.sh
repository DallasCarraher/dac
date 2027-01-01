#!/bin/sh
# Route 1, end to end: generated mesh -> cleaned, textured, rigged ranger.glb -> harness renders
# and comparison sheets.
#
#     wip/player_routes/r1_generated/run.sh [RAW.glb] [VIEWS_DIR]
#
# Defaults: gen/body_s1234.glb and gen/views_body (front.png, right.png, back.png).
# Writes build/ (body_clean.ply, tex/, ranger.glb), renders/ and compare/.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
PY="$ROOT/.work/venv/bin/python"
BLENDER=${BLENDER:-"$HOME/Applications/Blender4.5.app/Contents/MacOS/Blender"}
RAW=${1:-"$HERE/gen/body_s1234.glb"}
VIEWS=${2:-"$HERE/gen/views_body"}
cd "$HERE"
mkdir -p build
"$PY" clean.py "$RAW" build/body_clean.ply
"$PY" project_texture.py build/body_clean.ply build/tex \
    --front "$VIEWS/front.png" --right "$VIEWS/right.png" --back "$VIEWS/back.png"
"$BLENDER" -b --python-exit-code 1 -P build_rig.py -- build/tex/textured.obj build/tex/albedo.png build/ranger.glb
rm -rf renders
"$BLENDER" -b --python-exit-code 1 -P ../compare/render_views.py -- build/ranger.glb renders --turntable
"$PY" ../compare/compose.py renders compare "Route 1 generated"
