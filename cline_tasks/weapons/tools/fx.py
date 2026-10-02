"""Pixel-art attack effects. Every effect is a list of RGBA frames.
Shapes are drawn as soft intensity fields on a 4x supersampled grid, box-reduced,
then snapped to a 6-step element ramp, so frames are crisp pixel art."""
import math, hashlib
import numpy as np
from PIL import Image

SS = 4
RAMPS = {
    'fire':    ['#5a0e04', '#a82a08', '#e8541a', '#ff8a2a', '#ffc04a', '#fff0a0'],
    'frost':   ['#1c3a6e', '#2e6aaa', '#5aa4dc', '#9ad8f4', '#d4f2ff', '#ffffff'],
    'storm':   ['#1a2a6a', '#2a50b8', '#4a8ae8', '#8ac4ff', '#d4f0ff', '#ffffff'],
    'void':    ['#1a0830', '#3c1270', '#6a2ac0', '#a070ff', '#d8c0ff', '#fff4ff'],
    'nature':  ['#103a10', '#1e6a1e', '#3a9a2a', '#6ac83a', '#b0f070', '#f0ffd0'],
    'spore':   ['#2a1a40', '#4a3a6a', '#78a82a', '#b0e04a', '#e0ff9a', '#fbffe0'],
    'crystal': ['#0f2c48', '#1d5a84', '#2f8fbf', '#5fc4e8', '#a6ecff', '#f2fdff'],
    'honey':   ['#5a2a04', '#a05a08', '#e0901a', '#ffc03a', '#ffe48a', '#fff8d8'],
    'bone':    ['#3a3040', '#7a6c5a', '#a8987e', '#d2c4a6', '#f0e6cc', '#ffffff'],
    'smoke':   ['#1e1c26', '#34323e', '#4c4a58', '#6a6878', '#8c8a9a', '#b4b2c2'],
    'metal':   ['#22252f', '#3c4150', '#5e6577', '#868ea0', '#b4bccb', '#e6ecf5'],
}
THRESH = [0.10, 0.26, 0.44, 0.62, 0.80, 0.93]
ALPHA = [150, 215, 255, 255, 255, 255]


def hexc(h):
    h = h.lstrip('#'); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rng(*key):
    return np.random.default_rng(int(hashlib.md5('|'.join(map(str, key)).encode()).hexdigest()[:8], 16))


class F:
    """Intensity field of w x h pixels (supersampled)."""
    def __init__(self, w, h):
        self.w, self.h = w, h
        ys, xs = np.mgrid[0:h * SS, 0:w * SS]
        self.X = (xs + 0.5) / SS
        self.Y = (ys + 0.5) / SS
        self.v = np.zeros_like(self.X)

    def add(self, val):
        self.v = np.maximum(self.v, val)

    def disc(self, cx, cy, r, peak=1.0, soft=0.6):
        d = np.hypot(self.X - cx, self.Y - cy)
        self.add(peak * np.clip(1 - d / max(r, 1e-3), 0, 1) ** soft)

    def ellipse(self, cx, cy, rx, ry, peak=1.0, soft=0.6, ang=0.0):
        ca, sa = math.cos(ang), math.sin(ang)
        u = ((self.X - cx) * ca + (self.Y - cy) * sa) / max(rx, 1e-3)
        v = (-(self.X - cx) * sa + (self.Y - cy) * ca) / max(ry, 1e-3)
        d = np.sqrt(u * u + v * v)
        self.add(peak * np.clip(1 - d, 0, 1) ** soft)

    def line(self, x0, y0, x1, y1, r0, r1=None, peak0=1.0, peak1=None, soft=0.7):
        r1 = r0 if r1 is None else r1
        peak1 = peak0 if peak1 is None else peak1
        dx, dy = x1 - x0, y1 - y0
        L2 = dx * dx + dy * dy + 1e-9
        t = np.clip(((self.X - x0) * dx + (self.Y - y0) * dy) / L2, 0, 1)
        d = np.hypot(self.X - (x0 + t * dx), self.Y - (y0 + t * dy))
        r = r0 + (r1 - r0) * t
        pk = peak0 + (peak1 - peak0) * t
        self.add(pk * np.clip(1 - d / np.maximum(r, 1e-3), 0, 1) ** soft)

    def polyline(self, pts, r, peak=1.0, soft=0.7):
        for a, b in zip(pts, pts[1:]):
            self.line(a[0], a[1], b[0], b[1], r, peak0=peak, soft=soft)

    def ring(self, cx, cy, rad, width, peak=1.0, a0=-math.pi, a1=math.pi, sy=1.0):
        d = np.hypot(self.X - cx, (self.Y - cy) / sy)
        ang = np.arctan2((self.Y - cy) / sy, self.X - cx)
        inside = (ang >= a0) & (ang <= a1) if a1 - a0 < 2 * math.pi - 1e-6 else np.ones_like(ang, bool)
        val = peak * np.clip(1 - np.abs(d - rad) / max(width, 1e-3), 0, 1) ** 0.8
        self.add(np.where(inside, val, 0))

    def star(self, cx, cy, r, peak=1.0, n=4, rot=0.0, thin=0.22):
        for k in range(n):
            a = rot + k * math.pi / n * 2 / 2 * 2 / 2 * 2 if False else rot + k * 2 * math.pi / n
            self.line(cx, cy, cx + r * math.cos(a), cy + r * math.sin(a), r * thin, r * 0.04, peak, peak * 0.4)
        self.disc(cx, cy, r * 0.35, peak)

    def arc_band(self, cx, cy, r_in, r_out, a_tail, a_head, peak=1.0):
        """Crescent slash band from a_tail to a_head; brighter and thicker at the head."""
        d = np.hypot(self.X - cx, self.Y - cy)
        ang = np.arctan2(self.Y - cy, self.X - cx)
        span = a_head - a_tail
        # unwrap relative to the tail
        rel = (ang - a_tail) % (2 * math.pi)
        t = rel / span
        ok = (t >= 0) & (t <= 1)
        thick = r_in + (r_out - r_in) * (1 - (1 - t) ** 1.0 * 0.85)   # inner edge recedes toward head
        rin = r_out - (r_out - r_in) * np.clip(t, 0, 1) ** 0.7
        mid = (rin + r_out) / 2
        half = np.maximum((r_out - rin) / 2, 0.3)
        radial = np.clip(1 - np.abs(d - mid) / half, 0, 1) ** 0.6
        # brighter toward the outer edge
        outer = np.clip((d - rin) / np.maximum(r_out - rin, 0.3), 0, 1)
        val = peak * radial ** 0.6 * (0.40 + 0.75 * np.clip(t, 0, 1) ** 1.2) * (0.55 + 0.6 * outer)
        self.add(np.where(ok, val, 0))

    def noise(self, amount, scale, seed):
        r = rng('noise', seed)
        g = r.random((int(self.h / scale) + 3, int(self.w / scale) + 3))
        gi = np.clip((self.Y / scale).astype(int), 0, g.shape[0] - 2)
        gj = np.clip((self.X / scale).astype(int), 0, g.shape[1] - 2)
        n = g[gi, gj] - 0.5
        self.v = np.clip(self.v + amount * n * (self.v > 0.05), 0, 1.2)

    def render(self, ramp, alpha_scale=1.0):
        v = self.v.reshape(self.h, SS, self.w, SS).mean(axis=(1, 3))
        img = np.zeros((self.h, self.w, 4), np.uint8)
        cols = [hexc(c) for c in RAMPS[ramp]] if isinstance(ramp, str) else ramp
        for k, th in enumerate(THRESH):
            m = v >= th
            img[m, :3] = cols[k]
            img[m, 3] = int(ALPHA[k] * alpha_scale)
        return Image.fromarray(img, 'RGBA')


def particles(f, r, n, cx, cy, spread, t, size=1.2, up=0.0, life=1.0):
    """Burst particles flying out; t in 0..1."""
    for i in range(n):
        a = r.uniform(0, 2 * math.pi); sp = r.uniform(0.4, 1.0) * spread
        x = cx + math.cos(a) * sp * t
        y = cy + math.sin(a) * sp * t - up * t * t * spread * 0.3
        s = size * (1 - t / life) if t < life else 0
        if s > 0.2:
            f.disc(x, y, s + 0.6, 1.0 - 0.5 * t)


# ------------------------------------------------------------------ effects
def slash(el, frames=6, size=64, r_in=14, r_out=30, a_from=-165, a_to=-5, trail=110, extra=None):
    out = []
    cx = cy = size / 2
    r = rng('slash', el)
    sparks = [(r.uniform(-0.2, 1.0), r.uniform(0.6, 1.1), r.uniform(0, 6.28)) for _ in range(10)]
    for i in range(frames):
        f = F(size, size)
        p = (i + 1) / frames
        e = 1 - (1 - p) ** 2.2
        head = math.radians(a_from + (a_to - a_from) * e)
        tl = math.radians(trail) * (0.45 + 0.55 * min(1, p * 1.6)) * (1.0 if i < frames - 1 else 0.7)
        fade = 1.0 if i < frames - 2 else (0.85 if i == frames - 2 else 0.6)
        f.arc_band(cx, cy, r_in, r_out, head - tl, head, peak=fade)
        if extra == 'embers' or extra == 'shards' or extra == 'sparks':
            for (u, rr, ph) in sparks:
                a = head - tl * (1 - u)
                rad = r_out * rr + i * 1.5
                x, y = cx + rad * math.cos(a), cy + rad * math.sin(a)
                if extra == 'shards':
                    f.line(x, y, x + 2.5 * math.cos(a + 1.3), y + 2.5 * math.sin(a + 1.3), 1.0, 0.3, 0.9, 0.5)
                else:
                    f.disc(x, y - (i * 0.8 if extra == 'embers' else 0), 1.4 * fade, 0.95)
        if extra == 'void':
            # dark core crescent inside the band
            pass
        if el in ('fire',):
            f.noise(0.18, 2.0, (el, i))
        out.append(f.render(el))
        if extra == 'void':
            # cut a dark inner line
            im = np.array(out[-1])
            g = F(size, size)
            g.arc_band(cx, cy, r_in + 3, r_out - 4, head - tl * 0.85, head - 0.05, peak=1.0)
            gv = g.v.reshape(size, SS, size, SS).mean(axis=(1, 3)) > 0.5
            im[gv & (im[..., 3] > 0), :3] = hexc('#120420')
            out[-1] = Image.fromarray(im, 'RGBA')
    return out


def thrust(el, frames=5, w=64, h=24):
    out = []
    r = rng('thrust', el)
    for i in range(frames):
        f = F(w, h)
        p = (i + 1) / frames
        x1 = 8 + 50 * min(1, p * 1.5)
        x0 = 4 + 40 * max(0, p - 0.35)
        fade = 1.0 if p < 0.8 else 0.65
        f.line(x0, h / 2, x1, h / 2, 1.2, 3.2, 0.5 * fade, 1.0 * fade)
        f.ellipse(x1, h / 2, 5.5, 3.2, fade, 0.7)
        f.star(x1 + 2, h / 2, 6 + 3 * p, 0.9 * fade, n=4, rot=0.785)
        for k in range(5):
            xx = x0 + r.uniform(0, 1) * (x1 - x0)
            yy = h / 2 + r.uniform(-5, 5)
            f.line(xx, yy, xx - 6, yy, 0.8, 0.3, 0.8 * fade, 0.2)
        out.append(f.render(el))
    return out


def lightning_path(r, x0, y0, x1, y1, segs=7, jag=4.0):
    pts = [(x0, y0)]
    for k in range(1, segs):
        t = k / segs
        pts.append((x0 + (x1 - x0) * t + r.uniform(-jag, jag) * 0.4, y0 + (y1 - y0) * t + r.uniform(-jag, jag)))
    pts.append((x1, y1))
    return pts


def shockwave(el, frames=7, w=96, h=48):
    out = []
    for i in range(frames):
        r = rng('shock', el, i)
        f = F(w, h)
        p = (i + 1) / frames
        fade = 1.0 if p < 0.7 else 1.6 - p * 0.9
        rad = 6 + 40 * p ** 0.8
        f.ring(w / 2, h - 6, rad, 3.0 + 2 * (1 - p), fade, -math.pi, 0, sy=0.35)
        f.ellipse(w / 2, h - 5, rad * 0.9, 3.0, 0.6 * fade, 0.8)
        if i < frames - 2:
            for k in range(3):
                xb = w / 2 + r.uniform(-rad, rad)
                f.polyline(lightning_path(r, xb + r.uniform(-6, 6), 2, xb, h - 6, 6, 5), 1.3, 1.0)
        # debris
        for k in range(8):
            a = r.uniform(math.pi * 1.1, math.pi * 1.9)
            sp = r.uniform(10, 26)
            f.disc(w / 2 + math.cos(a) * sp * p * 1.4, h - 6 + math.sin(a) * sp * p * 1.1 + 18 * p * p, 1.2, 0.7 * fade)
        out.append(f.render(el))
    return out


def crescent(el, frames=4, size=32):
    out = []
    for i in range(frames):
        f = F(size, size)
        ph = i / frames
        f.arc_band(size / 2 - 6, size / 2, 6, 14, math.radians(-75), math.radians(75), 1.0)
        f.noise(0.25, 1.5, ('cres', i))
        im = f.render(el)
        out.append(im)
    # make them flicker: shift brightness
    res = []
    for i, im in enumerate(out):
        a = np.array(im)
        if i % 2:
            m = a[..., 3] > 0
            a[m, :3] = np.clip(a[m, :3].astype(int) + 18, 0, 255)
        res.append(Image.fromarray(a, 'RGBA'))
    return res


def burst(el, frames=6, size=24, rays=6, ring=True, parts=8, seed=''):
    out = []
    r = rng('burst', el, seed)
    angs = [r.uniform(0, 6.28) for _ in range(rays)]
    pr = rng('burstp', el, seed)
    pdirs = [(pr.uniform(0, 6.28), pr.uniform(0.5, 1.0)) for _ in range(parts)]
    c = size / 2
    for i in range(frames):
        f = F(size, size)
        p = (i + 1) / frames
        fade = 1.0 - max(0, p - 0.5) * 1.4
        if p < 0.6:
            f.disc(c, c, size * 0.28 * (1 - p) + 1, 1.15, 0.5)
        for a in angs:
            r0 = size * 0.12 + size * 0.3 * p
            r1 = r0 + size * 0.18 * (1 - p * 0.6)
            f.line(c + r0 * math.cos(a), c + r0 * math.sin(a), c + r1 * math.cos(a), c + r1 * math.sin(a), 2.0, 0.6, fade * 1.1, fade * 0.6)
        if ring:
            f.ring(c, c, size * 0.15 + size * 0.3 * p, 1.4, 0.75 * fade)
        for (a, s) in pdirs:
            rr = size * 0.45 * s * p ** 0.7
            if p < 0.95:
                f.disc(c + rr * math.cos(a), c + rr * math.sin(a), 1.4 * (1 - p * 0.6), 0.9 * fade)
        out.append(f.render(el))
    return out


def explosion(el, frames=8, size=48, seed=''):
    out = []
    r = rng('exp', el, seed)
    blobs = [(r.uniform(0, 6.28), r.uniform(0.2, 1.0), r.uniform(0.5, 1.0)) for _ in range(9)]
    c = size / 2
    for i in range(frames):
        f = F(size, size)
        p = (i + 1) / frames
        if p < 0.3:
            f.disc(c, c, size * 0.2 + size * 0.5 * p, 1.0, 0.4)
        for (a, d, s) in blobs:
            rr = size * 0.3 * d * p ** 0.5
            rad = size * 0.16 * s * (1.0 - 0.55 * p) + 1
            f.disc(c + rr * math.cos(a), c + rr * math.sin(a) - p * 4, rad, 1.05 - p * 0.75, 0.5)
        f.ring(c, c, size * 0.1 + size * 0.38 * p, 1.6 * (1 - p) + 0.4, 0.8 * (1 - p))
        f.noise(0.4, 2.0, ('exp', el, i))
        out.append(f.render(el))
    return out


def orb(el, frames=4, size=16, r=5.0, sparkle=True):
    out = []
    for i in range(frames):
        f = F(size, size)
        c = size / 2
        pulse = 1 + 0.15 * math.sin(i / frames * 6.28)
        f.disc(c, c, r * pulse + 1.5, 1.0, 0.45)
        if sparkle:
            a = i / frames * 6.28
            f.disc(c + (r + 1.5) * math.cos(a), c + (r + 1.5) * math.sin(a), 1.2, 0.9)
        f.noise(0.3, 1.5, ('orb', el, i))
        out.append(f.render(el))
    return out


def flame_orb(frames=4, size=16):
    out = []
    for i in range(frames):
        f = F(size, size)
        c = size / 2
        f.disc(c + 1, c, 4.6, 1.0, 0.5)
        # flame tongues trailing left (projectile flies right)
        for k in range(4):
            a = math.pi + (k - 1.5) * 0.35 + 0.15 * math.sin(i * 1.7 + k)
            L = 6 + 1.5 * ((i + k) % 3)
            f.line(c + 1, c, c + 1 + L * math.cos(a), c + L * math.sin(a), 3.2, 0.5, 0.9, 0.35)
        f.noise(0.35, 1.5, ('flame', i))
        out.append(f.render('fire'))
    return out


def cast(el, frames=5, size=24):
    out = []
    c = size / 2
    for i in range(frames):
        f = F(size, size)
        p = (i + 1) / frames
        fade = 1 - max(0, p - 0.4) * 1.3
        f.ring(c, c, 2 + 8 * p, 2.2, fade * 1.1)
        f.star(c, c, 5 + 6 * (1 - p), fade * 1.15, n=4, rot=p * 0.8, thin=0.3)
        f.disc(c, c, 3.5 * (1 - p) + 0.5, fade * 1.1, 0.5)
        out.append(f.render(el))
    return out


def lightning(el='storm', frames=4, w=96, h=24):
    out = []
    for i in range(frames):
        r = rng('bolt', i)
        f = F(w, h)
        pts = lightning_path(r, 2, h / 2, w - 4, h / 2 + r.uniform(-3, 3), 10, 8)
        f.polyline(pts, 2.0, 1.0, 0.5)
        # branches
        for k in range(2):
            j = r.integers(2, len(pts) - 3)
            x, y = pts[j]
            f.polyline(lightning_path(r, x, y, x + r.uniform(10, 18), y + r.choice([-1, 1]) * r.uniform(6, 9), 3, 3), 1.2, 0.8)
        f.disc(w - 4, pts[-1][1], 4.0, 1.0, 0.5)
        out.append(f.render(el))
    return out


def shard(el, frames=4, size=12):
    out = []
    for i in range(frames):
        f = F(size, size)
        a = i / frames * math.pi
        c = size / 2
        f.ellipse(c, c, 5.2, 2.6, 1.15, 0.35, ang=a)
        out.append(f.render(el))
    return out


def trail_puff(el, frames=6, size=12):
    out = []
    for i in range(frames):
        f = F(size, size)
        p = (i + 1) / frames
        f.disc(size / 2, size / 2 - p * 2, 2.2 + 3.0 * p, 0.95 - 0.7 * p, 0.6)
        f.noise(0.4, 1.5, ('puff', el, i))
        out.append(f.render(el))
    return out


def spore_cloud(frames=7, size=32):
    out = []
    r = rng('spore')
    dots = [(r.uniform(0, 6.28), r.uniform(0.3, 1.0)) for _ in range(14)]
    for i in range(frames):
        f = F(size, size)
        p = (i + 1) / frames
        c = size / 2
        for (a, s) in dots:
            rr = 12 * s * p ** 0.6
            f.disc(c + rr * math.cos(a), c + rr * math.sin(a) - 3 * p, 2.6 * (1.1 - p) + 0.5, 0.9 - 0.4 * p, 0.7)
        out.append(f.render('spore'))
    return out


def leaf_burst(frames=6, size=24):
    out = []
    r = rng('leaf')
    leaves = [(r.uniform(0, 6.28), r.uniform(0.5, 1.0), r.uniform(0, 3.14)) for _ in range(7)]
    c = size / 2
    for i in range(frames):
        f = F(size, size)
        p = (i + 1) / frames
        for (a, s, rot) in leaves:
            rr = 10 * s * p ** 0.6
            x, y = c + rr * math.cos(a), c + rr * math.sin(a) + 5 * p * p
            f.ellipse(x, y, 2.2, 1.0, 1.0 - 0.5 * p, 0.6, ang=rot + p * 3)
        out.append(f.render('nature'))
    return out


def snow_trail(frames=5, size=12):
    out = []
    for i in range(frames):
        f = F(size, size)
        p = (i + 1) / frames
        f.star(size / 2, size / 2, 4.5 * (1.1 - p * 0.6), 1.0 - 0.6 * p, n=6, rot=p, thin=0.16)
        out.append(f.render('frost'))
    return out


def save_sheet(frames, path):
    w, h = frames[0].size
    sh = Image.new('RGBA', (w * len(frames), h), (0, 0, 0, 0))
    for k, fr in enumerate(frames):
        sh.alpha_composite(fr, (k * w, 0))
    sh.save(path)
    return sh


# ---------------------------------------------------------------- additions for the full set
def sparkle(el, frames=5, size=12):
    out = []
    for i in range(frames):
        f = F(size, size); p = (i + 1) / frames
        f.star(size / 2, size / 2 - p, 4.5 * (1.1 - p * 0.6), 1.05 - 0.6 * p, n=4, rot=p, thin=0.2)
        out.append(f.render(el))
    return out


def beam(el, frames=4, w=96, h=16):
    out = []
    for i in range(frames):
        f = F(w, h)
        for x in range(0, w, 2):
            wob = math.sin(x * 0.35 + i * 1.7) * 1.2
            f.disc(x, h / 2 + wob, 3.2 + 0.8 * math.sin(x * 0.2 - i), 0.85, 0.6)
        f.line(0, h / 2, w, h / 2, 1.4, 1.4, 1.1, 1.1, soft=0.4)
        f.disc(w - 3, h / 2, 5.0, 1.1, 0.5)
        f.noise(0.25, 1.5, ('beam', el, i))
        out.append(f.render(el))
    return out


def nova(el, frames=6, size=128):
    out = []
    R = size / 2 - 6
    for i in range(frames):
        f = F(size, size); p = (i + 1) / frames
        f.ring(size / 2, size / 2, R, 3.2, 1.05)
        f.ring(size / 2, size / 2, R - 5, 1.4, 0.55)
        for k in range(16):
            a = k / 16 * 6.28 + p * 0.8
            f.star(size / 2 + R * math.cos(a), size / 2 + R * math.sin(a), 3.2, 1.0, n=4, rot=p, thin=0.3)
        out.append(f.render(el))
    return out


def comet(el, frames=4, size=20):
    out = []
    for i in range(frames):
        f = F(size, size); c = size / 2
        f.disc(c + 3, c, 4.8, 1.1, 0.5)
        for k in range(4):
            a = math.pi + (k - 1.5) * 0.32 + 0.15 * math.sin(i * 1.7 + k)
            L = 8 + 2 * ((i + k) % 3)
            f.line(c + 3, c, c + 3 + L * math.cos(a), c + L * math.sin(a), 3.4, 0.5, 0.95, 0.35)
        f.noise(0.3, 1.5, ('comet', el, i))
        out.append(f.render(el))
    return out


def drop(el, frames=3, w=8, h=16):
    out = []
    for i in range(frames):
        f = F(w, h)
        f.line(w / 2, 2, w / 2, h - 5, 0.6, 2.4, 0.5, 1.0, soft=0.6)
        f.disc(w / 2, h - 4, 2.8, 1.1, 0.5)
        out.append(f.render(el))
    return out


def pillar(el, frames=7, w=32, h=64):
    out = []
    r = rng('pillar', el)
    for i in range(frames):
        f = F(w, h); p = (i + 1) / frames
        top = h - 6 - (h - 10) * min(1, p * 2.2)
        fade = 1.0 if p < 0.7 else 1 - (p - 0.7) * 2.6
        width = 7 * (1 - abs(p - 0.45) * 0.8)
        f.line(w / 2, h - 4, w / 2, top, width, width * 0.5, fade * 1.05, fade * 0.7, soft=0.5)
        f.ellipse(w / 2, h - 4, 12 * min(1, p * 2), 3, fade, 0.6)
        for k in range(5):
            y = h - 4 - r.uniform(0, h - 10) * p
            f.disc(w / 2 + r.uniform(-9, 9), y, 1.3, fade)
        f.noise(0.3, 1.5, ('pil', el, i))
        out.append(f.render(el))
    return out


def cloud(el, frames=8, size=40):
    out = []
    r = rng('cloud', el)
    puffs = [(r.uniform(-12, 12), r.uniform(-6, 6), r.uniform(4, 8)) for _ in range(8)]
    for i in range(frames):
        f = F(size, size); p = (i + 1) / frames
        grow = min(1, p * 2.5); fade = 1 if p < 0.65 else 1 - (p - 0.65) * 2.6
        for (dx, dy, rr) in puffs:
            f.disc(size / 2 + dx * grow + math.sin(i + dx) * 1.2, size / 2 + dy * grow - p * 3, rr * (0.5 + 0.5 * grow), 0.75 * fade, 0.8)
        f.noise(0.3, 2, ('cl', el, i))
        out.append(f.render(el))
    return out


def wave(el, frames=4, size=32):
    out = []
    for i in range(frames):
        f = F(size, size)
        for k, rr in enumerate((8, 13)):
            f.ring(size / 2 - 10, size / 2, rr + (i % 2), 1.4, 1.0 - k * 0.15, -1.05, 1.05)
        out.append(f.render(el))
    return out


def ember_slash_extra(el):
    return {'fire': 'embers', 'frost': 'shards', 'storm': 'sparks', 'void': 'void', 'nature': 'sparks', 'spore': 'embers',
            'crystal': 'shards', 'honey': 'embers', 'soul': 'sparks', 'light': 'sparks', 'blood': 'embers', 'tide': 'shards'}.get(el, 'sparks')


def shockwave2(el, frames=7, w=96, h=48):
    if el == 'storm':
        return shockwave(el, frames, w, h)
    out = []
    for i in range(frames):
        r = rng('shock2', el, i)
        f = F(w, h); p = (i + 1) / frames
        fade = 1.0 if p < 0.7 else 1.6 - p * 0.9
        rad = 6 + 40 * p ** 0.8
        f.ring(w / 2, h - 6, rad, 3.0 + 2 * (1 - p), fade, -math.pi, 0, sy=0.35)
        f.ellipse(w / 2, h - 5, rad * 0.9, 3.0, 0.6 * fade, 0.8)
        for k in range(10):
            xb = w / 2 + r.uniform(-rad, rad)
            yb = h - 6 - r.uniform(0, 22) * p
            f.disc(xb, yb, 1.6 * (1.2 - p), 0.9 * fade)
        out.append(f.render(el))
    return out
