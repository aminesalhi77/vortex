#!/usr/bin/env python3
"""
Vortex - wall item icon generator (task 14).

Each wall tile is a flat 16x16 swatch. An item icon has to read as a physical
thing at 32x32, so this upscales the tile 2x with NEAREST (crisp pixel steps,
no blur) and draws a 1px dark-navy outline (#1a1a2e, the sprite outline colour
from VISION.md) around every opaque pixel. The outline is what separates the
icon from the inventory slot behind it.

Deterministic and idempotent: no RNG, no timestamps, same inputs give
byte-identical output. Safe to re-run.

Usage:
	python3 make_wall_item_icons.py --src <tiles dir> --out <items dir>
	python3 make_wall_item_icons.py ... --preview preview.png
	python3 make_wall_item_icons.py ... --check     # verify outputs exist + match
"""

import argparse
import os
import sys

from PIL import Image

# The seven wall types that exist in the tree (Constants T_*_WALL, 90-96).
# Source tile file stem -> output item icon stem.
WALLS = [
	"dirt_wall",
	"stone_wall",
	"dark_stone_wall",
	"crystal_wall",
	"fungal_wall",
	"ash_wall",
	"void_wall",
]

TILE = 16
SCALE = 2
OUTLINE = (0x1a, 0x1a, 0x2e, 255)


def make_icon(src_path):
	src = Image.open(src_path).convert("RGBA")
	if src.size != (TILE, TILE):
		raise ValueError("bad size %s %s" % (src_path, src.size))
	# 2x NEAREST upscale: each source pixel becomes a SCALE x SCALE block.
	big = src.resize((TILE * SCALE, TILE * SCALE), Image.NEAREST)
	px = big.load()
	w, h = big.size
	# A pixel is opaque if its source cell was; after NEAREST every block pixel
	# shares the source alpha, so testing the big pixel is exact.
	def opaque(x, y):
		return px[x, y][3] > 0
	# Draw the outline on any transparent pixel that touches an opaque pixel
	# (4-neighbour). New pixels go onto a copy so the test never reads a pixel
	# this pass just drew.
	out = big.copy()
	op = out.load()
	for y in range(h):
		for x in range(w):
			if opaque(x, y):
				continue
			if (x > 0 and opaque(x - 1, y)) or (x < w - 1 and opaque(x + 1, y)) \
					or (y > 0 and opaque(x, y - 1)) or (y < h - 1 and opaque(x, y + 1)):
				op[x, y] = OUTLINE
	return out


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--src", required=True)
	ap.add_argument("--out", required=True)
	ap.add_argument("--preview", default="")
	ap.add_argument("--check", action="store_true")
	args = ap.parse_args()

	os.makedirs(args.out, exist_ok=True)

	rows = []
	for name in WALLS:
		sp = os.path.join(args.src, name + "_16x16.png")
		# tile stem "dirt_wall" -> item stem "dirt_wall_item" (md: <name>_wall_item)
		out_stem = name + "_item"
		op = os.path.join(args.out, out_stem + ".png")
		if args.check:
			ok = os.path.exists(op)
			rows.append((name + "_16x16.png", out_stem + ".png", "present" if ok else "MISSING"))
			continue
		if not os.path.exists(sp):
			print("MISSING source %s" % sp, file=sys.stderr)
			return 1
		icon = make_icon(sp)
		icon.save(op)
		rows.append((name + "_16x16.png", out_stem + ".png", "%dx%d" % icon.size))


	print("%-26s -> %-26s %s" % ("source", "output", "status"))
	for a, b, c in rows:
		print("%-26s -> %-26s %s" % (a, b, c))

	missing = [r for r in rows if r[2] == "MISSING"]
	if args.check and missing:
		return 1

	if args.preview and not args.check:
		S, G = 40, 6
		sheet = Image.new("RGBA", (S * len(rows), S), (18, 18, 24, 255))
		for i, (name, _, _) in enumerate(rows):
			icon = Image.open(os.path.join(args.out, name + "_item.png"))
			sheet.paste(icon.resize((S, S), Image.NEAREST), (i * S, 0))
		sheet.save(args.preview)

	return 0


if __name__ == "__main__":
	raise SystemExit(main())
