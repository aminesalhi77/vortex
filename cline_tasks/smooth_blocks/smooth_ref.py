"""smooth_ref.py — reference for task 13 "Smooth blocks".

This file is the SPEC in code form. The game does not run it: the piece
picking in compose() is already ported to GDScript (scripts/world/
smooth_rules.gd, checked cell by cell against cases.json by
tests/smooth_probe.gd), and the game loads the piece sheets this file bakes.
Run it again only when blocks are added or the look is changed.

Needs Python 3 with pillow and numpy. Run from this folder:
    python3 smooth_ref.py bake     -> pieces/<block>_pieces.png for every catalog block
                                      (copy them to assets/tiles/smooth/)
    python3 smooth_ref.py cases    -> rules.json + cases.json
                                      (copy to data/smooth_rules.json, data/smooth_cases.json)
    python3 smooth_ref.py targets  -> targets/*.png (before / after pictures)

The blocks themselves never change. Only how touching blocks are DRAWN changes.
Collision, mining and placing stay exactly as they are: every block is still a
full 16x16 square for physics.

THE RULES (see the pictures in targets/)
  1  Same block touching            -> no line between them.
  2  Outside corner                 -> a tile corner whose two sides both face
                                       open space is rounded: in that 8x8
                                       quarter keep only pixels within 8 px of
                                       the tile centre.
  3  Inside corner (a step)         -> an OPEN cell whose quarter has blocks on
                                       both of its sides gets a fillet: in that
                                       quarter, pixels FARTHER than 8 px from
                                       the open cell's centre are filled with
                                       the block above/below. Rules 2+3 turn
                                       stair steps into one smooth slope.
  4  Two different natural blocks   -> no square seam: the winning block (see
                                       CREEP) reaches 1-4 px into the other
                                       along a ragged line, and a corner of the
                                       losing block that has winners on both
                                       sides is rounded and filled with the
                                       winner. Built blocks (bricks, planks,
                                       glass...) keep crisp joints.
  5  Edge against open space        -> 1 px outline along the curved shape,
                                       lit rim on top-facing edges, shaded rim
                                       on bottom-facing ones; grass keeps its
                                       green cap along curves.

HOW THE GAME BUILDS IT (what Cline implements)
  Every block has a baked piece sheet (bake()). For each cell the renderer
  looks at the 8 neighbours and picks pieces (compose()):
    * a block whose four quarters are all FULL is drawn as one 16x16 quad,
      exactly like today (most cells);
    * otherwise it is drawn as four 8x8 quarter quads, each quarter in one of
      7 states: FULL, V, VF, H, HF, HV, CUT;
    * CUT quarters get a FILL piece of the winning block on top;
    * ragged STRIP pieces are drawn into the losing cell along the edge;
    * open cells get FILLET pieces in quarters that have blocks on both sides.
  Draw order: blocks, fills, strips, fillets.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get('VORTEX_ROOT', os.path.join(HERE, '..', '..'))
TILES = os.path.join(ROOT, 'assets', 'tiles', 'vortex')
CATALOG = os.path.join(ROOT, 'data', 'blocks_catalog.json')

T = 16          # tile size
HALF = 8        # quarter size and rounding radius
AIR = 'air'

# ------------------------------------------------------------------ block table
_cat = json.load(open(CATALOG))
BLOCKS = {b['id']: b for b in (_cat['blocks'] if isinstance(_cat, dict) else _cat)}
# Constants.T_* id -> block id, for reading WorldData dumps of today's world
TILE_ID = {-1: AIR, 0: 'grass', 1: 'dirt', 2: 'stone', 3: 'sand', 4: 'wood', 5: 'leaves', 6: 'water',
           7: 'copper_ore', 8: 'iron_ore', 9: 'rock', 10: 'snow', 11: 'road', 12: 'gravel', 13: 'gold_ore',
           14: 'crystal_ore', 15: 'obsidian_ore', 16: 'bedrock', 17: 'moss_stone', 18: 'dark_stone',
           19: 'deep_stone', 20: 'cave_gravel', 21: 'glow_mushroom', 22: 'crystal_formation', 23: 'lava',
           24: 'copper_ore_exposed', 25: 'iron_ore_exposed', 26: 'gold_ore_exposed',
           27: 'crystal_ore_exposed', 28: 'obsidian_ore_exposed', 29: AIR, 30: 'planks', 31: 'stone_brick'}

LIQUID = {'water', 'lava'}
OPEN = {AIR} | LIQUID                 # open space for rules 2, 3, 5 (terrain under water is rounded too)
NO_SHAPE = LIQUID | {'cactus'}       # drawn as plain squares, never rounded
SOFT = {'leaves', 'pine_leaves', 'autumn_leaves'}   # rounded among themselves; open space for others
TURF = {'grass', 'flower_grass', 'swamp_grass', 'aether_grass', 'mycelium'}
# Rule 4 priority by catalog family: higher reaches into lower.
CREEP = {'snow': 6, 'sand': 6, 'soil': 5, 'mud': 5, 'spore': 5, 'aether': 5, 'cloud': 5, 'clay': 4,
         'gravel': 4, 'ash': 4, 'stone': 1}
CREEP_DEFAULT = 2
CREEP_ORE = 0                        # ores lose to their host rock, so veins sit in it
OUTLINE_INK = np.array([0x1a, 0x1a, 0x2e], float)


def family(t):
    return BLOCKS[t]['family'] if t in BLOCKS else t


def natural(t):
    return t in BLOCKS and BLOCKS[t]['layer'] != 'building'


def joins(a, b):
    if a in OPEN or b in OPEN:
        return False
    return a == b or family(a) == family(b)


def is_open_for(t, n):
    """Is neighbour n open space, seen from block t?"""
    if n in OPEN:
        return True
    return (n in SOFT) != (t in SOFT)


def solid_shape(t):
    return t not in OPEN and t not in NO_SHAPE


def creep_rank(t):
    if BLOCKS.get(t, {}).get('layer') == 'ore':
        return CREEP_ORE
    return CREEP.get(family(t), CREEP_DEFAULT)


def wins(a, b):
    """Rule 4: does block a reach into block b? Ties: alphabetical."""
    ra, rb = creep_rank(a), creep_rank(b)
    return ra > rb or (ra == rb and a < b)


def mixes(a, b):
    """Rule 4 applies between a and b: different natural blocks, except a grass
    cap and the soil it grows on (that transition is drawn into the grass art)."""
    if a == b or not (natural(a) and natural(b)):
        return False
    if a in SOFT or b in SOFT or not solid_shape(a) or not solid_shape(b):
        return False
    if (a in TURF or b in TURF) and joins(a, b):
        return False
    return True


# ------------------------------------------------------------------ art
_tex = {}


def tex(t, v):
    key = (t, v)
    if key not in _tex:
        files = BLOCKS[t]['variants16']
        p = os.path.join(TILES, files[v % len(files)])
        _tex[key] = np.array(Image.open(p).convert('RGBA')).astype(float)
    return _tex[key]


def ramp(t):
    a = tex(t, 0)
    px = a[a[:, :, 3] > 0][:, :3]
    lum = px @ np.array([0.299, 0.587, 0.114])
    o = np.argsort(lum)
    return px[o[0]], px[o[len(o) // 6]], px[o[-1]]


def h32(*vals):
    h = 2166136261
    for v in vals:
        h = ((h ^ (v & 0xffffffff)) * 16777619) & 0xffffffff
    h ^= h >> 15
    return h


def variant(x, z):
    """Stand-in for TileGenerator.variant_for(): any stable per-cell hash."""
    return h32(x, z, 7) % 3


# ------------------------------------------------------------------ geometry
# quarter: (x0, y0) inside the tile, horizontal side dx, vertical side dz (+1 = up)
QUARTERS = [('NW', 0, 0, -1, +1), ('NE', HALF, 0, +1, +1), ('SW', 0, HALF, -1, -1), ('SE', HALF, HALF, +1, -1)]
QINDEX = {q[0]: i for i, q in enumerate(QUARTERS)}
_yy, _xx = np.mgrid[0:T, 0:T]
DIST = np.sqrt((_xx + 0.5 - HALF) ** 2 + (_yy + 0.5 - HALF) ** 2)
KEEP = DIST <= HALF                     # inside the rounding circle

STATES = ['FULL', 'V', 'VF', 'H', 'HF', 'HV', 'CUT']
#  FULL  no open side
#  V     vertical side (N for a top quarter, S for a bottom one) is open
#  VF    ... and the open cell there holds a fillet next to this quarter (rule 3)
#  H     horizontal side (W / E) is open
#  HF    ... with a fillet in that open cell
#  HV    both sides open: rounded (rule 2)
#  CUT   rounded off because two other blocks win against it (rule 4); a FILL
#        piece of the winner goes on top
SIDES = ['N', 'E', 'S', 'W']          # side of the LOSING cell the winner is on
PROFILES = 4
CLIPS = ['none', 'start', 'end', 'both']   # start = left (N/S strips) or top (E/W strips) half


def _profiles():
    """Ragged depths (1..4 px) along a 16 px edge. Every profile is 2 at both
    ends, so strips of neighbouring tiles meet without a step."""
    out = []
    for p in range(PROFILES):
        vals = []
        for i in range(T):
            a = (h32(p, i // 4, 33) % 1000) / 1000.0
            b = (h32(p, i // 4 + 1, 33) % 1000) / 1000.0
            f = (i % 4) / 4.0
            f = f * f * (3 - 2 * f)
            vals.append(1 + int(round((a + (b - a) * f) * 3)))
        vals[0] = vals[-1] = 2
        vals[1] = min(max(vals[1], 1), 3)
        vals[-2] = min(max(vals[-2], 1), 3)
        out.append(vals)
    return out


PROFILE = _profiles()


# ------------------------------------------------------------------ the definition
class Grid:
    def __init__(self, rows, x0=0, z_top=0):
        self.rows = rows            # rows[r][c] = block id; r = 0 is the TOP row
        self.h, self.w = len(rows), len(rows[0])
        self.x0, self.z_top = x0, z_top

    def at(self, c, r):
        r = min(max(r, 0), self.h - 1)
        c = min(max(c, 0), self.w - 1)
        return self.rows[r][c]

    def nb(self, c, r, dx, dz):
        return self.at(c + dx, r - dz)

    def world(self, c, r):
        return self.x0 + c, self.z_top - r


def define(grid, var_fn=None):
    """The look, defined per pixel over a whole grid (rules 1, 2, 3, 5). Used
    only to BAKE pieces from tiny 3x3 scenes. Returns RGBA."""
    var_fn = var_fn or (lambda c, r: variant(*grid.world(c, r)))
    W, H = grid.w * T, grid.h * T
    rgba = np.zeros((H, W, 4))
    cov = np.zeros((H, W), bool)
    mat = np.full((H, W), '', dtype=object)

    def put(c, r, t, mask, sc, sr):
        a = tex(t, var_fn(sc, sr))
        m = mask & (a[:, :, 3] > 0)
        ys, xs = np.nonzero(m)
        Y, X = r * T + ys, c * T + xs
        rgba[Y, X, :3] = a[ys, xs, :3]
        rgba[Y, X, 3] = 255
        if t not in NO_SHAPE:
            cov[Y, X] = True
            mat[Y, X] = t

    for r in range(grid.h):
        for c in range(grid.w):
            t = grid.rows[r][c]
            if t == AIR:
                continue
            m = np.ones((T, T), bool)
            if t not in NO_SHAPE:
                for (q, x0, y0, dx, dz) in QUARTERS:
                    if is_open_for(t, grid.nb(c, r, dx, 0)) and is_open_for(t, grid.nb(c, r, 0, dz)):
                        qm = np.zeros((T, T), bool); qm[y0:y0 + HALF, x0:x0 + HALF] = True
                        m &= ~(qm & ~KEEP)
            put(c, r, t, m, c, r)
    for r in range(grid.h):
        for c in range(grid.w):
            if grid.rows[r][c] not in OPEN:
                continue
            for (q, x0, y0, dx, dz) in QUARTERS:
                hn, vn = grid.nb(c, r, dx, 0), grid.nb(c, r, 0, dz)
                if solid_shape(hn) and solid_shape(vn) and hn not in SOFT and vn not in SOFT:
                    qm = np.zeros((T, T), bool); qm[y0:y0 + HALF, x0:x0 + HALF] = True
                    put(c, r, vn, qm & ~KEEP, c, r - dz)
    edge_pass(rgba, cov, mat)
    return rgba


def edge_pass(rgba, cov, mat):
    H, W = cov.shape
    pad = np.pad(cov, 2, mode='edge')

    def open_at(dy, dx):
        return ~pad[2 + dy:2 + dy + H, 2 + dx:2 + dx + W]

    up1 = open_at(-1, 0)
    outline = cov & (up1 | open_at(1, 0) | open_at(0, -1) | open_at(0, 1))
    rim_t = cov & ~outline & open_at(-2, 0)
    rim_b = cov & ~outline & open_at(2, 0)
    rim_l = cov & ~outline & open_at(0, -2)
    rim_r = cov & ~outline & open_at(0, 2)
    depth = np.full((H, W), 99)
    for k in range(1, 6):
        above = np.empty((H, W), bool)
        above[k:, :] = ~cov[:-k, :]
        above[:k, :] = ~cov[0:1, :]
        hit = cov & above & (depth == 99)
        depth[hit] = k - 1
    rgb = rgba[:, :, :3]
    for t in set(mat[cov].tolist()):
        sel = mat == t
        dark, dark2, light = ramp(t)
        ink = dark * 0.45 + OUTLINE_INK * 0.55
        if t in TURF:
            cap = tex(t, 0)
            for d in range(5):
                ys, xs = np.nonzero(sel & (depth == d))
                rgb[ys, xs] = cap[min(d + 1, T - 1), xs % T, :3]
        rgb[sel & rim_t] = rgb[sel & rim_t] * 0.5 + light * 0.5
        rgb[sel & rim_l] = rgb[sel & rim_l] * 0.75 + light * 0.25
        rgb[sel & rim_b] = rgb[sel & rim_b] * 0.55 + dark2 * 0.45
        rgb[sel & rim_r] = rgb[sel & rim_r] * 0.75 + dark2 * 0.25
        if t in TURF:
            rgb[sel & outline & up1] = tex(t, 0)[1, :, :3].mean(0) * 0.5 + OUTLINE_INK * 0.5
            rgb[sel & outline & ~up1] = ink
        else:
            rgb[sel & outline] = ink


# ------------------------------------------------------------------ baking
def _scene_for(t, q, state):
    """3x3 scene (centre = t) that puts quarter q of the centre in `state`."""
    _, _, _, dx, dz = QUARTERS[QINDEX[q]]
    rows = [[t] * 3 for _ in range(3)]
    hc, vr = 1 + dx, 1 - dz
    if state in ('V', 'VF', 'HV'):
        rows[vr][1] = AIR
    if state in ('H', 'HF', 'HV'):
        rows[1][hc] = AIR
    if state in ('V', 'H', 'HV'):
        rows[vr][hc] = AIR
    return rows


def bake_block(t):
    """All pieces of block t, as {key: RGBA uint8 array}."""
    pieces = {}
    for v in range(3):
        base = tex(t, v)
        same_v = (lambda c, r, v=v: v)
        for (q, x0, y0, dx, dz) in QUARTERS:
            qs = (slice(y0, y0 + HALF), slice(x0, x0 + HALF))
            for s in STATES:
                if t in NO_SHAPE or s == 'FULL':
                    a = base[qs].copy()
                elif s == 'CUT':
                    a = base[qs].copy()
                    a[~KEEP[qs], 3] = 0
                else:
                    full = define(Grid(_scene_for(t, q, s)), same_v)
                    a = full[T + y0:T + y0 + HALF, T + x0:T + x0 + HALF].copy()
                pieces[('Q', v, q, s)] = a
            # fills: the block's texture outside the circle. plain = rule 4,
            # fillet = rule 3 (with outline and rims along the curve)
            plain = base[qs].copy()
            plain[KEEP[qs], 3] = 0
            pieces[('F', v, q, 'plain')] = plain
            rows = [[AIR] * 3 for _ in range(3)]
            rows[1 - dz][1] = t; rows[1][1 + dx] = t; rows[1 - dz][1 + dx] = t
            full = define(Grid(rows), same_v)
            a = full[T + y0:T + y0 + HALF, T + x0:T + x0 + HALF].copy()
            a[KEEP[qs], 3] = 0
            pieces[('F', v, q, 'fillet')] = a
        # ragged strips (rule 4), drawn INTO the losing cell; texture continues t's
        for side in SIDES:
            for p in range(PROFILES):
                for clip in CLIPS:
                    a = np.zeros((T, T, 4))
                    prof = PROFILE[p]
                    for i in range(T):
                        if (clip in ('start', 'both') and i < HALF) or (clip in ('end', 'both') and i >= HALF):
                            continue
                        d = prof[i]
                        if side == 'N':
                            a[0:d, i] = base[0:d, i]
                        elif side == 'S':
                            a[T - d:T, i] = base[T - d:T, i]
                        elif side == 'W':
                            a[i, 0:d] = base[i, 0:d]
                        else:
                            a[i, T - d:T] = base[i, T - d:T]
                    pieces[('S', v, side, p, clip)] = a
    return {k: np.clip(a, 0, 255).astype(np.uint8) for k, a in pieces.items()}


# Sheet layout (the same for every block; read pieces by these rects):
#   QUARTER  8x8   x = (quarter*7 + state)*8,        y = variant*8
#   FILL     8x8   x = (quarter*2 + (0 plain | 1 fillet))*8, y = 24 + variant*8
#   STRIP   16x16  x = (profile*4 + clip)*16,        y = 48 + (side*3 + variant)*16
# quarter = NW, NE, SW, SE; state = FULL V VF H HF HV CUT; side = N E S W;
# clip = none, start, end, both.
SHEET_W, SHEET_H = 256, 240


def piece_rect(key):
    kind = key[0]
    if kind == 'Q':
        _, v, q, s = key
        return ((QINDEX[q] * 7 + STATES.index(s)) * 8, v * 8, 8, 8)
    if kind == 'F':
        _, v, q, k = key
        return ((QINDEX[q] * 2 + (1 if k == 'fillet' else 0)) * 8, 24 + v * 8, 8, 8)
    _, v, side, p, clip = key
    return ((p * 4 + CLIPS.index(clip)) * 16, 48 + (SIDES.index(side) * 3 + v) * 16, 16, 16)


def bake_one(t, out_dir):
    sheet_ = np.zeros((SHEET_H, SHEET_W, 4), np.uint8)
    for key, a in bake_block(t).items():
        x, y, w, h = piece_rect(key)
        sheet_[y:y + h, x:x + w] = a
    Image.fromarray(sheet_, 'RGBA').save(os.path.join(out_dir, '%s_pieces.png' % t))


def bake(out_dir, only=None):
    os.makedirs(out_dir, exist_ok=True)
    for t in sorted(only or BLOCKS):
        bake_one(t, out_dir)
        print('baked', t, flush=True)
    json.dump({
        'tile': T, 'half': HALF, 'sheet': [SHEET_W, SHEET_H],
        'quarters': [q[0] for q in QUARTERS], 'states': STATES, 'sides': SIDES,
        'profiles': PROFILES, 'profile_depths': PROFILE, 'clips': CLIPS,
        'layout': {
            'quarter': 'x=(quarter*7+state)*8, y=variant*8, size 8x8',
            'fill': 'x=(quarter*2+(0 plain|1 fillet))*8, y=24+variant*8, size 8x8',
            'strip': 'x=(profile*4+clip)*16, y=48+(side*3+variant)*16, size 16x16',
        },
    }, open(os.path.join(out_dir, 'layout.json'), 'w'), indent=1)
    write_rules(os.path.join(out_dir, '..', 'rules.json'))


def write_rules(path):
    """Everything the runtime needs to pick pieces, as data."""
    json.dump({
        'open': sorted(OPEN), 'no_shape': sorted(NO_SHAPE), 'soft': sorted(SOFT), 'turf': sorted(TURF),
        'creep_rank': {t: creep_rank(t) for t in sorted(BLOCKS)},
        'family': {t: family(t) for t in sorted(BLOCKS)},
        'natural': sorted(t for t in BLOCKS if natural(t)),
        'constants_tile_ids': {str(k): v for k, v in sorted(TILE_ID.items())},
        'profile_hash': 'h32(edge_x, edge_z, 1 for a vertical edge between left/right cells, 2 for a horizontal one) % 4',
    }, open(path, 'w'), indent=1)


def cell_decisions(grid, c, r):
    """What compose() decides for one cell: quarter states, CUT fills,
    strips drawn into this cell, fillets in this cell."""
    t = grid.rows[r][c]
    out = {'x': grid.world(c, r)[0], 'z': grid.world(c, r)[1], 'tile': t}
    if t in OPEN:
        fil = []
        for (q, x0, y0, dx, dz) in QUARTERS:
            hn, vn = grid.nb(c, r, dx, 0), grid.nb(c, r, 0, dz)
            if solid_shape(hn) and solid_shape(vn) and hn not in SOFT and vn not in SOFT:
                fil.append({'quarter': q, 'block': vn})
        out['fillets'] = fil
        return out
    if t in NO_SHAPE:
        out['plain'] = True
        return out
    st = {q: quarter_state(grid, c, r, t, dx, dz) for (q, x0, y0, dx, dz) in QUARTERS}
    out['quarters'] = {q: st[q][0] for q in st}
    out['cut_fills'] = {q: st[q][1] for q in st if st[q][0] == 'CUT'}
    strips = []
    for side, dx, dz in (('N', 0, 1), ('E', 1, 0), ('S', 0, -1), ('W', -1, 0)):
        b = grid.nb(c, r, dx, dz)
        if mixes(t, b) and wins(b, t):
            if dx:
                ex, ez = grid.world(min(c, c + dx), r)
                prof = h32(ex, ez, 1) % PROFILES
            else:
                ex, ez = grid.world(c, max(r, r - dz))
                prof = h32(ex, ez, 2) % PROFILES
            ends = {'N': ('NW', 'NE'), 'S': ('SW', 'SE'), 'W': ('NW', 'SW'), 'E': ('NE', 'SE')}[side]
            cs = st[ends[0]][0] not in ('FULL', 'CUT')
            ce = st[ends[1]][0] not in ('FULL', 'CUT')
            clip = 'both' if cs and ce else 'start' if cs else 'end' if ce else 'none'
            strips.append({'side': side, 'block': b, 'profile': prof, 'clip': clip})
    out['strips'] = strips
    return out


def write_cases(path):
    cases = []
    grids = [(title, Grid(rows)) for title, _, rows in demo_grids()]
    p = os.path.join(HERE, 'area_spawn.json')
    if os.path.exists(p):
        d = json.load(open(p))
        rows = [[TILE_ID[int(v)] for v in row] for row in d['rows']]
        grids.append(('world_spawn', Grid(rows, d['x0'], d['z_top'])))
    for title, g in grids:
        cells = []
        for r in range(1, g.h - 1):            # interior only: every neighbour is real
            for c in range(1, g.w - 1):
                cells.append(cell_decisions(g, c, r))
        cases.append({'name': title, 'x0': g.x0, 'z_top': g.z_top, 'rows': g.rows, 'cells': cells})
    json.dump({'note': 'rows[0] is the top row (highest z); cell x/z are world coords: x = x0 + col, z = z_top - row',
               'cases': cases}, open(path, 'w'))
    print('cases', sum(len(c['cells']) for c in cases))


# ------------------------------------------------------------------ the game's job
_sheets = {}


def sheet(t):
    if t not in _sheets:
        _sheets[t] = np.array(Image.open(os.path.join(HERE, 'pieces', '%s_pieces.png' % t)).convert('RGBA')).astype(float)
    return _sheets[t]


def piece(t, key):
    x, y, w, h = piece_rect(key)
    return sheet(t)[y:y + h, x:x + w]


def quarter_state(grid, c, r, t, dx, dz):
    """State of one quarter of block t at (c, r), and the winner for CUT.
    THIS is the function Cline ports (WorldRenderer)."""
    hn, vn, dn = grid.nb(c, r, dx, 0), grid.nb(c, r, 0, dz), grid.nb(c, r, dx, dz)
    ho, vo = is_open_for(t, hn), is_open_for(t, vn)
    fillet_next = t not in SOFT and solid_shape(dn) and dn not in SOFT
    if ho and vo:
        return 'HV', None
    if vo:
        return ('VF' if (vn in OPEN and fillet_next) else 'V'), None
    if ho:
        return ('HF' if (hn in OPEN and fillet_next) else 'H'), None
    if mixes(t, hn) and mixes(t, vn) and wins(hn, t) and wins(vn, t):
        return 'CUT', vn
    return 'FULL', None


def compose(grid, smooth=True, sky=(150, 196, 240), cave=(22, 20, 30), all_sky=False):
    """Draw a grid from pieces, the way the renderer will. smooth=False is
    today's renderer: one full texture per cell."""
    W, H = grid.w * T, grid.h * T
    img = np.zeros((H, W, 3))
    for c in range(grid.w):
        seen = False
        for r in range(grid.h):
            img[r * T:(r + 1) * T, c * T:(c + 1) * T] = cave if (seen and not all_sky) else sky
            if solid_shape(grid.rows[r][c]):
                seen = True

    def blit(a, x, y):
        h, w = a.shape[:2]
        al = a[:, :, 3:4] / 255.0
        img[y:y + h, x:x + w] = img[y:y + h, x:x + w] * (1 - al) + a[:, :, :3] * al

    def var(c, r):
        return variant(*grid.world(c, r))

    states = {}
    # 1. blocks
    for r in range(grid.h):
        for c in range(grid.w):
            t = grid.rows[r][c]
            if t == AIR:
                continue
            v = var(c, r)
            if not smooth or t in NO_SHAPE:
                blit(tex(t, v), c * T, r * T)
                continue
            st = {q: quarter_state(grid, c, r, t, dx, dz) for (q, x0, y0, dx, dz) in QUARTERS}
            states[(c, r)] = st
            if all(s == 'FULL' for s, _ in st.values()):
                blit(tex(t, v), c * T, r * T)          # fast path: one quad, as today
                continue
            for (q, x0, y0, dx, dz) in QUARTERS:
                blit(piece(t, ('Q', v, q, st[q][0])), c * T + x0, r * T + y0)
    if not smooth:
        return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), 'RGB')
    # 2. fills on CUT quarters (winner = the block above/below that quarter)
    for (c, r), st in states.items():
        for (q, x0, y0, dx, dz) in QUARTERS:
            s, win = st[q]
            if s == 'CUT':
                blit(piece(win, ('F', var(c, r - dz), q, 'plain')), c * T + x0, r * T + y0)
    # 3. ragged strips into the losing cell, along each mixed edge
    for r in range(grid.h):
        for c in range(grid.w):
            a = grid.rows[r][c]
            for dx, dz in ((1, 0), (0, -1)):
                c2, r2 = c + dx, r - dz
                if not (0 <= c2 < grid.w and 0 <= r2 < grid.h):
                    continue
                b = grid.rows[r2][c2]
                if not mixes(a, b):
                    continue
                if wins(a, b):
                    win, wc, wr, lc, lr, side = a, c, r, c2, r2, ('W' if dx else 'N')
                else:
                    win, wc, wr, lc, lr, side = b, c2, r2, c, r, ('E' if dx else 'S')
                ex, ez = grid.world(min(c, c2), max(r, r2))
                prof = h32(ex, ez, 1 if dx else 2) % PROFILES
                lst = states.get((lc, lr))
                ends = {'N': ('NW', 'NE'), 'S': ('SW', 'SE'), 'W': ('NW', 'SW'), 'E': ('NE', 'SE')}[side]
                clip_s = lst is not None and lst[ends[0]][0] not in ('FULL', 'CUT')
                clip_e = lst is not None and lst[ends[1]][0] not in ('FULL', 'CUT')
                clip = 'both' if clip_s and clip_e else 'start' if clip_s else 'end' if clip_e else 'none'
                blit(piece(win, ('S', var(wc, wr), side, prof, clip)), lc * T, lr * T)
    # 4. fillets in open cells
    for r in range(grid.h):
        for c in range(grid.w):
            if grid.rows[r][c] not in OPEN:
                continue
            for (q, x0, y0, dx, dz) in QUARTERS:
                hn, vn = grid.nb(c, r, dx, 0), grid.nb(c, r, 0, dz)
                if solid_shape(hn) and solid_shape(vn) and hn not in SOFT and vn not in SOFT:
                    blit(piece(vn, ('F', var(c, r - dz), q, 'fillet')), c * T + x0, r * T + y0)
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), 'RGB')


# ------------------------------------------------------------------ pictures
def _font(sz, w='SemiBold'):
    try:
        return ImageFont.truetype('/usr/share/fonts/opentype/inter/Inter-%s.otf' % w, sz)
    except OSError:
        return ImageFont.load_default()


def side_by_side(grid, scale, title, all_sky=False):
    a = compose(grid, smooth=False, all_sky=all_sky)
    b = compose(grid, smooth=True, all_sky=all_sky)
    a = a.resize((a.width * scale, a.height * scale), Image.NEAREST)
    b = b.resize((b.width * scale, b.height * scale), Image.NEAREST)
    gap, top = 24, 74
    out = Image.new('RGB', (a.width * 2 + gap, a.height + top), (16, 14, 22))
    out.paste(a, (0, top)); out.paste(b, (a.width + gap, top))
    d = ImageDraw.Draw(out)
    d.text((4, 6), title, font=_font(22, 'Bold'), fill=(242, 193, 78))
    d.text((4, 44), 'BEFORE (today)', font=_font(18), fill=(232, 228, 240))
    d.text((a.width + gap + 4, 44), 'AFTER (task 13)', font=_font(18), fill=(232, 228, 240))
    return out


def demo_grids():
    _, D, S, G, N = AIR, 'dirt', 'stone', 'grass', 'snow'
    return [
        ('Your example: block at (0,0,1) and the block next to it', True,
         [[_, _, _, _, _, _],
          [_, D, D, _, _, _],
          [_, _, _, _, _, _]]),
        ('Floating stone: a platform and a 2x2', True,
         [[_, _, _, _, _, _, _, _, _],
          [_, S, S, S, S, _, S, S, _],
          [_, _, _, _, _, _, S, S, _],
          [_, _, _, _, _, _, _, _, _]]),
        ('Stairs of grass on dirt', True,
         [[_, _, _, _, _, _, G, G],
          [_, _, _, _, G, G, D, D],
          [_, _, G, G, D, D, D, D],
          [G, G, D, D, D, D, D, D],
          [D, D, D, D, D, D, D, D]]),
        ('Dirt meeting stone, with a cave hole', False,
         [[D, D, D, D, D, D, D, D],
          [D, D, S, D, D, D, S, S],
          [S, S, S, S, D, S, S, S],
          [S, S, _, _, S, S, S, S],
          [S, S, _, _, _, S, S, S],
          [S, S, S, S, S, S, S, S]]),
        ('Snow on a dirt slope', True,
         [[_, _, _, _, _, _, _],
          [N, N, _, _, _, _, _],
          [D, D, N, _, _, _, _],
          [D, D, D, N, _, _, _],
          [D, D, D, D, N, N, _],
          [D, D, D, D, D, D, N]]),
    ]


def targets(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for i, (title, all_sky, rows) in enumerate(demo_grids()):
        side_by_side(Grid(rows), 8, title, all_sky).save(os.path.join(out_dir, 'demo_%d.png' % (i + 1)))
        print('target demo', i + 1, flush=True)
    p = os.path.join(HERE, 'area_spawn.json')
    if os.path.exists(p):
        d = json.load(open(p))
        rows = [[TILE_ID[int(v)] for v in row] for row in d['rows']]
        side_by_side(Grid(rows, d['x0'], d['z_top']), 2, 'Your world at spawn (seed 12345), real tiles').save(
            os.path.join(out_dir, 'world_spawn.png'))
        print('target world', flush=True)


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'targets'
    if cmd == 'bake':
        bake(os.path.join(HERE, 'pieces'), sys.argv[2:] or None)
    elif cmd == 'cases':
        write_rules(os.path.join(HERE, 'rules.json'))
        write_cases(os.path.join(HERE, 'cases.json'))
    else:
        targets(os.path.join(HERE, 'targets'))
