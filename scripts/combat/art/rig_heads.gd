class_name RigHeads
extends RefCounted
## Head library for RigHumanoid. Head-local frame: origin = head centre,
## +x = facing. All shapes are baked per style in build().

const E := preload("enemy_painter.gd")


static func build(s: Dictionary) -> Dictionary:
	var r: float = s.headR
	var h := {}
	h.face = E.prep(E.ellP(0, 0, r, r * 1.02, 0, 24))
	h.ear = E.flat(E.ellP(-r * 0.25, r * 0.12, r * 0.22, r * 0.32, 0, 12))
	h.nose = E.flat(E.S([r * 0.82, -r * 0.05, r * 1.15, r * 0.22, r * 0.85, r * 0.32], 1))
	h.eye1 = E.flat(E.ellP(r * 0.62, -r * 0.05, r * 0.13, r * 0.19, 0, 10))
	h.eye2 = E.flat(E.ellP(r * 0.2, -r * 0.05, r * 0.11, r * 0.17, 0, 10))
	if s.hair != null:
		h.hair = E.prep(E.S([-r * 1.08, r * 0.25, -r * 1.05, -r * 0.6, -r * 0.4, -r * 1.12, r * 0.55, -r * 1.05, r * 1.02, -r * 0.45, r * 0.4, -r * 0.55, -r * 0.2, -r * 0.3], 2))
		var hl: float = s.hairLong
		if hl > 0.0:
			h.hairL = E.prep(E.S([-r * 1.05, -r * 0.3, -r * 0.2, r * 0.0, -r * 0.4, r * hl, -r * 1.3, r * hl * 0.9], 1))
	if s.beard != null:
		var L: float = s.beardL
		h.beard = E.prep(E.S([-r * 0.1, r * 0.2, r * 1.05, r * 0.15, r * 0.95, r * 0.9, r * 0.5, r * L, r * 0.1, r * (L - 0.2), -r * 0.25, r * 0.8], 2))
	match s.head:
		"hood":
			var pk: float = s.hoodPeak
			h.hood = E.prep(E.S([-r * 1.55, r * 1.5, -r * 1.35, -r * 0.2, -r * 0.9 - pk * r * 0.5, -r * 1.1 - pk * r * 0.3, -r * 0.3 - pk * r * 0.6, -r * 1.4 - pk * r * 0.6, r * 0.55, -r * 1.25, r * 1.15, -r * 0.75, r * 1.42, -r * 0.42, r * 1.3, r * 0.6, r * 1.0, r * 1.45], 2))
			h.opening = E.flat(E.S([r * 0.3, -r * 0.42, r * 0.95, -r * 0.55, r * 1.26, -r * 0.3, r * 1.16, r * 0.6, r * 0.78, r * 1.08, r * 0.3, r * 0.88, r * 0.1, r * 0.25], 2))
			h.cowl = E.flat(E.S([r * 0.2, -r * 0.5, r * 0.95, -r * 0.62, r * 1.36, -r * 0.4, r * 1.2, -r * 0.18, r * 0.8, -r * 0.3, r * 0.3, -r * 0.2], 1))
			h.rim = E.SO([r * 0.1, -r * 0.7, r * 0.75, -r * 0.82, r * 1.1, -r * 0.1], 1)
		"straw":
			h.crown = E.prep(E.S([-r * 0.95, -r * 0.6, -r * 0.8, -r * 1.55, r * 0.0, -r * 1.85, r * 0.85, -r * 1.5, r * 0.95, -r * 0.6], 2))
			h.brim = E.prep(E.ellP(r * 0.1, -r * 0.62, r * 2.25, r * 0.5, 0.06, 28))
			h.band = E.flat(E.S([-r * 0.92, -r * 0.75, r * 0.95, -r * 0.82, r * 0.9, -r * 1.12, -r * 0.88, -r * 1.05], 1))
		"bandana":
			h.band = E.flat(E.S([-r * 1.02, -r * 0.35, r * 1.0, -r * 0.42, r * 0.98, -r * 0.82, -r * 0.98, -r * 0.75], 1))
			h.tails = E.flat(E.S([-r * 0.9, -r * 0.55, -r * 1.9, -r * 0.2, -r * 2.2, r * 0.4, -r * 1.5, r * 0.05, -r * 1.0, -r * 0.2], 1))
			h.mask = E.prep(E.S([-r * 0.3, r * 0.05, r * 1.12, r * 0.0, r * 1.05, r * 0.75, r * 0.3, r * 1.1, -r * 0.4, r * 0.8], 1))
		"helm":
			h.helm = E.prepb(E.S([-r * 1.05, r * 0.95, -r * 1.12, -r * 0.4, -r * 0.6, -r * 1.12, r * 0.45, -r * 1.15, r * 1.08, -r * 0.45, r * 1.12, r * 0.8, r * 0.4, r * 1.1], 2))
			h.visor = E.flat(E.V([r * 0.05, -r * 0.18, r * 1.12, -r * 0.24, r * 1.12, r * 0.08, r * 0.05, r * 0.1]))
			h.ridge = E.SO([-r * 0.9, -r * 0.5, -r * 0.2, -r * 1.12, r * 0.5, -r * 1.0], 1)
			h.hornB = E.prep(E.S([-r * 0.5, -r * 0.8, -r * 1.3, -r * 1.6, -r * 1.5, -r * 2.6, -r * 0.9, -r * 1.7, -r * 0.1, -r * 1.0], 1))
			h.hornF = E.prep(E.S([r * 0.4, -r * 0.85, r * 1.0, -r * 1.6, r * 1.15, -r * 2.5, r * 1.4, -r * 1.5, r * 0.85, -r * 0.6], 1))
			h.plume = E.prep(E.S([-r * 0.2, -r * 1.05, -r * 1.2, -r * 1.9, -r * 2.6, -r * 1.4, -r * 1.6, -r * 1.0, -r * 0.6, -r * 0.6], 2))
		"skull":
			h.skull = E.prep(E.S([-r, -r * 0.2, -r * 0.6, -r, r * 0.4, -r * 1.05, r * 1.05, -r * 0.3, r * 1.0, r * 0.4, r * 0.55, r * 0.95, -r * 0.4, r * 0.8], 2))
			h.sock1 = E.flat(E.ellP(r * 0.5, -r * 0.1, r * 0.24, r * 0.3, 0, 10))
			h.sock2 = E.flat(E.ellP(r * 0.02, -r * 0.1, r * 0.18, r * 0.26, 0, 10))
			h.snose = E.flat(E.V([r * 0.7, r * 0.3, r * 0.82, r * 0.5, r * 0.6, r * 0.5]))
		"blank":
			h.blank = E.prep(E.ellP(0, 0, r * 0.95, r * 1.1, 0, 24))
		"goblin":
			h.gear = E.prep(E.S([-r * 0.2, -r * 0.1, -r * 2.1, -r * 0.5, -r * 1.7, r * 0.2, -r * 0.3, r * 0.45], 1))
			h.gnose = E.flat(E.S([r * 0.7, -r * 0.1, r * 1.5, r * 0.4, r * 0.8, r * 0.5], 1))
	if s.head == "wizard" or s.has("wizHat"):
		# tall cone sheared into a curve: hatTip = -1 bends back, +1 bends forward
		var H: float = s.hatH
		var bw: float = s.get("brimW", 1.75)
		var bend: float = float(s.get("hatTip", -1.0)) * float(s.get("hatBend", 1.25))
		var c := [-0.95, 0.0, 0.95, 0.0, 0.7, 0.3, 0.42, 0.58, 0.2, 0.8, 0.02, 1.0, -0.2, 0.84, -0.45, 0.56, -0.72, 0.28]
		var cone := []
		for i in range(0, c.size(), 2):
			var t: float = c[i + 1]
			cone.append_array([(float(c[i]) + bend * t * t) * r, (-0.55 - t * (H + 0.05)) * r])
		h.cone = E.prep(E.S(cone, 2))
		h.brim = E.prep(E.ellP(0, -r * 0.55, r * bw, r * 0.42, -0.05, 24))
		h.band = E.flat(E.S([-r * 0.95, -r * 0.68, r * 0.95, -r * 0.72, r * 0.9, -r * 1.05, -r * 0.88, -r * 1.0], 1))
	return h


static func draw(p: EnemyPainter, a: Dictionary, s: Dictionary) -> void:
	var h: Dictionary = s._h
	var r: float = s.headR
	var glow := int(s.eyeGlow) == 1
	var g := 0
	match s.head:
		"face", "bald":
			g = p.grp(s, "head")
			if g != 0:
				face(p, s)
				if not glow:
					eyes(p, a, s)
				p.shf(h.nose, E.dk(s.skin, 0.15), false)
				if h.has("hair"):
					hair(p, s)
				p.grp_end(g)
			if glow:
				eyes(p, a, s)
		"hood":
			hood(p, a, s)
		"wizard":
			g = p.grp(s, "head")
			if g != 0:
				face(p, s)
				if not glow:
					eyes(p, a, s)
				p.shf(h.nose, E.dk(s.skin, 0.15), false)
				if h.has("beard"):
					p.shp(h.beard, s.beard)
				p.grp_end(g)
			if glow:
				eyes(p, a, s)
			wizard_hat(p, a, s)
		"straw":
			g = p.grp(s, "head")
			if g != 0:
				face(p, s)
				if not glow:
					eyes(p, a, s)
				p.shf(h.nose, E.dk(s.skin, 0.15), false)
				straw_hat(p, s)
				p.grp_end(g)
			if glow:
				eyes(p, a, s)
		"bandana":
			g = p.grp(s, "head")
			if g != 0:
				face(p, s)
				if not glow:
					eyes(p, a, s)
				if h.has("hair"):
					hair(p, s)
				p.shf(h.band, s.hat)
				p.grp_end(g)
			if glow:
				eyes(p, a, s)
			p.push()
			p.tl(-r * 0.95, -r * 0.4)
			p.rot(sin(float(a.gt) * 6.0 + float(a.sd)) * 0.12)
			p.tl(r * 0.95, r * 0.4)
			p.shf(h.tails, E.dk(s.hat, 0.15))
			p.pop()
			if s.mask != null:
				p.shp(h.mask, s.mask)
		"helm":
			helm(p, a, s)
		"skull":
			g = p.grp(s, "head")
			if g != 0:
				p.shp(h.skull, s.skin)
				p.shf(h.sock1, s.eye, false)
				p.shf(h.sock2, s.eye, false)
				p.shf(h.snose, E.dk(s.skin, 0.5), false)
				p.seg(r * 0.15, r * 0.72, r * 0.8, r * 0.68, E.dk(s.skin, 0.5), 0.6)
				p.grp_end(g)
			if glow:
				glow_eyes(p, a, s, r * 0.5, r * 0.04, -r * 0.1)
		"blank":
			g = p.grp(s, "head")
			if g != 0:
				p.shp(h.blank, s.skin)
				if s.eye != null:
					p.shf(h.eye1, s.eye, false)
					p.shf(h.eye2, s.eye, false)
				p.grp_end(g)
		"goblin":
			g = p.grp(s, "head")
			if g != 0:
				p.shp(h.gear, s.skin)
				p.shp(h.face, s.skin)
				if not glow:
					eyes(p, a, s)
				p.shf(h.gnose, E.dk(s.skin, 0.12), false)
				p.grp_end(g)
			if glow:
				eyes(p, a, s)


static func face(p: EnemyPainter, s: Dictionary) -> void:
	var h: Dictionary = s._h
	p.shp(h.face, s.skin)
	p.shf(h.ear, E.dk(s.skin, 0.12))


static func hair(p: EnemyPainter, s: Dictionary) -> void:
	var h: Dictionary = s._h
	if h.has("hairL"):
		p.shp(h.hairL, s.hair)
	p.shp(h.hair, s.hair)


static func eyes(p: EnemyPainter, a: Dictionary, s: Dictionary) -> void:
	var h: Dictionary = s._h
	var r: float = s.headR
	if int(s.eyeGlow) == 1:
		glow_eyes(p, a, s, r * 0.62, r * 0.2, -r * 0.05)
	else:
		p.shf(h.eye1, s.eye, false)
		p.shf(h.eye2, s.eye, false)


static func glow_eyes(p: EnemyPainter, a: Dictionary, s: Dictionary, x1: float, x2: float, y: float) -> void:
	var r: float = s.headR
	var fl := 0.75 + 0.25 * sin(float(a.gt) * 5.0 + float(a.sd))
	p.glow((x1 + x2) * 0.5, y, r * 0.9, s.eye, fl * 0.8)
	p.circ(x1, y, r * 0.16, s.eye)
	p.circ(x2, y, r * 0.13, s.eye)


static func hood(p: EnemyPainter, a: Dictionary, s: Dictionary) -> void:
	var h: Dictionary = s._h
	var r: float = s.headR
	var g := p.grp(s, "hood")
	if g != 0:
		p.shp(h.hood, s.hood)
		p.shf(h.opening, s.faceC, false)
		p.line(h.opening.c, E.dk(s.hood, 0.5), 0.8)
		p.shf(h.cowl, E.dk(s.hood, 0.12), false)
		p.line(h.rim, E.lt(s.hood, 0.15), 0.7)
		p.grp_end(g)
	if int(s.eyeGlow) == 1:
		var fl := 0.75 + 0.25 * sin(float(a.gt) * 5.0 + float(a.sd))
		p.glow(r * 0.72, r * 0.12, r * 0.5, s.eye, fl * 0.55)
		p.circ(r * 0.92, r * 0.1, r * 0.13, s.eye)
		p.circ(r * 0.55, r * 0.1, r * 0.11, s.eye)


static func wizard_hat(p: EnemyPainter, a: Dictionary, s: Dictionary) -> void:
	var h: Dictionary = s._h
	var r: float = s.headR
	var sw := sin(float(a.gt) * 2.2 + float(a.sd)) * 0.05
	if a.st == "move":
		sw += sin(float(a.ph) * 2.0) * 0.05
	p.push()
	p.tl(0, -r * 0.6)
	p.rot(sw)
	p.tl(0, r * 0.6)
	p.shp(h.cone, s.hat)
	p.pop()
	p.shp(h.brim, s.hat)
	if s.hatBand != null:
		p.shf(h.band, s.hatBand)


static func straw_hat(p: EnemyPainter, s: Dictionary) -> void:
	var h: Dictionary = s._h
	var r: float = s.headR
	p.shp(h.crown, s.hat)
	p.shp(h.brim, s.hat)
	p.shf(h.band, s.hatBand if s.hatBand != null else E.dk(s.hat, 0.4))
	var d := E.dk(s.hat, 0.3)
	p.seg(-r * 1.7, -r * 0.55, -r * 1.1, -r * 0.62, d, 0.5)
	p.seg(r * 1.3, -r * 0.55, r * 1.9, -r * 0.5, d, 0.5)


static func helm(p: EnemyPainter, a: Dictionary, s: Dictionary) -> void:
	var h: Dictionary = s._h
	var r: float = s.headR
	if s.plume != null:
		p.push()
		p.tl(-r * 0.4, -r)
		p.rot(sin(float(a.gt) * 4.0 + float(a.sd)) * 0.08)
		p.tl(r * 0.4, r)
		p.shp(h.plume, s.plume)
		p.pop()
	var g := p.grp(s, "helm")
	if g != 0:
		if s.horns != null:
			p.shp(h.hornB, E.dk(s.horns, 0.2))
		p.shp(h.helm, s.hat)
		p.shf(h.visor, s.faceC, false)
		p.line(h.ridge, E.lt(s.hat, 0.3), 0.7)
		if s.horns != null:
			p.shp(h.hornF, s.horns)
		p.grp_end(g)
	if int(s.eyeGlow) == 1:
		glow_eyes(p, a, s, r * 0.8, r * 0.4, -r * 0.06)
