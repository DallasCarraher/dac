"""The ranger's head: face, ears, painted-on features built as thin raised patches, and hair.

Everything is placed in the pixels of concept_art/player/model_sheets/head_turnaround.png:
x is pixels to his right of the face's middle line (281 in the front view), y is pixels in front
of the head's axis (690 in the side view) and h is the pixel row (chin 547, crown about 215).
"""

import math

import numpy as np

import kit
from body import SKIN
from kit import Surface, frames, loft, only, oval, smoothstep, spline, srgb, unit

S = 0.00100  # Meters per sheet pixel.
CHIN = 1.460  # Height of his chin.
HEAD_Y = -0.002


def sheet(p):
    p = np.asarray(p, float)
    return np.stack([p[..., 0] * S, HEAD_Y + p[..., 1] * S, CHIN + (547 - p[..., 2]) * S], -1)


# The face as a net of control points. Each row runs around half the head from the middle of the
# face to the middle of the back: (x, y) at eight places, and the height of the row, one number
# or one per place (the jaw rises toward the ear).
NET = (
    (216, ((0, 22), (10, 22), (20, 19), (30, 13), (38, 2), (38, -16), (24, -40), (0, -48))),
    (232, ((0, 66), (18, 65), (36, 58), (52, 42), (64, 12), (66, -20), (45, -75), (0, -88))),
    (262, ((0, 97), (22, 95), (44, 88), (64, 70), (82, 28), (86, -15), (60, -88), (0, -110))),
    (300, ((0, 111), (24, 109), (48, 101), (70, 80), (90, 32), (94, -15), (66, -94), (0, -119))),
    (340, ((0, 117), (24, 116), (50, 107), (75, 84), (93, 35), (96, -14), (66, -95), (0, -119))),
    (364, ((0, 119), (24, 121), (50, 113), (77, 87), (94, 36), (96, -13), (65, -94), (0, -117))),
    (380, ((0, 110), (22, 109), (46, 101), (73, 83), (92, 36), (94, -12), (64, -92), (0, -114))),
    (400, ((0, 108), (22, 103), (44, 98), (71, 82), (90, 36), (92, -12), (62, -88), (0, -108))),
    (422, ((0, 109), (20, 105), (44, 101), (70, 84), (88, 36), (89, -12), (58, -80), (0, -100))),
    ((445, 445, 445, 444, 438, 436, 435, 435), ((0, 111), (20, 107), (42, 99), (66, 79), (86, 34), (87, -12), (54, -72), (0, -90))),
    ((470, 470, 469, 465, 452, 447, 446, 446), ((0, 115), (20, 111), (40, 98), (62, 75), (85, 31), (85, -12), (50, -64), (0, -80))),
    ((490, 490, 486, 479, 466, 459, 456, 455), ((0, 117), (18, 112), (37, 96), (59, 71), (84, 27), (83, -12), (46, -58), (0, -72))),
    ((518, 518, 511, 500, 481, 474, 468, 466), ((0, 113), (18, 108), (35, 91), (56, 65), (82, 21), (81, -14), (44, -56), (0, -69))),
    ((544, 543, 535, 521, 496, 487, 478, 476), ((0, 113), (18, 106), (34, 84), (53, 57), (79, 14), (77, -17), (43, -55), (0, -68))),
    ((548, 547, 539, 525, 501, 492, 483, 481), ((0, 98), (15, 93), (29, 74), (45, 49), (68, 12), (65, -19), (40, -53), (0, -66))),
    ((538, 537, 531, 518, 500, 492, 487, 487), ((0, 48), (10, 46), (20, 38), (30, 24), (42, 4), (42, -20), (30, -46), (0, -58))),
)


# The style illustration's cheeks are fuller than the sheet's: how much of the push each row gets.
FULLER = ((290, 0.0), (340, 0.6), (380, 1.0), (450, 1.0), (490, 0.55), (530, 0.0))


def net():
    rows = []
    for h, places in NET:
        hs = np.broadcast_to(np.asarray(h, float), 8)
        k = np.interp(hs, *zip(*FULLER))[:, None]
        rows.append(np.column_stack([np.array(places, float) + k * ((0, 0), (1, 2), (5, 6), (12, 9), (5, 3), (0, 0), (0, 0), (0, 0)), hs]))
    return np.array(rows)


def along(values, u, mirrored):
    """Smooth interpolation of control values at u (0..len-1); `mirrored` reflects x at the ends."""
    n = len(values)
    if mirrored:
        pad0, pad1 = values[1] * (-1, 1, 1), values[-2] * (-1, 1, 1)
    else:
        pad0, pad1 = 2 * values[0] - values[1], 2 * values[-1] - values[-2]
    v = np.vstack([[pad0], values, [pad1]])
    k = min(int(u), n - 2)
    t = u - k
    a, b, c, d = v[k:k + 4]
    return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)


def skull(u, v, controls=net()):
    """A point of the head: u around (0 middle of the face, 7 middle of the back), v down the rows."""
    return along(np.array([along(row, u, True) for row in controls]), v, False)


# Down the nose: height, half width of its flat top, half width at its foot, how far it stands out.
NOSE = ((378, 3, 7, 0), (392, 3, 8, 5), (410, 3.2, 10, 12), (427, 3.8, 13.5, 20), (441, 4.8, 17, 27), (447, 5.2, 18, 29), (452, 4.5, 16.5, 24), (458, 4, 15, 10), (464, 3, 12, 1), (468, 3, 12, 0))


# How strongly each plane of the face is cut in. The style illustration's face is deep: a heavy
# brow, sockets under it, a nose that stands well out, high cheekbones over a hollow, a narrow chin.
BROW, SOCKET, NOSE_OUT, CHEEK, HOLLOW, ROUND, CHIN_IN = 9.0, 10.0, 1.55, 5.0, 3.0, 0.0050, 0.20


def features(p):
    """Cuts the planes of the face into the smooth head: a brow ridge over the sockets, a wedge of a
    nose, cheekbones with a hollow under them, lips and chin."""
    x, y, h = p
    ax = abs(x)
    front = float(smoothstep(y, 30, 55))
    bell = lambda a, wide: math.exp(-(a / wide) ** 2)
    # The front of the face turns back to the sides: no flat board from cheek to cheek.
    y -= ROUND * ax * ax * float(smoothstep(y, 10, 60)) * float(smoothstep(h, 300, 360))
    # The brow ridge follows the brows, and the sockets lie back under it.
    y += BROW * front * bell(h - (374 - 0.52 * (ax - 14)), 11) * float(smoothstep(ax, 2, 14)) * (1 - float(smoothstep(ax, 72, 92)))
    y += 3.0 * front * bell(ax, 14) * bell(h - 366, 10)
    # (flat-bottomed, so the thin eye patches lie flat on each other)
    y -= SOCKET * front * math.exp(-((ax - 45) / 34) ** 4 - ((h - 396) / 26) ** 4)
    if y > 30:
        top, foot, out = (float(v) for v in kit.table(NOSE, h))
        y += NOSE_OUT * out * float(np.clip((foot - ax) / (foot - top), 0, 1))
    # The cheekbone runs down and forward from the ear; below it the cheek is hollow.
    bone = 436 - 0.30 * (ax - 36)
    side = float(smoothstep(ax, 30, 52)) * float(smoothstep(y, -10, 20))
    push = side * (CHEEK * bell(h - bone + 6, 26) - HOLLOW * bell(h - bone - 44, 24))
    x += math.copysign(push * 0.75, x) if x else 0
    y += push * 0.66
    # Lips, the dent under them, and a narrow chin that stands forward.
    y += 3.5 * front * bell(ax, 24) * bell(h - 480, 8)
    y -= 5.0 * front * bell(ax, 22) * bell(h - 499, 7)
    y += 8.0 * front * math.exp(-(ax / 17) ** 4) * bell(h - 528, 13)
    # A shorter, younger lower face than the sheet's, tapering to the chin, as in the style illustration.
    x *= 1 + 0.045 * float(smoothstep(h, 340, 470)) - CHIN_IN * float(smoothstep(h, 440, 552))
    return (x, y, h - 0.28 * max(h - 470, 0))


def build_face(m):
    us = np.concatenate([np.linspace(0, 1, 10), np.linspace(1.2, 3, 9), np.linspace(3.5, 5, 4), [6, 7]])
    vs = np.concatenate([np.linspace(0, 5, 5), np.linspace(5.4, 9, 13), np.linspace(9.12, 10, 9), np.linspace(10.3, 15, 12)])
    rows = []
    for v in vs:
        half = [tuple(skull(u, v)) for u in us]
        # Starting behind, where the hair hides the texture's seam.
        rows.append(half[::-1] + [(-x, y, h) for x, y, h in half[1:-1]])
    # The net's rows lie at uneven heights, which leaves faint ripples down the cheeks and temples. Each
    # column is evened out there by a parabola fitted to its neighborhood, which keeps the shape itself.
    rows = np.array(rows, float)
    even = rows.copy()
    for j in range(rows.shape[1]):
        h = rows[:, j, 2]
        for i in range(len(h)):
            keep = np.sqrt(np.exp(-((h - h[i]) / 30) ** 2))[:, None]
            powers = np.column_stack([np.ones(len(h)), (h - h[i]) / 30, ((h - h[i]) / 30) ** 2])
            even[i, j, :2] = np.linalg.lstsq(powers * keep, rows[:, j, :2] * keep, rcond=None)[0][0]
    x, y, h = np.abs(rows[..., 0]), rows[..., 1], rows[..., 2]
    ease = smoothstep(x, 28, 50) * smoothstep(y, -30, 0) * smoothstep(h, 262, 300) * (1 - smoothstep(h, 476, 500))
    rows += ease[..., None] * (even - rows)
    rows = np.array([[features(p) for p in row] for row in rows])
    # The scalp above the hairline is hair-dark, for the gaps between the front locks.
    scalp = smoothstep(-rows[..., 2].reshape(-1), -282, -272)[:, None]
    head = m.add(*loft(sheet(rows)), kit.SKIN, srgb(SKIN) * (1 - scalp) + srgb(UNDER) * scalp, only("Head"), subsurf=1, sharp=180)
    return Surface([head])


def patch(m, face, x0, x1, upper, lower, color, lift, side=1, nx=14, ny=4, mat=kit.FLAT, solid=0.0, only_front=True):
    """A thin colored shape lying on the face between two curves (each a list of (x, h))."""
    ux, uh = zip(*sorted(upper))
    lx, lh = zip(*sorted(lower))
    rows = []
    for i in range(nx + 1):
        x = x0 + (x1 - x0) * i / nx
        top, low = np.interp(x, ux, uh), np.interp(x, lx, lh)
        row = []
        for j in range(ny + 1):
            start = sheet((x * side, 400, top + (low - top) * j / ny))
            q, n = face.cast(start, (0, -1, 0))
            row.append(q + (n * 0.5 + np.array([0, 0.5, 0])) * lift * S)
        rows.append(row)
    v, f = loft(np.array(rows), False, False, closed=False)
    # Make every patch face forward.
    a, b, c = (np.array(rows[0][0]), np.array(rows[1][0]), np.array(rows[0][1]))
    if np.cross(b - a, c - a)[1] < 0:
        f = [tuple(reversed(q)) for q in f]
    if solid:
        m.add(v, f, mat, color, only("Head"), solid=solid * S, solid_offset=-1.0, bevel=0.0012, segments=2, bevel_angle=40, sharp=50)
    else:
        m.add(v, f, mat, color, only("Head"), as_given=True)


def curve(points, n=24):
    return [tuple(p) for p in spline(points, n)]


def disc(cx, cy, rx, ry, upper, lower, n=20):
    """A circle cut off by the eyelids: its upper and lower curves."""
    ux, uh = zip(*sorted(upper))
    lx, lh = zip(*sorted(lower))
    xs = cx + rx * np.sin(np.linspace(-math.pi / 2, math.pi / 2, n))
    rise = ry * np.sqrt(np.clip(1 - ((xs - cx) / rx) ** 2, 0, 1))
    top = np.maximum(cy - rise, np.interp(xs, ux, uh))
    low = np.minimum(cy + rise, np.interp(xs, lx, lh))
    low = np.maximum(low, top)
    return xs[0], xs[-1], list(zip(xs, top)), list(zip(xs, low))


def build_features(m, face):
    for side in (1, -1):
        # The eye: narrowed, the upper lid slanting down to the nose.
        upper = curve(((23, 403), (31, 392), (46, 383), (62, 379), (78, 382)))
        lower = curve(((23, 403), (33, 409.5), (49, 412), (65, 408), (75, 397), (78, 382)))
        patch(m, face, 23.5, 76.5, upper, lower, "#FBF4EA", 1.0, side, 18, 4)
        c = 40.0 if side > 0 else 46.0
        for rx, ry, dy, color, lift in ((15.5, 18.0, 0, "#33571F", 1.5), (14.0, 16.6, 0.8, "#4F8429", 2.0), (12.4, 10, 8, "#74A93A", 2.5), (8.0, 9.8, -0.5, "#142010", 3.1)):
            x0, x1, u, l = disc(c, 394 + dy, rx, ry, upper, lower)
            patch(m, face, x0 + 0.05, x1 - 0.05, u, l, color, lift, side, 16, 3)
        # Highlight, on the same side of both eyes because the light comes from one place.
        x0, x1, u, l = disc(c + 6 * side, 388, 3.6, 4.0, [(x, h + 1.5) for x, h in upper], lower)
        patch(m, face, x0 + 0.05, x1 - 0.05, u, l, "#FFFFFF", 3.7, side, 8, 3)
        # The dark upper lid, thick and swept out past the corner, with a lit fold above it.
        lash_low = curve(((20, 406), (31, 395), (46, 386), (62, 382), (75, 385), (82, 382)))
        lash_top = curve(((20, 403), (31, 390), (46, 380), (62, 376), (75, 378), (82, 380)))
        patch(m, face, 20, 82, lash_top, lash_low, "#2A130B", 3.4, side, 24, 2)
        # Lower lid: a thin soft line.
        patch(m, face, 32, 72, [(x, h - 0.2) for x, h in lower], [(x, h + 1.4) for x, h in lower], "#D08A5C", 1.5, side, 16, 1)
        # The brow: a thick wedge, low and heavy by the nose, peaking near its outer end.
        top = [(14, 374), (22, 365), (45, 351), (68, 337), (89, 353)]
        low = [(14, 382), (20, 383), (45, 368), (68, 353), (89, 356)]
        patch(m, face, 14, 87, top, low, "#5E2814", 3.6, side, 24, 4, solid=5.0)

    # The smirk: one side pulled higher.
    mid = curve(((-41, 470), (-34, 474), (-12, 478), (12, 477), (35, 470), (49, 459)))
    xs = np.array([x for x, _ in mid])
    fat = 0.4 + 1.05 * np.clip(1 - np.abs((xs - 3) / 46) ** 3, 0, 1)
    patch(m, face, -37, 49, [(x, h - f) for (x, h), f in zip(mid, fat)], [(x, h + f) for (x, h), f in zip(mid, fat)], "#7E3A20", 2.6, 1, 34, 2)


def build_ears(m):
    # Outline from the side view, (forward, up) from the ear's middle, going round from the front.
    outline = np.array(((22, 4), (25, 18), (18, 33), (0, 42), (-22, 40), (-37, 28), (-42, 11), (-38, -8), (-28, -25), (-9, -38), (9, -39), (19, -29), (21, -16), (20, -5)), float)
    outline = 1.08 * spline(np.vstack([outline, outline[:1]]), 26)[:-1]
    bowl = np.array((4.0, -6.0))
    # Shrink toward the bowl, and how far out from the head.
    steps = ((0.78, -16, 0), (0.92, 0, 0), (1.0, 8, 0), (1.0, 14, 0), (0.94, 17.5, 0), (0.84, 17, 0), (0.74, 11, 0.3), (0.64, 9.5, 0.6), (0.50, 11, 1), (0.40, 3, 1), (0.15, 0, 1))
    turn = math.radians(46)
    rings = []
    for size, out, toward in steps:
        q = outline * size + bowl * (1 - size) * toward
        fwd, up = q[:, 0], q[:, 1]
        # The front edge lies on the cheek; the back edge stands off the head.
        o = out + 0.0 * fwd
        x = 92 + o * math.cos(turn) - fwd * math.sin(turn) * 0.75
        y = -28 + fwd * math.cos(turn) + o * math.sin(turn) * 0.6 - up * -0.10
        rings.append(np.column_stack([x, y, 424 - up]))
    v, f = loft(sheet(rings), False, True)
    shade = np.tile(srgb(SKIN), (len(v), 1))
    n = len(outline)
    for i, (size, out, _) in enumerate(steps):
        if size < 0.8:
            shade[i * n:(i + 1) * n] = srgb("#E39A69") if size > 0.45 else srgb("#CB7C50")
    m.add(v, f, kit.SKIN, shade, only("Head"), mirror=True, sharp=80)


# ---------------------------------------------------------------------------------------------
# Hair
# ---------------------------------------------------------------------------------------------

TONES = [srgb(c) for c in ("#56200C", "#B04F18", "#D67024", "#EA8E2C", "#F8A83A")]
UNDER = "#6E250E"

# <tufts>
MASS = (((0, -48, 282), (122, 154, 128)), ((-24, -96, 268), (128, 138, 122)), ((0, -78, 372), (92, 112, 72)))
TUFTS = {}
BANDS = {}
# </tufts>


def mass(p):
    """The closed volume all tufts lie on, a smooth union of two ellipsoids: below 1 is inside."""
    p = np.asarray(p, float)
    d = np.array([np.sqrt((((p - np.array(c)) / np.array(r)) ** 2).sum(-1)) for c, r in MASS])
    return -np.log(np.exp(-14 * d).sum(0)) / 14


def mass_normal(p):
    """Which way the volume's surface faces at p, in (x, y, h)."""
    return unit([mass(p + e) - mass(p - e) for e in np.eye(3) * 0.5])


def hair_weights(p):
    y = (p[:, 1] - HEAD_Y) / S
    h = 547 - (p[:, 2] - CHIN) / S
    loose = 0.85 * smoothstep(-y, 60, 200) * smoothstep(-h, -420, -330)
    return {"Hair": loose, "Head": 1 - loose}


NUMBER = [0]


def ripe(s):
    """How far a tuft has turned from copper to amber: slowly along its body, then over the last third."""
    return 0.28 * s + 0.72 * smoothstep(s, 0.54, 0.92)

# Around a tuft: across (-1 lower edge, 1 upper edge) and up. A thick wedge: a broad curved face
# from the upper edge down to a crisp ridge, then a dark side that turns under.
SECTION = ((-0.80, -0.42), (-1.0, 0.02), (-0.84, 0.36), (-0.50, 0.56), (-0.05, 0.60), (0.42, 0.46), (0.80, 0.18), (1.0, -0.12), (0.60, -0.46), (-0.20, -0.52))
ACROSS = (-1.0, -0.92, -0.66, -0.36, 0.0, 0.42, 0.78, 1.0, 1.0, -1.0)


def lock(m, points, tone=(0.0, 1.0), thick=1.0, count=16, tilt=10.0, out=None, face=None, paint_from=0.0):
    """One tuft of hair: a thick wedge on the volume, tapering to a curved point.

    points: (x, y, h, half width) from root to tip. tone: how far along the root-to-tip colors it
    starts and ends. tilt: degrees its lower edge is lifted, so tufts lie over each other like
    shingles. out: the way its face looks (x, y, up); otherwise it lies on the volume.
    face: the way its free end looks; otherwise the way it looked when it left the volume.
    """
    NUMBER[0] += 1
    rows = spline(np.array(points, float), count)
    path, half = rows[:, :3], np.maximum(rows[:, 3], 0.5)
    world = sheet(path)
    away = np.array([mass_normal(q) for q in path]) * (1, 1, -1) if out is None else np.tile(unit(out), (len(path), 1))
    # Past its middle a tuft keeps facing one way, so the free end does not twist.
    hold = smoothstep(np.linspace(0, 1, count + 1), 0.55, 0.85)[:, None]
    away = unit(away * (1 - hold) + (away[int(count * 0.66)] if face is None else unit(face)) * hold)
    t, side, up = frames(world, away)
    if side[count // 4:, 2].mean() < 0:  # `side` always points to the lock's upper edge.
        side = -side
    r = math.radians(tilt)
    side, up = side * math.cos(r) - up * math.sin(r), up * math.cos(r) + side * math.sin(r)
    across, high = np.array(SECTION).T
    rings, aux, shade = [], [], []
    for i in range(count + 1):
        s = i / count
        w = half[i] * S
        # Toward its end the lock rounds out, a thick soft point rather than a blade.
        deep = thick + (1.0 - thick) * float(smoothstep(s, 0.62, 0.95))
        rings.append(world[i] + np.outer(across * w, side[i]) + np.outer(high * w * deep, up[i]))
        c = tone[0] + (tone[1] - tone[0]) * ripe(s)
        col = np.array([np.interp(c, (0.0, 0.18, 0.46, 0.74, 0.97), [q[j] for q in TONES]) for j in range(3)])
        for x in ACROSS:
            # paint_from: a long lock is painted as if its dark root lay further back under the others.
            aux.append((paint_from + (1 - paint_from) * s, x, NUMBER[0]))
            shade.append(col)
    m.add(*loft(rings), kit.HAIR, np.array(shade), hair_weights, aux=np.array(aux), sharp=50)


# Across a band, from its lower edge to its upper edge: place and height. The lower lip stands proud
# and turns under, the upper edge dives below the next band. Then the hidden underside.
TILE = ((-1.0, 0.02), (-0.94, 0.22), (-0.74, 0.38), (-0.44, 0.56), (-0.05, 0.50), (0.40, 0.34), (0.78, 0.14), (1.0, -0.06), (0.55, -0.40), (-0.55, -0.40))
# The same places where it stands free: full on both sides, so it is no hollow scoop from behind.
FREE = (0.0, 0.14, 0.36, 0.60, 0.60, 0.46, 0.24, 0.0, -0.46, -0.46)


def band(m, rows, tone, thick, lift, s0=False, sink=False):
    """A broad tuft lying on the volume like a roof tile, between two edges: rows of (upper, lower)."""
    # s0: it comes out from under others, so its start is not painted as a dark root.
    NUMBER[0] += 1
    rows = np.array(rows, float)
    n = len(rows) - 1
    top, low = rows[:, :3], rows[:, 3:]
    middle = (top + low) / 2
    wide = np.linalg.norm(top - low, axis=1) / 2
    across = top - low
    across[-1] = across[-2]
    out = unit(np.cross(np.gradient(middle, axis=0), across))
    if np.sum(out * [mass_normal(q) for q in middle], axis=1)[2:n // 2 + 2].mean() < 0:
        out = -out
    for _ in range(6):
        out = unit(np.vstack([out[:1], (out[:-2] + 2 * out[1:-1] + out[2:]) / 4, out[-1:]]))
    loose = smoothstep(np.array([mass(q) for q in middle]), 1.0, 1.35)
    rings, aux, shade = [], [], []
    for i in range(n + 1):
        s = i / n
        ring = []
        for (x, z), z1 in zip(TILE, FREE):
            z += (z1 - z) * loose[i]
            q = middle[i] + (top[i] - low[i]) / 2 * x
            g = mass(q)
            if g < 1:  # Under the surface: out to it.
                c = np.array((0, -62, 320.0))
                for _ in range(10):
                    q = c + (q - c) * (1 + (1 / mass(q) - 1) * 0.8)
            free = 1 - smoothstep(s, 0.90, 1.0)
            if sink:  # It starts inside the volume, under the crest, not with a blunt end on top.
                free *= smoothstep(s, 0.02, 0.22)
                z = z * smoothstep(s, 0.0, 0.18) - 0.25 * (1 - smoothstep(s, 0.0, 0.18))
            away = unit(mass_normal(q) * (1 - loose[i]) + out[i] * loose[i])  # Round the volume while on it.
            ring.append(q + away * (min(wide[i], 38) * z * thick + lift * free * (z > -0.1) - (16 * (1 - smoothstep(s, 0.0, 0.20)) if sink else 0)))
        rings.append(ring)
        c = tone[0] + (tone[1] - tone[0]) * ripe(s)
        col = np.array([np.interp(c, (0.0, 0.18, 0.46, 0.74, 0.97), [q[j] for q in TONES]) for j in range(3)])
        for k, (x, z) in enumerate(TILE):
            aux.append((max(s, 0.3) if s0 else s, x if k < 8 else -1.0, NUMBER[0]))
            shade.append(col)
    m.add(*loft(sheet(rings)), kit.HAIR, np.array(shade), hair_weights, aux=np.array(aux), sharp=50)


# Where each tuft starts and ends between dark root and amber tip.
TONE = {"b0": (0.0, 0.10), "b1": (0.16, 0.80), "b2": (0.12, 0.80), "b3": (0.0, 0.70), "C1": (0.08, 0.95), "T1": (0.32, 0.96),
        "FW": (0.30, 0.80), "FF": (0.28, 0.80), "B4": (0.16, 0.80), "B3": (0.20, 0.84), "B2": (0.22, 0.94), "BW": (0.24, 0.96), "L1": (0.24, 0.90),
        "D1": (0.16, 0.66), "D2": (0.0, 0.17), "D3": (0.0, 0.14), "D4": (0.0, 0.11)}



# ---------------------------------------------------------------------------------------------
# Swept locks. Each lies in a plane through the head's front-to-back axis, tilted `tilt` degrees
# toward his right from straight up (negative: his left), and runs over the volume from `start` to
# `end` degrees round that plane (0 at his front, 90 over the top, 180 behind). The plane turns by
# `turn` degrees on the way, so the locks behind sweep across the back toward his left as in the
# illustration. Past the volume the lock leaves it in a free tip `tip` long that curls up `curl`.
# width: its half width at the broadest; stand: how far it stands off the volume at its middle.
# ---------------------------------------------------------------------------------------------

CENTER = np.array((0.0, -48.0, 300.0))


def on_volume(tilt, angle, lift=0.0):
    """Where the plane at `tilt` meets the volume, `angle` degrees round from his front, and the way out."""
    a, b = math.radians(tilt), math.radians(angle)
    d = np.array((math.sin(a) * math.sin(b), math.cos(b), -math.cos(a) * math.sin(b)))
    lo, hi = 0.0, 400.0
    for _ in range(24):
        k = (lo + hi) / 2
        lo, hi = (k, hi) if mass(CENTER + d * k) < 1 else (lo, k)
    q = CENTER + d * lo
    n = mass_normal(q)
    return q + n * lift, n


def free_tip(pts, tip, aim, width, root=0.55, bend=1.0):
    """Adds the free tip to a lock's points on the volume: it turns from the way it was going toward
    `aim` (his right, his front, up) and stays broad until late, ending in a curved point."""
    way = unit(pts[-1] - pts[-2])
    aim = unit(np.array(aim, float) * (1, 1, -1))
    tips, n = [], 6
    for i in range(1, n + 1):
        k = (i / n) ** bend
        d = unit(way * (1 - k) + aim * k)
        tips.append((tips[-1] if tips else pts[-1]) + d * tip / n)
    body = len(pts)
    pts = np.vstack([pts, tips])
    s = np.arange(len(pts), dtype=float)
    half = np.where(s < body, np.interp(s / (body - 1), (0, 0.3, 0.65, 1.0), (root, 0.86, 1.0, 0.92)),
                    0.95 * (1 - ((s - body + 1) / n) ** 1.8) + 0.03)
    return np.column_stack([pts, width * half])


def flow(tilt, start, end, turn, tip, aim, width, stand=6.0, root=0.55, rows=9):
    """The points (x, y, h, half width) of one swept lock, root to tip. aim: the way its free tip
    heads, (his right, his front, up)."""
    pts = []
    for i in range(rows):
        s = i / (rows - 1)
        angle = start + (end - start) * s
        lift = stand * math.sin(math.pi * min(s * 1.15, 1.0)) - 5 * (1 - smoothstep(s, 0.0, 0.2))
        q, n = on_volume(tilt + turn * s, angle, lift)
        pts.append(q)
    return free_tip(np.array(pts), tip, aim, width, root)


def back_lock(x0, h0, x1, h1, tip, aim, width, stand=6.0, bow=0.0, rows=9):
    """A lock lying across the back of the volume in a line from (x0, h0) to (x1, h1) as seen from
    behind, bowed `bow` upward in its middle, then off in a free tip toward `aim`."""
    pts = []
    for i in range(rows):
        s = i / (rows - 1)
        x, h = x0 + (x1 - x0) * s, h0 + (h1 - h0) * s - bow * math.sin(math.pi * s)
        lo, hi = CENTER[1], CENTER[1] - 400
        for _ in range(24):
            y = (lo + hi) / 2
            lo, hi = (y, hi) if mass(np.array((x, y, h))) < 1 else (lo, y)
        q = np.array((x, lo, h))
        lift = stand * math.sin(math.pi * min(s * 1.15, 1.0)) - 5 * (1 - smoothstep(s, 0.0, 0.2))
        pts.append(q + mass_normal(q) * lift)
    return free_tip(np.array(pts), tip, aim, width, 0.35)


# Across the back as seen from behind: staggered rows of flame-shaped locks, each starting under the
# one before it, running down toward his left, its tip lifting off the volume. Rows from the crown
# down: the height it starts at, where its first lock starts across, tip length, tone. The last lock
# of each row reaches past the outline and flares up like the illustration's.
# From a crown on his right they fan out across the back: (x0, h0) start, (x1, h1) end on his left,
# tip length, tip aim, half width, stand, bow, tone.
FAN = (
    (60, 214, -96, 196, 150, (-0.6, -0.6, 1.2), 50, 8, 10, (0.34, 0.99)),
    (78, 236, -122, 252, 165, (-1, -0.6, 0.8), 56, 7, 18, (0.32, 0.99)),
    (84, 268, -126, 312, 160, (-1, -0.6, 0.4), 56, 6, 20, (0.28, 0.98)),
    (78, 304, -112, 366, 130, (-1, -0.6, 0.05), 50, 5, 16, (0.22, 0.93)),
    (62, 340, -76, 398, 80, (-1, -0.6, -0.2), 40, 4, 10, (0.14, 0.86)),
)


def back_rows():
    return list(FAN)


BACK = back_rows()

# tilt, start, end, turn, tip length, tip aim (right, front, up), half width, stand, tone (root, tip).
FLOW = (
    # The crest: up from the forehead, over the top, and off behind and up.
    (4, 8, 108, -8, 150, (-0.1, -1, 0.9), 44, 34, (0.36, 0.99)),
    (-26, 10, 114, -12, 160, (-0.4, -1, 0.7), 42, 26, (0.34, 0.99)),
    (32, 10, 108, -6, 120, (0.25, -1, 0.8), 38, 22, (0.36, 0.98)),
    # The tiers down his sides, each lapping over the one below, flying back.
    (-52, 14, 112, -10, 160, (-0.5, -1, 0.5), 42, 14, (0.30, 0.99)),
    (58, 14, 112, -8, 130, (0.45, -1, 0.5), 38, 12, (0.30, 0.97)),
    (-78, 22, 116, -8, 150, (-0.6, -1, 0.35), 40, 10, (0.26, 0.98)),
    (82, 22, 116, -6, 110, (0.55, -1, 0.3), 36, 9, (0.26, 0.93)),
    (-102, 40, 120, -4, 120, (-0.7, -1, 0.2), 36, 7, (0.22, 0.93)),
    # Round his right ear, curling down.
    (108, 46, 128, 10, 70, (0.5, -0.8, -0.5), 32, 6, (0.20, 0.83)),
)
# Two locks falling forward over his left temple, one over his right: (x, y, h, half width).
FORELOCKS = (
    (((-6, 60, 196, 12), (-34, 100, 216, 24), (-56, 122, 252, 24), (-68, 126, 292, 20), (-70, 122, 326, 14), (-62, 116, 350, 7), (-50, 112, 360, 1)), (0.40, 0.92)),
    (((-44, 48, 200, 10), (-74, 86, 228, 18), (-90, 104, 266, 16), (-96, 106, 302, 10), (-92, 100, 326, 1)), (0.34, 0.86)),
)


def build_hair(m):
    # The shorn sides and back: a shell just off the skull ending in a jagged hairline.
    # u around the head, h of the hairline there.
    line = ((0.0, 286), (1.6, 290), (2.6, 300), (3.05, 322), (3.32, 330), (3.45, 346), (3.60, 336), (3.84, 362), (3.90, 398), (4.06, 408), (4.16, 390), (4.4, 384), (5.0, 384),
            (5.2, 420), (5.42, 462), (5.58, 470), (5.86, 518), (6.12, 496), (6.4, 526), (6.7, 498), (7.0, 526))
    us = np.array(sorted(set([round(u, 3) for u, _ in line] + [1.0, 2.2, 2.85, 4.7])))
    controls = net()
    vs = np.linspace(0, 12.5, 60)
    columns = []
    for u in us:
        pts = np.array([skull(u, v, controls) for v in vs])
        low = float(np.interp(u, *zip(*line)))
        hs = np.linspace(222, low, 12)
        order = np.maximum.accumulate(pts[:, 2] + np.arange(len(pts)) * 1e-6)
        col = np.column_stack([np.interp(hs, order, pts[:, j]) for j in range(3)])
        col[:, 2] = hs
        away = unit(col - np.array((0, -5, 340))) * (1, 1, 0.3)
        # Fuller toward the back, where it carries the weight of the hair above it.
        # there it narrows in one straight slope to the neck.
        slope = np.clip((float(np.interp(u, (4.4, 5.0, 5.4, 6.0, 6.5, 7.0), (400, 405, 455, 525, 548, 552))) - hs) / 125, 0, 1) ** 0.62
        puff = 5 * np.minimum(1, (low - hs) / 12 + 0.3) + 40 * slope * smoothstep(hs, 335, 400) * smoothstep(-col[:, 1], 32, 90)
        columns.append(col + away * puff[:, None])
    columns = np.array(columns)
    full = np.concatenate([columns, columns[-2:0:-1] * (-1, 1, 1)])
    # Behind the ears it stands out sideways too, more on his left, as both drawings' outlines have it.
    wide = smoothstep(full[..., 2], 370, 425) * (1 - smoothstep(full[..., 2], 488, 545)) * smoothstep(-full[..., 1], 50, 95) * smoothstep(np.abs(full[..., 0]), 5, 60)
    full[..., 0] += np.where(full[..., 0] > 0, 4, -12) * wide
    full[..., 1] -= 14 * wide * (full[..., 0] < 0)
    # Low on the nape it is as wide as the neck, not a point.
    full[..., 0] *= 1 + 0.42 * smoothstep(full[..., 2], 430, 500) * smoothstep(-full[..., 1], 20, 60)
    # And fuller on his left down to the neck, the outline the game's camera sees.
    nape = smoothstep(full[..., 2], 415, 465) * (1 - smoothstep(full[..., 2], 515, 556)) * smoothstep(-full[..., 1], 15, 65) * smoothstep(-full[..., 0], 0, 40)
    full[..., 0] -= 8 * nape
    full[..., 1] -= 4 * nape
    v, f = loft(sheet(full.transpose(1, 0, 2)), False, False)
    aux = np.array([(r / 11, (c % 7) / 3.5 - 1, 0) for r in range(12) for c in range(len(full))])
    m.add(v, f, kit.UNDERCUT, UNDER, only("Head"), aux=aux, sharp=80)

    # The volume under the tufts: rays from its middle to its surface.
    c = np.array((0, -62, 320.0))
    rings = []
    for e in np.radians(np.linspace(-86, 86, 11)):
        ring = []
        for a in np.arange(14) / 14 * math.tau - math.pi / 2:
            d = np.array((math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)))
            lo, hi = 0.0, 400.0
            for _ in range(22):
                k = (lo + hi) / 2
                lo, hi = (k, hi) if mass(c + d * k) < 1 else (lo, k)
            ring.append(c + d * lo * 0.985)
        rings.append(ring)
    v, f = loft(sheet(rings))
    aux = np.array([(0.24, (i % 6) / 3 - 0.6, 90) for _ in rings for i in range(14)])
    low = smoothstep([p[2] for r in rings for p in r], 350, 410)[:, None]  # Dark like the undercut below.
    m.add(v, f, kit.HAIR, srgb("#5E240E") * (1 - low) + srgb(UNDER) * low, hair_weights, aux=aux, sharp=180)

    for tilt, start, end, turn, tip, aim, width, stand, tone in FLOW:
        lock(m, flow(tilt, start, end, turn, tip, aim, width, stand), tone, thick=0.5, count=20, tilt=18, paint_from=0.22)
    for x0, h0, x1, h1, tip, aim, width, stand, bow, tone in BACK:
        lock(m, back_lock(x0, h0, x1, h1, tip, aim, width, stand + 6, bow), tone, thick=0.36, count=20, tilt=22, paint_from=0.12)
    for points, tone in FORELOCKS:
        lock(m, points, tone, thick=0.75, count=20, tilt=0, paint_from=0.2)
    for name, (lift, thick, rows) in BANDS.items():
        band(m, rows, TONE[name], thick, lift, s0=False, sink=name == "B2")
    for name, (thick, out, face, points) in TUFTS.items():
        lock(m, points, TONE.get(name, (0.03, 1.0)), out=out, face=face, tilt=-28 if name == "T1" else 0 if out else 9, thick=thick, count=10 if name in ("R9", "R8", "b0") else 15)


def build(m):
    face = build_face(m)
    build_features(m, face)
    build_ears(m)
    build_hair(m)
