"""Extra materials for the catalog, built from one base colour with hue-shifted
ramps (cool, desaturated shadows -> warm, bright highlights)."""
import colorsys
from pixr import MATS, Mat


def ramp(base, n=6, dark=0.18, light=0.97, hue_shift=0.045, sat_boost=0.0):
    h = base.lstrip('#')
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    out = []
    for i in range(n):
        t = i / (n - 1)
        # shadows drift toward blue/violet, highlights toward yellow
        dh = (0.5 - t) * hue_shift * (1 if hh < 0.55 or hh > 0.9 else -1)
        l2 = dark + (light - dark) * (t ** 0.95)
        l2 = l2 * 0.55 + ll * 0.45 if 0.2 < t < 0.8 else l2
        s2 = min(1.0, max(0.0, ss * (0.85 + 0.3 * (1 - abs(t - 0.55))) + sat_boost))
        if t > 0.85:
            s2 *= 0.7
        rr, gg, bb = colorsys.hls_to_rgb((hh + dh) % 1.0, max(0, min(1, l2)), s2)
        out.append('#%02x%02x%02x' % (int(rr * 255), int(gg * 255), int(bb * 255)))
    return out


def add(name, base, kind='matte', **kw):
    if name in MATS:
        return name
    presets = {
        'metal':  dict(spec=0.95, shine=34),
        'gem':    dict(spec=1.3, shine=70, ambient=0.28),
        'liquid': dict(spec=0.9, shine=50, ambient=0.3),
        'matte':  dict(),
        'soft':   dict(spec=0.25, shine=12),
        'glow':   dict(spec=0.6, shine=30, ambient=0.45),
    }
    args = dict(presets[kind])
    if kind in ('matte', 'soft') and 'ramp' not in kw:
        kw['ramp'] = ramp(base, light=0.84, dark=0.14)
    args.update(kw)
    r = kw.pop('ramp', None) if 'ramp' in kw else None
    args.pop('ramp', None)
    MATS[name] = Mat(r or ramp(base), **args)
    return name


# --- metals for the late tiers
add('sporesteel', '#6fae4a', 'metal', ramp=['#0f2410', '#1f4520', '#3a6e2c', '#6aa040', '#a8d064', '#e8ffb0'])
add('emberite', '#e05a24', 'metal', ramp=['#2a0806', '#5c140a', '#9a2a10', '#d8541c', '#ff9a3a', '#ffe7a0'])
add('tin', '#a4a9ae', 'metal')

# --- woods
add('fungalwood', '#7a5a9a', 'matte', noise=0.14, noise_scale=1.4, stretch=6,
    ramp=['#1a1024', '#2e1c40', '#46305e', '#62487e', '#80669c', '#a48cc0'])
add('ashwood', '#5a4a44', 'matte', noise=0.16, noise_scale=1.4, stretch=6,
    ramp=['#120c0c', '#221816', '#382a26', '#524038', '#6e5a4e', '#8e7a6a'])
add('livingwood', '#6e8a3a', 'matte', noise=0.14, noise_scale=1.4, stretch=6,
    ramp=['#16200e', '#2a3a18', '#405424', '#5a7232', '#7a9444', '#a0b860'])

# --- cloth / leather / misc
for n, c in [('cloth_blue', '#3a5ab8'), ('cloth_green', '#3a8a4a'), ('cloth_purple', '#7a3ab8'),
             ('cloth_white', '#d8d4cc'), ('cloth_black', '#3a3846'), ('cloth_yellow', '#d8b03a'),
             ('cloth_orange', '#d8742a'), ('cloth_teal', '#2a9a9a')]:
    add(n, c, 'soft', noise=0.06)
add('paper', '#e8dcb8', 'soft', noise=0.05, ramp=['#5a4a30', '#8a7650', '#b8a478', '#d8c89c', '#eee2c0', '#fffaea'])
add('rope', '#b89a5a', 'matte', noise=0.2, noise_scale=0.7,
    ramp=['#3a2a14', '#5e4622', '#866636', '#ae8a4c', '#cfae6c', '#ead090'])
add('fur', '#a07850', 'soft', noise=0.18, noise_scale=0.8)
add('feather', '#e8e4dc', 'soft', noise=0.08)
add('coal', '#3a3a40', 'matte', noise=0.12, ramp=['#08080a', '#141418', '#202026', '#2e2e36', '#44444e', '#6a6a76'])
add('sand_m', '#dbc08a', 'matte', noise=0.2, noise_scale=0.8)
add('clay', '#b86a4a', 'soft', noise=0.1)
add('marble', '#e8e6ee', 'soft', noise=0.1, ramp=['#4a4a5a', '#7a7a8a', '#a8a8b8', '#ccccd8', '#e8e8f0', '#ffffff'])
add('slime', '#5ac85a', 'liquid')

# --- gems
for n, c in [('sapphire', '#2a5ae0'), ('amethyst', '#9a4ae0'), ('topaz', '#f0a020'),
             ('diamond', '#d8f0ff'), ('onyx', '#3a3a4a'), ('jade', '#3ab88a'),
             ('aquamarine', '#4ad8d0'), ('voidpearl', '#8a7ab8'), ('amber', '#e08a1a')]:
    add(n, c, 'gem')
MATS['diamond'] = Mat(['#4a6a8a', '#8ab0cc', '#b8dcf0', '#e0f4ff', '#f8fdff', '#ffffff'], spec=1.4, shine=80, ambient=0.3)
MATS['onyx'] = Mat(['#06060a', '#121218', '#22222c', '#3a3a48', '#6a6a7e', '#c0c0d0'], spec=1.3, shine=80, ambient=0.2)

# --- liquids for potions
LIQUIDS = {
    'red': '#e04458', 'blue': '#3a7ae8', 'green': '#4ac84a', 'yellow': '#f0d040',
    'purple': '#a04ae0', 'orange': '#f08a2a', 'cyan': '#3ad8e8', 'pink': '#f07ab8',
    'white': '#e8eef8', 'black': '#2a2a3a', 'teal': '#2aa898', 'gold': '#f0c040',
    'violet': '#8b5cf6', 'lime': '#a8e83a', 'brown': '#8a5a2a', 'silver': '#b8c0d0',
}
for n, c in LIQUIDS.items():
    add('liq_' + n, c, 'liquid')
MATS['liq_white'] = Mat(['#5a6070', '#8a92a8', '#b8c0d4', '#dce2f0', '#f2f6fc', '#ffffff'], spec=0.9, shine=50, ambient=0.3)
MATS['liq_black'] = Mat(['#06060c', '#12121c', '#22223a', '#3a3a5a', '#6a6a9a', '#b0b0e0'], spec=0.9, shine=50, ambient=0.3)

# --- food
add('bread', '#c88a42', 'soft', noise=0.1, ramp=['#3a1e0c', '#6e3e18', '#a46428', '#cc8a3e', '#e8b468', '#fbe0a8'])
add('crumb', '#f0dcb0', 'soft', noise=0.08)
add('meat_raw', '#d0505a', 'soft', noise=0.12, ramp=['#3a0a10', '#6e1820', '#a8303a', '#d05a5e', '#f0908a', '#ffd0c8'])
add('meat_cooked', '#8a4a24', 'soft', noise=0.14, ramp=['#200c06', '#40180c', '#6a2e14', '#94481e', '#b86a30', '#dc9a58'])
add('fat', '#f0e0d0', 'soft')
add('fish_blue', '#4a8ac8', 'liquid', noise=0.06)
add('fish_gold', '#e8a830', 'liquid', noise=0.06)
add('fish_cave', '#8a8aa8', 'liquid', noise=0.06)
add('fish_glow', '#5ae8c8', 'glow', noise=0.06)
add('carrot', '#f07a2a', 'soft', noise=0.08)
add('potato', '#c8a060', 'soft', noise=0.14)
add('berry_red', '#d8304a', 'liquid')
add('berry_blue', '#4a4ad8', 'liquid')
add('berry_glow', '#e8b03a', 'glow')
add('cheese', '#f0c84a', 'soft')
add('honey', '#f0a020', 'liquid')
add('melon_rind', '#3a8a3a', 'soft')
add('melon_flesh', '#f05a6a', 'soft', noise=0.06)
add('shell', '#f0ece0', 'soft', ramp=['#5a5448', '#8a8478', '#b8b2a4', '#dcd6c8', '#f2eee4', '#ffffff'])
add('mush_purple', '#9a5ad0', 'soft', noise=0.06)
add('mush_brown', '#a87048', 'soft', noise=0.06)
add('mush_glow', '#e8a870', 'glow', noise=0.06)
add('mush_stem', '#e6dcc8', 'soft')
add('stew', '#b8642a', 'liquid', noise=0.1)
add('water', '#4a9ae8', 'liquid')
add('lava_l', '#ff7a2a', 'glow', ramp=['#5a0e04', '#a82a08', '#e8541a', '#ff8a2a', '#ffc04a', '#fff0a0'])

# --- block surfaces
add('grass_top', '#5fa83c', 'matte', noise=0.16, noise_scale=0.7)
add('dirt', '#855c38', 'matte', noise=0.2, noise_scale=0.8)
add('snow', '#eef2f8', 'soft', noise=0.06, ramp=['#5a6a88', '#90a2c0', '#c0d0e6', '#e0e8f4', '#f6f9fc', '#ffffff'])
add('ice', '#a8dcf0', 'gem', ramp=['#2a5a7a', '#4a88aa', '#7ab8d4', '#a8dcf0', '#d8f2fc', '#ffffff'])
add('moss', '#5a8a3a', 'matte', noise=0.2, noise_scale=0.6)
add('mud', '#5a4a3a', 'matte', noise=0.16)
add('brick_red', '#a84a3a', 'matte', noise=0.1)
add('ash', '#6a6468', 'matte', noise=0.18, noise_scale=0.6)
add('basalt', '#3a3438', 'matte', noise=0.14)
add('spore_soil', '#6a3a7a', 'matte', noise=0.18, noise_scale=0.7)
add('fungus_cap', '#b84ad8', 'soft', noise=0.08)
# World layer blocks (task 14a): base colours taken from the tile art.
add('granite', '#8c7476', 'matte', noise=0.2, noise_scale=0.5)
add('slate', '#434852', 'matte', noise=0.1)
add('limestone', '#a1957f', 'soft', noise=0.12)
add('crystal_rock', '#2b3260', 'matte', noise=0.14)
add('fungal_rock', '#343e34', 'matte', noise=0.16)
add('ash_stone', '#673229', 'matte', noise=0.16)
add('magma_rock', '#905a3e', 'matte', noise=0.18)
add('voidstone', '#381f63', 'matte', noise=0.12)
add('dune_sand', '#d28c49', 'soft', noise=0.1)
add('hardened_sand', '#d1aa6e', 'matte', noise=0.12)
add('ice_stone', '#5a5b6a', 'matte', noise=0.12)
add('glowing_quartz', '#d8dcf4', 'gem')
add('void_crystal', '#7a4ae0', 'gem')
add('impossible', '#3c2566', 'matte', noise=0.3, noise_scale=0.3)
add('hay', '#d8b84a', 'matte', noise=0.22, noise_scale=0.5, stretch=4)
add('bone_m', '#e0d4b4', 'soft', noise=0.06)
