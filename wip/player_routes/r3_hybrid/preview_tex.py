"""Quick flat-lit check of a textured OBJ from front, his right, his right-front, back, his left and his left-front.

    blender -b --python-exit-code 1 -P preview_tex.py -- MESH.obj ALBEDO.png OUT.png [--head]

The mesh is in the harness convention (facing +Y, his right at +X). --head frames the head only.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
mesh_path, albedo, out = args[:3]
head = "--head" in args
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.obj_import(filepath=mesh_path, forward_axis="Y", up_axis="Z")
obj = next(o for o in bpy.data.objects if o.type == "MESH")
mat = bpy.data.materials.new("M")
mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = bpy.data.images.load(albedo)
bsdf = mat.node_tree.nodes["Principled BSDF"]
mat.node_tree.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
obj.data.materials.clear()
obj.data.materials.append(mat)
for p in obj.data.polygons:
    p.use_smooth = True
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "FLAT"
scene.display.shading.color_type = "TEXTURE"
scene.render.film_transparent = False
w, h = (500, 500) if head else (400, 800)
scene.render.resolution_x, scene.render.resolution_y = w, h
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
zs = [v.co.z for v in obj.data.vertices]
top = max(zs)
center = Vector((0, 0, top - 0.17)) if head else Vector((0, 0, top / 2))
cam.data.ortho_scale = 0.42 if head else top * 1.05
paths = []
for name, az in (("front", 0), ("right", 270), ("q34right", -30), ("back", 180), ("left", 90), ("q34left", 32)):
    a = math.radians(az)
    # az turns the camera from his front toward his left (-X), as in the harness.
    off = Vector((-math.sin(a), math.cos(a), 0.0)) * 5
    cam.location = center + off
    cam.rotation_euler = (-off).to_track_quat("-Z", "Y").to_euler()
    p = os.path.join(os.path.dirname(os.path.abspath(out)), f"_prev_{name}.png")
    scene.render.filepath = p
    bpy.ops.render.render(write_still=True)
    paths.append(p)
sheet = bpy.data.images.new("sheet", w * len(paths), h)
px = [0.0] * (w * len(paths) * h * 4)
for i, f in enumerate(paths):
    im = bpy.data.images.load(f)
    src = list(im.pixels)
    for y in range(h):
        start = (y * w * len(paths) + i * w) * 4
        px[start:start + w * 4] = src[y * w * 4:(y + 1) * w * 4]
    os.remove(f)
sheet.pixels = px
sheet.filepath_raw = out
sheet.file_format = "PNG"
sheet.save()
