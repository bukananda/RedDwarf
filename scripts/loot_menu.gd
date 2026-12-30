extends Control

## Retro-sci-fi Visor Looting Card matching BiometricHud & InventoryHud.
## Used for Fainted/Fallen Crew (1-4 slots) AND Dropped Backpacks (up to 7 slots).
## Supports clicking item slots, keys 1-8, [R] Equip Bag (for dropped backpacks), and [E]/[Esc] close.

const SLOT_COLS: int = 4
const PANEL_W: float = 396.0
const SLOT_W: float = 82.0
const SLOT_H: float = 76.0
const SLOT_GAP: float = 10.0

var _source: Node = null
var _player: Node = null
var _hovered_slot: int = -1
var _hover_close: bool = false
var _hover_equip: bool = false
var _status_msg: String = ""
var _status_col: Color = Color(0.72, 0.84, 0.90)
var _status_timer: float = 0.0
var _open_anim: float = 0.0

var _slot_rects: Array[Rect2] = []
var _close_rect := Rect2()
var _equip_rect := Rect2()


func _ready() -> void:
	add_to_group("loot_menu")
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP


func open_for_survivor(source: Node, player: Node) -> void:
	open_for_container(source, player)


func open_for_container(source: Node, player: Node) -> void:
	if _source != null and is_instance_valid(_source) and _source.has_signal("loot_changed"):
		if _source.loot_changed.is_connected(_refresh):
			_source.loot_changed.disconnect(_refresh)
	_source = source
	_player = player
	if _source != null and _source.has_signal("loot_changed"):
		_source.loot_changed.connect(_refresh)
	_hovered_slot = -1
	_hover_close = false
	_hover_equip = false
	_status_msg = ""
	_status_timer = 0.0
	_open_anim = 0.0
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()


func close_menu() -> void:
	if _source != null and is_instance_valid(_source) and _source.has_signal("loot_changed"):
		if _source.loot_changed.is_connected(_refresh):
			_source.loot_changed.disconnect(_refresh)
	_source = null
	_player = null
	_hovered_slot = -1
	_hover_close = false
	_hover_equip = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _is_backpack_mode() -> bool:
	return _source != null and is_instance_valid(_source) and _source.has_method("is_backpack_container") and _source.call("is_backpack_container") == true


func _can_revive_source() -> bool:
	if _source == null or not is_instance_valid(_source) or _player == null or not is_instance_valid(_player):
		return false
	if _source == _player or _player.get("is_dead") == true:
		return false
	if not _source.has_method("revive_from_death") or _source.get("is_dead") != true:
		return false
	return _player.get("has_revival") == true


func _get_source_items() -> Array:
	if _source == null or not is_instance_valid(_source):
		return []
	var raw_items: Variant = _source.get("loot_items")
	return raw_items if raw_items is Array else []


func _get_loot_capacity() -> int:
	if _source != null and is_instance_valid(_source) and _source.has_method("get_loot_capacity"):
		return int(_source.call("get_loot_capacity"))
	return 4


func _get_display_slots() -> int:
	if _source == null or not is_instance_valid(_source):
		return 4
	var cap := maxi(4, _get_loot_capacity())
	var items := _get_source_items()
	cap = maxi(cap, items.size())
	return 8 if cap > 4 else 4


func _get_panel_height(display_slots: int) -> float:
	return 260.0 if display_slots > 4 else 174.0


func _refresh() -> void:
	if _source == null or not is_instance_valid(_source):
		close_menu()
		return
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	if _source == null or not is_instance_valid(_source):
		close_menu()
		return
	_open_anim = minf(1.0, _open_anim + delta * 10.0)
	if _status_timer > 0.0:
		_status_timer = maxf(0.0, _status_timer - delta)
		if _status_timer <= 0.0:
			_status_msg = ""
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mpos := (event as InputEventMouseButton).position
		_update_hover(mpos)
		if _close_rect.has_point(mpos):
			close_menu()
			accept_event()
			return
		if _is_backpack_mode() and _equip_rect.has_point(mpos):
			_on_equip_pack_pressed()
			accept_event()
			return
		if _can_revive_source() and _equip_rect.has_point(mpos):
			_on_revive_crewmate_pressed()
			accept_event()
			return
		for i in range(_slot_rects.size()):
			if _slot_rects[i].has_point(mpos):
				_on_slot_pressed(i)
				accept_event()
				return


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		close_menu()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and _is_backpack_mode():
		_on_equip_pack_pressed()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and _can_revive_source():
		_on_revive_crewmate_pressed()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]:
		var idx := int(event.keycode - KEY_1)
		_on_slot_pressed(idx)
		get_viewport().set_input_as_handled()


func _update_hover(mpos: Vector2) -> void:
	_hovered_slot = -1
	for i in range(_slot_rects.size()):
		if _slot_rects[i].has_point(mpos):
			_hovered_slot = i
			break
	_hover_close = _close_rect.has_point(mpos)
	_hover_equip = (_is_backpack_mode() or _can_revive_source()) and _equip_rect.has_point(mpos)


func _on_revive_crewmate_pressed() -> void:
	if not _can_revive_source():
		return
	if _player.has_method("revive_teammate") and bool(_player.call("revive_teammate", _source)):
		close_menu()
	else:
		_status_msg = "REVIVE FAILED"
		_status_col = Color(0.98, 0.44, 0.22)
		_status_timer = 2.0
		queue_redraw()


func _on_equip_pack_pressed() -> void:
	if not _is_backpack_mode() or _player == null or not _source.has_method("request_equip_bag"):
		return
	var err: String = _source.call("request_equip_bag", _player)
	if not err.is_empty():
		_status_msg = err
		_status_col = Color(0.98, 0.44, 0.22)
		_status_timer = 2.6
		queue_redraw()
	else:
		close_menu()


func _on_slot_pressed(idx: int) -> void:
	if _source == null or not is_instance_valid(_source) or _player == null:
		return
	var items := _get_source_items()
	if idx < 0 or idx >= items.size():
		return
	var err: String = _source.call("request_take_item", idx, _player)
	if not err.is_empty():
		_status_msg = err
		_status_col = Color(0.98, 0.44, 0.22)
		_status_timer = 2.6
	else:
		_status_msg = "TAKEN"
		_status_col = Color(0.30, 0.96, 0.56)
		_status_timer = 1.4
	queue_redraw()


func _draw() -> void:
	var display_slots := _get_display_slots()
	var panel_h := _get_panel_height(display_slots)
	var w := size.x
	var h := size.y
	if w < PANEL_W or h < panel_h:
		return

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.025, 0.36), true)

	var lift := (1.0 - _open_anim) * 14.0
	var px := (w - PANEL_W) * 0.5
	var py := (h - panel_h) * 0.5 + lift
	var font := ThemeDB.fallback_font
	var is_bag := _is_backpack_mode()

	var frame_col := Color(0.96, 0.72, 0.28, 0.88) if is_bag else Color(0.32, 0.78, 0.88, 0.85)
	HudItemIcons.draw_chamfered_frame(self, Vector2(px, py), Vector2(PANEL_W, panel_h), 10.0, frame_col, Color(0.035, 0.045, 0.06, 0.92), true)

	var items := _get_source_items()
	var count_str := "%d / %d" % [items.size(), _get_loot_capacity()]
	var title: String = str(_source.call("get_loot_menu_title")) if (_source != null and _source.has_method("get_loot_menu_title")) else "CREW // SALVAGE"

	# Header bar
	draw_string(font, Vector2(px + 18.0, py + 24.0), title, HORIZONTAL_ALIGNMENT_LEFT, 270.0, 12, Color(1.0, 0.84, 0.42) if is_bag else Color(0.45, 0.90, 0.98))
	draw_string(font, Vector2(px + PANEL_W - 76.0, py + 24.0), count_str, HORIZONTAL_ALIGNMENT_RIGHT, 58.0, 12, Color(0.96, 0.78, 0.28) if items.size() > 0 else Color(0.48, 0.56, 0.62))
	draw_line(Vector2(px + 14.0, py + 32.0), Vector2(px + PANEL_W - 14.0, py + 32.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.28), 1.0)

	# Tactical Pouch Grid (4 columns x 1-2 rows)
	var total_slots_w := float(SLOT_COLS) * SLOT_W + float(SLOT_COLS - 1) * SLOT_GAP
	var sx0 := px + (PANEL_W - total_slots_w) * 0.5
	var sy0 := py + 44.0

	_slot_rects.clear()
	for i in range(display_slots):
		var col_idx := i % SLOT_COLS
		var row_idx := i / SLOT_COLS
		var sx := sx0 + float(col_idx) * (SLOT_W + SLOT_GAP)
		var sy := sy0 + float(row_idx) * (SLOT_H + SLOT_GAP)
		var has_entry := i < items.size()
		var hovered := has_entry and (_hovered_slot == i)
		var rect := Rect2(sx, sy + (-2.5 if hovered else 0.0), SLOT_W, SLOT_H)
		_slot_rects.append(rect)

		var fill_col := Color(0.08, 0.13, 0.17, 0.95) if hovered else (Color(0.045, 0.068, 0.09, 0.92) if has_entry else Color(0.02, 0.028, 0.038, 0.85))
		draw_rect(rect, fill_col, true)

		var entry: Dictionary = items[i] if has_entry else {}
		var kind := str(entry.get("kind", ""))
		var fl_bat := float(entry.get("battery", 100.0))
		var rad_bat := float(entry.get("battery", 100.0))
		var o2_lvl := float(entry.get("level", 100.0))
		var wat_lvl := float(entry.get("level", 0.0))
		var wat_tox := bool(entry.get("is_toxic", false))
		var entry_broken := bool(entry.get("is_broken", false))
		var entry_shock := (not entry_broken) and float(entry.get("shock_remaining", 0.0)) > 0.0

		var border_col := Color(0.18, 0.25, 0.30, 0.55)
		if has_entry:
			var accent := HudItemIcons.get_kind_accent(kind, wat_tox, wat_lvl, entry_broken, entry_shock)
			border_col = accent if hovered else Color(accent.r, accent.g, accent.b, 0.42)
		draw_rect(rect, border_col, false, 1.8 if hovered else 1.0)

		draw_string(font, Vector2(rect.position.x + 5.0, rect.position.y + 12.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, 16.0, 10, Color(0.75, 0.88, 0.95) if has_entry else Color(0.32, 0.38, 0.42))

		if has_entry:
			HudItemIcons.draw_slot_contents(
				self, font, rect, kind,
				bool(entry.get("is_on", false)), fl_bat,
				bool(entry.get("is_on", true)), rad_bat,
				o2_lvl, wat_lvl, wat_tox,
				bool(entry.get("is_on", false)), fl_bat,
				entry_broken, entry_shock
			)
		else:
			draw_string(font, Vector2(rect.position.x + 2.0, rect.position.y + rect.size.y * 0.56), "EMPTY", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 9, Color(0.32, 0.38, 0.44))

	# Footer: alert status + [EQUIP [R]] / [REVIVE [R]] + CLOSE [E]
	var fy := py + panel_h - 36.0
	var show_action_btn := is_bag or _can_revive_source()
	var max_msg_w := (PANEL_W - 252.0) if show_action_btn else (PANEL_W - 140.0)
	if not _status_msg.is_empty():
		draw_string(font, Vector2(px + 18.0, fy + 15.0), _status_msg, HORIZONTAL_ALIGNMENT_LEFT, max_msg_w, 10, _status_col)

	if is_bag:
		_equip_rect = Rect2(px + PANEL_W - 224.0, fy, 102.0, 24.0)
		var eq_fill := Color(0.24, 0.18, 0.08, 0.95) if _hover_equip else Color(0.11, 0.09, 0.05, 0.92)
		var eq_border := Color(1.0, 0.80, 0.30, 0.95) if _hover_equip else Color(0.84, 0.64, 0.24, 0.70)
		draw_rect(_equip_rect, eq_fill, true)
		draw_rect(_equip_rect, eq_border, false, 1.2)
		draw_string(font, Vector2(_equip_rect.position.x, _equip_rect.position.y + 16.0), "EQUIP PACK [R]", HORIZONTAL_ALIGNMENT_CENTER, _equip_rect.size.x, 10, Color(1.0, 0.90, 0.55))
	elif _can_revive_source():
		_equip_rect = Rect2(px + PANEL_W - 232.0, fy, 110.0, 24.0)
		var rv_fill := Color(0.08, 0.26, 0.24, 0.96) if _hover_equip else Color(0.05, 0.14, 0.14, 0.92)
		var rv_border := Color(0.22, 0.98, 0.88, 0.95) if _hover_equip else Color(0.20, 0.78, 0.72, 0.75)
		draw_rect(_equip_rect, rv_fill, true)
		draw_rect(_equip_rect, rv_border, false, 1.2)
		draw_string(font, Vector2(_equip_rect.position.x, _equip_rect.position.y + 16.0), "REVIVE 20% [R]", HORIZONTAL_ALIGNMENT_CENTER, _equip_rect.size.x, 10, Color(0.65, 1.0, 0.94))
	else:
		_equip_rect = Rect2()

	_close_rect = Rect2(px + PANEL_W - 114.0, fy, 98.0, 24.0)
	var close_fill := Color(0.14, 0.22, 0.28, 0.95) if _hover_close else Color(0.06, 0.09, 0.12, 0.92)
	var close_border := Color(0.45, 0.90, 1.0, 0.9) if _hover_close else Color(0.32, 0.54, 0.64, 0.65)
	draw_rect(_close_rect, close_fill, true)
	draw_rect(_close_rect, close_border, false, 1.2)
	draw_string(font, Vector2(_close_rect.position.x, _close_rect.position.y + 16.0), "CLOSE [E]", HORIZONTAL_ALIGNMENT_CENTER, _close_rect.size.x, 10, Color(0.86, 0.94, 0.98))
