"""The ranger's head and hair, from a generated mesh instead of headhair.py's scripted ones.

The mesh (Hunyuan3D-2mv, from the head turnaround) is placed, decimated and cut at the neck by
../prep_head.py, and painted from the turnaround views by ../project_head.py, which write
../work/tex/textured.obj and albedo.png. Here it becomes one piece of the model: its own UV map
("HeadUV") goes along so bake.py can copy that painting into the one texture.
"""

import os

import numpy as np

import kit
from body import SKIN
from kit import smoothstep

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "..", "work", "tex")
ALBEDO = os.path.abspath(os.path.join(TEX, "albedo.png"))


def read_obj(path):
    verts, uvs, faces, corners = [], [], [], []
    with open(path) as f:
        for line in f:
            k, *rest = line.split()
            if k == "v":
                verts.append([float(x) for x in rest])
            elif k == "vt":
                uvs.append([float(x) for x in rest[:2]])
            elif k == "f":
                ids = [c.split("/") for c in rest]
                faces.append([int(v) - 1 for v, _ in ids])
                corners.append([uvs[int(t) - 1] for _, t in ids])
    return np.array(verts), faces, np.array(corners)


def weigh(p):
    """Rigid on the head, a short blend down the neck into the chest."""
    z = p[:, 2]
    head = smoothstep(z, 1.425, 1.465)
    neck = (1 - head) * smoothstep(z, 1.385, 1.420)
    return {"Head": head, "Neck": neck, "Chest": 1 - head - neck}


def build(m):
    verts, faces, corners = read_obj(os.path.join(TEX, "textured.obj"))
    obj = m.add(verts, faces, kit.PAINTED, SKIN, weigh, sharp=180)
    # Matched by vertex: making the normals agree may have turned some faces round.
    uv = []
    for poly, face, corner in zip(obj.data.polygons, faces, corners):
        at = dict(zip(face, corner))
        uv += [at[obj.data.loops[i].vertex_index] for i in poly.loop_indices]
    uv = np.array(uv).reshape(-1)
    obj.data.uv_layers.new(name="HeadUV").data.foreach_set("uv", uv)
    # The same charts go into the one texture: smart projection would cut the noisy decimated
    # surface into hundreds of crumbs, and every cut shows.
    obj.data.uv_layers["UVMap"].data.foreach_set("uv", uv)
    obj.data.attributes["unrolled"].data.foreach_set("value", np.ones(len(obj.data.polygons), int))
    obj.data.uv_layers.active = obj.data.uv_layers["UVMap"]
