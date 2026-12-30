extends Control

## Retro-sci-fi optical telescope eyepiece vignette & rangefinder reticle.

var magnification: float = 4.2


func set_magnification(mag: float) -> void:
	magnification = clampf(mag, 1.0, 20.0)
	if visible:
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 100.0 or h < 100.0:
		return

	var center := Vector2(w * 0.5, h * 0.5)
	var radius := minf(w, h) * 0.43

	# Black matte mask outside circular optical lens aperture
	var ring_steps := 48
	var outer_r := maxf(w, h)
	var mask_col := Color(0.01, 0.015, 0.02, 0.96)
	for i in range(ring_steps):
		var a0 := (float(i) / float(ring_steps)) * TAU
		var a1 := (float(i + 1) / float(ring_steps)) * TAU
		var p_in0 := center + Vector2(cos(a0), sin(a0)) * radius
		var p_in1 := center + Vector2(cos(a1), sin(a1)) * radius
		var p_out0 := center + Vector2(cos(a0), sin(a0)) * outer_r
		var p_out1 := center + Vector2(cos(a1), sin(a1)) * outer_r
		draw_colored_polygon(PackedVector2Array([p_in0, p_in1, p_out1, p_out0]), mask_col)

	# Lens bezel ring + subtle cyan crosshair ticks
	var hud_col := Color(0.35, 0.88, 0.96, 0.78)
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.18, 0.46, 0.54, 0.92), 3.0)
	draw_arc(center, radius - 8.0, 0.0, TAU, 64, Color(0.35, 0.88, 0.96, 0.35), 1.2)

	draw_line(center + Vector2(-radius + 18.0, 0.0), center + Vector2(-14.0, 0.0), Color(hud_col.r, hud_col.g, hud_col.b, 0.45), 1.0)
	draw_line(center + Vector2(14.0, 0.0), center + Vector2(radius - 18.0, 0.0), Color(hud_col.r, hud_col.g, hud_col.b, 0.45), 1.0)
	draw_line(center + Vector2(0.0, -radius + 18.0), center + Vector2(0.0, -14.0), Color(hud_col.r, hud_col.g, hud_col.b, 0.45), 1.0)
	draw_line(center + Vector2(0.0, 14.0), center + Vector2(0.0, radius - 18.0), Color(hud_col.r, hud_col.g, hud_col.b, 0.45), 1.0)
	draw_arc(center, 14.0, 0.0, TAU, 24, hud_col, 1.2)

	for t in range(-4, 5):
		if t == 0:
			continue
		var off := float(t) * 28.0
		var tick_len := 7.0 if (t % 2 == 0) else 4.0
		draw_line(center + Vector2(off, -tick_len), center + Vector2(off, tick_len), hud_col, 1.2)
		draw_line(center + Vector2(-tick_len, off), center + Vector2(tick_len, off), hud_col, 1.2)

	var font := ThemeDB.fallback_font
	var mag_str := "OPTICS  %.1fx" % magnification
	draw_string(font, center + Vector2(-radius + 26.0, -radius + 36.0), mag_str, HORIZONTAL_ALIGNMENT_LEFT, 180.0, 16, hud_col)
	draw_string(font, Vector2(center.x - 160.0, h - 26.0), "[Scroll] Zoom   |   [E / Esc] Exit Telescope", HORIZONTAL_ALIGNMENT_CENTER, 320.0, 14, Color(0.82, 0.92, 0.96, 0.9))
