extends Node2D
## Harness stand-in for VortexPlayer: origin at the feet, 14x26 box, gravity +
## tile collision through Combat.move_box, a tiny inventory and set_held().
## Not shipped to the game.

const HALF_W := 7.0
const BODY_H := 26.0

class MockInventory extends RefCounted:
	const AREA_HOTBAR := 1
	var hotbar: Array = []
	var selected: int = 0
	var items: Dictionary = {}

	func _init() -> void:
		hotbar.resize(10)

	func set_slot(_area: int, i: int, data: Variant) -> void:
		hotbar[i] = data

	func select_hotbar(i: int) -> void:
		selected = i

	func get_hotbar_selected() -> Variant:
		return hotbar[selected]

	func add_item(id: String, count: int) -> int:
		items[id] = int(items.get(id, 0)) + count
		return 0

var velocity: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var walk_dir: float = 0.0
var inventory := MockInventory.new()
var held_id: String = ""
var held_swinging: bool = false


func set_tile_pos(p: Vector2) -> void:
	position = Vector2(p.x * 16.0, -p.y * 16.0 - 0.5)


func get_tile_pos() -> Vector2:
	return Vector2(position.x / 16.0, ceilf(-(position.y + 1.5) / 16.0))


func set_held(item_id: String, swinging: bool) -> void:
	held_id = item_id
	held_swinging = swinging


func _physics_process(delta: float) -> void:
	velocity.x = move_toward(velocity.x, walk_dir * 150.0, 1400.0 * delta)
	velocity.y = minf(velocity.y + 1400.0 * delta, 900.0)
	var combat: Node = get_tree().root.get_node("Combat")
	var r := Rect2(global_position - Vector2(HALF_W, BODY_H), Vector2(HALF_W * 2.0, BODY_H))
	var res: Dictionary = combat.call("move_box", r, velocity, delta)
	var nr: Rect2 = res["rect"]
	global_position = Vector2(nr.position.x + HALF_W, nr.end.y)
	velocity = res["vel"]


func _draw() -> void:
	draw_rect(Rect2(-HALF_W, -BODY_H, HALF_W * 2.0, BODY_H), Color(0.85, 0.3, 0.3))
	draw_rect(Rect2(-5, -BODY_H + 2, 10, 8), Color(0.95, 0.8, 0.65))
