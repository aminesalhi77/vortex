#!/usr/bin/env python3
# ============================================================
#	make_rail_art.py — every PNG of the rails pack, procedurally.
#
#	Same contract as make_wall_tiles.py: deterministic (no RNG, a position
#	hash drives every speck of grain and rust), re-runnable, writes straight
#	into assets/, prints each file it wrote. Never hand-edit an output; change
#	this script and run it again.
#
#	HD: rails and carts are drawn at HD = 3 texels per world pixel (the player
#	rig is 1.5x; carts and rails are the hero art of this pack, so they get
#	twice that), supersampled SS = 4x on top and downsampled with a
#	premultiplied Lanczos filter, then given the house outline: dark navy
#	#1a1a2e, 2 texels (~0.67 world px) so it reads as the 1 px outline of the
#	pixel-art sprites at the game's default zoom.
#
#	Outputs
#	  assets/sprites/rails/rails_hd.png        6 rows x 5 cols of 48x72 cells
#	  assets/sprites/minecarts/<id>_back.png    120x84  far rim + interior
#	  assets/sprites/minecarts/<id>_front.png   120x84  near wall, lamp, trim
#	  assets/sprites/minecarts/<id>_wheel.png   30x30   one wheel (rotates)
#	  assets/items/<id>.png                     32x32   icons (carts + rail items)
#	  cline_tasks_rails/06_assets/preview_*.png  review sheets (not loaded)
#
#	Usage:  python3 cline_tasks/art_tools/make_rail_art.py [--root <project>]
#	Needs:  pillow, numpy
# ============================================================

import argparse
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HD = 3			# texels per world pixel
SS = 4			# supersampling on top of HD
K = HD * SS		# canvas units per world pixel
OUTLINE = (26, 26, 46)
OUTLINE_PX = 2

# ------------------------------------------------------------
#	Deterministic noise
# ------------------------------------------------------------

def h32(x, y, salt):
	h = (x * 374761393 + y * 668265263 + salt * 1274126177) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1103515245) & 0xFFFFFFFF
	h ^= h >> 16
	return h & 0xFFFFFFFF


def h01(x, y, salt):
	return h32(x, y, salt) / 4294967296.0


def value_noise(w, h, cell, salt):
	"""Smooth value noise in [0,1], w x h, lattice every `cell` px."""
	gx = w // cell + 2
	gy = h // cell + 2
	lat = np.array([[h01(i, j, salt) for i in range(gx)] for j in range(gy)], dtype=np.float32)
	ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
	fx = xs / cell
	fy = ys / cell
	ix = fx.astype(int)
	iy = fy.astype(int)
	tx = fx - ix
	ty = fy - iy
	tx = tx * tx * (3 - 2 * tx)
	ty = ty * ty * (3 - 2 * ty)
	a = lat[iy, ix]
	b = lat[iy, ix + 1]
	c = lat[iy + 1, ix]
	d = lat[iy + 1, ix + 1]
	return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def hexc(s, a=255):
	s = s.lstrip("#")
	return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def mix(c1, c2, t):
	return tuple(int(round(c1[i] * (1 - t) + c2[i] * t)) for i in range(len(c1)))


def shade(c, f):
	return (max(0, min(255, int(c[0] * f))), max(0, min(255, int(c[1] * f))), max(0, min(255, int(c[2] * f))), c[3] if len(c) > 3 else 255)


# ------------------------------------------------------------
#	Canvas: world-pixel coordinates, supersampled RGBA float buffer
# ------------------------------------------------------------

class Canvas:
	def __init__(self, w_world, h_world, ox_world, oy_world):
		self.ww = w_world
		self.hw = h_world
		self.ox = ox_world
		self.oy = oy_world
		self.W = int(round(w_world * K))
		self.H = int(round(h_world * K))
		self.buf = np.zeros((self.H, self.W, 4), dtype=np.float32)

	def p(self, x, y):
		return ((x + self.ox) * K, (y + self.oy) * K)

	def mask_poly(self, pts):
		m = Image.new("L", (self.W, self.H), 0)
		ImageDraw.Draw(m).polygon([self.p(x, y) for x, y in pts], fill=255)
		return np.asarray(m, dtype=np.float32) / 255.0

	def mask_ellipse(self, cx, cy, rx, ry):
		m = Image.new("L", (self.W, self.H), 0)
		a = self.p(cx - rx, cy - ry)
		b = self.p(cx + rx, cy + ry)
		ImageDraw.Draw(m).ellipse([a, b], fill=255)
		return np.asarray(m, dtype=np.float32) / 255.0

	def mask_line(self, pts, width):
		m = Image.new("L", (self.W, self.H), 0)
		ImageDraw.Draw(m).line([self.p(x, y) for x, y in pts], fill=255, width=max(1, int(round(width * K))), joint="curve")
		return np.asarray(m, dtype=np.float32) / 255.0

	def mask_rect(self, x0, y0, x1, y1):
		return self.mask_poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])

	# A colour layer through a mask. `color` is RGBA or an (H, W, 4) array.
	def fill(self, mask, color, alpha=1.0):
		if isinstance(color, np.ndarray):
			col = color.astype(np.float32)
		else:
			col = np.zeros((self.H, self.W, 4), dtype=np.float32)
			col[...] = color
		a = mask[..., None] * (col[..., 3:4] / 255.0) * alpha
		self.buf[..., :3] = self.buf[..., :3] * (1 - a) + col[..., :3] * a
		self.buf[..., 3:4] = self.buf[..., 3:4] * (1 - a) + 255.0 * a

	# Multiply-darken / screen-lighten inside a mask (keeps alpha).
	def tone(self, mask, factor):
		f = 1.0 + (factor - 1.0) * mask[..., None]
		self.buf[..., :3] = np.clip(self.buf[..., :3] * f, 0, 255)

	def vgrad(self, c_top, c_bot, y_top, y_bot):
		ys = (np.arange(self.H, dtype=np.float32) / K) - self.oy
		t = np.clip((ys - y_top) / max(y_bot - y_top, 1e-3), 0, 1)[:, None, None]
		a = np.array(c_top, dtype=np.float32)
		b = np.array(c_bot, dtype=np.float32)
		g = a * (1 - t) + b * t
		return np.broadcast_to(g, (self.H, self.W, 4)).copy()

	def noise(self, cell_world, salt):
		return value_noise(self.W, self.H, max(1, int(cell_world * K)), salt)

	def to_image(self, outline=True):
		img = self.buf.copy()
		# Premultiply, downsample, un-premultiply: no dark fringes on the edges.
		a = img[..., 3:4] / 255.0
		pre = np.concatenate([img[..., :3] * a, img[..., 3:4]], axis=2)
		pim = Image.fromarray(np.clip(pre, 0, 255).astype(np.uint8), "RGBA")
		small = pim.resize((self.W // SS, self.H // SS), Image.LANCZOS)
		arr = np.asarray(small, dtype=np.float32)
		al = arr[..., 3:4] / 255.0
		rgb = np.where(al > 0.004, arr[..., :3] / np.maximum(al, 0.004), 0)
		out = np.concatenate([np.clip(rgb, 0, 255), arr[..., 3:4]], axis=2)
		if outline:
			out = add_outline(out)
		return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def add_outline(arr):
	alpha = arr[..., 3] / 255.0
	solid = (alpha > 0.35).astype(np.uint8) * 255
	m = Image.fromarray(solid, "L")
	grown = m.filter(ImageFilter.MaxFilter(OUTLINE_PX * 2 + 1))
	g = np.asarray(grown, dtype=np.float32) / 255.0
	ring = np.clip(g - alpha, 0, 1)
	out = arr.copy()
	for i in range(3):
		out[..., i] = out[..., i] * (1 - ring) + OUTLINE[i] * ring
	out[..., 3] = np.maximum(arr[..., 3], ring * 255)
	# Darken the outermost texel of the art itself so the edge reads crisp.
	inner = np.asarray(m.filter(ImageFilter.MinFilter(3)), dtype=np.float32) / 255.0
	edge = np.clip(alpha - inner, 0, 1) * 0.55
	for i in range(3):
		out[..., i] = out[..., i] * (1 - edge) + OUTLINE[i] * edge
	return out


def save(img, path, written):
	os.makedirs(os.path.dirname(path), exist_ok=True)
	img.save(path)
	written.append(path)


# ============================================================
#	Rails
# ============================================================
# Cell canvas: 16 wide, 24 tall world px; the tile square is the bottom 16 rows
# (canvas y 8..24 = cell y 0..16). Rail head top at RAIL_TOP = 4 px above the
# cell bottom; a ramp's high end pokes 4 px above the cell, which is why the
# canvas is taller than the tile.
CELL_W = 16
CELL_H = 24
TOP_PAD = 8
RAIL_TOP = 4.0
RAIL_H = 3.0
TIE_H = 2.8

STEEL = {"head": hexc("#c9ccd2"), "web": hexc("#7b808a"), "foot": hexc("#4d525c")}
RUST = {"head": hexc("#b9876a"), "web": hexc("#8a4a28"), "foot": hexc("#4e2c1d")}
TIE = hexc("#7a5232")
TIE_DARK = hexc("#4f331f")
TIE_RUST = hexc("#5f4630")


def rail_y(shape, u):
	"""Canvas-space y (cell coordinates, 0 = cell top) of the rail head top at u."""
	if shape == "flat":
		h = RAIL_TOP
	elif shape == "ramp_e":
		h = RAIL_TOP + 16 * u
	else:
		h = RAIL_TOP + 16 * (1 - u)
	return 16 - h


def new_cell():
	return Canvas(CELL_W, CELL_H, 0, TOP_PAD)


def draw_tie(cv, cx, shape, wood, salt, broken=False):
	"""One sleeper centred on x = cx, perpendicular to the rail."""
	u = cx / 16.0
	y = rail_y(shape, u) + RAIL_H
	ang = 0.0 if shape == "flat" else (-45.0 if shape == "ramp_e" else 45.0)
	half_w = 3.0
	depth = TIE_H if shape == "flat" else TIE_H + 0.6
	ca = math.cos(math.radians(ang))
	sa = math.sin(math.radians(ang))
	pts = []
	for dx, dy in [(-half_w, -0.6), (half_w, -0.6), (half_w, depth), (-half_w, depth)]:
		pts.append((cx + dx * ca - dy * sa, y + dx * sa + dy * ca))
	if broken:
		pts[1] = ((pts[0][0] + pts[1][0]) * 0.5 + 0.6, (pts[0][1] + pts[1][1]) * 0.5)
		pts[2] = ((pts[3][0] + pts[2][0]) * 0.5 + 0.2, (pts[3][1] + pts[2][1]) * 0.5)
	m = cv.mask_poly(pts)
	cv.fill(m, wood)
	n = cv.noise(0.7, salt)
	grain = (n > 0.62).astype(np.float32) * m
	cv.tone(grain, 0.72)
	# Lit top edge, shaded underside.
	top = cv.mask_line([pts[0], pts[1]], 0.5) * m
	cv.tone(top, 1.25)
	bot = cv.mask_line([pts[3], pts[2]], 0.6) * m
	cv.tone(bot, 0.6)
	# Spike heads where the rail foot sits on the tie.
	for sx in (-1.4, 1.4):
		px = cx + sx * ca + 0.2 * sa
		py = y + sx * sa - 0.1
		cv.fill(cv.mask_ellipse(px, py, 0.55, 0.45), hexc("#3a3d44"))
		cv.fill(cv.mask_ellipse(px - 0.15, py - 0.15, 0.22, 0.18), hexc("#9aa0aa"))


def draw_rail_bar(cv, shape, metal, salt, rust_amount=0.0, x0=-0.5, x1=16.5):
	"""The rail: head, web and foot as three stacked bands along the slope."""
	steps = 48
	def band(off0, off1):
		top = []
		bot = []
		for i in range(steps + 1):
			x = x0 + (x1 - x0) * i / steps
			u = x / 16.0
			if shape == "flat":
				y = rail_y("flat", 0)
			else:
				y = 16 - (RAIL_TOP + (16 * u if shape == "ramp_e" else 16 * (1 - u)))
			top.append((x, y + off0))
			bot.append((x, y + off1))
		return top + bot[::-1]
	k = 1.0 if shape == "flat" else 1.18
	head = cv.mask_poly(band(0.0, 1.35 * k))
	web = cv.mask_poly(band(1.35 * k, 2.1 * k))
	foot = cv.mask_poly(band(2.1 * k, RAIL_H * k))
	cv.fill(foot, metal["foot"])
	cv.fill(web, metal["web"])
	cv.fill(head, metal["head"])
	# Polished running surface and a cool reflection on the head.
	shine = cv.mask_poly(band(0.0, 0.32 * k))
	cv.fill(shine, (255, 255, 255, 140 if rust_amount < 0.5 else 40))
	# Fishplate joint mid-cell: a darker plate with two bolts.
	jx = 8.0
	ju = jx / 16.0
	jy = rail_y(shape, ju)
	plate = cv.mask_rect(jx - 1.6, jy + 0.9 * k, jx + 1.6, jy + 2.1 * k) * ((head + web + foot) > 0)
	cv.fill(plate, shade(metal["web"], 0.8))
	for bx in (jx - 0.9, jx + 0.9):
		by = rail_y(shape, bx / 16.0) + 1.45 * k
		cv.fill(cv.mask_ellipse(bx, by, 0.32, 0.32), shade(metal["head"], 0.75))
	if rust_amount > 0:
		n = cv.noise(0.9, salt + 7)
		n2 = cv.noise(0.35, salt + 9)
		r = ((n * 0.7 + n2 * 0.3) < rust_amount).astype(np.float32) * ((head + web + foot) > 0)
		cv.fill(r, hexc("#9a4f25"), 0.75)
		pits = ((n2 > 0.8).astype(np.float32)) * r
		cv.tone(pits, 0.55)


def draw_trestle(cv, shape, salt):
	"""Timber post + brace under the high end of a ramp."""
	if shape == "flat":
		return
	hi_x = 13.6 if shape == "ramp_e" else 2.4
	top_y = rail_y(shape, hi_x / 16.0) + RAIL_H + 0.8
	post = cv.mask_rect(hi_x - 1.2, top_y, hi_x + 1.2, 16.0)
	cv.fill(post, TIE_DARK)
	cv.fill(cv.mask_rect(hi_x - 1.2, top_y, hi_x - 0.4, 16.0), shade(TIE, 1.1))
	low_x = 6.0 if shape == "ramp_e" else 10.0
	low_y = rail_y(shape, low_x / 16.0) + RAIL_H + 0.6
	brace = cv.mask_line([(low_x, low_y), (hi_x, 15.4)], 1.0)
	cv.fill(brace, shade(TIE, 0.85))
	n = cv.noise(0.6, salt)
	cv.tone(((n > 0.65).astype(np.float32)) * (post + brace > 0), 0.75)
	cv.fill(cv.mask_rect(hi_x - 1.6, 15.2, hi_x + 1.6, 16.0), hexc("#3b3f47"))


def draw_ballast(cv, salt):
	"""A low bed of grey gravel the ties sit in (flat track only)."""
	bed = cv.mask_poly([(-0.5, 16.0), (16.5, 16.0), (16.5, 15.1), (12.0, 14.7), (4.0, 14.7), (-0.5, 15.1)])
	cv.fill(bed, hexc("#5a5752"))
	n = cv.noise(0.35, salt + 51)
	cv.tone(((n > 0.6).astype(np.float32)) * bed, 1.35)
	cv.tone(((n < 0.3).astype(np.float32)) * bed, 0.65)


def rail_cell(shape, kind):
	cv = new_cell()
	rusted = kind == "rusted"
	metal = RUST if rusted else STEEL
	wood = TIE_RUST if rusted else TIE
	salt = {"flat": 11, "ramp_e": 23, "ramp_w": 37}[shape] + (100 if rusted else 0)
	draw_trestle(cv, shape, salt)
	if shape == "flat":
		draw_ballast(cv, salt)
	for i, tx in enumerate((4.0, 12.0)):
		draw_tie(cv, tx, shape, wood, salt + i, broken=(rusted and i == 1 and shape == "flat"))
	draw_rail_bar(cv, shape, metal, salt, rust_amount=0.55 if rusted else 0.0)
	if rusted:
		# Moss and grit on the ties.
		n = cv.noise(0.5, salt + 31)
		moss = (n > 0.78).astype(np.float32) * cv.mask_rect(0, 12.0, 16, 16)
		cv.fill(moss, hexc("#5e7a3a"), 0.8)
	return cv


def booster_cell(direction):
	cv = rail_cell("flat", "track")
	s = 1 if direction == "e" else -1
	# Drive unit between the ties: a dark housing whose face carries three
	# glowing chevrons pointing the way it pushes.
	box = cv.mask_rect(3.0, 12.2, 13.0, 16.0)
	cv.fill(box, hexc("#2c2f37"))
	cv.fill(cv.mask_rect(3.0, 12.2, 13.0, 12.9), hexc("#6b707c"))
	cv.fill(cv.mask_rect(3.0, 15.3, 13.0, 16.0), hexc("#1d1f25"))
	cv.fill(cv.mask_ellipse(8.0, 14.2, 6.5, 3.0), (255, 170, 60, 45))
	for i, off in enumerate((-3.2, 0.0, 3.2)):
		cx = 8.0 + off * s
		pts = [(cx - 1.5 * s, 12.9), (cx + 0.9 * s, 14.2), (cx - 1.5 * s, 15.5), (cx - 0.6 * s, 14.2)]
		cv.fill(cv.mask_poly(pts), mix(hexc("#ffe08a"), hexc("#ff8a2e"), i / 2.0))
	# Warm light spilling up over the rail head.
	cv.fill(cv.mask_ellipse(8.0, 10.6, 6.0, 1.6), (255, 200, 90, 70))
	return cv


def brake_cell():
	cv = rail_cell("flat", "track")
	# Hazard-striped sleeper and two red brake shoes standing over the rail head.
	stripe = cv.mask_rect(4.6, 13.6, 11.4, 16.0)
	cv.fill(stripe, hexc("#e8c23a"))
	for i in range(5):
		x = 4.6 + i * 1.5
		cv.fill(cv.mask_poly([(x, 16.0), (x + 0.75, 16.0), (x + 1.5, 13.6), (x + 0.75, 13.6)]) * stripe, hexc("#25252b"))
	for x in (2.2, 10.6):
		shoe = cv.mask_poly([(x, 9.4), (x + 3.2, 9.4), (x + 3.4, 12.8), (x - 0.2, 12.8)])
		cv.fill(shoe, hexc("#c4372f"))
		cv.fill(cv.mask_rect(x, 9.4, x + 3.2, 10.1), hexc("#ff8a7a"))
		cv.fill(cv.mask_rect(x + 0.4, 11.6, x + 2.8, 12.8), hexc("#7e1f1a"))
		cv.fill(cv.mask_ellipse(x + 1.6, 11.0, 0.45, 0.45), hexc("#f2efe6"))
	return cv


def bumper_cell(stop_east):
	cv = rail_cell("flat", "track")
	# Buffer stop: a steel frame on the open end with a striped beam.
	s = 1 if stop_east else -1
	base_x = 12.5 if stop_east else 3.5
	frame = cv.mask_poly([
		(base_x - 2.4 * s, 12.0), (base_x + 2.6 * s, 12.0),
		(base_x + 2.6 * s, -0.5), (base_x + 0.8 * s, -0.5),
	])
	cv.fill(frame, hexc("#565b66"))
	cv.fill(cv.mask_line([(base_x - 2.0 * s, 11.6), (base_x + 1.0 * s, 0.2)], 0.5), hexc("#8f95a1"))
	beam = cv.mask_rect(min(base_x - 1.6 * s, base_x + 2.6 * s), 1.6, max(base_x - 1.6 * s, base_x + 2.6 * s), 5.2)
	cv.fill(beam, hexc("#d23a32"))
	for i in range(4):
		x = min(base_x - 1.6 * s, base_x + 2.6 * s) + i * 1.2
		cv.fill(cv.mask_poly([(x, 5.2), (x + 0.6, 5.2), (x + 1.2, 1.6), (x + 0.6, 1.6)]) * beam, hexc("#f2efe6"))
	pad_x = base_x - 2.2 * s
	cv.fill(cv.mask_ellipse(pad_x, 3.4, 0.9, 1.5), hexc("#2c2d33"))
	cv.fill(cv.mask_rect(base_x - 1.0, 12.0, base_x + 1.0, 16.0) * 0 + cv.mask_rect(base_x + 0.6 * s - 1.0, 12.0, base_x + 0.6 * s + 1.0, 16.0), hexc("#40444d"))
	return cv


def cap_cell(east, kind):
	"""End chock for a rail end with nothing to join (drawn at a flat cell's end;
	RailLayer shifts it up for a ramp's high end)."""
	cv = new_cell()
	metal = RUST if kind == "rusted" else STEEL
	x = 15.0 if east else 1.0
	m = cv.mask_rect(x - 1.1, 10.6, x + 1.1, 15.6)
	cv.fill(m, shade(metal["foot"], 0.9))
	cv.fill(cv.mask_rect(x - 1.1, 10.6, x + 1.1, 11.4), metal["head"])
	cv.fill(cv.mask_ellipse(x, 13.0, 0.4, 0.4), shade(metal["head"], 0.7))
	return cv


def build_rail_sheet(root, written, previews):
	cw = CELL_W * HD
	ch = CELL_H * HD
	sheet = Image.new("RGBA", (cw * 5, ch * 6), (0, 0, 0, 0))
	rows = []
	rows.append([rail_cell("flat", "track"), rail_cell("ramp_e", "track"), rail_cell("ramp_w", "track"),
		cap_cell(False, "track"), cap_cell(True, "track")])
	rows.append([rail_cell("flat", "rusted"), rail_cell("ramp_e", "rusted"), rail_cell("ramp_w", "rusted"),
		cap_cell(False, "rusted"), cap_cell(True, "rusted")])
	rows.append([booster_cell("e")])
	rows.append([booster_cell("w")])
	rows.append([brake_cell()])
	rows.append([bumper_cell(True), bumper_cell(False)])
	cells = {}
	for r, row in enumerate(rows):
		for c, cv in enumerate(row):
			img = cv.to_image()
			sheet.alpha_composite(img, (c * cw, r * ch))
			cells[(r, c)] = img
	save(sheet, os.path.join(root, "assets/sprites/rails/rails_hd.png"), written)
	previews["rails"] = cells
	return cells


# ============================================================
#	Minecarts
# ============================================================
# Cart-local world px: origin = where the wheels touch the rail head, x right,
# y down. Canvas 40 x 28 world px with the origin at (20, 26).
CART_W = 40
CART_H = 28
CART_OX = 20
CART_OY = 26
TUB = [(-17.0, -20.0), (17.0, -20.0), (13.2, -6.2), (-13.2, -6.2)]
WHEEL_R = 4.0
WHEEL_X = 9.5
WHEEL_Y = -4.0


CARTS = {
	"rusty_minecart": {
		"body": "#7d4a2e", "body_hi": "#a8663d", "body_lo": "#4a2a1a", "band": "#6b6560", "rivet": "#9a9086",
		"rim": "#5e5852", "wheel": "#4a4038", "wheel_hi": "#7a6a5a", "style": "rust", "lamp": "#ffb35a",
	},
	"timber_minecart": {
		"body": "#9a6a3a", "body_hi": "#c38f55", "body_lo": "#5e3d20", "band": "#b8693a", "rivet": "#f0b070",
		"rim": "#7a4a26", "wheel": "#6b4a2e", "wheel_hi": "#9a7a5a", "style": "wood", "lamp": "#ffc36a",
	},
	"iron_minecart": {
		"body": "#7f8792", "body_hi": "#b9c1cc", "body_lo": "#4a5059", "band": "#5a616b", "rivet": "#d6dbe2",
		"rim": "#5d646e", "wheel": "#3f444c", "wheel_hi": "#8a919b", "style": "panel", "lamp": "#ffd27a",
	},
	"prospector_minecart": {
		"body": "#34488a", "body_hi": "#5a78c8", "body_lo": "#1f2a52", "band": "#d9a83a", "rivet": "#ffe08a",
		"rim": "#c99a32", "wheel": "#2a2f45", "wheel_hi": "#d9a83a", "style": "trim", "lamp": "#8fe8ff",
	},
	"sporeroot_minecart": {
		"body": "#4d6a3a", "body_hi": "#7d9c58", "body_lo": "#2c3e22", "band": "#3a4a32", "rivet": "#c8e07a",
		"rim": "#384c2c", "wheel": "#33402c", "wheel_hi": "#a2c26a", "style": "spore", "lamp": "#d8ff7a",
	},
	"cinder_minecart": {
		"body": "#2a2230", "body_hi": "#4a3c52", "body_lo": "#150f19", "band": "#3c2f40", "rivet": "#ff9a40",
		"rim": "#3a2c3e", "wheel": "#221a26", "wheel_hi": "#ff8a30", "style": "ember", "lamp": "#ff9a3a",
	},
	"vortex_minecart": {
		"body": "#3a2268", "body_hi": "#6a44b0", "body_lo": "#1d0f3a", "band": "#b07aff", "rivet": "#e6d0ff",
		"rim": "#9a66f0", "wheel": "#241640", "wheel_hi": "#c49aff", "style": "vortex", "lamp": "#c9a0ff",
	},
	"steam_minecart": {
		"body": "#b08a3a", "body_hi": "#e0bb62", "body_lo": "#6a5020", "band": "#5a5e66", "rivet": "#f5dc9a",
		"rim": "#8a6a2a", "wheel": "#3c3f46", "wheel_hi": "#b08a3a", "style": "steam", "lamp": "#ffe08a",
	},
}


def new_cart_canvas():
	return Canvas(CART_W, CART_H, CART_OX, CART_OY)


def cart_back(spec):
	cv = new_cart_canvas()
	lo = hexc(spec["body_lo"])
	# Far rim, a touch higher than the near one: the cart reads as a tub.
	far = cv.mask_poly([(-16.4, -22.2), (16.4, -22.2), (17.2, -19.6), (-17.2, -19.6)])
	cv.fill(far, shade(lo, 0.85))
	cv.fill(cv.mask_rect(-16.0, -22.2, 16.0, -21.5), hexc(spec["rim"]))
	cv.fill(cv.mask_rect(-16.0, -22.2, 16.0, -21.9), (255, 255, 255, 60))
	# Interior shadow between the rims.
	cv.fill(cv.mask_rect(-16.6, -21.5, 16.6, -19.6), (10, 8, 14, 200))
	if spec["style"] == "steam":
		# Chimney and boiler dome at the rear (left, the cart faces right).
		cv.fill(cv.mask_rect(-15.0, -27.0, -11.6, -20.0), hexc("#3c3f46"))
		cv.fill(cv.mask_rect(-15.6, -27.6, -11.0, -26.4), hexc("#5a5e66"))
		cv.fill(cv.mask_rect(-14.6, -27.0, -13.8, -20.4), (255, 255, 255, 50))
	return cv


def _tub_body(cv, spec):
	body = cv.mask_poly(TUB)
	grad = cv.vgrad(hexc(spec["body_hi"]), hexc(spec["body_lo"]), -20.0, -6.0)
	cv.fill(body, grad)
	# Soft ambient occlusion along the lower half and a rim light along the top.
	cv.tone(cv.mask_poly([(-15.4, -12.0), (15.4, -12.0), (13.2, -6.2), (-13.2, -6.2)]), 0.86)
	cv.fill(cv.mask_line([(-16.8, -19.6), (16.8, -19.6)], 0.6) * body, (255, 255, 255, 70))
	return body


def _style_details(cv, spec, body):
	st = spec["style"]
	band = hexc(spec["band"])
	rivet = hexc(spec["rivet"])
	if st == "wood":
		for y in (-16.4, -12.8, -9.4):
			cv.fill(cv.mask_line([(-17, y), (17, y)], 0.35) * body, shade(hexc(spec["body_lo"]), 0.8))
		n = cv.noise(0.5, 401)
		grain = (n > 0.66).astype(np.float32) * body
		cv.tone(grain, 0.82)
		for x in (-9.0, 9.0):
			cv.fill(cv.mask_poly([(x - 1.2, -20), (x + 1.2, -20), (x + 0.9, -6.2), (x - 0.9, -6.2)]) * body, band)
			for y in (-18.0, -13.0, -8.4):
				cv.fill(cv.mask_ellipse(x, y, 0.45, 0.45), rivet)
	elif st == "panel" or st == "rust":
		for x in (-6.0, 6.0):
			cv.fill(cv.mask_line([(x * 1.08, -19.6), (x * 0.86, -6.4)], 0.4) * body, shade(band, 0.75))
		for x in (-16.0, -7.0, 7.0, 16.0):
			for y in (-18.2, -9.0):
				xx = x * (0.86 + 0.14 * (-(y) - 6.2) / 13.8)
				cv.fill(cv.mask_ellipse(xx * 0.97, y, 0.42, 0.42) * body, rivet)
				cv.fill(cv.mask_ellipse(xx * 0.97 - 0.12, y - 0.12, 0.16, 0.16) * body, (255, 255, 255, 160))
		if st == "rust":
			n = cv.noise(1.4, 77)
			n2 = cv.noise(0.45, 78)
			rust = ((n * 0.6 + n2 * 0.4) > 0.55).astype(np.float32) * body
			cv.fill(rust, hexc("#b5612c"), 0.7)
			cv.tone(((n2 > 0.82).astype(np.float32)) * body, 0.6)
			# A dent on the side.
			dent = cv.mask_ellipse(5.0, -11.0, 3.0, 1.6) * body
			cv.tone(dent, 0.72)
			cv.fill(cv.mask_line([(2.2, -12.2), (7.6, -12.0)], 0.3) * body, (255, 255, 255, 50))
	elif st == "trim":
		cv.fill(cv.mask_line([(-16.4, -17.8), (16.4, -17.8)], 0.5) * body, band)
		cv.fill(cv.mask_line([(-14.0, -8.0), (14.0, -8.0)], 0.5) * body, band)
		# Crystal inlay diamond in the centre.
		cv.fill(cv.mask_poly([(0, -16.6), (2.6, -13.0), (0, -9.4), (-2.6, -13.0)]), band)
		cv.fill(cv.mask_poly([(0, -15.8), (1.9, -13.0), (0, -10.2), (-1.9, -13.0)]), hexc("#8fe8ff"))
		cv.fill(cv.mask_poly([(0, -15.8), (1.9, -13.0), (0, -13.0)]), (255, 255, 255, 150))
		for x in (-12.0, -7.0, 7.0, 12.0):
			cv.fill(cv.mask_ellipse(x, -13.0, 0.5, 0.5), rivet)
	elif st == "spore":
		n = cv.noise(0.9, 91)
		cv.tone(((n > 0.6).astype(np.float32)) * body, 0.85)
		for x in (-10.0, 0.0, 10.0):
			cv.fill(cv.mask_line([(x * 1.07, -19.6), (x * 0.88, -6.4)], 0.5) * body, band)
		for i, (x, y, r) in enumerate([(-12.0, -11.0, 0.55), (-4.0, -15.0, 0.45), (4.5, -9.0, 0.6), (11.0, -15.5, 0.45), (-1.0, -8.0, 0.35)]):
			cv.fill(cv.mask_ellipse(x, y, r * 2.2, r * 2.2), (200, 255, 120, 60))
			cv.fill(cv.mask_ellipse(x, y, r, r), hexc("#e4ff8a"))
	elif st == "ember":
		cracks = [[(-14.0, -17.0), (-10.0, -14.0), (-11.0, -10.0), (-7.0, -7.5)],
			[(3.0, -19.5), (5.5, -15.0), (3.5, -12.0), (7.0, -8.0)],
			[(10.0, -18.0), (13.0, -13.5), (11.5, -9.0)]]
		for c in cracks:
			cv.fill(cv.mask_line(c, 1.6) * body, (255, 120, 40, 70))
			cv.fill(cv.mask_line(c, 0.55) * body, hexc("#ff9a40"))
			cv.fill(cv.mask_line(c, 0.2) * body, hexc("#fff0a0"))
		for x in (-16.0, 16.0):
			cv.fill(cv.mask_ellipse(x * 0.95, -18.4, 0.5, 0.5), rivet)
	elif st == "vortex":
		cx, cy = 0.0, -13.0
		for t in range(3):
			pts = []
			for i in range(40):
				a = t * 2.094 + i * 0.12
				rr = 0.6 + i * 0.11
				pts.append((cx + math.cos(a) * rr * 1.25, cy + math.sin(a) * rr))
			cv.fill(cv.mask_line(pts, 0.5) * body, hexc("#c49aff"))
		cv.fill(cv.mask_ellipse(cx, cy, 5.2, 4.2) * body, (190, 140, 255, 45))
		cv.fill(cv.mask_line([(-16.4, -18.0), (16.4, -18.0)], 0.4) * body, band)
		cv.fill(cv.mask_line([(-13.8, -7.8), (13.8, -7.8)], 0.4) * body, band)
	elif st == "steam":
		cv.fill(cv.mask_line([(-16.6, -17.6), (16.6, -17.6)], 0.9) * body, band)
		cv.fill(cv.mask_line([(-14.2, -8.6), (14.2, -8.6)], 0.9) * body, band)
		for x in range(-15, 16, 3):
			cv.fill(cv.mask_ellipse(x * 0.98, -17.6, 0.32, 0.32), rivet)
		# Saw-gear emblem.
		gx, gy = -3.0, -12.6
		teeth = []
		for i in range(24):
			a = i * math.pi / 12
			rr = 3.3 if i % 2 == 0 else 2.6
			teeth.append((gx + math.cos(a) * rr, gy + math.sin(a) * rr))
		cv.fill(cv.mask_poly(teeth), hexc("#5a5e66"))
		cv.fill(cv.mask_ellipse(gx, gy, 1.2, 1.2), hexc("#b08a3a"))
		# Pressure gauge.
		cv.fill(cv.mask_ellipse(7.5, -12.8, 2.2, 2.2), hexc("#3c3f46"))
		cv.fill(cv.mask_ellipse(7.5, -12.8, 1.7, 1.7), hexc("#f2ead2"))
		cv.fill(cv.mask_line([(7.5, -12.8), (8.6, -13.8)], 0.25), hexc("#c4372f"))


def _lamp(cv, spec, tier_big):
	"""Headlamp on the front (right) end of the tub."""
	lamp = hexc(spec["lamp"])
	x = 17.6
	y = -15.0
	cv.fill(cv.mask_rect(15.8, y - 0.6, 17.4, y + 0.6), hexc("#3c3f46"))
	housing = cv.mask_poly([(17.0, y - 2.2), (19.4, y - 2.8), (19.4, y + 2.8), (17.0, y + 2.2)])
	cv.fill(housing, hexc("#4a4e58"))
	cv.fill(cv.mask_ellipse(19.4, y, 0.9, 2.4), lamp)
	cv.fill(cv.mask_ellipse(19.4, y - 0.6, 0.4, 0.9), (255, 255, 255, 220))
	if tier_big:
		cv.fill(cv.mask_ellipse(19.6, y, 2.2, 3.6), (lamp[0], lamp[1], lamp[2], 60))


def cart_front(spec, tier):
	cv = new_cart_canvas()
	# Chassis and axle boxes under the tub.
	cv.fill(cv.mask_rect(-14.6, -7.4, 14.6, -4.8), hexc("#2f323a"))
	cv.fill(cv.mask_rect(-14.6, -7.4, 14.6, -6.8), hexc("#5a5f6a"))
	for wx in (-WHEEL_X, WHEEL_X):
		cv.fill(cv.mask_rect(wx - 2.0, -7.0, wx + 2.0, -3.6), hexc("#23262c"))
	body = _tub_body(cv, spec)
	_style_details(cv, spec, body)
	# Rim lip, standing proud of the wall.
	rim = cv.mask_poly([(-18.0, -21.0), (18.0, -21.0), (18.0, -19.0), (-18.0, -19.0)])
	cv.fill(rim, cv.vgrad(shade(hexc(spec["rim"]), 1.35), shade(hexc(spec["rim"]), 0.75), -21.0, -19.0))
	cv.fill(cv.mask_rect(-18.0, -21.0, 18.0, -20.6), (255, 255, 255, 90))
	if spec["style"] in ("trim", "vortex"):
		cv.fill(cv.mask_rect(-18.0, -19.5, 18.0, -19.0), hexc(spec["band"]))
	if spec["style"] == "spore":
		# Little mushrooms growing on the rim.
		for x, h, col in ((-12.0, 2.6, "#b45ad0"), (-9.6, 1.8, "#e08a3a"), (8.0, 2.2, "#b45ad0")):
			cv.fill(cv.mask_rect(x - 0.35, -21.0 - h, x + 0.35, -21.0), hexc("#e8dcc0"))
			cv.fill(cv.mask_ellipse(x, -21.0 - h, 1.4, 0.9), hexc(col))
			cv.fill(cv.mask_ellipse(x - 0.4, -21.3 - h, 0.4, 0.25), (255, 255, 255, 150))
	_lamp(cv, spec, tier >= 3)
	return cv


def cart_wheel(spec):
	cv = Canvas(10, 10, 5, 5)
	rim = hexc(spec["wheel_hi"])
	dark = hexc(spec["wheel"])
	cv.fill(cv.mask_ellipse(0, 0, WHEEL_R, WHEEL_R), shade(dark, 0.8))
	cv.fill(cv.mask_ellipse(0, 0, WHEEL_R - 0.2, WHEEL_R - 0.2), dark)
	ring = cv.mask_ellipse(0, 0, WHEEL_R, WHEEL_R) - cv.mask_ellipse(0, 0, WHEEL_R - 0.9, WHEEL_R - 0.9)
	cv.fill(np.clip(ring, 0, 1), rim)
	for i in range(6):
		a = i * math.pi / 3
		cv.fill(cv.mask_line([(0, 0), (math.cos(a) * (WHEEL_R - 0.8), math.sin(a) * (WHEEL_R - 0.8))], 0.55), shade(rim, 0.85))
	cv.fill(cv.mask_ellipse(0, 0, 1.2, 1.2), rim)
	cv.fill(cv.mask_ellipse(0, 0, 0.5, 0.5), shade(dark, 0.6))
	cv.fill(cv.mask_ellipse(-1.4, -1.8, 1.4, 0.6), (255, 255, 255, 50))
	if spec["style"] in ("ember", "vortex"):
		glow = np.clip(cv.mask_ellipse(0, 0, WHEEL_R, WHEEL_R) - cv.mask_ellipse(0, 0, WHEEL_R - 0.5, WHEEL_R - 0.5), 0, 1)
		cv.fill(glow, (255, 255, 255, 90))
	return cv


TIERS = {"rusty_minecart": 1, "timber_minecart": 1, "iron_minecart": 2, "prospector_minecart": 3,
	"sporeroot_minecart": 4, "cinder_minecart": 5, "vortex_minecart": 6, "steam_minecart": 2}


def build_carts(root, written, previews):
	out = {}
	for cid, spec in CARTS.items():
		back = cart_back(spec).to_image()
		front = cart_front(spec, TIERS[cid]).to_image()
		wheel = cart_wheel(spec).to_image()
		base = os.path.join(root, "assets/sprites/minecarts")
		save(back, os.path.join(base, cid + "_back.png"), written)
		save(front, os.path.join(base, cid + "_front.png"), written)
		save(wheel, os.path.join(base, cid + "_wheel.png"), written)
		out[cid] = (back, front, wheel)
	previews["carts"] = out
	return out


def composite_cart(back, front, wheel, wheel_angle=0.0):
	img = Image.new("RGBA", back.size, (0, 0, 0, 0))
	img.alpha_composite(back)
	img.alpha_composite(front)
	w = wheel.rotate(-wheel_angle, resample=Image.BICUBIC)
	for wx in (-WHEEL_X, WHEEL_X):
		cx = int(round((wx + CART_OX) * HD - w.size[0] / 2))
		cy = int(round((WHEEL_Y + CART_OY) * HD - w.size[1] / 2))
		img.alpha_composite(w, (cx, cy))
	return img


# ============================================================
#	Icons (32x32, the catalog's size)
# ============================================================

def fit_icon(img, pad=1):
	bb = img.getbbox()
	crop = img.crop(bb)
	s = min((32 - 2 * pad) / crop.size[0], (32 - 2 * pad) / crop.size[1])
	w = max(1, int(round(crop.size[0] * s)))
	h = max(1, int(round(crop.size[1] * s)))
	# Downsample in premultiplied space, like the canvas does.
	arr = np.asarray(crop, dtype=np.float32)
	a = arr[..., 3:4] / 255.0
	pre = np.concatenate([arr[..., :3] * a, arr[..., 3:4]], axis=2).astype(np.uint8)
	small = np.asarray(Image.fromarray(pre, "RGBA").resize((w, h), Image.LANCZOS), dtype=np.float32)
	al = small[..., 3:4] / 255.0
	rgb = np.where(al > 0.004, small[..., :3] / np.maximum(al, 0.004), 0)
	# Pixel-art icons have hard edges: snap alpha.
	alpha = np.where(small[..., 3] > 96, 255, 0)
	out = np.concatenate([np.clip(rgb, 0, 255), alpha[..., None]], axis=2).astype(np.uint8)
	icon = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
	icon.alpha_composite(Image.fromarray(out, "RGBA"), ((32 - w) // 2, 32 - pad - h - (32 - 2 * pad - h) // 2))
	# 1 px house outline around the icon silhouette.
	arr2 = np.asarray(icon, dtype=np.float32)
	solid = Image.fromarray((arr2[..., 3] > 0).astype(np.uint8) * 255, "L")
	grown = np.asarray(solid.filter(ImageFilter.MaxFilter(3)), dtype=np.float32) / 255.0
	ring = np.clip(grown - arr2[..., 3] / 255.0, 0, 1)
	for i in range(3):
		arr2[..., i] = arr2[..., i] * (1 - ring) + OUTLINE[i] * ring
	arr2[..., 3] = np.maximum(arr2[..., 3], ring * 255)
	return Image.fromarray(arr2.astype(np.uint8), "RGBA")


def icon_track(cells, row):
	"""Two diagonal track pieces: the ramp art reads as 'track' at icon size."""
	img = Image.new("RGBA", (CELL_W * HD * 2, CELL_H * HD + 16 * HD), (0, 0, 0, 0))
	img.alpha_composite(cells[(row, 1)], (0, 16 * HD))
	img.alpha_composite(cells[(row, 1)], (CELL_W * HD, 0))
	return img


def build_icons(root, written, rail_cells, carts):
	base = os.path.join(root, "assets/items")
	save(fit_icon(icon_track(rail_cells, 0)), os.path.join(base, "minecart_track.png"), written)
	save(fit_icon(rail_cells[(2, 0)], 2), os.path.join(base, "booster_track.png"), written)
	save(fit_icon(rail_cells[(4, 0)], 2), os.path.join(base, "brake_track.png"), written)
	save(fit_icon(rail_cells[(5, 0)], 1), os.path.join(base, "track_bumper.png"), written)
	for cid, (back, front, wheel) in carts.items():
		save(fit_icon(composite_cart(back, front, wheel), 1), os.path.join(base, cid + ".png"), written)


# ============================================================
#	Review sheets (not loaded by the game)
# ============================================================

def build_previews(out_dir, written, rail_cells, carts):
	if not out_dir:
		return
	os.makedirs(out_dir, exist_ok=True)
	# A short railway: flat, climb, peak, booster, brake, bumper, with a cart.
	S = HD
	layout = [  # (col, z, row, col_in_sheet)
		(0, 0, 0, 3), (0, 0, 0, 0), (1, 0, 0, 0), (2, 0, 0, 1), (3, 1, 0, 0), (4, 1, 2, 0), (5, 1, 0, 1), (6, 2, 0, 0),
		(7, 2, 4, 0), (8, 2, 0, 0), (9, 1, 0, 2), (10, 1, 1, 0), (11, 0, 1, 2), (12, 0, 1, 0), (13, 0, 3, 0), (14, 0, 0, 0), (15, 0, 5, 0),
	]
	w = 16 * 16 * S
	h = 7 * 16 * S
	scene = Image.new("RGBA", (w, h), (24, 26, 40, 255))
	ground = ImageDraw.Draw(scene)
	heights = {}
	for col, z, _r, _c in layout:
		heights[col] = max(heights.get(col, -9), z)
	floor_z = {0: 0, 1: 0, 2: 0, 3: 1, 4: 1, 5: 1, 6: 2, 7: 2, 8: 2, 9: 1, 10: 1, 11: 0, 12: 0, 13: 0, 14: 0, 15: 0}
	for col in range(16):
		top = h - (floor_z.get(col, 0) + 1) * 16 * S
		ground.rectangle([col * 16 * S, top, (col + 1) * 16 * S - 1, h], fill=(70, 62, 66, 255))
		ground.line([col * 16 * S, top, (col + 1) * 16 * S - 1, top], fill=(110, 100, 104, 255), width=3)
	for col, z, r, c in layout:
		cell = rail_cells[(r, c)]
		x = col * 16 * S
		y = h - (z + 1) * 16 * S - TOP_PAD * S
		scene.alpha_composite(cell, (x, y))
	# Carts parked along the line.
	for i, (cid, parts) in enumerate(list(carts.items())[:3]):
		cart = composite_cart(*parts, wheel_angle=i * 20)
		col = (1, 8, 14)[i]
		z = floor_z[col]
		x = int(col * 16 * S + 8 * S - CART_OX * S)
		y = int(h - (z + 1) * 16 * S + (16 - RAIL_TOP) * S - CART_OY * S)
		scene.alpha_composite(cart, (x, y))
	scene = scene.resize((w * 2, h * 2), Image.NEAREST)
	p = os.path.join(out_dir, "preview_railway.png")
	scene.save(p)
	written.append(p)
	# All carts in a row, large.
	cw = CART_W * HD
	ch = CART_H * HD
	sheet = Image.new("RGBA", (cw * 4, ch * 2), (24, 26, 40, 255))
	for i, (cid, parts) in enumerate(carts.items()):
		sheet.alpha_composite(composite_cart(*parts), ((i % 4) * cw, (i // 4) * ch))
	sheet = sheet.resize((sheet.size[0] * 2, sheet.size[1] * 2), Image.NEAREST)
	p2 = os.path.join(out_dir, "preview_minecarts.png")
	sheet.save(p2)
	written.append(p2)


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--root", default=os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "..")))
	ap.add_argument("--preview-dir", default="")
	args = ap.parse_args()
	written = []
	previews = {}
	rail_cells = build_rail_sheet(args.root, written, previews)
	carts = build_carts(args.root, written, previews)
	build_icons(args.root, written, rail_cells, carts)
	build_previews(args.preview_dir, written, rail_cells, carts)
	for p in written:
		print(os.path.relpath(p, args.root) if p.startswith(args.root) else p)
	print("%d files" % len(written))


if __name__ == "__main__":
	main()
