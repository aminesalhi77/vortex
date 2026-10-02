"""Element-coloured projectiles, minions, whips and sentries."""
import math
import numpy as np
from PIL import Image
import palettes  # noqa
from pixr import Canvas
from lib import ellipse_arc
import fx


def crop(im, pad=0):
    a = np.array(im)[..., 3]; ys, xs = np.nonzero(a)
    return im.crop((xs.min() - pad, ys.min() - pad, xs.max() + 1 + pad, ys.max() + 1 + pad))


def arrow(P):
    c = Canvas()
    c.capsule((7, 16), (24, 16), 0.6, 'wood')
    c.poly([(22.5, 13.6), (28.8, 16), (22.5, 18.4)], P['m'], bevel=0.9, ridge=True)
    for dy in (-1, 1):
        c.poly([(6, 16), (11, 16), (9, 16 + 2.6 * dy), (5, 16 + 2.2 * dy)], 'feather', bevel=0.6)
    c.capsule((20, 16), (21.5, 16), 0.9, P['e'])
    return crop(c.render())


def bolt(P):
    c = Canvas()
    c.capsule((8, 16), (24, 16), 0.9, P['t'])
    c.poly([(23, 13.6), (29, 16), (23, 18.4)], P['m'], bevel=1.0, ridge=True)
    c.poly([(8, 16), (11, 16), (9.5, 13.6)], P['e'], bevel=0.5)
    c.poly([(8, 16), (11, 16), (9.5, 18.4)], P['e'], bevel=0.5)
    return crop(c.render())


def bullet(P):
    c = Canvas()
    c.capsule((12, 16), (17.5, 16), 1.6, P['t'])
    c.dome((18.2, 16), 1.8, 1.6, P['e'])
    return crop(c.render())


def pellet(P):
    c = Canvas(); c.dome((16, 16), 1.6, 1.6, P['e']); return crop(c.render())


def rocket(P):
    c = Canvas()
    c.capsule((7, 16), (21, 16), 2.4, P['t'])
    c.poly([(20, 13.6), (27, 16), (20, 18.4)], P['m'], bevel=1.4, ridge=True)
    c.capsule((12, 16), (16, 16), 2.5, P['m'])
    for dy in (-1, 1):
        c.poly([(6, 16 + 2 * dy), (10, 16 + 2 * dy), (6.5, 16 + 5 * dy), (4.5, 16 + 5 * dy)], 'obsidian', bevel=0.6)
    return crop(c.render())


def knife(P):
    c = Canvas()
    c.capsule((8, 16), (13, 16), 0.9, P['w'])
    c.capsule((13, 13.8), (13, 18.2), 0.6, P['t'])
    c.poly([(13.5, 14.4), (25, 16), (13.5, 17.6)], P['m'], bevel=1.1, ridge=True)
    return crop(c.render())


def exhaust(frames=3):
    out = []
    for i in range(frames):
        f = fx.F(12, 10); L = 7 + 2.5 * (i % 2) + i * 0.6
        f.line(12, 5, 12 - L, 5, 3.2, 0.5, 1.15, 0.4, soft=0.5)
        out.append(f.render('fire'))
    return out


def muzzle(el, frames=4, w=20, h=16, big=1.0):
    out = []
    for i in range(frames):
        f = fx.F(w, h); p = (i + 1) / frames; fade = 1.1 - p * 0.8
        L = (6 + 10 * min(1, p * 1.8)) * big
        f.line(1, h / 2, min(w - 1, L), h / 2, 3.4 * (1 - p * 0.4), 0.5, fade, fade * 0.4, soft=0.5)
        for s in (-1, 1):
            f.line(2, h / 2, 2 + L * 0.55, h / 2 + s * 5 * p * big + s, 1.6, 0.4, fade * 0.9, 0.3)
        f.disc(2, h / 2, 3.5 * (1 - p) + 0.5, fade, 0.5)
        out.append(f.render(el))
    return out


def summon_portal(el, frames=6, size=32):
    out = []
    for i in range(frames):
        f = fx.F(size, size); p = (i + 1) / frames
        fade = 1.0 if p < 0.7 else 1.0 - (p - 0.7) * 2.5
        f.ring(size / 2, size - 6, 4 + 9 * min(1, p * 1.5), 2.0, fade, sy=0.35)
        for k in range(6):
            a = k / 6 * 6.28 + p * 2; x = size / 2 + (10 * min(1, p * 1.5)) * math.cos(a)
            f.line(x, size - 6, x, size - 6 - 14 * p, 1.0, 0.3, 0.9 * fade, 0.2)
        out.append(f.render(el))
    return out

# ------------------------------------------------------------- minions (32x32 frames)
def m_slime(P, frames=6):
    poses = [(0.0, 1.25, 0.80), (3.0, 0.85, 1.18), (8.0, 0.95, 1.05), (8.5, 1.0, 1.0), (3.0, 1.05, 0.95), (0.0, 1.30, 0.75)]
    out = []
    for (lift, sx, sy) in poses[:frames]:
        c = Canvas(); base = 29 - lift
        c.dome((16, base - 5.5 * sy), 9.0 * sx, 6.5 * sy, P['body'])
        c.dome((12.5, base - 8.5 * sy), 2.0 * sx, 1.4 * sy, P['body'], lum=0.55)
        c.dome((16, base - 5.0 * sy), 3.0 * sx, 2.6 * sy, P['e'])
        for dx in (-3.0, 3.0): c.dome((16 + dx * sx, base - 7.0 * sy), 1.1, 1.5 * sy, 'cloth_black')
        out.append(c.render())
    return out


def m_sporeling(P, frames=6):
    poses = [(0.0, 1.25, 0.80), (3.0, 0.85, 1.18), (8.0, 0.95, 1.05), (8.5, 1.0, 1.0), (3.0, 1.05, 0.95), (0.0, 1.30, 0.75)]
    cap = P['body'] if P['el'] == 'spore' else P['g']
    out = []
    for (lift, sx, sy) in poses[:frames]:
        c = Canvas(); base = 28.5 - lift
        c.dome((16, base - 4.2 * sy), 5.2 * sx, 4.8 * sy, 'mush_stem')
        cy = base - 11.5 * sy
        c.dome((16, cy), 9.0 * sx, 5.2 * sy, cap)
        for (dx, dy, r) in ((-4.5, -1.5, 1.3), (1.5, -3.0, 1.1), (5.0, -0.5, 1.0)):
            c.dome((16 + dx * sx, cy + dy * sy), r * sx, r * sy, 'mush_stem')
        for dx in (-2.2, 2.2): c.dome((16 + dx * sx, base - 3.4 * sy), 1.15, 1.5 * sy, 'cloth_black')
        for dx in (-3.0, 3.0): c.dome((16 + dx * sx, base - 0.4), 1.6 * sx, 1.0, 'mush_stem')
        out.append(c.render())
    return out


def m_wisp(P, frames=6, size=24):
    out = []
    for i in range(frames):
        f = fx.F(size, size); c = size / 2
        bob = math.sin(i / frames * 6.28)
        f.disc(c, c + 2 + bob, 6.4, 1.15, 0.5)
        for k in range(3):
            a = -math.pi / 2 + (k - 1) * 0.5 + 0.2 * math.sin(i * 1.3 + k * 2); L = 8 + 2 * ((i + k) % 3)
            f.line(c, c + 1 + bob, c + L * math.cos(a), c + 1 + bob + L * math.sin(a), 3.6, 0.4, 1.0, 0.35)
        f.noise(0.2, 1.5, ('wisp', P['fx'], i))
        im = np.array(f.render(P['fx']))
        dark = fx.hexc(fx.RAMPS[P['fx']][0])
        for dx in (-2, 2):
            x, y = int(c + dx), int(c + 2 + bob)
            im[y:y + 2, x:x + 1, :3] = dark; im[y:y + 2, x:x + 1, 3] = 255
        out.append(Image.fromarray(im, 'RGBA'))
    return out


def m_hornet(P, frames=4):
    body = P['body'] if P['el'] != 'honey' else 'honey'
    out = []
    for i in range(frames):
        c = Canvas(); y = 17 + (0, -1, 0, 1)[i % 4]
        for (wx, wy) in ((14, y - 5.5), (18, y - 5.0)):
            if i % 2 == 0: c.dome((wx, wy - 1.0), 2.2, 3.4, 'ice_blade')
            else: c.dome((wx + 2.0, wy + 1.5), 3.8, 1.8, 'ice_blade')
        c.dome((10.0, y + 1.0), 6.0, 4.4, body)
        for x in (7.0, 10.5): c.capsule((x, y - 2.8), (x - 0.6, y + 4.6), 0.9, 'cloth_black')
        c.capsule((4.4, y + 1.6), (1.6, y + 2.4), 0.7, P['e'], r1=0.2)
        c.dome((17.0, y), 3.6, 3.4, P['t'])
        c.dome((22.0, y + 0.5), 3.4, 3.2, body)
        c.dome((23.4, y - 0.4), 1.3, 1.3, P['e'])
        c.capsule((22.5, y - 2.5), (25.5, y - 6.0), 0.4, 'cloth_black')
        for lx in (15.5, 18.0): c.capsule((lx, y + 2.8), (lx - 1.0, y + 5.6), 0.45, 'cloth_black')
        out.append(c.render())
    return out


def m_bat(P, frames=4):
    wing = P['body2'] if P['body2'] not in ('snow', 'shell', 'mush_stem', 'marble', 'cloth_white') else P['t']
    out = []
    for i in range(frames):
        c = Canvas(); y = 16 + (0, -1, 0, 1)[i]
        up = (6, 2, -3, 2)[i]
        for s in (1, -1):
            c.poly([(16, y), (16 + s * 13, y - up - 2), (16 + s * 11, y - up + 3), (16 + s * 8, y + 1), (16 + s * 5, y + 4)], wing, bevel=0.9)
        c.dome((16, y + 1), 4.0, 4.4, P['m'])
        for s in (1, -1): c.poly([(16 + s * 1.2, y - 2.2), (16 + s * 2.8, y - 6.4), (16 + s * 3.6, y - 1.6)], P['m'], bevel=0.5)
        for x in (14.6, 17.4): c.dome((x, y + 0.4), 0.9, 0.9, P['e'])
        c.capsule((15.0, y + 3.6), (17.0, y + 3.6), 0.4, 'cloth_white')
        out.append(c.render())
    return out


def m_spider(P, frames=4):
    out = []
    for i in range(frames):
        c = Canvas(); cx, cy = 15.0, 22.0
        for k in range(4):
            for s in (1, -1):
                ph = ((k + (i if s > 0 else i + 2)) % 4) / 4 * 6.28
                kx = cx + s * (3.0 + k * 1.6); ky = cy - 5.5 + math.sin(ph) * 1.4
                fx_ = cx + s * (6.5 + k * 2.4) + math.cos(ph) * 1.0; fy = 29.0
                c.capsule((cx + s * k * 0.8, cy), (kx, ky), 0.55, P['t'])
                c.capsule((kx, ky), (fx_, fy), 0.5, P['t'])
        c.dome((cx - 3.5, cy - 1.0), 5.0, 4.4, P['m'])
        c.dome((cx + 3.5, cy), 3.2, 2.8, P['m'])
        for (x, y) in ((cx + 4.6, cy - 1.0), (cx + 5.8, cy + 0.2), (cx + 4.2, cy + 0.8)): c.dome((x, y), 0.6, 0.6, P['e'])
        c.capsule((cx - 6, cy - 2.6), (cx - 2, cy - 4.6), 0.5, P['e'])
        out.append(c.render())
    return out


def m_skull(P, frames=4):
    out = []
    for i in range(frames):
        f_glow = Canvas(); y = 15 + (0, -1, -1, 0)[i]
        c = Canvas()
        c.dome((16, y), 7.0, 6.6, 'bone_m')
        c.poly([(11.8, y + 3), (20.2, y + 3), (19.0, y + 8), (13.0, y + 8)], 'bone_m', bevel=1.0)
        for x in (13.2, 18.8):
            c.dome((x, y + 0.6), 2.0, 2.2, 'void'); c.dome((x, y + 0.8), 1.0 + 0.2 * (i % 2), 1.0 + 0.2 * (i % 2), P['e'])
        c.poly([(15.2, y + 3.4), (16.8, y + 3.4), (16.0, y + 5.0)], 'void', bevel=0.4)
        for x in (14.0, 16.0, 18.0): c.capsule((x, y + 5.8), (x, y + 7.4), 0.4, 'void')
        im = c.render()
        # flame trail behind
        f = fx.F(32, 32)
        for k in range(3):
            f.line(16 + (k - 1) * 4, y - 4, 16 + (k - 1) * 5 - 3, y - 11 - (i + k) % 3 * 1.5, 2.4, 0.4, 0.95, 0.3)
        base = f.render(P['fx'])
        base.alpha_composite(im)
        out.append(base)
    return out


def m_imp(P, frames=4):
    skin = P['body'] if P['el'] not in ('nature',) else 'leaf'
    out = []
    for i in range(frames):
        c = Canvas(); y = 16 + (0, -1, 0, 1)[i]; flap = (4, 0, -3, 0)[i]
        for s in (1, -1):
            c.poly([(16 + s * 2, y - 1), (16 + s * 10, y - 4 - flap), (16 + s * 9, y + 2 - flap * 0.4), (16 + s * 4, y + 3)], P['t'], bevel=0.8)
        c.dome((16, y + 4), 3.8, 4.4, skin)
        c.dome((16, y - 2.5), 4.2, 4.0, skin)
        for s in (1, -1): c.capsule((16 + s * 2.6, y - 5.4), (16 + s * 4.6, y - 9.0), 0.9, P['t'], r1=0.3)
        for x in (14.4, 17.6): c.dome((x, y - 2.4), 0.9, 0.8, P['e'])
        c.capsule((14.6, y - 0.2), (17.4, y - 0.2), 0.35, 'void')
        c.capsule((16, y + 8), (19.5 + flap * 0.3, y + 11), 0.45, P['t'], r1=0.25)
        out.append(c.render())
    return out


def m_eye(P, frames=4):
    out = []
    for i in range(frames):
        c = Canvas(); y = 16 + (0, -1, 0, 1)[i]
        for k in range(4):
            a = math.radians(150 + k * 20 + (i % 2) * 6)
            c.capsule((16 - 5 * math.cos(math.radians(30)), y + 2), (16 + 12 * math.cos(a), y + 6 + 7 * abs(math.sin(a + i))), 0.7, P['t'], r1=0.3)
        c.dome((16, y), 7.2, 7.0, 'cloth_white')
        c.dome((18.0, y + 0.4), 3.8, 3.8, P['e'])
        c.dome((18.6, y + 0.6), 1.7, 1.7, 'void')
        c.dome((14.0, y - 3.4), 1.4, 1.0, 'cloth_white', lum=0.5)
        out.append(c.render())
    return out


def m_sentry(P, frames=4):
    out = []
    for i in range(frames):
        c = Canvas()
        c.poly([(8, 29), (24, 29), (22, 24), (10, 24)], 'stone', bevel=1.4)
        c.poly([(11, 24), (21, 24), (20, 21), (12, 21)], P['t'], bevel=1.0)
        yy = 12 + (0, -1, -1, 0)[i]
        c.poly([(16, yy - 8), (20.5, yy), (16, yy + 7), (11.5, yy)], P['g'], bevel=2.6, ridge=True)
        for s in (1, -1):
            c.poly([(16 + s * 7.5, yy - 3), (16 + s * 9, yy), (16 + s * 7.5, yy + 3), (16 + s * 6, yy)], P['e'], bevel=0.6)
        out.append(c.render())
    return out


MINIONS = {'slime': (m_slime, 'hop'), 'sporeling': (m_sporeling, 'hop'), 'wisp': (m_wisp, 'float'), 'hornet': (m_hornet, 'fly'),
           'bat': (m_bat, 'dash'), 'spider': (m_spider, 'crawl'), 'skull': (m_skull, 'float'), 'imp': (m_imp, 'fly'),
           'eye': (m_eye, 'float'), 'sentry': (m_sentry, 'sentry')}


def whip_parts(P, kind):
    seg_mat = {'lash': 'leather' if P['el'] != 'bone' else 'bone_m', 'chain': P['t'],
               'thorn': 'vine' if P['el'] in ('nature', 'spore', 'honey', 'light') else P['m']}[kind]
    c = Canvas()
    c.capsule((6, 16), (16, 16), 1.6, P['w']); c.dome((5.5, 16), 2.0, 2.0, P['t']); c.capsule((15.5, 16), (17.5, 16), 2.1, P['t'])
    handle = crop(c.render())
    c = Canvas()
    if kind == 'chain':
        ellipse_arc(c, 16, 16, 2.6, 1.6, 0, 360, 0.6, seg_mat)
    else:
        c.capsule((13, 16), (19, 16), 1.3, seg_mat)
        if kind == 'thorn': c.capsule((16, 15), (17.5, 12.6), 0.6, P['t'], r1=0.2)
        else: c.dome((16, 16), 1.5, 1.5, P['m'])
    seg = crop(c.render())
    c = Canvas()
    c.capsule((12, 16), (17, 16), 1.0, seg_mat)
    c.poly([(16, 13.4), (21.5, 16), (16, 18.6)], P['e'] if kind != 'lash' else P['g'], bevel=0.8, ridge=True)
    tip = crop(c.render())
    return handle, seg, tip
