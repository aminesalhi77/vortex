"""tiler — Terraria-style tile sheets for Vortex.

Every block = texture (seamless, 3 variants that share their border so any
variant joins any other) + framing for each of the 16 neighbour masks:
  * a side touching the same block family is left open (seamless join);
  * a side touching air/other blocks gets a dark outline, a lit or shaded rim,
    rounded corners and, for soft materials, a slightly bumpy edge.
Sheet layout: columns = mask 0..15 (N=1, E=2, S=4, W=8 = side is CONNECTED),
rows = variant 0..2. Each cell is S x S pixels.
"""
import math
import numpy as np
from PIL import Image

MASK_N, MASK_E, MASK_S, MASK_W = 1, 2, 4, 8
OUTLINE = np.array([0x14, 0x12, 0x22], dtype=float)


def hexc(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def rng(seed):
    return np.random.default_rng(abs(hash(seed)) % (2 ** 32))


# ------------------------------------------------------------------ periodic fields
def pnoise(S, cells, seed, octaves=2):
    """Periodic value noise in [0,1], tiles seamlessly at period S."""
    out = np.zeros((S, S))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        g = cells * (2 ** o)
        grid = rng((seed, o)).random((g, g))
        ys, xs = np.mgrid[0:S, 0:S]
        u = xs / S * g
        v = ys / S * g
        x0 = np.floor(u).astype(int)
        y0 = np.floor(v).astype(int)
        fx, fy = u - x0, v - y0
        fx = fx * fx * (3 - 2 * fx)
        fy = fy * fy * (3 - 2 * fy)
        a = grid[y0 % g, x0 % g]
        b = grid[y0 % g, (x0 + 1) % g]
        c = grid[(y0 + 1) % g, x0 % g]
        d = grid[(y0 + 1) % g, (x0 + 1) % g]
        out += amp * (a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy)
        tot += amp
        amp *= 0.5
    return out / tot


def voronoi(S, n, seed, jitter=1.0):
    """Periodic Voronoi: (F1 distance, F2-F1 edge distance, cell id)."""
    r = rng(seed)
    pts = r.random((n, 2)) * S
    ys, xs = np.mgrid[0:S, 0:S]
    xs = xs + 0.5
    ys = ys + 0.5
    best = np.full((S, S), 1e9)
    second = np.full((S, S), 1e9)
    cid = np.zeros((S, S), dtype=int)
    for i, (px, py) in enumerate(pts):
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d = np.hypot(xs - (px + ox), ys - (py + oy))
                upd = d < best
                second = np.where(upd, best, np.minimum(second, d))
                cid = np.where(upd, i, cid)
                best = np.where(upd, d, best)
    return best, second - best, cid


# ------------------------------------------------------------------ blocks
class Block:
    def __init__(self, name, ramp, pattern, kind='hard', family=None, **opt):
        self.name = name
        self.ramp = [hexc(c) for c in ramp]
        self.pattern = pattern
        self.kind = kind            # hard | soft | grass | liquid | leaves | glass | cloud
        self.family = family or name
        self.opt = opt


def quant(field, ramp, lo=0.0, hi=1.0):
    """Map a [lo,hi] field onto ramp indices."""
    t = np.clip((field - lo) / max(hi - lo, 1e-6), 0, 0.9999)
    return (t * len(ramp)).astype(int)


def colorize(idx, ramp):
    arr = np.array(ramp)
    return arr[np.clip(idx, 0, len(ramp) - 1)]


# Each pattern returns an index map (S,S) into the block ramp, and an optional
# override RGB map (S,S,3) with alpha mask for features in other colours.
def pat_rock(S, seed, o):
    n = pnoise(S, 2, (seed, 'n'), 3)
    f1, edge, cid = voronoi(S, o.get('cells', 4), (seed, 'v'))
    tone = rng((seed, 'tone')).random(64)[cid % 64]
    shade = n * 0.5 + (1 - np.clip(f1 / (S * 0.45), 0, 1)) * 0.3 + tone * 0.2
    idx = quant(shade, [0] * 4, 0.2, 0.85) + 1
    brk = pnoise(S, 3, (seed, 'brk'), 1)
    crack = (edge < S / 16 * 0.75) & (brk > 0.42)
    idx = np.where(crack, 0, idx)                                    # broken cracks between slabs
    under = np.roll(crack, 1, axis=0) & ~crack
    idx = np.where(under, np.minimum(idx + 1, 5), idx)               # lit lip under each crack
    sp = rng((seed, 's')).random((S, S))
    idx = np.where((sp > 0.965) & (idx > 1), np.minimum(idx + 1, 5), idx)
    return idx, None


def pat_soil(S, seed, o):
    n = pnoise(S, 4, (seed, 'n'), 3)
    idx = quant(n, [0] * 5, 0.2, 0.85) + 1
    feat = np.zeros((S, S, 4))
    r = rng((seed, 'p'))
    pc = o.get('pebble', None)
    if pc is not None:
        for _ in range(o.get('pebbles', 3)):
            cx, cy = r.integers(2, S - 2, 2)
            rr = max(1, S // 16) * (1 + r.integers(0, 2))
            ys, xs = np.mgrid[0:S, 0:S]
            m = ((xs - cx) ** 2 + (ys - cy) ** 2) <= rr * rr
            hi = ((xs - cx) + (ys - cy) < 0) & m
            feat[m, :3] = pc[1]
            feat[hi, :3] = pc[2]
            feat[m & ~hi & (((xs - cx) + (ys - cy)) > rr * 0.6), :3] = pc[0]
            feat[m, 3] = 1
    if o.get('roots') is not None:
        x = r.integers(0, S)
        for y in range(S):
            x = (x + r.integers(-1, 2)) % S
            if r.random() < 0.55:
                feat[y, x, :3] = o['roots']
                feat[y, x, 3] = 1
    return idx, feat


def pat_speckle(S, seed, o):
    n = pnoise(S, 3, (seed, 'n'), 2)
    idx = quant(n, [0] * 4, 0.25, 0.8) + 1
    sp = rng((seed, 's')).random((S, S))
    idx = np.where(sp > 0.93, 5, idx)
    idx = np.where(sp < 0.05, 0, idx)
    if o.get('ripples'):
        ys, xs = np.mgrid[0:S, 0:S]
        wave = np.sin((ys + np.sin(xs / S * 2 * math.pi) * S / 10) / S * 2 * math.pi * 3)
        idx = np.where(wave > 0.92, np.minimum(idx + 1, 5), idx)
    return idx, None


def pat_bricks(S, seed, o):
    rows = o.get('rows', 4)
    cols = o.get('cols', 2)
    bh = S // rows
    bw = S // cols
    ys, xs = np.mgrid[0:S, 0:S]
    row = ys // bh
    off = (row % 2) * (bw // 2)
    xb = (xs + off) % S
    col = xb // bw
    ly = ys % bh
    lx = xb % bw
    n = pnoise(S, 4, (seed, 'n'), 2)
    tone = rng((seed, 't')).random((rows, cols + 1))
    t = tone[row % rows, col % (cols + 1)]
    idx = 2 + (t * 2.2).astype(int) + (n > 0.62)
    idx = np.where(ly == 0, np.minimum(idx + 1, 5), idx)              # lit top of brick
    idx = np.where(lx == 0, np.minimum(idx + 1, 5), idx)
    idx = np.where(ly == bh - 1, np.maximum(idx - 1, 1), idx)         # shaded bottom
    mortar = (ly == bh - 1) & (o.get('mortar_rows', True)) | (lx == bw - 1)
    if o.get('mortar_rows', True):
        mortar = (ly == bh - 1) | (lx == bw - 1)
    idx = np.where(mortar, 0, idx)
    return np.clip(idx, 0, 5), None


def pat_planks(S, seed, o):
    rows = o.get('rows', 4)
    bh = S // rows
    ys, xs = np.mgrid[0:S, 0:S]
    row = ys // bh
    ly = ys % bh
    grain = pnoise(S, 2, (seed, 'g'), 2)
    stretch = np.sin((xs / S * 2 * math.pi * 1.0) + grain * 6 + row * 1.7)
    idx = 3 + (stretch > 0.55).astype(int) - (stretch < -0.6).astype(int)
    idx = np.where(ly == 0, 4, idx)
    idx = np.where(ly == bh - 1, 0, idx)
    r = rng((seed, 'j'))
    for rr in range(rows):
        j = int(r.integers(0, S))
        idx[rr * bh:(rr + 1) * bh - 1, j] = 1
        if o.get('nails', True):
            idx[rr * bh + bh // 2 - 1 if bh > 2 else rr * bh, (j + S // 4) % S] = 5
    return idx, None


def pat_logs(S, seed, o):
    ys, xs = np.mgrid[0:S, 0:S]
    g = pnoise(S, 2, (seed, 'g'), 2)
    wave = np.sin(xs / S * 2 * math.pi * 3 + g * 5)
    idx = 2 + (wave > 0.3).astype(int) + (wave > 0.85).astype(int)
    idx = np.where(wave < -0.75, 1, idx)
    r = rng((seed, 'k'))
    kx, ky = r.integers(3, S - 3, 2)
    d = np.hypot(xs - kx, (ys - ky) * 0.7)
    idx = np.where(d < S / 16 * 1.6, 0, np.where(d < S / 16 * 2.6, 1, idx))
    return idx, None


def pat_leaves(S, seed, o):
    f1, edge, cid = voronoi(S, o.get('cells', 9), (seed, 'v'))
    tone = rng((seed, 't')).random(64)[cid % 64]
    shade = 1 - np.clip(f1 / (S * 0.28), 0, 1)
    idx = 1 + (shade * 3).astype(int) + (tone > 0.6)
    idx = np.where(edge < S / 16 * 0.7, 0, idx)
    if o.get('fruit') is not None:
        sp = rng((seed, 'f')).random((S, S))
        feat = np.zeros((S, S, 4))
        m = sp > 0.985
        feat[m, :3] = o['fruit']
        feat[m, 3] = 1
        return np.clip(idx, 0, 5), feat
    return np.clip(idx, 0, 5), None


def pat_pebbles(S, seed, o):
    f1, edge, cid = voronoi(S, o.get('cells', 10), (seed, 'v'))
    tone = rng((seed, 't')).random(64)[cid % 64]
    rad = S * 0.22
    sh = 1 - np.clip(f1 / rad, 0, 1)
    idx = 1 + (sh * 2.5).astype(int) + (tone > 0.5).astype(int)
    idx = np.where(edge < S / 16 * 1.1, 0, idx)
    return np.clip(idx, 0, 5), None


def pat_ore(S, seed, o):
    base = o['base']
    idx, feat = PATTERNS[base.pattern](S, (seed, 'b'), base.opt)
    rgb = colorize(idx, base.ramp)
    ore = [hexc(c) for c in o['ore']]
    r = rng((seed, 'o'))
    ys, xs = np.mgrid[0:S, 0:S]
    feat = np.zeros((S, S, 4))
    for k in range(o.get('blobs', 3)):
        cx, cy = r.random(2) * S
        rr = S / 16 * (1.9 + r.random() * 1.2)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                d = np.hypot(xs - cx - ox, ys - cy - oy)
                m = d <= rr
                lit = m & ((xs - cx - ox) + (ys - cy - oy) < -rr * 0.3)
                dark = m & ((xs - cx - ox) + (ys - cy - oy) > rr * 0.6)
                feat[m, :3] = ore[1]
                feat[lit, :3] = ore[2]
                feat[dark, :3] = ore[0]
                rim = (d > rr) & (d <= rr + S / 16) & ~(feat[..., 3] > 0)
                feat[rim, :3] = base.ramp[0]
                feat[rim, 3] = 1
                feat[m, 3] = 1
    hl = feat[..., 3] > 0
    if o.get('glint', True):
        g = r.random((S, S)) > 0.985
        feat[g & hl, :3] = np.minimum(ore[2] + 50, 255)
    return ('rgb', rgb), feat


def pat_crystal(S, seed, o):
    base = o['base']
    idx, _ = PATTERNS[base.pattern](S, (seed, 'b'), base.opt)
    rgb = colorize(idx, base.ramp)
    cr = [hexc(c) for c in o['crystal']]
    feat = np.zeros((S, S, 4))
    r = rng((seed, 'c'))
    ys, xs = np.mgrid[0:S, 0:S]
    for k in range(o.get('shards', 3)):
        cx = r.random() * S
        cy = r.random() * S
        h = S * (0.32 + r.random() * 0.15)
        w = S * (0.10 + r.random() * 0.05)
        ang = (r.random() - 0.5) * 1.2
        ca, sa = math.cos(ang), math.sin(ang)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                u = (xs - cx - ox) * ca + (ys - cy - oy) * sa
                v = -(xs - cx - ox) * sa + (ys - cy - oy) * ca
                m = (np.abs(u) <= w * (1 - np.clip(-v / h, -1, 1) ** 2 * 0.0)) & (v > -h) & (v < h * 0.4)
                m &= np.abs(u) <= w * np.clip((v + h) / (h * 0.45), 0, 1)
                feat[m, :3] = cr[1]
                feat[m & (u < 0), :3] = cr[2]
                feat[m & (u < -w * 0.4), :3] = cr[3] if len(cr) > 3 else cr[2]
                feat[m & (u > w * 0.5), :3] = cr[0]
                feat[m, 3] = 1
    return ('rgb', rgb), feat


def pat_glass(S, seed, o):
    ys, xs = np.mgrid[0:S, 0:S]
    idx = np.full((S, S), 2)
    shine = np.abs((xs - ys) - S * 0.15) < S / 16 * 0.8
    shine2 = np.abs((xs - ys) + S * 0.2) < S / 16 * 0.5
    idx = np.where(shine | shine2, 5, idx)
    return idx, None


def pat_liquid(S, seed, o):
    ys, xs = np.mgrid[0:S, 0:S]
    n = pnoise(S, 2, (seed, 'n'), 2)
    wave = np.sin(xs / S * 2 * math.pi * 2 + ys / S * 2 * math.pi + n * 4)
    idx = 2 + (wave > 0.4).astype(int) + (wave > 0.85).astype(int) - (wave < -0.7).astype(int)
    return idx, None


def pat_cloud(S, seed, o):
    n = pnoise(S, 3, (seed, 'n'), 3)
    f1, edge, cid = voronoi(S, 5, (seed, 'v'))
    puff = 1 - np.clip(f1 / (S * 0.42), 0, 1)
    v = puff * 0.6 + n * 0.4
    return quant(v, [0] * 5, 0.2, 0.85) + 1, None


def pat_veins(S, seed, o):
    """Dark rock with thin glowing veins (void, ash cracks, magma)."""
    idx, _ = pat_rock(S, seed, {'cells': o.get('cells', 5)})
    idx = np.minimum(idx, 3)
    f1, edge, cid = voronoi(S, o.get('vcells', 3), (seed, 'vv'))
    vc = [hexc(c) for c in o['vein']]
    feat = np.zeros((S, S, 4))
    brk = pnoise(S, 2, (seed, 'vb'), 1) > 0.5
    m1 = (edge < S / 16 * 0.55) & brk
    m2 = (edge < S / 16 * 1.3) & brk
    feat[m2, :3] = vc[0]
    feat[m2, 3] = 1
    feat[m1, :3] = vc[1]
    return idx, feat


def pat_plates(S, seed, o):
    """Metal plating: 2x2 panels with bevel and rivets."""
    ys, xs = np.mgrid[0:S, 0:S]
    h = S // 2
    lx, ly = xs % h, ys % h
    n = pnoise(S, 2, (seed, 'n'), 1)
    idx = 3 + (n > 0.6)
    idx = np.where((ly == 0) | (lx == 0), 5, idx)
    idx = np.where((ly == h - 1) | (lx == h - 1), 1, idx)
    rv = ((lx == 2) | (lx == h - 3)) & ((ly == 2) | (ly == h - 3))
    idx = np.where(rv, 5, idx)
    shine = np.abs((xs % h) - (ys % h) - 1) < 1
    idx = np.where(shine & (idx == 3), 4, idx)
    return np.clip(idx, 0, 5), None


def pat_cap(S, seed, o):
    """Mushroom cap block: smooth with pale spots."""
    n = pnoise(S, 2, (seed, 'n'), 2)
    idx = quant(n, [0] * 4, 0.2, 0.8) + 1
    f1, edge, cid = voronoi(S, 4, (seed, 's'))
    feat = np.zeros((S, S, 4))
    spot = f1 < S * 0.11
    feat[spot, :3] = hexc(o.get('spot', '#f0e0c8'))
    feat[spot & (f1 < S * 0.05), :3] = hexc('#fff8ec')
    feat[spot, 3] = 1
    return idx, feat


def pat_stem(S, seed, o):
    ys, xs = np.mgrid[0:S, 0:S]
    n = pnoise(S, 2, (seed, 'n'), 2)
    fib = np.sin(xs / S * 2 * math.pi * 4 + n * 3)
    idx = 2 + (fib > 0.5).astype(int) + (fib > 0.9).astype(int) - (fib < -0.8).astype(int)
    return idx, None


def pat_carved(S, seed, o):
    """Ancient well stone: smooth slab with an engraved rune."""
    idx, _ = pat_speckle(S, seed, {})
    idx = np.clip(idx, 2, 4)
    ys, xs = np.mgrid[0:S, 0:S]
    u = S / 16
    m = np.zeros((S, S), dtype=bool)
    c = S / 2
    ring = np.abs(np.hypot(xs + 0.5 - c, ys + 0.5 - c) - S * 0.3) < u * 0.6
    cross = (np.abs(xs + 0.5 - c) < u * 0.6) & (np.abs(ys + 0.5 - c) < S * 0.3)
    m = ring | cross
    feat = np.zeros((S, S, 4))
    feat[m, :3] = hexc(o.get('glyph', '#8b5cf6'))
    feat[m, 3] = 1
    sh = np.roll(m, 1, axis=0) & ~m
    feat[sh, :3] = hexc('#14121e')
    feat[sh, 3] = 1
    return idx, feat


PATTERNS = {
    'rock': pat_rock, 'soil': pat_soil, 'speckle': pat_speckle, 'bricks': pat_bricks,
    'planks': pat_planks, 'logs': pat_logs, 'leaves': pat_leaves, 'pebbles': pat_pebbles,
    'ore': pat_ore, 'crystal': pat_crystal, 'glass': pat_glass, 'liquid': pat_liquid,
    'cloud': pat_cloud, 'veins': pat_veins, 'plates': pat_plates, 'cap': pat_cap,
    'stem': pat_stem, 'carved': pat_carved,
}


def texture(block, S, variant):
    """RGBA texture. All variants share the border band of variant 0, so any
    two variants join without a seam."""
    def one(v):
        idx, feat = PATTERNS[block.pattern](S, (block.name, v), block.opt)
        if isinstance(idx, tuple):
            rgb = idx[1].copy()
        else:
            rgb = colorize(idx, block.ramp)
        if feat is not None:
            m = feat[..., 3] > 0
            rgb[m] = feat[m, :3]
        return rgb
    base = one(0)
    if variant == 0:
        out = base
    else:
        var = one(variant)
        ys, xs = np.mgrid[0:S, 0:S]
        d = np.minimum(np.minimum(xs, S - 1 - xs), np.minimum(ys, S - 1 - ys))
        w = np.clip((d - S / 16 * 1.0) / (S / 16 * 2.0), 0, 1)[..., None]
        out = np.where(w >= 0.5, var, base)
    alpha = np.full((S, S, 1), 255.0)
    if block.kind == 'glass':
        alpha[:] = 150
    if block.kind == 'liquid':
        alpha[:] = 225
    return np.concatenate([out, alpha], axis=2)


# ------------------------------------------------------------------ framing
def _bump(S, side, i, seed):
    """Bumpy edges for soft materials: 1 = this edge pixel is inset."""
    r = rng((seed, side))
    vals = r.random(S)
    return vals[i] > 0.72


def frame(block, tex, mask, S, seed=0):
    img = tex.copy()
    ramp = block.ramp
    dark = ramp[0] * 0.45 + OUTLINE * 0.55
    hi = ramp[-1]
    lo = ramp[1]
    open_n, open_e = not (mask & MASK_N), not (mask & MASK_E)
    open_s, open_w = not (mask & MASK_S), not (mask & MASK_W)
    kind = block.kind
    u = max(1, S // 16)          # one art pixel at this resolution
    soft = kind in ('soft', 'grass', 'leaves', 'cloud')

    if kind == 'liquid':
        if open_n:
            img[0:u, :, :3] = hi
            img[u:2 * u, :, :3] = ramp[-2]
        return img

    # grass: a green cap with blades along an open top, creeping down open sides
    if kind == 'grass':
        g = block.opt['grass']
        gr = [hexc(c) for c in g]
        r = rng((block.name, 'blade', seed))
        depth = [int(u * (4 + r.integers(0, 3))) for _ in range(S)]
        if open_n:
            for x in range(S):
                dd = depth[x // u * u]
                img[0:dd, x, :3] = gr[2]
                img[dd - u:dd, x, :3] = gr[1]
                img[dd:dd + u, x, :3] = gr[0]
                img[u:2 * u, x, :3] = gr[3]
            # blades: notch the top edge
            for x in range(0, S, u):
                if r.random() < 0.35:
                    img[0:u, x:x + u, 3] = 0
                elif r.random() < 0.35:
                    img[0:u, x:x + u, :3] = gr[4] if len(gr) > 4 else gr[3]
        for side, opn in (('w', open_w), ('e', open_e)):
            if open_n and opn:
                cols = slice(0, 2 * u) if side == 'w' else slice(S - 2 * u, S)
                img[0:S // 2, cols, :3] = gr[1]
                img[S // 2:S // 2 + u, cols, :3] = gr[0]

    edge_rows = []
    # outline + rim on open sides
    if open_n:
        img[0:u, :, :3] = dark if kind != 'grass' else gr[0] * 0.5 + OUTLINE * 0.5
        if kind != 'grass':
            img[u:2 * u, :, :3] = img[u:2 * u, :, :3] * 0.35 + hi * 0.65
    if open_s:
        img[S - u:S, :, :3] = dark
        img[S - 2 * u:S - u, :, :3] = img[S - 2 * u:S - u, :, :3] * 0.55 + lo * 0.45
    if open_w:
        img[:, 0:u, :3] = dark
        img[:, u:2 * u, :3] = img[:, u:2 * u, :3] * 0.6 + hi * 0.4 if kind != 'grass' else img[:, u:2 * u, :3]
    if open_e:
        img[:, S - u:S, :3] = dark
        img[:, S - 2 * u:S - u, :3] = img[:, S - 2 * u:S - u, :3] * 0.6 + lo * 0.4

    # soft materials: bumpy silhouette on open sides
    if soft:
        for i in range(0, S, u):
            if open_n and _bump(S, 'n', i, (block.name, seed)) and kind != 'grass':
                img[0:u, i:i + u, 3] = 0
                img[u:2 * u, i:i + u, :3] = dark
            if open_s and _bump(S, 's', i, (block.name, seed)):
                img[S - u:S, i:i + u, 3] = 0
                img[S - 2 * u:S - u, i:i + u, :3] = dark
            if open_w and _bump(S, 'w', i, (block.name, seed)):
                img[i:i + u, 0:u, 3] = 0
                img[i:i + u, u:2 * u, :3] = dark
            if open_e and _bump(S, 'e', i, (block.name, seed)):
                img[i:i + u, S - u:S, 3] = 0
                img[i:i + u, S - 2 * u:S - u, :3] = dark

    # rounded corners where two open sides meet
    def corner(x0, y0, sx, sy):
        r_ = 2 if not soft else 3
        for j in range(r_ + 1):
            for i in range(r_ + 1):
                px = x0 + sx * i * u
                py = y0 + sy * j * u
                ys_ = slice(py, py + u) if sy > 0 else slice(py - u + 1, py + 1)
                xs_ = slice(px, px + u) if sx > 0 else slice(px - u + 1, px + 1)
                if i + j < r_:
                    img[ys_, xs_, 3] = 0
                elif i + j == r_:
                    img[ys_, xs_, :3] = dark
                    img[ys_, xs_, 3] = 255
    if open_n and open_w:
        corner(0, 0, 1, 1)
    if open_n and open_e:
        corner(S - 1, 0, -1, 1)
    if open_s and open_w:
        corner(0, S - 1, 1, -1)
    if open_s and open_e:
        corner(S - 1, S - 1, -1, -1)
    return img


def sheet(block, S):
    out = np.zeros((3 * S, 16 * S, 4))
    for v in range(3):
        tex = texture(block, S, v)
        for m in range(16):
            out[v * S:(v + 1) * S, m * S:(m + 1) * S] = frame(block, tex, m, S, seed=v)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), 'RGBA')


def cell(sheet_img, S, mask, variant):
    return sheet_img.crop((mask * S, variant * S, (mask + 1) * S, (variant + 1) * S))
