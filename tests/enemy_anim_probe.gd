extends SceneTree

# Checks every enemy animation sheet listed in data/enemy_sheets.json:
# the PNG loads, its size matches rows x frames x cell, every animation
# builds into SpriteFrames with the right frame count and durations,
# and every frame that should show the enemy actually has pixels in it.
# Run headless: godot --headless -s res://tests/enemy_anim_probe.gd

const ARCH_ROWS := {
	"slime": ["idle", "crouch", "hop", "land", "hurt", "die", "spawn"],
	"brawler": ["idle", "walk", "windup", "strike", "recover", "hurt", "die"],
	"ranged": ["idle", "walk", "aim", "release", "hurt", "die"],
	"charger": ["idle", "run", "telegraph", "dash", "skid", "hurt", "die"],
	"brute": ["idle", "walk", "windup", "slam", "recover", "flinch", "die", "roar"],
	"flyer": ["fly", "telegraph", "swoop", "hurt", "die"],
	"burrower": ["emerge", "exposed", "bite", "submerge", "mound", "rumble", "hurt", "die"],
	"sentinel": ["dormant", "wake", "watch", "telegraph", "attack", "hurt", "die", "disguise"],
	"summoner": ["idle", "walk", "channel", "release", "panic", "hurt", "die"],
	"bomber": ["move", "arm", "fizzle", "hurt"],
}
const CELLS := {"S": 32, "M": 48, "L": 64, "XL": 96, "BOSS": 128}
const EXPECTED_ENEMIES := 113

var _pass := 0
var _fail := 0


func _check(ok: bool, msg: String) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: ", msg)


func _initialize() -> void:
	var idx := EnemySpriteFrames.index()
	_check(idx.size() == EXPECTED_ENEMIES, "index has %d enemies, expected %d" % [idx.size(), EXPECTED_ENEMIES])
	var total_frames := 0
	var bad_frames := 0
	for id: String in idx:
		var e: Dictionary = idx[id]
		var cell: int = int(e["cell"][0])
		_check(CELLS.get(e["size_class"], -1) == cell, "%s cell %d matches size class %s" % [id, cell, e["size_class"]])
		var img := Image.load_from_file(ProjectSettings.globalize_path(e["sheet"]))
		_check(img != null, "%s sheet loads" % id)
		if img == null:
			continue
		var rows: Array = e["rows"]
		var max_f := 0
		for r: Dictionary in rows:
			max_f = maxi(max_f, int(r["frames"]))
		_check(img.get_width() == max_f * cell and img.get_height() == rows.size() * cell,
			"%s sheet is %dx%d, expected %dx%d" % [id, img.get_width(), img.get_height(), max_f * cell, rows.size() * cell])
		var names: Array = rows.map(func(r): return r["name"])
		for need: String in ARCH_ROWS[e["archetype"]]:
			_check(need in names, "%s has row '%s'" % [id, need])
		var pv: Array = e["pivot"]
		_check(int(pv[0]) > 0 and int(pv[0]) < cell and int(pv[1]) == cell - 1, "%s pivot %s is bottom-centre" % [id, pv])
		var sf := EnemySpriteFrames.build(id)
		_check(sf != null, "%s builds SpriteFrames" % id)
		if sf == null:
			continue
		for r: Dictionary in rows:
			var anim: String = r["name"]
			var n: int = int(r["frames"])
			_check(sf.has_animation(anim) and sf.get_frame_count(anim) == n, "%s/%s has %d frames" % [id, anim, n])
			var durs: Array = r["durations"]
			for i in n:
				total_frames += 1
				if not is_equal_approx(sf.get_frame_duration(anim, i), float(durs[i])):
					bad_frames += 1
				# Only the last fade-out frames of a death or the ground-only burrow rows may be nearly empty.
				var region := Rect2i(i * cell, int(r["row"]) * cell, cell, cell)
				var used := img.get_region(region).get_used_rect()
				var may_be_sparse: bool = anim in ["die", "rumble", "mound", "fizzle"] or (anim == "submerge" and i == n - 1)
				if not may_be_sparse and used.size.x * used.size.y < 16:
					bad_frames += 1
					print("FAIL: empty frame %s/%s/%d" % [id, anim, i])
	_check(bad_frames == 0, "all %d frames have content and durations" % total_frames)
	print("enemies=%d frames=%d" % [idx.size(), total_frames])
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
