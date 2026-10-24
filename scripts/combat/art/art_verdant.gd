class_name ArtVerdant
extends RefCounted
## Verdant Hills enemies, drawn procedurally. Sheet-pixel coordinates,
## feet origin, facing +x (EnemyArt handles scale + flip).

const E := preload("enemy_painter.gd")
const H := preload("rig_humanoid.gd")
const Q := preload("rig_quad.gd")

## [dark, mid, light] — death dust; index 1 doubles as blood_color
const PAL := {
	"roadside_bandit": [Color("#3a3240"), Color("#a82c30"), Color("#5e5866")],
	"hollow_farmer": [Color("#7a5a46"), Color("#c09a66"), Color("#3e3a44")],
	"hedge_hermit": [Color("#4f7a40"), Color("#a8e080"), Color("#c0b48c")],
	"moss_hood": [Color("#5a3a2c"), Color("#4a6a34"), Color("#c89a50")],
	"bramble_archer": [Color("#6a5a40"), Color("#8a8462"), Color("#5a4228")],
	"waylayer": [Color("#3a3240"), Color("#2e2834"), Color("#8a8a94")],
	"bandit_chief": [Color("#6a4430"), Color("#b87a58"), Color("#a0a0a8")],
	"wandering_mage": [Color("#2c4a86"), Color("#58a8ff"), Color("#e4e0d8")],
	"blightback_boar": [Color("#5a3a2a"), Color("#8a5a3c"), Color("#6a8a3a")],
	"dusk_cutthroat": [Color("#201828"), Color("#3a3240"), Color("#9090a0")],
	"satchel_fox": [Color("#8a3820"), Color("#e07830"), Color("#e8d8c0")],
	"hill_wolf": [Color("#404048"), Color("#6a6a72"), Color("#9a9aa2")],
	"thornbee_swarm": [Color("#302020"), Color("#d8a030"), Color("#b8b8b8")],
	"hollow_sheep": [Color("#504850"), Color("#d0c8b0"), Color("#90a070")],
	"hollow_shepherd": [Color("#403028"), Color("#786858"), Color("#a8c088")],
	"alpha_wolf": [Color("#585058"), Color("#888078"), Color("#b0a8a0")],
	"druid_of_the_rot": [Color("#402820"), Color("#6a4a30"), Color("#9ab060")],
}

static var _S := {}


static func draw(id: String, p: EnemyPainter, a: Dictionary) -> void:
	match id:
		"roadside_bandit":
			_roadside_bandit(p, a)
		"hollow_farmer":
			_hollow_farmer(p, a)
		"hedge_hermit":
			_hedge_hermit(p, a)
		"moss_hood":
			_moss_hood(p, a)
		"bramble_archer":
			_bramble_archer(p, a)
		"waylayer":
			H.draw(p, a, _st(id))
		"bandit_chief":
			_bandit_chief(p, a)
		"wandering_mage":
			_wandering_mage(p, a)
		"blightback_boar":
			_blightback_boar(p, a)
		"dusk_cutthroat":
			H.draw(p, a, _st(id))
		"satchel_fox":
			_satchel_fox(p, a)
		"hill_wolf", "alpha_wolf":
			_wolf(p, a, id)
		"thornbee_swarm":
			_thornbee_swarm(p, a)
		"hollow_sheep":
			_hollow_sheep(p, a)
		"hollow_shepherd":
			_hollow_shepherd(p, a)
		"druid_of_the_rot":
			_druid(p, a)


static func _st(id: String) -> Dictionary:
	if not _S.has(id):
		_S[id] = _make(id)
	return _S[id]


static func _make(id: String) -> Dictionary:
	var s := {}
	match id:
		"roadside_bandit":
			s = H.style({
				"leg": 13.0, "torso": 12.0, "headR": 5.4, "tw": 15.0, "ww": 12.0, "aw": 2.6, "lw": 2.8,
				"ua": 6.0, "fa": 6.0, "st": 3.8, "hunch": 0.08, "torsoShape": "barrel",
				"skin": Color("#b07a5c"), "top": Color("#3a3240"), "top2": Color("#4a4250"), "pants": Color("#2c2632"),
				"boot": Color("#241c24"), "glove": Color("#3a2c28"), "belt": Color("#4a3020"),
				"head": "bandana", "hat": Color("#a82c30"), "mask": Color("#8a2228"), "eye": Color("#181018"), "hair": Color("#2a1a18"),
				"atk": "swing", "wF": "spikeclub", "wpnC": Color("#5a4a44"), "wpnM": Color("#b8b8c0"), "wLen": 0.95,
			})
			s.x = {
				"plate": E.prepb(E.S([-6.5, -10, 3.5, -11.5, 5, -6, -5.5, -5], 1)),
				"pad": E.prep(E.ellP(0, 0, 3.6, 2.8, -0.3, 16)),
			}
		"hollow_farmer":
			s = H.style({
				"leg": 14.5, "torso": 12.0, "headR": 4.8, "tw": 10.5, "ww": 8.0, "aw": 1.9, "lw": 2.1,
				"ua": 6.3, "fa": 6.3, "st": 3.0, "hunch": 0.1,
				"skin": Color("#a07a5c"), "top": Color("#7a5a46"), "top2": Color("#6a4c3c"), "pants": Color("#3e3a44"),
				"boot": Color("#2a2228"), "belt": Color("#4a3428"),
				"head": "straw", "hat": Color("#c09a66"), "hatBand": Color("#6a4a30"), "eye": Color("#120c10"),
				"atk": "swing", "wF": "sickle", "wpnC": Color("#6a4a30"), "wpnM": Color("#a8a8b0"),
			})
		"hedge_hermit":
			s = H.style({
				"leg": 10.0, "torso": 8.5, "headR": 6.0, "tw": 11.0, "ww": 10.0, "aw": 2.0, "ua": 5.2, "fa": 5.2,
				"st": 2.8, "hunch": 0.06, "headX": 1.0, "robe": 1, "rw": 22.0,
				"robeC": Color("#4f7a40"), "top": Color("#5a8848"), "top2": Color("#4a7038"), "skin": Color("#c0b48c"),
				"boot": Color("#3a2a20"), "head": "goblin", "hat": Color("#4f8a3c"), "hatBand": Color("#6a4a2e"),
				"hatH": 3.6, "wizHat": true, "brimW": 2.1, "hatTip": 1.0, "eye": Color("#1a1a10"), "beard": Color("#d8d4c0"), "beardL": 1.7,
				"atk": "cast", "wB": "staff_leaf", "wF": "orb", "wpnC": Color("#6a4a2e"), "magic": Color("#a8e080"),
				"fx": "nature", "castAt": "front",
				"pose": {"rest": [0.35, 0.8, -0.55, 0.5, 0.0, -1.45, 0.02, 0.05], "wind": [0.95, -0.2, -0.45, 0.25, 0.0, -1.35, 0.06, 0.1], "atk": [1.0, -0.05, -0.45, 0.3, 0.0, -1.35, 0.12, 0.1]},
			})
		"moss_hood":
			s = H.style({
				"leg": 13.0, "torso": 12.0, "headR": 5.6, "tw": 14.0, "ww": 11.0, "aw": 2.3, "st": 3.0, "hunch": 0.05,
				"robe": 2, "rw": 26.0, "tatter": 1.3, "robeC": Color("#5a3a2c"), "top": Color("#5e3e2e"), "top2": Color("#4e3226"),
				"skin": Color("#4a3a2a"), "boot": Color("#2a1c18"),
				"head": "hood", "hood": Color("#6a4c34"), "hoodPeak": 0.7, "eye": Color("#e8e070"), "eyeGlow": 1,
				"atk": "staff", "wF": "staff_spiral", "wpnC": Color("#7a5a38"), "magic": Color("#d8b060"), "fx": "nature", "castAt": "tip",
				"pose": {"rest": [0.5, 0.62, -0.1, 0.9, -1.52, 1.6, 0.03, 0.05], "wind": [0.62, 0.38, 0.3, 0.55, -1.2, 1.6, 0.05, 0.1], "atk": [0.78, 0.3, 0.4, 0.5, -0.95, 1.6, 0.12, 0.1]},
			})
			s.x = {
				"moss1": E.prep(E.lumpP(0, 0, 4.6, 3.2, 9, 0.35, 11)),
				"moss2": E.prep(E.lumpP(0, 0, 3.4, 2.6, 8, 0.4, 3)),
				"moss3": E.prep(E.lumpP(0, 0, 2.8, 2.0, 8, 0.4, 7)),
			}
		"bramble_archer":
			s = H.style({
				"leg": 14.5, "torso": 12.0, "headR": 5.0, "tw": 11.0, "ww": 8.5, "aw": 1.9, "lw": 2.1, "st": 3.2, "hunch": 0.06,
				"skin": Color("#a08068"), "top": Color("#6a5a40"), "top2": Color("#5c4c34"), "pants": Color("#4a3c30"),
				"boot": Color("#2e2420"), "belt": Color("#5a3c26"),
				"head": "hood", "hood": Color("#8a8462"), "hoodPeak": 0.45, "faceC": Color("#5a4434"), "eye": Color("#141010"),
				"atk": "bow", "wF": "bow", "wpnC": Color("#5a4228"), "cape": Color("#7a7456"), "capeL": 0.7,
				"arrowC": Color("#8a6a40"),
			})
			s.x = {
				"quiver": E.prepb(E.rrP(-2.4, -9.5, 4.8, 11, 1.4)),
				"fl1": E.flat(E.V([-1.6, -13, 0, -11.5, -1.8, -11])),
				"fl2": E.flat(E.V([1.2, -13.5, 2.6, -12, 1.0, -11.8])),
				"thorn": E.flat(E.V([0, 0, 1.2, -0.4, 0.2, 1.0])),
			}
		"waylayer":
			s = H.style({
				"leg": 14.0, "torso": 12.5, "headR": 5.2, "tw": 12.0, "ww": 9.5, "aw": 2.1, "lw": 2.3, "st": 3.2, "hunch": 0.04,
				"skin": Color("#6a5048"), "top": Color("#3a3240"), "top2": Color("#332b38"), "pants": Color("#2a2430"),
				"boot": Color("#1e181e"), "belt": Color("#4a3428"), "glove": Color("#2e2428"),
				"head": "hood", "hood": Color("#3c3442"), "hoodPeak": 0.55, "faceC": Color("#120e16"), "eye": Color("#c8c0b0"), "eyeGlow": 1,
				"atk": "xbow", "wF": "xbow", "grip2": 7.0, "wpnC": Color("#4e3a2c"), "wpnM": Color("#8a8a94"),
				"cape": Color("#2e2834"), "capeL": 1.0,
			})
		"bandit_chief":
			s = H.style({
				"leg": 16.0, "torso": 16.0, "headR": 5.6, "tw": 18.0, "ww": 13.5, "aw": 3.2, "lw": 3.2, "ua": 8.0, "fa": 8.0,
				"st": 4.4, "hunch": 0.12, "torsoShape": "barrel",
				"skin": Color("#b87a58"), "top": Color("#6a4430"), "top2": Color("#b87a58"), "pants": Color("#3a2c30"),
				"boot": Color("#5a3a28"), "belt": Color("#3a2418"), "buckle": Color("#a8a8a8"),
				"head": "face", "hair": Color("#5a3424"), "eye": Color("#1a1010"),
				"atk": "slam1", "wF": "bigaxe", "wpnC": Color("#5a3a26"), "wpnM": Color("#a0a0a8"),
			})
			s.x = {
				"pauldron": E.prepb(E.S([-4.5, 2, -3.5, -3.5, 3, -4, 4.5, 1, 0, 4], 1)),
				"stubble": E.flat(E.S([-0.5, 2.0, 5.6, 1.7, 4.2, 5.3, 0.5, 5.3], 1)),
				"strap": E.V([-5, -1, 4, -14.5]),
			}
		"wandering_mage":
			s = H.style({
				"leg": 17.0, "torso": 14.0, "headR": 5.8, "tw": 14.0, "ww": 12.0, "aw": 2.3, "ua": 7.0, "fa": 7.0, "st": 3.4, "hunch": 0.05,
				"robe": 2, "rw": 28.0, "robeC": Color("#2c4a86"), "top": Color("#2c4a86"), "top2": Color("#24407a"),
				"skin": Color("#d0a888"), "boot": Color("#2a2030"),
				"head": "wizard", "hat": Color("#2e4c8c"), "hatBand": Color("#1e3264"), "hatH": 3.0,
				"beard": Color("#e4e0d8"), "beardL": 3.2, "eye": Color("#181828"),
				"atk": "cast", "wF": "book", "wB": "staff_orb", "wpnC": Color("#6a4a32"), "magic": Color("#58a8ff"),
				"bookC": Color("#7a4a2a"), "fx": "arcane", "castAt": "front",
				"pose": {"rest": [0.4, 0.62, -0.5, 0.45, 0.0, -1.5, 0.03, 0.05], "wind": [0.95, -0.15, -0.45, 0.3, 0.0, -1.42, 0.06, 0.1], "atk": [1.0, -0.05, -0.45, 0.32, 0.0, -1.42, 0.12, 0.1]},
			})
			s.x = {
				"sash": E.flat(E.V([-6, -1, 6, -1.4, 6, -3.4, -6, -3.0])),
			}
		"blightback_boar":
			s = Q.style({
				"species": "boar", "L": 17.0, "H": 8.0, "bw": 12.0, "lw": 2.4, "headR": 5.0, "snout": 7.4,
				"neck": 3.0, "neckA": 0.35, "tail": "thin", "tailL": 5.0, "tailA": 2.2,
				"fur": Color("#7e5238"), "furD": Color("#5a3a2a"), "belly": Color("#946446"), "snoutC": Color("#7e5238"),
				"nose": Color("#b07868"), "eye": Color("#e8c060"), "tusk": Color("#ece4cc"), "pawC": Color("#3a2620"),
			})
			s.x = {
				"ridge": E.prep(E.S([-12, -10.5, -6, -14.6, 0, -13.8, 7, -11.6, 10, -9.2, 4, -10.6, -4, -12.0, -10, -9.2], 1)),
				"moss1": E.prep(E.lumpP(0, 0, 4.4, 2.6, 9, 0.35, 21)),
				"moss2": E.prep(E.lumpP(0, 0, 3.2, 2.2, 8, 0.4, 5)),
				"moss3": E.prep(E.lumpP(0, 0, 2.6, 1.7, 8, 0.4, 13)),
			}
		"dusk_cutthroat":
			s = H.style({
				"leg": 13.0, "torso": 11.0, "headR": 6.4, "tw": 12.5, "ww": 10.0, "aw": 2.0, "lw": 2.4, "st": 4.4,
				"hunch": 0.18, "crouch": 0.35,
				"skin": Color("#5a4a50"), "top": Color("#2c2634"), "top2": Color("#262030"), "pants": Color("#221c28"),
				"boot": Color("#18141c"), "glove": Color("#2a2228"),
				"head": "hood", "hood": Color("#2e2836"), "hoodPeak": 0.35, "faceC": Color("#08060c"), "eye": Color("#c8c8d8"), "eyeGlow": 1,
				"atk": "lunge", "wF": "kris", "wB": "kris", "wpnC": Color("#3a2c28"), "wpnM": Color("#9a9aa8"), "bladeC": Color("#a8a8b8"),
				"cape": Color("#241e2c"), "capeL": 0.75,
			})
		"satchel_fox":
			s = Q.style({
				"species": "canine", "L": 9.0, "H": 5.6, "bw": 5.6, "lw": 1.05, "headR": 2.9, "snout": 3.2,
				"neck": 2.0, "neckA": -0.75, "ears": "big", "tail": "fox", "tailL": 9.5, "tailA": 2.75,
				"fur": Color("#d8702e"), "furD": Color("#a04a22"), "belly": Color("#ecdcc4"), "nose": Color("#201418"),
				"eye": Color("#201418"), "tip": Color("#f0e6d6"), "pawC": Color("#3a2024"),
			})
			s.x = {
				"bib": E.prep(E.S([0, 0, 2.6, -0.8, 3.0, 1.8, 0.8, 3.2], 1)),
				"bag": E.prepb(E.rrP(-3.0, -2.2, 5.6, 4.6, 1.2)),
				"flap": E.flat(E.S([-3.0, -2.2, 2.6, -2.2, 2.2, 0.4, -2.6, 0.4], 1)),
			}
		"hill_wolf":
			s = Q.style({
				"species": "canine", "L": 19.0, "H": 11.5, "bw": 9.5, "lw": 1.8, "headR": 4.2, "snout": 5.8,
				"neck": 5.0, "neckA": 0.05, "tail": "bushy", "tailL": 11.0, "tailA": 2.35,
				"fur": Color("#6e6e78"), "furD": Color("#4a4a54"), "belly": Color("#9a9aa4"), "nose": Color("#141418"),
				"eye": Color("#f0d060"), "pawC": Color("#3a3a42"), "tip": Color("#8a8a94"),
			})
			s.x = {"ruff": E.prep(E.scallopP(0, 0, 4.6, 5.4, 5, 0.18, 0.4))}
		"alpha_wolf":
			s = Q.style({
				"species": "canine", "L": 29.0, "H": 17.0, "bw": 14.5, "lw": 2.7, "headR": 6.4, "snout": 8.6,
				"neck": 7.0, "neckA": -0.05, "tail": "bushy", "tailL": 17.0, "tailA": 2.35,
				"fur": Color("#8e8a88"), "furD": Color("#5e5a60"), "belly": Color("#bab4ae"), "nose": Color("#141418"),
				"eye": Color("#f4c84c"), "pawC": Color("#4a464c"), "tip": Color("#b0aaa6"),
			})
			s.x = {"ruff": E.prep(E.scallopP(0, 0, 7.6, 9.0, 6, 0.2, 0.4))}
		"hollow_sheep":
			s = Q.style({
				"species": "sheep", "L": 11.0, "H": 8.0, "bw": 13.0, "lw": 1.3, "headR": 3.4, "snout": 3.6,
				"neck": 3.4, "neckA": 0.0, "tail": "none", "fur": Color("#d2c8ae"), "snoutC": Color("#585058"),
				"nose": Color("#201820"), "eye": Color("#a8f070"), "eyeGlow": 1, "pawC": Color("#302830"),
			})
			s.x = {
				"moss1": E.prep(E.lumpP(0, 0, 2.6, 1.8, 8, 0.4, 3)),
				"moss2": E.prep(E.lumpP(0, 0, 2.0, 1.5, 8, 0.4, 9)),
				"curl": E.SO([0, 0, 1.6, -0.8, 2.2, 0.6, 1.0, 1.2], 1),
				"skull": E.prep(E.S([-2.2, -3.8, 2.6, -4.2, 5.2, -1.6, 6.0, 2.4, 4.4, 5.0, 1.4, 5.0, -1.4, 2.6, -2.6, -0.4], 2)),
				"sock": E.flat(E.ellP(2.6, -0.8, 1.6, 1.8, 0, 12)),
				"nostril": E.flat(E.V([4.6, 2.6, 5.4, 3.4, 4.2, 3.6])),
				"earS": E.prep(E.S([-1.6, -3.2, -5.0, -2.6, -5.2, -1.0, -2.2, -1.4], 1)),
			}
		"hollow_shepherd":
			s = H.style({
				"leg": 12.0, "torso": 11.0, "headR": 5.6, "tw": 13.0, "ww": 11.0, "aw": 2.1, "ua": 6.0, "fa": 6.0, "st": 3.0, "hunch": 0.1,
				"robe": 2, "rw": 22.0, "tatter": 1.1, "robeC": Color("#6e5a48"), "top": Color("#6e5a48"), "top2": Color("#5e4c3c"),
				"skin": Color("#4a3a30"), "boot": Color("#2a2020"),
				"head": "hood", "hood": Color("#7a6650"), "hoodPeak": 0.9, "eye": Color("#c8e890"), "eyeGlow": 1,
				"atk": "channel", "wB": "staff_crook", "wpnC": Color("#6a5038"), "magic": Color("#a8d878"), "fx": "nature", "castAt": "front",
				"pose": {"rest": [0.4, 0.75, -0.55, 0.35, -1.5, -1.5, 0.08, 0.05], "wind": [0.55, -0.85, -0.5, 0.0, -1.5, -1.45, -0.04, 0.05], "atk": [0.95, -0.3, -0.45, 0.1, -1.2, -1.45, 0.1, 0.05]},
			})
			s.x = {
				"wool": E.prep(E.scallopP(0, 0, 5.6, 4.6, 7, 0.16, 0.9)),
				"face": E.prep(E.S([0, -1.6, 2.6, -1.2, 3.2, 0.8, 1.4, 2.0, -0.4, 1.0], 1)),
				"bark1": E.SO([-3, -16, -2.5, -10, -3.5, -4], 1),
				"bark2": E.SO([3, -15, 3.8, -9, 3, -3], 1),
			}
		"druid_of_the_rot":
			s = H.style({
				"leg": 40.0, "torso": 30.0, "headR": 12.0, "tw": 32.0, "ww": 26.0, "aw": 4.6, "ua": 15.0, "fa": 15.0, "st": 6.0,
				"hunch": 0.16, "headX": 3.0,
				"robe": 2, "rw": 82.0, "tatter": 4.0, "robeC": Color("#6a4a30"), "top": Color("#6a4a30"), "top2": Color("#5a3e28"),
				"skin": Color("#7a9a58"), "glove": Color("#7a9a58"), "boot": Color("#2a1a14"),
				"head": "hood", "hood": Color("#5a3e26"), "hoodPeak": 0.6, "faceC": Color("#1c2414"), "eye": Color("#d8f070"), "eyeGlow": 1,
				"atk": "channel", "wF": "staff_spiral", "wpnC": Color("#8a6a3e"), "wLen": 2.6, "magic": Color("#9ad050"), "fx": "nature", "castAt": "tip",
				"pose": {"rest": [0.55, 0.55, -0.3, 0.85, -1.55, 1.6, 0.16, 0.05], "wind": [0.6, -0.1, 0.35, -0.75, -1.45, -1.6, 0.0, 0.05], "atk": [0.85, -0.05, 0.75, -0.25, -1.1, -1.2, 0.2, 0.05]},
			})
			s.x = {
				"branchB": E.prep(E.S([-4, -10, -9, -20, -15, -24, -12, -19, -16, -17, -9, -15, -6, -9], 1)),
				"branchF": E.prep(E.S([3, -11, 6, -21, 12, -26, 9, -20, 14, -19, 8, -15, 6, -9], 1)),
				"mossA": E.prep(E.lumpP(0, 0, 10, 6, 11, 0.35, 31)),
				"mossB": E.prep(E.lumpP(0, 0, 7, 4.5, 10, 0.4, 17)),
				"mossC": E.prep(E.lumpP(0, 0, 6, 4, 9, 0.4, 23)),
				"root1": E.SO([-20, -2, -26, -1, -32, 0], 1),
				"root2": E.SO([18, -2, 25, -1, 31, 0], 1),
				"face": E.prep(E.S([3, -5, 10, -6, 13, 1, 11, 8, 4, 10, 1, 3], 2)),
				"bark1": E.SO([-14, -60, -12, -40, -16, -18, -14, -4], 1),
				"bark2": E.SO([4, -58, 6, -36, 3, -16, 6, -4], 1),
				"bark3": E.SO([-28, -10, -24, -24, -26, -36], 1),
			}
	return s


# ------------------------------------------------------------------ roadside_bandit
static func _roadside_bandit(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("roadside_bandit")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shp(s.x.plate, Color("#5a5462"))
	p.seg(-6, -4.5, 5.5, -4.5, Color("#2a2230"), 0.7)
	p.pop()
	p.push()
	p.tl(P.shB.x + 0.5, P.shB.y + 0.6)
	p.shp(s.x.pad, Color("#5e5866"))
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ hollow_farmer
static func _hollow_farmer(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("hollow_farmer")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.seg(-2, -1, -2.5, -11.5, Color("#3a2c24"), 1.0)
	p.seg(2.5, -1, 2.8, -11.5, Color("#3a2c24"), 1.0)
	p.fill(E.V([-4, -4, -1, -6, -2, -3]), E.dk(s.top, 0.35))
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ hedge_hermit
static func _hedge_hermit(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("hedge_hermit")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.draw(p, a, s)
	var h: Dictionary = s._h
	p.shp(h.beard, s.beard)
	RigHeads.wizard_hat(p, a, s)
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ moss_hood
static func _moss_hood(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("moss_hood")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	var moss := Color("#4a6a34")
	p.push()
	p.tl(P.hip.x - 4.0 + P.sway * 0.4, P.hip.y + 6.0)
	p.shp(s.x.moss2, moss)
	p.pop()
	p.push()
	p.tl(P.hip.x + 3.5 + P.sway * 0.7, P.hip.y + 10.0)
	p.shp(s.x.moss3, Color("#3f5c2c"))
	p.pop()
	H.draw_head(p, a, s, P)
	p.push()
	p.tl(P.shB.x + 1.0, P.shB.y + 1.5)
	p.shp(s.x.moss1, moss)
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ bramble_archer
static func _bramble_archer(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("bramble_archer")
	var P := H.pose(a, s)
	# quiver behind the back shoulder
	p.push()
	p.tl(P.shB.x - 1.0, P.shB.y + 2.0)
	p.rot(-0.5)
	var sh := Color("#d8d0b8")
	p.seg(0, -9, -0.6, -12, sh, 0.6)
	p.seg(1.4, -9, 1.6, -12.5, sh, 0.6)
	p.seg(-1.2, -9, -2.2, -11.5, sh, 0.6)
	p.shf(s.x.fl1, Color("#c84030"), false)
	p.shf(s.x.fl2, Color("#c84030"), false)
	p.shp(s.x.quiver, Color("#6a4a2e"))
	p.pop()
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	# bramble thorns on the bow limbs
	p.push()
	p.tl(P.handF.x, P.handF.y)
	p.rot(P.wF)
	for i in 4:
		var yy := -7.5 + i * 5.0
		var xx := 2.2 * (1.0 - pow(yy / 9.0, 2)) + 0.6
		p.push()
		p.tl(xx, yy)
		p.rot(-0.5 + i * 0.4)
		p.shf(s.x.thorn, Color("#7a8a4a"), false)
		p.pop()
	p.pop()


# ------------------------------------------------------------------ bandit_chief
static func _bandit_chief(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("bandit_chief")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	H.draw_torso(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.line(s.x.strap, Color("#3a2418"), 1.6)
	p.pop()
	p.push()
	p.tl(P.shB.x, P.shB.y)
	p.shp(s.x.pauldron, Color("#7a7a82"))
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.face(p, s)
	RigHeads.eyes(p, a, s)
	p.shf(s._h.nose, E.dk(s.skin, 0.15), false)
	p.shf(s.x.stubble, Color("#6a4030"), false)
	p.seg(1.9, -1.9, 4.8, -1.4, Color("#2a1a14"), 0.6)
	RigHeads.hair(p, s)
	p.pop()
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ wandering_mage
static func _wandering_mage(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("wandering_mage")
	var P := H.pose(a, s)
	H.draw_back(p, a, s, P)
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.shf(s.x.sash, Color("#7a5432"))
	p.seg(2, -2.4, 3, 4, Color("#7a5432"), 1.2)
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)


# ------------------------------------------------------------------ blightback_boar
static func _blightback_boar(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("blightback_boar")
	var P := Q.pose(a, s)
	Q.streaks(p, a, -16, -22, -6, Color("#c8b090"))
	Q.draw_back(p, a, s, P)
	Q.draw_body(p, a, s, P)
	p.push()
	p.tl(P.body.x, P.body.y)
	p.rot(P.pitch)
	p.shp(s.x.ridge, Color("#4a2e22"))
	var moss := Color("#6a8a3a")
	p.push()
	p.tl(-3, -11)
	p.shp(s.x.moss1, moss)
	p.pop()
	p.push()
	p.tl(4.5, -9.5)
	p.shp(s.x.moss2, Color("#7a9a44"))
	p.pop()
	p.push()
	p.tl(-9.5, -6)
	p.shp(s.x.moss3, moss)
	p.pop()
	p.pop()
	Q.draw_front(p, a, s, P)
	if a.st == "recover":
		RigFx.dust(p, P.feet[0].x + 2.0, 0.0, a.k, Color("#a08868"), 5, 9.0)


# ------------------------------------------------------------------ satchel_fox
static func _satchel_fox(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("satchel_fox")
	var P := Q.pose(a, s)
	Q.streaks(p, a, -9, -12, -3, Color("#f0d0a0"))
	Q.draw_back(p, a, s, P)
	Q.draw_body(p, a, s, P)
	# satchel on the flank with its strap
	p.push()
	p.tl(P.body.x - 1.5, P.body.y + 0.5)
	p.rot(P.pitch + sin(float(a.ph)) * 0.08 * float(a.mv))
	p.seg(-2.5, -2.4, 3.8, -4.6, Color("#5a3a22"), 0.8)
	p.shp(s.x.bag, Color("#8a6038"))
	p.shf(s.x.flap, Color("#6e4a2c"))
	p.circ(-0.2, 0.0, 0.55, Color("#d8b860"))
	p.pop()
	Q.draw_front(p, a, s, P)
	p.push()
	p.tl(P.neckBase.x - 0.5, P.neckBase.y + 1.0)
	p.shp(s.x.bib, s.belly, false)
	p.pop()


# ------------------------------------------------------------------ hill_wolf / alpha_wolf
static func _wolf(p: EnemyPainter, a: Dictionary, id: String) -> void:
	var s := _st(id)
	var P := Q.pose(a, s)
	var big := id == "alpha_wolf"
	Q.streaks(p, a, -16 if not big else -24, -26 if not big else -38, -8 if not big else -12, Color("#d0d0d8"))
	Q.draw_back(p, a, s, P)
	Q.draw_body(p, a, s, P)
	# shoulder ruff + back stripe
	var bw: float = s.bw
	p.push()
	p.tl(P.neckBase.x - 1.0, P.neckBase.y + bw * 0.3)
	p.rot(P.pitch - 0.2)
	p.shp(s.x.ruff, s.belly if big else E.lt(s.fur, 0.08))
	p.pop()
	Q.draw_front(p, a, s, P)
	if a.st == "recover":
		RigFx.dust(p, P.feet[0].x + 2.0, 0.0, a.k, Color("#b0a890"), 5, 10.0 if not big else 15.0)


# ------------------------------------------------------------------ hollow_sheep
static func _hollow_sheep(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("hollow_sheep")
	var P := Q.pose(a, s)
	Q.streaks(p, a, -9, -16, -4, Color("#e8e0c8"))
	var leg := Color("#302830")
	# stubby legs peeking under the wool
	for i in 4:
		var f: Vector2 = P.feet[i]
		var col := leg if i % 2 == 0 else E.dk(leg, 0.3)
		p.limb(f.x, f.y - 4.5, f.x, f.y - 1.0, 1.1, 1.0, col)
		p.ell(f.x + 0.3, f.y - 0.6, 1.3, 0.8, col)
	p.push()
	p.tl(P.body.x, P.body.y)
	p.rot(P.pitch)
	p.shp(s._b.body, s.fur)
	var d := E.dk(s.fur, 0.22)
	for i in 5:
		p.push()
		p.tl(-7.0 + i * 3.4, -6.0 + (i % 2) * 5.0)
		p.line(s.x.curl, d, 0.6)
		p.pop()
	p.push()
	p.tl(-4.5, -9.5)
	p.shp(s.x.moss1, Color("#90a070"))
	p.pop()
	p.push()
	p.tl(-1.5, 4.0)
	p.shp(s.x.moss2, Color("#7a9060"))
	p.pop()
	p.pop()
	# big hollow skull-face on the front of the fleece
	var hx := P.body.x + 7.5
	var hy := P.body.y - 1.0 + (2.0 if a.st == "windup" else 0.0)
	p.push()
	p.tl(hx, hy)
	p.rot(P.hang + (0.25 * E.eout(a.k) if a.st == "windup" else 0.0))
	p.shp(s.x.skull, Color("#5c545c"))
	p.shf(s.x.sock, Color("#141018"), false)
	p.glow(2.6, -0.8, 3.2, s.eye, 0.8)
	p.circ(2.6, -0.8, 0.8, Color("#c8ff90"))
	p.shf(s.x.nostril, Color("#141018"), false)
	p.shp(s.x.earS, Color("#b8ae96"))
	p.pop()


# ------------------------------------------------------------------ thornbee_swarm
const _BEE := [[-8.0, -32.0, 0.0], [8.0, -38.0, 2.1], [1.0, -18.0, 4.2]]

static func _thornbee_swarm(p: EnemyPainter, a: Dictionary) -> void:
	var key := &"v.bee"
	if not E.has(key):
		E.put(key, {
			"abd": E.prep(E.S([-1.0, -2.6, -4.8, -2.4, -7.2, 0.0, -4.8, 2.6, -1.0, 2.8], 2)),
			"thx": E.prep(E.ellP(0.6, 0, 2.4, 2.3, 0, 16)),
			"head": E.prep(E.ellP(3.2, 0.2, 1.8, 1.7, 0, 14)),
			"wing": E.flat(E.ellP(0, -3.6, 1.8, 3.6, 0, 14)),
			"sting": E.flat(E.V([-6.8, -0.8, -9.8, 0.0, -6.8, 0.8])),
			"st1": E.V([-2.4, -2.5, -2.4, 2.6]),
			"st2": E.V([-4.6, -2.3, -4.6, 2.4]),
		})
	var b: Dictionary = E.get_(key)
	var st: String = a.st
	var gt: float = a.gt
	var k: float = a.k
	for i in 3:
		var d: Array = _BEE[i]
		var ph: float = d[2]
		var x: float = d[0] + sin(gt * 2.3 + ph) * 3.0
		var y: float = d[1] + cos(gt * 3.1 + ph) * 2.0
		var tilt := sin(gt * 2.0 + ph) * 0.15
		if st == "windup":
			x = lerpf(x, d[0] * 0.5, E.eout(k)) + sin(gt * 60.0 + i) * 0.6
			y = lerpf(y, -28.0 + (d[1] + 28.0) * 0.5, E.eout(k))
			tilt = 0.25
		elif st == "attack":
			x += 6.0 * sin(k * PI) * (1.0 + i * 0.3)
			tilt = 0.45
		elif st == "hurt":
			x += sin(gt * 50.0 + i) * 1.2
		p.push()
		p.tl(x, y)
		p.rot(tilt)
		p.sc(1.3, 1.3)
		var flap := absf(sin(gt * 46.0 + ph * 3.0))
		var wc := Color(0.86, 0.9, 0.95, 0.55)
		p.push()
		p.tl(-0.5, -1.2)
		p.rot(-0.5)
		p.sc(1.0, 0.35 + 0.65 * flap)
		p.shf(b.wing, wc)
		p.pop()
		p.shf(b.sting, Color("#2a1e1a"))
		p.shp(b.abd, Color("#e0a830"))
		p.line(b.st1, Color("#2a1e1a"), 1.1)
		p.line(b.st2, Color("#2a1e1a"), 1.0)
		p.shp(b.thx, Color("#4a3428"))
		p.shp(b.head, Color("#2e2220"))
		p.circ(3.8, -0.3, 0.6, Color("#e8d070"))
		p.push()
		p.tl(0.8, -1.5)
		p.rot(0.35)
		p.sc(1.0, 0.35 + 0.65 * (1.0 - flap))
		p.shf(b.wing, Color(0.9, 0.94, 1.0, 0.6))
		p.pop()
		p.pop()


# ------------------------------------------------------------------ hollow_shepherd
static func _hollow_shepherd(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("hollow_shepherd")
	var P := H.pose(a, s)
	RigFx.summon_circle(p, a, 0.0, 20.0, s.magic)
	H.draw_back(p, a, s, P)
	var d := E.dk(s.robeC, 0.4)
	p.push()
	p.tl(P.hip.x, 0)
	p.line(s.x.bark1, d, 0.8)
	p.line(s.x.bark2, d, 0.8)
	p.pop()
	H.draw_head(p, a, s, P)
	H.draw_front(p, a, s, P)
	# the flock: two hollow sheep huddled at his feet
	_flock_sheep(p, a, s, -13.0, 0.0, 0.92)
	_flock_sheep(p, a, s, 13.5, 1.3, 1.0)


static func _flock_sheep(p: EnemyPainter, a: Dictionary, s: Dictionary, x: float, ph: float, sc_: float) -> void:
	var bob := sin(float(a.gt) * 3.0 + ph) * 0.4
	if a.st == "windup":
		bob += sin(float(a.gt) * 30.0 + ph) * 0.4
	p.push()
	p.tl(x, -4.6 * sc_ + bob)
	p.sc(sc_, sc_)
	p.ell(-3.0, 4.0, 0.9, 1.4, Color("#302830"))
	p.ell(2.5, 4.0, 0.9, 1.4, Color("#302830"))
	p.shp(s.x.wool, Color("#cfc6aa"))
	p.push()
	p.tl(4.0, -0.5)
	p.shp(s.x.face, Color("#585058"))
	p.glow(1.6, -0.2, 2.2, Color("#a8f070"), 0.7)
	p.circ(1.7, -0.3, 0.45, Color("#c0ff80"))
	p.pop()
	p.pop()


# ------------------------------------------------------------------ druid_of_the_rot
static func _druid(p: EnemyPainter, a: Dictionary) -> void:
	var s := _st("druid_of_the_rot")
	var P := H.pose(a, s)
	RigFx.summon_circle(p, a, 0.0, 42.0, s.magic)
	# roots spreading from the hem
	var rc := Color("#4a3020")
	p.oline(s.x.root1, rc, 2.0)
	p.oline(s.x.root2, rc, 2.0)
	H.draw_back(p, a, s, P)
	var d := E.dk(s.robeC, 0.45)
	p.push()
	p.tl(P.hip.x + P.sway * 0.5, 0)
	p.line(s.x.bark1, d, 1.2)
	p.line(s.x.bark2, d, 1.2)
	p.line(s.x.bark3, d, 1.2)
	p.push()
	p.tl(-18, -20)
	p.shp(s.x.mossB, Color("#5e7a34"))
	p.pop()
	p.push()
	p.tl(16, -12)
	p.shp(s.x.mossC, Color("#6a8a3a"))
	p.pop()
	p.pop()
	# hood with antler-branches, mossy mantle, green bark face
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	p.shp(s.x.branchB, Color("#5a4028"))
	p.shp(s.x.branchF, Color("#6e5032"))
	RigHeads.draw(p, a, s)
	p.pop()
	p.push()
	p.tl(P.shB.x + 4.0, P.shB.y + 3.0)
	p.shp(s.x.mossA, Color("#6a8a3a"))
	p.pop()
	H.draw_front(p, a, s, P)
	RigFx.motes(p, a, -30.0, 30.0, -10.0, 40.0, Color("#b8e070"), 8, 0.9)
