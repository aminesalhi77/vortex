"""52 weapon icon families. Each: fn(P, T) -> 32x32 RGBA. P = element palette, T = tier 1..9."""
import math
import palettes  # noqa  (materials)
from pixr import Canvas
from lib import unit, along, frame, ellipse_arc


def _perp(d): return (-d[1], d[0])
def _pt(a, d, s, p=(0, 0), o=0.0): return (a[0] + d[0] * s + p[0] * o, a[1] + d[1] * s + p[1] * o)


def glowline(c, a, b, P, r=0.45):
    c.capsule(a, b, r, P['e'])

# ================================================================= WARRIOR
def broadsword(P, T):
    c = Canvas()
    G = (10.5, 21.5); L = 15.5 + T * 0.25; T_ = (G[0] + L, G[1] - L)
    d = unit(1, -1); p = _perp(d); w0, w1 = 2.3, 1.9
    tb = along(T_, d, -4.5)
    c.poly([_pt(G, (0, 0), 0, p, w0), _pt(tb, (0, 0), 0, p, w1), T_, _pt(tb, (0, 0), 0, p, -w1), _pt(G, (0, 0), 0, p, -w0)], P['m'], bevel=2.2, ridge=True)
    if T >= 4: glowline(c, along(G, d, 1.5), along(T_, d, -5.5), P, 0.42)
    c.capsule(along(G, d, -5.4), G, 1.05, P['w'])
    gw = 4.6 + (1.2 if T >= 7 else 0)
    c.capsule(_pt(G, d, 0, p, gw), _pt(G, d, 0, p, -gw), 1.15, P['t'])
    if T >= 7:
        for s in (1, -1): c.dome(_pt(G, d, 0.6, p, s * gw), 1.3, 1.3, P['t'])
    c.dome(G, 1.2, 1.2, P['g'])
    c.dome(along(G, d, -6.6), 1.8, 1.8, P['t'])
    return c.render()


def greatsword(P, T):
    c = Canvas()
    G = (8.5, 24.0); T_ = (30.0, 2.5); d = unit(T_[0] - G[0], T_[1] - G[1]); p = _perp(d)
    tb = along(T_, d, -5.0)
    c.poly([_pt(G, d, 0, p, 3.2), _pt(tb, d, 0, p, 2.8), T_, _pt(tb, d, 0, p, -2.8), _pt(G, d, 0, p, -3.2)], P['m'], bevel=2.8, ridge=True)
    glowline(c, along(G, d, 2.0), along(T_, d, -7.0), P, 0.55 if T >= 5 else 0.35)
    c.capsule(along(G, d, -6.0), G, 1.25, P['w'])
    c.poly([_pt(G, d, -1.4, p, 6.4), _pt(G, d, 1.8, p, 5.4), _pt(G, d, 1.8, p, -5.4), _pt(G, d, -1.4, p, -6.4)], P['t'], bevel=1.3)
    c.dome(along(G, d, 0.2), 1.5, 1.5, P['g'])
    c.dome(along(G, d, -7.2), 2.0, 2.0, P['t'])
    return c.render()


def katana(P, T):
    c = Canvas()
    pts_up, pts_dn = [], []
    for k in range(13):
        s = k / 12
        x = 11.0 + 18.5 * s; y = 21.0 - 18.0 * s + 3.2 * math.sin(s * math.pi) * 0.9 - 1.6 * s
        w = 1.6 - 0.9 * s ** 3
        pts_up.append((x - 0.7 * w, y - 0.7 * w)); pts_dn.append((x + 0.7 * w, y + 0.7 * w))
    tip = (30.2, 1.6)
    c.poly(pts_up + [tip] + pts_dn[::-1], P['m'], bevel=1.4, ridge=True)
    if T >= 5:
        for k in range(1, 11):
            pass
        c.capsule((14.5, 17.6), (25.5, 6.8), 0.3, P['e'])
    c.dome((11.0, 21.0), 2.6, 2.6, P['t'])
    c.capsule((4.0, 28.0), (10.4, 21.6), 1.15, P['w'])
    for s in (0.25, 0.55, 0.85):
        x, y = 4.0 + 6.4 * s, 28.0 - 6.4 * s
        c.capsule((x - 0.8, y - 0.8), (x + 0.8, y + 0.8), 0.45, P['t'], lum=-0.15)
    c.dome((3.6, 28.4), 1.3, 1.3, P['t'])
    return c.render()


def rapier(P, T):
    c = Canvas()
    G, T_ = (9.0, 23.0), (29.5, 2.5); d = unit(T_[0] - G[0], T_[1] - G[1]); p = _perp(d)
    c.poly([_pt(G, d, 0, p, 1.35), T_, _pt(G, d, 0, p, -1.35)], P['m'], bevel=1.3, ridge=True)
    ellipse_arc(c, G[0] - 0.5, G[1] + 0.5, 4.2, 4.2, 100, 300, 0.55, P['t'])
    c.capsule(_pt(G, d, 0, p, 3.8), _pt(G, d, 0, p, -3.8), 0.85, P['t'])
    c.capsule(along(G, d, -5.0), G, 0.95, P['w'])
    c.dome(along(G, d, -6.1), 1.5, 1.5, P['t'])
    c.dome(G, 1.25, 1.25, P['g'])
    if T >= 6: glowline(c, along(G, d, 3), along(T_, d, -4), P, 0.3)
    return c.render()


def dagger(P, T):
    c = Canvas()
    # short curved blade
    c.poly([(13.0, 17.0), (17.5, 12.0), (22.5, 8.0), (25.5, 6.5), (24.0, 10.5), (19.5, 15.5), (15.5, 19.0)], P['m'], bevel=1.7, ridge=True)
    if T >= 5: glowline(c, (15.5, 16.4), (22.0, 9.6), P, 0.35)
    c.capsule((7.0, 25.0), (13.0, 19.0), 1.3, P['w'])
    for s_ in (0.3, 0.7):
        x, y = 7.0 + 6 * s_, 25.0 - 6 * s_
        c.capsule((x - 0.8, y - 0.8), (x + 0.8, y + 0.8), 0.4, P['t'], lum=-0.2)
    c.poly([(10.0, 17.4), (12.6, 15.8), (17.2, 20.6), (15.4, 22.6)], P['t'], bevel=0.9)
    c.dome((6.2, 25.8), 1.7, 1.7, P['g'])
    return c.render()

def cleaver(P, T):
    c = Canvas()
    # broad rectangular blade, square-ish tip
    c.poly([(9.0, 19.0), (22.0, 6.0), (27.0, 3.0), (30.0, 6.0), (27.0, 11.0), (15.0, 23.0)], P['m'], bevel=2.6, ridge=True)
    c.dome((26.4, 6.6), 1.1, 1.1, 'void')
    glowline(c, (12.6, 19.0), (23.4, 8.2), P, 0.6 if T >= 6 else 0.4)
    c.capsule((4.0, 28.0), (10.0, 22.0), 1.25, P['w'])
    c.poly([(6.6, 18.4), (9.0, 16.4), (15.8, 23.2), (13.6, 25.6)], P['t'], bevel=1.1)
    c.dome((11.4, 21.0), 1.3, 1.3, P['g'])
    c.dome((3.4, 28.6), 1.8, 1.8, P['t'])
    return c.render()

def scythe(P, T):
    c = Canvas()
    c.capsule((6.0, 30.5), (21.0, 3.0), 1.0, P['h'])
    c.capsule((8.0, 27.0), (10.0, 23.4), 1.35, P['w'])
    blade = [(21.5, 3.0), (17.0, 1.2), (11.0, 1.4), (5.6, 3.4), (2.2, 7.2), (1.6, 10.2), (5.0, 7.6), (10.0, 5.8), (15.0, 5.8), (19.6, 7.2)]
    c.poly(blade, P['m'], bevel=1.8, ridge=True)
    c.capsule((4.6, 7.0), (18.0, 4.0), 0.45, P['e'])
    c.dome((20.6, 4.6), 1.8, 1.8, P['t'])
    c.dome((20.6, 4.6), 0.9, 0.9, P['g'])
    return c.render()


def spear(P, T):
    c = Canvas()
    base, top = (3.0, 31.0), (21.5, 10.5)
    d, p, Pp = frame(base, top)
    c.capsule(base, top, 0.95, P['h'])
    L = math.hypot(top[0] - base[0], top[1] - base[1])
    c.poly([Pp(L - 1.0, 0.0), Pp(L + 2.0, 2.6), Pp(L + 8.0, 1.8), Pp(L + 12.0, 0.0), Pp(L + 8.0, -1.8), Pp(L + 2.0, -2.6)], P['m'], bevel=1.8, ridge=True)
    if T >= 5: glowline(c, Pp(L + 1.5), Pp(L + 8.5), P, 0.4)
    c.capsule(Pp(L - 3.4), Pp(L - 0.6), 1.35, P['w'])
    c.capsule(Pp(L - 1.0), Pp(L + 0.4), 1.25, P['t'])
    if T >= 7:
        c.capsule(Pp(L - 2.5, 0.8), Pp(L - 6.0, 3.6), 0.6, P['w'], r1=0.25)
    c.dome(base, 1.3, 1.3, P['t'])
    return c.render()


def halberd(P, T):
    c = Canvas()
    base, top = (3.0, 31.0), (24.0, 4.0)
    d, p, Pp = frame(base, top)
    L = math.hypot(top[0] - base[0], top[1] - base[1])
    c.capsule(base, top, 0.95, P['h'])
    # axe blade on the right side, spike on top, hook on left
    s0 = L - 7.0
    c.poly([Pp(s0 - 1, -1.0), Pp(s0 - 3.5, -7.0), Pp(s0 + 2.0, -8.0), Pp(s0 + 6.5, -6.5), Pp(s0 + 4.5, -1.0)], P['m'], bevel=1.8, ridge=True)
    c.poly([Pp(L - 1, 0.9), Pp(L + 5.5, 0), Pp(L - 1, -0.9)], P['m'], bevel=0.9, ridge=True)
    c.poly([Pp(s0 + 1, 0.8), Pp(s0 + 0.5, 4.5), Pp(s0 + 3.0, 2.2), Pp(s0 + 3.5, 0.8)], P['t'], bevel=0.8)
    glowline(c, Pp(s0 - 2.4, -6.2), Pp(s0 + 5.4, -5.6), P, 0.35)
    c.capsule(Pp(s0 - 1.5), Pp(s0 + 4.5), 1.3, P['t'])
    c.capsule(Pp(6), Pp(10), 1.25, P['w'])
    return c.render()


def warhammer(P, T):
    c = Canvas()
    c.capsule((5.5, 29.0), (19.0, 13.0), 1.2, P['h'])
    c.capsule((5.0, 29.6), (8.6, 25.4), 1.55, P['w'])
    c.capsule((14.0, 19.0), (15.6, 17.1), 1.6, P['t'])
    d = unit(13.5, -16.0); p = _perp(d); cx, cy = 21.0, 10.5
    hw, hl = 4.4 + 0.1 * T, 8.6
    Q = lambda s, o: (cx + d[0] * s + p[0] * o, cy + d[1] * s + p[1] * o)
    c.poly([Q(-hw, -hl), Q(hw, -hl), Q(hw, hl), Q(-hw, hl)], P['m'], bevel=2.2)
    for sgn in (-1, 1):
        c.poly([Q(-hw - 0.6, sgn * hl - 1.2 - 0.4 * (sgn > 0) + 0.4), Q(hw + 0.6, sgn * hl - 1.2), Q(hw + 0.6, sgn * hl + 1.0 * sgn), Q(-hw - 0.6, sgn * hl + 1.0 * sgn)], P['t'], bevel=1.0)
    pts = [Q(-2.6, -2.8), Q(0.6, -0.6), Q(-0.6, 0.6), Q(2.6, 3.0)]
    for a, b in zip(pts, pts[1:]): c.capsule(a, b, 0.6, P['e'])
    if T >= 7: c.poly([Q(-hw, -hl - 0.4), Q(0, -hl - 4.2), Q(hw, -hl - 0.4)], P['t'], bevel=0.8, ridge=True)
    return c.render()


def mace(P, T):
    c = Canvas()
    c.capsule((6.5, 28.5), (18, 15), 1.15, P['h'])
    c.capsule((6.0, 29.0), (9.2, 25.4), 1.45, P['w'])
    cx, cy = 21.0, 11.0
    n = 8 if T < 6 else 10
    for k in range(n):
        a = math.radians(k * 360 / n + 22.5)
        c.capsule((cx + math.cos(a) * 4.0, cy + math.sin(a) * 4.0), (cx + math.cos(a) * 7.4, cy + math.sin(a) * 7.4), 1.3, P['t'], r1=0.35)
    c.dome((cx, cy), 5.3, 5.3, P['m'])
    c.dome((cx - 0.6, cy - 0.6), 2.0, 2.0, P['e'])
    c.capsule((17.6, 15.4), (19.2, 13.6), 1.7, P['t'])
    return c.render()


def battleaxe(P, T):
    c = Canvas()
    c.capsule((5.0, 30.0), (22.0, 5.0), 1.05, P['h'])
    c.capsule((5.0, 30.0), (8.0, 25.6), 1.4, P['w'])
    d = unit(17, -25); p = _perp(d); cx, cy = 19.0, 9.5
    Q = lambda s, o: (cx + d[0] * s + p[0] * o, cy + d[1] * s + p[1] * o)
    for sgn in (1, -1):
        c.poly([Q(-2.6, 1.2 * sgn), Q(-6.8, 8.0 * sgn), Q(0, 9.8 * sgn), Q(6.8, 8.0 * sgn), Q(2.6, 1.2 * sgn)], P['m'], bevel=1.8, ridge=True)
        glowline(c, Q(-5.2, 7.6 * sgn), Q(5.2, 7.6 * sgn), P, 0.35)
    c.capsule(Q(-3.2, 0), Q(3.2, 0), 1.6, P['t'])
    c.dome(Q(0, 0), 1.2, 1.2, P['g'])
    if T >= 6: c.poly([Q(4.0, 0.9), Q(9.0, 0), Q(4.0, -0.9)], P['m'], bevel=0.8, ridge=True)
    return c.render()


def chakram(P, T):
    c = Canvas()
    cx, cy = 16, 16
    n = 4 if T < 6 else 6
    for k in range(n):
        a = math.radians(k * 360 / n)
        b = a + math.radians(38)
        c.poly([(cx + 8.0 * math.cos(a), cy + 8.0 * math.sin(a)), (cx + 14.5 * math.cos(a + 0.35), cy + 14.5 * math.sin(a + 0.35)),
                (cx + 9.5 * math.cos(b), cy + 9.5 * math.sin(b))], P['m'], bevel=1.0, ridge=True)
    ellipse_arc(c, cx, cy, 8.4, 8.4, 0, 360, 2.0, P['m'])
    ellipse_arc(c, cx, cy, 8.4, 8.4, 0, 360, 0.6, P['e'])
    ellipse_arc(c, cx, cy, 4.0, 4.0, 0, 360, 1.3, P['t'])
    c.capsule((cx - 2.4, cy), (cx + 2.4, cy), 0.9, P['w'])
    return c.render()

# ================================================================= RANGER
def shortbow(P, T):
    c = Canvas()
    c.capsule((14.0, 5.0), (14.0, 27.0), 0.35, 'string')
    limb = P['h'] if P['h'] not in ('silver', 'marble', 'obsidian') else 'darkwood'
    c.arc((5.0, 16.0), 13.5, -60, 60, 1.0, 2.2, 1.0, limb)
    c.capsule((15.0, 7.5), (17.0, 10.5), 0.45, P['t'])
    c.capsule((15.0, 24.5), (17.0, 21.5), 0.45, P['t'])
    c.dome((13.6, 5.2), 1.3, 1.3, P['t']); c.dome((13.6, 26.8), 1.3, 1.3, P['t'])
    c.capsule((18.6, 13.0), (18.6, 19.0), 1.9, P['w'])
    c.dome((18.8, 16.0), 1.2, 1.2, P['g'])
    return c.render()

def longbow(P, T):
    c = Canvas()
    c.capsule((13.2, 3.0), (13.2, 29.0), 0.32, 'string')
    c.arc((4.0, 16.0), 15.5, -60, 60, 0.75, 2.0, 0.75, P['m'])
    c.capsule((14.5, 7.0), (17.5, 11.5), 0.35, P['e'])
    c.capsule((14.5, 25.0), (17.5, 20.5), 0.35, P['e'])
    c.capsule((19.4, 13.0), (19.4, 19.0), 1.9, P['w'])
    c.dome((19.6, 16.0), 1.4, 1.4, P['g'])
    return c.render()


def greatbow(P, T):
    c = Canvas()
    c.capsule((11.0, 2.0), (11.0, 30.0), 0.32, 'string')
    # recurve: two arcs + reflexed tips
    c.arc((2.0, 16.0), 17.5, -38, 38, 0.8, 2.3, 0.8, P['m'])
    for sy in (1, -1):
        y0 = 16 + sy * 10.8
        c.capsule((15.8, y0), (12.2, 16 + sy * 14.2), 0.9, P['m'], r1=0.45)
        c.dome((11.6, 16 + sy * 14.4), 1.3, 1.3, P['g'])
    c.capsule((20.6, 12.4), (20.6, 19.6), 2.0, P['w'])
    c.dome((20.6, 16.0), 1.0, 1.0, P['e'])
    for sy in (1, -1): c.capsule((19.5, 16 + sy * 5.5), (17.8, 16 + sy * 9.0), 0.35, P['e'])
    return c.render()


def crossbow(P, T):
    c = Canvas()
    c.capsule((21.0, 4.6), (12.5, 16.0), 0.32, 'string')
    c.capsule((21.0, 27.4), (12.5, 16.0), 0.32, 'string')
    c.arc((14.0, 16.0), 12.0, -58, 58, 0.7, 1.8, 0.7, P['m'])
    c.poly([(2.5, 15.0), (25.5, 14.6), (26.0, 17.4), (9.0, 18.0), (6.0, 23.0), (2.0, 22.0)], P['h'] if P['h'] not in ('marble',) else 'wood', bevel=1.4)
    c.capsule((10.0, 14.2), (28.5, 14.0), 0.8, P['t'])
    c.poly([(27.5, 12.6), (31.0, 14.0), (27.5, 15.4)], P['m'], bevel=0.6)
    c.capsule((23.5, 14.8), (23.5, 17.6), 1.2, P['t'])
    c.dome((7.0, 16.8), 1.3, 1.3, P['g'])
    return c.render()


def repeater(P, T):
    c = Canvas()
    c.capsule((21.0, 5.6), (13.0, 16.0), 0.32, 'string')
    c.capsule((21.0, 26.4), (13.0, 16.0), 0.32, 'string')
    c.arc((15.0, 16.0), 11.0, -58, 58, 0.7, 1.6, 0.7, P['m'])
    c.poly([(2.5, 15.0), (25.5, 14.6), (26.0, 17.4), (9.0, 18.0), (6.0, 23.0), (2.0, 22.0)], 'darkwood', bevel=1.4)
    c.poly([(11.0, 7.0), (19.0, 7.0), (19.0, 14.6), (11.0, 14.6)], P['t'], bevel=1.2)
    for x in (13.0, 15.0, 17.0): c.capsule((x, 8.6), (x, 13.2), 0.45, P['e'])
    c.capsule((10.0, 14.2), (28.5, 14.0), 0.8, P['m'])
    c.capsule((23.5, 14.8), (23.5, 17.6), 1.2, P['t'])
    return c.render()


def pistol(P, T):
    c = Canvas()
    c.capsule((10.0, 13.0), (28.0, 10.6), 1.7, P['m'])
    c.capsule((27.0, 10.8), (29.2, 10.5), 2.1, P['t'])
    c.capsule((14.0, 12.4), (16.5, 12.0), 2.1, P['t'])
    if T >= 5: glowline(c, (18.0, 10.6), (25.5, 9.6), P, 0.35)
    c.poly([(6.0, 12.0), (15.0, 11.0), (15.5, 15.5), (10.5, 17.0), (8.0, 25.0), (3.0, 25.0), (4.2, 17.0)], P['h'] if P['h'] not in ('silver', 'marble') else 'darkwood', bevel=1.6)
    c.capsule((3.2, 24.6), (8.0, 24.6), 1.2, P['t'])
    c.capsule((9.0, 10.8), (7.4, 8.0), 0.8, P['t'])
    c.dome((7.2, 7.6), 1.1, 1.1, P['g'])
    ellipse_arc(c, 12.4, 17.0, 2.4, 2.0, 0, 180, 0.45, P['t'])
    return c.render()


def revolver(P, T):
    c = Canvas()
    c.capsule((14.0, 12.0), (29.0, 12.0), 1.5, P['m'])
    c.capsule((28.4, 12.0), (29.6, 12.0), 1.9, P['t'])
    c.capsule((27.6, 10.0), (27.6, 10.6), 0.7, P['t'])
    c.dome((14.0, 13.2), 3.2, 2.8, P['t'])
    for y in (12.0, 14.2): c.capsule((12.0, y), (16.0, y), 0.35, P['m'], lum=-0.3)
    c.poly([(9.0, 11.0), (12.0, 11.0), (12.5, 16.0), (10.5, 17.0), (7.5, 25.5), (3.5, 24.5), (6.5, 16.5)], 'darkwood', bevel=1.5)
    c.capsule((4.0, 24.6), (7.6, 25.4), 1.0, P['t'])
    c.capsule((9.5, 10.6), (8.0, 8.2), 0.75, P['t'])
    ellipse_arc(c, 12.6, 17.0, 2.2, 2.0, 0, 180, 0.45, P['t'])
    if T >= 5: glowline(c, (18.5, 11.0), (26.0, 11.0), P, 0.3)
    c.dome((14.0, 13.2), 1.0, 1.0, P['g'])
    return c.render()


def rifle(P, T):
    c = Canvas()
    c.capsule((10.0, 15.0), (31.0, 12.0), 1.1, P['m'])
    c.poly([(1.5, 16.0), (8.0, 14.0), (19.0, 13.6), (19.5, 16.4), (10.0, 17.6), (7.0, 21.5), (1.0, 21.0)], P['h'] if P['h'] not in ('silver', 'marble', 'obsidian') else 'darkwood', bevel=1.5)
    c.capsule((10.0, 10.6), (17.0, 10.0), 1.3, P['t'])
    c.dome((17.6, 10.0), 1.1, 1.1, P['g'])
    c.capsule((12.0, 12.2), (12.0, 13.6), 0.6, P['t'])
    c.capsule((13.0, 17.0), (13.6, 19.0), 0.5, P['t'])
    if T >= 5: glowline(c, (20.0, 13.4), (29.0, 12.2), P, 0.3)
    return c.render()


def shotgun(P, T):
    c = Canvas()
    c.capsule((10.0, 13.6), (30.0, 11.2), 1.3, P['m'])
    c.capsule((10.0, 16.0), (30.0, 13.6), 1.3, P['m'], lum=-0.1)
    c.capsule((29.0, 11.4), (30.6, 11.2), 1.5, P['t'])
    c.capsule((29.0, 13.8), (30.6, 13.6), 1.5, P['t'])
    c.poly([(1.0, 15.0), (12.0, 13.0), (13.0, 17.6), (8.0, 19.0), (4.0, 24.0), (0.5, 22.0)], P['h'] if P['h'] not in ('silver', 'marble', 'obsidian') else 'darkwood', bevel=1.6)
    c.capsule((15.0, 17.0), (22.0, 16.0), 1.4, P['w'])
    c.dome((11.0, 14.6), 1.3, 1.3, P['g'])
    return c.render()


def minigun(P, T):
    c = Canvas()
    for k, dy in enumerate((-2.0, 0.0, 2.0)):
        c.capsule((13.0, 14.0 + dy), (30.0, 12.0 + dy), 0.9, P['m'], lum=-0.1 * k)
    for x in (16.0, 26.0):
        c.capsule((x, 10.0), (x, 18.0), 1.2, P['t'])
    c.poly([(3.0, 10.0), (14.0, 10.0), (14.0, 19.0), (3.0, 19.0)], P['t'], bevel=1.6)
    c.dome((8.5, 14.5), 2.6, 2.6, P['e'])
    c.capsule((8.0, 19.0), (6.0, 26.0), 1.3, 'darkwood')
    c.capsule((4.0, 8.0), (11.0, 8.0), 0.9, P['w'])
    return c.render()


def launcher(P, T):
    c = Canvas()
    c.capsule((5.0, 21.0), (27.0, 9.0), 3.4, P['t'])
    c.capsule((24.0, 10.6), (28.6, 8.2), 3.9, P['m'])
    c.capsule((5.0, 21.0), (8.4, 19.2), 3.8, P['m'])
    c.dome((28.8, 8.2), 2.0, 2.0, 'void')
    c.capsule((13.0, 17.0), (19.0, 13.6), 0.5, P['e'])
    c.capsule((12.0, 19.5), (11.0, 25.5), 1.3, 'darkwood')
    c.capsule((18.0, 16.0), (17.4, 21.4), 1.1, 'darkwood')
    c.poly([(14.0, 11.4), (19.0, 8.6), (20.0, 10.2), (15.0, 13.0)], P['t'], bevel=0.8)
    c.dome((16.4, 9.6), 1.0, 1.0, P['g'])
    return c.render()


def throwing_knives(P, T):
    c = Canvas()
    for k, (bx, by) in enumerate(((5.0, 22.0), (9.0, 26.0), (13.0, 30.0))):
        d = unit(1, -1); p = _perp(d)
        base = (bx, by); g = along(base, d, 6.0); tip = along(base, d, 17.0)
        c.capsule(along(base, d, 0.6), g, 0.9, P['w'])
        c.dome(base, 1.2, 1.2, P['t'])
        c.capsule(_pt(g, d, 0, p, 2.0), _pt(g, d, 0, p, -2.0), 0.6, P['t'])
        c.poly([_pt(g, d, 0.4, p, 1.5), tip, _pt(g, d, 0.4, p, -1.5)], P['m'], bevel=1.2, ridge=True)
    return c.render()

def shuriken(P, T):
    c = Canvas()
    cx, cy = 16, 16
    n = 4 if T < 6 else 6
    for k in range(n):
        a = math.radians(k * 360 / n - 90)
        c.poly([(cx + 3.0 * math.cos(a - 0.7), cy + 3.0 * math.sin(a - 0.7)), (cx + 13.5 * math.cos(a), cy + 13.5 * math.sin(a)),
                (cx + 3.0 * math.cos(a + 0.7), cy + 3.0 * math.sin(a + 0.7))], P['m'], bevel=1.4, ridge=True)
    c.dome((cx, cy), 4.0, 4.0, P['t'])
    c.dome((cx, cy), 1.8, 1.8, P['e'])
    return c.render()

# ================================================================= MAGE
def staff(P, T):
    c = Canvas()
    c.capsule((5.0, 30.0), (19.0, 12.0), 1.15, P['h'])
    for s in (0.3, 0.6):
        x, y = 5 + 14 * s, 30 - 18 * s
        c.capsule((x - 0.6, y + 0.8), (x + 0.6, y - 0.8), 1.5, P['t'])
    for a in (150, 210, 270, 330):
        ang = math.radians(a)
        c.capsule((20.0, 11.0), (22.5 + 5.0 * math.cos(ang), 7.5 + 5.0 * math.sin(ang)), 0.75, P['t'], r1=0.35)
    c.dome((22.5, 7.5), 4.2, 4.2, P['e'])
    c.dome((20.0, 11.2), 1.8, 1.8, P['t'])
    return c.render()


def wand(P, T):
    c = Canvas()
    c.capsule((8.0, 27.0), (19.5, 13.5), 0.9, P['h'])
    c.capsule((7.2, 28.0), (10.2, 24.4), 1.3, P['w'])
    c.capsule((18.6, 14.6), (20.4, 12.4), 1.4, P['t'])
    c.poly([(23.0, 3.0), (26.4, 8.4), (23.0, 14.0), (19.6, 8.4)], P['g'], bevel=2.6, ridge=True)
    for (x, y, r) in ((28.0, 4.0, 1.4), (17.4, 4.6, 1.1), (28.4, 12.0, 1.0)):
        c.poly([(x, y - r * 1.6), (x + r, y), (x, y + r * 1.6), (x - r, y)], P['e'], bevel=0.9)
    return c.render()


def _book(c, cover, trim, x0=5, y0=3, x1=24, y1=27):
    c.poly([(x0 + 2, y0 + 1), (x1 + 2, y0 + 1), (x1 + 2, y1 + 1), (x0 + 2, y1 + 1)], 'paper', bevel=0.8)
    c.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], cover, bevel=1.6)
    c.capsule((x0 + 1.4, y0 + 0.4), (x0 + 1.4, y1 - 0.4), 1.1, cover, lum=-0.12)
    for (a, b) in (((x0 + 0.2, y0 + 0.2), (x0 + 5, y0 + 0.2)), ((x0 + 0.2, y1 - 0.2), (x0 + 5, y1 - 0.2)),
                   ((x1 - 5, y0 + 0.2), (x1 - 0.2, y0 + 0.2)), ((x1 - 5, y1 - 0.2), (x1 - 0.2, y1 - 0.2))):
        c.capsule(a, b, 0.9, trim)


COVER = {'fire': 'cloth_red', 'frost': 'cloth_blue', 'storm': 'cloth_blue', 'void': 'cloth_purple', 'nature': 'cloth_green',
         'spore': 'cloth_purple', 'crystal': 'cloth_teal', 'honey': 'cloth_yellow', 'bone': 'cloth_black', 'light': 'cloth_white',
         'blood': 'cloth_red', 'tide': 'cloth_teal'}


def tome(P, T):
    c = Canvas()
    _book(c, COVER[P['el']], P['t'])
    pts = [(16.5, 7.0), (12.0, 15.0), (16.0, 15.0), (12.5, 23.5)]
    for a, b in zip(pts, pts[1:]): c.capsule(a, b, 0.95, P['e'])
    return c.render()


def scepter(P, T):
    c = Canvas()
    c.capsule((7.0, 29.0), (19.0, 14.0), 1.1, P['h'])
    c.capsule((10.0, 25.4), (11.6, 23.4), 1.55, P['t'])
    ellipse_arc(c, 22.0, 9.5, 5.6, 5.6, 0, 360, 1.0, P['t'])
    c.dome((22.0, 9.5), 3.6, 3.6, P['e'])
    c.dome((22.0, 9.5), 1.7, 1.7, P['g'])
    for a in (45, 135, 225, 315):
        ang = math.radians(a)
        c.dome((22.0 + 5.6 * math.cos(ang), 9.5 + 5.6 * math.sin(ang)), 1.1, 1.1, P['g'])
    return c.render()


def rod(P, T):
    c = Canvas()
    c.capsule((5.0, 29.0), (21.0, 9.0), 1.0, P['t'])
    for k in range(9):
        s = k / 8; x, y = 7 + 13 * s, 26.5 - 16 * s
        c.capsule((x - 1.2, y - 0.3), (x + 0.4, y + 1.2), 0.5, P['e'])
    c.poly([(24.0, 1.5), (28.0, 6.0), (24.5, 11.5), (19.5, 7.5)], P['g'], bevel=2.4, ridge=True)
    c.dome((20.6, 10.0), 1.6, 1.6, P['t'])
    c.dome((5.0, 29.0), 1.5, 1.5, P['t'])
    return c.render()


def orb(P, T):
    c = Canvas()
    c.poly([(9.0, 27.0), (23.0, 27.0), (21.0, 23.5), (11.0, 23.5)], P['t'], bevel=1.2)
    for a in (200, 250, 290, 340):
        ang = math.radians(a)
        c.capsule((16.0, 23.0), (16.0 + 9.0 * math.cos(ang), 14.0 - 9.0 * math.sin(ang) * -1 if False else 14.0 + 9.0 * math.sin(ang) * -1), 0.7, P['t'], r1=0.35)
    c.dome((16.0, 13.0), 9.0, 9.0, 'glass')
    c.dome((16.0, 13.6), 5.4, 5.4, P['e'])
    c.dome((12.6, 9.6), 1.6, 1.6, 'glass', lum=0.5)
    c.poly([(9.0, 27.0), (23.0, 27.0), (24.0, 29.5), (8.0, 29.5)], P['t'], bevel=1.0)
    return c.render()


def meteor_staff(P, T):
    c = Canvas()
    c.capsule((5.0, 30.0), (18.5, 13.0), 1.2, P['h'])
    c.capsule((7.0, 27.0), (9.0, 24.4), 1.5, P['w'])
    c.poly([(16.0, 6.0), (21.0, 1.5), (28.5, 3.5), (30.0, 10.5), (25.0, 15.5), (18.0, 14.0)], 'basalt', bevel=2.6)
    for pts in (((19.0, 7.0), (23.0, 8.5), (26.5, 6.0)), ((22.5, 12.5), (24.0, 9.5), (28.0, 10.0))):
        for a, b in zip(pts, pts[1:]): c.capsule(a, b, 0.55, P['e'])
    for (x, y) in ((17.0, 13.5), (19.5, 14.8)):
        c.capsule((x, y), (x - 1.5, y + 2.0), 0.7, P['t'])
    return c.render()


def grimoire(P, T):
    c = Canvas()
    _book(c, COVER[P['el']], P['t'], 4, 4, 25, 28)
    c.poly([(21.0, 13.0), (27.5, 13.0), (27.5, 18.0), (21.0, 18.0)], P['t'], bevel=0.9)
    c.dome((14.0, 16.0), 4.6, 3.0, 'cloth_white')
    c.dome((14.0, 16.0), 2.2, 2.6, P['e'])
    c.dome((14.0, 16.0), 0.9, 1.4, 'void')
    for (x, y) in ((8, 8), (20, 8), (8, 24), (20, 24)): c.dome((x, y), 1.0, 1.0, P['g'])
    return c.render()


def horn(P, T):
    c = Canvas()
    pts = []
    for k in range(14):
        s = k / 13
        pts.append((6.0 + 20.0 * s, 25.0 - 16.0 * s + 6.0 * math.sin(s * math.pi)))
    for i in range(len(pts) - 1):
        s = i / 13
        c.capsule(pts[i], pts[i + 1], 1.0 + 3.6 * s, P['m'] if P['m'] not in ('ice_blade',) else 'bone_m')
        c._next -= 1
    c._next += 1
    for s in (0.35, 0.6, 0.85):
        i = int(s * 13)
        c.capsule((pts[i][0] - 0.3, pts[i][1] - 1.6 - 3 * s), (pts[i][0] + 0.3, pts[i][1] + 1.6 + 3 * s), 0.8, P['t'])
    c.dome(pts[-1], 2.6, 4.2, 'void')
    c.dome(pts[-1], 1.4, 2.6, P['e'])
    c.capsule((5.0, 25.5), (8.0, 23.5), 1.2, P['t'])
    return c.render()


def trident(P, T):
    c = Canvas()
    base, top = (4.0, 30.0), (19.0, 13.0)
    c.capsule(base, top, 0.95, P['h'])
    d = unit(15, -17); p = _perp(d)
    head = top
    c.capsule(_pt(head, d, 0, p, 5.0), _pt(head, d, 0, p, -5.0), 1.1, P['m'])
    for o, L in ((5.0, 9.0), (0.0, 12.5), (-5.0, 9.0)):
        b = _pt(head, d, 0, p, o); e = _pt(b, d, L)
        c.capsule(b, e, 0.9, P['m'], r1=0.5)
        c.poly([_pt(e, d, -1.0, p, 1.4), _pt(e, d, 2.6), _pt(e, d, -1.0, p, -1.4)], P['m'], bevel=0.8, ridge=True)
    c.dome(head, 1.6, 1.6, P['g'])
    glowline(c, _pt(head, d, 1.5), _pt(head, d, 10.5), P, 0.35)
    return c.render()


def rune_tablet(P, T):
    c = Canvas()
    stone = 'stone' if P['el'] not in ('void', 'fire') else 'basalt'
    c.poly([(7.0, 5.0), (25.0, 5.0), (27.0, 9.0), (26.0, 28.0), (6.0, 28.0), (5.0, 9.0)], stone, bevel=2.0)
    c.dome((16.0, 5.5), 9.0, 3.0, stone)
    rune = [((11, 11), (21, 11)), ((16, 9), (16, 24)), ((11, 17), (16, 21)), ((21, 17), (16, 21)), ((12, 24), (20, 24))]
    for a, b in rune: c.capsule(a, b, 0.75, P['e'])
    c.dome((16.0, 14.5), 1.4, 1.4, P['g'])
    return c.render()


def censer(P, T):
    c = Canvas()
    c.capsule((8.0, 2.0), (16.0, 10.0), 0.4, P['t'])
    c.capsule((24.0, 2.0), (16.0, 10.0), 0.4, P['t'])
    c.capsule((8.0, 2.0), (24.0, 2.0), 0.6, P['t'])
    c.dome((16.0, 11.0), 3.0, 1.8, P['t'])
    c.dome((16.0, 18.5), 7.6, 7.0, P['m'] if P['m'] not in ('livingwood',) else 'gold')
    for x in (12.0, 16.0, 20.0): c.capsule((x, 14.5), (x, 22.5), 0.6, 'void')
    for x in (12.0, 16.0, 20.0): c.capsule((x, 16.0), (x, 21.0), 0.4, P['e'])
    c.poly([(11.0, 25.0), (21.0, 25.0), (19.5, 28.5), (12.5, 28.5)], P['t'], bevel=0.9)
    c.dome((24.5, 10.0), 2.0, 1.6, P['e'])
    c.dome((27.0, 6.5), 1.4, 1.2, P['e'])
    return c.render()


def scroll(P, T):
    c = Canvas()
    c.poly([(7, 7), (25, 7), (25, 25), (7, 25)], 'paper', bevel=0.8)
    c.capsule((5, 7), (27, 7), 2.2, 'paper')
    c.capsule((5, 25), (27, 25), 2.2, 'paper')
    for x in (4.0, 28.0):
        c.dome((x, 7), 1.4, 2.6, P['t']); c.dome((x, 25), 1.4, 2.6, P['t'])
    ellipse_arc(c, 16, 16, 5.0, 5.0, 0, 360, 0.6, P['e'])
    c.poly([(16, 11.5), (20, 18.5), (12, 18.5)], P['e'], bevel=0.0001) if False else None
    for a, b in (((16, 11.5), (20, 18.5)), ((20, 18.5), (12, 18.5)), ((12, 18.5), (16, 11.5))):
        c.capsule(a, b, 0.5, P['e'])
    c.capsule((14, 23), (18, 28), 0.8, COVER[P['el']])
    return c.render()

# ================================================================= SUMMONER
def _summon_staff(c, P, top=(19.0, 12.0)):
    c.capsule((5.0, 30.0), top, 1.15, P['h'])
    c.capsule((7.0, 27.2), (8.8, 24.8), 1.4, P['w'])
    c.capsule((top[0] - 1.5, top[1] + 2.0), (top[0] + 0.6, top[1] - 0.6), 1.6, P['t'])


def staff_slime(P, T):
    c = Canvas(); _summon_staff(c, P)
    c.dome((22.0, 8.5), 7.0, 5.6, P['body'])
    c.dome((20.0, 6.6), 1.6, 1.2, P['body'], lum=0.5)
    for x in (20.0, 24.0): c.dome((x, 9.0), 0.9, 1.3, 'cloth_black')
    c.dome((22.0, 12.0), 5.0, 1.6, P['t'])
    return c.render()


def staff_mush(P, T):
    c = Canvas(); _summon_staff(c, P, (18.0, 13.0))
    c.capsule((18.0, 13.0), (20.0, 9.0), 1.6, 'mush_stem')
    c.dome((21.0, 7.5), 7.2, 4.6, P['body'] if P['el'] == 'spore' else P['g'])
    for (x, y) in ((18.0, 5.4), (23.4, 4.6), (25.6, 7.6)): c.dome((x, y), 1.0, 1.0, 'mush_stem')
    for (x, y, r) in ((28.0, 13.0, 0.9), (12.0, 6.0, 0.8)): c.dome((x, y), r, r, P['e'])
    return c.render()


def staff_lantern(P, T):
    c = Canvas()
    c.capsule((5.0, 30.0), (17.0, 15.0), 1.1, P['h'])
    c.capsule((17.0, 15.0), (22.0, 4.0), 0.8, P['t'])
    ellipse_arc(c, 24.0, 4.4, 2.0, 2.0, 180, 360, 0.55, P['t'])
    c.poly([(21.6, 6.8), (28.4, 6.8), (27.6, 8.6), (22.4, 8.6)], P['t'], bevel=0.7)
    c.poly([(22.2, 8.6), (27.8, 8.6), (28.2, 17.0), (21.8, 17.0)], 'glass', bevel=1.2)
    c.dome((25.0, 12.8), 2.2, 3.0, P['e'])
    for x in (22.2, 27.8): c.capsule((x, 8.6), (x, 17.0), 0.45, P['t'])
    c.poly([(21.2, 16.6), (28.8, 16.6), (28.2, 18.6), (21.8, 18.6)], P['t'], bevel=0.7)
    return c.render()


def staff_hive(P, T):
    c = Canvas()
    c.capsule((5.5, 30.0), (15.5, 16.5), 1.15, P['h'])
    c.capsule((8.0, 26.8), (9.6, 24.6), 1.4, P['w'])
    rings = [(17.5, 3.2), (16.0, 5.0), (14.0, 6.2), (12.0, 6.8), (10.0, 6.6), (8.0, 5.6)]
    mat = 'hay' if P['el'] in ('honey', 'nature', 'light') else P['m']
    for y, w in rings[::-1]: c.capsule((21.0 - w, y), (21.0 + w, y), 1.25, mat)
    c.dome((21.0, 6.8), 2.6, 1.4, mat)
    c.dome((21.0, 16.3), 1.7, 1.2, 'void')
    c.dome((27.6, 4.0), 1.5, 1.1, P['e'])
    return c.render()


def staff_bat(P, T):
    c = Canvas(); _summon_staff(c, P)
    for s in (1, -1):
        c.poly([(22.0, 7.0), (22.0 + s * 9.0, 2.5), (22.0 + s * 8.0, 7.0), (22.0 + s * 6.0, 6.0), (22.0 + s * 4.6, 9.5)], P['body2'] if P['body2'] not in ('snow', 'shell', 'mush_stem', 'marble', 'cloth_white') else P['t'], bevel=0.9)
    c.dome((22.0, 8.0), 3.4, 3.4, P['m'])
    for x in (20.8, 23.2): c.dome((x, 7.6), 0.8, 0.8, P['e'])
    for x in (19.8, 24.2): c.poly([(x - 1, 5.6), (x, 3.0), (x + 1, 5.6)], P['m'], bevel=0.5)
    return c.render()


def staff_spider(P, T):
    c = Canvas(); _summon_staff(c, P)
    cx, cy = 22.5, 8.0
    for k in range(4):
        for s in (1, -1):
            a = math.radians(-60 + k * 40)
            x1 = cx + s * 5.0 * math.cos(a); y1 = cy + 5.0 * math.sin(a)
            c.capsule((cx, cy), (x1, y1 - 2.0), 0.5, P['t'])
            c.capsule((x1, y1 - 2.0), (x1 + s * 2.0, y1 + 2.5), 0.45, P['t'])
    c.dome((cx, cy + 1.0), 4.0, 3.4, P['m'])
    c.dome((cx, cy - 3.0), 2.4, 2.0, P['m'])
    for x in (21.4, 23.6): c.dome((x, cy - 3.2), 0.7, 0.7, P['e'])
    return c.render()


def staff_skull(P, T):
    c = Canvas(); _summon_staff(c, P)
    c.dome((22.0, 7.5), 5.6, 5.4, 'bone_m')
    c.poly([(18.6, 10.0), (25.4, 10.0), (24.4, 14.0), (19.6, 14.0)], 'bone_m', bevel=1.0)
    for x in (19.8, 24.2): c.dome((x, 8.0), 1.6, 1.8, 'void'); c.dome((x, 8.2), 0.8, 0.8, P['e'])
    c.poly([(21.4, 10.2), (22.6, 10.2), (22.0, 11.6)], 'void', bevel=0.4)
    for x in (20.4, 22.0, 23.6): c.capsule((x, 12.2), (x, 13.6), 0.35, 'void')
    return c.render()


def staff_imp(P, T):
    c = Canvas(); _summon_staff(c, P)
    c.dome((22.0, 8.0), 5.0, 4.8, P['body'] if P['el'] not in ('nature',) else 'leaf')
    for s in (1, -1):
        c.capsule((22.0 + s * 3.0, 4.6), (22.0 + s * 6.0, 0.8), 1.0, P['t'], r1=0.3)
    for x in (20.0, 24.0): c.dome((x, 8.0), 1.0, 0.9, P['e'])
    c.capsule((19.6, 11.0), (24.4, 11.0), 0.45, 'void')
    return c.render()


def staff_eye(P, T):
    c = Canvas(); _summon_staff(c, P)
    for a in (200, 240, 300, 340):
        ang = math.radians(a)
        c.capsule((22.0, 8.0), (22.0 + 8.6 * math.cos(ang), 8.0 + 8.6 * math.sin(ang)), 0.6, P['t'], r1=0.3)
    c.dome((22.0, 8.0), 5.6, 5.6, 'cloth_white')
    c.dome((22.6, 8.4), 3.0, 3.0, P['e'])
    c.dome((23.0, 8.6), 1.3, 1.3, 'void')
    return c.render()


def staff_sentry(P, T):
    c = Canvas(); _summon_staff(c, P, (17.0, 15.0))
    c.poly([(16.0, 12.0), (28.0, 12.0), (26.5, 15.0), (17.5, 15.0)], P['t'], bevel=1.0)
    c.poly([(22.0, 1.0), (26.0, 6.5), (22.0, 12.0), (18.0, 6.5)], P['g'], bevel=2.4, ridge=True)
    for (x, y) in ((16.0, 5.0), (28.0, 5.0)):
        c.poly([(x, y - 2.2), (x + 1.2, y), (x, y + 2.2), (x - 1.2, y)], P['e'], bevel=0.7)
    return c.render()


def _whip(c, P, mat_seg, mat_knot, tip_mat, coil=1.0, thorny=False):
    c.capsule((4.0, 29.0), (10.5, 21.5), 1.6, P['w'])
    c.dome((3.6, 29.4), 2.0, 2.0, P['t'])
    c.capsule((10.0, 22.0), (11.6, 20.0), 2.1, P['t'])
    pts = []
    for k in range(46):
        t = k / 45; ang = 3.9 + 5.2 * t * coil; rad = 9.5 - 4.5 * t
        pts.append((19.0 + rad * math.cos(ang), 12.5 + rad * 0.85 * math.sin(ang)))
    pts[0] = (11.6, 20.0)
    for i in range(len(pts) - 1):
        t = i / (len(pts) - 1)
        c.capsule(pts[i], pts[i + 1], 1.4 - 0.75 * t, mat_seg); c._next -= 1
    c._next += 1
    for i in range(3, len(pts) - 2, 5):
        r = 1.45 - 0.6 * i / len(pts)
        if thorny:
            a = math.atan2(pts[i + 1][1] - pts[i][1], pts[i + 1][0] - pts[i][0]) + 1.6
            c.capsule(pts[i], (pts[i][0] + 2.2 * math.cos(a), pts[i][1] + 2.2 * math.sin(a)), 0.6, mat_knot, r1=0.2)
        else:
            c.dome(pts[i], r, r, mat_knot)
    e = pts[-1]
    c.poly([(e[0] - 1.6, e[1] + 0.6), (e[0] + 1.0, e[1] - 2.6), (e[0] + 1.8, e[1] + 1.0)], tip_mat, bevel=0.7)


def whip_lash(P, T):
    c = Canvas(); _whip(c, P, 'leather' if P['el'] not in ('bone',) else 'bone_m', P['m'], P['g']); return c.render()


def whip_chain(P, T):
    c = Canvas(); _whip(c, P, P['t'], P['m'], P['e'], coil=0.9); return c.render()


def whip_thorn(P, T):
    c = Canvas(); _whip(c, P, 'vine' if P['el'] in ('nature', 'spore', 'honey', 'light') else P['m'], P['t'], P['e'], coil=1.05, thorny=True); return c.render()


FAMILIES = {
    'warrior': [broadsword, greatsword, katana, rapier, dagger, cleaver, scythe, spear, halberd, warhammer, mace, battleaxe, chakram],
    'ranger': [shortbow, longbow, greatbow, crossbow, repeater, pistol, revolver, rifle, shotgun, minigun, launcher, throwing_knives, shuriken],
    'mage': [staff, wand, tome, scepter, rod, orb, meteor_staff, grimoire, horn, trident, rune_tablet, censer, scroll],
    'summoner': [staff_slime, staff_mush, staff_lantern, staff_hive, staff_bat, staff_spider, staff_skull, staff_imp, staff_eye, staff_sentry, whip_lash, whip_chain, whip_thorn],
}
