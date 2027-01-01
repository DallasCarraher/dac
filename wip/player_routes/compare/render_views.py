"""Renders one candidate model with the same cameras and lights for every route.

    blender -b --python-exit-code 1 -P render_views.py -- MODEL OUTDIR [--turntable] [--run-frame N]

MODEL is a .glb or .blend. The character stands on z=0 facing +Y, his right at +X, about 1.9 m
tall (the convention of player/ranger_source). If it has an armature with Idle and Run actions,
the standing views use Idle frame 0 and the run view uses Run; otherwise both use its own pose.
Writes OUTDIR/<view>.png with a transparent background; compose.py puts them beside the art.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
MODEL, OUT = args[0], args[1]
TURNTABLE = "--turntable" in args
RUN_FRAME = int(args[args.index("--run-frame") + 1]) if "--run-frame" in args else 3
os.makedirs(OUT, exist_ok=True)

# view: azimuth from his front toward his left (degrees), elevation (degrees), what to frame,
# framed height (m), focal length (mm), resolution, pose.
VIEWS = {
    # The standing illustration is seen from his right-front (his right ear and tattooed arm face
    # the viewer), so the front views use negative azimuths; the run is seen from behind his left.
    "stand_front34": (-32, 4, "body", 2.15, 50, (900, 1350), "Idle"),
    "run_back": (150, 12, "body", 2.15, 50, (900, 1350), "Run"),
    "head_front": (-28, 2, "head", 0.62, 85, (900, 900), "Idle"),
    "head_back": (155, 14, "head", 0.62, 85, (900, 900), "Run"),
    "hands": (-32, 4, "hand", 0.42, 85, (900, 900), "Idle"),
}


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if MODEL.endswith(".blend"):
        with bpy.data.libraries.load(MODEL) as (src, dst):
            dst.objects = src.objects
        for o in dst.objects:
            if o is not None:
                bpy.context.scene.collection.objects.link(o)
    else:
        bpy.ops.import_scene.gltf(filepath=MODEL)
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if arm:
        # Bone display shapes (glTF imports them as loose meshes) are not part of the body.
        meshes = [o for o in meshes if o.find_armature() is arm or o.parent is arm]
    for o in bpy.data.objects:
        if o.type == "MESH" and o not in meshes:
            o.hide_render = True
    return arm, meshes


def pose(arm, clip):
    if not arm:
        return
    action = bpy.data.actions.get(clip)
    if action is None:
        return
    arm.animation_data_create()
    arm.animation_data.action = action
    bpy.context.scene.frame_set(RUN_FRAME if clip == "Run" else 0)
    bpy.context.view_layer.update()


def world_points(meshes):
    deps = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in meshes:
        ev = o.evaluated_get(deps)
        m = ev.to_mesh()
        pts += [o.matrix_world @ v.co for v in list(m.vertices)[:: max(1, len(m.vertices) // 20000)]]
        ev.to_mesh_clear()
    return pts


def target(kind, arm, meshes):
    pts = world_points(meshes)
    top = max(p.z for p in pts)
    if kind == "body":
        cx = sum(p.x for p in pts) / len(pts)
        cy = sum(p.y for p in pts) / len(pts)
        return Vector((cx, cy, top / 2 + 0.03))
    if kind == "head":
        if arm and "Head" in arm.pose.bones:
            b = arm.pose.bones["Head"]
            return arm.matrix_world @ (b.head + (b.tail - b.head) * 0.75)
        sel = [p for p in pts if p.z > top - 0.36]
        return sum(sel, Vector()) / len(sel) + Vector((0, 0, -0.02))
    if arm and "HandR" in arm.pose.bones:
        b = arm.pose.bones["HandR"]
        return arm.matrix_world @ (b.head + (b.tail - b.head) * 0.9)
    side = [p for p in pts if p.x > 0.15 and 0.5 < p.z < 1.2]
    lo = min(p.z for p in side)
    sel = [p for p in side if p.z < lo + 0.16]
    return sum(sel, Vector()) / len(sel)


def lights():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.38, 0.44, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    for name, rot, energy, color, angle in (
        ("Key", (52, 0, -35), 3.2, (1.0, 0.93, 0.84), 12),
        ("Rim", (60, 0, 160), 2.0, (1.0, 0.85, 0.7), 6),
        ("Fill", (75, 0, 70), 0.6, (0.8, 0.82, 1.0), 30),
    ):
        data = bpy.data.lights.new(name, "SUN")
        data.energy, data.color, data.angle = energy, color, math.radians(angle)
        o = bpy.data.objects.new(name, data)
        o.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(o)


def camera():
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    return cam


def place(cam, aim, az, el, height, lens, res):
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = res
    cam.data.lens = lens
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 24
    dist = height / 2 / math.tan(math.atan(12 / lens))
    a, e = math.radians(az), math.radians(el)
    offset = Vector((-math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))) * dist
    cam.location = aim + offset
    cam.rotation_euler = (-offset).to_track_quat("-Z", "Y").to_euler()


def main():
    arm, meshes = load()
    lights()
    cam = camera()
    scene = bpy.context.scene
    scene.eevee.taa_render_samples = 32
    for name, (az, el, kind, height, lens, res, clip) in VIEWS.items():
        pose(arm, clip)
        place(cam, target(kind, arm, meshes), az, el, height, lens, res)
        scene.render.filepath = os.path.join(OUT, name + ".png")
        bpy.ops.render.render(write_still=True)
    if TURNTABLE:
        pose(arm, "Idle")
        aim = target("body", arm, meshes)
        frames = os.path.join(OUT, "turn")
        os.makedirs(frames, exist_ok=True)
        for i in range(72):
            place(cam, aim, i * 5, 6, 2.15, 50, (540, 810))
            scene.render.filepath = os.path.join(frames, f"{i:03d}.png")
            bpy.ops.render.render(write_still=True)


main()
