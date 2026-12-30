extends Control

## Stylized retro-sci-fi astronaut visor telemetry HUD:
## chamfered tactical frame, radial O2 pressure gauge, live ECG pulse waveform,
## and 14-segment slanted health cells.

const HP_SEGMENTS: int = 14
const ECG_SAMPLES: int = 44

var health: float = 100.0
var max_health: float = 100.0
var oxygen: float = 100.0
var max_oxygen: float = 100.0
var hydration: float = 100.0
var max_hydration: float = 100.0
var cold: float = 0.0
var max_cold: float = 100.0
var poison_level: float = 0.0

var _pulse_time: float = 0.0
var _ecg_phase: float = 0.0


func set_vitals(p_health: float, p_oxygen: float, p_hydration: float = 100.0, p_poison: float = 0.0, p_cold: float = 0.0) -> void:
	health = clampf(p_health, 0.0, max_health)
	oxygen = clampf(p_oxygen, 0.0, max_oxygen)
	hydration = clampf(p_hydration, 0.0, max_hydration)
	poison_level = clampf(p_poison, 0.0, 1.0)
	cold = clampf(p_cold, 0.0, max_cold)


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta * 5.0
	var stress := 1.0
	if health <= 30.0 or oxygen <= 20.0 or hydration <= 18.0 or cold >= 75.0 or poison_level > 0.05:
		stress = 2.05
	elif health <= 60.0 or oxygen <= 45.0 or hydration <= 40.0 or cold >= 45.0:
		stress = 1.45
	_ecg_phase = fmod(_ecg_phase + delta * 1.15 * stress, 1.0)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 120.0 or h < 96.0:
		return

	var hp_ratio := clampf(health / maxf(1.0, max_health), 0.0, 1.0)
	var o2_ratio := clampf(oxygen / maxf(1.0, max_oxygen), 0.0, 1.0)
	var hyd_ratio := clampf(hydration / maxf(1.0, max_hydration), 0.0, 1.0)
	var cold_ratio := clampf(cold / maxf(1.0, max_cold), 0.0, 1.0)
	var poisoned := poison_level > 0.05
	var freezing := cold_ratio >= 0.75
	var critical := (hp_ratio <= 0.28) or (o2_ratio <= 0.20) or (hyd_ratio <= 0.15) or (cold_ratio >= 0.90)
	var blink := 0.62 + 0.38 * sin(_pulse_time * 1.4)

	var hp_col := _pick_hp_color(hp_ratio, blink)
	var o2_col := _pick_o2_color(o2_ratio, blink)
	var hyd_col := _pick_hyd_color(hyd_ratio, blink)
	var cold_col := _pick_cold_color(cold_ratio, blink)
	var poison_col := Color(0.64, 0.94, 0.20, blink)
	var ecg_col := hp_col.lerp(Color(0.70, 0.96, 0.22), 0.65 * clampf(poison_level, 0.0, 1.0)) if poisoned else hp_col
	var frame_col := Color(0.95, 0.24, 0.18, 0.85 * blink) if critical else (poison_col if poisoned else Color(0.32, 0.52, 0.58, 0.72))

	# 1. Chamfered Dark Obsidian Visor Backing + Scanlines + Corner Brackets
	var cut := 10.0
	var bg_pts := PackedVector2Array([
		Vector2(cut, 0.0), Vector2(w - 2.0, 0.0),
		Vector2(w, 2.0), Vector2(w, h - cut),
		Vector2(w - cut, h), Vector2(2.0, h),
		Vector2(0.0, h - 2.0), Vector2(0.0, cut),
	])
	draw_colored_polygon(bg_pts, Color(0.035, 0.045, 0.06, 0.86))
	for sy in range(4, int(h) - 2, 4):
		draw_line(Vector2(4.0, float(sy)), Vector2(w - 4.0, float(sy)), Color(0.0, 0.0, 0.0, 0.22), 1.0)

	var outline := bg_pts
	outline.append(bg_pts[0])
	draw_polyline(outline, Color(frame_col.r, frame_col.g, frame_col.b, 0.42), 1.2)
	_draw_corner_brackets(w, h, cut, frame_col)

	# 2. Left Radial Oxygen Tank Pressure Gauge
	var o2_center := Vector2(54.0, h * 0.5)
	var o2_radius := 34.0
	var start_ang := deg_to_rad(135.0)
	var sweep_ang := deg_to_rad(270.0)

	draw_circle(o2_center, o2_radius - 7.0, Color(0.02, 0.03, 0.045, 0.90))
	draw_arc(o2_center, o2_radius, start_ang, start_ang + sweep_ang, 32, Color(0.14, 0.19, 0.24, 0.95), 7.5)
	if o2_ratio > 0.005:
		draw_arc(o2_center, o2_radius, start_ang, start_ang + sweep_ang * o2_ratio, 32, o2_col, 7.5)
	for t_idx in range(7):
		var a := start_ang + (float(t_idx) / 6.0) * sweep_ang
		var p0 := o2_center + Vector2(cos(a), sin(a)) * (o2_radius - 9.0)
		var p1 := o2_center + Vector2(cos(a), sin(a)) * (o2_radius + 4.5)
		draw_line(p0, p1, Color(0.55, 0.72, 0.78, 0.55), 1.2)

	var font := ThemeDB.fallback_font
	var o2_str := "%d%%" % ceili(oxygen)
	draw_string(font, o2_center + Vector2(-22.0, 4.0), o2_str, HORIZONTAL_ALIGNMENT_CENTER, 44.0, 14, o2_col)
	draw_string(font, o2_center + Vector2(-18.0, 18.0), "O2", HORIZONTAL_ALIGNMENT_CENTER, 36.0, 10, Color(0.68, 0.78, 0.84, 0.9))

	# Vertical tactical divider
	draw_line(Vector2(102.0, 10.0), Vector2(102.0, h - 10.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.35), 1.0)

	# 3. Right Side: Live ECG + 14 Slanted HP Cells + Hydration Bar
	var rx := 112.0
	var rw := w - rx - 12.0
	draw_string(font, Vector2(rx, 19.0), "HP %d" % ceili(health), HORIZONTAL_ALIGNMENT_RIGHT, rw, 13, hp_col)

	var ecg_rect := Rect2(rx, 23.0, rw, 22.0)
	draw_rect(ecg_rect, Color(0.02, 0.035, 0.04, 0.92), true)
	draw_rect(ecg_rect, Color(ecg_col.r, ecg_col.g, ecg_col.b, 0.25), false, 1.0)
	draw_line(Vector2(rx, ecg_rect.position.y + 11.0), Vector2(rx + rw, ecg_rect.position.y + 11.0), Color(0.18, 0.28, 0.28, 0.35), 1.0)
	_draw_ecg_trace(ecg_rect, ecg_col)

	var seg_y := 49.0
	var seg_h := 13.0
	var gap := 2.5
	var skew := 3.0
	var seg_w := (rw - skew - gap * float(HP_SEGMENTS - 1)) / float(HP_SEGMENTS)
	var lit_count := int(round(hp_ratio * float(HP_SEGMENTS)))
	if health > 0.0 and lit_count == 0:
		lit_count = 1

	for i in range(HP_SEGMENTS):
		var sx := rx + float(i) * (seg_w + gap)
		var poly := PackedVector2Array([
			Vector2(sx + skew, seg_y),
			Vector2(sx + skew + seg_w, seg_y),
			Vector2(sx + seg_w, seg_y + seg_h),
			Vector2(sx, seg_y + seg_h),
		])
		var is_lit := i < lit_count
		var col := hp_col if is_lit else Color(0.11, 0.14, 0.17, 0.85)
		draw_colored_polygon(poly, col)
		if is_lit:
			draw_line(poly[0], poly[1], Color(1.0, 1.0, 1.0, 0.35), 1.0)

	# Hydration Row (droplet icon + HYD % + chamfered fluid bar)
	var drop_cx := rx + 5.0
	var drop_cy := 77.0
	var drop_poly := PackedVector2Array([
		Vector2(drop_cx, drop_cy - 5.0),
		Vector2(drop_cx + 3.6, drop_cy + 0.5),
		Vector2(drop_cx + 2.4, drop_cy + 3.6),
		Vector2(drop_cx, drop_cy + 4.4),
		Vector2(drop_cx - 2.4, drop_cy + 3.6),
		Vector2(drop_cx - 3.6, drop_cy + 0.5),
	])
	draw_colored_polygon(drop_poly, hyd_col)
	draw_string(font, Vector2(rx + 12.0, 81.0), "HYD", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 11, Color(0.68, 0.82, 0.90))
	draw_string(font, Vector2(rx, 81.0), "%d%%" % ceili(hydration), HORIZONTAL_ALIGNMENT_RIGHT, rw, 11, hyd_col)

	var hyd_bar_rect := Rect2(rx, 85.0, rw, 9.0)
	draw_rect(hyd_bar_rect, Color(0.08, 0.11, 0.15, 0.95), true)
	if hyd_ratio > 0.005:
		var fill_w := (rw - 2.0) * hyd_ratio
		draw_rect(Rect2(rx + 1.0, 86.0, fill_w, 7.0), hyd_col, true)
		draw_line(Vector2(rx + 1.0, 86.5), Vector2(rx + 1.0 + fill_w, 86.5), Color(1.0, 1.0, 1.0, 0.35), 1.0)
	draw_rect(hyd_bar_rect, Color(hyd_col.r, hyd_col.g, hyd_col.b, 0.38), false, 1.0)
	for tick_i in range(1, 4):
		var tx := rx + rw * (float(tick_i) * 0.25)
		draw_line(Vector2(tx, 85.0), Vector2(tx, 94.0), Color(0.02, 0.04, 0.06, 0.65), 1.0)

	# Coldness / Frost Row (snowflake icon + COLD % + icy gauge bar)
	var fl_cx := rx + 5.0
	var fl_cy := 105.0
	for k in range(3):
		var ang := float(k) * (PI / 3.0)
		var d := Vector2(cos(ang), sin(ang)) * 4.4
		draw_line(Vector2(fl_cx, fl_cy) - d, Vector2(fl_cx, fl_cy) + d, cold_col, 1.3)
	draw_string(font, Vector2(rx + 12.0, 109.0), "COLD", HORIZONTAL_ALIGNMENT_LEFT, 42.0, 11, Color(0.68, 0.86, 0.96))
	draw_string(font, Vector2(rx, 109.0), "%d%%" % ceili(cold), HORIZONTAL_ALIGNMENT_RIGHT, rw, 11, cold_col)

	var cold_bar_rect := Rect2(rx, 113.0, rw, 8.0)
	draw_rect(cold_bar_rect, Color(0.08, 0.11, 0.15, 0.95), true)
	if cold_ratio > 0.005:
		var cfill_w := (rw - 2.0) * cold_ratio
		draw_rect(Rect2(rx + 1.0, 114.0, cfill_w, 6.0), cold_col, true)
		draw_line(Vector2(rx + 1.0, 114.5), Vector2(rx + 1.0 + cfill_w, 114.5), Color(1.0, 1.0, 1.0, 0.35), 1.0)
	draw_rect(cold_bar_rect, Color(cold_col.r, cold_col.g, cold_col.b, 0.38), false, 1.0)
	for tick_i in range(1, 4):
		var tx := rx + rw * (float(tick_i) * 0.25)
		draw_line(Vector2(tx, 113.0), Vector2(tx, 121.0), Color(0.02, 0.04, 0.06, 0.65), 1.0)

	# 4. Compact status alert row
	if poisoned:
		draw_circle(Vector2(rx + 4.0, 134.0), 3.2, poison_col)
		var p_msg := "TOXIC! CRITICAL!" if critical else "POISONED"
		draw_string(font, Vector2(rx + 12.0, 138.0), p_msg, HORIZONTAL_ALIGNMENT_LEFT, rw - 12.0, 11, poison_col)
	elif critical:
		draw_circle(Vector2(rx + 4.0, 134.0), 3.2, Color(0.98, 0.28, 0.20, blink))
		draw_string(font, Vector2(rx + 12.0, 138.0), "CRITICAL!", HORIZONTAL_ALIGNMENT_LEFT, rw - 12.0, 11, Color(0.98, 0.30, 0.22, blink))
	elif freezing:
		draw_circle(Vector2(rx + 4.0, 134.0), 3.2, cold_col)
		draw_string(font, Vector2(rx + 12.0, 138.0), "HYPOTHERMIA!", HORIZONTAL_ALIGNMENT_LEFT, rw - 12.0, 11, cold_col)
	elif cold_ratio >= 0.45:
		draw_circle(Vector2(rx + 4.0, 134.0), 3.2, cold_col)
		draw_string(font, Vector2(rx + 12.0, 138.0), "FREEZING COLD", HORIZONTAL_ALIGNMENT_LEFT, rw - 12.0, 11, cold_col)
	elif o2_ratio <= 0.35:
		draw_circle(Vector2(rx + 4.0, 134.0), 3.2, Color(0.96, 0.64, 0.18))
		draw_string(font, Vector2(rx + 12.0, 138.0), "LOW O2", HORIZONTAL_ALIGNMENT_LEFT, rw - 12.0, 11, Color(0.96, 0.68, 0.22))
	elif hyd_ratio <= 0.32:
		draw_circle(Vector2(rx + 4.0, 134.0), 3.2, hyd_col)
		draw_string(font, Vector2(rx + 12.0, 138.0), "DEHYDRATED", HORIZONTAL_ALIGNMENT_LEFT, rw - 12.0, 11, hyd_col)


func _draw_corner_brackets(w: float, h: float, cut: float, col: Color) -> void:
	var b := 12.0
	# Top-left chamfer accent, top-right, bottom-left, bottom-right chamfer
	draw_line(Vector2(0.0, cut), Vector2(cut, 0.0), col, 2.0)
	draw_line(Vector2(cut, 0.0), Vector2(cut + b, 0.0), col, 2.0)
	draw_line(Vector2(0.0, cut), Vector2(0.0, cut + b), col, 2.0)
	draw_line(Vector2(w - b, 0.0), Vector2(w, 0.0), col, 2.0)
	draw_line(Vector2(w, 0.0), Vector2(w, b), col, 2.0)
	draw_line(Vector2(0.0, h - b), Vector2(0.0, h), col, 2.0)
	draw_line(Vector2(0.0, h), Vector2(b, h), col, 2.0)
	draw_line(Vector2(w - cut, h), Vector2(w, h - cut), col, 2.0)


func _draw_ecg_trace(rect: Rect2, col: Color) -> void:
	var pts := PackedVector2Array()
	var mid_y := rect.position.y + rect.size.y * 0.55
	var amp := rect.size.y * 0.38
	for i in range(ECG_SAMPLES):
		var u := float(i) / float(ECG_SAMPLES - 1)
		var x := rect.position.x + 3.0 + u * (rect.size.x - 6.0)
		var phase := fmod(u - _ecg_phase + 1.0, 1.0)
		var pulse := 0.0
		if phase > 0.72 and phase < 0.77:
			pulse = -0.25
		elif phase >= 0.77 and phase < 0.81:
			pulse = 0.92 * (1.0 - absf(phase - 0.79) / 0.02)
		elif phase >= 0.81 and phase < 0.85:
			pulse = -0.45 * (1.0 - absf(phase - 0.83) / 0.02)
		elif phase >= 0.87 and phase < 0.93:
			pulse = 0.24 * sin(((phase - 0.87) / 0.06) * PI)
		pts.append(Vector2(x, mid_y - pulse * amp))
	draw_polyline(pts, col, 1.6, true)


func _pick_hp_color(ratio: float, blink: float) -> Color:
	if ratio <= 0.28:
		return Color(0.98 * blink, 0.22, 0.20)
	if ratio <= 0.58:
		return Color(0.96, 0.62, 0.16)
	return Color(0.24, 0.88, 0.48)


func _pick_o2_color(ratio: float, blink: float) -> Color:
	if ratio <= 0.20:
		return Color(0.98 * blink, 0.30, 0.18)
	if ratio <= 0.40:
		return Color(0.96, 0.66, 0.18)
	return Color(0.24, 0.82, 0.98)


func _pick_hyd_color(ratio: float, blink: float) -> Color:
	if ratio <= 0.15:
		return Color(0.98 * blink, 0.26, 0.22)
	if ratio <= 0.35:
		return Color(0.96, 0.66, 0.18)
	return Color(0.22, 0.72, 1.0)


func _pick_cold_color(ratio: float, blink: float) -> Color:
	if ratio >= 0.75:
		return Color(0.76 * blink, 0.88, 1.0)
	if ratio >= 0.42:
		return Color(0.42, 0.84, 1.0)
	return Color(0.28, 0.64, 0.88)
