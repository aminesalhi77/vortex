class_name RigQuad
extends RefCounted
## Four-legged rig (wolves, hounds, boars, foxes, sheep, rats, bears...).
## Side view facing +x. Body frame origin = midpoint between the shoulder and
## hip joints at joint height. Shapes are baked once per style.

const E := preload("enemy_painter.gd")

const DEF := {
	"L": 16.0, "H": 9.0, "lw": 1.7, "bw": 7.0, "species": "canine",
	"fl": 1.0, "bl": 1.0, "neck": 4.0, "neckA": -0.55, "headR": 3.6, "snout": 4.6, "jawOpen": 0.0,
	"ears": "point", "tail": "bushy", "tailL": 10.0, "tailA": 2.5,
	"fur": Color("#6a6a72"), "furD": null, "belly": null, "snoutC": null, "nose": Color("#181820"),
	"eye": Color("#e8d070"), "eyeGlow": 0, "claw": Color("#d8d0c0"), "tusk": null, "mane": null,
	"tip": null, "pawC": null, "stance": 1.0,
}


class Pose:
	var body := Vector2.ZERO      # body frame origin (world)
	var pitch := 0.0
	var sh := Vector2.ZERO        # shoulder joint (world)
	var hp := Vector2.ZERO        # hip joint (world)
	var feet: Array = []          # [front near, front far, back near, back far]
	var knees: Array = []
	var head := Vector2.ZERO      # head frame origin (world)
	var hang := 0.0               # head angle
	var jaw := 0.0
	var tail := 0.0
	var neckBase := Vector2.ZERO


static func style(over: Dictionary) -> Dictionary:
	var s: Dictionary = DEF.duplicate(true)
	s.merge(over, true)
	if s.furD == null:
		s.furD = E.dk(s.fur, 0.25)
	if s.belly == null:
		s.belly = E.lt(s.fur, 0.2)
	if s.snoutC == null:
		s.snoutC = s.fur
	if s.pawC == null:
		s.pawC = E.dk(s.fur, 0.35)
	_build(s)
	return s


static func _build(s: Dictionary) -> void:
	var b := {}
	var L: float = s.L
	var bw: float = s.bw
	var H: float = s.H
	var lw: float = s.lw
	var fl: float = H * 0.53 * float(s.fl)
	var bl: float = H * 0.53 * float(s.bl)
	s.fl1 = fl
	s.bl1 = bl
	b.fu = E.flat(E.capP(0, 0, fl, 0, lw * 1.35, lw * 0.95, 6))
	b.fd = E.flat(E.capP(0, 0, fl, 0, lw * 0.95, lw * 0.8, 6))
	b.bu = E.flat(E.capP(0, 0, bl, 0, lw * 1.2, lw * 0.9, 6))
	b.bd = E.flat(E.capP(0, 0, bl, 0, lw * 0.9, lw * 0.75, 6))
	b.paw = E.prep(E.S([-lw * 1.0, 0, lw * 1.6, 0, lw * 1.3, -lw * 1.2, -lw * 0.6, -lw * 1.3], 1))
	var r: float = s.headR
	var sn: float = s.snout
	match s.species:
		"boar":
			b.body = E.prep(E.S([L * 0.5 + 3.5, -bw * 0.1, L * 0.5 + 2, -bw * 0.85, L * 0.15, -bw * 1.12, -L * 0.3, -bw * 1.05, -L * 0.5 - 3.5, -bw * 0.55, -L * 0.5 - 3.8, bw * 0.15, -L * 0.45, bw * 0.62, 0, bw * 0.78, L * 0.45, bw * 0.6], 2))
			b.head = E.prep(E.S([-r * 0.8, -r * 0.9, r * 0.4, -r * 1.0, sn * 0.7, -r * 0.45, sn + r * 0.15, -r * 0.1, sn + r * 0.2, r * 0.55, sn * 0.5, r * 0.85, -r * 0.6, r * 0.95, -r * 1.0, r * 0.2], 2))
			b.nose = E.prep(E.ellP(sn + r * 0.18, r * 0.22, r * 0.22, r * 0.42, 0, 14))
			b.jaw = E.flat(E.S([r * 0.1, r * 0.6, sn * 0.85, r * 0.6, sn * 0.75, r * 1.0, r * 0.1, r * 1.0], 1))
			b.tusk = E.prep(E.S([sn * 0.6, r * 0.62, sn * 0.86, r * 0.56, sn + r * 0.08, -r * 0.12, sn * 0.92, -r * 0.5, sn * 0.8, -r * 0.08, sn * 0.62, r * 0.36], 1))
			b.ear = E.prep(E.S([-r * 0.6, -r * 0.6, -r * 0.15, -r * 0.85, -r * 0.9, -r * 1.6], 1))
		"sheep":
			b.body = E.prep(E.scallopP(-0.5, -bw * 0.15, L * 0.5 + 4.0, bw * 0.95, 9, 0.12, 0.3))
			b.head = E.prep(E.S([-r * 0.7, -r * 0.9, r * 0.5, -r * 1.0, r * 1.2, -r * 0.2, sn, r * 0.35, sn - r * 0.2, r * 0.95, r * 0.2, r * 1.1, -r * 0.8, r * 0.6], 2))
			b.nose = E.flat(E.ellP(sn - r * 0.25, r * 0.45, r * 0.25, r * 0.18, 0, 10))
			b.jaw = E.flat(E.S([r * 0.4, r * 0.7, sn - r * 0.2, r * 0.8, sn - r * 0.4, r * 1.05, r * 0.3, r * 1.1], 1))
			b.ear = E.prep(E.S([-r * 0.3, -r * 0.4, -r * 1.6, -r * 0.1, -r * 1.4, r * 0.4, -r * 0.4, r * 0.1], 1))
		"rat":
			b.body = E.prep(E.S([L * 0.5 + 2.5, -bw * 0.2, L * 0.4, -bw * 0.85, -L * 0.1, -bw * 1.05, -L * 0.5 - 2.5, -bw * 0.75, -L * 0.5 - 3.5, bw * 0.1, -L * 0.3, bw * 0.6, L * 0.3, bw * 0.55], 2))
			b.head = E.prep(E.S([-r * 0.9, -r * 0.6, r * 0.2, -r * 1.0, sn * 0.6, -r * 0.4, sn + r * 0.3, r * 0.25, sn * 0.5, r * 0.75, -r * 0.6, r * 0.8], 2))
			b.nose = E.flat(E.ellP(sn + r * 0.2, r * 0.18, r * 0.3, r * 0.25, 0, 10))
			b.jaw = E.flat(E.S([r * 0.2, r * 0.5, sn * 0.8, r * 0.5, sn * 0.6, r * 0.85, r * 0.1, r * 0.85], 1))
			b.ear = E.prep(E.ellP(-r * 0.3, -r * 1.0, r * 0.75, r * 0.7, 0, 16))
		"bear":
			b.body = E.prep(E.S([L * 0.5 + 3.0, 0, L * 0.5 + 2.5, -bw * 0.9, L * 0.1, -bw * 1.15, -L * 0.35, -bw * 1.0, -L * 0.5 - 3.0, -bw * 0.45, -L * 0.5 - 2.5, bw * 0.45, -L * 0.1, bw * 0.75, L * 0.4, bw * 0.7], 2))
			b.head = E.prep(E.S([-r * 0.9, -r * 0.7, r * 0.3, -r * 1.05, r * 1.0, -r * 0.5, sn, -r * 0.1, sn + r * 0.1, r * 0.4, sn * 0.6, r * 0.75, -r * 0.7, r * 0.9], 2))
			b.nose = E.flat(E.ellP(sn, r * 0.05, r * 0.3, r * 0.25, 0, 10))
			b.jaw = E.flat(E.S([r * 0.3, r * 0.5, sn - 0.5, r * 0.55, sn - 1.0, r * 0.95, r * 0.2, r * 0.95], 1))
			b.ear = E.prep(E.ellP(-r * 0.4, -r * 0.95, r * 0.42, r * 0.4, 0, 12))
		"crawler":
			# gaunt human on all fours: ribcage torso, bald head hung low
			b.body = E.prep(E.S([L * 0.5 + 2.5, -bw * 0.3, L * 0.45, -bw * 0.95, 0, -bw * 0.85, -L * 0.5, -bw * 0.8, -L * 0.5 - 2.5, -bw * 0.1, -L * 0.45, bw * 0.45, 0, bw * 0.25, L * 0.45, bw * 0.5], 2))
			b.head = E.prep(E.S([-r * 0.9, -r * 0.4, -r * 0.4, -r * 1.0, r * 0.5, -r * 0.95, r * 1.05, -r * 0.2, r * 1.0, r * 0.55, r * 0.5, r * 1.05, -r * 0.4, r * 0.9], 2))
			b.nose = E.flat(E.ellP(r * 0.55, -r * 0.1, r * 0.28, r * 0.32, 0, 10))
			b.jaw = E.flat(E.S([r * 0.0, r * 0.6, r * 0.9, r * 0.5, r * 0.8, r * 1.1, r * 0.0, r * 1.05], 1))
			b.ear = E.flat(E.ellP(-r * 0.3, 0, r * 0.2, r * 0.3, 0, 10))
		_:
			# canine: deep chest, tucked belly, long muzzle
			b.body = E.prep(E.S([L * 0.5 + 3.0, -bw * 0.25, L * 0.5 + 1.0, -bw * 0.9, 0, -bw * 0.72, -L * 0.5 - 1.0, -bw * 0.82, -L * 0.5 - 3.5, -bw * 0.25, -L * 0.5 - 1.5, bw * 0.48, -L * 0.1, bw * 0.12, L * 0.5 + 1.0, bw * 0.58], 2))
			b.head = E.prep(E.S([-r * 0.9, -r * 0.55, -r * 0.2, -r * 1.05, r * 0.7, -r * 0.8, sn * 0.65, -r * 0.35, sn + r * 0.15, -r * 0.15, sn + r * 0.25, r * 0.2, sn * 0.6, r * 0.4, r * 0.3, r * 0.75, -r * 0.8, r * 0.6], 2))
			b.nose = E.flat(E.ellP(sn + r * 0.12, -r * 0.05, r * 0.3, r * 0.24, 0, 10))
			b.jaw = E.flat(E.S([r * 0.2, r * 0.35, sn * 0.9, r * 0.25, sn * 0.75, r * 0.65, r * 0.1, r * 0.8], 1))
			if s.ears == "big":
				b.ear = E.prep(E.S([-r * 0.55, -r * 0.6, r * 0.25, -r * 0.85, -r * 0.35, -r * 2.5], 1))
			else:
				b.ear = E.prep(E.S([-r * 0.55, -r * 0.6, r * 0.15, -r * 0.8, -r * 0.4, -r * 2.0], 1))
	b.neck = E.flat(E.capP(0, 0, s.neck, 0, bw * 0.42, r * 0.8, 6))
	var tl: float = s.tailL
	match s.tail:
		"bushy":
			b.tail = E.prep(E.S([0, -1.2, tl * 0.35, -2.4, tl * 0.75, -2.2, tl * 1.05, -0.4, tl * 0.85, 1.8, tl * 0.4, 1.8, 0, 1.2], 2))
			b.tailTip = E.prep(E.S([tl * 0.72, -2.15, tl * 1.05, -0.4, tl * 0.85, 1.8, tl * 0.68, 1.6], 2))
		"fox":
			b.tail = E.prep(E.S([0, -1.5, tl * 0.4, -3.8, tl * 0.85, -3.4, tl * 1.1, -0.4, tl * 0.9, 2.8, tl * 0.45, 2.6, 0, 1.5], 2))
			b.tailTip = E.prep(E.S([tl * 0.75, -3.5, tl * 1.1, -0.4, tl * 0.9, 2.8, tl * 0.72, 2.4], 2))
		"stub":
			b.tail = E.prep(E.ellP(tl * 0.5, 0, tl * 0.6, 1.4, 0, 12))
	s._b = b


# ------------------------------------------------------------------ pose
static func pose(a: Dictionary, s: Dictionary) -> Pose:
	var P := Pose.new()
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var mv: float = a.mv if st == "move" else 0.0
	var ph: float = a.ph
	var L: float = s.L
	var H: float = s.H
	var breath := sin(gt * 2.4 + float(a.sd)) * (1.0 if st == "idle" else 0.3)
	var bob := -0.9 * absf(sin(ph)) * mv + breath * 0.25
	var pitch := 0.05 * sin(ph) * mv
	var lower := 0.0
	var bx := 0.0
	var headA := float(s.neckA)
	var stride := L * 0.3 * mv
	var lift := H * 0.35 * mv
	var fx := L * 0.5 + 0.5
	var bxr := -L * 0.5 - 0.5
	var phs := [ph, ph + 0.7, ph + PI, ph + PI + 0.7]
	var rest := [fx, fx + 1.2, bxr, bxr + 1.2]
	var feet := []
	for i in 4:
		var q: float = phs[i]
		feet.append(Vector2(float(rest[i]) - stride * cos(q), -lift * maxf(0.0, sin(q))))
	P.jaw = 0.0
	match st:
		"windup":
			var e := E.eout(k)
			lower = 2.2 * e
			pitch = 0.1 * e
			bx = -1.5 * e
			headA += 0.35 * e
			# front paw scrape
			feet[0] = Vector2(fx + sin(gt * 22.0) * 1.5 * e, -absf(sin(gt * 22.0)) * 1.2 * e)
			P.jaw = 0.25 * e
		"attack":
			var e := E.eout(k * 2.0)
			pitch = -0.04
			bob = -1.5 * sin(k * PI)
			headA += 0.15
			feet[0] = Vector2(fx + 5.0 * e, -H * 0.3 * e)
			feet[1] = Vector2(fx + 3.5 * e, -H * 0.2 * e)
			feet[2] = Vector2(bxr - 5.0 * e, -H * 0.25 * e)
			feet[3] = Vector2(bxr - 3.5 * e, -H * 0.15 * e)
			P.jaw = 0.5
		"recover":
			var e := 1.0 - E.eio(k)
			pitch = -0.14 * e
			lower = 1.0 * e
			feet[0] = Vector2(fx + 4.0 * e, 0)
			feet[1] = Vector2(fx + 3.0 * e, 0)
		"hurt":
			var e := 1.0 - E.eout(k)
			pitch = -0.12 * e
			headA -= 0.4 * e
			P.jaw = 0.4 * e
		"die":
			var e := E.eout(k * 1.6)
			lower = H * 0.45 * e
			headA += 0.6 * e
			for i in 4:
				feet[i] = Vector2(float(rest[i]) + (1.5 if i < 2 else -1.5) * e * 2.0, 0)
	P.pitch = pitch
	P.body = Vector2(bx, -H * float(s.stance) + bob + lower)
	var c := cos(pitch)
	var sn := sin(pitch)
	P.sh = P.body + Vector2(L * 0.5 * c, L * 0.5 * sn)
	P.hp = P.body + Vector2(-L * 0.5 * c, -L * 0.5 * sn)
	P.feet = feet
	var fl1: float = s.fl1
	var bl1: float = s.bl1
	P.knees = [
		E.ik(P.sh, feet[0] + Vector2(0, -float(s.lw)), fl1, fl1, 1.0),
		E.ik(P.sh + Vector2(0.6, 0), feet[1] + Vector2(0, -float(s.lw)), fl1, fl1, 1.0),
		E.ik(P.hp, feet[2] + Vector2(0, -float(s.lw)), bl1, bl1, -1.0),
		E.ik(P.hp + Vector2(0.6, 0), feet[3] + Vector2(0, -float(s.lw)), bl1, bl1, -1.0),
	]
	var bw: float = s.bw
	P.neckBase = P.sh + Vector2(1.0 * c - (-bw * 0.45) * sn, 1.0 * sn + (-bw * 0.45) * c)
	var nl: float = s.neck
	var ha := headA + pitch + sin(gt * 2.0 + float(a.sd)) * 0.04 + sin(ph * 2.0) * 0.05 * mv
	P.hang = ha * 0.35
	P.head = P.neckBase + Vector2(cos(ha), sin(ha)) * nl
	var tw := sin(gt * 3.0 + float(a.sd)) * 0.15 + sin(ph) * 0.25 * mv
	if st == "attack":
		tw = -0.3
	P.tail = float(s.tailA) + tw + pitch
	return P


# ------------------------------------------------------------------ draw
static func draw(p: EnemyPainter, a: Dictionary, s: Dictionary) -> Pose:
	var P := pose(a, s)
	draw_back(p, a, s, P)
	draw_body(p, a, s, P)
	draw_front(p, a, s, P)
	return P


static func draw_back(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	var b: Dictionary = s._b
	var far := E.dk(s.fur, 0.3)
	_leg(p, s, P.hp + Vector2(0.6, 0), P.knees[3], P.feet[3], b.bu, b.bd, far, s.bl1)
	_leg(p, s, P.sh + Vector2(0.6, 0), P.knees[1], P.feet[1], b.fu, b.fd, far, s.fl1)
	_tail(p, a, s, P)


static func draw_body(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	var b: Dictionary = s._b
	p.push()
	p.tl(P.body.x, P.body.y)
	p.rot(P.pitch)
	var g := p.grp(s, "body")
	if g != 0:
		p.shp(b.body, s.fur)
		p.grp_end(g)
	p.pop()


static func draw_front(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	var b: Dictionary = s._b
	_leg(p, s, P.hp, P.knees[2], P.feet[2], b.bu, b.bd, s.fur, s.bl1)
	_leg(p, s, P.sh, P.knees[0], P.feet[0], b.fu, b.fd, s.fur, s.fl1)
	draw_head(p, a, s, P)


static func _leg(p: EnemyPainter, s: Dictionary, top: Vector2, knee: Vector2, foot: Vector2, up: Dictionary, dn: Dictionary, col: Color, _l: float) -> void:
	p.push()
	p.tl(top.x, top.y)
	p.rot((knee - top).angle())
	p.shf(up, col)
	p.pop()
	var ft := foot + Vector2(0, -float(s.lw))
	p.push()
	p.tl(knee.x, knee.y)
	p.rot((ft - knee).angle())
	p.shf(dn, col)
	p.pop()
	p.push()
	p.tl(foot.x, foot.y)
	p.shp(s._b.paw, s.pawC if col == s.fur else E.dk(s.pawC, 0.25))
	p.pop()


static func _tail(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	var b: Dictionary = s._b
	var c := cos(P.pitch)
	var sn := sin(P.pitch)
	var L: float = s.L
	var bw: float = s.bw
	var base := P.body + Vector2((-L * 0.5 - 2.5) * c - (-bw * 0.5) * sn, (-L * 0.5 - 2.5) * sn + (-bw * 0.5) * c)
	match s.tail:
		"bushy", "fox", "stub":
			p.push()
			p.tl(base.x, base.y)
			p.rot(P.tail)
			p.shp(b.tail, s.fur)
			if b.has("tailTip") and s.tip != null:
				p.shp(b.tailTip, s.tip, false)
			p.pop()
		"thin":
			var tl: float = s.tailL
			var pts := PackedVector2Array()
			for i in 8:
				var t := i / 7.0
				var ang: float = P.tail + sin(float(a.gt) * 3.0 + t * 3.0) * 0.25 * t
				pts.append(base + Vector2(cos(ang) * tl * t, sin(ang) * tl * t + t * t * 3.0))
			p.oline(pts, s.tipC if s.has("tipC") else E.lt(s.fur, 0.25), 1.0)


static func draw_head(p: EnemyPainter, a: Dictionary, s: Dictionary, P: Pose) -> void:
	var b: Dictionary = s._b
	var r: float = s.headR
	var sn: float = s.snout
	# neck
	p.push()
	p.tl(P.neckBase.x, P.neckBase.y)
	p.rot((P.head - P.neckBase).angle())
	p.shf(b.neck, s.fur, false)
	p.pop()
	p.push()
	p.tl(P.head.x, P.head.y)
	p.rot(P.hang)
	if s.species != "sheep":
		p.shp(b.ear, E.dk(s.fur, 0.2))
	# jaw opens downward
	p.push()
	p.tl(r * 0.1, r * 0.4)
	p.rot(P.jaw)
	p.tl(-r * 0.1, -r * 0.4)
	p.shf(b.jaw, E.dk(s.snoutC, 0.2))
	p.pop()
	var ex := r * 0.55
	var ey := -r * 0.35
	if s.species == "boar":
		ex = r * 0.7
		ey = -r * 0.3
	var g := p.grp(s, "head")
	if g != 0:
		p.shp(b.head, s.snoutC if s.species == "sheep" else s.fur)
		if s.species == "boar":
			p.shp(b.nose, s.nose)
		else:
			p.shf(b.nose, s.nose, false)
		if s.tusk != null:
			p.shp(b.tusk, s.tusk)
		if s.species == "sheep":
			p.shp(b.ear, E.dk(s.fur, 0.1))
		if int(s.eyeGlow) != 1:
			p.circ(ex, ey, r * 0.2, s.eye)
			p.circ(ex + r * 0.05, ey, r * 0.1, Color(0.06, 0.05, 0.08))
		p.grp_end(g)
	if P.jaw > 0.15:
		# teeth glint at the open mouth
		p.seg(sn * 0.45, r * 0.42, sn * 0.85, r * 0.38, Color(0.94, 0.92, 0.86), 0.5)
	if int(s.eyeGlow) == 1:
		p.glow(ex, ey, r * 0.9, s.eye, 0.7)
		p.circ(ex, ey, r * 0.22, s.eye)
	p.pop()


## speed streaks behind a dashing body (local feet frame)
static func streaks(p: EnemyPainter, a: Dictionary, x: float, y0: float, y1: float, col: Color) -> void:
	if a.st != "attack":
		return
	var k: float = a.k
	for i in 4:
		var y := lerpf(y0, y1, (i + 0.5) / 4.0)
		var len := (8.0 + E.hr(i * 2.1) * 8.0) * (1.0 - k)
		var xx := x - E.hr(i * 5.3) * 4.0
		p.seg(xx, y, xx - len, y, E.al(col, 0.6 * (1.0 - k)), 0.8)
