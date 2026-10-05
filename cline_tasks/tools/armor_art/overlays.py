"""
overlays.py — the armor the player visibly wears, in side view.

Vortex is a side-scroller: the player is drawn facing right and mirrored to face
left. So worn armor is drawn in PROFILE, as four parts that ride the rig's bones
(see 37_player_rig.md):

    head  20x20   rides the head bone
    body  20x22   rides the torso bone
    leg   12x22   rides each leg bone (the rig draws it twice; the back leg darker)
    foot  16x13   rides each foot bone

Because parts move with bones, one sprite per part follows all 13 animations —
no per-frame armor art.

PALETTE FORMAT (what armor_palette.gdshader reads). The art carries no colour:
    R = shade index 0..5, stored 0/51/102/153/204/255
    G = role: 0 base (icon_color), 85 accent (icon_accent), 170 glow, 255 outline/void
    A = coverage
The shader rebuilds the ramps from each piece's icon_color and icon_accent, so one
PNG serves every set that shares a class and design.

Output: 80 shared  (4 classes x 5 designs x 4 parts)  — used by T0-T4 sets
        96 custom  (24 signature sets x 4 parts)      — T5 and NG+ sets, richer
                                                          shapes with glow
"""
import json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "art"))

from pixr import Canvas, Mat, MATS                     # noqa: E402
import mats                                             # noqa: E402,F401
from lib import ellipse_arc                             # noqa: E402
from class_armor import PRESET, chain, _ramp           # noqa: E402

ROLE_G = {"base": 0, "accent": 85, "glow": 170, "void": 255}
BOX = {"head": (6, 5, 20, 20), "body": (6, 5, 20, 22), "leg": (10, 5, 12, 22), "foot": (9, 9, 16, 13)}
OUTLINE_G = 255


def _ix_mat(role, kind, shift=0):
    """A material whose ramp writes the shade index into R and the role into G."""
    name = "ix_%s_%s_%d" % (role, kind, shift)
    if name not in MATS:
        g = ROLE_G[role]
        ramp = []
        for i in range(6):
            j = max(0, min(5, i + shift))
            ramp.append("#%02x%02x00" % (j * 51, g))
        preset = dict(PRESET[kind])
        preset.pop("noise", None)          # noise would jitter the index, not the colour
        preset.pop("noise_scale", None)
        MATS[name] = Mat(ramp, emissive=True if role == "glow" else None, **preset)
    return name


class IndexKit:
    """Same attribute names as class_armor.Kit, but every material writes indices."""

    def __init__(self, cls, style, rich):
        self.style, self.rich = style, rich
        self.group = 2 if rich else 1
        self.top = rich
        bk = {"warrior": "metal", "mage": "cloth", "ranger": "leather", "summoner": "cloth"}[cls]
        ak = {"warrior": "bright", "mage": "bright", "ranger": "leather", "summoner": "bone"}[cls]
        self.base = _ix_mat("base", bk)
        self.dark = _ix_mat("base", bk, -1)
        self.acc = _ix_mat("accent", ak)
        self.trim = _ix_mat("accent", "bright")
        self.cloth = _ix_mat("accent", "cloth", -1)
        self.fur = _ix_mat("accent", "leather", -1)
        self.mask = _ix_mat("accent", "bone", 1)
        self.glow = _ix_mat("glow", "bright")
        self.gem = _ix_mat("accent", "bright", 1)
        self.leather = _ix_mat("base", "leather", -2)
        self.void = _ix_mat("void", "metal")
        self.edge = self.trim


# ═══════════════════════════════ HEAD (profile, facing right) ═══════════════════════════════

def _helm(c, k):
    c.dome((15.4, 15.6), 7.2, 7.4, k.base)
    c.cut_dome((15.4, 31), 20, 9.2)


def head(cls, k):
    c, s = Canvas(), k.style
    if cls == "warrior":
        if s == 0:
            _helm(c, k)
            c.capsule((6.4, 19.0), (25.0, 19.0), 1.2, k.base)
            c.poly([(7.6, 18.4), (12.0, 18.4), (11.6, 23.6), (8.0, 23.0)], k.base, bevel=1.0)
            c.capsule((8.6, 14.2), (22.0, 14.2), 0.6, k.edge)
        elif s == 1:
            chain(c, [(15.0, 9.0), (11.0, 7.0), (7.0, 8.4), (5.6, 12.0)], [1.8, 1.6, 1.2, 0.6], k.cloth)
            _helm(c, k)
            c.poly([(14.0, 15.0), (23.0, 15.4), (23.0, 23.2), (13.6, 23.8)], k.base, bevel=1.2)
            c.capsule((17.6, 18.0), (23.2, 18.0), 0.55, k.void)
            c.capsule((8.4, 19.4), (23.0, 19.4), 0.9, k.edge)
        elif s == 2:
            _helm(c, k)
            c.poly([(14.0, 15.0), (23.0, 15.4), (23.0, 23.2), (13.6, 23.8)], k.base, bevel=1.2)
            c.capsule((17.4, 17.6), (23.0, 17.6), 0.55, k.glow if k.rich else k.void)
            chain(c, [(13.4, 11.4), (11.4, 6.4), (14.0, 3.0), (18.6, 3.0)], [1.7, 1.4, 0.9, 0.35], k.acc)
            c.capsule((8.4, 19.4), (23.0, 19.4), 0.9, k.trim)
            if k.rich:
                c.dome((20.2, 12.6), 1.1, 1.1, k.gem)
        elif s == 3:
            c.poly([(11.6, 12.8), (5.0, 9.4), (2.6, 4.4), (6.4, 6.4), (6.4, 2.6), (9.6, 6.4), (12.6, 9.0)],
                   k.trim, bevel=1.2, ridge=True)
            _helm(c, k)
            c.poly([(8.0, 18.6), (13.4, 18.6), (13.0, 24.0), (8.4, 23.4)], k.base, bevel=1.0)
            c.capsule((21.0, 14.0), (22.4, 21.6), 0.7, k.base)
            c.capsule((8.0, 18.6), (22.6, 18.6), 0.8, k.edge)
        else:
            c.capsule((15.4, 9.0), (15.4, 2.2), 1.3, k.trim, r1=0.25)
            _helm(c, k)
            c.poly([(14.0, 15.0), (23.2, 15.4), (23.2, 23.4), (13.6, 24.0)], k.base, bevel=1.2)
            for x in (18.4, 20.2, 22.0):
                c.capsule((x, 17.2), (x, 22.2), 0.35, k.glow if k.rich else k.void)
                c._next -= 1
            c._next += 1
            c.capsule((8.4, 19.4), (23.0, 19.4), 0.9, k.edge)
    elif cls == "mage":
        if s in (0, 4):
            tall = s == 4
            c.dome((15.6, 18.4), 9.6, 2.2, k.base)
            c.poly([(10.0, 18.0), (21.4, 18.0), (17.0, 6.0 if not tall else 2.4), (14.8, 6.0 if not tall else 2.4)],
                   k.base, bevel=1.6)
            if not tall:
                chain(c, [(15.8, 6.8), (13.0, 4.6), (9.6, 5.2), (8.2, 7.6)], [1.2, 0.9, 0.6, 0.4], k.base)
            c.capsule((10.6, 16.6), (21.0, 16.6), 0.9, k.trim)
            if tall:
                c.dome((16.0, 9.6), 0.6, 0.6, k.glow if k.rich else k.trim)
        elif s == 3:
            c.dome((15.6, 17.6), 11.4, 2.4, k.base)
            c.poly([(10.6, 17.2), (20.6, 17.2), (19.0, 9.6), (15.6, 7.6), (12.2, 9.6)], k.base, bevel=1.6)
            c.capsule((11.0, 15.4), (20.2, 15.4), 0.9, k.cloth)
            c.poly([(11.6, 15.0), (8.6, 10.0), (4.6, 6.4), (6.8, 10.4), (9.4, 14.8)], k.trim, bevel=0.8, ridge=True)
        else:
            c.dome((14.6, 15.4), 7.8, 8.4, k.base)
            c.poly([(8.0, 17.0), (17.0, 17.0), (16.4, 25.4), (7.0, 25.4)], k.base, bevel=1.4)
            c.dome((19.0, 16.4), 3.4, 4.6, k.void)
            c.capsule((20.4, 10.4), (21.2, 21.6), 0.6, k.trim)
            if s == 2:
                ellipse_arc(c, 15.0, 13.4, 6.8, 4.0, 200, 340, 0.6, k.trim)
                c.dome((19.4, 9.8), 1.2, 1.2, k.gem)
                if k.rich:
                    c.dome((20.0, 16.0), 0.6, 0.5, k.glow)
    elif cls == "ranger":
        if s in (0, 3):
            c.poly([(13.0, 13.0), (9.6, 8.6), (6.0, 3.2), (7.6, 8.4), (10.6, 13.0)], k.cloth, bevel=0.9, ridge=True)
            if s == 3:
                c.poly([(9.6, 16.8), (21.6, 16.8), (19.4, 9.4), (12.6, 7.6)], k.base, bevel=1.6)
            else:
                c.dome((15.4, 15.6), 7.0, 6.6, k.base)
                c.cut_dome((15.4, 30), 20, 12.0)
            c.capsule((7.0, 17.6), (25.0, 17.6), 1.1, k.base)
            c.capsule((9.6, 15.2), (21.4, 15.2), 0.6, k.acc)
        elif s == 4:
            c.poly([(9.6, 10.4), (10.4, 4.6), (13.6, 8.6)], k.fur, bevel=1.0, ridge=True)
            c.poly([(7.0, 24.6), (9.0, 11.0), (17.6, 8.6), (24.4, 12.4), (23.0, 16.0), (17.0, 15.0), (16.0, 24.6)],
                   k.fur, bevel=1.8)
            c.dome((22.4, 12.6), 1.6, 1.0, k.fur)
            c.dome((19.6, 18.8), 3.0, 4.2, k.void)
        else:
            c.poly([(7.0, 25.0), (7.6, 12.0), (11.0, 6.4), (6.0, 2.6), (14.0, 5.0), (20.0, 8.6), (23.0, 15.0),
                    (16.6, 25.0)], k.base, bevel=2.0)
            c.dome((20.0, 17.6), 3.2, 4.6, k.void)
            c.capsule((21.6, 12.0), (22.0, 22.4), 0.5, k.acc)
            if s == 2:
                c.poly([(17.0, 18.6), (23.6, 18.4), (23.2, 23.4), (17.4, 24.0)], k.cloth, bevel=0.9)
                if k.rich:
                    c.dome((21.6, 16.4), 0.6, 0.5, k.glow)
    else:  # summoner
        c.dome((14.6, 15.6), 8.2, 8.8, k.base)
        c.poly([(7.4, 17.0), (16.0, 17.0), (15.6, 25.6), (6.4, 25.6)], k.base, bevel=1.4)
        if s == 3:
            c.dome((18.4, 15.0), 4.6, 4.8, k.mask)
            c.poly([(19.6, 16.0), (27.6, 21.4), (26.0, 22.4), (19.0, 19.6)], k.mask, bevel=1.0, ridge=True)
            c.dome((19.6, 14.0), 1.2, 1.3, k.glow if k.rich else k.void)
        elif s == 4:
            c.dome((19.4, 16.6), 3.6, 4.6, k.void)
            c.dome((20.6, 16.0), 1.4, 1.4, k.glow)
            for i in range(4):
                c.dome((13.0 + i * 2.2, 9.6 + i * 0.4), 0.7, 0.6, k.trim)
                c._next -= 1
            c._next += 1
        else:
            if s in (1, 2):
                chain(c, [(14.4, 9.4), (11.0, 6.6), (10.4, 2.8), (12.6, 1.2)], [1.4, 1.1, 0.7, 0.3], k.mask)
            c.dome((18.2, 15.4), 4.8, 5.2, k.mask)
            c.poly([(16.4, 18.0), (22.4, 18.0), (21.8, 23.0), (17.0, 23.0)], k.mask, bevel=1.0)
            c.dome((20.0, 15.0), 1.3, 1.5, k.void)
            if s == 2 and k.rich:
                c.dome((20.0, 15.2), 0.6, 0.7, k.glow)
            c.capsule((19.6, 20.6), (21.8, 20.6), 0.3, k.void)
            if s == 2:
                for x0, top in ((13.4, 5.0), (16.0, 3.6)):
                    c.capsule((x0, 8.4), (x0, top), 0.8, k.trim, r1=0.25)
                    c._next -= 1
                c._next += 1
    return c


# ═══════════════════════════════ BODY (profile) ═══════════════════════════════

def body(cls, k):
    c, s = Canvas(), k.style
    if cls == "mage" and s == 4:
        c.poly([(8.4, 6.6), (14.0, 6.6), (11.4, 27.6), (5.6, 27.6)], k.cloth, bevel=1.2)
    if cls == "ranger":
        c.poly([(8.0, 6.4), (11.6, 5.4), (12.4, 15.4), (8.6, 15.8)], k.leather, bevel=0.9)   # quiver on the back
        c.capsule((9.0, 6.0), (8.2, 2.6), 0.6, k.trim)
        c.capsule((10.6, 5.6), (10.2, 2.2), 0.6, k.trim)
    torso = [(10.4, 6.0), (19.6, 6.0), (22.6, 10.0), (22.0, 20.6), (20.4, 26.0), (11.0, 26.0), (9.6, 18.0)]
    if cls in ("mage", "summoner"):
        torso = [(10.6, 6.0), (19.4, 6.0), (22.4, 10.4), (23.6, 26.6), (8.6, 26.6), (9.6, 16.0)]
    c.poly(torso, k.base, bevel=2.0)
    if cls == "warrior":
        c.capsule((21.6, 10.0), (21.6, 20.0), 0.5, k.base, lum=0.15)
        if s == 2:
            c.capsule((14.0, 6.0), (11.4, 1.8), 1.0, k.acc, r1=0.25)
            c.capsule((16.6, 5.6), (16.2, 1.6), 1.0, k.acc, r1=0.25)
        if s == 3:
            c.dome((15.4, 7.0), 7.4, 3.2, k.fur)
        if s == 4:
            c.poly([(10.0, 6.4), (18.6, 4.6), (20.6, 8.0), (18.4, 13.2), (11.0, 12.6)], k.base, bevel=1.4)
        else:
            c.dome((15.2, 9.4), 4.6, 3.8, k.base)
            ellipse_arc(c, 15.2, 9.4, 4.6, 3.8, 180, 360, 0.5, k.edge)
        if s == 1:
            c.dome((15.0, 12.6), 3.8, 2.4, k.base, lum=-0.06)
        if k.rich or s == 2:
            c.dome((20.4, 14.6), 1.2, 1.2, k.gem)
        c.capsule((10.8, 22.6), (21.6, 22.6), 1.0, k.leather)
        c.poly([(19.6, 21.4), (21.8, 21.4), (21.8, 23.8), (19.6, 23.8)], k.trim, bevel=0.5)
    elif cls == "mage":
        c.capsule((15.0, 8.4), (13.0, 21.0), 1.8, k.base, r1=2.6, lum=0.04)     # sleeve
        c.capsule((11.2, 21.6), (15.6, 22.0), 0.7, k.trim)
        c.capsule((10.0, 15.6), (23.0, 15.6), 1.0, k.cloth if s == 0 else k.trim)
        c.capsule((9.0, 25.8), (23.4, 25.8), 0.7, k.trim)
        if s == 1:
            c.capsule((21.6, 9.0), (22.6, 25.0), 0.7, k.cloth)
        if s == 2:
            c.dome((15.8, 7.4), 6.4, 2.8, k.cloth)
            c.dome((21.0, 10.0), 1.2, 1.2, k.gem)
        if s == 3:
            c.poly([(11.4, 1.8), (17.4, 1.8), (17.0, 7.6), (11.6, 7.6)], k.cloth, bevel=1.0)
            for y in (11.6, 15.6, 19.6):
                c.dome((22.4, y), 0.6, 0.6, k.glow if k.rich else k.trim)
    elif cls == "ranger":
        c.capsule((12.4, 7.6), (21.2, 21.4), 0.9, k.leather)
        c.capsule((10.8, 22.4), (21.6, 22.4), 1.0, k.leather)
        if s == 1:
            c.dome((15.4, 9.0), 3.8, 3.2, k.acc)
        if s == 2:
            c.poly([(9.4, 7.0), (14.0, 6.0), (12.2, 27.0), (7.6, 26.0)], k.cloth, bevel=1.0)
        if s == 3:
            c.dome((15.6, 6.8), 5.8, 2.6, k.fur)
        if s == 4:
            for j, y in enumerate((10.4, 13.0, 15.6, 18.2)):
                for i in range(3):
                    c.dome((14.4 + i * 2.6 + (1.3 if j % 2 else 0), y), 1.3, 1.2, k.acc)
        if k.rich:
            c.dome((20.6, 12.0), 1.0, 1.0, k.gem)
    else:  # summoner
        c.poly([(11.0, 7.2), (19.0, 7.2), (21.6, 12.0), (21.0, 22.6), (11.0, 22.6), (10.4, 12.0)],
               k.base, bevel=1.4, lum=0.08)
        for x, y in ((10.0, 27.4), (14.4, 27.8), (19.0, 27.4), (23.0, 27.8)):
            c.cut_dome((x, y), 1.3, 1.8)
        if s == 4:
            ellipse_arc(c, 18.0, 14.6, 3.6, 3.6, 0, 360, 0.5, k.trim)
            c.dome((18.0, 14.6), 1.1, 1.1, k.glow)
        else:
            c.capsule((20.4, 9.6), (20.4, 20.4), 0.6, k.mask)
            for y in (11.6, 14.4, 17.2):
                chain(c, [(20.4, y), (16.6, y + 0.4), (13.4, y + 1.6)], [0.55, 0.6, 0.45], k.mask)
        if s == 1:
            for i in range(6):
                c.dome((11.6 + i * 2.0, 8.4 + i * 2.6), 0.7, 0.6, k.trim)
        if s == 2:
            c.dome((15.6, 7.4), 2.6, 2.6, k.mask)
            c.dome((16.8, 7.4), 0.6, 0.7, k.glow if k.rich else k.void)
        if s == 3:
            for x in (12.0, 18.0):
                c.capsule((x, 0.4), (x, 8.0), 0.2, k.trim)
        c.capsule((10.0, 23.6), (22.4, 23.6), 0.9, k.dark)
    return c


# ═══════════════════════════════ LEG (one leg, profile) ═══════════════════════════════

def leg(cls, k):
    c, s = Canvas(), k.style
    if cls in ("mage", "summoner") and (cls == "mage" or s == 3):
        # robe panel over the leg
        c.poly([(11.4, 5.6), (19.6, 5.6), (21.4, 26.6), (10.6, 26.6)], k.base, bevel=1.6)
        c.capsule((10.8, 25.8), (21.2, 25.8), 0.7, k.trim if cls == "mage" else k.dark)
        if cls == "summoner":
            for x in (11.4, 15.6, 19.8):
                c.cut_dome((x, 27.4), 1.2, 2.0)
        elif s == 2:
            c.capsule((19.6, 8.0), (20.4, 24.0), 0.45, k.trim)
        elif s == 4:
            c.capsule((12.0, 10.0), (19.6, 16.0), 0.55, k.cloth)
            c.capsule((19.6, 16.0), (12.0, 22.0), 0.55, k.cloth)
        return c
    c.poly([(11.6, 5.6), (20.0, 5.6), (19.6, 16.2), (12.4, 16.2)], k.base, bevel=1.4)
    c.poly([(12.6, 15.6), (19.6, 15.6), (19.0, 26.4), (13.0, 26.4)], k.base, bevel=1.4, lum=-0.03)
    c.dome((18.8, 16.0), 2.2, 1.9, k.acc if cls in ("ranger", "summoner") else k.base)
    if cls == "warrior":
        if s == 1:
            c.poly([(11.2, 5.2), (20.4, 5.2), (20.2, 10.4), (11.4, 10.0)], k.base, bevel=1.0, lum=0.04)
        if s == 2:
            c.capsule((19.4, 15.6), (21.6, 12.6), 0.8, k.acc, r1=0.25)
        if s == 3:
            for j, y in enumerate((7.0, 8.6, 10.2)):
                for i in range(4):
                    c.dome((12.6 + i * 2.0 + (1.0 if j % 2 else 0), y), 0.75, 0.6, k.dark)
                    c._next -= 1
            c._next += 1
        if s == 4:
            for y in (11.0, 20.6):
                c.capsule((12.6, y), (19.4, y), 0.4, k.dark)
        c.capsule((13.2, 22.6), (19.0, 22.6), 0.45, k.edge)
    elif cls == "ranger":
        if s == 3:
            c.poly([(11.0, 5.0), (20.6, 5.0), (19.6, 12.6), (16.0, 14.4), (11.8, 12.6)], k.cloth, bevel=0.9)
        if s == 4:
            for y in (18.6, 21.4, 24.2):
                c.capsule((13.2, y + 0.6), (19.0, y - 0.6), 0.5, k.acc)
        if s == 2:
            c.poly([(17.4, 18.0), (20.2, 18.0), (19.8, 25.6), (17.4, 25.6)], k.acc, bevel=0.6)
        c.capsule((11.6, 6.4), (20.0, 6.4), 0.6, k.acc)
    else:  # summoner wraps / bone greaves
        if s == 4:
            c.capsule((18.6, 17.4), (18.6, 26.0), 0.6, k.mask)
            c.capsule((16.6, 17.4), (16.6, 26.0), 0.6, k.mask)
        else:
            for y in (9.6, 14.6, 19.6, 24.0):
                c.capsule((12.4, y + 1.0), (19.6, y - 0.8), 0.6, k.acc)
                c._next -= 1
            c._next += 1
    return c


# ═══════════════════════════════ FOOT (profile) ═══════════════════════════════

def foot(cls, k):
    c, s = Canvas(), k.style
    low = (cls == "mage" and s != 3) or (cls == "ranger" and s == 4) or (cls == "summoner" and s == 3)
    top = 13.6 if low else 10.0
    pts = [(11.0, top), (17.0, top), (17.2, 16.8), (23.0, 18.0), (23.6, 21.0), (10.6, 21.0)]
    if cls == "mage" and s in (0, 1, 2):
        pts = [(11.0, top), (17.0, top), (17.6, 16.8), (22.8, 17.4), (24.6, 15.8), (23.6, 21.0), (10.6, 21.0)]
    c.poly(pts, k.base, bevel=1.4)
    c.capsule((10.6, 20.6), (23.6, 20.6), 0.7, k.dark)
    if cls == "warrior":
        if s == 3:
            c.dome((14.0, 10.6), 3.6, 1.8, k.fur)
        else:
            c.capsule((10.8, 10.8), (17.2, 10.8), 0.9, k.edge)
        if s == 2:
            c.capsule((11.0, 16.0), (8.0, 14.4), 0.7, k.acc, r1=0.2)
        if s in (1, 4) or k.rich:
            c.dome((21.2, 18.6), 1.8, 1.4, k.base, lum=0.06)
    elif cls == "mage":
        c.capsule((10.8, top + 0.6), (17.2, top + 0.6), 0.8, k.trim)
        if s in (0, 1, 2):
            c.dome((24.4, 15.8), 0.7, 0.7, k.gem if k.rich else k.trim)
    elif cls == "ranger":
        if s == 3:
            c.dome((14.0, 10.6), 3.6, 1.8, k.fur)
        elif s != 4:
            c.poly([(10.6, 9.6), (17.6, 9.6), (17.4, 12.6), (10.8, 12.6)], k.acc, bevel=0.8)
        c.capsule((17.4, 17.4), (21.4, 18.6), 0.5, k.leather)
    else:
        if s == 3:
            c.capsule((11.4, 15.0), (17.2, 18.6), 0.6, k.mask)
            c.capsule((17.0, 15.0), (12.0, 18.6), 0.6, k.mask)
        else:
            c.capsule((11.2, 15.6), (17.0, 13.6), 0.6, k.acc)
            c.capsule((17.6, 17.6), (22.0, 18.8), 0.5, k.acc)
        if s == 2 or k.rich:
            c.capsule((22.6, 20.0), (24.8, 21.6), 0.45, k.mask, r1=0.15)
    return c


PARTS = {"head": head, "body": body, "leg": leg, "foot": foot}
SLOT_PART = {"head": "head", "body": "body", "legs": "leg", "feet": "foot"}


def render_part(cls, part, style, rich):
    k = IndexKit(cls, style, rich)
    c = PARTS[part](cls, k)
    img = np.array(c.render(outline=False))
    # Outline: every empty pixel touching the silhouette gets the outline role.
    cov = img[:, :, 3] > 0
    pad = np.pad(cov, 1)
    near = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
    ring = near & ~cov
    img[ring] = (0, OUTLINE_G, 0, 255)
    x0, y0, w, h = BOX[part]
    return Image.fromarray(img[y0:y0 + h, x0:x0 + w], "RGBA")


def _ramp_rgb(hexcol, lift=0.0):
    return [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in _ramp(hexcol, lift)]


def tint(img, color, accent, glow=1.0):
    """Python twin of armor_palette.gdshader, for previews and the probe."""
    a = np.array(img).astype(int)
    out = np.zeros_like(a)
    base, acc, glw = _ramp_rgb(color), _ramp_rgb(accent), _ramp_rgb(accent, 0.18)
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            r, g, _, al = a[y, x]
            if al < 128:
                continue
            i = int(round(r / 51))
            if g > 212:
                out[y, x] = (0x1a, 0x1a, 0x2e, 255)
            elif g > 127:
                out[y, x] = (*glw[i], 255)
            elif g > 42:
                out[y, x] = (*acc[i], 255)
            else:
                out[y, x] = (*base[i], 255)
    return Image.fromarray(out.astype(np.uint8), "RGBA")


# Where each part sits in the 48x72 rig frame (feet on the bottom edge), for the
# preview. These mirror the bone anchors specified in 37_player_rig.md.
ANCHOR = {"leg_back": (16, 41), "leg_front": (19, 42), "foot_back": (16, 59), "foot_front": (20, 60),
          "body": (13, 21), "head": (13, 3)}


def compose(parts):
    """parts: dict part -> tinted RGBA image. Returns one 48x72 frame."""
    f = Image.new("RGBA", (48, 72), (0, 0, 0, 0))

    def put(img, key, dim=1.0):
        if dim != 1.0:
            arr = np.array(img).astype(float)
            arr[:, :, :3] *= dim
            img = Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGBA")
        f.alpha_composite(img, ANCHOR[key])
    put(parts["leg"], "leg_back", 0.72)
    put(parts["foot"], "foot_back", 0.72)
    put(parts["body"], "body")
    put(parts["leg"], "leg_front")
    put(parts["foot"], "foot_front")
    put(parts["head"], "head")
    return f


def main():
    design = json.load(open(sys.argv[1]))
    out_dir = sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    n_shared = n_custom = 0
    for cls in ("warrior", "mage", "ranger", "summoner"):
        for style in range(5):
            for part in ("head", "body", "leg", "foot"):
                render_part(cls, part, style, False).save(
                    os.path.join(out_dir, "%s_%d_%s.png" % (cls, style, part)))
                n_shared += 1
    for st in design:
        if not st["custom_overlay"]:
            continue
        for part in ("head", "body", "leg", "foot"):
            render_part(st["cls"], part, st["style"], True).save(
                os.path.join(out_dir, "%s_%s.png" % (st["set_id"], part)))
            n_custom += 1
    print("overlays: %d shared + %d custom = %d PNGs" % (n_shared, n_custom, n_shared + n_custom))


if __name__ == "__main__":
    main()
