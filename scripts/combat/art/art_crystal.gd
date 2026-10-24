class_name ArtCrystal
extends RefCounted
## Crystal Caverns enemies, drawn procedurally (sheet px, feet origin, facing +x).

const E := preload("enemy_painter.gd")
const H := preload("rig_humanoid.gd")
const C := preload("rig_creatures.gd")

const CYAN := Color("#4aaed4")
const MAGENTA := Color("#c44a9c")
const AMETHYST := Color("#8a68b8")

const PAL := {
	"prism_golem": [Color("#203860"), Color("#4aaed4"), Color("#c44a9c")],
	"crystal_brute": [Color("#382070"), Color("#8a68b8"), Color("#c0a8d8")],
	"choral_wisp": [Color("#2a7890"), Color("#60d0e0"), Color("#c0f8f8")],
	"crystal_mage": [Color("#283860"), Color("#4078b8"), Color("#a060d0")],
	"refraction": [Color("#708088"), Color("#e0e0e8"), Color("#ffffff")],
	"shard_thrower": [Color("#282058"), Color("#6a58b0"), Color("#b098e0")],
	"prism_caller": [Color("#306878"), Color("#48c8d0"), Color("#a0f0f0")],
	"crystal_queen": [Color("#302838"), Color("#a060c0"), Color("#f0a0e0")],
	"crystal_spider": [Color("#181030"), Color("#4a3878"), Color("#a080d0")],
	"reflection": [Color("#504870"), Color("#a8b0c8"), Color("#e0e8f0")],
	"crystal_larva_swarm": [Color("#582068"), Color("#c44a9c"), Color("#4aaed4")],
	"prism_bat": [Color("#586078"), Color("#98b0c0"), Color("#d0e8f0")],
	"prismatic_reflection": [Color("#506080"), Color("#88b0c8"), Color("#e8f0e8")],
	"wisp_choir": [Color("#381848"), Color("#4ac8d8"), Color("#e060b0")],
	"crystal_countess": [Color("#202850"), Color("#5878a8"), Color("#c8e0f0")],
	"forgotten_king_of_crystal": [Color("#181830"), Color("#384060"), Color("#f8e0f0")],
	"mirror_twin": [Color("#302860"), Color("#9098b0"), Color("#d0d8e8")],
}

static var _S := {}


static func draw(id: String, p: EnemyPainter, a: Dictionary) -> void:
	match id:
		"prism_golem":
			_prism_golem(p, a)
		"crystal_brute":
			_crystal_brute(p, a)
		"choral_wisp":
			_choral_wisp(p, a)
		"crystal_mage":
			_crystal_mage(p, a)
		"refraction":
			_refraction(p, a)
		"shard_thrower":
			_shard_thrower(p, a)
		"prism_caller":
			_prism_caller(p, a)
		"crystal_queen":
			_crystal_queen(p, a)
		"crystal_spider":
			_crystal_spider(p, a)
		"reflection":
			_mirrorman(p, a, _st(id), false)
		"prismatic_reflection":
			_mirrorman(p, a, _st(id), true)
		"crystal_larva_swarm":
			_larva_swarm(p, a)
		"prism_bat":
			_prism_bat(p, a)
		"wisp_choir":
			_wisp_choir(p, a)
		"crystal_countess":
			_crystal_countess(p, a)
		"forgotten_king_of_crystal":
			_forgotten_king(p, a)
		"mirror_twin":
			_mirror_twin(p, a)


static func _st(id: String) -> Dictionary:
	if not _S.has(id):
		_S[id] = _make(id)
	return _S[id]


static func _prisms(list: Array) -> Array:
	# [x, y, ang, w, L, colour index] -> [x, y, ang, shape, ci]
	var out := []
	for c in list:
		out.append([c[0], c[1], c[2], RigFx.prism_shape(c[3], c[4]), c[5]])
	return out


static func _make(id: String) -> Dictionary:
	var s := {}
	match id:
		"prism_golem":
			s = H.style({
				"leg": 11.0, "torso": 18.0, "headR": 4.0, "tw": 28.0, "ww": 20.0, "aw": 3.6, "lw": 4.0, "ua": 9.0, "fa": 9.0,
				"st": 5.0, "hunch": 0.18, "headX": 4.0, "neck": -4.0, "pants": Color("#2a4878"), "boot": Color("#203860"),
				"head": "none", "atk": "slam", "armF": 0, "armB": 0,
			})
			s.x = {"body": _prisms([[-13, -5, -1.0, 6, 13, 1], [-8, -11, -0.55, 7, 16, 0], [-2, -15, -0.15, 7.5, 17, 1], [5, -14, 0.25, 7, 16, 0], [11, -9, 0.65, 6, 14, 1],
				[-14, 2, -1.4, 5, 10, 0], [14, -2, 1.15, 5, 10, 0], [-5, -5, -0.35, 5.5, 10, 0], [4, -4, 0.35, 5.5, 10, 1]]),
				"fist": _prisms([[0, 0, -0.6, 4, 8, 1], [0, 0, 0.1, 4.5, 9, 0], [0, 0, 0.8, 4, 7.5, 1]]),
				"core": E.prep(E.ellP(0, -6, 11, 8, 0, 20))}
		"crystal_brute":
			s = H.style({
				"leg": 11.0, "torso": 18.0, "headR": 4.0, "tw": 28.0, "ww": 20.0, "aw": 4.4, "lw": 4.2, "ua": 8.5, "fa": 9.0,
				"st": 5.0, "hunch": 0.22, "headX": 4.0, "neck": -3.5, "pants": Color("#4a3480"), "boot": Color("#382070"),
				"head": "none", "atk": "slam", "armF": 0, "armB": 0,
			})
			var rocks := []
			var rx := [-10.0, -2.0, 7.0, -13.0, -4.0, 6.0, -8.0, 2.0]
			var ry := [-15.0, -19.0, -15.0, -6.0, -9.0, -6.0, -1.0, -1.0]
			var rr := [7.0, 7.5, 6.5, 5.5, 6.5, 6.0, 5.0, 5.0]
			for i in rx.size():
				rocks.append([rx[i], ry[i], E.prep(E.lumpP(0, 0, rr[i], rr[i] * 0.85, 7, 0.28, 31 + i * 5))])
			s.x = {"rocks": rocks, "fist": E.prep(E.lumpP(0, 0, 4.8, 4.2, 7, 0.25, 9)),
				"spikes": _prisms([[-6, -22, -0.4, 3.5, 7, 0], [2, -25, 0.1, 4, 8, 0], [9, -20, 0.6, 3.5, 6, 0]])}
		"choral_wisp":
			s = {"x": {"shards": _prisms([[0, 0, 0, 5, 18, 0], [0, 0, 0, 4, 14, 0], [0, 0, 0, 4.5, 16, 0], [0, 0, 0, 3.5, 11, 0], [0, 0, 0, 3, 9, 0]])}}
		"crystal_mage":
			s = H.style({
				"leg": 13.0, "torso": 12.0, "headR": 5.0, "tw": 12.0, "ww": 10.0, "aw": 2.0, "st": 3.0, "hunch": 0.06,
				"robe": 2, "rw": 24.0, "tatter": 2.4, "robeC": Color("#3a62a6"), "top": Color("#3a62a6"), "top2": Color("#30548e"),
				"skin": Color("#7aa8d8"), "glove": Color("#7aa8d8"), "boot": Color("#202c48"),
				"head": "hood", "hood": Color("#4470b4"), "hoodPeak": 1.5, "faceC": Color("#141a30"), "eye": Color("#c8e8ff"), "eyeGlow": 1,
				"atk": "staff", "wF": "staff_orb", "wpnC": Color("#5a4a8a"), "magic": Color("#b070e0"), "fx": "crystal", "castAt": "tip",
			})
			s.x = {"pads": _prisms([[0, 0, -0.9, 3.5, 7, 0], [0, 0, -0.3, 3.5, 8, 1]]), "facet": E.SO([-5, -2, -1, -9, 3, -2], 0)}
		"refraction":
			s = {"x": {"gem": E.prep(E.V([0, -13, 8, -1, 0, 11, -8, -1]), 0.12, 0.5), "half": E.flat(E.V([0, -13, 8, -1, 0, 11])),
				"lowhalf": E.flat(E.V([-8, -1, 8, -1, 0, 11])), "rod": E.flat(E.capP(-12, 8, 12, -8, 0.9, 0.9, 4)),
				"shard": E.flat(E.V([0, -3, 2.5, 0, 0, 3]))}}
		"shard_thrower":
			s = H.style({
				"leg": 13.0, "torso": 14.0, "headR": 6.0, "tw": 15.0, "ww": 11.0, "aw": 2.6, "lw": 2.8, "ua": 7.5, "fa": 7.5, "st": 4.4,
				"hunch": 0.3, "crouch": 0.25, "headX": 2.5, "torsoShape": "hunch",
				"skin": Color("#6a58b0"), "top": Color("#5a4898"), "top2": Color("#6a58b0"), "pants": Color("#4a3a84"), "boot": Color("#382a6a"),
				"head": "goblin", "eye": Color("#f0e0ff"), "eyeGlow": 1, "atk": "throw", "wF": "shard", "magic": Color("#c0a8f0"),
			})
			s.x = {"spikes": _prisms([[-6, -14, -0.7, 3.5, 7, 0], [-1, -16, -0.2, 4, 8, 0], [4, -14, 0.3, 3, 6, 0]])}
		"prism_caller":
			s = H.style({
				"leg": 13.0, "torso": 12.0, "headR": 5.0, "tw": 11.0, "ww": 9.0, "aw": 1.9, "st": 2.8, "hunch": 0.04,
				"robe": 2, "rw": 22.0, "tatter": 1.6, "robeC": Color(0.25, 0.68, 0.76, 0.82), "top": Color(0.28, 0.72, 0.8, 0.85),
				"top2": Color(0.3, 0.76, 0.82, 0.9), "skin": Color(0.5, 0.86, 0.9, 0.92), "boot": Color("#206070"),
				"head": "face", "hair": Color(0.3, 0.7, 0.8, 0.9), "hairLong": 2.4, "eye": Color("#e0ffff"), "eyeGlow": 1,
				"atk": "channel", "magic": Color("#60e8f0"), "fx": "crystal", "castAt": "front",
			})
			s.x = {"crown": _prisms([[-3, 0, -0.35, 2.4, 5, 0], [0, 0, 0, 2.8, 7, 0], [3, 0, 0.35, 2.4, 5, 0]])}
		"crystal_queen":
			var pet := []
			for i in 9:
				var t := i / 8.0
				pet.append([lerpf(-14.0, 14.0, t), -22.0 + absf(t - 0.5) * 14.0, lerpf(-1.25, 1.25, t), 9.0 - absf(t - 0.5) * 4.0, 34.0 - absf(t - 0.5) * 26.0, i % 2])
			var base := []
			for i in 6:
				var t := i / 5.0
				base.append([lerpf(-26.0, 26.0, t), -2.0, lerpf(-1.45, 1.45, t), 8.0, 16.0 + (1.0 - absf(t - 0.5) * 2.0) * 6.0, (i + 1) % 2])
			s = {"x": {"petals": _prisms(pet), "base": _prisms(base), "body": E.prep(E.S([-5, 0, -6, -10, -3, -18, 3, -18, 6, -10, 5, 0], 2)),
				"head": E.prep(E.ellP(0, 0, 4.2, 4.6, 0, 18)), "crown": _prisms([[-2.5, 0, -0.3, 2, 5, 1], [0, 0, 0, 2.4, 7, 1], [2.5, 0, 0.3, 2, 5, 1]])}}
		"crystal_spider":
			s = C.spider_style({"cr": 6.0, "ra": 10.0, "rb": 7.0, "H": 8.0, "span": 22.0, "lw": 1.9,
				"body": Color("#3a2c62"), "abd": Color("#44347a"), "leg": Color("#2e2252"), "eye": Color("#d080ff"), "abdA": -0.1})
			s.x = {"spikes": _prisms([[-6, -4, -0.7, 4, 9, 0], [-1, -6, -0.2, 4.5, 11, 1], [4, -5, 0.3, 4, 9, 0], [8, -2, 0.8, 3, 6, 1]])}
		"reflection":
			s = H.style({
				"leg": 15.0, "torso": 12.5, "headR": 5.0, "tw": 11.0, "ww": 8.5, "aw": 2.2, "lw": 2.4, "st": 3.2, "hunch": 0.08,
				"skin": Color("#c0c8dc"), "top": Color("#b0b8d0"), "top2": Color("#c0c8dc"), "pants": Color("#a0a8c4"), "boot": Color("#8890b0"),
				"glove": Color("#d0d8e8"), "head": "blank", "eye": null, "atk": "punch", "swooshC": Color("#f0f0ff"),
			})
			s.x = {"sheen": E.SO([-3, -11, 1, -7, 4, -2], 1)}
		"prismatic_reflection":
			s = H.style({
				"leg": 19.0, "torso": 15.0, "headR": 5.6, "tw": 13.0, "ww": 10.0, "aw": 2.6, "lw": 2.8, "ua": 8.0, "fa": 8.0, "st": 3.6, "hunch": 0.08,
				"skin": Color("#90b8cc"), "top": Color("#82acc4"), "top2": Color("#90b8cc"), "pants": Color("#7aa0b8"), "boot": Color("#5a7898"),
				"glove": Color("#a8d0dc"), "head": "blank", "eye": null, "atk": "punch", "swooshC": Color("#e8f8ff"),
			})
			s.x = {"sheen": E.SO([-4, -13, 1, -8, 5, -2], 1), "crest": E.prep(E.S([-3, -4, -1, -9, 2, -10, 4, -5, 1, -4], 1))}
		"crystal_larva_swarm":
			var bits := []
			for i in 16:
				var ang := E.hr(i * 3.7) * PI
				var r := 6.0 + E.hr(i * 1.9) * 15.0
				bits.append([cos(ang) * r * 1.1, -sin(ang) * r * 0.85 - 2.0, E.hr(i * 5.1) * 2.0 - 1.0, RigFx.prism_shape(4.0 + E.hr(i) * 2.5, 7.0 + E.hr(i * 2.2) * 5.0), i % 2])
			s = {"x": {"bits": bits, "mound": E.prep(E.S([-22, 0, -19, -12, -8, -22, 8, -22, 19, -12, 22, 0], 2)),
				"larva": E.prep(E.S([-3, 0, -2.6, -2.4, 0, -3.2, 2.6, -2.4, 3, 0], 2))}}
		"prism_bat":
			s = {"x": {"body": E.prep(E.S([-6.5, -1, -2.5, -5.5, 4, -6, 8, -2, 5, 3.4, -2.5, 3.6], 2)),
				"ear": E.flat(E.V([2, -5, 3, -9.5, 5.5, -4.6])),
				"wing": E.prep(E.V([0, -1, 5, -10, 13, -14, 22, -8, 19, -3, 15, 1, 10, -1, 6, 3])),
				"facet": E.V([5, -10, 9, -1, 13, -14, 15, 1, 22, -8])}}
		"wisp_choir":
			s = {"x": {"cluster": _prisms([[0, 4, -0.5, 6, 13, 0], [0, 4, 0.0, 7, 17, 0], [0, 4, 0.5, 6, 13, 0]]),
				"eye": E.flat(E.ellP(0, 0, 1.1, 1.5, 0, 10))}}
		"crystal_countess":
			s = H.style({
				"leg": 18.0, "torso": 14.0, "headR": 5.0, "tw": 11.0, "ww": 8.5, "aw": 1.9, "ua": 7.0, "fa": 7.0, "st": 3.0, "hunch": 0.02,
				"robe": 2, "rw": 30.0, "tatter": 2.0, "robeC": Color("#5a7cb0"), "top": Color("#5a7cb0"), "top2": Color("#6a8cc0"),
				"skin": Color("#c0d8ec"), "glove": Color("#c0d8ec"), "boot": Color("#304060"),
				"head": "face", "hair": Color("#3a5888"), "eye": Color("#203050"),
				"atk": "cast", "wF": "orb", "magic": Color("#90d0f8"), "fx": "frost", "castAt": "front",
			})
			s.x = {"crown": RigFx.prism_shape(4.0, 13.0), "facets": [E.SO([-10, -2, -4, -16, 0, -30], 0), E.SO([10, -2, 5, -14, 2, -28], 0), E.SO([-3, -2, 1, -12], 0)],
				"collar": _prisms([[-4, 0, -1.0, 3, 6, 0], [4, 0, 1.0, 3, 6, 0]])}
		"forgotten_king_of_crystal":
			s = H.style({
				"leg": 26.0, "torso": 26.0, "headR": 7.4, "tw": 30.0, "ww": 20.0, "aw": 4.8, "lw": 4.6, "ua": 13.0, "fa": 13.0,
				"st": 7.0, "hunch": 0.22, "headX": 3.0, "torsoShape": "barrel", "handR": 4.0, "footL": 6.0,
				"skin": Color("#2c3048"), "top": Color("#2a2e48"), "top2": Color("#343a58"), "pants": Color("#24283e"), "boot": Color("#1a1c2e"),
				"glove": Color("#3a4060"), "head": "helm", "hat": Color("#30344e"), "eye": Color("#f0c0f0"), "eyeGlow": 1,
				"atk": "punch", "wB": "spear", "wLen": 2.0, "wpnC": Color("#4a4a6a"), "bladeC": Color("#c8a8f0"), "swooshC": Color("#ffe0ff"),
				"magic": Color("#ffc8f0"), "fx": "crystal", "castAt": "hand",
				"pose": {"rest": [0.62, 0.62, -0.5, 0.2, 1.57, -2.4, 0.22, 0.25], "wind": [-0.55, 0.3, -0.5, 0.1, 1.57, -2.4, -0.05, 0.35], "atk": [1.0, 0.05, -0.5, 0.15, 0.0, -2.4, 0.38, 0.3]},
			})
			s.x = {"spikes": _prisms([[-10, -24, -0.8, 5, 12, 0], [-4, -27, -0.35, 5.5, 15, 1], [3, -26, 0.15, 5, 12, 0], [-13, -16, -1.2, 4, 9, 1]]),
				"pad": E.prepb(E.S([-6, 3, -5, -5, 4, -6.5, 7, 0, 0, 5], 1)), "crack": E.V([2, -20, -2, -14, 1, -9, -1, -4])}
		"mirror_twin":
			s = H.style({
				"leg": 16.0, "torso": 13.0, "headR": 5.0, "tw": 10.0, "ww": 8.0, "aw": 2.0, "lw": 2.2, "st": 2.2, "hunch": 0.0,
				"skin": Color("#c8c8dc"), "top": Color("#b8bad4"), "top2": Color("#c8c8dc"), "pants": Color("#a8aac8"), "boot": Color("#8a8cb0"),
				"glove": Color("#d0d0e4"), "head": "blank", "eye": null, "atk": "punch", "swooshC": Color("#f4f0ff"),
			})
			s.x = {"base": _prisms([[-12, 0, -1.1, 6, 12, 0], [-6, 0, -0.5, 6, 14, 0], [0, 0, 0, 7, 12, 0], [6, 0, 0.55, 6, 14, 0], [12, 0, 1.1, 6, 11, 0]])}
	return s


# ------------------------------------------------------------------ golems
static func _prism_golem(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("prism_golem")
	var P := H.pose(a, s)
	var cols := [CYAN, MAGENTA]
	var gl := 0.5 + 0.5 * sin(float(a.gt) * 3.0)
	_cluster(p, s.x.fist, P.handB, -0.3, cols, 0.6, true)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shp(s.x.core, Color("#24305a"))
	p.glow(3.0, -9.0, 4.0, Color("#90f0ff"), 0.6)
	p.circ(4.5, -9.0, 0.9, Color("#e0ffff"))
	p.circ(1.5, -9.0, 0.8, Color("#e0ffff"))
	for c in s.x.body:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], cols[c[4]], gl)
		p.pop()
	p.pop()
	_cluster(p, s.x.fist, P.handF, 0.2, cols, gl, false)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 4.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#a0d8f0"), 7, 14.0)


static func _cluster(p: EnemyPainter, list: Array, at: Vector2, rot: float, cols: Array, gl: float, back: bool) -> void:
	p.push()
	p.tl(at.x, at.y + 3.0)
	p.rot(rot)
	for c in list:
		p.push()
		p.rot(c[2])
		var col: Color = cols[c[4]]
		RigFx.prism(p, c[3], E.dk(col, 0.25) if back else col, gl)
		p.pop()
	p.pop()


static func _crystal_brute(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("crystal_brute")
	var P := H.pose(a, s)
	var rc := AMETHYST
	_lump_arm(p, s, P.shB, P.elbB, P.handB, E.dk(rc, 0.25))
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	for c in s.x.spikes:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], Color("#c8a8e8"), 0.8)
		p.pop()
	for r in s.x.rocks:
		p.push()
		p.tl(r[0], r[1])
		p.shp(r[2], rc)
		p.pop()
	p.pop()
	p.glow(P.head.x + 2.0, P.head.y + 1.5, 3.0, Color("#f0d0ff"), 0.6)
	p.circ(P.head.x + 3.0, P.head.y + 1.5, 0.8, Color("#ffffff"))
	p.circ(P.head.x + 0.5, P.head.y + 1.6, 0.7, Color("#ffffff"))
	_lump_arm(p, s, P.shF, P.elbF, P.handF, rc)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 4.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#c0a8e0"), 7, 14.0)


static func _lump_arm(p: EnemyPainter, s: Dictionary, sh: Vector2, el: Vector2, hand: Vector2, col: Color) -> void:
	var r: Array = s.x.rocks
	for q in [[sh, 0.75, 1], [sh.lerp(el, 0.6), 0.55, 4], [el.lerp(hand, 0.45), 0.5, 3]]:
		p.push()
		p.tl(q[0].x, q[0].y)
		p.sc(q[1], q[1])
		p.shp(r[q[2]][2], col)
		p.pop()
	p.push()
	p.tl(hand.x, hand.y)
	p.shp(s.x.fist, col)
	p.pop()


# ------------------------------------------------------------------ choral_wisp
static func _choral_wisp(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("choral_wisp").x
	var gt: float = a.gt
	var k: float = a.k
	var ox := [-10.0, 2.0, -2.0, 10.0, -14.0]
	var oy := [-24.0, -34.0, -16.0, -26.0, -38.0]
	var col := Color("#5cc8dc")
	for i in 5:
		var x0: float = ox[i] + sin(gt * 2.0 + i) * 2.0
		var y0: float = oy[i] + cos(gt * 2.6 + i * 1.3) * 2.0
		var ang := 1.0 + sin(gt * 1.5 + i) * 0.1
		if a.st == "windup":
			ang -= 0.4 * E.eout(k)
		elif a.st == "attack":
			x0 += 10.0 * sin(k * PI)
			ang = 1.35
		# trailing streak
		var tail := Vector2(-cos(ang - PI * 0.5), -sin(ang - PI * 0.5)) * 10.0
		p.seg(x0, y0, x0 + tail.x, y0 + tail.y, Color(0.6, 0.95, 1.0, 0.35), 1.6)
		p.push()
		p.tl(x0, y0)
		p.rot(ang)
		p.tl(0, 6.0)
		RigFx.prism(p, x.shards[i][3], col, 0.5 + 0.5 * sin(gt * 4.0 + i))
		p.pop()
	RigFx.motes(p, a, -16.0, 16.0, -14.0, 30.0, Color("#c0f8ff"), 6, 0.6)


# ------------------------------------------------------------------ crystal_mage
static func _crystal_mage(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("crystal_mage")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x, 0)
	p.line(s.x.facet, Color(0.75, 0.9, 1.0, 0.4), 0.6)
	p.pop()
	H.draw_head(p, a, s, P)
	for i in 2:
		var at := P.shB if i == 0 else P.shF
		var c: Array = s.x.pads[i]
		p.push()
		p.tl(at.x, at.y + 1.0)
		p.rot(c[2])
		RigFx.prism(p, c[3], Color("#6a98d8"), 0.7)
		p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ refraction
static func _refraction(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("refraction").x
	var gt: float = a.gt
	var st: String = a.st
	var k: float = a.k
	if st == "die":
		for i in 8:
			var ang := TAU * i / 8.0 + 0.3
			var r := 3.0 + 16.0 * E.eout(k)
			p.push()
			p.tl(cos(ang) * r, -13.0 + sin(ang) * r + k * k * 10.0)
			p.rot(ang + k * 5.0)
			p.shf(x.shard, E.al(Color("#f0f4ff"), 1.0 - k), true)
			p.pop()
		p.glow(0, -13.0, 14.0 * (1.0 - k), Color("#ffffff"), 1.0 - k)
		return
	var spin := sin(gt * 3.0) * 0.5 + 0.5
	var fuse := E.eout(k) if st == "windup" else 0.0
	if fuse > 0.0:
		spin = 0.5 + 0.5 * sin(gt * (12.0 + 30.0 * fuse))
	p.push()
	p.tl(0, -13.0 + sin(gt * 2.5) * 1.5)
	p.shf(x.rod, Color("#3a3848"))
	p.sc(0.75 + 0.25 * spin, 1.0)
	p.shp(x.gem, Color("#e8ecf4"), true, 0.25, 0.3)
	p.shf(x.half, Color(0.72, 0.76, 0.86, 0.6 + 0.3 * spin), false)
	p.shf(x.lowhalf, Color(0.6, 0.64, 0.76, 0.35), false)
	if fuse > 0.0:
		p.glow(0, 0, 14.0 * fuse, Color("#ffe8ff"), fuse)
		# prismatic split light
		p.seg(0, 0, 14, -5, E.al(Color("#ff8080"), fuse), 0.8)
		p.seg(0, 0, 14, 0, E.al(Color("#80ff90"), fuse), 0.8)
		p.seg(0, 0, 14, 5, E.al(Color("#8090ff"), fuse), 0.8)
	p.seg(-3.0, -7.0, -1.0, -2.0, Color(1, 1, 1, 0.9), 0.7)
	p.pop()


# ------------------------------------------------------------------ shard_thrower
static func _shard_thrower(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("shard_thrower")
	s.wF = "" if (a.st == "attack" and float(a.k) > 0.3) else "shard"
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	for c in s.x.spikes:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], Color("#9a84d8"), 0.7)
		p.pop()
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ prism_caller
static func _prism_caller(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("prism_caller")
	var P := H.pose(a, s)
	RigFx.summon_circle(p, a, 0.0, 16.0, s.magic)
	H.draw_back(p, a, s, P)
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.head.x, P.head.y - 4.6)
	for c in s.x.crown:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], Color("#80e8f0"), 0.8)
		p.pop()
	p.pop()
	H.draw_front(p, a, s, P)
	RigFx.motes(p, a, -10.0, 10.0, -4.0, 36.0, Color("#b0ffff"), 6, 0.7)


# ------------------------------------------------------------------ crystal_queen (sentinel)
static func _crystal_queen(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("crystal_queen").x
	var aw := ArtStone.awake(a)
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var flare := 0.0
	if st == "windup":
		flare = E.eout(k)
	elif st == "attack":
		flare = 1.0 - E.eout(k)
	var dead := Color("#3e3646")
	var c0 := dead.lerp(Color("#a464c8"), aw)
	var c1 := dead.lerp(Color("#e08ad8"), aw)
	var gl := aw * (0.5 + 0.5 * sin(gt * 3.0))
	if aw > 0.05:
		p.glow(0, -30.0, 30.0 + 10.0 * flare, Color("#e0a0f0"), aw * 0.6)
	for c in x.petals:
		p.push()
		p.tl(c[0], c[1])
		p.rot(float(c[2]) * (1.0 + 0.18 * flare))
		RigFx.prism(p, c[3], c0 if c[4] == 0 else c1, gl)
		p.pop()
	# the queen at the heart of the bloom
	var skin := dead.lerp(Color("#d8b8e8"), aw)
	p.push()
	p.tl(0, -14.0 - 2.0 * flare)
	p.shp(x.body, dead.lerp(Color("#8a50b0"), aw))
	p.push()
	p.tl(0, -22.0)
	p.shp(x.head, skin)
	if aw > 0.05:
		p.glow(1.5, 0, 3.5, Color("#ffe0ff"), aw)
		p.circ(2.4, -0.2, 0.8, Color("#ffffff"))
		p.circ(-0.4, -0.2, 0.7, Color("#ffffff"))
	p.tl(0, -4.0)
	for c in x.crown:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], c1, gl)
		p.pop()
	p.pop()
	p.pop()
	for c in x.base:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], E.dk(c0, 0.1) if c[4] == 0 else c1, gl)
		p.pop()
	if st == "attack":
		RigFx.cast(p, a, Vector2(0, -36.0), Color("#f0a0f0"), "crystal")


# ------------------------------------------------------------------ crystal_spider
static func _crystal_spider(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("crystal_spider")
	Q_streaks(p, a)
	var r := C.spider(p, a, s)
	p.push()
	p.setx(r.abd_at)
	var gl := 0.5 + 0.5 * sin(float(a.gt) * 3.0)
	for c in s.x.spikes:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], Color("#8a68c8") if c[4] == 0 else Color("#6a4aa8"), gl)
		p.pop()
	p.pop()


static func Q_streaks(p: EnemyPainter, a: Dictionary) -> void:
	RigQuad.streaks(p, a, -18, -18, -4, Color("#c8b0f0"))


# ------------------------------------------------------------------ reflections
static func _mirrorman(p: EnemyPainter, a: Dictionary, s: Dictionary, prismatic: bool) -> void:
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.line(s.x.sheen, Color(1, 1, 1, 0.55), 1.0)
	if prismatic:
		var t: float = a.gt
		p.line(E.SO([-5, -4, -1, -9, 4, -12], 1), Color(1.0, 0.6, 0.85, 0.35 + 0.2 * sin(t * 2.0)), 1.2)
		p.line(E.SO([-4, -1, 1, -5, 5, -8], 1), Color(0.6, 1.0, 0.95, 0.35 + 0.2 * sin(t * 2.0 + 2.0)), 1.0)
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	if prismatic:
		p.shp(s.x.crest, Color("#b0d8e8"))
	RigHeads.draw(p, a, s)
	p.seg(-1.5, -3.0, 1.5, -4.0, Color(1, 1, 1, 0.7), 0.8)
	p.pop()
	H.draw_front(p, a, s, P)


static func _mirror_twin(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("mirror_twin")
	var gl := 0.5 + 0.5 * sin(float(a.gt) * 2.5)
	# the twin facing away, behind, a shade darker
	var b2 := a.duplicate()
	b2.sd = float(a.sd) + 2.0
	p.push()
	p.tl(-3.0, -4.0)
	p.sc(-1.0, 1.0)
	if not s.has("_twin"):
		# the twin is its own style (own cached groups), one shade darker
		var s2 := s.duplicate()
		s2.erase("_k")
		s2.erase("_gid")
		s2.top = E.dk(s.top, 0.15)
		s["_twin"] = s2
	H.draw(p, b2, s["_twin"])
	p.pop()
	p.push()
	p.tl(3.0, -4.0)
	H.draw(p, a, s)
	p.pop()
	for c in s.x.base:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], Color("#8a88c8"), gl)
		p.pop()


# ------------------------------------------------------------------ crystal_larva_swarm (slime)
static func _larva_swarm(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("crystal_larva_swarm").x
	var gt: float = a.gt
	var k: float = a.k
	var cols := [MAGENTA, CYAN]
	if a.st == "die":
		for i in x.bits.size():
			var c: Array = x.bits[i]
			p.push()
			p.tl(float(c[0]) * (1.0 + k), minf(float(c[1]) + k * k * 20.0, -1.0))
			p.rot(float(c[2]) + k * 3.0)
			p.sc(0.7, 0.7)
			RigFx.prism(p, c[3], E.al(cols[c[4]], 1.0 - k * 0.5), 0.0)
			p.pop()
		return
	p.shp(x.mound, Color("#4a2a6a"))
	for i in x.bits.size():
		var c: Array = x.bits[i]
		var jig := sin(gt * 9.0 + i * 1.7) * 0.6
		p.push()
		p.tl(c[0] + jig, c[1] - absf(jig) * 0.5)
		p.rot(c[2])
		RigFx.prism(p, c[3], cols[c[4]], 0.4 + 0.6 * absf(sin(gt * 2.0 + i)))
		p.pop()
	# a couple of larvae wriggling on top
	for i in 3:
		p.push()
		p.tl(-8.0 + i * 8.0, -20.0 - absf(sin(gt * 4.0 + i)) * 2.0)
		p.shp(x.larva, Color("#e070c0") if i % 2 == 0 else Color("#60d0e8"))
		p.circ(1.6, -1.8, 0.5, Color("#201028"))
		p.pop()


# ------------------------------------------------------------------ prism_bat
static func _prism_bat(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("prism_bat").x
	var gt: float = a.gt
	var flap := 0.5 + 0.5 * sin(gt * 11.0)
	if a.st == "attack":
		flap = 0.15
	var col := Color("#a8c4d4")
	p.push()
	p.tl(0, -12.0)
	if a.st == "attack":
		p.rot(0.35)
	# far wing
	p.push()
	p.tl(-1.0, -1.0)
	p.sc(-1.0, lerpf(-0.6, 1.0, flap))
	p.shp(x.wing, E.dk(col, 0.3))
	p.pop()
	p.shp(x.body, Color("#8aa0b4"))
	p.shf(x.ear, Color("#7a90a6"))
	p.glow(5.0, -2.4, 3.0, Color("#e0ffff"), 0.8)
	p.circ(5.4, -2.4, 0.8, Color("#ffffff"))
	p.push()
	p.tl(1.0, -1.0)
	p.sc(1.0, lerpf(-0.6, 1.0, 1.0 - flap))
	p.shp(x.wing, col)
	p.line(x.facet, Color(1, 1, 1, 0.55), 0.5)
	p.pop()
	p.pop()


# ------------------------------------------------------------------ wisp_choir (boss)
static func _wisp_choir(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("wisp_choir").x
	var gt: float = a.gt
	var k: float = a.k
	var spin := 0.0
	var beam := 0.6
	if a.st == "windup":
		spin = E.eout(k) * 0.8
		beam = 1.0
	elif a.st == "attack":
		spin = 0.8 + k * 2.0
		beam = 1.0 - k * 0.5
	var cols := [Color("#40c8dc"), Color("#8a5ad0"), Color("#e05aa8")]
	var pts := []
	for i in 3:
		var ang := -PI * 0.5 + TAU * i / 3.0 + spin
		pts.append(Vector2(cos(ang) * 40.0, -46.0 + sin(ang) * 32.0 + sin(gt * 2.0 + i) * 2.0))
	# energy beams between the three
	for i in 3:
		var a0: Vector2 = pts[i]
		var b0: Vector2 = pts[(i + 1) % 3]
		var line_ := PackedVector2Array()
		for j in 9:
			var t := j / 8.0
			var q := a0.lerp(b0, t)
			var n := (b0 - a0).normalized().orthogonal()
			line_.append(q + n * sin(t * 20.0 + gt * 14.0 + i) * 1.6 * sin(t * PI))
		p.line(line_, E.al(E.lt(cols[i], 0.4), 0.4 * beam), 3.0)
		p.line(line_, E.al(Color(1, 1, 1, 1), 0.7 * beam), 0.8)
	for i in 3:
		var q: Vector2 = pts[i]
		p.glow(q.x, q.y, 16.0, cols[i], 0.7)
		p.push()
		p.tl(q.x, q.y)
		p.sc(1.45, 1.45)
		for c in x.cluster:
			p.push()
			p.tl(c[0], c[1])
			p.rot(c[2])
			RigFx.prism(p, c[3], cols[i], 0.5 + 0.5 * sin(gt * 3.0 + i))
			p.pop()
		p.push()
		p.tl(1.8, -6.0)
		p.shf(x.eye, Color("#ffffff"), false)
		p.pop()
		p.push()
		p.tl(-1.8, -6.0)
		p.shf(x.eye, Color("#ffffff"), false)
		p.pop()
		p.pop()


# ------------------------------------------------------------------ crystal_countess
static func _crystal_countess(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("crystal_countess")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x + P.sway, 0)
	for f in s.x.facets:
		p.line(f, Color(0.85, 0.95, 1.0, 0.45), 0.6)
	p.pop()
	p.push()
	p.tl(P.top.x, P.top.y + 2.0)
	for c in s.x.collar:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], Color("#a0c8e8"), 0.7)
		p.pop()
	p.pop()
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.head.x - 0.5, P.head.y - 4.0)
	p.rot(-0.08)
	RigFx.prism(p, s.x.crown, Color("#b8e0f8"), 0.5 + 0.5 * sin(float(a.gt) * 3.0))
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ forgotten_king_of_crystal
static func _forgotten_king(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("forgotten_king_of_crystal")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	var gl := 0.5 + 0.5 * sin(float(a.gt) * 2.5)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	for c in s.x.spikes:
		p.push()
		p.tl(c[0], c[1])
		p.rot(c[2])
		RigFx.prism(p, c[3], Color("#8a70c0") if c[4] == 0 else Color("#c08ad8"), gl)
		p.pop()
	p.line(s.x.crack, Color(1.0, 0.8, 0.95, 0.5 + 0.4 * gl), 1.0)
	p.pop()
	p.push()
	p.tl(P.shB.x, P.shB.y)
	p.shp(s.x.pad, Color("#3a3e5c"))
	p.pop()
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.shF.x, P.shF.y)
	p.shp(s.x.pad, Color("#444a6a"))
	p.pop()
	H.draw_front(p, a, s, P)
	# the shining fist
	var ch := 0.4
	if a.st == "windup":
		ch = 0.4 + 0.6 * E.eout(a.k)
	elif a.st == "attack":
		ch = 1.0
	p.glow(P.handF.x + 2.0, P.handF.y, 6.0 + 8.0 * ch, Color("#ffd0f8"), ch)
	p.circ(P.handF.x + 1.0, P.handF.y, 2.5 + ch * 1.5, Color(1.0, 0.95, 1.0, 0.85))
	if a.st == "attack":
		RigFx.cast(p, a, P.handF + Vector2(6.0, 0.0), Color("#ffc0f0"), "crystal")
