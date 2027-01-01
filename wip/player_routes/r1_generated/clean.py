"""Turns a raw generated mesh into the game's convention and reduces it.

    .work/venv/bin/python clean.py RAW.glb OUT.ply [--height 1.9] [--verts 38000]

Image-to-3D meshes (Hunyuan3D) come out as one dense marching-cubes surface in glTF axes, the
figure facing +Z (glTF) with Y up. This writes a PLY in Blender axes and the convention of
player/ranger_source: feet on z=0, facing +Y, his right at +X, `--height` meters tall.

Cleaning: keeps only the largest connected piece, so floaters and loose inner shells go. Reducing: quadric edge collapse to about `--verts` vertices, with the
head (face and hair) and the hands weighted so they keep more of their detail than the trunk.
"""

import argparse

import numpy as np
import pymeshlab
import trimesh

ap = argparse.ArgumentParser()
ap.add_argument("raw")
ap.add_argument("out")
ap.add_argument("--height", type=float, default=1.9)
ap.add_argument("--verts", type=int, default=38000)
a = ap.parse_args()

scene = trimesh.load(a.raw)
mesh = scene.to_geometry() if hasattr(scene, "to_geometry") else scene
# glTF (x, y up, z front) -> Blender (x his right, y front, z up) for a figure facing +Z in glTF:
# turning it to face +Y puts glTF -X at his right.
v = mesh.vertices
mesh = trimesh.Trimesh(np.column_stack([-v[:, 0], v[:, 2], v[:, 1]]), mesh.faces, process=True)
parts = mesh.split(only_watertight=False)
parts = sorted(parts, key=lambda p: len(p.faces), reverse=True)
mesh = parts[0]
print("pieces", len(parts), "kept", len(mesh.vertices), "vertices")

lo, hi = mesh.bounds
scale = a.height / (hi[2] - lo[2])
mesh.apply_translation(-np.array([(lo[0] + hi[0]) / 2, 0, lo[2]]))
mesh.apply_scale(scale)
# Center front to back on the legs and trunk, not on hair or boot toes.
mid = mesh.vertices[(mesh.vertices[:, 2] > 0.5) & (mesh.vertices[:, 2] < 1.3)]
mesh.apply_translation([0, -np.median(mid[:, 1]), 0])

ms = pymeshlab.MeshSet()
ms.add_mesh(pymeshlab.Mesh(mesh.vertices, mesh.faces))
p = mesh.vertices
# Detail weight: high on the head and the hands, low elsewhere.
head = np.clip((p[:, 2] - 1.45) / 0.1, 0, 1)
hands = np.clip((np.abs(p[:, 0]) - 0.36) / 0.06, 0, 1) * (p[:, 2] < 1.05)
quality = 1.0 + 5.0 * head + 5.0 * hands
ms.clear()
ms.add_mesh(pymeshlab.Mesh(p, mesh.faces, v_scalar_array=quality))
ms.meshing_decimation_quadric_edge_collapse(targetfacenum=int(a.verts * 2), qualityweight=True, preservenormal=True,
                                            preservetopology=True, planarquadric=True, qualitythr=0.4)
ms.meshing_remove_unreferenced_vertices()
out = ms.current_mesh()
print("reduced to", out.vertex_number(), "vertices,", out.face_number(), "faces")
final = trimesh.Trimesh(out.vertex_matrix(), out.face_matrix(), process=True)
final.fix_normals()
print("bounds", final.bounds.round(3).tolist(), "watertight", final.is_watertight)
final.export(a.out)
