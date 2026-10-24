class_name ArtFungal
extends RefCounted
## Fungal Deeps enemies, drawn procedurally (sheet px, feet origin, facing +x).

const E := preload("enemy_painter.gd")
const H := preload("rig_humanoid.gd")
const Q := preload("rig_quad.gd")
const C := preload("rig_creatures.gd")

const PAL := {
	"mushroom_knight": [Color("#483850"), Color("#907088"), Color("#d0b0b0")],
	"rot_troll": [Color("#383040"), Color("#809068"), Color("#a07878")],
	"spore_priest": [Color("#202038"), Color("#404068"), Color("#90e050")],
	"mycelium_mage": [Color("#383840"), Color("#a08890"), Color("#90e050")],
	"spore_thrower": [Color("#482840"), Color("#805060"), Color("#e09058")],
	"cap_sniper": [Color("#201830"), Color("#486860"), Color("#80a080")],
	"rotmother_cultist": [Color("#303038"), Color("#686850"), Color("#c08080")],
	"fungal_queen": [Color("#282028"), Color("#c8a8c0"), Color("#90e050")],
	"rot_hound": [Color("#201830"), Color("#606860"), Color("#a0b078")],
	"cap_crawler": [Color("#584050"), Color("#987870"), Color("#c8a888")],
	"spore_wyrm": [Color("#706878"), Color("#b8b8b8"), Color("#e0905a")],
	"poison_cloud": [Color("#505858"), Color("#789070"), Color("#a8c088")],
	"rotfather": [Color("#282030"), Color("#505058"), Color("#986860")],
	"great_sporeling": [Color("#383848"), Color("#88a898"), Color("#b0c8b8")],
	"mushroom_warlord": [Color("#381830"), Color("#783840"), Color("#a0a0a8")],
	"mycelium_prophet": [Color("#403850"), Color("#a8a8a8"), Color("#90e050")],
	"rotmothers_hand": [Color("#201028"), Color("#987068"), Color("#a0d060")],
}

static var _S := {}


static func draw(id: String, p: EnemyPainter, a: Dictionary) -> void:
	match id:
		"mushroom_knight":
			_mushroom_knight(p, a)
		"mushroom_warlord":
			_mushroom_warlord(p, a)
		"rot_troll":
			_rot_troll(p, a)
		"spore_priest":
			_spore_priest(p, a)
		"mycelium_mage", "mycelium_prophet":
			_mycelium(p, a, id)
		"spore_thrower":
			_spore_thrower(p, a)
		"cap_sniper":
			_cap_sniper(p, a)
		"rotmother_cultist":
			_rotmother_cultist(p, a)
		"fungal_queen":
			_fungal_queen(p, a)
		"rot_hound":
			_rot_hound(p, a)
		"cap_crawler":
			_cap_crawler(p, a)
		"spore_wyrm":
			_spore_wyrm(p, a)
		"poison_cloud":
			_poison_cloud(p, a)
		"rotfather":
			_rotfather(p, a)
		"great_sporeling":
			_great_sporeling(p, a)
		"rotmothers_hand":
			_rotmothers_hand(p, a)


static func _st(id: String) -> Dictionary:
	if not _S.has(id):
		_S[id] = _make(id)
	return _S[id]


static func _caps(list: Array) -> Array:
	# [x, y, rot, w, h] -> [x, y, rot, cap, stem, spots]
	var out := []
	for c in list:
		var w: float = c[3]
		var h: float = c[4]
		out.append([c[0], c[1], c[2], E.prep(E.S([-w * 0.5, 0, -w * 0.46, -h * 0.5, -w * 0.25, -h * 0.92, 0, -h, w * 0.25, -h * 0.92, w * 0.46, -h * 0.5, w * 0.5, 0, 0, h * 0.18], 2)),
			E.flat(E.rrP(-w * 0.12, -h * 0.1, w * 0.24, h * 0.6, w * 0.08)),
			[E.flat(E.ellP(-w * 0.2, -h * 0.55, w * 0.08, h * 0.08, 0, 8)), E.flat(E.ellP(w * 0.15, -h * 0.7, w * 0.07, h * 0.07, 0, 8)), E.flat(E.ellP(w * 0.3, -h * 0.35, w * 0.05, h * 0.06, 0, 8))]])
	return out


static func _draw_cap(p: EnemyPainter, c: Array, col: Color, spot: Color, stem: Color) -> void:
	p.push()
	p.tl(c[0], c[1])
	p.rot(c[2])
	p.shf(c[4], stem)
	p.shp(c[3], col)
	for q in c[5]:
		p.shf(q, spot, false)
	p.pop()


static func _make(id: String) -> Dictionary:
	var s := {}
	match id:
		"mushroom_knight":
			s = H.style({
				"leg": 11.0, "torso": 12.0, "headR": 5.0, "tw": 15.0, "ww": 12.0, "aw": 2.6, "lw": 2.8, "ua": 6.0, "fa": 6.0, "st": 4.2,
				"hunch": 0.06, "torsoShape": "barrel", "skin": Color("#a89090"), "top": Color("#7a6478"), "top2": Color("#8a7488"),
				"pants": Color("#5e4c60"), "boot": Color("#3e3040"), "glove": Color("#8a7488"), "belt": Color("#3e3040"), "buckle": Color("#c8b0a0"),
				"head": "none", "atk": "swing", "wF": "sword", "wB": "shield", "wpnC": Color("#4a3a40"), "wpnM": Color("#b8b0b8"),
				"shieldC": Color("#a07468"),
				"pose": {"rest": [0.55, 0.45, 0.3, 0.45, -1.2, 1.57, 0.04, 0.1], "wind": [-0.35, -0.9, 0.45, 0.25, -2.7, 1.57, -0.14, 0.3], "atk": [0.9, 0.3, 0.35, 0.35, 0.45, 1.57, 0.22, 0.25]},
			})
			s.x = {"cap": _caps([[0, 0, 0, 20, 12]])[0], "face": E.prep(E.ellP(1.5, 2.0, 4.0, 3.6, 0, 18)), "gill": E.SO([-9, 0.8, 0, 2.0, 9, 0.8], 1)}
		"mushroom_warlord":
			s = H.style({
				"leg": 9.0, "torso": 10.0, "headR": 4.5, "tw": 14.0, "ww": 11.0, "aw": 2.6, "lw": 2.8, "ua": 5.5, "fa": 5.5, "st": 4.0,
				"hunch": 0.1, "torsoShape": "barrel", "skin": Color("#a86860"), "top": Color("#5a2838"), "top2": Color("#6a3040"),
				"pants": Color("#3e1e2e"), "boot": Color("#2a1420"), "glove": Color("#6a3040"), "belt": Color("#2a1420"), "buckle": Color("#c0a060"),
				"head": "none", "atk": "heavy", "wF": "bigaxe", "grip2": 5.0, "wpnC": Color("#3a2a2a"), "wpnM": Color("#8a8a92"), "wLen": 0.85,
			})
			s.x = {"cap": _caps([[0, 0, 0, 17, 10]])[0], "face": E.prep(E.ellP(1.2, 1.6, 3.4, 3.0, 0, 16))}
		"rot_troll":
			s = H.style({
				"leg": 15.0, "torso": 20.0, "headR": 6.0, "tw": 26.0, "ww": 18.0, "aw": 4.2, "lw": 4.0, "ua": 10.0, "fa": 10.0,
				"st": 4.8, "hunch": 0.36, "headX": 5.0, "neck": -2.0, "torsoShape": "hunch", "handR": 3.2, "footL": 5.0,
				"skin": Color("#829468"), "top": Color("#7a8c60"), "top2": Color("#829468"), "pants": Color("#5a4a4a"), "boot": Color("#4a3a3a"),
				"head": "none", "atk": "slam1", "wF": "club", "wLen": 1.3, "wpnC": Color("#6a4a3a"),
				"pose": {"rest": [0.4, 0.92, -0.15, 0.95, 0.9, 1.57, 0.36, 0.25], "wind": [-0.2, -0.92, 0.1, 0.7, -2.5, 1.57, 0.08, 0.2], "atk": [0.85, 0.6, -0.3, 0.85, 0.85, 1.57, 0.5, 0.45]},
			})
			var g := []
			var gx := [-10.0, -4.0, 2.0, -8.0, 4.0]
			var gy := [-18.0, -22.0, -19.0, -11.0, -13.0]
			var gr := [5.0, 5.5, 4.5, 4.0, 3.5]
			for i in gx.size():
				g.append([gx[i], gy[i], E.prep(E.lumpP(0, 0, gr[i], gr[i] * 0.8, 8, 0.25, 7 + i * 3))])
			s.x = {"growth": g, "belly": E.prep(E.ellP(0, 0, 7.5, 7.0, 0, 20)),
				"head": E.prep(E.S([-5, -3, -3, -6.5, 3, -7, 6, -3, 7, 1.5, 4.5, 5, -1.5, 5.5, -5.5, 2], 2)),
				"nose": E.prep(E.S([4.5, -1.5, 8.5, 1.0, 7.0, 3.5, 4.5, 3.0], 1)), "loin": E.prep(E.S([-9, -2, 9, -2.5, 8, 5, 3, 3, 0, 6, -4, 3, -8, 5], 1))}
		"spore_priest":
			s = H.style({
				"leg": 15.0, "torso": 13.0, "headR": 5.0, "tw": 11.0, "ww": 8.5, "aw": 1.9, "st": 2.6, "hunch": 0.06, "headX": 1.0,
				"robe": 2, "rw": 20.0, "tatter": 1.6, "robeC": Color("#3a3a5c"), "top": Color("#3a3a5c"), "top2": Color("#34344e"),
				"skin": Color("#c8c0d0"), "glove": Color("#c8c0d0"), "boot": Color("#1a1828"),
				"head": "hood", "hood": Color("#40406a"), "hoodPeak": 0.6, "faceC": Color("#a8a0b8"), "eye": Color("#202030"),
				"atk": "cast", "wF": "orb", "magic": Color("#98e858"), "fx": "spore", "castAt": "front",
			})
			s.x = {"stole": E.prep(E.S([-1.5, -24, 1.5, -24, 2.5, -4, 0, -2, -2.5, -4], 1))}
		"mycelium_mage", "mycelium_prophet":
			var prophet := id == "mycelium_prophet"
			s = H.style({
				"leg": 17.0 if prophet else 15.0, "torso": 15.0 if prophet else 13.0, "headR": 6.0, "tw": 14.0, "ww": 11.0, "aw": 2.2, "ua": 7.0, "fa": 7.0,
				"st": 3.0, "hunch": 0.16, "headX": 1.6, "robe": 2, "rw": 30.0, "tatter": 3.0,
				"robeC": Color("#a8a8ac") if prophet else Color("#9a8890"), "top": Color("#b0b0b4") if prophet else Color("#a08e96"),
				"top2": Color("#b8b8bc") if prophet else Color("#a8969e"), "skin": Color("#c0c4c4"), "glove": Color("#c8cccc"), "boot": Color("#605860"),
				"head": "hood", "hood": Color("#b8bcbc") if prophet else Color("#ae9aa2"), "hoodPeak": 1.3, "faceC": Color("#2a2830"),
				"eye": Color("#c8f080"), "eyeGlow": 1, "atk": "cast", "wF": "orb", "magic": Color("#98e858"), "fx": "spore", "castAt": "front",
			})
			var tend := []
			for i in 7:
				var x0 := -13.0 + i * 4.3
				tend.append(E.SO([x0, -18.0 + absf(i - 3) * 2.0, x0 + sin(i * 1.7) * 3.0, -9.0, x0 - 1.5 + cos(i) * 2.0, -2.0, x0 + 2.0, 0.5], 2))
			s.x = {"tend": tend, "root1": E.SO([-14, -1, -20, 0, -24, -1], 1), "root2": E.SO([12, -1, 18, 0, 22, -1.5], 1),
				"armT": E.SO([0, 0, -2, 4, 1, 8, -1, 11], 2)}
		"spore_thrower":
			s = H.style({
				"leg": 15.0, "torso": 15.0, "headR": 5.6, "tw": 17.0, "ww": 13.0, "aw": 2.8, "lw": 3.0, "ua": 8.0, "fa": 8.0, "st": 4.6,
				"hunch": 0.3, "crouch": 0.25, "headX": 4.0, "neck": -1.0, "torsoShape": "hunch",
				"skin": Color("#8a5a64"), "top": Color("#7a4e5a"), "top2": Color("#8a5a64"), "pants": Color("#5e3a48"), "boot": Color("#3e2432"),
				"head": "face", "eye": Color("#f0d060"), "eyeGlow": 1, "atk": "throw", "wF": "orb", "magic": Color("#f0a060"), "fx": "spore", "castAt": "hand",
			})
			var puffs := []
			var px := [-9.0, -4.0, 1.5, -11.0, -6.0, -1.0, -7.5]
			var py := [-20.0, -25.0, -22.0, -14.0, -18.0, -16.0, -10.0]
			var pr := [4.5, 5.0, 4.0, 3.8, 4.2, 3.5, 3.2]
			for i in px.size():
				puffs.append([px[i], py[i], E.prep(E.ellP(0, 0, pr[i], pr[i] * 0.92, 0, 16))])
			s.x = {"puffs": puffs, "ball": E.prep(E.ellP(0, 0, 3.4, 3.2, 0, 14))}
		"cap_sniper":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 4.6, "tw": 10.0, "ww": 8.0, "aw": 1.9, "lw": 2.1, "st": 4.2, "hunch": 0.18, "crouch": 0.2,
				"skin": Color("#5a6a5a"), "top": Color("#403048"), "top2": Color("#4a3a54"), "pants": Color("#30283a"), "boot": Color("#201828"),
				"glove": Color("#3a4a40"), "belt": Color("#2a2030"), "head": "face", "eye": Color("#e0f0a0"), "eyeGlow": 1,
				"atk": "xbow", "wF": "rifle", "grip2": 8.0, "wpnC": Color("#4a3a30"), "wpnM": Color("#5a6a5a"), "magic": Color("#a0d070"),
				"cape": Color("#3a2c44"), "capeL": 0.85,
			})
			s.x = {"cap": _caps([[0, 0, -0.12, 17, 8]])[0]}
		"rotmother_cultist":
			s = H.style({
				"leg": 15.0, "torso": 13.0, "headR": 5.0, "tw": 11.0, "ww": 8.5, "aw": 1.9, "st": 2.6, "hunch": 0.08,
				"robe": 2, "rw": 20.0, "tatter": 1.8, "robeC": Color("#6a6a50"), "top": Color("#6a6a50"), "top2": Color("#606048"),
				"skin": Color("#a89878"), "glove": Color("#a89878"), "boot": Color("#2a2a20"),
				"head": "hood", "hood": Color("#74745a"), "hoodPeak": 0.8, "faceC": Color("#181810"), "eye": Color("#e0f070"), "eyeGlow": 1,
				"atk": "channel", "magic": Color("#b0e060"), "fx": "spore", "castAt": "front",
			})
			var sp := []
			for i in 7:
				sp.append([-6.0 + E.hr(i * 2.3) * 12.0, -2.0 - E.hr(i * 4.1) * 24.0, E.prep(E.lumpP(0, 0, 1.4 + E.hr(i) * 1.2, 1.2 + E.hr(i) * 0.8, 6, 0.3, i * 3))])
			s.x = {"spots": sp, "mask": E.prep(E.S([0.4, -3.6, 5.6, -3.8, 6.6, 0.0, 5.0, 3.8, 1.2, 4.0, 0.0, 0.5], 2))}
		"fungal_queen":
			s = {"x": {
				"throne": E.prep(E.S([-36, 0, -34, -14, -24, -26, -10, -30, 10, -30, 24, -26, 34, -14, 36, 0], 2)),
				"caps": _caps([[-30, -18, -0.5, 18, 10], [-18, -28, -0.2, 16, 9], [20, -27, 0.25, 16, 9], [31, -16, 0.55, 18, 10], [-38, -4, -0.9, 12, 7], [38, -3, 0.9, 12, 7]]),
				"body": E.prep(E.S([-8, -30, -7, -48, -4, -58, 4, -58, 7, -48, 8, -30], 2)),
				"lap": E.prep(E.S([-14, -26, 14, -26, 16, -32, 8, -36, -8, -36, -16, -32], 2)),
				"head": E.prep(E.ellP(0, 0, 6.0, 6.6, 0, 20)),
				"hair": E.prep(E.S([-6.5, 2, -7, -4, -3, -8, 3, -8, 7, -4, 6.5, 2, 5, 9, 2, 3, -2, 3, -5, 9], 2)),
				"crown": _caps([[-4, 0, -0.4, 5, 4], [0, -1, 0, 6, 5], [4, 0, 0.4, 5, 4]]),
				"arm": E.flat(E.capP(0, 0, 12, 0, 2.0, 1.4, 6)),
				"fore": E.flat(E.capP(0, 0, 11, 0, 1.4, 1.0, 6)),
				"hand": E.flat(E.S([0, -1.6, 3, -2.4, 4.6, -0.6, 3.4, 1.6, 0, 1.4], 1)),
			}}
		"rot_hound":
			s = Q.style({
				"species": "canine", "L": 20.0, "H": 11.0, "bw": 10.0, "lw": 1.9, "headR": 4.4, "snout": 5.4,
				"neck": 4.5, "neckA": 0.15, "tail": "thin", "tailL": 9.0, "tailA": 2.5,
				"fur": Color("#585e5a"), "furD": Color("#3a3e40"), "belly": Color("#707870"), "nose": Color("#141418"),
				"eye": Color("#c8f070"), "eyeGlow": 1, "pawC": Color("#30343a"), "tipC": Color("#6a7068"),
			})
			var pt := []
			var px := [-8.0, -2.0, 5.0, 9.0, -11.0, 1.0]
			var py := [-8.0, -9.0, -7.5, -4.0, -3.0, -3.0]
			for i in px.size():
				pt.append([px[i], py[i], E.prep(E.lumpP(0, 0, 3.0 + E.hr(i) * 1.6, 2.0 + E.hr(i * 2.0), 8, 0.35, i * 5))])
			s.x = {"patches": pt}
		"cap_crawler":
			s = C.spider_style({"cr": 5.0, "ra": 9.0, "rb": 5.0, "H": 8.0, "span": 21.0, "lw": 1.8, "legs": 3,
				"body": Color("#8a6a64"), "abd": Color("#7a5a58"), "leg": Color("#7a5c58"), "eye": Color("#e8e070"), "abdA": 0.05})
			s.x = {"cap": _caps([[0, 0, 0, 22, 11]])[0]}
		"spore_wyrm":
			s = C.worm_style({"n": 10, "r0": 6.5, "r1": 4.5, "len": 32.0, "col": Color("#b4b0b8"), "ring": Color("#e0905a"), "mouth": Color("#c86040"), "teeth": Color("#f0e8d0"), "dirt": Color("#5a4a48")})
			s.x = {"frill": _caps([[0, 0, 0, 9, 5]])[0]}
		"poison_cloud":
			var puffs := []
			var px := [-10.0, 0.0, 10.0, -6.0, 6.0, 0.0, -12.0, 12.0]
			var py := [-22.0, -28.0, -21.0, -12.0, -13.0, -18.0, -10.0, -9.0]
			var pr := [9.0, 10.0, 8.5, 9.0, 8.5, 9.0, 6.0, 6.0]
			for i in px.size():
				puffs.append([px[i], py[i], E.prep(E.lumpP(0, 0, pr[i], pr[i] * 0.86, 9, 0.12, i * 7))])
			s = {"x": {"puffs": puffs, "swirl": E.SO([-8, -16, -2, -22, 5, -19, 4, -13, -2, -12], 2), "eye": E.flat(E.S([-1.5, -0.6, 1.8, -1.0, 1.0, 0.8], 1))}}
		"rotfather":
			s = Q.style({
				"species": "bear", "L": 28.0, "H": 15.0, "bw": 18.0, "lw": 3.4, "headR": 6.4, "snout": 7.0, "neck": 4.0, "neckA": 0.3,
				"tail": "stub", "tailL": 4.0, "tailA": 2.6, "fur": Color("#4e4e56"), "furD": Color("#34343c"), "belly": Color("#606068"),
				"nose": Color("#141418"), "eye": Color("#f0c060"), "eyeGlow": 1, "pawC": Color("#2c2c34"),
			})
			s.x = {"shell": E.prep(E.S([-22, 0, -20, -10, -12, -17, 0, -19, 12, -17, 20, -10, 22, 0, 0, 3], 2)), "rim": E.SO([-21, 0.5, 0, 3.5, 21, 0.5], 1),
				"spot": E.flat(E.ellP(0, 0, 1.8, 1.2, 0, 10))}
		"great_sporeling":
			s = {"x": {
				"egg": E.prep(E.S([-13, -8, -14, -22, -9, -34, 0, -38, 9, -34, 14, -22, 13, -8, 0, -2], 2), 0.12, 0.48),
				"stem": E.prepb(E.S([-4, 0, -3, -4, 3, -4, 4, 0], 1)),
				"base": E.prep(E.ellP(0, -0.5, 8, 2.2, 0, 16)),
				"spike": E.prep(E.V([-2.4, 0, 0, -6, 2.4, 0])),
				"pore": E.flat(E.ellP(0, 0, 1.2, 1.0, 0, 10)),
				"eye": E.flat(E.ellP(0, 0, 1.6, 2.2, 0, 12)),
			}}
		"rotmothers_hand":
			s = C.spider_style({"cr": 10.0, "ra": 1.0, "rb": 1.0, "H": 22.0, "span": 44.0, "lw": 3.4, "legs": 3,
				"body": Color("#8a6660"), "abd": Color("#8a6660"), "leg": Color("#7a5a56"), "eye": Color("#00000000"), "fang": Color("#00000000")})
			var fingers := []
			var fx := [-15.0, -6.0, 3.0, 12.0]
			var fl := [20.0, 26.0, 25.0, 19.0]
			for i in 4:
				fingers.append([fx[i], fl[i], E.flat(E.capP(0, 0, 0, -fl[i] * 0.55, 3.6, 3.2, 6)), E.flat(E.capP(0, 0, 0, -fl[i] * 0.5, 3.2, 2.6, 6)),
					E.flat(E.V([-2.2, -fl[i] * 0.48, 0, -fl[i] * 0.62, 2.2, -fl[i] * 0.48]))])
			s.x = {"palm": E.prep(E.S([-20, -2, -21, -22, -12, -30, 12, -30, 20, -22, 22, -4, 10, 4, -10, 4], 2)),
				"thumb": E.flat(E.capP(0, 0, 14, -8, 3.8, 3.0, 6)), "fingers": fingers,
				"eyeW": E.prep(E.ellP(0, 0, 9, 7, 0, 22)), "iris": E.flat(E.ellP(0, 0, 4.4, 4.4, 0, 18)), "pupil": E.flat(E.ellP(0, 0, 1.6, 3.6, 0, 12)),
				"lid": E.SO([-9, 0, 0, -7.5, 9, 0], 1), "lid2": E.SO([-9, 0, 0, 7.5, 9, 0], 1), "crease": E.SO([-14, -14, -4, -8, 6, -12], 1)}
	return s


# ------------------------------------------------------------------ mushroom knight / warlord
static func _mushroom_knight(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("mushroom_knight")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	p.shp(s.x.face, Color("#5a4858"))
	p.glow(3.0, 1.6, 2.4, Color("#f0e0a0"), 0.6)
	p.circ(3.6, 1.6, 0.7, Color("#fff0c0"))
	p.circ(0.8, 1.6, 0.6, Color("#fff0c0"))
	p.push()
	p.tl(0, 0.5)
	_draw_cap(p, s.x.cap, Color("#9a7480"), Color("#e0c8c0"), Color("#c8b0a8"))
	p.line(s.x.gill, Color("#5a3c48"), 0.6)
	p.pop()
	p.pop()
	H.draw_front(p, a, s, P)


static func _mushroom_warlord(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("mushroom_warlord")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	p.shp(s.x.face, Color("#3a1e2a"))
	p.glow(2.6, 1.4, 2.4, Color("#ff7050"), 0.6)
	p.circ(3.0, 1.4, 0.6, Color("#ffb090"))
	p.circ(0.6, 1.4, 0.55, Color("#ffb090"))
	_draw_cap(p, s.x.cap, Color("#8a2e3a"), Color("#e8c8c0"), Color("#c0a8a0"))
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ rot_troll
static func _rot_troll(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("rot_troll")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.push()
	p.tl(4.0, -8.0)
	p.shp(s.x.belly, Color("#9aaa78"), false)
	p.pop()
	p.shp(s.x.loin, Color("#5a4040"))
	for g in s.x.growth:
		p.push()
		p.tl(g[0], g[1])
		p.shp(g[2], Color("#a87878"))
		p.circ(-0.8, -0.8, 0.7, Color("#e8c8b0"))
		p.pop()
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	p.shp(s.x.head, s.skin)
	p.circ(3.2, -2.0, 0.9, Color("#f0e080"))
	p.circ(3.4, -2.0, 0.45, Color("#1a1010"))
	p.shp(s.x.nose, Color("#90a274"))
	p.seg(1.0, 3.6, 5.0, 3.2, Color("#2a2a1a"), 0.7)
	p.pop()
	H.draw_front(p, a, s, P)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 8.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#90a070"), 6, 14.0)


# ------------------------------------------------------------------ spore_priest
static func _spore_priest(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("spore_priest")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x + 1.0, 0)
	p.shp(s.x.stole, Color("#6a8a40"))
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ mycelium mage / prophet
static func _mycelium(p: EnemyPainter, a: Dictionary, id: String) -> void:
	var s := _st(id)
	var P := H.pose(a, s)
	var tc := Color("#d8c4cc") if id == "mycelium_mage" else Color("#dcdcdc")
	p.oline(s.x.root1, E.dk(tc, 0.3), 1.2)
	p.oline(s.x.root2, E.dk(tc, 0.3), 1.2)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x + P.sway * 0.5, 0)
	for i in s.x.tend.size():
		p.push()
		p.skew(sin(float(a.gt) * 1.5 + i) * 0.05)
		p.line(s.x.tend[i], tc, 1.0)
		p.pop()
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	# tendrils dripping from the casting arm
	p.push()
	p.tl(P.elbF.x, P.elbF.y)
	p.rot(sin(float(a.gt) * 2.0) * 0.2)
	p.line(s.x.armT, tc, 0.8)
	p.pop()


# ------------------------------------------------------------------ spore_thrower
static func _spore_thrower(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("spore_thrower")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	for q in s.x.puffs:
		p.push()
		p.tl(q[0], q[1])
		p.shp(q[2], Color("#e8925a"))
		p.circ(-1.0, -1.2, 0.8, Color("#ffd8a8"))
		p.pop()
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	if not (a.st == "attack" and float(a.k) > 0.25):
		p.push()
		p.tl(P.handF.x + 1.5, P.handF.y - 2.0)
		p.shp(s.x.ball, Color("#f0a060"))
		p.pop()


# ------------------------------------------------------------------ cap_sniper
static func _cap_sniper(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("cap_sniper")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.head.x - 0.5, P.head.y - 2.5)
	p.rot(P.hrot)
	_draw_cap(p, s.x.cap, Color("#4e7066"), Color("#a8c890"), Color("#9aa898"))
	p.pop()
	H.draw_front(p, a, s, P)
	if a.st == "attack" and float(a.k) < 0.5:
		var tip := P.handF + Vector2(cos(P.wF), sin(P.wF)) * 17.0
		p.glow(tip.x, tip.y, 5.0 * (1.0 - float(a.k) * 2.0), Color("#c0f080"), 1.0)


# ------------------------------------------------------------------ rotmother_cultist
static func _rotmother_cultist(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("rotmother_cultist")
	var P := H.pose(a, s)
	RigFx.summon_circle(p, a, 0.0, 15.0, s.magic)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x + P.sway * 0.5, 0)
	for q in s.x.spots:
		p.push()
		p.tl(q[0], q[1])
		p.shp(q[2], Color("#c88484"))
		p.pop()
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.draw(p, a, s)
	p.shp(s.x.mask, Color("#d0c4a8"))
	p.circ(4.2, -0.8, 0.8, Color("#20200c"))
	p.circ(1.8, -0.7, 0.7, Color("#20200c"))
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ fungal_queen (sentinel)
static func _fungal_queen(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("fungal_queen").x
	var aw := ArtStone.awake(a)
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var stone := Color("#4a4448")
	var skin := stone.lerp(Color("#d8bcd0"), aw)
	var capc := stone.lerp(Color("#b48aa0"), aw)
	var reach_ := 0.0
	if st == "windup":
		reach_ = E.eout(k)
	elif st == "attack":
		reach_ = 1.0 - k
	p.shp(x.throne, stone.lerp(Color("#8a6a78"), aw))
	for c in x.caps:
		_draw_cap(p, c, capc, stone.lerp(Color("#f0d8e0"), aw), stone.lerp(Color("#d8c8c8"), aw))
	p.shp(x.lap, stone.lerp(Color("#a07890"), aw))
	p.shp(x.body, skin)
	# four arms fanning out, reaching while she telegraphs
	var sx := [-6.0, 6.0, -6.0, 6.0]
	var sy := [-52.0, -52.0, -44.0, -44.0]
	var ang0 := [-2.4, -0.7, -2.8, -0.3]
	for i in 4:
		var w := sin(gt * 1.6 + i * 1.3) * 0.12
		var a1: float = ang0[i] + w + (0.35 * reach_ if i % 2 == 1 else -0.2 * reach_)
		var el := Vector2(sx[i], sy[i]) + Vector2(cos(a1), sin(a1)) * 12.0
		var a2 := a1 + (0.9 if i % 2 == 0 else -0.9) + w
		p.push()
		p.tl(sx[i], sy[i])
		p.rot(a1)
		p.shf(x.arm, E.dk(skin, 0.15) if i >= 2 else skin)
		p.pop()
		p.push()
		p.tl(el.x, el.y)
		p.rot(a2)
		p.shf(x.fore, E.dk(skin, 0.15) if i >= 2 else skin)
		p.tl(11.0, 0)
		p.shf(x.hand, skin)
		p.pop()
	p.push()
	p.tl(0, -64.0)
	p.shp(x.hair, stone.lerp(Color("#7a5a70"), aw))
	p.shp(x.head, skin)
	if aw > 0.05:
		p.glow(2.0, 0, 4.0, Color("#c8f080"), aw)
		p.circ(3.0, -0.5, 0.9, E.al(Color("#e8ffb0"), aw))
		p.circ(-0.8, -0.5, 0.8, E.al(Color("#e8ffb0"), aw))
	p.tl(0, -6.0)
	for c in x.crown:
		_draw_cap(p, c, capc, stone.lerp(Color("#f0d8e0"), aw), skin)
	p.pop()
	if aw > 0.05:
		RigFx.motes(p, a, -34.0, 34.0, -20.0, 50.0, Color("#c8f080"), 8, 0.9 * aw)
	if st == "attack":
		RigFx.cast(p, a, Vector2(22.0, -58.0), Color("#a0e060"), "spore")


# ------------------------------------------------------------------ rot_hound
static func _rot_hound(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("rot_hound")
	var P := Q.pose(a, s)
	Q.streaks(p, a, -16, -22, -8, Color("#b0c890"))
	Q.draw_back(p, a, s, P)
	Q.draw_body(p, a, s, P)
	p.push()
	p.tl(P.body.x, P.body.y)
	p.rot(P.pitch)
	for q in s.x.patches:
		p.push()
		p.tl(q[0], q[1])
		p.shp(q[2], Color("#90a868"), false)
		p.pop()
	p.pop()
	Q.draw_front(p, a, s, P)
	RigFx.motes(p, a, -10.0, 10.0, -16.0, 14.0, Color("#c8e890"), 4, 0.6)


# ------------------------------------------------------------------ cap_crawler
static func _cap_crawler(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("cap_crawler")
	RigQuad.streaks(p, a, -16, -18, -6, Color("#d0b098"))
	var r := C.spider(p, a, s)
	p.push()
	p.setx(r.abd_at)
	p.tl(2.0, 2.0)
	_draw_cap(p, s.x.cap, Color("#a87a6c"), Color("#e8d0b8"), Color("#c8b0a0"))
	p.pop()


# ------------------------------------------------------------------ spore_wyrm
static func _spore_wyrm(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("spore_wyrm")
	var r := C.worm(p, a, s)
	if r.has("head"):
		p.push()
		p.setx(r.head)
		p.tl(-2.0, -6.0)
		p.rot(-0.5)
		_draw_cap(p, s.x.frill, Color("#c8b8c0"), Color("#a0d060"), Color("#c0b0b8"))
		p.pop()
	if a.st == "windup" or a.st == "attack":
		RigFx.motes(p, a, -6.0, 14.0, -20.0, 20.0, Color("#b0e070"), 6, 0.8)


# ------------------------------------------------------------------ poison_cloud (bomber)
static func _poison_cloud(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("poison_cloud").x
	var gt: float = a.gt
	var st: String = a.st
	var k: float = a.k
	var swell := 1.0
	var al_ := 0.92
	if st == "windup":
		swell = 1.0 + 0.18 * E.eout(k) + sin(gt * (14.0 + 20.0 * k)) * 0.04 * k
	elif st == "die":
		swell = 1.0 + 0.8 * E.eout(k)
		al_ = 0.92 * (1.0 - k)
	p.push()
	p.tl(0, -18.0)
	p.sc(swell, swell)
	p.tl(0, 18.0)
	var c1 := Color(0.47, 0.6, 0.42, al_)
	var c2 := Color(0.58, 0.72, 0.5, al_)
	for i in x.puffs.size():
		var q: Array = x.puffs[i]
		p.push()
		p.tl(float(q[0]) + sin(gt * 1.3 + i) * 1.2, float(q[1]) + cos(gt * 1.7 + i) * 1.0)
		p.shp(q[2], c1 if i % 2 == 0 else c2)
		p.pop()
	p.push()
	p.tl(0, 0)
	p.rot(sin(gt * 0.8) * 0.2)
	p.line(x.swirl, Color(0.75, 0.8, 0.75, 0.55 * al_), 1.2)
	p.pop()
	if st == "windup":
		p.glow(0, -18.0, 16.0 * k, Color("#c8ff80"), k)
	p.push()
	p.tl(4.0, -20.0)
	p.shf(x.eye, Color(0.15, 0.2, 0.12, al_))
	p.pop()
	p.push()
	p.tl(-2.0, -19.5)
	p.sc(0.85, 0.85)
	p.shf(x.eye, Color(0.15, 0.2, 0.12, al_))
	p.pop()
	p.pop()
	RigFx.motes(p, a, -14.0, 14.0, -6.0, 20.0, Color("#b8e090"), 6, 0.8)


# ------------------------------------------------------------------ rotfather
static func _rotfather(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("rotfather")
	var P := Q.pose(a, s)
	Q.streaks(p, a, -22, -34, -10, Color("#c0a090"))
	Q.draw_back(p, a, s, P)
	Q.draw_body(p, a, s, P)
	p.push()
	p.tl(P.body.x - 1.0, P.body.y - 14.0)
	p.rot(P.pitch)
	p.shp(s.x.shell, Color("#9e6e5e"))
	p.line(s.x.rim, Color("#d8a888"), 1.4)
	for i in 6:
		p.push()
		p.tl(-14.0 + i * 5.6, -10.0 + absf(i - 2.5) * 1.8 - (i % 2) * 2.0)
		p.shf(s.x.spot, Color("#f0dcc8"), false)
		p.pop()
	p.pop()
	Q.draw_front(p, a, s, P)
	RigFx.motes(p, a, -16.0, 16.0, -30.0, 16.0, Color("#f0c090"), 5, 0.8)


# ------------------------------------------------------------------ great_sporeling (slime)
static func _great_sporeling(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("great_sporeling").x
	var gt: float = a.gt
	var k: float = a.k
	var body := Color("#98b4a6")
	p.shp(x.base, Color("#383848"))
	p.shp(x.stem, Color("#484858"))
	if a.st == "die":
		for i in 6:
			var ang := PI + E.hr(i * 3.1) * PI
			var r := 6.0 + 14.0 * E.eout(k)
			p.circ(cos(ang) * r, -20.0 + sin(ang) * r + k * k * 14.0, 1.6 * (1.0 - k * 0.5), E.al(Color("#a0d060"), 1.0 - k))
		p.push()
		p.tl(0, -4.0)
		p.sc(1.0 + 0.4 * k, 1.0 - 0.7 * E.eout(k))
		p.tl(0, 4.0)
		p.shp(x.egg, E.al(body, 1.0 - k * 0.6))
		p.pop()
		return
	var wob := sin(gt * 4.0 + float(a.sd)) * 0.03
	p.push()
	p.tl(0, -4.0)
	p.sc(1.0 + wob, 1.0 - wob)
	p.tl(0, 4.0)
	for i in 5:
		p.push()
		p.tl(-8.0 + i * 4.0, -34.0 + absf(i - 2) * 2.6)
		p.rot((i - 2) * 0.3)
		p.shp(x.spike, Color("#b8c8c0"))
		p.pop()
	p.shp(x.egg, body)
	for i in 6:
		p.push()
		p.tl(-8.0 + E.hr(i * 2.1) * 16.0, -12.0 - E.hr(i * 3.3) * 20.0)
		p.shf(x.pore, Color("#6a8478"), false)
		p.pop()
	p.push()
	p.tl(5.5, -22.0)
	p.shf(x.eye, Color("#202830"))
	p.pop()
	p.push()
	p.tl(-0.5, -22.0)
	p.sc(0.85, 0.9)
	p.shf(x.eye, Color("#202830"))
	p.pop()
	p.circ(5.0, -22.8, 0.5, Color("#ffffff"))
	p.pop()


# ------------------------------------------------------------------ rotmothers_hand (boss charger)
static func _rotmothers_hand(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("rotmothers_hand")
	var x: Dictionary = s.x
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	RigQuad.streaks(p, a, -30, -40, -10, Color("#d0a898"))
	# tendril legs from the spider rig (its tiny body is hidden under the palm)
	var r := C.spider(p, a, s)
	var tc: Vector2 = r.tc
	var flex := sin(gt * 2.0) * 0.06
	var curl := 0.0
	if st == "windup":
		curl = E.eout(k)
	elif st == "attack":
		curl = -0.3
	var flesh := Color("#9a746a")
	p.push()
	p.tl(tc.x - 2.0, tc.y - 6.0)
	p.rot(-0.1 + flex)
	# fingers (back to front), curling while it winds up
	for f in x.fingers:
		p.push()
		p.tl(f[0], -26.0)
		p.rot(float(f[0]) * 0.012 + flex)
		p.shf(f[2], flesh)
		p.tl(0, -float(f[1]) * 0.55)
		p.rot(curl * 1.1)
		p.shf(f[3], E.lt(flesh, 0.05))
		p.shf(f[4], Color("#e8d0c0"))
		p.pop()
	p.push()
	p.tl(-18.0, -12.0)
	p.rot(-0.4 - curl * 0.5)
	p.shf(x.thumb, flesh)
	p.pop()
	p.shp(x.palm, flesh)
	p.line(x.crease, E.dk(flesh, 0.35), 0.8)
	# the eye in the palm
	p.push()
	p.tl(0, -14.0)
	var open := 1.0 if fposmod(gt, 4.0) > 0.15 else 0.1
	p.sc(1.0, open)
	p.shp(x.eyeW, Color("#efe4d8"))
	var look := Vector2(1.6 + sin(gt * 0.9) * 1.2, sin(gt * 1.3) * 0.8)
	p.push()
	p.tl(look.x, look.y)
	p.shf(x.iris, Color("#88c048"))
	p.shf(x.pupil, Color("#141010"))
	p.pop()
	p.line(x.lid, E.dk(flesh, 0.4), 1.4)
	p.line(x.lid2, E.dk(flesh, 0.4), 1.0)
	p.pop()
	p.pop()
	if st == "recover":
		RigFx.dust(p, 30.0, 0.0, k, Color("#a08870"), 6, 16.0)
