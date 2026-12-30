extends RefCounted
class_name HudItemIcons

const Supply := preload("res://scripts/rover_supply_config.gd")

## Shared retro-sci-fi visor frame and inventory slot icon renderer
## used by InventoryHud and LootMenu so all item cards share one visual language.


static func draw_chamfered_frame(
	canvas: CanvasItem,
	origin: Vector2,
	rect_size: Vector2,
	cut: float,
	frame_col: Color,
	bg_col: Color = Color(0.035, 0.045, 0.06, 0.90),
	draw_scanlines: bool = true
) -> void:
	var x := origin.x
	var y := origin.y
	var w := rect_size.x
	var h := rect_size.y
	var poly := PackedVector2Array([
		Vector2(x + cut, y), Vector2(x + w - 2.0, y),
		Vector2(x + w, y + 2.0), Vector2(x + w, y + h - cut),
		Vector2(x + w - cut, y + h), Vector2(x + 2.0, y + h),
		Vector2(x, y + h - 2.0), Vector2(x, y + cut),
	])
	canvas.draw_colored_polygon(poly, bg_col)
	if draw_scanlines:
		for sy in range(int(y) + 4, int(y + h) - 2, 4):
			canvas.draw_line(Vector2(x + 4.0, float(sy)), Vector2(x + w - 4.0, float(sy)), Color(0.0, 0.0, 0.0, 0.22), 1.0)
	var outline := poly
	outline.append(poly[0])
	canvas.draw_polyline(outline, Color(frame_col.r, frame_col.g, frame_col.b, 0.48), 1.2)

	var b := 12.0
	canvas.draw_line(Vector2(x, y + cut), Vector2(x + cut, y), frame_col, 2.0)
	canvas.draw_line(Vector2(x + cut, y), Vector2(x + cut + b, y), frame_col, 2.0)
	canvas.draw_line(Vector2(x, y + cut), Vector2(x, y + cut + b), frame_col, 2.0)
	canvas.draw_line(Vector2(x + w - b, y), Vector2(x + w, y), frame_col, 2.0)
	canvas.draw_line(Vector2(x + w, y), Vector2(x + w, y + b), frame_col, 2.0)
	canvas.draw_line(Vector2(x, y + h - b), Vector2(x, y + h), frame_col, 2.0)
	canvas.draw_line(Vector2(x, y + h), Vector2(x + b, y + h), frame_col, 2.0)
	canvas.draw_line(Vector2(x + w - cut, y + h), Vector2(x + w, y + h - cut), frame_col, 2.0)


static func draw_mini_bar(canvas: CanvasItem, rect: Rect2, ratio: float, col: Color) -> void:
	var bx := rect.position.x + 6.0
	var bw := rect.size.x - 12.0
	var by := rect.end.y - 8.0
	canvas.draw_rect(Rect2(bx, by, bw, 4.0), Color(0.12, 0.15, 0.18, 0.9), true)
	var r := clampf(ratio, 0.0, 1.0)
	if r > 0.0:
		var bar_col := Color(0.95, 0.24, 0.18) if r <= 0.20 else col
		canvas.draw_rect(Rect2(bx, by, bw * r, 4.0), bar_col, true)


static func draw_slot_contents(
	canvas: CanvasItem,
	font: Font,
	rect: Rect2,
	kind: String,
	fl_on: bool = true,
	fl_bat: float = 100.0,
	rad_on: bool = true,
	rad_bat: float = 100.0,
	slot_o2: float = 100.0,
	slot_water: float = 0.0,
	slot_is_toxic: bool = false,
	warmer_on: bool = false,
	warmer_bat: float = 100.0,
	is_broken: bool = false,
	is_shocking: bool = false
) -> void:
	var cx := rect.position.x + rect.size.x * 0.5
	var cy := rect.position.y + rect.size.y * 0.43

	if kind == "flashlight":
		var torch_powered := (not is_broken) and fl_on and fl_bat > 0.0
		var col := Color(0.88, 0.34, 0.28) if is_broken else (Color(1.0, 0.80, 0.24) if torch_powered else Color(0.58, 0.55, 0.40))
		canvas.draw_rect(Rect2(cx - 12.0, cy - 4.0, 16.0, 8.0), col, true)
		canvas.draw_polygon(PackedVector2Array([
			Vector2(cx + 4.0, cy - 4.0), Vector2(cx + 10.0, cy - 6.0),
			Vector2(cx + 10.0, cy + 6.0), Vector2(cx + 4.0, cy + 4.0),
		]), [col])
		if is_broken:
			canvas.draw_line(Vector2(cx - 10.0, cy - 8.0), Vector2(cx + 12.0, cy + 8.0), Color(1.0, 0.25, 0.20, 0.95), 1.8)
			canvas.draw_line(Vector2(cx + 12.0, cy - 8.0), Vector2(cx - 10.0, cy + 8.0), Color(1.0, 0.25, 0.20, 0.95), 1.8)
		elif torch_powered:
			canvas.draw_line(Vector2(cx + 12.0, cy - 3.0), Vector2(cx + 18.0, cy - 6.0), Color(1.0, 0.96, 0.65, 0.9), 1.4)
			canvas.draw_line(Vector2(cx + 12.0, cy), Vector2(cx + 19.0, cy), Color(1.0, 0.96, 0.65, 0.9), 1.4)
			canvas.draw_line(Vector2(cx + 12.0, cy + 3.0), Vector2(cx + 18.0, cy + 6.0), Color(1.0, 0.96, 0.65, 0.9), 1.4)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "BRK TORCH" if is_broken else "TORCH", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8 if is_broken else 9, Color(0.95, 0.90, 0.72) if torch_powered else col)
		if is_broken:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "BROKEN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.98, 0.32, 0.24))
		else:
			draw_mini_bar(canvas, rect, fl_bat / 100.0, Color(0.96, 0.82, 0.25) if torch_powered else col)
	elif kind == "radar":
		var col := Color(0.88, 0.34, 0.28) if is_broken else (Color(0.28, 0.96, 0.56) if (rad_on and rad_bat > 0.0) else Color(0.45, 0.58, 0.50))
		canvas.draw_rect(Rect2(cx - 10.0, cy - 9.0, 20.0, 18.0), Color(0.14, 0.09, 0.09) if is_broken else Color(0.08, 0.16, 0.12), true)
		canvas.draw_rect(Rect2(cx - 10.0, cy - 9.0, 20.0, 18.0), col, false, 1.3)
		canvas.draw_arc(Vector2(cx, cy), 5.5, 0.0, TAU, 16, col, 1.2)
		if is_broken:
			canvas.draw_line(Vector2(cx - 9.0, cy - 8.0), Vector2(cx + 9.0, cy + 8.0), Color(1.0, 0.28, 0.22, 0.95), 1.8)
			canvas.draw_line(Vector2(cx + 9.0, cy - 8.0), Vector2(cx - 9.0, cy + 8.0), Color(1.0, 0.28, 0.22, 0.95), 1.8)
		elif rad_on and rad_bat > 0.0:
			canvas.draw_circle(Vector2(cx + 2.5, cy - 2.0), 1.8, col)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "BRK RADAR" if is_broken else "RADAR", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8 if is_broken else 9, col)
		if is_broken:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "BROKEN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.98, 0.32, 0.24))
		else:
			draw_mini_bar(canvas, rect, rad_bat / 100.0, col)
	elif kind == "oxygen":
		var is_empty_tank := slot_o2 <= 0.0
		var col := Color(0.45, 0.54, 0.58) if is_empty_tank else Color(0.32, 0.90, 1.0)
		var body_col := Color(0.10, 0.14, 0.18) if is_empty_tank else Color(0.10, 0.32, 0.42)
		canvas.draw_rect(Rect2(cx - 6.0, cy - 10.0, 12.0, 19.0), body_col, true)
		canvas.draw_rect(Rect2(cx - 6.0, cy - 10.0, 12.0, 19.0), col, false, 1.4)
		canvas.draw_rect(Rect2(cx - 2.5, cy - 13.0, 5.0, 3.0), col, true)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "EMPTY O2" if is_empty_tank else "O2 TANK", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 9, col)
		draw_mini_bar(canvas, rect, slot_o2 / 100.0, col)
	elif kind == "battery":
		var col := Color(0.35, 0.92, 1.0) if is_shocking else (Color(0.88, 0.34, 0.28) if is_broken else Color(0.96, 0.78, 0.22))
		canvas.draw_rect(Rect2(cx - 8.0, cy - 9.0, 16.0, 18.0), Color(0.14, 0.16, 0.18), true)
		canvas.draw_rect(Rect2(cx - 8.0, cy - 9.0, 16.0, 18.0), col, false, 1.4)
		canvas.draw_rect(Rect2(cx - 5.0, cy - 12.0, 3.5, 3.0), col, true)
		canvas.draw_rect(Rect2(cx + 1.5, cy - 12.0, 3.5, 3.0), col, true)
		canvas.draw_rect(Rect2(cx - 4.5, cy - 3.0, 9.0, 5.0), Color(0.28, 0.08, 0.06) if is_broken else Color(0.24, 0.96, 0.68), true)
		if is_broken:
			canvas.draw_line(Vector2(cx - 8.0, cy - 8.0), Vector2(cx + 8.0, cy + 8.0), Color(1.0, 0.25, 0.20, 0.95), 1.8)
			canvas.draw_line(Vector2(cx + 8.0, cy - 8.0), Vector2(cx - 8.0, cy + 8.0), Color(1.0, 0.25, 0.20, 0.95), 1.8)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "BRK BAT" if is_broken else "BATTERY", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 9, col)
		if is_broken:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "BROKEN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.98, 0.32, 0.24))
		elif is_shocking:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "SHORTING!", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.45, 0.96, 1.0))
		else:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "+60% PWR", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.34, 0.96, 0.68))
	elif kind == "water_bottle":
		var is_empty := slot_water <= 0.0
		var col := Color(0.45, 0.54, 0.58) if is_empty else (Color(0.58, 0.94, 0.22) if slot_is_toxic else Color(0.24, 0.78, 1.0))
		var fill_col := Color(0.10, 0.14, 0.18) if is_empty else (Color(0.16, 0.34, 0.10) if slot_is_toxic else Color(0.08, 0.26, 0.42))
		canvas.draw_rect(Rect2(cx - 5.5, cy - 8.0, 11.0, 17.0), fill_col, true)
		canvas.draw_rect(Rect2(cx - 5.5, cy - 8.0, 11.0, 17.0), col, false, 1.4)
		canvas.draw_rect(Rect2(cx - 2.5, cy - 12.0, 5.0, 4.0), col, true)
		var lbl := "EMPTY H2O" if is_empty else ("POND H2O" if slot_is_toxic else "WATER")
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 9, col)
		draw_mini_bar(canvas, rect, slot_water / 100.0, col)
	elif kind == "medkit":
		var col := Color(0.96, 0.26, 0.24)
		canvas.draw_rect(Rect2(cx - 11.0, cy - 8.0, 22.0, 16.0), Color(0.88, 0.90, 0.92), true)
		canvas.draw_rect(Rect2(cx - 11.0, cy - 8.0, 22.0, 16.0), Color(0.28, 0.34, 0.38), false, 1.4)
		canvas.draw_rect(Rect2(cx - 4.0, cy - 11.0, 8.0, 3.0), Color(0.28, 0.34, 0.38), true)
		canvas.draw_rect(Rect2(cx - 5.0, cy - 1.5, 10.0, 3.0), col, true)
		canvas.draw_rect(Rect2(cx - 1.5, cy - 5.0, 3.0, 10.0), col, true)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "MEDKIT", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 9, Color(0.94, 0.96, 0.98))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "+50 HP", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.32, 0.96, 0.56))
	elif kind == "revival":
		var cyan_r := Color(0.20, 0.95, 0.88)
		canvas.draw_rect(Rect2(cx - 11.0, cy - 8.0, 22.0, 16.0), Color(0.12, 0.17, 0.22), true)
		canvas.draw_rect(Rect2(cx - 11.0, cy - 8.0, 22.0, 16.0), cyan_r, false, 1.5)
		canvas.draw_rect(Rect2(cx - 7.0, cy - 3.0, 14.0, 6.0), Color(0.08, 0.28, 0.30), true)
		canvas.draw_polyline(PackedVector2Array([
			Vector2(cx - 7.0, cy),
			Vector2(cx - 3.5, cy),
			Vector2(cx - 1.5, cy - 5.0),
			Vector2(cx + 1.0, cy + 5.0),
			Vector2(cx + 3.0, cy),
			Vector2(cx + 7.0, cy),
		]), Color(0.26, 1.0, 0.62), 1.6)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "REVIVAL", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.90, 0.98, 1.0))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "CREW 20%", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 7, cyan_r)
	elif kind == "antidote":
		var emerald := Color(0.22, 0.96, 0.62)
		canvas.draw_rect(Rect2(cx - 5.0, cy - 8.0, 10.0, 17.0), Color(0.10, 0.36, 0.26), true)
		canvas.draw_rect(Rect2(cx - 5.0, cy - 8.0, 10.0, 17.0), emerald, false, 1.5)
		canvas.draw_rect(Rect2(cx - 3.0, cy - 4.0, 6.0, 10.0), emerald, true)
		canvas.draw_rect(Rect2(cx - 3.0, cy - 12.0, 6.0, 4.0), Color(0.72, 0.84, 0.82), true)
		canvas.draw_line(Vector2(cx, cy - 15.0), Vector2(cx, cy - 12.0), Color(0.86, 0.92, 0.96), 1.6)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "ANTIDOTE", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.90, 0.98, 0.94))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "CURE TOXIN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 7, emerald)
	elif kind == "black_box":
		var orange := Color(0.96, 0.44, 0.12)
		canvas.draw_rect(Rect2(cx - 12.0, cy - 8.0, 24.0, 17.0), Color(0.18, 0.12, 0.08), true)
		canvas.draw_rect(Rect2(cx - 12.0, cy - 8.0, 24.0, 17.0), orange, false, 1.6)
		canvas.draw_rect(Rect2(cx - 8.0, cy - 3.0, 16.0, 3.0), orange, true)
		canvas.draw_rect(Rect2(cx - 5.0, cy + 2.0, 10.0, 2.5), Color(0.28, 0.95, 1.0), true)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "BLACK BOX", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(1.0, 0.72, 0.36))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "HEAVY", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(1.0, 0.54, 0.18))
	elif kind == "rover_case":
		var orange := Color(1.0, 0.58, 0.16)
		canvas.draw_rect(Rect2(cx - 12.0, cy - 7.0, 24.0, 15.0), Color(0.16, 0.18, 0.21), true)
		canvas.draw_rect(Rect2(cx - 12.0, cy - 7.0, 24.0, 15.0), orange, false, 1.5)
		canvas.draw_rect(Rect2(cx - 5.0, cy - 11.0, 10.0, 4.0), Color(0.32, 0.36, 0.40), false, 1.4)
		canvas.draw_rect(Rect2(cx - 5.0, cy - 1.5, 10.0, 3.0), Color(1.0, 0.34, 0.14), true)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "ROVER CASE", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.95, 0.92, 0.86))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "THROW [G]", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, orange)
	elif kind == "rover_aki":
		var cyan := Color(0.88, 0.34, 0.28) if is_broken else (Color(0.45, 0.96, 1.0) if is_shocking else (Color(0.24, 0.92, 0.98) if fl_bat > 0.0 else Color(0.45, 0.54, 0.58)))
		canvas.draw_rect(Rect2(cx - 12.0, cy - 6.0, 24.0, 15.0), Color(0.12, 0.16, 0.22), true)
		canvas.draw_rect(Rect2(cx - 12.0, cy - 6.0, 24.0, 15.0), cyan, false, 1.5)
		canvas.draw_rect(Rect2(cx - 9.0, cy - 10.0, 5.0, 4.0), Color(0.94, 0.24, 0.20), true)
		canvas.draw_rect(Rect2(cx + 4.0, cy - 10.0, 5.0, 4.0), Color(0.22, 0.54, 0.98), true)
		canvas.draw_rect(Rect2(cx - 10.0, cy + 1.0, 20.0, 3.0), Color(0.35, 0.12, 0.10) if is_broken else Color(0.94, 0.68, 0.16), true)
		if is_broken:
			canvas.draw_line(Vector2(cx - 10.0, cy - 6.0), Vector2(cx + 10.0, cy + 8.0), Color(1.0, 0.25, 0.20, 0.95), 1.8)
			canvas.draw_line(Vector2(cx + 10.0, cy - 6.0), Vector2(cx - 10.0, cy + 8.0), Color(1.0, 0.25, 0.20, 0.95), 1.8)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "BRK AKI" if is_broken else "ROVER AKI", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, cyan if is_broken else Color(0.92, 0.96, 0.99))
		if is_broken:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "BROKEN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.98, 0.32, 0.24))
		elif is_shocking:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "SHORTING!", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.45, 0.96, 1.0))
		else:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "%d%% CHARGE" % ceili(fl_bat), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, cyan)
	elif kind == "fuel_can":
		var red_c := Color(0.96, 0.30, 0.20) if fl_bat > 0.0 else Color(0.45, 0.40, 0.38)
		canvas.draw_rect(Rect2(cx - 10.0, cy - 8.0, 20.0, 18.0), Color(0.68, 0.14, 0.12), true)
		canvas.draw_rect(Rect2(cx - 10.0, cy - 8.0, 20.0, 18.0), red_c, false, 1.4)
		canvas.draw_rect(Rect2(cx + 3.0, cy - 12.0, 5.0, 4.0), Color(0.96, 0.78, 0.18), true)
		canvas.draw_line(Vector2(cx - 6.0, cy - 4.0), Vector2(cx + 6.0, cy + 6.0), Color(0.98, 0.78, 0.20), 1.6)
		canvas.draw_line(Vector2(cx + 6.0, cy - 4.0), Vector2(cx - 6.0, cy + 6.0), Color(0.98, 0.78, 0.20), 1.6)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "FUEL CAN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.96, 0.92, 0.88))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "%.1f/%.0f L" % [Supply.can_liters(fl_bat), Supply.CAN_LITERS], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(1.0, 0.62, 0.22))
	elif kind == "toolbox":
		var blue_c := Color(0.28, 0.72, 0.96)
		canvas.draw_rect(Rect2(cx - 5.0, cy - 12.0, 10.0, 4.0), Color(0.75, 0.82, 0.88), false, 1.4)
		canvas.draw_rect(Rect2(cx - 12.0, cy - 8.0, 24.0, 16.0), Color(0.14, 0.34, 0.56), true)
		canvas.draw_rect(Rect2(cx - 12.0, cy - 8.0, 24.0, 16.0), blue_c, false, 1.5)
		canvas.draw_rect(Rect2(cx - 8.0, cy - 2.0, 4.0, 4.0), Color(0.96, 0.72, 0.16), true)
		canvas.draw_rect(Rect2(cx + 4.0, cy - 2.0, 4.0, 4.0), Color(0.96, 0.72, 0.16), true)
		canvas.draw_line(Vector2(cx - 6.0, cy + 3.0), Vector2(cx + 6.0, cy + 3.0), Color(0.84, 0.90, 0.96), 2.0)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "TOOLBOX", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.94, 0.96, 0.99))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "+40% HULL", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, blue_c)
	elif kind == "flare_gun":
		var fl_o := Color(1.0, 0.42, 0.14)
		canvas.draw_rect(Rect2(cx - 11.0, cy - 7.0, 20.0, 6.0), fl_o, true)
		canvas.draw_rect(Rect2(cx + 7.0, cy - 8.0, 4.0, 8.0), Color(0.96, 0.18, 0.18), true)
		canvas.draw_rect(Rect2(cx - 9.0, cy - 1.0, 6.0, 10.0), Color(0.22, 0.25, 0.30), true)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "FLARE GUN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.98, 0.92, 0.86))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "CALL DROP", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(1.0, 0.36, 0.24))
	elif kind == "warmer":
		var active_heat := (not is_broken) and warmer_on and warmer_bat > 0.0
		var col := Color(0.88, 0.34, 0.28) if is_broken else (Color(1.0, 0.46, 0.14) if active_heat else Color(0.58, 0.49, 0.40))
		canvas.draw_rect(Rect2(cx - 10.0, cy - 8.0, 20.0, 17.0), Color(0.16, 0.18, 0.22), true)
		canvas.draw_rect(Rect2(cx - 10.0, cy - 8.0, 20.0, 17.0), col, false, 1.4)
		canvas.draw_rect(Rect2(cx - 6.0, cy - 5.0, 12.0, 11.0), Color(0.18, 0.11, 0.10) if is_broken else (Color(1.0, 0.38, 0.08) if active_heat else Color(0.32, 0.22, 0.18)), true)
		for wy in [-3.0, 0.5, 4.0]:
			canvas.draw_line(Vector2(cx - 6.0, cy + wy), Vector2(cx + 6.0, cy + wy), Color(0.12, 0.14, 0.18), 1.3)
		if is_broken:
			canvas.draw_line(Vector2(cx - 9.0, cy - 7.0), Vector2(cx + 9.0, cy + 8.0), Color(1.0, 0.28, 0.22, 0.95), 1.8)
			canvas.draw_line(Vector2(cx + 9.0, cy - 7.0), Vector2(cx - 9.0, cy + 8.0), Color(1.0, 0.28, 0.22, 0.95), 1.8)
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "BRK WARM" if is_broken else "WARMER", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8 if is_broken else 9, Color(1.0, 0.72, 0.36) if active_heat else col)
		if is_broken:
			canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "BROKEN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.98, 0.32, 0.24))
		else:
			draw_mini_bar(canvas, rect, warmer_bat / 100.0, Color(1.0, 0.52, 0.16) if active_heat else col)
	elif kind == "tutorial_book":
		var orange_b := Color(0.95, 0.50, 0.16)
		canvas.draw_rect(Rect2(cx - 9.0, cy - 11.0, 18.0, 21.0), Color(0.11, 0.18, 0.27), true)
		canvas.draw_rect(Rect2(cx - 9.0, cy - 11.0, 4.0, 21.0), orange_b, true)
		canvas.draw_rect(Rect2(cx - 9.0, cy - 11.0, 18.0, 21.0), orange_b, false, 1.3)
		canvas.draw_rect(Rect2(cx - 3.0, cy - 7.0, 10.0, 3.0), orange_b, true)
		canvas.draw_circle(Vector2(cx + 2.0, cy + 1.0), 3.0, Color(0.26, 0.94, 1.0))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "GUIDE", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.94, 0.96, 0.98))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), "READ [LMB]", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 7, orange_b)
	elif kind == "backpack" or kind.begins_with("backpack:"):
		var bag_lvl: int = clampi(int(kind.split(":")[1]) if kind.contains(":") else 1, 1, 3)
		var bag_col := Color(0.36, 0.78, 0.58) if bag_lvl == 1 else (Color(0.96, 0.68, 0.24) if bag_lvl == 2 else Color(0.28, 0.92, 0.98))
		var pack_fill := Color(0.12, 0.24, 0.18) if bag_lvl == 1 else (Color(0.28, 0.18, 0.08) if bag_lvl == 2 else Color(0.10, 0.24, 0.30))
		canvas.draw_rect(Rect2(cx - 4.0, cy - 12.0, 8.0, 4.0), bag_col, false, 1.4)
		canvas.draw_rect(Rect2(cx - 9.0, cy - 8.0, 18.0, 18.0), pack_fill, true)
		canvas.draw_rect(Rect2(cx - 9.0, cy - 8.0, 18.0, 18.0), bag_col, false, 1.5)
		canvas.draw_rect(Rect2(cx - 6.0, cy + 1.0, 12.0, 7.0), Color(bag_col.r * 0.65, bag_col.g * 0.65, bag_col.b * 0.65), true)
		canvas.draw_line(Vector2(cx - 9.0, cy - 1.0), Vector2(cx + 9.0, cy - 1.0), bag_col, 1.4)
		var sub_txt := "LV.1 (4 SLOT)" if bag_lvl == 1 else ("LV.2 (6 SLOT)" if bag_lvl == 2 else "LV.3 (7+1)")
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 14.0), "BACKPACK", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, Color(0.94, 0.96, 0.98))
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.end.y - 4.0), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 8, bag_col)
	else:
		canvas.draw_string(font, Vector2(rect.position.x + 2.0, rect.position.y + rect.size.y * 0.56), "EMPTY", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, 9, Color(0.36, 0.42, 0.46))

	if is_shocking and not kind.is_empty():
		var pulse := 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.028)
		var bolt_col := Color(0.45, 0.96, 1.0, pulse)
		canvas.draw_polyline(PackedVector2Array([
			Vector2(cx + 5.0, cy - 13.0),
			Vector2(cx - 3.0, cy - 1.0),
			Vector2(cx + 4.0, cy - 1.0),
			Vector2(cx - 5.0, cy + 11.0),
		]), bolt_col, 2.2)


static func get_kind_accent(kind: String, is_toxic: bool = false, water_level: float = 0.0, is_broken: bool = false, is_shocking: bool = false) -> Color:
	if is_shocking:
		return Color(0.32, 0.92, 1.0, 0.98)
	if is_broken:
		return Color(0.95, 0.30, 0.24, 0.95)
	if kind == "black_box" or kind == "rover_case" or kind == "flare_gun" or kind == "warmer":
		return Color(1.0, 0.56, 0.16, 0.95)
	if kind == "tutorial_book":
		return Color(0.95, 0.50, 0.16, 0.95)
	if kind == "backpack" or kind.begins_with("backpack:"):
		var bag_lvl: int = clampi(int(kind.split(":")[1]) if kind.contains(":") else 1, 1, 3)
		return Color(0.36, 0.78, 0.58, 0.95) if bag_lvl == 1 else (Color(0.96, 0.68, 0.24, 0.95) if bag_lvl == 2 else Color(0.28, 0.92, 0.98, 0.95))
	if kind == "rover_aki":
		return Color(0.24, 0.92, 0.98, 0.95)
	if kind == "fuel_can":
		return Color(0.98, 0.36, 0.20, 0.95)
	if kind == "toolbox":
		return Color(0.28, 0.72, 0.96, 0.95)
	if kind == "revival":
		return Color(0.20, 0.95, 0.88, 0.95)
	if kind == "oxygen":
		return Color(0.30, 0.92, 1.0, 0.95)
	if kind == "water_bottle":
		return Color(0.58, 0.94, 0.22, 0.95) if (water_level > 0.0 and is_toxic) else Color(0.24, 0.78, 1.0, 0.95)
	if kind == "medkit":
		return Color(0.95, 0.28, 0.26, 0.95)
	if kind == "antidote":
		return Color(0.22, 0.96, 0.62, 0.95)
	if kind == "radar":
		return Color(0.28, 0.96, 0.56, 0.95)
	return Color(0.98, 0.84, 0.30, 0.95)
