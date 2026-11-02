class_name NPCShopUI
extends CanvasLayer

## Shop panel — buy/sell items from an NPC.
## Reads prices from data/npc/shops.json, uses Wallet for coin math.

const SLOT_SIZE := 48.0
const GAP := 8.0
const TYPE_BUY := 0
const TYPE_SELL := 1
const TYPE_BUYBACK := 2

var npc_id: String = ""
var def: Dictionary = {}
var shop_entries: Array = []     # {item_id, price, when, available, reason}
var mode: int = TYPE_BUY         # TYPE_BUY or TYPE_SELL
var sell_back_share: float = 0.2
var buy_back: Array = []         # {item_id, price, count}

var _root: PanelContainer = null
var _title_label: Label = null
var _mode_button: Button = null
var _item_list: ScrollContainer = null
var _item_vbox: VBoxContainer = null
var _coin_label: Label = null
var _status_label: Label = null

signal shop_closed()
signal back_to_talk()

func _ready() -> void:
	layer = 101
	_build_ui()
	close_ui()

func _build_ui() -> void:
	_root = PanelContainer.new()
	_root.name = "NPCShopRoot"
	_root.add_theme_stylebox_override("panel", UITheme.box("panel"))
	_root.size = Vector2(520.0, 420.0)
	_root.position = Vector2(580.0, 200.0)
	add_child(_root)

	var vb := VBoxContainer.new()
	vb.name = "Content"
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.custom_minimum_size = Vector2(480.0, 380.0)
	_root.add_child(vb)

	# Header: title + mode toggle + coin display
	var header := HBoxContainer.new()
	header.name = "Header"
	header.custom_minimum_size = Vector2(460.0, 40.0)
	vb.add_child(header)

	_title_label = UITheme.make_label("Shop", 18, UITheme.GOLD_LIGHT)
	header.add_child(_title_label)

	header.add_child(Control.new())  # spacer

	_mode_button = Button.new()
	_mode_button.text = "Sell"
	_mode_button.custom_minimum_size = Vector2(80.0, 30.0)
	UITheme.style_button(_mode_button, 12)
	_mode_button.pressed.connect(_toggle_mode)
	header.add_child(_mode_button)

	_coin_label = UITheme.make_label("", 14, UITheme.GOLD)
	header.add_child(_coin_label)

	# Item list
	_item_list = ScrollContainer.new()
	_item_list.name = "ItemList"
	_item_list.custom_minimum_size = Vector2(440.0, 280.0)
	_item_list.vertical_scroll_mode = 2
	vb.add_child(_item_list)

	_item_vbox = VBoxContainer.new()
	_item_vbox.name = "ItemVBox"
	_item_list.add_child(_item_vbox)

	# Status
	_status_label = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	vb.add_child(_status_label)

	# Button row
	var btn_row := HBoxContainer.new()
	btn_row.name = "Buttons"
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.custom_minimum_size = Vector2(460.0, 36.0)
	vb.add_child(btn_row)

	var back_btn := Button.new()
	back_btn.text = "Back"
	back_btn.custom_minimum_size = Vector2(100.0, 32.0)
	UITheme.style_button(back_btn, 14)
	back_btn.pressed.connect(_on_back)
	btn_row.add_child(back_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(100.0, 32.0)
	UITheme.style_button(close_btn, 14)
	close_btn.pressed.connect(_on_close)
	btn_row.add_child(close_btn)

func open(npc_id_param: String) -> void:
	npc_id = npc_id_param
	def = NpcRegistry.get_def(npc_id)
	if def.is_empty():
		close_ui()
		return

	# Trader uses dynamic stock, not shops.json
	if npc_id_param == "trader" and Trader != null and Trader.is_present():
		shop_entries = Trader.get_stock()
		# Convert to expected format
		var converted: Array = []
		for entry in shop_entries:
			converted.append({
				"item": str(entry.get("item", "")),
				"price": int(entry.get("price", 0)),
				"base_price": int(entry.get("price", 0)),
				"available": true,
				"reason": "",
				"trader_item": true,
			})
		shop_entries = converted
	else:
		# Load shop entries from shops.json
		shop_entries = _load_shop_entries(npc_id)
	mode = TYPE_BUY
	_mode_button.text = "Sell"
	_title_label.text = "%s's Shop" % str(def.get("name", npc_id))
	buy_back.clear()
	_refresh()
	visible = true

func _load_shop_entries(npc_id_param: String) -> Array:
	var result: Array = []
	var shops_path: String = "res://data/npc/shops.json"
	if not FileAccess.file_exists(shops_path):
		return result
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(shops_path))
	if not (parsed is Dictionary):
		return result
	var shops: Variant = parsed.get("shops", {})
	if not (shops is Dictionary):
		return result
	var entries: Variant = shops.get(npc_id_param, [])
	if not (entries is Array):
		return result
	# Get happiness multiplier for this NPC
	var mult: float = 1.0
	if Town != null and Happiness != null:
		mult = Happiness.get_multiplier(npc_id_param)
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var item_id: String = str(entry.get("item", ""))
		if item_id.is_empty():
			continue
		# Compute final price with happiness multiplier
		var base_price: int = int(entry.get("price", 0))
		var final_price: int = maxi(1, round(base_price * mult))
		# Check `when` conditions
		var when: Variant = entry.get("when", null)
		var available: bool = true
		var reason: String = ""
		if when is Dictionary:
			var check: Dictionary = _check_when(when)
			available = bool(check.get("ok", true))
			reason = str(check.get("reason", ""))
		result.append({
			"item": item_id,
			"price": final_price,
			"base_price": base_price,
			"available": available,
			"reason": reason,
		})
	# Append pylon entries for happy, housed NPCs (not Trader)
	if Pylon != null and npc_id_param != "trader":
		var pylon_entries: Array = Pylon.shop_entries_for_npc(npc_id_param)
		for pe in pylon_entries:
			result.append({
				"item": str(pe.get("item", "")),
				"price": int(pe.get("price", 0)),
				"base_price": int(pe.get("price", 0)),
				"available": true,
				"reason": "",
			})
	return result

func _check_when(when: Dictionary) -> Dictionary:
	var ok: bool = true
	var reason: String = ""
	for key in when.keys():
		var val: Variant = when.get(key)
		match key:
			"after":
				if Bosses == null or not Bosses.is_defeated(str(val)):
					ok = false
					reason = "after %s" % str(val)
			"night":
				if bool(val) and not (Bosses != null and Bosses.is_night()):
					ok = false
					reason = "at night"
			"day":
				if bool(val) and not (Bosses != null and Bosses.is_day()):
					ok = false
					reason = "by day"
			"rain":
				if bool(val) and not _is_rain():
					ok = false
					reason = "in the rain"
			"moon":
				# Full moon check - simplified
				pass
			"biome":
				# Biome check - needs world biome data
				pass
			"housed":
				if Town != null:
					var count: int = 0
					for id in Town.present.keys():
						if Town.get_npc(id).has("house") and Town.get_npc(id)["house"] != null:
							count += 1
					if count < int(val):
						ok = false
						reason = "town of %d" % int(val)
		if not ok:
			break
	return { "ok": ok, "reason": reason }

static func _is_rain() -> bool:
	if Weather != null and Weather.has_method("current"):
		var w: Variant = Weather.current()
		if w is String:
			return w == "rain"
	return false

func _toggle_mode() -> void:
	mode = (mode + 1) % 3
	match mode:
		TYPE_BUY:
			_mode_button.text = "Sell"
			_status_label.text = "Buy items (click to buy, shift-click for stack)"
		TYPE_SELL:
			_mode_button.text = "Buy Back"
			_status_label.text = "Sell items (right-click inventory slot to sell)"
		TYPE_BUYBACK:
			_mode_button.text = "Buy"
			_status_label.text = "Buy back (last 12 sold items)"
	_refresh()

func _refresh() -> void:
	# Clear item list
	for child in _item_vbox.get_children():
		child.queue_free()

	# Update coin display
	var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
	var total_copper: int = Wallet.total(inv)
	_coin_label.text = Wallet.format(total_copper)

	if mode == TYPE_BUY:
		for entry in shop_entries:
			_add_buy_row(entry)
	elif mode == TYPE_SELL:
		_status_label.text = "Sell items (right-click inventory slot to sell)"
		# Show player's sellable items
		_add_sell_rows()
	else:
		# Buy back tab
		_add_buyback_rows()

func _add_buy_row(entry: Dictionary) -> void:
	var item_id: String = str(entry.get("item", ""))
	var price: int = int(entry.get("price", 0))
	var available: bool = bool(entry.get("available", true))
	var reason: String = str(entry.get("reason", ""))
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null:
		return

	var row := HBoxContainer.new()
	row.name = "ShopRow"
	row.custom_minimum_size = Vector2(420.0, 44.0)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN

	# Icon
	var icon_tex := TextureRect.new()
	icon_tex.custom_minimum_size = Vector2(32.0, 32.0)
	icon_tex.size = Vector2(32.0, 32.0)
	icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var icon_path: String = def.icon if def.has("icon") else ""
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		icon_tex.texture = load(icon_path) as Texture2D
	if not available:
		icon_tex.modulate = Color(0.5, 0.5, 0.5, 1.0)
	row.add_child(icon_tex)

	# Name
	var name_color: Color = UITheme.TEXT
	if not available:
		name_color = Color(0.6, 0.6, 0.6, 1.0)
	var name_label := UITheme.make_label(str(def.item_name), 14, name_color)
	name_label.custom_minimum_size = Vector2(160.0, 0.0)
	row.add_child(name_label)

	row.add_child(Control.new())  # spacer

	# Price
	var price_color: Color = UITheme.GOLD
	if not available:
		price_color = Color(0.6, 0.6, 0.6, 1.0)
	var price_label := UITheme.make_label(Wallet.format(price), 14, price_color)
	row.add_child(price_label)

	# Buy button (disabled if unavailable)
	var buy_btn := Button.new()
	buy_btn.text = "Buy"
	buy_btn.custom_minimum_size = Vector2(70.0, 30.0)
	UITheme.style_button(buy_btn, 12)
	buy_btn.disabled = not available
	if not available and not reason.is_empty():
		buy_btn.tooltip_text = reason
	buy_btn.pressed.connect(func(): _on_buy(entry))
	row.add_child(buy_btn)

	_item_vbox.add_child(row)

func _add_sell_rows() -> void:
	var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
	if inv == null:
		return
	# Collect unique item IDs from inventory
	var seen: Dictionary = {}
	for area in [inv.slots, inv.hotbar]:
		for slot in area:
			if slot == null:
				continue
			var item_id: String = str(slot.get("item_id", ""))
			if item_id.is_empty() or seen.has(item_id):
				continue
			seen[item_id] = true
			var def: ItemDef = ItemRegistry.get_item(item_id)
			if def == null:
				continue
			var count: int = int(slot.get("count", 0))
			_add_sell_row(item_id, count, def)

func _add_sell_row(item_id: String, count: int, def: ItemDef) -> void:
	# Sell price = shop price * sell_back_share, or 0.2 * base value if not in shop
	var shop_price: int = 0
	for entry in shop_entries:
		if str(entry.get("item", "")) == item_id:
			shop_price = int(entry.get("price", 0))
			break
	var base_price: int = shop_price if shop_price > 0 else 1
	var sell_price: int = int(base_price * sell_back_share)
	if sell_price < 1:
		sell_price = 1

	var row := HBoxContainer.new()
	row.name = "SellRow"
	row.custom_minimum_size = Vector2(420.0, 40.0)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN

	var icon_tex := TextureRect.new()
	icon_tex.custom_minimum_size = Vector2(32.0, 32.0)
	icon_tex.size = Vector2(32.0, 32.0)
	icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var icon_path: String = def.icon if def.has("icon") else ""
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		icon_tex.texture = load(icon_path) as Texture2D
	row.add_child(icon_tex)

	var name_label := UITheme.make_label("%s x%d" % [str(def.item_name), count], 14, UITheme.TEXT)
	name_label.custom_minimum_size = Vector2(180.0, 0.0)
	row.add_child(name_label)

	row.add_child(Control.new())

	var price_label := UITheme.make_label(Wallet.format(sell_price), 14, UITheme.GOLD)
	row.add_child(price_label)

	var sell_btn := Button.new()
	sell_btn.text = "Sell"
	sell_btn.custom_minimum_size = Vector2(70.0, 30.0)
	UITheme.style_button(sell_btn, 12)
	sell_btn.pressed.connect(func(): _on_sell(item_id))
	row.add_child(sell_btn)

	_item_vbox.add_child(row)

func _on_buy(entry: Dictionary) -> void:
	var item_id: String = str(entry.get("item", ""))
	var price: int = int(entry.get("price", 0))
	var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
	if inv == null:
		return
	if not Wallet.pay(inv, price):
		_status_label.text = "Not enough coin."
		return
	inv.add_item(item_id, 1)
	_status_label.text = "Bought %s." % item_id
	_refresh()

func _on_sell(item_id: String) -> void:
	var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
	if inv == null:
		return
	if inv.count_item(item_id) < 1:
		return
	# Find shop price
	var shop_price: int = 0
	for entry in shop_entries:
		if str(entry.get("item", "")) == item_id:
			shop_price = int(entry.get("price", 0))
			break
	var base_price: int = shop_price if shop_price > 0 else 1
	var sell_price: int = int(base_price * sell_back_share)
	if sell_price < 1:
		sell_price = 1

	inv.remove_item(item_id, 1)
	Wallet.give(inv, sell_price)
	# Add to buy-back list
	var found: bool = false
	for entry in buy_back:
		if str(entry.get("item_id", "")) == item_id:
			entry["count"] = int(entry.get("count", 1)) + 1
			found = true
			break
	if not found:
		buy_back.append({ "item_id": item_id, "price": sell_price, "count": 1 })
	_status_label.text = "Sold %s." % item_id
	_refresh()

func _add_buyback_rows() -> void:
	# Show last 12 sold items this visit, at their sell price
	var start: int = maxi(0, buy_back.size() - 12)
	for i in range(start, buy_back.size()):
		var entry: Dictionary = buy_back[i]
		var item_id: String = str(entry.get("item_id", ""))
		var price: int = int(entry.get("price", 0))
		var count: int = int(entry.get("count", 1))
		var def: ItemDef = ItemRegistry.get_item(item_id)
		if def == null:
			continue

		var row := HBoxContainer.new()
		row.name = "BuybackRow"
		row.custom_minimum_size = Vector2(420.0, 40.0)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN

		var icon_tex := TextureRect.new()
		icon_tex.custom_minimum_size = Vector2(32.0, 32.0)
		icon_tex.size = Vector2(32.0, 32.0)
		icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var icon_path: String = def.icon if def.has("icon") else ""
		if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
			icon_tex.texture = load(icon_path) as Texture2D
		row.add_child(icon_tex)

		var name_label := UITheme.make_label("%s x%d" % [str(def.item_name), count], 14, UITheme.TEXT)
		name_label.custom_minimum_size = Vector2(180.0, 0.0)
		row.add_child(name_label)

		row.add_child(Control.new())

		var price_label := UITheme.make_label(Wallet.format(price), 14, UITheme.GOLD)
		row.add_child(price_label)

		var bb_btn := Button.new()
		bb_btn.text = "Buy"
		bb_btn.custom_minimum_size = Vector2(70.0, 30.0)
		UITheme.style_button(bb_btn, 12)
		bb_btn.pressed.connect(func(): _on_buyback(entry))
		row.add_child(bb_btn)

		_item_vbox.add_child(row)

func _on_buyback(entry: Dictionary) -> void:
	var item_id: String = str(entry.get("item_id", ""))
	var price: int = int(entry.get("price", 0))
	var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
	if inv == null:
		return
	if not Wallet.pay(inv, price):
		_status_label.text = "Not enough coin."
		return
	inv.add_item(item_id, 1)
	# Remove one from buyback stack
	var count: int = int(entry.get("count", 1)) - 1
	if count <= 0:
		buy_back.erase(entry)
	else:
		entry["count"] = count
	_status_label.text = "Bought back %s." % item_id
	_refresh()

func _on_back() -> void:
	close_ui()
	back_to_talk.emit()

func _on_close() -> void:
	close_ui()
	shop_closed.emit()

func close_ui() -> void:
	visible = false
