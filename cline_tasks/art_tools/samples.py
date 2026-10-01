import math
from pixr import Canvas, sheet


def along(p, d, s):
    return (p[0] + d[0] * s, p[1] + d[1] * s)


def unit(dx, dy):
    L = math.hypot(dx, dy)
    return (dx / L, dy / L)


def pickaxe(head='copper', handle='wood'):
    c = Canvas()
    base, top = (5, 28), (20, 11)
    d = unit(top[0] - base[0], top[1] - base[1])
    c.capsule(base, top, 1.15, handle)
    apex = along(top, d, 1.6)
    rad = 12.5
    center = (apex[0] - d[0] * rad, apex[1] - d[1] * rad)
    a = math.degrees(math.atan2(d[1], d[0]))
    c.arc(center, rad, a - 60, a + 60, 0.7, 3.1, 0.7, head)
    c.capsule(along(top, d, -2.2), along(top, d, 0.3), 1.65, 'leather')
    return c.render()


def sword(blade='iron', guard='gold', grip='leather'):
    c = Canvas()
    G, T = (10.5, 21.5), (27.5, 4.5)
    d = unit(T[0] - G[0], T[1] - G[1])
    p = (-d[1], d[0])
    w0, w1 = 2.1, 1.7
    pts = [
        (G[0] + p[0] * w0, G[1] + p[1] * w0),
        (along(T, d, -4.5)[0] + p[0] * w1, along(T, d, -4.5)[1] + p[1] * w1),
        T,
        (along(T, d, -4.5)[0] - p[0] * w1, along(T, d, -4.5)[1] - p[1] * w1),
        (G[0] - p[0] * w0, G[1] - p[1] * w0),
    ]
    c.poly(pts, blade, bevel=2.0, ridge=True)
    c.capsule(along(G, d, -5.2), G, 1.05, grip)
    c.capsule((G[0] + p[0] * 4.6, G[1] + p[1] * 4.6), (G[0] - p[0] * 4.6, G[1] - p[1] * 4.6), 1.15, guard)
    c.dome(along(G, d, -6.4), 1.7, 1.7, guard)
    return c.render()


def axe(head='iron', handle='wood'):
    c = Canvas()
    c.capsule((7, 29.5), (21.5, 4.5), 1.25, handle)
    blade = [(20.6, 5.2), (14.5, 6.6), (9.6, 3.0), (6.4, 4.6), (4.4, 9.6), (5.2, 14.6),
             (8.4, 18.2), (12.8, 14.4), (17.0, 14.6)]
    c.poly(blade, head, bevel=2.3)
    edge = [(9.4, 3.8), (6.6, 5.6), (5.2, 9.6), (5.9, 13.8), (8.4, 17.0)]
    for e0, e1 in zip(edge, edge[1:]):
        c.capsule(e0, e1, 0.55, head, flat=0.5, lum=0.3)
    c.poly([(21.6, 7.6), (24.2, 8.8), (23.2, 11.6), (20.0, 11.0)], head, bevel=1.0)   # poll
    c.capsule((20.9, 6.0), (17.4, 12.6), 1.6, 'leather')
    return c.render()


def bow(wood='wood'):
    c = Canvas()
    c.capsule((12.6, 4.2), (12.6, 27.8), 0.32, 'string')
    c.arc((5.0, 16.0), 14.0, -58, 58, 0.7, 1.7, 0.7, wood)
    c.capsule((19.0, 13.3), (19.0, 18.7), 1.75, 'leather')
    return c.render()


def potion(liquid='redliquid'):
    c = Canvas()
    c.dome((16, 21), 8.6, 8.4, 'glass')
    c.dome((16, 22.2), 7.0, 6.8, liquid, flat=0.15)
    c.capsule((16, 9.5), (16, 13.5), 2.1, 'glass')
    c.capsule((16, 5.3), (16, 8.6), 2.5, 'wood')
    c.capsule((11.3, 17.5), (12.5, 15.2), 0.75, 'glass', lum=0.45)
    return c.render()


def helmet(metal='iron', crest='cloth_red'):
    c = Canvas()
    c.arc((16, 9.5), 4.5, 200, 340, 1.4, 2.2, 1.4, crest)
    c.dome((16, 18), 10.5, 11, metal)
    c.cut_dome((16, 36), 30, 14)          # flatten the bottom
    c.poly([(9, 19), (23, 19), (22, 27), (18.5, 27.5), (18, 21.5), (14, 21.5), (13.5, 27.5), (10, 27)], metal, bevel=1.4)
    c.poly([(13.2, 21.3), (18.8, 21.3), (18.4, 27.0), (13.6, 27.0)], 'void', bevel=0.5)
    c.capsule((6.2, 19.2), (25.8, 19.2), 1.5, metal, lum=0.05)
    for x in (8.5, 12.5, 19.5, 23.5):
        c.dome((x, 19.2), 0.9, 0.9, 'gold')
    return c.render()


def ore_chunk(ore='copper'):
    c = Canvas()
    blob = [(5, 18), (7, 11), (12, 7), (19, 6), (25, 9), (28, 15), (27, 22), (22, 26), (14, 27), (8, 24)]
    c.poly(blob, 'stone', bevel=3.5)
    for (x, y, r) in ((12, 13, 2.3), (19.5, 11, 1.8), (21.5, 19, 2.4), (11.5, 21, 1.7), (16.5, 17, 1.4), (25, 14.5, 1.3)):
        c.dome((x, y), r, r * 0.9, ore)
    return c.render()


def ingot(metal='gold'):
    c = Canvas()
    c.facet([(6, 15.5), (26, 15.5), (26.5, 22), (5.5, 22)], metal, (0, 0.35, 1.0))
    c.facet([(9, 10), (23, 10), (26, 15.5), (6, 15.5)], metal, (0, -0.7, 0.75))
    c.capsule((9.5, 10.6), (22.5, 10.6), 0.45, metal, flat=0.6, lum=0.25)
    return c.render()


def gem(mat='ruby'):
    c = Canvas()
    F = [
        ([(5, 13), (11, 7.5), (13.5, 7.5), (10, 13)], (-0.65, -0.45, 0.6)),
        ([(10, 13), (13.5, 7.5), (18.5, 7.5), (22, 13)], (0, -0.6, 0.8)),
        ([(22, 13), (18.5, 7.5), (21, 7.5), (27, 13)], (0.65, -0.45, 0.6)),
        ([(5, 13), (10, 13), (16, 27.5)], (-0.7, 0.25, 0.6)),
        ([(10, 13), (16, 13), (16, 27.5)], (-0.2, 0.35, 0.9)),
        ([(16, 13), (22, 13), (16, 27.5)], (0.25, 0.4, 0.85)),
        ([(22, 13), (27, 13), (16, 27.5)], (0.7, 0.3, 0.6)),
    ]
    for pts, n in F:
        c.facet(pts, mat, n)
    c.capsule((12.5, 9.4), (15.5, 9.4), 0.5, mat, lum=0.35)
    return c.render()


def torch():
    c = Canvas()
    c.capsule((16, 14), (16, 29), 1.45, 'wood')
    c.capsule((16, 12.6), (16, 16.4), 2.1, 'leather')
    c.dome((16, 8.6), 3.9, 5.6, 'fire')
    c.dome((16, 9.8), 2.0, 3.3, 'fire', lum=0.25)
    return c.render()


def apple():
    c = Canvas()
    c.dome((16, 18.5), 10.2, 9.6, 'apple')
    c.dome((16, 9.6), 2.2, 1.2, 'apple', lum=-0.35)
    c.capsule((16, 10), (17.6, 4.8), 0.75, 'darkwood')
    c.poly([(18, 6.5), (21.5, 3.5), (26, 4), (23, 7.5)], 'leaf', bevel=1.2, ridge=True)
    return c.render()


def staff():
    c = Canvas()
    c.capsule((6, 29), (20, 11), 1.15, 'darkwood')
    for s in (0.25, 0.55):
        x, y = 6 + 14 * s, 29 - 18 * s
        c.capsule((x - 0.6, y + 0.8), (x + 0.6, y - 0.8), 1.55, 'gold')
    c.arc((22.2, 8.4), 3.6, 110, 250, 0.6, 0.8, 0.6, 'gold')
    c.arc((22.2, 8.4), 3.6, -70, 70, 0.6, 0.8, 0.6, 'gold')
    c.poly([(22.4, 1.2), (27.0, 7.4), (22.4, 14.0), (18.0, 7.4)], 'crystal', bevel=3.2, ridge=True)
    c.dome((20, 11.8), 1.9, 1.9, 'gold')
    return c.render()


if __name__ == '__main__':
    import os
    os.makedirs('samples', exist_ok=True)
    items = [
        ('copper_pickaxe', pickaxe('copper')), ('iron_sword', sword('iron', 'gold')),
        ('iron_axe', axe('iron')), ('wooden_bow', bow()), ('healing_potion', potion()),
        ('iron_helmet', helmet()), ('copper_ore', ore_chunk('copper')), ('gold_bar', ingot('gold')),
        ('ruby', gem('ruby')), ('torch', torch()), ('apple', apple()), ('crystal_staff', staff()),
    ]
    for name, im in items:
        im.save('samples/%s.png' % name)
    sheet([im for _, im in items], cols=6, scale=6).save('samples/_sheet.png')
    print('ok')
