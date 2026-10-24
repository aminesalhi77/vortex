class_name RigHumanoid
extends RefCounted
## Biped / robed / bulky humanoid rig. A style Dictionary describes one enemy
## (proportions, palette, head, weapons, attack style); style() bakes all its
## shapes once. pose() turns the animation input into joint positions and
## draw() paints it. Biome art files call the draw_* steps directly when they
## need to slot extra details between layers.
##
## Animation input `a` (Dictionary): st (state), t (s in state), k (0..1),
## gt (global time), ph (walk phase), mv (0..1), sd (seed), vy, air.

const E := preload("enemy_painter.gd")

const DEF := {
	"leg": 14.0, "torso": 12.0, "headR": 5.0, "tw": 11.0, "ww": 9.0, "lw": 2.4, "aw": 2.0,
	"ua": 6.5, "fa": 6.5, "st": 3.2, "hunch": 0.04, "crouch": 0.0, "neck": 0.5, "headX": 0.6,
	"footL": 3.2, "handR": 1.6, "torsoShape": "trap", "robe": 0, "rw": 18.0, "tatter": 0.0,
	"robeC": null, "skin": Color("#c08868"), "top": Color("#5a4a40"), "top2": null,
	"pants": Color("#3a3038"), "boot": Color("#2a2028"), "glove": null, "belt": null,
	"buckle": Color("#c8a050"), "head": "face", "hair": null, "hairLong": 0.0, "hat": null,
	"hatBand": null, "hatH": 2.6, "hood": null, "hoodPeak": 0.6, "faceC": Color("#0c0a14"),
	"eye": Color("#181828"), "eyeGlow": 0, "beard": null, "beardL": 2.2, "mask": null,
	"horns": null, "plume": null, "atk": "swing", "pose": null, "wF": "", "wB": "", "grip2": 0.0,
	"wpnC": Color("#6a4a30"), "wpnM": Color("#9098a0"), "bladeC": null, "magic": Color("#80c0ff"),
	"wLen": 1.0, "swooshC": Color("#f4f0e8"), "cape": null, "capeL": 0.8, "castAt": "hand",
	"bookC": Color("#8a6a4a"), "rockC": Color("#8a8478"), "boneC": Color("#e0d4b8"),
	"shieldC": null, "legs": 1, "armF": 1, "armB": 1, "fx": "",
}

# pose vectors: [hFx,hFy, hBx,hBy, wF,wB, lean, crouch] (hands relative to the shoulder, in arm-lengths)
const ATK := {
	"swing": {"rest": [0.55, 0.45, -0.15, 0.95, -1.3, 1.6, 0.04, 0.1], "wind": [-0.35, -0.9, 0.3, 0.6, -2.7, 1.6, -0.14, 0.3], "atk": [0.9, 0.3, -0.45, 0.75, 0.45, 1.6, 0.22, 0.25]},
	"heavy": {"rest": [0.65, 0.55, 0.45, 0.7, 0.55, 0.55, 0.06, 0.15], "wind": [-0.15, -0.95, -0.05, -0.8, -2.45, -2.45, -0.15, 0.3], "atk": [0.95, 0.25, 0.8, 0.35, 0.35, 0.35, 0.25, 0.3]},
	"thrust": {"rest": [0.45, 0.6, -0.1, 0.95, -1.5, 1.6, 0.03, 0.1], "wind": [-0.25, 0.45, -0.4, 0.6, -0.08, 1.6, -0.1, 0.25], "atk": [1.0, 0.12, -0.35, 0.7, 0.0, 1.6, 0.25, 0.2]},
	"throw": {"rest": [0.15, -0.45, -0.1, 0.95, -1.2, 1.6, 0.0, 0.1], "wind": [-0.55, -0.75, 0.45, 0.4, -2.4, 1.6, -0.15, 0.25], "atk": [0.95, 0.15, -0.4, 0.7, 0.2, 1.6, 0.25, 0.2]},
	"bow": {"rest": [0.45, 0.7, -0.05, 0.95, -1.15, 1.6, 0.02, 0.1], "wind": [1.0, -0.05, 0.1, 0.02, 0.0, 0.0, 0.0, 0.15], "atk": [1.0, -0.05, -0.25, 0.05, 0.0, 0.0, -0.04, 0.15]},
	"xbow": {"rest": [0.75, 0.45, 0.35, 0.55, 0.12, 0.0, 0.03, 0.1], "wind": [0.95, 0.05, 0.45, 0.12, 0.0, 0.0, 0.05, 0.18], "atk": [0.75, 0.05, 0.3, 0.12, -0.32, 0.0, -0.08, 0.18]},
	"cast": {"rest": [0.35, 0.8, -0.05, 0.75, 0.0, -1.57, 0.02, 0.05], "wind": [0.95, -0.2, 0.05, 0.6, 0.0, -1.45, 0.06, 0.1], "atk": [1.0, -0.05, 0.05, 0.6, 0.0, -1.45, 0.12, 0.1]},
	"staff": {"rest": [0.4, 0.62, -0.1, 0.9, -1.5, 1.6, 0.02, 0.05], "wind": [0.62, 0.3, 0.3, 0.55, -1.2, 1.6, 0.05, 0.1], "atk": [0.8, 0.22, 0.4, 0.5, -0.9, 1.6, 0.14, 0.1]},
	"channel": {"rest": [0.35, 0.8, -0.05, 0.75, -1.5, -1.57, 0.02, 0.05], "wind": [0.45, -0.9, -0.35, -0.9, -1.57, -1.57, -0.06, 0.05], "atk": [0.95, -0.35, 0.6, -0.2, -1.2, -1.2, 0.1, 0.05]},
	"lunge": {"rest": [0.6, 0.35, -0.55, 0.55, 0.1, 2.4, 0.25, 0.45], "wind": [-0.2, 0.35, -0.85, 0.15, -0.4, 2.9, 0.4, 0.8], "atk": [1.0, 0.0, 0.55, 0.25, 0.0, 0.2, 0.5, 0.55]},
	"punch": {"rest": [0.3, 0.9, -0.15, 0.95, 1.57, 1.57, 0.03, 0.1], "wind": [-0.55, 0.35, 0.3, 0.65, 1.57, 1.57, -0.12, 0.3], "atk": [1.0, 0.0, -0.45, 0.65, 0.0, 1.57, 0.25, 0.2]},
	"slam": {"rest": [0.35, 0.95, -0.25, 0.95, 1.2, 1.57, 0.15, 0.2], "wind": [-0.1, -0.95, -0.35, -0.9, -1.9, -1.57, -0.15, 0.1], "atk": [0.9, 0.55, 0.65, 0.6, 0.7, 0.6, 0.35, 0.45]},
	"slam1": {"rest": [0.55, 0.65, -0.2, 0.95, 0.6, 1.57, 0.12, 0.2], "wind": [-0.3, -0.92, 0.2, 0.7, -2.6, 1.57, -0.15, 0.2], "atk": [0.95, 0.45, -0.4, 0.8, 0.7, 1.57, 0.32, 0.45]},
}


class Pose:
	var v: Array = []
	var lean := 0.0
	var cr := 0.0
	var breath := 0.0
	var hip := Vector2.ZERO
	var hipF := Vector2.ZERO
	var hipB := Vector2.ZERO
	var footF := Vector2.ZERO
	var footB := Vector2.ZERO
	var kneeF := Vector2.ZERO
	var kneeB := Vector2.ZERO
	var T := 12.0
	var top := Vector2.ZERO
	var shF := Vector2.ZERO
	var shB := Vector2.ZERO
	var head := Vector2.ZERO
	var hrot := 0.0
	var AL := 13.0
	var handF := Vector2.ZERO
	var handB := Vector2.ZERO
	var elbF := Vector2.ZERO
	var elbB := Vector2.ZERO
	var wF := 0.0
	var wB := 0.0
	var sway := 0.0


# ================================================================== style
static func style(over: Dictionary) -> Dictionary:
	var s: Dictionary = DEF.duplicate(true)
	s.merge(over, true)
	if s.top2 == null:
		s.top2 = s.top
	if s.glove == null:
		s.glove = s.skin
	if s.robeC == null:
		s.robeC = s.top
	if s.bladeC == null:
		s.bladeC = s.wpnM
	if s.shieldC == null:
		s.shieldC = s.wpnM
	_build(s)
	return s


static func _build(s: Dictionary) -> void:
	var b := {}
	var lw: float = s.lw
	var leg: float = s.leg
	var l: float = (leg - lw * 0.6) * 0.5
	s.l1 = l
	s.l2 = l
	b.thigh = E.flat(E.capP(0, 0, l, 0, lw * 1.08, lw * 0.92, 6))
	b.shin = E.flat(E.capP(0, 0, l, 0, lw * 0.92, lw * 0.8, 6))
	var aw: float = s.aw
	b.uarm = E.flat(E.capP(0, 0, s.ua, 0, aw * 1.1, aw * 0.95, 6))
	b.farm = E.flat(E.capP(0, 0, s.fa, 0, aw * 0.95, aw * 0.8, 6))
	var fl: float = s.footL
	b.boot = E.prep(E.S([-fl * 0.45, 0, fl * 0.85, 0, fl * 0.75, -lw * 1.2, -fl * 0.35, -lw * 1.75], 1))
	b.torso = E.prepb(_torso_pts(s))
	if int(s.robe) > 0:
		b.robe = E.prep(_robe_pts(s), 0.14, 0.52)
		b.fold1 = E.SO([1.0, -leg * 0.9, 1.6, -leg * 0.5, 2.6, -2.0], 1)
		b.fold2 = E.SO([-2.5, -leg * 0.85, -3.4, -leg * 0.45, -5.0, -2.5], 1)
	if s.cape != null:
		b.cape = E.prep(_cape_pts(s), 0.1, 0.5)
	if s.belt != null:
		var ww: float = s.ww
		b.belt = E.flat(E.V([-ww * 0.52, -0.5, ww * 0.52, -0.5, ww * 0.54, -2.6, -ww * 0.54, -2.6]))
		b.buckle = E.flat(E.rrP(ww * 0.12, -3.0, 2.4, 2.9, 0.6))
	s._b = b
	s._h = RigHeads.build(s)


static func _torso_pts(s: Dictionary) -> PackedVector2Array:
	var T: float = s.torso
	var tw: float = s.tw
	var ww: float = s.ww
	match s.torsoShape:
		"barrel":
			return E.S([-ww * 0.5, 0.5, ww * 0.5 + 0.5, 0.5, tw * 0.56, -T * 0.55, tw * 0.5, -T + 1, tw * 0.2, -T - 0.8, -tw * 0.3, -T - 0.6, -tw * 0.5, -T + 1.5, -tw * 0.55, -T * 0.5], 2)
		"hunch":
			return E.S([-ww * 0.5, 0.5, ww * 0.5, 0.5, tw * 0.55, -T * 0.5, tw * 0.45, -T + 0.5, tw * 0.1, -T - 1, -tw * 0.45, -T - 2.5, -tw * 0.62, -T * 0.6], 2)
		_:
			return E.S([-ww * 0.5, 0.5, ww * 0.5, 0.5, tw * 0.5 + 0.5, -T + 2.5, tw * 0.42, -T, -tw * 0.42, -T, -tw * 0.5, -T + 2.5], 1)


## robe = 1: skirt from the hips; robe = 2: full cloak from the shoulders.
## Local frame: origin on the ground under the hips.
static func _robe_pts(s: Dictionary) -> PackedVector2Array:
	var leg: float = s.leg
	var full := int(s.robe) == 2
	var top: float = -(leg + 1.5) if not full else -(leg + float(s.torso) - 1.0)
	var w1: float = float(s.ww) * 0.55 if not full else float(s.tw) * 0.5
	var w2: float = float(s.rw) * 0.5
	var tat: float = s.tatter
	var a := [-w1, top]
	if full:
		a.append_array([-w1 * 0.4, top - 1.2, w1 * 0.5, top - 1.2, w1 * 1.05, top])
	else:
		a.append_array([w1 * 1.05, top])
	a.append_array([w2 * 0.8, top * 0.45, w2, -0.6])
	var nT := 7
	for i in range(1, nT):
		var t := float(i) / nT
		var dip := 0.0
		if tat > 0.0:
			dip = 0.0 if i % 2 == 1 else -tat
		a.append_array([lerpf(w2, -w2, t), -0.4 + dip])
	a.append_array([-w2, -0.6, -w2 * 0.8, top * 0.45])
	return E.S(a, 1 if tat > 0.0 else 2)


## cape hanging from the back shoulder (local origin = back shoulder)
static func _cape_pts(s: Dictionary) -> PackedVector2Array:
	var len: float = (float(s.torso) + float(s.leg)) * float(s.capeL)
	return E.S([3, -1, -1, 0, -3, len * 0.55, -4, len, -1, len - 1.2, 2, len + 0.4, 4, len * 0.6], 2)


# ================================================================== pose
static func _posevec(a: Dictionary, s: Dictionary) -> Array:
	var T: Dictionary = ATK[s.atk]
	if s.pose != null:
		T = s.pose
	var st: String = a.st
	var k: float = a.k
	var rest: Array = T.rest
	match st:
		"windup":
			return _mix(rest, T.wind, E.eout(k))
		"attack":
			return _mix(T.wind, T.atk, E.eout(k * 1.7))
		"recover":
			return _mix(T.atk, rest, E.eio(k))
		"hurt":
			var v := rest.duplicate()
			var e := 1.0 - E.eout(k)
			v[0] -= 0.25 * e
			v[1] -= 0.35 * e
			v[2] -= 0.3 * e
			v[3] -= 0.4 * e
			v[6] -= 0.32 * e
			v[7] += 0.15 * e
			return v
		"die":
			var v := rest.duplicate()
			var e := E.eout(k * 2.0)
			v[0] -= 0.2
			v[1] -= 0.3 * (1.0 - e)
			v[6] -= 0.3
			v[7] = lerpf(v[7], 0.9, e)
			return v
	return rest


static func _mix(x: Array, y: Array, t: float) -> Array:
	var out := []
	out.resize(x.size())
	for i in x.size():
		out[i] = lerpf(x[i], y[i], t)
	return out


static func pose(a: Dictionary, s: Dictionary) -> Pose:
	var P := Pose.new()
	var v := _posevec(a, s)
	P.v = v
	var st: String = a.st
	var mv: float = a.mv if st == "move" else 0.0
	var ph: float = a.ph
	var gt: float = a.gt
	var sd: float = a.sd
	var breath := sin(gt * 2.6 + sd) * (1.0 if st == "idle" else 0.4)
	var cr := clampf(float(s.crouch) + v[7], 0.0, 1.0)
	var lean: float = float(s.hunch) + v[6] + mv * 0.08
	P.lean = lean
	P.cr = cr
	P.breath = breath
	var leg: float = s.leg
	var lw: float = s.lw
	# legs
	var S_ := leg * 0.32 * mv
	var L_ := leg * 0.2 * mv
	var bob := -0.9 * mv * absf(sin(ph)) + breath * 0.25
	P.hip = Vector2(lean * 2.0, -leg * (1.0 - 0.2 * cr) + bob)
	var spread: float = float(s.st) * (1.0 + cr * 0.5)
	P.footF = Vector2(spread * 0.85 - S_ * cos(ph), -L_ * maxf(0.0, sin(ph)))
	P.footB = Vector2(-spread * 0.85 + S_ * cos(ph), -L_ * maxf(0.0, -sin(ph)))
	var ww: float = s.ww
	P.hipF = P.hip + Vector2(ww * 0.18, 0)
	P.hipB = P.hip - Vector2(ww * 0.18, 0)
	var l1: float = s.l1
	P.kneeF = E.ik(P.hipF, P.footF + Vector2(0, -lw * 0.6), l1, l1, 1.0)
	P.kneeB = E.ik(P.hipB, P.footB + Vector2(0, -lw * 0.6), l1, l1, 1.0)
	# torso frame
	var c := cos(lean)
	var sn := sin(lean)
	var T: float = float(s.torso) * (1.0 + breath * 0.012)
	P.T = T
	P.top = P.hip + Vector2(sn * T, -c * T)
	var shY := -T + 2.0
	var tw: float = s.tw
	var sFx := tw * 0.36
	var sBx := -tw * 0.3
	P.shF = P.hip + Vector2(sFx * c - shY * sn, sFx * sn + shY * c)
	P.shB = P.hip + Vector2(sBx * c - shY * sn, sBx * sn + shY * c)
	# head
	var hd: float = T + float(s.neck) + float(s.headR) * 0.85
	var hx: float = s.headX
	P.head = P.hip + Vector2(sn * hd + hx * c, -c * hd + hx * sn)
	P.hrot = lean * 0.5 + (-0.2 * (1.0 - float(a.k)) if st == "hurt" else 0.0)
	# arms
	var AL: float = float(s.ua) + float(s.fa)
	P.AL = AL
	var swing := 0.22 * mv * cos(ph)
	var idle := sin(gt * 2.6 + sd) * 0.03
	var tF := P.shF + Vector2(v[0] - swing, v[1] + idle) * AL
	var tB := P.shB + Vector2(v[2] + swing, v[3] - idle) * AL
	var hF := E.reach(P.shF, tF, AL * 0.98)
	var hB := E.reach(P.shB, tB, AL * 0.98)
	P.wF = v[4]
	P.wB = v[5]
	var g2: float = s.grip2
	if g2 > 0.0:
		hB = E.reach(P.shB, hF - Vector2(cos(P.wF), sin(P.wF)) * g2, AL * 0.98)
	P.handF = hF
	P.handB = hB
	P.elbF = E.ik(P.shF, hF, s.ua, s.fa, -1.0)
	P.elbB = E.ik(P.shB, hB, s.ua, s.fa, -1.0)
	P.sway = sin(ph) * 1.4 * mv + sin(gt * 1.7 + sd) * 0.35 + (-1.2 * (1.0 - float(a.k)) if st == "hurt" else 0.0)
	return P


# ================================================================== draw
static func draw(p: EnemyPainter, a: Dictionary, s: Dictionary) -> Pose:
	var P := pose(a, s)
	draw_back(p, a, s, P)
	draw_torso(p, a, s, P)
	draw_head(p, a, s, P)
	draw_front(p, a, s, P)
	return P


## cape, back arm + weapon, legs, robe
static func draw_back(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	var b: Dictionary = s._b
	if s.cape != null:
		var mv: float = a.mv if a.st == "move" else 0.0
		var flow := mv * 2.5 + sin(float(a.gt) * 2.0 + float(a.sd)) * 0.5 + (2.0 if a.st == "attack" else 0.0)
		p.push()
		p.tl(P.shB.x - 0.5, P.shB.y - 1.0)
		p.skew(-flow * 0.07)
		p.shp(b.cape, s.cape)
		p.pop()
	if int(s.armB) == 1:
		if s.wB != "":
			RigWeapons.draw(p, s.wB, P.handB, P.wB, s, a, P, true)
		arm(p, s, P.shB, P.elbB, P.handB, E.dk(s.top2, 0.22), E.dk(s.glove, 0.22))
	if int(s.legs) == 1 and int(s.robe) == 0:
		leg(p, s, P.hipB, P.kneeB, P.footB, E.dk(s.pants, 0.22), E.dk(s.boot, 0.22))
		leg(p, s, P.hipF, P.kneeF, P.footF, s.pants, s.boot)
	if int(s.robe) > 0:
		robe(p, a, s, P)


static func draw_torso(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	if int(s.robe) == 2:
		return
	var b: Dictionary = s._b
	p.push()
	p.tl(P.hip.x, P.hip.y)
	p.rot(P.lean)
	p.sc(1.0, P.T / float(s.torso))
	var g := p.grp(s, "torso")
	if g != 0:
		p.shp(b.torso, s.top)
		if b.has("belt"):
			p.shf(b.belt, s.belt)
			p.shf(b.buckle, s.buckle)
		p.grp_end(g)
	p.pop()


static func draw_head(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hrot)
	RigHeads.draw(p, a, s)
	p.pop()


static func draw_front(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	if int(s.armF) == 1:
		if s.wF != "":
			RigWeapons.draw(p, s.wF, P.handF, P.wF, s, a, P, false)
		arm(p, s, P.shF, P.elbF, P.handF, s.top2, s.glove)
	cast_fx(p, a, s, P)
	swing_trail(p, a, s, P)


static func leg(p: EnemyPainter, s: Dictionary, hip: Vector2, knee: Vector2, foot: Vector2, col: Color, boot: Color) -> void:
	var b: Dictionary = s._b
	p.push()
	p.tl(hip.x, hip.y)
	p.rot((knee - hip).angle())
	p.shf(b.thigh, col)
	p.pop()
	var ft := foot + Vector2(0, -float(s.lw) * 0.6)
	p.push()
	p.tl(knee.x, knee.y)
	p.rot((ft - knee).angle())
	p.shf(b.shin, col)
	p.pop()
	p.push()
	p.tl(foot.x, foot.y)
	p.shp(b.boot, boot)
	p.pop()


static func arm(p: EnemyPainter, s: Dictionary, sh: Vector2, el: Vector2, hand: Vector2, col: Color, glove: Color) -> void:
	var b: Dictionary = s._b
	p.push()
	p.tl(sh.x, sh.y)
	p.rot((el - sh).angle())
	p.shf(b.uarm, col)
	p.pop()
	p.push()
	p.tl(el.x, el.y)
	p.rot((hand - el).angle())
	p.shf(b.farm, col)
	p.pop()
	p.circ(hand.x, hand.y, s.handR, glove, true)


static func robe(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	var b: Dictionary = s._b
	var mv: float = a.mv if a.st == "move" else 0.0
	if mv > 0.0:
		p.ell(P.footF.x + 1.0, -0.9 + P.footF.y * 0.5, 2.2, 1.3, s.boot)
	var leg: float = s.leg
	var H := leg + 1.5
	var hipH := -P.hip.y + 1.5
	p.push()
	p.tl(P.hip.x + P.sway, 0.0)
	p.skew(P.sway / H)
	p.sc(1.0, hipH / H)
	p.shp(b.robe, s.robeC)
	var fd := E.dk(s.robeC, 0.42)
	p.line(b.fold1, fd, 0.8)
	p.line(b.fold2, fd, 0.8)
	p.pop()


## magic: particles spiralling into the cast point while aiming, burst on release
static func cast_fx(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	if s.fx == "":
		return
	var st: String = a.st
	if st != "windup" and st != "attack":
		return
	var at := P.handF
	if s.castAt == "tip":
		var L: float = 21.0 * float(s.wLen)
		at = P.handF + Vector2(cos(P.wF), sin(P.wF)) * L
	elif s.castAt == "front":
		at = P.handF + Vector2(3.0, -1.0)
	elif s.castAt == "back":
		var L: float = 21.0 * float(s.wLen)
		at = P.handB + Vector2(cos(P.wB), sin(P.wB)) * L
	RigFx.cast(p, a, at, s.magic, s.fx)


static func swing_trail(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	if a.st != "attack" or float(a.k) > 0.75:
		return
	var atk: String = s.atk
	if atk != "swing" and atk != "heavy" and atk != "slam1" and atk != "thrust" and atk != "punch":
		return
	var reachL: float = 14.0 * float(s.wLen)
	if atk == "punch":
		reachL = 2.0
	var tip := P.handF + Vector2(cos(P.wF), sin(P.wF)) * reachL
	var d := tip - P.shF
	var ang := d.angle()
	var r := d.length()
	var k: float = a.k
	var col: Color = s.swooshC
	if atk == "thrust":
		p.swoosh(P.shF.x - r * 0.2, P.shF.y, r * 1.1, ang - 0.25, ang + 0.15, 2.0, E.al(col, 0.8 * (1.0 - k)))
	else:
		p.swoosh(P.shF.x, P.shF.y, r + 1.0, ang - 1.75, ang + 0.08, 3.6, E.al(col, 0.95 * (1.0 - k * k)))
