class_name ArtMouth
extends RefCounted
## The Mouth enemies, drawn procedurally (sheet px, feet origin, facing +x).

const E := preload("enemy_painter.gd")
const H := preload("rig_humanoid.gd")

const VOID := Color("#b080f0")

const PAL := {
	"pale_echo": [Color("#7898a8"), Color("#b0d8d8"), Color("#e0f0f0")],
	"unmade_man": [Color("#807078"), Color("#d8c8b0"), Color("#f0e0c8")],
	"afterimage": [Color("#809098"), Color("#b8c8b8"), Color("#e0e8d0")],
	"smiling_sheet": [Color("#b89890"), Color("#e8e0c0"), Color("#fff8e0")],
	"voidwarden": [Color("#181028"), Color("#403858"), Color("#b080f0")],
	"silent_archivist": [Color("#281040"), Color("#683880"), Color("#c090f0")],
	"hollow_paladin": [Color("#282840"), Color("#606880"), Color("#a0a8c0")],
	"shattered_expeditioner": [Color("#101020"), Color("#282838"), Color("#b080f0")],
}

static var _S := {}


static func draw(id: String, p: EnemyPainter, a: Dictionary) -> void:
	match id:
		"pale_echo":
			_pale_echo(p, a)
		"unmade_man":
			_unmade_man(p, a)
		"afterimage":
			_afterimage(p, a)
		"smiling_sheet":
			_smiling_sheet(p, a)
		"voidwarden":
			_voidwarden(p, a)
		"silent_archivist":
			_silent_archivist(p, a)
		"hollow_paladin":
			_hollow_paladin(p, a)
		"shattered_expeditioner":
			_shattered(p, a)


static func _st(id: String) -> Dictionary:
	if not _S.has(id):
		_S[id] = _make(id)
	return _S[id]


static func _make(id: String) -> Dictionary:
	var s := {}
	match id:
		"pale_echo":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 5.6, "tw": 11.0, "ww": 8.5, "aw": 2.4, "lw": 2.6, "st": 1.6, "hunch": 0.0, "neck": -0.5,
				"skin": Color(0.72, 0.86, 0.9, 0.9), "top": Color(0.7, 0.85, 0.9, 0.9), "top2": Color(0.72, 0.86, 0.9, 0.9),
				"pants": Color(0.66, 0.82, 0.88, 0.9), "boot": Color(0.62, 0.78, 0.86, 0.9), "glove": Color(0.74, 0.88, 0.92, 0.9),
				"head": "blank", "eye": null, "atk": "punch", "footL": 2.6,
			})
		"unmade_man":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 5.2, "tw": 10.0, "ww": 7.5, "aw": 2.0, "lw": 2.2, "st": 2.6, "hunch": 0.04,
				"skin": Color("#e2d0b6"), "top": Color("#dccab0"), "top2": Color("#e2d0b6"), "pants": Color("#d4c2a8"), "boot": Color("#c8b49a"),
				"glove": Color("#e8d6bc"), "head": "blank", "eye": Color("#8a7a70"), "atk": "punch", "footL": 2.6,
			})
		"afterimage":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 5.4, "tw": 11.0, "ww": 8.5, "aw": 2.2, "lw": 2.4, "st": 2.0, "hunch": 0.0,
				"skin": Color("#c0d0bc"), "top": Color("#b8c8b4"), "top2": Color("#c0d0bc"), "pants": Color("#b0c0ac"), "boot": Color("#98a898"),
				"glove": Color("#c8d8c4"), "head": "blank", "eye": Color("#506060"), "atk": "punch", "footL": 2.6,
			})
		"smiling_sheet":
			s = {"x": {
				"sheet": E.prep(E.S([-12, -2, -13, -18, -10, -30, -2, -36, 7, -34, 12, -26, 13, -12, 14, -2, 10, 1, 7, -2, 3, 1, -1, -2, -5, 1, -9, -2], 2), 0.12, 0.5),
				"arm": E.prep(E.S([0, 2, 4, -3, 8, -6, 10, -4, 7, 0, 2, 5], 2)),
				"eye": E.flat(E.ellP(0, 0, 1.0, 1.5, 0, 10)),
				"smile": E.SO([-3, 0, 0, 2.2, 3, 0], 1),
				"blush": E.flat(E.ellP(0, 0, 1.6, 0.8, 0, 10)),
				"fold": E.SO([-6, -24, -7, -12, -5, -3], 1), "fold2": E.SO([3, -20, 5, -10, 4, -2], 1),
			}}
		"voidwarden":
			s = H.style({
				"leg": 19.0, "torso": 15.0, "headR": 5.4, "tw": 13.0, "ww": 10.0, "aw": 2.6, "lw": 2.8, "ua": 8.0, "fa": 8.0, "st": 3.6, "hunch": 0.04,
				"torsoShape": "barrel", "skin": Color("#2a2440"), "top": Color("#2a2440"), "top2": Color("#342c4e"), "pants": Color("#221c36"),
				"boot": Color("#18142a"), "glove": Color("#342c4e"), "belt": Color("#1a1428"), "buckle": VOID,
				"head": "helm", "hat": Color("#2e2848"), "eye": VOID, "eyeGlow": 1,
				"atk": "thrust", "wF": "spear", "wLen": 1.35, "wpnC": Color("#2a2238"), "bladeC": Color("#6a50a0"), "swooshC": Color("#d8c0ff"),
			})
			s.x = {"rune": E.V([0, -12, -2, -9, 0, -6, 2, -9, 0, -12])}
		"silent_archivist":
			s = H.style({
				"leg": 15.0, "torso": 14.0, "headR": 6.0, "tw": 15.0, "ww": 12.0, "aw": 2.4, "ua": 7.5, "fa": 7.5, "st": 3.0, "hunch": 0.1,
				"robe": 2, "rw": 28.0, "tatter": 2.2, "robeC": Color("#5a2c74"), "top": Color("#5a2c74"), "top2": Color("#4c2464"),
				"skin": Color("#a088b0"), "glove": Color("#a088b0"), "boot": Color("#1a0c28"),
				"head": "hood", "hood": Color("#663484"), "hoodPeak": 0.9, "faceC": Color("#0c0614"), "eye": Color("#e0b0ff"), "eyeGlow": 1,
				"atk": "cast", "wF": "book", "magic": Color("#c080f0"), "fx": "void", "castAt": "front", "bookC": Color("#3a1e50"),
				"pose": {"rest": [0.55, 0.45, -0.1, 0.8, 0.0, 1.6, 0.08, 0.05], "wind": [0.95, -0.15, 0.3, 0.3, 0.0, 1.6, 0.06, 0.1], "atk": [1.0, -0.05, 0.4, 0.3, 0.0, 1.6, 0.12, 0.1]},
			})
			var t := []
			for i in 6:
				var x0 := -12.0 + i * 4.8
				t.append(E.SO([x0, -14.0 + absf(i - 2.5) * 2.0, x0 + sin(i * 1.3) * 4.0, -8.0, x0 + cos(i * 0.7) * 5.0, -2.0, x0 - 3.0 + i, 1.0], 2))
			s.x = {"tent": t, "page": E.prep(E.V([-2.4, -3, 2.4, -3.4, 2.6, 3, -2.2, 3.2])), "lines": E.V([-1.4, -1.5, 1.4, -1.7]), "trim": E.SO([-12, -2, 0, -1, 12, -2], 1)}
		"hollow_paladin":
			s = H.style({
				"leg": 18.0, "torso": 17.0, "headR": 5.8, "tw": 20.0, "ww": 14.0, "aw": 3.4, "lw": 3.4, "ua": 9.0, "fa": 9.0, "st": 4.6, "hunch": 0.1,
				"torsoShape": "barrel", "skin": Color("#4a5268"), "top": Color("#4a5268"), "top2": Color("#5a6278"), "pants": Color("#3c4458"),
				"boot": Color("#2e3446"), "glove": Color("#626a80"), "belt": Color("#2a2a3a"), "buckle": Color("#a0a8c0"),
				"head": "helm", "hat": Color("#525a72"), "eye": Color("#c0c8e0"), "eyeGlow": 1, "plume": null,
				"atk": "slam1", "wF": "mace", "wLen": 1.7, "wpnC": Color("#3a3a4a"), "wpnM": Color("#6a7088"),
			})
			s.x = {"tabard": E.prep(E.S([-5, -14, 5, -14.5, 6, 2, 0, 6, -6, 2], 1)), "cross": E.V([0, -12, 0, -2, -3, -8, 3, -8]),
				"pad": E.prepb(E.S([-5, 3, -4.5, -4, 4, -5, 6, 0.5, 0, 4.5], 1)), "hole": E.flat(E.ellP(0, 0, 2.6, 2.0, 0, 14))}
		"shattered_expeditioner":
			s = H.style({
				"leg": 20.0, "torso": 15.0, "headR": 5.2, "tw": 11.0, "ww": 8.0, "aw": 2.2, "lw": 2.4, "ua": 8.0, "fa": 8.0, "st": 2.8, "hunch": 0.06,
				"skin": Color("#1e1e2c"), "top": Color("#1c1c2a"), "top2": Color("#22222e"), "pants": Color("#181826"), "boot": Color("#101018"),
				"glove": Color("#262634"), "belt": Color("#2a2420"), "buckle": Color("#5a5060"),
				"head": "face", "eye": VOID, "eyeGlow": 1, "atk": "swing", "wF": "kris", "bladeC": Color("#6a5a8a"), "wLen": 1.2,
				"swooshC": Color("#e0d0ff"),
			})
			var shards := []
			for i in 6:
				shards.append(E.flat(E.V([-1.2 - E.hr(i) * 1.2, 0, 0, -1.8 - E.hr(i * 2.0) * 1.6, 1.4 + E.hr(i * 3.0), 0.4, 0, 1.4])))
			s.x = {"shards": shards, "cracks": [E.V([-2, -14, 1, -10, -1, -6, 2, -2]), E.V([3, -12, 4, -8])], "pack": E.prepb(E.rrP(-4, -12, 6, 10, 1.6))}
	return s


static func _float(p: EnemyPainter, a: Dictionary, amp: float) -> void:
	p.tl(0, -4.0 + sin(float(a.gt) * 2.2) * amp)


# ------------------------------------------------------------------ pale_echo
static func _pale_echo(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("pale_echo")
	p.push()
	_float(p, a, 1.5)
	var b2 := a.duplicate()
	if a.st == "move":
		b2.st = "idle"
	H.draw(p, b2, s)
	p.pop()
	RigFx.motes(p, a, -6.0, 6.0, -4.0, 26.0, Color("#d0f0f0"), 5, 0.6)


# ------------------------------------------------------------------ unmade_man
static func _unmade_man(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("unmade_man")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot + sin(float(a.gt) * 0.7) * 0.06)
	RigHeads.draw(p, a, s)
	# the barest suggestion of a face
	p.seg(1.6, 2.4, 3.6, 2.2, Color("#9a8a7e"), 0.5)
	p.seg(4.2, -0.4, 4.6, 1.2, Color("#c8b6a0"), 0.6)
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ afterimage
static func _afterimage(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("afterimage")
	var gt: float = a.gt
	var b2 := a.duplicate()
	if a.st == "move":
		b2.st = "idle"
	var jit := 2.0 + (4.0 if a.st == "windup" or a.st == "attack" else 0.0)
	# ghost copies lagging behind, out of sync
	var top: Color = s.top
	var oa := p.alpha
	for i in 2:
		var j := float(i + 1)
		var off := Vector2(-jit * j + sin(gt * 13.0 + i * 2.0) * 1.2, sin(gt * 9.0 + i) * 1.0)
		var c := a.duplicate()
		c.st = b2.st
		c.gt = gt - 0.12 * j
		p.push()
		_float(p, a, 1.5)
		p.tl(off.x, off.y)
		p.alpha = oa * 0.35 / j
		H.draw(p, c, s)
		p.alpha = oa
		p.pop()
	p.push()
	_float(p, a, 1.5)
	H.draw(p, b2, s)
	# glitch slices
	if fposmod(gt * 3.0, 1.0) < 0.15:
		p.fill(E.V([-8, -24, 10, -24, 10, -22.6, -8, -22.6]), Color(0.75, 0.85, 0.8, 0.8))
		p.fill(E.V([-6, -13, 12, -13, 12, -12, -6, -12]), Color(0.55, 0.65, 0.62, 0.8))
	p.pop()
	s.top = top


# ------------------------------------------------------------------ smiling_sheet
static func _smiling_sheet(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("smiling_sheet").x
	var gt: float = a.gt
	var lean := 0.0
	if a.st == "attack":
		lean = 0.3 * sin(float(a.k) * PI)
	p.push()
	_float(p, a, 2.0)
	p.rot(lean)
	p.push()
	p.skew(sin(gt * 2.4) * 0.06)
	p.shp(x.sheet, Color("#ebe2c4"))
	p.line(x.fold, Color("#cbbf9e"), 0.8)
	p.line(x.fold2, Color("#cbbf9e"), 0.8)
	p.pop()
	# waving arm
	p.push()
	p.tl(9.0, -22.0)
	p.rot(-0.4 + sin(gt * 6.0) * 0.35)
	p.shp(x.arm, Color("#e8dfc0"))
	p.pop()
	var blink := 1.0 if fposmod(gt + 0.7, 3.1) > 0.12 else 0.15
	for ex in [2.0, 6.5]:
		p.push()
		p.tl(ex, -24.0)
		p.sc(1.0, blink)
		p.shf(x.eye, Color("#2a2018"))
		p.pop()
	p.push()
	p.tl(4.4, -19.5)
	var grin := 1.0 + (0.6 if a.st == "windup" or a.st == "attack" else 0.0)
	p.sc(1.0, grin)
	p.line(x.smile, Color("#2a2018"), 0.7)
	p.pop()
	p.push()
	p.tl(-0.5, -20.5)
	p.shf(x.blush, Color(0.9, 0.6, 0.55, 0.5))
	p.pop()
	p.pop()


# ------------------------------------------------------------------ voidwarden
static func _voidwarden(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("voidwarden")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.line(s.x.rune, E.al(VOID, 0.6 + 0.4 * sin(float(a.gt) * 3.0)), 0.8)
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	RigFx.motes(p, a, -8.0, 8.0, -10.0, 30.0, VOID, 4, 0.6)


# ------------------------------------------------------------------ silent_archivist
static func _silent_archivist(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("silent_archivist")
	var gt: float = a.gt
	var P := H.pose(a, s)
	# pages orbiting
	for i in 3:
		var q := gt * 0.8 + TAU * i / 3.0
		if sin(q) < 0.0:
			_page(p, s, Vector2(cos(q) * 16.0, -30.0 + sin(q) * 5.0), q)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x + P.sway * 0.4, 0)
	for i in s.x.tent.size():
		p.push()
		p.skew(sin(gt * 1.8 + i) * 0.08)
		p.oline(s.x.tent[i], Color("#7a4a94"), 1.1)
		p.pop()
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	for i in 3:
		var q := gt * 0.8 + TAU * i / 3.0
		if sin(q) >= 0.0:
			_page(p, s, Vector2(cos(q) * 16.0, -30.0 + sin(q) * 5.0), q)


static func _page(p: EnemyPainter, s: Dictionary, at: Vector2, q: float) -> void:
	p.push()
	p.tl(at.x, at.y)
	p.rot(sin(q * 1.3) * 0.4)
	p.sc(0.4 + 0.6 * absf(cos(q)), 1.0)
	p.shp(s.x.page, Color("#e8dcc4"))
	p.line(s.x.lines, Color("#8a6aa0"), 0.4)
	p.pop()


# ------------------------------------------------------------------ hollow_paladin
static func _hollow_paladin(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("hollow_paladin")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shp(s.x.tabard, Color("#3a3e56"))
	p.line(s.x.cross, Color("#8890a8"), 1.0)
	# hollow: a hole straight through the breastplate
	p.push()
	p.tl(1.0, -12.0)
	p.shf(s.x.hole, Color("#0a0a12"))
	p.pop()
	p.pop()
	p.push()
	p.tl(P.shB.x, P.shB.y)
	p.shp(s.x.pad, Color("#465068"))
	p.pop()
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.shF.x, P.shF.y)
	p.shp(s.x.pad, Color("#58607a"))
	p.pop()
	H.draw_front(p, a, s, P)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 12.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#8a8a9a"), 7, 16.0)


# ------------------------------------------------------------------ shattered_expeditioner
static func _shattered(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("shattered_expeditioner")
	var gt: float = a.gt
	var P := H.pose(a, s)
	p.push()
	p.tl(P.shB.x - 2.0, P.shB.y + 1.0)
	p.shp(s.x.pack, Color("#2a2620"))
	p.pop()
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	for c in s.x.cracks:
		p.line(c, E.al(VOID, 0.7), 0.7)
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	# fragments of him drifting loose
	for i in s.x.shards.size():
		var u := fposmod(gt * 0.35 + E.hr(i * 3.3), 1.0)
		var bx := lerpf(-8.0, 8.0, E.hr(i * 5.1))
		var by := lerpf(-40.0, -10.0, E.hr(i * 2.7))
		p.push()
		p.tl(bx + u * 8.0 + 6.0, by - u * 10.0)
		p.rot(u * 4.0 + i)
		p.shf(s.x.shards[i], E.al(Color("#262636"), 1.0 - u))
		p.pop()
