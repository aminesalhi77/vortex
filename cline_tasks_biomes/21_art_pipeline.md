# Task 21 — Art pipeline: `make_biome_tiles.py`

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 1 of 14c, before task 09** (09 registers tiles whose PNGs this writes). **One Cline chat.** Small task: the script is complete, and its outputs are already in `cline_tasks_biomes/22_assets/`.

---

## CONTEXT

**Facts about the tree this pack was written against** (Oct 14 snapshot, Godot 4.7.2, verified by running it):

| Item | Value in the real tree |
|---|---|
| World | 4,000 tall, `SEA_LEVEL` 3600, widths test 2,400 / small 9,000 / medium 13,000 / large 17,000 / massive 24,000 |
| Surface range | `WorldGenConfig.SURFACE_MIN` 3555 … `SURFACE_MAX` 3770 (= `Constants.MIN_SURFACE_Z` / `MAX_SURFACE_Z`) |
| Deep layer lines | depth below 3600: Stonebeds 120–600, Crystal 600–1,400, Fungal 1,400–2,400, Ash 2,400–3,200, The Mouth 3,200–bedrock (`WorldGenConfig.LAYER_DEPTHS`) |
| Pipeline | `scripts/world/gen/world_generator.gd` `PASS_SCRIPTS`; pass names are seeds (frozen); `GenRng.pass_seed(world_seed, pass_name)` per pass |
| `GEN_VERSION` | 5 before this pack, 6 after (bumped once, in task 09) |
| Tile ids | 0–96 used (walls 90–96). Block ids must stay ≤ 126: `WorldRenderer` packs 9 block ids × 7 bits into one int (`SMOOTH_KEY_BITS`), so 127 aliases air. Walls never enter that path. |
| Walls | 7 exist (90–96: dirt, stone, dark_stone, crystal, fungal, ash, void). The "arena walls 97–106" mentioned in the brief do **not** exist. |
| Missing paths | `cline_tasks/tools/run_tests.sh`, `cline_tasks/art_tools/` (incl. `make_wall_tiles.py`, `proto/biome_layout_proto.py`), the three layout prototype PNGs, `addons/` (MCP editor plugins). This pack ships its own runner (`cline_tasks_biomes/run_tests_biomes.sh`) and art script. |

The brief asks for "a Python script matching `make_wall_tiles.py`'s structure (`--src --out --preview --check`, deterministic, no RNG, tabs, prints a table, exits non-zero on a missing source)". `make_wall_tiles.py` is **not in this snapshot** (`cline_tasks/art_tools/` does not exist), so its structure is reconstructed from what it produced: the 7 walls task 44c shipped (`stone_wall`, `dirt_wall`, `dark_stone_wall`, `crystal_wall`, `fungal_wall`, `ash_wall`, `void_wall`, 3 variants each) and their `_item` icons. `--calibrate` runs the recipe on those 7 source blocks and compares: **worst luminance difference 6%** (dark_stone), the other six within 2%.

### What it writes (88 files)

| Kind | Count | Path | How |
|---|---|---|---|
| Wall tiles | 20 × 3 variants = 60 | `assets/tiles/vortex/<wall>_16x16[_v1\|_v2].png` | the recipe below, from the source block |
| Wall item icons | 20 | `assets/items/<wall>_item.png` (32 × 32) | the wall tile at 2× nearest, 1 px `#1a1a2e` outline |
| Block item icons | 8 | `assets/items/<block>.png` (32 × 32) | the isometric cube every block item uses (mask from `assets/items/sandstone.png`), shaded from the catalog `icon_color` |
| Sunglass variants | 0 or 2 | `assets/tiles/vortex/sunglass_16x16_v1/_v2.png` | only while the file is still a byte copy of the base: a flip / rotation of it (`DUPLICATE_VARIANTS`) |

The 10 new **blocks** need no tile art: all of them have their 16 × 16 × 3 files and smooth sheets in the tree already. `flower_grass` and `aether_grass` drop `dirt` and `aether_soil`, so they need no item icon.

### The wall recipe (measured from the shipped walls)
- 7 colours = 4 tones (shadow, base, mid, highlight), the last three each paired with a shade 7% lighter: `TONE_FACTORS = [0.60, 1.00, 1.07, 1.42, 1.51, 1.82, 1.96]`, in a fixed share of the 256 pixels `TONE_SHARE = [38, 90, 16, 64, 26, 11, 11]`.
- Tone colour = the block's **body** colour (mean of its darker 75% of pixels, so glow veins and sparkles never tint the wall), scaled so the wall's mean luminance is `WALL_LUMA` 0.60 of the block's.
- Pattern = tileable value noise on 4 px and 2 px lattices, **ranked**: every variant has exactly the same tone histogram, only the layout differs (that is what makes the shipped walls read as one material).
- Built materials keep their joints in the darkest tone (`JOINTS`: cobblestone → cobbles, skystone_brick → bricks, starbrass → plates), so a brick wall still reads as brick behind the player.
- Determinism: no `random`, no time, no dict-order dependence; every "random" pixel is an integer hash of (x, y, salt). Two runs write byte-identical PNGs; `--check` compares bytes.

### Flags

| Flag | Does |
|---|---|
| (none) | write all outputs, print the table |
| `--src DIR` | source block tiles (default `assets/tiles/vortex`) |
| `--out DIR` | wall tiles go here (default `assets/tiles/vortex`) |
| `--items DIR` | icons go here (default `assets/items`) |
| `--preview PNG` | also write a contact sheet (walls next to their blocks, icons below) |
| `--check` | write nothing; print stale/missing outputs; exit 1 if any |
| `--calibrate` | run the recipe on the 7 shipped walls' blocks, print the luminance difference |
| `--palettes` | print the `Constants.PALETTES` lines for the 20 walls (task 09 pasted these) |

Exit codes: 0 ok · 1 a source file missing (every missing path printed, nothing written) or `--check` found stale output · 2 Pillow missing.

---

## STEP 0 — INVESTIGATE

```bash
ls cline_tasks/art_tools/ 2>&1 | head -3
python3 -c "import PIL; print(PIL.__version__)"
ls assets/tiles/vortex/ | grep -c "_wall_16x16.*png$"
md5sum assets/tiles/vortex/sunglass_16x16*.png
```
Expected: `cline_tasks/` exists but has no `art_tools/` (this snapshot); Pillow present (else `pip install --break-system-packages pillow`); 21 shipped wall files (7 × 3); the three sunglass files share one md5.

---

## STEP 1 — Install the script

```bash
mkdir -p cline_tasks/art_tools
cp cline_tasks_biomes/21_art_pipeline/make_biome_tiles.py cline_tasks/art_tools/
```

It is this file (tabs):

```python
#!/usr/bin/env python3
# Biome pack art (tasks 14c/14d): wall tiles, wall item icons, block item icons.
#
#	python3 cline_tasks/art_tools/make_biome_tiles.py              # write everything
#	python3 cline_tasks/art_tools/make_biome_tiles.py --check      # exit 1 if any output is missing or stale
#	python3 cline_tasks/art_tools/make_biome_tiles.py --preview .test_logs/biome_art.png
#	python3 cline_tasks/art_tools/make_biome_tiles.py --calibrate  # compare the recipe to the 7 shipped walls
#	python3 cline_tasks/art_tools/make_biome_tiles.py --palettes   # print Constants.PALETTES lines
#
# Deterministic: no random module, no time, no dict-order dependence. Every
# "random" pixel comes from an integer hash of (x, y, salt), so two runs write
# byte-identical PNGs. Exits non-zero when a source tile is missing.
#
# Wall recipe (measured from the 7 walls task 44c shipped, see --calibrate):
#	- 7 colours = 4 tones (shadow, base, mid, highlight), the last three each
#	  paired with a shade 7% lighter, used in a fixed share of the 256 pixels.
#	- Tone colour = the block's BODY colour (mean of its darker 75% of pixels, so
#	  glow veins and sparkles do not tint the wall) scaled so the whole wall lands
#	  at ~0.60 of the block's mean luminance.
#	- Pattern = tileable value noise (4 px and 2 px lattices), ranked, so every
#	  variant has exactly the same tone histogram and a different layout.
# Wall item icon (task 14 step 7): the wall tile at 2x NEAREST, 1 px #1a1a2e
# outline around opaque pixels (a full square has none inside the canvas, so the
# outline sits on the canvas edge).
# Block item icon: the 32x32 isometric cube every block item uses (mask copied
# from assets/items/sandstone.png), flat-shaded from the item's icon_color:
# top lighter, left = icon_color, right darker, dark tinted outline.

import argparse
import os
import sys

try:
	from PIL import Image
except ImportError:
	print("needs Pillow: pip install pillow", file=sys.stderr)
	sys.exit(2)

# wall file stem -> source block file stem (assets/tiles/vortex/<stem>_16x16.png)
WALLS = [
	("sandstone_wall", "sandstone"),
	("hardened_sand_wall", "hardened_sand"),
	("snow_wall", "snow"),
	("ice_wall", "ice"),
	("ice_stone_wall", "ice_stone"),
	("slate_wall", "slate"),
	("granite_wall", "granite"),
	("limestone_wall", "limestone"),
	("marble_wall", "marble"),
	("basalt_wall", "basalt"),
	("obsidian_wall", "obsidian"),
	("mud_wall", "mud"),
	("clay_wall", "clay"),
	("cracked_stone_wall", "cracked_stone"),
	("cobblestone_wall", "cobblestone"),
	("moss_stone_wall", "moss_stone"),
	("aether_soil_wall", "aether_soil"),
	("skystone_wall", "skystone"),
	("skystone_brick_wall", "skystone_brick"),
	("starbrass_wall", "starbrass_plate"),
]

# New block items (the catalog "drop" of each new block). flower_grass drops
# dirt and aether_grass drops aether_soil, so they need no item of their own.
BLOCK_ITEMS = [
	"cracked_stone", "cobblestone", "aether_soil", "skystone",
	"skystone_brick", "starbrass_plate", "sunglass", "rain_cloud",
]

# Built materials keep their joints on the wall, darkest tone, so a brick wall
# still reads as brick behind the player. Everything else is plain rock noise.
JOINTS = {
	"cobblestone_wall": "cobbles",
	"skystone_brick_wall": "bricks",
	"starbrass_wall": "plates",
}

# Catalog blocks whose 3 variant files are byte-identical. tiles_probe requires
# a distinct second variant for every tile type, so once these blocks get tile
# ids their _v1/_v2 are derived from the base by a flip or a rotation. Only a
# file that is still a copy of the base is ever replaced.
DUPLICATE_VARIANTS = ["sunglass"]

# The 7 walls already shipped (task 44c), only used by --calibrate.
SHIPPED = [
	("stone_wall", "stone"), ("dirt_wall", "dirt"), ("crystal_wall", "crystal_rock"),
	("fungal_wall", "fungal_rock"), ("ash_wall", "ash_stone"), ("void_wall", "voidstone"),
	("dark_stone_wall", "dark_stone"),
]

VARIANT_SUFFIX = ["", "_v1", "_v2"]
TONE_FACTORS = [0.60, 1.00, 1.07, 1.42, 1.51, 1.82, 1.96]
TONE_SHARE = [38, 90, 16, 64, 26, 11, 11]	# pixels per tone, sums to 256
WALL_LUMA = 0.60
OUTLINE = (26, 26, 46, 255)	# #1a1a2e

# Cube icon mask, row by row. A outline, B top, C left, D right.
CUBE = [
	"................................",
	"................................",
	"...............AA...............",
	".............AABBAA.............",
	"...........AABBBBBBAA...........",
	".........AABBBBBBBBBBAA.........",
	".......AABBBBBBBBBBBBBBAA.......",
	".....AABBBBBBBBBBBBBBBBBBAA.....",
	"...AABBBBBBBBBBBBBBBBBBBBBBAA...",
	"..ACBBBBBBBBBBBBBBBBBBBBBBBBCA..",
	"..ACCCBBBBBBBBBBBBBBBBBBBBCCDA..",
	"..ACCCCDBBBBBBBBBBBBBBBBCDDDDA..",
	"..ACCCCCCCBBBBBBBBBBBBBCDDDDDA..",
	"..ACCCCCCCCCBBBBBBBBCDDDDDDDDA..",
	"..ACCCCCCCCCCCBBBBCCDDDDDDDDDA..",
	"..ACCCCCCCCCCCCCBCDDDDDDDDDDDA..",
	"..ACCCCCCCCCCCCCDDDDDDDDDDDDDA..",
	"..ACCCCCCCCCCCCCDDDDDDDDDDDDDA..",
	"..ACCCCCCCCCCCCCDDDDDDDDDDDDDA..",
	"..ACCCCCCCCCCCCCDDDDDDDDDDDDDA..",
	"..ACCCCCCCCCCCCCDDDDDDDDDDDDDA..",
	"..ACCCCCCCCCCCCCDDDDDDDDDDDDDA..",
	"..ACCCCCCCCCCCCCDDDDDDDDDDDDDA..",
	"...ACCCCCCCCCCCCDDDDDDDDDDDDA...",
	"....AACCCCCCCCCCDDDDDDDDDDAA....",
	"......AACCCCCCCCDDDDDDDDAA......",
	"........AACCCCCCDDDDDDAA........",
	"..........AACCCCDDDDAA..........",
	"............AACCDDAA............",
	"..............AAAA..............",
	"................................",
	"................................",
]


# ------------------------------------------------------------
#	Deterministic hashing (murmur3 finalizer, 32-bit)
# ------------------------------------------------------------

def fmix32(h):
	h &= 0xFFFFFFFF
	h ^= h >> 16
	h = (h * 0x85EBCA6B) & 0xFFFFFFFF
	h ^= h >> 13
	h = (h * 0xC2B2AE35) & 0xFFFFFFFF
	h ^= h >> 16
	return h


def hash2(x, y, salt):
	h = fmix32(salt * 0x9E3779B1)
	h = fmix32(h ^ ((x & 0xFFFFFFFF) * 0xCC9E2D51 & 0xFFFFFFFF))
	h = fmix32(h ^ ((y & 0xFFFFFFFF) * 0x1B873593 & 0xFFFFFFFF))
	return h


def text_salt(text):
	h = 2166136261
	for b in text.encode("utf-8"):
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return fmix32(h)


def lattice(x, y, cell, salt):
	# Tileable bilinear value noise on a 16 px torus.
	n = 16 // cell
	gx, fx = divmod(x, cell)
	gy, fy = divmod(y, cell)
	tx = fx / cell
	ty = fy / cell
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)

	def v(ix, iy):
		return hash2(ix % n, iy % n, salt) / 4294967295.0

	a = v(gx, gy)
	b = v(gx + 1, gy)
	c = v(gx, gy + 1)
	d = v(gx + 1, gy + 1)
	return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


# ------------------------------------------------------------
#	Colour helpers
# ------------------------------------------------------------

def luma(c):
	return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def load_rgba(path):
	if not os.path.isfile(path):
		return None
	return Image.open(path).convert("RGBA")


def pixels(img):
	w, h = img.size
	return [img.getpixel((x, y)) for y in range(h) for x in range(w)]


def body_colour(img):
	# Mean of the darker 75% of opaque pixels: the rock itself, without glow.
	px = [p[:3] for p in pixels(img) if p[3] > 0]
	px.sort(key=lambda c: (luma(c), c))
	keep = px[: max(1, (len(px) * 3) // 4)]
	n = float(len(keep))
	return tuple(sum(c[i] for c in keep) / n for i in range(3))


def mean_luma(img):
	px = [p for p in pixels(img) if p[3] > 0]
	return sum(luma(p) for p in px) / float(len(px))


def clamp8(v):
	return max(0, min(255, int(round(v))))


# ------------------------------------------------------------
#	Walls
# ------------------------------------------------------------

def wall_tones(block_img, variant):
	body = body_colour(block_img)
	target = WALL_LUMA * mean_luma(block_img)
	mean_factor = sum(f * s for f, s in zip(TONE_FACTORS, TONE_SHARE)) / 256.0
	body_l = max(luma(body), 1.0)
	k = target / (body_l * mean_factor)
	# Variants drift a few percent, like the shipped walls (v1/v2 are not the
	# same brightness as the base file).
	k *= [1.0, 0.94, 1.03][variant]
	return [tuple(clamp8(ch * k * f) for ch in body) for f in TONE_FACTORS]


def wall_image(block_img, stem, variant):
	tones = wall_tones(block_img, variant)
	salt = text_salt("%s#%d" % (stem, variant))
	field = []
	for y in range(16):
		for x in range(16):
			n = 0.62 * lattice(x, y, 4, salt) + 0.28 * lattice(x, y, 2, salt ^ 0x5bd1e995) \
				+ 0.10 * (hash2(x, y, salt ^ 0x27d4eb2f) / 4294967295.0)
			field.append((n, y * 16 + x))
	field.sort()
	tone_of = [0] * 256
	i = 0
	for t, share in enumerate(TONE_SHARE):
		for _ in range(share):
			tone_of[field[i][1]] = t
			i += 1
	joint = JOINTS.get(stem, "")
	img = Image.new("RGBA", (16, 16))
	for idx in range(256):
		x = idx % 16
		y = idx // 16
		t = tone_of[idx]
		if joint != "" and is_joint(joint, x, y, variant):
			t = 0
		c = tones[t]
		img.putpixel((x, y), (c[0], c[1], c[2], 255))
	return img


def is_joint(kind, x, y, variant):
	# Mortar lines on a 16 px tile that wraps, so neighbouring tiles line up.
	if kind == "bricks":
		row = y // 4
		if y % 4 == 3:
			return True
		shift = 4 if row % 2 == 1 else 0
		return (x + shift + variant * 2) % 8 == 7
	if kind == "plates":
		return x % 8 == 7 or y % 8 == 7
	if kind == "cobbles":
		row = y // 5
		if y % 5 == 4 and y < 15:
			return True
		shift = 3 * (row % 3)
		return (x + shift + variant) % 6 == 5
	return False


def wall_item_icon(wall_img):
	big = wall_img.resize((32, 32), Image.NEAREST)
	out = big.copy()
	for y in range(32):
		for x in range(32):
			if big.getpixel((x, y))[3] == 0:
				continue
			edge = x == 0 or y == 0 or x == 31 or y == 31
			if not edge:
				for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
					if big.getpixel((x + dx, y + dy))[3] == 0:
						edge = True
						break
			if edge:
				out.putpixel((x, y), OUTLINE)
	return out


# ------------------------------------------------------------
#	Block item icons
# ------------------------------------------------------------

def hex_colour(c):
	return "#%02x%02x%02x" % (clamp8(c[0]), clamp8(c[1]), clamp8(c[2]))


def icon_colour(block_img):
	# Same idea as the catalog's icon_color: the block's body colour, lifted to
	# read on the inventory slot.
	body = body_colour(block_img)
	return tuple(clamp8(ch * 1.15 + 8) for ch in body)


def cube_icon(colour):
	top = tuple(clamp8(c + (255 - c) * 0.30) for c in colour)
	left = tuple(clamp8(c) for c in colour)
	right = tuple(clamp8(c * 0.84) for c in colour)
	line = tuple(clamp8(c * 0.12 + o * 0.88) for c, o in zip(colour, OUTLINE[:3]))
	paint = {"A": line, "B": top, "C": left, "D": right}
	img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
	for y, row in enumerate(CUBE):
		for x, ch in enumerate(row):
			if ch in paint:
				c = paint[ch]
				img.putpixel((x, y), (c[0], c[1], c[2], 255))
	return img


# ------------------------------------------------------------
#	Driver
# ------------------------------------------------------------

def build(src_dir):
	"""Returns (outputs, rows, missing): outputs = list of (path, Image)."""
	outputs = []
	rows = []
	missing = []
	for stem, block in WALLS:
		srcs = []
		for v in range(3):
			p = os.path.join(src_dir, "%s_16x16%s.png" % (block, VARIANT_SUFFIX[v]))
			img = load_rgba(p)
			if img is None:
				missing.append(p)
			srcs.append(img)
		if srcs[0] is None:
			continue
		for v in range(3):
			wall = wall_image(srcs[0], stem, v)
			outputs.append(("tiles", "%s_16x16%s.png" % (stem, VARIANT_SUFFIX[v]), wall))
			if v == 0:
				outputs.append(("items", "%s_item.png" % stem, wall_item_icon(wall)))
				rows.append((stem, block, mean_luma(srcs[0]), mean_luma(wall), hex_colour(body_colour(wall))))
	for block in DUPLICATE_VARIANTS:
		base = load_rgba(os.path.join(src_dir, "%s_16x16.png" % block))
		if base is None:
			missing.append(os.path.join(src_dir, "%s_16x16.png" % block))
			continue
		used = [base.tobytes()]
		for v in (1, 2):
			name = "%s_16x16%s.png" % (block, VARIANT_SUFFIX[v])
			cur = load_rgba(os.path.join(src_dir, name))
			if cur is not None and cur.tobytes() not in used:
				used.append(cur.tobytes())
				continue
			for op in (Image.FLIP_LEFT_RIGHT, Image.FLIP_TOP_BOTTOM, Image.ROTATE_90, Image.ROTATE_180, Image.ROTATE_270):
				cand = base.transpose(op)
				if cand.tobytes() not in used:
					used.append(cand.tobytes())
					outputs.append(("tiles", name, cand))
					rows.append((name.replace("_16x16", "").replace(".png", ""), block + " (variant)", mean_luma(base), mean_luma(cand), "-"))
					break
	for item in BLOCK_ITEMS:
		p = os.path.join(src_dir, "%s_16x16.png" % item)
		img = load_rgba(p)
		if img is None:
			missing.append(p)
			continue
		col = icon_colour(img)
		outputs.append(("items", "%s.png" % item, cube_icon(col)))
		rows.append((item, "(block item)", mean_luma(img), 0.0, hex_colour(col)))
	return outputs, rows, missing


def png_bytes(img):
	import io
	buf = io.BytesIO()
	img.save(buf, format="PNG", optimize=False)
	return buf.getvalue()


def main():
	here = os.path.dirname(os.path.abspath(__file__))
	root = os.path.normpath(os.path.join(here, "..", ".."))
	ap = argparse.ArgumentParser(description=__doc__)
	ap.add_argument("--src", default=os.path.join(root, "assets", "tiles", "vortex"),
		help="folder with the source block tiles (<id>_16x16[_v1|_v2].png)")
	ap.add_argument("--out", default=os.path.join(root, "assets", "tiles", "vortex"),
		help="folder the wall tiles are written to")
	ap.add_argument("--items", default=os.path.join(root, "assets", "items"),
		help="folder the item icons are written to")
	ap.add_argument("--preview", default="", help="write a contact sheet PNG here")
	ap.add_argument("--check", action="store_true", help="write nothing; exit 1 if an output is missing or differs")
	ap.add_argument("--calibrate", action="store_true", help="compare the recipe with the 7 shipped walls")
	ap.add_argument("--palettes", action="store_true", help="print Constants.PALETTES lines for the outputs")
	args = ap.parse_args()

	if args.calibrate:
		return calibrate(args.src)

	outputs, rows, missing = build(args.src)
	if missing:
		for p in missing:
			print("MISSING SOURCE  %s" % p, file=sys.stderr)
		return 1

	print("%-22s %-18s %10s %10s %8s" % ("output", "source", "src luma", "wall luma", "colour"))
	for r in rows:
		ratio = ("%10.1f" % r[3]) if r[3] > 0 else "%10s" % "-"
		print("%-22s %-18s %10.1f %s %8s" % (r[0], r[1], r[2], ratio, r[4]))

	stale = []
	for kind, name, img in outputs:
		folder = args.out if kind == "tiles" else args.items
		path = os.path.join(folder, name)
		data = png_bytes(img)
		if args.check:
			if not os.path.isfile(path) or open(path, "rb").read() != data:
				stale.append(path)
			continue
		os.makedirs(folder, exist_ok=True)
		with open(path, "wb") as f:
			f.write(data)
	if args.check:
		for p in stale:
			print("STALE OR MISSING  %s" % p)
		print("%d outputs, %d stale" % (len(outputs), len(stale)))
		return 1 if stale else 0
	print("wrote %d files" % len(outputs))

	if args.palettes:
		print_palettes(outputs)
	if args.preview:
		write_preview(outputs, args.preview)
		print("preview: %s" % args.preview)
	return 0


def print_palettes(outputs):
	for kind, name, img in outputs:
		if kind != "tiles" or "_v" in name:
			continue
		px = [p for p in pixels(img) if p[3] > 0]
		avg = [sum(p[i] for p in px) / (255.0 * len(px)) for i in range(3)]
		const = "T_" + name.replace("_16x16.png", "").upper()
		print("\t%s:\t{ \"top\": Color(%.3f, %.3f, %.3f), \"side\": Color(%.3f, %.3f, %.3f) }," % (
			const, avg[0], avg[1], avg[2], avg[0] * 0.6, avg[1] * 0.6, avg[2] * 0.6))


def write_preview(outputs, path):
	tiles = [o for o in outputs if o[0] == "tiles"]
	icons = [o for o in outputs if o[0] == "items"]
	cols = 6
	cell = 72
	rows_t = (len(tiles) + cols - 1) // cols
	rows_i = (len(icons) + cols - 1) // cols
	sheet = Image.new("RGBA", (cols * cell, (rows_t + rows_i) * cell), (24, 24, 30, 255))
	for i, (_k, _n, img) in enumerate(tiles):
		big = img.resize((64, 64), Image.NEAREST)
		sheet.paste(big, ((i % cols) * cell + 4, (i // cols) * cell + 4), big)
	for i, (_k, _n, img) in enumerate(icons):
		big = img.resize((64, 64), Image.NEAREST)
		sheet.paste(big, ((i % cols) * cell + 4, (rows_t + i // cols) * cell + 4), big)
	os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
	sheet.save(path)


def calibrate(src_dir):
	print("%-16s %9s %9s %9s %6s" % ("wall", "block", "shipped", "recipe", "diff"))
	worst = 0.0
	for stem, block in SHIPPED:
		b = load_rgba(os.path.join(src_dir, "%s_16x16.png" % block))
		w = load_rgba(os.path.join(src_dir, "%s_16x16.png" % stem))
		if b is None or w is None:
			print("MISSING %s or %s" % (block, stem), file=sys.stderr)
			return 1
		mine = wall_image(b, stem, 0)
		a = mean_luma(w)
		m = mean_luma(mine)
		diff = (m - a) / a
		worst = max(worst, abs(diff))
		print("%-16s %9.1f %9.1f %9.1f %+5.0f%%  shipped %s  recipe %s" % (
			stem, mean_luma(b), a, m, diff * 100.0, hex_colour(body_colour(w)), hex_colour(body_colour(mine))))
	print("worst luminance difference: %.0f%%" % (worst * 100.0))
	return 0


if __name__ == "__main__":
	sys.exit(main())
```

## STEP 2 — Calibrate, then write

```bash
python3 cline_tasks/art_tools/make_biome_tiles.py --calibrate
python3 cline_tasks/art_tools/make_biome_tiles.py --preview .test_logs/biome_art.png
python3 cline_tasks/art_tools/make_biome_tiles.py --check
```
Expected: `worst luminance difference: 6%`; a table of 88 (90 on a tree whose sunglass variants are still copies) rows; then `88 outputs, 0 stale`. Compare the result with `cline_tasks_biomes/22_assets/` (byte-identical: `diff -r`), and open the preview.

## STEP 3 — Re-run twice

```bash
python3 cline_tasks/art_tools/make_biome_tiles.py > /dev/null && md5sum assets/tiles/vortex/*_wall_16x16*.png | md5sum
python3 cline_tasks/art_tools/make_biome_tiles.py > /dev/null && md5sum assets/tiles/vortex/*_wall_16x16*.png | md5sum
```
The two hashes are equal.

## CONSTRAINTS

- Tabs. No `random`, no `time`, no network.
- Never overwrite a source block file, a shipped wall (the 7 of 44c) or an existing item icon; the only existing files the script may rewrite are the two sunglass variants, and only while they are copies of the base.
- Godot imports the PNGs on the next `godot --headless --path . --import`; do not edit `.godot/`.

## VERIFY

```bash
python3 cline_tasks/art_tools/make_biome_tiles.py --check; echo "exit $?"
godot --headless --path . --import
godot --headless -s res://tests/tiles_probe.gd
```
- `88 outputs, 0 stale`, `exit 0`.
- tiles_probe 7 / 0 once task 09 has registered the ids (before 09 the new PNGs are simply unused).

## COMMIT

```
Biomes 21: make_biome_tiles.py (20 walls x 3, 20 wall icons, 8 block icons, sunglass variants)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
