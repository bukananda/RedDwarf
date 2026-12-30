extends Control

## Retro-sci-fi chamfered HUD timing bar for escaping quicksand traps.

var bar_pos: float = 0.5
var green_min: float = 0.36
var green_max: float = 0.64
var hits: int = 0
var required_hits: int = 3
var feedback_timer: float = 0.0
var feedback_ok: bool = false


func set_escape_state(p_pos: float, p_min: float, p_max: float, p_hits: int, p_req: int, p_fb_timer: float, p_fb_ok: bool) -> void:
	bar_pos = clampf(p_pos, 0.0, 1.0)
	green_min = clampf(p_min, 0.02, 0.90)
	green_max = clampf(p_max, green_min + 0.03, 0.98)
	hits = maxi(0, p_hits)
	required_hits = maxi(1, p_req)
	feedback_timer = maxf(0.0, p_fb_timer)
	feedback_ok = p_fb_ok
	if visible:
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 200.0 or h < 88.0:
		return
	var font := ThemeDB.fallback_font

	# Chamfered tactical frame matching BiometricHud / RoverTelemetryHud
	var frame_col := Color(0.95, 0.66, 0.22, 0.88)
	if feedback_timer > 0.0:
		frame_col = Color(0.26, 0.96, 0.56, 0.96) if feedback_ok else Color(0.98, 0.26, 0.22, 0.96)
	HudItemIcons.draw_chamfered_frame(self, Vector2.ZERO, size, 9.0, frame_col, Color(0.03, 0.04, 0.06, 0.90), true)

	# Header bar
	var header_text := "QUICKSAND // ESCAPE"
	var header_col := Color(1.0, 0.78, 0.36)
	if feedback_timer > 0.0:
		header_text = "TRACTION LOCKED!" if feedback_ok else "SLIPPED! SINKING..."
		header_col = Color(0.32, 0.98, 0.58) if feedback_ok else Color(1.0, 0.32, 0.26)
	draw_string(font, Vector2(14.0, 21.0), header_text, HORIZONTAL_ALIGNMENT_LEFT, w - 110.0, 12, header_col)
	draw_string(font, Vector2(14.0, 21.0), "%d / %d HITS" % [mini(hits, required_hits), required_hits], HORIZONTAL_ALIGNMENT_RIGHT, w - 28.0, 11, Color(0.62, 0.92, 0.98))
	draw_line(Vector2(12.0, 27.0), Vector2(w - 12.0, 27.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.28), 1.0)

	# Recessed timing rail
	var bx := 16.0
	var by := 40.0
	var bw := w - 32.0
	var bh := 22.0
	var gx0 := bx + bw * green_min
	var gx1 := bx + bw * green_max

	# Track background & subtle scale ticks
	draw_rect(Rect2(bx - 1.0, by - 1.0, bw + 2.0, bh + 2.0), Color(0.02, 0.03, 0.04, 0.98), true)
	draw_rect(Rect2(bx, by, gx0 - bx, bh), Color(0.54, 0.14, 0.16, 0.92), true)
	draw_rect(Rect2(gx1, by, (bx + bw) - gx1, bh), Color(0.54, 0.14, 0.16, 0.92), true)

	# Target emerald zone (shrinks dynamically with each successful hit)
	var green_w := maxf(4.0, gx1 - gx0)
	draw_rect(Rect2(gx0, by, green_w, bh), Color(0.14, 0.88, 0.46, 0.96), true)
	draw_rect(Rect2(gx0, by, green_w, 4.0), Color(0.48, 1.0, 0.72, 0.90), true)

	# Crisp dividers & tactical tick marks
	for tick_idx in range(1, 10):
		var tx := bx + bw * (float(tick_idx) * 0.1)
		draw_line(Vector2(tx, by + bh - 4.0), Vector2(tx, by + bh), Color(0.9, 0.95, 1.0, 0.22), 1.0)
	draw_line(Vector2(gx0, by - 2.0), Vector2(gx0, by + bh + 2.0), Color(0.85, 1.0, 0.90, 0.92), 1.5)
	draw_line(Vector2(gx1, by - 2.0), Vector2(gx1, by + bh + 2.0), Color(0.85, 1.0, 0.90, 0.92), 1.5)
	draw_rect(Rect2(bx, by, bw, bh), Color(0.42, 0.56, 0.68, 0.45), false, 1.0)

	# Moving vertical reticle beam + top/bottom tactical chevrons
	var px := bx + bw * bar_pos
	var pointer_in_green := bar_pos >= green_min and bar_pos <= green_max
	var needle_col := Color(0.98, 0.96, 0.42) if pointer_in_green else Color(0.96, 0.98, 1.0)
	draw_line(Vector2(px, by - 4.0), Vector2(px, by + bh + 4.0), Color(0.02, 0.03, 0.04, 0.9), 4.0)
	draw_line(Vector2(px, by - 4.0), Vector2(px, by + bh + 4.0), needle_col, 2.0)

	var top_tri := PackedVector2Array([Vector2(px - 5.5, by - 8.0), Vector2(px + 5.5, by - 8.0), Vector2(px, by - 1.0)])
	var bot_tri := PackedVector2Array([Vector2(px, by + bh + 1.0), Vector2(px - 5.5, by + bh + 8.0), Vector2(px + 5.5, by + bh + 8.0)])
	draw_colored_polygon(top_tri, needle_col)
	draw_colored_polygon(bot_tri, needle_col)

	# Bottom progress segments + [SPACE] hint
	var seg_gap := 6.0
	var seg_w := 34.0
	var seg_h := 6.0
	var seg_y := h - 18.0
	for k in range(required_hits):
		var sx := 16.0 + float(k) * (seg_w + seg_gap)
		var filled := k < hits
		var s_col := Color(0.24, 0.94, 0.56) if filled else Color(0.14, 0.18, 0.24)
		draw_rect(Rect2(sx, seg_y, seg_w, seg_h), s_col, true)
		draw_rect(Rect2(sx, seg_y, seg_w, seg_h), Color(0.38, 0.52, 0.62, 0.55), false, 1.0)

	draw_string(font, Vector2(14.0, h - 11.0), "PRESS [SPACE] ON GREEN", HORIZONTAL_ALIGNMENT_RIGHT, w - 28.0, 11, Color(0.76, 0.84, 0.92))
