"""pixr — tiny pixel-art item renderer for Vortex.

Items are built from 3D-ish primitives (capsules, beveled polygons, domes,
flat facets) drawn on a supersampled canvas. Each primitive writes a material,
a surface normal and an id. The canvas is lit (diffuse + specular), reduced to
32x32, and every pixel is snapped to its material's colour ramp, so the result
is clean pixel art with a limited palette, not a blurry downscale. A dark
outline is added around the silhouette and a one-step shadow where a part
overlaps another.
"""
import math
import numpy as np
from PIL import Image

N = 32          # final sprite size
SS = 8          # supersampling factor
R = N * SS

LIGHT = np.array([-0.55, -0.65, 0.53])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
HALF = LIGHT + np.array([0, 0, 1.0])
HALF = HALF / np.linalg.norm(HALF)
OUTLINE = np.array([0x1a, 0x1a, 0x2e])


def hexc(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


# --------------------------------------------------------------- materials
class Mat:
    def __init__(self, ramp, spec=0.0, shine=24.0, ambient=0.22, diffuse=0.85,
                 noise=0.0, noise_scale=3.0, stretch=1.0, emissive=None, gamma=1.0):
        self.ramp = [hexc(c) for c in ramp]
        self.spec, self.shine, self.ambient, self.diffuse = spec, shine, ambient, diffuse
        self.noise, self.noise_scale, self.stretch = noise, noise_scale, stretch
        self.emissive, self.gamma = emissive, gamma


# Ramps run dark -> light with a hue shift (cool shadows, warm highlights).
MATS = {
    'wood':      Mat(['#2b1a12', '#4a2c18', '#6e4526', '#94602f', '#b8803f', '#d6a660'], noise=0.16, noise_scale=1.4, stretch=6),
    'darkwood':  Mat(['#1e1210', '#33201a', '#4f3122', '#6c442b', '#8a5a36'], noise=0.14, noise_scale=1.4, stretch=6),
    'leather':   Mat(['#24130f', '#3f2318', '#5e3522', '#7d4a2e', '#9a6340'], noise=0.08),
    'copper':    Mat(['#3b1d14', '#6b3420', '#9c5230', '#c97445', '#e9a06a', '#ffd2a8'], spec=0.9, shine=30),
    'tin':       Mat(['#2d3036', '#50545c', '#7a7f87', '#a4a9ae', '#cfd2d2', '#f4f4ee'], spec=0.8, shine=28),
    'iron':      Mat(['#22252f', '#3c4150', '#5e6577', '#868ea0', '#b4bccb', '#e6ecf5'], spec=0.95, shine=36),
    'silver':    Mat(['#2a2c3a', '#535868', '#8a90a2', '#bcc2d0', '#e4e8f0', '#ffffff'], spec=1.1, shine=48),
    'gold':      Mat(['#3d2508', '#6f4a12', '#a8741c', '#d6a42a', '#f4cf55', '#fff3b0'], spec=1.0, shine=34),
    'crystal':   Mat(['#0f2c48', '#1d5a84', '#2f8fbf', '#5fc4e8', '#a6ecff', '#f2fdff'], spec=1.2, shine=60, ambient=0.3),
    'obsidian':  Mat(['#0b0714', '#1a1230', '#2d2350', '#4b3d80', '#7c6cc0', '#c4b8ff'], spec=1.0, shine=60),
    'vortexium': Mat(['#160828', '#33125c', '#5a22a0', '#8b5cf6', '#c2a2ff', '#f2e8ff'], spec=1.1, shine=50, ambient=0.3),
    'ruby':      Mat(['#2e0612', '#5e0c22', '#9a1634', '#d42a48', '#ff6a7e', '#ffd0d8'], spec=1.3, shine=70),
    'emerald':   Mat(['#04241a', '#0a4a30', '#127a48', '#22b064', '#6ae89a', '#d4ffe2'], spec=1.3, shine=70),
    'glass':     Mat(['#3a5a6e', '#6a92a8', '#9cc4d6', '#c8e6f0', '#eef8fc', '#ffffff'], spec=1.4, shine=60, ambient=0.45, diffuse=0.55),
    'redliquid': Mat(['#3e0614', '#7a0e28', '#b8203c', '#e44458', '#ff8a96', '#ffe0e4'], spec=0.9, shine=50, ambient=0.3),
    'stone':     Mat(['#1f1f28', '#3a3a46', '#585864', '#7a7a86', '#9c9ca8', '#c4c4cc'], noise=0.18, noise_scale=1.0),
    'bone':      Mat(['#4a4038', '#7a6c5a', '#a8987e', '#d2c4a6', '#f0e6cc'], noise=0.06),
    'cloth_red': Mat(['#2e0a10', '#5a1420', '#8a2230', '#b83a44', '#dc6464'], noise=0.06),
    'fire':      Mat(['#7a1a08', '#c43a10', '#f07a1c', '#ffb43a', '#ffe27a', '#fffbe0'], emissive=True),
    'apple':     Mat(['#3a060c', '#6e0e18', '#a81e26', '#d8383a', '#f2705e', '#ffc8b0'], spec=0.6, shine=40),
    'leaf':      Mat(['#0e2a12', '#1c4a1e', '#2e6e2a', '#4a9a3a', '#78c458'], spec=0.2),
    'string':    Mat(['#6a6458', '#a8a090', '#e0d8c8', '#fffaf0'], ambient=0.5),
    'void':      Mat(['#05050a', '#0c0c16', '#161628']),
}


# --------------------------------------------------------------- noise
_rng = np.random.default_rng(7)
_NOISE = _rng.random((64, 64))


def value_noise(x, y, scale, stretch=1.0, angle=0.0):
    """Smooth value noise; coordinates in sprite units, stretched along angle."""
    ca, sa = np.cos(angle), np.sin(angle)
    u = (x * ca + y * sa) / (scale * stretch)
    v = (-x * sa + y * ca) / scale
    u0 = np.floor(u).astype(int)
    v0 = np.floor(v).astype(int)
    fu, fv = u - u0, v - v0
    fu = fu * fu * (3 - 2 * fu)
    fv = fv * fv * (3 - 2 * fv)
    def g(a, b):
        return _NOISE[a % 64, b % 64]
    return (g(u0, v0) * (1 - fu) * (1 - fv) + g(u0 + 1, v0) * fu * (1 - fv)
            + g(u0, v0 + 1) * (1 - fu) * fv + g(u0 + 1, v0 + 1) * fu * fv) - 0.5


# --------------------------------------------------------------- canvas
_ys, _xs = np.mgrid[0:R, 0:R]
X = (_xs + 0.5) / SS    # sprite-unit coordinates of every subsample
Y = (_ys + 0.5) / SS


class Canvas:
    def __init__(self):
        self.mat = np.full((R, R), '', dtype=object)
        self.nx = np.zeros((R, R))
        self.ny = np.zeros((R, R))
        self.nz = np.ones((R, R))
        self.lum_add = np.zeros((R, R))
        self.pid = np.full((R, R), -1, dtype=int)
        self.grain = np.zeros((R, R))        # grain angle per pixel
        self._next = 0

    def _write(self, mask, mat, nx, ny, nz, angle=0.0, lum=0.0):
        n = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-9
        self.mat[mask] = mat
        self.nx[mask] = (nx / n)[mask] if np.ndim(nx) else nx / n
        self.ny[mask] = (ny / n)[mask] if np.ndim(ny) else ny / n
        self.nz[mask] = (nz / n)[mask] if np.ndim(nz) else nz / n
        self.grain[mask] = angle
        if np.ndim(lum):
            self.lum_add[mask] = lum[mask]
        else:
            self.lum_add[mask] = lum
        self.pid[mask] = self._next
        self._next += 1

    # A rounded bar between two points (handles, blades' spines, strings).
    def capsule(self, p0, p1, r0, mat, r1=None, flat=0.0, lum=0.0):
        r1 = r0 if r1 is None else r1
        (x0, y0), (x1, y1) = p0, p1
        dx, dy = x1 - x0, y1 - y0
        L2 = dx * dx + dy * dy + 1e-9
        t = np.clip(((X - x0) * dx + (Y - y0) * dy) / L2, 0, 1)
        cx, cy = x0 + t * dx, y0 + t * dy
        r = r0 + (r1 - r0) * t
        ox, oy = X - cx, Y - cy
        d = np.sqrt(ox * ox + oy * oy)
        mask = d <= r
        k = np.clip(d / np.maximum(r, 1e-6), 0, 1)
        nz = np.sqrt(np.maximum(1 - k * k, 0)) + flat
        self._write(mask, mat, ox / np.maximum(r, 1e-6), oy / np.maximum(r, 1e-6), nz,
                    angle=math.atan2(dy, dx), lum=lum)

    # A curved bar: chain of capsules along a circular arc with tapering radius.
    def arc(self, center, radius, a0, a1, r0, rmid, r1, mat, steps=40):
        cx, cy = center
        for i in range(steps):
            ta, tb = i / steps, (i + 1) / steps
            aa = math.radians(a0 + (a1 - a0) * ta)
            ab = math.radians(a0 + (a1 - a0) * tb)
            def rad(t):
                return r0 + (rmid - r0) * (t * 2) if t < 0.5 else rmid + (r1 - rmid) * ((t - 0.5) * 2)
            self.capsule((cx + radius * math.cos(aa), cy + radius * math.sin(aa)),
                         (cx + radius * math.cos(ab), cy + radius * math.sin(ab)),
                         rad(ta), mat, rad(tb))
            self._next -= 1     # one id for the whole arc
        self._next += 1

    # Filled polygon with a bevel: flat top, sloped edges `bevel` units wide.
    def poly(self, pts, mat, bevel=1.2, ridge=False, lum=0.0, angle=0.0):
        pts = np.array(pts, dtype=float)
        inside = _inside(pts)
        dist, gx, gy = _edge_dist(pts)
        if ridge:
            # height rises all the way to the medial line: blades, gems
            k = np.clip(dist / bevel, 0, 1)
        else:
            k = np.clip(dist / bevel, 0, 1)
        slope = np.where(k < 1, 1.0, 0.0)
        nx = gx * slope * 1.1
        ny = gy * slope * 1.1
        nz = np.ones_like(X) * (0.9 if ridge else 1.0)
        self._write(inside, mat, nx, ny, nz, angle=angle, lum=lum)

    # Flat facet with an explicit normal (gems, cut stone).
    def facet(self, pts, mat, normal, lum=0.0):
        inside = _inside(np.array(pts, dtype=float))
        nx, ny, nz = normal
        self._write(inside, mat, nx, ny, nz, lum=lum)

    # Ellipse with a dome profile (bodies, fruit, nuggets, rivets).
    def dome(self, c, rx, ry, mat, flat=0.0, lum=0.0):
        ox, oy = (X - c[0]) / rx, (Y - c[1]) / ry
        d2 = ox * ox + oy * oy
        mask = d2 <= 1
        nz = np.sqrt(np.maximum(1 - d2, 0)) + flat
        self._write(mask, mat, ox, oy, nz, lum=lum)

    # Remove pixels (holes, string gaps) by clearing a shape.
    def cut_dome(self, c, rx, ry):
        ox, oy = (X - c[0]) / rx, (Y - c[1]) / ry
        mask = ox * ox + oy * oy <= 1
        self.mat[mask] = ''
        self.pid[mask] = -1

    # ---------------------------------------------------------- render
    def render(self, outline=True):
        mats = self.mat
        lit = np.zeros((R, R))
        for name in set(mats[mats != ''].ravel()):
            m = MATS[name]
            sel = mats == name
            ndl = np.clip(self.nx * LIGHT[0] + self.ny * LIGHT[1] + self.nz * LIGHT[2], 0, 1)
            ndh = np.clip(self.nx * HALF[0] + self.ny * HALF[1] + self.nz * HALF[2], 0, 1)
            if m.emissive:
                # fire: bright in the middle (nz high), darker at edges
                val = 0.25 + 0.75 * self.nz
            else:
                val = m.ambient + m.diffuse * ndl + m.spec * ndh ** m.shine
            if m.noise:
                val = val + m.noise * value_noise(X, Y, m.noise_scale, m.stretch, self.grain) * 2
            val = val + self.lum_add
            lit[sel] = val[sel]
        # reduce SSxSS -> 1
        img = np.zeros((N, N, 4), dtype=np.uint8)
        idx = np.full((N, N), -1, dtype=int)
        mat_out = np.full((N, N), '', dtype=object)
        pid_out = np.full((N, N), -1, dtype=int)
        for j in range(N):
            for i in range(N):
                bm = mats[j * SS:(j + 1) * SS, i * SS:(i + 1) * SS]
                covered = bm != ''
                if covered.mean() < 0.45:
                    continue
                names, counts = np.unique(bm[covered], return_counts=True)
                name = names[np.argmax(counts)]
                sel = bm == name
                v = lit[j * SS:(j + 1) * SS, i * SS:(i + 1) * SS][sel].mean()
                ramp = MATS[name].ramp
                # Index 0 is reserved for overlap shadows, so lit surfaces use
                # 1..top and a shadowed face stays readable against the outline.
                k = 1 + int(round(np.clip(v, 0, 1.2) / 1.2 * (len(ramp) - 2)))
                k = max(1, min(len(ramp) - 1, k))
                idx[j, i] = k
                mat_out[j, i] = name
                pids = self.pid[j * SS:(j + 1) * SS, i * SS:(i + 1) * SS][sel]
                pid_out[j, i] = np.bincount(pids).argmax()
        # one-step shadow under parts drawn later (they overlap this pixel's part)
        shadow = np.zeros((N, N), dtype=bool)
        for j in range(N):
            for i in range(N):
                if idx[j, i] < 0:
                    continue
                for dj, di in ((-1, 0), (0, -1), (-1, -1)):
                    a, b = j + dj, i + di
                    if 0 <= a < N and 0 <= b < N and idx[a, b] >= 0 and pid_out[a, b] > pid_out[j, i]:
                        shadow[j, i] = True
        for j in range(N):
            for i in range(N):
                if idx[j, i] < 0:
                    continue
                k = max(0, idx[j, i] - (1 if shadow[j, i] else 0))
                c = MATS[mat_out[j, i]].ramp[k]
                img[j, i, :3] = c
                img[j, i, 3] = 255
        if outline:
            out = img.copy()
            for j in range(N):
                for i in range(N):
                    if img[j, i, 3]:
                        continue
                    for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        a, b = j + dj, i + di
                        if 0 <= a < N and 0 <= b < N and img[a, b, 3]:
                            dark = MATS[mat_out[a, b]].ramp[0]
                            out[j, i, :3] = (dark * 0.45 + OUTLINE * 0.55).astype(np.uint8)
                            out[j, i, 3] = 255
                            break
            img = out
        return Image.fromarray(img, 'RGBA')


def _inside(pts):
    x, y = X, Y
    inside = np.zeros_like(X, dtype=bool)
    n = len(pts)
    j = n - 1
    for i in range(n):
        xi, yi = pts[i]
        xj, yj = pts[j]
        cond = ((yi > y) != (yj > y)) & (x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi)
        inside ^= cond
        j = i
    return inside


def _edge_dist(pts):
    """Distance to the nearest edge and the outward direction of that edge."""
    best = np.full_like(X, 1e9)
    gx = np.zeros_like(X)
    gy = np.zeros_like(X)
    n = len(pts)
    for i in range(n):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % n]
        dx, dy = x1 - x0, y1 - y0
        L2 = dx * dx + dy * dy + 1e-12
        t = np.clip(((X - x0) * dx + (Y - y0) * dy) / L2, 0, 1)
        cx, cy = x0 + t * dx, y0 + t * dy
        ox, oy = X - cx, Y - cy
        d = np.sqrt(ox * ox + oy * oy)
        upd = d < best
        best = np.where(upd, d, best)
        # outward = from the inside point toward the edge
        inv = 1.0 / np.maximum(d, 1e-6)
        gx = np.where(upd, -ox * inv, gx)
        gy = np.where(upd, -oy * inv, gy)
    return best, gx, gy


def sheet(images, cols=6, scale=5, bg=(20, 20, 42, 255), pad=10):
    cell = N * scale + pad * 2
    rows = (len(images) + cols - 1) // cols
    out = Image.new('RGBA', (cols * cell, rows * cell), bg)
    for k, im in enumerate(images):
        big = im.resize((N * scale, N * scale), Image.NEAREST)
        out.alpha_composite(big, ((k % cols) * cell + pad, (k // cols) * cell + pad))
    return out
