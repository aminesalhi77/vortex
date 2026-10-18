#!/usr/bin/env python3
"""Vortex SB pack: turn an AI-generated (or upscaled / screenshotted) pixel-art
sprite sheet into clean, game-ready pixel sprites.

What it does, automatically:
  1. finds the sheet's real pixel grid (period + offset), even when every "pixel"
     is 5.12 screen pixels and slightly blurred;
  2. resamples one colour per art pixel (median of the block centre);
  3. removes the flat / gradient background and the text labels;
  4. finds every sprite (connected parts, small pieces like sparks stay with the
     sprite they sit next to) and groups them into rows (= animations);
  5. reduces all frames to ONE shared palette (default 32 colours), so the frames
     match each other;
  6. pastes every frame into a fixed cell (default 64 x 64), feet on the bottom
     row, centred on the body, and writes a sheet per animation + a preview.

Usage:
  python sbclean.py clean SHEET.png --out DIR [--rows idle,run,jump,attack] [--cell 64] [--colors 40]
  python sbclean.py materials DIR [--no-hair] [--feature] [--apply]   colours -> recolourable index maps
  python sbclean.py anchors DIR                                       head anchor + stand-in weapon grip/angle
  python sbclean.py parts DIR --kind hair --names a,b,c --out PARTS    cut hairstyles / beards / headwear
  python sbclean.py recolor DIR --anim idle --set hair=#3b6fd8         preview a colour choice
  python sbclean.py install SET_ID DIR1 DIR2 ... [--split land=land:2+crouch:1]   into the game
  python sbclean.py install-parts hair human_male PARTS --materials DIR            hair / beard / headwear
Outputs DIR/<row>.png (one row of cells, 2 px gutters), DIR/palette.png,
DIR/frames.json (frame boxes, feet line, the hand anchor guess) and DIR/preview_x4.png.
"""
import argparse
import json
import os
import sys
from collections import deque

import numpy as np
from PIL import Image


def fit_grid(img, lo=3.0, hi=12.0):
    """Best (period, ox, oy): gradient energy concentrated on the grid lines."""
    a = img.astype(float)
    gx = np.abs(np.diff(a, axis=1)).sum(2)
    gy = np.abs(np.diff(a, axis=0)).sum(2)
    colx = gx.mean(0)
    rowy = gy.mean(1)
    best = None
    for p in np.arange(lo, hi, 0.01):
        for ox in np.arange(0.0, p, 0.25):
            xs = np.arange(colx.size)
            on = np.abs(((xs + 1 - ox) / p) - np.round((xs + 1 - ox) / p)) * p < 0.6
            s = colx[on].mean() / (colx.mean() + 1e-6) if on.any() else 0
            if best is None or s > best[0]:
                best = (s, p, ox)
    p = best[1]
    besty = None
    for oy in np.arange(0.0, p, 0.25):
        ys = np.arange(rowy.size)
        on = np.abs(((ys + 1 - oy) / p) - np.round((ys + 1 - oy) / p)) * p < 0.6
        s = rowy[on].mean() / (rowy.mean() + 1e-6) if on.any() else 0
        if besty is None or s > besty[0]:
            besty = (s, oy)
    return p, best[2], besty[1]


def resample(img, p, ox, oy):
    h, w, _ = img.shape
    nx, ny = int((w - ox) / p), int((h - oy) / p)
    out = np.zeros((ny, nx, 3), np.uint8)
    r = max(1, int(p * 0.3))
    for j in range(ny):
        cy = int(oy + (j + 0.5) * p)
        for i in range(nx):
            cx = int(ox + (i + 0.5) * p)
            blk = img[max(0, cy - r):cy + r + 1, max(0, cx - r):cx + r + 1].reshape(-1, 3)
            out[j, i] = np.median(blk, 0)
    return out


def background_mask(small, sat_max=0.16, val_min=0.62):
    a = small.astype(float) / 255.0
    mx, mn = a.max(2), a.min(2)
    sat = (mx - mn) / (mx + 1e-6)
    corner = np.median(np.concatenate([a[:3, :3].reshape(-1, 3), a[-3:, -3:].reshape(-1, 3)]), 0)
    near = np.abs(a - corner).sum(2) < 0.18
    return ((sat < sat_max) & (mx > val_min)) | near


def components(mask):
    H, W = mask.shape
    lab = np.zeros((H, W), int)
    comps = []
    n = 0
    for y in range(H):
        for x in range(W):
            if mask[y, x] and not lab[y, x]:
                n += 1
                q = deque([(y, x)])
                lab[y, x] = n
                pts = []
                while q:
                    cy, cx = q.popleft()
                    pts.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            yy, xx = cy + dy, cx + dx
                            if 0 <= yy < H and 0 <= xx < W and mask[yy, xx] and not lab[yy, xx]:
                                lab[yy, xx] = n
                                q.append((yy, xx))
                ys = [p[0] for p in pts]
                xs = [p[1] for p in pts]
                comps.append({"id": n, "n": len(pts), "box": [min(xs), min(ys), max(xs), max(ys)]})
    return lab, comps


def clean_main(argv=None):
    ap = argparse.ArgumentParser(prog="sbclean.py clean", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sheet")
    ap.add_argument("--out", required=True)
    ap.add_argument("--rows", default="", help="names of the sprite rows, top to bottom (idle,run,jump,attack)")
    ap.add_argument("--cell", type=int, default=0, help="cell size (default: fits the tallest sprite x 1.5, multiple of 16)")
    ap.add_argument("--colors", type=int, default=40)
    ap.add_argument("--min-size", type=int, default=150, help="pixels: smaller parts are effects or label letters")
    ap.add_argument("--outline-lum", type=float, default=28.0, help="pixels darker than this become the one outline colour")
    a = ap.parse_args(argv)
    os.makedirs(a.out, exist_ok=True)
    img = np.array(Image.open(a.sheet).convert("RGB"))
    p, ox, oy = fit_grid(img)
    small = resample(img, p, ox, oy)
    bg = background_mask(small)
    lab, comps = components(~bg)
    big = [c for c in comps if c["n"] >= a.min_size]
    small_parts = [c for c in comps if c["n"] < a.min_size]
    # rows: cluster big parts by vertical centre
    big.sort(key=lambda c: (c["box"][1] + c["box"][3]) / 2)
    rows = []
    for c in big:
        cy = (c["box"][1] + c["box"][3]) / 2
        if rows and abs(cy - rows[-1]["cy"]) < 12:
            rows[-1]["items"].append(c)
            rows[-1]["cy"] = np.mean([(i["box"][1] + i["box"][3]) / 2 for i in rows[-1]["items"]])
        else:
            rows.append({"cy": cy, "items": [c]})
    names = [s for s in a.rows.split(",") if s] or ["row%d" % i for i in range(len(rows))]
    # attach small parts (sparks, scarf tips) to the nearest big part in the same row band
    owner = {}
    for s in small_parts:
        sx, sy = (s["box"][0] + s["box"][2]) / 2, (s["box"][1] + s["box"][3]) / 2
        best, bd = None, 1e9
        for c in big:
            bx0, by0, bx1, by1 = c["box"]
            if sy < by0 or sy > by1:
                continue          # above or below the sprite: a label, not part of it
            dx = max(bx0 - sx, 0, sx - bx1)
            d = dx
            if d < bd:
                best, bd = c, d
        if best is not None and bd <= 6:
            owner[s["id"]] = best["id"]
    groups = {c["id"]: [c["id"]] for c in big}
    for s, o in owner.items():
        groups[o].append(s)
    # outline snap: every near-black becomes ONE outline colour, so the palette
    # spends its colours on materials instead of 10 slightly different blacks
    lum = small.astype(float) @ np.array([0.299, 0.587, 0.114])
    dark = lum < a.outline_lum
    if dark.any():
        small[dark] = np.median(small[dark], 0).astype(np.uint8)
    # shared palette from every sprite pixel
    allpix = np.concatenate([small[np.isin(lab, groups[c["id"]])] for c in big])
    strip = Image.fromarray(allpix.reshape(1, -1, 3))
    pimg = strip.quantize(colors=a.colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = np.array(pimg.getpalette()[: a.colors * 3]).reshape(-1, 3)
    tallest = max(c["box"][3] - c["box"][1] + 1 for c in big)
    C, G = (a.cell or int(np.ceil(tallest * 1.5 / 16.0) * 16)), 2
    meta = {"source": os.path.basename(a.sheet), "grid": {"period": round(p, 3), "ox": round(ox, 3), "oy": round(oy, 3)},
            "cell": C, "gutter": G, "anims": {}}
    preview_rows = []
    for ri, row in enumerate(rows):
        name = names[ri] if ri < len(names) else "row%d" % ri
        items = sorted(row["items"], key=lambda c: c["box"][0])
        sheet = Image.new("RGBA", (len(items) * (C + 2 * G), C + 2 * G), (0, 0, 0, 0))
        frames = []
        for fi, c in enumerate(items):
            m = np.isin(lab, groups[c["id"]])
            ys, xs = np.nonzero(m)
            feet = ys.max()
            body = lab == c["id"]
            bys, bxs = np.nonzero(body)
            cx = int(round(np.median(bxs)))
            cell = np.zeros((C, C, 4), np.uint8)
            q = small[ys, xs].astype(int)
            idx = ((q[:, None, :] - pal[None, :, :]) ** 2).sum(-1).argmin(1)
            for (y, x), k in zip(zip(ys, xs), idx):
                Y, X = y - feet + C - 1, x - cx + C // 2
                if 0 <= Y < C and 0 <= X < C:
                    cell[Y, X, :3] = pal[k]
                    cell[Y, X, 3] = 255
            sheet.paste(Image.fromarray(cell, "RGBA"), (fi * (C + 2 * G) + G, G))
            frames.append({"box": [int(v) for v in c["box"]], "height": int(feet - ys.min() + 1)})
        sheet.save(os.path.join(a.out, name + ".png"))
        meta["anims"][name] = {"frames": len(items), "list": frames}
        preview_rows.append(sheet)
    W = max(r.width for r in preview_rows)
    prev = Image.new("RGBA", (W, sum(r.height for r in preview_rows)), (205, 210, 220, 255))
    y = 0
    for r in preview_rows:
        prev.alpha_composite(r, (0, y))
        y += r.height
    prev.resize((prev.width * 4, prev.height * 4), Image.NEAREST).save(os.path.join(a.out, "preview_x4.png"))
    pal_img = Image.new("RGB", (len(pal), 1))
    for i, c in enumerate(pal):
        pal_img.putpixel((i, 0), tuple(int(v) for v in c))
    pal_img.resize((len(pal) * 16, 16), Image.NEAREST).save(os.path.join(a.out, "palette.png"))
    with open(os.path.join(a.out, "frames.json"), "w") as f:
        json.dump(meta, f, indent=1)
    print("grid %.2f px per art pixel; %d rows: %s" % (p, len(rows), ", ".join(
        "%s(%d)" % (k, v["frames"]) for k, v in meta["anims"].items())))




# =====================================================================
#  materials: colours -> palette slots + shades (recolourable index maps)
# =====================================================================
# Every colour of the cleaned frames is put in a MATERIAL (one shading ramp:
# all the shades of the shirt, all the shades of the skin ...). Two colours
# belong to the same material when they touch a lot (shading bands sit next to
# each other), have a similar hue, and appear in the same body regions. Each
# material is then given a palette slot of data/character_palettes.json (skin,
# hair, cloth_main ...) and its colours, darkest to lightest, become shades.
# The result is an index map (R = slot*8 + shade), the same format the game's
# character_layer shader recolours, plus the sheet's own "native" palette rows.

SLOTS = {"outline": 0, "skin": 1, "lips": 5, "hair": 6, "iris": 10, "sclera": 11, "hand": 12, "cloth_main": 14,
         "cloth_trim": 15, "cloth_bottom": 16, "leather": 17, "metal": 18, "ink": 19, "feature": 20, "glow": 21}
SLOT_SHADES = 6


def read_cells(folder, names, cell=None, gutter=2):
    meta_p = os.path.join(folder, "frames.json")
    meta = json.load(open(meta_p)) if os.path.exists(meta_p) else {}
    C = cell or meta.get("cell", 64)
    G = meta.get("gutter", gutter)
    out = {}
    for n in names:
        p = os.path.join(folder, n + ".png")
        if not os.path.exists(p):
            continue
        im = np.array(Image.open(p).convert("RGBA"))
        k = im.shape[1] // (C + 2 * G)
        out[n] = [im[G:G + C, i * (C + 2 * G) + G:i * (C + 2 * G) + G + C] for i in range(k)]
    return out, C, G


def _lab(c):
    r, g, b = [v / 255.0 for v in c]
    f = lambda u: ((u + 0.055) / 1.055) ** 2.4 if u > 0.04045 else u / 12.92
    r, g, b = f(r), f(g), f(b)
    X = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505
    Y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    Z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089
    h = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    return np.array([116 * h(Y) - 16, 500 * (h(X) - h(Y)), 200 * (h(Y) - h(Z))])


def _hex(c):
    return "#%02x%02x%02x" % tuple(int(v) for v in c)


def analyse(frames):
    cnt, adj, reg = {}, {}, {}
    for f in frames:
        a = f[..., 3] > 0
        if not a.any():
            continue
        H, W = a.shape
        ys = np.nonzero(a.any(1))[0]
        top, bot = ys.min(), ys.max()
        h = max(1, bot - top + 1)
        for y in range(H):
            for x in range(W):
                if not a[y, x]:
                    continue
                c = tuple(int(v) for v in f[y, x, :3])
                cnt[c] = cnt.get(c, 0) + 1
                t = (y - top) / h
                b = 0 if t < 0.3 else 1 if t < 0.58 else 2 if t < 0.86 else 3
                reg.setdefault(c, np.zeros(4))[b] += 1
                for dy, dx in ((0, 1), (1, 0)):
                    yy, xx = y + dy, x + dx
                    if yy < H and xx < W and a[yy, xx]:
                        d = tuple(int(v) for v in f[yy, xx, :3])
                        if d != c:
                            key = tuple(sorted((c, d)))
                            adj[key] = adj.get(key, 0) + 1
    for c in reg:
        reg[c] /= reg[c].sum()
    return cnt, adj, reg


def group_materials(cnt, adj, reg, outline_l=14.0):
    cols = list(cnt)
    L = {c: _lab(c) for c in cols}
    outline = [c for c in cols if L[c][0] < outline_l]
    rest = [c for c in cols if c not in outline]
    parent = {c: c for c in rest}

    def find(c):
        while parent[c] != c:
            c = parent[c]
        return c

    def greg(r):
        m = [c for c in rest if find(c) == r]
        v = sum(reg[c] * cnt[c] for c in m)
        return v / v.sum()

    pairs = []
    for (a, b), n in adj.items():
        if a in parent and b in parent:
            dh = np.linalg.norm(L[a][1:] - L[b][1:])
            pairs.append((n / np.sqrt(cnt[a] * cnt[b]) * np.exp(-dh / 25.0), a, b, dh))
    pairs.sort(reverse=True)
    for aff, a, b, dh in pairs:
        if aff < 0.1:
            break
        ra, rb = find(a), find(b)
        if ra == rb or dh > 45:
            continue
        if np.abs(greg(ra) - greg(rb)).sum() > 0.7:
            continue
        parent[rb] = ra
    groups = {}
    for c in rest:
        groups.setdefault(find(c), []).append(c)
    out = []
    for m in groups.values():
        m.sort(key=lambda c: L[c][0])
        v = sum(reg[c] * cnt[c] for c in m)
        out.append({"colors": m, "count": int(sum(cnt[c] for c in m)), "region": (v / v.sum()).round(3).tolist(),
                    "lab": np.mean([L[c] for c in m], 0).round(1).tolist()})
    out.sort(key=lambda g: -g["count"])
    return outline, out


def guess_slots(groups, has_hair=True, race_feature=False):
    """Heuristic first guess (always review materials.png; fix materials.json by hand)."""
    left = list(range(len(groups)))
    slot = {}

    def take(i, s):
        slot[i] = s
        left.remove(i)

    def skin_score(g):
        Lm, A, B = g["lab"]
        return -abs(Lm - 70) / 30 - abs(A - 18) / 20 - abs(B - 25) / 20
    if has_hair:
        cand = [i for i in left if groups[i]["region"][0] > 0.55]
        if cand:
            take(max(cand, key=lambda i: groups[i]["count"]), "hair")
    cand = [i for i in left if groups[i]["region"][3] < 0.5]
    if cand:
        take(max(cand, key=lambda i: skin_score(groups[i]) + 0.3 * (groups[i]["region"][0] + groups[i]["region"][1])), "skin")
    cand = [i for i in left if groups[i]["region"][2] > 0.5]
    if cand:
        take(max(cand, key=lambda i: groups[i]["count"]), "cloth_bottom")
    cand = [i for i in left if groups[i]["region"][3] > 0.15 or (groups[i]["lab"][0] < 40 and groups[i]["region"][2] + groups[i]["region"][3] > 0.4)]
    if cand:
        take(max(cand, key=lambda i: groups[i]["count"]), "leather")
    cand = [i for i in left if groups[i]["region"][1] > 0.45]
    if cand:
        take(max(cand, key=lambda i: groups[i]["count"]), "cloth_main")
    cand = [i for i in left if groups[i]["region"][1] > 0.3]
    if cand:
        take(max(cand, key=lambda i: groups[i]["count"]), "cloth_trim")
    for i in list(left):
        g = groups[i]
        Lm, A, B = g["lab"]
        chroma = (A * A + B * B) ** 0.5
        if race_feature and chroma > 30:
            take(i, "feature")
        elif chroma < 25 or (B > 25 and Lm > 60):
            take(i, "metal")
        elif g["lab"][0] < 40:
            take(i, "leather")
        else:
            take(i, "cloth_trim")
    return [slot[i] for i in range(len(groups))]


def shade_map(colors, n_out=SLOT_SHADES):
    """Colours of one material (darkest first) -> shade numbers 0..n_out-1."""
    n = len(colors)
    if n == 1:
        return {colors[0]: n_out // 2}
    return {c: int(round(i * (n_out - 1) / (n - 1))) for i, c in enumerate(colors)}


def native_rows(groups, slots, outline):
    """The sheet's own colours as 8-wide palette rows (shades it doesn't use are
    interpolated), so the default look reproduces the generated art exactly."""
    rows = {}
    for g, s in zip(groups, slots):
        sm = shade_map(g["colors"])
        row = [None] * SLOT_SHADES
        for c, k in sm.items():
            row[k] = c
        known = [i for i, c in enumerate(row) if c is not None]
        for i in range(SLOT_SHADES):
            if row[i] is None:
                lo = max([k for k in known if k < i], default=None)
                hi = min([k for k in known if k > i], default=None)
                if lo is None:
                    row[i] = row[hi]
                elif hi is None:
                    row[i] = row[lo]
                else:
                    t = (i - lo) / (hi - lo)
                    row[i] = tuple(int(round(row[lo][j] + (row[hi][j] - row[lo][j]) * t)) for j in range(3))
        if s in rows:          # two groups mapped to one slot: keep the bigger one's ramp
            continue
        rows[s] = [_hex(c) for c in row] + [_hex(row[-1])] * (8 - SLOT_SHADES)
    ol = outline[0] if outline else (20, 16, 24)
    rows["outline"] = [_hex(ol), "#ffffff", _hex(ol)] + [_hex(ol)] * 5
    return rows


def materials_main(argv=None):
    ap = argparse.ArgumentParser(prog="sbclean.py materials",
                                 description="Group colours into materials, write index maps + materials.json/png")
    ap.add_argument("folder", help="output folder of `sbclean.py clean`")
    ap.add_argument("--anims", default="")
    ap.add_argument("--no-hair", action="store_true", help="bald body sheets: do not look for a hair material")
    ap.add_argument("--feature", action="store_true", help="race has a coloured feature material (horns, crystals ...)")
    ap.add_argument("--apply", action="store_true", help="use the existing materials.json as is (after you edited it)")
    a = ap.parse_args(argv)
    meta = json.load(open(os.path.join(a.folder, "frames.json")))
    names = [n for n in (a.anims.split(",") if a.anims else meta["anims"].keys()) if n]
    cells, C, G = read_cells(a.folder, names)
    frames = [f for n in names for f in cells.get(n, [])]
    mpath = os.path.join(a.folder, "materials.json")
    if a.apply and os.path.exists(mpath):
        mat = json.load(open(mpath))
        groups = [{"colors": [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in g["colors"]]} for g in mat["groups"]]
        slots = [g["slot"] for g in mat["groups"]]
        outline = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in mat["outline"]]
    else:
        cnt, adj, reg = analyse(frames)
        outline, groups = group_materials(cnt, adj, reg)
        slots = guess_slots(groups, not a.no_hair, a.feature)
        mat = {"doc": "One entry per material. Fix 'slot' by hand if the guess is wrong (see materials.png), "
                      "then run: sbclean.py materials <folder> --apply. Slots: " + ", ".join(SLOTS),
               "outline": [_hex(c) for c in outline],
               "groups": [{"slot": s, "colors": [_hex(c) for c in g["colors"]], "pixels": g["count"],
                           "where": dict(zip(["head", "torso", "legs", "feet"], g["region"]))} for g, s in zip(groups, slots)]}
        json.dump(mat, open(mpath, "w"), indent=1)
    lut = {}
    for c in outline:
        lut[c] = (SLOTS["outline"], 0)
    for g, s in zip(groups, slots):
        for c, k in shade_map(g["colors"]).items():
            lut[c] = (SLOTS[s], k)
    os.makedirs(os.path.join(a.folder, "index"), exist_ok=True)
    unknown = 0
    for n in names:
        src = Image.open(os.path.join(a.folder, n + ".png")).convert("RGBA")
        arr = np.array(src)
        out = np.zeros_like(arr)
        for y, x in zip(*np.nonzero(arr[..., 3])):
            c = tuple(int(v) for v in arr[y, x, :3])
            if c not in lut:
                # nearest known colour (a colour edited in after `materials` ran)
                c = min(lut, key=lambda k: sum((k[i] - c[i]) ** 2 for i in range(3)))
                unknown += 1
            s, k = lut[c]
            out[y, x] = (s * 8 + k, 0, 0, 255)
        Image.fromarray(out, "RGBA").save(os.path.join(a.folder, "index", n + ".png"))
    rows = native_rows(groups, slots, outline)
    json.dump({"slots": {s: SLOTS[s] for s in rows}, "rows": rows}, open(os.path.join(a.folder, "native_palette.json"), "w"), indent=1)
    # review image: one row per material (swatches + where it is in a sample frame)
    sample = frames[0]
    rowsimg = []
    for g, s in zip(groups, slots):
        sw = Image.new("RGBA", (C * 3, C), (40, 44, 60, 255))
        for i, c in enumerate(g["colors"]):
            for y in range(8, 24):
                for x in range(8 + i * 12, 18 + i * 12):
                    if x < sw.width:
                        sw.putpixel((x, y), tuple(int(v) for v in c) + (255,))
        hl = np.array(Image.fromarray(sample, "RGBA").convert("LA").convert("RGBA"))
        hl[..., :3] = (hl[..., :3] * 0.35).astype(np.uint8)
        cs = set(g["colors"])
        for y, x in zip(*np.nonzero(sample[..., 3])):
            if tuple(int(v) for v in sample[y, x, :3]) in cs:
                hl[y, x] = sample[y, x]
        sw.alpha_composite(Image.fromarray(hl, "RGBA"), (C * 2, 0))
        from PIL import ImageDraw
        ImageDraw.Draw(sw).text((8, 34), s, fill=(255, 255, 255, 255))
        rowsimg.append(sw)
    rev = Image.new("RGBA", (C * 3, C * len(rowsimg)), (40, 44, 60, 255))
    for i, r in enumerate(rowsimg):
        rev.alpha_composite(r, (0, i * C))
    rev.resize((rev.width * 3, rev.height * 3), Image.NEAREST).save(os.path.join(a.folder, "materials.png"))
    print("materials: %d groups -> %s%s" % (len(groups), ", ".join(slots),
                                          (" (%d pixels snapped to the nearest colour)" % unknown) if unknown else ""))


# =====================================================================
#  recolour: preview any colour choice on the index maps (the creator does the same)
# =====================================================================

def ramp_from(hex_color, n=SLOT_SHADES, hue_shift=12.0):
    """The hue-shifted ramp of docs/skills/character-customization.md."""
    import colorsys
    r, g, b = [int(hex_color.lstrip("#")[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    out = []
    mid = (n - 1) / 2.0
    for i in range(n):
        k = (i - mid) / mid
        hh = h * 360.0
        target = 240.0 if k < 0 else 60.0
        d = ((target - hh + 180.0) % 360.0) - 180.0
        hh = (hh + max(-abs(d), min(abs(d), d)) * 0 + (d / max(abs(d), 1e-6)) * min(abs(d), abs(k) * hue_shift)) % 360.0
        ll = min(0.96, max(0.04, l + k * 0.2))
        ss = s * (1 - abs(k) * 0.15)
        rr, gg, bb = colorsys.hls_to_rgb(hh / 360.0, ll, ss)
        out.append("#%02x%02x%02x" % (int(rr * 255), int(gg * 255), int(bb * 255)))
    return out


def render(index_img, rows_by_slot):
    lut = {}
    for slot_name, row in rows_by_slot.items():
        s = SLOTS[slot_name]
        for k in range(8):
            h = row[min(k, len(row) - 1)].lstrip("#")
            lut[s * 8 + k] = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
    a = np.array(index_img.convert("RGBA"))
    out = np.zeros_like(a)
    for y, x in zip(*np.nonzero(a[..., 3])):
        out[y, x] = lut.get(int(a[y, x, 0]), (255, 0, 255, 255))
    return Image.fromarray(out, "RGBA")


def recolor_main(argv=None):
    ap = argparse.ArgumentParser(prog="sbclean.py recolor", description="Preview colour choices on the index maps")
    ap.add_argument("folder")
    ap.add_argument("--anim", default="idle")
    ap.add_argument("--set", action="append", default=[], help="slot=#rrggbb, repeatable (hair=#3b6fd8)")
    ap.add_argument("--out", default=None)
    a = ap.parse_args(argv)
    nat = json.load(open(os.path.join(a.folder, "native_palette.json")))["rows"]
    rows = dict(nat)
    for kv in a.set:
        k, v = kv.split("=")
        rows[k] = ramp_from(v)
    img = render(Image.open(os.path.join(a.folder, "index", a.anim + ".png")), rows)
    out = a.out or os.path.join(a.folder, "recolor_%s.png" % a.anim)
    img.save(out)
    print(out)


# =====================================================================
#  anchors: head anchor per frame + the magenta stand-in weapon (grip, angle)
# =====================================================================

def stick_mask(cell):
    a = cell[..., 3] > 0
    r, g, b = [cell[..., i].astype(int) for i in range(3)]
    return a & (r > 150) & (b > 120) & (g < 110) & (np.abs(r - b) < 110)


def head_anchor(cell, skin_colors):
    """(nose_x, chin_y): the front-most skin pixel of the head blob and its lowest
    row. Both stay visible under any hairstyle, beard aside, so hair / beards /
    helmets cut from another sheet land on the same face."""
    a = cell[..., 3] > 0
    if not a.any():
        return None
    ys = np.nonzero(a.any(1))[0]
    top, bot = ys.min(), ys.max()
    lim = top + int((bot - top) * 0.34)
    skin = np.zeros(a.shape, bool)
    sc = set(skin_colors)
    for y in range(top, lim + 1):
        for x in range(a.shape[1]):
            if a[y, x] and tuple(int(v) for v in cell[y, x, :3]) in sc:
                skin[y, x] = True
    if not skin.any():
        return None
    sy, sx = np.nonzero(skin)
    # the head blob = skin connected to the top-most skin pixel
    seed = (sy.min(), sx[sy == sy.min()][0])
    blob = np.zeros_like(skin)
    q = deque([seed])
    blob[seed] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < skin.shape[0] and 0 <= xx < skin.shape[1] and skin[yy, xx] and not blob[yy, xx]:
                blob[yy, xx] = True
                q.append((yy, xx))
    by, bx = np.nonzero(blob)
    return [int(bx.max()), int(by.max())]


def face_patch(cell):
    """Reference face patch of a frame: the lower part of the head box (the face,
    which hairstyles and helmets do not cover). Returns (patch RGBA, anchor x,y
    inside the frame) or None."""
    a = cell[..., 3] > 0
    if not a.any():
        return None
    ys = np.nonzero(a.any(1))[0]
    top, bot = ys.min(), ys.max()
    hh = int(round((bot - top + 1) * 0.30))
    y0, y1 = top + int(hh * 0.45), top + hh + 1
    xs = np.nonzero(a[y0:y1].any(0))[0]
    if xs.size == 0:
        return None
    x0, x1 = xs.min(), xs.max() + 1
    return cell[y0:y1, x0:x1].copy(), (int((x0 + x1) // 2), int(y1 - 1)), int(top)


def match_anchor(ref, cell, search=10):
    """Where the reference face sits in this frame: best SAD over opaque pixels."""
    patch, anc, rtop = ref
    ph, pw = patch.shape[:2]
    pm = patch[..., 3] > 0
    pc = patch[..., :3].astype(int)
    H, W = cell.shape[:2]
    best = None
    a = cell[..., 3] > 0
    ys = np.nonzero(a.any(1))[0]
    if ys.size == 0:
        return None
    # start from the same relative place: the top of the sprite
    y_guess = ys.min() + (anc[1] - rtop) - ph + 1
    for dy in range(-search, search + 1):
        for dx in range(-search, search + 1):
            y0 = y_guess + dy
            x0 = anc[0] - pw // 2 + dx
            if y0 < 0 or x0 < 0 or y0 + ph > H or x0 + pw > W:
                continue
            win = cell[y0:y0 + ph, x0:x0 + pw]
            wm = win[..., 3] > 0
            both = pm & wm
            if both.sum() < pm.sum() * 0.5:
                continue
            sad = np.abs(win[..., :3].astype(int) - pc)[both].sum() / both.sum() + 120.0 * (pm ^ wm).sum() / pm.sum()
            if best is None or sad < best[0]:
                best = (sad, x0 + pw // 2, y0 + ph - 1)
    return [int(best[1]), int(best[2])] if best else None


def stick_anchor(cell):
    m = stick_mask(cell)
    if m.sum() < 4:
        return None, m
    ys, xs = np.nonzero(m)
    pts = np.stack([xs, ys], 1).astype(float)
    c = pts.mean(0)
    u, s, vt = np.linalg.svd(pts - c)
    d = vt[0]
    t = (pts - c) @ d
    e0, e1 = c + d * t.min(), c + d * t.max()
    a = cell[..., 3] > 0
    body = a & ~m
    by, bx = np.nonzero(body)
    bc = np.array([bx.mean(), by.mean()]) if len(bx) else np.array([cell.shape[1] / 2, cell.shape[0] / 2])
    grip, tip = (e0, e1) if np.linalg.norm(e0 - bc) < np.linalg.norm(e1 - bc) else (e1, e0)
    ang = float(np.degrees(np.arctan2(tip[1] - grip[1], tip[0] - grip[0])))
    return {"grip": [int(round(grip[0])), int(round(grip[1]))], "angle": round(ang, 1),
            "length": round(float(np.linalg.norm(tip - grip)), 1)}, m


def erase_stick(cell, m):
    """Removes the stand-in: stick pixels over the body are filled from their body
    neighbours, the rest become empty; outline pixels left floating are removed."""
    out = cell.copy()
    a = out[..., 3] > 0
    H, W = m.shape
    todo = set(zip(*np.nonzero(m)))
    for y, x in todo:
        out[y, x, 3] = 0
    a = out[..., 3] > 0
    # fill holes that are surrounded by body on both sides (stick drawn across the body)
    for _ in range(3):
        for y, x in list(todo):
            if out[y, x, 3]:
                continue
            nb = [(y + dy, x + dx) for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0))
                  if 0 <= y + dy < H and 0 <= x + dx < W and out[y + dy, x + dx, 3] and (y + dy, x + dx) not in todo]
            if len(nb) >= 3 or (len(nb) == 2 and (nb[0][0] == nb[1][0] or nb[0][1] == nb[1][1])):
                cols = [tuple(out[p][:3]) for p in nb]
                out[y, x, :3] = max(set(cols), key=cols.count)
                out[y, x, 3] = 255
    lum = out[..., :3].astype(float) @ np.array([0.299, 0.587, 0.114])
    for y in range(H):
        for x in range(W):
            if out[y, x, 3] and lum[y, x] < 30:
                nb = [(y + dy, x + dx) for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0))
                      if 0 <= y + dy < H and 0 <= x + dx < W and out[y + dy, x + dx, 3] and lum[y + dy, x + dx] >= 30]
                near_stick = any((y + dy, x + dx) in todo for dy in (-1, 0, 1) for dx in (-1, 0, 1))
                if near_stick and not nb:
                    out[y, x, 3] = 0
    return out


def anchors_main(argv=None):
    ap = argparse.ArgumentParser(prog="sbclean.py anchors",
                                 description="Head anchor per frame; grip + angle of the magenta stand-in weapon (then erase it)")
    ap.add_argument("folder")
    ap.add_argument("--anims", default="")
    ap.add_argument("--keep-stick", action="store_true")
    ap.add_argument("--ref", default="", help="cleaned folder whose first frame is the reference face (default: this one)")
    a = ap.parse_args(argv)
    meta = json.load(open(os.path.join(a.folder, "frames.json")))
    names = [n for n in (a.anims.split(",") if a.anims else meta["anims"].keys()) if n]
    mat = json.load(open(os.path.join(a.folder, "materials.json")))
    skin = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for g in mat["groups"] if g["slot"] == "skin" for h in g["colors"]]
    cells, C, G = read_cells(a.folder, names)
    ref_cells = cells
    if a.ref:
        rmeta = json.load(open(os.path.join(a.ref, "frames.json")))
        ref_cells, _, _ = read_cells(a.ref, [list(rmeta["anims"].keys())[0]])
    first = list(ref_cells.values())[0][0]
    ref = face_patch(first)
    old_p = os.path.join(a.folder, "anchors.json")
    old = json.load(open(old_p)) if os.path.exists(old_p) else {}
    res = {"doc": "Per frame: head = [nose_x, chin_y] (hair, beards, helmets hang here); weapon = grip pixel, "
                  "angle (degrees, 0 = right, 90 = down) and stand-in length. 'manual': true entries are never overwritten.",
           "cell": C, "anims": {}}
    vis = []
    for n in names:
        lst = []
        strip = Image.new("RGBA", (len(cells[n]) * C, C), (40, 44, 60, 255))
        for i, cell in enumerate(cells[n]):
            prev = (old.get("anims", {}).get(n) or [{}] * (i + 1))
            prev = prev[i] if i < len(prev) else {}
            if prev.get("manual"):
                lst.append(prev)
                continue
            w, m = stick_anchor(cell)
            if w is not None and not a.keep_stick:
                cell[:] = erase_stick(cell, m)
            e = {"head": match_anchor(ref, cell) if ref else head_anchor(cell, skin)}
            if w is not None:
                e["weapon"] = w
            lst.append(e)
            im = Image.fromarray(cell, "RGBA")
            strip.alpha_composite(im, (i * C, 0))
            from PIL import ImageDraw
            d = ImageDraw.Draw(strip)
            if e["head"]:
                hx, hy = e["head"]
                d.rectangle([i * C + hx - 1, hy - 1, i * C + hx + 1, hy + 1], outline=(255, 255, 0, 255))
            if w:
                gx, gy = w["grip"]
                ex = gx + np.cos(np.radians(w["angle"])) * w["length"]
                ey = gy + np.sin(np.radians(w["angle"])) * w["length"]
                d.line([(i * C + gx, gy), (i * C + ex, ey)], fill=(255, 0, 255, 255))
                d.point((i * C + gx, gy), fill=(0, 255, 255, 255))
        res["anims"][n] = lst
        vis.append(strip)
        if not a.keep_stick:
            sheet = Image.open(os.path.join(a.folder, n + ".png")).convert("RGBA")
            for i, cell in enumerate(cells[n]):
                sheet.paste(Image.fromarray(cell, "RGBA"), (i * (C + 2 * G) + G, G))
            sheet.save(os.path.join(a.folder, n + ".png"))
    json.dump(res, open(old_p, "w"), indent=1)
    W = max(v.width for v in vis)
    out = Image.new("RGBA", (W, C * len(vis)), (40, 44, 60, 255))
    for i, v in enumerate(vis):
        out.alpha_composite(v, (0, i * C))
    out.resize((out.width * 4, out.height * 4), Image.NEAREST).save(os.path.join(a.folder, "anchors.png"))
    print("anchors: %s" % ", ".join("%s(%d)" % (n, len(v)) for n, v in res["anims"].items()))


# =====================================================================
#  parts: cut hairstyles / beards / headwear out of a parts sheet
# =====================================================================

def parts_main(argv=None):
    ap = argparse.ArgumentParser(prog="sbclean.py parts",
                                 description="Cut each cell of a cleaned hair / beard / headwear sheet into a part image aligned to the head anchor")
    ap.add_argument("folder", help="`clean` output of the parts sheet (one row)")
    ap.add_argument("--names", required=True, help="part ids, left to right (windswept,cropped,...)")
    ap.add_argument("--kind", choices=["hair", "beard", "headwear"], default="hair")
    ap.add_argument("--out", required=True, help="folder for <id>.png + parts.json")
    ap.add_argument("--size", type=int, default=64, help="part image size; the head anchor sits at its centre")
    ap.add_argument("--ref", default="", help="the body set's cleaned sheet-1 folder: its first frame's face is the anchor reference "
                                              "(use the same race/gender body, so the part lands on the same face point)")
    a = ap.parse_args(argv)
    meta = json.load(open(os.path.join(a.folder, "frames.json")))
    row = list(meta["anims"].keys())[0]
    cells, C, G = read_cells(a.folder, [row])
    mat = json.load(open(os.path.join(a.folder, "materials.json")))
    skin = {tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for g in mat["groups"] if g["slot"] == "skin" for h in g["colors"]}
    part_slot = {"hair": "hair", "beard": "hair", "headwear": None}[a.kind]
    keep = {tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for g in mat["groups"]
            if (part_slot is None and g["slot"] not in ("skin", "cloth_main", "cloth_trim", "cloth_bottom", "leather"))
            or g["slot"] == part_slot for h in g["colors"]}
    outline = {tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in mat["outline"]}
    names = a.names.split(",")
    os.makedirs(a.out, exist_ok=True)
    S = a.size
    info = {"kind": a.kind, "size": S, "anchor": [S // 2, S // 2], "parts": {}}
    ref = None
    if a.ref:
        rmeta = json.load(open(os.path.join(a.ref, "frames.json")))
        rc, _, _ = read_cells(a.ref, [list(rmeta["anims"].keys())[0]])
        ref = face_patch(list(rc.values())[0][0])
    for i, cell in enumerate(cells[row][:len(names)]):
        anc = match_anchor(ref, cell, search=18) if ref else head_anchor(cell, list(skin))
        if anc is None:
            print("skip %s: no face found" % names[i])
            continue
        H, W = cell.shape[:2]
        col = lambda y, x: tuple(int(v) for v in cell[y, x, :3])
        mask = np.zeros((H, W), bool)
        for y, x in zip(*np.nonzero(cell[..., 3])):
            if col(y, x) in keep:
                mask[y, x] = True
        # its outline: dark pixels touching the part and not touching skin
        ol = np.zeros_like(mask)
        for y, x in zip(*np.nonzero(cell[..., 3])):
            if col(y, x) in outline:
                nbp = [(y + dy, x + dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if 0 <= y + dy < H and 0 <= x + dx < W]
                if any(mask[p] for p in nbp) and not any(cell[p][3] and col(*p) in skin for p in nbp if p != (y, x)):
                    ol[y, x] = True
        mask |= ol
        part = np.zeros((S, S, 4), np.uint8)
        for y, x in zip(*np.nonzero(mask)):
            Y, X = y - anc[1] + S // 2, x - anc[0] + S // 2
            if 0 <= Y < S and 0 <= X < S:
                part[Y, X] = cell[y, x]
        Image.fromarray(part, "RGBA").save(os.path.join(a.out, names[i] + ".png"))
        info["parts"][names[i]] = {"pixels": int(mask.sum())}
    json.dump(info, open(os.path.join(a.out, "parts.json"), "w"), indent=1)
    print("parts: %d %s cut into %s" % (len(info["parts"]), a.kind, a.out))


# =====================================================================
#  install: put a processed character set / parts into the game
# =====================================================================

ANIM_DEFAULTS = {
    # fps, loop. Locomotion fps are at the reference speed; the game scales them by speed.
    "idle": (6, True), "walk": (10, True), "run": (13, True), "jump": (10, False), "fall": (8, True),
    "land": (16, False), "crouch": (1, False), "crawl": (10, True), "swing": (14, False), "thrust": (14, False),
    "slam": (12, False), "aim": (1, False), "bow": (10, False), "cast": (12, False), "whip": (14, False),
    "throw": (14, False), "hurt": (10, False), "die": (8, False), "climb": (8, True), "swim": (8, True),
    "roll": (18, False), "attack": (12, False),
}
WORLD_HEIGHT = 48.0      # the player is 3 tiles tall in the world (hitbox 14 x 44)
ART_ROOT = "assets/sprites/character_hd"


def _split_rows(meta_anims, spec):
    """spec 'land=land:2+crouch:1' splits one cleaned row into several anims."""
    out = []
    rules = {}
    for item in [s for s in spec.split(",") if s]:
        row, parts = item.split("=")
        rules[row] = [(p.split(":")[0], int(p.split(":")[1])) for p in parts.split("+")]
    for row in meta_anims:
        if row in rules:
            k = 0
            for name, n in rules[row]:
                out.append((name, row, list(range(k, k + n))))
                k += n
        else:
            out.append((row, row, None))
    return out


def install_main(argv=None):
    ap = argparse.ArgumentParser(prog="sbclean.py install",
                                 description="Install processed sheets (index maps + anchors + palette) as one character set")
    ap.add_argument("set_id", help="<race>_<gender>_<outfit>, e.g. human_male_wanderer")
    ap.add_argument("folders", nargs="+", help="processed folders (clean -> materials -> anchors), one per sheet")
    ap.add_argument("--split", default="", help="row splits, e.g. land=land:2+crouch:1")
    ap.add_argument("--has-hair", action="store_true", help="the art has hair drawn in (placeholder sets): hide the hair layer")
    ap.add_argument("--root", default=".", help="game project root")
    a = ap.parse_args(argv)
    race, gender, outfit = (a.set_id.split("_", 2) + ["", ""])[:3]
    anims, cells_all, anchors_all, palette = {}, {}, {}, {}
    tallest = 1
    for f in a.folders:
        meta = json.load(open(os.path.join(f, "frames.json")))
        names = list(meta["anims"].keys())
        cells, C, G = read_cells(os.path.join(f, "index"), names, meta["cell"], meta["gutter"])
        anc = json.load(open(os.path.join(f, "anchors.json")))["anims"] if os.path.exists(os.path.join(f, "anchors.json")) else {}
        nat = json.load(open(os.path.join(f, "native_palette.json")))["rows"]
        for k, v in nat.items():
            palette.setdefault(k, v)
        for name, row, idx in _split_rows(names, a.split):
            fr = cells[row] if idx is None else [cells[row][i] for i in idx if i < len(cells[row])]
            an = anc.get(row, [{}] * len(cells[row]))
            an = an if idx is None else [an[i] for i in idx if i < len(an)]
            cells_all[name] = (fr, C)
            anchors_all[name] = an
            for c in fr:
                ys = np.nonzero(c[..., 3].any(1))[0]
                if ys.size:
                    tallest = max(tallest, C - ys.min())
    body_h = None
    if "idle" in cells_all:
        c0 = cells_all["idle"][0][0]
        ys = np.nonzero(c0[..., 3].any(1))[0]
        body_h = int(cells_all["idle"][1] - ys.min())
    body_h = body_h or tallest
    CC = int(max(max(C for _, C in cells_all.values()), np.ceil(tallest * 1.25 / 16.0) * 16))
    G = 2
    dst = os.path.join(a.root, ART_ROOT, "sets", a.set_id)
    os.makedirs(dst, exist_ok=True)
    for name, (fr, C) in cells_all.items():
        sheet = Image.new("RGBA", (len(fr) * (CC + 2 * G), CC + 2 * G), (0, 0, 0, 0))
        new_anchors = []
        dx, dy = (CC - C) // 2, CC - C
        for i, c in enumerate(fr):
            sheet.paste(Image.fromarray(c, "RGBA"), (i * (CC + 2 * G) + G + dx, G + dy))
            e = dict(anchors_all[name][i]) if i < len(anchors_all[name]) else {}
            if e.get("head"):
                e["head"] = [e["head"][0] + dx, e["head"][1] + dy]
            if e.get("weapon"):
                w = dict(e["weapon"])
                w["grip"] = [w["grip"][0] + dx, w["grip"][1] + dy]
                e["weapon"] = w
            new_anchors.append(e)
        sheet.save(os.path.join(dst, name + ".png"))
        fps, loop = ANIM_DEFAULTS.get(name, (10, False))
        anims[name] = {"frames": len(fr), "fps": fps, "loop": loop, "anchors": new_anchors}
    mpath = os.path.join(a.root, "data", "character_art.json")
    man = json.load(open(mpath)) if os.path.exists(mpath) else {
        "format": "vortex.character_art", "version": 4,
        "doc": "Written by cline_tasks/starbound_pack/tools/sbclean.py install. One SET per race x gender x outfit "
               "(full-body index-map frames, R = slot*8 + shade), plus PARTS (hair, beard, headwear) hung on the "
               "per-frame head anchor. origin = feet point = bottom-centre edge of a cell.",
        "art_root": "res://" + ART_ROOT + "/", "gutter": G, "world_height": WORLD_HEIGHT, "sets": {}, "parts": {},
        "fallback_set": a.set_id,
        "default_outfit": {"human": "wanderer", "dwarf": "miner", "elf": "robe", "orc": "tribal",
                           "demon": "smith", "alien": "voidsuit"}}
    man["sets"][a.set_id] = {"race": race, "gender": gender, "outfit": outfit, "cell": CC, "origin": [CC // 2, CC],
                             "art_height": body_h, "scale": round(WORLD_HEIGHT / float(body_h), 4),
                             "has_hair": bool(a.has_hair), "palette": palette, "anims": anims}
    with open(mpath, "w") as f:
        json.dump(man, f, indent=1)
    print("installed set %s: %s (cell %d, art %d px tall -> scale %.3f)" % (
        a.set_id, ", ".join("%s(%d)" % (k, v["frames"]) for k, v in anims.items()), CC, body_h, WORLD_HEIGHT / body_h))


def install_parts_main(argv=None):
    ap = argparse.ArgumentParser(prog="sbclean.py install-parts", description="Install cut parts (hair / beard / headwear)")
    ap.add_argument("kind", choices=["hair", "beard", "headwear"])
    ap.add_argument("group", help="hair: <race>_<gender>; beard: <race>; headwear: all")
    ap.add_argument("parts_folder", help="output of `sbclean.py parts`")
    ap.add_argument("--materials", required=True, help="the parts sheet's cleaned folder (for materials.json)")
    ap.add_argument("--root", default=".")
    a = ap.parse_args(argv)
    info = json.load(open(os.path.join(a.parts_folder, "parts.json")))
    mat = json.load(open(os.path.join(a.materials, "materials.json")))
    lut = {}
    for h in mat["outline"]:
        lut[h] = (SLOTS["outline"], 0)
    for g in mat["groups"]:
        cols = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in g["colors"]]
        for c, k in shade_map(cols).items():
            lut[_hex(c)] = (SLOTS.get(g["slot"], SLOTS["hair"]), k)
    dst = os.path.join(a.root, ART_ROOT, "parts", a.kind, a.group)
    os.makedirs(dst, exist_ok=True)
    for pid in info["parts"]:
        arr = np.array(Image.open(os.path.join(a.parts_folder, pid + ".png")).convert("RGBA"))
        out = np.zeros_like(arr)
        for y, x in zip(*np.nonzero(arr[..., 3])):
            h = _hex(arr[y, x, :3])
            s, k = lut.get(h, (SLOTS["hair"], 3))
            out[y, x] = (s * 8 + k, 0, 0, 255)
        Image.fromarray(out, "RGBA").save(os.path.join(dst, pid + ".png"))
    mpath = os.path.join(a.root, "data", "character_art.json")
    man = json.load(open(mpath))
    grp = man.setdefault("parts", {}).setdefault(a.kind, {}).get(a.group, {})
    if grp and (grp.get("size") != info["size"] or grp.get("anchor") != info["anchor"]):
        sys.exit("parts of one group must share size and anchor (group %s has size %s)" % (a.group, grp.get("size")))
    ids = sorted(set(grp.get("ids", [])) | set(info["parts"].keys()))     # several sheets add to one group
    man["parts"][a.kind][a.group] = {"size": info["size"], "anchor": info["anchor"], "ids": ids}
    with open(mpath, "w") as f:
        json.dump(man, f, indent=1)
    print("installed %d %s parts for %s" % (len(info["parts"]), a.kind, a.group))


COMMANDS = {"install": install_main, "install-parts": install_parts_main, "clean": clean_main, "materials": materials_main, "recolor": recolor_main,
            "anchors": anchors_main, "parts": parts_main}


def main():
    import sys
    if len(sys.argv) < 2 or sys.argv[1] not in COMMANDS:
        print(__doc__)
        print("commands: " + ", ".join(COMMANDS))
        sys.exit(2)
    COMMANDS[sys.argv[1]](sys.argv[2:])


if __name__ == "__main__":
    main()
