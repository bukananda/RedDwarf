extends Control
## Cabinet diagnostic screen. Renders the 8x8 branching & trap wiring board
## with random dual-IN or dual-OUT terminals and no top status/title banner.

const Puzzle := preload("res://scripts/bts_wiring_puzzle.gd")
const UI_SIZE := Vector2(580, 618)
const BOARD_ORIGIN := Vector2(82, 68)
const PITCH := 52.0
const BOARD_SIZE := Vector2(PITCH * Puzzle.WIDTH, PITCH * Puzzle.WIDTH)
const CLOSE_RECT := Rect2(408, 560, 146, 40)
const FRAME := Color(0.30, 0.72, 0.81)
const INK := Color(0.79, 0.88, 0.91)
const FAULT_RED := Color(1.0, 0.27, 0.20)
const COLORS := [Color(0.24, 0.81, 0.98), Color(1.0, 0.66, 0.22), Color(0.71, 0.51, 1.0)]
const LETTERS := ["A", "B", "C"]
const DIRS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]

const AUTO_CLOSE_DELAY := 0.35

var _panel: Area3D
var _player: Node
var _hover := -1
var _hover_close := false
var _fit := 1.0
var _origin := Vector2.ZERO
var _auto_close_timer := -1.0


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("bts_wiring_menu")
	resized.connect(queue_redraw)


func open_panel(panel: Area3D, player: Node) -> void:
	if visible or not is_instance_valid(panel) or not panel.can_use(player):
		return
	_panel = panel
	_player = player
	_panel.wiring_changed.connect(queue_redraw)
	_hover = -1
	_hover_close = false
	_auto_close_timer = -1.0
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()


func close_menu() -> void:
	if not visible:
		return
	if is_instance_valid(_panel) and _panel.wiring_changed.is_connected(queue_redraw):
		_panel.wiring_changed.disconnect(queue_redraw)
	_panel = null
	_player = null
	_auto_close_timer = -1.0
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_panel) or not _panel.is_inside_tree() or not _panel.is_within_range_and_alive(_player):
		close_menu()
		return
	if _panel.is_repaired():
		if _auto_close_timer < 0.0:
			_auto_close_timer = AUTO_CLOSE_DELAY
			queue_redraw()
		else:
			_auto_close_timer -= delta
			if _auto_close_timer <= 0.0:
				close_menu()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		close_menu()
		get_viewport().set_input_as_handled()


func _layout() -> void:
	_fit = maxf(0.01, minf((size.x - 24.0) / UI_SIZE.x, (size.y - 24.0) / UI_SIZE.y))
	_origin = (size - UI_SIZE * _fit) * 0.5


func _tile_at(position_in_ui: Vector2) -> int:
	if not Rect2(BOARD_ORIGIN, BOARD_SIZE).has_point(position_in_ui):
		return -1
	var xy := (position_in_ui - BOARD_ORIGIN) / PITCH
	return floori(xy.y) * Puzzle.WIDTH + floori(xy.x)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	_layout()
	if event is InputEventMouseMotion:
		var p: Vector2 = (event.position - _origin) / _fit
		_hover = _tile_at(p)
		_hover_close = CLOSE_RECT.has_point(p)
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var p: Vector2 = (event.position - _origin) / _fit
		if CLOSE_RECT.has_point(p) and event.button_index == MOUSE_BUTTON_LEFT:
			close_menu()
		elif (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT) and is_instance_valid(_panel) and not _panel.is_repaired():
			var cell := _tile_at(p)
			if cell >= 0:
				_panel.request_rotate(cell, 1 if event.button_index == MOUSE_BUTTON_LEFT else -1, _player)
		accept_event()


func _center(cell: int) -> Vector2:
	return BOARD_ORIGIN + (Vector2(Puzzle.cell_xy(cell)) + Vector2(0.5, 0.5)) * PITCH


func _text(at: Vector2, value: String, font_size: int, color: Color = INK, width: float = -1.0, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, at, value, alignment, width, font_size, color)


func _draw_tile(cell: int, repaired: bool) -> void:
	var center := _center(cell)
	var rect := Rect2(center - Vector2.ONE * (PITCH * 0.5 - 1.5), Vector2.ONE * (PITCH - 3.0))
	var hovered := cell == _hover and not repaired
	var tile_color := Color(0.07, 0.12, 0.15) if hovered else Color(0.046, 0.073, 0.088)
	draw_rect(rect, tile_color)
	draw_rect(rect, Color(0.32, 0.62, 0.72) if hovered else Color(0.13, 0.22, 0.25), false, 1.2)
	var rivet_d := PITCH * 0.5 - 5.5
	for offset in [Vector2(-rivet_d, -rivet_d), Vector2(rivet_d, rivet_d)]:
		draw_circle(center + offset, 1.3, Color(0.20, 0.27, 0.30), true, -1.0, true)


func _has_terminal(cells: PackedInt32Array, ports: PackedInt32Array, cell: int, port: int) -> bool:
	for i in range(cells.size()):
		if cells[i] == cell and ports[i] == port:
			return true
	return false


func _port_connected(puzzle, cell: int, port: int, circuit: int) -> bool:
	var next := Puzzle.neighbor(cell, port)
	if next >= 0:
		return puzzle.circuits[next] == circuit and (puzzle.masks[next] & (1 << ((port + 2) % 4))) != 0
	return _has_terminal(puzzle.sources[circuit], puzzle.source_ports[circuit], cell, port) or _has_terminal(puzzle.sinks[circuit], puzzle.sink_ports[circuit], cell, port)


func _draw_stripped_end(jacket_end: Vector2, direction: Vector2) -> void:
	var normal := Vector2(-direction.y, direction.x)
	for strand in range(3):
		var offset := normal * float(strand - 1) * 0.90
		var tip := jacket_end + direction * (3.6 + (1.0 if strand == 1 else 0.0)) + offset * 1.4
		draw_line(jacket_end - direction * 0.5 + offset, tip, Color(0.44, 0.22, 0.10), 1.35, true)
		draw_line(jacket_end + offset, tip, Color(0.94, 0.58, 0.27), 0.80, true)


func _build_cable_segment(center: Vector2, a: Vector2, b: Vector2, start: Vector2, end: Vector2, cell: int) -> PackedVector2Array:
	var path := PackedVector2Array()
	if a.dot(b) < -0.5:
		var normal := Vector2(-a.y, a.x)
		var sag := (2.6 + float(cell % 3) * 0.9) * (-1.0 if cell % 2 == 0 else 1.0)
		for step in range(19):
			var t := float(step) / 18.0
			var bend := sin(t * PI)
			path.append(start.lerp(end, t) + normal * sag * bend * bend)
	else:
		var near_a := start - a * (start.distance_to(center) * 0.65)
		var near_b := end - b * (end.distance_to(center) * 0.65)
		for step in range(21):
			var t := float(step) / 20.0
			path.append(start.bezier_interpolate(near_a, near_b, end, t))
	return path


func _draw_cable_layers(paths: Array[PackedVector2Array], col: Color, live: bool) -> void:
	var insulation := col if live else col.darkened(0.27)
	for path in paths:
		draw_polyline(path, Color(0.012, 0.018, 0.022, 0.9), 7.6, true)
	if live:
		for path in paths:
			draw_polyline(path, Color(col.r, col.g, col.b, 0.12), 9.4, true)
	for path in paths:
		draw_polyline(path, insulation.darkened(0.30), 5.6, true)
	for path in paths:
		draw_polyline(path, insulation, 4.1, true)
	for path in paths:
		draw_polyline(path, insulation.lightened(0.15), 1.1, true)


func _draw_wire(puzzle, cell: int, mask: int, c: int, live: bool) -> void:
	var center := _center(cell)
	var col: Color = COLORS[c]
	var ports := PackedInt32Array()
	for d in range(4):
		if (mask & (1 << d)) != 0:
			ports.append(d)
	if ports.size() < 2:
		return

	var reach := PITCH * 0.5
	var unconnected := PITCH * 0.5 - 7.5
	if ports.size() == 2:
		var a: Vector2 = DIRS[ports[0]]
		var b: Vector2 = DIRS[ports[1]]
		var connected_a := _port_connected(puzzle, cell, ports[0], c)
		var connected_b := _port_connected(puzzle, cell, ports[1], c)
		var start := center + a * (reach if connected_a else unconnected)
		var end := center + b * (reach if connected_b else unconnected)
		var seg := _build_cable_segment(center, a, b, start, end, cell)
		_draw_cable_layers([seg], col, live)
		if not connected_a:
			_draw_stripped_end(start, a)
		if not connected_b:
			_draw_stripped_end(end, b)
		return

	# 3-port T-junction branching cable: pair the two opposing ports as the trunk,
	# then draw the perpendicular third branch out of a molded T-splice collar.
	var trunk_i := 0
	var trunk_j := 1
	var branch_k := 2
	if DIRS[ports[0]].dot(DIRS[ports[2]]) < -0.5:
		trunk_i = 0; trunk_j = 2; branch_k = 1
	elif DIRS[ports[1]].dot(DIRS[ports[2]]) < -0.5:
		trunk_i = 1; trunk_j = 2; branch_k = 0

	var pts: Array[Vector2] = []
	var conns: Array[bool] = []
	for p_idx in ports:
		var conn := _port_connected(puzzle, cell, p_idx, c)
		conns.append(conn)
		pts.append(center + DIRS[p_idx] * (reach if conn else unconnected))

	var trunk_seg := _build_cable_segment(center, DIRS[ports[trunk_i]], DIRS[ports[trunk_j]], pts[trunk_i], pts[trunk_j], cell)
	var mid_trunk := trunk_seg[floori(float(trunk_seg.size()) * 0.5)]
	var branch_seg := PackedVector2Array([mid_trunk, mid_trunk.lerp(pts[branch_k], 0.5), pts[branch_k]])
	_draw_cable_layers([trunk_seg, branch_seg], col, live)

	draw_circle(mid_trunk, 4.9, Color(0.015, 0.022, 0.028), true, -1.0, true)
	draw_circle(mid_trunk, 3.3, (col if live else col.darkened(0.28)).darkened(0.15), true, -1.0, true)
	draw_circle(mid_trunk, 1.5, col.lightened(0.22) if live else col.darkened(0.1), true, -1.0, true)

	for idx in range(ports.size()):
		if not conns[idx]:
			_draw_stripped_end(pts[idx], DIRS[ports[idx]])


func _draw_terminal(puzzle, cell: int, port: int, circuit: int, source: bool, active: bool, suffix: String) -> void:
	var col: Color = COLORS[circuit]
	var direction: Vector2 = DIRS[port]
	var edge := _center(cell) + direction * (PITCH * 0.5)
	var outside := edge + direction * 13.0
	var text_anchor := edge + direction * (29.0 if port % 2 == 0 else 44.0)
	var connected: bool = (puzzle.masks[cell] & (1 << port)) != 0
	var label: String = LETTERS[circuit] + (" IN" if source else " OUT") + suffix
	var jacket_end := edge if connected else edge + direction * 5.0
	draw_line(jacket_end, outside, Color(0.014, 0.025, 0.032), 6.8, true)
	draw_line(jacket_end, outside, col if active else col.darkened(0.40), 4.2, true)
	if not connected:
		_draw_stripped_end(jacket_end, -direction)
	draw_circle(outside, 5.2, Color(0.025, 0.045, 0.055), true, -1.0, true)
	draw_circle(outside, 3.4, col if active else col.darkened(0.45), true, -1.0, true)
	_text(text_anchor + Vector2(-30, 4), label, 11, col, 60, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_fault_spark(cell: int, port: int) -> void:
	var dir: Vector2 = DIRS[port]
	var tip := _center(cell) + dir * (PITCH * 0.5 - 4.5)
	draw_circle(tip, 5.2, Color(FAULT_RED.r, FAULT_RED.g, FAULT_RED.b, 0.28), true, -1.0, true)
	draw_circle(tip, 3.0, FAULT_RED, true, -1.0, true)
	draw_circle(tip, 1.3, Color(1.0, 0.85, 0.45), true, -1.0, true)


func _draw() -> void:
	if not visible or not is_instance_valid(_panel):
		return
	_layout()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.014, 0.021, 0.86))
	draw_set_transform(_origin, 0.0, Vector2.ONE * _fit)
	HudItemIcons.draw_chamfered_frame(self, Vector2.ZERO, UI_SIZE, 14.0, FRAME, Color(0.026, 0.042, 0.052, 0.99), true)
	var puzzle = _panel.puzzle
	var ready_state: bool = _panel.synchronized
	var solved: bool = ready_state and puzzle.is_solved()
	draw_rect(Rect2(BOARD_ORIGIN - Vector2(3, 3), BOARD_SIZE + Vector2(6, 6)), Color(0.13, 0.26, 0.31), false, 2.0)
	var traces: Array[Dictionary] = []
	for c in range(Puzzle.CIRCUIT_COUNT):
		traces.append(puzzle.trace(c))
	for cell in range(Puzzle.TILE_COUNT):
		_draw_tile(cell, solved)
	for cell in range(Puzzle.TILE_COUNT):
		var c: int = puzzle.circuits[cell]
		var tr: Dictionary = traces[c]
		var powered_cells: PackedInt32Array = tr["powered"]
		var circuit_live: bool = ready_state and not bool(tr["faulted"]) and powered_cells.has(cell)
		_draw_wire(puzzle, cell, puzzle.masks[cell], c, circuit_live)
	if ready_state:
		for c in range(Puzzle.CIRCUIT_COUNT):
			var fp_list: Array = traces[c]["fault_points"]
			for fp in fp_list:
				_draw_fault_spark(int(fp["cell"]), int(fp["port"]))
	for c in range(Puzzle.CIRCUIT_COUNT):
		var c_srcs: PackedInt32Array = puzzle.sources[c]
		var c_src_ports: PackedInt32Array = puzzle.source_ports[c]
		for si in range(c_srcs.size()):
			var s_sfx := str(si + 1) if c_srcs.size() > 1 else ""
			_draw_terminal(puzzle, c_srcs[si], c_src_ports[si], c, true, true, s_sfx)
		var c_sinks: PackedInt32Array = puzzle.sinks[c]
		var c_sink_ports: PackedInt32Array = puzzle.sink_ports[c]
		for ki in range(c_sinks.size()):
			var k_sfx := str(ki + 1) if c_sinks.size() > 1 else ""
			_draw_terminal(puzzle, c_sinks[ki], c_sink_ports[ki], c, false, ready_state and traces[c]["complete"], k_sfx)
	if not ready_state:
		_text(BOARD_ORIGIN + Vector2(0, BOARD_SIZE.y * 0.5), "Waiting for host...", 16, INK, BOARD_SIZE.x, HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(24, 544), Vector2(556, 544), FRAME.darkened(0.5), 1.0)
	_text(Vector2(27, 585), "LMB  Clockwise    RMB  Counterclockwise", 13, INK)
	draw_rect(CLOSE_RECT, Color(0.13, 0.24, 0.28) if _hover_close else Color(0.056, 0.107, 0.135))
	draw_rect(CLOSE_RECT, FRAME if _hover_close else FRAME.darkened(0.2), false, 1.5)
	_text(CLOSE_RECT.position + Vector2(0, 26), "CLOSE [E / ESC]", 13, INK, CLOSE_RECT.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
