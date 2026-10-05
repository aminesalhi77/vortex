"""cs_head — head-space art: heads, ears, face parts, hair, marks, accessories,
race features (task 15b, doc §2.3).

Head-space images are 24 x 24 (hair 32 x 40). The PIVOT pixel is the head
anchor: the rig places it on the frame's head anchor every frame, so one image
fits every race body, build, height and animation. The face looks right (+x).
"""
import math

import numpy as np

from cs_raster import Raster, to_index
from cs_body import apply_patterns, vnoise, dots

HEAD_W, HEAD_H = 24, 24
PIVOT = (12, 21)
HAIR_W, HAIR_H = 32, 40
HAIR_PIVOT = (16, 30)
HOFF = (HAIR_PIVOT[0] - PIVOT[0], HAIR_PIVOT[1] - PIVOT[1])     # head -> hair space
NECK_W, NECK_H, NECK_PIVOT = 24, 24, (12, 8)
BELT_W, BELT_H, BELT_PIVOT = 24, 14, (12, 7)
BACK_W, BACK_H, BACK_PIVOT = 24, 24, (12, 12)
HAND_W, HAND_H, HAND_PIVOT = 12, 12, (6, 6)

SKIN, LIPS, HAIR, HL, BROWS, FHAIR, IRIS, SCLERA = 1, 5, 6, 7, 8, 9, 10, 11
TRIM, LEATHER, METAL, INK, FEATURE, GLOW, HAIR_BACK, MAIN = 15, 17, 18, 19, 20, 21, 30, 14

# The face plane: every head keeps its eye, nose and mouth here.
EYE = (16.0, 13.0)
SKULL_C = (11.2, 12.0)


def _res(r, race=None, outline=True, **kw):
    slot, shade, _ = r.resolve(outline=outline, **kw)
    if race:
        apply_patterns(slot, shade, (r.out_lu, r.out_lv, r.out_seed), race)
    return to_index(slot, shade)


def _fix(r, pts, slot, shade, z=50.0):
    """Hand-placed detail pixels (face parts are too small for primitives)."""
    s = r.ss
    for (x, y) in pts:
        if 0 <= x < r.w and 0 <= y < r.h:
            ys, xs = slice(y * s, (y + 1) * s), slice(x * s, (x + 1) * s)
            r.slot[ys, xs] = slot
            r.fixed[ys, xs] = shade
            r.z[ys, xs] = z
            r.part[ys, xs] = 9000 + slot
            r.light[ys, xs] = 0.6


def _px(img, pts, slot, shade):
    for (x, y) in pts:
        if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
            img[y, x] = (slot * 8 + shade, 0, 0, 255)


def _blank(w=HEAD_W, h=HEAD_H):
    return np.zeros((h, w, 4), dtype=np.uint8)


# ------------------------------------------------------------------ heads
HEAD_SHAPES = {
    # rx, ry of the skull, jaw (cx, cy, rx, ry), chin point, brow ridge, extras
    "oval": dict(srx=7.6, sry=8.1, jaw=(14.6, 16.6, 4.3, 3.9)),
    "round": dict(srx=8.1, sry=7.8, jaw=(14.2, 16.4, 4.8, 3.9)),
    "square": dict(srx=7.8, sry=7.9, jaw=(14.4, 16.8, 4.9, 3.8), square=True),
    "long": dict(srx=7.4, sry=8.6, sy=-0.4, jaw=(14.8, 17.3, 4.0, 3.9)),
    "heavy_brow": dict(srx=8.0, sry=7.7, jaw=(14.6, 16.8, 4.8, 3.9), brow=1.4, square=True),
    "blocky": dict(srx=8.3, sry=7.5, jaw=(14.4, 17.0, 5.2, 3.6), square=True),
    "rounded": dict(srx=8.4, sry=7.9, jaw=(14.2, 16.5, 5.0, 4.0)),
    "crag": dict(srx=7.9, sry=7.8, jaw=(14.8, 17.2, 4.7, 3.7), brow=1.0, square=True, crag=True),
    "narrow": dict(srx=7.0, sry=8.3, jaw=(14.9, 16.9, 3.8, 3.9)),
    "heart": dict(srx=7.9, sry=8.0, jaw=(15.2, 17.0, 3.6, 3.7), chin=True),
    "angular": dict(srx=7.5, sry=8.1, jaw=(14.9, 17.0, 4.2, 3.7), angular=True),
    "bulb": dict(srx=8.7, sry=8.4, sy=-0.6, jaw=(14.6, 16.8, 4.1, 3.6)),
    "gaunt": dict(srx=7.4, sry=8.2, jaw=(15.0, 17.1, 3.7, 3.9), gaunt=True),
    "wide": dict(srx=8.5, sry=7.6, jaw=(14.2, 16.6, 5.3, 4.0)),
    "hawk": dict(srx=7.6, sry=8.1, jaw=(15.0, 16.9, 4.2, 3.8), hawk=True, angular=True),
    "soft": dict(srx=7.8, sry=7.9, jaw=(14.4, 16.6, 4.6, 4.0)),
}


def head(race, gender, shape):
    sp = dict(HEAD_SHAPES[shape])
    fem = gender == "female"
    r = Raster(HEAD_W, HEAD_H)
    sx, sy = SKULL_C[0], SKULL_C[1] + sp.get("sy", 0.0)
    srx, sry = sp["srx"] - (0.3 if fem else 0.0), sp["sry"] - (0.2 if fem else 0.0)
    loc = (12.0, 12.0, 0.0)
    pid = r.ellipse(sx, sy, srx, sry, SKIN, z=0.0, local=loc, seed=31)
    jx, jy, jrx, jry = sp["jaw"]
    if fem:
        jrx, jry, jy = jrx - 0.45, jry - 0.25, jy - 0.2
    if sp.get("square"):
        r.poly([(jx - jrx, jy - jry), (jx + jrx - 0.4, jy - jry), (jx + jrx, jy + jry - 1.2),
                (jx + jrx - 1.6, jy + jry), (jx - jrx + 0.6, jy + jry - 0.4)], SKIN, z=0.1, part=pid, bevel=2.0)
    elif sp.get("angular"):
        r.poly([(jx - jrx, jy - jry), (jx + jrx, jy - jry + 0.5), (jx + jrx - 0.5, jy + jry - 1.0),
                (jx + 0.6, jy + jry + 0.2), (jx - jrx, jy + jry - 1.4)], SKIN, z=0.1, part=pid, bevel=1.8)
    else:
        r.ellipse(jx, jy, jrx, jry, SKIN, z=0.1, part=pid, local=loc, seed=31)
    if sp.get("chin"):
        r.ellipse(jx + 1.6, jy + jry - 0.8, 1.4, 1.2, SKIN, z=0.12, part=pid, local=loc, seed=31)
    # the face plane: forehead + cheek fill so every head has its front near x = 18.5
    r.ellipse(15.6, 12.0, 3.4, 4.6, SKIN, z=0.05, part=pid, local=loc, seed=31)
    if sp.get("brow"):
        b = sp["brow"] - (0.4 if fem else 0.0)
        r.capsule((13.0, 10.2), (18.4 + b * 0.4, 10.6), 1.0 + b * 0.5, 0.9 + b * 0.4, SKIN, z=0.2, part=pid,
                  light_bias=0.05)
    if sp.get("hawk"):
        r.capsule((17.4, 10.6), (19.4, 13.4), 1.1, 0.9, SKIN, z=0.2, part=pid)
    if sp.get("crag"):
        r.poly([(6.0, 8.0), (9.0, 4.6), (12.5, 4.4), (11.0, 7.0)], SKIN, z=0.15, part=pid, bevel=1.2, light_bias=0.1)
    # neck stub so the head sits on the neck without a gap
    img = _res(r, race)
    # cheek hollow / gaunt
    if sp.get("gaunt"):
        _shade_shift(img, [(15, 16), (16, 16), (15, 17)], -1)
    return img


def _shade_shift(img, pts, d):
    for (x, y) in pts:
        v = img[y, x]
        if v[3] and v[0] // 8 in (1, 2, 3, 4) and v[0] % 8 > 0:
            img[y, x, 0] = max(int(v[0]) // 8 * 8, int(v[0]) + d)


# ------------------------------------------------------------------ ears
def ears(race, kind):
    r = Raster(HEAD_W, HEAD_H)
    ex, ey = 10.4, 14.0
    k = kind
    if k in ("round_small", "blunt"):
        r.ellipse(ex, ey, 1.5, 2.2, SKIN, z=0, light_bias=0.05)
    elif k in ("round_large", "broad"):
        r.ellipse(ex, ey, 2.0, 2.8, SKIN, z=0, light_bias=0.05)
    elif k == "lobed":
        r.ellipse(ex, ey - 0.3, 1.6, 2.3, SKIN)
        r.ellipse(ex + 0.3, ey + 2.2, 1.1, 1.1, SKIN, part=0)
    elif k == "notched":
        r.ellipse(ex, ey, 1.7, 2.5, SKIN)
        r.erase(lambda X, Y: (X - (ex - 1.6)) ** 2 + (Y - (ey - 1.0)) ** 2 < 0.6)
    elif k == "ridged":
        r.ellipse(ex, ey, 1.8, 2.6, SKIN)
        r.capsule((ex - 0.6, ey - 2.0), (ex - 0.6, ey + 1.8), 0.55, 0.55, SKIN, z=1, light_bias=0.2)
    elif k == "studded":
        r.ellipse(ex, ey, 1.7, 2.4, SKIN)
        for i in range(3):
            r.ellipse(ex - 1.3, ey - 1.6 + i * 1.6, 0.7, 0.7, FEATURE, z=1)
    elif k.startswith("shard"):
        tip = {"shard_short": (6.2, 9.0), "shard_long": (4.0, 6.5), "shard_swept": (3.6, 11.0),
               "shard_split": (5.0, 8.0)}[k]
        r.poly([(ex + 1.2, ey + 2.4), (ex + 1.0, ey - 1.6), tip, (ex - 1.4, ey + 1.0)], SKIN, bevel=1.0,
               light_bias=0.1)
        if k == "shard_split":
            r.poly([(ex - 0.8, ey + 1.8), (ex - 1.2, ey), (4.0, 11.8)], SKIN, bevel=0.8, light_bias=0.05)
        r.capsule((ex - 0.2, ey + 0.2), tip, 0.4, 0.2, GLOW, z=1, fixed=1) if k != "shard_swept" else None
    elif k.startswith("frill"):
        L = 4.6 if k == "frill_long" else 3.0
        for i in range(3):
            r.capsule((ex + 0.6, ey - 1.6 + i * 1.6), (ex - L + i * 0.6, ey - 2.4 + i * 2.2), 0.9, 0.5, SKIN,
                      z=i * 0.1, light_bias=0.05 * i)
    elif k == "torn":
        r.capsule((ex + 0.6, ey - 1.4), (ex - 3.2, ey - 2.4), 0.9, 0.6, SKIN)
        r.capsule((ex + 0.6, ey + 0.6), (ex - 2.0, ey + 1.8), 0.9, 0.6, SKIN, z=0.1)
        r.erase(lambda X, Y: (X - (ex - 2.2)) ** 2 + (Y - (ey - 2.0)) ** 2 < 0.5)
    elif k == "double":
        r.capsule((ex + 0.6, ey - 1.8), (ex - 3.6, ey - 3.0), 0.9, 0.5, SKIN)
        r.capsule((ex + 0.6, ey + 1.0), (ex - 3.0, ey + 2.4), 0.9, 0.5, SKIN, z=0.1)
    elif k.startswith("swept") or k in ("split", "hooked"):
        tip = {"swept_short": (6.6, 11.0), "swept_long": (3.8, 9.6), "split": (5.4, 10.0),
               "hooked": (6.0, 8.6)}[k]
        r.poly([(ex + 1.3, ey + 2.2), (ex + 1.2, ey - 1.4), tip, (ex - 1.2, ey + 1.6)], SKIN, bevel=1.0)
        if k == "split":
            r.erase(lambda X, Y: (X - 7.6) ** 2 + (Y - 11.8) ** 2 < 0.55)
        if k == "hooked":
            r.capsule(tip, (tip[0] - 0.4, tip[1] + 1.6), 0.55, 0.4, SKIN, z=0.1)
    else:
        r.ellipse(ex, ey, 1.6, 2.3, SKIN)
    slot, shade, _ = r.resolve(outline=True)
    # outline only where the ear leaves the skull; over the head it is a soft crease
    Y, X = np.mgrid[0:HEAD_H, 0:HEAD_W]
    inside = ((X + 0.5 - SKULL_C[0]) / 6.4) ** 2 + ((Y + 0.5 - SKULL_C[1]) / 7.0) ** 2 < 1.0
    crease = (slot == 0) & inside
    slot[crease] = SKIN
    shade[crease] = 1
    img = to_index(slot, shade)
    _shade_shift(img, [(10, 14)], -1)
    return img


# ------------------------------------------------------------------ eyes / brows / nose / mouth
def eyes(kind, state):
    img = _blank()
    x, y = 15, 12
    O, W = (0, 0), None
    if state == "closed":
        line = {"round": [(x, y + 1), (x + 1, y + 1), (x + 2, y + 1)], "narrow": [(x, y + 1), (x + 1, y + 1), (x + 2, y + 1)],
                "hooded": [(x, y + 1), (x + 1, y + 1), (x + 2, y + 1)], "wide": [(x - 1, y + 1), (x, y + 1), (x + 1, y + 1), (x + 2, y + 1)],
                "sharp": [(x, y + 1), (x + 1, y + 1), (x + 2, y)], "tired": [(x, y + 1), (x + 1, y + 1), (x + 2, y + 1)]}[kind]
        _px(img, line, 0, 0)
        if kind == "tired":
            _px(img, [(x, y + 2), (x + 1, y + 2)], SKIN, 1)
        return img
    # sclera + iris rows, top lid line
    if kind == "round":
        sc = [(x, y + 1), (x + 1, y + 1)]
        ir = [(x + 1, y + 1), (x + 1, y)]
        lid = [(x, y), (x + 2, y), (x - 1, y)]
        if state == "half":
            sc, ir, lid = [(x, y + 1)], [(x + 1, y + 1)], [(x, y), (x + 1, y), (x + 2, y)]
    elif kind == "narrow":
        sc = [(x, y + 1)]
        ir = [(x + 1, y + 1)]
        lid = [(x - 1, y), (x, y), (x + 1, y), (x + 2, y)]
    elif kind == "hooded":
        sc = [(x, y + 1)]
        ir = [(x + 1, y + 1)]
        lid = [(x - 1, y), (x, y), (x + 1, y), (x + 2, y), (x, y - 1), (x + 1, y - 1)]
    elif kind == "wide":
        sc = [(x - 1, y + 1), (x, y + 1), (x, y)]
        ir = [(x + 1, y + 1), (x + 1, y)]
        lid = [(x - 1, y - 1), (x, y - 1), (x + 1, y - 1), (x + 2, y), (x - 1, y)]
        if state == "half":
            sc, ir, lid = [(x - 1, y + 1), (x, y + 1)], [(x + 1, y + 1)], [(x - 1, y), (x, y), (x + 1, y), (x + 2, y)]
    elif kind == "sharp":
        sc = [(x, y + 1)]
        ir = [(x + 1, y + 1), (x + 1, y)]
        lid = [(x - 1, y + 1), (x, y), (x + 1, y - 1), (x + 2, y - 1), (x + 2, y)]
        if state == "half":
            ir, lid = [(x + 1, y + 1)], [(x - 1, y + 1), (x, y), (x + 1, y), (x + 2, y)]
    else:  # tired
        sc = [(x, y + 1)]
        ir = [(x + 1, y + 1), (x + 1, y)]
        lid = [(x - 1, y), (x, y), (x + 2, y)]
        if state == "half":
            ir, lid = [(x + 1, y + 1)], [(x - 1, y), (x, y), (x + 1, y), (x + 2, y)]
    if state == "half" and kind in ("narrow", "hooded"):
        sc, ir = [], [(x + 1, y + 1)]
    _px(img, sc, SCLERA, 1)
    _px(img, ir, IRIS, 0)
    if (x + 1, y) in ir:
        _px(img, [(x + 1, y)], IRIS, 2)          # catch-light on the iris top
    _px(img, lid, 0, 0)
    if kind == "tired":
        _px(img, [(x, y + 2), (x + 1, y + 2)], SKIN, 1)
    return img


def brows(kind):
    img = _blank()
    y = 10
    pts = {"straight": [(14, y), (15, y), (16, y), (17, y)],
           "arched": [(14, y + 1), (15, y), (16, y), (17, y + 1)],
           "thick": [(14, y), (15, y), (16, y), (17, y), (15, y - 1), (16, y - 1)],
           "thin": [(15, y), (16, y), (17, y)],
           "scarred": [(14, y), (15, y), (17, y)],
           "angled": [(14, y - 1), (15, y), (16, y), (17, y + 1)]}[kind]
    for i, p in enumerate(pts):
        _px(img, [p], BROWS, 0 if i % 2 == 0 else 1)
    if kind == "thick":
        _px(img, [(15, y - 1), (16, y - 1)], BROWS, 2)
    return img


def nose(kind):
    """Profile noses. Skin pixels over the face front + their own outline outside it."""
    r = Raster(HEAD_W, HEAD_H)
    if kind == "straight":
        r.poly([(17.6, 12.6), (20.2, 15.4), (19.6, 16.4), (17.6, 16.2)], SKIN, bevel=1.0)
    elif kind == "button":
        r.ellipse(19.0, 15.6, 1.4, 1.1, SKIN)
    elif kind == "hooked":
        r.poly([(17.8, 12.2), (19.6, 13.2), (20.6, 15.6), (19.6, 16.6), (17.6, 16.2)], SKIN, bevel=1.0)
    elif kind == "broad":
        r.ellipse(18.8, 15.3, 1.9, 1.5, SKIN)
    elif kind == "long":
        r.poly([(17.6, 12.2), (20.6, 16.4), (19.8, 17.4), (17.6, 16.8)], SKIN, bevel=1.0)
    else:  # flat
        r.poly([(17.6, 13.6), (19.4, 15.6), (19.0, 16.4), (17.6, 16.2)], SKIN, bevel=0.8)
    slot, shade, _ = r.resolve(outline=False)
    out = to_index(slot, shade)
    # outline only where the nose sticks out past the face plane (x >= 19)
    f = slot >= 0
    pad = np.pad(f, 1)
    border = f & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    ys, xs = np.nonzero(border)
    for yy, xx in zip(ys, xs):
        if xx >= 19 or yy >= 16:
            out[yy, xx] = (0, 0, 0, 255)
    return out


def mouth(kind, state):
    img = _blank()
    y = 18
    if state == "grimace":
        _px(img, [(16, y), (17, y), (18, y)], 0, 0)
        _px(img, [(17, y), (18, y)], 0, 1)            # teeth (fixed white)
        _px(img, [(16, y + 1), (17, y + 1), (18, y + 1)], 0, 0)
        return img
    if state == "open":
        _px(img, [(17, y), (18, y), (17, y + 1), (18, y + 1)], 0, 2)
        _px(img, [(16, y), (16, y + 1), (17, y + 2)], LIPS, 0)
        return img
    pts = {"neutral": [(16, y), (17, y), (18, y)], "thin": [(17, y), (18, y)],
           "full": [(16, y), (17, y), (18, y)], "wide": [(15, y), (16, y), (17, y), (18, y)],
           "smirk": [(16, y), (17, y), (18, y - 1)], "stern": [(16, y), (17, y), (18, y)]}[kind]
    _px(img, pts, LIPS, 0)
    if kind == "full":
        _px(img, [(17, y + 1), (18, y + 1)], LIPS, 2)
        _px(img, [(18, y - 1)], LIPS, 1)
    elif kind in ("neutral", "wide"):
        _px(img, [(17, y + 1)], LIPS, 1)
    elif kind == "stern":
        _px(img, [(16, y - 1)], SKIN, 1)
    return img


def facial_hair(kind):
    if kind == "none":
        return None
    r = Raster(HEAD_W, HEAD_H)
    if kind == "stubble":
        img = _blank()
        pts = [(x, y) for x in range(12, 19) for y in range(16, 21) if (x * 7 + y * 3) % 3 == 0]
        pts = [p for p in pts if (p[0] - 14.6) ** 2 / 25 + (p[1] - 17.0) ** 2 / 14 < 1.0]
        _px(img, pts, FHAIR, 0)
        return img
    if kind == "mustache":
        r.capsule((16.2, 17.0), (19.0, 17.3), 0.9, 0.7, FHAIR)
    elif kind == "goatee":
        r.capsule((16.4, 17.1), (18.8, 17.3), 0.7, 0.6, FHAIR)
        r.ellipse(17.2, 20.0, 1.6, 1.5, FHAIR, z=0.1)
    elif kind == "short_beard":
        r.poly([(11.6, 14.6), (13.0, 15.0), (16.0, 16.6), (19.0, 17.0), (19.0, 19.6), (16.6, 21.6), (13.4, 21.0),
                (11.4, 18.2)], FHAIR, bevel=1.4)
    elif kind == "full_beard":
        r.poly([(10.8, 13.4), (13.0, 14.6), (16.0, 16.4), (19.4, 16.8), (19.6, 20.0), (17.6, 23.6), (14.2, 23.8),
                (11.8, 21.0), (10.6, 17.0)], FHAIR, bevel=1.6)
    img = _res(r)
    # keep the mouth line visible through a beard
    if kind in ("short_beard", "full_beard"):
        _px(img, [(17, 18), (18, 18)], 0, 0)
    return img


# ------------------------------------------------------------------ hair
# Every style: a cap (front layer) + optional back pieces (back layer, behind the
# whole body). Coordinates in head space; drawn into the 32 x 40 hair canvas.
SWAY_DX = {"rest": 0.0, "trail": -1.6, "swing": 1.0}
SWAY_DY = {"rest": 0.0, "trail": -0.6, "swing": 0.3}


def _H(p):
    return (p[0] + HOFF[0], p[1] + HOFF[1])


class HairPainter:
    def __init__(self, part, sway):
        self.r = Raster(HAIR_W, HAIR_H)
        self.part = part
        self.sway = sway
        self.slot = HAIR if part == "front" else HAIR_BACK
        self.tips = []
        self.streak = []

    def cap(self, rx=7.6, ry=7.0, cx=11.0, cy=11.4, front=17.0, low=15.0, z=0.0):
        """Hair cap over the skull, cut at the face (x < front) and above `low` on the face side."""
        cxh, cyh = _H((cx, cy))
        fx = front + HOFF[0]
        lowh = low + HOFF[1]

        def clip(X, Y):
            # the face stays clear: below the brow line on the front half, and a
            # diagonal from the temple down to the ear at the side
            face = (X > fx - 6.5) & (Y > cyh - 2.6 + (fx - X) * 0.55)
            return (X < fx) & ~face & (Y < lowh + 4.0)
        return self.r.ellipse(cxh, cyh, rx, ry, self.slot, z=z, clip=clip, light_bias=0.04)

    def blob(self, c, rx, ry, z=0.0, angle=0.0, sway=1.0):
        dx = SWAY_DX[self.sway] * sway
        dy = SWAY_DY[self.sway] * sway
        x, y = _H(c)
        return self.r.ellipse(x + dx, y + dy, rx, ry, self.slot, z=z, angle=angle)

    def strand(self, a, b, r0, r1, z=0.0, sway=1.0, tip=False):
        dx = SWAY_DX[self.sway] * sway
        dy = SWAY_DY[self.sway] * sway
        a2, b2 = _H(a), _H(b)
        b2 = (b2[0] + dx, b2[1] + dy)
        pid = self.r.capsule(a2, b2, r0, r1, self.slot, z=z)
        if tip:
            self.tips.append((b2, max(r1 + 0.8, 1.6)))
        return pid

    def poly(self, pts, z=0.0, sway=1.0, bevel=1.4):
        dx = SWAY_DX[self.sway] * sway
        P = []
        for (x, y) in pts:
            hx, hy = _H((x, y))
            k = max(0.0, min(1.0, (hy - 12) / 20.0))
            P.append((hx + dx * k, hy))
        return self.r.poly(P, self.slot, z=z, bevel=bevel)

    def done(self, texture="strands"):
        slot, shade, _ = self.r.resolve()
        if self.part == "front":
            # hairline: no hard outline where hair lies on the skull, a dark hair shade instead
            Y, X = np.mgrid[0:HAIR_H, 0:HAIR_W]
            sx, sy = SKULL_C[0] + HOFF[0], SKULL_C[1] + HOFF[1]
            inside = ((X + 0.5 - sx) / 7.2) ** 2 + ((Y + 0.5 - sy) / 7.8) ** 2 < 1.0
            soft = (slot == 0) & inside
            slot[soft] = self.slot
            shade[soft] = 0
        # strand texture: darker lines along the hair flow
        f = slot == self.slot
        ys, xs = np.nonzero(f)
        for y, x in zip(ys, xs):
            if texture == "strands" and (x * 3 + y) % 5 == 0 and shade[y, x] > 1:
                shade[y, x] -= 1
            elif texture == "curls" and ((x + y) % 3 == 0 or (x * 2 + y) % 7 == 0) and shade[y, x] > 1:
                shade[y, x] -= 1
        # highlight candidates (only over hair shades 2-4, so unselected = invisible)
        hl = np.full(slot.shape, -1, dtype=np.int16)
        Y, X = np.mgrid[0:HAIR_H, 0:HAIR_W]
        for (c, rad) in self.tips:
            hl[((X - c[0]) ** 2 + (Y - c[1]) ** 2 < rad * rad)] = 0
        if self.part == "front":
            # tips also at the fringe ends (lowest hair pixels on the face side)
            hl[(X > 18) & (Y > 18) & (Y < 25)] = 0
            # streak: a band through the front of the cap
            hl[(np.abs((X - 20.5) - (Y - 14.0) * 0.35) < 1.0) & (Y < 26)] = 3
        m = f & (hl >= 0) & (shade >= 2) & (shade <= 4) & (self.slot == HAIR)
        slot[m] = HL
        shade[m] = hl[m] + (shade[m] - 2)
        return to_index(slot, shade)


def hair(style, part, sway):
    """-> index map 32x40, or None when the style has nothing in that part."""
    if style == "bald":
        return None
    h = HairPainter(part, sway)
    F = part == "front"
    s = style
    if F:
        if s == "windswept":
            h.cap(rx=8.0, ry=7.4, front=17.6, low=13.0)
            h.strand((14.0, 6.0), (19.2, 8.4), 2.2, 1.0, z=1, sway=0.4, tip=True)
            h.strand((9.0, 5.5), (4.0, 7.0), 2.0, 0.8, z=1, tip=True)
            h.strand((6.0, 10.0), (2.6, 13.6), 1.6, 0.6, z=1, tip=True)
        elif s == "cropped":
            h.cap(rx=7.4, ry=7.0, front=17.2, low=12.0)
            h.strand((13.6, 6.0), (17.6, 7.6), 1.4, 0.8, z=1, sway=0.0)
        elif s == "long_loose":
            h.cap(rx=8.0, ry=7.6, front=17.0, low=14.0)
            h.strand((15.0, 6.4), (18.4, 10.6), 1.8, 1.0, z=1, sway=0.3, tip=True)
            h.strand((6.0, 10.0), (5.0, 20.0), 2.6, 1.8, z=1, tip=True)
        elif s == "ponytail":
            h.cap(rx=7.6, ry=7.0, front=17.0, low=12.0)
            h.blob((4.6, 10.2), 1.6, 1.6, z=1, sway=0.0)
        elif s == "braid":
            h.cap(rx=7.6, ry=7.2, front=17.0, low=12.4)
            h.strand((14.0, 6.0), (18.0, 8.0), 1.4, 0.8, z=1, sway=0.0)
        elif s == "topknot":
            h.cap(rx=7.6, ry=7.0, front=17.0, low=12.0)
            h.blob((10.0, 3.0), 2.6, 2.3, z=1, sway=0.2)
            h.strand((10.0, 5.0), (10.0, 3.6), 1.0, 1.0, z=2, sway=0.0)
        elif s == "undercut":
            h.cap(rx=7.0, ry=5.4, cx=11.6, cy=9.4, front=17.6, low=8.0)
            h.strand((9.0, 5.0), (19.6, 7.4), 2.4, 1.2, z=1, sway=0.5, tip=True)
        elif s == "curly_crown":
            h.cap(rx=8.3, ry=7.7, front=17.6, low=12.6)
            for (cx, cy) in [(6, 6), (9, 4), (12.5, 3.6), (16, 5), (4.6, 9.4), (4.2, 13.0), (17.8, 7.4)]:
                h.blob((cx, cy), 2.1, 2.0, z=1, sway=0.15)
        elif s == "buzz":
            h.cap(rx=7.2, ry=6.8, front=16.8, low=11.0)
        elif s == "twin_braids":
            h.cap(rx=7.6, ry=7.2, front=17.0, low=12.4)
            h.strand((12.0, 15.0), (12.6, 25.0), 1.3, 1.1, z=2, sway=0.3, tip=True)
            for i in range(4):
                h.blob((12.2 + i * 0.1, 16.5 + i * 2.4), 1.5, 1.2, z=2.5 + i * 0.1, sway=0.3)
        elif s == "shaggy":
            h.cap(rx=8.2, ry=7.6, front=17.6, low=13.4)
            for (a, b) in [((15, 6), (19.4, 10.2)), ((12, 5), (16.4, 9.8)), ((6, 8), (3.0, 14.0)), ((5, 12), (4.0, 17.4))]:
                h.strand(a, b, 1.8, 0.7, z=1, tip=True)
        elif s == "swept_back":
            h.cap(rx=7.6, ry=7.0, front=17.6, low=11.0)
            h.strand((15.0, 6.0), (6.0, 5.0), 1.8, 1.4, z=1, sway=0.0)
            h.strand((6.0, 7.0), (2.6, 11.6), 1.8, 0.8, z=1, tip=True)
        elif s == "bob":
            h.cap(rx=8.2, ry=7.6, front=17.4, low=15.6)
            h.strand((16.0, 6.0), (18.6, 9.6), 1.8, 1.4, z=1, sway=0.2)
            h.poly([(4.0, 10.0), (8.0, 12.0), (9.0, 18.6), (5.0, 18.6), (3.4, 15.0)], z=1, sway=0.6)
        elif s == "mohawk":
            h.cap(rx=7.0, ry=6.6, front=16.6, low=9.0)
            h.poly([(5.4, 6.6), (8.0, 1.4), (12.0, -0.6), (16.0, 2.0), (16.4, 5.0), (11.0, 3.6), (7.0, 7.0)], z=1,
                   sway=0.3)
        img = h.done("curls" if s == "curly_crown" else "strands")
        if s == "buzz":
            # buzz: darker, flat
            m = img[..., 3] > 0
            img[..., 0][m & (img[..., 0] // 8 == HAIR) & (img[..., 0] % 8 > 1)] -= 1
        if s == "undercut":
            # shaved sides: stubble dots in the darkest hair shade
            for x, y in [(x, y) for x in range(8, 16) for y in range(19, 24) if (x + y) % 2 == 0]:
                if img[y, x, 3] == 0:
                    img[y, x] = (HAIR * 8 + 0, 0, 0, 255)
        return img
    # ---- back part
    if s == "long_loose":
        h.poly([(3.6, 9.0), (10.0, 8.0), (11.6, 16.0), (10.4, 26.0), (6.0, 29.6), (1.6, 27.0), (1.0, 18.0)], sway=1.0)
        h.tips.append((_H((5.0, 28.0)), 2.6))
    elif s == "ponytail":
        h.strand((4.4, 10.4), (1.6, 17.0), 1.8, 1.5, sway=0.8)
        h.strand((1.6, 17.0), (1.2, 26.0), 1.5, 0.9, sway=1.4, tip=True)
    elif s == "braid":
        for i in range(6):
            h.blob((4.6 - i * 0.35, 12.0 + i * 2.6), 1.5, 1.4, z=i * 0.1, sway=0.3 + i * 0.25)
        h.strand((3.0, 26.0), (2.6, 28.4), 0.8, 1.1, sway=1.8, tip=True)
    elif s == "twin_braids":
        for i in range(5):
            h.blob((5.4 - i * 0.3, 14.0 + i * 2.5), 1.4, 1.2, z=i * 0.1, sway=0.3 + i * 0.2)
        h.tips.append((_H((4.0, 26.0)), 2.0))
    elif s == "shaggy":
        h.poly([(4.0, 10.0), (9.0, 10.0), (9.6, 18.0), (6.0, 20.6), (3.0, 17.6)], sway=0.8)
        h.tips.append((_H((5.0, 19.6)), 2.0))
    elif s == "bob":
        h.poly([(3.6, 10.0), (9.6, 11.0), (10.0, 19.6), (4.0, 19.4)], sway=0.5)
    elif s == "windswept":
        h.strand((5.0, 12.0), (1.4, 17.0), 2.2, 0.9, sway=1.0, tip=True)
    elif s == "curly_crown":
        for (cx, cy) in [(4.0, 15.0), (6.6, 16.6), (3.4, 12.0)]:
            h.blob((cx, cy), 2.1, 2.0, sway=0.4)
    elif s == "topknot":
        return None
    elif s == "swept_back":
        h.strand((4.0, 11.0), (1.6, 16.6), 1.8, 1.0, sway=1.0, tip=True)
    else:
        return None
    return h.done("curls" if s == "curly_crown" else "strands")


# ------------------------------------------------------------------ marks
def mark(kind):
    """Scars (skin, darker shades) and markings (ink). None for 'none'."""
    if kind == "none":
        return None
    img = _blank()
    S, I = SKIN, INK
    if kind == "brow_cut":
        _px(img, [(16, 9), (16, 10), (17, 11)], S, 1)
    elif kind == "cheek_line":
        _px(img, [(14, 15), (15, 16), (16, 16), (17, 17)], S, 1)
    elif kind == "lip_split":
        _px(img, [(18, 17), (18, 19)], S, 1)
    elif kind == "eye_cross":
        _px(img, [(15, 10), (16, 11), (17, 14), (18, 15), (17, 10), (15, 14)], S, 1)
    elif kind == "burn_patch":
        for (x, y) in [(12, 13), (13, 13), (12, 14), (13, 14), (14, 14), (12, 15), (13, 15), (11, 14)]:
            _px(img, [(x, y)], S, 1 + (x + y) % 2)
        _px(img, [(14, 13), (11, 13)], S, 0)
    elif kind == "claw_marks":
        for k in range(3):
            _px(img, [(13 + k, 14 + j) for j in range(3)][:3 - (k == 2)], S, 1)
    elif kind == "well_sigil":
        _px(img, [(16, 6), (17, 6), (15, 7), (18, 7), (15, 8), (18, 8), (16, 9), (17, 9)], I, 1)
        _px(img, [(16, 7), (17, 8)], I, 2)
    elif kind == "under_eye_lines":
        _px(img, [(14, 14), (15, 14), (16, 15), (14, 15)], I, 1)
    elif kind == "jaw_lines":
        _px(img, [(12, 17), (13, 18), (14, 19), (15, 20), (13, 16)], I, 1)
    elif kind == "freckles":
        _px(img, [(15, 14), (17, 14), (16, 15), (13, 15), (18, 15)], I, 2)
    elif kind == "warpaint_band":
        _px(img, [(x, y) for x in range(12, 19) for y in (11, 12) if not (x == 15 and y == 12)], I, 1)
        _px(img, [(13, 13), (14, 13)], I, 0)
    elif kind == "dotted_brow":
        _px(img, [(14, 8), (16, 8), (18, 9), (12, 9)], I, 1)
    return img


# ------------------------------------------------------------------ accessories
def accessory(kind):
    if kind == "none":
        return None
    r = Raster(HEAD_W, HEAD_H)
    if kind == "headband":
        r.capsule((5.0, 9.8), (18.6, 7.6), 1.1, 1.1, TRIM, z=0)
    elif kind == "hood_down":
        r.poly([(3.0, 17.0), (9.0, 15.4), (12.0, 19.0), (11.0, 24.0), (3.6, 24.0), (1.6, 20.6)], TRIM, bevel=2.0)
        r.capsule((4.0, 18.0), (10.0, 18.6), 0.6, 0.6, TRIM, z=1, light_bias=-0.25)
    elif kind == "earring":
        r.ellipse(10.8, 17.4, 0.9, 1.1, METAL)
    elif kind == "eyepatch":
        r.ellipse(16.2, 13.2, 1.7, 1.5, LEATHER, z=1)
        r.capsule((6.0, 9.6), (16.0, 12.4), 0.45, 0.45, LEATHER, z=0)
    elif kind == "goggles":
        r.capsule((5.0, 9.6), (17.6, 7.0), 0.9, 0.9, LEATHER, z=0)
        r.ellipse(15.6, 6.8, 1.9, 1.7, METAL, z=1)
        r.ellipse(15.8, 6.8, 1.0, 0.9, GLOW, z=2, fixed=1)
    elif kind == "circlet":
        r.capsule((5.2, 8.6), (18.4, 7.0), 0.6, 0.6, METAL, z=0)
        r.ellipse(17.6, 7.2, 1.0, 1.0, GLOW, z=1, fixed=2)
    elif kind == "bandana":
        r.ellipse(11.0, 8.4, 7.8, 4.4, TRIM, z=0, clip=lambda X, Y: (Y < 10.6) & (X < 18.6))
        r.capsule((4.0, 9.0), (1.0, 13.0), 1.2, 0.6, TRIM, z=1)
    elif kind == "nose_ring":
        r.ellipse(19.4, 16.6, 0.8, 0.8, METAL)
    return _res(r)


# ------------------------------------------------------------------ race features
def feature(fid, part="front"):
    """Race feature art. part: 'front' (RaceFeature) or 'back' (RaceBack). anchor from the data."""
    r = None
    k = fid.split("_", 1)[1]
    if k == "ore_studs":
        if part == "back":
            return None
        r = Raster(HAND_W, HAND_H)
        for (x, y) in [(6.6, 4.6), (8.0, 6.0), (7.2, 7.6)]:
            r.ellipse(x, y, 0.9, 0.9, FEATURE, light_bias=0.15)
        r.ellipse(8.0, 6.0, 0.45, 0.45, GLOW, z=1, fixed=2)
        return _res(r)
    if k == "shoulder_shards":
        if part == "back":
            return None
        r = Raster(BACK_W, BACK_H)
        for (b, t, w) in [((12, 13), (7.0, 4.0), 1.6), ((13, 13), (10.6, 2.6), 1.4), ((11, 14), (5.0, 9.0), 1.2)]:
            r.poly([(b[0] - w, b[1]), (b[0] + w, b[1]), t], FEATURE, bevel=0.9, light_bias=0.1)
            r.capsule(b, t, 0.3, 0.2, GLOW, z=1, fixed=1)
        return _res(r)
    r = Raster(HEAD_W, HEAD_H)
    back = part == "back"
    if k == "crag_brow":
        if back:
            return None
        r.capsule((12.4, 8.4), (18.4, 9.2), 1.4, 1.0, FEATURE, light_bias=0.05)
        r.poly([(12.8, 7.2), (14.8, 5.6), (16.8, 7.6)], FEATURE, z=1, bevel=0.8)
    elif k == "temple_stones":
        if back:
            r.ellipse(7.0, 10.0, 1.3, 1.2, FEATURE, light_bias=-0.2)
        else:
            r.ellipse(13.4, 9.8, 1.4, 1.3, FEATURE, light_bias=0.1)
            r.ellipse(12.0, 12.0, 1.0, 1.0, FEATURE, z=0.1)
    elif k == "shard_crown":
        tips = [(9.6, -0.4), (12.4, -1.6), (15.2, 0.4)] if not back else [(6.6, 0.6), (8.0, -1.0)]
        for i, t in enumerate(tips):
            base = (t[0] - 0.6 + i * 0.2, 6.0 if not back else 6.6)
            r.poly([(base[0] - 1.4, base[1]), (base[0] + 1.4, base[1]), t], FEATURE, z=i * 0.1, bevel=0.9,
                   light_bias=0.12 - (0.3 if back else 0.0))
            r.capsule(base, t, 0.35, 0.15, GLOW, z=1, fixed=1)
    elif k == "brow_shard":
        if back:
            return None
        r.poly([(15.6, 8.8), (17.6, 9.2), (17.6, 4.0)], FEATURE, bevel=0.8, light_bias=0.15)
        r.capsule((16.8, 8.6), (17.4, 5.0), 0.3, 0.2, GLOW, z=1, fixed=1)
    elif k == "gill_crown":
        pts = [(6.0, 5.0), (8.6, 2.6), (12.0, 1.8), (15.0, 3.2)] if not back else [(4.0, 7.0), (6.0, 4.4)]
        for i, (x, y) in enumerate(pts):
            r.capsule((x + 1.0, y + 3.0), (x - 0.6, y), 1.2, 0.5, FEATURE, z=i * 0.1,
                      light_bias=-0.25 if back else 0.0)
    elif k == "spore_lights":
        if back:
            return None
        for (x, y) in [(13.6, 7.0), (16.8, 15.2), (11.6, 16.0), (9.0, 6.8), (15.0, 18.2)]:
            r.ellipse(x, y, 0.7, 0.7, GLOW, fixed=2)
    elif k == "shelf_fungus":
        if back:
            r.ellipse(6.4, 9.6, 2.4, 1.0, FEATURE, light_bias=-0.2)
        else:
            r.ellipse(12.6, 9.6, 2.8, 1.1, FEATURE, light_bias=0.1)
            r.ellipse(11.4, 11.6, 2.0, 0.8, FEATURE, z=0.1)
    elif k == "short_horns":
        if back:
            r.poly([(10.0, 6.0), (12.0, 5.4), (11.6, 2.0)], FEATURE, bevel=0.8, light_bias=-0.25)
        else:
            r.poly([(13.6, 6.2), (16.0, 5.8), (16.6, 1.6)], FEATURE, bevel=0.9, light_bias=0.1)
    elif k == "swept_horns":
        if back:
            r.capsule((10.6, 5.6), (5.0, 2.6), 1.1, 0.4, FEATURE, light_bias=-0.25)
        else:
            r.capsule((14.0, 6.0), (8.6, 1.2), 1.5, 0.5, FEATURE, light_bias=0.1)
            r.capsule((8.6, 1.2), (5.0, 2.0), 0.6, 0.3, FEATURE, z=0.1)
    elif k == "ember_crest":
        if back:
            return None
        for i, (x, y) in enumerate([(14.0, 4.2), (11.0, 3.2), (8.0, 4.4), (5.6, 6.6)]):
            r.poly([(x - 1.2, y + 2.4), (x + 1.2, y + 2.4), (x, y - 1.6)], FEATURE, z=i * 0.1, bevel=0.7)
            r.capsule((x, y + 1.6), (x, y - 0.6), 0.35, 0.2, GLOW, z=1, fixed=2)
    elif k == "ink_mask":
        if back:
            return None
        img = _blank()
        _px(img, [(x, y) for x in range(12, 19) for y in range(11, 15) if not (y == 14 and x > 16)], FEATURE, 1)
        _px(img, [(12, 15), (13, 15)], FEATURE, 0)
        return img
    elif k == "hollow_eyes":
        if back:
            return None
        img = _blank()
        _px(img, [(14, 11), (14, 12), (14, 13), (15, 14), (16, 14), (17, 14), (18, 12), (14, 14)], FEATURE, 1)
        return img
    elif k == "veil_mark":
        if back:
            return None
        img = _blank()
        _px(img, [(16, 4), (16, 5), (16, 6), (16, 7), (16, 8), (15, 15), (15, 16), (15, 17), (16, 9)], FEATURE, 2)
        _px(img, [(17, 6), (15, 6)], FEATURE, 1)
        return img
    else:
        return None
    return _res(r)
