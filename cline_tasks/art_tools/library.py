"""Vortex block library: ~110 seamless blocks for every layer of the world.

Every design takes S (16 or 32) and adapts its detail: at 16 px it uses fewer,
larger shapes so the block stays readable instead of turning to mush.
"""
import math
import numpy as np
from blockr import Tile
from blocks import M, rnd, spread, blob
import blocks as B0  # noqa: F401  (registers the base ramps)
from pixr import MATS, Mat

# ---------------------------------------------------------------- extra ramps
M('b_aether_soil', ['#2a3044', '#3c4660', '#52607e', '#6a7a9a', '#8698b6', '#a8bad2'])
M('b_aether_grass', ['#0e3a3a', '#16585a', '#22807a', '#36a898', '#58ccb4', '#8ef0d4'], spec=0.15, shine=10)
M('b_skystone', ['#2a3858', '#405078', '#58709a', '#7690b8', '#98b2d4', '#c2d6ee'], spec=0.2, shine=14)
M('b_skystone_crack', ['#101828', '#182236', '#202c44', '#283652', '#304060', '#384a6e'])
M('b_starbrass', ['#3a2408', '#6a4612', '#a0701e', '#d4a030', '#f2cc5c', '#fff2b0'], spec=1.0, shine=34)
M('b_rain_cloud', ['#3a4458', '#525e76', '#6c7892', '#8692aa', '#a0acc2', '#bcc6d8'], ambient=0.35)
M('b_rain_cloud_shade', ['#262e3e', '#343e52', '#445066', '#56627a', '#68748e', '#7a86a2'], ambient=0.35)
M('b_raindrop', ['#1a4a8a', '#2a6ab8', '#4a90e0', '#7ab8f8', '#b4dcff', '#e8f6ff'], spec=0.8, shine=40)
M('b_flower_red', ['#4a0a14', '#8a1426', '#c8283c', '#ec5060', '#ff8a92', '#ffd0d4'])
M('b_flower_yellow', ['#4a3a08', '#8a6a10', '#c89a1c', '#ecc43a', '#ffe070', '#fff6c4'])
M('b_flower_blue', ['#0e1a4a', '#1a2e8a', '#2c4ac8', '#4c72ec', '#82a6ff', '#cad8ff'])
M('b_dune', ['#6a3a1a', '#94562a', '#bc7438', '#d6904c', '#e8ac6a', '#f6cc96'])
M('b_sandstone', ['#5a3e22', '#7e5a34', '#a07848', '#bc945e', '#d4b07a', '#ead09e'])
M('b_cactus', ['#0e2a12', '#18461c', '#246628', '#348636', '#4aa646', '#70c860'], spec=0.2, shine=14)
M('b_ice', ['#2a5a7a', '#4a86aa', '#72aed0', '#9ad0ea', '#c6e8f8', '#f2fcff'], spec=1.2, shine=60, ambient=0.35)
M('b_snow', ['#5a6e96', '#8498c0', '#aebede', '#d2def2', '#ecf2fb', '#ffffff'], spec=0.2, shine=12)
M('b_mud', ['#1a120c', '#2a1e14', '#3c2c1e', '#4e3a28', '#624a34', '#7a5e44'], spec=0.7, shine=40)
M('b_swamp_grass', ['#0e2410', '#183a16', '#26521e', '#386e2a', '#4e8a36', '#6aa848'], spec=0.15, shine=10)
M('b_clay', ['#4a2e26', '#6e463a', '#90604e', '#ac7a64', '#c4967e', '#dcb4a0'], spec=0.25, shine=14)
M('b_bark', ['#1e1208', '#34200f', '#4c3018', '#644024', '#7c5232', '#966844'])
M('b_pine', ['#08200e', '#0e3016', '#16441e', '#205a28', '#2c7034', '#3e8a44'], spec=0.2, shine=14)
M('b_autumn', ['#3a0e06', '#6a1e0a', '#a03a10', '#d0601c', '#ec9034', '#f8c062'], spec=0.2, shine=14)
M('b_autumn2', ['#3a2206', '#6a400a', '#a06a12', '#d09a22', '#ecc240', '#f8e07a'], spec=0.2, shine=14)
M('b_slate', ['#14161e', '#22262e', '#323844', '#444c5a', '#586272', '#707c8e'], spec=0.2, shine=14)
M('b_limestone', ['#5a5040', '#7a6e5a', '#9a8e76', '#b6aa92', '#cec4ae', '#e6dece'], spec=0.1)
M('b_granite', ['#3a2a2c', '#5a4446', '#7a5e60', '#987a7a', '#b49898', '#d2baba'], spec=0.3, shine=20)
M('b_marble', ['#5a5a6a', '#8a8a9a', '#b2b2c2', '#d2d2de', '#eaeaf2', '#ffffff'], spec=0.5, shine=30)
M('b_marble_vein', ['#2a2a3a', '#40404e', '#565666', '#6c6c7e', '#828296', '#9898ae'])
M('b_amethyst', ['#1e0a3a', '#3a1462', '#5a248e', '#8040bc', '#aa70e0', '#dcb8ff'], spec=1.2, shine=60, ambient=0.3)
M('b_quartz', ['#6a7a8a', '#9aaabc', '#c4d2e0', '#e2ecf6', '#f6fbff', '#ffffff'], spec=1.3, shine=70, ambient=0.4)
M('b_spore_soil', ['#1a0e22', '#2a1636', '#3c204c', '#502c62', '#663a7a', '#7e4c94'])
M('b_mycelium', ['#2a0e3a', '#46165c', '#662482', '#8a38a8', '#b058ca', '#d888ea'], spec=0.15, shine=10)
M('b_spore_glow', ['#6a4a08', '#a07010', '#d8a020', '#ffd040', '#ffec90', '#fffbe0'], emissive=True)
M('b_fungal_cap', ['#2a0a30', '#481450', '#6a2276', '#8c349a', '#ae4ebc', '#d278dc'], spec=0.3, shine=18)
M('b_fungal_spot', ['#5a2a08', '#904610', '#c8681c', '#ec8e32', '#ffb45e', '#ffdcae'], spec=0.2)
M('b_fungal_stem', ['#5a5040', '#7e725e', '#a0947e', '#c0b49c', '#dcd2bc', '#f2ead8'])
M('b_glow_cap', ['#6a2a08', '#a84a10', '#e0741c', '#ff9c3a', '#ffc470', '#ffecc0'], emissive=True)
M('b_fungal_rock', ['#141a14', '#222c22', '#323e30', '#445240', '#586852', '#708266'], spec=0.15, shine=12)
M('b_ash', ['#1e1a1c', '#302a2c', '#443c3e', '#5a5052', '#726668', '#8e8284'])
M('b_ash_stone', ['#120e10', '#1e181a', '#2c2426', '#3c3234', '#4e4244', '#625456'], spec=0.2, shine=14)
M('b_lava_glow', ['#6a0e04', '#b02a08', '#e8541a', '#ff8a2a', '#ffc04a', '#fff0a0'], emissive=True)
M('b_basalt', ['#16161c', '#24242c', '#34343e', '#464652', '#5a5a68', '#747484'], spec=0.3, shine=20)
M('b_limestone_crack', ['#3a3226', '#4a4032', '#5a4e3e', '#6a5e4c', '#7a6c5a', '#8a7c68'])
M('b_charred', ['#0a0806', '#141010', '#201a18', '#2e2622', '#3e342e', '#50443c'])
M('b_void_crystal', ['#14062a', '#2a0e52', '#481a86', '#6e30c0', '#a066f0', '#e2ccff'], spec=1.3, shine=70, ambient=0.3)
M('b_well', ['#16141e', '#24222e', '#343242', '#464458', '#5a5870', '#72708a'], spec=0.25, shine=16)
M('b_impossible_a', ['#0a0614', '#160c2a', '#241644', '#36225e', '#4c3480', '#6a4ca6'])
M('b_dark_stone', ['#16161c', '#24242c', '#33333e', '#444452', '#585868', '#707082'], spec=0.15, shine=12)
M('b_dark_crack', ['#06060a', '#0a0a10', '#0e0e16', '#12121c', '#161622', '#1a1a28'])
M('b_deep_stone', ['#0a0c18', '#121628', '#1c2238', '#282e4a', '#363e5e', '#485274'], spec=0.2, shine=14)
M('b_cyan_fleck', ['#0a4a5a', '#127a8a', '#20a8b8', '#40d0dc', '#80eef2', '#d0ffff'], emissive=True)
M('b_bedrock', ['#060608', '#0e0e12', '#16161c', '#202028', '#2c2c36', '#3a3a46'], spec=0.1)
M('b_coal', ['#060608', '#0e0e12', '#18181e', '#24242c', '#34343e', '#50505e'], spec=0.6, shine=30)
M('b_red_brick', ['#2a0e0a', '#4a1a12', '#6e281a', '#904028', '#b05a3a', '#cc7c58'], spec=0.15, shine=12)
M('b_mossy', ['#0e2410', '#183a16', '#26521e', '#386e2a', '#4e8a36', '#6aa848'], spec=0.15, shine=10)
M('b_wool_white', ['#6a6670', '#9a96a0', '#c2bec8', '#dedae2', '#f0eef4', '#ffffff'])
M('b_wool_red', ['#3a080e', '#6a1220', '#9e2232', '#c83a48', '#e66068', '#f8a0a4'])
M('b_wool_blue', ['#0a1440', '#14246a', '#22389a', '#3654c4', '#5878e0', '#90acf4'])
M('b_wool_green', ['#0a2a10', '#144a1c', '#20682a', '#30883a', '#4caa50', '#7ccc78'])
M('b_hay', ['#4a3810', '#76581a', '#a07c28', '#c8a03a', '#e2c058', '#f4dc8a'])
M('b_road', ['#1a1a20', '#26262e', '#34343e', '#44444e', '#565662', '#6c6c78'], spec=0.1)
M('b_water', ['#0a2450', '#123a7a', '#1c56a8', '#2c74cc', '#5aa0e8', '#b0dcff'], spec=1.0, shine=50, ambient=0.35)
M('b_glass', ['#4a7088', '#7aa8c0', '#a8d4e6', '#cceaf4', '#e8f8fc', '#ffffff'], spec=1.3, shine=60, ambient=0.45, diffuse=0.55)
M('b_glass_frame', ['#3a4a5a', '#56687a', '#74889a', '#94a8ba', '#b8c8d8', '#dce6f0'], spec=0.6, shine=30)
for n, c in (('red', ['#4a0a14', '#7a1428', '#b02a40', '#d84a5c', '#f08090', '#ffc8d0']),
             ('blue', ['#0a1a4a', '#14307a', '#2448b0', '#3c6ad8', '#6c98f0', '#b8d0ff']),
             ('green', ['#0a3a14', '#146024', '#228a38', '#3cb050', '#70d47c', '#b8f4c0']),
             ('violet', ['#200a4a', '#3a147a', '#5a24b0', '#7c42d8', '#a878f0', '#dcc4ff']),
             ('gold', ['#4a3008', '#7a5410', '#b07c1c', '#d8a42e', '#f0cc5c', '#fff0b0'])):
    M('b_glass_' + n, c, spec=1.3, shine=60, ambient=0.45, diffuse=0.55)
M('b_vein_red', ['#4a0806', '#7a120a', '#b02210', '#e04018', '#ff7030', '#ffb070'], emissive=True)


# ================================================================ generic builders
def lo(S):
    return S <= 16


def slab_rock(S, name, mat, crack, slabs=None, pebbles=True, noise=0.12):
    r = rnd(name)
    t = Tile(S, base=crack)
    n = slabs if slabs is not None else (5 if lo(S) else 7)
    for p in spread(r, n, 9.5 if not lo(S) else 11):
        rad = (6.2 + r.random() * 1.8) * (1.15 if lo(S) else 1.0)
        t.poly(blob(r, p, rad, n=7, jitter=0.22), mat, bevel=2.4 if not lo(S) else 3.0, lum=(r.random() - 0.5) * 0.14)
    if pebbles and not lo(S):
        for p in spread(r, 3, 10):
            t.dome(p, 1.2, 1.0, mat, lum=0.08)
    t.noise_lum(noise, seed=int(r.integers(0, 1 << 30)))
    return t, r


def soil(S, name, mat, pebble_mat='b_pebble', roots=True, extra=None):
    r = rnd(name)
    t = Tile(S, base=mat)
    t.noise_lum(0.2, seed=int(r.integers(0, 1 << 30)))
    for p in spread(r, 5 if lo(S) else 7, 9 if not lo(S) else 11):
        sc = 1.25 if lo(S) else 1.0
        t.dome(p, (3.2 + r.random() * 2.2) * sc, (2.4 + r.random() * 1.6) * sc, mat, flat=0.45, lum=(r.random() - 0.5) * 0.24)
    if pebble_mat:
        for p in spread(r, 1 if lo(S) else 2, 12):
            sc = 1.5 if lo(S) else 1.0
            t.dome(p, (1.4 + r.random() * 0.8) * sc, (1.1 + r.random() * 0.6) * sc, pebble_mat, flat=0.2)
    if roots and not lo(S):
        x, y = r.random() * 32, r.random() * 32
        for k in range(3):
            nx, ny = x + (r.random() - 0.5) * 6, y + 3 + r.random() * 3
            t.capsule((x, y), (nx, ny), 0.55, 'b_root', r1=0.4)
            x, y = nx, ny
    if extra:
        extra(t, r)
    return t, r


def turf(S, name, soil_mat, grass_mat, flowers=(), soil_extra=None):
    t, r = soil(S, name, soil_mat, roots=False, extra=soil_extra)
    pts = [(-1, -1), (33, -1)]
    step = 4 if lo(S) else 3
    for x in range(32, -1, -step):
        y = 11.0 + math.sin(x * 0.9 + r.random()) * 1.8 + r.random() * 2.0
        if x in (0, 32):
            y = 11.5
        pts.append((x, y))
    t.wrap_y = False
    t.poly(pts, grass_mat, bevel=2.2 if not lo(S) else 2.8)
    for k in range(8 if lo(S) else 18):
        x = r.random() * 32
        y = 1.0 + r.random() * 7.5
        w = 0.9 if lo(S) else 0.55
        t.capsule((x, y + 2.5), (x + (r.random() - 0.5) * 2.0, y), w, grass_mat, r1=w * 0.6, lum=0.12 + r.random() * 0.1)
    for k, fm in enumerate(flowers):
        p = (4 + k * 32 / max(len(flowers), 1) + r.random() * 4, 3.0 + r.random() * 3)
        rr = 1.6 if lo(S) else 1.3
        t.dome(p, rr, rr, fm)
        t.dome(p, rr * 0.4, rr * 0.4, 'b_flower_yellow' if fm != 'b_flower_yellow' else 'b_flower_red', lum=0.2)
    t.wrap_y = True
    return t.render()


def ore_in(S, name, host_fn, metal, clusters=None, per=None, shape='dome', bright=0.0):
    t, r = host_fn(S, name)
    nc = clusters if clusters is not None else (2 if lo(S) else 3)
    npc = per if per is not None else (3 if lo(S) else 4)
    for c in spread(r, nc, 11 if not lo(S) else 13):
        for k in range(npc):
            p = (c[0] + (r.random() - 0.5) * 6.5, c[1] + (r.random() - 0.5) * 6.5)
            rr = (2.0 + r.random() * 1.3) * (1.3 if lo(S) else 1.0)
            if shape == 'shard':
                h = rr * 2.2
                w = rr * 0.8
                pts = [(p[0], p[1] - h), (p[0] + w, p[1]), (p[0], p[1] + h * 0.5), (p[0] - w, p[1])]
                t.poly(pts, metal, bevel=w, ridge=True, lum=bright)
            else:
                t.dome(p, rr, rr * 0.85, metal, flat=0.1, lum=bright)
        t.dome((c[0] - 0.8, c[1] - 0.9), 0.7 if lo(S) else 0.55, 0.7 if lo(S) else 0.55, metal, lum=0.45 + bright)
    return t.render()


def bricks(S, name, mat, mortar='b_mortar', rows=4, cols=2, moss=None, cracks=False):
    r = rnd(name)
    t = Tile(S, base=mortar)
    h = 32 / rows
    w = 32 / cols
    # Bricks sit on the pixel grid with exactly one pixel of mortar on their
    # bottom/right side; a half-pixel gap on both sides loses to the mortar
    # at 16 px and halves every brick.
    m = 32.0 / S
    for row in range(rows):
        off = (w / 2) if row % 2 else 0
        for col in range(cols + 1):
            x0 = col * w - off
            t.rect(x0, row * h, x0 + w - m, row * h + h - m, mat, bevel=1.5 if not lo(S) else 1.0,
                   lum=(r.random() - 0.5) * 0.16)
    if cracks:
        for k in range(2):
            x, y = r.random() * 32, r.random() * 32
            for s in range(3):
                nx, ny = x + (r.random() - 0.3) * 4, y + (r.random() - 0.3) * 4
                t.capsule((x, y), (nx, ny), 0.5 if not lo(S) else 0.8, mortar)
                x, y = nx, ny
    if moss:
        for p in spread(r, 5 if lo(S) else 9, 6):
            if p[1] < 20:
                t.dome(p, 2.6 + r.random() * 1.6, 1.8 + r.random(), moss, flat=0.4)
    return t.render()


def planks_of(S, name, mat, nails='iron', base='b_dirt_dark'):
    r = rnd(name)
    t = Tile(S, base=base)
    for row in range(4):
        y0 = row * 8 + 0.5
        cut = r.random() * 32
        lum = (r.random() - 0.5) * 0.14
        for seg in ((cut - 32, cut - 0.6), (cut + 0.6, cut + 32)):
            t.rect(seg[0], y0, seg[1], y0 + 7.0, mat, bevel=1.1 if not lo(S) else 1.6, lum=lum)
        if not lo(S):
            for g in range(3):
                gy = y0 + 1.8 + g * 1.9
                gx = r.random() * 32
                t.capsule((gx, gy), (gx + 6 + r.random() * 8, gy + (r.random() - 0.5) * 0.6), 0.32, mat, flat=0.6, lum=lum - 0.16)
        nr = 0.75 if not lo(S) else 1.0
        if nails:
            t.dome(((cut + 2.4) % 32, y0 + 3.5), nr, nr, nails)
            t.dome(((cut - 2.4) % 32, y0 + 3.5), nr, nr, nails)
    return t.render()


def leafy(S, name, mat, dark='b_leaf_dark', mat2=None, needles=False):
    r = rnd(name)
    t = Tile(S, base=dark)
    count = 14 if lo(S) else 30
    for p in spread(r, count, 4.2 if not lo(S) else 6.0, tries=2500):
        m = mat2 if (mat2 and r.random() < 0.4) else mat
        a = r.random() * math.tau
        if needles:
            a = math.pi / 2 + (r.random() - 0.5) * 1.2
            L = 4.0 if not lo(S) else 5.0
            t.capsule((p[0] - math.cos(a) * L, p[1] - math.sin(a) * L), (p[0] + math.cos(a) * L, p[1] + math.sin(a) * L),
                      0.7 if not lo(S) else 1.0, m, lum=(r.random() - 0.5) * 0.2)
            continue
        sc = 1.4 if lo(S) else 1.0
        L = (3.4 + r.random() * 1.4) * sc
        W = (1.6 + r.random() * 0.6) * sc
        ca, sa = math.cos(a), math.sin(a)
        pts = [(p[0] + ca * L, p[1] + sa * L), (p[0] - sa * W, p[1] + ca * W),
               (p[0] - ca * L * 0.8, p[1] - sa * L * 0.8), (p[0] + sa * W, p[1] - ca * W)]
        t.poly(pts, m, bevel=1.5 * sc, ridge=True, lum=(r.random() - 0.5) * 0.2)
    return t.render()


def veined(S, name, mat, glow, slabs=None):
    r = rnd(name)
    t = Tile(S, base=glow)
    n = slabs if slabs is not None else (5 if lo(S) else 7)
    for p in spread(r, n, 9.0 if not lo(S) else 10.5):
        t.poly(blob(r, p, (6.0 + r.random() * 1.4) * (1.12 if lo(S) else 1.0), n=7, jitter=0.2), mat, bevel=2.2, lum=(r.random() - 0.5) * 0.1)
    return t.render()


def puffy(S, name, mat, shade, drops=None):
    r = rnd(name)
    t = Tile(S, base=shade)
    for p in spread(r, 7 if lo(S) else 12, 7.0 if not lo(S) else 9.0, tries=1500):
        rr = (4.2 + r.random() * 2.2) * (1.2 if lo(S) else 1.0)
        t.dome(p, rr, rr * 0.82, mat, flat=0.25)
    if drops:
        for p in spread(r, 3 if lo(S) else 5, 8):
            t.capsule((p[0], p[1]), (p[0] - 0.6, p[1] + 2.5), 0.6 if not lo(S) else 0.9, drops, r1=0.9 if not lo(S) else 1.1)
    return t.render()


def plates(S, name, mat, rivet=None, star=False):
    r = rnd(name)
    t = Tile(S, base='b_mortar')
    for (x0, y0) in ((0, 0), (16, 0), (0, 16), (16, 16)):
        t.rect(x0 + 0.7, y0 + 0.7, x0 + 15.3, y0 + 15.3, mat, bevel=2.0, lum=(r.random() - 0.5) * 0.08)
        rv = rivet or mat
        rr = 0.9 if not lo(S) else 1.2
        for (dx, dy) in ((3, 3), (13, 3), (3, 13), (13, 13)):
            t.dome((x0 + dx, y0 + dy), rr, rr, rv, lum=0.1)
        if star:
            cx, cy = x0 + 8, y0 + 8
            pts = []
            for k in range(8):
                a = -math.pi / 2 + k * math.pi / 4
                rr2 = 4.0 if k % 2 == 0 else 1.6
                pts.append((cx + math.cos(a) * rr2, cy + math.sin(a) * rr2))
            t.poly(pts, mat, bevel=1.4, ridge=True, lum=0.15)
    return t.render()


def smooth_tiles(S, name, mat, mortar='b_mortar'):
    r = rnd(name)
    t = Tile(S, base=mortar)
    for (x0, y0) in ((0, 0), (16, 0), (0, 16), (16, 16)):
        t.rect(x0 + 0.8, y0 + 0.8, x0 + 15.2, y0 + 15.2, mat, bevel=1.4, lum=(r.random() - 0.5) * 0.12)
    return t.render()


def glass(S, name, tint='b_glass', frame='b_glass_frame', alpha=0.55):
    t = Tile(S)
    t.rect(-1, -1, 33, 33, tint, bevel=0.5)
    t.alpha[:] = alpha
    t.capsule((6, 22), (14, 8), 0.9 if not lo(S) else 1.2, tint, flat=0.5, lum=0.5, alpha=0.9)
    t.capsule((12, 26), (16, 19), 0.6 if not lo(S) else 1.0, tint, flat=0.5, lum=0.5, alpha=0.9)
    fw = 1.4 if not lo(S) else 2.0
    for (a, b) in (((0, 0), (32, 0)), ((0, 32), (32, 32)), ((0, 0), (0, 32)), ((32, 0), (32, 32))):
        t.capsule(a, b, fw, frame, flat=0.6, alpha=1.0)
    return t.render()


def wool(S, name, mat):
    r = rnd(name)
    t = Tile(S, base=mat)
    step = 4 if lo(S) else 3
    for y in range(0, 32, step):
        for x in range(0, 32, step * 2):
            ox = step if (y // step) % 2 else 0
            t.capsule((x + ox, y), (x + ox + step, y + step * 0.6), 0.9 if lo(S) else 0.7, mat, flat=0.5, lum=0.08)
    t.noise_lum(0.1, seed=7)
    return t.render()


def straw(S, name, mat):
    r = rnd(name)
    t = Tile(S, base='b_hay')
    t.noise_lum(0.15, seed=3)
    for k in range(14 if lo(S) else 30):
        x, y = r.random() * 32, r.random() * 32
        a = (r.random() - 0.5) * 0.7
        L = 5 + r.random() * 4
        t.capsule((x, y), (x + math.cos(a) * L, y + math.sin(a) * L), 0.7 if lo(S) else 0.5, mat, lum=(r.random() - 0.5) * 0.25)
    for y in (10, 22):
        t.capsule((0, y), (32, y), 1.0 if lo(S) else 0.7, 'b_root', flat=0.3)
    return t.render()


def liquid(S, name, mat):
    r = rnd(name)
    t = Tile(S, base=mat)
    phase = r.random() * math.tau
    for row in range(3 if lo(S) else 4):
        y0 = 4 + row * (32 / (3 if lo(S) else 4)) + r.random() * 2
        pts = []
        for k in range(9):
            x = k * 4
            pts.append((x, y0 + math.sin(x / 32 * math.tau * 2 + row * 1.7 + phase) * 1.4))
        for a, b in zip(pts, pts[1:]):
            t.capsule(a, b, 0.7 if lo(S) else 0.5, mat, flat=0.4, lum=0.22)
    t.noise_lum(0.12, seed=int(r.integers(0, 1 << 30)))
    return t.render()


# ================================================================ specials
def rock(mat, crack, **kw):
    return lambda S, name: slab_rock(S, name, mat, crack, **kw)[0].render()


def host(mat, crack, **kw):
    return lambda S, name: slab_rock(S, name, mat, crack, **kw)


def deep_stone(S, name):
    t, r = slab_rock(S, name, 'b_deep_stone', 'b_dark_crack')
    for p in spread(r, 4 if lo(S) else 7, 6):
        rr = 0.9 if lo(S) else 0.6
        t.dome(p, rr, rr, 'b_cyan_fleck')
    return t.render()


def cracked_stone(S, name):
    t, r = slab_rock(S, name, 'b_stone', 'b_stone_crack')
    for k in range(2):
        x, y = r.random() * 32, r.random() * 32
        for s in range(4):
            nx, ny = x + (r.random() - 0.4) * 5, y + (r.random() - 0.4) * 5
            t.capsule((x, y), (nx, ny), 0.55 if not lo(S) else 0.85, 'b_stone_crack')
            x, y = nx, ny
    return t.render()


def mossy_stone(S, name):
    t, r = slab_rock(S, name, 'b_stone', 'b_stone_crack')
    for p in spread(r, 6 if lo(S) else 11, 5.5):
        if p[1] < 22:
            t.dome(p, 2.6 + r.random() * 1.8, 1.8 + r.random(), 'b_mossy', flat=0.45)
    return t.render()


def gravel(S, name, mats=('b_stone', 'b_pebble', 'b_dark_stone'), base='b_stone_crack'):
    r = rnd(name)
    t = Tile(S, base=base)
    for p in spread(r, 16 if lo(S) else 30, 4.6 if not lo(S) else 6.0, tries=3000):
        rr = (2.2 + r.random() * 0.9) * (1.3 if lo(S) else 1.0)
        t.dome(p, rr, rr * 0.8, mats[int(r.random() * len(mats))], flat=0.35, lum=(r.random() - 0.5) * 0.12)
    return t.render()


def sandstone(S, name, mat='b_sandstone'):
    r = rnd(name)
    t = Tile(S, base='b_dirt_dark')
    bands = 3 if lo(S) else 4
    h = 32 / bands
    for b in range(bands):
        top = [(x, b * h + 0.5 + math.sin(x * 0.4 + b) * 0.6) for x in range(-2, 35, 4)]
        bot = [(x, (b + 1) * h - 0.6 + math.sin(x * 0.5 + b * 2) * 0.5) for x in range(34, -3, -4)]
        t.poly(top + bot, mat, bevel=1.8, lum=(b % 2) * 0.08 - 0.04)
    for p in spread(r, 4 if lo(S) else 8, 6):
        t.dome(p, 0.9 if not lo(S) else 1.2, 0.7, mat, lum=-0.25)
    return t.render()


def sand_of(S, name, mat):
    r = rnd(name)
    t = Tile(S, base=mat)
    t.noise_lum(0.12, seed=3)
    rows = 3 if lo(S) else 4
    for row in range(rows):
        y0 = 3 + row * (32 / rows) + r.random() * 2
        for k in range(8):
            x0 = k * 4
            ya = y0 + math.sin(x0 / 32 * math.tau * 2 + row) * 1.2
            yb = y0 + math.sin((x0 + 4) / 32 * math.tau * 2 + row) * 1.2
            t.capsule((x0, ya), (x0 + 4, yb), 0.75 if lo(S) else 0.55, mat, flat=0.3, lum=0.14)
    if not lo(S):
        for p in spread(r, 5, 6):
            t.dome(p, 0.9, 0.7, 'b_pebble', flat=0.3, lum=0.1)
    return t.render()


def snow(S, name):
    r = rnd(name)
    t = Tile(S, base='b_snow')
    for p in spread(r, 6 if lo(S) else 10, 8):
        rr = (4 + r.random() * 2) * (1.2 if lo(S) else 1.0)
        t.dome(p, rr, rr * 0.6, 'b_snow', flat=0.6)
    if not lo(S):
        for p in spread(r, 6, 5):
            t.dome(p, 0.5, 0.5, 'b_snow', lum=0.4)
    return t.render()


def ice(S, name, mat='b_ice'):
    r = rnd(name)
    t = Tile(S, base=mat)
    for p in spread(r, 6 if lo(S) else 9, 8.5):
        pts = blob(r, p, 6 + r.random() * 2, n=5, jitter=0.25)
        t.facet(pts, mat, ((r.random() - 0.5) * 0.9, (r.random() - 0.5) * 0.9, 0.8))
    for k in range(2):
        x, y = r.random() * 32, r.random() * 32
        t.capsule((x, y), (x + 7, y - 7), 0.5 if not lo(S) else 0.8, mat, flat=0.5, lum=0.5)
    return t.render()


def ice_stone(S, name):
    t, r = slab_rock(S, name, 'b_stone', 'b_stone_crack')
    for p in spread(r, 3 if lo(S) else 5, 9):
        h = 6 + r.random() * 3
        w = 1.8 + r.random() * 0.6
        pts = [(p[0], p[1] - h * 0.6), (p[0] + w, p[1]), (p[0], p[1] + h * 0.4), (p[0] - w, p[1])]
        t.poly(pts, 'b_ice', bevel=w, ridge=True)
    return t.render()


def mud(S, name):
    t, r = soil(S, name, 'b_mud', pebble_mat=None, roots=False)
    for p in spread(r, 3 if lo(S) else 6, 8):
        t.dome(p, 1.2 if not lo(S) else 1.6, 0.8, 'b_mud', lum=0.35)
    return t.render()


def clay(S, name):
    r = rnd(name)
    t = Tile(S, base='b_clay')
    for p in spread(r, 5 if lo(S) else 8, 9):
        t.dome(p, 5 + r.random() * 2, 3 + r.random() * 1.5, 'b_clay', flat=1.0, lum=(r.random() - 0.5) * 0.12)
    t.noise_lum(0.1, seed=2)
    return t.render()


def cactus(S, name):
    r = rnd(name)
    t = Tile(S, base='b_cactus')
    for x in (4, 12, 20, 28):
        t.capsule((x, -2), (x, 34), 3.6, 'b_cactus', flat=0.2)
    if not lo(S):
        for k in range(8):
            x = (4 + 8 * (k % 4)) + 3.6
            y = 4 + (k // 4) * 16 + r.random() * 6
            t.capsule((x - 0.5, y), (x + 1.4, y - 0.6), 0.3, 'b_wool_white')
    return t.render()


def log(S, name, bark='b_bark', glow=None):
    r = rnd(name)
    t = Tile(S, base=bark)
    n = 5 if lo(S) else 8
    for k in range(n):
        x = k * 32 / n + r.random() * 1.5
        t.capsule((x, -2), (x + (r.random() - 0.5) * 1.5, 34), 1.6 if lo(S) else 1.25, bark, flat=0.2, lum=(r.random() - 0.5) * 0.15)
    if not lo(S):
        kx, ky = r.random() * 32, r.random() * 32
        t.dome((kx, ky), 2.4, 3.2, bark, lum=-0.15)
        t.dome((kx, ky), 1.2, 1.8, bark, lum=-0.35)
    if glow:
        for k in range(2):
            x, y = r.random() * 32, r.random() * 32
            t.capsule((x, y), (x + (r.random() - 0.5) * 2, y + 6), 0.6 if not lo(S) else 0.9, glow)
    return t.render()


def basalt(S, name):
    r = rnd(name)
    t = Tile(S, base='b_dark_crack')
    w = 8.0 if lo(S) else 6.4
    rows = int(32 / (w * 0.866)) + 1
    for row in range(-1, rows + 1):
        for col in range(-1, int(32 / w) + 2):
            cx = col * w + (w / 2 if row % 2 else 0)
            cy = row * w * 0.866 * (32 / (rows * w * 0.866))
            pts = [(cx + math.cos(math.radians(30 + 60 * k)) * w * 0.52, cy + math.sin(math.radians(30 + 60 * k)) * w * 0.52) for k in range(6)]
            t.poly(pts, 'b_basalt', bevel=1.8, lum=(r.random() - 0.5) * 0.14)
    return t.render()


def ash(S, name):
    r = rnd(name)
    t = Tile(S, base='b_ash')
    t.noise_lum(0.18, seed=4)
    for p in spread(r, 10 if lo(S) else 22, 5, tries=2000):
        rr = (1.6 + r.random() * 1.6) * (1.3 if lo(S) else 1.0)
        t.dome(p, rr, rr * 0.7, 'b_ash', flat=0.6, lum=(r.random() - 0.5) * 0.2)
    if not lo(S):
        for p in spread(r, 3, 9):
            t.dome(p, 0.6, 0.6, 'b_lava_glow')
    return t.render()


def spore_soil(S, name):
    t, r = soil(S, name, 'b_spore_soil', pebble_mat=None, roots=False)
    for p in spread(r, 3 if lo(S) else 6, 7):
        rr = 0.9 if lo(S) else 0.65
        t.dome(p, rr, rr, 'b_spore_glow')
    return t.render()


def mycelium(S, name):
    def glow(t, r):
        for p in spread(r, 3, 8):
            if p[1] > 12:
                t.dome(p, 0.8, 0.8, 'b_spore_glow')
    return turf(S, name, 'b_spore_soil', 'b_mycelium', soil_extra=glow)


def fungal_cap(S, name):
    r = rnd(name)
    t = Tile(S, base='b_fungal_cap')
    for p in spread(r, 5 if lo(S) else 8, 9):
        t.dome(p, 6 + r.random() * 2, 4 + r.random() * 1.5, 'b_fungal_cap', flat=0.8, lum=(r.random() - 0.5) * 0.1)
    for p in spread(r, 3 if lo(S) else 5, 10):
        rr = (2.2 + r.random()) * (1.2 if lo(S) else 1.0)
        t.dome(p, rr, rr * 0.85, 'b_fungal_spot', flat=0.3)
    return t.render()


def fungal_stem(S, name):
    r = rnd(name)
    t = Tile(S, base='b_fungal_stem')
    n = 5 if lo(S) else 9
    for k in range(n):
        x = k * 32 / n + r.random()
        t.capsule((x, -2), (x + (r.random() - 0.5), 34), 1.5 if lo(S) else 1.0, 'b_fungal_stem', flat=0.5, lum=(r.random() - 0.5) * 0.15)
    return t.render()


def spore_block(S, name):
    r = rnd(name)
    t = Tile(S, base='b_spore_soil')
    for p in spread(r, 6 if lo(S) else 11, 7, tries=1500):
        rr = (3.4 + r.random() * 1.4) * (1.2 if lo(S) else 1.0)
        t.dome(p, rr, rr, 'b_fungal_cap', lum=(r.random() - 0.5) * 0.15)
        t.dome((p[0] - rr * 0.3, p[1] - rr * 0.35), rr * 0.3, rr * 0.3, 'b_spore_glow')
    return t.render()


def glow_mushroom_block(S, name):
    r = rnd(name)
    t = Tile(S, base='b_spore_soil')
    for p in spread(r, 4 if lo(S) else 6, 10):
        t.capsule((p[0], p[1]), (p[0], p[1] + 4), 1.2 if lo(S) else 0.9, 'b_fungal_stem')
        t.dome((p[0], p[1]), 3.6 if lo(S) else 3.0, 2.2 if lo(S) else 1.9, 'b_glow_cap')
    return t.render()


def crystal_cluster(S, name, host_fn, crystal, count=None):
    t, r = host_fn(S, name)
    for p in spread(r, count or (2 if lo(S) else 3), 12):
        h = (9 + r.random() * 4) * (1.1 if lo(S) else 1.0)
        w = (2.6 + r.random() * 0.8) * (1.25 if lo(S) else 1.0)
        tilt = (r.random() - 0.5) * 3
        pts = [(p[0] + tilt, p[1] - h * 0.6), (p[0] + w, p[1]), (p[0] + w * 0.6, p[1] + h * 0.4),
               (p[0] - w * 0.6, p[1] + h * 0.4), (p[0] - w, p[1])]
        t.poly(pts, crystal, bevel=2.6, ridge=True)
    return t.render()


def geode(S, name):
    t, r = slab_rock(S, name, 'b_crystalrock', 'b_crystalrock_crack')
    t.dome((16, 16), 11, 11, 'b_pebble', flat=0.3)
    t.dome((16, 16), 8.5, 8.5, 'b_dark_crack', flat=0.0)
    for k in range(8 if lo(S) else 12):
        a = k / (8 if lo(S) else 12) * math.tau
        p0 = (16 + math.cos(a) * 8.0, 16 + math.sin(a) * 8.0)
        p1 = (16 + math.cos(a) * 3.0, 16 + math.sin(a) * 3.0)
        w = 1.8 if lo(S) else 1.3
        pa = (p0[0] - math.sin(a) * w, p0[1] + math.cos(a) * w)
        pb = (p0[0] + math.sin(a) * w, p0[1] - math.cos(a) * w)
        t.poly([pa, p1, pb], 'b_amethyst', bevel=1.4, ridge=True)
    return t.render()


def well_stone(S, name):
    r = rnd(name)
    t = Tile(S, base='b_dark_crack')
    t.rect(0.6, 0.6, 31.4, 31.4, 'b_well', bevel=2.4)
    ring_w = 1.0 if not lo(S) else 1.4
    for k in range(24):
        a0 = k / 24 * math.tau
        a1 = (k + 1) / 24 * math.tau
        t.capsule((16 + math.cos(a0) * 9, 16 + math.sin(a0) * 9), (16 + math.cos(a1) * 9, 16 + math.sin(a1) * 9), ring_w, 'b_void_glow')
    t.capsule((16, 7), (16, 25), ring_w, 'b_void_glow')
    t.capsule((9, 16), (23, 16), ring_w, 'b_void_glow')
    t.dome((16, 16), 2.4, 2.4, 'b_void_glow', lum=0.2)
    return t.render()


def impossible(S, name):
    t = Tile(S, base='b_impossible_a')
    c = (16, 17)
    R = 13
    pts = [(c[0] + math.cos(math.radians(-90 + 120 * k)) * R, c[1] + math.sin(math.radians(-90 + 120 * k)) * R) for k in range(3)]
    inner = [(c[0] + math.cos(math.radians(-90 + 120 * k)) * R * 0.45, c[1] + math.sin(math.radians(-90 + 120 * k)) * R * 0.45) for k in range(3)]
    normals = [(-0.7, -0.5, 0.6), (0.7, -0.3, 0.6), (0.0, 0.9, 0.5)]
    for k in range(3):
        a, b = pts[k], pts[(k + 1) % 3]
        ia, ib = inner[k], inner[(k + 1) % 3]
        t.facet([a, b, ib, ia], 'b_void_crystal', normals[k])
    t.facet(inner, 'b_void', (0, 0, 1))
    return t.render()


def road(S, name):
    r = rnd(name)
    t = Tile(S, base='b_dark_crack')
    for row in range(2):
        for col in range(3):
            off = 5 if row % 2 else 0
            x0 = col * 10.67 + off + 0.7
            t.rect(x0, row * 16 + 0.7, x0 + 9.3, row * 16 + 15.3, 'b_road', bevel=1.6, lum=(r.random() - 0.5) * 0.12)
    return t.render()


def exposed(fn):
    """Exposed ore: the same vein, with brighter, more prominent nuggets."""
    return fn


# ================================================================ the catalog
STONE = host('b_stone', 'b_stone_crack')
DARK = host('b_dark_stone', 'b_dark_crack')
CRYS = host('b_crystalrock', 'b_crystalrock_crack')
FUNG = host('b_fungal_rock', 'b_dark_crack')
BAS = host('b_basalt', 'b_dark_crack', slabs=None)
VOID = host('b_void', 'b_dark_crack')
DEEP = host('b_deep_stone', 'b_dark_crack')

# (id, display name, layer, design(S, name), meta)
# meta: hardness (s), tier (min pickaxe tier), family (autotile merge group),
#       light (glow colour or None), solid, transparent, drop (item id)
BLOCKS = []


def add(bid, display, layer, fn, hardness=0.8, tier=0, family=None, light=None, solid=True,
        transparent=False, drop=None, existing=None, file16=None):
    BLOCKS.append(dict(id=bid, name=display, layer=layer, fn=fn, hardness=hardness, tier=tier,
                       family=family or bid, light=light, solid=solid, transparent=transparent,
                       drop=drop or bid, existing=existing, file16=file16 or ('%s_16x16.png' % bid)))


# ---- SKY
add('cloud', 'Cloud', 'sky', lambda S, n: puffy(S, n, 'b_cloud', 'b_cloud_shade'), 0.3, family='cloud')
add('rain_cloud', 'Rain Cloud', 'sky', lambda S, n: puffy(S, n, 'b_rain_cloud', 'b_rain_cloud_shade', 'b_raindrop'), 0.3, family='cloud')
add('skystone', 'Skystone', 'sky', rock('b_skystone', 'b_skystone_crack'), 1.2, 1, family='skystone')
add('aether_soil', 'Aether Soil', 'sky', lambda S, n: soil(S, n, 'b_aether_soil', roots=False)[0].render(), 0.4, family='aether')
add('aether_grass', 'Aether Grass', 'sky', lambda S, n: turf(S, n, 'b_aether_soil', 'b_aether_grass', ('b_flower_blue',)), 0.4, family='aether', drop='aether_soil')
add('skystone_brick', 'Skystone Brick', 'sky', lambda S, n: bricks(S, n, 'b_skystone', 'b_skystone_crack'), 1.2, 1)
add('starbrass_plate', 'Starbrass Plate', 'sky', lambda S, n: plates(S, n, 'b_starbrass', star=True), 1.5, 2)
add('sunglass', 'Sunglass', 'sky', lambda S, n: glass(S, n, 'b_glass_gold', 'b_starbrass'), 0.3, transparent=True, light='#ffe9a0')

# ---- SURFACE
add('grass', 'Grass', 'surface', lambda S, n: turf(S, n, 'b_dirt', 'b_grass'), 0.3, family='soil', drop='dirt', existing='T_GRASS')
add('flower_grass', 'Flowering Grass', 'surface', lambda S, n: turf(S, n, 'b_dirt', 'b_grass', ('b_flower_red', 'b_flower_yellow', 'b_flower_blue')), 0.3, family='soil', drop='dirt')
add('dirt', 'Dirt', 'surface', lambda S, n: soil(S, n, 'b_dirt')[0].render(), 0.35, family='soil', existing='T_DIRT')
add('sand', 'Sand', 'surface', lambda S, n: sand_of(S, n, 'b_sand'), 0.3, family='sand', existing='T_SAND')
add('dune_sand', 'Dune Sand', 'surface', lambda S, n: sand_of(S, n, 'b_dune'), 0.3, family='sand')
add('sandstone', 'Sandstone', 'surface', sandstone, 1.0, family='sandstone')
add('hardened_sand', 'Hardened Sand', 'surface', rock('b_sand', 'b_sandstone'), 0.8, family='sandstone')
add('cactus', 'Cactus', 'surface', cactus, 0.4, solid=False)
add('snow', 'Snow', 'surface', snow, 0.3, family='snow', existing='T_SNOW')
add('ice', 'Ice', 'surface', ice, 0.5, family='ice')
add('ice_stone', 'Ice Stone', 'surface', ice_stone, 1.0, 1, family='stone')
add('mud', 'Mud', 'surface', mud, 0.35, family='mud')
add('swamp_grass', 'Swamp Grass', 'surface', lambda S, n: turf(S, n, 'b_mud', 'b_swamp_grass'), 0.35, family='mud', drop='mud')
add('clay', 'Clay', 'surface', clay, 0.45, family='clay')
add('gravel', 'Gravel', 'surface', gravel, 0.4, family='gravel', existing='T_GRAVEL')
add('rock', 'Rock', 'surface', rock('b_limestone', 'b_limestone_crack'), 0.8, family='stone', existing='T_ROCK')
add('wood', 'Wood', 'surface', log, 0.6, family='wood', existing='T_WOOD', file16='wood_16x16.png')
add('leaves', 'Leaves', 'surface', lambda S, n: leafy(S, n, 'b_leaf'), 0.15, family='leaves', solid=False, existing='T_LEAVES', file16='leaf_16x16.png')
add('pine_leaves', 'Pine Needles', 'surface', lambda S, n: leafy(S, n, 'b_pine', needles=True), 0.15, family='leaves', solid=False)
add('autumn_leaves', 'Autumn Leaves', 'surface', lambda S, n: leafy(S, n, 'b_autumn', mat2='b_autumn2'), 0.15, family='leaves', solid=False)
add('road', 'Road', 'surface', road, 0.3, existing='T_ROAD')
add('water', 'Water', 'surface', lambda S, n: liquid(S, n, 'b_water'), 0, solid=False, transparent=True, existing='T_WATER')

# ---- TOPSOIL + STONEBEDS (0-60)
add('stone', 'Stone', 'stonebeds', rock('b_stone', 'b_stone_crack'), 0.8, family='stone', existing='T_STONE')
add('cobblestone', 'Cobblestone', 'stonebeds', lambda S, n: bricks(S, n, 'b_stone') if False else _cobble(S, n), 0.9, family='cobble')
add('cracked_stone', 'Cracked Stone', 'stonebeds', cracked_stone, 0.7, family='stone')
add('moss_stone', 'Moss Stone', 'stonebeds', mossy_stone, 0.9, family='stone', existing='T_MOSS_STONE')
add('cave_gravel', 'Cave Gravel', 'stonebeds', lambda S, n: gravel(S, n, ('b_dark_stone', 'b_pebble', 'b_mud'), 'b_dark_crack'), 0.5, family='gravel', existing='T_CAVE_GRAVEL')
add('slate', 'Slate', 'stonebeds', lambda S, n: sandstone(S, n, 'b_slate'), 1.0, family='stone')
add('limestone', 'Limestone', 'stonebeds', rock('b_limestone', 'b_limestone_crack'), 0.8, family='limestone')
add('granite', 'Granite', 'stonebeds', lambda S, n: gravel(S, n, ('b_granite', 'b_granite', 'b_pebble'), 'b_granite'), 1.1, 1, family='granite')
add('marble', 'Marble', 'stonebeds', lambda S, n: _marble(S, n), 1.1, 1, family='marble')

# ---- DEEP (universal)
add('dark_stone', 'Dark Stone', 'deep', rock('b_dark_stone', 'b_dark_crack'), 1.0, family='stone', existing='T_DARK_STONE')
add('deep_stone', 'Deep Stone', 'deep', deep_stone, 1.0, family='stone', existing='T_DEEP_STONE')
add('bedrock', 'Bedrock', 'deep', rock('b_bedrock', 'b_dark_crack', slabs=4), -1, 99, existing='T_BEDROCK')

# ---- CRYSTAL CAVERNS
add('crystal_rock', 'Crystal Rock', 'crystal', rock('b_crystalrock', 'b_crystalrock_crack'), 1.1, 2, family='crystal')
add('crystal_formation', 'Crystal Formation', 'crystal', lambda S, n: crystal_cluster(S, n, CRYS, 'crystal'), 1.5, 3, family='crystal', light='#7ae8ff', existing='T_CRYSTAL_FORMATION')
add('amethyst_cluster', 'Amethyst Cluster', 'crystal', lambda S, n: crystal_cluster(S, n, CRYS, 'b_amethyst'), 1.5, 3, family='crystal', light='#c49aff')
add('glowing_quartz', 'Glowing Quartz', 'crystal', lambda S, n: crystal_cluster(S, n, CRYS, 'b_quartz', 4), 1.2, 2, family='crystal', light='#ffffff')
add('geode', 'Geode', 'crystal', geode, 1.6, 3, drop='amethyst')

# ---- FUNGAL DEEPS
add('spore_soil', 'Spore Soil', 'fungal', spore_soil, 0.45, family='spore', light='#ffd040')
add('mycelium', 'Mycelium', 'fungal', mycelium, 0.45, family='spore', drop='spore_soil')
add('fungal_rock', 'Fungal Rock', 'fungal', rock('b_fungal_rock', 'b_dark_crack'), 1.1, 2, family='fungal_rock')
add('fungal_cap', 'Fungal Cap', 'fungal', fungal_cap, 0.5, family='fungal_cap')
add('fungal_stem', 'Fungal Stem', 'fungal', fungal_stem, 0.6, family='fungal_stem')
add('spore_block', 'Spore Block', 'fungal', spore_block, 0.4, light='#ffd040')
add('glow_mushroom', 'Glow Mushroom Block', 'fungal', glow_mushroom_block, 0.2, light='#ff9c3a', existing='T_GLOW_MUSHROOM')

# ---- ASH HALLS
add('ash', 'Ash', 'ash', ash, 0.4, family='ash')
add('ash_stone', 'Ash Stone', 'ash', lambda S, n: veined(S, n, 'b_ash_stone', 'b_vein_red'), 1.4, 3, family='ash_stone', light='#ff5020')
add('basalt', 'Basalt', 'ash', basalt, 1.4, 3, family='basalt')
add('magma_rock', 'Magma Rock', 'ash', lambda S, n: veined(S, n, 'b_basalt', 'b_lava_glow', slabs=4), 1.6, 4, light='#ff8a2a')
add('obsidian', 'Obsidian', 'ash', lambda S, n: B0.obsidian(S, n), 2.0, 4, family='obsidian')
add('charred_wood', 'Charred Wood', 'ash', lambda S, n: log(S, n, 'b_charred', 'b_lava_glow'), 0.8, family='wood')
add('lava', 'Lava', 'ash', lambda S, n: liquid(S, n, 'b_lava_glow'), -1, solid=False, light='#ff8a2a', existing='T_LAVA')

# ---- THE MOUTH
add('voidstone', 'Voidstone', 'mouth', lambda S, n: veined(S, n, 'b_void', 'b_void_glow'), 2.2, 5, family='void', light='#8b5cf6')
add('void_crystal', 'Void Crystal', 'mouth', lambda S, n: crystal_cluster(S, n, VOID, 'b_void_crystal'), 2.0, 5, family='void', light='#a066f0')
add('well_stone', 'Well Stone', 'mouth', well_stone, -1, 99, light='#8b5cf6')
add('impossible_geometry', 'Impossible Geometry', 'mouth', impossible, 2.5, 5)

# ---- ORES (and the exposed forms the engine draws where a vein meets air)
ORES = [
    ('coal_ore', 'Coal Ore', STONE, 'b_coal', 0, 'coal', None),
    ('copper_ore', 'Copper Ore', STONE, 'copper', 1, 'copper_ore', 'T_COPPER'),
    ('iron_ore', 'Iron Ore', STONE, 'b_granite', 1, 'iron_ore', 'T_IRON'),
    ('silver_ore', 'Silver Ore', STONE, 'silver', 2, 'silver_ore', None),
    ('gold_ore', 'Gold Ore', STONE, 'gold', 2, 'gold_ore', 'T_GOLD'),
    ('crystal_ore', 'Crystal Ore', CRYS, 'crystal', 3, 'crystal_ore', 'T_CRYSTAL'),
    ('diamond_ore', 'Diamond Ore', CRYS, 'diamond', 3, 'diamond', None),
    ('sporesteel_ore', 'Sporesteel Ore', FUNG, 'sporesteel', 4, 'sporesteel_ore', None),
    ('obsidian_ore', 'Obsidian Ore', DEEP, 'obsidian', 4, 'obsidian', 'T_OBSIDIAN'),
    ('emberite_ore', 'Emberite Ore', BAS, 'emberite', 6, 'emberite_ore', None),
    ('vortexium_ore', 'Vortexium Ore', VOID, 'vortexium', 8, 'vortexium_ore', None),
]
for oid, oname, hfn, metal, tier, drop, ex in ORES:
    shape = 'shard' if metal in ('crystal', 'diamond', 'obsidian') else 'dome'
    boost = 0.3 if metal in ('obsidian', 'b_coal') else 0.0
    add(oid, oname, 'ore', (lambda h, m, sh, bo: (lambda S, n: ore_in(S, n, h, m, shape=sh, bright=bo, per=(4 if S <= 16 else 5) if bo else None)))(hfn, metal, shape, boost),
        1.2 + tier * 0.15, tier, family='stone' if hfn is STONE else oid, drop=drop,
        light='#ff8a2a' if oid == 'emberite_ore' else ('#8b5cf6' if oid == 'vortexium_ore' else None), existing=ex)
for oid, metal, hfn, ex in (('copper', 'copper', STONE, 'T_COPPER_EXPOSED'), ('iron', 'b_granite', STONE, 'T_IRON_EXPOSED'),
                            ('gold', 'gold', STONE, 'T_GOLD_EXPOSED'), ('crystal', 'crystal', STONE, 'T_CRYSTAL_EXPOSED'),
                            ('obsidian', 'obsidian', DEEP, 'T_OBSIDIAN_EXPOSED')):
    shape = 'shard' if metal in ('crystal', 'obsidian') else 'dome'
    add(oid + '_ore_exposed', oid.capitalize() + ' Ore (exposed)', 'ore',
        (lambda h, m, sh: (lambda S, n: ore_in(S, n, h, m, clusters=(3 if S <= 16 else 4), shape=sh, bright=0.12 + (0.3 if m == 'obsidian' else 0.0))))(hfn, metal, shape),
        1.2, 1, family='stone', drop=oid + '_ore' if oid != 'obsidian' else 'obsidian', existing=ex)

# ---- BUILDING
add('planks', 'Oak Planks', 'building', lambda S, n: planks_of(S, n, 'b_plank'), 0.6, family='planks')
add('darkwood_planks', 'Darkwood Planks', 'building', lambda S, n: planks_of(S, n, 'b_bark'), 0.6, family='planks_dark')
add('pine_planks', 'Pine Planks', 'building', lambda S, n: planks_of(S, n, 'b_sandstone'), 0.6, family='planks_pine')
add('fungal_planks', 'Fungal Planks', 'building', lambda S, n: planks_of(S, n, 'b_fungal_cap', 'gold'), 0.6, family='planks_fungal')
add('ash_planks', 'Charred Planks', 'building', lambda S, n: planks_of(S, n, 'b_charred', 'emberite'), 0.6, family='planks_ash')
add('stone_brick', 'Stone Brick', 'building', lambda S, n: bricks(S, n, 'b_brick'), 1.0, family='stone_brick')
add('mossy_brick', 'Mossy Brick', 'building', lambda S, n: bricks(S, n, 'b_brick', moss='b_mossy'), 1.0, family='stone_brick')
add('cracked_brick', 'Cracked Brick', 'building', lambda S, n: bricks(S, n, 'b_brick', cracks=True), 0.9, family='stone_brick')
add('red_brick', 'Red Brick', 'building', lambda S, n: bricks(S, n, 'b_red_brick', 'b_mortar', 5, 2), 1.0)
add('sandstone_brick', 'Sandstone Brick', 'building', lambda S, n: bricks(S, n, 'b_sandstone', 'b_dirt_dark'), 1.0)
add('marble_brick', 'Marble Brick', 'building', lambda S, n: bricks(S, n, 'b_marble', 'b_marble_vein'), 1.1, 1)
add('granite_brick', 'Granite Brick', 'building', lambda S, n: bricks(S, n, 'b_granite', 'b_mortar'), 1.1, 1)
add('ice_brick', 'Ice Brick', 'building', lambda S, n: bricks(S, n, 'b_ice', 'b_glass_frame'), 0.6)
add('snow_brick', 'Snow Brick', 'building', lambda S, n: bricks(S, n, 'b_snow', 'b_cloud_shade'), 0.4)
add('crystal_brick', 'Crystal Brick', 'building', lambda S, n: bricks(S, n, 'crystal', 'b_crystalrock_crack'), 1.4, 3, light='#7ae8ff')
add('fungal_brick', 'Fungal Brick', 'building', lambda S, n: bricks(S, n, 'b_fungal_cap', 'b_dark_crack'), 1.0)
add('obsidian_brick', 'Obsidian Brick', 'building', lambda S, n: bricks(S, n, 'b_obsidian', 'b_dark_crack'), 2.0, 4)
add('voidstone_brick', 'Voidstone Brick', 'building', lambda S, n: bricks(S, n, 'b_void', 'b_void_glow'), 2.2, 5, light='#8b5cf6')
add('gold_brick', 'Gold Brick', 'building', lambda S, n: bricks(S, n, 'gold', 'b_mortar'), 1.2, 2)
add('stone_tiles', 'Stone Tiles', 'building', lambda S, n: smooth_tiles(S, n, 'b_brick'), 1.0)
add('marble_tiles', 'Marble Tiles', 'building', lambda S, n: smooth_tiles(S, n, 'b_marble', 'b_marble_vein'), 1.1, 1)
add('copper_block', 'Copper Block', 'building', lambda S, n: plates(S, n, 'copper'), 1.5, 1)
add('iron_block', 'Iron Block', 'building', lambda S, n: plates(S, n, 'iron'), 1.6, 2)
add('silver_block', 'Silver Block', 'building', lambda S, n: plates(S, n, 'silver'), 1.6, 2)
add('gold_block', 'Gold Block', 'building', lambda S, n: plates(S, n, 'gold'), 1.6, 2)
add('sporesteel_block', 'Sporesteel Block', 'building', lambda S, n: plates(S, n, 'sporesteel'), 1.8, 4)
add('emberite_block', 'Emberite Block', 'building', lambda S, n: plates(S, n, 'emberite'), 2.0, 6, light='#ff8a2a')
add('vortexium_block', 'Vortexium Block', 'building', lambda S, n: plates(S, n, 'vortexium'), 2.4, 8, light='#8b5cf6')
add('glass', 'Glass', 'building', lambda S, n: glass(S, n), 0.3, transparent=True)
add('red_stained_glass', 'Red Stained Glass', 'building', lambda S, n: glass(S, n, 'b_glass_red'), 0.3, transparent=True)
add('blue_stained_glass', 'Blue Stained Glass', 'building', lambda S, n: glass(S, n, 'b_glass_blue'), 0.3, transparent=True)
add('green_stained_glass', 'Green Stained Glass', 'building', lambda S, n: glass(S, n, 'b_glass_green'), 0.3, transparent=True)
add('violet_stained_glass', 'Violet Stained Glass', 'building', lambda S, n: glass(S, n, 'b_glass_violet'), 0.3, transparent=True)
add('crystal_glass', 'Crystal Glass', 'building', lambda S, n: glass(S, n, 'b_ice', 'crystal', 0.6), 0.4, 2, transparent=True, light='#7ae8ff')
add('white_wool', 'White Wool', 'building', lambda S, n: wool(S, n, 'b_wool_white'), 0.3)
add('red_wool', 'Red Wool', 'building', lambda S, n: wool(S, n, 'b_wool_red'), 0.3)
add('blue_wool', 'Blue Wool', 'building', lambda S, n: wool(S, n, 'b_wool_blue'), 0.3)
add('green_wool', 'Green Wool', 'building', lambda S, n: wool(S, n, 'b_wool_green'), 0.3)
add('hay_bale', 'Hay Bale', 'building', lambda S, n: straw(S, n, 'b_hay'), 0.3)
add('crate', 'Wooden Crate', 'building', lambda S, n: _crate(S, n), 0.6)


def _cobble(S, name):
    r = rnd(name)
    t = Tile(S, base='b_mortar')
    rows = 4 if not lo(S) else 3
    h = 32 / rows
    for row in range(rows):
        y = h / 2 + row * h
        off = h / 2 if row % 2 else 0
        for col in range(rows):
            x = off + col * h
            t.dome((x + (r.random() - 0.5), y + (r.random() - 0.5)), h * 0.46 + r.random() * 0.4, h * 0.41 + r.random() * 0.4,
                   'b_stone', flat=0.9, lum=(r.random() - 0.5) * 0.18)
    return t.render()


def _marble(S, name):
    r = rnd(name)
    t = Tile(S, base='b_marble')
    t.noise_lum(0.1, seed=9)
    x, y = r.random() * 32, 0
    for k in range(6):
        nx, ny = x + (r.random() - 0.5) * 8, y + 32 / 6
        t.capsule((x, y), (nx, ny), 0.55 if not lo(S) else 0.85, 'b_marble_vein', flat=0.5)
        if k == 2:
            t.capsule((nx, ny), (nx + 7, ny + 4), 0.4 if not lo(S) else 0.75, 'b_marble_vein', flat=0.5)
        x, y = nx, ny
    return t.render()


def _crate(S, name):
    t = Tile(S, base='b_dirt_dark')
    t.rect(0.5, 0.5, 31.5, 31.5, 'b_plank', bevel=1.4)
    fw = 2.0 if not lo(S) else 2.6
    for (a, b) in (((2, 2), (30, 2)), ((2, 30), (30, 30)), ((2, 2), (2, 30)), ((30, 2), (30, 30)), ((3, 3), (29, 29))):
        t.capsule(a, b, fw, 'b_bark', flat=0.4)
    for p in ((3, 3), (29, 3), (3, 29), (29, 29)):
        t.dome(p, 1.0 if not lo(S) else 1.3, 1.0 if not lo(S) else 1.3, 'iron')
    return t.render()
