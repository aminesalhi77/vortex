class_name KenneyTileset
extends RefCounted

const DIR := "res://assets/tiles/kenney/"
const SPRITE_W := 132
const SCALE := 64.0 / 132.0	  # 0.4848

var tiles: Array = []	# index → Texture2D

func _init() -> void:
	_load_all()
	print("[Kenney] loaded %d tiles" % tiles.size())

func _load_all() -> void:
	tiles.resize(128)
	for i in 128:
		var fname := "landscapeTiles_%03d.png" % i
		var path := DIR + fname
		if ResourceLoader.exists(path):
			tiles[i] = load(path)

func get_tile(idx: int) -> Texture2D:
	if idx < 0 or idx >= tiles.size():
		return null
	return tiles[idx]