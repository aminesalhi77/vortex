"""cs_raster — the index-map rasterizer behind charsmith (task 15b).

Draws lit 3D-ish primitives (tapered capsules, ellipsoids, polygons) on a
supersampled grid. Every sample stores a palette SLOT, a light value and a part
id. resolve() reduces the grid to final pixels, quantizes light into the slot's
shade bands and adds the outline, giving an index map exactly in the format of
15_character_creation.md §2.2: R = slot*8 + shade, A = 255 (0 = empty).

The same shading model as the Route B Blender script (light N.L quantized into
the slot's shade bands, 1 px outline), so placeholder and final art share a look.
"""
import math
import numpy as np

SS = 4
LIGHT = np.array([0.38, -0.72, 0.58])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
OUTLINE = (0, 0)      # slot 0 shade 0 = #1a1a2e

# shades per slot (character_palettes.json); armor 22-29 use 6, hair_back 6
SHADES = {0: 3, 1: 6, 2: 3, 3: 3, 4: 3, 5: 3, 6: 6, 7: 3, 8: 3, 9: 4, 10: 3, 11: 2, 12: 4, 13: 4,
          14: 6, 15: 4, 16: 5, 17: 5, 18: 4, 19: 3, 20: 5, 21: 3, 22: 6, 23: 6, 24: 6, 25: 6,
          26: 6, 27: 6, 28: 6, 29: 6, 30: 6, 31: 1}


class Raster:
    """A w x h pixel canvas, supersampled SS x SS."""

    def __init__(self, w, h, ss=SS):
        self.w, self.h, self.ss = w, h, ss
        H, W = h * ss, w * ss
        self.slot = np.full((H, W), -1, dtype=np.int16)
        self.light = np.zeros((H, W), dtype=np.float32)
        self.part = np.full((H, W), -1, dtype=np.int32)
        self.z = np.full((H, W), -1e9, dtype=np.float32)
        self.dark = np.zeros((H, W), dtype=np.int8)        # shade offset (back limbs -1)
        self.fixed = np.full((H, W), -1, dtype=np.int16)   # >=0: shade forced (detail pixels)
        self.lu = np.zeros((H, W), dtype=np.float32)        # primitive-local coords (skin patterns)
        self.lv = np.zeros((H, W), dtype=np.float32)
        self.seed = np.zeros((H, W), dtype=np.int16)
        ys, xs = np.mgrid[0:H, 0:W]
        self.X = ((xs + 0.5) / ss).astype(np.float32)
        self.Y = ((ys + 0.5) / ss).astype(np.float32)
        self._next = 0

    # ------------------------------------------------------------ writing
    def _write(self, mask, slot, light, z, dark=0, part=None, fixed=-1, lu=None, lv=None, seed=0):
        m = mask & (z >= self.z)
        if part is None:
            part = self._next
            self._next += 1
        if lu is not None:
            self.lu[m] = lu[m]
            self.lv[m] = lv[m]
        else:
            self.lu[m] = self.X[m]
            self.lv[m] = self.Y[m]
        self.seed[m] = seed if seed else part
        self.slot[m] = slot
        self.light[m] = light[m] if np.ndim(light) else light
        self.z[m] = z
        self.part[m] = part
        self.dark[m] = dark
        self.fixed[m] = fixed
        return part

    def bbox(self, x0, y0, x1, y1, pad=1.0):
        s = self.ss
        a = max(0, int((min(x0, x1) - pad) * s))
        b = min(self.w * s, int(math.ceil((max(x0, x1) + pad) * s)))
        c = max(0, int((min(y0, y1) - pad) * s))
        d = min(self.h * s, int(math.ceil((max(y0, y1) + pad) * s)))
        return c, d, a, b

    @staticmethod
    def shade_of(nx, ny, nz, ambient=0.10, diffuse=0.98, wrap=0.30):
        d = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
        d = np.clip((d + wrap) / (1 + wrap), 0, 1)
        return ambient + diffuse * d

    def capsule(self, p0, p1, r0, r1, slot, z=0.0, dark=0, part=None, flat=0.0, light_bias=0.0,
                fixed=-1, cap0=True, cap1=True, seed=0):
        """Tapered capsule from p0 (radius r0) to p1 (radius r1). Cylindrical normals."""
        (x0, y0), (x1, y1) = p0, p1
        rr = max(r0, r1)
        c, d, a, b = self.bbox(min(x0, x1) - rr, min(y0, y1) - rr, max(x0, x1) + rr, max(y0, y1) + rr)
        if c >= d or a >= b:
            return None
        X = self.X[c:d, a:b]
        Y = self.Y[c:d, a:b]
        dx, dy = x1 - x0, y1 - y0
        L2 = dx * dx + dy * dy
        if L2 < 1e-6:
            t = np.zeros_like(X)
        else:
            t = ((X - x0) * dx + (Y - y0) * dy) / L2
        tc = np.clip(t, 0, 1)
        if not cap0:
            tc = np.where(t < 0, -1, tc)
        if not cap1:
            tc = np.where(t > 1, 2, tc)
        px = x0 + tc * dx
        py = y0 + tc * dy
        r = r0 + (r1 - r0) * np.clip(tc, 0, 1)
        ex, ey = X - px, Y - py
        dist = np.sqrt(ex * ex + ey * ey)
        mask = (dist <= r) & (tc >= 0) & (tc <= 1)
        k = np.clip(dist / np.maximum(r, 1e-3), 0, 1)
        nx = np.where(dist > 1e-4, ex / np.maximum(dist, 1e-4), 0) * k
        ny = np.where(dist > 1e-4, ey / np.maximum(dist, 1e-4), 0) * k
        nz = np.sqrt(np.clip(1 - k * k, 0, 1))
        if flat:
            nz = nz * (1 - flat) + flat
        light = self.shade_of(nx, ny, nz) + light_bias
        full = np.zeros(self.slot.shape, dtype=bool)
        full[c:d, a:b] = mask
        lf = np.zeros(self.slot.shape, dtype=np.float32)
        lf[c:d, a:b] = light
        L = math.sqrt(L2) if L2 > 1e-6 else 1.0
        lu = np.zeros(self.slot.shape, dtype=np.float32)
        lv = np.zeros(self.slot.shape, dtype=np.float32)
        lu[c:d, a:b] = t * L
        lv[c:d, a:b] = ((X - x0) * (-dy) + (Y - y0) * dx) / L
        return self._write(full, slot, lf, z, dark, part, fixed, lu, lv, seed)

    def ellipse(self, cx, cy, rx, ry, slot, z=0.0, dark=0, part=None, angle=0.0, flat=0.0, light_bias=0.0,
                fixed=-1, clip=None, seed=0, local=None):
        rr = max(rx, ry)
        c, d, a, b = self.bbox(cx - rr, cy - rr, cx + rr, cy + rr)
        if c >= d or a >= b:
            return None
        X = self.X[c:d, a:b] - cx
        Y = self.Y[c:d, a:b] - cy
        ca, sa = math.cos(angle), math.sin(angle)
        u = (X * ca + Y * sa) / rx
        v = (-X * sa + Y * ca) / ry
        q = u * u + v * v
        mask = q <= 1.0
        if clip is not None:
            mask &= clip(self.X[c:d, a:b], self.Y[c:d, a:b])
        nz = np.sqrt(np.clip(1 - q, 0, 1))
        nx = (u * ca - v * sa)
        ny = (u * sa + v * ca)
        if flat:
            nz = nz * (1 - flat) + flat
        light = self.shade_of(nx, ny, nz) + light_bias
        full = np.zeros(self.slot.shape, dtype=bool)
        full[c:d, a:b] = mask
        lf = np.zeros(self.slot.shape, dtype=np.float32)
        lf[c:d, a:b] = light
        lu = np.zeros(self.slot.shape, dtype=np.float32)
        lv = np.zeros(self.slot.shape, dtype=np.float32)
        if local is not None:
            # local = (ox, oy, angle): shared frame for several ellipses of one body part
            ox, oy, la = local
            cl, sl_ = math.cos(-la), math.sin(-la)
            XX = self.X[c:d, a:b] - ox
            YY = self.Y[c:d, a:b] - oy
            lu[c:d, a:b] = XX * cl - YY * sl_
            lv[c:d, a:b] = XX * sl_ + YY * cl
        else:
            lu[c:d, a:b] = X * ca + Y * sa
            lv[c:d, a:b] = -X * sa + Y * ca
        return self._write(full, slot, lf, z, dark, part, fixed, lu, lv, seed)

    def poly(self, pts, slot, z=0.0, dark=0, part=None, bevel=1.5, light_bias=0.0, fixed=-1, normal=None):
        """Filled polygon. Normals bevel toward the edges (bevel px) so it reads 3D."""
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        c, d, a, b = self.bbox(min(xs), min(ys), max(xs), max(ys))
        if c >= d or a >= b:
            return None
        X = self.X[c:d, a:b]
        Y = self.Y[c:d, a:b]
        inside = np.zeros(X.shape, dtype=bool)
        n = len(pts)
        j = n - 1
        for i in range(n):
            xi, yi = pts[i]
            xj, yj = pts[j]
            cond = ((yi > Y) != (yj > Y)) & (X < (xj - xi) * (Y - yi) / ((yj - yi) + 1e-9) + xi)
            inside ^= cond
            j = i
        # distance to the edge -> bevel normal
        dmin = np.full(X.shape, 1e9, dtype=np.float32)
        gx = np.zeros(X.shape, dtype=np.float32)
        gy = np.zeros(X.shape, dtype=np.float32)
        for i in range(n):
            ax, ay = pts[i]
            bx, by = pts[(i + 1) % n]
            ex, ey = bx - ax, by - ay
            l2 = ex * ex + ey * ey + 1e-9
            t = np.clip(((X - ax) * ex + (Y - ay) * ey) / l2, 0, 1)
            qx, qy = ax + t * ex, ay + t * ey
            ddx, ddy = X - qx, Y - qy
            dd = np.sqrt(ddx * ddx + ddy * ddy)
            better = dd < dmin
            dmin = np.where(better, dd, dmin)
            gx = np.where(better, -ddx / np.maximum(dd, 1e-4), gx)
            gy = np.where(better, -ddy / np.maximum(dd, 1e-4), gy)
        if normal is not None:
            nx = np.full(X.shape, normal[0], dtype=np.float32)
            ny = np.full(X.shape, normal[1], dtype=np.float32)
            nz = np.full(X.shape, normal[2], dtype=np.float32)
        else:
            k = np.clip(1 - dmin / max(bevel, 1e-3), 0, 1) * 0.85
            nx, ny = gx * k, gy * k
            nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
        light = self.shade_of(nx, ny, nz) + light_bias
        full = np.zeros(self.slot.shape, dtype=bool)
        full[c:d, a:b] = inside
        lf = np.zeros(self.slot.shape, dtype=np.float32)
        lf[c:d, a:b] = light
        return self._write(full, slot, lf, z, dark, part, fixed)

    def coverage_mask(self, draw):
        """Pixel mask of what draw(raster) would cover (used for seams between layers)."""
        tmp = Raster(self.w, self.h, self.ss)
        draw(tmp)
        s = self.ss
        f = (tmp.slot >= 0).reshape(self.h, s, self.w, s).mean(axis=(1, 3))
        return f >= 0.45

    def recolor(self, mask_fn, slot, shade_map=None, only_slot=None, part_filter=None):
        """Re-slot existing samples (patterns, straps, trims). mask_fn(X, Y) -> bool."""
        m = mask_fn(self.X, self.Y) & (self.slot >= 0)
        if only_slot is not None:
            m &= self.slot == only_slot
        if part_filter is not None:
            m &= np.isin(self.part, list(part_filter))
        self.slot[m] = slot
        return m

    def erase(self, mask_fn):
        m = mask_fn(self.X, self.Y)
        self.slot[m] = -1
        self.z[m] = -1e9
        self.part[m] = -1

    # ------------------------------------------------------------ resolve
    def resolve(self, outline=True, inner_edges=True, coverage=0.45, levels=None, lit_curve=1.0, no_outline=None):
        """-> (slot[h,w] int, shade[h,w] int, part[h,w] int); slot -1 = empty."""
        s = self.ss
        h, w = self.h, self.w
        sl = self.slot.reshape(h, s, w, s).transpose(0, 2, 1, 3).reshape(h, w, s * s)
        li = self.light.reshape(h, s, w, s).transpose(0, 2, 1, 3).reshape(h, w, s * s)
        pa = self.part.reshape(h, s, w, s).transpose(0, 2, 1, 3).reshape(h, w, s * s)
        dk = self.dark.reshape(h, s, w, s).transpose(0, 2, 1, 3).reshape(h, w, s * s)
        fx = self.fixed.reshape(h, s, w, s).transpose(0, 2, 1, 3).reshape(h, w, s * s)
        filled = (sl >= 0)
        cov = filled.mean(axis=2)
        key = np.where(filled, pa.astype(np.int64) * 64 + sl, -1)
        same = (key[..., :, None] == key[..., None, :]) & filled[..., None, :]
        cnt = same.sum(-1)
        cnt = np.where(filled, cnt, -1)
        rep = cnt.argmax(-1)                                   # representative sample
        rk = np.take_along_axis(key, rep[..., None], -1)[..., 0]
        sel = key == rk[..., None]
        slot = np.where(rk >= 0, rk % 64, -1).astype(np.int16)
        part = np.where(rk >= 0, rk // 64, -1).astype(np.int32)
        nsel = np.maximum(sel.sum(-1), 1)
        lv = np.where(sel, li, 0).sum(-1) / nsel
        dkm = np.round(np.where(sel, dk, 0).sum(-1) / nsel).astype(np.int16)
        fxs = np.where(sel & (fx >= 0), fx, -1)
        fixed_any = (fxs >= 0).any(-1)
        fixed_val = fxs.max(-1)
        nshade = np.vectorize(lambda q: SHADES.get(int(q), 6))(np.maximum(slot, 0)).astype(np.int16)
        lv = np.clip(lv, 0, 0.999) ** lit_curve
        shade = (lv * nshade).astype(np.int16) + dkm
        shade = np.where(fixed_any, fixed_val, shade)
        shade = np.clip(shade, 0, nshade - 1)
        lus = self.lu.reshape(h, s, w, s).transpose(0, 2, 1, 3).reshape(h, w, s * s)
        lvs = self.lv.reshape(h, s, w, s).transpose(0, 2, 1, 3).reshape(h, w, s * s)
        sds = self.seed.reshape(h, s, w, s).transpose(0, 2, 1, 3).reshape(h, w, s * s)
        self.out_lu = np.where(sel, lus, 0).sum(-1) / nsel
        self.out_lv = np.where(sel, lvs, 0).sum(-1) / nsel
        self.out_seed = np.take_along_axis(sds, rep[..., None], -1)[..., 0]
        keep = (cov >= coverage) & (slot >= 0)
        out_slot = np.where(keep, slot, -1).astype(np.int16)
        out_shade = np.where(keep, shade, 0).astype(np.int16)
        out_part = np.where(keep, part, -1).astype(np.int32)
        if inner_edges:
            # one-step shadow where a part meets a part drawn before it
            for (dy, dx) in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                nb_part = np.roll(np.roll(out_part, dy, 0), dx, 1)
                nb_slot = np.roll(np.roll(out_slot, dy, 0), dx, 1)
                edge = (out_slot > 0) & (nb_slot >= 0) & (nb_part >= 0) & (nb_part < out_part) & (nb_part != out_part)
                out_shade[edge] = np.maximum(out_shade[edge] - 1, 0)
        if outline:
            filled2 = out_slot >= 0
            pad = np.pad(filled2, 1)
            border = filled2 & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
            if no_outline is not None:
                border &= ~no_outline
            out_slot[border] = OUTLINE[0]
            out_shade[border] = OUTLINE[1]
        return out_slot, out_shade, out_part


def to_index(slot, shade):
    """-> uint8 RGBA array: R = slot*8 + shade, A = 255 where filled."""
    h, w = slot.shape
    img = np.zeros((h, w, 4), dtype=np.uint8)
    f = slot >= 0
    img[..., 0][f] = (slot[f] * 8 + shade[f]).astype(np.uint8)
    img[..., 3][f] = 255
    return img


def from_index(img):
    """uint8 RGBA index map -> (slot, shade) with -1 where empty."""
    a = img[..., 3] > 0
    r = img[..., 0].astype(np.int16)
    slot = np.where(a, r // 8, -1)
    shade = np.where(a, r % 8, 0)
    return slot, shade


def stamp(dst, src, ox, oy):
    """Overwrite dst (RGBA index map) with the opaque pixels of src at (ox, oy)."""
    h, w = src.shape[:2]
    H, W = dst.shape[:2]
    x0, y0 = max(0, ox), max(0, oy)
    x1, y1 = min(W, ox + w), min(H, oy + h)
    if x0 >= x1 or y0 >= y1:
        return
    s = src[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
    m = s[..., 3] > 0
    d = dst[y0:y1, x0:x1]
    d[m] = s[m]
