"""Paints the generated head by projecting the orthographic head turnaround views onto it.

Adapted from wip/player_routes/r1_generated/project_texture.py (route 1) for one head:

    .work/venv/bin/python project_head.py work/head.ply work/tex --register work/bust_full.ply \
        --front gen/views_head/front.png --right gen/views_head/right.png --back gen/views_head/back.png --head 0 --no-warp \
        --sharp 12 --face-from 0.03 --weak 0.02   (as build.sh runs it)

Before projecting, the sheet's guide lines are painted out (remove_guides), and in the side view
the eye and brow become plain skin and the drawn ear is moved onto the generated one (EAR_WARP).
The views are registered on the whole bust (whose outline, collar included, is the views'), then
projected onto the cut head, which lies in the same place. Writes OUT/textured.obj (the head's
vertices with a UV map) and OUT/albedo.png.

Each texel takes a color from each view that sees it (a depth buffer per view decides that),
weighted by how squarely the surface faces the view. The side view loses its eye (remove_eyes)
and counts for little on the front of the face, so the front view owns the eyes and mouth. His
left side is the right view flipped. Texels no view sees take the average of the nearest seen ones.
"""

import argparse
import os

import cv2
import numpy as np
import trimesh
import xatlas
from numba import njit
from PIL import Image
from scipy.spatial import cKDTree

# Green irises (OpenCV HSV) in the side views.
EYE_HSV = ((30, 70, 60), (85, 255, 255))


@njit(cache=True)
def zbuffer(p2, depth, faces, w, h):
    """Nearest depth (largest value = closest to the camera) per pixel; -inf where empty."""
    zb = np.full((h, w), -np.inf)
    for f in range(faces.shape[0]):
        a, b, c = faces[f, 0], faces[f, 1], faces[f, 2]
        x0, y0, x1, y1, x2, y2 = p2[a, 0], p2[a, 1], p2[b, 0], p2[b, 1], p2[c, 0], p2[c, 1]
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(area) < 1e-12:
            continue
        lo_x = max(int(np.floor(min(x0, x1, x2))), 0)
        hi_x = min(int(np.ceil(max(x0, x1, x2))), w - 1)
        lo_y = max(int(np.floor(min(y0, y1, y2))), 0)
        hi_y = min(int(np.ceil(max(y0, y1, y2))), h - 1)
        for y in range(lo_y, hi_y + 1):
            for x in range(lo_x, hi_x + 1):
                px, py = x + 0.5, y + 0.5
                w0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / area
                w1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / area
                w2 = 1.0 - w0 - w1
                if w0 < -1e-6 or w1 < -1e-6 or w2 < -1e-6:
                    continue
                d = w0 * depth[a] + w1 * depth[b] + w2 * depth[c]
                if d > zb[y, x]:
                    zb[y, x] = d
    return zb


@njit(cache=True)
def uv_raster(uvp, uv_faces, attr, faces, w, h):
    """Interpolates per-vertex attributes over the UV layout. Returns (h, w, k) and a mask."""
    k = attr.shape[1]
    out = np.zeros((h, w, k))
    mask = np.zeros((h, w), np.bool_)
    for f in range(faces.shape[0]):
        ia, ib, ic = uv_faces[f, 0], uv_faces[f, 1], uv_faces[f, 2]
        x0, y0, x1, y1, x2, y2 = uvp[ia, 0], uvp[ia, 1], uvp[ib, 0], uvp[ib, 1], uvp[ic, 0], uvp[ic, 1]
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(area) < 1e-12:
            continue
        lo_x = max(int(np.floor(min(x0, x1, x2))), 0)
        hi_x = min(int(np.ceil(max(x0, x1, x2))), w - 1)
        lo_y = max(int(np.floor(min(y0, y1, y2))), 0)
        hi_y = min(int(np.ceil(max(y0, y1, y2))), h - 1)
        # A little slack so texels on shared edges are always covered.
        eps = 0.5 / max(abs(area), 1e-6) ** 0.5
        for y in range(lo_y, hi_y + 1):
            for x in range(lo_x, hi_x + 1):
                px, py = x + 0.5, y + 0.5
                w0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / area
                w1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / area
                w2 = 1.0 - w0 - w1
                if w0 < -eps or w1 < -eps or w2 < -eps:
                    continue
                if mask[y, x] and (w0 < 0 or w1 < 0 or w2 < 0):
                    continue
                w0, w1, w2 = max(w0, 0.0), max(w1, 0.0), max(w2, 0.0)
                s = w0 + w1 + w2
                for j in range(k):
                    out[y, x, j] = (w0 * attr[faces[f, 0], j] + w1 * attr[faces[f, 1], j] + w2 * attr[faces[f, 2], j]) / s
                mask[y, x] = True
    return out, mask


# Each view: the direction toward its camera, and the world axis that runs to image right.
VIEWS = {
    "front": (np.array([0, 1.0, 0]), np.array([-1.0, 0, 0])),
    "back": (np.array([0, -1.0, 0]), np.array([1.0, 0, 0])),
    "right": (np.array([1.0, 0, 0]), np.array([0, 1.0, 0])),
    "left": (np.array([-1.0, 0, 0]), np.array([0, -1.0, 0])),
}


def project(points, view, params):
    to_cam, right = VIEWS[view]
    s, tx, ty = params
    return np.column_stack([points @ right * s + tx, -points[:, 2] * s + ty]), points @ to_cam


def silhouette(verts, faces, view, params, w, h):
    p2, d = project(verts, view, params)
    return zbuffer(p2, d, faces, w, h)


def register(verts, faces, view, alpha, start=None, above=None, scale=None):
    """Scale and offset that put the mesh's silhouette from this view on the image's figure.

    With `start` (params) and `above` (a height in meters), refines only the part of the figure
    above that height, starting from `start`: the head gets its own fit. With `scale` (px/m),
    only the offset is searched."""
    h, w = alpha.shape
    fig = alpha > 128
    # The image rows that hold the head stay fixed during the search, so shrinking the mesh
    # cannot game the score by moving the window.
    keep = np.arange(h)[:, None] < (start[2] - above * start[0] if start is not None else h)

    def iou(p):
        m = np.isfinite(silhouette(verts, faces, view, p, w, h))
        m, f = m & keep, fig & keep
        return (m & f).sum() / (m | f).sum()

    if start is not None:
        top = verts[:, 2].max()
        pivot = (start[1], start[2] - (top + above) / 2 * start[0])
        return search(start, iou, w, h, ((0.01, 3.0), (0.004, 1.0), (0.0015, 0.4)), pivot, scale is not None)
    ys, xs = np.nonzero(fig)
    to_cam, right = VIEWS[view]
    u = verts @ right
    z = verts[:, 2]
    s = scale or (ys.max() - ys.min() + 1) / (z.max() - z.min())
    ty = ys.min() + z.max() * s
    tx = xs.mean() - u.mean() * s  # refined below; the mean is a fair start for a figure
    # Center the horizontal guess on matching silhouette centroids.
    sil = np.isfinite(silhouette(verts, faces, view, (s, tx, ty), w, h))
    tx += xs.mean() - np.nonzero(sil)[1].mean()

    return search((s, tx, ty), iou, w, h, ((0.03, 8.0), (0.01, 3.0), (0.004, 1.0), (0.0015, 0.4)), None, scale is not None)


def search(best, iou, w, h, steps, pivot=None, fixed=False):
    px, py = pivot or (w / 2, h / 2)
    if fixed:
        steps = [(0.0, dt) for _, dt in steps]
    score = iou(best)
    for ds, dt in steps:
        improved = True
        while improved:
            improved = False
            for step in ((ds, 0, 0), (-ds, 0, 0), (0, dt, 0), (0, -dt, 0), (0, 0, dt), (0, 0, -dt))[2 if fixed else 0:]:
                # Scale about a fixed pivot, so scale and offset do not fight.
                k = 1 + step[0]
                cand = (best[0] * k, px + (best[1] - px) * k + step[1], py + (best[2] - py) * k + step[2])
                sc = iou(cand)
                if sc > score + 1e-5:
                    best, score, improved = cand, sc, True
    return best, score


def spans(row):
    """Start and end (exclusive) of each run of True in a 1D mask."""
    d = np.diff(np.concatenate([[0], row.astype(np.int8), [0]]))
    return list(zip(np.nonzero(d == 1)[0], np.nonzero(d == -1)[0]))


def row_warp(mesh_mask, fig, max_shift=30, sigma=4.0):
    """Horizontal shift, per pixel of the mesh's silhouette, that lays it onto the figure.

    Row by row, each run of the mesh's silhouette (an arm, a leg, the torso) is stretched onto
    the figure's run that it overlaps, when both rows have the same runs. That fixes limbs the
    art draws thinner or a little to the side of the mesh's, which a single scale and offset
    cannot. Rows that do not pair up take the shift of their neighbours."""
    h, w = mesh_mask.shape
    dx = np.zeros((h, w), np.float32)
    ok = np.zeros((h, w), np.float32)
    xs = np.arange(w, dtype=np.float32)
    for y in range(h):
        ms, fs = spans(mesh_mask[y]), spans(fig[y])
        if not ms or len(ms) != len(fs):
            continue
        if any(abs((m0 + m1) - (f0 + f1)) / 2 > max_shift or abs((m1 - m0) - (f1 - f0)) > 2 * max_shift
               for (m0, m1), (f0, f1) in zip(ms, fs)):
            continue
        for (m0, m1), (f0, f1) in zip(ms, fs):
            seg = xs[m0:m1]
            dx[y, m0:m1] = f0 + (seg - m0) * (f1 - f0) / max(m1 - m0, 1) - seg
            ok[y, m0:m1] = 1
    # Fill unpaired rows from their neighbours and smooth away row-to-row jitter.
    k = int(sigma * 3) * 2 + 1
    num = cv2.GaussianBlur(dx * ok, (k, k), sigma)
    den = cv2.GaussianBlur(ok, (k, k), sigma)
    far = cv2.GaussianBlur(dx * ok, (0, 0), 25.0)
    far_den = cv2.GaussianBlur(ok, (0, 0), 25.0)
    smooth = np.where(den > 0.05, num / np.maximum(den, 1e-6), far / np.maximum(far_den, 1e-6))
    return np.where(far_den > 1e-3, smooth, 0.0).astype(np.float32)


def remove_eyes(rgba):
    """Paints the eye out of a side view. The front view owns the eyes: a generated face has no
    sockets to agree on, so the profile's eye lands beside the front's and he gets three."""
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV)
    lo, hi = EYE_HSV
    m = (cv2.inRange(hsv, np.array(lo), np.array(hi)) > 0) & (rgba[..., 3] > 128)
    m[int(rgba.shape[0] * 0.70):] = False  # only on the head, not the collar
    n, lab, stats, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8))
    keep = np.zeros_like(m)
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= 6:
            keep |= lab == i
    # Grow from the iris over the white and the lashes.
    keep = cv2.dilate(keep.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (27, 23)))
    out = rgba.copy()
    # The brow too, which the front view also owns. From the brow to under the eye, what is not
    # the orange of a lock of hair becomes plain skin, feathered into what is around it.
    ys, xs = np.nonzero(keep)
    if len(ys):
        box = np.zeros_like(m)
        box[max(ys.min() - 44, 0):ys.max() + 4, max(xs.min() - 48, 0):xs.max() + 12] = True
        dark = box & (hsv[..., 2] < 150)
        hair = (hsv[..., 1] > 170) & (hsv[..., 2] >= 150)
        fill = box & ~hair & (rgba[..., 3] > 128)
        skin = fill & (hsv[..., 1] > 60) & (hsv[..., 1] < 160) & (hsv[..., 2] > 180) & ~keep.astype(bool)
        color = np.median(rgba[..., :3][skin], axis=0)
        sure = cv2.dilate((dark | keep.astype(bool)).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
        soft = np.maximum(cv2.GaussianBlur(fill.astype(np.float32), (0, 0), 4.0), sure & fill)
        soft = soft[..., None] * (rgba[..., 3:] > 128)
        out[..., :3] = (rgba[..., :3] * (1 - soft) + color * soft).astype(np.uint8)
        print("side-view brow and eye painted over with skin", color)
        return out
    out[..., :3] = cv2.inpaint(np.ascontiguousarray(rgba[..., :3]), keep, 9, cv2.INPAINT_TELEA)
    print("eye pixels painted out of a side view:", int(keep.sum()))
    return out


# The generated ear sits further forward than the drawn one in the side view, so the drawing's
# ear lands on the hair behind it. Moves the drawing there by (dx, dy) pixels: fully within r0
# of the generated ear's middle (cx, cy), fading out by r1. Pixels of right.png.
EAR_WARP = (333, 293, 26, 5, 40, 80)


def warp_ear(rgba):
    cx, cy, dx, dy, r0, r1 = EAR_WARP
    h, w = rgba.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.hypot(xs - cx, ys - cy)
    t = np.clip((r1 - r) / (r1 - r0), 0, 1)
    t = t * t * (3 - 2 * t)
    return cv2.remap(rgba, xs - dx * t, ys - dy * t, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)


def remove_guides(images):
    """Paints out the sheet's thin horizontal guide lines (eye, nose, mouth, chin, neck), which
    run across all views at the same rows. A row is a guide where, in any view, a good part of the
    figure is darker than two pixels above and below it; the smile is too short to count."""
    darker = {}
    rows = set()
    for name, rgba in images.items():
        g = rgba[..., :3].astype(float).mean(-1)
        alpha = rgba[..., 3] > 128
        d = np.minimum(np.roll(g, 2, 0), np.roll(g, -2, 0)) - g
        darker[name] = d
        frac = ((d > 12) & alpha).sum(1) / np.maximum(alpha.sum(1), 1)
        rows |= set(np.nonzero(frac > 0.4)[0].tolist())
    out = {}
    for name, rgba in images.items():
        band = np.zeros(rgba.shape[0], bool)
        for r in rows:
            band[max(r - 1, 0):r + 2] = True
        m = (band[:, None] & (darker[name] > 5)).astype(np.uint8)
        m = cv2.dilate(m, np.ones((3, 1), np.uint8))
        o = rgba.copy()
        o[..., :3] = cv2.inpaint(np.ascontiguousarray(rgba[..., :3]), m, 3, cv2.INPAINT_TELEA)
        out[name] = o
    print("guide rows painted out:", sorted(rows))
    return out


def unwrap(verts, faces):
    atlas = xatlas.Atlas()
    atlas.add_mesh(verts.astype(np.float32), faces.astype(np.uint32))
    co = xatlas.ChartOptions()
    co.max_iterations = 2
    po = xatlas.PackOptions()
    po.resolution = SIZE
    po.padding = 6
    po.bilinear = True
    atlas.generate(co, po)
    vmap, ind, uvs = atlas[0]
    return vmap, ind, uvs


def write_obj(path, verts, faces, uvs, uv_faces):
    with open(path, "w") as f:
        f.write("o Body\n")
        f.write("".join(f"v {x:.6f} {y:.6f} {z:.6f}\n" for x, y, z in verts))
        f.write("".join(f"vt {u:.6f} {v:.6f}\n" for u, v in uvs))
        f.write("s 1\n")
        f.write("".join(f"f {a + 1}/{d + 1} {b + 1}/{e + 1} {c + 1}/{g + 1}\n"
                        for (a, b, c), (d, e, g) in zip(faces, uv_faces)))


def main():
    global SIZE
    ap = argparse.ArgumentParser()
    ap.add_argument("mesh")
    ap.add_argument("out")
    ap.add_argument("--front", required=True)
    ap.add_argument("--right", required=True)
    ap.add_argument("--back", required=True)
    ap.add_argument("--size", type=int, default=2048)
    ap.add_argument("--sharp", type=float, default=4.0)
    ap.add_argument("--head", type=float, default=0.40, help="meters below the top that get their own fit; 0 = none")
    ap.add_argument("--no-mirror", action="store_true")
    ap.add_argument("--no-warp", action="store_true", help="skip the per-row silhouette warp")
    ap.add_argument("--debug", action="store_true")
    ap.add_argument("--weak", type=float, default=0.15, help="total weight below which a texel leans toward its neighbours")
    ap.add_argument("--register", required=True, help="the whole bust, in the same place, to register the views on")
    ap.add_argument("--face-from", type=float, default=0.02, help="meters (y) ahead of which the side views count for little")
    a = ap.parse_args()
    SIZE = a.size
    os.makedirs(a.out, exist_ok=True)
    dbg = os.path.join(a.out, "debug")
    if a.debug:
        os.makedirs(dbg, exist_ok=True)

    # Registered on the whole bust, which matches the views' outlines (collar and all); painted
    # on the cut head, which shares its coordinates.
    whole = trimesh.load(a.register, process=False)
    verts = np.asarray(whole.vertices, np.float64)
    faces = np.asarray(whole.faces, np.int64)

    images = {k: np.array(Image.open(getattr(a, k)).convert("RGBA")) for k in ("front", "right", "back")}
    images = remove_guides(images)
    if a.debug:
        for k, im in images.items():
            Image.fromarray(im).save(os.path.join(dbg, f"clean_{k}.png"))
    images["right"] = warp_ear(remove_eyes(images["right"]))
    if not a.no_mirror:
        images["left"] = images["right"][:, ::-1].copy()

    regs, head_regs = {}, {}
    head_from = verts[:, 2].max() - a.head
    # The views are cut from one sheet, each cropped to the figure's height, so they share one
    # scale in pixels per figure height. The front fits the scale; the others only move.
    # (Fitting scale per view lets loose hair or boot outlines pull it a few percent off.)
    order = ["front"] + [v for v in images if v != "front"]
    for view in order:
        img = images[view]
        if view == "front":
            params, score = register(verts, faces, view, img[..., 3])
            head, hscore = register(verts, faces, view, img[..., 3], start=params, above=head_from) if a.head > 0 else (params, score)
        else:
            k = img.shape[0] / images["front"].shape[0]
            params, score = register(verts, faces, view, img[..., 3], scale=regs["front"][0] * k)
            hstart = (head_regs["front"][0] * k, params[1], params[2] + (head_regs["front"][2] - regs["front"][2]) * k)
            head, hscore = register(verts, faces, view, img[..., 3], start=hstart, above=head_from,
                                    scale=hstart[0]) if a.head > 0 else (params, score)
        regs[view], head_regs[view] = params, head
        print(f"{view}: scale {params[0]:.1f} px/m, offset ({params[1]:.1f}, {params[2]:.1f}), IoU {score:.3f}; "
              f"head scale {head[0]:.1f}, offset ({head[1]:.1f}, {head[2]:.1f}), IoU {hscore:.3f}")
        if a.debug:
            h, w = img.shape[:2]
            over = cv2.cvtColor(np.ascontiguousarray(img[..., :3]), cv2.COLOR_RGB2BGR)
            for p, color in ((params, (255, 0, 255)), (head, (0, 255, 255))):
                sil = np.isfinite(silhouette(verts, faces, view, p, w, h)).astype(np.uint8)
                cnts, _ = cv2.findContours(sil, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
                cv2.drawContours(over, cnts, -1, color, 1)
            cv2.imwrite(os.path.join(dbg, f"reg_{view}.png"), over)

    mesh = trimesh.load(a.mesh, process=False)
    verts = np.asarray(mesh.vertices, np.float64)
    faces = np.asarray(mesh.faces, np.int64)
    normals = np.asarray(mesh.vertex_normals, np.float64)
    vmap, uv_faces, uvs = unwrap(verts, faces)
    print("unwrapped:", len(uvs), "uv vertices")
    uvp = np.column_stack([uvs[:, 0] * SIZE, (1 - uvs[:, 1]) * SIZE])
    attr = np.concatenate([verts, normals], 1)
    tex_attr, tex_mask = uv_raster(uvp, uv_faces.astype(np.int64), attr, faces, SIZE, SIZE)
    pos = tex_attr[..., :3]
    nrm = tex_attr[..., 3:]
    nrm /= np.maximum(np.linalg.norm(nrm, axis=-1, keepdims=True), 1e-9)

    acc = np.zeros((SIZE, SIZE, 3))
    wsum = np.zeros((SIZE, SIZE))
    flat_pos = pos.reshape(-1, 3)
    # Where the face starts, front to back: a little ahead of the ears. The side views count for
    # little in front of it. Every texel follows the one registration (no separate head fit).
    face_from = a.face_from
    head_t = np.ones(pos.shape[:2] + (1,))

    def sample(img, view, params):
        """The view's color, visibility and distance from the cut-out's edge for every texel."""
        h, w = img.shape[:2]
        zb = silhouette(verts, faces, view, params, w, h)
        p2, d = project(flat_pos, view, params)
        mapx = p2[:, 0].reshape(SIZE, SIZE).astype(np.float32)
        mapy = p2[:, 1].reshape(SIZE, SIZE).astype(np.float32)
        ix = np.clip(mapx.astype(int), 0, w - 1)
        iy = np.clip(mapy.astype(int), 0, h - 1)
        # From the side the arms hang over the body, so the runs of a row do not tell the limbs
        # apart; warp only the front and back.
        if not a.no_warp and view in ("front", "back"):
            mapx = mapx + row_warp(np.isfinite(zb), img[..., 3] > 128)[iy, ix]
        # Visible when nothing in the depth buffer lies more than a few mm in front of it.
        near = zb.copy()
        near[~np.isfinite(near)] = -1e9
        near = cv2.erode(near.astype(np.float32) * -1, np.ones((3, 3), np.uint8)) * -1  # local max = nearest
        vis = (d.reshape(SIZE, SIZE) >= near[iy, ix] - 0.012).astype(np.float64)
        # Trust the cut-out less within a few pixels of its outline.
        inside = cv2.distanceTransform((img[..., 3] > 128).astype(np.uint8), cv2.DIST_L2, 5)
        jx = np.clip(mapx.astype(int), 0, w - 1)
        edge = np.clip((inside[iy, jx] - 2.0) / 8.0, 0, 1)
        rgb = cv2.remap(np.ascontiguousarray(img[..., :3]), mapx, mapy, cv2.INTER_LINEAR,
                        borderMode=cv2.BORDER_REPLICATE).astype(np.float64)
        return rgb, vis, edge

    for view, img in images.items():
        body_rgb, body_vis, body_edge = sample(img, view, regs[view])
        head_rgb, head_vis, head_edge = sample(img, view, head_regs[view])
        t = head_t
        rgb = body_rgb * (1 - t) + head_rgb * t
        vis = body_vis * (1 - t[..., 0]) + head_vis * t[..., 0]
        edge = body_edge * (1 - t[..., 0]) + head_edge * t[..., 0]
        to_cam = VIEWS[view][0]
        facing = np.clip(nrm @ to_cam, 0, 1)
        # A small linear term keeps grazing but visible surfaces (tops of the shoulders, the
        # crown, boot tops) colored by some view instead of falling to the fill.
        wv = (facing ** a.sharp + 0.03 * facing) * vis * edge * tex_mask
        if view in ("left", "right"):
            # The face is the front view's. A generated face is flatter than the drawn profile,
            # so the side view's eye and mouth land on the nose and cheeks.
            wv = wv * (1 - head_t[..., 0] * np.clip((pos[..., 1] - face_from) / 0.03, 0, 0.95))
        acc += rgb * wv[..., None]
        wsum += wv
        if a.debug:
            cv2.imwrite(os.path.join(dbg, f"weight_{view}.png"), (np.clip(wv, 0, 1) * 255).astype(np.uint8))

    seen = tex_mask & (wsum > 0.002)
    tex = np.zeros((SIZE, SIZE, 3))
    tex[seen] = acc[seen] / wsum[seen, None]
    # Low-confidence texels lean toward their seen neighbours below.
    unseen = tex_mask & ~seen
    print(f"texels: {tex_mask.sum()} on the mesh, {unseen.sum()} seen by no view")
    tree = cKDTree(pos[seen])
    if unseen.any():
        dist, idx = tree.query(pos[unseen], k=8)
        wk = 1.0 / np.maximum(dist, 1e-4)
        tex[unseen] = (tex[seen][idx] * wk[..., None]).sum(1) / wk.sum(1, keepdims=True)
    # Soften texels with little total weight toward the local average, hiding blend seams.
    weak = tex_mask & seen & (wsum < a.weak)
    if weak.any():
        dist, idx = tree.query(pos[weak], k=12)
        avg = tex[seen][idx].mean(1)
        t = (wsum[weak] / a.weak)[:, None]
        tex[weak] = tex[weak] * t + avg * (1 - t)

    # Pad islands outward so filtering never reaches the empty background.
    img8 = np.clip(tex, 0, 255).astype(np.uint8)
    filled = tex_mask.copy()
    for _ in range(16):
        gmask = cv2.dilate(filled.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
        blur = cv2.blur(img8 * filled[..., None], (3, 3)).astype(np.float64)
        cnt = cv2.blur(filled.astype(np.float64), (3, 3))
        new = gmask & ~filled
        img8[new] = np.clip(blur[new] / np.maximum(cnt[new, None], 1e-6), 0, 255).astype(np.uint8)
        filled = gmask
    Image.fromarray(img8).save(os.path.join(a.out, "albedo.png"))
    write_obj(os.path.join(a.out, "textured.obj"), verts, faces, uvs, uv_faces)
    if a.debug:
        cv2.imwrite(os.path.join(dbg, "unseen.png"), (unseen * 255).astype(np.uint8))
    print("wrote", os.path.join(a.out, "albedo.png"), "and textured.obj")


if __name__ == "__main__":
    main()
