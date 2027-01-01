"""Turns the generated bust into the ranger's head: placed on his neck, decimated, cut at the neck.

    .work/venv/bin/python prep_head.py [--faces 16000]

Reads gen/head_s1234.glb. Writes, in work/:
  bust_full.ply  the whole decimated bust, placed (used only to register the views on)
  head.ply       the head: cut at the neck, with a short neck that runs down into the body's
Then project_head.py paints head.ply from the turnaround views (see build_head.sh).

Placement: the generated mesh is about 2 units tall and faces +Z in glTF. Its chin, the middle
of its neck and its face's middle line go onto the scripted head's (chin 1.475 m, neck middle
y -0.010), at SCALE meters per unit. The scripted skull is 0.20 m across at the temples and the
generated one 0.73 units (0.274 m/unit); a little more, because the style illustration's face is
fuller than the scripted head's and the generated face is narrow.
"""

import argparse
import os

import numpy as np
import pymeshlab
import trimesh

HERE = os.path.dirname(os.path.abspath(__file__))
SCALE = 0.295
# In the generated mesh's own units (ranger axes): face middle x, neck middle y, chin height.
ORIGIN = np.array((-0.010, 0.020, -0.360))
# Where that goes on the body.
TARGET = np.array((0.0, -0.010, 1.475))
CUT = 1.437  # Below this the bust becomes its collar.
# The body's neck at the bottom of the bridge (body.build_neck): height, middle y, half widths.
FOOT = (1.398, -0.014, 0.0615, 0.0585)


def placed(v):
    """glTF axes (Y up, facing +Z, his right at -X) to the ranger's (Z up, facing +Y, right +X), in meters."""
    r = np.column_stack([-v[:, 0], v[:, 2], v[:, 1]])
    return (r - ORIGIN) * SCALE + TARGET


def decimate(verts, faces, target):
    ms = pymeshlab.MeshSet()
    ms.add_mesh(pymeshlab.Mesh(verts, faces))
    ms.meshing_remove_duplicate_vertices()
    ms.meshing_decimation_quadric_edge_collapse(targetfacenum=target, qualitythr=0.5, preservenormal=True,
                                                preservetopology=True, optimalplacement=True, planarquadric=True)
    m = ms.current_mesh()
    return m.vertex_matrix(), m.face_matrix()


def cut_above(verts, faces, z):
    """Keeps what lies above the plane at height z, splitting the triangles it crosses."""
    verts = list(map(np.asarray, verts))
    split = {}

    def at(a, b):
        key = (min(a, b), max(a, b))
        if key not in split:
            pa, pb = verts[a], verts[b]
            t = (z - pa[2]) / (pb[2] - pa[2])
            split[key] = len(verts)
            verts.append(pa + (pb - pa) * t)
        return split[key]

    out = []
    for f in faces:
        up = [verts[i][2] >= z for i in f]
        if all(up):
            out.append(list(f))
            continue
        if not any(up):
            continue
        # Rotate so the odd one out comes first.
        k = next(i for i in range(3) if up[i] != up[(i + 1) % 3] and up[i] != up[(i + 2) % 3])
        a, b, c = f[k], f[(k + 1) % 3], f[(k + 2) % 3]
        ab, ac = at(a, b), at(a, c)
        if up[k]:
            out.append([a, ab, ac])
        else:
            out += [[ab, b, c], [ab, c, ac]]
    mesh = trimesh.Trimesh(np.array(verts), np.array(out), process=False)
    mesh.remove_unreferenced_vertices()
    return mesh


def bridge(mesh):
    """Runs the cut's open edge down in rings to the body's neck, so the two meet without a gap."""
    edges = mesh.edges[trimesh.grouping.group_rows(mesh.edges_sorted, require_count=1)]
    # The open edge as one ordered loop.
    nxt = {a: b for a, b in edges}
    start = edges[0][0]
    loop = [start]
    while nxt[loop[-1]] != start:
        loop.append(nxt[loop[-1]])
    loop = np.array(loop)
    print("cut loop:", len(loop), "of", len(edges), "open edges")
    ring0 = mesh.vertices[loop]
    z, cy, rx, ry = FOOT
    mid = np.array((0.0, cy))
    angle = np.arctan2((ring0[:, 1] - cy) / ry, ring0[:, 0] / rx)
    foot = np.column_stack([rx * np.cos(angle), cy + ry * np.sin(angle), np.full(len(loop), z)])
    verts, faces = list(mesh.vertices), [list(f) for f in mesh.faces]
    prev = loop
    steps = 4
    for k in range(1, steps + 1):
        t = k / steps
        e = t * t * (3 - 2 * t)
        ring = ring0 * (1 - e) + foot * e
        ring[:, 2] = ring0[:, 2] + (z - ring0[:, 2]) * t
        ids = np.arange(len(verts), len(verts) + len(loop))
        verts += list(ring)
        n = len(loop)
        for i in range(n):
            j = (i + 1) % n
            faces.append([prev[i], prev[j], ids[j]])
            faces.append([prev[i], ids[j], ids[i]])
        prev = ids
    return trimesh.Trimesh(np.array(verts), np.array(faces), process=False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--faces", type=int, default=16000)
    a = ap.parse_args()
    work = os.path.join(HERE, "work")
    os.makedirs(work, exist_ok=True)
    src = trimesh.load(os.path.join(HERE, "gen", "head_s1234.glb")).to_geometry()
    verts = placed(np.asarray(src.vertices, float))
    faces = np.asarray(src.faces)
    # Inside out after the axis swap? Keep the faces' outward winding.
    v, f = decimate(verts, faces, a.faces)
    full = trimesh.Trimesh(v, f, process=True)
    if full.volume < 0:
        full.invert()
    full.export(os.path.join(work, "bust_full.ply"))
    head = cut_above(full.vertices, full.faces, CUT)
    # Keep the biggest piece: the cut can leave crumbs of collar.
    parts = head.split(only_watertight=False)
    head = max(parts, key=lambda p: len(p.faces))
    head = bridge(head)
    head.export(os.path.join(work, "head.ply"))
    print("bust", len(full.vertices), "verts; head", len(head.vertices), "verts,", len(head.faces), "faces;",
          "z", head.vertices[:, 2].min().round(3), head.vertices[:, 2].max().round(3))


if __name__ == "__main__":
    main()
