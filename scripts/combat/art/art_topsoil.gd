class_name ArtTopsoil
extends RefCounted
## Topsoil Caves enemies, drawn procedurally (sheet px, feet origin, facing +x).

const E := preload("enemy_painter.gd")
const H := preload("rig_humanoid.gd")
const Q := preload("rig_quad.gd")
const C := preload("rig_creatures.gd")

const PAL := {
	"cave_troll": [Color("#584030"), Color("#a08050"), Color("#c8a878")],
	"fungal_grunt": [Color("#403030"), Color("#6a7040"), Color("#a08868")],
	"blind_prophet": [Color("#202038"), Color("#404868"), Color("#c09060")],
	"spore_caller": [Color("#283048"), Color("#c87878"), Color("#d0a880")],
	"bone_thrower": [Color("#302828"), Color("#a89888"), Color("#684038")],
	"tunnel_scout": [Color("#101018"), Color("#282838"), Color("#e8c060")],
	"rat_lord": [Color("#481830"), Color("#a88870"), Color("#702838")],
	"mother_slime": [Color("#482868"), Color("#8050a0"), Color("#c090d0")],
	"web_lurker": [Color("#101020"), Color("#303848"), Color("#e04848")],
	"lost_delver": [Color("#503848"), Color("#c0a890"), Color("#e8d8c8")],
	"rootbat_swarm": [Color("#181018"), Color("#483038"), Color("#806050")],
	"lamp_mole": [Color("#382830"), Color("#584040"), Color("#e8a8a0")],
	"slimeling": [Color("#502870"), Color("#9060a8"), Color("#d0b0d8")],
	"burrow_rat": [Color("#282028"), Color("#685058"), Color("#e0a0a0")],
	"ghost_rat": [Color("#303858"), Color("#7890a8"), Color("#c0d0e0")],
	"bramble_shaman": [Color("#283828"), Color("#58a060"), Color("#80f0a8")],
	"crowned_gnawer": [Color("#383038"), Color("#806048"), Color("#a8b8d0")],
	"web_matron": [Color("#202030"), Color("#8890a0"), Color("#e8e8f0")],
	"moldmask_crone": [Color("#202820"), Color("#405038"), Color("#a07848")],
}

static var _S := {}


static func draw(id: String, p: EnemyPainter, a: Dictionary) -> void:
	match id:
		"cave_troll":
			_cave_troll(p, a)
		"fungal_grunt":
			_fungal_grunt(p, a)
		"blind_prophet":
			_blind_prophet(p, a)
		"spore_caller":
			_spore_caller(p, a)
		"bone_thrower":
			H.draw(p, a, _st(id))
		"tunnel_scout":
			_tunnel_scout(p, a)
		"rat_lord":
			_rat_lord(p, a)
		"mother_slime":
			_mother_slime(p, a)
		"slimeling":
			C.slime(p, a, _st(id))
		"web_lurker":
			_web_lurker(p, a)
		"lost_delver":
			_lost_delver(p, a)
		"rootbat_swarm":
			_rootbat_swarm(p, a)
		"lamp_mole":
			_lamp_mole(p, a)
		"burrow_rat":
			_burrow_rat(p, a)
		"ghost_rat":
			_ghost_rat(p, a)
		"bramble_shaman":
			_bramble_shaman(p, a)
		"crowned_gnawer":
			_crowned_gnawer(p, a)
		"web_matron":
			_web_matron(p, a)
		"moldmask_crone":
			_moldmask_crone(p, a)


static func _st(id: String) -> Dictionary:
	if not _S.has(id):
		_S[id] = _make(id)
	return _S[id]


static func _make(id: String) -> Dictionary:
	var s := {}
	match id:
		"cave_troll":
			s = H.style({
				"leg": 20.0, "torso": 30.0, "headR": 8.5, "tw": 40.0, "ww": 30.0, "aw": 6.2, "lw": 6.0, "ua": 13.5, "fa": 13.5,
				"st": 7.0, "hunch": 0.42, "headX": 7.0, "neck": -3.0, "torsoShape": "hunch", "handR": 4.4, "footL": 7.0,
				"skin": Color("#a68456"), "top": Color("#9c7a4e"), "top2": Color("#a68456"), "pants": Color("#9c7a4e"), "boot": Color("#7a5a3a"),
				"head": "none", "atk": "slam1", "wF": "club", "wLen": 1.7, "wpnC": Color("#7a6a5a"),
				"pose": {"rest": [0.4, 0.92, -0.15, 0.95, 0.9, 1.57, 0.42, 0.25], "wind": [-0.2, -0.92, 0.1, 0.7, -2.5, 1.57, 0.1, 0.2], "atk": [0.85, 0.6, -0.3, 0.85, 0.85, 1.57, 0.55, 0.45]},
			})
			s.x = {
				"belly": E.prep(E.ellP(0, 0, 11.0, 10.0, 0, 24)),
				"loin": E.prep(E.S([-13, -2, 12, -3, 10, 7, 4, 4, 0, 9, -5, 4, -11, 7], 1)),
				"head": E.prep(E.S([-7, -4, -4, -9, 4, -9.5, 8, -4, 9.5, 2, 6, 7.5, -2, 8, -7.5, 3], 2)),
				"nose": E.prep(E.S([6, -2, 11.5, 1.5, 10, 5, 6.5, 4], 1)),
				"ear": E.prep(E.S([-5, -4, -11, -8, -9, -1, -5, 1], 1)),
				"brow": E.V([1, -4.6, 7.5, -3.6]),
				"tusk": E.flat(E.V([5.5, 5.5, 6.6, 2.6, 7.4, 5.8])),
			}
		"fungal_grunt":
			s = H.style({
				"leg": 10.0, "torso": 14.0, "headR": 5.0, "tw": 17.0, "ww": 14.0, "aw": 3.0, "lw": 3.0, "ua": 6.0, "fa": 6.5,
				"st": 4.0, "hunch": 0.16, "headX": 2.0, "neck": -1.5, "torsoShape": "barrel", "handR": 2.6, "footL": 4.0,
				"skin": Color("#7a6a48"), "top": Color("#6e5c44"), "top2": Color("#6a5a40"), "pants": Color("#4e4434"), "boot": Color("#3a3028"),
				"head": "face", "eye": Color("#e8e070"), "eyeGlow": 1, "atk": "punch",
			})
			s.x = {
				"capBig": E.prep(E.S([-8, 0, -7, -4, -2, -7, 4, -6.5, 8, -2.5, 8, 0, 0, 1.2], 2)),
				"capS": E.prep(E.S([-4.5, 0, -3.5, -3, 0, -4.4, 3.5, -3, 4.5, 0, 0, 0.8], 2)),
				"stem": E.flat(E.rrP(-1.6, -0.5, 3.2, 4.5, 1.2)),
				"spot": E.flat(E.ellP(0, 0, 1.0, 0.7, 0, 10)),
				"blot1": E.flat(E.lumpP(0, 0, 3.0, 2.0, 7, 0.4, 2)),
				"blot2": E.flat(E.lumpP(0, 0, 2.2, 1.6, 7, 0.4, 6)),
			}
		"blind_prophet":
			s = H.style({
				"leg": 15.0, "torso": 13.0, "headR": 5.4, "tw": 11.5, "ww": 9.0, "aw": 1.9, "st": 2.6, "hunch": 0.1, "headX": 1.2,
				"robe": 2, "rw": 20.0, "tatter": 2.4, "robeC": Color("#34385a"), "top": Color("#34385a"), "top2": Color("#2c2f4c"),
				"skin": Color("#6a6890"), "glove": Color("#8a86a8"), "boot": Color("#1a1828"),
				"head": "hood", "hood": Color("#3a3e64"), "hoodPeak": 1.1, "faceC": Color("#0a0a16"),
				"atk": "cast", "wF": "orb", "magic": Color("#e0a050"), "fx": "arcane", "castAt": "front",
			})
			s.x = {"blind": E.flat(E.S([0.8, -1.4, 6.0, -1.6, 6.0, 0.4, 0.8, 0.6], 1))}
		"spore_caller":
			s = H.style({
				"leg": 9.0, "torso": 12.0, "headR": 5.0, "tw": 15.0, "ww": 13.0, "aw": 2.4, "lw": 2.8, "ua": 5.5, "fa": 5.5,
				"st": 3.6, "hunch": 0.12, "headX": 2.5, "neck": -1.0, "torsoShape": "barrel", "footL": 3.6,
				"skin": Color("#4c6a64"), "top": Color("#4a625c"), "top2": Color("#46605a"), "pants": Color("#3c524c"), "boot": Color("#2c3c38"),
				"head": "face", "eye": Color("#f0e8a0"), "eyeGlow": 1,
				"atk": "channel", "magic": Color("#f090a0"), "fx": "spore", "castAt": "front",
			})
			s.x = {
				"cap1": E.prep(E.S([-9, 1, -8.5, -4, -3, -8, 4, -8, 9, -3.5, 9.5, 1, 0, 2.5], 2)),
				"cap2": E.prep(E.S([-6, 1, -5.5, -3, -1, -5.6, 4, -4.6, 6.4, 1, 0, 2], 2)),
				"cap3": E.prep(E.S([-4.5, 0.5, -4, -2.8, 0, -4.4, 3.6, -2.6, 4.6, 0.6, 0, 1.4], 2)),
				"stem": E.flat(E.rrP(-1.8, -0.5, 3.6, 6, 1.4)),
				"spot": E.flat(E.ellP(0, 0, 1.2, 0.8, 0, 10)),
				"gill": E.SO([-6, 1.6, 0, 2.4, 6, 1.6], 1),
			}
		"bone_thrower":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 5.0, "tw": 10.0, "ww": 7.5, "aw": 1.5, "lw": 1.6, "ua": 6.5, "fa": 6.5, "st": 3.2,
				"hunch": 0.2, "skin": Color("#c4b4a0"), "top": Color("#6a4434"), "top2": Color("#b0a090"), "glove": Color("#c4b4a0"),
				"pants": Color("#b0a090"), "boot": Color("#8a7a6a"), "belt": Color("#4a3026"), "buckle": Color("#8a7060"),
				"head": "skull", "eye": Color("#1a1014"), "eyeGlow": 0, "atk": "throw", "wF": "bone", "boneC": Color("#e4d8c0"),
			})
		"tunnel_scout":
			s = H.style({
				"leg": 15.0, "torso": 12.0, "headR": 5.0, "tw": 11.0, "ww": 9.0, "aw": 2.0, "lw": 2.4, "st": 4.6, "hunch": 0.22, "crouch": 0.25,
				"skin": Color("#5a4a48"), "top": Color("#262634"), "top2": Color("#22222e"), "pants": Color("#1e1e28"), "boot": Color("#14141c"),
				"glove": Color("#2c2a30"), "belt": Color("#3a2c24"), "head": "none",
				"atk": "xbow", "wF": "xbow", "grip2": 7.0, "wpnC": Color("#3a2c26"), "wpnM": Color("#7a7a88"),
				"cape": Color("#20202a"), "capeL": 0.6,
			})
			s.x = {
				"cap": E.prep(E.S([-5.2, 1, -5, -3.6, -1, -5.8, 4, -5, 6.2, -1.2, 5.2, 0.6], 2)),
				"face": E.prep(E.ellP(1.2, 1.2, 4.2, 4.0, 0, 20)),
				"goggle": E.prep(E.ellP(0, 0, 1.7, 1.5, 0, 14)),
				"scarf": E.prep(E.S([-3.5, 2.5, 5.2, 2.0, 5.0, 5.4, -3.0, 5.8], 1)),
				"lamp": E.prepb(E.rrP(2.6, -6.6, 2.8, 2.2, 0.6)),
			}
		"rat_lord":
			s = H.style({
				"leg": 14.0, "torso": 14.0, "headR": 5.2, "tw": 15.0, "ww": 12.0, "aw": 2.4, "ua": 6.8, "fa": 6.8, "st": 3.6, "hunch": 0.22,
				"headX": 2.2, "robe": 1, "rw": 24.0, "tatter": 1.2, "robeC": Color("#7a2a36"), "top": Color("#7a2a36"), "top2": Color("#a88a72"),
				"skin": Color("#a88a72"), "glove": Color("#a88a72"), "boot": Color("#4a3428"), "head": "none",
				"atk": "channel", "wB": "staff_bone", "wpnC": Color("#6a4c38"), "boneC": Color("#d8ccb4"), "magic": Color("#e8a070"), "fx": "arcane", "castAt": "front",
				"cape": Color("#6a2230"), "capeL": 1.05,
				"pose": {"rest": [0.45, 0.6, -0.55, 0.4, -1.5, -1.45, 0.2, 0.05], "wind": [0.55, -0.8, -0.5, 0.05, -1.5, -1.4, 0.05, 0.05], "atk": [0.95, -0.3, -0.45, 0.15, -1.2, -1.4, 0.2, 0.05]},
			})
			s.x = {
				"head": E.prep(E.S([-4, -3, 0, -5, 4, -3.5, 10.5, 0.4, 10, 2, 4, 3.4, -3, 3.4], 2)),
				"ear": E.prep(E.ellP(0, 0, 3.0, 3.4, 0, 18)),
				"earIn": E.flat(E.ellP(0.3, 0.3, 1.8, 2.2, 0, 14)),
				"nose": E.flat(E.ellP(10.2, 1.0, 1.1, 0.9, 0, 10)),
				"collar": E.prep(E.S([-6, 2, 0, -1, 7, 1.5, 6, 5, 0, 3.5, -6, 5.5], 2)),
			}
		"mother_slime":
			s = C.slime_style({"w": 44.0, "h": 29.0, "col": Color("#8a58a8"), "core": Color("#5a3478"), "face": 0, "alpha": 0.9})
			s.x = {
				"kid": E.prep(E.S([-4, 0, -4.2, -2.6, -2, -4.4, 2, -4.4, 4.2, -2.6, 4, 0], 2)),
				"orb": E.prep(E.ellP(0, 0, 2.6, 2.6, 0, 16)),
			}
		"slimeling":
			s = C.slime_style({"w": 22.0, "h": 21.0, "col": Color("#9a68b4"), "core": Color("#6a3c88"), "eye": Color("#2a1438"), "alpha": 0.95})
		"web_lurker":
			s = C.spider_style({"cr": 6.0, "ra": 10.5, "rb": 8.5, "H": 10.0, "span": 21.0, "lw": 1.7,
				"body": Color("#2c3040"), "abd": Color("#343a4e"), "leg": Color("#262a38"), "eye": Color("#e84848")})
			s.x = {"mark": E.flat(E.S([-2, -3, 2, -3.5, 1.2, 0, 2.2, 3, -1.8, 3.4, -1, 0], 1))}
		"lost_delver":
			s = Q.style({
				"species": "crawler", "L": 15.0, "H": 12.0, "bw": 7.5, "lw": 1.6, "headR": 4.2, "snout": 3.0, "fl": 1.25, "bl": 1.2,
				"neck": 3.5, "neckA": 0.65, "tail": "none", "fur": Color("#c4ac94"), "furD": Color("#a08878"), "belly": Color("#d8c4b0"),
				"nose": Color("#2a1a1e"), "eye": Color("#f0e8d8"), "pawC": Color("#b09884"),
			})
			s.x = {"rib": E.SO([-2, -2, 0, 0, 2, -2], 1), "spine": E.SO([-8, -6.6, -2, -7.6, 4, -7.0, 8, -6.2], 1)}
		"rootbat_swarm":
			s = {"x": {
				"body": E.prep(E.S([-3.2, -0.6, -1, -2.6, 2.4, -2.0, 3.6, 0.4, 1.2, 2.4, -2.2, 1.6], 2)),
				"ear": E.flat(E.V([0.8, -2.0, 1.6, -4.4, 2.6, -1.6])),
				"twig": E.flat(E.V([0, 0, 2.0, -0.6, 3.4, -2.4, 2.6, -0.2, 0.6, 1.0])),
			}}
		"lamp_mole":
			s = {"x": {
				"body": E.prep(E.S([-13, 0, -14, -12, -9, -24, 0, -29, 9, -26, 15, -18, 17, -10, 15, 0], 2)),
				"belly": E.prep(E.S([2, -2, 6, -14, 11, -18, 14, -9, 12, -2], 2)),
				"snout": E.prep(E.S([11, -21, 18, -19.5, 21.5, -16.5, 19.5, -14, 12, -15], 2)),
				"nose": E.prep(E.ellP(21, -17, 1.8, 1.6, 0, 12)),
				"claw": E.prep(E.S([-3, -2, 4, -3.5, 8, -1.5, 9.5, 1.5, 6.5, 2.0, 7.5, 0.5, 4.5, 1.2, 5.5, 0.0, 2.0, 1.4], 1)),
				"helmet": E.prep(E.S([0, -24.5, 2, -30.5, 8, -32.5, 13, -29, 13.5, -24.5], 2)),
				"lamp": E.prepb(E.rrP(11.5, -31, 4.5, 3.6, 1.0)),
				"mound": E.prep(E.lumpP(0, 0, 18, 6, 14, 0.15, 3)),
				"clod": E.prep(E.lumpP(0, 0, 1.8, 1.4, 7, 0.3, 2)),
			}}
		"burrow_rat":
			s = Q.style({
				"species": "rat", "L": 9.0, "H": 4.5, "bw": 9.5, "lw": 1.3, "headR": 3.4, "snout": 4.8, "neck": 1.6, "neckA": 0.3,
				"tail": "thin", "tailL": 10.0, "tailA": 2.9, "tipC": Color("#d09898"),
				"fur": Color("#6e5660"), "furD": Color("#4a3a44"), "belly": Color("#8a7078"), "nose": Color("#e0a0a0"),
				"eye": Color("#e84848"), "eyeGlow": 1, "pawC": Color("#d09898"),
			})
		"ghost_rat":
			s = {"x": {
				"body": E.prep(E.S([-7, -1, -4, -5, 3, -5.4, 7, -3, 10.5, -1.2, 7, 1.6, 0, 2.6, -6, 2], 2)),
				"ear": E.prep(E.ellP(0, 0, 1.8, 2.0, 0, 14)),
				"tail": E.SO([-6, 0, -10, -2, -13, -5, -12, -8, -9.5, -8], 2),
				"wisp": E.prep(E.S([-6, 0.5, -10, 3, -14, 2, -11, -0.5], 1)),
			}}
		"bramble_shaman":
			s = H.style({
				"leg": 15.0, "torso": 14.0, "headR": 6.4, "tw": 13.0, "ww": 10.0, "aw": 2.1, "lw": 2.2, "ua": 7.0, "fa": 7.0, "st": 3.6, "hunch": 0.18,
				"headX": 1.6, "skin": Color("#5a8a4a"), "top": Color("#5a4232"), "top2": Color("#5a8a4a"), "pants": Color("#4a3a2e"),
				"boot": Color("#2e2620"), "belt": Color("#3a2a20"), "buckle": Color("#a0c070"),
				"head": "goblin", "eye": Color("#f0d040"), "atk": "cast", "wB": "staff_crystal", "wF": "orb",
				"wpnC": Color("#5a3e2a"), "magic": Color("#58e090"), "fx": "nature", "castAt": "front",
				"pose": {"rest": [0.45, 0.6, -0.55, 0.45, 0.0, -1.5, 0.15, 0.1], "wind": [0.95, -0.15, -0.5, 0.25, 0.0, -1.4, 0.2, 0.15], "atk": [1.0, 0.0, -0.5, 0.3, 0.0, -1.4, 0.25, 0.15]},
			})
			s.x = {
				"rags": E.prep(E.S([-6, -1, 6, -1, 7, 5, 4, 3.5, 2, 6.5, -1, 3.5, -4, 6, -7, 3.5], 1)),
				"crown": E.flat(E.S([-5, -3, -6.5, -8, -4, -5.5, -2.5, -9.5, 0, -6, 2, -9, 3.5, -5.5, 5.5, -7, 4.5, -2.5], 0)),
			}
		"crowned_gnawer":
			s = Q.style({
				"species": "rat", "L": 34.0, "H": 18.0, "bw": 28.0, "lw": 4.0, "headR": 11.0, "snout": 15.0, "neck": 4.0, "neckA": 0.2,
				"tail": "thin", "tailL": 40.0, "tailA": 3.6, "tipC": Color("#d8a0a0"),
				"fur": Color("#86664e"), "furD": Color("#5a4436"), "belly": Color("#a08870"), "nose": Color("#d89890"),
				"eye": Color("#f05040"), "eyeGlow": 1, "pawC": Color("#d0a0a0"),
			})
			s.x = {
				"crown": E.prep(E.V([-5, 0, -6, -7, -3, -3.5, 0, -9, 3, -3.5, 6, -7, 5, 0])),
				"ghost": E.prep(E.S([-7, -1, -4, -5, 3, -5.4, 7, -3, 10.5, -1.2, 7, 1.6, 0, 2.6, -6, 2], 2)),
				"gear": E.prep(E.ellP(0, 0, 1.8, 2.0, 0, 14)),
				"bone": E.flat(E.capP(-5, 0, 5, 0, 1.0, 1.0, 5)),
			}
		"web_matron":
			s = C.spider_style({"cr": 12.0, "ra": 20.0, "rb": 16.0, "H": 24.0, "span": 46.0, "lw": 3.0,
				"body": Color("#9aa2b2"), "abd": Color("#b4bcc8"), "leg": Color("#7e8696"), "eye": Color("#f05050"), "fang": Color("#e8e0d0")})
			s.x = {
				"mark": E.flat(E.S([-6, -6, 0, -9, 6, -6, 3, 0, 6, 6, 0, 9, -6, 6, -3, 0], 1)),
				"hair": E.SO([0, 0, 1.5, -1.0, 3, 0], 1),
			}
		"moldmask_crone":
			s = H.style({
				"leg": 15.0, "torso": 15.0, "headR": 6.2, "tw": 16.0, "ww": 13.0, "aw": 2.4, "ua": 7.5, "fa": 7.5, "st": 3.2, "hunch": 0.38,
				"headX": 3.0, "robe": 2, "rw": 30.0, "tatter": 2.6, "robeC": Color("#3c4a34"), "top": Color("#3c4a34"), "top2": Color("#34402c"),
				"skin": Color("#6a7a50"), "glove": Color("#7a8a5a"), "boot": Color("#202018"),
				"head": "hood", "hood": Color("#465838"), "hoodPeak": 0.5, "faceC": Color("#141810"),
				"atk": "throw", "wB": "staff_spiral", "wF": "orb", "wpnC": Color("#5a4630"), "magic": Color("#a07848"), "fx": "spore", "castAt": "hand",
				"pose": {"rest": [0.5, 0.5, -0.55, 0.3, 0.0, -1.35, 0.4, 0.1], "wind": [-0.3, -0.75, -0.5, 0.2, 0.0, -1.3, 0.25, 0.15], "atk": [0.95, 0.05, -0.45, 0.3, 0.0, -1.3, 0.45, 0.15]},
			})
			s.x = {
				"mask": E.prep(E.S([0.2, -4.4, 6.0, -4.6, 7.4, -0.5, 6.4, 4.2, 2.0, 5.2, 0.0, 1.0], 2)),
				"moss1": E.prep(E.lumpP(0, 0, 5, 3.2, 9, 0.4, 41)),
				"moss2": E.prep(E.lumpP(0, 0, 3.6, 2.4, 8, 0.4, 13)),
				"mold": E.prep(E.lumpP(0, 0, 3.6, 3.2, 9, 0.3, 8)),
			}
	return s


# ------------------------------------------------------------------ cave_troll
static func _cave_troll(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("cave_troll")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.push()
	p.tl(4.0, -11.0)
	p.shp(s.x.belly, Color("#b8986a"), false)
	p.pop()
	p.shp(s.x.loin, Color("#6a4a32"))
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	p.shp(s.x.ear, Color("#94744c"))
	p.shp(s.x.head, s.skin)
	p.circ(4.4, -2.0, 1.1, Color("#f0e0a0"))
	p.circ(4.7, -2.0, 0.55, Color("#1a1210"))
	p.line(s.x.brow, Color("#5a4028"), 1.4)
	p.shp(s.x.nose, Color("#b08a5c"))
	p.shf(s.x.tusk, Color("#ece4cc"))
	p.seg(2.0, 5.0, 8.0, 4.4, Color("#3a2618"), 0.8)
	p.pop()
	H.draw_front(p, a, s, P)
	if a.st == "attack" and float(a.k) > 0.3:
		RigFx.dust(p, P.handF.x + 10.0, 0.0, (float(a.k) - 0.3) / 0.7, Color("#a08868"), 7, 18.0)


# ------------------------------------------------------------------ fungal_grunt
static func _fungal_grunt(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("fungal_grunt")
	var P := H.pose(a, s)
	var cap := Color("#4e7a3c")
	var sp := Color("#c8d890")
	# back-shoulder mushroom
	p.push()
	p.tl(P.shB.x - 1.0, P.shB.y - 1.5)
	p.rot(-0.4)
	p.shf(s.x.stem, Color("#d8c8a8"))
	p.shp(s.x.capS, E.dk(cap, 0.15))
	p.pop()
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.push()
	p.tl(-3.5, -9.0)
	p.shf(s.x.blot1, Color("#5a6a38"), false)
	p.pop()
	p.push()
	p.tl(4.0, -4.0)
	p.shf(s.x.blot2, Color("#5a6a38"), false)
	p.pop()
	p.push()
	p.tl(1.0, -12.5)
	p.shf(s.x.blot2, Color("#867050"), false)
	p.pop()
	p.pop()
	H.draw_head(p, a, s, P)
	# head mushroom cap
	p.push()
	p.tl(P.head.x - 0.5, P.head.y - 3.5)
	p.rot(P.hrot - 0.1)
	p.shp(s.x.capBig, cap)
	p.push()
	p.tl(-3, -4)
	p.shf(s.x.spot, sp)
	p.pop()
	p.push()
	p.tl(3, -4.5)
	p.shf(s.x.spot, sp)
	p.pop()
	p.pop()
	# front-shoulder mushroom
	p.push()
	p.tl(P.shF.x + 0.5, P.shF.y - 1.5)
	p.rot(0.35)
	p.shf(s.x.stem, Color("#d8c8a8"))
	p.shp(s.x.capS, cap)
	p.push()
	p.tl(0, -2.4)
	p.shf(s.x.spot, sp)
	p.pop()
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ blind_prophet
static func _blind_prophet(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("blind_prophet")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.draw(p, a, s)
	# blindfold across the empty hood
	p.shf(s.x.blind, Color("#c8c0b0"))
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ spore_caller
static func _spore_caller(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("spore_caller")
	var P := H.pose(a, s)
	RigFx.summon_circle(p, a, 0.0, 14.0, Color("#f0a0b0"))
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	var cap := Color("#c86e78")
	var sp := Color("#ecc8a0")
	var bounce := 0.0
	if a.st == "windup":
		bounce = sin(float(a.gt) * 26.0) * 0.6
	# caps sprouting from the back and head (back to front)
	_cap(p, s, P.shB.x - 3.0, P.shB.y - 2.0 + bounce, -0.35, s.x.cap2, E.dk(cap, 0.12), sp)
	_cap(p, s, P.hip.x - 2.0, P.hip.y - 9.0 - bounce, -0.15, s.x.cap1, cap, sp)
	H.draw_head(p, a, s, P)
	_cap(p, s, P.head.x + 0.5, P.head.y - 4.5 + bounce, 0.15, s.x.cap3, E.lt(cap, 0.08), sp)
	H.draw_front(p, a, s, P)
	if a.st == "windup" or a.st == "attack":
		RigFx.motes(p, a, -10.0, 10.0, -26.0, 14.0, Color("#f8c0c8"), 8, 0.8)


static func _cap(p: EnemyPainter, s: Dictionary, x: float, y: float, r: float, shape: Dictionary, col: Color, sp: Color) -> void:
	p.push()
	p.tl(x, y)
	p.rot(r)
	p.shf(s.x.stem, Color("#e0d0b8"))
	p.shp(shape, col)
	p.line(s.x.gill, E.dk(col, 0.35), 0.6)
	p.push()
	p.tl(-2.5, -3.0)
	p.shf(s.x.spot, sp)
	p.pop()
	p.push()
	p.tl(2.5, -2.4)
	p.sc(0.7, 0.7)
	p.shf(s.x.spot, sp)
	p.pop()
	p.pop()


# ------------------------------------------------------------------ tunnel_scout
static func _tunnel_scout(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("tunnel_scout")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	p.shp(s.x.face, Color("#4a3c3c"))
	p.shp(s.x.scarf, Color("#2e2e3e"))
	p.shp(s.x.cap, Color("#30303e"))
	p.push()
	p.tl(4.2, -0.6)
	p.shp(s.x.goggle, Color("#5a5a68"))
	p.circ(0.3, -0.1, 1.0, Color("#e8c060"))
	p.pop()
	p.push()
	p.tl(1.5, -0.8)
	p.shp(s.x.goggle, Color("#4a4a58"))
	p.circ(0.2, -0.1, 0.9, Color("#d8b050"))
	p.pop()
	p.shp(s.x.lamp, Color("#8a8a90"))
	p.glow(5.6, -5.5, 4.5, Color("#ffd870"), 0.7)
	p.circ(5.4, -5.5, 0.7, Color("#fff4c0"))
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ rat_lord
static func _rat_lord(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("rat_lord")
	var P := H.pose(a, s)
	RigFx.summon_circle(p, a, 0.0, 18.0, s.magic)
	# long tail sweeping behind the cloak
	var tp := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		tp.append(Vector2(-6.0 - t * 16.0, -2.0 - sin(t * 2.6 + float(a.gt) * 2.0) * 3.0 * t))
	p.oline(tp, Color("#c8a090"), 1.4)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.top.x + 1.0, P.top.y + 0.5)
	p.shp(s.x.collar, Color("#5a1e28"))
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot + 0.12)
	p.push()
	p.tl(-1.5, -4.6)
	p.shp(s.x.ear, s.skin)
	p.shf(s.x.earIn, Color("#d8a0a0"), false)
	p.pop()
	p.shp(s.x.head, s.skin)
	p.shf(s.x.nose, Color("#3a2028"), false)
	p.circ(3.6, -1.4, 1.0, Color("#f05040"))
	p.glow(3.6, -1.4, 2.4, Color("#f05040"), 0.5)
	p.seg(8.5, 1.2, 12.5, 0.0, Color("#e8e0d0"), 0.35)
	p.seg(8.5, 1.6, 12.5, 2.4, Color("#e8e0d0"), 0.35)
	p.seg(8.6, 2.6, 10.6, 4.2, Color("#f4f0e0"), 0.8)
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ mother_slime
static func _mother_slime(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("mother_slime")
	var sq := C.slime(p, a, s)
	if a.st == "die":
		return
	var gt: float = a.gt
	p.push()
	p.sc(sq[0], sq[1])
	# slimelings growing inside
	for i in 3:
		var x := -10.0 + i * 9.0 + sin(gt * 1.3 + i) * 1.2
		var y := -6.0 - (i % 2) * 7.0 + cos(gt * 1.7 + i) * 0.8
		p.push()
		p.tl(x, y)
		p.sc(1.0 - i * 0.12, 1.0 - i * 0.12)
		p.shp(s.x.kid, Color(0.38, 0.2, 0.5, 0.75), false)
		p.circ(-1.2, -2.2, 0.45, Color(0.1, 0.05, 0.15, 0.8))
		p.circ(1.2, -2.2, 0.45, Color(0.1, 0.05, 0.15, 0.8))
		p.pop()
	# bubbles riding on the dome
	var bx := [9.0, 15.5, -14.0]
	var by := [-27.0, -21.0, -19.0]
	var br := [1.0, 0.75, 0.6]
	for i in 3:
		p.push()
		p.tl(bx[i] + sin(gt * 2.0 + i) * 0.6, by[i] + cos(gt * 2.6 + i) * 0.6)
		p.sc(br[i], br[i])
		p.shp(s.x.orb, Color("#9a68b8"))
		p.circ(-0.8, -0.9, 0.7, Color(1, 1, 1, 0.7))
		p.pop()
	p.pop()


# ------------------------------------------------------------------ web_lurker
static func _web_lurker(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("web_lurker")
	Q.streaks(p, a, -18, -20, -6, Color("#a0a8c0"))
	var r := C.spider(p, a, s)
	# abdomen hourglass mark drawn in the abdomen frame
	p.push()
	p.setx(r.abd_at)
	p.tl(-1.0, -2.5)
	p.shf(s.x.mark, Color("#a02838"), false)
	p.pop()


# ------------------------------------------------------------------ lost_delver
static func _lost_delver(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("lost_delver")
	var P := Q.pose(a, s)
	Q.streaks(p, a, -14, -18, -6, Color("#e0d0c0"))
	Q.draw_back(p, a, s, P)
	Q.draw_body(p, a, s, P)
	p.push()
	p.tl(P.body.x, P.body.y)
	p.rot(P.pitch)
	p.line(s.x.spine, Color("#a89080"), 0.8)
	for i in 3:
		p.push()
		p.tl(2.0 + i * 2.2, -3.0)
		p.line(s.x.rib, Color("#a08878"), 0.6)
		p.pop()
	p.pop()
	Q.draw_front(p, a, s, P)
	# stringy hair hanging from the bowed head
	var hd := P.head
	p.line(E.SO([hd.x - 3.0, hd.y - 3.0, hd.x - 4.5, hd.y + 1.5, hd.x - 4.0, hd.y + 5.0], 1), Color("#504040"), 1.0)
	p.line(E.SO([hd.x - 1.0, hd.y - 4.0, hd.x - 2.0, hd.y + 1.0, hd.x - 1.0, hd.y + 6.0], 1), Color("#504040"), 0.9)


# ------------------------------------------------------------------ rootbat_swarm
const _RB := [[-12.0, -40.0, 0.0, 1.0], [8.0, -46.0, 1.7, 0.9], [14.0, -30.0, 3.1, 0.8], [-6.0, -24.0, 4.4, 1.1], [-16.0, -12.0, 2.3, 0.7]]

static func _rootbat_swarm(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("rootbat_swarm")
	var gt: float = a.gt
	var st: String = a.st
	var k: float = a.k
	for i in _RB.size():
		var d: Array = _RB[i]
		var ph: float = d[2]
		var sc_: float = d[3]
		var x: float = d[0] + sin(gt * 1.9 + ph) * 3.5
		var y: float = d[1] + cos(gt * 2.7 + ph) * 2.5
		if st == "windup":
			x = lerpf(x, x * 0.5, E.eout(k))
			y = lerpf(y, -30.0 + (y + 30.0) * 0.5, E.eout(k))
		elif st == "attack":
			x += 8.0 * sin(k * PI) * (0.7 + i * 0.15)
			y += 4.0 * sin(k * PI)
		var flap := 0.5 + 0.5 * sin(gt * 18.0 + ph * 2.0)
		p.push()
		p.tl(x, y)
		p.sc(sc_, sc_)
		var wc := Color("#3a2830")
		p.push()
		p.tl(-0.5, -1.0)
		p.sc(-1.0, 1.0)
		C.bat_wing(p, 9.0, flap, E.dk(wc, 0.25), Color("#5a4038"))
		p.pop()
		p.shp(s.x.body, Color("#4a3438"))
		p.shf(s.x.ear, Color("#3a2830"))
		p.push()
		p.tl(-3.0, 1.0)
		p.rot(2.6)
		p.shf(s.x.twig, Color("#5a4036"))
		p.pop()
		p.circ(2.2, -0.6, 0.55, Color("#e8a050"))
		p.push()
		p.tl(0.8, -1.0)
		C.bat_wing(p, 9.0, 1.0 - flap, wc, Color("#6a4c40"))
		p.pop()
		p.pop()


# ------------------------------------------------------------------ lamp_mole
static func _lamp_mole(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("lamp_mole").x
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var up := 1.0
	var lean := 0.0
	var claw := 0.0
	match st:
		"hidden":
			up = 0.0
		"emerge":
			up = E.eout(k)
		"windup":
			lean = -0.12 * E.eout(k)
			claw = -0.6 * E.eout(k)
		"attack":
			lean = 0.18
			claw = 0.9 * E.eout(k * 2.0)
		"recover":
			up = 1.0 - E.ein(k)
		"die":
			up = 1.0 - 0.5 * E.eout(k)
	var fur := Color("#5a4440")
	var pink := Color("#e8a4a0")
	if up > 0.02:
		p.push()
		p.tl(0, (1.0 - up) * 30.0)
		p.rot(lean + sin(gt * 2.0 + float(a.sd)) * 0.02)
		p.push()
		p.tl(-6.0, -6.0)
		p.rot(-0.5 - claw * 0.5)
		p.shp(x.claw, E.dk(pink, 0.2))
		p.pop()
		p.shp(x.body, fur)
		p.shp(x.belly, Color("#6e5650"), false)
		p.shp(x.snout, pink)
		p.shp(x.nose, Color("#c86870"))
		p.seg(18.0, -18.0, 23.0, -20.0, Color("#f0e0d0"), 0.35)
		p.seg(18.0, -17.0, 23.5, -16.8, Color("#f0e0d0"), 0.35)
		p.circ(12.5, -21.0, 0.9, Color("#120c10"))
		# miner's helmet + lamp (the name)
		p.shp(x.helmet, Color("#c8a040"))
		p.shp(x.lamp, Color("#8a7a6a"))
		var fl := 0.85 + 0.15 * sin(gt * 9.0)
		p.glow(16.5, -29.2, 9.0 * fl, Color("#ffe080"), 0.8)
		p.circ(16.0, -29.2, 1.3, Color("#fff6c0"))
		p.push()
		p.tl(6.0, -6.0)
		p.rot(-0.3 + claw)
		p.shp(x.claw, pink)
		p.pop()
		p.pop()
	var mk := 1.0
	if st == "hidden":
		mk = 0.85 + 0.15 * sin(gt * 9.0)
	p.push()
	p.tl(2.0, 1.0)
	p.sc(mk, mk)
	p.shp(x.mound, Color("#6a5040"))
	p.pop()
	if st == "hidden" or st == "emerge":
		for i in 4:
			var u := fposmod(gt * 1.8 + E.hr(i * 2.3), 1.0)
			p.push()
			p.tl((E.hr(i * 7.1) * 2.0 - 1.0) * 14.0, -4.0 - sin(u * PI) * 8.0)
			p.shp(x.clod, Color("#7a6050"))
			p.pop()


# ------------------------------------------------------------------ burrow_rat
static func _burrow_rat(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("burrow_rat")
	# brawler states mapped onto the beast lunge: windup = crouch, attack = bite lunge
	Q.draw(p, a, s)
	if a.st == "attack" and float(a.k) < 0.7:
		p.swoosh(6.0, -8.0, 7.0, -1.1, 0.9, 2.4, Color(1, 1, 1, 0.8 * (1.0 - float(a.k))))


# ------------------------------------------------------------------ ghost_rat
static func _ghost_rat(p: EnemyPainter, a: Dictionary) -> void:
	var x: Dictionary = _st("ghost_rat").x
	var gt: float = a.gt
	var col := Color(0.62, 0.72, 0.84, 0.8)
	p.push()
	p.tl(0, -9.0)
	if a.st == "attack":
		p.rot(0.25)
	p.push()
	p.rot(sin(gt * 4.0) * 0.15)
	p.oline(x.tail, Color(0.7, 0.8, 0.9, 0.6), 1.3)
	p.pop()
	p.push()
	p.sc(1.0, 1.0 + sin(gt * 7.0) * 0.08)
	p.shp(x.wisp, Color(0.55, 0.65, 0.8, 0.55), false)
	p.pop()
	p.push()
	p.tl(3.0, -4.6)
	p.shp(x.ear, col)
	p.pop()
	p.shp(x.body, col)
	p.glow(6.4, -2.6, 3.0, Color("#d0f0ff"), 0.8)
	p.circ(6.4, -2.6, 0.7, Color("#f0ffff"))
	p.circ(10.4, -1.2, 0.6, Color("#405070"))
	p.pop()


# ------------------------------------------------------------------ bramble_shaman
static func _bramble_shaman(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("bramble_shaman")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shp(s.x.rags, Color("#6a4a34"))
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.draw(p, a, s)
	p.shf(s.x.crown, Color("#5a6a34"))
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ crowned_gnawer
static func _crowned_gnawer(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("crowned_gnawer")
	var gt: float = a.gt
	var ghost := Color(0.6, 0.68, 0.8, 0.85)
	var stir := 0.0
	if a.st == "windup" or a.st == "attack":
		stir = 1.0
	# pile of ghost rats and bones under the king
	var gx := [-30.0, -16.0, 0.0, 16.0, 30.0, -22.0, 22.0]
	var gy := [-6.0, -10.0, -7.0, -10.0, -6.0, -2.0, -2.0]
	for i in gx.size():
		p.push()
		p.tl(gx[i] + sin(gt * 3.0 + i) * stir, gy[i] - absf(sin(gt * 6.0 + i)) * stir * 2.0)
		p.sc(1.4 if i % 2 == 0 else -1.4, 1.4)
		p.shp(s.x.ghost, ghost)
		p.circ(6.4, -2.6, 0.7, Color("#e0f8ff"))
		p.pop()
	for i in 3:
		p.push()
		p.tl(-18.0 + i * 18.0, -1.5)
		p.rot(0.3 * (i - 1))
		p.shf(s.x.bone, Color("#d8d0c0"))
		p.pop()
	p.push()
	p.tl(0, -10.0)
	var P := Q.draw(p, a, s)
	p.push()
	p.tl(P.head.x - 2.0, P.head.y - 10.5)
	p.rot(P.hang - 0.2)
	p.shp(s.x.crown, Color("#e0b040"))
	p.circ(0, -5.0, 1.0, Color("#e04060"))
	p.pop()
	p.pop()
	RigFx.summon_circle(p, a, 0.0, 44.0, Color("#a0c0f0"))


# ------------------------------------------------------------------ web_matron
static func _web_matron(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("web_matron")
	# the web sheet she sits on (a flattened radial web)
	var glow_ := 0.0
	if a.st == "windup" or a.st == "attack":
		glow_ = 1.0
	var wc := Color(0.92, 0.94, 1.0, 0.55 + 0.3 * glow_)
	p.push()
	p.tl(0, -2.0)
	p.sc(1.0, 0.3)
	for i in 10:
		var q := TAU * i / 10.0
		p.seg(0, 0, cos(q) * 48.0, sin(q) * 48.0, wc, 0.9)
	for r in [14.0, 26.0, 38.0, 48.0]:
		var ring := PackedVector2Array()
		for i in 11:
			var q := TAU * i / 10.0
			var rr: float = r - (2.0 if i % 2 == 1 else 0.0)
			ring.append(Vector2(cos(q) * rr, sin(q) * rr))
		p.line(ring, wc, 0.8)
	p.pop()
	var r := C.spider(p, a, s)
	p.push()
	p.setx(r.abd_at)
	p.shf(s.x.mark, Color("#5a6070"), false)
	for i in 6:
		p.push()
		p.tl(-16.0 + i * 5.0, -12.0 + absf(i - 2.5) * 1.6)
		p.line(s.x.hair, Color("#e8ecf4"), 0.6)
		p.pop()
	p.pop()
	RigFx.motes(p, a, -30.0, 30.0, -6.0, 30.0, Color("#e8f0ff"), 6, 0.8)


# ------------------------------------------------------------------ moldmask_crone
static func _moldmask_crone(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("moldmask_crone")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x - 6.0 + P.sway * 0.5, P.hip.y + 8.0)
	p.shp(s.x.moss2, Color("#5a6a3a"))
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.draw(p, a, s)
	p.shp(s.x.mask, Color("#c8bc9c"))
	p.circ(4.6, -1.2, 0.9, Color("#1a1810"))
	p.circ(2.0, -1.0, 0.8, Color("#1a1810"))
	p.seg(3.0, 2.4, 5.6, 2.2, Color("#5a5040"), 0.6)
	p.pop()
	p.push()
	p.tl(P.shB.x + 1.0, P.shB.y + 2.0)
	p.shp(s.x.moss1, Color("#56683a"))
	p.pop()
	# mold ball growing on the staff head
	var tip := P.handB + Vector2(cos(P.wB), sin(P.wB)) * 21.0
	p.push()
	p.tl(tip.x, tip.y)
	p.shp(s.x.mold, Color("#6a7a3a"))
	p.pop()
	H.draw_front(p, a, s, P)
