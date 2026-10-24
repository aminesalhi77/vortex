class_name ArtStone
extends RefCounted
## Stonebeds enemies, drawn procedurally (sheet px, feet origin, facing +x).

const E := preload("enemy_painter.gd")
const H := preload("rig_humanoid.gd")
const Q := preload("rig_quad.gd")
const C := preload("rig_creatures.gd")

const PAL := {
	"rock_golem": [Color("#483840"), Color("#887868"), Color("#b0a088")],
	"stone_mimic": [Color("#202020"), Color("#686868"), Color("#c03040")],
	"iron_sentinel": [Color("#201818"), Color("#6a4030"), Color("#58d8c8")],
	"dust_wraith": [Color("#504038"), Color("#887060"), Color("#c0a888")],
	"geomancer": [Color("#483838"), Color("#806050"), Color("#e8e0d0")],
	"boulder_thrower": [Color("#482828"), Color("#c08060"), Color("#8a8478")],
	"quake_archer": [Color("#402820"), Color("#805848"), Color("#a07050")],
	"shard_master": [Color("#282030"), Color("#705850"), Color("#504058")],
	"golem_binder": [Color("#282028"), Color("#484850"), Color("#a09888")],
	"cave_assassin": [Color("#101020"), Color("#303040"), Color("#a0a8b8")],
	"stone_stalker": [Color("#302830"), Color("#807868"), Color("#a09080")],
	"deep_worm": [Color("#584040"), Color("#987860"), Color("#b09878")],
	"pebble_crab": [Color("#403030"), Color("#887058"), Color("#a89080")],
	"ironclad_golem": [Color("#181020"), Color("#484858"), Color("#787070")],
	"mimic_mother": [Color("#100810"), Color("#584838"), Color("#e0b040")],
	"dust_lord": [Color("#484040"), Color("#887060"), Color("#c0a888")],
	"shard_princess": [Color("#283040"), Color("#7898a8"), Color("#c8e8f0")],
	"tunnel_tyrant": [Color("#504040"), Color("#887060"), Color("#c0a890")],
}

static var _S := {}


static func draw(id: String, p: EnemyPainter, a: Dictionary) -> void:
	match id:
		"rock_golem":
			_rock_golem(p, a)
		"stone_mimic":
			_mimic(p, a, _st(id), false)
		"mimic_mother":
			_mimic(p, a, _st(id), true)
		"iron_sentinel":
			_iron_sentinel(p, a)
		"dust_wraith":
			_dust_wraith(p, a)
		"geomancer":
			_geomancer(p, a)
		"boulder_thrower":
			_boulder_thrower(p, a)
		"quake_archer":
			_quake_archer(p, a)
		"shard_master":
			_shard_master(p, a)
		"golem_binder":
			_golem_binder(p, a)
		"cave_assassin":
			H.draw(p, a, _st(id))
		"stone_stalker":
			_stone_stalker(p, a)
		"deep_worm":
			C.worm(p, a, _st(id))
		"tunnel_tyrant":
			_tunnel_tyrant(p, a)
		"pebble_crab":
			_pebble_crab(p, a)
		"ironclad_golem":
			_ironclad(p, a)
		"dust_lord":
			_dust_lord(p, a)
		"shard_princess":
			_shard_princess(p, a)


static func _st(id: String) -> Dictionary:
	if not _S.has(id):
		_S[id] = _make(id)
	return _S[id]


## sentinels: 0 = dormant (stone-dark), 1 = awake
static func awake(a: Dictionary) -> float:
	match a.st:
		"dormant":
			return 0.0
		"wake":
			# 10 steps: colours that follow it stay a small, cacheable set
			return roundf(E.eout(a.k) * 10.0) / 10.0
	return 1.0


static func _make(id: String) -> Dictionary:
	var s := {}
	match id:
		"rock_golem":
			s = H.style({
				"leg": 13.0, "torso": 20.0, "headR": 5.0, "tw": 30.0, "ww": 22.0, "aw": 4.6, "lw": 4.6, "ua": 9.0, "fa": 9.5,
				"st": 5.5, "hunch": 0.25, "headX": 5.0, "neck": -3.5, "torsoShape": "hunch", "handR": 4.6, "footL": 5.0,
				"skin": Color("#8a7a66"), "top": Color("#7e6e5c"), "top2": Color("#8a7a66"), "pants": Color("#7a6a58"), "boot": Color("#6a5a4a"),
				"glove": Color("#9a8a74"), "head": "none", "atk": "slam", "armF": 0, "armB": 0,
			})
			var rocks := []
			var rx := [-10.0, -2.0, 7.0, -13.0, -4.0, 6.0, -8.0, 2.0]
			var ry := [-15.0, -19.0, -15.0, -6.0, -9.0, -6.0, -1.0, -1.0]
			var rr := [7.0, 7.5, 6.5, 5.5, 6.5, 6.0, 5.0, 5.0]
			for i in rx.size():
				rocks.append([rx[i], ry[i], E.prep(E.lumpP(0, 0, rr[i], rr[i] * 0.85, 8, 0.22, 11 + i * 7))])
			s.x = {"rocks": rocks, "head": E.prep(E.lumpP(0, 0, 5.2, 4.4, 8, 0.15, 3)), "fist": E.prep(E.lumpP(0, 0, 4.8, 4.2, 8, 0.2, 19)),
				"crack": E.V([-2, -3, 0, 0, -1, 3])}
		"stone_mimic":
			s = _mimic_style(42.0, 22.0, 15.0, Color("#6a6a6c"), Color("#2a2a2c"), Color("#8a2432"), 1.0)
		"mimic_mother":
			s = _mimic_style(84.0, 44.0, 30.0, Color("#6e5a44"), Color("#2c2620"), Color("#7a1a26"), 2.0)
			s.x.crownB = E.prep(E.S([-3, 0, -4, -9, -1.5, -13, 1.5, -10, 3, 0], 1))
			s.x.coin = E.prep(E.ellP(0, 0, 3.0, 1.4, 0, 14))
			s.x.tent = E.SO([0, 0, 6, 4, 12, 3, 18, 7], 2)
		"iron_sentinel":
			s = H.style({
				"leg": 18.0, "torso": 18.0, "headR": 5.8, "tw": 22.0, "ww": 15.0, "aw": 3.6, "lw": 3.6, "ua": 9.0, "fa": 9.0,
				"st": 4.6, "hunch": 0.08, "headX": 1.0, "torsoShape": "barrel", "handR": 3.6, "footL": 4.6,
				"skin": Color("#6a4030"), "top": Color("#6a4030"), "top2": Color("#5e3828"), "pants": Color("#5a3424"), "boot": Color("#4a2c20"),
				"glove": Color("#7a4a36"), "head": "helm", "hat": Color("#6e4432"), "eye": Color("#58e8d8"), "eyeGlow": 1, "atk": "punch",
			})
			s.x = {"core": E.flat(E.S([0, -3, 2.4, 0, 0, 3, -2.4, 0], 0)), "plate": E.prepb(E.S([-7, -16, 7, -16.5, 9, -9, -8, -8.5], 1)),
				"pad": E.prepb(E.S([-4.5, 2, -4, -3, 3, -4, 5, 0.5, 0, 4], 1))}
		"dust_wraith":
			var bands := []
			for i in 8:
				var t := i / 7.0
				bands.append(E.prep(E.ellP(0, 0, lerpf(19.0, 4.0, t), lerpf(5.0, 2.4, t), 0, 24)))
			s = {"x": {"bands": bands, "eye": E.flat(E.S([-1.6, -0.5, 1.8, -0.9, 1.2, 0.7], 1))}}
		"geomancer":
			s = H.style({
				"leg": 13.0, "torso": 12.0, "headR": 5.4, "tw": 13.0, "ww": 11.0, "aw": 2.2, "st": 3.0, "hunch": 0.08,
				"robe": 2, "rw": 24.0, "robeC": Color("#7e5c48"), "top": Color("#7e5c48"), "top2": Color("#6e4e3c"),
				"skin": Color("#b89478"), "boot": Color("#3a2820"),
				"head": "hood", "hood": Color("#866450"), "hoodPeak": 0.7, "faceC": Color("#2a1c18"), "eye": Color("#f0e0b0"), "eyeGlow": 1,
				"atk": "cast", "wB": "staff_crystal", "wF": "orb", "wpnC": Color("#5a4232"), "magic": Color("#e8dcc8"), "fx": "earth", "castAt": "front",
				"pose": {"rest": [0.4, 0.62, -0.55, 0.45, 0.0, -1.45, 0.05, 0.05], "wind": [0.95, -0.15, -0.5, 0.3, 0.0, -1.38, 0.08, 0.1], "atk": [1.0, -0.05, -0.5, 0.32, 0.0, -1.38, 0.14, 0.1]},
			})
			s.x = {"belt": E.flat(E.V([-6, -1, 6, -1.4, 6, -3.2, -6, -2.8])), "rune": E.flat(E.starP(0, 0, 1.6, 0.7, 4, 0.0))}
		"boulder_thrower":
			s = H.style({
				"leg": 17.0, "torso": 15.0, "headR": 6.0, "tw": 18.0, "ww": 13.0, "aw": 3.2, "lw": 3.2, "ua": 8.0, "fa": 8.0, "st": 4.8,
				"hunch": 0.1, "torsoShape": "barrel", "skin": Color("#c48464"), "top": Color("#c48464"), "top2": Color("#c48464"),
				"pants": Color("#6a4030"), "boot": Color("#5a3424"), "glove": Color("#c48464"),
				"head": "face", "hair": Color("#5a3020"), "hairLong": 1.4, "beard": Color("#5a3020"), "beardL": 1.6, "eye": Color("#1a1010"),
				"atk": "throw", "wF": "boulder", "rockC": Color("#8a8680"),
				"pose": {"rest": [0.1, -0.85, 0.35, -0.75, -1.2, 1.6, -0.02, 0.15], "wind": [-0.35, -0.9, 0.0, -0.85, -2.2, 1.6, -0.15, 0.3], "atk": [0.95, -0.05, 0.6, 0.1, 0.2, 1.6, 0.25, 0.2]},
			})
			s.x = {"loin": E.prep(E.S([-7, -2, 7, -2.5, 7.5, 4, 3, 6.5, -2, 4.5, -6, 7], 1)), "beardS": E.prep(E.S([-0.6, 1.0, 6.4, 0.8, 5.6, 5.6, 2.6, 8.6, 0.0, 5.0], 2))}
		"quake_archer":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 4.8, "tw": 11.0, "ww": 9.0, "aw": 1.9, "lw": 2.2, "st": 5.6, "hunch": 0.08, "crouch": 0.2,
				"skin": Color("#c89070"), "top": Color("#7a4a36"), "top2": Color("#8a5640"), "pants": Color("#5a3428"), "boot": Color("#3a2420"),
				"belt": Color("#3a2418"), "head": "face", "hair": Color("#7a4228"), "hairLong": 2.6, "eye": Color("#1a1010"),
				"atk": "bow", "wF": "bow", "wpnC": Color("#6a4028"), "wLen": 1.3, "arrowC": Color("#8a6a48"),
			})
			s.x = {"strap": E.V([-5, -12, 4, -2]), "pony": E.prep(E.S([-3, -2, -6, 0, -8.5, 5, -6.5, 9, -4.5, 4, -2.5, 1], 1))}
		"shard_master":
			s = H.style({
				"leg": 14.0, "torso": 12.5, "headR": 4.8, "tw": 11.0, "ww": 8.0, "aw": 1.8, "ua": 7.0, "fa": 7.0, "st": 2.6, "hunch": 0.1,
				"robe": 2, "rw": 18.0, "tatter": 2.2, "robeC": Color("#6e5448"), "top": Color("#6e5448"), "top2": Color("#5e463c"),
				"skin": Color("#5a4a50"), "glove": Color("#5a4a50"), "boot": Color("#201820"),
				"head": "hood", "hood": Color("#4a3c44"), "hoodPeak": 0.2, "faceC": Color("#100c14"), "eye": Color("#f0d8a0"), "eyeGlow": 1,
				"atk": "cast", "wF": "orb", "magic": Color("#d8b080"), "fx": "crystal", "castAt": "front",
			})
			var sh := []
			var sx := [-3.0, 1.0, 4.5, -6.5, 7.0]
			var sy := [-8.0, -10.5, -7.5, -3.5, -2.0]
			var sa := [-0.5, -0.05, 0.45, -0.95, 0.9]
			var sl := [8.0, 10.0, 7.0, 6.0, 5.5]
			for i in sx.size():
				sh.append([sx[i], sy[i], sa[i], E.prep(E.V([-1.6, 0, 0, -float(sl[i]), 1.6, 0, 0, 1.2]))])
			s.x = {"shards": sh}
		"golem_binder":
			s = H.style({
				"leg": 13.0, "torso": 13.0, "headR": 5.6, "tw": 14.0, "ww": 12.0, "aw": 2.3, "st": 3.0, "hunch": 0.14, "headX": 1.0,
				"robe": 2, "rw": 24.0, "tatter": 1.2, "robeC": Color("#4c4a52"), "top": Color("#4c4a52"), "top2": Color("#424048"),
				"skin": Color("#8a7868"), "boot": Color("#201c20"),
				"head": "hood", "hood": Color("#545058"), "hoodPeak": 0.8, "faceC": Color("#141216"), "eye": Color("#e0d0a0"), "eyeGlow": 1,
				"atk": "channel", "wB": "staff_crook", "wpnC": Color("#6a4c38"), "magic": Color("#e0c890"), "fx": "earth", "castAt": "front",
				"pose": {"rest": [0.45, 0.62, -0.55, 0.4, -1.5, -1.5, 0.12, 0.05], "wind": [0.6, -0.8, -0.5, 0.0, -1.5, -1.45, -0.02, 0.05], "atk": [0.95, -0.3, -0.45, 0.1, -1.2, -1.45, 0.12, 0.05]},
			})
			s.x = {"slab": E.prepb(E.S([-5, 0, -5.5, -11, -2, -14, 3, -14, 5.5, -10, 5, 0], 1)), "rune": E.V([0, -10.5, -2.2, -6.5, 0, -2.5, 2.2, -6.5, 0, -10.5, 0, -2.5]),
				"scarf": E.prep(E.S([-4, -1, 5, -1.5, 3, 4, 0.5, 7, -1.5, 3], 1))}
		"cave_assassin":
			s = H.style({
				"leg": 12.0, "torso": 10.5, "headR": 6.0, "tw": 12.0, "ww": 9.5, "aw": 2.0, "lw": 2.3, "st": 4.8,
				"hunch": 0.22, "crouch": 0.4,
				"skin": Color("#4a4a58"), "top": Color("#2a2a38"), "top2": Color("#262634"), "pants": Color("#20202c"),
				"boot": Color("#14141c"), "glove": Color("#262632"),
				"head": "hood", "hood": Color("#2c2c3a"), "hoodPeak": 0.3, "faceC": Color("#06060c"), "eye": Color("#a0c8f0"), "eyeGlow": 1,
				"atk": "lunge", "wF": "kris", "wB": "kris", "wLen": 1.15, "wpnC": Color("#2a2228"), "bladeC": Color("#8a90a0"),
				"cape": Color("#1e1e2a"), "capeL": 0.7,
			})
		"stone_stalker":
			s = Q.style({
				"species": "crawler", "L": 17.0, "H": 10.0, "bw": 9.0, "lw": 2.0, "headR": 4.8, "snout": 4.0, "fl": 1.2, "bl": 1.25,
				"neck": 3.0, "neckA": 0.35, "tail": "none", "fur": Color("#8e826e"), "furD": Color("#6a5e50"), "belly": Color("#a09482"),
				"nose": Color("#201820"), "eye": Color("#f0c050"), "eyeGlow": 1, "pawC": Color("#6e6252"),
			})
			var plates := []
			for i in 5:
				plates.append(E.prep(E.V([-3.2, 0, -0.6, -5.5 - (i % 2) * 1.5, 3.0, 0])))
			s.x = {"plates": plates}
		"deep_worm":
			s = C.worm_style({"n": 9, "r0": 7.0, "r1": 4.5, "len": 30.0, "col": Color("#987458"), "ring": Color("#6a5040"), "dirt": Color("#6e5444")})
		"tunnel_tyrant":
			s = C.worm_style({"n": 12, "r0": 15.0, "r1": 9.0, "len": 64.0, "col": Color("#8a7462"), "ring": Color("#5a4a40"), "dirt": Color("#6a5848"), "mouth": Color("#3a1418")})
			var sp := []
			for i in 12:
				sp.append(E.prep(E.V([-3.0, 0, 0, -6.0 - (i % 3) * 1.4, 3.0, 0])))
			s.x = {"spikes": sp, "coil": E.prep(E.ellP(0, 0, 12, 7, 0, 22))}
		"pebble_crab":
			var pebbles := []
			var px := [-6.0, -1.5, 3.5, -4.0, 1.5, 6.0, -0.5]
			var py := [-7.0, -10.0, -7.5, -3.5, -5.0, -3.5, -1.5]
			for i in px.size():
				pebbles.append([px[i], py[i], E.prep(E.lumpP(0, 0, 3.4, 2.8, 7, 0.2, 5 + i * 9))])
			s = {"x": {"shell": E.prep(E.S([-11, -1, -9, -8, -3, -12, 4, -12, 9.5, -8, 11.5, -1], 2)), "pebbles": pebbles,
				"claw": E.prep(E.S([0, 0, 3, -1.6, 5.4, -0.6, 4.6, 0.6, 3.2, 0.2, 4.4, 1.6, 1.6, 1.8], 1)),
				"leg": E.flat(E.capP(0, 0, 5, 0, 1.0, 0.6, 4))}}
		"ironclad_golem":
			s = H.style({
				"leg": 22.0, "torso": 25.0, "headR": 7.6, "tw": 32.0, "ww": 22.0, "aw": 5.4, "lw": 5.2, "ua": 12.0, "fa": 12.0,
				"st": 6.5, "hunch": 0.16, "headX": 3.0, "torsoShape": "barrel", "handR": 4.4, "footL": 6.5,
				"skin": Color("#5a5864"), "top": Color("#4e4c5a"), "top2": Color("#5a5864"), "pants": Color("#3e3c48"), "boot": Color("#2e2c36"),
				"glove": Color("#6a6874"), "belt": Color("#3a2c2c"), "buckle": Color("#a09060"),
				"head": "helm", "hat": Color("#56545e"), "horns": Color("#c8bca0"), "eye": Color("#f06040"), "eyeGlow": 1,
				"atk": "slam1", "wF": "mace", "wB": "shield", "wLen": 1.6, "wpnC": Color("#4a3a32"), "wpnM": Color("#6a6872"), "shieldC": Color("#5a4c48"),
				"pose": {"rest": [0.55, 0.65, 0.25, 0.55, 0.6, 1.57, 0.14, 0.2], "wind": [-0.3, -0.92, 0.4, 0.3, -2.6, 1.57, -0.12, 0.2], "atk": [0.95, 0.45, 0.35, 0.45, 0.7, 1.57, 0.3, 0.45]},
			})
			s.x = {"plate": E.prepb(E.S([-12, -22, 10, -24, 14, -12, -12, -10], 1)), "pad": E.prepb(E.S([-7, 3, -6, -5, 5, -6.5, 8, 0, 0, 6], 1)),
				"rivet": E.flat(E.ellP(0, 0, 0.8, 0.8, 0, 8))}
		"dust_lord":
			s = H.style({
				"leg": 12.0, "torso": 12.0, "headR": 5.8, "tw": 13.0, "ww": 10.0, "aw": 2.2, "ua": 7.0, "fa": 7.0, "st": 3.0, "hunch": 0.35,
				"headX": 2.0, "robe": 2, "rw": 30.0, "tatter": 3.0, "robeC": Color("#8a7260"), "top": Color("#8a7260"), "top2": Color("#7a6252"),
				"skin": Color("#6a5848"), "glove": Color("#9a8270"), "boot": Color("#5a4838"),
				"head": "hood", "hood": Color("#927a66"), "hoodPeak": 1.0, "faceC": Color("#20181a"), "eye": Color("#f0d890"), "eyeGlow": 1,
				"atk": "staff", "wF": "staff_crook", "wpnC": Color("#6a5240"), "magic": Color("#e0c8a0"), "fx": "earth", "castAt": "tip",
				"pose": {"rest": [0.6, 0.45, -0.1, 0.8, -1.25, 1.6, 0.35, 0.05], "wind": [0.7, 0.2, 0.3, 0.5, -1.0, 1.6, 0.3, 0.1], "atk": [0.9, 0.1, 0.4, 0.45, -0.7, 1.6, 0.4, 0.1]},
			})
		"shard_princess":
			s = H.style({
				"leg": 17.0, "torso": 13.0, "headR": 5.0, "tw": 11.0, "ww": 8.5, "aw": 1.9, "lw": 2.0, "ua": 7.5, "fa": 7.5, "st": 3.0, "hunch": 0.04,
				"robe": 1, "rw": 22.0, "tatter": 1.6, "robeC": Color("#6a8a9a"), "top": Color("#7c9eae"), "top2": Color("#8aacbc"),
				"skin": Color("#a8c8d4"), "glove": Color("#b8d8e0"), "boot": Color("#4a6070"),
				"head": "face", "hair": Color("#5a7888"), "hairLong": 2.2, "eye": Color("#203040"),
				"atk": "thrust", "wF": "spear", "wLen": 1.25, "wpnC": Color("#5a7888"), "bladeC": Color("#c8f0f8"), "swooshC": Color("#d8f8ff"),
			})
			var cr := []
			for i in 5:
				var x := -4.0 + i * 2.0
				cr.append(E.prep(E.V([x - 1.0, 0, x, -4.0 - (2 - absf(i - 2)) * 1.5, x + 1.0, 0])))
			s.x = {"crown": cr, "facet": E.SO([-4, -14, 0, -6, 4, -14], 0), "facet2": E.SO([-6, -4, -1, 4, 3, -3], 0)}
	return s


# ------------------------------------------------------------------ rock_golem
static func _rock_golem(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("rock_golem")
	var P := H.pose(a, s)
	var rc := Color("#8a7a66")
	# back arm: boulders at shoulder, elbow and fist
	_rock_arm(p, s, P.shB, P.elbB, P.handB, E.dk(rc, 0.22))
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	for r in s.x.rocks:
		p.push()
		p.tl(r[0], r[1])
		p.shp(r[2], rc)
		p.pop()
	p.line(s.x.crack, E.dk(rc, 0.45), 0.7)
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y + 2.0)
	p.shp(s.x.head, E.lt(rc, 0.05))
	p.glow(2.2, -0.6, 3.0, Color("#f0c060"), 0.7)
	p.circ(2.8, -0.6, 0.8, Color("#ffe090"))
	p.circ(0.0, -0.4, 0.7, Color("#ffe090"))
	p.pop()
	_rock_arm(p, s, P.shF, P.elbF, P.handF, rc)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 4.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#a09078"), 7, 14.0)


static func _rock_arm(p: EnemyPainter, s: Dictionary, sh: Vector2, el: Vector2, hand: Vector2, col: Color) -> void:
	var r: Array = s.x.rocks
	var mid := sh.lerp(el, 0.55)
	p.push()
	p.tl(sh.x, sh.y)
	p.sc(0.8, 0.8)
	p.shp(r[1][2], col)
	p.pop()
	p.push()
	p.tl(mid.x, mid.y)
	p.sc(0.55, 0.55)
	p.shp(r[4][2], col)
	p.pop()
	p.push()
	p.tl(el.lerp(hand, 0.45).x, el.lerp(hand, 0.45).y)
	p.sc(0.5, 0.5)
	p.shp(r[3][2], col)
	p.pop()
	p.push()
	p.tl(hand.x, hand.y)
	p.shp(s.x.fist, col)
	p.pop()


# ------------------------------------------------------------------ mimics
static func _mimic_style(w: float, h: float, lh: float, stone: Color, dark: Color, mouth: Color, sc_: float) -> Dictionary:
	var x := {}
	x.base = E.prepb(E.S([-w * 0.5, 0, -w * 0.52, -h, w * 0.52, -h, w * 0.5, 0], 0))
	x.lid = E.prepb(E.S([0, 0, -1, -lh * 0.6, w * 0.15, -lh, w * 0.85, -lh, w + 1, -lh * 0.6, w + 1.5, 0], 2))
	x.band = E.flat(E.rrP(-2.0 * sc_, -h, 4.0 * sc_, h, 1.0))
	x.lbandv = E.flat(E.rrP(w * 0.5 - 2.0 * sc_, -lh, 4.0 * sc_, lh, 1.0))
	x.lock = E.prepb(E.rrP(-3.0 * sc_, -h + 1.0, 6.0 * sc_, 6.0 * sc_, 1.0))
	x.mouth = E.flat(E.S([-w * 0.46, -h + 1, w * 0.46, -h + 1, w * 0.4, -h + h * 0.55, -w * 0.4, -h + h * 0.55], 1))
	var tb := []
	var tt := []
	var n := 9 if sc_ < 1.5 else 12
	for i in n:
		var tx := lerpf(-w * 0.44, w * 0.44, (i + 0.5) / n)
		var tw := w / n * 0.42
		var th := (3.4 + (i % 2) * 1.2) * sc_
		tb.append(E.flat(E.V([tx - tw, -h, tx, -h - th, tx + tw, -h])))
		tt.append(E.flat(E.V([tx - tw + w * 0.5, 0, tx + w * 0.5, th, tx + tw + w * 0.5, 0])))
	x.teethB = tb
	x.teethT = tt
	x.tongue = E.prep(E.S([0, 0, 6 * sc_, -1.5 * sc_, 12 * sc_, 1 * sc_, 14 * sc_, 6 * sc_, 11 * sc_, 9 * sc_, 9 * sc_, 4 * sc_, 4 * sc_, 3 * sc_], 2))
	x.eye = E.flat(E.ellP(0, 0, 1.6 * sc_, 1.1 * sc_, 0, 12))
	return {"x": x, "w": w, "h": h, "lh": lh, "stone": stone, "dark": dark, "mouthC": mouth, "sc": sc_}


static func _mimic(p: EnemyPainter, a: Dictionary, s: Dictionary, mother: bool) -> void:
	var x: Dictionary = s.x
	var w: float = s.w
	var h: float = s.h
	var sc_: float = s.sc
	var aw := awake(a)
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var stone: Color = (s.dark as Color).lerp(s.stone, aw)
	var open := 0.06 + 0.24 * aw + sin(gt * 2.0) * 0.03 * aw
	var lunge := 0.0
	match st:
		"windup":
			open = 0.3 + 0.45 * E.eout(k)
		"attack":
			open = lerpf(0.75, 0.0, E.eout(k * 1.6))
			lunge = 5.0 * sc_ * sin(k * PI)
		"recover":
			open = lerpf(0.0, 0.3, E.eio(k))
		"hurt":
			open = 0.45
		"die":
			open = 0.5 + 0.3 * E.eout(k)
	p.push()
	p.tl(lunge, 0)
	if mother:
		# hoard spilling out in front
		for i in 7:
			p.push()
			p.tl(w * 0.2 + i * 4.6 - 6.0, -1.0 - (i % 3) * 1.6)
			p.shp(x.coin, Color("#e0b040"))
			p.pop()
	p.shp(x.base, stone)
	p.fill(E.V([-w * 0.5, -h * 0.35, w * 0.5, -h * 0.35, w * 0.5, -h * 0.28, -w * 0.5, -h * 0.28]), E.dk(stone, 0.25))
	p.push()
	p.tl(-w * 0.28, 0)
	p.shf(x.band, E.dk(stone, 0.3))
	p.pop()
	p.push()
	p.tl(w * 0.28, 0)
	p.shf(x.band, E.dk(stone, 0.3))
	p.pop()
	# inside of the mouth + lower teeth
	p.shf(x.mouth, (Color("#200810") as Color).lerp(s.mouthC, aw * 0.8), false)
	if open > 0.12:
		p.push()
		p.tl(-w * 0.1, -h + 2.0)
		p.rot(-0.2 + sin(gt * 3.0) * 0.1)
		p.shp(x.tongue, Color("#c85868").lerp(Color("#503038"), 1.0 - aw))
		p.pop()
		if mother:
			for i in 3:
				p.push()
				p.tl(w * (0.05 + i * 0.12), -h + 3.0)
				p.rot(0.6 + sin(gt * 2.5 + i) * 0.3)
				p.oline(x.tent, Color("#c06070"), 2.2 * sc_ * 0.5)
				p.pop()
	for q in x.teethB:
		p.shf(q, Color("#e8e0cc").lerp(Color("#5a5a58"), 1.0 - aw))
	p.shf(x.lock, (Color("#a08850") as Color).lerp(Color("#4a4030"), 1.0 - aw))
	# lid on its back hinge
	p.push()
	p.tl(-w * 0.5 - 0.5, -h)
	p.rot(-open)
	for q in x.teethT:
		p.shf(q, Color("#e8e0cc").lerp(Color("#5a5a58"), 1.0 - aw))
	p.shp(x.lid, stone)
	p.shf(x.lbandv, E.dk(stone, 0.3), false)
	if mother:
		# crown of bones on the lid
		for i in 5:
			p.push()
			p.tl(w * 0.25 + i * w * 0.12, -float(s.lh) + 1.0)
			p.rot((i - 2) * 0.18)
			p.shp(x.crownB, Color("#e4dcc4"))
			p.pop()
	if aw > 0.05:
		var ec := Color("#ff5040")
		p.glow(w * 0.7, -float(s.lh) * 0.45, 4.0 * sc_, ec, aw * 0.8)
		p.push()
		p.tl(w * 0.62, -float(s.lh) * 0.45)
		p.shf(x.eye, E.al(Color("#ffd0a0"), aw), false)
		p.pop()
		p.push()
		p.tl(w * 0.82, -float(s.lh) * 0.45)
		p.shf(x.eye, E.al(Color("#ffd0a0"), aw), false)
		p.pop()
	p.pop()
	p.pop()


# ------------------------------------------------------------------ iron_sentinel
static func _iron_sentinel(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("iron_sentinel")
	var aw := awake(a)
	var dark := Color("#262224")
	# armour warms from dead iron to rust as it wakes (cached per wake step)
	s._gv = int(roundf(aw * 10.0))
	s.top = dark.lerp(Color("#6a4030"), aw)
	s.top2 = dark.lerp(Color("#5e3828"), aw)
	s.pants = dark.lerp(Color("#5a3424"), aw)
	s.boot = dark.lerp(Color("#4a2c20"), aw)
	s.glove = dark.lerp(Color("#7a4a36"), aw)
	s.hat = dark.lerp(Color("#6e4432"), aw)
	s.eyeGlow = 1 if aw > 0.3 else 0
	s.eye = Color("#58e8d8") if aw > 0.3 else Color("#101010")
	var b2 := a.duplicate()
	if a.st == "dormant" or a.st == "wake":
		b2.st = "idle"
	var P := H.pose(b2, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shp(s.x.plate, E.lt(s.top, 0.06))
	if aw > 0.05:
		var tc := Color("#58e8d8")
		p.glow(0, -11.0, 5.0, tc, aw)
		p.push()
		p.tl(0, -11.0)
		p.shf(s.x.core, E.al(tc, aw), false)
		p.pop()
		p.line(E.V([-5, -14, -2, -11, -4, -7]), E.al(tc, aw * 0.8), 0.6)
		p.line(E.V([5, -6, 2, -10]), E.al(tc, aw * 0.8), 0.6)
	p.pop()
	p.push()
	p.tl(P.shB.x, P.shB.y)
	p.shp(s.x.pad, E.dk(s.top, 0.1))
	p.pop()
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.shF.x, P.shF.y)
	p.shp(s.x.pad, s.top)
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ dust_wraith
static func _dust_wraith(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("dust_wraith").x
	var gt: float = a.gt
	var lean := 0.0
	if a.st == "attack":
		lean = 0.4 * sin(float(a.k) * PI)
	elif a.st == "windup":
		lean = -0.15 * E.eout(a.k)
	var spin := gt * (6.0 if a.st != "windup" else 14.0)
	var c1 := Color("#8a7260")
	var c2 := Color("#a8907a")
	for i in range(7, -1, -1):
		var t := i / 7.0
		var y := lerpf(-46.0, -6.0, t)
		var xo := sin(spin * 0.5 + t * 4.0) * 3.0 * (0.4 + t) + lean * (46.0 + y) * 0.6
		p.push()
		p.tl(xo, y)
		p.shp(x.bands[i], c1 if i % 2 == 0 else c2)
		# swirl streak on each band
		var u := fposmod(spin * 0.2 + t, 1.0)
		var bw := lerpf(19.0, 4.0, t)
		p.seg(-bw * 0.8 + u * bw, -1.0, -bw * 0.3 + u * bw, 0.8, E.lt(c2, 0.3), 0.8)
		p.pop()
	# face in the top band
	var fx := sin(spin * 0.5) * 1.2 + 4.0
	p.glow(fx, -42.0, 6.0, Color("#ffe0a0"), 0.6)
	p.push()
	p.tl(fx + 2.5, -42.5)
	p.shf(x.eye, Color("#2a1c18"))
	p.pop()
	p.push()
	p.tl(fx - 3.0, -42.0)
	p.sc(0.8, 0.8)
	p.shf(x.eye, Color("#2a1c18"))
	p.pop()
	# grit orbiting
	for i in 10:
		var q := spin * 0.3 + TAU * i / 10.0
		var ry := lerpf(-44.0, -10.0, E.hr(i * 2.9))
		var rr := lerpf(20.0, 6.0, (ry + 44.0) / 34.0)
		if sin(q) > -0.2:
			p.dot(cos(q) * rr, ry + sin(q) * 2.0, 0.6, Color("#c8b098"))


# ------------------------------------------------------------------ geomancer
static func _geomancer(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("geomancer")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shf(s.x.belt, Color("#4a3428"))
	p.push()
	p.tl(2.5, 3.0)
	p.shf(s.x.rune, Color("#d8c8a0"))
	p.pop()
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	if a.st == "windup" or a.st == "attack":
		# pebbles lifting off the ground
		var gt: float = a.gt
		for i in 5:
			var u := fposmod(gt * 0.8 + E.hr(i * 3.1), 1.0)
			p.dot(-10.0 + i * 5.0, -u * 14.0, 0.9 * (1.0 - u), Color("#a08868"))


# ------------------------------------------------------------------ boulder_thrower
static func _boulder_thrower(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("boulder_thrower")
	# the boulder is gone for the moment after release
	if a.st == "attack" and float(a.k) > 0.25:
		s.wF = ""
	else:
		s.wF = "boulder"
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shp(s.x.loin, Color("#6a4030"))
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.face(p, s)
	RigHeads.eyes(p, a, s)
	p.shp(s.x.beardS, s.hair)
	RigHeads.hair(p, s)
	p.seg(1.5, -2.6, 4.8, -2.0, Color("#3a2018"), 0.8)
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ quake_archer
static func _quake_archer(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("quake_archer")
	var P := H.pose(a, s)
	p.push()
	p.tl(P.head.x - 2.5, P.head.y - 2.0)
	p.rot(sin(float(a.gt) * 3.0) * 0.1 + (0.25 if a.st == "move" else 0.0))
	p.shp(s.x.pony, s.hair)
	p.pop()
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.line(s.x.strap, Color("#3a2418"), 1.2)
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	if a.st == "attack":
		RigFx.dust(p, P.footF.x + 2.0, 0.0, a.k, Color("#a08868"), 4, 8.0)


# ------------------------------------------------------------------ shard_master
static func _shard_master(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("shard_master")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_head(p, a, s, P)
	# dark crystals bursting from head and shoulders
	var glint := 0.5 + 0.5 * sin(float(a.gt) * 3.0)
	p.push()
	p.tl(P.top.x, P.top.y + 2.0)
	p.rot(P.lean)
	for sh in s.x.shards:
		p.push()
		p.tl(sh[0], sh[1])
		p.rot(sh[2])
		p.shp(sh[3], Color("#4a3c54"))
		p.seg(0, -1.0, 0, -4.0, E.al(Color("#c8b0e0"), glint), 0.4)
		p.pop()
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ golem_binder
static func _golem_binder(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("golem_binder")
	var P := H.pose(a, s)
	RigFx.summon_circle(p, a, 8.0, 16.0, s.magic)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.top.x + 0.5, P.top.y + 1.0)
	p.shp(s.x.scarf, Color("#8a6a4a"))
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	# the bound stone at his side, runes kindling while he channels
	var on := 0.25
	if a.st == "windup" or a.st == "attack":
		on = 1.0
	p.push()
	p.tl(16.0, 0.0)
	p.rot(sin(float(a.gt) * 1.5) * 0.03)
	p.shp(s.x.slab, Color("#9a948a"))
	p.glow(0, -7.0, 5.0 * on, s.magic, on)
	p.line(s.x.rune, E.al(E.lt(s.magic, 0.3), 0.4 + 0.6 * on), 0.8)
	p.pop()


# ------------------------------------------------------------------ stone_stalker
static func _stone_stalker(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("stone_stalker")
	var P := Q.pose(a, s)
	Q.streaks(p, a, -16, -20, -6, Color("#c8b8a0"))
	Q.draw_back(p, a, s, P)
	Q.draw_body(p, a, s, P)
	p.push()
	p.tl(P.body.x, P.body.y)
	p.rot(P.pitch)
	var plates: Array = s.x.plates
	for i in plates.size():
		p.push()
		p.tl(-8.0 + i * 4.2, -7.0 + absf(i - 2) * 0.6)
		p.rot(-0.25 + i * 0.12)
		p.shp(plates[i], Color("#a09480"))
		p.pop()
	p.pop()
	Q.draw_front(p, a, s, P)


# ------------------------------------------------------------------ tunnel_tyrant
static func _tunnel_tyrant(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("tunnel_tyrant")
	var up := 1.0
	if a.st == "hidden":
		up = 0.0
	elif a.st == "emerge":
		up = E.eout(a.k)
	elif a.st == "recover":
		up = 1.0 - E.ein(a.k)
	# coils of the body lying on the ground behind it
	if up > 0.3:
		for i in 3:
			p.push()
			p.tl(-26.0 + i * 13.0, -5.0 - (i % 2) * 3.0)
			p.sc(1.0 - i * 0.1, 0.8)
			p.shp(s.x.coil, Color("#7a6656"))
			p.pop()
	C.worm(p, a, s)


# ------------------------------------------------------------------ pebble_crab
static func _pebble_crab(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("pebble_crab").x
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var mv: float = a.mv if st == "move" else 0.0
	var fuse := E.eout(k) if st == "windup" else 0.0
	var stone := Color("#8a7660")
	if st == "die":
		# fizzle: the shell crumbles into pebbles
		for i in 7:
			var pb: Array = x.pebbles[i]
			var fall := E.ein(k) * (10.0 + E.hr(i) * 6.0)
			p.push()
			p.tl(float(pb[0]) * (1.0 + k * 0.8), minf(float(pb[1]) + fall, -1.5))
			p.rot(k * (E.hr(i * 3.0) - 0.5) * 4.0)
			p.sc(0.8, 0.8)
			p.shp(pb[2], stone)
			p.pop()
		RigFx.dust(p, 0, 0, k, Color("#a09078"), 6, 12.0)
		return
	var bob := -absf(sin(float(a.ph) * 1.5)) * 1.0 * mv
	# legs (scuttling)
	for side in 2:
		for i in 3:
			var q := float(a.ph) * 1.5 + i * 1.3 + side * PI
			var lx := -5.0 + i * 4.5 + side * 1.0
			var lift := maxf(0.0, sin(q)) * 1.5 * mv
			p.push()
			p.tl(lx, -3.0 + bob)
			p.rot((1.0 if lx > 0.0 else 2.1) + sin(q) * 0.3 * mv)
			p.shf(x.leg, E.dk(stone, 0.35 if side == 1 else 0.15))
			p.pop()
			if lift > 0.0:
				pass
	p.push()
	p.tl(sin(gt * 60.0) * 0.5 * fuse, bob)
	p.shp(x.shell, E.dk(stone, 0.1))
	for pb in x.pebbles:
		p.push()
		p.tl(pb[0], pb[1])
		p.shp(pb[2], stone)
		p.pop()
	if fuse > 0.0:
		var hot := Color("#ff8030")
		p.glow(0, -6.0, 9.0 * fuse, hot, fuse)
		p.line(E.V([-6, -4, -2, -7, 0, -4, 3, -8]), E.al(Color("#ffd080"), fuse), 0.8)
		p.line(E.V([-3, -10, -1, -7, 2, -10]), E.al(Color("#ffd080"), fuse), 0.7)
	# eye stalks + claws
	p.seg(7.5, -9.0, 8.5, -12.5, E.dk(stone, 0.2), 0.8)
	p.seg(9.5, -8.5, 11.0, -11.5, E.dk(stone, 0.2), 0.8)
	p.circ(8.5, -12.8, 0.9, Color("#1a1010"))
	p.circ(11.0, -11.8, 0.8, Color("#1a1010"))
	p.push()
	p.tl(9.0, -3.5)
	p.rot(-0.3 + sin(gt * 4.0) * 0.15)
	p.shp(x.claw, E.lt(stone, 0.05))
	p.pop()
	p.pop()


# ------------------------------------------------------------------ ironclad_golem
static func _ironclad(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("ironclad_golem")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shp(s.x.plate, Color("#62606c"))
	for i in 4:
		p.push()
		p.tl(-9.0 + i * 6.0, -20.5 + i * 0.5)
		p.shf(s.x.rivet, Color("#a0a0a8"), false)
		p.pop()
	p.pop()
	p.push()
	p.tl(P.shB.x, P.shB.y)
	p.shp(s.x.pad, Color("#4a4854"))
	p.pop()
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.shF.x, P.shF.y)
	p.shp(s.x.pad, Color("#5e5c68"))
	p.pop()
	H.draw_front(p, a, s, P)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 12.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#8a8070"), 7, 18.0)


# ------------------------------------------------------------------ dust_lord
static func _dust_lord(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("dust_lord")
	var gt: float = a.gt
	p.push()
	p.tl(0, -3.0 + sin(gt * 2.0) * 1.0)
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	p.pop()
	# hem dissolving into a drifting sand trail
	for i in 12:
		var u := fposmod(gt * 0.7 + E.hr(i * 2.1), 1.0)
		p.dot(-12.0 + E.hr(i * 5.3) * 22.0 - u * 10.0, -1.0 - u * 6.0, 0.9 * (1.0 - u), Color("#c0a888"))


# ------------------------------------------------------------------ shard_princess
static func _shard_princess(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("shard_princess")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, 0)
	p.line(s.x.facet2, Color(0.85, 0.95, 1.0, 0.5), 0.6)
	p.pop()
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.line(s.x.facet, Color(0.85, 0.95, 1.0, 0.45), 0.6)
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.draw(p, a, s)
	p.push()
	p.tl(0.0, -4.6)
	for q in s.x.crown:
		p.shp(q, Color("#b8e8f4"))
	p.pop()
	p.pop()
	H.draw_front(p, a, s, P)
	RigFx.motes(p, a, -10.0, 10.0, -6.0, 40.0, Color("#d8f8ff"), 5, 0.6)
