"""blockr — seamless block textures built from lit 3D shapes (same look as the
item icons). Every primitive is drawn with wrap-around, so a texture tiles in
both directions with no seam. Output: one S x S RGBA image per block.
"""
import math
import numpy as np
from PIL import Image

import os
import sys
# pixr.py and mats.py (the item tools) live in the same folder.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixr import MATS, Mat, value_noise   # noqa: E402  (shared materials & ramps)
import mats  # noqa: F401,E402

LIGHT = np.array([-0.55, -0.65, 0.53])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
HALF = LIGHT + np.array([0, 0, 1.0])
HALF = HALF / np.linalg.norm(HALF)


def hexc(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


class Tile:
    """A wrap-around canvas of S x S pixels supersampled SS times. Coordinates
    are in 0..32 'design units' whatever the output size, so one design renders
    cleanly at 16 or 32 px."""

    def __init__(self, S=32, SS=6, base=None, base_lum=None):
        self.S, self.SS = S, SS
        R = S * SS
        self.R = R
        ys, xs = np.mgrid[0:R, 0:R]
        self.X = (xs + 0.5) / R * 32.0
        self.Y = (ys + 0.5) / R * 32.0
        self.mat = np.full((R, R), '', dtype=object)
        self.nx = np.zeros((R, R))
        self.ny = np.zeros((R, R))
        self.nz = np.ones((R, R))
        self.lum = np.zeros((R, R))
        self.pid = np.zeros((R, R), dtype=int)
        self.alpha = np.ones((R, R))
        self._next = 1
        if base:
            self.mat[:] = base
            if base_lum is not None:
                self.lum[:] = base_lum

    # --- helpers -----------------------------------------------------------
    # wrap_y=False draws a shape that repeats left/right only (a grass cap
    # must not reappear at the bottom of the tile).
    wrap_y = True

    def _offsets(self):
        if not self.wrap_y:
            return ((0, 0), (-32, 0), (32, 0))
        return ((0, 0), (-32, 0), (32, 0), (0, -32), (0, 32), (-32, -32), (32, -32), (-32, 32), (32, 32))

    def _write(self, mask, mat, nx, ny, nz, lum=0.0, alpha=None):
        n = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-9
        self.mat[mask] = mat
        self.nx[mask] = (nx / n)[mask]
        self.ny[mask] = (ny / n)[mask]
        self.nz[mask] = (nz / n)[mask]
        self.lum[mask] = lum[mask] if np.ndim(lum) else lum
        if alpha is not None:
            self.alpha[mask] = alpha
        self.pid[mask] = self._next

    def done(self):
        self._next += 1

    # --- primitives (all wrap) ---------------------------------------------
    def noise_lum(self, amount, scale=8.0, seed=0):
        """Soft large patches of light/dark over everything drawn so far."""
        r = np.random.default_rng(seed)
        g = 4
        grid = r.random((g, g))
        u = self.X / 32.0 * g
        v = self.Y / 32.0 * g
        x0 = np.floor(u).astype(int)
        y0 = np.floor(v).astype(int)
        fx, fy = u - x0, v - y0
        fx = fx * fx * (3 - 2 * fx)
        fy = fy * fy * (3 - 2 * fy)
        a = grid[y0 % g, x0 % g]
        b = grid[y0 % g, (x0 + 1) % g]
        c = grid[(y0 + 1) % g, x0 % g]
        d = grid[(y0 + 1) % g, (x0 + 1) % g]
        val = a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy
        self.lum += (val - 0.5) * amount

    def dome(self, c, rx, ry, mat, flat=0.0, lum=0.0, alpha=None):
        for ox, oy in self._offsets():
            dx = (self.X - c[0] - ox) / rx
            dy = (self.Y - c[1] - oy) / ry
            d2 = dx * dx + dy * dy
            m = d2 <= 1
            if m.any():
                self._write(m, mat, dx, dy, np.sqrt(np.maximum(1 - d2, 0)) + flat, lum, alpha)
        self.done()

    def capsule(self, p0, p1, r0, mat, r1=None, flat=0.0, lum=0.0, alpha=None):
        r1 = r0 if r1 is None else r1
        for ox, oy in self._offsets():
            x0, y0 = p0[0] + ox, p0[1] + oy
            x1, y1 = p1[0] + ox, p1[1] + oy
            dx, dy = x1 - x0, y1 - y0
            L2 = dx * dx + dy * dy + 1e-9
            t = np.clip(((self.X - x0) * dx + (self.Y - y0) * dy) / L2, 0, 1)
            cx, cy = x0 + t * dx, y0 + t * dy
            r = r0 + (r1 - r0) * t
            qx, qy = self.X - cx, self.Y - cy
            d = np.sqrt(qx * qx + qy * qy)
            m = d <= r
            if m.any():
                k = np.clip(d / np.maximum(r, 1e-6), 0, 1)
                self._write(m, mat, qx / np.maximum(r, 1e-6), qy / np.maximum(r, 1e-6),
                            np.sqrt(np.maximum(1 - k * k, 0)) + flat, lum, alpha)
        self.done()

    def poly(self, pts, mat, bevel=1.5, lum=0.0, ridge=False, alpha=None, flat_n=1.0):
        pts = np.array(pts, dtype=float)
        for ox, oy in self._offsets():
            P = pts + np.array([ox, oy])
            if P[:, 0].max() < 0 or P[:, 0].min() > 32 or P[:, 1].max() < 0 or P[:, 1].min() > 32:
                continue
            inside = _inside(self.X, self.Y, P)
            if not inside.any():
                continue
            dist, gx, gy = _edge_dist(self.X, self.Y, P)
            k = np.clip(dist / bevel, 0, 1)
            slope = np.where(k < 1, 1.0, 0.0) if not ridge else (1 - k) + 0.25
            self._write(inside, mat, gx * slope * 1.1, gy * slope * 1.1,
                        np.ones_like(self.X) * (0.9 if ridge else flat_n), lum, alpha)
        self.done()

    def facet(self, pts, mat, normal, lum=0.0, alpha=None):
        pts = np.array(pts, dtype=float)
        for ox, oy in self._offsets():
            P = pts + np.array([ox, oy])
            inside = _inside(self.X, self.Y, P)
            if inside.any():
                self._write(inside, mat, np.full_like(self.X, normal[0]), np.full_like(self.X, normal[1]),
                            np.full_like(self.X, normal[2]), lum, alpha)
        self.done()

    def rect(self, x0, y0, x1, y1, mat, bevel=1.2, lum=0.0):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], mat, bevel=bevel, lum=lum)

    # --- render --------------------------------------------------------------
    def render(self, shadow=True, clean=True):
        S, SS, R = self.S, self.SS, self.R
        lit = np.zeros((R, R))
        for name in set(self.mat.ravel()):
            if name == '':
                continue
            m = MATS[name]
            sel = self.mat == name
            ndl = np.clip(self.nx * LIGHT[0] + self.ny * LIGHT[1] + self.nz * LIGHT[2], 0, 1)
            ndh = np.clip(self.nx * HALF[0] + self.ny * HALF[1] + self.nz * HALF[2], 0, 1)
            if m.emissive:
                # glow: mid-bright body, brightest where the surface faces out
                val = 0.2 + 0.55 * self.nz
            else:
                val = m.ambient + m.diffuse * ndl + m.spec * ndh ** m.shine
            if m.noise:
                val = val + m.noise * value_noise(self.X, self.Y, m.noise_scale, m.stretch, 0.0) * 1.2
            val = val + self.lum
            lit[sel] = val[sel]
        idx = np.full((S, S), -1, dtype=int)
        mats_ = np.full((S, S), '', dtype=object)
        pids = np.zeros((S, S), dtype=int)
        alpha = np.zeros((S, S))
        for j in range(S):
            for i in range(S):
                bm = self.mat[j * SS:(j + 1) * SS, i * SS:(i + 1) * SS]
                cov = bm != ''
                if cov.mean() < 0.5:
                    continue
                names, counts = np.unique(bm[cov], return_counts=True)
                name = names[np.argmax(counts)]
                sel = bm == name
                v = lit[j * SS:(j + 1) * SS, i * SS:(i + 1) * SS][sel].mean()
                ramp = MATS[name].ramp
                k = 1 + int(round(np.clip(v, 0, 1.2) / 1.2 * (len(ramp) - 2)))
                idx[j, i] = max(1, min(len(ramp) - 1, k))
                mats_[j, i] = name
                pids[j, i] = np.bincount(self.pid[j * SS:(j + 1) * SS, i * SS:(i + 1) * SS][sel]).argmax()
                alpha[j, i] = self.alpha[j * SS:(j + 1) * SS, i * SS:(i + 1) * SS][sel].mean()
        if shadow:
            # one darker step where a later-drawn part sits up-left of this pixel
            # (wraps, so the shadow is continuous across tile edges)
            sh = np.zeros((S, S), dtype=bool)
            for dj, di in ((-1, 0), (0, -1), (-1, -1)):
                nb = np.roll(np.roll(pids, -dj, axis=0), -di, axis=1)
                nbi = np.roll(np.roll(idx, -dj, axis=0), -di, axis=1)
                sh |= (nb > pids) & (nbi >= 0) & (idx >= 0)
            idx = np.where(sh, np.maximum(idx - 1, 0), idx)
        if clean:
            idx = _despeckle(idx, mats_)
        img = np.zeros((S, S, 4), dtype=np.uint8)
        for j in range(S):
            for i in range(S):
                if idx[j, i] < 0:
                    continue
                img[j, i, :3] = MATS[mats_[j, i]].ramp[idx[j, i]]
                img[j, i, 3] = int(255 * alpha[j, i])
        return Image.fromarray(img, 'RGBA')


def _despeckle(idx, mats_):
    """Replace single pixels whose tone differs from all 4 neighbours (same
    material) with the most common neighbour tone. Pixel-art cleanup."""
    S = idx.shape[0]
    out = idx.copy()
    for j in range(S):
        for i in range(S):
            if idx[j, i] < 0:
                continue
            nb = []
            for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                a, b = (j + dj) % S, (i + di) % S
                if mats_[a, b] == mats_[j, i]:
                    nb.append(idx[a, b])
            if len(nb) == 4 and idx[j, i] not in nb:
                vals, cnt = np.unique(nb, return_counts=True)
                if cnt.max() >= 3:
                    out[j, i] = vals[np.argmax(cnt)]
    return out


def _inside(X, Y, pts):
    inside = np.zeros_like(X, dtype=bool)
    n = len(pts)
    j = n - 1
    for i in range(n):
        xi, yi = pts[i]
        xj, yj = pts[j]
        cond = ((yi > Y) != (yj > Y)) & (X < (xj - xi) * (Y - yi) / (yj - yi + 1e-12) + xi)
        inside ^= cond
        j = i
    return inside


def _edge_dist(X, Y, pts):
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
        inv = 1.0 / np.maximum(d, 1e-6)
        gx = np.where(upd, -ox * inv, gx)
        gy = np.where(upd, -oy * inv, gy)
    return best, gx, gy


def tiled_preview(img, n=3):
    """n x n repeat of a tile, to check it is seamless."""
    S = img.width
    out = Image.new('RGBA', (S * n, S * n))
    for j in range(n):
        for i in range(n):
            out.alpha_composite(img, (i * S, j * S))
    return out
