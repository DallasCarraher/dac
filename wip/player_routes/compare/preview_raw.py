"""Quick grey-clay preview of a raw generated mesh from front, right side, back and three-quarter.

    blender -b --python-exit-code 1 -P preview_raw.py -- MODEL.glb OUT.png [--head]

Generated meshes come out of glTF import facing -Y; the views assume that.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
model, out = args[0], args[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=model)
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
for o in meshes:
    for p in o.data.polygons:
        p.use_smooth = True
pts = [o.matrix_world @ v.co for o in meshes for v in list(o.data.vertices)[::7]]
lo = Vector([min(p[i] for p in pts) for i in range(3)])
hi = Vector([max(p[i] for p in pts) for i in range(3)])
center, size = (lo + hi) / 2, max(hi - lo)
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "SINGLE"
scene.display.shading.single_color = (0.75, 0.7, 0.66)
scene.display.shading.show_cavity = True
scene.render.film_transparent = False
scene.render.resolution_x, scene.render.resolution_y = 600, 800
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = size * 1.05
frames = []
for name, az in (("front", 0), ("right", 90), ("back", 180), ("q34", 35)):
    a = math.radians(az)
    # Front looks from -Y; az turns the camera toward the figure's right (+X... seen from -Y, his right is -X).
    off = Vector((-math.sin(a), -math.cos(a), 0.0)) * size * 3
    cam.location = center + off
    cam.rotation_euler = (-off).to_track_quat("-Z", "Y").to_euler()
    path = os.path.join(os.path.dirname(out), f"_{name}.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    frames.append(path)
img = bpy.data.images.new("sheet", 600 * len(frames), 800)
px = [0.0] * (600 * len(frames) * 800 * 4)
for i, f in enumerate(frames):
    im = bpy.data.images.load(f)
    src = list(im.pixels)
    for y in range(800):
        row = src[y * 600 * 4:(y + 1) * 600 * 4]
        start = (y * 600 * len(frames) + i * 600) * 4
        px[start:start + 600 * 4] = row
    os.remove(f)
img.pixels = px
img.filepath_raw = out
img.file_format = "PNG"
img.save()
print("dims", hi - lo)
