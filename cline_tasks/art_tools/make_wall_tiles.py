#!/usr/bin/env python3
"""
Vortex - wall tile generator (task 44c).

A wall must read as the SAME MATERIAL as the block in front of it, and as a
DIFFERENT SURFACE. Those pull in opposite directions, so each is carried by a
different half of this script:

  SAME MATERIAL   The wall's colours are sampled out of the block's own art.
                  Nothing is invented: a fungal wall is built from the greens
                  that are actually in fungal_rock, a crystal wall from
                  crystal_rock's blues. Change the block art, regenerate, and
                  the wall follows it.

  DIFFERENT       The wall's SHAPES are synthesised, never copied. An earlier
  SURFACE         version of this script processed the block image - blur,
                  darken, desaturate - and the result was the block's exact
                  silhouette showing through behind itself, cobble for cobble.
                  That reads as a rendering fault, not as a backdrop. So the
                  pattern here is generated from scratch: finer grain than the
                  foreground cobbles, no hard outlines, no lit caps, and
                  seamless across tile borders.

The contrast between the two scales is what does the work. Foreground blocks
are chunky 4-6px cobbles with 1px outlines; walls are a 2-4px mottle with none.
Side by side they are obviously the same rock, and obviously not the same
surface.

Deterministic: all noise comes from a fixed integer hash, so the same inputs
always give byte-identical output. No RNG, no system entropy, no timestamps.

Usage:
    python3 make_wall_tiles.py --src <vortex_tiles_dir> --out <vortex_tiles_dir>
    python3 make_wall_tiles.py ... --preview preview.png
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image

TILE = 16

# wall name -> source block art the palette is sampled from
WALLS = {
    "dirt_wall":       "dirt",
    "stone_wall":      "stone",
    "dark_stone_wall": "dark_stone",
    "crystal_wall":    "crystal_rock",
    "fungal_wall":     "fungal_rock",
    "ash_wall":        "ash_stone",
    "void_wall":       "voidstone",
}

# --- palette sampling (the "same material" half) ---
# Luminance percentiles of the block's rock pixels that become the wall's tone
# ramp, darkest to lightest. Four tones: enough to read as rock, few enough to
# stay flat. The top one stops well short of 100 so the block's specular
# highlights never make it into the wall.
TONE_PCT = (10.0, 34.0, 60.0, 82.0)
TONE_WIN = 7.0        # percentile half-window averaged for each tone
SAT_CUT = 0.26        # pixels above this saturation are veins, not rock
VEIN_KEEP = 0.14      # how much vein hue survives into the wall's top tone
# Some materials are nearly uniform once their veins are excluded. dirt is the
# extreme case: its rock pixels are so close to one brown that all four
# percentiles land on the SAME luminance and the sampled ramp has zero spread.
# A wall built from that is a flat rectangle, and flatness is also what makes
# the seam between two variants show up as a 16px block - with no texture to
# read, the eye picks up the difference in average tone instead.
#
# So the ramp is always re-spaced: four evenly separated luminances between
# its own darkest and lightest, each tone keeping its sampled hue, with the
# total spread floored. Re-spacing (rather than scaling the sampled values)
# is what makes the degenerate case work - there is nothing to scale when
# every tone is the same point.
CONTRAST_MIN = 0.62   # (lightest - darkest) / mid, in luminance

# --- pattern synthesis (the "different surface" half) ---
# Octave cell sizes in pixels, each a divisor of TILE so the field wraps.
# 8 gives broad patches, 4 the rubble, 2 the grain. Deliberately finer than the
# foreground cobbles.
OCTAVES = ((8, 0.20), (4, 0.42), (2, 0.38))
TONE_EDGES = (0.30, 0.55, 0.78)   # noise thresholds between the four tones
TOP_LIGHT = 0.07      # 1px lift where a tone sits on a darker one. Keep tiny:
                      # this is the only nod to the blocks' top-lit read, and
                      # at any strength it starts rebuilding a lit cap.

# --- backdrop treatment ---
DESAT = 0.18
TINT = 0.10
TINT_RGB = np.array([0.42, 0.45, 0.58])    # cold slate: distance costs chroma
TARGET_RATIO = 0.60   # wall mean luminance / block mean luminance.
                      # Design band is 0.55-0.65; the result is normalised to
                      # hit this exactly, per material, so no wall drifts.

LUMA = np.array([0.299, 0.587, 0.114])


def _hash2(ix: np.ndarray, iy: np.ndarray, seed: int) -> np.ndarray:
    """Deterministic integer hash -> [0, 1). No RNG anywhere in this file."""
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263
         + seed * 1274126177) & 0xFFFFFFFF
    h = (h ^ (h >> 13)) * 1103515245 & 0xFFFFFFFF
    h = h ^ (h >> 16)
    return (h & 0xFFFF) / 65535.0


def _octave(cell: int, seed: int) -> np.ndarray:
    """Value noise on a `cell`-pixel lattice, wrapping at the tile border."""
    n = TILE // cell
    gy, gx = np.meshgrid(np.arange(TILE), np.arange(TILE), indexing="ij")
    fx, fy = gx / cell, gy / cell
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - ix, fy - iy
    tx = tx * tx * (3.0 - 2.0 * tx)          # smoothstep: organic, not boxy
    ty = ty * ty * (3.0 - 2.0 * ty)
    c00 = _hash2(ix % n, iy % n, seed)       # % n is what makes it tileable
    c10 = _hash2((ix + 1) % n, iy % n, seed)
    c01 = _hash2(ix % n, (iy + 1) % n, seed)
    c11 = _hash2((ix + 1) % n, (iy + 1) % n, seed)
    return (c00 * (1 - tx) * (1 - ty) + c10 * tx * (1 - ty)
            + c01 * (1 - tx) * ty + c11 * tx * ty)


def field(seed: int) -> np.ndarray:
    out = np.zeros((TILE, TILE))
    for i, (cell, weight) in enumerate(OCTAVES):
        out += _octave(cell, seed * 97 + i * 31 + 7) * weight
    out -= out.min()
    span = out.max()
    return out / span if span > 1e-6 else out


def tones(block: np.ndarray) -> np.ndarray:
    """Four representative colours sampled from the block's rock pixels."""
    rgb = block.reshape(-1, 3)
    lum = rgb @ LUMA
    sat = rgb.max(axis=1) - rgb.min(axis=1)
    rock = sat < SAT_CUT
    if rock.sum() < 24:                       # a material that is all vein
        rock = sat <= np.percentile(sat, 70.0)
    r_rgb, r_lum = rgb[rock], lum[rock]
    out = []
    for pct in TONE_PCT:
        lo = np.percentile(r_lum, max(pct - TONE_WIN, 0.0))
        hi = np.percentile(r_lum, min(pct + TONE_WIN, 100.0))
        sel = (r_lum >= lo) & (r_lum <= hi)
        out.append(r_rgb[sel].mean(axis=0) if sel.any() else r_rgb.mean(axis=0))
    out = np.array(out)

    lum = out @ LUMA
    mid = max(float(lum.mean()), 1e-4)
    lo, hi = float(lum.min()), float(lum.max())
    if (hi - lo) / mid < CONTRAST_MIN:
        half = mid * CONTRAST_MIN * 0.5
        lo, hi = max(mid - half, 0.02), mid + half
    target = np.linspace(lo, hi, len(out))
    out = out * (target / np.maximum(lum, 1e-4))[:, None]

    # Let a trace of the material's vein hue tint the brightest tone, so an ash
    # wall keeps a hint of ember and a void wall a hint of violet - without
    # either one glowing.
    if (~rock).sum() > 4:
        vein = rgb[~rock].mean(axis=0)
        vein = vein / max(vein @ LUMA, 1e-4) * (out[3] @ LUMA)
        out[3] = out[3] * (1.0 - VEIN_KEEP) + vein * VEIN_KEEP
    return out


def make_wall(block_img: Image.Image, seed: int) -> Image.Image:
    block = np.asarray(block_img.convert("RGB"), dtype=np.float64) / 255.0
    ramp = tones(block)
    f = field(seed)

    idx = np.digitize(f, TONE_EDGES)
    rgb = ramp[idx]

    # 1px lift where a tone meets a darker tone below it. Rolling down the
    # array is "the pixel beneath", because screen Y grows downward.
    below = np.roll(idx, -1, axis=0)
    rgb = rgb * (1.0 + TOP_LIGHT * (idx > below)[..., None])

    gray = (rgb @ LUMA)[..., None]
    rgb = rgb * (1.0 - DESAT) + gray * DESAT
    rgb = rgb * (1.0 - TINT) + rgb * TINT_RGB * 2.0 * TINT

    # Normalise to the design band instead of trusting a hand-set multiply.
    want = (block @ LUMA).mean() * TARGET_RATIO
    have = (rgb @ LUMA).mean()
    rgb = rgb * (want / max(have, 1e-4))

    out = np.concatenate([np.clip(rgb, 0.0, 1.0),
                          np.ones((TILE, TILE, 1))], axis=-1)
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGBA")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--preview", default="")
    args = ap.parse_args()

    os.makedirs(args.out, exist_ok=True)
    written, rows = [], []

    for wi, (wall, base) in enumerate(sorted(WALLS.items())):
        sp = os.path.join(args.src, f"{base}_16x16.png")
        if not os.path.exists(sp):
            print(f"MISSING source {sp}", file=sys.stderr)
            return 1
        src = Image.open(sp)
        if src.size != (TILE, TILE):
            print(f"BAD SIZE {sp} {src.size}", file=sys.stderr)
            return 1
        made = []
        for v in (0, 1, 2):
            img = make_wall(src, seed=wi * 1013 + v * 17 + 3)
            name = f"{wall}_16x16.png" if v == 0 else f"{wall}_16x16_v{v}.png"
            img.save(os.path.join(args.out, name))
            written.append(name)
            made.append(img)
        rows.append((wall, base, src.convert("RGBA"), made))

    # tiles_probe asserts base_image(t, 1) differs from base_image(t, 0).
    for wall, _, _, made in rows:
        if made[0].tobytes() == made[1].tobytes():
            print(f"FAIL {wall}: variant 1 is identical to variant 0",
                  file=sys.stderr)
            return 1

    print(f"wrote {len(written)} files to {args.out}")
    print(f"{'wall':<17}{'block lum':>10}{'wall lum':>10}{'ratio':>8}")
    for wall, base, src, made in rows:
        b = (np.asarray(src.convert("RGB"), float) / 255.0 @ LUMA).mean()
        w = (np.asarray(made[0].convert("RGB"), float) / 255.0 @ LUMA).mean()
        print(f"{wall:<17}{b:>10.3f}{w:>10.3f}{w / b:>8.2f}")

    if args.preview:
        S, G = 48, 4
        sheet = Image.new("RGBA", (S * 7 + G * 2, S * len(rows)), (18, 18, 24, 255))
        for r, (wall, base, src, made) in enumerate(rows):
            y = r * S
            sheet.paste(src.resize((S, S), Image.NEAREST), (0, y))
            for v in range(3):
                sheet.paste(made[v].resize((S, S), Image.NEAREST),
                            (S + G + v * S, y))
            tiled = Image.new("RGBA", (TILE * 3, TILE * 3))
            for ty in range(3):
                for tx in range(3):
                    tiled.paste(made[(tx + ty) % 3], (tx * TILE, ty * TILE))
            sheet.paste(tiled.resize((S * 3, S * 3), Image.NEAREST)
                        .crop((0, 0, S * 3, S)), (S * 4 + G * 2, y))
        sheet.save(args.preview)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
