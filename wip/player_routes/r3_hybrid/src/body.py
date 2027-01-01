"""The ranger's body: tunic, belt, skirt, trousers, boots, arms, fists, wraps, guard and strap.

Shapes are loose tables of widths in meters read off the style illustration. Each build_*
function adds pieces to a kit.Model.
"""

import math

import bmesh
import numpy as np

import kit
import rig
from kit import Surface, between, frames, loft, only, oval, smoothstep, spline, srgb, table, unit

J = {name: (np.array(head, float), np.array(tail, float)) for name, _, head, tail in rig.BONES}

SKIN = "#F2A86D"
TEAL = "#07647F"
TEAL_TRIM = "#086A86"
TEAL_DARK = "#0A5B73"
OLIVE = "#87791A"
OLIVE_CUFF = "#94881A"
LEATHER = "#74401C"
LEATHER_EDGE = "#713D1E"
BOOT = "#763F18"
BOOT_DARK = "#3A1D0E"
SOLE = "#E3A676"
WRAP = "#AE521A"
STRIPE = "#64B9ED"
STUD = "#D09A66"

# ---------------------------------------------------------------------------------------------
# Tunic
# ---------------------------------------------------------------------------------------------

# Height, half width, front, back. A lean teenager's: flat in front and behind, narrowing in nearly straight
# lines from the armpits to the belt, with a lip of loose cloth blousing over it.
TORSO = (
    (1.05, 0.090, 0.074, -0.066), (1.10, 0.080, 0.068, -0.062), (1.145, 0.081, 0.069, -0.062),
    (1.166, 0.091, 0.078, -0.071), (1.184, 0.100, 0.083, -0.076), (1.205, 0.105, 0.085, -0.079), (1.24, 0.114, 0.088, -0.083),
    (1.285, 0.127, 0.091, -0.087), (1.325, 0.136, 0.089, -0.089), (1.358, 0.138, 0.079, -0.087),
    (1.382, 0.131, 0.064, -0.086), (1.402, 0.114, 0.048, -0.082), (1.416, 0.076, 0.036, -0.074),
)
# Folds the wrap pulls into the cloth, seen from the front (or, the second list, from behind): x and height of each end, width.
TUNIC_FOLDS = (((-0.100, 1.335, 0.030, 1.180, 0.013), (-0.118, 1.268, -0.030, 1.178, 0.011), (0.122, 1.285, 0.082, 1.178, 0.012), (0.098, 1.372, 0.062, 1.265, 0.012)),
               ((0.118, 1.310, 0.010, 1.180, 0.014), (-0.118, 1.290, -0.050, 1.178, 0.013), (0.105, 1.235, 0.055, 1.176, 0.010)))


def tunic_fold(x, y, z, soft):
    """-1 in a fold's valley to 1 on its crest: a long flat side, a crest and a short steep side."""
    total = np.zeros(len(x))
    for folds, mask in zip(TUNIC_FOLDS, (smoothstep(y, 0.0, 0.04), smoothstep(-y, 0.0, 0.04))):
        for x0, z0, x1, z1, wide in folds:
            way = np.array((x1 - x0, z1 - z0)); long = np.hypot(*way); way = way / long
            along = ((x - x0) * way[0] + (z - z0) * way[1]) / long
            off = ((x - x0) * way[1] - (z - z0) * way[0]) / wide  # Positive below it.
            shape = np.exp(-(off / 0.9) ** 2) - 0.8 * np.exp(-((off - 1.3) / 0.8) ** 2) if soft else np.interp(off, (-2.4, 0, 0.45, 2.0), (0, 1, -1, 0))
            total += mask * shape * smoothstep(along, -0.05, 0.35) * (1 - smoothstep(along, 0.92, 1.1))
    return total


def torso_ring(z, n=38, grow=0.0):
    w, f, b = table(TORSO, z)
    w, f, b = w + grow, f + grow, b - grow
    square = 2.25 + 0.65 * smoothstep(z, 1.16, 1.28)
    ring = oval((0, (f + b) / 2, z), (1, 0, 0), (0, 1, 0), w, (f - b) / 2, n, square)
    return ring


def torso_weights(p):
    z = p[:, 2]
    spine, chest = smoothstep(z, 1.05, 1.15), smoothstep(z, 1.17, 1.28)
    neck = smoothstep(z, 1.395, 1.44) * 0.5 * (np.abs(p[:, 0]) < 0.1)
    out = smoothstep(np.abs(p[:, 0]), 0.10, 0.19) * smoothstep(z, 1.24, 1.34) * 0.6
    right = p[:, 0] > 0
    return {"Hips": 1 - spine, "Spine": spine * (1 - chest), "Chest": chest * (1 - out) * (1 - neck),
            "ShoulderR": chest * out * right, "ShoulderL": chest * out * ~right, "Neck": chest * neck}


def build_tunic(m):
    zs = np.concatenate([np.linspace(1.05, 1.15, 4), np.linspace(1.16, 1.36, 15), [1.37, 1.380, 1.389, 1.398, 1.406, 1.412]])
    rings = np.array([torso_ring(z) for z in zs])
    # Shoulder blades with a hollow between, the wrap's folds, and cloth gathered by the belt.
    p = rings.reshape(-1, 3)
    x, y, z = p.T
    back = smoothstep(-y, 0.02, 0.07)
    push = 0.004 * back * np.exp(-((np.abs(x) - 0.065) / 0.04) ** 2 - ((z - 1.31) / 0.045) ** 2)
    push -= 0.006 * back * np.exp(-(x / 0.022) ** 2 - ((z - 1.27) / 0.09) ** 2)
    angle = np.arctan2(y, x)
    gather = np.exp(-((z - 1.190) / 0.024) ** 2)
    smooth_skin = loft((p + (push + 0.003)[:, None] * unit(np.column_stack([x, y, 0 * z]))).reshape(rings.shape))
    push += 0.0060 * tunic_fold(x, y, z, True)
    push += 0.0040 * gather * (np.sin(angle * 9 + 40 * (z - 1.17)) + 0.6 * np.sin(angle * 5 + 1.3 - 60 * (z - 1.17)))
    p = p + push[:, None] * unit(np.column_stack([x, y, 0 * z]))
    verts, faces = loft(p.reshape(rings.shape))
    m.add(verts, faces, kit.CLOTH, TEAL, torso_weights)
    surface = Surface.of(*smooth_skin)  # The same shape without the gathers, for bands to lie on.

    # The armholes: a short sleeve cap over the shoulder ending in a turned hem.
    up, fwd, out = unit((0.30, 0, 0.95)), np.array([0, 1.0, 0]), unit((0.95, 0, -0.30))
    middle = np.array([0.131, -0.004, 1.322])

    def cap_weights(p):
        lift = 0.45 * smoothstep(p @ out, (middle - out * 0.05) @ out, (middle + out * 0.02) @ out)
        high = smoothstep(p[:, 2], 1.25, 1.36)
        return {"Chest": (1 - lift) * (1 - 0.6 * high), "Shoulder?": (1 - lift) * 0.6 * high, "UpperArm?": lift}

    profile = ((-0.075, 0.55), (-0.045, 0.86), (-0.018, 1.01), (0.0, 1.03), (0.001, 1.055), (0.016, 1.07), (0.019, 1.055), (0.019, 0.93), (0.0, 0.88))
    rings = [oval(middle + out * o, up, fwd, 0.080 * r, 0.073 * r, 32, 2.2) for o, r in profile]
    m.add(*loft(rings, False, False), kit.CLOTH, TEAL_TRIM, cap_weights, mirror=True, sharp=40)

    # Bare skin in the open V of the neck, under the lapels.
    rows = []
    for z in np.linspace(1.408, 1.285, 9):
        half = 0.004 + 0.075 * (z - 1.285) / 0.14
        row = []
        for t in np.linspace(-1, 1, 7):
            q, n = surface.cast((0.006 + half * t, 0.4, min(z, 1.41)), (0, -1, 0))
            row.append(q + n * 0.002 if q is not None else np.array([0.006 + half * t, 0.045, z]))
        rows.append(row)
    rows.insert(0, [q + (0, -0.030, 0.010) for q in rows[0]])  # Over the tunic's top edge to the neck.
    m.add(*loft(rows, False, False, closed=False), kit.SKIN, SKIN, torso_weights, flip=False)

    # The lapels: a flat folded band each side. Around the neck it stands up as a collar, then it
    # turns over and runs down the front; his left one crosses over and runs into the belt.
    def on(x, z, lift):
        q, n = surface.cast((x, 0.4, z), (0, -1, 0))
        return q + n * lift, n

    # One band: up his right lapel from under the crossing, round the nape, and down his left one.
    right = [on(x, z, 0.0) for x, z in ((-0.010, 1.284), (0.002, 1.304), (0.024, 1.338), (0.052, 1.374))]
    left = [on(x, z, float(np.interp(z, (1.15, 1.18, 1.225), (-0.012, -0.004, 0.006)))) for x, z in ((-0.052, 1.374), (-0.020, 1.326), (0.022, 1.272), (0.056, 1.224), (0.070, 1.190), (0.074, 1.152), (0.073, 1.122))]
    neck = [np.array(c) for c in ((0.074, 0.034, 1.408), (0.079, -0.020, 1.430), (0.047, -0.067, 1.435), (0.0, -0.080, 1.436), (-0.047, -0.067, 1.435), (-0.079, -0.020, 1.430), (-0.074, 0.034, 1.408))]
    lean = [np.array(u, float) for u in ((-0.75, -0.25, 0.75), (-0.35, 0, 1), (-0.1, 0.12, 1), (0, 0.10, 1), (0.1, 0.12, 1), (0.35, 0, 1), (0.75, -0.25, 0.75))]
    line = np.array([q for q, _ in right] + neck + [q for q, _ in left])
    way = unit(np.gradient(line, axis=0))
    ups = [np.cross(way[i], n) for i, (_, n) in enumerate(right)] + lean + [np.cross(way[i + 11], n) for i, (_, n) in enumerate(left)]
    rows = spline(np.column_stack([line, np.array([unit(u) for u in ups])]), 36)
    c, u = rows[:, :3], unit(rows[:, 3:])
    t = unit(np.gradient(c, axis=0))
    n = unit(np.cross(u, t))
    u = unit(np.cross(t, n))
    half = 0.025
    shape = ((-1.05, -0.018), (-1, 0.004), (-0.85, 0.008), (0.62, 0.0085), (0.72, 0.0055), (0.82, 0.0085), (1, 0.005), (1, -0.008))
    rings = [[c[i] + u[i] * half * a + n[i] * h for a, h in shape] for i in range(len(c))]
    m.add(*loft(rings), kit.CLOTH, TEAL_TRIM, torso_weights, sharp=40)
    return surface


BELT_TILT = 0.0


def build_belt(m):
    # Thick leather with a raised, softly rounded edge.
    shape = ((1.080, 0.004), (1.078, 0.017), (1.083, 0.020), (1.092, 0.0195), (1.095, 0.0165), (1.125, 0.0175), (1.154, 0.0165),
             (1.157, 0.0195), (1.166, 0.020), (1.170, 0.016), (1.168, 0.002))
    rings = []
    for z, grow in shape:
        w, f, b = table(TORSO, 1.115)
        flare = 0.05 * (1.125 - z)
        rings.append(oval((0, (f + b) / 2, z), (1, 0, 0), (0, 1, 0), w + grow + flare + 0.004, (f - b) / 2 + grow + flare + 0.004, 36, 2.3))
    m.add(*loft(rings, False, False), kit.LEATHER, LEATHER, lambda p: {"Hips": 0.6 + 0 * p[:, 0], "Spine": 0.4 + 0 * p[:, 0]}, sharp=35)


# The skirt below the belt: height, half width, half depth.
SKIRT = ((1.11, 0.088, 0.076), (1.06, 0.107, 0.092), (1.00, 0.143, 0.119), (0.92, 0.172, 0.138), (0.84, 0.192, 0.151), (0.76, 0.203, 0.158))


def front_of(y):
    return smoothstep(y, -0.05, 0.05)


def skirt_weights(p):
    x, y, z = p.T
    t = smoothstep(-z, -1.075, -0.93)
    side = smoothstep(np.abs(x), 0.07, 0.17)
    front = front_of(y)
    # Only its outer sides borrow from the thighs, so the diagonal behind survives a raised knee.
    share = 0.32 * side * (0.45 + 0.55 * front_of(y))
    thigh = t * share
    flap = t * (1 - share)
    right = smoothstep(x, -0.03, 0.03)
    return {"Hips": 1 - thigh - flap, "FlapFront": flap * front, "FlapBack": flap * (1 - front),
            "ThighR": thigh * right, "ThighL": thigh * (1 - right)}


def skirt_panel(m, a0, a1, hem, lift, columns, color=TEAL, curl=0.0, ridge=()):
    """One hanging sheet. Angles go around him in degrees: 0 his right, 90 front, 180 his left,
    270 back. hem: (share along, hem height) pairs."""
    top = 1.095
    grid = []
    hx, hz = zip(*hem)
    for i in range(columns + 1):
        s = i / columns
        a = math.radians(a0 + (a1 - a0) * s)
        low = np.interp(s, hx, hz)
        row = []
        for r in range(8):
            t = r / 7
            z = top + (low - top) * t
            w, d = table(SKIRT, z)
            drop = smoothstep(top - z, 0.0, 0.17)
            # Pleats gathered at the belt, deepening on their way down and fading at the hem.
            fold = drop * (0.010 * math.sin(a * 7 + 1.1 + 2.2 * drop) + 0.005 * math.sin(a * 13 + 0.4))
            # Two ridges fan out from the hip where the wrap is tied, each with a steep side.
            if ridge:
                for at, end in ridge:
                    off = (s - (at + (end - at) * t)) * 14
                    out_ = 0.010 * math.exp(-(off / 0.9) ** 2) - 0.006 * math.exp(-((off - 1.4) / 0.6) ** 2)
                    fold += out_ * drop
            out = lift + fold + curl * t ** 3 * (1 - abs(2 * s - 1) ** 4 * 0.3)
            c, sn = math.cos(a), math.sin(a)
            k = 2 / 2.35
            q = np.array([math.copysign(abs(c) ** k, c) * (w + out), 0.003 + math.copysign(abs(sn) ** k, sn) * (d + out), z])
            row.append(q)
        grid.append(row)
    verts, faces = loft(np.array(grid), False, False, closed=False)
    m.add(verts, faces, kit.CLOTH, color, skirt_weights, solid=0.005, sharp=45, solid_offset=0.0)


def build_skirt(m):
    # Front: the outer wrap runs from the belt at his left front down across to his right side;
    # the inner panel shows below it with its point at the middle. The back does the same, turned
    # half round, which is how the illustration's run from behind draws it.
    skirt_panel(m, 128, -24, ((0, 1.084), (0.30, 0.995), (0.60, 0.915), (0.78, 0.885), (1.0, 0.90)), 0.010, 26, curl=0.010, ridge=((0.10, 0.46), (0.22, 0.76)))
    skirt_panel(m, 80, 212, ((0, 0.832), (0.06, 0.836), (0.62, 0.905), (1.0, 0.93)), 0.0, 18, color=TEAL_TRIM, curl=0.008)
    skirt_panel(m, 330, 142, ((0, 1.084), (0.30, 1.020), (0.60, 0.936), (0.86, 0.862), (1.0, 0.856)), 0.019, 26, curl=0.012, ridge=((0.10, 0.48), (0.22, 0.78)))
    skirt_panel(m, 246, 376, ((0, 0.864), (0.07, 0.866), (0.65, 0.892), (1.0, 0.922)), 0.009, 20, color=TEAL_TRIM, curl=0.010)


# ---------------------------------------------------------------------------------------------
# Trousers and shins
# ---------------------------------------------------------------------------------------------

# Height, center x, center y, half width, half depth: full thighs, fullest just under the knee,
# then pulled in hard by the cuff.
LEG = (
    (0.98, 0.058, 0.000, 0.074, 0.097), (0.92, 0.074, 0.000, 0.093, 0.109), (0.86, 0.089, -0.002, 0.100, 0.111),
    (0.78, 0.104, 0.000, 0.097, 0.104), (0.70, 0.115, 0.004, 0.101, 0.107), (0.62, 0.125, 0.008, 0.115, 0.121),
    (0.570, 0.131, 0.008, 0.125, 0.131), (0.545, 0.133, 0.006, 0.122, 0.127), (0.520, 0.135, 0.003, 0.102, 0.105),
    (0.500, 0.137, 0.001, 0.078, 0.080), (0.485, 0.138, 0.000, 0.070, 0.072),
)
# Folds pulled between the crotch, the knee and the cuff: angle and height where each starts and
# ends, width in degrees, depth.
FOLDS = (
    (165, 0.87, 35, 0.64, 26, 0.015), (125, 0.72, 62, 0.62, 20, 0.007), (185, 0.70, 95, 0.55, 20, 0.010),
    (200, 0.87, 320, 0.63, 26, 0.016), (285, 0.90, 352, 0.72, 20, 0.014), (235, 0.72, 330, 0.575, 20, 0.009), (190, 0.66, 262, 0.55, 18, 0.007),
)


def leg_weights(p):
    x, y, z = p.T
    hip = smoothstep(z, 0.80, 0.96) * (1 - 0.35 * smoothstep(np.abs(x), 0.10, 0.18))
    # In front the knee's cloth stays on the thigh down to the cuff; behind, it folds over a
    # longer stretch.
    behind = smoothstep(-y, -0.03, 0.06)
    shin = np.interp(z, (0.500, 0.575), (1, 0)) * (1 - behind) + np.interp(z, (0.50, 0.56, 0.66, 0.80), (1, 0.70, 0.32, 0)) * behind
    return {"Hips": hip, "Thigh?": (1 - hip) * (1 - shin), "Shin?": (1 - hip) * shin}


def folded(a, z, soft=0.0):
    """How far out the cloth stands at angle a (degrees round the right leg) and height z, about
    -1..1: each fold is a crest, a steep side down into its valley and a long flat plane back up.
    `soft` rounds it off for the mesh; the painter uses the crisp shape."""
    total = np.zeros(np.broadcast(a, z).shape)
    for a0, z0, a1, z1, wide, deep in FOLDS:
        t = (z0 - z) / (z0 - z1)
        fade = smoothstep(t, -0.15, 0.2) * (1 - smoothstep(t, 0.8, 1.2))
        off = ((a - (a0 + (a1 - a0) * t) + 180) % 360 - 180) / wide
        crisp = np.interp(off, (-2.2, 0, 0.42, 2.0), (0, 1.0, -1.0, 0))
        smooth = 0.9 * np.exp(-((off + 0.35) / 0.7) ** 2) - 0.9 * np.exp(-((off - 0.75) / 0.6) ** 2)
        total = total + deep / 0.013 * fade * (smooth * soft + crisp * (1 - soft))
    return total


# Where the pleats above the cuff divide the way round the leg, starting at the inside seam.
PLEATS = np.cumsum((0, 2.6, 1.5, 3.3, 1.9, 2.5)) * math.tau / 11.8


def build_legs(m):
    zs = np.concatenate([np.linspace(0.98, 0.62, 19), np.linspace(0.605, 0.485, 11)])
    n = 40
    rings = []
    for z in zs:
        cx, cy, rx, ry = table(LEG, z)
        ring = oval((cx, cy, z), (1, 0, 0), (0, 1, 0), rx, ry, n, 2.15)
        a = np.arange(n) / n * 360
        push = np.zeros(n)
        push += 0.014 * sum(folded(a + da, z + dz, 1.0) for da in (-3.5, 3.5) for dz in (-0.006, 0.006)) / 4
        # Five unequal pleats pulled in by the cuff.
        u = ((a - 180) % 360) / 360 * PLEATS[-1]
        k = np.clip(np.searchsorted(PLEATS, u, "right") - 1, 0, 4)
        wide = np.diff(PLEATS)[k]
        u = (u - np.array(PLEATS)[k]) / wide
        depth = np.array((1.0, 0.5, 0.85, 0.35, 0.7))[k]
        fold = depth * np.maximum(0, 1 - np.minimum(u, 1 - u) * wide / 0.45) - 0.22 * np.sin(np.pi * u)
        push -= 0.095 * float(np.interp(z, (0.485, 0.505, 0.520, 0.545, 0.585, 0.625), (0.05, 0.11, 0.16, 0.12, 0.05, 0))) * fold
        ring += push[:, None] * unit(ring - (cx, cy, z))
        rings.append(np.roll(ring, n // 2, axis=0))  # The texture's seam runs down the inside of the leg.
    # Each face is split along the fold it lies on, not across it, or the creases come out as zigzags.
    v, f = loft(rings, True, True)
    out = np.hypot(v[:, 0] - table(LEG, v[:, 2])[0], v[:, 1] - table(LEG, v[:, 2])[1])
    split, uv = kit.Faces(), []
    for q, corners in zip(f, f.uv):
        cuts = [range(len(q))] if len(q) != 4 else ((0, 1, 2), (0, 2, 3)) if abs(out[q[0]] - out[q[2]]) < abs(out[q[1]] - out[q[3]]) else ((0, 1, 3), (1, 2, 3))
        for c in cuts:
            split.append(tuple(q[i] for i in c))
            uv.append(tuple(corners[i] for i in c))
    split.uv = uv
    m.add(v, split, kit.TROUSERS, OLIVE, leg_weights, mirror=True, sharp=180)

    # The cuff: a thick rolled band.
    shape = ((0.503, 0.064), (0.507, 0.077), (0.502, 0.0835), (0.480, 0.0855), (0.456, 0.0835), (0.449, 0.078), (0.450, 0.070), (0.470, 0.062))
    rings = [oval((0.137 + 0.02 * (0.49 - z), 0.001, z), (1, 0, 0), (0, 1, 0), r, r * 1.02, 24, 2.2) for z, r in shape]
    m.add(*loft(rings, False, False), kit.CUFF, OLIVE_CUFF, only("Shin?"), mirror=True, sharp=45)

    # The shins.
    rows = ((0.52, 0.136, 0.000, 0.058, 0.060), (0.45, 0.140, -0.002, 0.058, 0.062), (0.38, 0.147, -0.004, 0.052, 0.055), (0.30, 0.157, -0.002, 0.046, 0.048), (0.22, 0.166, 0.0, 0.042, 0.044))
    rings = [oval((cx, cy, z), (1, 0, 0), (0, 1, 0), rx, ry, 14, 2.3) for z in np.linspace(0.52, 0.22, 9) for cx, cy, rx, ry in [table(rows, z)]]
    m.add(*loft(rings), kit.SKIN, SKIN, only("Shin?"), mirror=True)

    # The seat of the trousers, under the skirt.
    rows = ((1.09, 0.076, 0.062), (1.02, 0.106, 0.090), (0.94, 0.140, 0.110), (0.88, 0.140, 0.116), (0.835, 0.090, 0.092), (0.805, 0.040, 0.050))
    rings = [oval((0, 0, z), (1, 0, 0), (0, 1, 0), w, d, 32, 2.2) for z in np.linspace(1.09, 0.805, 9) for w, d in [table(rows, z)]]

    def seat(p):
        t = 0.45 * smoothstep(np.abs(p[:, 0]), 0.03, 0.14) * smoothstep(-p[:, 2], -0.98, -0.85)
        return {"Hips": 1 - t, "ThighR": t * (p[:, 0] > 0), "ThighL": t * (p[:, 0] <= 0)}

    m.add(*loft(rings), kit.TROUSERS, OLIVE, seat)


# ---------------------------------------------------------------------------------------------
# Boots
# ---------------------------------------------------------------------------------------------

BOOT_X = 0.172  # The ankle.
SOLE_TOP = 0.078
TURN = math.radians(6)


BOOT_SIZE = 1.07


def boot(points):
    """From a boot's own frame (across, forward, up; zero under the ankle) to the character."""
    p = np.asarray(points, float)
    x, y = p[..., 0] * BOOT_SIZE, p[..., 1] * BOOT_SIZE
    return np.stack([BOOT_X + x * math.cos(TURN) + y * math.sin(TURN), y * math.cos(TURN) - x * math.sin(TURN), np.where(p[..., 2] > SOLE_TOP, SOLE_TOP + (p[..., 2] - SOLE_TOP) * 0.93, p[..., 2])], -1)


def boot_weights(p):
    x, y, z = p.T
    shin = smoothstep(z, 0.165, 0.245)
    toe = (1 - shin) * smoothstep(y, 0.10, 0.175)
    return {"Shin?": shin, "Toe?": toe, "Foot?": 1 - shin - toe}


def crosscut(v, f):
    """Cuts a piece of the sole across where the toes bend, so its big flat faces fold there instead of tearing."""
    bm = bmesh.new()
    spots = [bm.verts.new(p) for p in np.asarray(v, float)]
    for q in f:
        bm.faces.new([spots[i] for i in q])
    for y in (0.07, 0.10, 0.13, 0.16, 0.19):
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=(0, y, 0), plane_no=(0, 1, 0))
    bm.verts.index_update()
    out = np.array([p.co for p in bm.verts]), [tuple(p.index for p in q.verts) for q in bm.faces]
    bm.free()
    return out


def sole_outline(n, grow=0.0):
    """Seen from above: round heel, pinched arch, wide round toe, and the way each point faces."""
    a = np.arange(n) / n * math.tau
    c, s = np.cos(a), np.sin(a)
    y = 0.066 + 0.208 * np.sign(s) * np.abs(s) ** 0.92
    half = table(((-0.142, 0.100), (-0.08, 0.112), (0.02, 0.106), (0.10, 0.128), (0.18, 0.140), (0.274, 0.120)), y)[0]
    x = 0.012 + np.sign(c) * np.abs(c) ** 0.72 * half
    p = np.column_stack([x, y])
    t = np.roll(p, -1, 0) - np.roll(p, 1, 0)
    normal = unit(np.column_stack([t[:, 1], -t[:, 0]]))
    return p + normal * grow, normal


def build_boots(m):
    # The sole is one slab with square notches cut into its lower half; the lugs and the middle
    # of the tread lie in one plane.
    n = 40
    rings = []
    for z, grow in ((0.036, 0.0), (0.070, 0.001), (SOLE_TOP, -0.004), (SOLE_TOP, -0.03)):
        o, _ = sole_outline(n, grow)
        rings.append(np.column_stack([o, np.full(n, z)]))
    v, f = crosscut(*loft(rings))
    m.add(boot(v), f, kit.SOLE, SOLE, boot_weights, mirror=True, sharp=35)
    steps, lugs = 400, 10
    o, _ = sole_outline(steps)
    walk = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([o, o[:1]]), axis=0), axis=1))])

    def edge(k):
        return o[int(np.searchsorted(walk, (k + 0.5) / lugs % 1.0 * walk[-1])) % steps]

    def inward(p):
        d = np.array([0.012, np.clip(p[1], -0.02, 0.15)]) - p
        return p + unit(d) * 0.055

    poly = []
    for k in range(lugs):
        poly += [edge(k + d) for d in (-0.29, -0.10, 0.10, 0.29)]
        poly += [inward(edge(k + 0.29)), inward(edge(k + 0.71))]
    poly = np.array(poly)
    v, f = crosscut(*loft([np.column_stack([poly, np.full(len(poly), z)]) for z in (0.0, 0.040)]))
    m.add(boot(v), f, kit.SOLE, SOLE, boot_weights, mirror=True, bevel=0.003, segments=1, bevel_angle=40, sharp=30)

    # The foot of the boot, from the sole up to the ankle: center y, half length, half width.
    rows = ((0.070, -0.012, 0.118, 0.100), (0.12, -0.012, 0.116, 0.102), (0.17, -0.012, 0.106, 0.095), (0.21, -0.008, 0.094, 0.087), (0.245, -0.004, 0.086, 0.082))
    rings = [oval((0.004, cy, z), (1, 0, 0), (0, 1, 0), w, l, 30, 2.3) for z in np.linspace(0.07, 0.262, 11) for cy, l, w in [table(rows, z)]]
    foot = loft(rings)
    # The instep sloping down from the ankle to the toe cap.
    line = ((0.004, -0.02, 0.178), (0.008, 0.045, 0.152), (0.011, 0.10, 0.122), (0.012, 0.145, 0.10))
    path = spline(line, 8)
    half = np.linspace(0.088, 0.118, 9)
    high = np.linspace(0.062, 0.080, 9)
    t, side, up = frames(path, (0, 0, 1))
    rings = [oval(c, s, u, w, h, 26, 2.3) for c, s, u, w, h in zip(path, side, up, half, high)]
    v, f = kit.fuse([foot, loft(rings)], 0.007, 8, 0.125)
    m.add(boot(v), f, kit.BOOT, BOOT, boot_weights, mirror=True)
    # The toe cap: a great round dome that overlaps the instep and overhangs its front edge.
    rings = []
    for k in range(14):
        a = math.pi * (k + 0.35) / 13.7
        level, width = -math.cos(a), math.sin(a) ** 0.80
        c = np.array([0.014, 0.142 + 0.122 * level, 0.074])
        height = 0.142 * width * (1 - 0.10 * level)
        ring = oval(c, (1, 0, 0), (0, 0, 1), 0.122 * width, height, 26, 2.25)
        ring[:, 2] = np.maximum(ring[:, 2], 0.070)
        rings.append(ring)
    m.add(boot(loft(rings)[0]), loft(rings)[1], kit.BOOT, BOOT, boot_weights, mirror=True)
    # The folded-over collar: a thick open tube, flaring to its rim.
    shape = ((0.222, 0.074), (0.226, 0.090), (0.234, 0.0945), (0.262, 0.094), (0.300, 0.0965), (0.334, 0.106), (0.343, 0.106), (0.346, 0.098), (0.340, 0.089), (0.30, 0.080), (0.262, 0.074))
    rings = [oval((0.002 - 0.05 * (z - 0.23), -0.006 - 0.04 * (z - 0.23) + 0.0, z), (1, 0, 0.05), (0, 1, 0.04 - 0.9 * max(z - 0.262, 0)), r, r * 1.03, 26, 2.25) for z, r in shape]
    v, f = loft(rings, False, False)
    m.add(boot(v), f, kit.BOOT, BOOT, only("Shin?"), mirror=True, sharp=45)
    # The dark inside.
    rings = [oval((0.0, -0.008, z), (1, 0, 0), (0, 1, 0), r, r, 20) for z, r in ((0.275, 0.080), (0.274, 0.02))]
    m.add(boot(loft(rings)[0]), loft(rings)[1], kit.FLAT, BOOT_DARK, only("Shin?"), mirror=True)


# ---------------------------------------------------------------------------------------------
# Arms, wraps and fists
# ---------------------------------------------------------------------------------------------

SHOULDER, ELBOW, WRIST = J["UpperArmR"][0], J["ForearmR"][0], J["HandR"][0]
UPPER = np.linalg.norm(ELBOW - SHOULDER)
FORE = np.linalg.norm(WRIST - ELBOW)
DOWN, BACK, THUMB = np.array(rig.HAND_DOWN), np.array(rig.HAND_BACK), np.array(rig.HAND_THUMB)
# Distance down the arm from the shoulder joint: half thickness side to side, front to back.
ARM = (
    (-0.064, 0.028, 0.030), (-0.048, 0.045, 0.047), (-0.015, 0.058, 0.062), (0.020, 0.063, 0.067), (0.055, 0.060, 0.064),
    (0.100, 0.051, 0.057), (0.145, 0.048, 0.057), (0.195, 0.043, 0.050), (0.236, 0.041, 0.045), (0.262, 0.047, 0.051),
    (0.290, 0.058, 0.059), (0.318, 0.058, 0.058), (0.350, 0.051, 0.051), (0.40, 0.045, 0.046), (0.47, 0.040, 0.042), (0.525, 0.040, 0.045),
)


def arm_line(s):
    """A point down the middle of the arm and the directions there: along, outer side, front."""
    s = np.asarray(s, float)
    a, b = unit(ELBOW - SHOULDER), unit(WRIST - ELBOW)
    t = smoothstep(s, UPPER - 0.05, UPPER + 0.05)[..., None]
    way = unit(a * (1 - t) + b * t)
    p = np.where((s < UPPER)[..., None], SHOULDER + a * s[..., None], ELBOW + b * (s - UPPER)[..., None])
    front = unit(np.array([0, 1.0, 0]) - way * way[..., 1:2])
    return p, way, np.cross(way, front), front


def arm_place(p):
    """Where points lie on the arm: how far down it, how far to its outer side and its front (-1..1), and which way is out."""
    a, b = unit(ELBOW - SHOULDER), unit(WRIST - ELBOW)
    q = np.column_stack([np.abs(p[:, 0]), p[:, 1:]])
    s = (q - SHOULDER) @ a
    s = np.where(s < UPPER, s, UPPER + np.maximum((q - ELBOW) @ b, 0))
    middle, _, out, front = arm_line(s)
    ca, sa = np.sum((q - middle) * out, 1), np.sum((q - middle) * front, 1)
    r = np.maximum(np.hypot(ca, sa), 1e-6)
    ca, sa = ca / r, sa / r
    return s, ca, sa, (out * ca[:, None] + front * sa[:, None]) * np.column_stack([np.where(p[:, 0] < 0, -1, 1), np.ones((len(p), 2))])


def arm_weights(p):
    a, b = unit(ELBOW - SHOULDER), unit(WRIST - ELBOW)
    q = np.column_stack([np.abs(p[:, 0]), p[:, 1:]])
    shoulder = 0.35 * (1 - smoothstep((q - SHOULDER) @ a, -0.06, 0.03))
    fore = smoothstep((q - ELBOW) @ unit(a + b), -0.040, 0.040)
    hand = smoothstep((q - WRIST) @ unit(b + DOWN), -0.022, 0.022)
    return {"Shoulder?": shoulder, "UpperArm?": (1 - shoulder) * (1 - fore), "Forearm?": fore * (1 - hand), "Hand?": fore * hand}


def arm_ring(s, grow=0.0, n=20, tilt=0.0, turn=0.0):
    """A ring around the arm, optionally tilted (meters of slant from one side to the other)."""
    a = np.arange(n) / n * math.tau
    s = np.broadcast_to(s, (n,)) + tilt * np.cos(a - turn)
    p, way, out, front = arm_line(s)
    rx, ry = table(ARM, s)
    return p + out * ((rx + grow) * np.cos(a))[:, None] + front * ((ry + grow) * np.sin(a))[:, None]


def build_arms(m, hand):
    rings = np.array([arm_ring(s) for s in np.concatenate([np.linspace(-0.06, 0.24, 14), np.linspace(0.255, 0.33, 5), [0.485]])])
    # Muscle: the biceps in front, the triceps behind, and the point of the elbow.
    p = rings.reshape(-1, 3)
    a, b = unit(ELBOW - SHOULDER), unit(WRIST - ELBOW)
    s = (p - SHOULDER) @ a
    y = p[:, 1] - SHOULDER[1]
    push = 0.006 * smoothstep(y, 0.0, 0.05) * np.exp(-((s - 0.15) / 0.045) ** 2) + 0.005 * smoothstep(-y, 0, 0.05) * np.exp(-((s - 0.12) / 0.05) ** 2)
    push += 0.008 * smoothstep(-y, 0.01, 0.05) * np.exp(-((s - UPPER) / 0.025) ** 2)
    p = p + push[:, None] * np.column_stack([0 * y, np.sign(y), 0 * y])
    s, ca, sa, away = arm_place(p)
    tip = 0.050 + 0.062 * np.clip(ca, 0, 1)  # The cap reaches lowest on the outer side.
    push = 0.008 * smoothstep(ca, -0.2, 0.5) * np.exp(-((s - tip + 0.040) / 0.034) ** 2) - 0.005 * smoothstep(ca, -0.2, 0.5) * np.exp(-((s - tip - 0.016) / 0.016) ** 2)
    push += 0.006 * np.exp(-((s - 0.292) / 0.030) ** 2) * np.exp(-((np.arctan2(sa, ca) - 0.9) / 0.6) ** 2)
    p = p + push[:, None] * away
    # Under the wrap the arm is cloth too, so no skin shows between its turns.
    shade = np.repeat([srgb(SKIN)] * (len(rings) - 2) + [srgb("#7E3412")] * 2, rings.shape[1], axis=0)
    m.add(*loft(p.reshape(rings.shape)), kit.SKIN, shade, arm_weights, mirror=True, sharp=60)

    # Two painted bands on his right upper arm, laid just over the skin.
    shell = Surface(m.objects[-2:])
    for s in (0.070, 0.108):
        rows = []
        for d in (-0.0085, -0.0085, -0.003, 0.003, 0.0085, 0.0085):
            rows.append(arm_ring(s + d, 0.004, 28, tilt=0.010, turn=0.4))
        rows = np.array(rows)
        for r, h in ((0, -0.004), (1, 0.0026), (2, 0.0032), (3, 0.0032), (4, 0.0026), (5, -0.004)):
            for i in range(28):
                q, nrm = shell.near(rows[r, i])
                rows[r, i] = q + nrm * h
        m.add(*loft(rows, False, False), kit.FLAT, STRIPE, arm_weights)

    # The forearm wrap: turns of cloth, each lapping over the one below it.
    for k, (s, step, tilt, turn) in enumerate(((0.316, 0.046, 0.010, 2.6), (0.359, 0.037, 0.021, 2.3), (0.394, 0.043, 0.012, 2.9), (0.436, 0.036, 0.022, 2.4), (0.470, 0.030, 0.012, 2.7))):
        r = 0.0100 - 0.0006 * k
        shape = ((-0.005, -0.004), (-0.004, r - 0.002), (0.002, r + 0.001), (step * 0.98, r + 0.0055), (step * 1.08, r + 0.0025), (step * 1.08, -0.004))
        rings = [arm_ring(s + d, g, 22, tilt, turn) for d, g in shape]
        m.add(*loft(rings, False, False), kit.WRAP, WRAP, arm_weights, mirror=True, sharp=42)

    # The loose ends of the wrap.
    root = np.array(J["WrapTailR"][0])

    def tail_weights(p):
        q = np.column_stack([np.abs(p[:, 0]), p[:, 1:]])
        t = smoothstep(np.linalg.norm(q - root, axis=1), 0.01, 0.045)
        return {"WrapTail?": t, "Forearm?": 1 - t}

    for size, lean, back in ((1.08, 0.08, -0.45), (0.66, -0.30, -0.75)):
        way = unit(np.array([0.80, back, 0.10 + lean]))
        up = np.array([0.10, 0.12, 1.0])
        up = unit(up - way * (up @ way))
        face = np.cross(way, up)
        rows = []
        # Along the ribbon: its lower edge, its upper edge, how far it bows. The end is cut on a slant.
        for lo, hi, bend in (((-0.012, -0.012), (-0.012, 0.012), 0), ((0.036, -0.016), (0.034, 0.018), 0.008), ((0.080, -0.030), (0.074, 0.018), 0.012), ((0.136, -0.066), (0.094, 0.006), 0.006)):
            ends = [root + way * d * size + up * u * size + face * bend * size for d, u in (lo, hi)]
            rows.append([ends[0], (ends[0] + ends[1]) / 2 + face * 0.009 * size, ends[1]])
        m.add(*loft(rows, False, False, closed=False), kit.WRAP, "#C4611D", tail_weights, solid=0.005, mirror=True, solid_offset=0.0, sharp=20)

    build_hand(m, hand)


def bone_shape(a, b, side, ra, rb, n=10, square=3.0):
    """One rigid finger bone's flesh: a rounded box from joint a to joint b with ball ends, so that
    neighbors stay joined however far they fold. ra, rb: (half width, half thickness) at a and b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    way = unit(b - a)
    up = unit(np.cross(side, way))
    side = np.cross(way, up)
    rings = []
    for c, (w, t), sign in ((a, ra, -1), (b, rb, 1)):
        for x in ((0.95, 0.72, 0.38, 0.0) if sign < 0 else (0.0, 0.38, 0.72, 0.95)):
            k = math.sqrt(1 - x * x)
            rings.append(oval(c + way * sign * x * t, side, up, w * k, t * k, n, square, math.pi / n))
    return np.array(rings)


def finger(joints, sizes, side, n=12, square=4.6, bump=0.0):
    """A finger as one skin along its joints, with round ends. sizes: (half width, half thickness)
    at each joint. Returns its rings and, for each point, the bones' shares: rigid along a bone, half
    and half at a joint. Flat on all four sides with a bevel between. Its root is round only the way it
    folds and keeps its width, so a row of them folds into one block. bump: how far the knuckles
    stand out on the back, which also keeps the corners full when it folds."""
    c, sizes = np.asarray(joints, float), np.asarray(sizes, float)
    legs = unit(np.diff(c, axis=0))
    rings, shares = [], []
    bones = len(legs)

    def ring(center, way, size, share, knuckle=0.0):
        up = unit(np.cross(side, way))
        rings.append(oval(center - up * knuckle * size[1] / 2, np.cross(way, up), up, size[0], size[1] * (1 + knuckle / 2), n, square, math.pi / n))
        shares.append(share)

    whole = np.eye(bones)
    for x in (0.94, 0.55):
        ring(c[0] - legs[0] * x * sizes[0][1], legs[0], sizes[0] * (0.90 + 0.1 * (1 - x), math.sqrt(1 - x * x)), whole[0])
    for j in range(bones):
        ring(c[j], unit(legs[j] + legs[j - 1]) if j else legs[0], sizes[j], (whole[j] + whole[j - 1]) / 2 if j else whole[0], bump if j else 0.0)
        for t in (0.25, 0.75):
            # A little slimmer between the knuckles.
            ring(c[j] * (1 - t) + c[j + 1] * t, legs[j], (sizes[j] * (1 - t) + sizes[j + 1] * t) * 0.975, whole[j])
    for x in (0.0, 0.45, 0.78, 0.96):
        ring(c[-1] + legs[-1] * x * sizes[-1][1], legs[-1], sizes[-1] * (1 - x * x) ** (0.36, 0.5)[0], whole[-1])
    return np.array(rings), np.repeat(shares, n, axis=0)


def build_hand(m, hand):
    """The fists. His right hand is its own object, because the game throws it."""
    def at(down, back, thumb):
        return np.array(rig.in_hand(down, back, thumb))

    k = rig.HAND_SCALE
    axes = np.array([DOWN, BACK, THUMB])
    size = np.array(rig.HAND_SIZE) / k

    def resize(v):
        """From the scale the shapes are written at to the hand's own size along each of its axes."""
        return WRIST + ((np.asarray(v, float) - WRIST) @ axes.T * size) @ axes

    for side in (1, -1):
        target = hand if side > 0 else m
        flip = np.array([side, 1, 1])
        name = "R" if side > 0 else "L"

        def add(rings, weigh, **more):
            v, f = loft(rings)
            v = resize(v)
            return target.add(v * flip, f, kit.SKIN, more.pop("color", SKIN), weigh, sharp=more.pop("sharp", 70), **more)

        # Local dimensions in mm before HAND_SCALE. The hollow in the palm runs
        # between two pads, the larger one following the moving thumb root.
        mm = k * .001
        skin = srgb(SKIN) * (.91, .79, .73)
        rows = ((-25,0,36,34),(-10,0,41,38),(6,0,51,42),(21,0,61,45),
                (38,0,69,46),(52,2,75,45),(62,4,77,42),(69,6,77,37),
                (76,8,76,31),(82,9,74,24),(88,10,68,17),(94,10,55,8))
        rings, shade = [], []
        for d, b, w, r in rows:
            a = np.arange(32) * math.tau / 32
            x = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .64
            y = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .64
            across = w*x
            pad = np.exp(-((across-43)/26)**2 - ((d-46)/26)**2)
            cup = np.exp(-((d-59)/26)**2) * (1-x*x)
            back = b + r*y + np.minimum(y,0)*(13*pad-12*cup) - 4*x*x*smoothstep(d,35,78)
            reach = d - smoothstep(d,42,90)*(9*x*x - 5*x + 5*np.maximum(0,-y))
            rings.append(WRIST + mm*(np.outer(reach,DOWN) + np.outer(across,THUMB) + np.outer(back,BACK)))
            for u, lateral in zip(y,x):
                shade.append(srgb(WRAP) if d < 10 or d < 24 and abs(lateral) > .72 else skin*(.91+.09*u))

        def palm_weights(p):
            q = p * flip
            hold = smoothstep((q - WRIST) @ DOWN, -0.03, 0.012)
            return {"Hand" + name: hold, "Forearm" + name: 1 - hold}

        flesh = [add(rings, palm_weights, color=np.array(shade))]

        def digit(path, bones, hint, bare=0, plane=None):
            # Each loop carries a continuous bone index: 0 = hand, 1 = proximal, etc.
            # Broad dorsal loops span each pivot, while the pads tuck into the bend.
            p = np.array(path)
            centers = WRIST + mm*(p[:,:3] @ np.array([DOWN,BACK,THUMB]))
            _, across, normal = frames(centers,hint)
            if plane is not None:  # bare as a sign along `across`, whichever way that runs.
                bare *= 1 if across[len(across)//2] @ THUMB > 0 else -1
            sections, paint, aux, weights = [], [], [], []
            for c, u, v, (_,_,_,w,r,joint,square,light) in zip(centers,across,normal,p):
                # From round (square 2) to a box with cut corners: flat planes with crisp edges.
                box = np.array(((1,0),(1,.62),(.66,1),(0,1.03),(-.66,1),(-1,.62),(-1,0),(-1,-.62),(-.66,-1),(0,-1),(.66,-1),(1,-.62)))
                angle = np.arange(12)*math.tau/12
                q = np.clip((square-2)/1.4,0,1)
                x, y = (box*q + np.column_stack([np.cos(angle),np.sin(angle)])*(1-q)).T
                if len(bones) == 4:  # Less flesh inside each joint, so the curled finger folds instead of crumpling.
                    y = np.where(y<0, y*(1-.16*max(math.exp(-((joint-j)/.3)**2) for j in (.5,1.5,2.5))), y)
                    if bare:  # The outer side is flat down to the palm side.
                        i = 10 if bare>0 else 8
                        x[i] += (bare-x[i])*np.clip((square-2.3)/.6,0,1)
                flat = np.zeros(12, bool)
                if plane is not None and square >= 2.7:
                    y[11 if bare>0 else 7] *= .4/.62  # So the plane itself never folds, only the corner below it.
                q = c+mm*(np.outer(x*w,u)+np.outer(y*r,v))
                if plane is not None and square >= 2.7:
                    # That side is one exact plane from the knuckle to the tip, in one color: the folded parts
                    # slide over each other in it, so the curled finger closes without a gap or a mark.
                    flat[[10,11,0,1] if bare>0 else [8,7,6,5]] = True
                    q[flat] += np.outer(mm*plane-(q[flat]-WRIST)@THUMB,THUMB)
                    q[10 if bare>0 else 8] -= mm*.22*np.sign(plane)*THUMB
                sections.append(q)
                shade = np.where(x*bare>0,0,x) if bare else x
                aux.extend(np.outer(shade,(0,1,0)))
                paint.extend(np.outer(np.where(flat,1,light*(1+.065*y-.11*shade**4)),skin))
                weights.extend(np.maximum(0,1-np.abs(joint-np.arange(len(bones))))[None,:].repeat(len(x),axis=0))
            shares = np.array(weights)
            add(sections, lambda p:{b+name: shares[:,i] for i,b in enumerate(bones)},
                color=np.array(paint), aux=np.array(aux), sharp=34)

        # Rest axes are shared by the four fingers. Stagger the roots and tips, not
        # the hinges. The loops either side of each hinge are its rounded bevel.
        for t,w,drop,fan,curl,short in ((55,20,0,6,-2,8),(18.5,20.5,2,1.8,0,0),
                                        (-18.5,19.8,0,-2.2,1.5,7),(-54,18.7,-7,-6,-1.5,10)):
            arc = {55: 0, 18.5: 0, -18.5: 2, -54: 3}[t]  # The row of knuckles is curved.
            path = []
            for d,b,width,depth,joint,square,light in (
                (54,19,.48,10,0,2.2,.89),(62,21,.81,18,.05,2.6,.96),
                (71,21,.91,23,.1,3.1,1),(78,21,1,25,.23,3.2,1.02),
                (85,20,1.02,26,.52,3.6,1.07),(93,19,1,24,.86,4.1,1.03),
                (104,18,.98,23,1,4.2,1),(116,17,.97,21,1,4.2,.96),(124,16,1,22,1.12,4,1),
                (131,16,1.015,23.5,1.5,3.8,1.05),(138,14,.97,21,1.88,3.9,.98),
                (146,11,.90,18.5,2,3.4,.95),(154,8,.86,18,2.1,3.3,.96),
                (160,5,.84,19,2.5,3.1,1),(165,1,.81,17,2.9,3,.96),
                (172,-4,.76,15,3,2.7,.95),(178,-9,.66,14,3,2.5,.98),
                (183,-13,.50,11,3,2.3,.97),(186,-16,.34,6,3,2.1,.92),
                (188,-18,.13,2,3,2,.87)):
                f = np.clip((d-85)/103,0,1)
                path.append((d+drop*(1-f)-short*f**2-arc*.5*(1-f), b-arc*(1-.4*f)-curl*(.4+f)+short*f**2*.43,t+fan*f**2,
                             w*width,depth*(w/20)**.6,joint,square,light))
            digit(path, ('Hand','Fingers1','Fingers2','Fingers3'),BACK, 1 if t>40 else -1 if t< -40 else 0, t+w if t>40 else t-w if t< -40 else None)

        # A thin patch over the crook of the fist, where the curled finger's inner corners fold over each
        # other: a round one in the fist, just proud of the flat outer side. Its points follow the first or
        # the second finger bone, so on the open hand it lies unseen in the same plane. (down, back, bone)
        for t, way, rim in ((75.06, 1, ((125.4,13.4,1),(119.8,16,1),(113.6,15.5,1),(108.5,11.9,1),(105.9,6.3,1),(107,3,1),
                                       (151,1.5,2),(152.7,3.8,2),(150.3,9.5,2),(145.3,13.2,2),(128.9,8.3,1))),
                            (-72.76, -1, ((124.8,15.9,1),(119,18.6,1),(112.5,18,1),(107.2,14.3,1),(104.5,8.5,1),(105.5,4,1),
                                       (149.8,.5,2),(151,3.4,2),(148.5,9.4,2),(143.3,13.3,2),(128.5,10.6,1)))):
            d, b, bone = np.array(rim, float).T
            v = WRIST + mm*(np.outer(d,DOWN) + np.outer(b,BACK) + t*THUMB)
            target.add(resize(v)*flip, [list(range(len(rim)))[::-way*side]], kit.SKIN, skin,
                       lambda p: {"Fingers1"+name: bone == 1, "Fingers2"+name: bone == 2}, as_given=True)

        # A single continuous thumb, from the mound under the palm to the tip.
        digit(((8,-9,27,13,14,0,2,.82),(15,-15,36,24,24,.05,2,.92),
               (24,-19,45,32,28,.18,2.3,.93),(32,-24,56,32,29,.45,2.4,.95),
               (40,-28,66,29,27,.72,2.5,1),(46,-30,76,25,24,.93,2.7,.98),
               (52,-31,85,24,25,1.36,2.7,1.04),(59,-32,93,22,22,1.76,2.8,.99),
               (66,-33,100,19,18,2,3,.96),(74,-34,106,20,19,2,3.2,.97),
               (82,-36,110,19,18,2,3.1,1),(88,-38,113,17,15,2,2.7,.99),
               (93,-41,115,11,10,2,2.3,.95),(96,-44,116,5,4,2,2,.88)),
              ('Hand','Thumb1','Thumb2'),BACK,1)
        shell = Surface(flesh)

        # The wrap goes on over the hand: two crossing straps and one across the knuckles' roots.
        def strap(low, tilt, turn, wide, lift):
            n = 26
            rows = []
            for d, h in ((-1, -0.004), (-1, 0.0045), (-0.8, 0.0068), (0.8, 0.0068), (1, 0.0045), (1, -0.004)):
                mids, outs, far = [], [], []
                for i in range(n):
                    a = i / n * math.tau
                    out = unit(BACK * math.sin(a) + THUMB * math.cos(a))
                    c = at(low + tilt * math.cos(a - turn) + d * wide, 0.0, 0.0)
                    q, nrm = shell.cast((c + out * 0.2) * flip, -out * flip)
                    if q is None:
                        q, nrm = shell.near((c + out * 0.04) * flip)
                    mids.append(c), outs.append(out), far.append((q * flip - c) @ out)
                # Cloth under tension: it bridges hollows instead of following them.
                far = np.array(far)
                for _ in range(3):
                    far = np.maximum(far, (np.roll(far, 1) + np.roll(far, -1)) / 2)
                rows.append([c + o * (r + h + lift + .0015) for c, o, r in zip(mids, outs, far)])
            v, f = loft(np.array(rows), False, False)
            target.add(v * flip, f, kit.WRAP, WRAP, palm_weights, sharp=42)

        strap(0.022, -0.019, 0.35, 0.0135, 0.0008)
        strap(0.020, 0.022, 0.5, 0.0145, 0.0060)
        strap(-0.011, -0.004, 1.0, 0.024, 0.0115)


# ---------------------------------------------------------------------------------------------
# Shoulder guard and strap, his left
# ---------------------------------------------------------------------------------------------


def guard_weights(p):
    # It tips with the raised arm almost as one stiff piece; the end by the neck stays put.
    arm = 0.10 + 0.42 * smoothstep(-p[:, 0], 0.10, 0.25)
    return {"Chest": 0.55 * (1 - arm), "ShoulderL": 0.45 * (1 - arm), "UpperArmL": arm}


# Along the shoulder from the neck outward: x, crown height, how far it reaches front and back,
# how far its edges hang below the crown.
GUARD = ((0.0, -0.080, 1.430, 0.094, 0.106), (0.12, -0.100, 1.454, 0.113, 0.136), (0.32, -0.136, 1.473, 0.128, 0.158), (0.55, -0.182, 1.463, 0.133, 0.160),
         (0.75, -0.223, 1.429, 0.130, 0.137), (0.88, -0.251, 1.389, 0.117, 0.107), (0.95, -0.264, 1.359, 0.103, 0.085), (1.0, -0.270, 1.337, 0.090, 0.064))


def guard_point(s, a, lift=0.0):
    """s: 0 at the neck to 1 at the outer end. a: -90 front edge, 0 crown, 90 back edge."""
    x, top, reach, hang = (float(v) for v in table(GUARD, s))
    r = math.radians(a)
    k = 2 / 2.3
    sy, cz = math.copysign(abs(math.sin(r)) ** k, r), abs(math.cos(r)) ** k
    # The outer end is cut on a slant: its back edge is shorter, so the dark inside shows from behind.
    slant = 0.012 * s ** 2 * max(math.sin(r), 0.0)
    if r > 0:  # Bigger behind, where the game's camera sees it.
        reach, hang = reach * (1 + 0.22 * math.sin(r)), hang * (1 + 0.24 * math.sin(r))
    return np.array([x + 0.018 * (1 - cz) * (0.3 + s) + slant, 0.0 - sy * reach, top - hang * (1 - cz)])


def build_guard(m, torso):
    heart = np.array([-0.15, 0, 1.30])

    def plate(ss, reach, lift, hems, round_off=0.0):
        """One thick leather sheet, reach degrees to the front and back, with a raised hem all round.
        hems: how many of its first rows, side columns and last rows are hem."""
        rows, cols = len(ss), 21
        near = [reach * (1 - round_off * (s / ss[-1]) ** 4) for s in ss]  # Its outer corners are round.
        grid = np.array([[guard_point(s, -r + 2 * r * c / (cols - 1)) for c in range(cols)] for s, r in zip(ss, near)])
        n = unit(np.cross(np.gradient(grid, axis=0), np.gradient(grid, axis=1)))
        n *= np.sign(np.sum(n * (grid - heart), axis=2))[..., None]
        edge = np.zeros((rows, cols))
        edge[:hems[0]] = edge[-hems[2]:] = 1
        edge[:, :hems[1]] = edge[:, -hems[1]:] = 1
        outer = grid + n * (0.0045 * edge + lift)[..., None]
        inner = grid + n * (lift - 0.013)
        # Outer sheet, inner sheet and the wall between them.
        ov, of = loft(outer, False, False, closed=False)
        iv, inf = loft(inner, False, False, closed=False)
        base = len(ov)
        faces = of + [tuple(reversed([i + base for i in q])) for q in inf]
        rim = [(0, c) for c in range(cols)] + [(r, cols - 1) for r in range(1, rows)] + [(rows - 1, c) for c in range(cols - 2, -1, -1)] + [(r, 0) for r in range(rows - 2, 0, -1)]
        ids = [r * cols + c for r, c in rim]
        for a, b in zip(ids, ids[1:] + ids[:1]):
            faces.append((a, b, b + base, a + base))
        shade = np.vstack([np.where(edge.reshape(-1, 1) > 0, kit.srgb("#B06A32"), kit.srgb(LEATHER)), np.tile(kit.srgb("#3E2212"), (base, 1))])
        m.add(np.vstack([ov, iv]), faces, kit.LEATHER, shade, guard_weights, bevel=0.003, segments=2, bevel_angle=50, sharp=45)

    # One domed plate that sits on top of the shoulder, with a raised rim all round.
    plate([0, 0.025, 0.075, 0.10, 0.19, 0.29, 0.39, 0.49, 0.59, 0.69, 0.78, 0.86, 0.915, 0.94, 0.985, 1.0], 86, 0.004, (3, 3, 3), 0.58)
    # The studs that pin it to the strap, front and back.
    for a in (-62, 62):
        c, e, g = guard_point(0.24, a), guard_point(0.28, a), guard_point(0.24, a + 4)
        out = unit(np.cross(e - c, g - c))
        out *= np.sign(out @ (c - heart))
        u = unit(e - c)
        w = np.cross(out, u)
        rings = [oval(c + out * h, u, w, r, r, 16) for h, r in ((0.002, 0.021), (0.013, 0.021), (0.017, 0.017), (0.0185, 0.009))]
        m.add(*loft(rings), kit.STUD, STUD, guard_weights, sharp=40)

    # The strap: from under the guard across his back to the belt at his right hip.
    pts = [(-0.140, -0.06, 1.395), (-0.118, -0.10, 1.350), (-0.062, -0.10, 1.285), (-0.002, -0.10, 1.225), (0.046, -0.09, 1.188), (0.070, -0.078, 1.166), (0.086, -0.058, 1.146), (0.092, -0.030, 1.125)]
    shape = ((-1, 0.0), (-1, 0.008), (-0.88, 0.0115), (-0.70, 0.0115), (-0.62, 0.009), (0.62, 0.009), (0.70, 0.0115), (0.88, 0.0115), (1, 0.008), (1, 0.0))
    rings = torso.ribbon(pts, 0.027, shape, count=22, lift=0.001)
    m.add(*loft(rings), kit.LEATHER, LEATHER, torso_weights, sharp=35)


def build_neck(m):
    rows = ((1.36, -0.016, 0.068, 0.056), (1.40, -0.014, 0.0610, 0.057), (1.43, -0.014, 0.0560, 0.058), (1.47, -0.010, 0.0525, 0.057), (1.53, -0.004, 0.053, 0.060), (1.60, 0.0, 0.056, 0.063))
    # Only up to the generated head's neck (genhead.py), which goes on from here.
    rings = [oval((0, cy, z), (1, 0, 0), (0, 1, 0), rx, ry, 24, 2.15) for z in np.linspace(1.36, 1.40, 3) for cy, rx, ry in [table(rows, z)]]

    def weigh(p):
        neck, head = smoothstep(p[:, 2], 1.385, 1.43), smoothstep(p[:, 2], 1.47, 1.55)
        return {"Chest": 1 - neck, "Neck": neck * (1 - head), "Head": neck * head}

    m.add(*loft(rings), kit.SKIN, SKIN, weigh)


def build(m, hand):
    torso = build_tunic(m)
    build_neck(m)
    build_belt(m)
    build_skirt(m)
    build_legs(m)
    build_boots(m)
    build_arms(m, hand)
    build_guard(m, torso)
