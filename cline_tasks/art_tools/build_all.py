import json, os, sys, time
from PIL import Image, ImageDraw, ImageFont
from library import BLOCKS
OUT = sys.argv[1] if len(sys.argv) > 1 else 'out'
os.makedirs(OUT + '/tiles_16', exist_ok=True); os.makedirs(OUT + '/tiles_32', exist_ok=True)
t0 = time.time()
meta = []
imgs = {}
for b in BLOCKS:
    a32 = b['fn'](32, b['id'])
    a16 = b['fn'](16, b['id'])
    a16.save('%s/tiles_16/%s' % (OUT, b['file16']))
    a32.save('%s/tiles_32/%s_32x32.png' % (OUT, b['id']))
    # two more variants (different shape layout, same style) to break up repetition
    for v in (1, 2):
        b['fn'](16, '%s#%d' % (b['id'], v)).save('%s/tiles_16/%s' % (OUT, b['file16'].replace('.png', '_v%d.png' % v)))
        b['fn'](32, '%s#%d' % (b['id'], v)).save('%s/tiles_32/%s_32x32_v%d.png' % (OUT, b['id'], v))
    imgs[b['id']] = (a16, a32)
    m = {k: v for k, v in b.items() if k != 'fn'}
    m['file32'] = '%s_32x32.png' % b['id']
    m['variants16'] = [b['file16']] + [b['file16'].replace('.png', '_v%d.png' % v) for v in (1, 2)]
    meta.append(m)
print('%d blocks in %.1fs' % (len(BLOCKS), time.time() - t0))
json.dump({'version': 1, 'tile_size': 16, 'blocks': meta}, open(OUT + '/blocks_catalog.json', 'w'), indent=1)
FONT = os.environ.get('VORTEX_FONT', '../../assets/fonts/PixelifySans.ttf')
try:
    font = ImageFont.truetype(FONT, 14)
    big = ImageFont.truetype(FONT, 26)
except OSError:
    font = big = ImageFont.load_default()
LAYERS = [('sky', 'SKY ISLANDS'), ('surface', 'SURFACE'), ('stonebeds', 'TOPSOIL & STONEBEDS'), ('deep', 'DEEP STONE'),
          ('crystal', 'CRYSTAL CAVERNS'), ('fungal', 'FUNGAL DEEPS'), ('ash', 'ASH HALLS'), ('mouth', 'THE MOUTH'),
          ('ore', 'ORES'), ('building', 'BUILDING BLOCKS')]
def poster(size, scale, fname):
    cols = 10
    cw, ch = size * scale + 18, size * scale + 34
    h = 70
    for key, _ in LAYERS:
        n = sum(1 for b in BLOCKS if b['layer'] == key)
        h += 36 + ((n + cols - 1) // cols) * ch
    img = Image.new('RGBA', (cols * cw + 20, h), (16, 16, 28, 255))
    d = ImageDraw.Draw(img)
    d.text((14, 16), 'VORTEX BLOCKS  -  %d blocks  -  %dx%d' % (len(BLOCKS), size, size), font=big, fill=(246, 224, 160))
    y = 70
    for key, title in LAYERS:
        bl = [b for b in BLOCKS if b['layer'] == key]
        d.text((14, y), '%s  (%d)' % (title, len(bl)), font=big, fill=(194, 162, 255)); y += 36
        for k, b in enumerate(bl):
            x0 = 10 + (k % cols) * cw
            y0 = y + (k // cols) * ch
            im = imgs[b['id']][0 if size == 16 else 1]
            img.alpha_composite(im.resize((size * scale, size * scale), Image.NEAREST), (x0 + 4, y0))
            d.text((x0 + 4, y0 + size * scale + 2), b['name'][:16], font=font, fill=(214, 208, 232))
        y += ((len(bl) + cols - 1) // cols) * ch
    img.save(fname)
poster(16, 6, OUT + '/blocks_poster_16.png')
poster(32, 3, OUT + '/blocks_poster_32.png')
