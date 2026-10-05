"""cs_armor — armor base shapes for the character rig (armor pack v2, task 38).

Armor draws on the same skeleton as the body and clothes, in palette slots
22-29 (doc §2.2 reserved): helmet 22/23, chest 24/25, legs 26/27, boots 28/29
(main / accent). A set's colours are two 6-shade ramps per piece, so one base
shape serves every set of a class style; the set bonus art stays in task 39.

Styles (one per class): plate (warrior), robe (mage), leather (ranger),
wraps (summoner). Per style: chest torso + both arms, legs, boots for each of
the 8 fits, and one helmet. 4 x (3 slots x 8 fits) = 96 strips + 4 helmets.
"""
import math

import numpy as np

from cs_raster import Raster, to_index
from cs_body import cloth_fit, draw_torso, draw_arm
from cs_head import HAIR_W, HAIR_H, HOFF, SKULL_C

STYLES = ["plate", "robe", "leather", "wraps"]
CLASS_STYLE = {"warrior": "plate", "mage": "robe", "ranger": "leather", "summoner": "wraps"}
HELMETS = {"plate": "helm", "robe": "hood", "leather": "cowl", "wraps": "circlet"}
HAIR_MODE = {"helm": "hidden", "hood": "partial", "cowl": "partial", "circlet": "full"}
SLOTS = {"helmet": (22, 23), "chest": (24, 25), "legs": (26, 27), "boots": (28, 29)}


def _spine(sk):
    p = sk.pose
    ang = p.lean + p.rot
    up = (math.sin(ang), -math.cos(ang))
    fwd = (math.cos(ang), math.sin(ang))
    pel = sk.j["pelvis"]
    return (lambda du, df: (pel[0] + up[0] * du + fwd[0] * df, pel[1] + up[1] * du + fwd[1] * df)), ang


def _ridges(slot, shade, s_main, every=3):
    ys, xs = np.nonzero(slot == s_main)
    for y, x in zip(ys, xs):
        if y % every == 0 and shade[y, x] > 1:
            shade[y, x] -= 1


def chest(style, gender, build, sk):
    M, A = SLOTS["chest"]
    infl = {"plate": 1.15, "robe": 0.9, "leather": 0.95, "wraps": 0.85}[style]
    f = cloth_fit(gender, build, inflate=infl)
    at, ang = _spine(sk)
    r = Raster(48, 72)
    pid = draw_torso(r, sk, f, slot=M, hunch_ok=False)
    hem = {"plate": 3.0, "robe": 10.0, "leather": 5.0, "wraps": 4.0}[style]
    if abs(math.sin(ang)) > 0.6:
        hem = min(hem, 3.0)
    w = f.pel_rx + 0.8
    r.poly([at(5.6, -f.abd_rx - 0.2), at(5.6, f.abd_rx + f.abd_fwd + 0.2), at(-hem, w + 1.2), at(-hem, -w - 0.8)],
           M, z=-0.1, part=pid, bevel=2.0)
    if style == "plate":
        r.capsule(at(19.0, -2.6), at(19.4, 2.8), 1.5, 1.5, A, z=1.0)           # gorget
        r.capsule(at(4.6, -f.abd_rx - 0.4), at(4.4, f.abd_rx + f.abd_fwd + 0.6), 0.9, 0.9, A, z=1.0)  # belt line
        r.ellipse(*at(12.0, f.rib_rx * 0.5), 1.4, 1.6, A, z=1.1)              # chest boss
    elif style == "robe":
        r.capsule(at(19.0, -1.6), at(4.6, 3.6), 0.9, 0.9, A, z=1.0)
        r.poly([at(-hem + 1.4, -w - 0.8), at(-hem + 1.4, w + 1.2), at(-hem, w + 1.3), at(-hem, -w - 0.9)], A, z=1.0,
               bevel=0.5)
        r.capsule(at(6.0, -f.abd_rx - 0.2), at(6.0, f.abd_rx + f.abd_fwd), 0.8, 0.8, A, z=1.1)
    elif style == "leather":
        for k in range(3):
            r.capsule(at(16.0 - k * 4.0, -f.rib_rx * 0.8), at(15.0 - k * 4.0, f.rib_rx * 0.9), 0.45, 0.45, A, z=1.0)
        r.capsule(at(18.6, 2.2), at(2.0, -f.pel_rx), 0.8, 0.8, A, z=1.2)       # baldric
    else:  # wraps
        for k in range(4):
            r.capsule(at(17.0 - k * 3.6, -f.rib_rx), at(15.4 - k * 3.6, f.rib_rx + 0.4), 0.55, 0.55, A, z=1.0)
        r.ellipse(*at(9.0, f.rib_rx * 0.7), 1.2, 1.2, A, z=1.2)
    slot, shade, _ = r.resolve()
    if style == "plate":
        _ridges(slot, shade, M, 4)
    out = {"chest": to_index(slot, shade)}
    for side in ("front", "back"):
        r = Raster(48, 72)
        fs = cloth_fit(gender, build, inflate=infl * 0.8)
        dk = -1 if side == "back" else 0
        length = {"plate": 1.0, "robe": 1.0, "leather": 0.6, "wraps": 0.85}[style]
        draw_arm(r, sk, fs, side[0], 0.0, dk, slot=M, hand=False, sleeve_to=length)
        j = sk.j
        s = j["shoulder_" + side[0]]
        if style == "plate":
            r.ellipse(s[0], s[1] + 0.2, fs.delt_r + 1.1, fs.delt_r + 0.6, M, z=1.0, dark=dk)     # pauldron
            r.capsule((s[0] - fs.delt_r - 0.6, s[1] + 1.8), (s[0] + fs.delt_r + 0.6, s[1] + 1.8), 0.6, 0.6, A, z=1.1,
                      dark=dk)
        elif style == "leather":
            r.ellipse(s[0], s[1] + 0.4, fs.delt_r + 0.6, fs.delt_r + 0.2, A, z=1.0, dark=dk)
        e, w_ = j["elbow_" + side[0]], j["wrist_" + side[0]]
        if length >= 0.99:
            c = (w_[0] + (e[0] - w_[0]) * 0.25, w_[1] + (e[1] - w_[1]) * 0.25)
            r.capsule(c, w_, fs.farm_r1 + 0.35, fs.farm_r1 + 0.45, A, z=1.2, dark=dk)
        slot, shade, _ = r.resolve()
        out["arm_" + side] = to_index(slot, shade)
    return out


def legs(style, gender, build, sk):
    M, A = SLOTS["legs"]
    f = cloth_fit(gender, build, inflate=0.85)
    j = sk.j
    r = Raster(48, 72)
    pel = j["pelvis"]
    for side, z, dk in (("b", 0.0, -1), ("f", 1.0, 0)):
        h, k, a = j["hip_" + side], j["knee_" + side], j["ankle_" + side]
        pid = r.capsule(h, k, f.thigh_r0, f.thigh_r1, M, z=z, dark=dk)
        r.capsule(k, (k[0] + (a[0] - k[0]) * 0.9, k[1] + (a[1] - k[1]) * 0.9), f.calf_r0, f.calf_r1, M, z=z + 0.1,
                  dark=dk, part=pid)
        if style in ("plate", "leather"):
            r.ellipse(k[0] + 0.6, k[1], 1.9, 1.7, A, z=z + 0.3, dark=dk)                         # knee cop
        if style == "wraps":
            for t in (0.3, 0.55, 0.8):
                q = (h[0] + (k[0] - h[0]) * t, h[1] + (k[1] - h[1]) * t)
                r.capsule((q[0] - f.thigh_r1, q[1] - 0.6), (q[0] + f.thigh_r1, q[1] + 0.6), 0.4, 0.4, A, z=z + 0.3,
                          dark=dk)
    r.ellipse(pel[0], pel[1] + 0.4, f.pel_rx, f.pel_ry, M, z=0.5, angle=sk.pose.rot)
    if style == "robe":
        kb, kf = j["knee_b"], j["knee_f"]
        r.poly([(pel[0] - f.pel_rx, pel[1] - 2), (pel[0] + f.pel_rx, pel[1] - 2), (kf[0] + 2.4, kf[1] + 3.0),
                (kb[0] - 2.0, kb[1] + 3.0)], M, z=2.0, bevel=2.0)
        r.capsule((kb[0] - 2.0, kb[1] + 2.6), (kf[0] + 2.4, kf[1] + 2.6), 0.7, 0.7, A, z=2.1)
    slot, shade, _ = r.resolve()
    if style == "plate":
        _ridges(slot, shade, M, 4)
    return to_index(slot, shade)


def boots(style, gender, build, sk):
    M, A = SLOTS["boots"]
    f = cloth_fit(gender, build, inflate=0.75)
    j = sk.j
    r = Raster(48, 72)
    for side, z, dk in (("b", 0.0, -1), ("f", 1.0, 0)):
        k, a = j["knee_" + side], j["ankle_" + side]
        heel, toe = j["heel_" + side], j["toe_" + side]
        top_t = {"plate": 0.15, "robe": 0.75, "leather": 0.3, "wraps": 0.55}[style]
        st = (k[0] + (a[0] - k[0]) * top_t, k[1] + (a[1] - k[1]) * top_t)
        pid = r.capsule(st, a, f.calf_r0 + 0.2, f.calf_r1 + 0.35, M, z=z, dark=dk)
        r.capsule(heel, (toe[0] + 0.4, toe[1]), f.foot_r + 0.75, f.foot_r + 0.45, M, z=z + 0.2, dark=dk, part=pid)
        r.capsule((heel[0] - 0.2, heel[1] + 1.0), (toe[0] + 0.5, toe[1] + 0.8), 0.6, 0.55, A, z=z + 0.4, dark=dk)
        if style == "plate":
            r.capsule(st, (st[0] + 0.3, st[1] + 1.4), f.calf_r0 + 0.8, f.calf_r0 + 0.6, A, z=z + 0.3, dark=dk)
        elif style == "wraps":
            for t in (0.25, 0.6):
                q = (st[0] + (a[0] - st[0]) * t, st[1] + (a[1] - st[1]) * t)
                r.capsule((q[0] - 2.0, q[1] - 0.6), (q[0] + 2.0, q[1] + 0.6), 0.4, 0.4, A, z=z + 0.3, dark=dk)
    slot, shade, _ = r.resolve()
    return to_index(slot, shade)


def helmet(shape):
    """Hair-space image (32 x 40, pivot = the hair pivot)."""
    M, A = SLOTS["helmet"]
    r = Raster(HAIR_W, HAIR_H)
    cx, cy = SKULL_C[0] + HOFF[0], SKULL_C[1] + HOFF[1]
    if shape == "helm":
        r.ellipse(cx, cy - 0.4, 8.6, 8.4, M, clip=lambda X, Y: ~((X > cx + 4.2) & (Y > cy - 1.2) & (Y < cy + 3.6)))
        r.capsule((cx - 8.0, cy + 0.4), (cx + 8.6, cy - 1.4), 1.0, 1.0, A, z=1)                 # brow band
        r.capsule((cx + 1.0, cy - 8.8), (cx - 6.0, cy - 5.0), 1.3, 0.8, A, z=1)                 # crest
        r.poly([(cx + 4.4, cy + 3.4), (cx + 8.4, cy + 3.0), (cx + 7.6, cy + 7.0), (cx + 4.0, cy + 6.4)], M, z=0.5,
               bevel=1.0)                                                                        # cheek guard
    elif shape == "hood":
        r.ellipse(cx - 0.6, cy - 0.2, 9.2, 9.0, M, clip=lambda X, Y: ~((X > cx + 2.6) & (Y > cy - 3.4)))
        r.poly([(cx - 9.0, cy + 2.0), (cx - 2.0, cy + 6.0), (cx - 1.0, cy + 12.0), (cx - 9.6, cy + 11.6)], M, z=-0.2,
               bevel=1.6)
        r.capsule((cx + 3.2, cy - 7.6), (cx + 4.4, cy + 4.6), 0.8, 0.8, A, z=1)                 # hem
    elif shape == "cowl":
        r.ellipse(cx - 0.4, cy - 0.6, 8.6, 8.2, M, clip=lambda X, Y: ~((X > cx + 3.4) & (Y > cy - 2.6)) & (Y < cy + 7.0))
        r.capsule((cx - 6.0, cy + 7.6), (cx + 5.0, cy + 8.6), 1.6, 1.4, M, z=0.5)               # neck wrap
        r.capsule((cx + 4.0, cy - 6.6), (cx + 4.8, cy + 2.6), 0.6, 0.6, A, z=1)
    else:  # circlet
        r.capsule((cx - 7.4, cy - 1.0), (cx + 7.6, cy - 3.2), 0.7, 0.7, M)
        r.poly([(cx + 4.0, cy - 3.6), (cx + 6.6, cy - 4.0), (cx + 5.4, cy - 8.0)], A, z=1, bevel=0.6)
        r.ellipse(cx + 5.4, cy - 4.4, 0.9, 0.9, 21, z=2, fixed=2)
    slot, shade, _ = r.resolve()
    return to_index(slot, shade)
