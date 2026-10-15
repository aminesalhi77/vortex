#!/usr/bin/env python3
# Generates the Terraria-style inventory art into assets/ui/.
#
#	python3 tools/make_inventory_ui.py
#
# Every pixel is placed explicitly (no RNG), drawn on a small art grid and
# scaled up 2x with nearest neighbour, like the rest of assets/ui/.
#
# inv_slot.png        44x44  Slot frame in GREYSCALE. The game tints it per slot
#                            type (storage blue, armor teal, trash rust...) with
#                            self_modulate, and the alpha of that tint is the
#                            "Slot opacity" setting. Rounded corners, dark rim,
#                            light top-left bevel, darker bottom-right bevel.
# inv_ring_hover.png  44x44  Untinted white rim drawn over a hovered slot.
# inv_ring_select.png 44x44  Untinted gold double rim for the selected hotbar
#                            slot.
# icon_trash.png      32x32  Trash can silhouette, shown faded in the trash slot.
# icon_defense.png    36x36  Silver shield the total defense number sits on.

import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui")
SCALE = 2

SLOT_ART = 22	# 22 art px * 2 = 44 screen px (InventoryUI.SLOT_SIZE)

# Greyscale values for the tintable frame (multiplied by the tint in game).
RIM = 70
BEVEL_LIGHT = 255
FILL = 214
BEVEL_DARK = 165

GOLD_LIGHT = (246, 224, 160, 255)
GOLD = (210, 173, 98, 255)
GOLD_DARK = (150, 112, 52, 255)
WHITE_SOFT = (236, 236, 255, 210)


def _inside(x: int, y: int, n: int) -> bool:
	# Rounded rectangle: the two outermost rows/columns are cut back at the
	# corners (2 px, then 1 px), which reads as a soft radius at 44 px.
	if x < 0 or y < 0 or x >= n or y >= n:
		return False
	ex: int = min(x, n - 1 - x)
	ey: int = min(y, n - 1 - y)
	if ex == 0 and ey < 2:
		return False
	if ey == 0 and ex < 2:
		return False
	if ex == 1 and ey == 1:
		return True
	return True


def _ring_depth(x: int, y: int, n: int) -> int:
	# 0 = outside, 1 = outer rim, 2 = one pixel in from the rim, 3 = deeper.
	if not _inside(x, y, n):
		return 0
	for d in range(1, 3):
		for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
			if not _inside(x + dx * d, y + dy * d, n):
				return d
	return 3


def _save(img: Image.Image, name: str) -> None:
	big = img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)
	path = os.path.join(OUT, name)
	big.save(path)
	print("wrote", os.path.relpath(path, ROOT), big.size)


def make_slot() -> None:
	n = SLOT_ART
	img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
	for y in range(n):
		for x in range(n):
			d = _ring_depth(x, y, n)
			if d == 0:
				continue
			if d == 1:
				v = RIM
			elif d == 2:
				# Bevel: light along the top and left, dark along bottom and right.
				v = BEVEL_LIGHT if (x + y) < n - 1 else BEVEL_DARK
			else:
				v = FILL
			img.putpixel((x, y), (v, v, v, 255))
	_save(img, "inv_slot.png")


def make_ring_hover() -> None:
	n = SLOT_ART
	img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
	for y in range(n):
		for x in range(n):
			if _ring_depth(x, y, n) == 1:
				img.putpixel((x, y), WHITE_SOFT)
	_save(img, "inv_ring_hover.png")


def make_ring_select() -> None:
	n = SLOT_ART
	img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
	for y in range(n):
		for x in range(n):
			d = _ring_depth(x, y, n)
			if d == 1:
				img.putpixel((x, y), GOLD_LIGHT)
			elif d == 2:
				img.putpixel((x, y), GOLD if (x + y) < n - 1 else GOLD_DARK)
	_save(img, "inv_ring_select.png")


# 16x16 trash can: '#' outline, 'o' body, '-' lid highlight, '|' ribs.
TRASH = [
	"................",
	"......####......",
	"......#..#......",
	"..############..",
	"..#----------#..",
	"..############..",
	"...#oo|oo|oo#...",
	"...#oo|oo|oo#...",
	"...#oo|oo|oo#...",
	"...#oo|oo|oo#...",
	"...#oo|oo|oo#...",
	"...#oo|oo|oo#...",
	"...#oo|oo|oo#...",
	"....#o|oo|o#....",
	"....########....",
	"................",
]

# 18x18 shield: '#' outline, 'o' body, '-' highlight, 'x' shadow.
SHIELD = [
	"..................",
	"..##############..",
	"..#------------#..",
	"..#-oooooooooox#..",
	"..#-oooooooooox#..",
	"..#-oooooooooox#..",
	"..#-oooooooooox#..",
	"..#-oooooooooox#..",
	"..#-oooooooooox#..",
	"..#-oooooooooox#..",
	"...#-ooooooooxx#..",
	"...#-oooooooox#...",
	"....#-ooooooxx#...",
	".....#-ooooxx#....",
	"......#-oox#......",
	".......#xx#.......",
	"........##........",
	"..................",
]


def _from_rows(rows: list, palette: dict) -> Image.Image:
	h = len(rows)
	w = len(rows[0])
	img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	for y, row in enumerate(rows):
		assert len(row) == w, "row %d is %d wide, expected %d" % (y, len(row), w)
		for x, ch in enumerate(row):
			if ch in palette:
				img.putpixel((x, y), palette[ch])
	return img


def make_trash() -> None:
	pal = {
		"#": (60, 60, 78, 255),
		"o": (196, 198, 214, 255),
		"-": (236, 238, 248, 255),
		"|": (140, 142, 160, 255),
	}
	_save(_from_rows(TRASH, pal), "icon_trash.png")


def make_defense() -> None:
	pal = {
		"#": (34, 36, 52, 255),
		"o": (168, 176, 196, 255),
		"-": (226, 232, 244, 255),
		"x": (116, 122, 146, 255),
	}
	_save(_from_rows(SHIELD, pal), "icon_defense.png")


def main() -> int:
	os.makedirs(OUT, exist_ok=True)
	make_slot()
	make_ring_hover()
	make_ring_select()
	make_trash()
	make_defense()
	return 0


if __name__ == "__main__":
	sys.exit(main())
