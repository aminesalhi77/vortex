"""cs_clothes — tops, sleeves, bottoms, footwear, neckwear and belts (task 15b).

Drawn per fit (gender x build) from the same skeleton as the bodies, over the
widest race body of the fit (cs_body.cloth_fit), so every piece fits all six
races (doc D7). Colours are palette slots only: cloth_main 14, cloth_trim 15,
cloth_bottom 16, leather 17, metal 18.
"""
import math

import numpy as np

from cs_raster import Raster, to_index
from cs_body import cloth_fit, draw_torso, draw_arm, draw_leg, FITS
from cs_head import NECK_W, NECK_H, NECK_PIVOT, BELT_W, BELT_H, BELT_PIVOT

MAIN, TRIM, BOTTOM, LEATHER, METAL = 14, 15, 16, 17, 18

SLEEVES = {"wanderer_tunic": (0.62, MAIN), "delver_vest": (1.0, TRIM), "padded_jacket": (1.0, MAIN),
           "wrap_shirt": (0.82, MAIN), "robe_top": (1.0, MAIN), "sleeveless_jerkin": None}
HEM = {"wanderer_tunic": 6.5, "delver_vest": 3.5, "padded_jacket": 4.0, "wrap_shirt": 3.0, "robe_top": 9.0,
       "sleeveless_jerkin": 4.5}


def _spine(sk):
    p = sk.pose
    ang = p.lean + p.rot
    up = (math.sin(ang), -math.cos(ang))
    fwd = (math.cos(ang), math.sin(ang))
    pel = sk.j["pelvis"]

    def at(du, df):
        return (pel[0] + up[0] * du + fwd[0] * df, pel[1] + up[1] * du + fwd[1] * df)
    return at, ang


def _band(r, at, du0, du1, half, slot, z):
    """A strip across the torso between two heights along the spine."""
    pts = [at(du0, -half), at(du0, half), at(du1, half), at(du1, -half)]
    return r.poly(pts, slot, z=z, bevel=0.6)


def _res(r, **kw):
    slot, shade, _ = r.resolve(**kw)
    return slot, shade


def _folds(slot, shade, which, every=4, seed=0):
    ys, xs = np.nonzero(np.isin(slot, which))
    for y, x in zip(ys, xs):
        if (x + seed) % every == 0 and (y // 3) % 2 == 0 and shade[y, x] > 1:
            shade[y, x] -= 1


def top(kind, gender, build, sk):
    """-> {'top': idx, 'sleeve_front': idx|None, 'sleeve_back': idx|None} for one upper frame."""
    f = cloth_fit(gender, build, inflate=0.75)
    at, ang = _spine(sk)
    out = {}
    r = Raster(48, 72)
    base_slot = TRIM if kind == "delver_vest" else MAIN
    pid = draw_torso(r, sk, f, slot=base_slot, hunch_ok=False)
    hem = HEM[kind]
    w = f.pel_rx + 0.9
    flare = 1.6 if kind in ("wanderer_tunic", "robe_top") else 0.7
    if abs(math.sin(ang)) > 0.6:
        # body near horizontal (crawl, swim, roll): the hem hangs close to the hips
        hem = min(hem, 3.0)
        flare = 0.2
    # skirt of the garment around the pelvis
    r.poly([at(5.6, -f.abd_rx - 0.2), at(5.6, f.abd_rx + f.abd_fwd + 0.2), at(-hem, w + flare),
            at(-hem, -w - flare * 0.6)], base_slot, z=-0.1, part=pid, bevel=2.2)
    if kind == "wanderer_tunic":
        _band(r, at, -hem + 1.1, -hem - 0.4, w + flare + 0.6, TRIM, 1.0)            # hem
        # cross strap: front shoulder -> back hip
        a, b = at(17.6, 2.4), at(1.0, -f.pel_rx)
        r.capsule(a, b, 0.75, 0.75, LEATHER, z=2.0)
        r.ellipse(*at(9.0, 0.0 + 0.4), 0.7, 0.7, METAL, z=2.1)
        r.capsule(at(19.0, -1.4), at(19.2, 2.6), 0.9, 0.9, TRIM, z=1.5)             # neckline
    elif kind == "delver_vest":
        # vest panels over the shirt, open at the front
        vest = f.rib_rx + 0.4
        r.poly([at(18.6, -vest), at(18.6, 0.6), at(8.0, 1.2), at(-hem + 0.2, 1.4), at(-hem + 0.2, -w - 0.4),
                at(8.0, -vest - 0.2)], MAIN, z=1.0, bevel=1.6)
        r.poly([at(17.6, 2.2), at(16.0, vest + 0.2), at(-hem + 0.2, w + 0.6), at(-hem + 0.2, 3.0)], MAIN, z=1.0,
               bevel=1.2)
        r.capsule(at(6.0, 2.6), at(6.0, 4.2), 0.9, 0.9, LEATHER, z=1.2)            # pocket flap
    elif kind == "padded_jacket":
        r.capsule(at(19.2, -2.4), at(19.6, 2.8), 1.4, 1.4, TRIM, z=1.5)             # collar
        _band(r, at, -hem + 1.0, -hem - 0.2, w + 0.9, TRIM, 1.0)
    elif kind == "wrap_shirt":
        r.capsule(at(18.8, 2.4), at(6.0, -f.abd_rx), 0.55, 0.55, TRIM, z=1.0)       # the wrap edge
        _band(r, at, 6.0, 4.2, f.abd_rx + 1.0, TRIM, 1.1)                           # sash
        r.capsule(at(5.0, -f.abd_rx - 0.4), at(-1.0, -f.abd_rx - 1.6), 0.7, 0.4, TRIM, z=1.2)
    elif kind == "robe_top":
        r.capsule(at(19.0, -1.8), at(5.0, 2.8), 0.7, 0.7, TRIM, z=1.0)
        _band(r, at, -hem + 1.0, -hem - 0.3, w + flare + 0.6, TRIM, 1.0)
    elif kind == "sleeveless_jerkin":
        for i in range(3):
            y = 15.0 - i * 3.0
            r.capsule(at(y, 1.6), at(y - 1.6, 4.2), 0.35, 0.35, TRIM, z=1.0)
            r.capsule(at(y, 4.2), at(y - 1.6, 1.6), 0.35, 0.35, TRIM, z=1.0)
        r.capsule(at(19.0, -2.2), at(18.6, 2.6), 1.0, 1.0, MAIN, z=0.5)
    slot, shade = _res(r)
    _folds(slot, shade, [MAIN, TRIM], 5, 1)
    if kind == "padded_jacket":
        ys, xs = np.nonzero(slot == MAIN)
        for y, x in zip(ys, xs):
            if y % 4 == 0 and shade[y, x] > 1:
                shade[y, x] -= 1
    out["top"] = to_index(slot, shade)
    sl = SLEEVES[kind]
    for side in ("front", "back"):
        if sl is None:
            out["sleeve_" + side] = None
            continue
        length, s_slot = sl
        r = Raster(48, 72)
        wide = 0.9 if kind == "robe_top" else 0.0
        fs = cloth_fit(gender, build, inflate=0.6)
        if wide:
            fs = fs.__class__(**{**fs.__dict__, "farm_r0": fs.farm_r0 + 0.5, "farm_r1": fs.farm_r1 + wide + 0.5})
        draw_arm(r, sk, fs, side[0], 0.0, -1 if side == "back" else 0, slot=s_slot, hand=False, sleeve_to=length)
        if kind == "padded_jacket" or kind == "robe_top" or kind == "delver_vest":
            j = sk.j
            e, w_ = j["elbow_" + side[0]], j["wrist_" + side[0]]
            c = (w_[0] + (e[0] - w_[0]) * 0.18, w_[1] + (e[1] - w_[1]) * 0.18)
            r.capsule(c, w_, fs.farm_r1 + 0.2 + wide, fs.farm_r1 + 0.3 + wide, TRIM if kind != "delver_vest" else TRIM,
                      z=1.0, dark=-1 if side == "back" else 0)
        slot, shade = _res(r)
        _folds(slot, shade, [MAIN, TRIM], 4, 2)
        out["sleeve_" + side] = to_index(slot, shade)
    return out


def bottom(kind, gender, build, sk):
    f = cloth_fit(gender, build, inflate=0.55)
    j = sk.j
    r = Raster(48, 72)
    pel = j["pelvis"]
    if kind in ("trousers", "loose_pants", "shorts"):
        loose = 0.7 if kind == "loose_pants" else 0.0
        fl = f.__class__(**{**f.__dict__, "thigh_r0": f.thigh_r0 + loose, "thigh_r1": f.thigh_r1 + loose,
                            "calf_r0": f.calf_r0 + loose, "calf_r1": f.calf_r1 + loose * 1.6})
        for side, z, dk in (("b", 0.0, -1), ("f", 1.0, 0)):
            h, k, a = j["hip_" + side], j["knee_" + side], j["ankle_" + side]
            pid = r.capsule(h, k, fl.thigh_r0, fl.thigh_r1, BOTTOM, z=z, dark=dk)
            if kind != "shorts":
                end = a if kind == "loose_pants" else (k[0] + (a[0] - k[0]) * 0.96, k[1] + (a[1] - k[1]) * 0.96)
                r.capsule(k, end, fl.calf_r0, fl.calf_r1, BOTTOM, z=z + 0.1, dark=dk, part=pid)
        r.ellipse(pel[0], pel[1] + 0.4, f.pel_rx, f.pel_ry, BOTTOM, z=0.5, angle=sk.pose.rot)
        if kind == "shorts":
            # cut the legs above the knee
            for side in ("b", "f"):
                h, k = j["hip_" + side], j["knee_" + side]
                dx, dy = k[0] - h[0], k[1] - h[1]
                L2 = dx * dx + dy * dy
                cutx, cuty = h[0] + dx * 0.62, h[1] + dy * 0.62
                def far(X, Y, h=h, dx=dx, dy=dy, L2=L2):
                    t = ((X - h[0]) * dx + (Y - h[1]) * dy) / L2
                    perp = np.abs((X - h[0]) * (-dy) + (Y - h[1]) * dx) / math.sqrt(L2)
                    return (t > 0.62) & (perp < 6.0)
                r.erase(far)
        if kind == "loose_pants":
            for side in ("b", "f"):
                a = j["ankle_" + side]
                r.ellipse(a[0], a[1] - 0.4, fl.calf_r1 + 0.6, 1.2, BOTTOM, z=1.5 if side == "f" else 0.2,
                          dark=-1 if side == "b" else 0)
    elif kind in ("skirt", "long_robe"):
        kb, kf = j["knee_b"], j["knee_f"]
        if kind == "skirt":
            lo_b, lo_f = (kb[0] - 1.6, kb[1] + 0.8), (kf[0] + 2.0, kf[1] + 0.8)
        else:
            ab, af = j["ankle_b"], j["ankle_f"]
            lo_b, lo_f = (ab[0] - 2.2, ab[1] - 1.0), (af[0] + 2.4, af[1] - 1.0)
        top_b = (pel[0] - f.pel_rx, pel[1] - 2.6)
        top_f = (pel[0] + f.pel_rx + 0.4, pel[1] - 2.6)
        r.poly([top_b, top_f, (top_f[0] + 0.8, pel[1] + 3.0), lo_f, lo_b, (top_b[0] - 0.8, pel[1] + 3.0)], BOTTOM,
               z=0.0, bevel=2.6)
        # a centre fold
        r.capsule((pel[0] + 0.5, pel[1] + 3.0), ((lo_b[0] + lo_f[0]) / 2, (lo_b[1] + lo_f[1]) / 2 - 0.5), 0.4, 0.6,
                  BOTTOM, z=0.5, light_bias=-0.22)
        r.ellipse(pel[0], pel[1] + 0.2, f.pel_rx + 0.2, f.pel_ry, BOTTOM, z=0.1)
    slot, shade = _res(r)
    _folds(slot, shade, [BOTTOM], 5, 3)
    return to_index(slot, shade)


def footwear(kind, gender, build, sk):
    if kind == "barefoot":
        return None
    f = cloth_fit(gender, build, inflate=0.45)
    j = sk.j
    r = Raster(48, 72)
    for side, z, dk in (("b", 0.0, -1), ("f", 1.0, 0)):
        k, a = j["knee_" + side], j["ankle_" + side]
        heel, toe = j["heel_" + side], j["toe_" + side]
        if kind == "tall_boots":
            t0 = 0.22
            st = (k[0] + (a[0] - k[0]) * t0, k[1] + (a[1] - k[1]) * t0)
            pid = r.capsule(st, a, f.calf_r0 + 0.15, f.calf_r1 + 0.25, LEATHER, z=z, dark=dk)
            # turned-down cuff
            c1 = (k[0] + (a[0] - k[0]) * (t0 + 0.12), k[1] + (a[1] - k[1]) * (t0 + 0.12))
            r.capsule(st, c1, f.calf_r0 + 0.55, f.calf_r0 + 0.45, LEATHER, z=z + 0.3, dark=dk, light_bias=0.12)
        elif kind == "short_boots":
            st = (k[0] + (a[0] - k[0]) * 0.72, k[1] + (a[1] - k[1]) * 0.72)
            pid = r.capsule(st, a, f.calf_r1 + 0.55, f.calf_r1 + 0.35, LEATHER, z=z, dark=dk)
        else:  # foot wraps
            st = (k[0] + (a[0] - k[0]) * 0.8, k[1] + (a[1] - k[1]) * 0.8)
            pid = r.capsule(st, a, f.calf_r1 + 0.25, f.calf_r1 + 0.2, LEATHER, z=z, dark=dk)
        r.capsule(heel, toe, f.foot_r + 0.55, f.foot_r + 0.25, LEATHER, z=z + 0.2, dark=dk, part=pid)
        if kind != "foot_wraps":
            # sole
            r.capsule((heel[0] - 0.2, heel[1] + 1.0), (toe[0] + 0.2, toe[1] + 0.8), 0.55, 0.5, LEATHER, z=z + 0.4,
                      dark=dk, light_bias=-0.35)
    slot, shade = _res(r)
    if kind == "foot_wraps":
        ys, xs = np.nonzero(slot == LEATHER)
        for y, x in zip(ys, xs):
            if (x + y) % 3 == 0 and shade[y, x] > 0:
                shade[y, x] -= 1
    return to_index(slot, shade)


# ------------------------------------------------------------------ anchored pieces
def neckwear(kind, build, sway):
    """Neck-anchor image 24x24, pivot (12, 8). The neck anchor is the base of the neck."""
    if kind == "none":
        return None
    fw = {"skinny": -0.4, "average": 0.0, "muscular": 0.5, "fat": 0.7}[build]
    px, py = NECK_PIVOT[0] + 0.5, NECK_PIVOT[1] + 0.5
    dx = -1.4 if sway == "trail" else 0.0
    r = Raster(NECK_W, NECK_H)
    if kind == "neckerchief":
        r.capsule((px - 3.0 - fw, py - 0.8), (px + 3.2 + fw, py - 0.4), 1.3, 1.3, TRIM, z=0)
        r.poly([(px + 0.6, py - 0.4), (px + 4.0 + fw, py - 0.2), (px + 2.6 + fw * 0.5 + dx * 0.3, py + 4.4)], TRIM,
               z=1, bevel=1.2)
    elif kind == "scarf":
        r.capsule((px - 3.4 - fw, py - 1.4), (px + 3.4 + fw, py - 0.8), 1.9 + fw * 0.3, 1.9 + fw * 0.3, TRIM, z=0)
        r.capsule((px - 2.8 - fw, py + 0.2), (px - 4.6 - fw + dx * 2.2, py + 7.6 + dx * -0.8), 1.4, 1.1, TRIM, z=0.5,
                  light_bias=-0.05)
        r.capsule((px - 4.6 - fw + dx * 2.2, py + 7.6 + dx * -0.8), (px - 4.8 - fw + dx * 3.0, py + 8.6), 1.1, 1.2,
                  TRIM, z=0.6, light_bias=0.1)
    elif kind == "cowl":
        r.ellipse(px, py + 0.6, 5.4 + fw, 3.0 + fw * 0.4, TRIM, z=0)
        r.ellipse(px - 0.6, py - 1.6, 4.0 + fw, 1.8, TRIM, z=0.2, light_bias=0.1)
    slot, shade = _res(r)
    _folds(slot, shade, [TRIM], 3, 1)
    return to_index(slot, shade)


def belt(kind, gender, build):
    """Hip-anchor image 24x14, pivot (12, 7). The hip anchor is the pelvis centre."""
    if kind == "none":
        return None
    f = cloth_fit(gender, build, inflate=0.6)
    px, py = BELT_PIVOT[0] + 0.5, BELT_PIVOT[1] + 0.5 - 3.4
    w = f.pel_rx + 0.3
    r = Raster(BELT_W, BELT_H)
    if kind == "buckle_belt":
        r.poly([(px - w, py - 1.0), (px + w + 0.3, py - 1.3), (px + w + 0.3, py + 0.9), (px - w, py + 1.1)], LEATHER,
               bevel=0.6)
        r.poly([(px + w - 2.2, py - 1.5), (px + w + 0.6, py - 1.6), (px + w + 0.6, py + 1.3), (px + w - 2.2, py + 1.4)],
               METAL, z=1, bevel=0.5)
        r.ellipse(px + w - 0.8, py, 0.5, 0.6, LEATHER, z=2)
    elif kind == "sash":
        r.poly([(px - w - 0.2, py - 1.6), (px + w + 0.4, py - 1.9), (px + w + 0.4, py + 1.4), (px - w - 0.2, py + 1.6)],
               TRIM, bevel=1.0)
        r.capsule((px - w + 0.4, py + 0.6), (px - w - 1.4, py + 5.4), 1.1, 0.7, TRIM, z=1)
        r.ellipse(px - w + 0.6, py, 1.2, 1.2, TRIM, z=1.5, light_bias=0.1)
    elif kind == "rope_belt":
        r.capsule((px - w, py), (px + w + 0.3, py - 0.2), 0.8, 0.8, TRIM)
        r.ellipse(px + w - 1.4, py + 0.2, 1.0, 1.0, TRIM, z=1, light_bias=0.15)
        r.capsule((px + w - 1.4, py + 0.8), (px + w - 0.8, py + 4.6), 0.5, 0.4, TRIM, z=1.2)
    slot, shade = _res(r)
    if kind == "rope_belt":
        ys, xs = np.nonzero(slot == TRIM)
        for y, x in zip(ys, xs):
            if (x + y) % 2 == 0 and shade[y, x] > 0:
                shade[y, x] -= 1
    return to_index(slot, shade)
