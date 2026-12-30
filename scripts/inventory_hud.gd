extends Control

## Retro-sci-fi tactical Inventory HUD:
## - Lv0: 1 slot | Lv1: 4 slots | Lv2: 6 slots | Lv3: 7 regular slots + 1 Heavy slot.
## - Smooth sliding selection cursor across all slots including Lv3 Heavy Cradle.

signal slot_clicked(slot_idx: int)

var _cursor_unlocked: bool = false
var _hover_slot: int = -1

var has_backpack: bool = false
var backpack_level: int = 0
var stowed_heavy_item: String = ""
var slots: Array[String] = ["tutorial_book"]
var active_slot: int = 0
var active_item: String = "tutorial_book"
var has_oxygen_canister: bool = false
var has_black_box: bool = false
var flashlight_on: bool = false
var flashlight_battery: float = 100.0
var radar_on: bool = true
var radar_battery: float = 100.0
var warmer_on: bool = false
var warmer_battery: float = 100.0
var o2_levels: Array[float] = [100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0]
var water_levels: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var water_toxic: Array[bool] = [false, false, false, false, false, false, false]

var tool_batteries: PackedFloat32Array = PackedFloat32Array()
var tool_power: PackedByteArray = PackedByteArray()
var tool_broken: PackedByteArray = PackedByteArray()
var tool_shock: PackedFloat32Array = PackedFloat32Array()

var _anim_slot: float = 0.0
var _slot_pop: float = 0.0
var _anim_panel_w: float = 118.0


func set_inventory(
	p_bag_level: Variant,
	p_slots: Array[String],
	p_active_slot: int,
	p_active_item: String,
	p_has_oxygen: bool,
	p_fl_on: bool,
	p_fl_bat: float,
	p_rad_on: bool,
	p_rad_bat: float,
	p_has_black_box: bool = false,
	p_o2_levels: Array[float] = [100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0],
	p_water_levels: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	p_water_toxic: Array[bool] = [false, false, false, false, false, false, false],
	p_stowed_heavy_item: String = "",
	p_warmer_on: bool = false,
	p_warmer_bat: float = 100.0,
	p_tool_batteries: PackedFloat32Array = PackedFloat32Array(),
	p_tool_power: PackedByteArray = PackedByteArray(),
	p_tool_broken: PackedByteArray = PackedByteArray(),
	p_tool_shock: PackedFloat32Array = PackedFloat32Array()
) -> void:
	if p_active_slot != active_slot:
		_slot_pop = 1.0
	if typeof(p_bag_level) == TYPE_BOOL:
		backpack_level = 1 if bool(p_bag_level) else 0
	else:
		backpack_level = clampi(int(p_bag_level), 0, 3)
	has_backpack = backpack_level > 0
	stowed_heavy_item = p_stowed_heavy_item
	slots = p_slots.duplicate()
	o2_levels = p_o2_levels.duplicate()
	water_levels = p_water_levels.duplicate()
	water_toxic = p_water_toxic.duplicate()
	tool_batteries = p_tool_batteries.duplicate()
	tool_power = p_tool_power.duplicate()
	tool_broken = p_tool_broken.duplicate()
	tool_shock = p_tool_shock.duplicate()
	active_slot = p_active_slot
	active_item = p_active_item
	has_oxygen_canister = p_has_oxygen
	has_black_box = p_has_black_box
	flashlight_on = p_fl_on
	flashlight_battery = clampf(p_fl_bat, 0.0, 100.0)
	radar_on = p_rad_on
	radar_battery = clampf(p_rad_bat, 0.0, 100.0)
	warmer_on = p_warmer_on
	warmer_battery = clampf(p_warmer_bat, 0.0, 100.0)


func _get_regular_slot_count() -> int:
	if backpack_level >= 3:
		return 7
	if backpack_level == 2:
		return 6
	if backpack_level == 1:
		return 4
	return 1


func _has_heavy_slot() -> bool:
	return backpack_level >= 3


func _get_total_slot_count() -> int:
	return _get_regular_slot_count() + (1 if _has_heavy_slot() else 0)


func _get_slot_w() -> float:
	return 72.0 if backpack_level > 0 else 94.0


func _slot_x_offset(i: int, slots_x0: float, slot_w: float, gap: float) -> float:
	var heavy_gap := 10.0 if (_has_heavy_slot() and i >= _get_regular_slot_count()) else 0.0
	return slots_x0 + float(i) * (slot_w + gap) + heavy_gap


func set_cursor_unlocked(unlocked: bool) -> void:
	var want_filter := Control.MOUSE_FILTER_STOP if unlocked else Control.MOUSE_FILTER_IGNORE
	if _cursor_unlocked == unlocked and mouse_filter == want_filter:
		return
	_cursor_unlocked = unlocked
	if not unlocked:
		_hover_slot = -1
	mouse_filter = want_filter
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover_slot != -1:
		_hover_slot = -1
		queue_redraw()


func _get_panel_rect() -> Rect2:
	var panel_w := _anim_panel_w if _anim_panel_w > 1.0 else _compute_target_panel_width()
	var panel_h := 78.0
	var px := (size.x - panel_w) * 0.5
	var py := size.y - panel_h
	return Rect2(px, py, panel_w, panel_h)


func _get_slot_rects(include_pop: bool = false) -> Array[Rect2]:
	var reg_count := _get_regular_slot_count()
	var has_heavy := _has_heavy_slot()
	var total_count := reg_count + (1 if has_heavy else 0)
	var slot_w := _get_slot_w()
	var slot_h := 64.0
	var gap := 8.0
	var panel_rect := _get_panel_rect()
	var heavy_extra := 10.0 if has_heavy else 0.0
	var inner_w := float(total_count) * slot_w + float(maxi(0, total_count - 1)) * gap + heavy_extra
	var slots_x0 := panel_rect.position.x + (panel_rect.size.x - inner_w) * 0.5
	var slots_y := panel_rect.position.y + 7.0
	var rects: Array[Rect2] = []
	for i in range(total_count):
		var sx := _slot_x_offset(i, slots_x0, slot_w, gap)
		var is_selected := (i == active_slot) and not has_black_box
		var pop_lift := (-sin(_slot_pop * PI) * 2.5 if is_selected else 0.0) if include_pop else 0.0
		rects.append(Rect2(sx, slots_y + pop_lift, slot_w, slot_h))
	return rects


func _slot_index_at(pos: Vector2) -> int:
	var rects := _get_slot_rects(false)
	for i in range(rects.size()):
		if rects[i].grow(2.0).has_point(pos):
			return i
	return -1


func _has_point(point: Vector2) -> bool:
	if not visible or not _cursor_unlocked:
		return false
	return _get_panel_rect().has_point(point)


func _gui_input(event: InputEvent) -> void:
	if not visible or not _cursor_unlocked:
		return
	if event is InputEventMouseMotion:
		var next_hover := _slot_index_at((event as InputEventMouseMotion).position)
		if next_hover != _hover_slot:
			_hover_slot = next_hover
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var idx := _slot_index_at(mb.position)
			if idx >= 0:
				slot_clicked.emit(idx)
				accept_event()
				return


func _process(delta: float) -> void:
	if not visible:
		return
	var target_w := _compute_target_panel_width()
	_anim_panel_w = lerpf(_anim_panel_w, target_w, minf(1.0, delta * 14.0))
	var max_idx := float(maxi(0, _get_total_slot_count() - 1))
	var target_slot := clampf(float(active_slot), 0.0, max_idx)
	_anim_slot = lerpf(_anim_slot, target_slot, minf(1.0, delta * 13.5))
	_slot_pop = maxf(0.0, _slot_pop - delta * 5.5)
	queue_redraw()


func _compute_target_panel_width() -> float:
	var total_count := _get_total_slot_count()
	var slot_w := _get_slot_w()
	var gap := 8.0
	var pad_x := 12.0
	var heavy_extra := 10.0 if _has_heavy_slot() else 0.0
	return maxf(float(total_count) * slot_w + float(maxi(0, total_count - 1)) * gap + heavy_extra + pad_x * 2.0, 118.0)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 120.0 or h < 70.0:
		return

	var font := ThemeDB.fallback_font
	var reg_count := _get_regular_slot_count()
	var has_heavy := _has_heavy_slot()
	var total_count := reg_count + (1 if has_heavy else 0)
	var slot_w := _get_slot_w()
	var slot_h := 64.0
	var gap := 8.0
	var panel_rect := _get_panel_rect()
	var panel_w := panel_rect.size.x
	var panel_h := panel_rect.size.y
	var px := panel_rect.position.x
	var py := panel_rect.position.y

	var accent := Color(0.68, 0.72, 0.62, 0.72)
	if backpack_level == 1:
		accent = Color(0.28, 0.88, 0.96, 0.85)
	elif backpack_level == 2:
		accent = Color(0.24, 0.95, 0.76, 0.88)
	elif backpack_level >= 3:
		accent = Color(1.0, 0.76, 0.24, 0.92)

	var any_shocking := false
	for si in range(mini(slots.size(), tool_shock.size())):
		if not slots[si].is_empty() and tool_shock[si] > 0.0:
			any_shocking = true
			break
	if any_shocking:
		draw_string(font, Vector2(0.0, py - 8.0), "SHORT CIRCUIT! Taking shock damage. Drop with [G]!", HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(0.45, 0.96, 1.0))
	else:
		# Plain text hint above inventory when holding a rechargeable tool with a usable spare battery in backpack
		var active_broken := active_slot >= 0 and active_slot < tool_broken.size() and tool_broken[active_slot] != 0
		var active_shocking := active_slot >= 0 and active_slot < tool_shock.size() and tool_shock[active_slot] > 0.0
		var has_good_battery := false
		for bi in range(slots.size()):
			var b_brk := bi < tool_broken.size() and tool_broken[bi] != 0
			var b_shk := bi < tool_shock.size() and tool_shock[bi] > 0.0
			if slots[bi] == "battery" and not b_brk and not b_shk:
				has_good_battery = true
				break
		if (not has_black_box) and (not active_broken) and (not active_shocking) and has_good_battery and (
			(active_item == "radar" and radar_battery < 99.5)
			or (active_item == "flashlight" and flashlight_battery < 99.5)
			or (active_item == "warmer" and warmer_battery < 99.5)
		):
			draw_string(font, Vector2(0.0, py - 8.0), "Right click to recharge battery", HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(0.92, 0.96, 0.98))
		elif _cursor_unlocked and not has_black_box:
			draw_string(font, Vector2(0.0, py - 8.0), "Click slot to equip item", HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(0.72, 0.90, 0.98))

	# Main chamfered visor slot frame
	var cut := 8.0
	var bg := PackedVector2Array([
		Vector2(px + cut, py), Vector2(px + panel_w - 2.0, py),
		Vector2(px + panel_w, py + 2.0), Vector2(px + panel_w, py + panel_h - cut),
		Vector2(px + panel_w - cut, py + panel_h), Vector2(px + 2.0, py + panel_h),
		Vector2(px, py + panel_h - 2.0), Vector2(px, py + cut),
	])
	draw_colored_polygon(bg, Color(0.035, 0.045, 0.06, 0.88))
	var outline := bg
	outline.append(bg[0])
	draw_polyline(outline, Color(accent.r, accent.g, accent.b, 0.45), 1.3)

	var heavy_extra := 10.0 if has_heavy else 0.0
	var inner_w := float(total_count) * slot_w + float(maxi(0, total_count - 1)) * gap + heavy_extra
	var slots_x0 := px + (panel_w - inner_w) * 0.5
	var slots_y := py + 7.0
	var slot_rects := _get_slot_rects(true)

	if has_heavy:
		var sep_x := slots_x0 + float(reg_count) * (slot_w + gap) + 1.0
		draw_line(Vector2(sep_x, slots_y + 4.0), Vector2(sep_x, slots_y + slot_h - 4.0), Color(1.0, 0.72, 0.24, 0.45), 1.5)

	for i in range(total_count):
		var is_heavy_slot := has_heavy and (i == reg_count)
		var rect := slot_rects[i]
		var sx := rect.position.x
		var is_selected := (i == active_slot) and not has_black_box
		var is_hovered := _cursor_unlocked and (i == _hover_slot) and not has_black_box
		var item_kind := stowed_heavy_item if is_heavy_slot else (slots[i] if i < slots.size() else "")

		var fill_col := Color(0.07, 0.11, 0.14, 0.92) if is_selected else (Color(0.06, 0.095, 0.125, 0.92) if is_hovered else Color(0.025, 0.035, 0.048, 0.90))
		var border_col := Color(0.82, 0.58, 0.20, 0.75) if is_heavy_slot else Color(0.24, 0.34, 0.40, 0.65)
		if is_hovered:
			border_col = Color(0.55, 0.90, 1.0, 0.90)
		if is_heavy_slot and not is_selected and not is_hovered:
			fill_col = Color(0.06, 0.045, 0.025, 0.92)
		if has_black_box:
			fill_col = Color(0.02, 0.025, 0.035, 0.72)
			border_col = Color(0.24, 0.28, 0.30, 0.45)

		draw_rect(rect, fill_col, true)
		draw_rect(rect, border_col, false, 1.4 if is_hovered else (1.2 if is_heavy_slot else 1.0))

		# Slot key number [1..8]
		draw_string(font, Vector2(sx + 4.0, rect.position.y + 12.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, 16.0, 10, Color(1.0, 0.84, 0.42) if is_heavy_slot else (Color(0.75, 0.85, 0.90) if is_selected else Color(0.45, 0.54, 0.58)))
		if is_heavy_slot:
			draw_string(font, Vector2(sx + 2.0, rect.position.y + 12.0), "HVY", HORIZONTAL_ALIGNMENT_RIGHT, slot_w - 6.0, 8, Color(0.95, 0.72, 0.28, 0.88))

		var slot_o2 := o2_levels[i] if (not is_heavy_slot and i < o2_levels.size()) else 100.0
		var slot_wat := water_levels[i] if (not is_heavy_slot and i < water_levels.size()) else 0.0
		var slot_tx := water_toxic[i] if (not is_heavy_slot and i < water_toxic.size()) else false
		if is_heavy_slot and item_kind.is_empty():
			draw_string(font, Vector2(rect.position.x + 2.0, rect.position.y + rect.size.y * 0.58), "LARGE ITEM", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.68, 0.56, 0.36, 0.78))
		else:
			var has_tool_state := i < tool_batteries.size() and i < tool_power.size()
			var tool_bat := tool_batteries[i] if has_tool_state else 0.0
			var tool_on := has_tool_state and tool_power[i] != 0
			var tool_brk := (not is_heavy_slot) and i < tool_broken.size() and tool_broken[i] != 0
			var tool_shk := (not is_heavy_slot) and (not tool_brk) and i < tool_shock.size() and tool_shock[i] > 0.0
			HudItemIcons.draw_slot_contents(
				self, font, rect, item_kind,
				tool_on if has_tool_state else flashlight_on, tool_bat if has_tool_state else flashlight_battery,
				tool_on if has_tool_state else radar_on, tool_bat if has_tool_state else radar_battery,
				slot_o2, slot_wat, slot_tx,
				tool_on if has_tool_state else warmer_on, tool_bat if has_tool_state else warmer_battery,
				tool_brk, tool_shk
			)

	# Smooth sliding selection cursor across slots 1..8
	if not has_black_box and total_count > 0:
		var clamped_anim := clampf(_anim_slot, 0.0, float(total_count - 1))
		var base_x := _slot_x_offset(0, slots_x0, slot_w, gap)
		var anim_extra := 0.0
		if has_heavy and clamped_anim > float(reg_count - 1):
			anim_extra = (clamped_anim - float(reg_count - 1)) * 10.0
		var cursor_x := base_x + clamped_anim * (slot_w + gap) + anim_extra
		var cursor_lift := -sin(_slot_pop * PI) * 2.5
		var cursor_rect := Rect2(cursor_x, slots_y + cursor_lift, slot_w, slot_h)
		var is_heavy_sel := has_heavy and (active_slot == reg_count)
		var active_kind := stowed_heavy_item if is_heavy_sel else (slots[active_slot] if (active_slot >= 0 and active_slot < slots.size()) else "")
		var active_tx := water_toxic[active_slot] if (not is_heavy_sel and active_slot >= 0 and active_slot < water_toxic.size()) else false
		var active_wl := water_levels[active_slot] if (not is_heavy_sel and active_slot >= 0 and active_slot < water_levels.size()) else 0.0
		var active_brk := (not is_heavy_sel) and active_slot >= 0 and active_slot < tool_broken.size() and tool_broken[active_slot] != 0
		var active_shk := (not is_heavy_sel) and (not active_brk) and active_slot >= 0 and active_slot < tool_shock.size() and tool_shock[active_slot] > 0.0
		var cursor_col := Color(1.0, 0.66, 0.22, 0.96) if is_heavy_sel else HudItemIcons.get_kind_accent(active_kind, active_tx, active_wl, active_brk, active_shk)
		draw_rect(cursor_rect.grow(1.0 + _slot_pop * 1.5), Color(cursor_col.r, cursor_col.g, cursor_col.b, 0.22 + _slot_pop * 0.25), false, 1.5)
		draw_rect(cursor_rect, cursor_col, false, 2.0)
