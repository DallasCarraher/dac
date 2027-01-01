"""tufts.py: the drawn tufts laid on one closed mass. Writes headhair.py's table and an overlay.

A traced point is a pixel (1080 x 920) of the illustration's front (F) or rear (B) head. It lands
where that sight line first meets the mass; past the outline, at its closest place to the mass, moved
a little backward. So every tuft hugs the mass until its tip leaves the drawn outline."""
import colorsys
import numpy as np
from PIL import Image, ImageDraw
import trace as t

U = 0.532  # Sheet units per pixel at the head's distance.
# The mass: middle and radii. Also written to headhair.py, which builds the solid from it.
MASS = (((0, -48, 288), (118, 150, 116)), ((-2, -92, 284), (125, 130, 116)), ((0, -78, 372), (92, 112, 72)))

def g(p):
    """Smooth union of the ellipsoids: below 1 inside."""
    p = np.asarray(p, float)
    d = np.array([np.sqrt((((p - np.array(c)) / np.array(r)) ** 2).sum(-1)) for c, r in MASS])
    return -np.log(np.exp(-14 * d).sum(0)) / 14
def normal(p):
    e = np.eye(3) * 0.5
    n = np.array([g(p + v) - g(p - v) for v in e])
    return n / np.linalg.norm(n)
def land(view, px, py, back=0.3):
    e, d = t.ray(view, px / 1.08, py / 1.08)
    q = np.array([t.to_sheet(e + d * k) for k in np.linspace(0.62, 1.4, 1600)]); v = g(q)
    hit = np.nonzero(v < 1)[0]
    if len(hit): return q[hit[0]]
    i = v.argmin(); out = (v[i] - 1) * 135
    way = np.diff(q[i:i + 2], axis=0)[0]; way /= np.linalg.norm(way)
    if way[1] > 0: way = -way
    return q[i] + way * out * back

# With a fifth number, x to his right, a pixel's point is there instead of on the mass.
# name: (lift above the mass, thickness, points). Points: (view, px, py, half width), or
# ("S", x, y, h, half) put on the mass, or ("X", ...) left where given.
F = lambda *r: [("F",) + p for p in r]
B = lambda *r: [("B",) + p for p in r]
S = lambda *r: [("S",) + p for p in r]
X = lambda *r: [("X",) + p for p in r]
TUFTS = {
}
FACE = {}  # Which way a free end looks, when not as it left the mass.
# The swept hair. Each tuft is given by its two edges, traced from the drawings as an S: out of the parting, over
# a crest, down a dip and up into the tip. Both edges end in the tip. A place is one of
#   ("S", x, y, h)        put on the mass
#   ("X", x, y, h)        left where given
#   ("F" or "B", px, py)  the pixel of that view, where its sight line meets the mass
#   ("F" or "B", px, py, y)  the same at a given y, for what stands free of the mass
def E(view, *r): return [(view,) + p for p in r]
PART = (14, 104, 268)
# name: (lift, thickness, height of the crest, upper edge, lower edge)
WEDGES = {
 # The three dark ones behind his right ear, pointing down and back.
 "D3": (0, .6, 0, E("X", (76,-62,446), (89,-112,452), (85,-160,466), (68,-200,484)), E("X", (74,-62,458), (81,-112,483), (79,-160,491), (68,-200,484))),
 "D4": (0, .6, 0, E("X", (54,-46,490), (62,-90,494), (60,-122,504), (48,-146,516)), E("X", (52,-46,512), (58,-90,521), (58,-122,522), (48,-146,516))),
 "D2": (0, .65, 0, E("X", (96,-60,330), (111,-118,358), (113,-170,390), (100,-222,426)), E("X", (94,-60,366), (106,-118,406), (106,-170,432), (100,-222,426))),
 "D1": (6, .8, 5, E("S", (76,68,290), (112,10,300), (124,-50,304), (124,-110,316)) + E("X", (124,-170,334), (122,-238,358)), E("S", (76,68,291), (104,8,330), (114,-60,352), (114,-110,366)) + E("X", (118,-170,378), (122,-238,358))),
 # His left side: one broad tuft.
 "L1": (3, .95, 14, E("S", (-10,100,262), (-86,40,238), (-119,-40,232), (-120,-130,258)) + E("B", (215,400,-198), (130,440,-219), (95,490,-231), (83,542,-238)), E("S", (-30,96,284), (-102,30,326), (-114,-50,358), (-104,-126,392)) + E("B", (240,532,-194), (160,515,-214), (110,525,-229), (83,542,-238))),
 # Out from under the band above it on his right, for the outline from in front.
 "FF": (13, .85, 9, E("S", (30,98,262), (84,40,240), (110,-20,240), (120,-80,246)) + E("X", (130,-150,262), (135,-205,272), (140,-252,274)), E("S", (44,94,276), (98,30,274), (116,-24,286), (122,-80,304)) + E("X", (130,-150,308), (135,-205,300), (140,-252,274))),
 # The bands, from the lowest: over his right side and across the back to his left.
 "B4": (3, .95, 5, E("S", (50,88,276)) + E("B", (868,378), (780,366), (690,384), (600,430), (525,498), (450,556,-212), (363,581,-238)), E("S", (58,84,288)) + E("B", (872,430), (815,462), (740,512), (655,566), (565,606), (460,614,-214), (363,581,-238))),
 "B2": (4, .95, 8, E("S", (0,40,190)) + E("B", (690,186), (600,172), (520,186), (420,222), (330,262), (230,266,-194), (150,305,-214), (98,360,-230), (78,423,-238)), E("S", (34,34,200)) + E("B", (720,262), (650,262), (560,286), (470,346), (390,404), (310,420), (215,400,-200), (140,394,-220), (100,404,-232), (78,423,-238))),
 "B3": (7, 1.0, 9, E("S", (18,101,262)) + E("B", (856,298), (768,226), (650,226), (540,276), (440,346), (350,420), (250,466,-214), (168,463,-238)), E("S", (46,92,276)) + E("B", (870,394), (785,374), (685,390), (595,438), (512,496), (420,530), (320,532), (232,508,-216), (168,463,-238))),
 "BW": (5, .95, 4, E("S", (-10,100,262), (-66,40,216), (-104,-40,224), (-114,-110,240)) + E("B", (430,146,-160), (330,170,-194), (250,182,-222), (198,143,-240)), E("S", (6,102,258)) + E("B", (835,290), (750,205), (640,172), (540,182), (440,216), (350,256,-186), (262,262,-210), (213,216,-228), (198,143,-240))),
 "FW": (9, .85, 9, E("S", (8,102,258), (30,46,196), (46,-30,174), (66,-90,176)) + E("X", (90,-150,190), (102,-198,200), (109,-244,199)), E("S", (22,100,263), (70,42,240), (102,-34,238), (114,-90,240)) + E("X", (114,-150,236), (110,-198,226), (109,-244,199))),
 "T1": (13, .9, 5, E("S", (-2,102,258), (-24,50,196), (-30,-30,168)) + E("X", (-30,-100,161), (-30,-160,158), (-24,-208,163), (-14,-256,174)), E("S", (12,102,258), (34,48,200), (46,-30,174)) + E("X", (42,-100,177), (26,-160,182), (6,-208,182), (-14,-256,174))),
}
# The front, free of the mass: pixels of the front view at a given x to his right, and which way its face looks.
FRINGE = {
 "C1": (.8, (-.35,.75,.55), ((838,345,24,-4),(846,262,48,-36),(836,192,50,-46),(778,138,30,-42),(692,107,1,-34))),
 "b3": (.6, (.25,.95,.1), ((868,365,30,-48),(925,410,46,-84),(944,480,38,-104),(932,545,19,-108),(907,592,1,-100))),
 "b2": (.7, (.1,.9,.4), ((826,380,14,0),(870,318,40,-36),(938,318,50,-84),(984,385,47,-118),(992,455,27,-130),(971,522,1,-128))),
 "b1": (.7, (.5,.8,.35), ((834,372,12,2),(808,308,28,14),(752,298,40,40),(716,350,43,62),(716,425,31,70),(752,510,1,66))),
}

C = np.array((0, -62, 320.0))
def snap(q):
    for _ in range(12): q = C + (q - C) * (1 + (1 / g(q) - 1) * .8)
    return q
def rows(name):
    if name in FRINGE:
        th, away, ps = FRINGE[name]
        return away, th, [(t.at_x("F", px / 1.08, py / 1.08, x), w * U) for px, py, w, x in ps]
    lift, th, ps = TUFTS[name]; out = []
    for p in ps:
        if p[0] in "SX":
            q = np.array(p[1:4], float); w = float(p[4])
            if p[0] == "S": q = snap(q); q = q + normal(q) * lift
        elif len(p) == 5: q = t.at_x(p[0], p[1] / 1.08, p[2] / 1.08, p[4]); w = p[3] * U
        else: q = land(*p[:3]); q = q + normal(q) * lift; w = p[3] * U
        out.append((q, w))
    return None, th, flow(out)
def flow(row):
    """Smooths the path where it leaves the mass. The tip stays."""
    q = spline(np.array([list(p) + [w] for p, w in row]), 160)
    u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q[:, :3], axis=0), axis=1))]); e = np.linspace(0, 1, 121)
    q = np.column_stack([np.interp(e, u / u[-1], q[:, j]) for j in range(4)])
    pad = np.vstack([2 * q[0] - q[40:0:-1], q, 2 * q[-1] - q[-2:-42:-1]])
    k = np.exp(-0.5 * (np.arange(-36, 37) / 11) ** 2); k /= k.sum()
    soft = np.column_stack([np.convolve(pad[:, j], k, "same") for j in range(4)])[40:-40]
    keep = np.clip((e - .86) / .12, 0, 1)[:, None]; q = soft * (1 - keep) + q * keep
    return [(q[int(i)][:3], q[int(i)][3]) for i in np.round(np.array((0, .1, .22, .34, .46, .58, .70, .80, .89, .95, 1)) * 120)]
def spline(p, c):
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); n = len(p) - 3; o = []
    for i in range(c + 1):
        u = min(i / c * n, n - 1e-6); k, s = int(u), u - int(u); a, b, d, e = p[k:k + 4]
        o.append(.5 * (2 * b + (d - a) * s + (2 * a - 5 * b + 4 * d - e) * s * s + (3 * b - a - 3 * d + e) * s ** 3))
    return np.array(o)
def edge(px, n):
    q = spline(np.array(px, float), 120); u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]) / 1.0
    e = np.linspace(0, u[-1], n); return np.column_stack([np.interp(e, u, q[:, j]) for j in (0, 1)])
def smooth(q, w):
    pad = np.vstack([2 * q[0] - q[30:0:-1], q, 2 * q[-1] - q[-2:-32:-1]]); k = np.exp(-0.5 * (np.arange(-24, 25) / w) ** 2); k /= k.sum()
    return np.column_stack([np.convolve(pad[:, j], k, "same") for j in range(3)])[30:-30]
def place(p):
    v, r = p[0], p[1:]
    if v == "S": return snap(np.array(r, float))
    if v == "X": return np.array(r, float)
    if len(r) == 2: return land(v, *r)
    e, d = t.ray(v, r[0] / 1.08, r[1] / 1.08)
    return t.to_sheet(e + d * ((r[2] * .001 - .002) - e[1]) / d[1])
def even(q, n):
    u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]); k = np.linspace(0, 1, n) * u[-1]
    return np.column_stack([np.interp(k, u, q[:, j]) for j in range(3)])
def band(name):
    """Both edges of a tuft as rows of places, from the parting to the tip."""
    lift, th, crest, up, low = WEDGES[name]; out = []
    for px in (up, low):
        q = even(spline(np.array([place(p) for p in px]), 160), 121); tip = q[-1].copy()
        q = smooth(q, 4)
        for i in range(121):
            if g(q[i]) < 1: q[i] = snap(q[i])
        q = smooth(q, 3); s = np.linspace(0, 1, 121)
        # The wave: up out of the parting to a crest, down again before the free part.
        wave = crest * np.sin(np.clip(s / .72, 0, 1) * np.pi) ** 1.3
        q = np.array([a + normal(a) * k for a, k in zip(q, wave)]); q = smooth(q, 5); q[-1] = tip; out.append(q)
    n = (8 if name == "D4" else 14) if name[0] == "D" else 22; k = np.round(np.linspace(0, 120, n + 1)).astype(int)
    return lift, th, [x[k] for x in out]
ALL = {n: rows(n) for n in list(TUFTS) + list(FRINGE)}
if __name__ == "__main__":
    out = []
    for view in "FB":
        im = Image.open("/tmp/swarm_opus/ref/head%s.png" % view).convert("RGB"); d = ImageDraw.Draw(im)
        th, ph = np.meshgrid(np.linspace(0, np.pi, 50), np.linspace(0, 2 * np.pi, 80))
        for c, r in MASS:
            q = np.array(c) + np.array(r) * np.stack([np.sin(th) * np.cos(ph), np.sin(th) * np.sin(ph), np.cos(th)], -1)
            for a in q.reshape(-1, 3): d.point(tuple(1.08 * v for v in t.see(view, a)), fill="cyan")
        for i, (n, (_, _, r)) in enumerate(ALL.items()):
            q = spline(np.array([list(p) + [w] for p, w in r]), 24)
            s = 1.08 * np.array([t.see(view, a[:3]) for a in q]); e = np.gradient(s, axis=0); e = e / np.maximum(np.linalg.norm(e, axis=1), 1e-6)[:, None]
            o = np.column_stack([-e[:, 1], e[:, 0]]) * q[:, 3:4] / U
            c = tuple(int(255 * v) for v in colorsys.hsv_to_rgb(i * .37 % 1, 1, 1))
            d.line([tuple(a) for a in np.vstack([s + o, (s - o)[::-1]])], fill=c, width=2); d.text(tuple(s[14]), n, fill="white", stroke_width=2, stroke_fill="black")
        for i, n in enumerate(WEDGES):
            for q in band(n)[2]: d.line([tuple(1.08 * v for v in t.see(view, a)) for a in q], fill=tuple(int(255 * v) for v in colorsys.hsv_to_rgb(i * .37 % 1, 1, 1)), width=3)
        out.append(np.array(im))
    Image.fromarray(np.hstack(out)).save("/tmp/swarm_opus/shots/tr.jpg")
    P = "ranger_source/headhair.py"; code = open(P).read()
    a, b = code.index("# <tufts>"), code.index("# </tufts>")
    text = "# <tufts>\nMASS = %r\nTUFTS = {\n" % (MASS,)
    for n, (away, th, r) in ALL.items():
        text += '    "%s": (%.2f, %r, %r, (%s)),\n' % (n, th, away, FACE.get(n), ", ".join("(%d, %d, %d, %d)" % (*p.round(), max(1, round(w))) for p, w in r))
    print(*[(n, *[tuple(int(1.08 * v) for v in t.see(w, band(n)[2][0][-1])) for w in "FB"]) for n in WEDGES])
    text += "}\nBANDS = {\n"
    for n in WEDGES:
        lift, th, (u, l) = band(n)
        text += '    "%s": (%d, %.2f, (%s)),\n' % (n, lift, th, ", ".join("(%d, %d, %d, %d, %d, %d)" % (*p.round(), *q.round()) for p, q in zip(u, l)))
    open(P, "w").write(code[:a] + text + "}\n" + code[b:])
