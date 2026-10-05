"""Item families for the Vortex catalog. Every function returns a 32x32 RGBA
PIL image. Coordinates are sprite units (0..32, y down); light from top-left."""
import math
from pixr import Canvas
import mats  # noqa: F401  (registers the extra materials)


def unit(dx, dy):
    L = math.hypot(dx, dy)
    return (dx / L, dy / L)


def along(p, d, s):
    return (p[0] + d[0] * s, p[1] + d[1] * s)


def frame(base, top):
    """Point helper for a diagonal item: P(s, off) along the shaft and to its left."""
    d = unit(top[0] - base[0], top[1] - base[1])
    p = (d[1], -d[0])
    return d, p, (lambda s, off=0.0: (base[0] + d[0] * s + p[0] * off, base[1] + d[1] * s + p[1] * off))


def ellipse_arc(c, cx, cy, rx, ry, a0, a1, r, mat, steps=36, lum=0.0):
    for i in range(steps):
        ta = math.radians(a0 + (a1 - a0) * i / steps)
        tb = math.radians(a0 + (a1 - a0) * (i + 1) / steps)
        c.capsule((cx + rx * math.cos(ta), cy + ry * math.sin(ta)),
                  (cx + rx * math.cos(tb), cy + ry * math.sin(tb)), r, mat, lum=lum)
        c._next -= 1
    c._next += 1


# =============================================================== tools
def pickaxe(head, handle='wood', wrap='leather'):
    c = Canvas()
    base, top = (5, 28), (20, 11)
    d = unit(top[0] - base[0], top[1] - base[1])
    c.capsule(base, top, 1.15, handle)
    apex = along(top, d, 1.6)
    rad = 12.5
    center = (apex[0] - d[0] * rad, apex[1] - d[1] * rad)
    a = math.degrees(math.atan2(d[1], d[0]))
    c.arc(center, rad, a - 60, a + 60, 0.7, 3.1, 0.7, head)
    c.capsule(along(top, d, -2.2), along(top, d, 0.3), 1.65, wrap)
    return c.render()


def axe(head, handle='wood', wrap='leather'):
    c = Canvas()
    c.capsule((7, 29.5), (21.5, 4.5), 1.25, handle)
    blade = [(20.6, 5.2), (14.5, 6.6), (9.6, 3.0), (6.4, 4.6), (4.4, 9.6), (5.2, 14.6),
             (8.4, 18.2), (12.8, 14.4), (17.0, 14.6)]
    c.poly(blade, head, bevel=2.3)
    edge = [(9.4, 3.8), (6.6, 5.6), (5.2, 9.6), (5.9, 13.8), (8.4, 17.0)]
    for e0, e1 in zip(edge, edge[1:]):
        c.capsule(e0, e1, 0.55, head, flat=0.5, lum=0.3)
    c.poly([(21.6, 7.6), (24.2, 8.8), (23.2, 11.6), (20.0, 11.0)], head, bevel=1.0)
    c.capsule((20.9, 6.0), (17.4, 12.6), 1.6, wrap)
    return c.render()


def hammer(head, handle='wood', wrap='leather'):
    c = Canvas()
    base, top = (6, 29), (19.5, 10.5)
    d, p, P = frame(base, top)
    c.capsule(base, top, 1.2, handle)
    L = math.hypot(top[0] - base[0], top[1] - base[1])
    blk = [P(L - 3.5, 7.5), P(L + 3.8, 7.5), P(L + 3.8, -7.5), P(L - 3.5, -7.5)]
    c.poly(blk, head, bevel=1.8)
    c.poly([P(L - 2.2, 8.9), P(L + 2.5, 8.9), P(L + 2.5, 7.0), P(L - 2.2, 7.0)], head, bevel=0.9, lum=0.1)
    c.poly([P(L - 2.2, -7.0), P(L + 2.5, -7.0), P(L + 2.5, -8.9), P(L - 2.2, -8.9)], head, bevel=0.9, lum=-0.05)
    c.capsule(P(L - 5.5), P(L - 3.6), 1.6, wrap)
    return c.render()


# =============================================================== weapons
def sword(blade, guard='gold', grip='leather', wide=1.0, length=1.0):
    c = Canvas()
    G = (10.5, 21.5)
    T = (10.5 + 17 * length, 21.5 - 17 * length)
    d = unit(T[0] - G[0], T[1] - G[1])
    p = (-d[1], d[0])
    w0, w1 = 2.1 * wide, 1.7 * wide
    tipb = along(T, d, -4.5)
    pts = [(G[0] + p[0] * w0, G[1] + p[1] * w0), (tipb[0] + p[0] * w1, tipb[1] + p[1] * w1), T,
           (tipb[0] - p[0] * w1, tipb[1] - p[1] * w1), (G[0] - p[0] * w0, G[1] - p[1] * w0)]
    c.poly(pts, blade, bevel=2.0 * wide, ridge=True)
    c.capsule(along(G, d, 1.0), along(T, d, -5.0), 0.38, blade, flat=0.4, lum=-0.12)   # fuller
    c.capsule(along(G, d, -5.2), G, 1.05, grip)
    c.capsule((G[0] + p[0] * 4.6, G[1] + p[1] * 4.6), (G[0] - p[0] * 4.6, G[1] - p[1] * 4.6), 1.15, guard)
    c.dome(along(G, d, -6.4), 1.7, 1.7, guard)
    return c.render()


def dagger(blade, guard='leather', grip='leather'):
    c = Canvas()
    G, T = (12.5, 19.5), (26, 6)
    d = unit(T[0] - G[0], T[1] - G[1])
    p = (-d[1], d[0])
    pts = [(G[0] + p[0] * 1.9, G[1] + p[1] * 1.9), along(T, d, -3.0), T,
           (G[0] - p[0] * 1.9, G[1] - p[1] * 1.9)]
    pts[1] = (pts[1][0] + p[0] * 1.3, pts[1][1] + p[1] * 1.3)
    c.poly(pts, blade, bevel=1.7, ridge=True)
    c.capsule(along(G, d, -6.0), G, 1.15, grip)
    c.capsule((G[0] + p[0] * 3.2, G[1] + p[1] * 3.2), (G[0] - p[0] * 3.2, G[1] - p[1] * 3.2), 1.05, guard)
    c.dome(along(G, d, -7.0), 1.45, 1.45, guard)
    return c.render()


def spear(head, shaft='wood', wrap='leather'):
    c = Canvas()
    base, top = (3.5, 30.5), (22, 10)
    d, p, P = frame(base, top)
    c.capsule(base, top, 0.95, shaft)
    L = math.hypot(top[0] - base[0], top[1] - base[1])
    leaf = [P(L - 1.0, 0.0), P(L + 2.0, 2.3), P(L + 7.5, 1.6), P(L + 11.2, 0.0), P(L + 7.5, -1.6), P(L + 2.0, -2.3)]
    c.poly(leaf, head, bevel=1.8, ridge=True)
    c.capsule(P(L - 3.4), P(L - 0.6), 1.35, wrap)
    c.capsule(P(L - 1.0), P(L + 0.4), 1.25, head)
    return c.render()


def mace(head, handle='wood', wrap='leather'):
    c = Canvas()
    c.capsule((6.5, 28.5), (18, 15), 1.15, handle)
    c.capsule((6.0, 29.0), (9.2, 25.4), 1.45, wrap)
    cx, cy = 21.0, 11.0
    for k in range(8):
        a = math.radians(k * 45 + 22.5)
        c.capsule((cx + math.cos(a) * 4.0, cy + math.sin(a) * 4.0),
                  (cx + math.cos(a) * 7.2, cy + math.sin(a) * 7.2), 1.3, head, r1=0.35)
    c.dome((cx, cy), 5.2, 5.2, head)
    c.capsule((17.6, 15.4), (19.2, 13.6), 1.7, head)
    return c.render()


def bow(limb='wood', string='string', grip='leather', tip=None):
    c = Canvas()
    c.capsule((12.6, 4.2), (12.6, 27.8), 0.32, string)
    c.arc((5.0, 16.0), 14.0, -58, 58, 0.75, 1.8, 0.75, limb)
    if tip:
        c.dome((12.6, 4.4), 1.3, 1.3, tip)
        c.dome((12.6, 27.6), 1.3, 1.3, tip)
    c.capsule((19.0, 13.3), (19.0, 18.7), 1.8, grip)
    return c.render()


def staff(gem, shaft='darkwood', metal='gold'):
    c = Canvas()
    c.capsule((6, 29), (20, 11), 1.15, shaft)
    for s in (0.25, 0.55):
        x, y = 6 + 14 * s, 29 - 18 * s
        c.capsule((x - 0.6, y + 0.8), (x + 0.6, y - 0.8), 1.55, metal)
    c.arc((22.2, 8.4), 3.6, 110, 250, 0.6, 0.8, 0.6, metal)
    c.arc((22.2, 8.4), 3.6, -70, 70, 0.6, 0.8, 0.6, metal)
    c.poly([(22.4, 1.2), (27.0, 7.4), (22.4, 14.0), (18.0, 7.4)], gem, bevel=3.2, ridge=True)
    c.dome((20, 11.8), 1.9, 1.9, metal)
    return c.render()


def wand(gem, shaft='wood', metal='gold'):
    c = Canvas()
    c.capsule((9, 26), (20, 13), 0.95, shaft)
    c.capsule((8.2, 27.0), (11.0, 23.6), 1.3, metal)
    c.capsule((19.0, 14.3), (20.6, 12.4), 1.5, metal)
    c.dome((22.4, 10.0), 3.0, 3.0, gem)
    for (x, y, r) in ((27.5, 5.5, 0.8), (25.5, 3.0, 0.6), (28.8, 9.5, 0.55)):
        c.dome((x, y), r, r, gem, lum=0.4)
    return c.render()


def arrows(tip, shaft='wood', fletch='feather'):
    c = Canvas()
    for k, off in enumerate((-3.2, 0.0, 3.2)):
        b = (6 + off, 27 + off * 0.2)
        t = (24 + off, 7 + off * 0.2)
        d, p, P = frame(b, t)
        L = math.hypot(t[0] - b[0], t[1] - b[1])
        c.capsule(b, t, 0.5, shaft)
        c.poly([P(-0.5, 0), P(3.5, 1.6), P(4.5, 1.6), P(1.8, 0)], fletch, bevel=0.6)
        c.poly([P(-0.5, 0), P(3.5, -1.6), P(4.5, -1.6), P(1.8, 0)], fletch, bevel=0.6)
        c.poly([P(L - 0.5, 1.3), P(L + 3.2, 0), P(L - 0.5, -1.3)], tip, bevel=0.9, ridge=True)
    return c.render()


def throwing_knives(blade):
    c = Canvas()
    for (b, t) in (((6, 24), (22, 8)), ((11, 28), (27, 12))):
        d, p, P = frame(b, t)
        L = math.hypot(t[0] - b[0], t[1] - b[1])
        c.poly([P(5, 1.5), P(L - 3, 1.2), P(L, 0), P(L - 3, -1.2), P(5, -1.5)], blade, bevel=1.3, ridge=True)
        c.capsule(P(0.5), P(5), 1.0, 'leather')
        c.dome(P(0), 1.3, 1.3, blade)
    return c.render()


# =============================================================== armour
def helmet(metal, crest=None, horns=None, visor='slot'):
    c = Canvas()
    if crest:
        c.arc((16, 9.5), 4.5, 200, 340, 1.4, 2.2, 1.4, crest)
    if horns:
        c.arc((6.0, 10.0), 6.0, 150, 250, 0.4, 1.4, 1.8, horns)
        c.arc((26.0, 10.0), 6.0, -70, 30, 1.8, 1.4, 0.4, horns)
    c.dome((16, 18), 10.5, 11, metal)
    c.cut_dome((16, 36), 30, 14)
    c.poly([(9, 19), (23, 19), (22, 27), (18.5, 27.5), (18, 21.5), (14, 21.5), (13.5, 27.5), (10, 27)], metal, bevel=1.4)
    if visor == 'slot':
        c.poly([(13.2, 21.3), (18.8, 21.3), (18.4, 27.0), (13.6, 27.0)], 'void', bevel=0.5)
    else:
        c.poly([(10.5, 21.6), (21.5, 21.6), (21.0, 23.6), (11.0, 23.6)], 'void', bevel=0.5)
    c.capsule((6.2, 19.2), (25.8, 19.2), 1.5, metal, lum=0.05)
    for x in (8.5, 12.5, 19.5, 23.5):
        c.dome((x, 19.2), 0.9, 0.9, 'gold' if metal != 'gold' else 'iron')
    return c.render()


def chestplate(metal, trim='gold', belt='leather'):
    c = Canvas()
    body = [(8, 7.5), (12.5, 6.5), (16, 9.5), (19.5, 6.5), (24, 7.5), (24.5, 16), (22.5, 27),
            (9.5, 27), (7.5, 16)]
    c.poly(body, metal, bevel=2.6)
    c.capsule((16, 11), (16, 23), 0.55, metal, flat=0.3, lum=0.15)
    c.dome((6.6, 9.6), 4.4, 3.8, metal)
    c.dome((25.4, 9.6), 4.4, 3.8, metal)
    ellipse_arc(c, 6.6, 9.6, 4.4, 3.8, 180, 360, 0.55, trim)
    ellipse_arc(c, 25.4, 9.6, 4.4, 3.8, 180, 360, 0.55, trim)
    c.capsule((10.0, 24.0), (22.0, 24.0), 1.3, belt)
    c.poly([(14.8, 22.6), (17.2, 22.6), (17.2, 25.4), (14.8, 25.4)], trim, bevel=0.6)
    c.capsule((12.6, 7.4), (16, 10.4), 0.55, trim)
    c.capsule((19.4, 7.4), (16, 10.4), 0.55, trim)
    return c.render()


def leggings(metal, cloth='leather', trim='gold'):
    c = Canvas()
    c.poly([(8, 6), (24, 6), (24.5, 11), (7.5, 11)], cloth, bevel=1.2)
    c.poly([(7.5, 10), (15.2, 10), (14.6, 28.5), (8.6, 28.5)], metal, bevel=2.0)
    c.poly([(16.8, 10), (24.5, 10), (23.4, 28.5), (17.4, 28.5)], metal, bevel=2.0)
    c.dome((11.6, 18.8), 2.7, 2.2, metal)
    c.dome((20.4, 18.8), 2.7, 2.2, metal)
    c.capsule((8.0, 7.2), (24.0, 7.2), 1.0, trim)
    return c.render()


def boots(metal, cloth='leather', trim=None):
    c = Canvas()
    for k, (ox, oy, lum) in enumerate(((5.0, -1.5, -0.12), (0.0, 1.5, 0.0))):
        pts = [(9 + ox, 6 + oy), (17 + ox, 6 + oy), (17 + ox, 18 + oy), (25 + ox, 21 + oy), (25.5 + ox, 26 + oy),
               (8.5 + ox, 26 + oy)]
        c.poly(pts, metal, bevel=1.8, lum=lum)
        c.poly([(8.3 + ox, 24.3 + oy), (25.8 + ox, 24.3 + oy), (25.8 + ox, 27 + oy), (8.3 + ox, 27 + oy)], cloth, bevel=0.6, lum=lum)
        c.capsule((8.8 + ox, 7.4 + oy), (17.2 + ox, 7.4 + oy), 1.3, trim or cloth, lum=lum)
    return c.render()


def shield(face, rim='iron', boss='gold', emblem=None):
    c = Canvas()
    pts = [(5, 5), (27, 5), (27, 15), (23, 23), (16, 29), (9, 23), (5, 15)]
    c.poly(pts, rim, bevel=1.4)
    inner = [(7, 7), (25, 7), (25, 14.6), (21.6, 21.6), (16, 26.4), (10.4, 21.6), (7, 14.6)]
    c.poly(inner, face, bevel=2.2)
    if emblem:
        c.poly([(16, 9.5), (20.5, 15), (16, 21.5), (11.5, 15)], emblem, bevel=1.6, ridge=True)
    c.dome((16, 15), 2.2, 2.2, boss)
    return c.render()


# =============================================================== ores, bars, coins
def ore_chunk(ore, stone='stone'):
    c = Canvas()
    blob = [(5, 18), (7, 11), (12, 7), (19, 6), (25, 9), (28, 15), (27, 22), (22, 26), (14, 27), (8, 24)]
    c.poly(blob, stone, bevel=3.5)
    for (x, y, r) in ((12, 13, 2.3), (19.5, 11, 1.8), (21.5, 19, 2.4), (11.5, 21, 1.7), (16.5, 17, 1.4), (25, 14.5, 1.3)):
        c.dome((x, y), r, r * 0.9, ore)
    return c.render()


def ingot(metal):
    c = Canvas()
    c.facet([(6, 15.5), (26, 15.5), (26.5, 22), (5.5, 22)], metal, (0, 0.35, 1.0))
    c.facet([(9, 10), (23, 10), (26, 15.5), (6, 15.5)], metal, (0, -0.7, 0.75))
    c.capsule((9.5, 10.6), (22.5, 10.6), 0.45, metal, flat=0.6, lum=0.25)
    return c.render()


def ingot_stack(metal):
    c = Canvas()
    for (ox, oy) in ((-4.5, 4.0), (4.5, 4.0), (0.0, -2.5)):
        c.facet([(10 + ox, 15.5 + oy), (22 + ox, 15.5 + oy), (22.4 + ox, 20 + oy), (9.6 + ox, 20 + oy)], metal, (0, 0.35, 1.0))
        c.facet([(12 + ox, 12 + oy), (20 + ox, 12 + oy), (22 + ox, 15.5 + oy), (10 + ox, 15.5 + oy)], metal, (0, -0.7, 0.75))
    return c.render()


def coin(metal, emblem=None):
    c = Canvas()
    c.dome((16, 16), 10.5, 10.5, metal, flat=1.4)
    ellipse_arc(c, 16, 16, 8.6, 8.6, 0, 360, 0.6, metal, lum=-0.18)
    if emblem:
        c.poly([(16, 10.5), (20.5, 16), (16, 21.5), (11.5, 16)], emblem, bevel=2.0, ridge=True)
    else:
        c.dome((16, 16), 3.2, 3.2, metal, lum=0.1)
    return c.render()


def nugget_pile(metal):
    c = Canvas()
    for (x, y, rx, ry) in ((10, 21, 4.5, 3.6), (20, 22, 5, 3.8), (15.5, 16, 4.6, 3.8), (23, 15.5, 3.2, 2.7), (8.5, 14.5, 2.8, 2.4)):
        c.dome((x, y), rx, ry, metal)
    return c.render()


# =============================================================== gems & jewellery
def gem(mat, cut=0):
    c = Canvas()
    if cut == 0:      # brilliant, side view
        F = [([(5, 13), (11, 7.5), (13.5, 7.5), (10, 13)], (-0.65, -0.45, 0.6)),
             ([(10, 13), (13.5, 7.5), (18.5, 7.5), (22, 13)], (0, -0.6, 0.8)),
             ([(22, 13), (18.5, 7.5), (21, 7.5), (27, 13)], (0.65, -0.45, 0.6)),
             ([(5, 13), (10, 13), (16, 27.5)], (-0.7, 0.25, 0.6)),
             ([(10, 13), (16, 13), (16, 27.5)], (-0.2, 0.35, 0.9)),
             ([(16, 13), (22, 13), (16, 27.5)], (0.25, 0.4, 0.85)),
             ([(22, 13), (27, 13), (16, 27.5)], (0.7, 0.3, 0.6))]
        for pts, n in F:
            c.facet(pts, mat, n)
        c.capsule((12.5, 9.4), (15.5, 9.4), 0.5, mat, lum=0.35)
    elif cut == 1:    # round brilliant, top view
        cx, cy, R, r = 16, 16, 11, 5.5
        for k in range(8):
            a0 = math.radians(k * 45 - 22.5)
            a1 = math.radians(k * 45 + 22.5)
            am = (a0 + a1) / 2
            pts = [(cx + R * math.cos(a0), cy + R * math.sin(a0)), (cx + R * math.cos(a1), cy + R * math.sin(a1)),
                   (cx + r * math.cos(a1), cy + r * math.sin(a1)), (cx + r * math.cos(a0), cy + r * math.sin(a0))]
            c.facet(pts, mat, (math.cos(am) * 0.7, math.sin(am) * 0.7, 0.7))
        octo = [(cx + r * math.cos(math.radians(k * 45 - 22.5)), cy + r * math.sin(math.radians(k * 45 - 22.5))) for k in range(8)]
        c.facet(octo, mat, (0, 0, 1))
        c.dome((13.5, 13.0), 1.2, 0.8, mat, lum=0.5)
    elif cut == 2:    # emerald (step) cut
        outer = [(9, 5), (23, 5), (27, 9), (27, 23), (23, 27), (9, 27), (5, 23), (5, 9)]
        inner = [(11.5, 9.5), (20.5, 9.5), (22.5, 11.5), (22.5, 20.5), (20.5, 22.5), (11.5, 22.5), (9.5, 20.5), (9.5, 11.5)]
        normals = [(0, -0.8, 0.6), (0.6, -0.6, 0.6), (0.8, 0, 0.6), (0.6, 0.6, 0.6), (0, 0.8, 0.6), (-0.6, 0.6, 0.6), (-0.8, 0, 0.6), (-0.6, -0.6, 0.6)]
        for k in range(8):
            c.facet([outer[k], outer[(k + 1) % 8], inner[(k + 1) % 8], inner[k]], mat, normals[k])
        c.facet(inner, mat, (-0.1, -0.15, 1))
        c.capsule((12.5, 12.5), (15, 12.5), 0.6, mat, lum=0.4)
    else:             # raw crystal cluster
        c.poly([(16, 2.5), (20.5, 9), (20, 26), (12, 26), (11.5, 9)], mat, bevel=3.5, ridge=True)
        c.poly([(7.5, 10), (11.5, 14), (11, 27), (5, 27), (4.5, 15)], mat, bevel=2.6, ridge=True, lum=-0.08)
        c.poly([(25, 12), (28.5, 17), (27.5, 27), (21.5, 27), (21, 17)], mat, bevel=2.6, ridge=True, lum=-0.05)
    return c.render()


def ring(band, gem_mat):
    c = Canvas()
    ellipse_arc(c, 16, 19, 8.2, 7.4, 0, 360, 1.5, band)
    c.dome((16, 10.6), 3.6, 3.2, band)
    c.dome((16, 9.6), 2.6, 2.4, gem_mat)
    for (x, y) in ((13.3, 8.3), (18.7, 8.3), (13.3, 11.4), (18.7, 11.4)):
        c.dome((x, y), 0.7, 0.7, band)
    return c.render()


def amulet(chain, gem_mat):
    c = Canvas()
    for k in range(13):
        t = k / 12
        x = 5 + 22 * t
        y = 3 + 13 * (1 - (2 * t - 1) ** 2)
        c.dome((x, y), 1.05, 0.85, chain)
    c.dome((16, 22), 6.0, 6.6, chain)
    c.dome((16, 22), 4.2, 4.8, gem_mat)
    c.dome((16, 15.2), 1.5, 1.5, chain)
    return c.render()


def charm(mat, accent):
    c = Canvas()
    ellipse_arc(c, 16, 7, 3.0, 3.0, 0, 360, 0.7, accent)
    c.poly([(16, 9.5), (24, 15), (21, 27), (11, 27), (8, 15)], mat, bevel=2.6, ridge=True)
    c.dome((16, 18), 2.4, 2.4, accent)
    return c.render()


# =============================================================== potions
def flask(liquid, glass='glass', cork='wood'):
    c = Canvas()
    c.dome((16, 21), 8.6, 8.4, glass)
    c.dome((16, 22.2), 7.0, 6.8, liquid, flat=0.15)
    c.capsule((16, 9.5), (16, 13.5), 2.1, glass)
    c.capsule((16, 5.3), (16, 8.6), 2.5, cork)
    c.capsule((11.3, 17.5), (12.5, 15.2), 0.75, glass, lum=0.45)
    return c.render()


def vial(liquid, glass='glass', cork='wood'):
    c = Canvas()
    c.capsule((16, 9), (16, 26.5), 4.6, glass)
    c.capsule((16, 14), (16, 26.2), 3.6, liquid, flat=0.15)
    c.capsule((16, 4.5), (16, 7.6), 3.3, cork)
    c.capsule((13.4, 12.5), (13.4, 22.0), 0.6, glass, lum=0.45)
    return c.render()


def bottle(liquid, glass='glass', cork='wood'):
    c = Canvas()
    c.poly([(9.5, 13), (22.5, 13), (23.5, 28), (8.5, 28)], glass, bevel=2.0)
    c.poly([(11, 17), (21, 17), (21.8, 26.6), (10.2, 26.6)], liquid, bevel=1.6)
    c.capsule((16, 8.5), (16, 13.0), 2.4, glass)
    c.capsule((16, 4.4), (16, 8.0), 2.8, cork)
    c.capsule((11.6, 15.5), (11.6, 24.5), 0.6, glass, lum=0.45)
    return c.render()


def big_flask(liquid, glass='glass', cork='wood', band='gold'):
    c = Canvas()
    c.dome((16, 19.5), 11.0, 11.0, glass)
    c.dome((16, 21.0), 9.2, 8.8, liquid, flat=0.15)
    c.capsule((16, 6.5), (16, 10.0), 2.4, glass)
    c.capsule((16, 2.8), (16, 6.0), 2.8, cork)
    c.capsule((12.6, 9.2), (19.4, 9.2), 0.9, band)
    c.capsule((9.5, 15.0), (11.0, 12.4), 0.85, glass, lum=0.45)
    return c.render()


# =============================================================== food
def apple(skin='apple', leaf='leaf'):
    c = Canvas()
    c.dome((16, 18.5), 10.2, 9.6, skin)
    c.dome((16, 9.6), 2.2, 1.2, skin, lum=-0.35)
    c.capsule((16, 10), (17.6, 4.8), 0.75, 'darkwood')
    c.poly([(18, 6.5), (21.5, 3.5), (26, 4), (23, 7.5)], leaf, bevel=1.2, ridge=True)
    return c.render()


def berries(skin, leaf='leaf'):
    c = Canvas()
    c.capsule((16, 4), (16, 10), 0.6, 'darkwood')
    c.poly([(16, 6), (21, 3), (25.5, 5), (21, 8)], leaf, bevel=1.0, ridge=True)
    for (x, y) in ((12, 14), (19, 13.5), (15.5, 19), (9.5, 21), (21.5, 20.5), (14, 25.5), (19.5, 26)):
        c.dome((x, y), 3.6, 3.6, skin)
    return c.render()


def bread():
    c = Canvas()
    c.dome((16, 19), 12.5, 8.4, 'bread')
    c.cut_dome((16, 34), 30, 7.5)
    for x in (10, 15, 20):
        c.capsule((x - 1.6, 14.5), (x + 1.6, 18.5), 0.55, 'crumb')
    return c.render()


def meat(cooked=True):
    m = 'meat_cooked' if cooked else 'meat_raw'
    c = Canvas()
    c.capsule((6.5, 25.5), (13.5, 18.5), 1.6, 'bone_m')
    c.dome((5.6, 27.2), 2.0, 2.0, 'bone_m')
    c.dome((4.0, 25.0), 1.9, 1.9, 'bone_m')
    c.dome((18.5, 13.5), 9.2, 8.2, m)
    if not cooked:
        ellipse_arc(c, 18.5, 13.5, 6.5, 5.6, 200, 330, 0.6, 'fat')
    return c.render()


def fish(skin, fin=None):
    c = Canvas()
    fin = fin or skin
    c.poly([(3, 9), (9, 15), (3, 22)], fin, bevel=1.4)
    c.dome((17, 15.5), 11, 6.5, skin)
    c.poly([(14, 9.5), (19, 5.5), (22, 9.5)], fin, bevel=1.0)
    c.dome((24.5, 13.8), 1.5, 1.5, 'void')
    c.dome((24.0, 13.3), 0.6, 0.6, 'cloth_white')
    ellipse_arc(c, 21.0, 15.5, 2.8, 4.5, 260, 460, 0.45, skin, lum=-0.3)
    return c.render()


def carrot():
    c = Canvas()
    c.poly([(9, 9), (14, 6), (26.5, 26.5)], 'carrot', bevel=2.4, ridge=True)
    for (a, b) in (((10, 7.5), (5, 2)), ((11.5, 7.0), (10, 1)), ((12.8, 7.3), (15.5, 2))):
        c.capsule(a, b, 0.9, 'leaf', r1=0.5)
    for y in (12, 16, 20):
        c.capsule((11 + (y - 12) * 0.62, y), (13.5 + (y - 12) * 0.62, y - 0.6), 0.35, 'carrot', lum=-0.3)
    return c.render()


def potato():
    c = Canvas()
    c.dome((16, 17), 11, 8.6, 'potato')
    for (x, y) in ((11, 14), (19, 13), (21, 20), (13, 20.5)):
        c.dome((x, y), 0.8, 0.8, 'potato', lum=-0.35)
    return c.render()


def mushroom(cap, stem='mush_stem', spots='cloth_white'):
    c = Canvas()
    c.dome((16, 14), 12, 9, cap)
    c.cut_dome((16, 32), 30, 15.5)
    c.capsule((16, 17.5), (16, 27), 3.2, stem)
    c.dome((16, 27.5), 4.6, 1.6, stem, lum=-0.15)
    for (x, y, r) in ((10.5, 11, 1.5), (17, 8.5, 1.8), (22, 12.5, 1.3), (14.5, 14.8, 1.0)):
        c.dome((x, y), r, r * 0.8, spots)
    return c.render()


def bowl(food, rim='wood'):
    c = Canvas()
    c.dome((16, 17), 12, 3.6, food, flat=0.5)
    c.dome((16, 20), 12.5, 8.5, rim)
    c.cut_dome((16, 6), 20, 14)
    c.dome((16, 17), 11, 3.0, food, flat=0.6)
    for (x, y) in ((12, 16.5), (19, 17.5), (15.5, 18)):
        c.dome((x, y), 1.4, 1.0, 'carrot')
    c.dome((14, 27.5), 5, 1.4, rim, lum=-0.1)
    return c.render()


def cheese():
    c = Canvas()
    c.facet([(5, 18), (27, 11), (27, 23), (5, 26)], 'cheese', (0.1, 0.25, 1))
    c.facet([(5, 18), (19, 6), (27, 11)], 'cheese', (0, -0.8, 0.6))
    for (x, y, r) in ((11, 21, 1.4), (19, 17, 1.8), (23.5, 21, 1.1), (15, 24.5, 0.9)):
        c.dome((x, y), r, r, 'cheese', lum=-0.4)
    return c.render()


def egg(shell, spot=None, spots=()):
    c = Canvas()
    c.dome((16, 17.5), 8.2, 11, shell)
    for (x, y, r) in spots:
        c.dome((x, y), r, r * 0.85, spot, flat=0.3)
    return c.render()


def jar(contents, glass='glass', lid='cloth_red'):
    c = Canvas()
    c.poly([(8, 9), (24, 9), (25, 28), (7, 28)], glass, bevel=2.2)
    c.poly([(9.5, 13), (22.5, 13), (23.2, 26.8), (8.8, 26.8)], contents, bevel=1.8)
    c.capsule((7.5, 7.5), (24.5, 7.5), 2.0, lid)
    c.capsule((10, 11), (10, 24), 0.6, glass, lum=0.45)
    return c.render()


def melon_slice():
    c = Canvas()
    c.arc((16, 9), 15, 30, 150, 2.0, 2.0, 2.0, 'melon_rind')
    c.poly([(3.5, 15), (28.5, 15), (16, 22.5)], 'melon_flesh', bevel=0.1)
    c.dome((16, 14), 13, 9.6, 'melon_flesh', flat=1.2)
    c.cut_dome((16, 2), 30, 13)
    for (x, y) in ((11, 17), (16, 19), (21, 17), (13.5, 21.5), (18.5, 21.5)):
        c.dome((x, y), 0.8, 1.1, 'void')
    return c.render()


def pie():
    c = Canvas()
    c.dome((16, 18), 13, 7.5, 'bread')
    c.dome((16, 16.5), 11, 5.6, 'berry_red', flat=0.6)
    for k in range(4):
        x = 9 + k * 4.6
        c.capsule((x, 12.5), (x + 2.5, 20.5), 0.8, 'crumb')
    c.capsule((8, 16.5), (24, 16.5), 0.8, 'crumb')
    return c.render()


def canteen(body='leather', cap='iron'):
    c = Canvas()
    c.capsule((10, 4), (22, 4), 0.6, 'rope')
    c.capsule((10, 4), (9, 14), 0.6, 'rope')
    c.capsule((22, 4), (23, 14), 0.6, 'rope')
    c.dome((16, 19), 10, 9.6, body, flat=0.4)
    c.capsule((16, 8), (16, 10.5), 2.2, cap)
    ellipse_arc(c, 16, 19, 7.6, 7.2, 0, 360, 0.55, body, lum=-0.25)
    return c.render()


# =============================================================== blocks
TOP = [(16, 3), (29, 9.5), (16, 16), (3, 9.5)]
LEFT = [(3, 9.5), (16, 16), (16, 29.5), (3, 23)]
RIGHT = [(16, 16), (29, 9.5), (29, 23), (16, 29.5)]
N_TOP, N_LEFT, N_RIGHT = (0.0, -0.95, 0.42), (-0.62, 0.05, 0.78), (0.72, 0.05, 0.62)


def _face_point(face, u, v):
    a, b, _, d = face
    return (a[0] + (b[0] - a[0]) * u + (d[0] - a[0]) * v, a[1] + (b[1] - a[1]) * u + (d[1] - a[1]) * v)


def _face_line(c, face, u0, v0, u1, v1, mat, lum=-0.35, r=0.36):
    c.capsule(_face_point(face, u0, v0), _face_point(face, u1, v1), r, mat, flat=0.8, lum=lum)


def cube(top, side=None, right=None, pattern=None, fringe=None, glow=None):
    side = side or top
    right = right or side
    c = Canvas()
    c.facet(TOP, top, N_TOP, lum=-0.05)
    c.facet(LEFT, side, N_LEFT, lum=-0.28)
    c.facet(RIGHT, right, N_RIGHT, lum=0.12)
    if fringe:          # grass/snow overhang on the side faces
        for face, n in ((LEFT, N_LEFT), (RIGHT, N_RIGHT)):
            pts = [_face_point(face, 0, 0), _face_point(face, 1, 0)]
            for k in range(8, -1, -1):
                u = k / 8
                v = 0.22 + (0.12 if k % 2 else 0.0)
                pts.append(_face_point(face, u, v))
            c.facet(pts, fringe, n, lum=-0.28 if face is LEFT else 0.12)
    if pattern == 'bricks':
        for face, m in ((LEFT, side), (RIGHT, right)):
            for v in (1 / 3, 2 / 3):
                _face_line(c, face, 0, v, 1, v, m)
            for row, v0 in enumerate((0, 1 / 3, 2 / 3)):
                for u in ((0.25, 0.75) if row % 2 else (0.5,)):
                    _face_line(c, face, u, v0, u, v0 + 1 / 3, m)
        for u in (1 / 3, 2 / 3):
            _face_line(c, TOP, u, 0, u, 1, top, lum=-0.25)
    elif pattern == 'planks':
        for face, m in ((LEFT, side), (RIGHT, right)):
            for v in (0.25, 0.5, 0.75):
                _face_line(c, face, 0, v, 1, v, m)
        for u in (0.25, 0.5, 0.75):
            _face_line(c, TOP, u, 0, u, 1, top, lum=-0.25)
    elif pattern == 'tiles':
        for face, m in ((LEFT, side), (RIGHT, right), (TOP, top)):
            _face_line(c, face, 0.5, 0, 0.5, 1, m)
            _face_line(c, face, 0, 0.5, 1, 0.5, m)
    elif pattern == 'frame':      # glass, crates
        for face, m in ((LEFT, side), (RIGHT, right), (TOP, top)):
            for (u0, v0, u1, v1) in ((0.06, 0.06, 0.94, 0.06), (0.06, 0.94, 0.94, 0.94), (0.06, 0.06, 0.06, 0.94), (0.94, 0.06, 0.94, 0.94)):
                _face_line(c, face, u0, v0, u1, v1, m, lum=0.25, r=0.5)
    elif pattern == 'crate':
        for face, m in ((LEFT, side), (RIGHT, right)):
            _face_line(c, face, 0.05, 0.05, 0.95, 0.95, m, lum=-0.3, r=0.6)
            for (u0, v0, u1, v1) in ((0.06, 0.06, 0.94, 0.06), (0.06, 0.94, 0.94, 0.94), (0.06, 0.06, 0.06, 0.94), (0.94, 0.06, 0.94, 0.94)):
                _face_line(c, face, u0, v0, u1, v1, m, lum=0.15, r=0.7)
    if glow:            # ore flecks / crystals on the faces
        for face, n in ((TOP, N_TOP), (LEFT, N_LEFT), (RIGHT, N_RIGHT)):
            for (u, v) in ((0.25, 0.3), (0.7, 0.25), (0.45, 0.7), (0.8, 0.75)):
                c.dome(_face_point(face, u, v), 1.3, 1.1, glow)
    return c.render()


def log_item(bark='darkwood', core='wood'):
    c = Canvas()
    c.capsule((8, 20), (24, 12), 6.2, bark, flat=0.0)
    c.dome((8, 20), 4.0, 6.2, core, flat=1.0)
    ellipse_arc(c, 8, 20, 2.4, 3.8, 0, 360, 0.4, core, lum=-0.3)
    c.dome((8, 20), 0.9, 1.2, core, lum=-0.3)
    return c.render()


def leaf_clump(leaf='leaf'):
    c = Canvas()
    for (x, y, r) in ((11, 13, 6), (20, 11, 6.5), (16, 19, 7), (8, 21, 5), (24, 20, 5.5)):
        c.dome((x, y), r, r * 0.9, leaf)
    for (x, y) in ((12, 10), (21, 8), (15, 17), (24, 18), (9, 20)):
        c.dome((x, y), 1.4, 1.0, leaf, lum=0.25)
    return c.render()


def sapling(leaf='leaf', wood='wood'):
    c = Canvas()
    c.dome((16, 26), 7, 2.8, 'dirt')
    c.capsule((16, 26), (16, 12), 0.9, wood)
    for (a, b) in (((16, 16), (9, 10)), ((16, 14), (23, 8)), ((16, 12), (14, 5))):
        c.poly([a, (b[0] + (a[1] - b[1]) * 0.25, b[1] - 1), b, (b[0] - (a[1] - b[1]) * 0.25, b[1] + 1.5)], leaf, bevel=1.4, ridge=True)
    return c.render()


def seeds(seed='potato'):
    c = Canvas()
    c.poly([(8, 10), (24, 10), (26, 28), (6, 28)], 'paper', bevel=2.0)
    c.capsule((8.5, 11), (23.5, 11), 1.2, 'rope')
    for (x, y) in ((12, 18), (17, 16.5), (20, 21), (13.5, 23), (17.5, 24.5)):
        c.dome((x, y), 1.6, 1.1, seed)
    return c.render()


# =============================================================== furniture & stations
def workbench(top='wood', legs='darkwood', tool='iron'):
    c = Canvas()
    c.poly([(3, 12), (29, 12), (29, 16.5), (3, 16.5)], top, bevel=1.4)
    for x in (5.5, 24.5):
        c.poly([(x - 1.6, 16), (x + 1.6, 16), (x + 1.6, 28), (x - 1.6, 28)], legs, bevel=0.9)
    c.poly([(6, 22), (26, 22), (26, 24), (6, 24)], legs, bevel=0.7)
    c.capsule((8, 11), (14, 6), 0.75, 'wood')
    c.poly([(12.5, 4.0), (16.5, 6.5), (15.5, 8.2), (11.5, 5.8)], tool, bevel=0.8)
    c.capsule((19, 10.6), (26, 10.6), 1.0, tool)
    return c.render()


def furnace(stone='stone', fire='fire'):
    c = Canvas()
    c.poly([(5, 6), (27, 6), (27.5, 28), (4.5, 28)], stone, bevel=2.4)
    c.poly([(9.5, 13), (22.5, 13), (22.5, 25), (9.5, 25)], 'void', bevel=0.5)
    c.dome((16, 22.5), 5.0, 3.6, fire)
    c.dome((16, 22.5), 2.6, 2.4, fire, lum=0.25)
    c.capsule((8.5, 12.4), (23.5, 12.4), 1.0, stone, lum=0.15)
    c.capsule((10, 4.5), (22, 4.5), 1.4, stone)
    for x in (9, 16, 23):
        c.capsule((x, 7.8), (x, 10.5), 0.3, stone, lum=-0.4)
    return c.render()


def anvil(metal='iron'):
    c = Canvas()
    c.poly([(5, 9), (27, 9), (27.5, 12.5), (4.5, 12.5)], metal, bevel=1.4)
    c.poly([(1.5, 9.0), (5.5, 9.0), (5.5, 12.0)], metal, bevel=0.8)
    c.poly([(10, 12.5), (22, 12.5), (20, 19), (12, 19)], metal, bevel=1.5)
    c.poly([(8, 19), (24, 19), (26, 26), (6, 26)], metal, bevel=1.8)
    return c.render()


def alchemy_table(wood='wood'):
    c = Canvas()
    c.poly([(2.5, 15), (29.5, 15), (29.5, 18.5), (2.5, 18.5)], wood, bevel=1.2)
    for x in (5, 27):
        c.poly([(x - 1.4, 18), (x + 1.4, 18), (x + 1.4, 29), (x - 1.4, 29)], 'darkwood', bevel=0.8)
    c.dome((9, 11.5), 3.4, 3.4, 'glass')
    c.dome((9, 12.3), 2.5, 2.2, 'liq_green')
    c.capsule((9, 6.5), (9, 8.6), 1.1, 'glass')
    c.capsule((17, 8), (17, 14.4), 1.8, 'glass')
    c.capsule((17, 10.5), (17, 14.2), 1.3, 'liq_purple')
    c.capsule((23.5, 13.0), (27.0, 11.0), 1.8, 'paper')
    return c.render()


def chest(wood='wood', trim='gold'):
    c = Canvas()
    c.dome((16, 14), 12, 7, wood, flat=0.4)
    c.cut_dome((16, 30), 30, 16)
    c.poly([(4, 14), (28, 14), (28, 28), (4, 28)], wood, bevel=1.6)
    for y in (19, 23.5):
        c.capsule((4.5, y), (27.5, y), 0.3, wood, lum=-0.35)
    c.capsule((4, 14.5), (28, 14.5), 1.0, trim)
    for x in (7, 25):
        c.capsule((x, 8.5), (x, 27.5), 1.0, trim)
    c.poly([(14, 13.5), (18, 13.5), (18, 19), (14, 19)], trim, bevel=0.8)
    c.dome((16, 17), 0.7, 0.9, 'void')
    return c.render()


def lantern(metal='iron', light='fire'):
    c = Canvas()
    ellipse_arc(c, 16, 6.5, 3.0, 3.0, 180, 360, 0.6, metal)
    c.poly([(11, 8.5), (21, 8.5), (19.5, 11), (12.5, 11)], metal, bevel=0.9)
    c.poly([(11.5, 11), (20.5, 11), (21, 25), (11, 25)], 'glass', bevel=1.4)
    c.dome((16, 18.5), 3.0, 4.6, light)
    for x in (11.5, 20.5):
        c.capsule((x, 11), (x, 25), 0.6, metal)
    c.poly([(10, 24.5), (22, 24.5), (22.5, 27.5), (9.5, 27.5)], metal, bevel=1.0)
    return c.render()


def torch_item(flame='fire', wood='wood'):
    c = Canvas()
    c.capsule((16, 14), (16, 29), 1.45, wood)
    c.capsule((16, 12.6), (16, 16.4), 2.1, 'leather')
    c.dome((16, 8.6), 3.9, 5.6, flame)
    c.dome((16, 9.8), 2.0, 3.3, flame, lum=0.25)
    return c.render()


def candle(wax='cloth_white', flame='fire'):
    c = Canvas()
    c.dome((16, 27), 8, 2.4, 'iron')
    c.capsule((16, 12), (16, 25.5), 3.4, wax, flat=0.4)
    c.capsule((16, 9.6), (16, 11.6), 0.35, 'void')
    c.dome((16, 6.6), 1.9, 3.3, flame)
    return c.render()


def campfire():
    c = Canvas()
    c.capsule((5, 26), (27, 22), 2.0, 'darkwood')
    c.capsule((6, 22), (26, 27), 2.0, 'wood')
    for (x, y) in ((6, 28), (11, 29), (21, 29), (26, 28)):
        c.dome((x, y), 2.2, 1.6, 'stone')
    c.dome((16, 15), 6.4, 9.0, 'fire')
    c.dome((16, 18), 3.4, 5.6, 'fire', lum=0.25)
    return c.render()


def door(wood='wood', metal='iron'):
    c = Canvas()
    c.poly([(8, 2.5), (24, 2.5), (24, 29.5), (8, 29.5)], wood, bevel=1.6)
    c.dome((16, 6), 8, 4, wood, flat=0.4)
    for x in (12, 16, 20):
        c.capsule((x, 4), (x, 29), 0.3, wood, lum=-0.35)
    for y in (8, 23):
        c.capsule((8.5, y), (23.5, y), 0.9, metal)
    c.dome((21, 16), 1.1, 1.1, metal)
    return c.render()


def bed(cloth='cloth_red', wood='wood'):
    c = Canvas()
    c.poly([(2.5, 9), (6.5, 9), (6.5, 27), (2.5, 27)], wood, bevel=1.0)
    c.poly([(25.5, 14), (29.5, 14), (29.5, 27), (25.5, 27)], wood, bevel=1.0)
    c.poly([(5, 17), (27, 17), (27, 23), (5, 23)], wood, bevel=1.0)
    c.dome((10.5, 15.5), 4.0, 2.4, 'cloth_white')
    c.poly([(13, 13.5), (27.5, 14.5), (27.5, 19.5), (13, 19.5)], cloth, bevel=1.6)
    return c.render()


def chair(wood='wood'):
    c = Canvas()
    c.poly([(10, 4), (14, 4), (14, 29), (10, 29)], wood, bevel=1.0)
    c.poly([(10, 16), (24, 16), (24, 19), (10, 19)], wood, bevel=0.9)
    c.poly([(21, 19), (24, 19), (24, 29), (21, 29)], wood, bevel=0.8)
    for y in (7, 11):
        c.capsule((11, y), (13.6, y), 0.5, wood, lum=-0.3)
    return c.render()


def table(wood='wood'):
    c = Canvas()
    c.poly([(2, 11), (30, 11), (30, 14.5), (2, 14.5)], wood, bevel=1.1)
    for x in (5, 27):
        c.poly([(x - 1.3, 14), (x + 1.3, 14), (x + 1.3, 28), (x - 1.3, 28)], wood, bevel=0.8)
    return c.render()


def bookshelf(wood='wood'):
    c = Canvas()
    c.poly([(4, 3), (28, 3), (28, 29), (4, 29)], wood, bevel=1.4)
    c.poly([(6, 5), (26, 5), (26, 27), (6, 27)], 'darkwood', bevel=0.6, lum=-0.15)
    cols = ['cloth_red', 'cloth_blue', 'cloth_green', 'cloth_purple', 'cloth_yellow', 'cloth_teal']
    k = 0
    for y0 in (5.5, 16.5):
        x = 6.6
        while x < 24.5:
            w = 1.9 + (k % 3) * 0.5
            c.poly([(x, y0 + (k % 2)), (x + w, y0 + (k % 2)), (x + w, y0 + 9.5), (x, y0 + 9.5)], cols[k % len(cols)], bevel=0.5)
            x += w + 0.35
            k += 1
        c.poly([(5, y0 + 9.5), (27, y0 + 9.5), (27, y0 + 11), (5, y0 + 11)], wood, bevel=0.5)
    return c.render()


def barrel(wood='wood', hoop='iron'):
    c = Canvas()
    c.dome((16, 16), 10.5, 13, wood, flat=0.2)
    c.cut_dome((16, -6), 20, 8.5)
    c.cut_dome((16, 38), 20, 8.5)
    c.dome((16, 4.6), 8.2, 2.0, 'darkwood', flat=0.6)
    for y in (8.5, 23.5):
        ellipse_arc(c, 16, y, 10.0, 1.4, 0, 180, 0.8, hoop)
    for x in (12, 16, 20):
        c.capsule((x, 5), (x, 27), 0.3, wood, lum=-0.3)
    return c.render()


def cauldron(metal='iron', brew='liq_green'):
    c = Canvas()
    c.dome((16, 19), 12, 9.5, metal)
    c.dome((16, 11.5), 11, 2.6, brew, flat=0.6)
    ellipse_arc(c, 16, 11.5, 11.5, 2.8, 0, 360, 0.9, metal)
    for (x, y) in ((13, 9.5), (18.5, 8), (16, 6)):
        c.dome((x, y), 1.4, 1.4, brew, lum=0.15)
    for x in (8, 24):
        c.capsule((x, 26), (x - 1 if x < 16 else x + 1, 29.5), 1.0, metal)
    return c.render()


def loom(wood='wood', cloth='cloth_blue'):
    c = Canvas()
    for x in (5, 27):
        c.capsule((x, 4), (x, 29), 1.3, wood)
    c.capsule((5, 5), (27, 5), 1.2, wood)
    c.capsule((5, 21), (27, 21), 1.2, wood)
    c.poly([(7, 7), (25, 7), (25, 19.5), (7, 19.5)], cloth, bevel=0.8)
    for x in range(8, 25, 2):
        c.capsule((x, 7), (x, 19.5), 0.25, 'string')
    return c.render()


def sawmill(wood='wood', blade='iron'):
    c = Canvas()
    c.poly([(3, 17), (29, 17), (29, 20.5), (3, 20.5)], wood, bevel=1.0)
    for x in (6, 26):
        c.poly([(x - 1.3, 20), (x + 1.3, 20), (x + 1.3, 29), (x - 1.3, 29)], 'darkwood', bevel=0.7)
    c.dome((16, 13), 7, 7, blade, flat=0.6)
    for k in range(12):
        a = math.radians(k * 30)
        c.poly([(16 + math.cos(a) * 6.6, 13 + math.sin(a) * 6.6), (16 + math.cos(a + 0.26) * 8.4, 13 + math.sin(a + 0.26) * 8.4),
                (16 + math.cos(a + 0.5) * 6.6, 13 + math.sin(a + 0.5) * 6.6)], blade, bevel=0.5)
    c.dome((16, 13), 1.6, 1.6, 'darkwood')
    c.capsule((6, 16), (13, 16), 1.2, 'wood')
    return c.render()


def sign(wood='wood'):
    c = Canvas()
    c.capsule((16, 15), (16, 29), 1.3, 'darkwood')
    c.poly([(4, 5), (28, 5), (28, 17), (4, 17)], wood, bevel=1.4)
    for (y, a, b) in ((9, 8, 21), (13, 8, 18)):
        c.capsule((a, y), (b, y), 0.45, 'darkwood', lum=-0.2)
    return c.render()


def ladder_item(wood='wood'):
    c = Canvas()
    for x in (8.5, 23.5):
        c.capsule((x, 2.5), (x, 29.5), 1.4, wood)
    for y in (6, 12, 18, 24):
        c.capsule((9, y), (23, y), 0.95, wood, lum=-0.05)
    return c.render()


def rope_coil():
    c = Canvas()
    for k, (rx, ry) in enumerate(((11, 7.5), (8.6, 5.8), (6.2, 4.2))):
        ellipse_arc(c, 16, 17, rx, ry, 0, 360, 1.4, 'rope', lum=-0.06 * k)
    c.capsule((25, 16), (28.5, 25), 1.3, 'rope')
    return c.render()


def bucket(content=None, metal='iron'):
    c = Canvas()
    ellipse_arc(c, 16, 9, 10, 7, 180, 360, 0.55, metal)
    c.poly([(5.5, 9), (26.5, 9), (24, 28), (8, 28)], metal, bevel=2.0)
    for y in (13, 24):
        c.capsule((6.3 if y < 20 else 7.6, y), (25.7 if y < 20 else 24.4, y), 0.6, metal, lum=-0.25)
    c.dome((16, 9), 10.5, 2.6, content or 'void', flat=0.6)
    return c.render()


def bed_roll(cloth='cloth_green'):
    c = Canvas()
    c.capsule((6, 16), (26, 16), 6, cloth)
    c.dome((6, 16), 3.5, 6, cloth, lum=-0.1)
    for x in (11, 21):
        c.capsule((x, 10), (x, 22), 0.9, 'leather')
    return c.render()


# =============================================================== lore & misc
def tablet(stone='stone', glyph='liq_cyan'):
    c = Canvas()
    c.dome((16, 9), 10, 6, stone, flat=0.6)
    c.poly([(6, 9), (26, 9), (26.5, 29), (5.5, 29)], stone, bevel=1.8)
    for y in (12, 17, 22, 26):
        x = 9
        while x < 22:
            w = 1.2 + ((x * 7 + y) % 3) * 0.8
            c.capsule((x, y), (x + w, y), 0.5, glyph, flat=0.4)
            x += w + 1.4
    return c.render()


def book(cover='cloth_red', trim='gold', gem_mat=None):
    c = Canvas()
    c.poly([(7, 4), (26, 4), (26, 28), (7, 28)], 'paper', bevel=0.8)
    c.poly([(5, 3), (24, 3), (24, 27), (5, 27)], cover, bevel=1.6)
    c.capsule((6.4, 3.4), (6.4, 26.6), 1.1, cover, lum=-0.12)
    for (a, b) in (((9, 6), (21, 6)), ((9, 24), (21, 24))):
        c.capsule(a, b, 0.5, trim)
    if gem_mat:
        c.dome((15, 15), 3.0, 3.0, gem_mat)
    else:
        c.poly([(15, 10.5), (19, 15), (15, 19.5), (11, 15)], trim, bevel=1.2, ridge=True)
    return c.render()


def scroll(paper='paper', ribbon='cloth_red'):
    c = Canvas()
    c.poly([(7, 7), (25, 7), (25, 25), (7, 25)], paper, bevel=0.8)
    c.capsule((5, 7), (27, 7), 2.2, paper)
    c.capsule((5, 25), (27, 25), 2.2, paper)
    for y in (11, 14, 17, 20):
        c.capsule((10, y), (22 - (y % 3), y), 0.35, 'darkwood', lum=-0.1)
    c.capsule((14, 23), (18, 28), 0.8, ribbon)
    return c.render()


def map_item():
    c = Canvas()
    c.poly([(4, 6), (11, 4), (18, 6), (28, 4), (28, 26), (21, 28), (14, 26), (4, 28)], 'paper', bevel=1.0)
    for (a, b) in (((11, 4), (11, 26)), ((18, 6), (18, 27))):
        c.capsule(a, b, 0.3, 'paper', lum=-0.3)
    pts = [(7, 22), (10, 18), (14, 19), (17, 14), (21, 12), (24, 9)]
    for a, b in zip(pts, pts[1:]):
        c.capsule(a, b, 0.45, 'cloth_red', flat=0.4)
    c.capsule((22.5, 7.5), (25.5, 10.5), 0.55, 'cloth_red')
    c.capsule((25.5, 7.5), (22.5, 10.5), 0.55, 'cloth_red')
    return c.render()


def key(metal, gem_mat=None):
    c = Canvas()
    ellipse_arc(c, 10, 10, 5.0, 5.0, 0, 360, 1.5, metal)
    if gem_mat:
        c.dome((10, 10), 2.4, 2.4, gem_mat)
    c.capsule((13.5, 13.5), (26, 26), 1.3, metal)
    c.poly([(21.5, 24.5), (24.5, 21.5), (27.5, 22.5), (22.5, 27.5)], metal, bevel=0.6)
    c.poly([(17.5, 20.5), (20.5, 17.5), (22.5, 19.0), (19.0, 22.5)], metal, bevel=0.6)
    return c.render()


def sigil(metal, gem_mat):
    c = Canvas()
    for k in range(8):
        a = math.radians(k * 45)
        c.capsule((16, 16), (16 + math.cos(a) * 12.5, 16 + math.sin(a) * 12.5), 1.6, metal, r1=0.4)
    c.dome((16, 16), 8.2, 8.2, metal, flat=0.8)
    ellipse_arc(c, 16, 16, 6.4, 6.4, 0, 360, 0.5, metal, lum=-0.2)
    c.poly([(16, 11), (20, 16), (16, 21), (12, 16)], gem_mat, bevel=1.8, ridge=True)
    return c.render()


def lens(metal='gold', glass='glass'):
    c = Canvas()
    c.capsule((20, 20), (28, 28), 1.8, 'darkwood')
    c.dome((13, 13), 9.5, 9.5, metal)
    c.dome((13, 13), 7.5, 7.5, glass, flat=0.3)
    c.capsule((9, 10), (10.5, 7.8), 0.8, glass, lum=0.5)
    return c.render()


def compass(metal='gold'):
    c = Canvas()
    c.dome((16, 17), 11, 11, metal)
    c.dome((16, 17), 8.6, 8.6, 'paper', flat=0.8)
    c.poly([(16, 9.5), (17.8, 17), (16, 18.5), (14.2, 17)], 'cloth_red', bevel=0.6)
    c.poly([(16, 24.5), (17.8, 17), (16, 15.5), (14.2, 17)], 'iron', bevel=0.6)
    c.dome((16, 4.6), 2.0, 1.6, metal)
    return c.render()


def bell(metal='gold'):
    c = Canvas()
    ellipse_arc(c, 16, 5.5, 2.4, 2.4, 0, 360, 0.6, metal)
    c.poly([(11.5, 8), (20.5, 8), (23, 21), (27, 25), (5, 25), (9, 21)], metal, bevel=2.6)
    c.dome((16, 26.5), 2.0, 2.0, metal, lum=-0.2)
    return c.render()


def quill(feather='feather', ink='liq_black'):
    c = Canvas()
    c.poly([(9, 23), (24, 4), (27, 6), (13, 22)], feather, bevel=2.0, ridge=True)
    c.capsule((10, 23), (5, 29), 0.6, 'bone_m')
    c.poly([(16, 22), (26, 22), (25, 29), (17, 29)], 'glass', bevel=1.4)
    c.poly([(17.4, 24), (24.6, 24), (24.2, 28), (17.8, 28)], ink, bevel=1.0)
    return c.render()


def horn(mat='bone_m', band='gold'):
    c = Canvas()
    c.arc((18, 26), 15, 200, 300, 4.0, 2.6, 0.8, mat)
    c.capsule((6.5, 18.0), (7.6, 23.0), 1.0, band)
    c.capsule((14.0, 12.2), (15.6, 16.2), 0.9, band)
    return c.render()


def whistle(metal='silver'):
    c = Canvas()
    ellipse_arc(c, 8, 8, 3.2, 3.2, 0, 360, 0.7, 'rope')
    c.capsule((10, 11), (24, 24), 2.6, metal)
    c.dome((22, 22), 4.2, 4.2, metal)
    c.dome((17, 18), 1.2, 1.2, 'void')
    return c.render()


def saddle(leather='leather', metal='gold', blanket='cloth_red'):
    c = Canvas()
    c.poly([(3, 15), (29, 15), (28, 24), (4, 24)], blanket, bevel=1.4)
    for x in range(5, 28, 3):
        c.capsule((x, 24), (x, 26.2), 0.55, blanket, lum=-0.1)
    seat = [(4, 15.5), (6, 8), (9.5, 7.5), (11, 12), (20, 12.5), (24, 7.5), (27.5, 8.5), (28, 15.5)]
    c.poly(seat, leather, bevel=2.2)
    c.dome((7.6, 8.0), 2.0, 1.6, metal)
    c.capsule((16, 15.5), (16, 25.5), 0.8, leather)
    ellipse_arc(c, 16, 27.3, 2.4, 1.8, 0, 360, 0.55, metal)
    return c.render()


def sticks(wood='wood'):
    c = Canvas()
    for (a, b, lum) in (((5, 24), (25, 8), 0.0), ((7, 28), (27, 14), -0.05), ((9, 20), (23, 4), 0.05)):
        c.capsule(a, b, 1.0, wood, lum=lum)
        c.dome(a, 1.0, 1.0, wood, lum=0.2)
    c.capsule((12, 13.5), (15, 21), 1.15, 'rope')
    return c.render()


def baked_potato():
    c = Canvas()
    c.dome((16, 18), 11, 8.4, 'bread')
    c.poly([(9, 16), (23, 14), (22, 17), (10, 19)], 'crumb', bevel=1.4)
    c.poly([(13.5, 13.5), (18.5, 12.5), (18.8, 16.0), (13.8, 16.6)], 'cheese', bevel=1.0)
    return c.render()


def bag(cloth='leather', tie='rope'):
    c = Canvas()
    c.dome((16, 20), 10.5, 9.5, cloth)
    c.poly([(12.5, 7), (19.5, 7), (18, 12), (14, 12)], cloth, bevel=1.0)
    c.capsule((12.5, 11.5), (19.5, 11.5), 1.1, tie)
    return c.render()


def bomb():
    c = Canvas()
    c.dome((15, 19), 10, 10, 'coal')
    c.capsule((20.5, 10.5), (23.5, 7.5), 1.8, 'iron')
    c.capsule((23.5, 7.5), (26.5, 3.5), 0.5, 'rope')
    c.dome((27.2, 2.8), 1.6, 1.6, 'fire')
    c.capsule((10.5, 14.0), (12, 12.5), 1.0, 'coal', lum=0.4)
    return c.render()


def heart_crystal():
    c = Canvas()
    c.dome((11, 11), 6.5, 6.5, 'ruby')
    c.dome((21, 11), 6.5, 6.5, 'ruby')
    c.poly([(4.8, 13), (27.2, 13), (16, 28)], 'ruby', bevel=3.0, ridge=True)
    c.dome((10, 9.5), 1.6, 1.1, 'ruby', lum=0.4)
    return c.render()


def star(mat='topaz'):
    c = Canvas()
    pts = []
    for k in range(10):
        a = math.radians(-90 + k * 36)
        r = 13 if k % 2 == 0 else 5.6
        pts.append((16 + math.cos(a) * r, 16.8 + math.sin(a) * r))
    c.poly(pts, mat, bevel=3.0, ridge=True)
    return c.render()


def bone():
    c = Canvas()
    c.capsule((9, 23), (23, 9), 2.0, 'bone_m')
    for (x, y) in ((6.6, 22.4), (9.6, 25.6), (22.4, 6.4), (25.4, 9.4)):
        c.dome((x, y), 2.7, 2.7, 'bone_m')
    return c.render()


def skull():
    c = Canvas()
    c.dome((16, 14), 10.5, 10, 'bone_m')
    c.poly([(9.5, 19), (22.5, 19), (21, 27), (11, 27)], 'bone_m', bevel=1.8)
    c.dome((12, 15.5), 2.6, 2.8, 'void')
    c.dome((20, 15.5), 2.6, 2.8, 'void')
    c.poly([(16, 19), (17.4, 22), (14.6, 22)], 'void', bevel=0.3)
    for x in (13, 15.5, 18):
        c.capsule((x, 24.5), (x, 27), 0.3, 'void')
    return c.render()


def feather_item(mat='feather'):
    c = Canvas()
    c.poly([(6, 27), (14, 12), (24, 3), (27, 5), (20, 16), (9, 27)], mat, bevel=2.4, ridge=True)
    c.capsule((5, 29), (25, 4.5), 0.45, 'bone_m')
    return c.render()


def chitin(mat='mush_brown'):
    c = Canvas()
    c.dome((16, 17), 11.5, 9.5, mat)
    for y in (13, 17.5, 22):
        ellipse_arc(c, 16, y + 4, 10.5, 6.0, 200, 340, 0.45, mat, lum=-0.3)
    return c.render()


def gel(mat='slime'):
    c = Canvas()
    c.dome((16, 19), 11, 8.5, mat)
    c.dome((16, 13), 6, 5, mat)
    c.dome((12, 12), 1.8, 1.4, mat, lum=0.5)
    return c.render()


def spore_pod(mat='mush_purple', glow='berry_glow'):
    c = Canvas()
    c.dome((16, 17), 9.5, 11, mat)
    for (x, y) in ((12, 12), (19, 10), (20, 19), (12, 21), (16, 16)):
        c.dome((x, y), 1.6, 1.6, glow)
    return c.render()


def ember(mat='lava_l'):
    c = Canvas()
    c.poly([(16, 3), (24, 14), (22, 26), (10, 26), (8, 14)], 'basalt', bevel=3.0, ridge=True)
    for (a, b) in (((12, 9), (15, 17)), ((15, 17), (13, 24)), ((15, 17), (20, 21)), ((19, 8), (15, 17))):
        c.capsule(a, b, 0.7, mat, flat=0.4)
    return c.render()


def egg_pet(shell, spot, pattern):
    spots = {
        0: ((12, 13, 2.0), (19, 17, 2.4), (13, 22, 1.7), (20, 24, 1.3), (17, 10, 1.2)),
        1: ((10, 15, 1.2), (14, 12, 1.2), (18, 12, 1.2), (22, 15, 1.2), (16, 18, 1.4), (12, 21, 1.2), (20, 21, 1.2)),
        2: ((16, 12, 3.0), (16, 22, 3.0)),
    }[pattern]
    return egg(shell, spot, spots)
