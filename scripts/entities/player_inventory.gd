class_name PlayerInventory
extends RefCounted

# 40-slot inventory + 10-slot hotbar. A slot is { "item_id": String, "count": int }
# or null. Emits `changed` after every mutation so UI can refresh.

signal changed

const INV_SIZE := 40
const HOTBAR_SIZE := 10
const AREA_INV := 0
const AREA_HOTBAR := 1

var slots: Array = []
var hotbar: Array = []
var selected: int = 0

# Item ids the player has held at least once this session. Drives recipe
# discovery; not persisted (Phase 20 owns save/load).
var discovered_items: Dictionary = {}


func _init() -> void:
	slots.resize(INV_SIZE)
	slots.fill(null)
	hotbar.resize(HOTBAR_SIZE)
	hotbar.fill(null)


# ============================================================
#	Raw slot access
# ============================================================

func get_slot(area: int, index: int) -> Variant:
	var list: Array = _list(area)
	if index < 0 or index >= list.size():
		return null
	return list[index]


func set_slot(area: int, index: int, data: Variant) -> void:
	_put(area, index, data)
	changed.emit()


func get_hotbar_selected() -> Variant:
	return get_slot(AREA_HOTBAR, selected)


func select_hotbar(index: int) -> void:
	var clamped: int = clampi(index, 0, HOTBAR_SIZE - 1)
	if clamped == selected:
		return
	selected = clamped
	changed.emit()


# ============================================================
#	Adding / removing
# ============================================================

# Returns the amount that did NOT fit.
func add_item(item_id: String, count: int = 1) -> int:
	if item_id.is_empty() or count <= 0:
		return 0
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null:
		push_warning("[Vortex] unknown item id: %s" % item_id)
		return count
	var max_stack: int = def.stack_size
	var left: int = count

	for area: Array in _areas():
		for i in range(area.size()):
			if left <= 0:
				break
			var data: Variant = area[i]
			if data == null:
				continue
			var stack: Dictionary = data
			if str(stack.get("item_id", "")) != item_id:
				continue
			var have: int = int(stack.get("count", 0))
			if have >= max_stack:
				continue
			var moved: int = mini(max_stack - have, left)
			stack["count"] = have + moved
			left -= moved

	for area: Array in _areas():
		for i in range(area.size()):
			if left <= 0:
				break
			if area[i] != null:
				continue
			area[i] = {"item_id": item_id, "count": mini(left, max_stack)}
			left -= int((area[i] as Dictionary)["count"])

	if left != count:
		discovered_items[item_id] = true
		changed.emit()
	return left


# Total units of an item held across the inventory and the hotbar.
func count_item(item_id: String) -> int:
	if item_id.is_empty():
		return 0
	var total: int = 0
	for area: Array in _areas():
		for i in range(area.size()):
			var data: Variant = area[i]
			if data == null:
				continue
			var stack: Dictionary = data
			if str(stack.get("item_id", "")) == item_id:
				total += int(stack.get("count", 0))
	return total


# Returns the amount actually removed.
func remove_item(item_id: String, count: int = 1) -> int:
	if item_id.is_empty() or count <= 0:
		return 0
	var removed: int = 0
	for area: Array in _areas():
		for i in range(area.size()):
			if removed >= count:
				break
			var data: Variant = area[i]
			if data == null:
				continue
			var stack: Dictionary = data
			if str(stack.get("item_id", "")) != item_id:
				continue
			var have: int = int(stack.get("count", 0))
			var take: int = mini(have, count - removed)
			removed += take
			if take >= have:
				area[i] = null
			else:
				stack["count"] = have - take
	if removed > 0:
		changed.emit()
	return removed


# Moves half the stack into the first empty inventory slot.
func split_stack(area: int, index: int) -> bool:
	var data: Variant = get_slot(area, index)
	if data == null:
		return false
	var stack: Dictionary = data
	var have: int = int(stack.get("count", 0))
	if have < 2:
		return false
	var half: int = int(floor(float(have) * 0.5))
	for i in range(INV_SIZE):
		if slots[i] != null:
			continue
		slots[i] = {"item_id": str(stack.get("item_id", "")), "count": half}
		stack["count"] = have - half
		changed.emit()
		return true
	return false


# Same split, but the half is removed from the slot and RETURNED instead of
# being parked in the first empty slot. The UI cursor uses this for a
# right-click: the split half rides the cursor, the rest stays put. Returns
# null when there is nothing to split (empty slot, or a stack of one).
func take_half(area: int, index: int) -> Variant:
	var data: Variant = get_slot(area, index)
	if data == null:
		return null
	var stack: Dictionary = data
	var have: int = int(stack.get("count", 0))
	if have < 2:
		return null
	var half: int = int(floor(float(have) * 0.5))
	stack["count"] = have - half
	changed.emit()
	return {"item_id": str(stack.get("item_id", "")), "count": half}


# Removes one unit from the selected hotbar slot and returns it, or null.
func drop_from_hotbar() -> Variant:
	var data: Variant = get_hotbar_selected()
	if data == null:
		return null
	var stack: Dictionary = data
	var item_id: String = str(stack.get("item_id", ""))
	if item_id.is_empty():
		return null
	var have: int = int(stack.get("count", 0))
	if have <= 1:
		hotbar[selected] = null
	else:
		stack["count"] = have - 1
	changed.emit()
	return {"item_id": item_id, "count": 1}


# ============================================================
#	Drag and drop
# ============================================================

# Removes the whole stack from a slot and hands it to the caller, leaving the
# slot empty. The cursor in InventoryUI holds this stack between two clicks, so
# the pick-up has to be a take, not a copy. Returns null for an empty slot.
func take_stack(area: int, index: int) -> Variant:
	var data: Variant = get_slot(area, index)
	if data == null:
		return null
	_put(area, index, null)
	changed.emit()
	return data


# Puts a stack the cursor is carrying into a slot. Same item merges up to the
# stack limit and returns whatever did not fit (which the cursor keeps holding);
# a different item, or a full stack of the same one, swaps and returns the
# stack that was in the slot.
# This is the inverse of take_stack() and the one entry point the UI needs:
# merge, swap and plain-place all fall out of the same call.
func place_stack(area: int, index: int, stack: Variant) -> Variant:
	if stack == null:
		return null
	var src: Dictionary = stack
	var dst: Variant = get_slot(area, index)

	if dst == null:
		_put(area, index, src)
		changed.emit()
		return null

	var target: Dictionary = dst
	if str(target.get("item_id", "")) == str(src.get("item_id", "")):
		var def: ItemDef = ItemRegistry.get_item(str(src.get("item_id", "")))
		var max_stack: int = ItemDef.DEFAULT_STACK_SIZE if def == null else def.stack_size
		var have: int = int(target.get("count", 0))
		var moving: int = int(src.get("count", 0))
		var space: int = max_stack - have
		if space <= 0:
			# Nothing fits, so this is a swap rather than a merge: the full
			# stack that was here goes back to the caller (the cursor).
			_put(area, index, src)
			changed.emit()
			return target
		var moved: int = mini(space, moving)
		target["count"] = have + moved
		var left: int = moving - moved
		if left <= 0:
			changed.emit()
			return null
		# Partial merge: the cursor keeps the remainder.
		src["count"] = left
		changed.emit()
		return src

	# Different item: swap. What was here goes back to the caller, so it rides
	# the cursor instead of being overwritten (it used to be lost here).
	_put(area, index, src)
	changed.emit()
	return target


func move_or_stack(src_area: int, src_index: int, dst_area: int, dst_index: int) -> void:
	if src_area == dst_area and src_index == dst_index:
		return
	var src_data: Variant = get_slot(src_area, src_index)
	if src_data == null:
		return
	var leftover: Variant = place_stack(dst_area, dst_index, src_data)
	if leftover == null:
		_put(src_area, src_index, null)
		changed.emit()
	else:
		_put(src_area, src_index, leftover)


# ============================================================
#	Internals
# ============================================================

func _list(area: int) -> Array:
	return hotbar if area == AREA_HOTBAR else slots


func _areas() -> Array[Array]:
	var result: Array[Array] = [slots, hotbar]
	return result


func _put(area: int, index: int, data: Variant) -> void:
	var list: Array = _list(area)
	if index < 0 or index >= list.size():
		return
	list[index] = data

