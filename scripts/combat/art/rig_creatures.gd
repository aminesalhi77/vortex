class_name RigCreatures
extends RefCounted
## Non-humanoid rigs: spiders/crawlers, slime blobs, segmented worms, wings.
## Same rules as the other rigs: shapes baked once per style, animated with
## transforms only.

const E := preload("enemy_painter.gd")


# ================================================================== SPIDER
## style keys: cr (thorax r), ra/rb (abdomen radii), H (body height), span (leg reach),
## lw (leg width), legs (pairs per side, 3 or 4), body, abd, leg, eye, mark, fang
static func spider_style(o: Dictionary) -> Dictionary:
	var s := {"cr": 5.0, "ra": 8.0, "rb": 6.5, "H": 9.0, "span": 18.0, "lw": 1.3, "legs": 4, "lift": 1.0,
		"body": Color("#2a2a38"), "abd": Color("#303042"), "leg": Color("#242432"), "eye": Color("#e04040"),
		"mark": null, "fang": Color("#c8c0b0"), "abdA": -0.25, "hairy": 0}
	s.merge(o, true)
	var b := {}
	var cr: float = s.cr
	b.thorax = E.prep(E.ellP(0, 0, cr * 1.15, cr * 0.85, 0, 22))
	b.abd = E.prep(E.ellP(0, 0, float(s.ra), float(s.rb), 0, 26))
	b.fang = E.flat(E.S([0, 0, 1.4, 0.4, 1.0, 2.6, 0.2, 1.4], 1))
	var span: float = s.span
	s.l1 = span * 0.5
	s.l2 = span * 0.58
	b.seg1 = E.flat(E.capP(0, 0, s.l1, 0, float(s.lw) * 1.15, float(s.lw) * 0.9, 5))
	b.seg2 = E.flat(E.capP(0, 0, s.l2, 0, float(s.lw) * 0.9, float(s.lw) * 0.45, 5))
	s._b = b
	return s


static func spider(p: EnemyPainter, a: Dictionary, s: Dictionary) -> Dictionary:
	var b: Dictionary = s._b
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var mv: float = a.mv if st == "move" else 0.0
	var ph: float = a.ph
	var H: float = s.H
	var span: float = s.span
	var cr: float = s.cr
	var bob := -absf(sin(ph * 2.0)) * 0.8 * mv + sin(gt * 3.0 + float(a.sd)) * 0.25
	var rear := 0.0
	var lean := 0.0
	var reachF := 0.0
	var front_up := 0.0
	match st:
		"windup":
			var e := E.eout(k)
			rear = 3.0 * e
			lean = -0.18 * e
			front_up = e
		"attack":
			lean = 0.08
			reachF = 4.0 * E.eout(k * 2.0)
			bob = -1.0
		"recover":
			lean = -0.1 * (1.0 - E.eio(k))
			reachF = 3.0 * (1.0 - E.eio(k))
		"hurt":
			lean = -0.15 * (1.0 - E.eout(k))
		"die":
			bob = H * 0.5 * E.eout(k * 1.5)
	var tc := Vector2(cr * 0.6, -H + bob - rear)
	var n: int = s.legs
	var roots := []
	var feet := []
	var rest_x := [span * 0.95, span * 0.45, -span * 0.25, -span * 0.75]
	var root_x := [cr * 0.9, cr * 0.35, -cr * 0.2, -cr * 0.7]
	if n == 3:
		rest_x = [span * 0.9, span * 0.1, -span * 0.7]
		root_x = [cr * 0.8, 0.0, -cr * 0.6]
	for i in n:
		for side in 2:
			var grp := (i + side) % 2
			var q := ph + PI * grp
			var fx: float = float(rest_x[i]) + (1.2 if side == 1 else 0.0)
			fx += -span * 0.16 * mv * cos(q)
			var fy := -span * 0.12 * mv * maxf(0.0, sin(q))
			if i == 0:
				fx += reachF
				if front_up > 0.0:
					fx = lerpf(fx, float(rest_x[0]) * 0.75, front_up)
					fy = lerpf(fy, -H * 1.6 - (side * 1.5), front_up) + sin(gt * 18.0 + side) * front_up
			if st == "die":
				fx = lerpf(fx, float(root_x[i]) + tc.x, E.eout(k * 1.4) * 0.6)
				fy = lerpf(fy, tc.y + 3.0, E.eout(k * 1.4) * 0.5)
			roots.append(tc + Vector2(float(root_x[i]), 1.0 + side * -0.8))
			feet.append(Vector2(fx, fy))
	# far legs (side 1) first, darker
	var lc: Color = s.leg
	for i in n:
		_spleg(p, s, roots[i * 2 + 1], feet[i * 2 + 1], E.dk(lc, 0.3))
	# abdomen raised behind
	p.push()
	p.tl(tc.x - cr * 0.5, tc.y - 1.0)
	p.rot(lean + float(s.abdA))
	p.tl(-float(s.ra) * 0.92, -float(s.rb) * 0.2)
	p.shp(b.abd, s.abd)
	var res := {"abd_at": p.xf, "tc": tc}
	p.pop()
	# thorax + head
	p.push()
	p.tl(tc.x, tc.y)
	p.rot(lean)
	p.shp(b.thorax, s.body)
	# fangs
	var fo := 0.3 if st == "attack" or st == "windup" else 0.0
	p.push()
	p.tl(cr * 0.95, cr * 0.25)
	p.rot(0.2 + fo)
	p.shf(b.fang, s.fang)
	p.pop()
	# eye cluster
	var ec: Color = s.eye
	p.glow(cr * 0.7, -cr * 0.25, cr * 0.7, ec, 0.5)
	p.circ(cr * 0.82, -cr * 0.32, cr * 0.17, ec)
	p.circ(cr * 0.5, -cr * 0.42, cr * 0.15, ec)
	p.circ(cr * 0.95, -cr * 0.05, cr * 0.12, ec)
	p.circ(cr * 0.62, -cr * 0.08, cr * 0.11, ec)
	p.pop()
	for i in n:
		_spleg(p, s, roots[i * 2], feet[i * 2], lc)
	return res


static func _spleg(p: EnemyPainter, s: Dictionary, root: Vector2, foot: Vector2, col: Color) -> void:
	var b: Dictionary = s._b
	var l1: float = s.l1
	var l2: float = s.l2
	var bend := 1.0 if foot.x > root.x else -1.0
	var knee := E.ik(root, foot, l1, l2, bend)
	p.push()
	p.tl(root.x, root.y)
	p.rot((knee - root).angle())
	p.shf(b.seg1, col)
	p.pop()
	p.push()
	p.tl(knee.x, knee.y)
	p.rot((foot - knee).angle())
	p.shf(b.seg2, col)
	p.pop()


# ================================================================== SLIME
## style keys: w, h (rest size), col, core, eye, alpha, face (0/1)
static func slime_style(o: Dictionary) -> Dictionary:
	var s := {"w": 16.0, "h": 12.0, "col": Color("#9060b0"), "core": null, "eye": Color("#1a1028"), "alpha": 0.9, "face": 1, "mouth": 1}
	s.merge(o, true)
	if s.core == null:
		s.core = E.dk(s.col, 0.25)
	var w: float = s.w
	var h: float = s.h
	var b := {}
	b.body = E.prep(E.S([-w * 0.5, 0, -w * 0.52, -h * 0.45, -w * 0.3, -h * 0.95, 0, -h, w * 0.32, -h * 0.94, w * 0.52, -h * 0.42, w * 0.5, 0], 2), 0.12, 0.46)
	b.base = E.flat(E.S([-w * 0.48, -h * 0.18, w * 0.48, -h * 0.18, w * 0.5, 0, -w * 0.5, 0], 1))
	b.shine = E.flat(E.S([-w * 0.32, -h * 0.6, -w * 0.2, -h * 0.84, -w * 0.06, -h * 0.88, -w * 0.18, -h * 0.66], 1))
	b.eye = E.flat(E.ellP(0, 0, w * 0.06, h * 0.11, 0, 10))
	b.mouth = E.SO([-w * 0.06, 0, 0, w * 0.04, w * 0.06, 0], 1)
	s._b = b
	return s


## slime blob; handles its own melt death. Returns the wobble scale [sx, sy].
static func slime(p: EnemyPainter, a: Dictionary, s: Dictionary) -> Array:
	var b: Dictionary = s._b
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var w: float = s.w
	var h: float = s.h
	var wob := sin(gt * 5.0 + float(a.sd)) * 0.035
	var sx := 1.0 + wob
	var sy := 1.0 - wob
	var al_: float = s.alpha
	if st == "die":
		var e := E.eout(k * 1.4)
		sx = 1.0 + 0.7 * e
		sy = 1.0 - 0.82 * e
	p.push()
	p.sc(sx, sy)
	var col: Color = s.col
	p.shp(b.body, E.al(col, al_))
	p.shf(b.base, E.al(s.core, 0.55), false)
	p.shf(b.shine, Color(1, 1, 1, 0.75), false)
	p.pop()
	if st == "die":
		# droplets flung out
		for i in 6:
			var ang := PI + E.hr(i * 3.1) * PI
			var r := (w * 0.4 + E.hr(i * 1.7) * w * 0.5) * E.eout(k)
			p.circ(cos(ang) * r, -h * 0.2 + sin(ang) * r * 0.5 + k * k * 8.0, 1.2 * (1.0 - k * 0.5), E.al(col, 1.0 - k))
		return [sx, sy]
	if int(s.face) == 1:
		var look := 1.0
		var blink := 1.0 if fposmod(gt + float(a.sd), 3.3) > 0.12 else 0.15
		var ey := -h * 0.55 * sy
		p.push()
		p.tl(w * 0.12 * look - w * 0.13, ey)
		p.sc(1.0, blink)
		p.shf(b.eye, s.eye, false)
		p.pop()
		p.push()
		p.tl(w * 0.12 * look + w * 0.13, ey)
		p.sc(1.0, blink)
		p.shf(b.eye, s.eye, false)
		p.pop()
		if int(s.mouth) == 1:
			p.push()
			p.tl(w * 0.12, ey + h * 0.2)
			p.line(b.mouth, s.eye, 0.6)
			p.pop()
	return [sx, sy]


# ================================================================== WORM
## style keys: n (segments), r0 (head r), r1 (tail r), len, col, ring, belly, mouth, teeth
static func worm_style(o: Dictionary) -> Dictionary:
	var s := {"n": 9, "r0": 6.0, "r1": 3.5, "len": 26.0, "col": Color("#8a6a54"), "ring": null, "belly": null,
		"mouth": Color("#4a1c22"), "teeth": Color("#ece0c8"), "dirt": Color("#6a5040"), "spikes": null}
	s.merge(o, true)
	if s.ring == null:
		s.ring = E.dk(s.col, 0.3)
	var b := {}
	var segs := []
	var n: int = s.n
	for i in n:
		var t := float(i) / (n - 1)
		var r := lerpf(float(s.r1), float(s.r0), t)
		segs.append(E.prep(E.ellP(0, 0, r, r * 0.92, 0, 20)))
	b.segs = segs
	var r0: float = s.r0
	# head: blunt and a bit wider than the body, the maw on its front face
	b.head = E.prep(E.S([-r0 * 0.7, -r0 * 1.1, r0 * 0.5, -r0 * 1.15, r0 * 1.05, -r0 * 0.75, r0 * 1.2, 0, r0 * 1.05, r0 * 0.75, r0 * 0.5, r0 * 1.15, -r0 * 0.7, r0 * 1.1], 2))
	b.lip = E.prep(E.ellP(r0 * 0.95, 0, r0 * 0.5, r0 * 0.98, 0, 22))
	b.maw = E.flat(E.ellP(r0 * 1.0, 0, r0 * 0.36, r0 * 0.78, 0, 20))
	b.throat = E.flat(E.ellP(r0 * 1.05, 0, r0 * 0.16, r0 * 0.4, 0, 14))
	var teeth := []
	for i in 12:
		var q := TAU * i / 12.0
		var ox := r0 * 1.0 + cos(q) * r0 * 0.36
		var oy := sin(q) * r0 * 0.78
		var ix := r0 * 1.0 + cos(q) * r0 * 0.12
		var iy := sin(q) * r0 * 0.4
		var tx := -sin(q) * r0 * 0.07
		var ty := cos(q) * r0 * 0.12
		teeth.append(E.flat(E.V([ox - tx, oy - ty, ox + tx, oy + ty, ix, iy])))
	b.teeth = teeth
	b.mound = E.prep(E.lumpP(0, 0, r0 * 1.9, r0 * 0.62, 12, 0.18, 5), 0.1, 0.5)
	b.clod = E.prep(E.lumpP(0, 0, 1.6, 1.2, 7, 0.3, 2))
	s._b = b
	return s


## Worm rising out of the ground at x = 0. Returns the head transform info.
## Handles hidden (mound only), emerge, idle, windup (coil), attack (bite),
## recover (submerge), hurt, die.
static func worm(p: EnemyPainter, a: Dictionary, s: Dictionary) -> Dictionary:
	var b: Dictionary = s._b
	var st: String = a.st
	var k: float = a.k
	var gt: float = a.gt
	var n: int = s.n
	var L: float = s.len
	var r0: float = s.r0
	var up := 1.0
	var curl := 0.0
	var lunge := 0.0
	var open := 0.15
	match st:
		"hidden":
			up = 0.0
		"emerge":
			up = E.eout(k)
		"windup":
			curl = E.eout(k)
			open = 0.3
		"attack":
			lunge = E.eout(k * 2.0)
			open = 1.0
		"recover":
			up = 1.0 - E.ein(k)
		"hurt":
			curl = -0.4 * (1.0 - E.eout(k))
			open = 0.7
		"die":
			up = 1.0 - 0.6 * E.eout(k)
	var out := {}
	if up > 0.02:
		# spine: rises from the hole and arcs forward so the head faces +x
		var sway := sin(gt * 2.2 + float(a.sd)) * 0.18
		var pts := []
		var ang := -PI * 0.5 + 0.12
		var pos := Vector2(-2.0, r0 * 0.6)
		var step := L * up / (n - 1)
		var turn := (2.15 + sway - curl * 1.6 + lunge * 0.8) / (n - 1)
		for i in n:
			pts.append(pos)
			var t := float(i) / (n - 1)
			ang += turn * (0.4 + 1.2 * t * t)
			pos += Vector2(cos(ang), sin(ang)) * step
		for i in n:
			var c: Vector2 = pts[i]
			if c.y > r0 * 0.5 and i < n - 1:
				continue
			p.push()
			p.tl(c.x, c.y)
			p.shp(b.segs[i], s.col)
			if i < n - 1:
				var nx: Vector2 = pts[i + 1]
				var d := (nx - c).normalized()
				var rr := lerpf(float(s.r1), float(s.r0), float(i) / (n - 1))
				p.seg(-d.y * rr * 0.85, d.x * rr * 0.85, d.y * rr * 0.85, -d.x * rr * 0.85, s.ring, 0.7)
			p.pop()
		var hp: Vector2 = pts[n - 1]
		var hd := (hp - (pts[n - 2] as Vector2)).angle()
		p.push()
		p.tl(hp.x, hp.y)
		p.rot(hd + 0.3 * lunge)
		p.shp(b.head, s.col)
		p.shp(b.lip, E.dk(s.col, 0.12))
		p.push()
		p.tl(r0 * 1.0, 0)
		p.sc(0.35 + 0.65 * open, 0.25 + 0.75 * open)
		p.tl(-r0 * 1.0, 0)
		p.shf(b.maw, s.mouth, false)
		p.shf(b.throat, E.dk(s.mouth, 0.5), false)
		for q in b.teeth:
			p.shf(q, s.teeth, false)
		p.pop()
		out.head = p.xf
		p.pop()
	# mound / dirt ring at the hole
	var mk := 1.0
	if st == "hidden":
		mk = 0.8 + 0.2 * sin(gt * 9.0)
	p.push()
	p.tl(0, 0.5)
	p.sc(mk, mk)
	p.shp(b.mound, s.dirt)
	p.pop()
	if st == "hidden" or st == "emerge":
		for i in 4:
			var u := fposmod(gt * 1.8 + E.hr(i * 2.3), 1.0)
			var x := (E.hr(i * 7.1) * 2.0 - 1.0) * r0 * 2.0
			var y := -r0 * 0.8 - sin(u * PI) * r0 * (1.5 if st == "emerge" else 0.6)
			p.push()
			p.tl(x, y)
			p.sc(0.7, 0.7)
			p.shp(b.clod, E.lt(s.dirt, 0.1))
			p.pop()
	return out


# ================================================================== WINGS
## membrane bat wing: root at origin, spread to +x/-y; flap 0..1 (0 = up, 1 = down)
static func bat_wing(p: EnemyPainter, span: float, flap: float, col: Color, bone: Color) -> void:
	# 16 cached wing poses (repeat geometry is promoted to meshes by the painter)
	flap = roundf(clampf(flap, 0.0, 1.0) * 15.0) / 15.0
	var up := lerpf(-1.2, 0.5, flap)
	var tip := Vector2(cos(up) * span, sin(up) * span)
	var mid := Vector2(cos(up + 0.5) * span * 0.55, sin(up + 0.5) * span * 0.55)
	var pts := PackedVector2Array([Vector2.ZERO, tip, tip * 0.82 + Vector2(1.5, 2.2), mid + Vector2(1.0, 2.6), mid * 0.55 + Vector2(0.5, 3.4), Vector2(-1.0, 2.6)])
	p.poly(E.smooth(pts, 1), col)
	p.seg(0, 0, tip.x, tip.y, bone, 0.7)
	p.seg(0, 0, mid.x, mid.y, bone, 0.6)
