"""Rigs, skins and animates a textured mesh with the game's skeleton, and exports a glTF.

    blender -b --python-exit-code 1 -P build_rig.py -- TEXTURED.obj ALBEDO.png OUT.glb [--blend OUT.blend]

TEXTURED.obj and ALBEDO.png come from project_texture.py, in the convention of
player/ranger_source (feet on z=0, facing +Y, his right at +X, about 1.9 m tall).

1. The armature is player/ranger_source/rig.py's (same 37 bones, names, hierarchy and rolls),
   built read-only from that folder. Its rest pose follows the same model sheet the mesh was
   generated from, so the torso, legs and head already fit; only the arms are moved to the
   mesh: the elbow and wrist go to the middle of the arm's cross-section at their heights, and
   the hand bones are turned and scaled about the wrist so the finger tips reach the mesh's.
2. Skinning: Blender's automatic (heat) weights. If that leaves vertices without weights, the
   weights are made on a voxel-remeshed copy instead and copied over by nearest surface.
   The tunic flap bones may only move blue (tunic) vertices, so they do not drag the trousers;
   the hair bone only moves vertices high on the head.
3. The nine clips come from player/ranger_source/animations.py, which measures every bone from
   the rest pose, so it works on the moved joints.
"""

import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

SOURCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../player/ranger_source")
sys.path.insert(0, os.path.abspath(SOURCE))
sys.dont_write_bytecode = True  # Leave player/ranger_source untouched (no __pycache__ there).

import rig  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
MESH, ALBEDO, OUT = args[:3]
BLEND = args[args.index("--blend") + 1] if "--blend" in args else None
HAND_BONES = ("Hand", "Fingers1", "Fingers2", "Fingers3", "Thumb1", "Thumb2")


def load_mesh():
    bpy.ops.wm.obj_import(filepath=MESH, forward_axis="Y", up_axis="Z")
    obj = next(o for o in bpy.data.objects if o.type == "MESH")
    obj.name = obj.data.name = "Body"
    for p in obj.data.polygons:
        p.use_smooth = True
    mat = bpy.data.materials.new("Ranger")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.abspath(ALBEDO))
    bsdf = nodes["Principled BSDF"]
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    bsdf.inputs["Specular IOR Level"].default_value = 0.25
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def verts_of(obj):
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def arm_centre(v, side, z):
    """Middle of the arm's cross-section at height z: the outermost cluster of the slice."""
    s = v[(np.abs(v[:, 2] - z) < 0.01) & (v[:, 0] * side > 0.2)]
    xs = np.sort(s[:, 0] * side)
    gaps = np.where(np.diff(xs) > 0.03)[0]
    inner = xs[gaps[-1] + 1] if len(gaps) else xs[0]
    a = s[s[:, 0] * side >= inner]
    return Vector(((inner + xs[-1]) / 2 * side, (a[:, 1].min() + a[:, 1].max()) / 2, z))


def fit_arms(armature, v):
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    eb = armature.data.edit_bones
    for suffix, side in (("R", 1), ("L", -1)):
        upper, fore, hand = eb["UpperArm" + suffix], eb["Forearm" + suffix], eb["Hand" + suffix]
        elbow = arm_centre(v, side, fore.head.z)
        wrist_rig = hand.head.copy()
        wrist = arm_centre(v, side, wrist_rig.z)
        hand_v = v[(v[:, 0] * side > 0.34) & (v[:, 2] < 1.05)]
        tip = Vector(hand_v[np.argmin(hand_v[:, 2])])
        tip_rig = eb["Fingers3" + suffix].tail.copy()
        turn = (tip_rig - wrist_rig).rotation_difference(tip - wrist).to_matrix().to_4x4()
        size = (tip - wrist).length / (tip_rig - wrist_rig).length
        move = Matrix.Translation(wrist) @ turn @ Matrix.Scale(size, 4) @ Matrix.Translation(-wrist_rig)
        for name in HAND_BONES:
            eb[name + suffix].transform(move, scale=True, roll=True)
        for b in eb:
            if b.name.startswith("WrapTail") and b.name.endswith(suffix):
                b.translate(wrist - wrist_rig)
        upper.tail = elbow
        fore.head, fore.tail = elbow, wrist
        print(f"arm {suffix}: elbow {tuple(round(c, 3) for c in elbow)}, wrist {tuple(round(c, 3) for c in wrist)}, "
              f"hand scaled {size:.2f}")
    bpy.ops.object.mode_set(mode="OBJECT")


def skin(obj, armature):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    armature.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    missing = unweighted(obj)
    print("automatic weights: %d of %d vertices left without weights" % (missing, len(obj.data.vertices)))
    if missing > 0.002 * len(obj.data.vertices):
        proxy_weights(obj, armature)


def unweighted(obj):
    return sum(1 for v in obj.data.vertices if not any(g.weight > 1e-4 for g in v.groups))


def proxy_weights(obj, armature):
    """Heat weighting failed on parts of the mesh: weight a clean voxel copy and copy it over."""
    proxy = obj.copy()
    proxy.data = obj.data.copy()
    bpy.context.scene.collection.objects.link(proxy)
    proxy.parent = None
    proxy.vertex_groups.clear()
    for m in list(proxy.modifiers):
        proxy.modifiers.remove(m)
    rem = proxy.modifiers.new("Remesh", "REMESH")
    rem.mode, rem.voxel_size = "VOXEL", 0.008
    bpy.context.view_layer.objects.active = proxy
    bpy.ops.object.modifier_apply(modifier="Remesh")
    bpy.ops.object.select_all(action="DESELECT")
    proxy.select_set(True)
    armature.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    obj.vertex_groups.clear()
    for g in proxy.vertex_groups:
        obj.vertex_groups.new(name=g.name)
    dt = obj.modifiers.new("Weights", "DATA_TRANSFER")
    dt.object = proxy
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_move_to_index(modifier="Weights", index=0)
    bpy.ops.object.modifier_apply(modifier="Weights")
    bpy.data.objects.remove(proxy)
    print("proxy weights: %d vertices left without weights" % unweighted(obj))


def vertex_colors(obj):
    """Albedo color at each vertex, from its first UV."""
    img = obj.data.materials[0].node_tree.nodes["Image Texture"].image
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    uv = obj.data.uv_layers[0].data
    col = np.zeros((len(obj.data.vertices), 3))
    for loop in obj.data.loops:
        u, t = uv[loop.index].uv
        col[loop.vertex_index] = px[min(int(t * h), h - 1), min(int(u * w), w - 1), :3]
    return col


def limit_loose_parts(obj):
    """Flap bones move only the tunic (blue), the hair bone only the top of the head."""
    col = vertex_colors(obj)
    blue = (col[:, 2] > col[:, 0] * 1.2) & (col[:, 2] > 0.12)
    z = verts_of(obj)[:, 2]
    groups = {g.name: g for g in obj.vertex_groups}
    for v in obj.data.vertices:
        drop = []
        for g in v.groups:
            name = obj.vertex_groups[g.group].name
            if name.startswith("Flap") and not blue[v.index]:
                drop.append(name)
            if name == "Hair" and z[v.index] < 1.68:
                drop.append(name)
        for name in drop:
            groups[name].remove([v.index])
        if drop and not any(g.weight > 1e-4 for g in v.groups):
            # Nothing else moved this vertex: give it to the bone the loose part hangs from.
            groups["Head" if "Hair" in drop else "Hips"].add([v.index], 1.0, "REPLACE")
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj = load_mesh()
    armature = rig.build_armature()
    fit_arms(armature, verts_of(obj))
    skin(obj, armature)
    limit_loose_parts(obj)
    import animations

    animations.add_animations(armature)
    if BLEND:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(BLEND))
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format="GLB", export_yup=True,
                              export_animation_mode="ACTIONS", export_image_format="AUTO")
    print("exported", OUT, len(obj.data.vertices), "vertices")


main()
