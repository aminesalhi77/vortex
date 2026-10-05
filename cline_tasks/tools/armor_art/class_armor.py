"""
class_armor.py — the 480 class-armor icons, drawn with the project's own pixr
renderer (the engine that made the 45 base armor pieces), so the new sets sit
next to the old ones in the inventory as one art style.

Every piece is built from lit 3D primitives (domes, bevelled polygons, capsules)
and snapped to 6-step ramps generated from the set's own colours.

Two axes make every set look different:
  style  0-4  the set's position inside its class+tier. Five different designs
              per class and slot, so the five sets of a tier never share a
              silhouette (a kettle helm, a plumed helm, a horned great helm,
              a winged helm and a spiked helm, for example).
  group  0-2  tier richness. 0 = T0-T1 plain, 1 = T2-T3 trimmed,
              2 = T4-NG+ gemmed, and T5/NG+ add glowing details.
"""
import colorsys, hashlib, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "art"))

from pixr import Canvas, Mat, MATS          # noqa: E402
import mats                                  # noqa: E402,F401  registers materials
from lib import ellipse_arc                  # noqa: E402

GEMS = ["ruby", "sapphire", "emerald", "amethyst", "topaz", "jade", "aquamarine", "amber"]

# Style index per position inside a band. T0 has 4 sets and skips the showpiece
# design; NG+ has 1 set and always gets it.
BAND_STYLES = {"T0": [0, 1, 3, 4], "NG+": [2]}


# ───────────────────────────── materials ─────────────────────────────

def _ramp(hexcol, lift=0.0, sat_mul=1.0):
    """6 steps around the colour's own lightness: cool shadows, warm highlights."""
    h = hexcol.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    mid = min(max(ll + lift, 0.30), 0.70)
    offs = [-0.24, -0.15, -0.06, 0.05, 0.19, 0.34]
    out = []
    for i, o in enumerate(offs):
        t = i / 5
        shift = (0.5 - t) * 0.06
        hue = (hh + (shift if (hh < 0.55 or hh > 0.9) else -shift)) % 1.0
        lum = min(max(mid + o, 0.04), 0.97)
        sat = min(1.0, ss * sat_mul * (0.9 + 0.25 * (1 - abs(t - 0.5))))
        if t > 0.85:
            sat *= 0.65
        rr, gg, bb = colorsys.hls_to_rgb(hue, lum, sat)
        out.append("#%02x%02x%02x" % (int(rr * 255), int(gg * 255), int(bb * 255)))
    return out


PRESET = {
    "metal":   dict(spec=0.95, shine=34),
    "bright":  dict(spec=1.05, shine=40, ambient=0.26),
    "cloth":   dict(spec=0.22, shine=12, noise=0.06),
    "leather": dict(spec=0.15, shine=10, noise=0.09),
    "bone":    dict(spec=0.30, shine=14, noise=0.05),
    "fur":     dict(spec=0.08, shine=8, noise=0.20, noise_scale=0.8),
}


def _mat(name, hexcol, kind, lift=0.0, emissive=False):
    MATS[name] = Mat(_ramp(hexcol, lift), emissive=True if emissive else None, **PRESET[kind])
    return name


class Kit:
    """The materials and design choices one set draws with."""

    def __init__(self, st):
        sid, cls, band = st["set_id"], st["cls"], st["band"]
        self.group = {"T0": 0, "T1": 0, "T2": 1, "T3": 1}.get(band, 2)
        self.top = band in ("T5", "NG+")
        self.ng = band == "NG+"
        self.style = st.get("style", 0)
        self.h = hashlib.sha256(sid.encode()).digest()
        base_kind = {
            "warrior": "leather" if band == "T0" else "metal",
            "mage": "cloth",
            "ranger": "leather" if band in ("T0", "T1") else "cloth",
            "summoner": "cloth",
        }[cls]
        acc_kind = {"warrior": "bright", "mage": "bright", "ranger": "leather",
                    "summoner": "bone"}[cls]
        self.base = _mat(sid + "__b", st["color"], base_kind)
        self.dark = _mat(sid + "__d", st["color"], base_kind, lift=-0.12)
        self.acc = _mat(sid + "__a", st["accent"], acc_kind)
        self.trim = _mat(sid + "__t", st["accent"], "bright", lift=0.04)
        self.cloth = _mat(sid + "__c", st["accent"], "cloth", lift=-0.04)
        self.fur = _mat(sid + "__f", st["accent"], "fur", lift=-0.02)
        self.glow = _mat(sid + "__g", st["accent"], "bright", lift=0.18, emissive=True)
        self.mask = _mat(sid + "__m", st["accent"], "bone", lift=0.14)
        self.gem = "voidpearl" if band == "T5" and cls in ("warrior", "summoner") else \
                   "diamond" if self.ng else GEMS[self.h[1] % len(GEMS)]
        self.leather = "leather"
        # trim on plain early pieces is the base material; richer tiers get the accent
        self.edge = self.trim if self.group >= 1 else self.dark

    def pick(self, n, k=2):
        return self.h[k] % n


def chain(c, pts, radii, mat, lum=0.0):
    """Tapered bar through several points, one part id (horns, feathers, tails)."""
    for i in range(len(pts) - 1):
        c.capsule(pts[i], pts[i + 1], radii[i], mat, r1=radii[i + 1], lum=lum)
        c._next -= 1
    c._next += 1


def mirror(pts):
    return [(32 - x, y) for x, y in pts]


def pair(fn):
    """Draw a boot/slipper twice, back one offset and darker, like the base set."""
    for ox, oy, lum in ((5.0, -1.5, -0.12), (0.0, 1.5, 0.0)):
        fn(ox, oy, lum)


# ══════════════════════════════ WARRIOR ══════════════════════════════

def _w_dome(c, k, ry=10.6):
    c.dome((16, 17.5), 10.2, ry, k.base)
    c.cut_dome((16, 36), 30, 14)


def _w_rivets(c, k, y=18.8):
    for x in (8.6, 12.4, 19.6, 23.4):
        c.dome((x, y), 0.8, 0.8, k.trim if k.group >= 1 else k.dark)


def warrior_head(k):
    c, s, g = Canvas(), k.style, k.group
    if s == 0:                                      # kettle helm, open face
        c.dome((16, 17.0), 9.4, 9.6, k.base)
        c.cut_dome((16, 34), 30, 13.6)
        c.capsule((4.8, 19.6), (27.2, 19.6), 1.8, k.base, lum=0.06)
        c.poly([(9.5, 20.5), (22.5, 20.5), (21.6, 27.2), (10.4, 27.2)], k.dark, bevel=1.2)
        c.poly([(12.0, 21.0), (20.0, 21.0), (19.4, 26.6), (12.6, 26.6)], "void", bevel=0.4)
        c.capsule((7.8, 16.4), (24.2, 16.4), 0.85, k.edge)
        _w_rivets(c, k, 19.6)
        if g == 2:
            c.dome((16, 12.6), 1.5, 1.6, k.gem)
    elif s == 1:                                    # plumed knight helm, T-visor
        c.capsule((16, 8.2), (16.6, 1.8), 2.6, k.cloth, r1=1.3)
        c.capsule((16.4, 3.0), (21.4, 2.6), 1.3, k.cloth, r1=0.5, lum=-0.06)
        _w_dome(c, k)
        c.poly([(8.6, 18.6), (23.4, 18.6), (23.0, 25.8), (19.6, 28.4), (12.4, 28.4), (9.0, 25.8)], k.base, bevel=1.7)
        c.poly([(10.4, 21.0), (21.6, 21.0), (21.1, 22.9), (10.9, 22.9)], "void", bevel=0.4)
        c.poly([(15.0, 22.5), (17.0, 22.5), (16.9, 27.2), (15.1, 27.2)], "void", bevel=0.3)
        c.capsule((6.4, 18.8), (25.6, 18.8), 1.45, k.base, lum=0.05)
        _w_rivets(c, k)
    elif s == 2:                                    # horned great helm
        horn = [[(9.5, 14.5), (5.5, 12.5), (3.2, 8.8), (4.6, 5.0), (7.2, 4.6)],
                [(9.5, 14.0), (5.0, 12.8), (2.6, 9.0), (3.0, 4.6), (4.6, 1.8)]][k.pick(2)]
        rad = [2.1, 1.9, 1.5, 1.0, 0.4]
        chain(c, horn, rad, k.acc)
        chain(c, mirror(horn), rad, k.acc, lum=-0.05)
        _w_dome(c, k)
        c.poly([(8.6, 18.6), (23.4, 18.6), (23.0, 25.8), (19.6, 28.4), (12.4, 28.4), (9.0, 25.8)], k.base, bevel=1.7)
        eye = k.glow if k.top else "void"
        c.poly([(10.4, 20.8), (14.9, 20.8), (14.4, 22.5), (10.9, 22.5)], eye, bevel=0.4)
        c.poly([(17.1, 20.8), (21.6, 20.8), (21.1, 22.5), (17.6, 22.5)], eye, bevel=0.4)
        for x, y in ((13.0, 25.4), (16.0, 26.0), (19.0, 25.4)):
            c.dome((x, y), 0.55, 0.55, "void")
        c.capsule((6.4, 18.8), (25.6, 18.8), 1.45, k.trim, lum=0.05)
        if g >= 1:
            c.dome((16, 14.6), 1.7, 1.8, k.gem)
    elif s == 3:                                    # winged helm, nasal guard
        wing = [(9.6, 15.4), (4.6, 12.6), (1.0, 6.0), (4.0, 8.0), (3.2, 3.4), (6.6, 7.0), (7.4, 2.6), (10.6, 10.6)]
        c.poly(wing, k.cloth if g == 0 else k.trim, bevel=1.4, ridge=True)
        c.poly(mirror(wing)[::-1], k.cloth if g == 0 else k.trim, bevel=1.4, ridge=True, lum=-0.06)
        c.dome((16, 17.0), 9.6, 9.8, k.base)
        c.cut_dome((16, 35), 30, 13.8)
        c.poly([(9.0, 19.0), (23.0, 19.0), (22.4, 27.6), (9.6, 27.6)], k.base, bevel=1.6)
        c.poly([(11.2, 20.0), (20.8, 20.0), (20.2, 26.6), (11.8, 26.6)], "void", bevel=0.4)
        c.capsule((16, 13.0), (16, 25.0), 1.0, k.base, lum=0.1)
        c.capsule((7.0, 19.0), (25.0, 19.0), 1.3, k.edge)
        if g == 2:
            c.dome((16, 13.0), 1.4, 1.5, k.gem)
    else:                                           # spiked helm, grilled visor
        c.capsule((16, 9.0), (16, 0.8), 1.7, k.trim if g else k.dark, r1=0.3)
        c.dome((16, 8.6), 2.0, 1.4, k.trim if g else k.dark)
        _w_dome(c, k)
        c.poly([(8.4, 18.4), (23.6, 18.4), (23.0, 26.6), (16, 29.0), (9.0, 26.6)], k.base, bevel=1.8)
        for x in (11.2, 13.6, 16.0, 18.4, 20.8):
            c.capsule((x, 20.4), (x, 25.8 if abs(x - 16) < 3 else 24.8), 0.45, k.glow if k.top else "void")
            c._next -= 1
        c._next += 1
        c.capsule((6.6, 18.4), (25.4, 18.4), 1.5, k.edge, lum=0.05)
        if g == 2:
            c.dome((16, 14.4), 1.5, 1.6, k.gem)
    return c.render()


def _w_torso(c, k):
    body = [(8, 7.5), (12.5, 6.5), (16, 9.5), (19.5, 6.5), (24, 7.5), (24.5, 16), (22.5, 26),
            (9.5, 26), (7.5, 16)]
    c.poly(body, k.base, bevel=2.6)
    c.capsule((16, 11), (16, 22), 0.55, k.base, flat=0.3, lum=0.15)


def _w_belt(c, k):
    c.capsule((10.0, 23.6), (22.0, 23.6), 1.3, k.leather if k.group < 2 else k.dark)
    c.poly([(14.8, 22.2), (17.2, 22.2), (17.2, 25.0), (14.8, 25.0)], k.trim, bevel=0.6)


def warrior_body(k):
    c, s, g = Canvas(), k.style, k.group
    if s in (2, 4) and g >= 1:
        c.poly([(12.0, 22.0), (20.0, 22.0), (19.6, 30.6), (16.0, 28.8), (12.4, 30.6)], k.cloth, bevel=1.0)
    _w_torso(c, k)
    if s == 0:                                      # round pauldrons
        c.dome((6.6, 9.6), 4.4, 3.8, k.base)
        c.dome((25.4, 9.6), 4.4, 3.8, k.base, lum=-0.04)
        if g >= 1:
            ellipse_arc(c, 6.6, 9.6, 4.4, 3.8, 180, 360, 0.55, k.trim)
            ellipse_arc(c, 25.4, 9.6, 4.4, 3.8, 180, 360, 0.55, k.trim)
        c.capsule((12.6, 7.4), (16, 10.4), 0.55, k.edge)
        c.capsule((19.4, 7.4), (16, 10.4), 0.55, k.edge)
    elif s == 1:                                    # layered pauldrons, pectorals
        c.poly([(9.6, 11.6), (15.2, 12.6), (15.0, 17.2), (9.2, 16.2)], k.base, bevel=1.4, lum=0.04)
        c.poly([(16.8, 12.6), (22.4, 11.6), (22.8, 16.2), (17.0, 17.2)], k.base, bevel=1.4, lum=-0.02)
        for (x, y, rx, ry, l) in ((6.4, 13.2, 3.6, 2.4, -0.06), (25.6, 13.2, 3.6, 2.4, -0.1),
                                  (6.6, 9.6, 4.4, 3.6, 0.0), (25.4, 9.6, 4.4, 3.6, -0.04)):
            c.dome((x, y), rx, ry, k.base, lum=l)
        ellipse_arc(c, 6.6, 9.6, 4.4, 3.6, 180, 360, 0.5, k.edge)
        ellipse_arc(c, 25.4, 9.6, 4.4, 3.6, 180, 360, 0.5, k.edge)
    elif s == 2:                                    # spiked pauldrons, chest gem
        spikes = [[(4.8, 7.2), (2.2, 2.8)], [(7.6, 6.4), (6.6, 1.8)]] if k.pick(2, 3) == 0 else \
                 [[(4.0, 7.6), (0.8, 4.4)], [(6.6, 6.2), (4.6, 2.0)], [(9.2, 6.4), (9.0, 2.6)]]
        for a, b in spikes:
            c.capsule(a, b, 1.15, k.acc, r1=0.3)
            c.capsule((32 - a[0], a[1]), (32 - b[0], b[1]), 1.15, k.acc, r1=0.3, lum=-0.05)
        c.dome((6.6, 9.6), 4.9, 4.2, k.base)
        c.dome((25.4, 9.6), 4.9, 4.2, k.base, lum=-0.04)
        ellipse_arc(c, 6.6, 9.6, 4.9, 4.2, 180, 360, 0.55, k.edge)
        ellipse_arc(c, 25.4, 9.6, 4.9, 4.2, 180, 360, 0.55, k.edge)
        c.dome((16, 14.6), 1.9, 1.9, k.gem if g else k.trim)
        if k.top:
            ellipse_arc(c, 16, 14.6, 2.6, 2.6, 0, 360, 0.4, k.glow)
    elif s == 3:                                    # fur mantle over the shoulders
        c.dome((6.4, 10.0), 4.2, 3.6, k.base)
        c.dome((25.6, 10.0), 4.2, 3.6, k.base, lum=-0.04)
        c.dome((16, 8.0), 11.6, 4.2, k.fur)
        c.cut_dome((16, 4.6), 3.8, 3.2)
        c.dome((12.4, 10.2), 0.9, 0.9, k.trim)
        c.dome((19.6, 10.2), 0.9, 0.9, k.trim)
        c.capsule((12.4, 10.2), (19.6, 10.2), 0.35, k.trim)
        if g >= 1:
            c.capsule((10.4, 13.6), (21.6, 20.4), 0.9, k.leather)
            c.capsule((21.6, 13.6), (10.4, 20.4), 0.9, k.leather)
            c.dome((16, 17.0), 1.3, 1.3, k.gem if g == 2 else k.trim)
    else:                                           # angular plate, cross emblem
        pl = [(2.4, 8.8), (9.6, 5.4), (12.4, 8.8), (10.6, 14.8), (3.4, 13.6)]
        c.poly(pl, k.base, bevel=1.6)
        c.poly(mirror(pl)[::-1], k.base, bevel=1.6, lum=-0.06)
        c.capsule((3.2, 12.0), (10.8, 12.8), 0.5, k.edge)
        c.capsule((28.8, 12.0), (21.2, 12.8), 0.5, k.edge)
        c.capsule((16, 11.4), (16, 20.0), 0.85, k.trim if g else k.dark)
        c.capsule((12.4, 14.4), (19.6, 14.4), 0.85, k.trim if g else k.dark)
        if g == 2:
            c.dome((16, 14.4), 1.2, 1.2, k.gem)
    _w_belt(c, k)
    return c.render()


def warrior_legs(k):
    c, s, g = Canvas(), k.style, k.group
    c.poly([(8, 6), (24, 6), (24.5, 11), (7.5, 11)], k.leather if g == 0 else k.dark, bevel=1.2)
    top = 13 if s == 1 else 10
    c.poly([(7.5, top), (15.2, top), (14.6, 28.5), (8.6, 28.5)], k.base, bevel=2.0)
    c.poly([(16.8, top), (24.5, top), (23.4, 28.5), (17.4, 28.5)], k.base, bevel=2.0, lum=-0.04)
    if s == 1:                                      # faulds
        c.poly([(7.6, 9.4), (15.4, 9.4), (15.0, 14.6), (8.0, 14.0)], k.base, bevel=1.2, lum=0.04)
        c.poly([(16.6, 9.4), (24.4, 9.4), (24.0, 14.0), (17.0, 14.6)], k.base, bevel=1.2, lum=-0.03)
        c.capsule((8.2, 14.0), (14.8, 14.6), 0.45, k.edge)
        c.capsule((17.2, 14.6), (23.8, 14.0), 0.45, k.edge)
    if s == 3:                                      # mail skirt
        c.poly([(7.2, 9.6), (24.8, 9.6), (25.4, 16.8), (6.6, 16.8)], k.dark, bevel=1.0)
        for j, y in enumerate((11.0, 12.8, 14.6, 16.2)):
            for i in range(10):
                x = 8.2 + i * 1.75 + (0.85 if j % 2 else 0)
                if x < 24.8:
                    c.dome((x, y), 0.75, 0.6, k.base)
                    c._next -= 1
        c._next += 1
    if s == 4:                                      # banded plates
        for y in (14.0, 18.6, 23.2):
            c.capsule((7.9, y), (14.9, y), 0.5, k.dark)
            c.capsule((17.1, y), (24.1, y), 0.5, k.dark)
    c.dome((11.6, 19.6), 2.7, 2.2, k.base)
    c.dome((20.4, 19.6), 2.7, 2.2, k.base, lum=-0.04)
    if s == 2:                                      # knee spikes
        c.capsule((11.6, 19.0), (11.2, 15.0), 0.95, k.acc, r1=0.25)
        c.capsule((20.4, 19.0), (20.8, 15.0), 0.95, k.acc, r1=0.25)
    if g >= 1:
        c.capsule((9.4, 24.2), (14.0, 24.2), 0.55, k.trim)
        c.capsule((18.0, 24.2), (22.6, 24.2), 0.55, k.trim)
    c.capsule((8.0, 7.2), (24.0, 7.2), 1.0, k.edge if g else k.leather)
    if g == 2:
        c.dome((16, 7.6), 1.3, 1.3, k.gem)
    return c.render()


def warrior_feet(k):
    c, s, g = Canvas(), k.style, k.group

    def boot(ox, oy, lum):
        c.poly([(9 + ox, 6 + oy), (17 + ox, 6 + oy), (17 + ox, 18 + oy), (25 + ox, 21 + oy),
                (25.5 + ox, 26 + oy), (8.5 + ox, 26 + oy)], k.base, bevel=1.8, lum=lum)
        if s in (1, 4) or g == 2:
            c.dome((23.0 + ox, 22.6 + oy), 2.6, 2.0, k.base, lum=lum + 0.06)
        if s == 4:                                  # sabaton segments + knee plate
            for x in (18.6, 20.6):
                c.capsule((x + ox, 19.4 + oy), (x + 0.8 + ox, 25.0 + oy), 0.4, k.dark, lum=lum)
            c.poly([(8.0 + ox, 4.0 + oy), (18.0 + ox, 4.0 + oy), (17.4 + ox, 9.0 + oy), (8.6 + ox, 9.0 + oy)],
                   k.base, bevel=1.4, lum=lum + 0.05)
        c.poly([(8.3 + ox, 24.3 + oy), (25.8 + ox, 24.3 + oy), (25.8 + ox, 27 + oy), (8.3 + ox, 27 + oy)],
               k.dark if g else k.leather, bevel=0.6, lum=lum)
        if s == 3:                                  # fur cuff
            c.dome((13.0 + ox, 7.0 + oy), 5.4, 2.6, k.fur, lum=lum)
        elif s != 4:
            c.capsule((8.8 + ox, 7.4 + oy), (17.2 + ox, 7.4 + oy), 1.4, k.edge if g else k.leather, lum=lum)
        if g >= 1 and s != 3:
            c.capsule((9.6 + ox, 13.0 + oy), (16.4 + ox, 13.0 + oy), 0.55, k.trim, lum=lum)
        if s == 2:                                  # heel spike
            c.capsule((9.0 + ox, 18.0 + oy), (4.8 + ox, 15.6 + oy), 1.0, k.acc, r1=0.25, lum=lum)
    pair(boot)
    return c.render()


# ═══════════════════════════════ MAGE ═══════════════════════════════

def _hood(c, k, cape=True):
    if cape:
        c.poly([(6.0, 19.0), (26.0, 19.0), (28.0, 28.4), (4.0, 28.4)], k.base, bevel=2.0, lum=-0.04)
        c.capsule((5.0, 27.6), (27.0, 27.6), 0.8, k.trim)
    c.dome((16, 15.4), 9.6, 10.4, k.base)
    c.dome((16.4, 17.6), 5.4, 5.9, "void")
    ellipse_arc(c, 16.4, 17.6, 5.6, 6.1, 180, 360, 0.6, k.trim)


def mage_head(k):
    c, s, g = Canvas(), k.style, k.group
    if s == 0:                                      # pointed hat, bent tip
        c.dome((16, 22.4), 12.4, 3.4, k.base, lum=-0.04)
        c.poly([(9.4, 22.0), (22.6, 22.0), (19.0, 10.4), (16.4, 6.6), (13.6, 10.6)], k.base, bevel=2.3)
        chain(c, [(16.6, 7.6), (19.6, 5.0), (23.2, 5.6), (24.6, 8.0)], [1.5, 1.1, 0.8, 0.5], k.base)
        c.capsule((10.6, 19.8), (21.4, 19.8), 1.2, k.trim)
        c.dome((16, 19.8), 1.3, 1.4, k.gem)
    elif s == 1:                                    # hood with brow gem
        _hood(c, k)
        c.dome((16, 10.0), 1.3, 1.4, k.gem)
    elif s == 2:                                    # crowned hood
        _hood(c, k)
        ellipse_arc(c, 16, 14.0, 8.4, 5.2, 200, 340, 0.75, k.trim)
        for x, top in ((11.0, 6.2), (16.0, 4.0), (21.0, 6.2)):
            c.capsule((x, 9.6), (x, top), 0.9, k.trim, r1=0.35)
            c._next -= 1
        c._next += 1
        c.dome((16, 8.8), 1.9, 2.1, k.gem)
        if k.top:
            c.dome((14.4, 18.0), 0.9, 0.7, k.glow)
            c.dome((18.4, 18.0), 0.9, 0.7, k.glow)
    elif s == 3:                                    # wide-brimmed hat with a feather
        c.dome((16, 21.4), 14.4, 3.4, k.base, lum=-0.03)
        c.poly([(10.0, 21.0), (22.0, 21.0), (20.2, 12.0), (16.0, 9.4), (11.8, 12.0)], k.base, bevel=2.2)
        c.capsule((10.4, 18.8), (21.6, 18.8), 1.3, k.cloth)
        vane = [(20.6, 18.6), (22.8, 13.0), (26.4, 7.4), (29.2, 5.4), (27.6, 9.8), (24.6, 14.6)]
        c.poly(vane, k.trim, bevel=1.0, ridge=True)
        c.dome((20.4, 18.8), 1.2, 1.2, k.gem)
    else:                                           # tall star-hat
        c.dome((16, 22.6), 10.4, 2.8, k.base, lum=-0.04)
        c.poly([(10.6, 22.2), (21.4, 22.2), (17.0, 2.0), (15.0, 2.0)], k.base, bevel=2.0)
        c.capsule((11.0, 20.2), (21.0, 20.2), 1.1, k.trim)
        for x, y, r in ((15.0, 15.0, 0.8), (17.0, 10.4, 0.7), (15.8, 6.4, 0.6)):
            c.dome((x, y), r, r, k.glow if k.top else k.trim)
        c.dome((16, 2.0), 1.1, 1.1, k.gem)
    return c.render()


def mage_body(k):
    c, s, g = Canvas(), k.style, k.group
    if s == 4:                                      # cape behind the robe
        c.poly([(6.0, 6.4), (26.0, 6.4), (29.6, 30.0), (2.4, 30.0)], k.cloth, bevel=1.8, lum=-0.08)
    if s == 3:                                      # high collar standing behind the neck
        c.poly([(9.4, 2.4), (22.6, 2.4), (21.4, 9.6), (10.6, 9.6)], k.cloth, bevel=1.4)
    c.poly([(11, 6), (21, 6), (23.5, 12), (26.2, 29), (5.8, 29), (8.5, 12)], k.base, bevel=2.2)
    if s == 1:
        c.poly([(14.4, 10.6), (17.6, 10.6), (18.6, 28.6), (13.4, 28.6)], k.cloth, bevel=1.0)
        for y in (14.0, 18.0, 22.0):
            c.dome((16, y), 0.75, 0.75, k.trim)
    if s == 3:
        for i, y in enumerate((12.4, 15.6, 18.8, 22.0, 25.2)):
            c.dome((16, y), 0.8, 0.8, k.glow if (k.top and i % 2 == 0) else k.trim)
    c.capsule((9.2, 8.6), (5.0, 22.0), 2.1, k.base, r1=3.0, lum=0.02)
    c.capsule((22.8, 8.6), (27.0, 22.0), 2.1, k.base, r1=3.0, lum=-0.08)
    c.capsule((2.6, 22.6), (7.6, 23.4), 0.8, k.trim)
    c.capsule((24.4, 23.4), (29.4, 22.6), 0.8, k.trim)
    if s == 4:
        for i in range(8):
            c.dome((9.4 + i * 1.9, 16.6), 0.7, 0.7, k.trim)
            c._next -= 1
        c._next += 1
    else:
        c.capsule((8.4, 16.6), (23.6, 16.6), 1.15, k.cloth if s == 0 else k.trim)
    c.capsule((6.6, 28.2), (25.4, 28.2), 0.85, k.trim)
    if s != 3:
        c.capsule((12.2, 6.0), (16, 10.8), 0.6, k.trim)
        c.capsule((19.8, 6.0), (16, 10.8), 0.6, k.trim)
    if s == 2:                                      # mantle and brooch
        c.dome((16, 7.6), 9.0, 3.6, k.cloth)
        ellipse_arc(c, 16, 7.6, 9.0, 3.6, 0, 180, 0.55, k.trim)
        c.dome((16, 10.8), 1.8, 1.8, k.gem)
        for x, y in ((10.0, 20.0), (22.0, 20.0), (11.4, 25.0), (20.6, 25.0)):
            c.dome((x, y), 0.6, 0.6, k.glow if k.top else k.trim)
    elif s in (0, 4):
        c.dome((16, 16.6), 1.3, 1.3, k.gem if g else k.trim)
    if g == 2 and s != 2:
        c.dome((16, 9.2), 1.2, 1.2, k.gem)
    return c.render()


def mage_legs(k):
    c, s, g = Canvas(), k.style, k.group
    if s == 3:                                      # flared skirt
        c.poly([(8.4, 9.6), (23.6, 9.6), (27.4, 29), (4.6, 29)], k.base, bevel=2.0)
        for x0, x1 in ((11.6, 9.4), (16.0, 16.0), (20.4, 22.6)):
            c.capsule((x0, 12.0), (x1, 27.0), 0.4, k.dark)
        c.capsule((5.2, 25.6), (26.8, 25.6), 0.6, k.trim)
        c.capsule((4.8, 28.2), (27.2, 28.2), 0.8, k.trim)
    else:
        w = 1.0 if s == 4 else 0.0
        c.poly([(7.6 + w, 9.4), (15.6, 9.4), (15.0, 29), (5.8 + w * 2, 29)], k.base, bevel=1.8)
        c.poly([(16.4, 9.4), (24.4 - w, 9.4), (26.2 - w * 2, 29), (17.0, 29)], k.base, bevel=1.8, lum=-0.06)
        c.capsule((6.4 + w * 2, 28.2), (14.8, 28.2), 0.8, k.trim)
        c.capsule((17.2, 28.2), (25.6 - w * 2, 28.2), 0.8, k.trim)
    if s == 1:
        c.poly([(13.2, 9.6), (18.8, 9.6), (18.4, 22.0), (16.0, 24.6), (13.6, 22.0)], k.cloth, bevel=1.1)
    if s == 2:
        c.capsule((9.2, 12.0), (7.6, 26.0), 0.45, k.trim)
        c.capsule((22.8, 12.0), (24.4, 26.0), 0.45, k.trim)
        c.dome((16, 18.4), 1.4, 1.5, k.glow if k.top else k.gem)
    if s == 4:                                      # crossing ribbons
        for (a, b) in (((8.0, 12.0), (14.6, 18.0)), ((14.6, 18.0), (8.0, 24.0)),
                       ((24.0, 12.0), (17.4, 18.0)), ((17.4, 18.0), (24.0, 24.0))):
            c.capsule(a, b, 0.6, k.cloth)
    c.poly([(8, 5.6), (24, 5.6), (24.5, 10.2), (7.5, 10.2)], k.cloth if s == 0 else k.trim, bevel=1.2)
    c.dome((16, 7.9), 1.3, 1.3, k.gem if g else k.trim)
    return c.render()


def mage_feet(k):
    c, s, g = Canvas(), k.style, k.group

    def foot(ox, oy, lum):
        if s == 3:                                  # short cloth boots, folded cuff
            c.poly([(9 + ox, 8 + oy), (16.6 + ox, 8 + oy), (16.8 + ox, 19 + oy), (24 + ox, 21.4 + oy),
                    (25 + ox, 26 + oy), (8.8 + ox, 26 + oy)], k.base, bevel=1.8, lum=lum)
            c.poly([(8.4 + ox, 7.2 + oy), (17.4 + ox, 7.2 + oy), (17.2 + ox, 11.6 + oy), (8.6 + ox, 11.6 + oy)],
                   k.cloth, bevel=1.1, lum=lum)
        elif s == 4:                                # sandals
            c.poly([(9 + ox, 15 + oy), (16.4 + ox, 15 + oy), (17.6 + ox, 20 + oy), (24.4 + ox, 22.0 + oy),
                    (25.0 + ox, 25.6 + oy), (8.8 + ox, 25.6 + oy)], k.mask, bevel=1.6, lum=lum)
            for a, b in (((9.4, 16.6), (17.0, 22.4)), ((16.6, 16.2), (10.0, 22.8)), ((18.6, 21.0), (22.0, 24.6))):
                c.capsule((a[0] + ox, a[1] + oy), (b[0] + ox, b[1] + oy), 0.6, k.base, lum=lum)
        else:                                       # pointed slipper with a bauble
            c.poly([(9 + ox, 13.4 + oy), (16.4 + ox, 13.4 + oy), (17.8 + ox, 19.2 + oy), (24.6 + ox, 20.6 + oy),
                    (27.0 + ox, 19.4 + oy), (25.4 + ox, 25.4 + oy), (8.8 + ox, 26 + oy)], k.base, bevel=1.7, lum=lum)
            c.capsule((8.8 + ox, 14.2 + oy), (16.8 + ox, 14.2 + oy), 1.1, k.trim, lum=lum)
            c.dome((26.8 + ox, 19.2 + oy), 0.9, 0.9, k.gem if (s == 2 or g == 2) else k.trim, lum=lum)
            if s == 1 or g >= 1:
                c.capsule((17.6 + ox, 19.8 + oy), (23.6 + ox, 21.2 + oy), 0.45, k.trim, lum=lum)
        c.poly([(8.6 + ox, 24.6 + oy), (25.0 + ox, 24.6 + oy), (24.6 + ox, 27 + oy), (8.6 + ox, 27 + oy)],
               k.dark, bevel=0.6, lum=lum)
    pair(foot)
    return c.render()


# ══════════════════════════════ RANGER ══════════════════════════════

def _feather(c, k, side, big=False):
    s = 1 if side == 0 else -1
    x0 = 16 + s * 5.4
    m = 1.25 if big else 1.0
    vane = [(x0, 15.4), (x0 + s * 0.6 * m, 11.0), (x0 + s * 2.8 * m, 6.2), (x0 + s * 6.4 * m, 1.6),
            (x0 + s * 6.0 * m, 5.8), (x0 + s * 4.4 * m, 9.8), (x0 + s * 2.0 * m, 13.6)]
    c.poly(vane if s > 0 else vane[::-1], k.cloth, bevel=1.1, ridge=True)
    c.capsule((x0 + s * 0.4, 15.0), (x0 + s * 5.6 * m, 2.8), 0.3, k.trim)


def _r_hood(c, k):
    c.poly([(6.0, 28.6), (8.6, 14.0), (12.6, 7.4), (17.6, 5.0), (21.6, 3.2), (22.6, 8.6),
            (25.0, 15.0), (26.0, 28.6)], k.base, bevel=2.6)
    c.dome((16.4, 18.4), 5.4, 6.2, "void")
    ellipse_arc(c, 16.4, 18.4, 5.7, 6.5, 180, 360, 0.55, k.acc)


def ranger_head(k):
    c, s, g = Canvas(), k.style, k.group
    side = k.pick(2)
    if s == 0:                                      # feathered cap
        _feather(c, k, side)
        c.dome((16, 17.2), 9.4, 8.6, k.base)
        c.cut_dome((16, 34), 30, 13.6)
        c.capsule((6.6, 19.6), (25.4, 19.6), 1.5, k.base, lum=0.06)
        c.capsule((8.0, 16.8), (24.0, 16.8), 0.8, k.acc)
        c.poly([(10.4, 20.6), (21.6, 20.6), (20.8, 25.4), (11.2, 25.4)], k.dark, bevel=1.0)
        c.poly([(12.4, 21.0), (19.6, 21.0), (19.0, 24.8), (13.0, 24.8)], "void", bevel=0.4)
    elif s == 1:                                    # pointed hood
        _r_hood(c, k)
        c.capsule((7.6, 26.6), (24.4, 26.6), 0.7, k.acc)
        c.dome((9.4 if side == 0 else 22.6, 22.0), 1.0, 1.0, k.trim)
    elif s == 2:                                    # hood and scarf mask
        _r_hood(c, k)
        c.poly([(10.6, 19.4), (22.2, 19.4), (22.6, 25.4), (16.4, 27.0), (10.2, 25.4)], k.cloth, bevel=1.2)
        c.capsule((10.4, 19.6), (22.4, 19.6), 0.5, k.acc)
        if k.top:
            c.dome((14.2, 17.0), 0.8, 0.6, k.glow)
            c.dome((18.6, 17.0), 0.8, 0.6, k.glow)
        _feather(c, k, side)
        c.dome((9.4 if side == 0 else 22.6, 22.0), 1.0, 1.0, k.gem if g == 2 else k.trim)
    elif s == 3:                                    # peaked archer's hat, long feather
        _feather(c, k, 1 - side, big=True)
        c.poly([(8.6, 19.6), (23.4, 19.6), (21.4, 11.4), (13.4, 7.6), (9.6, 11.8)], k.base, bevel=2.2)
        c.capsule((4.8, 20.0), (27.2, 20.0), 1.6, k.base, lum=0.05)
        c.capsule((9.0, 17.6), (23.0, 17.6), 0.8, k.acc)
        c.poly([(10.6, 21.2), (21.4, 21.2), (20.6, 26.2), (11.4, 26.2)], k.dark, bevel=1.0)
        c.poly([(12.4, 21.6), (19.6, 21.6), (19.0, 25.6), (13.0, 25.6)], "void", bevel=0.4)
        if g >= 1:
            c.dome((22.0 if side else 10.0, 17.6), 1.0, 1.0, k.gem if g == 2 else k.trim)
    else:                                           # wolf-pelt hood with ears
        for ear in ([(8.4, 10.4), (9.2, 2.8), (13.2, 8.0)], [(23.6, 10.4), (22.8, 2.8), (18.8, 8.0)]):
            c.poly(ear, k.fur, bevel=1.2, ridge=True)
        c.poly([(6.0, 28.6), (8.0, 12.6), (16, 7.0), (24.0, 12.6), (26.0, 28.6)], k.fur, bevel=2.6)
        c.dome((16, 10.6), 4.4, 2.6, k.fur, lum=0.06)
        c.dome((13.6, 9.6), 0.6, 0.6, k.glow if k.top else "void")
        c.dome((18.4, 9.6), 0.6, 0.6, k.glow if k.top else "void")
        c.dome((16.2, 19.2), 5.2, 5.8, "void")
        c.capsule((7.0, 26.8), (25.0, 26.8), 0.8, k.leather)
    return c.render()


def ranger_body(k):
    c, s, g = Canvas(), k.style, k.group
    c.poly([(20.4, 4.6), (24.8, 5.6), (23.6, 13.8), (19.4, 12.8)], k.leather, bevel=1.1)
    for x0 in (21.2, 22.8):
        c.capsule((x0, 5.2), (x0 + 0.4, 1.6), 0.7, "feather", r1=0.9)
        c._next -= 1
    c._next += 1
    if s == 2:                                      # cloak edges
        c.poly([(5.6, 9.0), (10.0, 8.0), (10.4, 29.6), (4.6, 28.4)], k.cloth, bevel=1.2, lum=-0.04)
        c.poly([(22.0, 8.0), (26.4, 9.0), (27.4, 28.4), (21.6, 29.6)], k.cloth, bevel=1.2, lum=-0.1)
    body = [(9, 7), (13, 6), (16, 8.6), (19, 6), (23, 7), (23.6, 16), (22, 27), (10, 27), (8.4, 16)]
    c.poly(body, k.base, bevel=2.3)
    c.capsule((16, 9.4), (16, 22.0), 0.45, k.dark, flat=0.4)
    if s == 4:                                      # leaf-scale vest
        for j, y in enumerate((11.0, 13.6, 16.2, 18.8)):
            for i in range(5):
                x = 10.6 + i * 2.7 + (1.35 if j % 2 else 0)
                if x < 22.0:
                    c.dome((x, y), 1.4, 1.3, k.acc, lum=0.02 - j * 0.02)
    elif s == 3:                                    # crossed straps
        c.capsule((10.4, 8.2), (21.6, 23.0), 0.9, k.leather)
        c.capsule((21.6, 8.2), (10.4, 23.0), 0.9, k.leather)
        c.dome((16, 15.6), 1.2, 1.2, k.trim)
    else:
        c.poly([(10.2, 15.6), (21.8, 15.6), (21.4, 17.4), (10.6, 17.4)], k.acc, bevel=0.8)
        c.capsule((10.6, 8.2), (21.4, 23.4), 1.0, k.leather)
        for t in (0.32, 0.62):
            c.dome((10.6 + 10.8 * t, 8.2 + 15.2 * t), 0.75, 0.75, k.trim)
    c.capsule((10.0, 24.0), (22.0, 24.0), 1.2, k.leather)
    c.poly([(14.9, 22.7), (17.1, 22.7), (17.1, 25.3), (14.9, 25.3)], k.trim, bevel=0.6)
    if s == 1:                                      # leather pauldron
        c.dome((8.2, 9.2), 3.8, 3.4, k.acc, lum=0.04)
        ellipse_arc(c, 8.2, 9.2, 3.8, 3.4, 180, 360, 0.5, k.trim)
    if s == 3:                                      # fur collar
        c.dome((16, 7.4), 8.8, 3.2, k.fur)
        c.cut_dome((16, 4.6), 3.0, 2.6)
    if g == 2:
        c.dome((12.0 if s != 3 else 16, 8.6 if s != 3 else 15.6), 1.4, 1.4, k.gem)
    return c.render()


def ranger_legs(k):
    c, s, g = Canvas(), k.style, k.group
    c.poly([(8.4, 6), (23.6, 6), (24.0, 10.6), (8.0, 10.6)], k.leather, bevel=1.2)
    c.poly([(8.0, 10), (15.2, 10), (14.6, 28.6), (9.4, 28.6)], k.base, bevel=2.0)
    c.poly([(16.8, 10), (24.0, 10), (22.6, 28.6), (17.4, 28.6)], k.base, bevel=2.0, lum=-0.06)
    if s == 3:                                      # leaf skirt flaps
        for pts, l in (([(7.6, 9.4), (12.6, 9.4), (11.8, 17.6), (9.6, 19.0), (7.6, 16.4)], 0.04),
                       ([(12.8, 9.4), (19.2, 9.4), (18.4, 16.0), (16.0, 17.8), (13.6, 16.0)], 0.0),
                       ([(19.4, 9.4), (24.4, 9.4), (24.4, 16.4), (22.4, 19.0), (20.2, 17.6)], -0.06)):
            c.poly(pts, k.cloth, bevel=1.0, lum=l)
    if s == 4:                                      # wrapped puttees
        for y in (19.6, 22.6, 25.6):
            c.capsule((9.0, y + 0.8), (14.6, y - 0.6), 0.6, k.acc)
            c._next -= 1
            c.capsule((17.4, y - 0.6), (22.8, y + 0.8), 0.6, k.acc, lum=-0.05)
            c._next -= 1
        c._next += 1
    else:
        c.dome((11.8, 19.4), 2.4, 2.0, k.acc)
        c.dome((20.2, 19.4), 2.4, 2.0, k.acc, lum=-0.05)
    c.capsule((8.4, 7.2), (23.6, 7.2), 0.9, k.acc)
    if s != 3:
        c.poly([(19.6, 9.0), (24.0, 9.0), (24.4, 14.4), (19.8, 14.4)], k.leather, bevel=1.0)
        c.dome((22.0, 10.4), 0.7, 0.7, k.trim)
    if s == 1:
        c.capsule((9.8, 14.0), (14.6, 14.0), 0.5, k.leather)
        c.capsule((17.4, 14.0), (22.4, 14.0), 0.5, k.leather)
        c.capsule((9.8, 24.0), (14.2, 24.0), 0.5, k.leather)
        c.capsule((17.8, 24.0), (22.2, 24.0), 0.5, k.leather)
    if s == 2:                                      # shin guards
        c.poly([(9.8, 21.4), (14.2, 21.4), (14.0, 27.8), (10.0, 27.8)], k.acc, bevel=1.0)
        c.poly([(17.8, 21.4), (22.2, 21.4), (22.0, 27.8), (18.0, 27.8)], k.acc, bevel=1.0, lum=-0.05)
    if g == 2:
        c.dome((16, 7.4), 1.2, 1.2, k.gem)
    return c.render()


def ranger_feet(k):
    c, s, g = Canvas(), k.style, k.group

    def boot(ox, oy, lum):
        top = 12.0 if s == 4 else 5.0
        c.poly([(9 + ox, top + oy), (16.6 + ox, top + oy), (16.6 + ox, 18.6 + oy), (24 + ox, 21 + oy),
                (25 + ox, 26 + oy), (8.6 + ox, 26 + oy)], k.base, bevel=1.8, lum=lum)
        if s == 3:
            c.dome((12.8 + ox, 5.6 + oy), 5.2, 2.8, k.fur, lum=lum)
        elif s == 4:                                # moccasin fringe
            for x in (9.8, 11.6, 13.4, 15.2):
                c.capsule((x + ox, 12.4 + oy), (x - 0.4 + ox, 16.2 + oy), 0.45, k.acc, lum=lum)
                c._next -= 1
            c._next += 1
        else:
            c.poly([(8.2 + ox, 4.2 + oy), (17.4 + ox, 4.2 + oy), (17.2 + ox, 9.2 + oy), (8.4 + ox, 9.2 + oy)],
                   k.acc, bevel=1.2, lum=lum + 0.04)
        if s != 4:
            c.capsule((9.2 + ox, 14.0 + oy), (16.4 + ox, 14.0 + oy), 0.7, k.leather, lum=lum)
            c.dome((12.8 + ox, 14.0 + oy), 0.7, 0.7, k.trim, lum=lum)
        c.poly([(8.4 + ox, 24.4 + oy), (25.6 + ox, 24.4 + oy), (25.6 + ox, 27 + oy), (8.4 + ox, 27 + oy)],
               k.dark, bevel=0.6, lum=lum)
        if s == 1 or g >= 1:
            c.capsule((16.4 + ox, 19.4 + oy), (22.4 + ox, 21.6 + oy), 0.7, k.acc, lum=lum)
            c.dome((19.4 + ox, 20.6 + oy), 0.7, 0.7, k.trim, lum=lum)
        if s == 2:
            c.capsule((8.8 + ox, 21.0 + oy), (4.6 + ox, 21.8 + oy), 0.7, k.trim, r1=0.2, lum=lum)
            c.dome((4.4 + ox, 21.8 + oy), 0.8, 0.8, k.trim, lum=lum)
    pair(boot)
    return c.render()


# ═════════════════════════════ SUMMONER ═════════════════════════════

def _skull(c, k, eyes_glow=False):
    c.dome((16, 14.6), 7.6, 7.8, k.mask)
    c.poly([(11.0, 18.0), (21.0, 18.0), (20.0, 24.6), (12.0, 24.6)], k.mask, bevel=1.4, lum=-0.04)
    c.dome((13.0, 15.2), 1.9, 2.2, "void")
    c.dome((19.0, 15.2), 1.9, 2.2, "void")
    if eyes_glow:
        c.dome((13.0, 15.4), 0.9, 1.0, k.glow)
        c.dome((19.0, 15.4), 0.9, 1.0, k.glow)
    c.poly([(15.2, 17.6), (16.8, 17.6), (16.0, 19.6)], "void", bevel=0.3)
    for x in (13.4, 15.0, 16.6, 18.2):
        c.capsule((x, 21.0), (x, 23.2), 0.32, "void")
        c._next -= 1
    c._next += 1


def _cowl(c, k):
    c.dome((16, 15.4), 10.8, 11.4, k.base, lum=-0.06)
    c.poly([(6.0, 18.0), (26.0, 18.0), (27.6, 29.0), (4.4, 29.0)], k.base, bevel=1.8, lum=-0.1)


def summoner_head(k):
    c, s, g = Canvas(), k.style, k.group
    _cowl(c, k)
    if s == 0:                                      # plain skull mask
        _skull(c, k)
    elif s == 1:                                    # horned skull
        horn = [(10.4, 9.6), (7.0, 6.4), (6.0, 2.6), (8.2, 0.8)]
        chain(c, horn, [1.6, 1.3, 0.8, 0.3], k.mask)
        chain(c, mirror(horn), [1.6, 1.3, 0.8, 0.3], k.mask, lum=-0.05)
        _skull(c, k)
    elif s == 2:                                    # spiked crown, veil, glowing eyes
        horn = [(10.4, 9.8), (6.4, 8.4), (3.4, 5.0), (3.0, 1.6)]
        chain(c, horn, [1.6, 1.3, 0.8, 0.3], k.mask)
        chain(c, mirror(horn), [1.6, 1.3, 0.8, 0.3], k.mask, lum=-0.05)
        for x0, top in ((12.0, 4.2), (16.0, 2.4), (20.0, 4.2)):
            c.capsule((x0, 8.6), (x0, top), 1.0, k.trim, r1=0.3)
            c._next -= 1
        c._next += 1
        _skull(c, k, eyes_glow=g >= 1)
        for x in (9.6, 13.2, 18.8, 22.4):
            c.capsule((x, 24.0), (x - 0.4, 29.6), 0.9, k.base, r1=0.5, lum=0.04)
            c._next -= 1
        c._next += 1
    elif s == 3:                                    # bird skull, long beak
        c.dome((15.0, 14.4), 7.2, 7.4, k.mask)
        c.poly([(13.4, 16.6), (19.4, 16.0), (28.4, 25.4), (25.6, 26.2), (14.6, 21.6)], k.mask, bevel=1.6, ridge=True)
        c.dome((12.4, 13.6), 2.0, 2.2, "void")
        c.dome((18.0, 13.4), 1.8, 2.0, "void")
        if g >= 1:
            c.dome((12.4, 13.8), 0.9, 1.0, k.glow if k.top else k.gem)
        c.capsule((16.8, 18.6), (24.6, 24.0), 0.35, "void")
        c.capsule((7.6, 10.0), (4.4, 4.4), 0.9, k.cloth, r1=0.4)
        c.capsule((9.6, 7.8), (8.2, 2.4), 0.9, k.cloth, r1=0.4)
    else:                                           # veiled cyclops with hanging chains
        c.dome((16.2, 17.6), 6.0, 6.6, "void")
        c.dome((16.2, 16.6), 2.4, 2.4, k.mask)
        c.dome((16.2, 16.6), 1.4, 1.4, k.glow if g >= 1 else k.gem)
        for i in range(7):
            x = 9.6 + i * 2.2
            c.dome((x, 10.8 + math.sin(i / 6 * math.pi) * 1.6), 0.8, 0.7, k.trim)
            c._next -= 1
        c._next += 1
        for x in (11.0, 21.4):
            for j in range(4):
                c.dome((x, 12.6 + j * 1.6), 0.6, 0.7, k.trim)
                c._next -= 1
            c._next += 1
    return c.render()


def summoner_body(k):
    c, s, g = Canvas(), k.style, k.group
    if s == 3:                                      # puppet control bar and strings
        c.capsule((7.4, 1.4), (24.6, 1.4), 0.9, "darkwood")
        c.capsule((16, 0.4), (16, 3.0), 0.8, "darkwood")
    c.poly([(10, 6), (22, 6), (25, 12), (26.4, 28.6), (5.6, 28.6), (7, 12)], k.base, bevel=2.2)
    for x, y in ((8.4, 29.4), (13.0, 30.0), (18.6, 29.6), (23.4, 30.0)):
        c.cut_dome((x, y), 1.6, 2.4)
    c.poly([(10.6, 7.2), (21.4, 7.2), (23.0, 13.0), (21.6, 23.0), (10.4, 23.0), (9.0, 13.0)],
           k.base, bevel=1.6, lum=0.08)
    if s == 4:                                      # sigil ring on the chest
        ellipse_arc(c, 16, 15.0, 5.2, 5.2, 0, 360, 0.6, k.trim)
        tri = [(16, 10.6), (20.2, 18.0), (11.8, 18.0), (16, 10.6)]
        for a, b in zip(tri, tri[1:]):
            c.capsule(a, b, 0.4, k.trim)
        c.dome((16, 15.4), 1.5, 1.5, k.glow if g >= 1 else k.gem)
        c.dome((16, 7.6), 9.8, 3.4, k.cloth)
        for x in (8.4, 12.0, 20.0, 23.6):
            c.cut_dome((x, 11.4), 1.2, 1.6)
    else:                                           # rib cage
        c.capsule((16, 9.6), (16, 20.6), 0.8, k.mask)
        for i, y in enumerate((11.6, 14.4, 17.2)):
            w = 5.4 - i * 0.5
            chain(c, [(16 - w, y + 1.0), (16 - w * 0.5, y), (16, y + 0.2)], [0.6, 0.7, 0.6], k.mask)
            chain(c, [(16 + w, y + 1.0), (16 + w * 0.5, y), (16, y + 0.2)], [0.6, 0.7, 0.6], k.mask, lum=-0.05)
    if s == 1:                                      # chain from shoulder to hip
        for i in range(9):
            t = i / 8
            c.dome((8.6 + 14.6 * t, 8.4 + 15.6 * t + math.sin(t * math.pi) * 2.2), 0.85, 0.7, k.trim)
    if s == 2:                                      # shoulder skulls
        for sx in (7.4, 24.6):
            c.dome((sx, 8.6), 3.0, 3.0, k.mask, lum=0.02 if sx < 16 else -0.06)
            c.dome((sx - 1.0, 8.6), 0.7, 0.8, k.glow if k.top else "void")
            c.dome((sx + 1.0, 8.6), 0.7, 0.8, k.glow if k.top else "void")
        c.dome((16, 22.0), 1.8, 1.8, k.glow if k.top else k.gem)
    if s == 3:
        for x in (9.6, 16.0, 22.4):
            c.capsule((x, 1.8), (x, 9.0 if x != 16 else 8.0), 0.22, "string")
            c._next -= 1
        c._next += 1
    c.capsule((8.0, 24.6), (24.0, 24.6), 1.0, k.dark)
    if g == 2 and s in (0, 1, 3):
        c.dome((16, 24.6), 1.2, 1.2, k.gem)
    return c.render()


def summoner_legs(k):
    c, s, g = Canvas(), k.style, k.group
    c.poly([(8, 6), (24, 6), (24.5, 10.6), (7.5, 10.6)], k.dark, bevel=1.2)
    if s == 3:                                      # tattered skirt
        c.poly([(7.6, 9.6), (24.4, 9.6), (26.4, 28.6), (5.6, 28.6)], k.base, bevel=2.0)
        for x, y in ((7.6, 29.4), (11.4, 29.8), (15.6, 29.4), (19.8, 29.8), (24.0, 29.4)):
            c.cut_dome((x, y), 1.4, 2.6)
        for x0, x1 in ((11.0, 9.8), (16.0, 16.0), (21.0, 22.2)):
            c.capsule((x0, 12.0), (x1, 25.4), 0.4, k.dark)
    else:
        c.poly([(7.8, 10), (15.2, 10), (14.6, 28.6), (8.8, 28.6)], k.base, bevel=2.0)
        c.poly([(16.8, 10), (24.2, 10), (23.2, 28.6), (17.4, 28.6)], k.base, bevel=2.0, lum=-0.06)
        if s == 4:                                  # bone greaves
            for x in (10.4, 12.6, 19.4, 21.6):
                c.capsule((x, 17.0), (x, 27.4), 0.7, k.mask, lum=-0.04 if x > 16 else 0.0)
            for x in (11.5, 20.5):
                c.dome((x, 16.6), 2.0, 1.4, k.mask)
        else:
            for y in (14.0, 19.4, 24.8):
                c.capsule((8.4, y + 1.2), (14.8, y - 0.6), 0.75, k.acc)
                c._next -= 1
                c.capsule((17.0, y - 0.6), (23.6, y + 1.2), 0.75, k.acc, lum=-0.05)
                c._next -= 1
            c._next += 1
    c.capsule((8.2, 7.4), (23.8, 7.4), 0.9, k.acc)
    if s == 1:
        c.dome((11.6, 19.2), 2.0, 1.8, k.mask, lum=0.05)
        c.dome((20.4, 19.2), 2.0, 1.8, k.mask, lum=-0.02)
    if s == 2 or g == 2:                            # hanging charms
        for x in (10.0, 13.0, 19.0, 22.0):
            c.capsule((x, 8.4), (x, 13.4), 0.5, k.mask, r1=0.3)
            c._next -= 1
            c.dome((x, 13.6), 0.7, 0.7, k.glow if k.top else k.trim)
        c._next += 1
    return c.render()


def summoner_feet(k):
    c, s, g = Canvas(), k.style, k.group

    def foot(ox, oy, lum):
        if s == 3:                                  # bone sandals
            c.poly([(9 + ox, 14 + oy), (16.4 + ox, 14 + oy), (17.4 + ox, 19.6 + oy), (23.6 + ox, 21.6 + oy),
                    (24.6 + ox, 25.6 + oy), (8.8 + ox, 25.6 + oy)], k.base, bevel=1.6, lum=lum)
            for a, b in (((9.2, 15.0), (17.0, 21.0)), ((16.6, 15.0), (9.8, 21.6))):
                c.capsule((a[0] + ox, a[1] + oy), (b[0] + ox, b[1] + oy), 0.7, k.mask, lum=lum)
            c.capsule((18.6 + ox, 21.2 + oy), (24.0 + ox, 22.8 + oy), 0.7, k.mask, lum=lum)
        else:
            c.poly([(9 + ox, 10 + oy), (16.4 + ox, 10 + oy), (17.2 + ox, 18.6 + oy), (23.6 + ox, 21.2 + oy),
                    (24.6 + ox, 25.6 + oy), (8.8 + ox, 25.6 + oy)], k.base, bevel=1.7, lum=lum)
            c.capsule((9.2 + ox, 16.4 + oy), (16.6 + ox, 14.6 + oy), 0.8, k.acc, lum=lum)
            if s == 1:
                c.capsule((9.2 + ox, 11.8 + oy), (16.6 + ox, 11.8 + oy), 0.7, k.leather, lum=lum)
            if s == 4:                              # trailing bandage strips
                for x in (10.0, 12.6):
                    c.capsule((x + ox, 11.0 + oy), (x - 2.6 + ox, 18.0 + oy), 0.5, k.acc, r1=0.3, lum=lum)
                    c._next -= 1
                c._next += 1
        c.poly([(8.4 + ox, 24.4 + oy), (25.0 + ox, 24.4 + oy), (25.0 + ox, 27 + oy), (8.4 + ox, 27 + oy)],
               k.dark, bevel=0.6, lum=lum)
        if g >= 1 and s != 3:
            c.capsule((18.0 + ox, 21.0 + oy), (23.4 + ox, 22.6 + oy), 0.5, k.acc, lum=lum)
        if s == 2 or (g == 2 and s != 3):           # claws
            for dx in (0.0, 1.8):
                c.capsule((24.0 + ox - dx, 25.0 + oy), (26.6 + ox - dx, 27.4 + oy), 0.55, k.mask, r1=0.2, lum=lum)
                c._next -= 1
            c._next += 1
    pair(foot)
    return c.render()


DRAW = {
    ("warrior", "head"): warrior_head, ("warrior", "body"): warrior_body,
    ("warrior", "legs"): warrior_legs, ("warrior", "feet"): warrior_feet,
    ("mage", "head"): mage_head, ("mage", "body"): mage_body,
    ("mage", "legs"): mage_legs, ("mage", "feet"): mage_feet,
    ("ranger", "head"): ranger_head, ("ranger", "body"): ranger_body,
    ("ranger", "legs"): ranger_legs, ("ranger", "feet"): ranger_feet,
    ("summoner", "head"): summoner_head, ("summoner", "body"): summoner_body,
    ("summoner", "legs"): summoner_legs, ("summoner", "feet"): summoner_feet,
}


def assign_styles(design):
    """Write each set's style (0-4) into the design records, by position in its band."""
    seen = {}
    for st in design:
        key = (st["cls"], st["band"])
        i = seen.get(key, 0)
        seen[key] = i + 1
        styles = BAND_STYLES.get(st["band"], [0, 1, 2, 3, 4])
        st["style"] = styles[i % len(styles)]
    return design


def render_piece(st, slot):
    return DRAW[(st["cls"], slot)](Kit(st))
