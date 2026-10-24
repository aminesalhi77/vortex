extends Node2D
## Enemy preview gallery — every enemy drawn by EnemyArt, cycling through its
## states with the real AI timings. Drop enemy_preview.tscn in and run it (F6).
##
##   Left / Right   previous / next biome page
##   0              auto-cycle states        1..7  pin idle, move, windup, attack, recover, hurt, die
##   Space          pause                    F     flip facing
##   + / -          speed
## Headless renders: godot --path . res://scenes/enemy_preview.tscn -- --biome=ash_halls --pin=attack

const BIOMES := [
	["verdant_hills", "Verdant Hills", Color("#7fae5a")], ["topsoil_caves", "Topsoil Caves", Color("#b08a5a")],
	["stonebeds", "Stonebeds", Color("#a09a8a")], ["crystal_caverns", "Crystal Caverns", Color("#7ad0e8")],
	["fungal_deeps", "Fungal Deeps", Color("#b6d070")], ["ash_halls", "Ash Halls", Color("#f08040")],
	["the_mouth", "The Mouth", Color("#b090f0")], ["_projectiles", "Projectiles & magic", Color("#f0c060")],
]
## state sequences per archetype; durations are the .gd constants
const SEQ := {
	"brawler": [["idle", 1.3], ["move", 1.6], ["windup", 0.36], ["attack", 0.18], ["recover", 0.24], ["idle", 0.5], ["hurt", 0.25], ["idle", 0.4], ["die", 0.72], ["gone", 0.35]],
	"charger": [["idle", 1.3], ["move", 1.4], ["windup", 0.36], ["attack", 0.55], ["recover", 0.3], ["idle", 0.4], ["hurt", 0.2], ["idle", 0.4], ["die", 0.72], ["gone", 0.35]],
	"brute": [["idle", 1.3], ["move", 1.8], ["windup", 0.5], ["attack", 0.25], ["recover", 0.35], ["idle", 0.4], ["hurt", 0.25], ["idle", 0.3], ["die", 0.96], ["gone", 0.35]],
	"ranged": [["idle", 1.1], ["move", 1.4], ["windup", 0.35], ["attack", 0.2], ["recover", 0.4], ["idle", 0.4], ["hurt", 0.25], ["idle", 0.3], ["die", 0.72], ["gone", 0.35]],
	"summoner": [["idle", 1.1], ["move", 1.4], ["windup", 0.5], ["attack", 0.16], ["recover", 0.5], ["idle", 0.3], ["hurt", 0.25], ["idle", 0.3], ["die", 0.72], ["gone", 0.35]],
	"flyer": [["move", 1.8], ["windup", 0.24], ["attack", 0.5], ["recover", 0.5], ["move", 0.6], ["hurt", 0.2], ["move", 0.4], ["die", 0.72], ["gone", 0.35]],
	"sentinel": [["dormant", 1.4], ["wake", 0.48], ["idle", 1.0], ["windup", 0.3], ["attack", 0.15], ["recover", 0.65], ["hurt", 0.2], ["idle", 0.4], ["die", 0.72], ["gone", 0.35]],
	"bomber": [["move", 1.8], ["hurt", 0.2], ["move", 0.8], ["windup", 0.8], ["die", 0.36], ["gone", 0.5]],
	"burrower": [["hidden", 1.0], ["emerge", 0.4], ["idle", 0.7], ["windup", 0.3], ["attack", 0.15], ["recover", 0.4], ["hidden", 0.5], ["emerge", 0.4], ["hurt", 0.2], ["idle", 0.3], ["die", 0.72], ["gone", 0.35]],
	"slime": [["idle", 0.9], ["windup", 0.25], ["air", 0.62], ["recover", 0.2], ["idle", 0.5], ["hurt", 0.2], ["idle", 0.3], ["die", 0.72], ["gone", 0.35]],
}
const ROWNAME := {
	"brawler": {"move": "walk", "attack": "strike"}, "brute": {"move": "walk", "attack": "slam", "hurt": "flinch"},
	"charger": {"move": "run", "windup": "telegraph", "attack": "dash", "recover": "skid"},
	"ranged": {"move": "walk", "windup": "aim", "attack": "release", "recover": "reload"},
	"summoner": {"move": "walk", "windup": "channel", "attack": "release", "recover": "cooldown"},
	"flyer": {"move": "fly", "windup": "telegraph", "attack": "swoop", "recover": "return"},
	"sentinel": {"idle": "watch", "recover": "cooldown"}, "bomber": {"windup": "arm (fuse)", "die": "blast"},
	"burrower": {"hidden": "travel", "idle": "exposed", "attack": "bite", "recover": "submerge"},
	"slime": {"windup": "crouch", "air": "hop", "recover": "land"},
}
const PINS := ["auto", "idle", "move", "windup", "attack", "recover", "hurt", "die"]

var biome_i := 0
var pin := "auto"
var speed := 1.0
var paused := false
var face := 1
var time := 0.0
var _cards: Array = []
var _font: Font


## projectile page: the shooter loops aim -> release while real EnemyProjectile
## nodes fly out of it (same node the Ranged script spawns in game)
class ProjCard extends Node2D:
	var id := ""
	var size := Vector2.ZERO
	var zoom := 2.0
	var gal: Node2D = null
	var layer: Node2D = null
	var t := 0.0
	var fired := false
	var a: Dictionary = {}

	func _ready() -> void:
		a = EnemyArt.anim("idle", 0.0, 1.0, t)
		layer = Node2D.new()
		layer.scale = Vector2(zoom / 0.75, zoom / 0.75)
		add_child(layer)

	func step(d: float) -> void:
		t += d
		var cyc := fmod(t, 1.6)
		if cyc < 0.35:
			a = EnemyArt.anim("windup", cyc, 0.35, t)
			fired = false
		elif cyc < 0.55:
			a = EnemyArt.anim("attack", cyc - 0.35, 0.2, t)
			if not fired:
				fired = true
				var from := global_position + Vector2(size.x * 0.32, size.y - 70.0)
				var to := from + Vector2(400.0, 0.0)
				var pr := EnemyProjectile.make(id, from, to, 0)
				pr.hits_tiles = false
				# burst inside this card: global px travelled = speed * lifetime
				pr.lifetime = clampf(size.x * 0.58 / maxf(absf(pr.velocity.x), 60.0), 0.15, 0.6)
				layer.add_child(pr)
				pr.global_position = from
		elif cyc < 0.95:
			a = EnemyArt.anim("recover", cyc - 0.55, 0.4, t)
		else:
			a = EnemyArt.anim("idle", cyc - 0.95, 1.0, t)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(0.14, 0.145, 0.185))
		var gy := size.y - 34.0
		draw_line(Vector2(16, gy + 0.5), Vector2(size.x - 16, gy + 0.5), Color(1, 1, 1, 0.07), 1.0)
		EnemyArt.draw(self, id, a, 1, zoom, Vector2(size.x * 0.2, gy))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var spec: Array = EnemyProjectile.BY_ENEMY[id]
		draw_string(gal._font, Vector2(14, size.y - 14), id.replace("_", " "), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.92, 0.9, 0.86))
		draw_string(gal._font, Vector2(14, size.y - 14), String(spec[0]).replace("_", " "), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 28.0, 13, Color(0.94, 0.75, 0.38))


class Card extends Node2D:
	var id := ""
	var arch := ""
	var size := Vector2.ZERO
	var zoom := 3.0
	var off := 0.0
	var gal: Node2D = null
	var a: Dictionary = {}
	var stage := Vector2.ZERO
	var label := ""

	func _draw() -> void:
		var bg := Color(0.14, 0.145, 0.185)
		draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), bg)
		draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(0.2, 0.21, 0.26), false, 1.0)
		var gy := size.y - 34.0
		var bb: Array = EnemyInfo.DATA[id]["bb"]
		var sw := maxf(14.0, (float(bb[2]) - float(bb[0])) * zoom * 0.42)
		var sh := 0.25 if arch == "flyer" else 1.0
		draw_set_transform(Vector2(size.x * 0.5, gy + 1.0), 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, sw, Color(0, 0, 0, 0.22 * sh))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_line(Vector2(16, gy + 0.5), Vector2(size.x - 16, gy + 0.5), Color(1, 1, 1, 0.07), 1.0)
		var o := Vector2(size.x * 0.5, gy) + stage * zoom
		EnemyArt.draw(self, id, a, gal.face, zoom, o)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var f: Font = gal._font
		draw_string(f, Vector2(14, size.y - 14), id.replace("_", " "), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.92, 0.9, 0.86))
		draw_string(f, Vector2(14, size.y - 14), label, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 28.0, 13, Color(0.6, 0.62, 0.7))
		draw_string(f, Vector2(14, 24), arch + " · " + String(EnemyInfo.DATA[id]["size"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.94, 0.75, 0.38))


func _ready() -> void:
	_font = ThemeDB.fallback_font
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--biome="):
			var want := arg.substr(8)
			for i in BIOMES.size():
				if BIOMES[i][0] == want:
					biome_i = i
		elif arg.begins_with("--pin="):
			pin = arg.substr(6)
		elif arg.begins_with("--t0="):
			time = float(arg.substr(5))
	_layout()


func _layout() -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	if BIOMES[biome_i][0] == "_projectiles":
		_layout_proj()
		return
	var ids := EnemyInfo.ids_in(BIOMES[biome_i][0])
	var vs := get_viewport_rect().size
	var top := 64.0
	var n := ids.size()
	var cols := 6 if n > 15 else 5
	var rows := int(ceil(float(n) / cols))
	var cw := vs.x / cols
	var ch := (vs.y - top) / rows
	for i in n:
		var c := Card.new()
		c.id = ids[i]
		c.arch = EnemyInfo.arch(c.id)
		c.gal = self
		c.size = Vector2(cw, ch)
		c.position = Vector2((i % cols) * cw, top + (i / cols) * ch)
		var bb: Array = EnemyInfo.DATA[c.id]["bb"]
		var bw := float(bb[2]) - float(bb[0]) + 8.0
		var bh := float(bb[3]) - float(bb[1]) + 6.0
		c.zoom = minf(minf((ch - 70.0) / bh, (cw - 30.0) / bw), 5.0)
		c.off = EnemyPainter.hr(i * 1.37) * 7.0
		add_child(c)
		_cards.append(c)


func _layout_proj() -> void:
	var ids: Array = EnemyProjectile.BY_ENEMY.keys()
	var vs := get_viewport_rect().size
	var top := 64.0
	var cols := 6
	var rows := int(ceil(float(ids.size()) / cols))
	var cw := vs.x / cols
	var ch := (vs.y - top) / rows
	for i in ids.size():
		var c := ProjCard.new()
		c.id = ids[i]
		c.gal = self
		c.size = Vector2(cw, ch)
		c.position = Vector2((i % cols) * cw, top + (i / cols) * ch)
		var bb: Array = EnemyInfo.DATA[c.id]["bb"]
		c.zoom = minf((ch - 60.0) / (float(bb[3]) - float(bb[1]) + 6.0), 2.4)
		c.t = EnemyPainter.hr(i * 1.7) * 1.6
		add_child(c)
		_cards.append(c)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed:
		match ev.keycode:
			KEY_RIGHT:
				biome_i = (biome_i + 1) % BIOMES.size()
				_layout()
			KEY_LEFT:
				biome_i = (biome_i + BIOMES.size() - 1) % BIOMES.size()
				_layout()
			KEY_SPACE:
				paused = not paused
			KEY_F:
				face = -face
			KEY_EQUAL, KEY_KP_ADD:
				speed = minf(speed + 0.25, 2.0)
			KEY_MINUS, KEY_KP_SUBTRACT:
				speed = maxf(speed - 0.25, 0.25)
			_:
				var d: int = ev.keycode - KEY_0
				if d >= 0 and d < PINS.size():
					pin = PINS[d]


func _process(delta: float) -> void:
	if not paused:
		time += delta * speed
	for c in _cards:
		if c is ProjCard:
			if not paused:
				c.step(delta * speed)
			continue
		var r := state_for(c.arch, time + c.off)
		c.a = r[0]
		c.stage = r[1]
		c.label = ROWNAME.get(c.arch, {}).get(c.a.st, c.a.st)
		c.queue_redraw()
	queue_redraw()


func _draw() -> void:
	var vs := get_viewport_rect().size
	var b: Array = BIOMES[biome_i]
	draw_rect(Rect2(0, 0, vs.x, 56), Color(0.1, 0.105, 0.135))
	draw_rect(Rect2(18, 20, 14, 14), b[2])
	draw_string(_font, Vector2(42, 34), String(b[1]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.93, 0.91, 0.87))
	var info := "%d enemies   ·   state: %s   ·   speed %.2fx   ·   ←/→ biome  0-7 state  F flip  space pause" % [_cards.size(), pin, speed]
	draw_string(_font, Vector2(260, 34), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.56, 0.58, 0.64))


## [anim Dictionary, stage offset (sheet px)] for an archetype at time t
func state_for(arch: String, t: float) -> Array:
	var seq: Array = SEQ.get(arch, SEQ["brawler"])
	var st := "idle"
	var tt := 0.0
	var dur := 1.0
	if pin != "auto":
		st = pin
		for e in seq:
			if e[0] == pin:
				dur = e[1]
		if arch == "sentinel" and pin == "move":
			st = "idle"
		var loop := 1e9 if (pin == "idle" or pin == "move") else dur + 0.45
		tt = fmod(t, loop)
		if tt > dur:
			st = "gone" if pin == "die" else "idle"
			tt -= dur
	else:
		var tot := 0.0
		for e in seq:
			tot += e[1]
		tt = fmod(t, tot)
		for e in seq:
			if tt < e[1]:
				st = e[0]
				dur = e[1]
				break
			tt -= e[1]
	var rate := 13.0 if arch == "charger" else (6.5 if arch == "brute" else 8.5)
	var mv := 1.0 if st == "move" else 0.0
	var a := EnemyArt.anim(st, tt, dur, t * 1.0, t * rate, mv, fmod(t, 7.0) * 0.0)
	var stage := Vector2.ZERO
	if st == "air":
		var vy0 := -290.0
		a.vy = vy0 + 900.0 * tt
		a.air = true
		stage.y = (vy0 * tt + 450.0 * tt * tt) / 0.75
	if arch == "flyer":
		stage.y = -sin(t * 2.4) * 2.5
		if st == "attack":
			var e := sin(float(a.k) * PI)
			stage += Vector2(10.0 * e, 8.0 * e)
	if arch == "charger" and st == "attack":
		stage.x = -4.0 + 10.0 * EnemyPainter.eout(a.k)
	if arch == "charger" and st == "recover":
		stage.x = 6.0 - 6.0 * EnemyPainter.eio(a.k)
	return [a, stage]
