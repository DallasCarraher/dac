#!/bin/sh
# Rebuilds route 3: head mesh, its painting, the model, the harness renders and the comparisons.
set -e
cd "$(dirname "$0")"
R3=$(pwd)
PY=../../../.work/venv/bin/python
BLENDER=~/Applications/Blender4.5.app/Contents/MacOS/Blender
$PY prep_head.py --faces 19500
$PY project_head.py work/head.ply work/tex --register work/bust_full.ply --front gen/views_head/front.png \
    --right gen/views_head/right.png --back gen/views_head/back.png --head 0 --no-warp --sharp 12 --face-from 0.03 --weak 0.02
mkdir -p build
(cd src && $BLENDER --background --python-exit-code 1 -P build_ranger.py -- --out "$R3/build" --final > "$R3/build/log.txt" 2>&1)
cd ../compare
$BLENDER -b --python-exit-code 1 -P render_views.py -- ../r3_hybrid/build/ranger.glb ../r3_hybrid/renders "$@" > ../r3_hybrid/build/render.log 2>&1
$PY compose.py ../r3_hybrid/renders ../r3_hybrid/compare "Route 3 hybrid"
