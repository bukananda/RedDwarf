extends Control

## Compact vehicle health, fuel, Aki and engine fire warning.
const Supply := preload("res://scripts/rover_supply_config.gd")

var aki_installed: bool = true
var rover_fuel: float = 100.0
var rover_battery: float = 100.0
var rover_health: float = 100.0
var burn_remaining: float = 0.0
var rover_exploded: bool = false
var headlights_on: bool = true
var speed_mps: float = 0.0


func set_telemetry(p_fuel: float, p_battery: float, p_lights: bool, p_speed: float, p_has_aki: bool = true, p_health: float = 100.0, p_burn: float = 0.0, p_exploded: bool = false) -> void:
	aki_installed = p_has_aki
	rover_fuel = clampf(p_fuel, 0.0, 100.0)
	rover_battery = clampf(p_battery, 0.0, 100.0)
	rover_health = clampf(p_health, 0.0, 100.0)
	burn_remaining = maxf(0.0, p_burn)
	rover_exploded = p_exploded
	headlights_on = rover_health > 0.0 and aki_installed and p_lights and rover_battery > 0.0
	speed_mps = absf(p_speed)
	if visible:
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 140.0 or h < 126.0:
		return
	var font := ThemeDB.fallback_font
	var critical := rover_health < 20.0 or rover_fuel <= 18.0 or rover_battery <= 15.0
	var frame_col := Color(0.96, 0.34, 0.18, 0.95) if critical else Color(1.0, 0.62, 0.18, 0.84)
	HudItemIcons.draw_chamfered_frame(self, Vector2.ZERO, size, 9.0, frame_col, Color(0.035, 0.045, 0.06, 0.88), true)

	draw_string(font, Vector2(14.0, 21.0), "ROVER // SYSTEMS", HORIZONTAL_ALIGNMENT_LEFT, w - 95.0, 12, Color(1.0, 0.78, 0.36))
	draw_string(font, Vector2(14.0, 21.0), "%.1f m/s" % speed_mps, HORIZONTAL_ALIGNMENT_RIGHT, w - 28.0, 12, Color(0.62, 0.92, 0.98))
	draw_line(Vector2(12.0, 27.0), Vector2(w - 12.0, 27.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.30), 1.0)

	var hull_col := Color(0.98, 0.25, 0.15) if rover_health < 20.0 else (Color(1.0, 0.69, 0.20) if rover_health < 80.0 else Color(0.35, 0.95, 0.62))
	var hull_label := "HULL INTEGRITY"
	if rover_exploded:
		hull_label = "HULL [DESTROYED]"
	elif rover_health <= 0.0:
		hull_label = "FIRE! EXIT [E]"
	elif rover_health < 20.0:
		hull_label = "HULL [CRITICAL]"
	var hull_tag := "%d%%" % ceili(rover_health) if rover_health > 0.0 or rover_exploded else "0%% | %.1fs" % burn_remaining
	_draw_gauge(font, 44.0, hull_label, hull_tag, rover_health / 100.0, hull_col)
	var leaking := rover_health > 0.0 and rover_health < 20.0 and not rover_exploded
	var fuel_col := Color(0.96, 0.28, 0.20) if (rover_fuel <= 18.0 or leaking) else (Color(1.0, 0.68, 0.16) if rover_fuel <= 45.0 else Color(0.98, 0.52, 0.14))
	var fuel_label := "FUEL [LEAK!]" if leaking else "FUEL (BENSIN)"
	var fuel_tag := "%.1f/%.0f L · %d%%" % [Supply.tank_liters(rover_fuel), Supply.TANK_LITERS, ceili(rover_fuel)]
	_draw_gauge(font, 77.0, fuel_label, fuel_tag, rover_fuel / 100.0, fuel_col)
	var bat_col := Color(0.95, 0.28, 0.22) if (rover_battery <= 15.0 or (leaking and headlights_on)) else (Color(1.0, 0.82, 0.22) if rover_battery <= 45.0 else Color(0.28, 0.92, 0.96))
	var light_state := "[MISSING]" if not aki_installed else ("[EMPTY]" if rover_battery <= 0.0 else ("[ON]" if headlights_on else "[OFF]"))
	var aki_label := "AKI %s%s" % [light_state, " [2.5x]" if (leaking and headlights_on) else ""]
	_draw_gauge(font, 110.0, aki_label, "%d%%" % ceili(rover_battery) if aki_installed else "--", rover_battery / 100.0, bat_col)


func _draw_gauge(font: Font, y: float, label: String, value: String, ratio: float, col: Color) -> void:
	draw_string(font, Vector2(14.0, y), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 120.0, 11, Color(0.86, 0.90, 0.94))
	draw_string(font, Vector2(14.0, y), value, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 28.0, 11, col)
	var rect := Rect2(14.0, y + 5.0, size.x - 28.0, 10.0)
	draw_rect(rect, Color(0.08, 0.11, 0.15, 0.95), true)
	if ratio > 0.004:
		draw_rect(Rect2(rect.position + Vector2.ONE, Vector2((rect.size.x - 2.0) * clampf(ratio, 0.0, 1.0), rect.size.y - 2.0)), col, true)
	draw_rect(rect, Color(col.r, col.g, col.b, 0.42), false, 1.0)
