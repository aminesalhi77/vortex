"""Block designs. Each function draws one seamless block on a Tile and returns
the rendered image. Coordinates are 0..32 design units."""
import math
import numpy as np
from blockr import Tile
from pixr import MATS, Mat


def M(name, ramp, **kw):
    MATS[name] = Mat(ramp, **kw)
    return name


# ---- hand-picked block ramps (dark -> light, cool shadows, warm lights)
M('b_dirt', ['#2a170e', '#43261a', '#5c3824', '#764a2f', '#90603c', '#ac7a4e'])
M('b_dirt_dark', ['#1c0f09', '#2c1a10', '#3c2416', '#4c301e', '#5c3a24', '#6c4630'])
M('b_pebble', ['#2a2830', '#4a4650', '#6a6670', '#8c8890', '#aeaab0', '#d2ced2'], spec=0.3, shine=20)
M('b_root', ['#3a2414', '#5a3a20', '#7a522e', '#9a6c40', '#b88a56', '#d2a874'])
M('b_grass', ['#123a14', '#1f5a1c', '#2f7a26', '#45a032', '#62c040', '#8ae25a'], spec=0.15, shine=10)
M('b_stone', ['#24242c', '#383844', '#4e4e5c', '#666676', '#808092', '#a2a2b4'], spec=0.15, shine=12)
M('b_stone_crack', ['#0e0e14', '#16161e', '#1e1e28', '#262632', '#30303c', '#3a3a48'])
M('b_mortar', ['#16161c', '#22222a', '#2e2e38', '#3a3a46', '#464654', '#525262'])
M('b_sand', ['#7a5a30', '#a07a46', '#c49a5c', '#dcb474', '#ecca8e', '#f8e2b2'])
M('b_brick', ['#2a2a34', '#44444f', '#5e5e6c', '#787888', '#9494a6', '#b6b6c8'], spec=0.2, shine=14)
M('b_plank', ['#2c1a0e', '#4c2e18', '#6e4624', '#8e5e32', '#ae7a44', '#cc9a5e'])
M('b_leaf', ['#0c2410', '#163a18', '#225622', '#33762e', '#4a963a', '#6ab84c'], spec=0.2, shine=16)
M('b_leaf_dark', ['#060f08', '#0a180c', '#0e2010', '#122a14', '#163218', '#1a3a1c'])
M('b_crystalrock', ['#0c0e22', '#161a38', '#222852', '#30386c', '#424c88', '#5c68a8'], spec=0.2, shine=14)
M('b_crystalrock_crack', ['#04050c', '#080a16', '#0c0e1e', '#101426', '#14182e', '#181c36'])
M('b_void', ['#06040c', '#0e0a1a', '#18102a', '#22183c', '#2e2050', '#3e2c68'], spec=0.35, shine=30)
M('b_void_glow', ['#3a1080', '#5a1ab8', '#7a2ee8', '#9a5cff', '#c49aff', '#f0e2ff'], emissive=True)
M('b_cloud', ['#7a90b8', '#a2b6d6', '#c6d4ea', '#e2eaf6', '#f4f8fd', '#ffffff'], spec=0.1, shine=8, ambient=0.35)
M('b_cloud_shade', ['#5a6c92', '#7488ae', '#8ea2c6', '#a8bcda', '#c2d4ec', '#dce8fa'], ambient=0.35)
M('b_obsidian', ['#06040c', '#100a1e', '#1c1434', '#2c2250', '#463a7a', '#8a7ac8'], spec=1.0, shine=60, ambient=0.15)


def rnd(name):
    # md5, not hash(): Python randomises str hashes per run, which would give
    # a different block every time the tool is re-run.
    import hashlib
    return np.random.default_rng(int(hashlib.md5(str(name).encode()).hexdigest()[:8], 16))


def spread(r, n, min_d, tries=400):
    """n points in the 32x32 wrap-around square, at least min_d apart."""
    pts = []
    for _ in range(tries):
        if len(pts) >= n:
            break
        p = r.random(2) * 32
        ok = True
        for q in pts:
            dx = abs(p[0] - q[0]); dx = min(dx, 32 - dx)
            dy = abs(p[1] - q[1]); dy = min(dy, 32 - dy)
            if dx * dx + dy * dy < min_d * min_d:
                ok = False
                break
        if ok:
            pts.append(p)
    return pts


def blob(r, c, rad, n=7, jitter=0.28, squash=1.0):
    pts = []
    a0 = r.random() * math.tau
    for k in range(n):
        a = a0 + k / n * math.tau
        rr = rad * (1 - jitter + r.random() * jitter * 2)
        pts.append((c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr * squash))
    return pts


# ============================================================ natural
def dirt_layer(t, r, pebbles=2, roots=True, mat='b_dirt'):
    t.noise_lum(0.22, seed=int(r.integers(0, 1 << 30)))
    for p in spread(r, 7, 9):
        t.dome(p, 3.2 + r.random() * 2.2, 2.4 + r.random() * 1.6, mat, flat=0.7, lum=(r.random() - 0.5) * 0.12)
    for p in spread(r, pebbles, 12):
        t.dome(p, 1.4 + r.random() * 0.8, 1.1 + r.random() * 0.6, 'b_pebble', flat=0.2)
    if roots:
        x = r.random() * 32
        y = r.random() * 32
        for k in range(3):
            nx, ny = x + (r.random() - 0.5) * 6, y + 3 + r.random() * 3
            t.capsule((x, y), (nx, ny), 0.55, 'b_root', r1=0.4)
            x, y = nx, ny


def dirt(S=32, name='dirt'):
    r = rnd(name)
    t = Tile(S, base='b_dirt')
    dirt_layer(t, r)
    return t.render()


def grass(S=32, name='grass'):
    r = rnd(name)
    t = Tile(S, base='b_dirt')
    dirt_layer(t, r, pebbles=1, roots=False)
    # grass mat over the top third with a ragged lower edge (seamless in x)
    pts = [(-1, -1), (33, -1)]
    xs = list(range(32, -1, -3))
    for x in xs:
        y = 8.5 + math.sin(x * 0.9 + r.random()) * 1.6 + r.random() * 1.8
        if x in (0, 32):
            y = 9.0
        pts.append((x, y))
    t.wrap_y = False
    t.poly(pts, 'b_grass', bevel=2.2)
    for k in range(18):
        x = r.random() * 32
        y = 1.0 + r.random() * 5.5
        t.capsule((x, y + 2.5), (x + (r.random() - 0.5) * 2.0, y), 0.55, 'b_grass', r1=0.3, lum=0.12 + r.random() * 0.1)
    for p in spread(r, 4, 10):   # roots hanging under the turf
        t.capsule((p[0], 9.5), (p[0] + (r.random() - 0.5) * 3, 13 + r.random() * 3), 0.45, 'b_root', r1=0.3)
    t.wrap_y = True
    return t.render()


def stone(S=32, name='stone', mat='b_stone', crack='b_stone_crack', slabs=7):
    r = rnd(name)
    t = Tile(S, base=crack)
    for p in spread(r, slabs, 9.5):
        t.poly(blob(r, p, 6.2 + r.random() * 1.8, n=7, jitter=0.22), mat, bevel=2.4, lum=(r.random() - 0.5) * 0.14)
    for p in spread(r, 3, 10):
        t.dome(p, 1.2, 1.0, mat, lum=0.08)
    t.noise_lum(0.12, seed=int(r.integers(0, 1 << 30)))
    return t, r


def stone_block(S=32, name='stone'):
    t, r = stone(S, name)
    return t.render()


def cobblestone(S=32, name='cobblestone'):
    r = rnd(name)
    t = Tile(S, base='b_mortar')
    for row in range(4):
        y = 4 + row * 8
        off = 4 if row % 2 else 0
        for col in range(4):
            x = off + col * 8
            t.dome((x + (r.random() - 0.5), y + (r.random() - 0.5)), 3.7 + r.random() * 0.4, 3.3 + r.random() * 0.4,
                   'b_stone', flat=0.9, lum=(r.random() - 0.5) * 0.18)
    return t.render()


def sand(S=32, name='sand'):
    r = rnd(name)
    t = Tile(S, base='b_sand')
    t.noise_lum(0.12, seed=3)
    for row in range(4):
        y0 = 3 + row * 8 + r.random() * 2
        for k in range(8):
            x0 = k * 4
            y_a = y0 + math.sin((x0) / 32 * math.tau * 2 + row) * 1.2
            y_b = y0 + math.sin((x0 + 4) / 32 * math.tau * 2 + row) * 1.2
            t.capsule((x0, y_a), (x0 + 4, y_b), 0.55, 'b_sand', flat=0.3, lum=0.14)
    for p in spread(r, 5, 6):
        t.dome(p, 0.9, 0.7, 'b_pebble', flat=0.3, lum=0.1)
    return t.render()


def ore(S=32, name='copper_ore', metal='copper', host=stone, clusters=3, per=4):
    t, r = host(S, name)
    for c in spread(r, clusters, 11):
        for k in range(per):
            p = (c[0] + (r.random() - 0.5) * 6.5, c[1] + (r.random() - 0.5) * 6.5)
            rr = 2.0 + r.random() * 1.3
            t.dome(p, rr, rr * 0.85, metal, flat=0.1)
        t.dome((c[0] - 0.8, c[1] - 0.9), 0.55, 0.55, metal, lum=0.45)
    return t.render()


def brick(S=32, name='stone_brick', mat='b_brick', mortar='b_mortar', rows=4, cols=2):
    r = rnd(name)
    t = Tile(S, base=mortar)
    h = 32 / rows
    w = 32 / cols
    for row in range(rows):
        off = (w / 2) if row % 2 else 0
        for col in range(cols + 1):
            x0 = col * w - off + 0.8
            t.rect(x0, row * h + 0.8, x0 + w - 1.6, row * h + h - 0.8, mat, bevel=1.7,
                   lum=(r.random() - 0.5) * 0.16)
    return t.render()


def planks(S=32, name='planks', mat='b_plank', nails='iron'):
    r = rnd(name)
    t = Tile(S, base='b_dirt_dark')
    for row in range(4):
        y0 = row * 8 + 0.5
        cut = r.random() * 32
        lum = (r.random() - 0.5) * 0.14
        for seg in ((cut - 32, cut - 0.6), (cut + 0.6, cut + 32)):
            t.rect(seg[0], y0, seg[1], y0 + 7.0, mat, bevel=1.1, lum=lum)
        for g in range(3):
            gy = y0 + 1.8 + g * 1.9
            gx = r.random() * 32
            t.capsule((gx, gy), (gx + 6 + r.random() * 8, gy + (r.random() - 0.5) * 0.6), 0.32, mat, flat=0.6, lum=lum - 0.16)
        t.dome(((cut + 2.4) % 32, y0 + 3.5), 0.75, 0.75, nails)
        t.dome(((cut - 2.4) % 32, y0 + 3.5), 0.75, 0.75, nails)
    return t.render()


def leaves(S=32, name='leaves', mat='b_leaf'):
    r = rnd(name)
    t = Tile(S, base='b_leaf_dark')
    for p in spread(r, 30, 4.2, tries=2000):
        a = r.random() * math.tau
        L = 3.4 + r.random() * 1.4
        W = 1.6 + r.random() * 0.6
        ca, sa = math.cos(a), math.sin(a)
        pts = [(p[0] + ca * L, p[1] + sa * L), (p[0] - sa * W, p[1] + ca * W),
               (p[0] - ca * L * 0.8, p[1] - sa * L * 0.8), (p[0] + sa * W, p[1] - ca * W)]
        t.poly(pts, mat, bevel=1.5, ridge=True, lum=(r.random() - 0.5) * 0.2)
    return t.render()


def crystal_formation(S=32, name='crystal_formation'):
    t, r = stone(S, name, mat='b_crystalrock', crack='b_crystalrock_crack', slabs=6)
    for p in spread(r, 3, 12):
        h = 9 + r.random() * 4
        w = 2.6 + r.random() * 0.8
        tilt = (r.random() - 0.5) * 3
        pts = [(p[0] + tilt, p[1] - h * 0.6), (p[0] + w, p[1]), (p[0] + w * 0.6, p[1] + h * 0.4),
               (p[0] - w * 0.6, p[1] + h * 0.4), (p[0] - w, p[1])]
        t.poly(pts, 'crystal', bevel=2.6, ridge=True)
    return t.render()


def veined(S=32, name='voidstone', mat='b_void', glow='b_void_glow', slabs=5):
    """Slabs over a glowing base: the cracks between them shine."""
    r = rnd(name)
    t = Tile(S, base=glow)
    for p in spread(r, slabs + 2, 9.0):
        t.poly(blob(r, p, 6.0 + r.random() * 1.4, n=7, jitter=0.2), mat, bevel=2.2, lum=(r.random() - 0.5) * 0.1)
    return t.render()


def cloud(S=32, name='cloud'):
    r = rnd(name)
    t = Tile(S, base='b_cloud_shade')
    for p in spread(r, 12, 7.0, tries=1500):
        rr = 4.2 + r.random() * 2.2
        t.dome(p, rr, rr * 0.82, 'b_cloud', flat=0.25)
    return t.render()


def obsidian(S=32, name='obsidian'):
    r = rnd(name)
    t = Tile(S, base='b_obsidian', base_lum=0.1)
    for p in spread(r, 9, 8):
        pts = blob(r, p, 5.5 + r.random() * 2, n=5, jitter=0.3)
        n = ((r.random() - 0.5) * 1.0, (r.random() - 0.5) * 1.0, 0.8)
        t.facet(pts, 'b_obsidian', n, lum=0.12)
    for k in range(4):
        x, y = r.random() * 32, r.random() * 32
        t.capsule((x, y), (x + 6, y - 6), 0.45, 'b_obsidian', flat=0.5, lum=0.55)
    return t.render()


SAMPLES = [
    ('dirt', dirt), ('grass', grass), ('stone', stone_block), ('cobblestone', cobblestone),
    ('sand', sand), ('copper_ore', lambda S, name: ore(S, name, 'copper')), ('gold_ore', lambda S, name: ore(S, name, 'gold')),
    ('stone_brick', brick), ('planks', planks), ('leaves', leaves), ('crystal_formation', crystal_formation),
    ('voidstone', veined), ('cloud', cloud), ('obsidian', obsidian),
]
