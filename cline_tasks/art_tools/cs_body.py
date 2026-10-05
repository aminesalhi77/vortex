"""cs_body — race bodies, fits and skin patterns (task 15b).

A *fit* is gender x build (8 of them). Clothing is drawn per fit and shared by
every race (doc D7); a race body is the fit plus small race proportions that
never move an anchor by more than 1 px (doc §6.2).
"""
import math
from dataclasses import dataclass, replace

import numpy as np

from cs_raster import Raster
from cs_pose import solve

GENDERS = ["male", "female"]
BUILDS = ["skinny", "average", "muscular", "fat"]
RACES = ["human", "hollin", "vessari", "murrow", "cindrel", "hushed"]
SKIN, PAT_A = 1, 2
HAND, WRIST = 12, 13
GLOW, FEATURE = 21, 20


@dataclass
class Fit:
    rib_rx: float = 5.0          # rib cage half-depth (side view "width")
    rib_ry: float = 6.6
    abd_rx: float = 4.3          # abdomen
    abd_ry: float = 4.2
    abd_fwd: float = 0.3
    pel_rx: float = 4.7          # pelvis / hips
    pel_ry: float = 3.6
    bust: float = 0.0            # female chest
    belly: float = 0.0           # fat belly
    neck_r: float = 1.9
    thigh_r0: float = 2.9
    thigh_r1: float = 2.15
    calf_r0: float = 2.25
    calf_r1: float = 1.45
    foot_r: float = 1.35
    delt_r: float = 2.35         # shoulder cap
    uarm_r0: float = 2.0
    uarm_r1: float = 1.65
    farm_r0: float = 1.7
    farm_r1: float = 1.3
    hand_r: float = 1.65
    arm_scale: float = 1.0
    square: float = 0.0          # Cindrel: squared shoulders
    hunch: float = 0.0           # Murrow


FITS = {
    ("male", "average"): Fit(),
    ("male", "skinny"): Fit(rib_rx=4.2, rib_ry=6.4, abd_rx=3.5, pel_rx=4.0, neck_r=1.6, thigh_r0=2.35, thigh_r1=1.8,
                            calf_r0=1.85, calf_r1=1.25, delt_r=1.85, uarm_r0=1.6, uarm_r1=1.35, farm_r0=1.4, farm_r1=1.15),
    ("male", "muscular"): Fit(rib_rx=5.9, rib_ry=7.0, abd_rx=4.6, pel_rx=4.9, neck_r=2.35, thigh_r0=3.3, thigh_r1=2.4,
                              calf_r0=2.6, calf_r1=1.6, delt_r=3.0, uarm_r0=2.55, uarm_r1=2.0, farm_r0=2.15, farm_r1=1.5,
                              hand_r=1.8),
    ("male", "fat"): Fit(rib_rx=5.8, rib_ry=6.8, abd_rx=6.1, abd_ry=5.0, abd_fwd=1.4, pel_rx=5.6, pel_ry=4.0, belly=1.0,
                         neck_r=2.4, thigh_r0=3.4, thigh_r1=2.5, calf_r0=2.6, calf_r1=1.7, delt_r=2.7, uarm_r0=2.4,
                         uarm_r1=2.0, farm_r0=2.0, farm_r1=1.5, hand_r=1.8),
    ("female", "average"): Fit(rib_rx=4.5, rib_ry=6.3, abd_rx=3.7, pel_rx=5.1, pel_ry=3.9, bust=1.0, neck_r=1.7,
                               thigh_r0=3.0, thigh_r1=2.05, calf_r0=2.1, calf_r1=1.3, delt_r=2.0, uarm_r0=1.75,
                               uarm_r1=1.45, farm_r0=1.5, farm_r1=1.15, hand_r=1.5),
    ("female", "skinny"): Fit(rib_rx=3.9, rib_ry=6.1, abd_rx=3.2, pel_rx=4.5, pel_ry=3.6, bust=0.7, neck_r=1.5,
                              thigh_r0=2.5, thigh_r1=1.75, calf_r0=1.8, calf_r1=1.15, delt_r=1.7, uarm_r0=1.5,
                              uarm_r1=1.25, farm_r0=1.3, farm_r1=1.05, hand_r=1.4),
    ("female", "muscular"): Fit(rib_rx=5.2, rib_ry=6.7, abd_rx=4.1, pel_rx=5.2, pel_ry=3.9, bust=0.9, neck_r=2.0,
                                thigh_r0=3.3, thigh_r1=2.3, calf_r0=2.45, calf_r1=1.45, delt_r=2.6, uarm_r0=2.2,
                                uarm_r1=1.8, farm_r0=1.9, farm_r1=1.35, hand_r=1.6),
    ("female", "fat"): Fit(rib_rx=5.4, rib_ry=6.6, abd_rx=5.6, abd_ry=4.9, abd_fwd=1.2, pel_rx=6.0, pel_ry=4.3, bust=1.25,
                           belly=0.8, neck_r=2.1, thigh_r0=3.6, thigh_r1=2.5, calf_r0=2.5, calf_r1=1.6, delt_r=2.4,
                           uarm_r0=2.25, uarm_r1=1.85, farm_r0=1.85, farm_r1=1.35, hand_r=1.65),
}

# Race proportions on top of the fit. Small on purpose: the anchors stay shared.
RACE_MOD = {
    "human": {},
    "hollin": {"rib_rx": 0.7, "delt_r": 0.55, "neck_r": 0.6, "uarm_r0": 0.3, "uarm_r1": 0.3, "farm_r0": 0.35,
               "farm_r1": 0.3, "hand_r": 0.25, "thigh_r0": 0.3, "calf_r0": 0.35, "calf_r1": 0.3, "pel_rx": 0.3},
    "vessari": {"rib_rx": -0.4, "abd_rx": -0.35, "delt_r": -0.25, "neck_r": -0.25, "uarm_r0": -0.25, "uarm_r1": -0.2,
                "farm_r0": -0.2, "farm_r1": -0.15, "thigh_r0": -0.3, "thigh_r1": -0.2, "calf_r0": -0.25, "calf_r1": -0.15},
    "murrow": {"abd_rx": 0.6, "abd_fwd": 0.4, "pel_rx": 0.4, "delt_r": -0.1, "uarm_r1": 0.05, "hand_r": 0.2,
               "arm_scale": 0.06, "hunch": 1.0},
    "cindrel": {"rib_rx": 0.3, "delt_r": 0.25, "farm_r0": 0.45, "farm_r1": 0.35, "hand_r": 0.2, "square": 1.0},
    "hushed": {"rib_rx": -0.45, "abd_rx": -0.45, "pel_rx": -0.3, "delt_r": -0.3, "uarm_r0": -0.3, "uarm_r1": -0.25,
               "farm_r0": -0.25, "farm_r1": -0.2, "thigh_r0": -0.35, "thigh_r1": -0.25, "calf_r0": -0.3,
               "calf_r1": -0.2, "neck_r": -0.2},
}


SCALE_R = 1.36      # global chunkiness (Terraria-like stocky limbs)
SCALE_TORSO = 1.24


def _scaled(f):
    kw = {}
    for k in f.__dataclass_fields__:
        v = getattr(f, k)
        if k in ("arm_scale", "square", "hunch", "bust", "belly"):
            continue
        if k.startswith(("rib", "abd", "pel")):
            kw[k] = v * SCALE_TORSO if not k.endswith("fwd") else v
        else:
            kw[k] = v * SCALE_R
    return replace(f, **kw)


def race_fit(race, gender, build):
    f = _scaled(FITS[(gender, build)])
    mods = RACE_MOD.get(race, {})
    kw = {}
    for k, v in mods.items():
        kw[k] = getattr(f, k) + v
    return replace(f, **kw)


def cloth_fit(gender, build, inflate=0.0):
    """The widest race body of a fit: clothing is drawn over this so it fits every race."""
    f = _scaled(FITS[(gender, build)])
    kw = {}
    for k in f.__dataclass_fields__:
        if k in ("arm_scale", "square", "hunch", "bust", "belly"):
            continue
        base = getattr(f, k)
        kw[k] = max(base + RACE_MOD[r].get(k, 0.0) for r in RACES) + inflate
    return replace(f, **kw)


# ------------------------------------------------------------------ patterns
def _hash(ix, iy, seed):
    h = (ix * 374761393 + iy * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def vnoise(x, y, scale, seed):
    u, v = x / scale, y / scale
    ix, iy = np.floor(u).astype(np.int64), np.floor(v).astype(np.int64)
    fu, fv = u - ix, v - iy
    fu = fu * fu * (3 - 2 * fu)
    fv = fv * fv * (3 - 2 * fv)
    a = _hash(ix, iy, seed)
    b = _hash(ix + 1, iy, seed)
    c = _hash(ix, iy + 1, seed)
    d = _hash(ix + 1, iy + 1, seed)
    return a * (1 - fu) * (1 - fv) + b * fu * (1 - fv) + c * (1 - fu) * fv + d * fu * fv


def dots(x, y, cell, density, seed, r=0.45):
    """Sparse round dots on a jittered grid (in local px)."""
    ix, iy = np.floor(x / cell).astype(np.int64), np.floor(y / cell).astype(np.int64)
    on = _hash(ix, iy, seed) < density
    jx = _hash(ix, iy, seed + 1) * 0.6 + 0.2
    jy = _hash(ix, iy, seed + 2) * 0.6 + 0.2
    dx = x / cell - ix - jx
    dy = y / cell - iy - jy
    return on & (dx * dx + dy * dy < (r / cell * 2) ** 2)


def lines(x, y, scale, width, seed):
    n = vnoise(x, y, scale, seed)
    return np.abs(n - 0.5) < width


def facets(x, y, size, seed):
    # triangle-ish cells; alternate cells lit
    u = x / size + y / (size * 2)
    v = y / size
    iu, iv = np.floor(u).astype(np.int64), np.floor(v).astype(np.int64)
    tri = (u - iu) + (v - iv) > 1
    return ((iu + iv + tri.astype(np.int64)) % 2 == 0) & (_hash(iu, iv, seed) < 0.7)


def scales(x, y, size):
    row = np.floor(y / size).astype(np.int64)
    xx = x / size + 0.5 * (row % 2)
    fx = xx - np.floor(xx)
    fy = y / size - row
    return (fx - 0.5) ** 2 + (fy - 0.15) ** 2 > 0.2


def pattern_field(race, x, y, part_seed=0):
    """-> int8 array: 0 none, 1/2/3 = the race's patterns a/b/c (disjoint)."""
    s = part_seed * 7 + 3
    a = b = c = None
    if race == "human":
        a = np.zeros(x.shape, dtype=bool)                                   # clear
        b = dots(x, y, 2.3, 0.22, s + 11, r=0.42)                           # freckled
        c = lines(x * 1.0, y * 3.0, 4.0, 0.035, s + 13)                     # weathered
    elif race == "hollin":
        a = lines(x, y, 5.5, 0.04, s + 21)                                   # seamed
        b = dots(x, y, 2.6, 0.30, s + 23, r=0.5)                            # veined flecks
        c = dots(x, y, 2.0, 0.2, s + 25, r=0.4)                             # pitted
    elif race == "vessari":
        a = dots(x, y, 4.0, 0.08, s + 31, r=0.4)                            # clear: rare glints
        b = facets(x, y, 3.4, s + 33)                                       # faceted
        c = vnoise(x, y, 3.0, s + 35) > 0.66                                # clouded
    elif race == "murrow":
        a = lines(x * 2.2, y, 4.5, 0.045, s + 41)                           # threaded
        b = dots(x, y, 3.0, 0.38, s + 43, r=0.62)                           # spotted
        c = vnoise(x, y, 2.4, s + 45) > 0.63                                # mottled
    elif race == "cindrel":
        a = lines(x, y, 4.0, 0.05, s + 51)                                  # cracked
        b = scales(x, y, 2.2)                                               # ash-scaled
        c = dots(x, y, 2.4, 0.25, s + 55, r=0.42)                           # ember freckles
    elif race == "hushed":
        a = lines(x * 1.6, y * 0.8, 3.5, 0.04, s + 61)                      # ink-veined
        b = np.zeros(x.shape, dtype=bool)                                   # clear pale
        c = vnoise(x, y, 3.5, s + 65) < 0.27                                # hollow shadows
    out = np.zeros(x.shape, dtype=np.int8)
    out[c] = 3
    out[b] = 2
    out[a] = 1
    return out


def apply_patterns(slot, shade, part_local, race):
    """Skin pixels of shade 2-4 inside a pattern mask move to pattern slot a/b/c, shade - 2.

    part_local: (u, v, seed) arrays per pixel in body-local px, so patterns stick to a limb.
    """
    u, v, seed = part_local
    m = (slot == SKIN) & (shade >= 2) & (shade <= 4)
    if not m.any():
        return
    f = np.zeros(slot.shape, dtype=np.int8)
    for sd in np.unique(seed[m]):
        mm = m & (seed == sd)
        f[mm] = pattern_field(race, u[mm], v[mm], int(sd))[...]
    sel = m & (f > 0)
    slot[sel] = PAT_A - 1 + f[sel]
    shade[sel] = shade[sel] - 2


# ------------------------------------------------------------------ body drawing
def _local_coords(rast, sk, kind):
    """Per-sample body-local coordinates (for patterns): rotate into the torso frame."""
    j = sk.j
    if kind == "torso":
        ox, oy = j["pelvis"]
        a = -sk.pose.lean - sk.pose.rot
        ca, sa = math.cos(a), math.sin(a)
        X, Y = rast.X - ox, rast.Y - oy
        return X * ca - Y * sa, X * sa + Y * ca
    return rast.X, rast.Y


def draw_leg(r, sk, f, side, z, dark, slot=SKIN, inflate=0.0, foot=True, stop=None):
    j = sk.j
    h, k, a = j["hip_" + side], j["knee_" + side], j["ankle_" + side]
    pid = r.capsule(h, k, f.thigh_r0 + inflate, f.thigh_r1 + inflate, slot, z=z, dark=dark)
    r.capsule(k, a, f.calf_r0 + inflate, f.calf_r1 + inflate, slot, z=z + 0.1, dark=dark, part=pid)
    if foot:
        r.capsule(j["heel_" + side], j["toe_" + side], f.foot_r + 0.25 + inflate, f.foot_r - 0.1 + inflate, slot,
                  z=z + 0.2, dark=dark, part=pid)
    return pid


def draw_torso(r, sk, f, slot=SKIN, inflate=0.0, z=0.0, include_pelvis=False, top=None, bottom=None,
               hunch_ok=True):
    """Rib cage + abdomen (+ pelvis). Ellipses along the spine, so lean and roll just work."""
    j, p = sk.j, sk.pose
    ang = p.lean + p.rot
    up = (math.sin(ang), -math.cos(ang))
    fwd = (math.cos(ang), math.sin(ang))
    pel = j["pelvis"]

    def at(du, df):
        return pel[0] + up[0] * du + fwd[0] * df, pel[1] + up[1] * du + fwd[1] * df
    hunch = f.hunch if hunch_ok else 0.0
    cx, cy = at(13.0 + p.chest_rise * 0.5, 0.3 + 0.5 * hunch)
    pid = r.ellipse(cx, cy, f.rib_rx + inflate, f.rib_ry + inflate * 0.6, slot, z=z, angle=ang)
    if f.square:
        sx, sy = at(16.8, 0.0)
        r.ellipse(sx, sy, f.rib_rx + 0.6 + inflate, 2.4 + inflate * 0.5, slot, z=z + 0.05, angle=ang, part=pid)
    if f.bust:
        bx, by = at(13.0, f.rib_rx * 0.55 + 0.9)
        r.ellipse(bx, by, 2.2 * f.bust + inflate * 0.7, 1.8 * f.bust + 0.4 + inflate * 0.6, slot, z=z + 0.1,
                  angle=ang, part=pid)
    ax, ay = at(6.0, f.abd_fwd)
    r.ellipse(ax, ay, f.abd_rx + inflate, f.abd_ry + inflate * 0.6, slot, z=z - 0.05, angle=ang, part=pid)
    if f.belly:
        bx, by = at(5.0, f.abd_rx * 0.45 + 1.0)
        r.ellipse(bx, by, 2.6 * f.belly + inflate, 3.0 * f.belly + inflate * 0.6, slot, z=z + 0.06, angle=ang, part=pid)
    if include_pelvis:
        r.ellipse(pel[0], pel[1] + 0.4, f.pel_rx + inflate, f.pel_ry + inflate * 0.6, slot, z=z - 0.1,
                  angle=p.rot, part=pid)
    return pid


def draw_neck(r, sk, f, slot=SKIN, z=0.2):
    j = sk.j
    return r.capsule(j["neck"], j["head"], f.neck_r + 0.1, f.neck_r, slot, z=z)


def draw_arm(r, sk, f, side, z, dark, slot=SKIN, inflate=0.0, hand=True, sleeve_to=1.0, cuff=None):
    """Upper arm + forearm (+ hand). sleeve_to: 0.5 = to the elbow, 1.0 = to the wrist."""
    j = sk.j
    s, e, w, hd = j["shoulder_" + side], j["elbow_" + side], j["wrist_" + side], j["hand_" + side]
    pid = r.ellipse(s[0], s[1] + 0.6, f.delt_r + inflate, f.delt_r + 0.4 + inflate, slot, z=z, dark=dark)
    r.capsule(s, e, f.uarm_r0 + inflate, f.uarm_r1 + inflate, slot, z=z + 0.05, dark=dark, part=pid)
    if sleeve_to >= 0.99:
        r.capsule(e, w, f.farm_r0 + inflate, f.farm_r1 + inflate, slot, z=z + 0.1, dark=dark, part=pid)
    elif sleeve_to > 0.5:
        t = (sleeve_to - 0.5) * 2
        mid = (e[0] + (w[0] - e[0]) * t, e[1] + (w[1] - e[1]) * t)
        r.capsule(e, mid, f.farm_r0 + inflate, f.farm_r0 + (f.farm_r1 - f.farm_r0) * t + inflate, slot,
                  z=z + 0.1, dark=dark, part=pid)
    if hand:
        # wrist band (bracers/gloves recolour it), then the fist
        wb = (w[0] + (e[0] - w[0]) * 0.22, w[1] + (e[1] - w[1]) * 0.22)
        r.capsule(wb, w, f.farm_r1 + 0.05, f.farm_r1, WRIST, z=z + 0.12, dark=dark, part=pid)
        r.ellipse(hd[0], hd[1], f.hand_r + 0.15, f.hand_r, HAND, z=z + 0.15, dark=dark, part=pid)
    return pid


def _seams(sk, f):
    """Masks where the lower and upper body overlap: no outline is drawn there, so
    bare skin reads as one body (clothes hide the seam anyway)."""
    pel = sk.j["pelvis"]
    def lower_part(r):
        r.ellipse(pel[0], pel[1] + 0.4, f.pel_rx - 1.0, f.pel_ry - 0.6, SKIN, angle=sk.pose.rot)
    def upper_part(r):
        draw_torso(r, sk, replace(f, rib_rx=f.rib_rx - 1.0, abd_rx=f.abd_rx - 1.0, abd_ry=f.abd_ry - 0.6))
    return lower_part, upper_part


def body_layers(sk, race, gender, build):
    """-> {layer: (slot, shade, local)} for BodyLower, BodyUpper, ArmFront, ArmBack (one frame)."""
    from cs_raster import Raster
    f = race_fit(race, gender, build)
    out = {}
    # lower: back leg, pelvis, front leg
    r = Raster(48, 72)
    draw_leg(r, sk, f, "b", 0.0, -1)
    pel = sk.j["pelvis"]
    r.ellipse(pel[0], pel[1] + 0.4, f.pel_rx, f.pel_ry, SKIN, z=0.5, angle=sk.pose.rot)
    draw_leg(r, sk, f, "f", 1.0, 0)
    lower_part, upper_part = _seams(sk, f)
    r.no_outline = r.coverage_mask(upper_part)
    out["lower"] = r
    # upper: torso + neck (the pelvis seam is left open: no outline where the lower body continues)
    r = Raster(48, 72)
    draw_torso(r, sk, f)
    draw_neck(r, sk, f)
    r.no_outline = r.coverage_mask(lower_part)
    out["upper"] = r
    r = Raster(48, 72)
    draw_arm(r, sk, f, "b", 0.0, -1)
    out["arm_back"] = r
    r = Raster(48, 72)
    draw_arm(r, sk, f, "f", 0.0, 0)
    out["arm_front"] = r
    return out
