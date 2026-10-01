"""Deep Well UI kit: 9-slice pixel-art frames, drawn at art scale and saved at 2x.
python3 ui_make.py <out_dir>"""
import os
import sys
from PIL import Image

SCALE = 2


def c(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


OUT = c('#07070f')
GOLD_HI, GOLD, GOLD_MID, GOLD_DK = c('#f6e0a0'), c('#d2ad62'), c('#a8823e'), c('#5e4420')
BODY, BODY_HI, BODY_SH = c('#16162e', 246), c('#1e1c3c', 246), c('#0f0f20', 246)
LINE = c('#2e2852')
VIO_HI, VIO, VIO_DK = c('#d6c2ff'), c('#8b5cf6'), c('#43237e')
SLOT, SLOT_HI, SLOT_SH = c('#101024', 235), c('#1a1a36', 235), c('#07070f', 235)


def canvas(w, h, fill=(0, 0, 0, 0)):
    return Image.new('RGBA', (w, h), fill)


def rect(px, x0, y0, x1, y1, col):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px[x, y] = col


def frame(px, w, h, inset, tl, br):
    """One-pixel ring `inset` px in from the edge: top/left colour tl, bottom/right br."""
    for x in range(inset, w - inset):
        px[x, inset] = tl
        px[x, h - 1 - inset] = br
    for y in range(inset, h - inset):
        px[inset, y] = tl
        px[w - 1 - inset, y] = br


def gem_corner(px, cx, cy, gem=True):
    """5x5 gold stud with a violet gem, centred on (cx, cy)."""
    pattern = ['..G..', '.GHG.', 'GHVDG', '.GDG.', '..G..']
    for j, row in enumerate(pattern):
        for i, ch in enumerate(row):
            if ch == '.':
                continue
            col = {'G': GOLD_DK, 'H': GOLD_HI, 'V': VIO_HI if gem else GOLD, 'D': VIO if gem else GOLD_MID}[ch]
            px[cx - 2 + i, cy - 2 + j] = col
    for (dx, dy) in ((0, -3), (-3, 0), (3, 0), (0, 3)):
        px[cx + dx, cy + dy] = OUT


def save(img, out, name):
    img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST).save(os.path.join(out, name + '.png'))


def panel(out):
    w = h = 32
    img = canvas(w, h)
    px = img.load()
    rect(px, 0, 0, w - 1, h - 1, BODY)
    for y in range(5, 9):           # soft top light inside the frame
        for x in range(5, w - 5):
            px[x, y] = BODY_HI
    frame(px, w, h, 0, OUT, OUT)
    frame(px, w, h, 1, GOLD_HI, GOLD_MID)
    frame(px, w, h, 2, GOLD, GOLD_DK)
    frame(px, w, h, 3, OUT, OUT)
    frame(px, w, h, 4, LINE, BODY_SH)
    for (x, y) in ((3, 3), (w - 4, 3), (3, h - 4), (w - 4, h - 4)):
        gem_corner(px, x, y)
    save(img, out, 'panel')


def inset(out):
    w = h = 16
    img = canvas(w, h)
    px = img.load()
    rect(px, 0, 0, w - 1, h - 1, c('#0c0c1c', 230))
    frame(px, w, h, 0, OUT, LINE)
    frame(px, w, h, 1, c('#08080f', 230), c('#1c1a36', 230))
    save(img, out, 'inset')


def slot(out, name, state):
    w = h = 22
    img = canvas(w, h)
    px = img.load()
    body = {'normal': SLOT, 'hover': c('#1c1a3c', 240), 'selected': c('#231a46', 245), 'empty': c('#0c0c1c', 200)}[state]
    rect(px, 0, 0, w - 1, h - 1, body)
    for y in range(2, 7):
        for x in range(2, w - 2):
            if state != 'empty':
                px[x, y] = tuple(min(255, v + 8) for v in body[:3]) + (body[3],)
    frame(px, w, h, 0, OUT, OUT)
    if state == 'selected':
        frame(px, w, h, 1, VIO_HI, VIO)
        frame(px, w, h, 2, VIO, VIO_DK)
        for (x, y, dx, dy) in ((1, 1, 1, 1), (w - 2, 1, -1, 1), (1, h - 2, 1, -1), (w - 2, h - 2, -1, -1)):
            for k in range(4):
                px[x + dx * k, y] = GOLD_HI if k < 2 else GOLD
                px[x, y + dy * k] = GOLD_HI if k < 2 else GOLD
    elif state == 'hover':
        frame(px, w, h, 1, GOLD_HI, GOLD_MID)
        frame(px, w, h, 2, SLOT_SH, SLOT_HI)
    else:
        frame(px, w, h, 1, SLOT_SH, c('#2a2850', 235))
        for (x, y) in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)):
            px[x, y] = GOLD_MID
    save(img, out, name)


def button(out, name, state):
    w, h = 24, 14
    img = canvas(w, h)
    px = img.load()
    body, hi, sh, rim_tl, rim_br = {
        'normal': (c('#262150'), c('#34306c'), c('#18153a'), GOLD_HI, GOLD_DK),
        'hover': (c('#3a2a7e'), c('#4e3aa6'), c('#24184e'), c('#fff2c4'), GOLD),
        'pressed': (c('#18143a'), c('#18143a'), c('#2a2456'), GOLD_DK, GOLD),
        'disabled': (c('#1a1a2a'), c('#20202e'), c('#141420'), c('#3a3a4e'), c('#26263a')),
    }[state]
    rect(px, 0, 0, w - 1, h - 1, body)
    for x in range(2, w - 2):
        px[x, 2] = hi
        px[x, 3] = hi
        px[x, h - 3] = sh
    frame(px, w, h, 0, OUT, OUT)
    frame(px, w, h, 1, rim_tl, rim_br)
    if state != 'disabled':
        for (x, y) in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)):
            px[x, y] = OUT
    save(img, out, name)


def tab(out, name, active):
    w, h = 20, 12
    img = canvas(w, h)
    px = img.load()
    body = c('#2a2258') if active else c('#17152e')
    rect(px, 0, 0, w - 1, h - 1, body)
    frame(px, w, h, 0, OUT, OUT)
    for x in range(1, w - 1):
        px[x, 1] = VIO_HI if active else c('#3a3462')
        px[x, 2] = VIO if active else body
    for y in range(1, h - 1):
        px[1, y] = GOLD if active else c('#2a2848')
        px[w - 2, y] = GOLD_DK if active else c('#2a2848')
    save(img, out, name)


def tooltip(out):
    w = h = 16
    img = canvas(w, h)
    px = img.load()
    rect(px, 0, 0, w - 1, h - 1, c('#0d0c1c', 248))
    frame(px, w, h, 0, OUT, OUT)
    frame(px, w, h, 1, GOLD, GOLD_DK)
    frame(px, w, h, 2, VIO_DK, c('#0d0c1c', 248))
    save(img, out, 'tooltip')


def plate(out):
    """Title plate: gold-rimmed violet banner with pointed ends."""
    w, h = 40, 16
    img = canvas(w, h)
    px = img.load()
    for y in range(h):
        tip = abs(y - (h - 1) / 2.0)
        x0 = int(round(tip * 0.8))
        for x in range(x0, w - x0):
            px[x, y] = c('#2a1f5a')
    for y in range(h):
        tip = abs(y - (h - 1) / 2.0)
        x0 = int(round(tip * 0.8))
        px[x0, y] = OUT
        px[w - 1 - x0, y] = OUT
        if x0 + 1 < w:
            px[x0 + 1, y] = GOLD if y < h / 2 else GOLD_DK
            px[w - 2 - x0, y] = GOLD if y < h / 2 else GOLD_DK
    for x in range(int(round(7.5 * 0.8)) + 1, w - int(round(7.5 * 0.8)) - 1):
        px[x, 0] = OUT
        px[x, 1] = GOLD_HI
        px[x, 2] = c('#3a2c78')
        px[x, h - 2] = GOLD_DK
        px[x, h - 1] = OUT
    save(img, out, 'plate')


def bar(out):
    """Health/mana bar frame (9-slice) and a fill strip."""
    w, h = 24, 10
    img = canvas(w, h)
    px = img.load()
    rect(px, 0, 0, w - 1, h - 1, c('#0a0a16', 230))
    frame(px, w, h, 0, OUT, OUT)
    frame(px, w, h, 1, GOLD_HI, GOLD_DK)
    frame(px, w, h, 2, OUT, OUT)
    save(img, out, 'bar_frame')
    for name, base, hi in (('bar_health', '#c8243c', '#ff6a7a'), ('bar_mana', '#3a5ae8', '#8ab0ff'), ('bar_stress', '#8b5cf6', '#c8b0ff')):
        f = canvas(4, 4)
        p = f.load()
        for x in range(4):
            p[x, 0] = c(hi)
            p[x, 1] = c(base)
            p[x, 2] = c(base)
            p[x, 3] = tuple(int(v * 0.7) for v in c(base)[:3]) + (255,)
        save(f, out, name)


def divider(out):
    w, h = 11, 7
    img = canvas(w, h)
    px = img.load()
    for x in range(w):
        px[x, 3] = GOLD_MID
    gem_corner(px, 5, 3, gem=True)
    save(img, out, 'divider_gem')


def scroll(out):
    for name, col in (('scroll_grabber', GOLD), ('scroll_grabber_hover', GOLD_HI)):
        w, h = 6, 10
        img = canvas(w, h)
        px = img.load()
        rect(px, 1, 1, w - 2, h - 2, col)
        frame(px, w, h, 0, OUT, OUT)
        save(img, out, name)
    w, h = 6, 10
    img = canvas(w, h)
    px = img.load()
    rect(px, 1, 1, w - 2, h - 2, c('#0c0c1c', 220))
    frame(px, w, h, 0, OUT, OUT)
    save(img, out, 'scroll_track')


if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    panel(out)
    inset(out)
    for st in ('normal', 'hover', 'selected', 'empty'):
        slot(out, 'slot' if st == 'normal' else 'slot_' + st, st)
    for st in ('normal', 'hover', 'pressed', 'disabled'):
        button(out, 'button' if st == 'normal' else 'button_' + st, st)
    tab(out, 'tab', False)
    tab(out, 'tab_active', True)
    tooltip(out)
    plate(out)
    bar(out)
    divider(out)
    scroll(out)
    # preview
    files = sorted(f for f in os.listdir(out) if f.endswith('.png') and not f.startswith('_'))
    prev = Image.new('RGBA', (900, 360), (40, 60, 50, 255))
    x, y = 10, 10
    for f in files:
        im = Image.open(os.path.join(out, f))
        im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
        if x + im.width > 890:
            x, y = 10, y + 110
        prev.alpha_composite(im, (x, y))
        x += im.width + 12
    prev.save(os.path.join(out, '_preview.png'))
    print(files)
