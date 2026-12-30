extends RefCounted
## Pure, seed-stable 8x8 wiring puzzle.
## Three independent circuits (A/B/C) must connect all IN terminals to all
## OUT terminals without open branches or cross-circuit shorts. Randomly 1-2
## circuits spawn with dual inputs (2 IN -> 1 OUT) or dual outputs (1 IN -> 2 OUT)
## routed via 3-way T-junctions, while unused cells hold trap cables (L, I, T).

const WIDTH := 8
const TILE_COUNT := WIDTH * WIDTH
const CIRCUIT_COUNT := 3
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

# Each layout is 3 circuits; each circuit defines:
#   "main": orthogonal IN -> OUT path ending on border cells
#   "fork": optional orthogonal T-branch from an interior main cell to a border cell
# All 3 mains and 3 forks in each layout are pairwise disjoint (except the junction cell).
const LAYOUTS := [
	[
		{"main": [2, 10, 18, 26, 27, 28, 20, 12, 4], "fork": [10, 9, 8]},
		{"main": [24, 25, 33, 41, 42, 50, 51, 52, 44, 36, 37, 45, 53, 61], "fork": [41, 49, 57]},
		{"main": [55, 54, 46, 38, 30, 29, 21, 22, 14, 15], "fork": [38, 39]},
	],
	[
		{"main": [0, 1, 2, 10, 11, 12, 13, 5], "fork": [10, 18, 17, 16]},
		{"main": [24, 25, 26, 34, 42, 50, 51, 52, 60], "fork": [42, 41, 49, 57]},
		{"main": [23, 22, 30, 38, 37, 45, 46, 54, 62], "fork": [38, 39]},
	],
	[
		{"main": [3, 11, 10, 18, 26, 27, 19, 20, 21, 13, 14, 6, 7], "fork": [10, 9, 8]},
		{"main": [16, 24, 32, 33, 34, 42, 43, 44, 36, 37, 29, 30, 31], "fork": [44, 45, 46, 47]},
		{"main": [40, 48, 56, 57, 58, 59, 51, 52, 53, 54, 62], "fork": [54, 55]},
	],
	[
		{"main": [1, 9, 17, 18, 19, 11, 12, 13, 21, 22, 14, 15], "fork": [12, 4]},
		{"main": [24, 25, 26, 34, 42, 50, 49, 48], "fork": [50, 58]},
		{"main": [59, 51, 52, 53, 45, 37, 38, 39], "fork": [45, 46, 47]},
	],
	[
		{"main": [0, 8, 9, 10, 18, 26, 25, 24], "fork": [10, 2]},
		{"main": [5, 13, 12, 20, 28, 29, 21, 22, 14, 6], "fork": [29, 30, 31]},
		{"main": [32, 40, 41, 49, 57, 58, 59, 51, 43, 44, 45, 37, 38, 39], "fork": [45, 53, 61]},
	],
	[
		{"main": [1, 2, 10, 11, 19, 20, 12, 13, 5], "fork": [11, 3]},
		{"main": [16, 17, 25, 33, 41, 42, 43, 35, 36, 37, 45, 53, 61], "fork": [33, 32]},
		{"main": [31, 30, 29, 21, 22, 14, 15], "fork": [22, 23]},
	],
]

var circuits := PackedInt32Array()
var solution := PackedInt32Array()
var masks := PackedInt32Array()
var sources: Array[PackedInt32Array] = []
var sinks: Array[PackedInt32Array] = []
var source_ports: Array[PackedInt32Array] = []
var sink_ports: Array[PackedInt32Array] = []
var is_trap := PackedByteArray()


func generate(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var layout: Array = LAYOUTS[rng.randi_range(0, LAYOUTS.size() - 1)]
	var transform_id := rng.randi_range(0, 7)
	var color_shift := rng.randi_range(0, CIRCUIT_COUNT - 1)

	circuits.resize(TILE_COUNT)
	solution.resize(TILE_COUNT)
	masks.resize(TILE_COUNT)
	is_trap.resize(TILE_COUNT)
	circuits.fill(-1)
	solution.fill(0)
	masks.fill(0)
	is_trap.fill(0)

	sources.clear()
	sinks.clear()
	source_ports.clear()
	sink_ports.clear()

	# Randomly choose 1 or 2 circuits on this board to feature dual inputs or dual outputs.
	var dual_flags: Array[bool] = [false, false, false]
	var dual_target_count := 1 if rng.randf() < 0.55 else 2
	var order: Array[int] = [0, 1, 2]
	for idx in range(order.size() - 1, 0, -1):
		var swap_i := rng.randi_range(0, idx)
		var tmp: int = order[idx]
		order[idx] = order[swap_i]
		order[swap_i] = tmp
	for k in range(dual_target_count):
		dual_flags[order[k]] = true

	for c in range(CIRCUIT_COUNT):
		var spec: Dictionary = layout[(c + color_shift) % CIRCUIT_COUNT]
		var main_seg := PackedInt32Array()
		for cell_raw: int in spec["main"]:
			main_seg.append(_transform_cell(cell_raw, transform_id))
		if rng.randi_range(0, 1) == 1:
			main_seg.reverse()

		var fork_seg := PackedInt32Array()
		if dual_flags[c] and spec.has("fork"):
			for cell_raw: int in spec["fork"]:
				fork_seg.append(_transform_cell(cell_raw, transform_id))

		var unique_cells := PackedInt32Array()
		for cell: int in main_seg:
			if not unique_cells.has(cell):
				unique_cells.append(cell)
		for cell: int in fork_seg:
			if not unique_cells.has(cell):
				unique_cells.append(cell)

		for cell: int in unique_cells:
			circuits[cell] = c

		var c_sources := PackedInt32Array([main_seg[0]])
		var c_sinks := PackedInt32Array([main_seg[-1]])
		var c_source_ports := PackedInt32Array([_outer_port(main_seg[0], rng)])
		var c_sink_ports := PackedInt32Array([_outer_port(main_seg[-1], rng, main_seg[0], c_source_ports[0])])

		if not fork_seg.is_empty():
			var branch_end := fork_seg[-1]
			var branch_port := _outer_port(branch_end, rng)
			# Randomly make this circuit either Dual Output (1 IN -> 2 OUT) or Dual Input (2 IN -> 1 OUT).
			if rng.randi_range(0, 1) == 0:
				c_sinks.append(branch_end)
				c_sink_ports.append(branch_port)
			else:
				c_sources.append(branch_end)
				c_source_ports.append(branch_port)

		sources.append(c_sources)
		sinks.append(c_sinks)
		source_ports.append(c_source_ports)
		sink_ports.append(c_sink_ports)

		for i in range(c_sources.size()):
			solution[c_sources[i]] |= (1 << c_source_ports[i])
		for i in range(c_sinks.size()):
			solution[c_sinks[i]] |= (1 << c_sink_ports[i])

		_wire_segment_solution(main_seg)
		if not fork_seg.is_empty():
			_wire_segment_solution(fork_seg)

		for cell: int in unique_cells:
			masks[cell] = rotate_mask(solution[cell], rng.randi_range(0, 3))
		if trace(c)["complete"]:
			for tc: int in unique_cells:
				var alt := rotate_mask(solution[tc], 1)
				if alt != masks[tc]:
					masks[tc] = alt
					if not trace(c)["complete"]:
						break

	# Fill every unused tile with decoy/trap cables (T-junctions, L bends, straight I, without dead-end caps).
	for cell in range(TILE_COUNT):
		if circuits[cell] != -1:
			continue
		is_trap[cell] = 1
		circuits[cell] = _pick_decoy_circuit(cell, rng)
		var roll := rng.randf()
		var base_mask := 0
		if roll < 0.45:
			# 3-way T-junction trap (3 ports)
			base_mask = rotate_mask(0b0111, rng.randi_range(0, 3))
		elif roll < 0.80:
			# 90-deg corner L decoy
			base_mask = rotate_mask(0b0011, rng.randi_range(0, 3))
		else:
			# Straight I decoy
			base_mask = rotate_mask(0b0101, rng.randi_range(0, 3))
		solution[cell] = base_mask
		masks[cell] = base_mask


func _wire_segment_solution(seg: PackedInt32Array) -> void:
	for i in range(seg.size() - 1):
		var u := seg[i]
		var v := seg[i + 1]
		var du := direction_to(u, v)
		var dv := direction_to(v, u)
		if du >= 0 and dv >= 0:
			solution[u] |= (1 << du)
			solution[v] |= (1 << dv)


func _pick_decoy_circuit(cell: int, rng: RandomNumberGenerator) -> int:
	var near := PackedInt32Array()
	for d in range(4):
		var nb := neighbor(cell, d)
		if nb >= 0 and circuits[nb] >= 0 and is_trap[nb] == 0:
			near.append(circuits[nb])
	if not near.is_empty() and rng.randf() < 0.78:
		return near[rng.randi_range(0, near.size() - 1)]
	return rng.randi_range(0, CIRCUIT_COUNT - 1)


static func rotate_mask(mask: int, turns: int) -> int:
	var result := mask & 15
	for i in range(posmod(turns, 4)):
		result = ((result << 1) | (result >> 3)) & 15
	return result


static func port_count(mask: int) -> int:
	var cnt := 0
	for d in range(4):
		if (mask & (1 << d)) != 0:
			cnt += 1
	return cnt


static func cell_xy(cell: int) -> Vector2i:
	return Vector2i(cell % WIDTH, floori(float(cell) / WIDTH))


static func direction_to(cell: int, other: int) -> int:
	return DIRECTIONS.find(cell_xy(other) - cell_xy(cell))


static func neighbor(cell: int, port: int) -> int:
	var xy: Vector2i = cell_xy(cell) + DIRECTIONS[port]
	if xy.x < 0 or xy.y < 0 or xy.x >= WIDTH or xy.y >= WIDTH:
		return -1
	return xy.y * WIDTH + xy.x


static func _transform_cell(cell: int, transform_id: int) -> int:
	var xy := cell_xy(cell)
	if transform_id >= 4:
		xy.x = WIDTH - 1 - xy.x
	for i in range(transform_id % 4):
		xy = Vector2i(WIDTH - 1 - xy.y, xy.x)
	return xy.y * WIDTH + xy.x


static func _outer_port(cell: int, rng: RandomNumberGenerator, avoid_cell: int = -1, avoid_port: int = -1) -> int:
	var ports := PackedInt32Array()
	for d in range(4):
		if neighbor(cell, d) < 0:
			if cell == avoid_cell and d == avoid_port:
				continue
			ports.append(d)
	if ports.is_empty():
		for d in range(4):
			if neighbor(cell, d) < 0:
				ports.append(d)
	return ports[rng.randi_range(0, ports.size() - 1)]


func _is_source_terminal(c: int, cell: int, port: int) -> bool:
	var c_srcs: PackedInt32Array = sources[c]
	var c_ports: PackedInt32Array = source_ports[c]
	for i in range(c_srcs.size()):
		if c_srcs[i] == cell and c_ports[i] == port:
			return true
	return false


func _is_sink_terminal(c: int, cell: int, port: int) -> bool:
	var c_sinks: PackedInt32Array = sinks[c]
	var c_ports: PackedInt32Array = sink_ports[c]
	for i in range(c_sinks.size()):
		if c_sinks[i] == cell and c_ports[i] == port:
			return true
	return false


func rotate_tile(cell: int, turns: int) -> bool:
	if cell < 0 or cell >= masks.size() or absi(turns) != 1 or is_solved():
		return false
	masks[cell] = rotate_mask(masks[cell], turns)
	return true


func trace(c: int) -> Dictionary:
	# Trace live power across all connected IN terminals for visual feedback, while
	# verifying that every IN and OUT terminal of circuit c forms a single connected
	# network with zero open leads, shorts, or trap branches.
	var c_srcs: PackedInt32Array = sources[c]
	var c_src_ports: PackedInt32Array = source_ports[c]
	var c_sinks: PackedInt32Array = sinks[c]
	var c_sink_ports: PackedInt32Array = sink_ports[c]

	var powered := PackedInt32Array()
	var queue := PackedInt32Array()
	var visited := {}
	var any_source_fault := false
	for i in range(c_srcs.size()):
		var sc := c_srcs[i]
		var sp := c_src_ports[i]
		if sc >= 0 and (masks[sc] & (1 << sp)) != 0 and port_count(masks[sc]) >= 2:
			if not visited.has(sc):
				visited[sc] = true
				queue.append(sc)
		else:
			any_source_fault = true

	var faulted := false
	var fault_points: Array[Dictionary] = []
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		powered.append(cell)
		var mask := masks[cell]
		if port_count(mask) < 2:
			faulted = true
			continue

		for d in range(4):
			if (mask & (1 << d)) == 0:
				continue
			if _is_source_terminal(c, cell, d) or _is_sink_terminal(c, cell, d):
				continue
			var next := neighbor(cell, d)
			if next < 0:
				faulted = true
				fault_points.append({"cell": cell, "port": d})
				continue
			var opp := (d + 2) % 4
			if (masks[next] & (1 << opp)) == 0 or circuits[next] != c or port_count(masks[next]) < 2:
				faulted = true
				fault_points.append({"cell": cell, "port": d})
				continue
			if not visited.has(next):
				visited[next] = true
				queue.append(next)

	# Verify single-component reachability from IN #0 to ALL sources and ALL sinks.
	var connected_complete := false
	if not faulted and not any_source_fault and not c_srcs.is_empty() and visited.has(c_srcs[0]):
		var comp_queue := PackedInt32Array([c_srcs[0]])
		var comp_vis := {c_srcs[0]: true}
		var reached_sources := 0
		var reached_sinks := 0
		var ch := 0
		while ch < comp_queue.size():
			var cell := comp_queue[ch]
			ch += 1
			var mask := masks[cell]
			for d in range(4):
				if (mask & (1 << d)) == 0:
					continue
				if _is_source_terminal(c, cell, d):
					reached_sources += 1
					continue
				if _is_sink_terminal(c, cell, d):
					reached_sinks += 1
					continue
				var next := neighbor(cell, d)
				if next >= 0 and not comp_vis.has(next) and visited.has(next):
					comp_vis[next] = true
					comp_queue.append(next)
		connected_complete = (reached_sources == c_srcs.size() and reached_sinks == c_sinks.size())

	return {"powered": powered, "complete": connected_complete, "faulted": faulted, "fault_points": fault_points}


func completed_count() -> int:
	var count := 0
	for c in range(CIRCUIT_COUNT):
		if trace(c)["complete"]:
			count += 1
	return count


func is_solved() -> bool:
	return masks.size() == TILE_COUNT and completed_count() == CIRCUIT_COUNT


func apply_snapshot(new_masks: PackedInt32Array) -> bool:
	if new_masks.size() != TILE_COUNT:
		return false
	for i in range(TILE_COUNT):
		var valid := false
		for r in range(4):
			if new_masks[i] == rotate_mask(solution[i], r):
				valid = true
				break
		if not valid:
			return false
	masks = new_masks.duplicate()
	return true
