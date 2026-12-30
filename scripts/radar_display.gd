extends Control

## Live 2D CRT radar sweep renderer for the handheld SAR Bio-Radar.
## Supports power OFF / depleted battery states and MAX_RANGE cutoff.
## Home is a permanent navigation waypoint; outposts are local range blips.

const MAX_RANGE: float = 160.0
const SWEEP_SPEED: float = 2.6

# Unified tactical color palette shared with MinimapHud.
const COL_PLAYER := Color(0.98, 0.99, 1.0, 0.96)
const COL_CREW := Color(0.22, 1.0, 0.58, 0.96)
const COL_HOME := Color(0.26, 0.94, 1.0, 1.0)
const COL_LOOKOUT := Color(1.0, 0.72, 0.24, 1.0)
const COL_OUTPOST := Color(0.95, 0.48, 0.18, 1.0)
const COL_BTS_RELAY := Color(0.74, 0.42, 1.0, 1.0)
const COL_LOOT_BOX := Color(1.0, 0.88, 0.26, 1.0)
const COL_ROVER := Color(0.58, 0.96, 0.28, 1.0)
const COL_FALLEN_CREW := Color(0.96, 0.46, 0.66, 0.96)
const COL_BLACK_BOX := Color(1.0, 0.54, 0.14, 1.0)
const COL_MONSTER := Color(1.0, 0.22, 0.18, 0.96)

var tracked_owner: Node3D = null
var radar_on: bool = true
var battery: float = 100.0
var _sweep_angle: float = 0.0
var _pulse_time: float = 0.0


func _process(delta: float) -> void:
	if radar_on and battery > 0.0:
		_sweep_angle = fmod(_sweep_angle + delta * SWEEP_SPEED, TAU)
		_pulse_time += delta * 6.0
	queue_redraw()


func get_detected_targets() -> Dictionary:
	var res := {
		"astronauts": [],
		"fallen_crew": [],
		"monsters": [],
		"outposts": [],
		"bts_relays": [],
		"rovers": [],
		"loot_boxes": [],
		"black_boxes": [],
		"home": null,
	}
	if not radar_on or battery <= 0.0:
		return res
	if not is_instance_valid(tracked_owner) or not tracked_owner.is_inside_tree():
		return res

	var origin := tracked_owner.global_position
	var max_sq := MAX_RANGE * MAX_RANGE

	# The landing site is a known waypoint, not a short-range scan target.
	var home := get_tree().get_first_node_in_group("radar_home") as Node3D
	if is_instance_valid(home):
		res["home"] = home.global_position

	for node in get_tree().get_nodes_in_group("radar_outposts"):
		var target := node as Node3D
		if not is_instance_valid(target) or not target.is_visible_in_tree():
			continue
		var d := target.global_position - origin
		if d.x * d.x + d.z * d.z <= max_sq:
			res["outposts"].append({
				"pos": target.global_position,
				"is_lookout": target.name.contains("Lookout"),
			})

	for node in get_tree().get_nodes_in_group("loot_drop_crates"):
		var target := node as Node3D
		if not is_instance_valid(target) or not target.is_visible_in_tree():
			continue
		var crate_json := str(node.get("loot_json"))
		if crate_json.is_empty() or crate_json == "[]":
			continue
		var d := target.global_position - origin
		if d.x * d.x + d.z * d.z <= max_sq:
			res["loot_boxes"].append({
				"pos": target.global_position,
				"is_supply_drop": not bool(node.get("is_world_cache")),
			})

	for node in get_tree().get_nodes_in_group("rovers"):
		var target := node as Node3D
		if not is_instance_valid(target) or not target.is_visible_in_tree():
			continue
		var d := target.global_position - origin
		if d.x * d.x + d.z * d.z <= max_sq:
			res["rovers"].append(target.global_position)

	for node in get_tree().get_nodes_in_group("radar_astronauts"):
		var target := node as Node3D
		if target == null or target == tracked_owner or not is_instance_valid(target):
			continue
		if target.is_in_group("lootable_survivors"):
			continue
		if not target.is_visible_in_tree():
			continue
		var d := target.global_position - origin
		if d.x * d.x + d.z * d.z <= max_sq:
			res["astronauts"].append(target.global_position)

	for node in get_tree().get_nodes_in_group("lootable_survivors"):
		var target := node as Node3D
		if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
			continue
		var d := target.global_position - origin
		if d.x * d.x + d.z * d.z <= max_sq:
			var searched := bool(target.get("has_been_searched"))
			var items_var: Variant = target.get("loot_items")
			var is_empty := searched and (items_var is Array) and (items_var as Array).is_empty()
			res["fallen_crew"].append({"pos": target.global_position, "empty": is_empty})

	for node in get_tree().get_nodes_in_group("radar_monsters"):
		var target := node as Node3D
		if target == null or not is_instance_valid(target):
			continue
		if not target.is_visible_in_tree():
			continue
		var d := target.global_position - origin
		if d.x * d.x + d.z * d.z <= max_sq:
			res["monsters"].append(target.global_position)

	# Local BTS relay sites + shared 45s Black Box triangulation pings.
	for panel in get_tree().get_nodes_in_group("bts_wiring_panels"):
		if not is_instance_valid(panel):
			continue
		if panel is Node3D:
			var p3 := (panel as Node3D).global_position
			var dp := p3 - origin
			if dp.x * dp.x + dp.z * dp.z <= max_sq:
				res["bts_relays"].append(p3)
		if panel.has_method("get_black_box_ping_info"):
			var info: Dictionary = panel.call("get_black_box_ping_info")
			if bool(info.get("active", false)):
				res["black_boxes"].append({
					"pos": info.get("target", Vector3.ZERO),
					"remaining": float(info.get("remaining", 0.0)),
					"site_id": int(info.get("site_id", 1)),
				})

	return res


func _project_offset(target: Vector3, origin: Vector3, right2: Vector2, fwd2: Vector2, radius: float, padding: float = -1.0) -> Vector2:
	var delta := Vector2(target.x - origin.x, target.z - origin.z)
	var offset := Vector2(delta.dot(right2), -delta.dot(fwd2)) * (radius / MAX_RANGE)
	# Optional clamp keeps complete waypoint icons inside the radar rim.
	return offset.limit_length(maxf(radius - padding, 0.0)) if padding >= 0.0 else offset


func _draw_home_marker(center: Vector2, offset: Vector2) -> void:
	var col := COL_HOME
	var anchor := center + offset
	var blip := anchor
	# Near the dropship, keep H readable beside the player arrow while the
	# short leader still points at its actual location.
	if offset.length_squared() < 17.0 * 17.0:
		blip = center + Vector2(19.0 if offset.x >= 0.0 else -19.0, 0.0)
		draw_line(anchor, blip, Color(col.r, col.g, col.b, 0.65), 1.3)
	draw_circle(blip, 10.0, Color(0.012, 0.026, 0.036, 0.98))
	draw_arc(blip, 10.0, 0.0, TAU, 24, col, 1.4)
	# Pixel-friendly H glyph that stays legible on the 256x256 device screen.
	draw_line(blip + Vector2(-4.0, -5.5), blip + Vector2(-4.0, 5.5), col, 2.0)
	draw_line(blip + Vector2(4.0, -5.5), blip + Vector2(4.0, 5.5), col, 2.0)
	draw_line(blip + Vector2(-4.0, 0.0), blip + Vector2(4.0, 0.0), col, 2.0)


func _draw_black_box_marker(center: Vector2, offset: Vector2, ping: float) -> void:
	var col := COL_BLACK_BOX
	var blip := center + offset
	draw_circle(blip, 9.5 + 3.0 * ping, Color(col.r, col.g, col.b, 0.28 * ping))
	draw_circle(blip, 8.5, Color(0.12, 0.045, 0.01, 0.96))
	draw_arc(blip, 8.5, 0.0, TAU, 20, col, 1.6)
	# Crisp "BX" mini-glyph for Black Box signal on the 256x256 CRT
	draw_rect(Rect2(blip + Vector2(-4.5, -4.0), Vector2(9.0, 8.0)), col, false, 1.4)
	draw_line(blip + Vector2(-2.5, 0.0), blip + Vector2(2.5, 0.0), col, 1.4)


func _draw_loot_box_marker(center: Vector2, offset: Vector2, is_supply_drop: bool, ping: float) -> void:
	var blip := center + offset
	var fill := COL_LOOT_BOX
	if is_supply_drop:
		draw_rect(Rect2(blip - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), Color(fill.r, fill.g, fill.b, 0.36 * ping), true)
	draw_rect(Rect2(blip - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), Color(0.06, 0.05, 0.015, 0.96), true)
	draw_rect(Rect2(blip - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), fill, true)
	draw_line(blip + Vector2(-3.5, 0.0), blip + Vector2(3.5, 0.0), Color(0.08, 0.06, 0.01, 0.88), 1.2)


func _draw_fallen_crew_marker(center: Vector2, offset: Vector2, is_empty: bool) -> void:
	var blip := center + offset
	var alpha := 0.45 if is_empty else 0.96
	var col := Color(COL_FALLEN_CREW.r, COL_FALLEN_CREW.g, COL_FALLEN_CREW.b, alpha)
	draw_circle(blip, 5.5, Color(0.10, 0.03, 0.06, alpha))
	draw_circle(blip, 4.2, col)
	draw_line(blip + Vector2(-2.2, -2.2), blip + Vector2(2.2, 2.2), Color(0.08, 0.02, 0.04, 0.92), 1.3)
	draw_line(blip + Vector2(2.2, -2.2), blip + Vector2(-2.2, 2.2), Color(0.08, 0.02, 0.04, 0.92), 1.3)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var center := Vector2(w * 0.5, h * 0.52)
	var radius := minf(w, h) * 0.41
	var font := ThemeDB.fallback_font

	if not radar_on or battery <= 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.012), true)
		for sy in range(0, int(h), 4):
			draw_line(Vector2(0.0, float(sy)), Vector2(w, float(sy)), Color(0.0, 0.0, 0.0, 0.45), 1.0)
		var msg := "DEPLETED" if battery <= 0.0 else "RADAR OFF"
		var msg_col := Color(0.95, 0.28, 0.22) if battery <= 0.0 else Color(0.28, 0.46, 0.34)
		draw_string(font, Vector2(0.0, h * 0.52 + 5.0), msg, HORIZONTAL_ALIGNMENT_CENTER, w, 18, msg_col)
		return

	# Phosphor CRT backdrop + scanlines
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.055, 0.032), true)
	for sy in range(0, int(h), 4):
		draw_line(Vector2(0.0, float(sy)), Vector2(w, float(sy)), Color(0.0, 0.02, 0.01, 0.35), 1.0)

	# Concentric range rings & cross axes
	var grid_col := Color(0.14, 0.52, 0.30, 0.45)
	draw_circle(center, radius, Color(0.02, 0.08, 0.045, 0.9))
	draw_arc(center, radius, 0.0, TAU, 40, Color(0.22, 0.85, 0.48, 0.75), 2.0)
	draw_arc(center, radius * 0.66, 0.0, TAU, 32, grid_col, 1.2)
	draw_arc(center, radius * 0.33, 0.0, TAU, 24, grid_col, 1.2)
	draw_line(center + Vector2(-radius, 0.0), center + Vector2(radius, 0.0), grid_col, 1.0)
	draw_line(center + Vector2(0.0, -radius), center + Vector2(0.0, radius), grid_col, 1.0)

	# Rotating sweep beam & trailing glow wedge
	var sweep_dir := Vector2(sin(_sweep_angle), -cos(_sweep_angle))
	for step_i in range(6):
		var trail_ang := _sweep_angle - float(step_i) * 0.09
		var a := 0.24 - float(step_i) * 0.038
		var p_edge := center + Vector2(sin(trail_ang), -cos(trail_ang)) * radius
		draw_line(center, p_edge, Color(0.22, 0.96, 0.52, a), 3.0)
	draw_line(center, center + sweep_dir * radius, Color(0.45, 1.0, 0.68, 0.92), 2.2)

	if not is_instance_valid(tracked_owner) or not tracked_owner.is_inside_tree():
		draw_string(font, Vector2(0.0, h * 0.52 + 4.0), "STANDBY", HORIZONTAL_ALIGNMENT_CENTER, w, 16, Color(0.32, 0.92, 0.58))
		return

	var fwd3 := -tracked_owner.global_basis.z
	var fwd2 := Vector2(fwd3.x, fwd3.z).normalized()
	if fwd2.length_squared() < 0.01:
		fwd2 = Vector2(0.0, -1.0)
	var right2 := Vector2(-fwd2.y, fwd2.x)

	var detected := get_detected_targets()
	var origin := tracked_owner.global_position
	var ping := 0.65 + 0.35 * sin(_pulse_time)

	for pos in detected["astronauts"]:
		var d3: Vector3 = pos - origin
		var d2 := Vector2(d3.x, d3.z)
		var local_pt := Vector2(d2.dot(right2), -d2.dot(fwd2))
		var blip := center + (local_pt / MAX_RANGE) * radius
		draw_circle(blip, 6.0, COL_CREW)
		draw_arc(blip, 9.0, 0.0, TAU, 16, Color(COL_CREW.r, COL_CREW.g, COL_CREW.b, 0.45 * ping), 1.5)

	for fc_entry in detected["fallen_crew"]:
		var fc_pos: Vector3 = fc_entry["pos"]
		var fc_empty := bool(fc_entry.get("empty", false))
		var fc_offset := _project_offset(fc_pos, origin, right2, fwd2, radius, 6.0)
		_draw_fallen_crew_marker(center, fc_offset, fc_empty)

	for pos in detected["monsters"]:
		var d3: Vector3 = pos - origin
		var d2 := Vector2(d3.x, d3.z)
		var local_pt := Vector2(d2.dot(right2), -d2.dot(fwd2))
		var blip := center + (local_pt / MAX_RANGE) * radius
		var sz := 7.0 + 2.0 * ping
		var diamond := PackedVector2Array([
			blip + Vector2(0.0, -sz),
			blip + Vector2(sz, 0.0),
			blip + Vector2(0.0, sz),
			blip + Vector2(-sz, 0.0),
		])
		draw_colored_polygon(diamond, COL_MONSTER)
		draw_arc(blip, sz + 3.0, 0.0, TAU, 16, Color(COL_MONSTER.r, COL_MONSTER.g, COL_MONSTER.b, 0.5 * ping), 1.6)

	for bts_pos in detected["bts_relays"]:
		var blip := center + _project_offset(bts_pos, origin, right2, fwd2, radius, 6.0)
		draw_circle(blip, 5.2, Color(0.10, 0.04, 0.14, 1.0))
		draw_circle(blip, 3.8, COL_BTS_RELAY)

	for rv_pos in detected["rovers"]:
		var blip := center + _project_offset(rv_pos, origin, right2, fwd2, radius, 6.0)
		draw_circle(blip, 5.0, Color(0.06, 0.12, 0.04, 1.0))
		draw_circle(blip, 3.6, COL_ROVER)

	for lb_entry in detected["loot_boxes"]:
		var lb_pos: Vector3 = lb_entry["pos"]
		var is_drop := bool(lb_entry.get("is_supply_drop", false))
		var lb_offset := _project_offset(lb_pos, origin, right2, fwd2, radius, 6.0)
		_draw_loot_box_marker(center, lb_offset, is_drop, ping)

	# Lookout Towers & Research Outposts match MinimapHud colors.
	for op_entry in detected["outposts"]:
		var op_pos: Vector3 = op_entry["pos"]
		var is_tower := bool(op_entry.get("is_lookout", false))
		var blip := center + _project_offset(op_pos, origin, right2, fwd2, radius, 6.0)
		draw_circle(blip, 5.2, Color(0.10, 0.07, 0.025, 1.0))
		draw_circle(blip, 3.8, COL_LOOKOUT if is_tower else COL_OUTPOST)

	var tri := PackedVector2Array([
		center + Vector2(0.0, -7.0),
		center + Vector2(5.0, 5.0),
		center + Vector2(-5.0, 5.0),
	])
	draw_colored_polygon(tri, COL_PLAYER)

	if detected["home"] != null:
		var home_offset := _project_offset(detected["home"], origin, right2, fwd2, radius, 12.0)
		_draw_home_marker(center, home_offset)

	var best_bb_rem := 0.0
	for bb_entry in detected["black_boxes"]:
		var bb_pos: Vector3 = bb_entry["pos"]
		var rem: float = float(bb_entry["remaining"])
		best_bb_rem = maxf(best_bb_rem, rem)
		var bb_offset := _project_offset(bb_pos, origin, right2, fwd2, radius, 10.0)
		_draw_black_box_marker(center, bb_offset, ping)

	var total_sig: int = detected["astronauts"].size() + detected["fallen_crew"].size() + detected["monsters"].size() + detected["outposts"].size() + detected["bts_relays"].size() + detected["rovers"].size() + detected["loot_boxes"].size() + detected["black_boxes"].size()
	draw_string(font, Vector2(8.0, 18.0), "RNG %dm" % int(MAX_RANGE), HORIZONTAL_ALIGNMENT_LEFT, w - 16.0, 13, Color(0.35, 0.92, 0.58))
	var sig_str := "SIG:%02d" % total_sig if total_sig > 0 else "NO SIG"
	var sig_col := COL_MONSTER if detected["monsters"].size() > 0 else Color(0.35, 0.92, 0.58)
	draw_string(font, Vector2(8.0, 18.0), sig_str, HORIZONTAL_ALIGNMENT_RIGHT, w - 16.0, 13, sig_col)
	if best_bb_rem > 0.0:
		var mins := int(best_bb_rem) / 60
		var secs := int(ceili(best_bb_rem)) % 60
		draw_string(font, Vector2(8.0, h - 10.0), "BLK BOX %d:%02d" % [mins, secs], HORIZONTAL_ALIGNMENT_CENTER, w - 16.0, 13, COL_BLACK_BOX)
