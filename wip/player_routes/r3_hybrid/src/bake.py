"""Paints the ranger's one texture.

Cycles bakes plain facts about every texel of the unwrapped model (where it is, what it is made
of, how deep in a crease, how near an edge), and numpy turns them into painted color: creases
darkened toward a warm shade, edges rubbed light, soft facets and brush marks on cloth and
leather, strands along the hair.
"""

import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector

import kit
from kit import smoothstep, srgb


def unwrap(objects):
    """Lofts come already unrolled; everything else is unwrapped here. Then all of it is packed."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    for o in objects:
        bm = bmesh.from_edit_mesh(o.data)
        done = bm.faces.layers.int["unrolled"]
        for f in bm.faces:
            f.select_set(not f[done])
        bmesh.update_edit_mesh(o.data)
    bpy.ops.uv.smart_project(angle_limit=math.radians(75), island_margin=0.0, area_weight=0.3)
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    # The generated head gets more texels than its share, so the face reads at a distance.
    for o in objects:
        bm = bmesh.from_edit_mesh(o.data)
        uv, mat = bm.loops.layers.uv.active, bm.faces.layers.float["mat"]
        for f in bm.faces:
            if round(f[mat]) == kit.PAINTED:
                for l in f.loops:
                    l[uv].uv *= HEAD_TEXELS
        bmesh.update_edit_mesh(o.data)
    bpy.ops.uv.pack_islands(margin=0.003, rotate=True, shape_method="CONVEX")
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in objects:
        o.data.attributes.remove(o.data.attributes["unrolled"])


HEAD_TEXELS = 1.5  # How much larger the generated head's charts are than the rest, across.


def heal(values, good, size):
    """Replaces bad texels by the smooth continuation of the good ones around them.

    Texels buried inside another part read as pitch dark; left alone they show as a ragged line
    where the two parts meet."""
    levels, v, w = [], (values * good[:, None]).reshape(size, size, -1), good.astype(np.float32).reshape(size, size, 1)
    while v.shape[0] > 1:
        levels.append((v, w))
        v = (v[::2, ::2] + v[1::2, ::2] + v[::2, 1::2] + v[1::2, 1::2]) / 4
        w = (w[::2, ::2] + w[1::2, ::2] + w[::2, 1::2] + w[1::2, 1::2]) / 4
    fill = v / np.maximum(w, 1e-6)
    for v, w in reversed(levels):
        fill = fill.repeat(2, 0).repeat(2, 1)
        for axis in (0, 1):  # Smoothly, not in blocks.
            fill = (np.roll(fill, 1, axis) + 2 * fill + np.roll(fill, -1, axis)) / 4
        known = v / np.maximum(w, 1e-6)
        t = np.clip(w * 4, 0, 1)
        fill = known * t + fill * (1 - t)
    return np.where(good[:, None], values, fill.reshape(size * size, -1))


def bake_pass(objects, size, build, samples, margin=None):
    """Bakes what `build(nodes, links)` returns (a color socket) and gives it back as an array."""
    image = bpy.data.images.new("pass", size, size, float_buffer=True, is_data=True)
    mat = bpy.data.materials.new("pass")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out, emit, target = nodes.new("ShaderNodeOutputMaterial"), nodes.new("ShaderNodeEmission"), nodes.new("ShaderNodeTexImage")
    target.image = image
    links.new(build(nodes, links), emit.inputs["Color"])
    links.new(emit.outputs[0], out.inputs[0])
    nodes.active = target
    for o in objects:
        o.data.materials.clear()
        o.data.materials.append(mat)
    scene = bpy.context.scene
    scene.cycles.samples = samples
    bpy.ops.object.bake(type="EMIT", margin=max(4, size // 256) if margin is None else margin, use_clear=True)
    a = np.empty(size * size * 4, np.float32)
    image.pixels.foreach_get(a)
    bpy.data.images.remove(image)
    bpy.data.materials.remove(mat)
    return a.reshape(-1, 4)[:, :3]


def rescue_slivers(objects, size):
    """Faces too small to own a texel borrow the color of a neighbour of the same material."""
    covered = bake_pass(objects, size, lambda nodes, links: nodes.new("ShaderNodeRGB").outputs[0], 1, margin=0)[:, 0] > 0.01
    for o in objects:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        uv, mat = bm.loops.layers.uv.active, bm.faces.layers.float["mat"]

        def middle(face):
            return sum((l[uv].uv for l in face.loops), Vector((0, 0))) / len(face.loops)

        def owned(face):
            m = middle(face)
            return covered[min(int(m.y * size), size - 1) * size + min(int(m.x * size), size - 1)]

        bad = {f for f in bm.faces if not owned(f)}
        for _ in range(8):
            fixed = {}
            for f in bad:
                for e in f.edges:
                    for g in e.link_faces:
                        if g not in bad and g[mat] == f[mat]:
                            fixed[f] = middle(g)
            if not fixed:
                break
            for f, spot in fixed.items():
                for l in f.loops:
                    l[uv].uv = spot
            bad -= set(fixed)
        bm.to_mesh(o.data)
        bm.free()


def attribute(name):
    def build(nodes, links):
        n = nodes.new("ShaderNodeAttribute")
        n.attribute_name = name
        return n.outputs["Vector" if name != "col" else "Color"]
    return build


def head_painting(path):
    """The generated head's own texture, read through its own UV map."""
    def build(nodes, links):
        uv = nodes.new("ShaderNodeUVMap")
        uv.uv_map = "HeadUV"
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(path, check_existing=True)
        tex.interpolation = "Cubic"
        links.new(uv.outputs["UV"], tex.inputs["Vector"])
        return tex.outputs["Color"]
    return build


def facts(nodes, links):
    """Red: open to the sky nearby. Green: the same over a wider reach. Blue: near a sharp edge."""
    join = nodes.new("ShaderNodeCombineColor")
    for i, (reach, inside) in enumerate(((0.035, False), (0.16, False), (0.007, True))):
        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 8
        ao.inside = inside
        ao.inputs["Distance"].default_value = reach
        links.new(ao.outputs["AO"], join.inputs[i])
    return join.outputs[0]


def hash3(cell, seed):
    v = np.sin(cell[:, 0] * 127.1 + cell[:, 1] * 311.7 + cell[:, 2] * 74.7 + seed * 53.3) * 43758.5453
    return v - np.floor(v)


def noise(p, freq, seed=0.0):
    """Smooth bumps, about -1..1."""
    q = p * freq + 100.0
    base = np.floor(q)
    f = q - base
    f = f * f * (3 - 2 * f)
    total = np.zeros(len(p))
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1):
                w = (f[:, 0] if x else 1 - f[:, 0]) * (f[:, 1] if y else 1 - f[:, 1]) * (f[:, 2] if z else 1 - f[:, 2])
                total += w * hash3(base + (x, y, z), seed)
    return total * 2 - 1


def facets(p, freq, seed=0.0):
    """Flat patches of slightly different value, like brush planes: -1..1."""
    q = p * freq + 100.0
    base = np.floor(q)
    best, value = np.full(len(p), 9.0), np.zeros(len(p))
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1):
                cell = base + (x, y, z)
                spot = cell + np.column_stack([hash3(cell, seed + k) for k in (1, 2, 3)])
                d = np.sum((q - spot) ** 2, axis=1)
                near = d < best
                best = np.where(near, d, best)
                value = np.where(near, hash3(cell, seed + 7), value)
    return value * 2 - 1


# Per material: brush noise, facet patches (strength, per meter), edge light, crease depth.
STYLE = {
    kit.SKIN: (0.020, 0.040, 26, 0.10, 0.48),
    kit.CLOTH: (0.060, 0.080, 13, 0.50, 1.00),
    kit.TROUSERS: (0.030, 0.045, 15, 0.30, 0.95),
    kit.CUFF: (0.060, 0.080, 24, 0.40, 0.80),
    kit.LEATHER: (0.150, 0.080, 26, 1.40, 1.05),
    kit.BOOT: (0.190, 0.130, 24, 1.20, 1.05),
    kit.SOLE: (0.060, 0.090, 34, 0.35, 0.95),
    kit.WRAP: (0.110, 0.080, 28, 0.70, 1.25),
    kit.HAIR: (0.0, 0.0, 10, 0.0, 0.70),
    kit.UNDERCUT: (0.050, 0.0, 10, 0.0, 0.65),
    kit.FLAT: (0.0, 0.0, 10, 0.0, 0.0),
    kit.STUD: (0.040, 0.0, 10, 0.60, 0.70),
    kit.PAINTED: (0.0, 0.0, 10, 0.0, 0.25),
}


def compose(pos, normal, col, aux, mat, ao, wide, edge):
    color = np.clip(col.astype(float), 0, None)
    mat = np.rint(mat).astype(int)
    light = np.ones(len(color))
    crease = np.zeros(len(color))
    for kind, (brush, plane, freq, rub, deep) in STYLE.items():
        m = np.nonzero(mat == kind)[0]
        if not len(m):
            continue
        p = pos[m]
        v = np.ones(len(m))
        if brush:
            v += brush * (noise(p, 24, kind) + 0.7 * noise(p * (1.6, 1.6, 0.7), 60, kind + 3) + 0.4 * noise(p, 130, kind + 5))
        if plane:
            v += plane * (p[:, 2] < 1.45) * facets(p + 0.006 * noise(p, 40)[:, None], freq, kind)
        if kind == kit.HAIR:
            t, a, which = aux[m, 0], aux[m, 1], aux[m, 2]
            # Strands run along the lock: a few broad ones and many fine, soft ones.
            pick = hash3(np.column_stack([which, 0 * which, 0 * which]).round(), 5)
            bend = a + 0.10 * noise(np.column_stack([t * 1.6, which * 7.3, 0 * t]), 1.0, 4)
            broad = noise(np.column_stack([bend * 3.4, t * 0.8, which * 5.1]), 1.0, 1)
            fine = noise(np.column_stack([bend * 7, t * 1.1, which * 3.7]), 1.0, 2)
            finest = noise(np.column_stack([bend * 17, t * 1.6, which * 9.1]), 1.0, 3)
            v += 0.16 * broad + 0.12 * fine + 0.05 * finest
            # Soft darker strands along it.
            v *= 1 - 0.26 * smoothstep(-fine - 0.4 * broad, 0.0, 0.65) * smoothstep(t, 0.05, 0.2) * (1 - 0.5 * smoothstep(t, 0.7, 0.95))
            # A broad soft band of light along the top of each tuft, with strands in it.
            place = 0.45 - 0.55 * t + 0.18 * (pick - 0.5)  # It crosses the tuft slantwise.
            band = np.exp(-((a - place) / 0.42) ** 2) * smoothstep(t, 0.10, 0.36) * (1 - 0.6 * smoothstep(t, 0.72, 0.95))
            v *= 1 + 0.42 * band * np.clip(0.75 + 0.5 * broad + 0.9 * fine, 0.1, 1.6)
            # Its lower side turns into shade; its upper edge sinks under the next.
            shade = smoothstep(-a, 0.36, 0.95)
            v *= 1 - 0.78 * shade * (1 - 0.55 * smoothstep(t, 0.62, 0.92))
            v *= 1 - 0.74 * smoothstep(a, 0.50, 0.95) * (1 - smoothstep(t, 0.68, 0.92))
            v *= 0.42 + 0.58 * smoothstep(t, 0.02, 0.31)
            color[m] *= 1 - shade[:, None] * (0.0, 0.12, 0.20)
        if kind == kit.UNDERCUT:
            # Tapered auburn wedges pointing down, over a darker ground.
            h = 547 - (p[:, 2] - 1.460) / 0.001
            turn = np.arctan2(p[:, 0], -(p[:, 1] + 0.03))
            for wide, start, end, far in ((0.34, 372, 520, 0.0), (0.26, 366, 470, 0.17)):
                q = (turn + far) / wide
                k = np.floor(q)
                near = np.abs(q - k - 0.5) * 2
                length = np.clip((h - start) / (end - start) + 0.22 * (hash3(np.column_stack([k, 0 * k, 0 * k]), 3) - 0.5), 0, 1)
                v += 0.34 * (1 - smoothstep(near, 0.92 - length, 0.98 - length)) * (1 - 0.6 * length)
            v += 0.20 * noise(p * (110, 110, 22), 1.0, 1) + 0.08 * noise(p * (330, 330, 60), 1.0, 2)
        if kind == kit.CLOTH:
            # Folds pulled in under and over the belt.
            around = np.arctan2(p[:, 1], p[:, 0])
            pull = np.exp(-((p[:, 2] - 1.055) / 0.045) ** 2) + np.exp(-((p[:, 2] - 1.185) / 0.030) ** 2)
            v -= 0.40 * pull * np.maximum(noise(np.column_stack([around * 6 + p[:, 2] * 14, p[:, 2] * 5, 0 * around]), 1.0, 9), -0.3)
        if kind == kit.TROUSERS:
            # Crisp folds over the soft modelled ones: crests light, valleys dark.
            import body

            side = np.where(p[:, 0] > 0, 1, -1)
            around = np.arctan2(p[:, 1], (np.abs(p[:, 0]) - 0.12)) * side
            low = 1 - smoothstep(p[:, 2], 0.90, 0.96)
            fold = body.folded(np.degrees(np.arctan2(p[:, 1] - 0.004, np.abs(p[:, 0]) - np.interp(p[:, 2], (0.5, 0.9), (0.137, 0.082)))), p[:, 2] + 0.0015 * noise(p, 14, 3)) * low
            v *= 1 + np.where(fold > 0, 0.26, 0.34) * np.clip(fold, -1, 1)
            v *= 1 - 0.16 * smoothstep(-fold, 0.55, 0.85)  # The crease itself, a thin dark line.
            v += 0.12 * noise(np.column_stack([around * 4.5, p[:, 2] * 5, side * 3.0]), 1.0, 12) * np.exp(-((p[:, 2] - 0.525) / 0.045) ** 2)
        if kind == kit.SKIN:
            clean = smoothstep(p[:, 2], 1.36, 1.43)  # Head and neck are one smooth gradient.
            v = 1 + (v - 1) * (1 - clean)
        light[m] = v
        edge_light = rub * smoothstep(edge[m], 0.25, 0.85)
        if kind in (kit.LEATHER, kit.BOOT):
            # Scuffs: worn paler where the noise says so.
            wear = smoothstep(noise(p, 34, 21) + 0.5 * noise(p, 95, 22), 0.35, 1.1)
            edge_light = edge_light * (0.75 + 0.4 * wear) + 0.26 * wear
        color[m] = color[m] * (1 + edge_light[:, None] * (0.75, 0.72, 0.62))
        crease[m] = deep
    color *= light[:, None]

    # The face: flushed cheeks, nose and ears, a cooler jaw.
    import headhair as hh

    x, y, h = pos[:, 0] / hh.S, (pos[:, 1] - hh.HEAD_Y) / hh.S, 547 - (pos[:, 2] - hh.CHIN) / hh.S
    face = (mat == kit.SKIN) & (pos[:, 2] > hh.CHIN - 0.01)
    warm = 0.55 * np.exp(-((np.abs(x) - 55) / 33) ** 2 - ((h - 438) / 25) ** 2) * smoothstep(y, 0, 35)
    warm += 0.40 * np.exp(-(x / 15) ** 2 - ((h - 457) / 11) ** 2) * (y > 80)
    warm += 0.45 * smoothstep(np.abs(x), 92, 106)
    color = np.where(face[:, None], color * (1 - np.clip(warm, 0, 1)[:, None] * (0.02, 0.15, 0.22)), color)
    # Under the jaw the neck falls softly into shade.
    neck = (mat == kit.SKIN) & (pos[:, 2] > 1.39) & (pos[:, 2] < 1.50)
    column = np.hypot(pos[:, 0], pos[:, 1] + 0.008) < 0.066  # The neck itself, not the jaw around it: its shade has no upper end.
    under = 0.34 * smoothstep(pos[:, 2], 1.40, 1.475) * smoothstep(-normal[:, 2], -0.25, 0.35) * smoothstep(-y, -95, -60) * np.where(column, 1, 1 - smoothstep(pos[:, 2], 1.468, 1.492))
    color = np.where(neck[:, None], color * (1 - under[:, None] * (0.45, 0.75, 0.85)), color)

    # Creases go dark and rich, not gray: red falls slowest.
    # (The wide reach is ignored between his legs, which only touch in the rest pose.)
    between_legs = (mat == kit.TROUSERS) | (mat == kit.CUFF) | (mat == kit.BOOT) | (mat == kit.SOLE)
    shut = (1 - smoothstep(ao, 0.05, 0.95)) * 0.75 + (1 - smoothstep(wide, 0.05, 0.90)) * np.where(between_legs, 0.10, 0.38)
    shut = np.where(between_legs & (pos[:, 2] < 0.77) & (pos[:, 2] > 0.44), shut * smoothstep(np.abs(pos[:, 0]), 0.03, 0.09), shut)
    # What the skirt shades at rest is bare once a leg swings.
    shut = np.where((mat == kit.TROUSERS) & (pos[:, 2] > 0.74), shut * 0.35, shut)
    # The hands hang beside the legs only at rest.
    shut = np.where((mat == kit.TROUSERS) & (np.abs(pos[:, 0]) > 0.15) & (pos[:, 2] > 0.53), shut * 0.35, shut)
    # Where the armhole lies on the back and chest the seam is soft.
    shut = np.where((mat == kit.CLOTH) & (np.abs(pos[:, 0]) > 0.085) & (pos[:, 2] > 1.21) & (pos[:, 2] < 1.40), shut * 0.25, shut)
    shut = np.clip(shut, 0, 1) * crease
    # Hair and collar move over the head: only the closest creases of the skin are painted in.
    head = (mat == kit.SKIN) * np.maximum(smoothstep(pos[:, 2], 1.385, 1.455), (pos[:, 2] > 1.27) & (np.abs(pos[:, 0]) < 0.095))
    shut = shut * (1 - head) + head * np.minimum(0.14, 0.16 * (1 - smoothstep(ao, 0.05, 0.60)))
    # The fingers move over each other too: no baked creases, only soft shade down their sides.
    hands = (mat == kit.SKIN) & (pos[:, 2] < 1.00) & (np.abs(pos[:, 0]) > 0.34)
    shut = np.where(hands, 0.30 * smoothstep(np.abs(aux[:, 1]), 0.72, 1.0), shut)
    color *= 1 - np.clip(shut[:, None] * (0.72, 0.86, 0.92), 0, 0.9)
    # A painted light from above, so shapes read even in flat light.
    up = np.where(hands, 0.0, normal[:, 2])
    color *= np.where(((mat == kit.FLAT) | (mat == kit.PAINTED))[:, None], 1.0, 1 + np.where(np.isin(mat, (kit.BOOT, kit.LEATHER, kit.CLOTH, kit.WRAP)), 0.26, 0.15 - 0.12 * head)[:, None] * up[:, None] * (1.0, 0.95, 0.80))
    return np.clip(color * form(pos, normal, mat), 0, 1)


def form(pos, normal, mat):
    """The illustration's painted light and shade, so the shapes read in the game's flatter light:
    lit tops, dark undersides, the planes of the arms, the shadows the clothes cast on themselves."""
    import body
    import headhair as hh

    tint = np.ones((len(pos), 3))
    x, y, z = pos.T
    nz = normal[:, 2]

    def shade(mask, how, tone):
        """Darkens by `how` (0..1) toward `tone`, what full shade multiplies the color by."""
        how = np.clip(how, 0, 1) * mask
        tint[:] *= 1 - how[:, None] * (1 - np.array(tone))

    def lit(mask, how):
        tint[:] *= 1 + (np.clip(how, 0, 1) * mask)[:, None] * (0.34, 0.30, 0.22)

    # Skin of the arms: a dark inner side with a clear edge, the cap of the shoulder, biceps, forearm.
    arm = (mat == kit.SKIN) & (z > 0.98) & (z < 1.42) & (np.abs(x) > 0.13)
    s, ca, sa, _ = body.arm_place(pos)
    skin = (0.66, 0.44, 0.34)
    tint[arm] *= (0.97, 0.84, 0.76)
    shade(arm, 0.68 * smoothstep(-ca + 0.25 * -sa, 0.22, 0.62), skin)
    tip = 0.050 + 0.062 * np.clip(ca, 0, 1)
    outer = smoothstep(ca, -0.35, 0.35)
    shade(arm, 0.50 * outer * smoothstep(s - tip, 0.000, 0.014) * (1 - smoothstep(s - tip, 0.020, 0.075)), skin)
    lit(arm, 0.45 * outer * np.exp(-((s - tip + 0.045) / 0.035) ** 2))
    side = np.arctan2(sa, ca)
    shade(arm, 0.42 * np.exp(-((side + 0.15) / 0.30) ** 2) * smoothstep(s, 0.10, 0.14) * (1 - smoothstep(s, 0.21, 0.25)), skin)
    lit(arm, 0.40 * np.exp(-((side - 0.85) / 0.45) ** 2) * np.exp(-((s - 0.155) / 0.045) ** 2))
    lit(arm, 0.40 * np.exp(-((side - 0.70) / 0.45) ** 2) * np.exp(-((s - 0.300) / 0.035) ** 2))
    shade(arm, 0.40 * smoothstep(side, 1.15, 1.45) * (1 - smoothstep(side, 1.7, 2.3)) * smoothstep(s, 0.25, 0.28), skin)
    # The neck lies in the jaw's shade, and the jaw is a darker plane than the cheek.
    neck = (mat == kit.SKIN) & (z > 1.36) & (z < 1.53) & (np.abs(x) < 0.075) & (normal[:, 2] < 0.75)
    hx, hh_ = np.abs(x) / hh.S, 547 - (z - hh.CHIN) / hh.S
    under_jaw = smoothstep(z, 1.385, 1.475) * np.where(np.hypot(x, y + 0.008) < 0.066, 1, 1 - smoothstep(z, 1.462, 1.480))
    shade(neck, 0.62 * under_jaw, (0.62, 0.42, 0.32))
    face = (mat == kit.SKIN) & (z > hh.CHIN - 0.005) & (np.hypot(x, y + 0.008) > 0.066)  # Not the neck under it.
    # The same warm skin as the arms, fading in up the neck; the cheek turns into a darker plane
    # toward the ear, and the fringe and hairline throw a soft shade on the forehead.
    head = (mat == kit.SKIN) & (z > 1.36) & (np.abs(x) < 0.15)
    tint[head] *= (1.0, 0.885, 0.775)
    fy = (y - hh.HEAD_Y) / hh.S
    lobes = smoothstep(hx, 90, 102)  # Not the ears.
    face = face * (1 - lobes)
    warm, dark_skin = (0.84, 0.64, 0.50), (0.50, 0.30, 0.19)  # The drawing's side planes, and its undersides.
    fy_front = smoothstep(fy, 40, 62)
    # The side of the face: from the temple past the cheekbone, then down and forward to the chin.
    edge_x = np.interp(hh_, (330, 395, 440, 490, 535), (88, 84, 77, 62, 42))
    shade(face, np.interp(hh_, (430, 470, 520), (0.95, 0.80, 0.50)) * smoothstep(hx - edge_x, -14, 14), (0.70, 0.545, 0.43))
    lit(face, 0.42 * fy_front * np.exp(-((hx - 48) / 24) ** 2 - ((hh_ - 436) / 22) ** 2))
    # The brow's shadow: darkest right under it and in the corner by the nose, gone at the lid.
    brow = np.interp(hx, (14, 20, 45, 68, 89), (379, 383, 368, 353, 356))
    lid = np.interp(hx, (14, 23, 46, 62, 78, 89), (410, 404, 383, 379, 384, 386))
    under_brow = smoothstep(hh_ - brow, -6, 1) * (1 - 0.65 * smoothstep(hh_, brow + 2, lid)) * (1 - smoothstep(hh_ - lid, -1, 7))
    shade(face, 0.80 * under_brow * smoothstep(hx, 9, 17) * (1 - smoothstep(hx, 78, 90)), (0.66, 0.42, 0.27))
    # The nose: a lit top, darker sides, a dark underside and its shadow on the lip.
    top_w, foot_w, _ = np.array([np.interp(hh_, [r[0] for r in hh.NOSE], [r[c] for r in hh.NOSE]) for c in (1, 2, 3)])
    on_nose = smoothstep(hh_, 384, 398) * (1 - smoothstep(hh_, 449, 453)) * fy_front
    shade(face, 0.48 * on_nose * smoothstep(hx - top_w, 0.0, 2.5) * (1 - smoothstep(hx - foot_w, -1.5, 3)), warm)
    lit(face, 0.30 * on_nose * (1 - smoothstep(hx - top_w, -1.0, 1.5)))
    below = fy_front * smoothstep(hh_, 449.5, 452) * (1 - smoothstep(hx - foot_w, -2, 2))
    shade(face, 0.92 * below * (1 - smoothstep(hh_, 459, 464)), dark_skin)
    shade(face, 0.30 * fy_front * smoothstep(hh_, 456, 460) * (1 - smoothstep(hh_, 462, 470)) * (1 - smoothstep(hx, 10, 20)), warm)
    # Lips, the dent under them, the chin, and everything that looks down under the jaw.
    lit(face, 0.14 * fy_front * np.exp(-(hx / 20) ** 2 - ((hh_ - 484) / 3.5) ** 2))
    shade(face, 0.62 * fy_front * np.exp(-(hx / 17) ** 2 - ((hh_ - 494) / 4.5) ** 2), (0.74, 0.52, 0.38))
    lit(face, 0.12 * fy_front * np.exp(-(hx / 16) ** 4 - ((hh_ - 515) / 9) ** 2))
    shade(face, 0.90 * smoothstep(-nz, 0.25, 0.75) * smoothstep(hh_, 482, 494), (0.56, 0.36, 0.24))
    shade(face, 0.20 * (1 - smoothstep(hh_ - 0.10 * hx, 300, 345)) * smoothstep(fy, 20, 60), warm)
    # Shins: darker behind and to the inside.
    shin = (mat == kit.SKIN) & (z < 0.60) & (z > 0.2) & (np.abs(x) < 0.32)
    shade(shin, 0.6 * smoothstep(-normal[:, 1] - 0.6 * normal[:, 0] * np.sign(x), 0.1, 1.0) + 0.5 * smoothstep(z, 0.44, 0.50), skin)

    # Tunic: lit shoulders, sides turning away, shade under the lapels and under the chest.
    cloth = mat == kit.CLOTH
    deep = (0.40, 0.46, 0.52)
    top = cloth & (z > 1.12)
    front = smoothstep(y, 0.0, 0.05)
    shade(top, 0.45 * smoothstep(np.abs(normal[:, 0]), 0.55, 1.0) + 0.5 * smoothstep(-nz, 0.05, 0.6), deep)
    fold = body.tunic_fold(x, y, z + 0.002 * noise(pos, 16, 3), False) * (np.abs(x) < 0.15)
    shade(top, 0.92 * smoothstep(-fold, 0.05, 0.9) + 0.30 * (1 - smoothstep(z, 1.172, 1.215)), deep)
    lit(top, 0.95 * smoothstep(fold, 0.1, 0.9))
    lit(top, 0.6 * smoothstep(nz, 0.15, 0.9))
    way = np.array(((-0.060, 1.385), (-0.052, 1.374), (-0.020, 1.326), (0.022, 1.272), (0.056, 1.224), (0.074, 1.180)))
    lx = np.interp(-z, -way[:, 1], way[:, 0])
    off = (lx - x) * 0.72  # Off the lapel that crosses over, toward his left.
    along = front * smoothstep(z, 1.18, 1.20) * (1 - smoothstep(z, 1.36, 1.385))
    shade(top, 0.85 * along * smoothstep(off, 0.018, 0.026) * (1 - smoothstep(off, 0.032, 0.066)), deep)
    shade(top, 0.55 * along * smoothstep(-off, 0.018, 0.026) * (1 - smoothstep(-off, 0.028, 0.048)), deep)
    # Skirt: dark where it comes out from under the belt, lit in the middle, darker at the back of each fold.
    skirt = cloth & (z <= 1.12)
    tint[skirt] *= (0.50, 0.66, 0.72)
    around = np.arctan2(y, x)
    fold = noise(np.column_stack([around * 3.2 + (z - 1.0) * 5, z * 2.2, 0 * z]), 1.0, 31)
    shade(skirt, 0.55 * smoothstep(z, 1.03, 1.085) + 0.45 * smoothstep(-fold, 0.05, 0.5), deep)
    lit(skirt, 0.7 * smoothstep(fold, 0.1, 0.6))

    # Leather: light from above, dark underneath and toward every lower edge.
    dark = (0.42, 0.36, 0.32)
    belt = (mat == kit.LEATHER) & (z < 1.19) & (z > 1.05)
    shade(belt, 0.55 * smoothstep(np.abs(x), 0.045, 0.10) + 0.75 * (1 - smoothstep(z, 1.084, 1.102)) + 0.02, dark)
    guard = (mat == kit.LEATHER) & (x < -0.075) & (z > 1.22) & (np.abs(y) > -1)
    shade(guard, 0.80 * smoothstep(-nz, -0.72, 0.10), dark)
    lit(guard, 0.7 * smoothstep(nz, 0.55, 1.0))
    strap = (mat == kit.LEATHER) & ~belt & ~guard
    shade(strap, 0.30 + 0.40 * smoothstep(-z, -1.34, -1.16), dark)
    boot = mat == kit.BOOT
    shade(boot, 0.80 * smoothstep(-nz, -0.45, 0.25) * (0.45 + 0.55 * (1 - smoothstep(z, 0.08, 0.20))) + 0.35 * np.exp(-((z - 0.245) / 0.022) ** 2), dark)
    lit(boot, 0.75 * smoothstep(nz, 0.45, 0.95))
    # A seam where the toe cap meets the instep, and the walls of the sole.
    ankle = body.boot(np.array([0.014, 0.108, 0.16]))
    shade(boot, 0.55 * np.exp(-((y - ankle[1] - 0.10 * (z - 0.16)) / 0.007) ** 2) * smoothstep(z, 0.12, 0.15) * (1 - smoothstep(z, 0.205, 0.22)), dark)
    sole = mat == kit.SOLE
    shade(sole, 0.45 * smoothstep(-z, -0.062, -0.010) * smoothstep(nz, -0.6, -0.2), (0.60, 0.46, 0.38))
    # Trousers: lit on the thighs, dark inside and under the bagging.
    legs = (mat == kit.TROUSERS) | (mat == kit.CUFF)
    olive = (0.52, 0.47, 0.36)
    inner = -normal[:, 0] * np.sign(x)
    shade(legs, 0.45 * smoothstep(inner, 0.1, 1.0) + 0.60 * smoothstep(-nz, 0.05, 0.6) + 0.12 * smoothstep(z, 0.78, 0.90), olive)
    lit(legs, 0.55 * smoothstep(nz, 0.05, 0.6))
    # Wraps: lit toward the thumb side's top, dark on the inside of the arm.
    wrap = (mat == kit.WRAP) & (z > 0.80)
    shade(wrap, 0.70 * smoothstep(-ca, -0.05, 0.75), (0.52, 0.40, 0.34))
    return tint


def paint(objects, path, size):
    unwrap(objects)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.world = scene.world or bpy.data.worlds.new("w")
    for o in objects:
        # The rest position and mirrored-safe normals travel as attributes.
        n = len(o.data.vertices)
        a = o.data.attributes.new("pos", "FLOAT_VECTOR", "POINT")
        a.data.foreach_set("vector", kit.positions(o.data).ravel())
    rescue_slivers(objects, size)
    pos = bake_pass(objects, size, attribute("pos"), 1)
    col = bake_pass(objects, size, attribute("col"), 1)
    # The generated head brings its own painting, on its own UV map.
    if any(o.data.uv_layers.get("HeadUV") for o in objects):
        import genhead

        painted = bake_pass(objects, size, head_painting(genhead.ALBEDO), 1)
    aux = bake_pass(objects, size, attribute("aux"), 1)
    mat = bake_pass(objects, size, attribute("mat"), 1)[:, 0]
    if any(o.data.uv_layers.get("HeadUV") for o in objects):
        col = np.where((np.rint(mat) == kit.PAINTED)[:, None], painted, col)
    normal = bake_pass(objects, size, lambda n, l: n.new("ShaderNodeNewGeometry").outputs["Normal"], 1)
    seen = bake_pass(objects, size, facts, 6 if size < 2048 else 10)
    # Buried texels borrow from their surroundings, and the few-sample noise is smoothed out.
    good = seen[:, 1] > 0.03
    seen = heal(seen, good, size)
    soft = seen.reshape(size, size, 3)
    seen = ((np.roll(soft, 1, 0) + np.roll(soft, -1, 0) + np.roll(soft, 1, 1) + np.roll(soft, -1, 1) + 2 * soft) / 6).reshape(-1, 3)
    color = compose(pos, normal, col, aux, mat, seen[:, 0], seen[:, 1], 1 - seen[:, 2])
    display = np.where(color <= 0.0031308, color * 12.92, 1.055 * np.power(color, 1 / 2.4) - 0.055)
    image = bpy.data.images.new("ranger_albedo", size, size)
    image.pixels.foreach_set(np.column_stack([display, np.ones(len(display))]).astype(np.float32).ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()

    m = bpy.data.materials.new("Ranger")
    m.use_nodes = True
    shader = m.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.72
    shader.inputs["Metallic"].default_value = 0.0
    shader.inputs["Specular IOR Level"].default_value = 0.0
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    m.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    for o in objects:
        o.data.materials.clear()
        o.data.materials.append(m)
        for name in ("pos", "col", "aux", "mat"):
            o.data.attributes.remove(o.data.attributes[name])
        if o.data.uv_layers.get("HeadUV"):
            o.data.uv_layers.remove(o.data.uv_layers["HeadUV"])
