class_name ArtAsh
extends RefCounted
## Ash Halls enemies, drawn procedurally (sheet px, feet origin, facing +x).

const E := preload("enemy_painter.gd")
const H := preload("rig_humanoid.gd")
const Q := preload("rig_quad.gd")
const C := preload("rig_creatures.gd")

const EMBER := Color("#f07a30")
const HOT := Color("#ffd27a")

const PAL := {
	"cinder_knight": [Color("#181020"), Color("#302838"), Color("#f07a30")],
	"slag_golem": [Color("#402028"), Color("#803828"), Color("#c87038")],
	"ashen_ogre": [Color("#302838"), Color("#807878"), Color("#b0a098")],
	"ember_wisp": [Color("#682828"), Color("#e07030"), Color("#f8d878")],
	"ash_pilgrim": [Color("#282830"), Color("#605058"), Color("#f08030")],
	"soot_stalker": [Color("#101020"), Color("#282838"), Color("#f08030")],
	"molten_archer": [Color("#402828"), Color("#985040"), Color("#f0b060")],
	"firewhirl_adept": [Color("#402020"), Color("#783830"), Color("#f08030")],
	"ember_cultist": [Color("#382028"), Color("#704038"), Color("#f0a040")],
	"smoke_shade": [Color("#282830"), Color("#585860"), Color("#8a8a92")],
	"magma_hound": [Color("#201820"), Color("#582828"), Color("#f08030")],
	"magma_worm": [Color("#502830"), Color("#883828"), Color("#f07028")],
	"molten_knight": [Color("#201828"), Color("#402028"), Color("#f08040")],
	"fire_lord": [Color("#281820"), Color("#b84830"), Color("#f8c058")],
	"obsidian_king": [Color("#101020"), Color("#303048"), Color("#f08040")],
	"ash_wraith_lord": [Color("#282030"), Color("#606068"), Color("#904838")],
	"the_smoldering": [Color("#181020"), Color("#302838"), Color("#f08040")],
}

static var _S := {}


static func draw(id: String, p: EnemyPainter, a: Dictionary) -> void:
	match id:
		"cinder_knight", "molten_knight":
			_knight(p, a, id)
		"slag_golem":
			_slag_golem(p, a)
		"ashen_ogre":
			_ashen_ogre(p, a)
		"ember_wisp":
			_ember_wisp(p, a)
		"ash_pilgrim":
			H.draw(p, a, _st(id))
		"soot_stalker":
			_soot_stalker(p, a)
		"molten_archer":
			_molten_archer(p, a)
		"firewhirl_adept":
			_firewhirl_adept(p, a)
		"ember_cultist":
			_ember_cultist(p, a)
		"smoke_shade":
			_smoke_shade(p, a)
		"magma_hound":
			_magma_hound(p, a)
		"magma_worm":
			_magma_worm(p, a)
		"fire_lord":
			_fire_lord(p, a)
		"obsidian_king":
			_obsidian_king(p, a)
		"ash_wraith_lord":
			_ash_wraith_lord(p, a)
		"the_smoldering":
			_the_smoldering(p, a)


static func _st(id: String) -> Dictionary:
	if not _S.has(id):
		_S[id] = _make(id)
	return _S[id]


static func _lava_rocks(list: Array, seed0: int) -> Array:
	var out := []
	for i in list.size():
		var r: Array = list[i]
		out.append([r[0], r[1], E.prep(E.lumpP(0, 0, r[2], float(r[2]) * 0.85, 8, 0.24, seed0 + i * 7))])
	return out


static func _make(id: String) -> Dictionary:
	var s := {}
	match id:
		"cinder_knight":
			s = H.style({
				"leg": 13.0, "torso": 12.0, "headR": 5.0, "tw": 14.0, "ww": 11.0, "aw": 2.6, "lw": 2.8, "ua": 6.5, "fa": 6.5, "st": 4.0,
				"hunch": 0.1, "torsoShape": "barrel", "skin": Color("#30283a"), "top": Color("#2e2636"), "top2": Color("#3a3044"),
				"pants": Color("#241e2c"), "boot": Color("#1a1420"), "glove": Color("#3a3044"), "belt": Color("#4a2a20"), "buckle": EMBER,
				"head": "helm", "hat": Color("#342c3e"), "eye": EMBER, "eyeGlow": 1,
				"atk": "heavy", "wF": "greatsword", "grip2": 4.0, "wLen": 0.9, "wpnC": Color("#3a2a2a"), "wpnM": Color("#4a3a3a"), "bladeC": Color("#5a4a4c"),
				"swooshC": Color("#ffb070"),
			})
			s.x = {"crack": E.V([-3, -10, 0, -7, -2, -4, 1, -1])}
		"molten_knight":
			s = H.style({
				"leg": 14.0, "torso": 13.0, "headR": 5.2, "tw": 15.0, "ww": 11.0, "aw": 2.8, "lw": 3.0, "ua": 7.0, "fa": 7.0, "st": 4.2,
				"hunch": 0.08, "torsoShape": "barrel", "skin": Color("#2e2432"), "top": Color("#2a2230"), "top2": Color("#36303e"),
				"pants": Color("#221c28"), "boot": Color("#18121c"), "glove": Color("#36303e"), "belt": Color("#3a2018"), "buckle": EMBER,
				"head": "helm", "hat": Color("#30283a"), "eye": EMBER, "eyeGlow": 1,
				"atk": "heavy", "wF": "greatsword", "grip2": 4.0, "wLen": 1.75, "wpnC": Color("#3a2620"), "wpnM": Color("#4a3a3a"), "bladeC": Color("#5a4648"),
				"swooshC": Color("#ffb070"),
				"pose": {"rest": [0.7, 0.5, 0.5, 0.65, 0.25, 0.25, 0.06, 0.15], "wind": [-0.15, -0.95, -0.05, -0.8, -2.45, -2.45, -0.15, 0.3], "atk": [0.95, 0.25, 0.8, 0.35, 0.35, 0.35, 0.25, 0.3]},
			})
			s.x = {"crack": E.V([-3, -10, 0, -7, -2, -4, 1, -1])}
		"slag_golem":
			s = H.style({
				"leg": 11.0, "torso": 17.0, "headR": 4.0, "tw": 28.0, "ww": 20.0, "aw": 4.4, "lw": 4.4, "ua": 8.5, "fa": 9.0,
				"st": 5.0, "hunch": 0.25, "headX": 4.0, "neck": -3.5, "torsoShape": "hunch", "pants": Color("#4a2420"), "boot": Color("#3a1c18"),
				"head": "none", "atk": "slam", "armF": 0, "armB": 0,
			})
			s.x = {"rocks": _lava_rocks([[-10, -14, 7], [-2, -18, 7.5], [7, -14, 6.5], [-13, -5, 5.5], [-4, -8, 6.5], [6, -5, 6], [-8, -0, 5], [2, 0, 5]], 3),
				"fist": E.prep(E.lumpP(0, 0, 4.8, 4.2, 8, 0.2, 21)),
				"cracks": [E.V([-12, -12, -7, -9, -9, -4]), E.V([-2, -22, 0, -15, -3, -10, 2, -6]), E.V([5, -16, 9, -11, 7, -6]), E.V([-6, -3, 0, 0, 4, -2])]}
		"ashen_ogre":
			s = H.style({
				"leg": 20.0, "torso": 30.0, "headR": 8.0, "tw": 40.0, "ww": 30.0, "aw": 6.4, "lw": 6.2, "ua": 14.0, "fa": 14.0,
				"st": 7.0, "hunch": 0.42, "headX": 7.0, "neck": -3.0, "torsoShape": "hunch", "handR": 5.4, "footL": 7.0,
				"skin": Color("#8a8282"), "top": Color("#827a7a"), "top2": Color("#8a8282"), "pants": Color("#4a3e3e"), "boot": Color("#5a4c4c"),
				"head": "none", "atk": "slam",
				"pose": {"rest": [0.4, 0.92, -0.15, 0.95, 1.2, 1.57, 0.42, 0.25], "wind": [-0.1, -0.95, -0.35, -0.9, -1.9, -1.57, 0.1, 0.1], "atk": [0.9, 0.6, 0.65, 0.65, 0.7, 0.6, 0.55, 0.45]},
			})
			s.x = {"head": E.prep(E.S([-7, -4, -4, -9, 4, -9.5, 8, -4, 9.5, 2, 6, 7.5, -2, 8, -7.5, 3], 2)), "nose": E.prep(E.S([6, -2, 11, 1.5, 9.5, 5, 6.5, 4], 1)),
				"ear": E.prep(E.S([-5, -4, -10, -7, -8.5, -1, -5, 1], 1)), "chest": E.SO([-6, -22, 2, -18, 8, -21], 1), "scar": E.V([3, -6, 6, -1])}
		"ember_wisp":
			s = {"x": {"eye": E.flat(E.S([-1.6, -1.0, 1.8, -1.6, 1.2, 1.2], 1)), "mouth": E.flat(E.S([-2.8, 0, 2.8, -0.6, 1.8, 2.4, -1.6, 2.2], 1))}}
		"ash_pilgrim":
			s = H.style({
				"leg": 14.0, "torso": 12.0, "headR": 5.2, "tw": 12.0, "ww": 9.5, "aw": 2.0, "st": 2.8, "hunch": 0.18, "headX": 1.4,
				"robe": 2, "rw": 22.0, "tatter": 2.6, "robeC": Color("#5e5258"), "top": Color("#5e5258"), "top2": Color("#544a50"),
				"skin": Color("#6a5a58"), "glove": Color("#7a6a66"), "boot": Color("#201820"),
				"head": "hood", "hood": Color("#665a60"), "hoodPeak": 1.0, "faceC": Color("#141014"), "eye": EMBER, "eyeGlow": 1,
				"atk": "cast", "wF": "orb", "magic": Color("#f08030"), "fx": "fire", "castAt": "front",
			})
		"soot_stalker":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 5.2, "tw": 12.0, "ww": 9.0, "aw": 2.2, "lw": 2.6, "ua": 7.0, "fa": 7.0, "st": 6.0,
				"hunch": 0.25, "crouch": 0.35, "skin": Color("#2a2836"), "top": Color("#22202e"), "top2": Color("#2a2836"),
				"pants": Color("#1c1a26"), "boot": Color("#121018"), "glove": Color("#2a2836"),
				"head": "hood", "hood": Color("#262434"), "hoodPeak": 0.3, "faceC": Color("#08060c"), "eye": EMBER, "eyeGlow": 1,
				"atk": "throw", "wF": "dagger", "wpnC": Color("#1a1418"), "bladeC": Color("#5a5060"), "cape": Color("#1e1c28"), "capeL": 0.8,
			})
		"molten_archer":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 4.8, "tw": 11.0, "ww": 8.5, "aw": 2.0, "lw": 2.2, "st": 5.4, "hunch": 0.06, "crouch": 0.2,
				"skin": Color("#a85a44"), "top": Color("#9a4e3c"), "top2": Color("#a85a44"), "pants": Color("#8a4434"), "boot": Color("#6a3428"),
				"glove": Color("#b8664c"), "head": "face", "eye": HOT, "eyeGlow": 1,
				"atk": "bow", "wF": "bow", "wpnC": Color("#7a3a28"), "wLen": 1.25, "arrowC": EMBER,
			})
			s.x = {"veins": [E.V([-2, -10, 0, -6, -1, -2]), E.V([2, -9, 3, -4])]}
		"firewhirl_adept":
			s = H.style({
				"leg": 14.0, "torso": 13.0, "headR": 5.4, "tw": 13.0, "ww": 10.0, "aw": 2.1, "st": 2.8, "hunch": 0.1, "headX": 1.0,
				"robe": 2, "rw": 22.0, "tatter": 1.6, "robeC": Color("#7a3a30"), "top": Color("#7a3a30"), "top2": Color("#6a3228"),
				"skin": Color("#a87050"), "glove": Color("#a87050"), "boot": Color("#2a1818"),
				"head": "hood", "hood": Color("#844036"), "hoodPeak": 1.1, "faceC": Color("#1a0c0c"), "eye": HOT, "eyeGlow": 1,
				"atk": "cast", "wF": "whirl", "magic": Color("#f07830"), "fx": "fire", "castAt": "front",
			})
			s.x = {"rock": E.prep(E.S([-16, 0, -12, -4, 12, -4.5, 17, 0, 10, 6, 2, 10, -6, 7], 2)), "sash": E.flat(E.V([-6, -1, 6, -1.4, 6, -3.2, -6, -2.8]))}
		"ember_cultist":
			s = H.style({
				"leg": 14.0, "torso": 13.0, "headR": 5.4, "tw": 13.0, "ww": 10.5, "aw": 2.2, "st": 2.8, "hunch": 0.08,
				"robe": 2, "rw": 22.0, "tatter": 1.2, "robeC": Color("#6a3c34"), "top": Color("#6a3c34"), "top2": Color("#5e342c"),
				"skin": Color("#b88a64"), "glove": Color("#b88a64"), "boot": Color("#201414"),
				"head": "hood", "hood": Color("#74443a"), "hoodPeak": 1.0, "faceC": Color("#100808"), "eye": HOT, "eyeGlow": 1,
				"atk": "channel", "wF": "torch", "wpnC": Color("#5a3a28"), "magic": Color("#f0a040"), "fx": "fire", "castAt": "tip",
				"pose": {"rest": [0.55, -0.35, -0.05, 0.75, -1.4, 1.6, 0.06, 0.05], "wind": [0.55, -0.9, -0.35, -0.85, -1.5, -1.57, -0.04, 0.05], "atk": [0.95, -0.4, 0.6, -0.2, -1.1, -1.2, 0.1, 0.05]},
			})
			s.x = {"sash": E.prep(E.S([-4, -18, 4, -18, 3, -4, 0, 0, -3, -4], 1)), "sigil": E.flat(E.starP(0, 0, 2.0, 0.8, 5, -PI * 0.5))}
		"smoke_shade":
			var pf := []
			var px := [0.0, -4.0, 5.0, -2.0, 3.0, -6.0, 1.0]
			var py := [-44.0, -36.0, -34.0, -26.0, -22.0, -16.0, -10.0]
			var pr := [9.0, 8.0, 7.5, 8.0, 7.0, 6.0, 5.0]
			for i in px.size():
				pf.append([px[i], py[i], E.prep(E.lumpP(0, 0, pr[i], pr[i] * 0.85, 9, 0.18, i * 5 + 2))])
			s = {"x": {"puffs": pf, "eye": E.flat(E.S([-1.6, -0.6, 1.8, -1.0, 1.2, 0.8], 1)), "arm": E.prep(E.S([0, -2, 8, -4, 13, -1, 9, 2, 0, 2], 2))}}
		"magma_hound":
			s = Q.style({
				"species": "canine", "L": 19.0, "H": 11.0, "bw": 11.0, "lw": 2.2, "headR": 4.6, "snout": 5.4,
				"neck": 4.5, "neckA": 0.1, "tail": "thin", "tailL": 9.0, "tailA": 2.5,
				"fur": Color("#3a2428"), "furD": Color("#281a1e"), "belly": Color("#4a2c2c"), "nose": Color("#141010"),
				"eye": HOT, "eyeGlow": 1, "pawC": Color("#241418"), "tipC": EMBER,
			})
			s.x = {"cracks": [E.V([-10, -8, -6, -5, -8, -1]), E.V([-3, -9, -1, -4, 2, -6, 4, -1]), E.V([6, -8, 9, -4, 8, 1]), E.V([-12, -2, -9, 2])]}
		"magma_worm":
			s = C.worm_style({"n": 9, "r0": 7.0, "r1": 4.8, "len": 30.0, "col": Color("#6a2c2c"), "ring": EMBER, "mouth": Color("#f08030"), "teeth": Color("#2a1814"), "dirt": Color("#3a2424")})
		"fire_lord":
			s = H.style({
				"leg": 20.0, "torso": 17.0, "headR": 6.0, "tw": 15.0, "ww": 12.0, "aw": 2.4, "ua": 9.0, "fa": 9.0, "st": 3.2, "hunch": 0.06,
				"robe": 2, "rw": 26.0, "tatter": 2.4, "robeC": Color("#2a1c24"), "top": Color("#2a1c24"), "top2": Color("#34222c"),
				"skin": Color("#3a2a30"), "glove": Color("#3a2a30"), "boot": Color("#140c10"),
				"head": "hood", "hood": Color("#2e2028"), "hoodPeak": 0.5, "faceC": Color("#0a0608"), "eye": HOT, "eyeGlow": 1,
				"atk": "cast", "wF": "orb", "magic": Color("#ff8a30"), "fx": "fire", "castAt": "front",
			})
		"obsidian_king":
			s = H.style({
				"leg": 26.0, "torso": 30.0, "headR": 8.0, "tw": 40.0, "ww": 26.0, "aw": 6.0, "lw": 6.0, "ua": 15.0, "fa": 15.0,
				"st": 9.0, "hunch": 0.12, "headX": 2.0, "torsoShape": "barrel", "handR": 5.0, "footL": 7.0,
				"skin": Color("#2a2a3c"), "top": Color("#26263a"), "top2": Color("#30304a"), "pants": Color("#1e1e2e"), "boot": Color("#161624"),
				"glove": Color("#34344c"), "head": "helm", "hat": Color("#2a2a40"), "eye": EMBER, "eyeGlow": 1,
				"atk": "slam1", "wF": "mace", "wLen": 2.3, "wpnC": Color("#2a2234"), "wpnM": Color("#3a3450"),
				"pose": {"rest": [0.62, 0.2, -0.2, 0.9, -1.45, 1.57, 0.1, 0.15], "wind": [-0.3, -0.92, 0.2, 0.7, -2.6, 1.57, -0.12, 0.2], "atk": [0.95, 0.45, -0.4, 0.8, 0.7, 1.57, 0.3, 0.4]},
			})
			var pads := []
			for i in 4:
				pads.append([-6.0 + i * 4.0, -2.0 - (i % 2) * 2.0, (i - 1.5) * 0.25, RigFx.prism_shape(6.0, 14.0 + (i % 2) * 4.0)])
			s.x = {"pads": pads, "crack": E.V([0, -28, -2, -20, 1, -14, -1, -6, 1, -1]), "plate": E.prepb(E.S([-15, -26, 13, -28, 16, -12, -15, -10], 1))}
		"ash_wraith_lord":
			s = H.style({
				"leg": 20.0, "torso": 17.0, "headR": 7.0, "tw": 16.0, "ww": 12.0, "aw": 2.6, "ua": 9.0, "fa": 9.0, "st": 3.0, "hunch": 0.22, "headX": 1.6,
				"robe": 2, "rw": 22.0, "tatter": 5.0, "robeC": Color("#6a6670"), "top": Color("#6a6670"), "top2": Color("#5e5a64"),
				"skin": Color("#8a8690"), "glove": Color("#9a96a0"), "boot": Color("#2a2830"),
				"head": "hood", "hood": Color("#74707a"), "hoodPeak": 1.0, "faceC": Color("#0c0a10"), "eye": Color("#f05030"), "eyeGlow": 1,
				"atk": "swing", "wF": "scythe", "wLen": 1.4, "wpnC": Color("#4a3a32"), "bladeC": Color("#9a4a3a"), "swooshC": Color("#ffb090"),
				"pose": {"rest": [0.55, 0.2, -0.15, 0.85, -1.0, 1.6, 0.2, 0.05], "wind": [-0.3, -0.9, 0.3, 0.6, -2.5, 1.6, 0.0, 0.1], "atk": [0.9, 0.35, -0.45, 0.75, 0.6, 1.6, 0.35, 0.1]},
			})
		"the_smoldering":
			s = H.style({
				"leg": 28.0, "torso": 40.0, "headR": 9.0, "tw": 56.0, "ww": 40.0, "aw": 9.0, "lw": 8.4, "ua": 20.0, "fa": 20.0,
				"st": 10.0, "hunch": 0.4, "headX": 10.0, "neck": -5.0, "torsoShape": "hunch", "handR": 8.0, "footL": 9.0,
				"skin": Color("#2c2230"), "top": Color("#2a2030"), "top2": Color("#30263a"), "pants": Color("#221a28"), "boot": Color("#1a1420"),
				"glove": Color("#f0e0c0"), "head": "none", "atk": "slam",
				"pose": {"rest": [0.4, 0.92, -0.15, 0.95, 1.2, 1.57, 0.42, 0.25], "wind": [-0.1, -0.95, -0.35, -0.9, -1.9, -1.57, 0.1, 0.1], "atk": [0.9, 0.6, 0.65, 0.65, 0.7, 0.6, 0.55, 0.45]},
			})
			s.x = {"cracks": [E.V([-20, -30, -12, -24, -14, -14, -6, -8]), E.V([4, -36, 8, -26, 4, -18, 10, -10]), E.V([-26, -12, -18, -6, -20, 0]), E.V([14, -30, 20, -22, 18, -12])],
				"head": E.prep(E.S([-8, -5, -5, -10, 5, -10.5, 10, -5, 11, 2, 7, 8, -2, 9, -8, 4], 2)), "brow": E.V([1, -5, 9, -3.5])}
	return s


# ------------------------------------------------------------------ knights
static func _knight(p: EnemyPainter, a: Dictionary, id: String) -> void:
	var s := _st(id)
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	var fl := 0.6 + 0.4 * sin(float(a.gt) * 5.0)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	if id == "molten_knight":
		p.glow(0, -7.0, 6.0, EMBER, fl)
		p.circ(0, -7.0, 2.0, HOT)
	p.line(s.x.crack, E.al(EMBER, fl), 0.8)
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	# embers along the blade
	var tip := P.handF + Vector2(cos(P.wF), sin(P.wF)) * 20.0 * float(s.wLen)
	RigFx.motes(p, a, minf(P.handF.x, tip.x), maxf(P.handF.x, tip.x), maxf(P.handF.y, tip.y), 12.0, EMBER, 5, 0.6)


# ------------------------------------------------------------------ slag_golem
static func _slag_golem(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("slag_golem")
	var P := H.pose(a, s)
	var rc := Color("#5a2c24")
	var fl := 0.6 + 0.4 * sin(float(a.gt) * 4.0)
	_slag_arm(p, s, P.shB, P.elbB, P.handB, E.dk(rc, 0.25), fl * 0.6)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.glow(-1.0, -9.0, 14.0, EMBER, 0.35 * fl)
	for r in s.x.rocks:
		p.push()
		p.tl(r[0], r[1])
		p.shp(r[2], rc)
		p.pop()
	for c in s.x.cracks:
		p.line(c, E.al(EMBER, fl), 1.1)
		p.line(c, E.al(HOT, fl * 0.8), 0.4)
	p.pop()
	p.glow(P.head.x + 2.0, P.head.y + 2.0, 3.0, HOT, 0.8)
	p.circ(P.head.x + 3.0, P.head.y + 2.0, 0.9, HOT)
	p.circ(P.head.x + 0.4, P.head.y + 2.0, 0.8, HOT)
	_slag_arm(p, s, P.shF, P.elbF, P.handF, rc, fl)
	RigFx.motes(p, a, -14.0, 14.0, -20.0, 18.0, EMBER, 6, 0.7)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 4.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#e07030"), 7, 14.0)


static func _slag_arm(p: EnemyPainter, s: Dictionary, sh: Vector2, el: Vector2, hand: Vector2, col: Color, fl: float) -> void:
	var r: Array = s.x.rocks
	for q in [[sh, 0.75, 1], [sh.lerp(el, 0.6), 0.55, 4], [el.lerp(hand, 0.45), 0.5, 3]]:
		p.push()
		p.tl(q[0].x, q[0].y)
		p.sc(q[1], q[1])
		p.shp(r[q[2]][2], col)
		p.pop()
	p.push()
	p.tl(hand.x, hand.y)
	p.glow(0, 0, 7.0, EMBER, fl * 0.6)
	p.shp(s.x.fist, Color("#8a3a24"))
	p.line(E.V([-2, -2, 0, 1, 2, -1]), E.al(HOT, fl), 0.8)
	p.pop()


# ------------------------------------------------------------------ ashen_ogre
static func _ashen_ogre(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("ashen_ogre")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.line(s.x.chest, E.dk(s.skin, 0.3), 1.2)
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	p.shp(s.x.ear, E.dk(s.skin, 0.1))
	p.shp(s.x.head, s.skin)
	p.circ(4.4, -2.0, 1.1, Color("#f0e8d0"))
	p.circ(4.7, -2.0, 0.55, Color("#1a1210"))
	p.seg(1.0, -4.6, 7.5, -3.6, Color("#3a3030"), 1.4)
	p.shp(s.x.nose, Color("#9a9090"))
	p.line(s.x.scar, Color("#c87070"), 0.7)
	p.seg(2.0, 5.0, 8.0, 4.4, Color("#2a2020"), 0.8)
	p.pop()
	H.draw_front(p, a, s, P)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 6.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#a09898"), 8, 20.0)


# ------------------------------------------------------------------ ember_wisp (bomber)
static func _ember_wisp(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("ember_wisp").x
	var gt: float = a.gt
	var st: String = a.st
	var k: float = a.k
	var fuse := E.eout(k) if st == "windup" else 0.0
	if st == "die":
		p.glow(0, -12.0, 14.0 * (1.0 - k), HOT, 1.0 - k)
		for i in 12:
			var ang := TAU * i / 12.0
			var r := 2.0 + 16.0 * E.eout(k)
			p.dot(cos(ang) * r, -12.0 + sin(ang) * r - k * 6.0, 1.0 * (1.0 - k), E.al(EMBER if i % 2 == 0 else HOT, 1.0 - k))
		return
	var sc_ := 1.0 + 0.25 * fuse
	p.push()
	p.tl(0, -2.0 + sin(gt * 3.0) * 1.0)
	p.sc(sc_, sc_)
	p.glow(0, -9.0, 11.0 + 6.0 * fuse, EMBER, 0.55 + 0.45 * fuse)
	# outlined body so it reads as a creature, flame tongues on top
	var f1 := sin(gt * 13.0) * 1.2
	var f2 := sin(gt * 17.0 + 1.0) * 1.4
	p.poly(E.S([-9, -1, -10, -9, -7, -15, -3 + f1, -21, 0, -16, 3 + f2, -24, 6, -15, 9, -12 + f1, 10, -5, 7, 0, 0, 1], 2), Color("#e2602a"))
	p.fill(E.S([-6, -2, -7, -8, -3, -13, 1 + f2 * 0.5, -17, 4, -12, 7, -7, 5, -2], 2), Color("#f39a3c"))
	p.fill(E.S([-3, -3, -3.5, -7, 0, -10, 3, -7, 2.5, -3], 2), HOT)
	p.push()
	p.tl(3.5, -9.0)
	p.shf(x.eye, Color("#3a1010"))
	p.pop()
	p.push()
	p.tl(-1.5, -8.6)
	p.sc(0.85, 0.85)
	p.shf(x.eye, Color("#3a1010"))
	p.pop()
	p.push()
	p.tl(1.5, -5.0)
	p.sc(1.0, 0.7 + 0.5 * fuse + 0.15 * sin(gt * 8.0))
	p.shf(x.mouth, Color("#3a1010"))
	p.pop()
	p.pop()
	RigFx.motes(p, a, -6.0, 6.0, -18.0, 10.0, HOT, 4, 0.6)


# ------------------------------------------------------------------ soot_stalker
static func _soot_stalker(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("soot_stalker")
	s.wF = "" if (a.st == "attack" and float(a.k) > 0.3) else "dagger"
	H.draw(p, a, s)
	# soot trailing off the body
	RigFx.motes(p, a, -10.0, 6.0, -6.0, 30.0, Color("#3a3644"), 7, 1.0)


# ------------------------------------------------------------------ molten_archer
static func _molten_archer(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("molten_archer")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	var fl := 0.6 + 0.4 * sin(float(a.gt) * 5.0)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	for v in s.x.veins:
		p.line(v, E.al(HOT, fl), 0.7)
	p.pop()
	H.draw_head(p, a, s, P)
	# flame hair
	p.push()
	p.tl(P.head.x - 1.0, P.head.y - 3.0)
	p.rot(-0.5 + P.hrot)
	RigFx.flame(p, 0, 0, 3.2, float(a.gt), Color("#f07a30"))
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ firewhirl_adept
static func _firewhirl_adept(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("firewhirl_adept")
	var gt: float = a.gt
	var hov := sin(gt * 2.0) * 1.5
	p.push()
	p.tl(0, -8.0 + hov)
	p.push()
	p.tl(0, 0.5)
	p.shp(s.x.rock, Color("#5a3a34"))
	p.pop()
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shf(s.x.sash, Color("#c08a50"))
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	p.pop()
	RigFx.motes(p, a, -10.0, 10.0, 0.0, 12.0, EMBER, 4, 0.6)


# ------------------------------------------------------------------ ember_cultist
static func _ember_cultist(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("ember_cultist")
	var P := H.pose(a, s)
	RigFx.summon_circle(p, a, 0.0, 15.0, Color("#f08030"))
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x + 1.0, P.hip.y + 4.0)
	p.shp(s.x.sash, Color("#b88a5a"))
	p.push()
	p.tl(0, -10.0)
	p.shf(s.x.sigil, Color("#5a2a20"))
	p.pop()
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ smoke_shade (flyer)
static func _smoke_shade(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("smoke_shade").x
	var gt: float = a.gt
	var lean := 0.0
	if a.st == "attack":
		lean = 0.35 * sin(float(a.k) * PI)
	# soft, outline-free puffs: dark core first, lighter billows over it
	for pass_ in 2:
		for i in range(x.puffs.size() - 1, -1, -1):
			var q: Array = x.puffs[i]
			var t := i / 6.0
			var drift := fposmod(gt * 0.25 + i * 0.13, 1.0)
			var xo := float(q[0]) + sin(gt * 1.6 + i * 0.9) * 2.0 * (0.3 + t) + lean * (50.0 + float(q[1])) * 0.5
			var sc_ := (1.0 + 0.08 * sin(gt * 2.0 + i)) * (1.15 if pass_ == 0 else 0.85)
			p.push()
			p.tl(xo + (1.5 if pass_ == 1 else 0.0), float(q[1]) - drift * 1.5 - (1.2 if pass_ == 1 else 0.0))
			p.sc(sc_, sc_)
			var c := Color(0.3, 0.3, 0.34, 0.85) if pass_ == 0 else Color(0.47, 0.47, 0.52, 0.55).lerp(Color(0.6, 0.6, 0.65, 0.5), 1.0 - t)
			p.fill(q[2].p, c)
			p.pop()
	# smoky arm reaching forward
	p.push()
	p.tl(4.0 + lean * 20.0, -30.0)
	p.rot(sin(gt * 1.4) * 0.15 + lean)
	p.fill(x.arm.p, Color(0.42, 0.42, 0.47, 0.85))
	p.pop()
	# wisps curling off the top
	for i in 3:
		var u := fposmod(gt * 0.5 + i * 0.33, 1.0)
		p.circ(-4.0 + i * 4.0 + sin(gt + i) * 3.0, -50.0 - u * 10.0, 3.0 * (1.0 - u), Color(0.55, 0.55, 0.6, 0.5 * (1.0 - u)))
	p.glow(3.0, -44.0, 5.0, Color("#ffb070"), 0.6)
	p.push()
	p.tl(4.5, -44.5)
	p.shf(x.eye, Color("#f8c890"))
	p.pop()
	p.push()
	p.tl(0.0, -44.0)
	p.sc(0.8, 0.8)
	p.shf(x.eye, Color("#f8c890"))
	p.pop()
	RigFx.motes(p, a, -6.0, 6.0, -4.0, 10.0, Color("#20202a"), 5, 1.0)


# ------------------------------------------------------------------ magma_hound
static func _magma_hound(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("magma_hound")
	var P := Q.pose(a, s)
	Q.streaks(p, a, -16, -22, -8, EMBER)
	Q.draw_back(p, a, s, P)
	Q.draw_body(p, a, s, P)
	var fl := 0.6 + 0.4 * sin(float(a.gt) * 4.0)
	p.push()
	p.tl(P.body.x, P.body.y)
	p.rot(P.pitch)
	for c in s.x.cracks:
		p.line(c, E.al(EMBER, fl), 1.2)
		p.line(c, E.al(HOT, fl), 0.45)
	p.pop()
	Q.draw_front(p, a, s, P)
	p.glow(P.head.x + 4.0, P.head.y + 2.0, 4.0, EMBER, 0.5 + 0.5 * P.jaw)
	RigFx.motes(p, a, -10.0, 12.0, -18.0, 14.0, EMBER, 5, 0.7)


# ------------------------------------------------------------------ magma_worm
static func _magma_worm(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("magma_worm")
	C.worm(p, a, s)
	RigFx.motes(p, a, -8.0, 8.0, -4.0, 22.0, EMBER, 6, 0.8)


# ------------------------------------------------------------------ fire_lord
static func _fire_lord(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("fire_lord")
	var gt: float = a.gt
	var surge := 0.0
	if a.st == "windup":
		surge = E.eout(a.k)
	elif a.st == "attack":
		surge = 1.0 - float(a.k)
	# the wave of fire rolling behind him
	for i in 6:
		var t := i / 5.0
		var x0 := lerpf(-30.0, -4.0, t)
		var r := lerpf(9.0, 6.0, t) * (1.0 + 0.25 * surge)
		RigFx.flame(p, x0, -1.0 - t * 6.0, r, gt + i * 0.7, Color("#e8582a") if i % 2 == 0 else Color("#f0902e"))
	for i in 4:
		RigFx.flame(p, -24.0 + i * 7.0, -2.0, 4.5, gt + 3.0 + i, HOT)
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.head.x - 1.0, P.head.y - 5.0)
	p.rot(-0.3)
	RigFx.flame(p, 0, 0, 5.0 + surge * 2.0, gt, Color("#f07030"))
	p.pop()
	H.draw_front(p, a, s, P)
	RigFx.motes(p, a, -30.0, 10.0, -6.0, 40.0, HOT, 8, 0.9)


# ------------------------------------------------------------------ obsidian_king
static func _obsidian_king(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("obsidian_king")
	var P := H.pose(a, s)
	var fl := 0.6 + 0.4 * sin(float(a.gt) * 3.0)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shp(s.x.plate, Color("#2e2e46"))
	p.glow(0, -14.0, 10.0, EMBER, 0.4 * fl)
	p.line(s.x.crack, E.al(EMBER, fl), 1.6)
	p.line(s.x.crack, E.al(HOT, fl), 0.6)
	p.pop()
	# towering obsidian pauldrons
	for side in 2:
		var at := P.shB if side == 0 else P.shF
		p.push()
		p.tl(at.x, at.y + 3.0)
		for q in s.x.pads:
			p.push()
			p.tl(q[0], q[1])
			p.rot(q[2])
			RigFx.prism(p, q[3], Color("#3a3454") if side == 0 else Color("#463e66"), 0.6)
			p.pop()
		p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 20.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#e07030"), 8, 26.0)


# ------------------------------------------------------------------ ash_wraith_lord (flyer)
static func _ash_wraith_lord(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("ash_wraith_lord")
	var gt: float = a.gt
	p.push()
	p.tl(0, -6.0 + sin(gt * 2.0) * 2.0)
	var b2 := a.duplicate()
	# a flyer's dive is its scythe sweep
	if a.st == "attack":
		b2.st = "attack"
	elif a.st == "windup":
		b2.st = "windup"
	elif a.st != "hurt" and a.st != "die":
		b2.st = "idle"
	H.draw(p, b2, s)
	p.pop()
	RigFx.motes(p, a, -14.0, 10.0, -4.0, 30.0, Color("#8a8690"), 8, 0.9)


# ------------------------------------------------------------------ the_smoldering
static func _the_smoldering(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("the_smoldering")
	var P := H.pose(a, s)
	var fl := 0.6 + 0.4 * sin(float(a.gt) * 3.5)
	H.draw_back(p, a, s, P)
	p.glow(P.handB.x, P.handB.y, 10.0, HOT, fl * 0.6)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	for c in s.x.cracks:
		p.line(c, E.al(EMBER, fl), 2.2)
		p.line(c, E.al(HOT, fl), 0.9)
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	p.shp(s.x.head, Color("#30263a"))
	p.line(s.x.brow, Color("#14101a"), 2.0)
	p.glow(6.0, -1.0, 5.0, EMBER, 0.8)
	p.circ(6.5, -1.0, 1.4, HOT)
	p.circ(2.0, -0.8, 1.2, HOT)
	p.line(E.V([2, 5, 6, 4.4, 9, 5.2]), E.al(EMBER, fl), 1.2)
	p.pop()
	H.draw_front(p, a, s, P)
	p.glow(P.handF.x, P.handF.y, 12.0, HOT, fl * 0.7)
	RigFx.motes(p, a, -30.0, 30.0, -40.0, 40.0, EMBER, 10, 1.1)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 10.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#e07030"), 9, 30.0)
