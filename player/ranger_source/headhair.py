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


def features(p):
    """Cuts the planes of the face into the smooth head: a brow ridge over the sockets, a wedge of a
    nose, cheekbones with a hollow under them, lips and chin."""
    x, y, h = p
    ax = abs(x)
    front = float(smoothstep(y, 30, 55))
    bell = lambda a, wide: math.exp(-(a / wide) ** 2)
    # The brow ridge follows the brows, and the sockets lie back under it.
    y += 4.5 * front * bell(h - (376 - 0.52 * (ax - 14)), 9) * float(smoothstep(ax, 2, 14)) * (1 - float(smoothstep(ax, 72, 92)))
    y += 2.0 * front * bell(ax, 14) * bell(h - 368, 9)
    # (flat-bottomed, so the thin eye patches lie flat on each other)
    y -= 5.0 * front * math.exp(-((ax - 45) / 36) ** 4 - ((h - 395) / 28) ** 4)
    if y > 40:
        top, foot, out = (float(v) for v in kit.table(NOSE, h))
        y += out * float(np.clip((foot - ax) / (foot - top), 0, 1))
    # The cheekbone runs down and forward from the ear; below it the cheek is hollow.
    bone = 442 - 0.30 * (ax - 36)
    side = float(smoothstep(ax, 30, 52)) * float(smoothstep(y, -10, 20))
    push = side * (2.6 * bell(h - bone + 6, 30) - 1.0 * bell(h - bone - 42, 30))
    x += math.copysign(push * 0.75, x) if x else 0
    y += push * 0.66
    # Lips, the dent under them, and a square chin.
    y += 3.5 * front * bell(ax, 26) * bell(h - 480, 8)
    y -= 4.0 * front * bell(ax, 22) * bell(h - 499, 7)
    y += 5.5 * front * math.exp(-(ax / 19) ** 4) * bell(h - 530, 13)
    # A shorter, younger lower face than the sheet's, as in the style illustration.
    x *= 1 + 0.045 * float(smoothstep(h, 340, 470)) - 0.105 * float(smoothstep(h, 440, 552))
    return (x, y, h - 0.20 * max(h - 470, 0))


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
    head = m.add(*loft(sheet(rows)), kit.SKIN, srgb(SKIN) * (1 - scalp) + srgb(UNDER) * scalp, only("Head"), sharp=48)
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
MASS = (((0, -48, 288), (118, 150, 116)), ((-2, -92, 284), (125, 130, 116)), ((0, -78, 372), (92, 112, 72)))
TUFTS = {
    "C1": (0.80, (-0.35, 0.75, 0.55), None, ((-4, 128, 290, 13), (-36, 105, 251, 26), (-46, 89, 217, 27), (-42, 53, 189, 16), (-34, -2, 172, 1))),
    "b3": (0.60, (0.25, 0.95, 0.1), None, ((-48, 109, 304, 16), (-84, 116, 329, 24), (-104, 112, 367, 20), (-108, 101, 403, 10), (-100, 90, 428, 1))),
    "b2": (0.70, (0.1, 0.9, 0.4), None, ((0, 123, 308, 7), (-36, 121, 279, 21), (-84, 124, 281, 27), (-118, 127, 318, 25), (-130, 123, 355, 14), (-128, 111, 392, 1))),
    "b1": (0.70, (0.5, 0.8, 0.35), None, ((2, 130, 303, 6), (14, 124, 272, 15), (40, 112, 266, 21), (62, 109, 290, 23), (70, 116, 325, 16), (66, 136, 364, 1))),
}
BANDS = {
    "D3": (0, 0.60, ((76, -62, 446, 74, -62, 458), (79, -73, 447, 76, -72, 463), (82, -82, 448, 77, -80, 468), (85, -93, 449, 78, -90, 473), (87, -103, 451, 80, -99, 477), (89, -113, 452, 81, -109, 482), (89, -123, 455, 81, -118, 485), (89, -134, 458, 81, -129, 487), (88, -145, 461, 81, -140, 489), (86, -154, 464, 80, -149, 490), (84, -164, 468, 79, -160, 491), (80, -173, 471, 77, -170, 490), (76, -182, 476, 74, -180, 488), (72, -191, 480, 71, -190, 486), (68, -200, 484, 68, -200, 484))),
    "D4": (0, 0.60, ((54, -46, 490, 52, -46, 512), (57, -59, 491, 54, -59, 515), (59, -72, 492, 56, -71, 518), (61, -86, 493, 57, -84, 520), (62, -99, 496, 58, -97, 522), (62, -112, 500, 59, -110, 522), (59, -124, 505, 57, -123, 522), (54, -135, 510, 53, -135, 519), (48, -146, 516, 48, -146, 516))),
    "D2": (0, 0.65, ((115, -60, 332, 97, -60, 367), (113, -74, 338, 97, -71, 374), (110, -85, 343, 99, -81, 381), (108, -97, 348, 101, -92, 389), (109, -108, 353, 103, -102, 395), (111, -120, 359, 105, -113, 403), (113, -131, 366, 106, -123, 409), (113, -144, 373, 107, -135, 416), (114, -156, 381, 107, -147, 423), (113, -166, 388, 107, -158, 428), (111, -178, 396, 106, -171, 431), (109, -189, 403, 105, -183, 432), (106, -200, 411, 103, -197, 431), (103, -211, 418, 102, -209, 428), (100, -222, 426, 100, -222, 426))),
    "D1": (6, 0.80, ((76, 67, 290, 76, 67, 291), (90, 49, 294, 88, 51, 304), (102, 31, 297, 97, 34, 316), (113, 8, 300, 104, 11, 329), (120, -13, 302, 108, -9, 338), (125, -37, 304, 110, -34, 345), (127, -59, 307, 110, -56, 351), (126, -83, 311, 107, -80, 357), (123, -107, 317, 104, -104, 362), (122, -128, 322, 106, -125, 368), (123, -151, 328, 112, -148, 373), (124, -172, 335, 117, -169, 376), (124, -195, 343, 120, -193, 373), (123, -215, 350, 121, -214, 366), (122, -238, 358, 122, -238, 358))),
    "L1": (3, 0.95, ((-10, 98, 263, -30, 97, 284), (-28, 91, 255, -45, 91, 290), (-50, 79, 247, -62, 81, 299), (-67, 66, 242, -76, 70, 307), (-85, 47, 237, -91, 54, 317), (-98, 28, 234, -101, 38, 325), (-110, 5, 231, -109, 18, 335), (-118, -15, 231, -113, 0, 343), (-124, -41, 231, -115, -21, 351), (-128, -63, 233, -115, -38, 358), (-130, -89, 238, -112, -60, 365), (-130, -109, 246, -108, -77, 371), (-130, -127, 258, -104, -95, 376), (-131, -145, 275, -99, -114, 383), (-134, -158, 291, -98, -130, 388), (-138, -171, 311, -101, -148, 396), (-144, -181, 328, -106, -163, 402), (-152, -193, 347, -116, -180, 408), (-162, -203, 363, -127, -193, 413), (-173, -214, 381, -142, -206, 417), (-180, -223, 397, -156, -216, 421), (-183, -231, 418, -171, -228, 429), (-181, -238, 437, -181, -238, 437))),
    "FF": (13, 0.85, ((29, 94, 264, 43, 91, 277), (42, 87, 257, 56, 83, 275), (56, 76, 250, 72, 71, 273), (68, 65, 245, 84, 60, 272), (81, 51, 240, 97, 45, 272), (91, 37, 238, 106, 31, 274), (101, 20, 236, 116, 13, 277), (107, 5, 236, 121, -2, 280), (114, -13, 237, 126, -20, 285), (118, -29, 238, 129, -35, 290), (121, -48, 240, 131, -54, 296), (123, -64, 243, 131, -70, 301), (125, -80, 245, 130, -85, 304), (126, -99, 250, 130, -105, 307), (127, -115, 253, 130, -120, 308), (128, -133, 258, 130, -139, 308), (130, -149, 261, 131, -155, 307), (132, -167, 265, 132, -174, 305), (133, -183, 268, 134, -189, 302), (135, -201, 271, 135, -207, 297), (136, -217, 272, 137, -222, 291), (138, -236, 273, 139, -238, 282), (140, -252, 274, 140, -252, 274))),
    "B4": (3, 0.95, ((50, 87, 276, 58, 83, 288), (63, 76, 272, 70, 72, 287), (79, 60, 268, 85, 56, 286), (91, 44, 266, 96, 41, 286), (104, 21, 264, 108, 20, 286), (113, 0, 264, 115, 1, 288), (120, -25, 264, 122, -21, 290), (125, -45, 265, 126, -40, 293), (128, -69, 265, 128, -61, 299), (128, -89, 266, 128, -78, 306), (125, -113, 267, 124, -96, 317), (119, -132, 269, 117, -109, 328), (112, -150, 274, 109, -119, 340), (101, -168, 283, 97, -130, 356), (90, -180, 293, 86, -138, 368), (75, -190, 307, 72, -148, 383), (63, -194, 321, 61, -156, 393), (48, -196, 339, 49, -170, 402), (36, -198, 354, 41, -184, 407), (24, -204, 372, 30, -202, 410), (13, -213, 385, 20, -215, 411), (0, -226, 399, 3, -229, 410), (-12, -238, 409, -12, -238, 409))),
    "B2": (4, 0.95, ((0, 38, 193, 35, 36, 198), (8, 18, 184, 45, 16, 193), (19, -8, 176, 57, -11, 188), (29, -33, 171, 67, -36, 187), (40, -65, 169, 78, -69, 189), (48, -92, 171, 86, -97, 194), (55, -123, 177, 90, -128, 204), (56, -145, 184, 90, -150, 214), (49, -167, 192, 84, -173, 225), (35, -181, 197, 73, -190, 234), (13, -194, 205, 54, -206, 247), (-8, -201, 215, 37, -216, 260), (-29, -205, 227, 19, -222, 276), (-55, -203, 243, -2, -222, 296), (-76, -199, 255, -21, -217, 312), (-101, -194, 268, -45, -208, 327), (-123, -192, 277, -66, -201, 338), (-149, -195, 288, -93, -197, 347), (-168, -200, 298, -116, -197, 352), (-186, -211, 316, -143, -203, 356), (-196, -220, 334, -164, -212, 361), (-201, -230, 360, -186, -225, 371), (-202, -238, 382, -202, -238, 382))),
    "B3": (7, 1.00, ((18, 97, 263, 45, 90, 277), (36, 85, 253, 63, 76, 273), (58, 65, 241, 83, 55, 270), (76, 42, 234, 99, 33, 269), (95, 9, 228, 114, 3, 270), (106, -19, 226, 123, -22, 271), (113, -53, 224, 130, -53, 272), (114, -78, 220, 132, -78, 272), (107, -107, 213, 130, -108, 272), (95, -131, 209, 124, -133, 274), (79, -158, 210, 112, -159, 282), (64, -180, 218, 98, -177, 292), (49, -198, 231, 83, -189, 306), (29, -213, 251, 62, -196, 326), (12, -219, 270, 43, -197, 342), (-11, -219, 291, 20, -195, 360), (-30, -213, 307, -1, -192, 373), (-54, -201, 324, -27, -190, 385), (-71, -192, 338, -50, -192, 393), (-90, -192, 354, -76, -199, 398), (-105, -202, 367, -98, -209, 398), (-123, -221, 379, -121, -224, 393), (-140, -238, 386, -140, -238, 386))),
    "BW": (5, 0.95, ((-10, 98, 263, 6, 97, 260), (-22, 90, 251, 22, 88, 249), (-36, 78, 238, 44, 71, 237), (-47, 66, 229, 62, 50, 229), (-60, 49, 221, 82, 17, 223), (-70, 34, 217, 95, -12, 222), (-82, 15, 215, 106, -46, 222), (-91, -2, 216, 109, -72, 222), (-100, -22, 219, 107, -99, 219), (-107, -39, 222, 98, -117, 212), (-113, -60, 226, 80, -137, 203), (-116, -78, 230, 61, -153, 199), (-117, -95, 232, 42, -168, 199), (-113, -115, 231, 17, -185, 207), (-107, -130, 226, -4, -196, 217), (-100, -147, 220, -30, -201, 231), (-99, -161, 217, -52, -200, 243), (-104, -176, 220, -78, -197, 257), (-113, -188, 227, -99, -197, 266), (-126, -203, 235, -122, -204, 272), (-138, -215, 239, -139, -215, 268), (-153, -229, 238, -155, -229, 253), (-165, -240, 234, -165, -240, 234))),
    "FW": (9, 0.85, ((8, 97, 260, 21, 96, 264), (12, 91, 246, 34, 90, 256), (18, 81, 229, 48, 80, 248), (22, 71, 217, 60, 70, 241), (27, 56, 203, 73, 56, 235), (31, 43, 194, 83, 43, 232), (36, 25, 185, 93, 26, 229), (39, 10, 179, 101, 11, 228), (44, -9, 174, 108, -8, 228), (47, -25, 172, 112, -24, 229), (52, -44, 171, 116, -43, 231), (57, -60, 173, 118, -60, 233), (62, -76, 175, 119, -76, 235), (68, -94, 179, 119, -95, 236), (73, -109, 182, 118, -112, 237), (80, -127, 186, 116, -131, 237), (86, -141, 189, 114, -147, 236), (92, -159, 192, 113, -165, 233), (96, -175, 195, 112, -181, 230), (101, -193, 198, 110, -199, 223), (104, -209, 199, 110, -214, 217), (107, -228, 199, 109, -230, 207), (109, -244, 199, 109, -244, 199))),
    "T1": (13, 0.90, ((-2, 97, 260, 12, 97, 260), (-7, 91, 246, 17, 89, 246), (-12, 80, 229, 23, 79, 230), (-17, 70, 217, 27, 68, 218), (-21, 55, 204, 32, 52, 205), (-24, 42, 195, 36, 38, 197), (-27, 24, 185, 40, 21, 188), (-28, 9, 179, 42, 5, 182), (-29, -10, 173, 45, -15, 177), (-30, -27, 169, 46, -31, 174), (-30, -46, 166, 46, -51, 172), (-30, -63, 163, 46, -68, 171), (-31, -79, 161, 45, -85, 171), (-30, -99, 159, 42, -105, 173), (-30, -115, 159, 38, -121, 175), (-30, -135, 158, 32, -140, 179), (-30, -151, 158, 27, -156, 181), (-28, -170, 159, 20, -174, 182), (-27, -186, 161, 14, -189, 182), (-24, -206, 163, 6, -208, 181), (-21, -222, 166, 0, -223, 179), (-17, -240, 170, -8, -241, 177), (-14, -256, 174, -14, -256, 174))),
}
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


def lock(m, points, tone=(0.0, 1.0), thick=1.0, count=16, tilt=10.0, out=None, face=None):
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
        rings.append(world[i] + np.outer(across * w, side[i]) + np.outer(high * w * thick, up[i]))
        c = tone[0] + (tone[1] - tone[0]) * ripe(s)
        col = np.array([np.interp(c, (0.0, 0.18, 0.46, 0.74, 0.97), [q[j] for q in TONES]) for j in range(3)])
        for x in ACROSS:
            aux.append((s, x, NUMBER[0]))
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
        puff = 5 * np.minimum(1, (low - hs) / 12 + 0.3) + 98 * slope * smoothstep(hs, 335, 400) * smoothstep(-col[:, 1], 32, 90)
        columns.append(col + away * puff[:, None])
    columns = np.array(columns)
    full = np.concatenate([columns, columns[-2:0:-1] * (-1, 1, 1)])
    # Behind the ears it stands out sideways too, more on his left, as both drawings' outlines have it.
    wide = smoothstep(full[..., 2], 370, 425) * (1 - smoothstep(full[..., 2], 488, 545)) * smoothstep(-full[..., 1], 50, 95) * smoothstep(np.abs(full[..., 0]), 5, 60)
    full[..., 0] += np.where(full[..., 0] > 0, 6, -42) * wide
    full[..., 1] -= 14 * wide * (full[..., 0] < 0)
    # Low on the nape it is as wide as the neck, not a point.
    full[..., 0] *= 1 + 0.42 * smoothstep(full[..., 2], 430, 500) * smoothstep(-full[..., 1], 20, 60)
    # And fuller on his left down to the neck, the outline the game's camera sees.
    nape = smoothstep(full[..., 2], 415, 465) * (1 - smoothstep(full[..., 2], 515, 556)) * smoothstep(-full[..., 1], 15, 65) * smoothstep(-full[..., 0], 0, 40)
    full[..., 0] -= 32 * nape
    full[..., 1] -= 14 * nape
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

    for name, (lift, thick, rows) in BANDS.items():
        band(m, rows, TONE[name], thick, lift, s0=False, sink=name == "B2")
    for name, (thick, out, face, points) in TUFTS.items():
        lock(m, points, TONE.get(name, (0.03, 1.0)), out=out, face=face, tilt=-28 if name == "T1" else 0 if out else 9, thick=thick, count=10 if name in ("R9", "R8", "b0") else 15)


def build(m):
    face = build_face(m)
    build_features(m, face)
    build_ears(m)
    build_hair(m)
