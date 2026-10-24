class_name EnemyArt
extends RefCounted
## Front door for procedural enemy art. Every archetype's _draw() calls
##     EnemyArt.draw(self, enemy_id, EnemyArt.anim(...), facing)
## The shared motion lives here: squash & stretch, hurt recoil and the death
## dissolve. Wind-ups read through the pose (anticipation squash, raised weapon,
## charging magic) — no coloured rim.
## The per-enemy drawing lives in the biome files (art_*.gd).

const E := preload("enemy_painter.gd")
const WORLD_SCALE := 0.75   # same as the old AnimatedSprite2D scale

static var _p: EnemyPainter = null


## Build the animation input. st: idle | move | windup | attack | recover |
## hurt | die | air | dormant | wake | hidden | emerge | hang | gone
static func anim(st: String, t: float, dur: float, gt: float, ph: float = 0.0, mv: float = 0.0, sd: float = 0.0, vy: float = 0.0, air: bool = false) -> Dictionary:
	return {"st": st, "t": t, "k": clampf(t / maxf(dur, 0.001), 0.0, 1.0), "gt": gt, "ph": ph, "mv": mv, "sd": sd, "vy": vy, "air": air}


## Draw enemy `id` on canvas item `ci`. `zoom` = sheet px -> world px.
## `hang` = upside down under a ceiling `hang_h` px above the origin.
static func draw(ci: CanvasItem, id: String, a: Dictionary, facing: int, zoom: float = WORLD_SCALE, origin: Vector2 = Vector2.ZERO, hang: bool = false, hang_h: float = 64.0) -> void:
	if a.is_empty() or a.st == "gone" or not EnemyInfo.has_enemy(id):
		return
	if _p == null:
		_p = EnemyPainter.new()
	var p := _p
	var arch := EnemyInfo.arch(id)
	var f := -1.0 if facing < 0 else 1.0
	p.begin(ci, Transform2D(0.0, Vector2(zoom * f, zoom), 0.0, origin))
	if hang:
		p.tl(0.0, -hang_h / zoom)
		p.sc(1.0, -1.0)
	var q := squash(a, arch)
	var bb: Array = EnemyInfo.DATA[id]["bb"]
	var c := 0.0
	if arch == "flyer" or arch == "bomber":
		c = (float(bb[1]) + float(bb[3])) * 0.5
	if a.st == "die":
		var e := E.eout(a.k)
		p.alpha = 1.0 - E.sat((float(a.k) - 0.35) / 0.65)
		if arch == "flyer":
			p.tl(0.0, e * 6.0)
			p.rot(e * 0.9)
		elif arch != "slime" and arch != "bomber" and arch != "burrower":
			p.rot(-e * 0.35)
			p.sc(1.0 + e * 0.08, 1.0 - e * 0.22)
	p.tl(q[3], q[4] + c)
	p.rot(q[2])
	p.sc(q[0], q[1])
	p.tl(0.0, -c)
	_dispatch(id, p, a)
	if a.st == "die":
		p.alpha = 1.0
		p.setx(Transform2D(0.0, Vector2(zoom * f, zoom), 0.0, origin))
		_die_dust(p, id, a)
	p.end()


## [sx, sy, rot, dx, dy] — scale anchored at the feet (or the body centre for floaters)
static func squash(a: Dictionary, arch: String) -> Array:
	var sx := 1.0
	var sy := 1.0
	var r := 0.0
	var dx := 0.0
	var dy := 0.0
	var k: float = a.k
	var gt: float = a.gt
	var sd: float = a.sd
	match a.st:
		"idle", "dormant":
			var b := sin(gt * 2.6 + sd) * (0.006 if a.st == "dormant" else 0.016)
			sy = 1.0 + b
			sx = 1.0 - b * 0.6
		"move":
			var b := absf(sin(float(a.ph))) * 0.03 * float(a.mv)
			sy = 1.0 + b
			sx = 1.0 - b * 0.5
		"windup":
			var e := E.eout(k)
			if arch == "flyer":
				sx = 1.0 + 0.06 * e
				sy = 1.0 - 0.06 * e
				dy = -2.0 * e
				dx = -2.0 * e
			elif arch == "bomber":
				var w := sin(float(a.t) * (18.0 + 30.0 * k)) * 0.06 * (0.4 + k)
				sx = 1.0 + w + 0.08 * k
				sy = 1.0 - w + 0.05 * k
			else:
				sx = 1.0 + 0.07 * e
				sy = 1.0 - 0.09 * e
		"attack":
			var e := 1.0 - E.eout(k)
			if arch == "charger":
				sx = 1.12 - 0.04 * k
				sy = 0.92 + 0.03 * k
			elif arch == "flyer":
				sx = 1.0 + 0.12 * e
				sy = 1.0 - 0.08 * e
				r = 0.35 * sin(k * PI)
			elif arch == "brute":
				var imp := 1.0 - E.eout((k - 0.3) / 0.7) if k > 0.3 else 0.0
				sx = 1.0 + 0.1 * imp
				sy = 1.0 - 0.1 * imp
			else:
				sx = 1.0 + 0.09 * e
				sy = 1.0 - 0.05 * e
		"recover":
			var e := 1.0 - E.eio(k)
			if arch == "charger":
				sx = 1.0 - 0.06 * e
				sy = 1.0 + 0.05 * e
				r = -0.12 * e
			elif arch == "slime":
				sx = 1.0 + 0.32 * e
				sy = 1.0 - 0.3 * e
			else:
				sx = 1.0 + 0.03 * e
				sy = 1.0 - 0.03 * e
		"hurt":
			var e := 1.0 - E.eout(k)
			sx = 1.0 + 0.12 * e
			sy = 1.0 - 0.1 * e
			r = -0.14 * e
			dx = -2.5 * e
		"air":
			var s := clampf(-float(a.vy) / 900.0, -0.25, 0.3)
			sy = 1.0 + absf(s) * 0.7
			sx = 1.0 - absf(s) * 0.45
		"emerge":
			var e := E.eout(k)
			sy = 0.6 + 0.5 * e - 0.5 * maxf(0.0, e - 0.8)
			sx = 1.15 - 0.15 * e
	return [sx, sy, r, dx, dy]


## pixel-dust dissolve like the sheets' death rows
static func _die_dust(p: EnemyPainter, id: String, a: Dictionary) -> void:
	var pal := palette(id)
	var bb: Array = EnemyInfo.DATA[id]["bb"]
	var k: float = a.k
	for i in 22:
		var r1 := E.hr(i * 7.3 + 1.0)
		var r2 := E.hr(i * 3.7 + 2.0)
		var r3 := E.hr(i * 5.1 + 3.0)
		var x0 := lerpf(float(bb[0]) * 0.8, float(bb[2]) * 0.8, r1)
		var y0 := lerpf(float(bb[1]) * 0.9, 0.0, r2)
		var t := E.sat(k * 1.3 - r3 * 0.3)
		if t <= 0.0 or t >= 1.0:
			continue
		var s := (1.1 + r2 * 1.4) * (1.0 - t)
		p.dot(x0 + (r1 - 0.5) * 14.0 * t, y0 - (8.0 + r3 * 16.0) * t, s * 0.5, E.al(pal[i % pal.size()], 1.0 - t))


## [dark, mid, light] — death dust and a good blood_color (index 1)
static func palette(id: String) -> Array:
	var d := _pal_table(EnemyInfo.biome(id))
	if d.has(id):
		return d[id]
	return [Color("#403848"), Color("#706870"), Color("#a8a0a0")]


static func _pal_table(biome: String) -> Dictionary:
	match biome:
		"verdant_hills":
			return ArtVerdant.PAL
		"topsoil_caves":
			return ArtTopsoil.PAL
		"stonebeds":
			return ArtStone.PAL
		"crystal_caverns":
			return ArtCrystal.PAL
		"fungal_deeps":
			return ArtFungal.PAL
		"ash_halls":
			return ArtAsh.PAL
		"the_mouth":
			return ArtMouth.PAL
	return {}


static func _dispatch(id: String, p: EnemyPainter, a: Dictionary) -> void:
	match EnemyInfo.biome(id):
		"verdant_hills":
			ArtVerdant.draw(id, p, a)
		"topsoil_caves":
			ArtTopsoil.draw(id, p, a)
		"stonebeds":
			ArtStone.draw(id, p, a)
		"crystal_caverns":
			ArtCrystal.draw(id, p, a)
		"fungal_deeps":
			ArtFungal.draw(id, p, a)
		"ash_halls":
			ArtAsh.draw(id, p, a)
		"the_mouth":
			ArtMouth.draw(id, p, a)
