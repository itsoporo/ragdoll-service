"""Turns the flat passes of scene.py into an ink-and-gouache drawing."""
import numpy as np
from scipy import ndimage as nd

SS = 4
INK = np.array([42, 33, 64]) / 255
PAPER = np.array([248, 244, 236]) / 255
KINDS = ["matte", "metal", "glow", "glass", "mirror", "skin", "hair", "gloss", "cloth"]


def noise(shape, size, seed):
    """Smooth noise, about -1..1, features `size` working pixels wide."""
    r = np.random.default_rng(seed)
    small = r.standard_normal((shape[0] // size + 4, shape[1] // size + 4))
    big = nd.zoom(small, size, order=3)[size:size + shape[0], size:size + shape[1]]
    return big / max(np.abs(big).std() * 2.2, 1e-6)


def warp(img, amp, size, seed):
    h, w = img.shape[:2]
    y, x = np.mgrid[:h, :w].astype(np.float32)
    c = [y + amp * noise((h, w), size, seed), x + amp * noise((h, w), size, seed + 1)]
    if img.ndim == 2:
        return nd.map_coordinates(img, c, order=1, mode="nearest")
    return np.stack([nd.map_coordinates(img[..., k], c, order=1, mode="nearest") for k in range(img.shape[2])], -1)


def step(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def load(path):
    d = {k: v.astype(np.float32) for k, v in np.load(path).items()}
    d["scale"], d["pen"] = float(d["scale"]), float(d["pen"])
    return d


def edges(aux, nrm, z, col, scale):
    """Two maps of pixels a line runs through: contours (something further away behind) and inner lines."""
    ident = np.where(aux[..., 3] > 0.5, np.round(aux[..., 0]), 0)
    z = np.where(ident > 0, z[..., 0], 1e3)
    n = nrm[..., :3] * 2 - 1
    c = col[..., :3]
    outer, inner = np.zeros(ident.shape, bool), np.zeros(ident.shape, bool)
    for ax in (0, 1):
        a = lambda m: np.take(m, range(m.shape[ax] - 1), ax)
        b = lambda m: np.take(m, range(1, m.shape[ax]), ax)
        face = np.minimum(np.abs(a(n)[..., 2]), np.abs(b(n)[..., 2]))
        far = np.abs(a(z) - b(z)) > scale * (9 + 5 / np.maximum(face, 0.12))
        turn = (a(n) * b(n)).sum(-1)
        both = (a(ident) > 0) & (b(ident) > 0)
        tint = np.abs(a(c) - b(c)).sum(-1)
        part = a(ident) != b(ident)
        fold = both & ~far & ((part & ((turn < 0.86) | (tint > 0.16))) | (turn < 0.72))
        where = [slice(None)] * 2
        where[ax] = slice(0, -1)
        outer[tuple(where)] |= far
        inner[tuple(where)] |= fold
    return outer, inner & ~nd.binary_dilation(outer, iterations=2)


def tidy(e, least):
    """Drops specks: runs of line shorter than `least` pixels."""
    lab, n = nd.label(nd.binary_dilation(e, iterations=2), np.ones((3, 3)))
    size = nd.sum(e, lab, np.arange(n + 1))
    return e & (size >= least)[lab]


def stroke(e, width, soft=1.2):
    """Ink coverage of a pen line of the given half-width map drawn along the pixels e."""
    if not e.any():
        return np.zeros(e.shape, np.float32)
    dist, (iy, ix) = nd.distance_transform_edt(~e, return_indices=True)
    w = width[iy, ix]
    return 1 - step(dist, w - soft, w + soft)


def hatch(shape, angle, period, thick, seed, wob=5.0):
    """Coverage of parallel pen strokes; thick (0..1, may be a map) = share of the period that is ink."""
    y, x = np.mgrid[:shape[0], :shape[1]]
    a = np.radians(angle)
    u = x * np.cos(a) + y * np.sin(a) + wob * noise(shape, 90, seed)
    v = np.abs((u / period) % 1 - 0.5) * 2                       # 0 in the middle of a stroke
    t = thick * (1 + 0.35 * noise(shape, 40, seed + 5))
    return 1 - step(v, t - 0.12, t + 0.12)


def small(img):
    h, w = img.shape[:2]
    return img.reshape(h // SS, SS, w // SS, SS, -1).mean((1, 3))


def over(dst, src, a):
    return dst + (np.asarray(src) - dst) * a[..., None]


def lines(d, seed, k=1.0):
    shape = d["aux"].shape[:2]
    outer, inner = edges(d["aux"], d["nrm"], d["z"], d["col"], d["scale"])
    k *= d["pen"]
    vary = 1 + 0.28 * noise(shape, 70, seed + 11)
    # heavier where the line turns away from the light (lower right)
    grown = nd.gaussian_filter((d["aux"][..., 3] > 0.5).astype(np.float32), 6)
    gy, gx = np.gradient(grown)
    away = np.clip(-(gx * 0.55 + gy * 0.83) * 22, -1, 1)
    thick, thin = 6.4 * k * vary * (1 + 0.38 * away), 3.5 * k * vary
    ink = np.maximum(stroke(tidy(outer, 24), thick), stroke(tidy(inner, 30), thin))
    if "gaux" in d:
        o, i = edges(d["gaux"], d["gnrm"], d["gz"], d["gcol"], d["scale"])
        front = np.where(d["gaux"][..., 3] > 0.5, d["gz"][..., 0], 1e3) <= np.where(d["aux"][..., 3] > 0.5, d["z"][..., 0], 1e3) + 0.02
        ink = np.maximum(ink, np.maximum(stroke(tidy(o & nd.binary_dilation(front, iterations=3), 24), thick * 0.85), 0.5 * stroke(tidy(i & front, 30), thin * 0.8)))
    return ink


def base(d):
    """Flat colours, glass blended over, coverage, tone 0 (dark) .. 1 (lit), kind and normal."""
    solid = d["aux"][..., 3] > 0.5
    col, kind, n = d["col"][..., :3].copy(), np.where(solid, np.round(d["aux"][..., 1]), -1), d["nrm"][..., :3] * 2 - 1
    tone = np.clip(nd.gaussian_filter(d["light"][..., 0], 2.0), 0, 1.2)
    tone = np.where(kind == KINDS.index("gloss"), np.maximum(tone, 0.55), tone)     # eyes and teeth stay bright
    cover = solid.copy()
    glass = np.zeros(solid.shape, bool)
    if "gaux" in d:
        glass = (d["gaux"][..., 3] > 0.5) & (d["gz"][..., 0] < np.where(solid, d["z"][..., 0], 1e3))
        tint = d["gcol"][..., :3]
        col = np.where(glass[..., None], np.where(solid[..., None], col * 0.55 + tint * 0.45, tint), col)
        tone = np.where(glass & ~solid, 1.0, tone)
        n = np.where(glass[..., None], d["gnrm"][..., :3] * 2 - 1, n)
        cover |= glass
    return np.clip(col, 0, 1), cover, tone, kind, n, glass


def gouache(d, seed, tint, spot):
    """Heavy contour, three flat tones, hatching in the shade, hard white glints."""
    col, cover, tone, kind, n, glass = base(d)
    shape = tone.shape
    is_ = lambda *k: np.isin(kind, [KINDS.index(x) for x in k]) & ~glass
    grey = col.mean(-1, keepdims=True)
    col = np.clip(grey + (col - grey) * 1.12, 0, 1)
    t = tone + 0.05 * noise(shape, 60, seed + 3)
    mid, dark = 1 - step(t, 0.66, 0.72), 1 - step(t, 0.36, 0.42)
    flat = col.copy()
    out = over(flat, flat * [0.80, 0.70, 0.84], mid * 0.9)
    out = over(out, flat * [0.60, 0.48, 0.70], dark * 0.9)
    # metal: bands of sky and bench instead of soft shading
    band = n[..., 1] + 0.10 * noise(shape, 50, seed + 4)
    m = is_("metal", "mirror")
    chrome = over(flat, flat * [0.62, 0.62, 0.78], step(-band, 0.12, 0.18))
    chrome = over(chrome, 0.35 * flat + 0.65, step(band, 0.05, 0.11) * (1 - step(band, 0.42, 0.48)))
    out = np.where(m[..., None], over(chrome, chrome * [0.7, 0.62, 0.8], dark * 0.8), out)
    glow = is_("glow")
    out = np.where(glow[..., None], np.clip(flat * 1.08, 0, 1), out)
    # hatching over the shade
    pen = hatch(shape, 38, 21, 0.26, seed + 7) * dark * ~glow
    out = over(out, out * [0.55, 0.45, 0.62], pen * 0.75)
    # glints
    half = np.array([-0.42, 0.62, 0.66])
    spec = (n * half / np.linalg.norm(half)).sum(-1)
    shiny = is_("gloss", "metal", "hair") | glass
    glint = step(spec, 0.955, 0.965) * shiny * (1 - dark)
    out = over(out, np.ones(3), glint * np.where(is_("hair"), 0.45, 0.85))
    # the page behind: a tinted card, a brushed spot of colour, the shadow on the ground
    back = np.tile(np.asarray(tint, float), (*shape, 1))
    y, x = np.mgrid[:shape[0], :shape[1]]
    cy, cx = shape[0] * 0.47, shape[1] * 0.5
    r = np.hypot((x - cx) / (shape[1] * 0.43), (y - cy) / (shape[0] * 0.44)) + 0.05 * noise(shape, 110, seed + 20) + 0.012 * noise(shape, 18, seed + 21)
    back = over(back, spot, 1 - step(r, 0.985, 1.0))
    if "floor" in d:
        lit, there = d["floor"][..., 0], nd.binary_erosion(d["floor"][..., 3] > 0.5, iterations=8)
        sh = step(1 - lit / np.percentile(lit[there], 95), 0.22, 0.34) * there
        back = over(back, back * [0.72, 0.64, 0.80], sh * 0.9)
        back = over(back, back * [0.6, 0.5, 0.7], hatch(shape, -30, 24, 0.24, seed + 9) * sh * 0.7)
    paint = np.where(cover[..., None], out, back)
    if glow.any():
        halo = np.stack([nd.gaussian_filter(np.where(glow, flat[..., k], 0), 22) for k in range(3)], -1)
        paint = np.where(glow[..., None], paint, 1 - (1 - paint) * (1 - np.clip(1.5 * halo, 0, 0.8)))
    paint = warp(paint, 2.2, 60, seed + 30)                     # the paint and the ink do not quite meet
    ink = warp(lines(d, seed), 3.0, 75, seed + 40)
    return np.clip(small(over(paint, INK, ink)), 0, 1)
