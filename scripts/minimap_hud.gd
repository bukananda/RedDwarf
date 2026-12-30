extends Control

## Top-right tactical minimap with fog-of-war discovery.
## Only areas (and landmarks within them) that the player has passed near become visible.

const WORLD_EXTENT: float = 1250.0
const SAFE_PERIMETER_RADIUS: float = 1000.0
const FATAL_PERIMETER_RADIUS: float = 1060.0
const MAP_RES: int = 240
const VIEW_RADIUS_M: float = 140.0
const REVEAL_RADIUS_M: float = 46.0

const COMPACT_OFFSET_LEFT: float = -232.0
const COMPACT_OFFSET_TOP: float = 16.0
const COMPACT_OFFSET_RIGHT: float = -16.0
const COMPACT_OFFSET_BOTTOM: float = 254.0
const MAP_MIN_ZOOM: float = 1.0
const MAP_MAX_ZOOM: float = 7.0

signal expand_requested
signal close_requested

var is_expanded: bool = false
var _cursor_unlocked: bool = false
var _map_zoom: float = 1.0
var _map_pan: Vector2 = Vector2.ZERO
var _is_panning_map: bool = false
var _baked_seed: int = -1
var _terrain_img: Image = null
var _terrain_tex: ImageTexture = null
var _fog_img: Image = null
var _fog_tex: ImageTexture = null
var _explored: PackedByteArray = PackedByteArray()
var _explored_cells: int = 0
var _last_reveal_pos: Vector2 = Vector2(1e9, 1e9)

var _player_pos2: Vector2 = Vector2(0.0, 17.0)
var _player_yaw: float = 0.0
var _biome_label: String = "Plains"
var _world_sector: Node = null
var _world_items_root: Node = null
var _rovers: Array[Node3D] = []


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_layout_rect()


func set_cursor_unlocked(unlocked: bool) -> void:
	var want_stop: bool = is_expanded or unlocked
	var want_filter := Control.MOUSE_FILTER_STOP if want_stop else Control.MOUSE_FILTER_IGNORE
	if _cursor_unlocked == unlocked and mouse_filter == want_filter:
		return
	_cursor_unlocked = unlocked
	mouse_filter = want_filter
	queue_redraw()


func set_expanded(expanded: bool) -> void:
	if is_expanded == expanded:
		return
	is_expanded = expanded
	_is_panning_map = false
	if not expanded:
		_map_zoom = 1.0
		_map_pan = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_STOP if (expanded or _cursor_unlocked) else Control.MOUSE_FILTER_IGNORE
	_apply_layout_rect()
	queue_redraw()


func toggle_expanded() -> void:
	set_expanded(not is_expanded)


func _apply_layout_rect() -> void:
	if is_expanded:
		var vp: Vector2 = get_viewport_rect().size
		if vp.x < 100.0 or vp.y < 100.0:
			vp = Vector2(1280.0, 720.0)
		var box_h: float = clampf(vp.y - 84.0, 380.0, 620.0)
		var map_s: float = box_h - 46.0
		var box_w: float = clampf(map_s + 210.0, 540.0, vp.x - 64.0)
		anchor_left = 0.0
		anchor_top = 0.0
		anchor_right = 0.0
		anchor_bottom = 0.0
		position = (vp - Vector2(box_w, box_h)) * 0.5
		size = Vector2(box_w, box_h)
	else:
		anchor_left = 1.0
		anchor_top = 0.0
		anchor_right = 1.0
		anchor_bottom = 0.0
		offset_left = COMPACT_OFFSET_LEFT
		offset_top = COMPACT_OFFSET_TOP
		offset_right = COMPACT_OFFSET_RIGHT
		offset_bottom = COMPACT_OFFSET_BOTTOM


func reset_for_world(world_sector: Node, items_root: Node) -> void:
	_world_sector = world_sector
	_world_items_root = items_root
	if world_sector == null:
		return
	var s_val: int = int(world_sector.get("world_seed"))
	if s_val == _baked_seed and _terrain_tex != null and _fog_tex != null:
		return
	_baked_seed = s_val
	_bake_terrain_and_fog(world_sector)


func clear_map() -> void:
	_baked_seed = -1
	_explored_cells = 0
	_last_reveal_pos = Vector2(1e9, 1e9)
	set_expanded(false)


func _bake_terrain_and_fog(ws: Node) -> void:
	_terrain_img = Image.create(MAP_RES, MAP_RES, false, Image.FORMAT_RGBA8)
	_fog_img = Image.create(MAP_RES, MAP_RES, false, Image.FORMAT_RGBA8)
	_fog_img.fill(Color(0.024, 0.032, 0.048, 0.985))
	_explored.resize(MAP_RES * MAP_RES)
	_explored.fill(0)
	_explored_cells = 0
	_last_reveal_pos = Vector2(1e9, 1e9)

	var span: float = WORLD_EXTENT * 2.0
	var step_m: float = span / float(MAP_RES)
	for py: int in range(MAP_RES):
		var wz: float = -WORLD_EXTENT + (float(py) + 0.5) * step_m
		for px: int in range(MAP_RES):
			var wx: float = -WORLD_EXTENT + (float(px) + 0.5) * step_m
			var h: float = float(ws.call("sample_height", wx, wz))
			var col: Color
			if bool(ws.call("is_point_in_pond", wx, wz, 0.0)):
				col = Color(0.12, 0.58, 0.68, 1.0)
			elif bool(ws.call("is_point_in_quicksand", wx, wz, 0.0)):
				col = Color(0.24, 0.16, 0.13, 1.0)
			else:
				var biome: int = int(ws.call("get_biome_at", wx, wz))
				var hx: float = float(ws.call("sample_height", wx + step_m * 0.7, wz))
				var shade: float = clampf(0.88 - (hx - h) * 0.08 + clampf(h * 0.015, -0.14, 0.22), 0.58, 1.24)
				if biome == 3: # OASIS
					col = Color(0.24, 0.54, 0.34, 1.0)
				elif biome == 2: # FOREST
					col = Color(0.20, 0.36, 0.24, 1.0)
				elif biome == 1: # SAVANNA
					col = Color(0.50, 0.33, 0.20, 1.0)
				else: # PLAINS
					col = Color(0.42, 0.25, 0.19, 1.0)
				col = Color(clampf(col.r * shade, 0.0, 1.0), clampf(col.g * shade, 0.0, 1.0), clampf(col.b * shade, 0.0, 1.0), 1.0)
			var p_dist := Vector2(wx, wz - 17.0).length()
			if p_dist > SAFE_PERIMETER_RADIUS:
				var w_t := clampf((p_dist - SAFE_PERIMETER_RADIUS) / (FATAL_PERIMETER_RADIUS - SAFE_PERIMETER_RADIUS), 0.0, 1.0)
				col = col.lerp(Color(0.46, 0.42, 0.14, 1.0), 0.42 * w_t)
				if p_dist > FATAL_PERIMETER_RADIUS:
					col = col.lerp(Color(0.28, 0.12, 0.08, 1.0), 0.58)
			_terrain_img.set_pixel(px, py, col)

	_terrain_tex = ImageTexture.create_from_image(_terrain_img)
	_fog_tex = ImageTexture.create_from_image(_fog_img)


func update_player_state(world_sector: Node, items_root: Node, player_node: Node3D, allow_reveal: bool) -> void:
	if world_sector == null or player_node == null:
		return
	reset_for_world(world_sector, items_root)
	var p3: Vector3 = player_node.global_position
	_player_pos2 = Vector2(p3.x, p3.z)
	var fwd: Vector3 = -player_node.global_basis.z
	_player_yaw = atan2(fwd.x, -fwd.z)
	var b_id: int = int(world_sector.call("get_biome_at", p3.x, p3.z))
	_biome_label = str(world_sector.call("get_biome_name", b_id))

	if allow_reveal and _player_pos2.distance_to(_last_reveal_pos) >= 3.5:
		_last_reveal_pos = _player_pos2
		reveal_at(_player_pos2, REVEAL_RADIUS_M)

	_rovers.clear()
	if is_inside_tree():
		for rv in get_tree().get_nodes_in_group("rovers"):
			if rv is Node3D and is_instance_valid(rv):
				_rovers.append(rv as Node3D)
	if visible:
		queue_redraw()


func reveal_at(world_pos: Vector2, radius_m: float = REVEAL_RADIUS_M) -> void:
	if _fog_img == null or _fog_tex == null:
		return
	var span: float = WORLD_EXTENT * 2.0
	var tex_per_m: float = float(MAP_RES) / span
	var cx: float = (world_pos.x + WORLD_EXTENT) * tex_per_m
	var cy: float = (world_pos.y + WORLD_EXTENT) * tex_per_m
	var r_px: float = radius_m * tex_per_m
	var x0: int = clampi(int(floor(cx - r_px - 1.0)), 0, MAP_RES - 1)
	var x1: int = clampi(int(ceil(cx + r_px + 1.0)), 0, MAP_RES - 1)
	var y0: int = clampi(int(floor(cy - r_px - 1.0)), 0, MAP_RES - 1)
	var y1: int = clampi(int(ceil(cy + r_px + 1.0)), 0, MAP_RES - 1)
	var dirty: bool = false
	for py: int in range(y0, y1 + 1):
		for px: int in range(x0, x1 + 1):
			var d: float = Vector2(float(px) + 0.5 - cx, float(py) + 0.5 - cy).length()
			if d > r_px:
				continue
			var idx: int = py * MAP_RES + px
			var edge_alpha: float = clampf((d - r_px * 0.68) / maxf(0.1, r_px * 0.32), 0.0, 1.0)
			var cur_col: Color = _fog_img.get_pixel(px, py)
			if edge_alpha < cur_col.a - 0.01:
				_fog_img.set_pixel(px, py, Color(cur_col.r, cur_col.g, cur_col.b, edge_alpha))
				dirty = true
			if _explored[idx] == 0 and d <= r_px * 0.85:
				_explored[idx] = 1
				_explored_cells += 1
	if dirty:
		_fog_tex.update(_fog_img)


func is_world_pos_explored(wx: float, wz: float) -> bool:
	if _explored.size() != MAP_RES * MAP_RES:
		return false
	var span: float = WORLD_EXTENT * 2.0
	var px: int = clampi(int(((wx + WORLD_EXTENT) / span) * float(MAP_RES)), 0, MAP_RES - 1)
	var py: int = clampi(int(((wz + WORLD_EXTENT) / span) * float(MAP_RES)), 0, MAP_RES - 1)
	return _explored[py * MAP_RES + px] == 1


func get_explored_fraction() -> float:
	if _explored.is_empty():
		return 0.0
	return float(_explored_cells) / float(_explored.size())


func _map_center_world() -> Vector2:
	return _map_pan if is_expanded else _player_pos2


func _map_half_span_m() -> float:
	return (WORLD_EXTENT / _map_zoom) if is_expanded else VIEW_RADIUS_M


func _expanded_map_rect() -> Rect2:
	var map_s: float = minf(size.x - 208.0, size.y - 48.0)
	return Rect2(14.0, 36.0, map_s, map_s)


func _zoom_button_rects() -> Array[Rect2]:
	var map_rect: Rect2 = _expanded_map_rect()
	var lx: float = map_rect.end.x + 16.0
	var lw: float = maxf(80.0, size.x - lx - 14.0)
	var by: float = map_rect.position.y + 286.0
	var bw: float = clampf((lw - 10.0) / 3.0, 26.0, 52.0)
	var bh: float = 22.0
	return [
		Rect2(lx, by, bw, bh),
		Rect2(lx + bw + 5.0, by, bw, bh),
		Rect2(lx + (bw + 5.0) * 2.0, by, bw, bh),
	]


func _clamp_map_pan() -> void:
	var half_span: float = _map_half_span_m()
	var max_off: float = maxf(0.0, WORLD_EXTENT - half_span)
	_map_pan.x = clampf(_map_pan.x, -max_off, max_off)
	_map_pan.y = clampf(_map_pan.y, -max_off, max_off)


func _map_screen_to_world(local_pt: Vector2, map_rect: Rect2) -> Vector2:
	var half_span: float = _map_half_span_m()
	var rel: Vector2 = (local_pt - (map_rect.position + map_rect.size * 0.5)) / maxf(1.0, map_rect.size.x)
	return _map_pan + rel * (half_span * 2.0)


func zoom_map_by(factor: float, anchor_local: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if not is_expanded:
		return
	var map_rect: Rect2 = _expanded_map_rect()
	var anchor_valid: bool = anchor_local.x >= 0.0 and map_rect.has_point(anchor_local)
	var world_before: Vector2 = _map_screen_to_world(anchor_local, map_rect) if anchor_valid else _map_pan
	_map_zoom = clampf(_map_zoom * factor, MAP_MIN_ZOOM, MAP_MAX_ZOOM)
	if anchor_valid:
		var half_span: float = _map_half_span_m()
		var rel: Vector2 = (anchor_local - (map_rect.position + map_rect.size * 0.5)) / maxf(1.0, map_rect.size.x)
		_map_pan = world_before - rel * (half_span * 2.0)
	_clamp_map_pan()
	queue_redraw()


func reset_map_view() -> void:
	_map_zoom = 1.0
	_map_pan = Vector2.ZERO
	_is_panning_map = false
	queue_redraw()


func _close_button_rect() -> Rect2:
	return Rect2(size.x - 68.0, 6.0, 56.0, 18.0)


func _gui_input(event: InputEvent) -> void:
	if not is_expanded:
		if _cursor_unlocked and visible and event is InputEventMouseButton:
			var mb_open := event as InputEventMouseButton
			if mb_open.pressed and mb_open.button_index == MOUSE_BUTTON_LEFT:
				expand_requested.emit()
				accept_event()
		return
	var map_rect: Rect2 = _expanded_map_rect()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom_map_by(1.22, mb.position)
				accept_event()
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom_map_by(1.0 / 1.22, mb.position)
				accept_event()
				return
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				reset_map_view()
				accept_event()
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if _close_button_rect().has_point(mb.position):
					close_requested.emit()
					accept_event()
					return
				var btns := _zoom_button_rects()
				if btns[0].has_point(mb.position):
					zoom_map_by(1.0 / 1.28)
					accept_event()
					return
				elif btns[1].has_point(mb.position):
					reset_map_view()
					accept_event()
					return
				elif btns[2].has_point(mb.position):
					zoom_map_by(1.28)
					accept_event()
					return
				elif map_rect.has_point(mb.position):
					if mb.double_click:
						reset_map_view()
					else:
						_is_panning_map = true
					accept_event()
					return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_is_panning_map = false
			accept_event()
	elif event is InputEventMouseMotion and _is_panning_map:
		var mm := event as InputEventMouseMotion
		var span_m: float = _map_half_span_m() * 2.0
		_map_pan -= mm.relative * (span_m / maxf(1.0, map_rect.size.x))
		_clamp_map_pan()
		queue_redraw()
		accept_event()


func _world_to_map(wx: float, wz: float, map_rect: Rect2) -> Vector2:
	var center := _map_center_world()
	var half_span := _map_half_span_m()
	var rel := Vector2(wx - center.x, wz - center.y) / (half_span * 2.0)
	return map_rect.position + map_rect.size * 0.5 + rel * map_rect.size


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 150.0 or h < 170.0:
		return
	var font: Font = ThemeDB.fallback_font
	var frame_col := Color(0.32, 0.78, 0.90, 0.86)
	HudItemIcons.draw_chamfered_frame(self, Vector2.ZERO, size, 11.0 if is_expanded else 9.0, frame_col, Color(0.03, 0.04, 0.06, 0.94 if is_expanded else 0.90), true)

	var exp_pct: float = get_explored_fraction() * 100.0
	var map_rect: Rect2
	if is_expanded:
		draw_string(font, Vector2(16.0, 22.0), "TACTICAL SECTOR MAP // %s" % _biome_label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w - 280.0, 13, Color(0.50, 0.92, 1.0))
		draw_string(font, Vector2(16.0, 22.0), "EXPLORED %.1f%%" % exp_pct, HORIZONTAL_ALIGNMENT_RIGHT, w - 96.0, 12, Color(0.95, 0.78, 0.36))
		var close_rect := _close_button_rect()
		draw_rect(close_rect, Color(0.24, 0.08, 0.08, 0.92), true)
		draw_rect(close_rect, Color(0.96, 0.42, 0.34, 0.85), false, 1.0)
		draw_string(font, Vector2(close_rect.position.x, close_rect.position.y + 13.0), "[X] Close", HORIZONTAL_ALIGNMENT_CENTER, close_rect.size.x, 10, Color(1.0, 0.86, 0.84))
		draw_line(Vector2(12.0, 28.0), Vector2(w - 12.0, 28.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.32), 1.0)
		map_rect = _expanded_map_rect()
	else:
		draw_string(font, Vector2(12.0, 19.0), "MINIMAP // %s" % _biome_label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w - 76.0, 11, Color(0.50, 0.92, 1.0))
		draw_string(font, Vector2(12.0, 19.0), "%.0f%%" % exp_pct, HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0, 11, Color(0.95, 0.78, 0.36))
		draw_line(Vector2(10.0, 24.0), Vector2(w - 10.0, 24.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.28), 1.0)
		var pad_x: float = 10.0
		var top_y: float = 30.0
		var map_s: float = minf(w - pad_x * 2.0, h - top_y - 10.0)
		map_rect = Rect2((w - map_s) * 0.5, top_y, map_s, map_s)
	draw_rect(map_rect, Color(0.02, 0.028, 0.042, 0.98), true)

	if _terrain_tex != null and _fog_tex != null:
		var span: float = WORLD_EXTENT * 2.0
		var tex_per_m: float = float(MAP_RES) / span
		var half_tex: float = _map_half_span_m() * tex_per_m
		var center_w: Vector2 = _map_center_world()
		var cx: float = (center_w.x + WORLD_EXTENT) * tex_per_m
		var cy: float = (center_w.y + WORLD_EXTENT) * tex_per_m
		var ideal_src := Rect2(cx - half_tex, cy - half_tex, half_tex * 2.0, half_tex * 2.0)
		var tex_bounds := Rect2(0.0, 0.0, float(MAP_RES), float(MAP_RES))
		var clipped_src: Rect2 = ideal_src.intersection(tex_bounds)
		if clipped_src.size.x > 0.5 and clipped_src.size.y > 0.5:
			var u0: float = (clipped_src.position.x - ideal_src.position.x) / ideal_src.size.x
			var v0: float = (clipped_src.position.y - ideal_src.position.y) / ideal_src.size.y
			var uw: float = clipped_src.size.x / ideal_src.size.x
			var vh: float = clipped_src.size.y / ideal_src.size.y
			var dst := Rect2(
				map_rect.position.x + u0 * map_rect.size.x,
				map_rect.position.y + v0 * map_rect.size.y,
				uw * map_rect.size.x,
				vh * map_rect.size.y
			)
			draw_texture_rect_region(_terrain_tex, dst, clipped_src)
			draw_texture_rect_region(_fog_tex, dst, clipped_src)

	# Subtle tactical grid on map
	var c_pt := map_rect.position + map_rect.size * 0.5
	draw_line(Vector2(c_pt.x, map_rect.position.y), Vector2(c_pt.x, map_rect.end.y), Color(0.55, 0.85, 0.95, 0.14), 1.0)
	draw_line(Vector2(map_rect.position.x, c_pt.y), Vector2(map_rect.end.x, c_pt.y), Color(0.55, 0.85, 0.95, 0.14), 1.0)
	if is_expanded:
		for q: float in [0.25, 0.75]:
			var gx: float = map_rect.position.x + map_rect.size.x * q
			var gy: float = map_rect.position.y + map_rect.size.y * q
			draw_line(Vector2(gx, map_rect.position.y), Vector2(gx, map_rect.end.y), Color(0.55, 0.85, 0.95, 0.07), 1.0)
			draw_line(Vector2(map_rect.position.x, gy), Vector2(map_rect.end.x, gy), Color(0.55, 0.85, 0.95, 0.07), 1.0)

	# Dropship SAR home beacon (marked if inside window or explored)
	if _world_sector != null:
		var ship_node := _world_sector.get_node_or_null("DropshipSAR") as Node3D
		if ship_node != null:
			var sp := _world_to_map(ship_node.global_position.x, ship_node.global_position.z, map_rect)
			if map_rect.grow(-4.0).has_point(sp):
				var dia := PackedVector2Array([sp + Vector2(0, -5), sp + Vector2(5, 0), sp + Vector2(0, 5), sp + Vector2(-5, 0)])
				draw_colored_polygon(dia, Color(0.26, 0.94, 1.0))

		# Revealed Outposts
		var outposts_raw: Variant = _world_sector.get("outposts")
		if outposts_raw is Array:
			for op_var in (outposts_raw as Array):
				if not (op_var is Dictionary):
					continue
				var op := op_var as Dictionary
				var op_p: Vector2 = op.get("pos", Vector2.ZERO)
				if not is_world_pos_explored(op_p.x, op_p.y):
					continue
				var mp := _world_to_map(op_p.x, op_p.y, map_rect)
				if map_rect.grow(-4.0).has_point(mp):
					var is_tower := bool(op.get("is_lookout", false))
					draw_rect(Rect2(mp - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(1.0, 0.72, 0.24) if is_tower else Color(0.95, 0.48, 0.18), true)

		# Revealed BTS Relays
		var bts_raw: Variant = _world_sector.get("bts_sites")
		if bts_raw is Array:
			for b_var in (bts_raw as Array):
				if not (b_var is Dictionary):
					continue
				var bp: Vector2 = (b_var as Dictionary).get("pos", Vector2.ZERO)
				if not is_world_pos_explored(bp.x, bp.y):
					continue
				var mp := _world_to_map(bp.x, bp.y, map_rect)
				if map_rect.grow(-4.0).has_point(mp):
					draw_circle(mp, 3.5, Color(0.74, 0.42, 1.0))

	var tree_ref := get_tree()
	# Revealed Loot Boxes (world caches & orbital supply drops that still hold loot)
	if tree_ref != null:
		for crate_node in tree_ref.get_nodes_in_group("loot_drop_crates"):
			if not (crate_node is Node3D) or not is_instance_valid(crate_node):
				continue
			var c_json := str(crate_node.get("loot_json"))
			if c_json.is_empty() or c_json == "[]":
				continue
			var lp: Vector3 = (crate_node as Node3D).global_position
			var is_cache := bool(crate_node.get("is_world_cache"))
			if is_world_pos_explored(lp.x, lp.z) or not is_cache:
				var mp := _world_to_map(lp.x, lp.z, map_rect)
				if map_rect.grow(-4.0).has_point(mp):
					draw_rect(Rect2(mp - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), Color(1.0, 0.88, 0.26), true)

	# Revealed Fallen Crew (same rose-pink hue as Radar)
	if tree_ref != null:
		for surv in tree_ref.get_nodes_in_group("lootable_survivors"):
			if not (surv is Node3D) or not is_instance_valid(surv):
				continue
			var sp3: Vector3 = (surv as Node3D).global_position
			if is_world_pos_explored(sp3.x, sp3.z):
				var mp := _world_to_map(sp3.x, sp3.z, map_rect)
				if map_rect.grow(-4.0).has_point(mp):
					var searched := bool(surv.get("has_been_searched"))
					var items_var: Variant = surv.get("loot_items")
					var is_empty := searched and (items_var is Array) and (items_var as Array).is_empty()
					var s_col := Color(0.96, 0.46, 0.66, 0.45 if is_empty else 0.96)
					draw_circle(mp, 3.6, s_col)
					draw_line(mp + Vector2(-1.8, -1.8), mp + Vector2(1.8, 1.8), Color(0.08, 0.02, 0.04, 0.9), 1.1)
					draw_line(mp + Vector2(1.8, -1.8), mp + Vector2(-1.8, 1.8), Color(0.08, 0.02, 0.04, 0.9), 1.1)

	# Other live crewmates (matches Radar green)
	if tree_ref != null:
		var local_id_str := str(multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1)
		for pl in tree_ref.get_nodes_in_group("players"):
			if not (pl is Node3D) or not is_instance_valid(pl) or str(pl.name) == local_id_str:
				continue
			var pp3: Vector3 = (pl as Node3D).global_position
			if is_world_pos_explored(pp3.x, pp3.z) or Vector2(pp3.x, pp3.z).distance_to(_player_pos2) <= 160.0:
				var mp := _world_to_map(pp3.x, pp3.z, map_rect)
				if map_rect.grow(-4.0).has_point(mp):
					draw_circle(mp, 3.6, Color(0.22, 1.0, 0.58))

	# Revealed Rovers (matches Radar lime-green)
	for rv in _rovers:
		var rp := rv.global_position
		if is_world_pos_explored(rp.x, rp.z) or Vector2(rp.x, rp.z).distance_to(_player_pos2) <= 75.0:
			var mp := _world_to_map(rp.x, rp.z, map_rect)
			if map_rect.grow(-4.0).has_point(mp):
				draw_circle(mp, 3.5, Color(0.58, 0.96, 0.28))

	# Active BTS Black Box triangulation pings (visible on map to ALL players, bypassing fog-of-war)
	if tree_ref != null:
		var pulse_t := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.0065)
		for panel in tree_ref.get_nodes_in_group("bts_wiring_panels"):
			if not is_instance_valid(panel) or not panel.has_method("get_black_box_ping_info"):
				continue
			var pinfo: Dictionary = panel.call("get_black_box_ping_info")
			if not bool(pinfo.get("active", false)):
				continue
			var tpos: Vector3 = pinfo.get("target", Vector3.ZERO)
			var rem_s: float = float(pinfo.get("remaining", 0.0))
			var mp_bb := _world_to_map(tpos.x, tpos.z, map_rect)
			var clamped_bb := Vector2(
				clampf(mp_bb.x, map_rect.position.x + 12.0, map_rect.end.x - 12.0),
				clampf(mp_bb.y, map_rect.position.y + 12.0, map_rect.end.y - 12.0),
			)
			var bb_col := Color(1.0, 0.54, 0.14, 0.96)
			draw_circle(clamped_bb, 8.0 + 4.0 * pulse_t, Color(1.0, 0.54, 0.14, 0.28 * pulse_t))
			draw_arc(clamped_bb, 7.5 + 2.5 * pulse_t, 0.0, TAU, 20, bb_col, 1.4)
			var bb_box := Rect2(clamped_bb - Vector2(4.0, 4.0), Vector2(8.0, 8.0))
			draw_rect(bb_box, Color(0.14, 0.05, 0.01, 0.96), true)
			draw_rect(bb_box, bb_col, false, 1.5)
			var bb_lbl_x := clamped_bb.x - 54.0 if clamped_bb.x > map_rect.end.x - 62.0 else clamped_bb.x + 8.0
			draw_string(font, Vector2(bb_lbl_x, clamped_bb.y + 4.0), "BB %ds" % ceili(rem_s), HORIZONTAL_ALIGNMENT_RIGHT if bb_lbl_x < clamped_bb.x else HORIZONTAL_ALIGNMENT_LEFT, 48.0, 10, bb_col)

	# Rotating player marker + subtle FOV cone clipped cleanly inside map_rect
	var p_pt := c_pt
	if is_expanded:
		p_pt = _world_to_map(_player_pos2.x, _player_pos2.y, map_rect)
		p_pt.x = clampf(p_pt.x, map_rect.position.x + 5.0, map_rect.end.x - 5.0)
		p_pt.y = clampf(p_pt.y, map_rect.position.y + 5.0, map_rect.end.y - 5.0)
	var f_dir := Vector2(sin(_player_yaw), -cos(_player_yaw))
	var r_dir := Vector2(-f_dir.y, f_dir.x)
	var cone_len: float = 24.0 if is_expanded else 20.0
	var cone_pts := _clip_polygon_to_rect(PackedVector2Array([
		p_pt,
		p_pt + (f_dir * 0.86 - r_dir * 0.50) * cone_len,
		p_pt + (f_dir * 0.86 + r_dir * 0.50) * cone_len,
	]), map_rect)
	if cone_pts.size() >= 3:
		draw_colored_polygon(cone_pts, Color(0.45, 0.95, 1.0, 0.18))
	var arrow := PackedVector2Array([
		p_pt + f_dir * 7.0,
		p_pt - f_dir * 4.5 + r_dir * 4.5,
		p_pt - f_dir * 2.0,
		p_pt - f_dir * 4.5 - r_dir * 4.5,
	])
	draw_colored_polygon(arrow, Color(0.98, 0.99, 1.0))

	# Toxic perimeter boundary rings (clipped strictly inside map_rect at any zoom/pan)
	var sector_c := _world_to_map(0.0, 17.0, map_rect)
	var px_per_m := map_rect.size.x / maxf(1.0, _map_half_span_m() * 2.0)
	_draw_clipped_circle(sector_c, SAFE_PERIMETER_RADIUS * px_per_m, map_rect, Color(0.96, 0.68, 0.16, 0.72), 1.4, 160)
	_draw_clipped_circle(sector_c, FATAL_PERIMETER_RADIUS * px_per_m, map_rect, Color(0.96, 0.24, 0.18, 0.80), 1.5, 160)

	# North indicator & crisp border
	if not is_expanded:
		draw_string(font, Vector2(map_rect.position.x + 4.0, map_rect.position.y + 12.0), "N", HORIZONTAL_ALIGNMENT_LEFT, 16.0, 10, Color(0.75, 0.92, 1.0, 0.8))
		if _cursor_unlocked:
			draw_rect(Rect2(map_rect.position.x, map_rect.end.y - 16.0, map_rect.size.x, 16.0), Color(0.02, 0.05, 0.08, 0.80), true)
			draw_string(font, Vector2(map_rect.position.x, map_rect.end.y - 4.0), "CLICK TO OPEN MAP", HORIZONTAL_ALIGNMENT_CENTER, map_rect.size.x, 9, Color(0.50, 0.94, 1.0, 0.95))
	draw_rect(map_rect, Color(0.36, 0.72, 0.84, 0.65), false, 1.2)

	if is_expanded:
		draw_string(font, Vector2(c_pt.x - 6.0, map_rect.position.y + 14.0), "N", HORIZONTAL_ALIGNMENT_LEFT, 16.0, 11, Color(0.75, 0.92, 1.0, 0.85))
		draw_string(font, Vector2(c_pt.x - 5.0, map_rect.end.y - 6.0), "S", HORIZONTAL_ALIGNMENT_LEFT, 16.0, 11, Color(0.75, 0.92, 1.0, 0.65))
		draw_string(font, Vector2(map_rect.position.x + 6.0, c_pt.y + 4.0), "W", HORIZONTAL_ALIGNMENT_LEFT, 16.0, 11, Color(0.75, 0.92, 1.0, 0.65))
		draw_string(font, Vector2(map_rect.end.x - 16.0, c_pt.y + 4.0), "E", HORIZONTAL_ALIGNMENT_LEFT, 16.0, 11, Color(0.75, 0.92, 1.0, 0.65))
		var lx: float = map_rect.end.x + 16.0
		var lw: float = maxf(80.0, w - lx - 14.0)
		var ly: float = map_rect.position.y + 12.0
		draw_string(font, Vector2(lx, ly), "LEGEND", HORIZONTAL_ALIGNMENT_LEFT, lw, 12, Color(0.50, 0.92, 1.0))
		draw_line(Vector2(lx, ly + 5.0), Vector2(lx + lw, ly + 5.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.25), 1.0)
		var legend := [
			["Player", Color(0.98, 0.99, 1.0)],
			["Live Crew", Color(0.22, 1.0, 0.58)],
			["Dropship SAR", Color(0.26, 0.94, 1.0)],
			["Lookout Tower", Color(1.0, 0.72, 0.24)],
			["Outpost", Color(0.95, 0.48, 0.18)],
			["BTS Relay", Color(0.74, 0.42, 1.0)],
			["Loot Box", Color(1.0, 0.88, 0.26)],
			["Rover", Color(0.58, 0.96, 0.28)],
			["Fallen Crew", Color(0.96, 0.46, 0.66)],
			["Black Box Ping", Color(1.0, 0.54, 0.14)],
		]
		var row_y: float = ly + 22.0
		for entry in legend:
			draw_rect(Rect2(lx, row_y - 9.0, 9.0, 9.0), entry[1], true)
			draw_string(font, Vector2(lx + 15.0, row_y), str(entry[0]), HORIZONTAL_ALIGNMENT_LEFT, lw - 15.0, 11, Color(0.86, 0.92, 0.96))
			row_y += 17.0
		row_y += 6.0
		draw_string(font, Vector2(lx, row_y), "TELEMETRY", HORIZONTAL_ALIGNMENT_LEFT, lw, 12, Color(0.50, 0.92, 1.0))
		draw_line(Vector2(lx, row_y + 5.0), Vector2(lx + lw, row_y + 5.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.25), 1.0)
		row_y += 18.0
		draw_string(font, Vector2(lx, row_y), "POS: %.0f, %.0f" % [_player_pos2.x, _player_pos2.y], HORIZONTAL_ALIGNMENT_LEFT, lw, 11, Color(0.86, 0.92, 0.96))
		row_y += 16.0
		draw_string(font, Vector2(lx, row_y), "BIOME: %s" % _biome_label, HORIZONTAL_ALIGNMENT_LEFT, lw, 11, Color(0.86, 0.92, 0.96))
		row_y += 16.0
		draw_string(font, Vector2(lx, row_y), "FOG: %.1f%%" % exp_pct, HORIZONTAL_ALIGNMENT_LEFT, lw, 11, Color(0.95, 0.78, 0.36))
		row_y += 16.0
		draw_string(font, Vector2(lx, row_y), "ZOOM: %.1fx" % _map_zoom, HORIZONTAL_ALIGNMENT_LEFT, lw, 11, Color(0.50, 0.92, 1.0))
		var btns := _zoom_button_rects()
		var btn_labels := ["-", "1x", "+"]
		for bi in range(3):
			var br: Rect2 = btns[bi]
			draw_rect(br, Color(0.08, 0.16, 0.24, 0.95), true)
			draw_rect(br, Color(0.36, 0.78, 0.90, 0.75), false, 1.0)
			draw_string(font, Vector2(br.position.x, br.position.y + 15.0), btn_labels[bi], HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 12, Color(0.88, 0.96, 1.0))
		var info_y: float = btns[0].end.y + 18.0
		draw_string(font, Vector2(lx, info_y), "Scroll / +/- : Zoom", HORIZONTAL_ALIGNMENT_LEFT, lw, 10, Color(0.68, 0.80, 0.88))
		draw_string(font, Vector2(lx, info_y + 15.0), "Drag : Pan | RMB : 1x", HORIZONTAL_ALIGNMENT_LEFT, lw, 10, Color(0.68, 0.80, 0.88))
		draw_string(font, Vector2(lx, info_y + 30.0), "M / ESC : Close", HORIZONTAL_ALIGNMENT_LEFT, lw, 10, Color(0.68, 0.80, 0.88))


func _clip_segment_to_rect(a: Vector2, b: Vector2, rect: Rect2) -> PackedVector2Array:
	var t0: float = 0.0
	var t1: float = 1.0
	var dx: float = b.x - a.x
	var dy: float = b.y - a.y
	var p := [-dx, dx, -dy, dy]
	var q := [a.x - rect.position.x, rect.end.x - a.x, a.y - rect.position.y, rect.end.y - a.y]
	for k in range(4):
		var pk: float = p[k]
		var qk: float = q[k]
		if absf(pk) < 1e-6:
			if qk < 0.0:
				return PackedVector2Array()
		else:
			var r: float = qk / pk
			if pk < 0.0:
				if r > t1:
					return PackedVector2Array()
				if r > t0:
					t0 = r
			else:
				if r < t0:
					return PackedVector2Array()
				if r < t1:
					t1 = r
	return PackedVector2Array([a + Vector2(dx, dy) * t0, a + Vector2(dx, dy) * t1])


func _draw_clipped_circle(center: Vector2, radius: float, clip_rect: Rect2, col: Color, width: float = 1.4, segs: int = 160) -> void:
	if radius <= 0.5 or segs < 8:
		return
	var step := TAU / float(segs)
	var prev := center + Vector2(radius, 0.0)
	for i in range(1, segs + 1):
		var ang := float(i) * step
		var cur := center + Vector2(cos(ang), sin(ang)) * radius
		var clipped := _clip_segment_to_rect(prev, cur, clip_rect)
		if clipped.size() == 2:
			draw_line(clipped[0], clipped[1], col, width, true)
		prev = cur


func _clip_polygon_to_rect(pts: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var poly := pts
	for edge in range(4):
		if poly.is_empty():
			return poly
		var out := PackedVector2Array()
		var prev := poly[poly.size() - 1]
		var prev_in := _is_inside_clip_edge(prev, rect, edge)
		for i in range(poly.size()):
			var cur := poly[i]
			var cur_in := _is_inside_clip_edge(cur, rect, edge)
			if cur_in:
				if not prev_in:
					out.append(_intersect_clip_edge(prev, cur, rect, edge))
				out.append(cur)
			elif prev_in:
				out.append(_intersect_clip_edge(prev, cur, rect, edge))
			prev = cur
			prev_in = cur_in
		poly = out
	return poly


func _is_inside_clip_edge(pt: Vector2, rect: Rect2, edge: int) -> bool:
	match edge:
		0:
			return pt.x >= rect.position.x
		1:
			return pt.x <= rect.end.x
		2:
			return pt.y >= rect.position.y
		_:
			return pt.y <= rect.end.y


func _intersect_clip_edge(a: Vector2, b: Vector2, rect: Rect2, edge: int) -> Vector2:
	var d := b - a
	var t: float = 0.0
	if edge == 0 and absf(d.x) > 1e-6:
		t = (rect.position.x - a.x) / d.x
	elif edge == 1 and absf(d.x) > 1e-6:
		t = (rect.end.x - a.x) / d.x
	elif edge == 2 and absf(d.y) > 1e-6:
		t = (rect.position.y - a.y) / d.y
	elif edge == 3 and absf(d.y) > 1e-6:
		t = (rect.end.y - a.y) / d.y
	return a + d * clampf(t, 0.0, 1.0)
