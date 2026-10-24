class_name EnemyProjectile
extends Projectile
## Ranged-enemy shots with real designs. Hits, piercing, walls and lifetime
## are untouched (all inherited from Projectile); this only adds the look:
## a drawn body per kind (arrow, bolt, bone, boulder, orb...), a particle
## trail for magic and thrown dust, and a small impact effect when it ends.
##
##   var p := EnemyProjectile.make(enemy_id, from, target, damage)
##   Combat.root().add_child(p)

const E := preload("enemy_painter.gd")

## speed (px/s), gravity, radius, spin (rad/s), magic, trail kind
const KINDS := {
	"arrow": {"speed": 470.0, "grav": 0.0, "r": 3.0, "spin": 0.0, "magic": false, "trail": "streak"},
	"fire_arrow": {"speed": 470.0, "grav": 0.0, "r": 3.0, "spin": 0.0, "magic": true, "trail": "embers"},
	"bolt": {"speed": 520.0, "grav": 0.0, "r": 3.0, "spin": 0.0, "magic": false, "trail": "streak"},
	"dart": {"speed": 520.0, "grav": 0.0, "r": 2.5, "spin": 0.0, "magic": true, "trail": "spores"},
	"bone": {"speed": 400.0, "grav": 320.0, "r": 4.0, "spin": 15.0, "magic": false, "trail": "dust"},
	"dagger": {"speed": 430.0, "grav": 160.0, "r": 3.5, "spin": 20.0, "magic": false, "trail": "soot"},
	"rock": {"speed": 420.0, "grav": 260.0, "r": 4.0, "spin": 9.0, "magic": true, "trail": "dust"},
	"boulder": {"speed": 380.0, "grav": 420.0, "r": 7.0, "spin": 6.0, "magic": false, "trail": "dust"},
	"puff": {"speed": 380.0, "grav": 300.0, "r": 4.5, "spin": 4.0, "magic": true, "trail": "spores"},
	"spore": {"speed": 400.0, "grav": 0.0, "r": 4.0, "spin": 3.0, "magic": true, "trail": "spores"},
	"shard": {"speed": 470.0, "grav": 0.0, "r": 3.5, "spin": 0.0, "magic": true, "trail": "sparkle"},
	"spin_shard": {"speed": 430.0, "grav": 220.0, "r": 3.5, "spin": 16.0, "magic": true, "trail": "sparkle"},
	"frost": {"speed": 460.0, "grav": 0.0, "r": 4.0, "spin": 0.0, "magic": true, "trail": "sparkle"},
	"orb": {"speed": 430.0, "grav": 0.0, "r": 4.0, "spin": 0.0, "magic": true, "trail": "swirl"},
	"fireball": {"speed": 430.0, "grav": 0.0, "r": 5.0, "spin": 0.0, "magic": true, "trail": "embers"},
	"bigfire": {"speed": 400.0, "grav": 0.0, "r": 7.0, "spin": 0.0, "magic": true, "trail": "embers"},
	"void": {"speed": 420.0, "grav": 0.0, "r": 4.5, "spin": 0.0, "magic": true, "trail": "wisps"},
	"sand": {"speed": 420.0, "grav": 0.0, "r": 4.5, "spin": 0.0, "magic": true, "trail": "sand"},
	"whirl": {"speed": 360.0, "grav": 0.0, "r": 5.0, "spin": 0.0, "magic": true, "trail": "embers"},
}

## enemy id -> [kind, tint]
const BY_ENEMY := {
	"hedge_hermit": ["orb", Color("#a8e080")], "moss_hood": ["orb", Color("#d8b060")], "bramble_archer": ["arrow", Color("#7a8a4a")],
	"waylayer": ["bolt", Color("#8a8a94")], "wandering_mage": ["orb", Color("#58a8ff")],
	"blind_prophet": ["orb", Color("#e0a050")], "bone_thrower": ["bone", Color("#e4d8c0")], "tunnel_scout": ["bolt", Color("#e8c060")],
	"bramble_shaman": ["orb", Color("#58e090")], "moldmask_crone": ["spore", Color("#8a9a48")],
	"geomancer": ["rock", Color("#c8b490")], "boulder_thrower": ["boulder", Color("#8a8680")], "quake_archer": ["arrow", Color("#a07050")],
	"shard_master": ["shard", Color("#7a5a90")], "dust_lord": ["sand", Color("#e0c8a0")],
	"crystal_mage": ["orb", Color("#b070e0")], "shard_thrower": ["spin_shard", Color("#a890e8")], "crystal_countess": ["frost", Color("#90d0f8")],
	"spore_priest": ["spore", Color("#98e858")], "mycelium_mage": ["spore", Color("#98e858")], "spore_thrower": ["puff", Color("#f0a060")],
	"cap_sniper": ["dart", Color("#a0d070")], "mycelium_prophet": ["spore", Color("#b8f080")],
	"ash_pilgrim": ["fireball", Color("#f08030")], "soot_stalker": ["dagger", Color("#5a5060")], "molten_archer": ["fire_arrow", Color("#f07a30")],
	"firewhirl_adept": ["whirl", Color("#f07830")], "fire_lord": ["bigfire", Color("#ff8a30")],
	"silent_archivist": ["void", Color("#c080f0")],
}

var kind := "orb"
var tint := Color.WHITE
var spin := 0.0
var magic := false
var trail_kind := ""
var _parts: Array = []      # [global pos, velocity, age, life, size, colour]
var _emit := 0.0
static var _pp: EnemyPainter = null


## Build a configured shot from `from` toward `target`. Lobbed kinds get a
## gravity arc that still lands on the target point.
static func make(enemy_id: String, from: Vector2, target: Vector2, dmg: int) -> EnemyProjectile:
	var p := EnemyProjectile.new()
	var spec: Array = BY_ENEMY.get(enemy_id, ["orb", Color(0.8, 0.6, 0.4)])
	p.configure(spec[0], spec[1])
	p.damage = dmg
	p.team = DamageInfo.Team.ENEMY
	var k: Dictionary = KINDS[p.kind]
	var spd: float = k["speed"]
	var to := target - from
	var dir := to.normalized()
	p.velocity = dir * spd
	if p.gravity > 0.0:
		# lift so the arc meets the target: vy -= g * T / 2, T = horizontal travel time
		var t := absf(to.x) / maxf(absf(p.velocity.x), 60.0)
		p.velocity.y -= p.gravity * minf(t, 1.2) * 0.5
	p.global_position = from
	return p


func configure(k: String, col: Color) -> void:
	kind = k if KINDS.has(k) else "orb"
	tint = col
	var spec: Dictionary = KINDS[kind]
	gravity = spec["grav"]
	radius = spec["r"]
	spin = spec["spin"]
	magic = spec["magic"]
	trail_kind = spec["trail"]
	color = col
	glow = false
	draw_trail = false
	sheet = null
	lifetime = 3.0
	quiet_burst = magic


func _ready() -> void:
	super._ready()
	expired.connect(_on_expired)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _dead:
		return
	# age + spawn trail particles (stored in global space)
	for i in range(_parts.size() - 1, -1, -1):
		var q: Array = _parts[i]
		q[2] += delta
		if q[2] >= q[3]:
			_parts.remove_at(i)
			continue
		q[0] += q[1] * delta
		if trail_kind == "embers" or trail_kind == "spores" or trail_kind == "wisps":
			q[1].y -= 30.0 * delta
		elif trail_kind == "dust" or trail_kind == "sand":
			q[1].y += 60.0 * delta
	_emit += delta * _rate()
	while _emit >= 1.0:
		_emit -= 1.0
		_spawn_part()


func _rate() -> float:
	match trail_kind:
		"streak":
			return 0.0
		"dust":
			return 18.0
		"soot":
			return 22.0
		"swirl", "sparkle":
			return 40.0
	return 34.0


func _spawn_part() -> void:
	var back := -velocity.normalized()
	var side := back.orthogonal()
	var j := Combat.rng.randf_range(-1.0, 1.0)
	var pos := global_position + back * radius + side * j * radius * 0.8
	var vel := back * Combat.rng.randf_range(10.0, 40.0) + side * j * 20.0
	var life := Combat.rng.randf_range(0.25, 0.5)
	var sz := Combat.rng.randf_range(0.7, 1.4) * maxf(radius * 0.32, 0.8)
	var col := tint
	match trail_kind:
		"embers":
			col = Color("#ffd27a") if Combat.rng.randf() < 0.4 else Color("#f07a30")
		"swirl", "sparkle":
			col = tint.lerp(Color.WHITE, Combat.rng.randf_range(0.2, 0.7))
		"dust", "sand":
			col = tint.darkened(0.15)
		"soot":
			col = Color(0.15, 0.13, 0.17, 0.8)
		"wisps":
			col = tint.lerp(Color(0.2, 0.05, 0.3), 0.4)
	_parts.append([pos, vel, 0.0, life, sz, col])


func _on_expired(at: Vector2, _exploded: bool, _reason: String) -> void:
	var fx := Impact.new()
	fx.kind = trail_kind
	fx.col = tint
	fx.magic = magic
	fx.size = radius
	fx.z_index = 26
	fx.z_as_relative = false
	var r := Combat.root()
	if r != null:
		r.add_child(fx)
		fx.global_position = at


func _draw() -> void:
	# trail particles (global -> local)
	for q in _parts:
		var k: float = q[2] / q[3]
		var lp := to_local(q[0])
		var col: Color = q[5]
		var s: float = q[4] * (1.0 - k)
		if trail_kind == "spores" or trail_kind == "swirl" or trail_kind == "wisps":
			draw_circle(lp, s, Color(col, col.a * (1.0 - k)))
		else:
			draw_rect(Rect2(lp - Vector2(s, s), Vector2(s, s) * 2.0), Color(col, col.a * (1.0 - k)))
	if _pp == null:
		_pp = EnemyPainter.new()
	_pp.begin(self, Transform2D.IDENTITY)
	_pp.olw = 0.8
	draw_body(_pp, kind, tint, age(), spin)
	_pp.olw = 1.0
	_pp.end()


## The projectile body pointing along +x (world px). Static so previews can
## draw exactly the same thing.
static func draw_body(p: EnemyPainter, k: String, col: Color, t: float, sp: float) -> void:
	var b := _shapes()
	if sp != 0.0:
		p.rot(t * sp)
	match k:
		"arrow", "fire_arrow":
			p.oline(E.V([-10, 0, 5, 0]), Color("#8a6a48"), 1.0)
			p.shf(b.ahead, Color("#c8ccd4"))
			p.shf(b.fl1, col)
			p.shf(b.fl2, col.darkened(0.25))
			if k == "fire_arrow":
				p.push()
				p.tl(7.0, 0)
				p.rot(PI * 0.5)
				RigFx.flame(p, 0, 0, 2.6, t, Color("#f07a30"))
				p.pop()
		"bolt":
			p.oline(E.V([-7, 0, 4, 0]), Color("#6a5040"), 1.6)
			p.shf(b.bhead, Color("#a8acb8"))
			p.shf(b.bfl, col)
		"dart":
			p.glow(0, 0, 5.0, col, 0.5)
			p.oline(E.V([-4, 0, 6, 0]), Color("#d8d0b8"), 0.6)
			p.shp(b.tuft, col)
		"bone":
			p.shf(b.boneS, col)
			for q in [[-4.6, -1.1], [-4.6, 1.1], [4.6, -1.1], [4.6, 1.1]]:
				p.circ(q[0], q[1], 1.5, col, true)
		"dagger":
			p.shf(b.dhandle, Color("#2a2228"))
			p.shp(b.dblade, col.lightened(0.3))
		"rock":
			p.shp(b.rockS, col)
		"boulder":
			p.shp(b.boulderS, col)
			p.line(E.V([-3, -2, 0, 0, -1, 3]), col.darkened(0.4), 0.7)
		"puff":
			p.shp(b.puffS, col)
			p.circ(-1.2, -1.4, 1.1, col.lightened(0.45))
		"spore":
			p.glow(0, 0, 7.0, col, 0.6)
			p.shp(b.sporeS, col)
			for i in 5:
				var q := t * 3.0 + TAU * i / 5.0
				p.circ(cos(q) * 4.6, sin(q) * 4.6, 0.6, col.lightened(0.4))
		"shard", "spin_shard":
			p.glow(0, 0, 6.0, col, 0.5)
			p.shp(b.shardS, col)
			p.shf(b.shardH, col.darkened(0.3), false)
			p.seg(-3.0, -0.6, 3.0, -0.6, Color(1, 1, 1, 0.8), 0.5)
		"frost":
			p.glow(0, 0, 8.0, col, 0.7)
			p.shp(b.frostS, col.lightened(0.2))
			p.shf(b.frostH, col.darkened(0.15), false)
		"orb":
			var pu := 0.85 + 0.15 * sin(t * 18.0)
			p.glow(0, 0, 9.0 * pu, col, 0.9)
			p.circ(0, 0, 4.0, col)
			p.circ(0, 0, 2.6, col.lightened(0.5))
			p.circ(0.8, -0.8, 1.0, Color(1, 1, 1, 0.95))
			p.arc(Vector2.ZERO, 5.6, t * 9.0, t * 9.0 + 2.2, 10, Color(col.lightened(0.4), 0.8), 0.8)
		"fireball", "bigfire":
			var r := 5.0 if k == "fireball" else 8.0
			p.glow(0, 0, r * 2.0, Color("#ff8030"), 0.8)
			p.push()
			p.rot(-PI * 0.5)
			RigFx.flame(p, 0, r * 0.6, r * 1.1, t, Color("#e8502a"))
			p.pop()
			p.circ(0, 0, r * 0.75, Color("#f8902e"))
			p.circ(0.6, 0, r * 0.45, Color("#ffe08a"))
		"void":
			p.glow(0, 0, 10.0, col, 0.8)
			p.circ(0, 0, 4.4, Color("#1a0828"))
			p.arc(Vector2.ZERO, 4.4, 0.0, TAU, 16, col, 1.2)
			p.arc(Vector2.ZERO, 6.2, -t * 7.0, -t * 7.0 + 2.6, 10, Color(col, 0.7), 0.8)
			p.circ(-0.6, -0.8, 1.0, col.lightened(0.5))
		"sand":
			p.glow(0, 0, 7.0, col, 0.5)
			p.shp(b.sandS, col)
			p.arc(Vector2.ZERO, 3.0, t * 12.0, t * 12.0 + 3.0, 10, col.darkened(0.3), 0.8)
		"whirl":
			p.rot(-PI * 0.5)
			p.tl(5.0, 0)
			p.rot(PI * 0.5)
			RigFx.fire_whirl(p, 0, 4.0, t, col)


static func _shapes() -> Dictionary:
	if E.has(&"proj"):
		return E.get_(&"proj")
	var b := {
		"ahead": E.flat(E.V([4, -1.8, 8, 0, 4, 1.8])),
		"fl1": E.flat(E.V([-10, 0, -7, -2.4, -5.5, -2.2, -7.5, 0])),
		"fl2": E.flat(E.V([-10, 0, -7.5, 0, -5.5, 2.2, -7, 2.4])),
		"bhead": E.flat(E.V([3, -2.2, 7, 0, 3, 2.2])),
		"bfl": E.flat(E.V([-7, -2, -4, 0, -7, 2, -6, 0])),
		"tuft": E.prep(E.S([-4, 0, -6, -2, -8, 0, -6, 2], 1)),
		"boneS": E.flat(E.capP(-4.6, 0, 4.6, 0, 1.0, 1.0, 5)),
		"dhandle": E.flat(E.capP(-5, 0, -1, 0, 0.9, 0.9, 4)),
		"dblade": E.prep(E.S([-1, -1.2, 5, -1, 7.5, 0, 5, 1, -1, 1.2], 1)),
		"rockS": E.prep(E.lumpP(0, 0, 3.6, 3.2, 8, 0.2, 13)),
		"boulderS": E.prep(E.lumpP(0, 0, 7, 6.2, 10, 0.18, 7)),
		"puffS": E.prep(E.ellP(0, 0, 4.4, 4.2, 0, 16)),
		"sporeS": E.prep(E.lumpP(0, 0, 3.8, 3.6, 9, 0.18, 4)),
		"shardS": E.prep(E.V([-5, -1.6, 2, -2.2, 7, 0, 2, 2.2, -5, 1.6])),
		"shardH": E.flat(E.V([-5, 0, 7, 0, 2, 2.2, -5, 1.6])),
		"frostS": E.prep(E.V([-6, 0, -1, -2.6, 7, 0, -1, 2.6])),
		"frostH": E.flat(E.V([-6, 0, 7, 0, -1, 2.6])),
		"sandS": E.prep(E.lumpP(0, 0, 4.2, 4.0, 9, 0.15, 9)),
	}
	E.put(&"proj", b)
	return b


## short-lived impact: magic pops a ring of sparks, physical shots puff dust
class Impact extends Node2D:
	var kind := ""
	var col := Color.WHITE
	var magic := false
	var size := 4.0
	var t := 0.0
	var dur := 0.32

	func _process(d: float) -> void:
		t += d
		if t >= dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k := t / dur
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		if magic:
			draw_circle(Vector2.ZERO, size * (1.0 + 2.0 * e), Color(col, 0.35 * (1.0 - k)))
			draw_arc(Vector2.ZERO, size * (1.2 + 2.6 * e), 0.0, TAU, 20, Color(col.lightened(0.4), 1.0 - k), 1.4 * (1.0 - k) + 0.4, true)
			for i in 8:
				var a := TAU * i / 8.0 + 0.3
				var r := size * (1.0 + 3.2 * e)
				draw_rect(Rect2(Vector2(cos(a), sin(a)) * r - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(col.lightened(0.5), 1.0 - k))
		else:
			for i in 5:
				var a := PI + PI * i / 4.0
				var r := size * (0.8 + 1.8 * e)
				draw_circle(Vector2(cos(a), sin(a) * 0.5) * r, size * 0.45 * (1.0 - k), Color(0.75, 0.7, 0.62, 0.6 * (1.0 - k)))
