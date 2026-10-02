import base64, json, io, sys
from PIL import Image
sys.path.insert(0, '.')
import palettes, fx
from pixr import Canvas

def b64(p):
    data = open(p, 'rb').read() if isinstance(p, str) else (lambda b: (p.save(b, 'PNG'), b.getvalue())[1])(io.BytesIO())
    return 'data:image/png;base64,' + base64.b64encode(data).decode()

c = Canvas()
c.capsule((16, 31), (16, 14), 1.4, 'wood'); c.capsule((8, 16), (24, 16), 1.1, 'wood')
c.dome((16, 18.5), 6.2, 8.0, 'hay'); c.dome((16, 7.0), 4.4, 4.6, 'hay')
c.dome((16, 19.0), 3.6, 3.6, 'cloth_red'); c.dome((16, 19.0), 2.2, 2.2, 'cloth_white'); c.dome((16, 19.0), 1.0, 1.0, 'cloth_red')
c.capsule((10.5, 12.5), (21.5, 12.5), 0.7, 'rope')
assets = {'dummy': b64(c.render())}
for t in ['stone', 'dark_stone', 'cave_gravel']:
    for v in ['', '_v1', '_v2']:
        assets[f'tile_{t}{v}'] = b64(f'/home/claude/game/assets/tiles/vortex/{t}_16x16{v}.png')
assets['slot'] = b64('/home/claude/game/assets/ui/slot.png')
TC = ['#ece8f6', '#ece8f6', '#9ee6a0', '#8ab4ff', '#f6d070', '#7ae8ff', '#b8f070', '#c49aff', '#ff9a5a', '#ff7ad8']
FAM = {'staff_slime': 'slime staff', 'staff_mush': 'sporeling staff', 'staff_lantern': 'wisp lantern', 'staff_hive': 'hornet staff',
       'staff_bat': 'bat staff', 'staff_spider': 'spider staff', 'staff_skull': 'skull staff', 'staff_imp': 'imp staff',
       'staff_eye': 'eye staff', 'staff_sentry': 'sentry staff', 'whip_lash': 'whip', 'whip_chain': 'chain whip', 'whip_thorn': 'thorn whip',
       'meteor_staff': 'meteor staff', 'rune_tablet': 'rune tablet', 'throwing_knives': 'throwing knives'}
cat = json.load(open('out/weapons/weapons_catalog.json'))
weapons = []
for w in cat:
    sp = {}
    for k, s in w['sprites'].items():
        assets[w['id'] + ':' + k] = b64('out/weapons/' + s['file'])
        sp[k] = dict(w=s['w'], h=s['h'], n=s['frames'], fps=s.get('fps', 12), loop=s.get('loop', False))
    d = {k: w[k] for k in ('id', 'name', 'cls', 'element', 'tier', 'damage', 'use', 'effect', 'extra', 'lore', 'rig')}
    d.update(sprites=sp, tcol=TC[w['tier']], ecol=fx.RAMPS[w['fx']][3], family_label=FAM.get(w['family'], w['family'].replace('_', ' ')))
    weapons.append(d)
html = open('template.html').read().replace('/*ASSETS*/', 'const ASSETS=' + json.dumps(assets) + ';').replace('/*WEAPONS*/', 'const WEAPONS=' + json.dumps(weapons) + ';')
open('out/Vortex_Armory.html', 'w').write(html)
print('size', round(len(html) / 1024), 'KB')
