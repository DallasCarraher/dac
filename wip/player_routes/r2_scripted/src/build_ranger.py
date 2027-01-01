"""Builds the ranger: model, skeleton, texture and animations, from code alone.

    blender --background --python-exit-code 1 -P ranger_source/build_ranger.py -- --out DIR --final

--no-animations skips the clips, --no-bake keeps plain vertex colors, --final bakes a 2048
texture instead of 1024. Without --out it writes ../ranger.glb and ranger_albedo.png here.
"""

import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import body
import headhair
import rig
from kit import Model


def main():
    # Absolute, so the baked image is found again when the glTF is written.
    out = os.path.abspath(sys.argv[sys.argv.index("--out") + 1]) if "--out" in sys.argv else None
    bpy.ops.wm.read_factory_settings(use_empty=True)
    whole, right_hand = Model("Body"), Model("HandR")
    body.build(whole, right_hand)
    headhair.build(whole)
    pieces = [(len(o.data.vertices), int(o.data.attributes['mat'].data[0].value)) for o in whole.objects + right_hand.objects]
    print('Pieces', sorted(pieces, reverse=True)[:30])
    armature = rig.build_armature()
    # The right fist is its own object: the game throws it.
    objects = [whole.join(armature), right_hand.join(armature)]
    if "--no-bake" not in sys.argv:
        import bake

        bake.paint(objects, os.path.join(out or HERE, "ranger_albedo.png"), 2048 if "--final" in sys.argv else 1024)
    if "--no-animations" not in sys.argv:
        import animations

        animations.add_animations(armature)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out or HERE, "ranger.blend"))
    if "--no-bake" not in sys.argv:
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, "ranger.glb") if out else os.path.join(HERE, "..", "ranger.glb"),
                                  export_format="GLB", export_yup=True, export_animation_mode="ACTIONS", export_image_format="AUTO")
    print("Built", [(o.name, len(o.data.vertices), len(o.data.polygons)) for o in objects])


if __name__ == "__main__":
    main()
