"""Mesh-building helpers for the ranger: lofts, tubes, ribbons laid on a surface, and pieces.

A piece is one closed or open bit of the character (a boot collar, a finger, a hair lock). Each
is built from a few hand-placed points, optionally smoothed (subsurf) or given rounded edges
(bevel), then gets its color, its material number and its bone weights, and all pieces of an
object are joined at the end. Points are numpy arrays, meters, +X his right, +Y his front, +Z up.
"""

import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import rig

# What a face is made of; bake.py picks its painting rules by these.
MATERIALS = ["skin", "cloth", "trousers", "leather", "boot", "sole", "wrap", "hair", "undercut", "flat", "stud", "cuff", "painted"]
for _i, _n in enumerate(MATERIALS):
    globals()[_n.upper()] = _i


def srgb(code):
    """'#RRGGBB' to linear color."""
    c = np.array([int(code[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def smoothstep(x, lo, hi):
    t = np.clip((np.asarray(x, float) - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def spline(points, count):
    """count+1 rows along a smooth curve through the rows of `points` (Catmull-Rom, any width of row)."""
    p = np.asarray(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    n = len(p) - 3
    out = []
    for i in range(count + 1):
        u = min(i / count * n, n - 1e-6)
        k, t = int(u), u - int(u)
        a, b, c, d = p[k:k + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


def table(rows, z):
    """Smoothly reads a table whose first column is z (any order)."""
    r = np.array(sorted(rows), float)
    z = np.clip(np.asarray(z, float), r[0, 0], r[-1, 0])
    out = []
    for j in range(1, r.shape[1]):
        # Monotone cubic between rows: no overshoot past the listed numbers.
        x, y = r[:, 0], r[:, j]
        h, s = np.diff(x), np.diff(y) / np.diff(x)
        m = np.concatenate([[s[0]], np.where(s[:-1] * s[1:] > 0, 2 * s[:-1] * s[1:] / (s[:-1] + s[1:] + 1e-12), 0), [s[-1]]])
        k = np.clip(np.searchsorted(x, z, "right") - 1, 0, len(h) - 1)
        t = (z - x[k]) / h[k]
        out.append(y[k] * (1 + 2 * t) * (1 - t) ** 2 + m[k] * h[k] * t * (1 - t) ** 2 + y[k + 1] * t * t * (3 - 2 * t)
                   + m[k + 1] * h[k] * t * t * (t - 1))
    return out


def oval(center, a, b, ra, rb, n, square=2.0, phase=0.0):
    """A ring of n points: center + a*ra*cos + b*rb*sin, squared off when square > 2."""
    t = np.arange(n) / n * math.tau + phase
    c, s = np.cos(t), np.sin(t)
    c, s = np.sign(c) * np.abs(c) ** (2 / square), np.sign(s) * np.abs(s) ** (2 / square)
    return np.asarray(center, float) + np.outer(c * ra, a) + np.outer(s * rb, b)


class Faces(list):
    """Faces plus, for each, the texture coordinates of its corners in meters."""

    uv = None


def loft(rings, cap0=True, cap1=True, closed=True):
    """Vertices and faces joining rings of equal length, unrolled like a paper tube.

    The seam of the unrolled tube runs along the rings' first points."""
    rings = np.asarray(rings, float)
    n, k = rings.shape[:2]
    faces, uv = Faces(), []
    around = np.linalg.norm(np.roll(rings, -1, 1) - rings, axis=2)
    if not closed:
        around = around[:, :-1]
    u = np.concatenate([[0], np.cumsum(around.mean(0))])
    v = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(rings, axis=0), axis=2).mean(1))])
    for r in range(n - 1):
        for i in range(k if closed else k - 1):
            j = (i + 1) % k
            faces.append((r * k + i, r * k + j, (r + 1) * k + j, (r + 1) * k + i))
            uv.append(((u[i], v[r]), (u[i + 1], v[r]), (u[i + 1], v[r + 1]), (u[i], v[r + 1])))
    for r, wanted in ((0, cap0), (n - 1, cap1)):
        if wanted:
            c = rings[r] - rings[r].mean(0)
            axes = np.linalg.svd(c, full_matrices=False)[2][:2]
            order = range(k) if r else range(k - 1, -1, -1)
            faces.append(tuple(r * k + i for i in order))
            uv.append([tuple(axes @ c[i]) for i in order])
    faces.uv = uv
    return rings.reshape(-1, 3), faces


def fuse(parts, voxel=0.006, smooth=6, keep=0.4):
    """Melts overlapping closed lofts into one skin, like pressing clay together. Returns verts and faces."""
    verts, faces = [], []
    for v, f in parts:
        base = len(verts)
        verts += np.asarray(v).tolist()
        faces += [[i + base for i in q] for q in f]
    data = bpy.data.meshes.new("fuse")
    data.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new("fuse", data)
    bpy.context.scene.collection.objects.link(obj)
    m = obj.modifiers.new("r", "REMESH")
    m.mode, m.voxel_size = "VOXEL", voxel
    m = obj.modifiers.new("s", "SMOOTH")
    m.factor, m.iterations = 0.5, smooth
    m = obj.modifiers.new("d", "DECIMATE")
    m.ratio = keep
    new = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    out = positions(new), [tuple(q.vertices) for q in new.polygons]
    bpy.data.objects.remove(obj)
    return out


def frames(path, hint):
    """Tangent, side and up at every point of a path; `hint` is roughly where up points (one or per point)."""
    path = np.asarray(path, float)
    t = unit(np.gradient(path, axis=0))
    hint = np.broadcast_to(np.asarray(hint, float), path.shape)
    side = unit(np.cross(t, hint))
    return t, side, np.cross(side, t)


class Model:
    """Collects finished pieces and joins them into one object."""

    def __init__(self, name):
        self.name, self.objects = name, []

    def add(self, verts, faces, mat, color, weigh, subsurf=0, bevel=0.0, segments=2, solid=0.0, aux=None,
            sharp=None, crease=None, bevel_angle=30, mirror=False, solid_offset=-1.0, flip=False, as_given=False):
        """Adds a piece.

        color: '#hex' or an (n,3) array of linear colors per vertex.
        weigh: positions (n,3) -> {bone: weights}. Bones ending in "?" take the side's letter.
        aux: (n,2) numbers for the painter: hair uses (along the lock, across it).
        as_given: keep the faces' own front sides (thin patches).
        mirror: also add the mirrored piece on his left (x -> -x).
        """
        verts = np.asarray(verts, float)
        for sign in ((1, -1) if mirror else (1,)):
            side = "R" if verts[:, 0].mean() * sign >= 0 else "L"
            data = bpy.data.meshes.new("piece")
            data.from_pydata((verts * (sign, 1, 1)).tolist(), [], [list(f) for f in faces])
            n = len(data.vertices)
            # Pieces that keep their unrolled tubes are marked; the painter unwraps the rest itself.
            unrolled = getattr(faces, "uv", None) is not None and not (solid or bevel)
            layer = data.uv_layers.new(name="UVMap")
            if unrolled:
                layer.data.foreach_set("uv", np.array([c for corners in faces.uv for c in corners], float).ravel())
            col = data.attributes.new("col", "FLOAT_COLOR", "POINT")
            c = np.ones((n, 4))
            c[:, :3] = srgb(color) if isinstance(color, str) else color
            col.data.foreach_set("color", c.ravel())
            ax = data.attributes.new("aux", "FLOAT_VECTOR", "POINT")
            a = np.zeros((n, 3))
            if aux is not None:
                a[:, :np.shape(aux)[1]] = aux
            ax.data.foreach_set("vector", a.ravel())
            bm = bmesh.new()
            bm.from_mesh(data)
            if solid == 0.0 and not as_given:
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            if flip:
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
            if crease:
                layer = bm.edges.layers.float.new("crease_edge")
                for e in bm.edges:
                    e[layer] = crease(e)
            bm.to_mesh(data)
            bm.free()
            obj = bpy.data.objects.new("piece", data)
            bpy.context.scene.collection.objects.link(obj)
            if solid:
                m = obj.modifiers.new("s", "SOLIDIFY")
                m.thickness, m.offset, m.use_even_offset = solid, solid_offset, False
            if subsurf:
                m = obj.modifiers.new("d", "SUBSURF")
                m.levels = m.render_levels = subsurf
            if bevel:
                m = obj.modifiers.new("b", "BEVEL")
                m.width, m.segments, m.angle_limit = bevel, segments, math.radians(bevel_angle)
                m.use_clamp_overlap = True
            if solid or subsurf or bevel:
                deps = bpy.context.evaluated_depsgraph_get()
                new = bpy.data.meshes.new_from_object(obj.evaluated_get(deps))
                obj.modifiers.clear()
                obj.data = new
            data = obj.data
            p = positions(data)
            for bone, w in weigh(p).items():
                bone = bone.replace("?", side)
                group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                w = np.broadcast_to(np.asarray(w, float), len(p))
                for i in np.nonzero(w > 0.004)[0]:
                    group.add([int(i)], float(w[i]), "ADD")
            m = data.attributes.new("mat", "FLOAT", "FACE")
            m.data.foreach_set("value", np.full(len(data.polygons), float(mat)))
            done = data.attributes.new("unrolled", "INT", "FACE")
            done.data.foreach_set("value", np.full(len(data.polygons), int(unrolled)))
            data.shade_smooth()
            data.set_sharp_from_angle(angle=math.radians(sharp if sharp is not None else 50))
            self.objects.append(obj)
        return obj

    def tube(self, points, radii, hint, mat, color, weigh, count=8, n=8, square=2.0, flat=1.0, **more):
        """A tapering tube through points; radii belong to the points."""
        rows = spline(np.column_stack([points, radii]), count)
        _, side, up = frames(rows[:, :3], hint)
        rings = [oval(r[:3], s, u, r[3], r[3] * flat, n, square) for r, s, u in zip(rows, side, up)]
        return self.add(*loft(rings), mat, color, weigh, **more)

    def join(self, armature):
        """Joins the pieces, keeps every bone's group, and hangs the object on the armature."""
        bpy.ops.object.select_all(action="DESELECT")
        for o in self.objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active = self.objects[0]
        bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = obj.data.name = self.name
        for bone in rig.BONE_NAMES:
            if not obj.vertex_groups.get(bone):
                obj.vertex_groups.new(name=bone)
        obj.parent = armature
        if obj.data.uv_layers.get("UVMap"):  # Not the head's own painting map.
            obj.data.uv_layers.active = obj.data.uv_layers["UVMap"]
            obj.data.uv_layers["UVMap"].active_render = True
        obj.modifiers.new("Armature", "ARMATURE").object = armature
        return obj


def positions(data):
    p = np.empty(len(data.vertices) * 3)
    data.vertices.foreach_get("co", p)
    return p.reshape(-1, 3)


class Surface:
    """Something to lay ribbons and patches on."""

    def __init__(self, objects):
        verts, faces = [], []
        for o in objects:
            base = len(verts)
            verts += [v.co.copy() for v in o.data.vertices]
            faces += [[base + i for i in p.vertices] for p in o.data.polygons]
        self.tree = BVHTree.FromPolygons(verts, faces)

    @classmethod
    def of(cls, verts, faces):
        self = cls.__new__(cls)
        self.tree = BVHTree.FromPolygons([Vector(v) for v in verts], [list(f) for f in faces])
        return self

    def near(self, p):
        q, n, _, _ = self.tree.find_nearest(Vector(p))
        return np.array(q), np.array(n)

    def cast(self, origin, direction):
        q, n, _, _ = self.tree.ray_cast(Vector(origin), Vector(direction))
        return (None, None) if q is None else (np.array(q), np.array(n))

    def ribbon(self, points, width, profile, count=24, lift=0.0, reproject=True):
        """A band along points laid on the surface. profile: (across -1..1, height) pairs across it.

        Returns rings for a closed loft: the top follows the profile, the bottom sinks in a little.
        width is one number or one per control point.
        """
        widths = np.broadcast_to(np.asarray(width, float), len(points))
        rows = spline(np.column_stack([points, widths]), count)
        path, w = rows[:, :3], rows[:, 3]
        hits = [self.near(p) for p in path]
        if reproject:
            path = np.array([h[0] for h in hits])
        t = unit(np.gradient(path, axis=0))
        rings = []
        for i, (q, n) in enumerate(zip(path, (h[1] for h in hits))):
            across = unit(np.cross(n, t[i]))
            top, low = [], []
            for x, h in profile:
                s, m = self.near(q + across * x * w[i])
                m = unit(m + n)
                top.append(s + m * (h + lift))
                low.append(s - m * 0.006)
            rings.append(top + [low[-1], low[0]])
        return rings


def only(bone):
    return lambda p: {bone: np.ones(len(p))}


def between(a, b, ja, axis, half):
    """Weights that pass from bone a to bone b around joint ja along `axis` over +-half meters."""
    ja, axis = np.asarray(ja, float), unit(axis)

    def weigh(p):
        t = smoothstep((p - ja) @ axis, -half, half)
        return {a: 1 - t, b: t}

    return weigh
