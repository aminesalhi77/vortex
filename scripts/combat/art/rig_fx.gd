class_name RigFx
extends RefCounted
## Procedural effects drawn inside an enemy's _draw(): magic charge-up and
## release particles, flames, swirls, dust. Deterministic from time + index,
## so they need no state and cost a few draw calls.

const E := preload("enemy_painter.gd")


## Magic cast at `at`. While st == "windup" particles spiral INTO the point and
## the orb grows; on "attack" they burst outward with a ring.
##   kind: arcane | nature | fire | spore | crystal | void | earth | frost | holy
static func cast(p: EnemyPainter, a: Dictionary, at: Vector2, col: Color, kind: String) -> void:
	var st: String = a.st
	var k: float = a.k
	var t: float = a.gt
	var light := E.lt(col, 0.55)
	if st == "windup":
		var ch := E.eout(k)
		p.glow(at.x, at.y, 3.0 + ch * 7.0, col, 0.9)
		for i in 12:
			var u := fposmod(t * 1.7 + E.hr(i * 1.3), 1.0)
			var r := lerpf(11.0, 1.0, u)
			var ang := E.hr(i * 2.7) * TAU + u * 2.8
			var pos := at + Vector2(cos(ang), sin(ang)) * r
			if kind == "fire":
				pos.y -= u * 3.0
			var sz := (0.35 + 0.55 * (1.0 - u)) * (0.6 + 0.4 * ch)
			_particle(p, kind, pos, sz, light if i % 3 == 0 else col, ang + u * 4.0)
		p.circ(at.x, at.y, 0.9 + ch * 2.2, light)
		p.circ(at.x, at.y, 0.5 + ch * 1.0, Color(1, 1, 1, 0.9))
	elif st == "attack":
		var e := E.eout(k * 1.4)
		var fade := 1.0 - k
		p.glow(at.x, at.y, 5.0 + 8.0 * e, col, fade)
		if fade > 0.05:
			p.arc(at, 2.0 + 10.0 * e, 0.0, TAU, 24, E.al(light, fade), 1.2 * fade + 0.3)
		for i in 10:
			var ang := E.hr(i * 4.1) * TAU
			var r := 2.0 + (8.0 + E.hr(i * 1.9) * 7.0) * e
			var pos := at + Vector2(cos(ang), sin(ang)) * r
			_particle(p, kind, pos, 0.9 * fade, E.al(col if i % 2 == 0 else light, fade), ang)


static func _particle(p: EnemyPainter, kind: String, pos: Vector2, sz: float, col: Color, ang: float) -> void:
	if sz <= 0.02:
		return
	match kind:
		"crystal", "frost":
			p.stamp(_pshape(&"_p_shard", [1.6, 0, 0, 0.8, -1.6, 0, 0, -0.8]), col, pos.x, pos.y, ang, sz, sz)
		"nature":
			p.stamp(_pshape(&"_p_leaf", [1.5, 0, 0.3, 0.99, -1.5, 0, 0, -0.82]), col, pos.x, pos.y, ang, sz, sz)
		"spore", "poison":
			p.circ(pos.x, pos.y, sz * 1.1, col)
		"void":
			var d := Vector2(cos(ang), sin(ang)) * sz * 2.2
			p.seg(pos.x - d.x, pos.y - d.y, pos.x + d.x, pos.y + d.y, col, sz * 0.8)
		"earth":
			p.dot(pos.x, pos.y, sz * 0.9, col.darkened(0.25))
		_:
			p.dot(pos.x, pos.y, sz * 0.75, col)


static func _pshape(key: StringName, pts: Array) -> Dictionary:
	var d: Variant = E.cache.get(key)
	if d == null:
		d = E.flat(E.V(pts))
		E.cache[key] = d
	return d


static func _ring_pts(r: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(a0, a1, float(i) / n)
		out.append(Vector2(cos(t), sin(t)) * r)
	return out


## Summoning: rune circle on the ground + motes rising (summoner channel)
static func summon_circle(p: EnemyPainter, a: Dictionary, x: float, w: float, col: Color) -> void:
	var st: String = a.st
	var on := 0.0
	if st == "windup":
		on = E.eout(float(a.k) * 2.0)
	elif st == "attack":
		on = 1.0
	elif st == "recover":
		on = 1.0 - float(a.k)
	if on <= 0.01:
		return
	var t: float = a.gt
	var key := StringName("_summon_%d" % int(w * 4.0))
	var rings: Variant = E.cache.get(key)
	if rings == null:
		rings = [_ring_pts(w, 0.0, TAU, 40), _ring_pts(w * 0.72, 0.0, TAU * 0.8, 30)]
		E.cache[key] = rings
	p.push()
	p.tl(x, -0.5)
	p.sc(1.0, 0.28)
	p.line(rings[0], E.al(col, 0.75 * on), 1.6)
	p.push()
	p.rot(t * 1.5)
	p.line(rings[1], E.al(E.lt(col, 0.4), 0.6 * on), 1.0)
	p.pop()
	for i in 6:
		var q := t * 1.5 + TAU * i / 6.0
		p.circ(cos(q) * w * 0.86, sin(q) * w * 0.86, 1.1, E.al(E.lt(col, 0.5), on))
	p.pop()
	for i in 10:
		var u := fposmod(t * 0.9 + E.hr(i * 3.3), 1.0)
		var px := x + (E.hr(i * 5.7) * 2.0 - 1.0) * w
		var py := -u * 26.0
		p.dot(px + sin(t * 3.0 + i) * 1.2, py, 0.7 * (1.0 - u) * on, E.al(E.lt(col, 0.3 * (i % 2)), on * (1.0 - u)))


## flame pointing up (-y), origin at its base
static func flame(p: EnemyPainter, x: float, y: float, r: float, t: float, col: Color) -> void:
	# the flicker is quantised into 7x7 cached tongue shapes (built at unit
	# size), so a burning enemy costs a few mesh stamps instead of new polygons
	var q1 := int(roundf(sin(t * 13.0) * 3.0))
	var q2 := int(roundf(sin(t * 17.0 + 1.0) * 3.0))
	var fk := (q1 + 3) * 7 + (q2 + 3)
	var fs: Variant = _flames.get(fk)
	if fs == null:
		var f1 := q1 / 3.0 * 0.18
		var f2 := q2 / 3.0 * 0.2
		fs = [E.flat(E.S([-1, 0, -0.9, -1.2, -0.2 + f1, -2.6, 0.35 + f2, -1.4, 0.9, -1.6 + f1, 1, 0], 2)),
			E.flat(E.S([-0.55, 0, -0.4, -0.9, f2 * 0.6, -1.7, 0.5, -0.8, 0.55, 0], 2))]
		_flames[fk] = fs
	p.glow(x, y - r * 0.9, r * 1.6, col, 0.45)
	p.stamp(fs[0], col, x, y, 0.0, r, r)
	p.stamp(fs[1], E.lt(col, 0.55), x, y, 0.0, r, r)


static var _flames: Dictionary = {}


static func fire_whirl(p: EnemyPainter, x: float, y: float, t: float, col: Color) -> void:
	# a little fire tornado: bands widen upward and twist around
	p.glow(x, y - 4.0, 7.0, col, 0.5)
	for i in 6:
		var u := i / 5.0
		var yy := y + 3.0 - u * 11.0
		var w := 1.2 + u * 4.2
		var off := sin(t * 9.0 + u * 5.0) * 1.4 * u
		var c := Color("#c83a1e").lerp(col, u).lerp(Color("#ffe08a"), maxf(0.0, u - 0.6))
		p.fill(EnemyPainter.ellP(x + off, yy, w, 1.3 + u * 0.4, sin(t * 6.0 + i) * 0.15, 16), c)
		var sx := x + off + cos(t * 14.0 + i * 1.7) * w * 0.8
		p.dot(sx, yy, 0.45, Color(1.0, 0.92, 0.6, 0.9))


## embers / motes drifting upward from a body (lava, rot, crystal glints)
static func motes(p: EnemyPainter, a: Dictionary, x0: float, x1: float, y0: float, h: float, col: Color, n: int = 6, sz: float = 0.6) -> void:
	var t: float = a.gt
	for i in n:
		var u := fposmod(t * 0.6 + E.hr(i * 7.7 + 1.0), 1.0)
		var px := lerpf(x0, x1, E.hr(i * 3.9)) + sin(t * 2.0 + i) * 1.5
		p.dot(px, y0 - u * h, sz * (1.0 - u), E.al(col, 1.0 - u))


## dust puffs at a point (landing, skid, slam)
static func dust(p: EnemyPainter, x: float, y: float, k: float, col: Color, n: int = 5, spread: float = 8.0) -> void:
	if k >= 1.0:
		return
	for i in n:
		var ang := PI + E.hr(i * 2.3) * PI
		var r := spread * E.eout(k) * (0.5 + E.hr(i * 1.1) * 0.5)
		var rr := (1.2 + E.hr(i * 5.3) * 1.4) * (1.0 - k)
		p.circ(x + cos(ang) * r, y + sin(ang) * r * 0.4 - k * 2.0, rr, E.al(col, 0.7 * (1.0 - k)))


## Faceted crystal prism, base at origin pointing up (-y). Build once with
## prism_shape(), draw with prism(): lit left face, shadowed right face, glint.
static func prism_shape(w: float, L: float) -> Dictionary:
	var body := E.prep(E.V([-w * 0.5, 0, -w * 0.5, -L * 0.72, 0, -L, w * 0.5, -L * 0.72, w * 0.5, 0]))
	E.layer(body, E.V([0, 0, 0, -L, w * 0.5, -L * 0.72, w * 0.5, 0]), E.R_FACET)
	E.stroke_layer(body, E.V([0, -L * 0.98, 0, -L * 0.1]), 0.5, E.R_EDGE)
	E.stroke_layer(body, E.V([-w * 0.28, -L * 0.62, -w * 0.28, -L * 0.25]), 0.6, E.R_GLINT)
	return {"body": body}


## one baked mesh per prism: lit face, shadowed facet, edge line, glint, outline
static func prism(p: EnemyPainter, ps: Dictionary, col: Color, glint: float = 1.0) -> void:
	p.shp(ps.body, col, true, 0.2, 0.25, snappedf(clampf(glint, 0.0, 1.0), 0.125))
