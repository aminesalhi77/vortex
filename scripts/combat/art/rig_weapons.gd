class_name RigWeapons
extends RefCounted
## Held items. Local frame at the grip, +x along the weapon toward its
## business end. Shapes are built once per type and cached.

const E := preload("enemy_painter.gd")


static func _shapes(type: String) -> Dictionary:
	var key := StringName("w." + type)
	if E.has(key):
		return E.get_(key)
	var w := {}
	match type:
		"club":
			w.body = E.prep(E.S([-3, -0.9, 6, -1.6, 12.5, -2.6, 13.5, 0, 12.5, 2.6, 6, 1.6, -3, 0.9], 1))
		"spikeclub":
			w.body = E.prep(E.S([-3, -0.9, 6, -1.4, 13, -2.8, 14, 0, 13, 2.8, 6, 1.4, -3, 0.9], 1))
			var sp := []
			for i in 4:
				var xx := 8.0 + i * 1.6
				var sg := -1.0 if i % 2 == 0 else 1.0
				sp.append(E.flat(E.V([xx - 0.7, sg * 1.8, xx + 0.7, sg * 1.9, xx + 0.1, sg * 3.6])))
			sp.append(E.flat(E.V([13.5, -0.8, 13.6, 0.8, 15.6, 0])))
			w.spikes = sp
		"sickle":
			w.handle = E.flat(E.capP(-2.5, 0, 4.5, 0, 0.9, 0.9, 5))
			w.blade = E.prep(E.S([4, -0.8, 6.5, -4.5, 11, -6, 14.5, -3.6, 13.6, -2.8, 10.6, -4.6, 7.2, -3.4, 5.2, 0.6], 1))
		"axe", "bigaxe":
			var big := 1.3 if type == "bigaxe" else 1.0
			var hx := 12.5 * big
			w.handle = E.flat(E.capP(-4, 0, 15 * big, 0, 0.95, 0.95, 5))
			w.head = E.prepb(E.S([hx - 2.5, -1, hx - 3.6, -5.5 * big, hx + 1, -6.8 * big, hx + 3.2, -3, hx + 3.2, 3, hx + 1, 6.8 * big, hx - 3.6, 5.5 * big, hx - 2.5, 1], 1))
			w.edge = E.SO([hx + 1, -6.2 * big, hx + 3.0, 0, hx + 1, 6.2 * big], 1)
		"sword", "greatsword":
			var g := 1.0 if type == "greatsword" else 0.6
			w.handle = E.flat(E.capP(-3, 0, 1, 0, 1.0, 1.0, 5))
			w.guard = E.flat(E.rrP(0.5, -3 * g - 0.5, 1.8, 6 * g + 1, 0.6))
			w.blade = E.prepb(E.V([2.2, -1.5 * g - 0.3, 26 * g + 3, -1.1 * g, 29 * g + 3.5, 0, 26 * g + 3, 1.1 * g, 2.2, 1.5 * g + 0.3]))
			w.shine = E.V([3, -0.2, 26 * g + 2, -0.1])
		"spear":
			w.shaft = E.flat(E.capP(-14, 0, 22, 0, 0.85, 0.85, 5))
			w.tip = E.prep(E.S([20, -1.7, 25, -2.0, 30, 0, 25, 2.0, 20, 1.7], 1))
		"staff", "staff_orb", "staff_crook", "staff_spiral", "staff_leaf", "staff_crystal", "staff_bone":
			w.shaft = E.SO([-10, 0.3, 0, -0.2, 10, 0.4, 19, 0], 1)
			w.crook = E.SO([18, 0, 21, -0.5, 23, 1.6, 22.2, 4.6, 19.5, 4.8], 2)
			w.spiral = E.SO([18, 0, 21.5, -0.6, 23.5, 2.2, 22.5, 5.0, 19.8, 5.0, 19.2, 2.8, 21, 2.3], 2)
			w.orb = E.prep(E.ellP(21.5, 0, 2.6, 2.6, 0, 16))
			w.claw = E.flat(E.V([18.5, -1.8, 20, -0.4, 18.5, 1.8, 17.8, 0]))
			w.leaf = E.prep(E.S([19, 0, 21, -2.6, 24.5, -2.2, 23, 0.2], 1))
			w.leaf2 = E.prep(E.S([19.5, 0, 22.5, 1.2, 25.2, 3.2, 21.5, 2.8], 1))
			w.leaf3 = E.prep(E.S([20, -0.6, 22, -4.4, 20.6, -6.4, 19, -3.6], 1))
			w.crys = E.prep(E.V([18.5, -1.6, 22, -2.2, 26, 0, 22, 2.2, 18.5, 1.6]))
			w.skull = E.prep(E.S([19, -2.5, 23.5, -2.6, 24.5, 0, 23, 2.6, 19, 2.4], 1))
		"bow":
			var arc := PackedVector2Array()
			for i in 11:
				var t := lerpf(-1.0, 1.0, i / 10.0)
				arc.append(Vector2(2.2 * (1.0 - t * t) + 0.3, t * 9.0))
			w.arc = arc
		"xbow":
			w.stock = E.prepb(E.rrP(-4, -1.1, 15, 2.4, 0.8))
			w.grip = E.flat(E.rrP(-4.5, 0.6, 3.5, 3, 0.8))
			w.tip = E.flat(E.V([12.5, -0.9, 14.5, 0, 12.5, 0.9]))
		"dagger":
			w.handle = E.flat(E.capP(-2, 0, 1.2, 0, 0.8, 0.8, 5))
			w.guard = E.flat(E.V([0.8, -1.6, 1.6, -1.6, 1.6, 1.6, 0.8, 1.6]))
			w.blade = E.prep(E.S([1.6, -1.0, 7.5, -0.9, 10.5, 0.5, 7.5, 0.9, 1.6, 1.0], 1))
		"kris":
			w.handle = E.flat(E.capP(-2, 0, 1.2, 0, 0.8, 0.8, 5))
			w.blade = E.prep(E.S([1.4, -1.0, 6, -2.0, 10, -3.8, 12.5, -3.0, 8.5, -0.2, 4, 1.2, 1.4, 1.1], 1))
		"book":
			w.coverL = E.prepb(E.V([-5, -1.5, 0, -0.4, 0, 3.6, -5, 2.4]))
			w.coverR = E.prepb(E.V([0, -0.4, 5, -1.5, 5, 2.4, 0, 3.6]))
			w.pageL = E.flat(E.V([-4.2, -0.9, -0.4, 0.1, -0.4, 2.6, -4.2, 1.8]))
			w.pageR = E.flat(E.V([0.4, 0.1, 4.2, -0.9, 4.2, 1.8, 0.4, 2.6]))
		"torch":
			w.stick = E.flat(E.capP(-4, 0, 7, 0, 1.0, 1.3, 5))
		"boulder":
			w.rock = E.prep(E.lumpP(0, -5, 8, 7, 10, 0.18, 7))
			w.crack1 = E.V([-3, -7, 0, -5, 2, -8])
			w.crack2 = E.V([2, -2, 5, -3])
		"bone":
			w.shaft = E.flat(E.capP(-3, 0, 7, 0, 1.0, 1.0, 5))
		"shield":
			w.body = E.prepb(E.S([-4.5, -8, 4.5, -8.5, 5.0, 2, 0, 9, -5, 2], 1))
			w.rim = E.SO([-3.5, -6.8, 3.8, -7.2, 4.0, 1.5, 0, 7.6], 1)
		"mace":
			w.handle = E.flat(E.capP(-3, 0, 11, 0, 1.0, 1.0, 5))
			w.ball = E.prep(E.ellP(13, 0, 3, 3, 0, 16))
			w.sp = [E.flat(E.V([12, -2.8, 14, -2.8, 13, -5])), E.flat(E.V([12, 2.8, 14, 2.8, 13, 5])), E.flat(E.V([15.6, -1, 15.6, 1, 17.6, 0]))]
		"scythe":
			w.shaft = E.SO([-14, 0.5, 0, -0.3, 16, 0.4], 1)
			w.blade = E.prep(E.S([15, -0.8, 17, -1, 14, 6, 6, 13, 0, 14, 8, 8, 13.5, 1.5], 2))
		"flail":
			w.handle = E.flat(E.capP(-3, 0, 6, 0, 1.0, 1.0, 5))
			w.chain = E.V([0, 0, 2, 2, 4, 3, 6, 5, 7.5, 7])
			w.ball = E.prep(E.ellP(8, 9, 4, 4, 0, 16))
			var sp := []
			for i in 6:
				var q := TAU * i / 6.0
				sp.append(E.flat(E.V([8 + cos(q) * 3.6 - sin(q) * 0.8, 9 + sin(q) * 3.6 + cos(q) * 0.8, 8 + cos(q) * 3.6 + sin(q) * 0.8, 9 + sin(q) * 3.6 - cos(q) * 0.8, 8 + cos(q) * 6, 9 + sin(q) * 6])))
			w.sp = sp
		"lantern":
			w.cage = E.prepb(E.rrP(-2.2, 3, 4.4, 5.5, 1.2))
		"shard":
			w.body = E.prep(E.V([-1, -1.8, 5, -2.2, 9, 0, 5, 2.2, -1, 1.8]))
			w.half = E.flat(E.V([-1, 0, 9, 0, 5, 2.2, -1, 1.8]))
		"rifle":
			w.stock = E.prepb(E.S([-6, -1.2, 2, -1.4, 3, 0.6, -1, 1.4, -6.5, 2.6], 1))
			w.barrel = E.flat(E.rrP(1, -1.0, 16, 1.6, 0.6))
			w.cap = E.prep(E.ellP(16.5, -0.2, 1.4, 1.3, 0, 10))
	E.put(key, w)
	return w


static func draw(p: EnemyPainter, type: String, at: Vector2, ang: float, s: Dictionary, a: Dictionary, P: RigHumanoid.Pose, back: bool) -> void:
	var w := _shapes(type)
	var wc: Color = s.wpnC
	var mc: Color = s.wpnM
	var bc: Color = s.bladeC
	if back:
		wc = E.dk(wc, 0.2)
		mc = E.dk(mc, 0.2)
		bc = E.dk(bc, 0.2)
	var L: float = s.wLen
	var gt: float = a.gt
	p.push()
	p.tl(at.x, at.y)
	p.rot(ang)
	p.sc(L, L)
	match type:
		"club":
			p.shp(w.body, wc)
		"spikeclub":
			p.shp(w.body, wc)
			for q in w.spikes:
				p.shf(q, mc)
		"sickle":
			p.shf(w.handle, wc)
			p.shp(w.blade, mc)
		"axe", "bigaxe":
			p.shf(w.handle, wc)
			p.shp(w.head, mc)
			p.line(w.edge, E.lt(mc, 0.5), 0.6)
		"sword", "greatsword":
			p.shf(w.handle, wc)
			p.shf(w.guard, mc)
			p.shp(w.blade, bc)
			p.line(w.shine, E.lt(bc, 0.45), 0.5)
		"spear":
			p.shf(w.shaft, wc)
			p.shp(w.tip, bc)
		"staff", "staff_orb", "staff_crook", "staff_spiral", "staff_leaf", "staff_crystal", "staff_bone":
			p.oline(w.shaft, wc, 1.5)
			match type:
				"staff_orb":
					var gl := 0.8 + 0.2 * sin(gt * 4.0)
					p.glow(21.5, 0, 6.0 * gl, s.magic, 0.8)
					p.shp(w.orb, s.magic)
					p.shf(w.claw, E.dk(wc, 0.1))
				"staff_crook":
					p.oline(w.crook, wc, 1.4)
				"staff_spiral":
					p.oline(w.spiral, wc, 1.4)
				"staff_leaf":
					p.glow(22, 0, 4.5 * (0.8 + 0.2 * sin(gt * 3.0)), s.magic, 0.45)
					p.shp(w.leaf3, E.dk(s.magic, 0.15))
					p.shp(w.leaf2, E.dk(s.magic, 0.08))
					p.shp(w.leaf, s.magic)
				"staff_crystal":
					p.glow(22, 0, 5.5 * (0.8 + 0.2 * sin(gt * 3.5)), s.magic, 0.7)
					p.shp(w.crys, s.magic)
				"staff_bone":
					p.shp(w.skull, s.boneC)
		"bow":
			_bow(p, w, at, ang, s, a, P, wc)
		"xbow":
			p.shp(w.stock, wc)
			var rec := 1.0 if a.st == "attack" else 0.0
			p.oline(E.SO([9, -6 + rec, 10.6, -2.5, 10.6, 2.5, 9, 6 - rec], 1), E.dk(wc, 0.15), 1.1)
			p.line(E.V([9, -6 + rec, 4 + rec * 3, 0, 9, 6 - rec]), Color("#d8d0b8"), 0.4)
			if a.st != "attack":
				p.seg(4, 0, 13, 0, Color("#c0b8a8"), 0.8)
				p.shf(w.tip, mc, false)
			p.shf(w.grip, E.dk(wc, 0.2))
		"dagger":
			p.shf(w.handle, wc)
			p.shf(w.guard, mc)
			p.shp(w.blade, bc)
		"kris":
			p.shf(w.handle, wc)
			p.shp(w.blade, bc)
		"book":
			p.rot(-ang)
			var fl := sin(gt * 3.0) * 0.4
			p.push()
			p.skew(0.0)
			p.tl(0, fl * 0.3)
			p.shp(w.coverL, s.bookC)
			p.shf(w.pageL, Color("#e8dcc0"), false)
			p.pop()
			p.push()
			p.tl(0, -fl * 0.3)
			p.shp(w.coverR, s.bookC)
			p.shf(w.pageR, Color("#f0e6cc"), false)
			p.pop()
		"torch":
			p.shf(w.stick, wc)
			p.push()
			p.tl(8.5, 0)
			p.rot(-ang - PI * 0.5)
			RigFx.flame(p, 0, 0, 3.2, gt + float(a.sd), s.magic)
			p.pop()
		"boulder":
			p.rot(-ang)
			p.shp(w.rock, s.rockC)
			p.line(w.crack1, E.dk(s.rockC, 0.35), 0.6)
			p.line(w.crack2, E.dk(s.rockC, 0.35), 0.6)
		"bone":
			var bcol: Color = s.boneC
			p.shf(w.shaft, bcol)
			p.circ(-3.6, -1, 1.5, bcol, true)
			p.circ(-3.6, 1, 1.5, bcol, true)
			p.circ(7.6, -1, 1.5, bcol, true)
			p.circ(7.6, 1, 1.5, bcol, true)
		"orb":
			var ch := 0.25
			if a.st == "windup":
				ch = E.eout(a.k)
			elif a.st == "attack":
				ch = 1.0 - float(a.k)
			if ch > 0.02:
				p.glow(2.5, 0, 3.0 + ch * 6.0, s.magic, 1.0)
				p.circ(2.5, 0, 0.8 + ch * 2.4, E.lt(s.magic, 0.4))
		"shield":
			p.rot(-ang)
			p.shp(w.body, s.shieldC)
			p.line(w.rim, E.lt(s.shieldC, 0.3), 0.6)
		"mace":
			p.shf(w.handle, wc)
			p.shp(w.ball, mc)
			for q in w.sp:
				p.shf(q, mc)
		"scythe":
			p.oline(w.shaft, wc, 1.3)
			p.shp(w.blade, bc)
		"flail":
			p.shf(w.handle, wc)
			p.push()
			p.tl(6, 0)
			p.rot(-ang + 1.4 + sin(gt * 3.0) * 0.3)
			p.line(w.chain, E.dk(mc, 0.2), 0.8)
			p.shp(w.ball, mc)
			for q in w.sp:
				p.shf(q, mc)
			p.pop()
		"whirl":
			p.rot(-ang)
			RigFx.fire_whirl(p, 0, -6, gt + float(a.sd), s.magic)
		"shard":
			p.shp(w.body, s.magic)
			p.shf(w.half, E.dk(s.magic, 0.3), false)
		"rifle":
			p.shf(w.barrel, mc)
			p.shp(w.stock, wc)
			p.shp(w.cap, s.magic)
		"lantern":
			p.rot(-ang)
			p.seg(0, 0, 0, 3, Color("#30282a"), 0.6)
			p.glow(0, 6, 7, s.magic, 0.9)
			p.shp(w.cage, mc)
			p.circ(0, 5.8, 1.4, E.lt(s.magic, 0.4))
	p.pop()


## bow arc perpendicular to the aim; while drawing, the string runs to the back hand
static func _bow(p: EnemyPainter, w: Dictionary, at: Vector2, ang: float, s: Dictionary, a: Dictionary, P: RigHumanoid.Pose, wc: Color) -> void:
	p.oline(w.arc, wc, 1.3)
	var drawn: bool = a.st == "windup" and float(a.k) > 0.05
	var sx := 0.4
	var sy := 0.0
	if drawn and P != null:
		var d := (P.handB - at).rotated(-ang) / float(s.wLen)
		sx = d.x
		sy = d.y
	p.line(E.V([0.4, -9, sx, sy, 0.4, 9]), Color("#e8e0c8"), 0.45)
	if drawn:
		var col: Color = s.arrowC if s.has("arrowC") else Color("#c8b090")
		p.seg(sx, sy, sx + 13, sy * 0.2, col, 0.7)
		p.fill(E.V([sx + 13, sy * 0.2 - 1, sx + 15, sy * 0.2, sx + 13, sy * 0.2 + 1]), Color("#d0d0d8"))
		p.fill(E.V([sx - 0.5, sy - 1.1, sx + 2.5, sy, sx - 0.5, sy + 1.1]), Color("#c84030"))
