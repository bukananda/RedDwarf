extends Control

## Scrollable SAR Field Manual overlay opened when holding & clicking the Tutorial Book.
## Displays all 5 chapters in one continuous scrollable guide with quick-jump chapter tabs.

const CHAPTERS := [
	{
		"tab": "01 Mission",
		"title": "01 // MISSION OVERVIEW & SURVIVAL BASICS",
		"entries": [
			{"head": "Recover All 6 Black Boxes & Launch", "col": Color(1.0, 0.60, 0.18), "body": "Sector 01 has gone completely silent because none of the earlier crew's transponders are responding. Search the Research Outposts and Lookout Towers, recover all 6 Flight Data Black Boxes, and lock them into the Recovery Bay on the dropship's right bench before the 16-hour Red Dwarf supernova timer hits 00:00. Once 6/6 are secured, board Dropship SAR and activate the cyan Flight Console at the bow to launch into orbit."},
			{"head": "Respect the Toxic Perimeter (1,000 m)", "col": Color(0.98, 0.36, 0.24), "body": "The safe sector covers a 1,000 m radius around the landing zone. Stepping past 1,000 m drags you into thick, rust-green fog that quickly drains your health. Beyond 1,060 m, the atmosphere is lethal and Antidotes will no longer protect you."},
			{"head": "Gear Up During Descent", "col": Color(0.26, 0.94, 1.0), "body": "While the dropship glides down through the upper cloud layer, take a moment to prepare. Grab a Flashlight, Bio-Radar, Oxygen Tanks, Water, Medkits, a Backpack, and the Rover Cases resting on the left bench before the ramp opens."},
			{"head": "Essential Controls", "col": Color(0.86, 0.92, 0.96), "body": "Move with WASD, sprint with Shift, jump with Space, and crouch with C. Press E to pick up gear or search, G to drop items, keys 1 to 8 or the mouse wheel to switch slots, Tab to free your cursor, and M to open the Tactical Sector Map."},
		],
	},
	{
		"tab": "02 Gear",
		"title": "02 // BACKPACKS, TOOLS & WATER SAFETY",
		"entries": [
			{"head": "Backpacks & Carrying Black Boxes", "col": Color(0.28, 0.92, 0.98), "body": "Without a backpack you can only carry a single item. Equip a Lv.1 (4 slots), Lv.2 (6 slots), or Lv.3 Backpack (7 slots + Heavy Slot [8]) to expand your kit. Only a Lv.3 Backpack lets you holster a heavy Black Box hands-free; press X anytime to drop your pack."},
			{"head": "Power & Recharging", "col": Color(0.98, 0.84, 0.30), "body": "Left-Click (or press F for your Flashlight) to toggle tools on and off. Carrying a spare Battery cell in your bag? Right-Click while holding your Flashlight, Radar, or Warmer to recharge it by +60%."},
			{"head": "Keep Electronics Dry", "col": Color(0.42, 0.92, 1.0), "body": "Avoid wading into ponds while holding electronics because Flashlights, Radars, Warmers, Batteries, and Rover Akis will short-circuit in water. Sparking gear shocks you for health damage until it burns out, so drop it right away with G!"},
			{"head": "Vitals & Supply Drops", "col": Color(0.22, 0.96, 0.62), "body": "Stepping inside Dropship SAR's cabin steadily refills your Oxygen (O2) and warms suit Cold back to normal. Out in the field, rely on Oxygen Tanks, clean Water Bottles (refill up to 3 clean bottles at Outpost Rain Collectors after rain, since pond water causes nausea), Medkits (+50 HP), or fire a Flare Gun toward the sky for an Orbital Supply Drop."},
			{"head": "Revival Kits & Crew Rescue", "col": Color(0.20, 0.95, 0.88), "body": "If a teammate falls, you can spectate live crewmates while waiting for rescue. Another live player must approach the fallen astronaut and use a Revival Kit (Left-Click or R in the body search menu) to bring them back at 20% HP."},
		],
	},
	{
		"tab": "03 Rover",
		"title": "03 // EXPEDITION ROVER DEPLOYMENT & CARE",
		"entries": [
			{"head": "Unpacking a Rover Case", "col": Color(1.0, 0.58, 0.16), "body": "Two Rover Cases are waiting on the dropship's left bench. Carry one outside to open ground, make sure everyone stands clear, and throw it with G. After a brief warning alarm and blast (~6 m radius), a drivable Rover unfolds."},
			{"head": "Driving & Crew Protection", "col": Color(0.58, 0.96, 0.28), "body": "Press E near the cabin to drive or ride in the rear bay. Drive with W/S, steer with A/D, brake with Space, toggle headlights with F, and switch camera view with V. Watch your speed near teammates on foot because striking a player with the Rover deals speed-based impact damage and knockback. Riding inside cuts down Oxygen and Hydration drain."},
			{"head": "Hull Integrity & Fuel Leaks (<20%)", "col": Color(0.98, 0.36, 0.24), "body": "Keep your Rover repaired using a Toolbox (Left-Click near the chassis). If Hull Integrity drops below 20%, fuel leaks steadily even while parked and the Aki battery drains much faster."},
			{"head": "Aki Charging & Terrain Hazards", "col": Color(0.24, 0.92, 0.98), "body": "You can swap Akis and refuel from Fuel Cans at the Rover, and recharge depleted Akis on the Dropship's Aki Charger. Steer clear of deep ponds and quicksand pits, where Rovers bog down fast and take heavy hull damage."},
		],
	},
	{
		"tab": "04 Radar & Map",
		"title": "04 // BTS RELAYS, BIO-RADAR & TACTICAL MAP",
		"entries": [
			{"head": "Repairing BTS Relays (45s Outpost Ping)", "col": Color(0.74, 0.42, 1.0), "body": "Look for damaged BTS junction boxes around the valley. Rewire the active pins (skipping broken or trap traces) to locate the nearest outpost that still holds an uncollected Black Box. Reserve power only lasts 45 seconds, and once that outpost's Black Box is picked up, the BTS stops detecting that outpost."},
			{"head": "Bio-Radar & Sector Map [M]", "col": Color(0.26, 0.94, 1.0), "body": "Your handheld Bio-Radar scans within 160 m while keeping a permanent lock on Dropship SAR [H] and active 45s Black Box [BX] pings. Press M anytime to open the Tactical Sector Map, where your exploration clears fog-of-war as you travel."},
		],
		"swatches": [
			["Player (Self)", Color(0.98, 0.99, 1.0)],
			["Live Crew", Color(0.22, 1.0, 0.58)],
			["Dropship SAR (H)", Color(0.26, 0.94, 1.0)],
			["Lookout Tower", Color(1.0, 0.72, 0.24)],
			["Research Outpost", Color(0.95, 0.48, 0.18)],
			["BTS Relay", Color(0.74, 0.42, 1.0)],
			["Loot Box", Color(1.0, 0.88, 0.26)],
			["Rover", Color(0.58, 0.96, 0.28)],
			["Fallen Crew", Color(0.96, 0.46, 0.66)],
			["Black Box Ping", Color(1.0, 0.54, 0.14)],
			["Drift Stalker (Radar)", Color(1.0, 0.22, 0.18)],
		],
	},
	{
		"tab": "05 Hazards",
		"title": "05 // VALLEY HAZARDS & WILDLIFE",
		"entries": [
			{"head": "Escaping Quicksand Pits", "col": Color(0.92, 0.74, 0.34), "body": "Dark silt pits pull you downward and make jumping nearly impossible. Watch the struggle bar when trapped and hit Space cleanly as the marker crosses the green zone three times to break free."},
			{"head": "Explosive Pods & Spore Flora", "col": Color(0.98, 0.44, 0.22), "body": "Watch out for glowing alien pods that start ticking when touched, and back away before they detonate! Bulbous spore plants burst into toxic clouds if hit at speed; keep an Antidote ready to cure nausea and poison."},
			{"head": "Drift Stalkers & Corrosive Spit", "col": Color(1.0, 0.22, 0.18), "body": "The valley feels quiet when you first land, but Drift Stalkers begin roaming 1 to 2 game hours later (appearing as red diamonds on Radar). When they glow bright acid-green and wind up, dodge! Their corrosive vomit burns both astronauts and Rover hulls. Sprint away or break line of sight to shake them off, and close the Dropship blast doors if they chase you back to base because an open doorway lets them follow you inside."},
			{"head": "Giant Plains Sandworms", "col": Color(0.95, 0.56, 0.20), "body": "Massive burrowing Sandworms tunnel beneath the sandy Plains. Watch for fast-moving dust mounds and rumbling orange tremor rings under your feet, then sprint clear or swerve your Rover before they burst upward and slam back down from the sky."},
			{"head": "Searching Fallen Crew", "col": Color(0.96, 0.46, 0.66), "body": "Fallen expedition members (marked in rose-pink on your Radar and Map) often still carry valuable supplies such as Medkits, Antidotes, Batteries, Backpacks, Flare Guns, or Rover parts."},
		],
	},
]

const FONT_SZ_TITLE: int = 14
const FONT_SZ_HEAD: int = 13
const FONT_SZ_BODY: int = 13
const LINE_H: float = 19.0

var _hover_close: bool = false
var _hover_prev: bool = false
var _hover_next: bool = false
var _hover_tab: int = -1
var _tab_rects: Array[Rect2] = []
var _prev_rect := Rect2()
var _next_rect := Rect2()
var _close_rect := Rect2()
var _panel_rect := Rect2()
var _scroll_track_rect := Rect2()
var _scroll_thumb_rect := Rect2()
var _dragging_thumb: bool = false
var _drag_thumb_offset: float = 0.0

var _scroll_y: float = 0.0
var _target_scroll_y: float = 0.0
var _max_scroll: float = 0.0
var _total_content_h: float = 0.0
var _chapter_offsets: Array[float] = []
var _active_chapter_idx: int = 0
var _layout_cache: Array[Dictionary] = []
var _last_layout_w: float = -1.0

var _viewport_clip: Control = null
var _content_canvas: Control = null


class ManualContentDraw extends Control:
	var owner_menu: Control = null

	func _draw() -> void:
		if owner_menu != null:
			owner_menu._draw_scrolled_content(self)


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("tutorial_book_menu")

	_viewport_clip = Control.new()
	_viewport_clip.name = "ManualViewportClip"
	_viewport_clip.clip_contents = true
	_viewport_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_viewport_clip)

	_content_canvas = ManualContentDraw.new()
	_content_canvas.name = "ManualContentDraw"
	_content_canvas.owner_menu = self
	_content_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_clip.add_child(_content_canvas)

	resized.connect(_on_resized)


func _on_resized() -> void:
	_last_layout_w = -1.0
	queue_redraw()
	if _content_canvas != null:
		_content_canvas.queue_redraw()


func open_book() -> void:
	_hover_close = false
	_hover_prev = false
	_hover_next = false
	_hover_tab = -1
	_dragging_thumb = false
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_last_layout_w = -1.0
	queue_redraw()
	if _content_canvas != null:
		_content_canvas.queue_redraw()


func close_menu() -> void:
	if not visible:
		return
	_dragging_thumb = false
	hide()
	var main_node := get_tree().current_scene
	var keep_cursor := false
	if main_node != null:
		keep_cursor = bool(main_node.get("_free_cursor_unlocked")) or (main_node.has_method("_is_map_expanded") and bool(main_node.call("_is_map_expanded")))
	if not keep_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func get_scroll_position() -> float:
	return _scroll_y


func get_max_scroll() -> float:
	return _max_scroll


func scroll_to_chapter(ch_idx: int) -> void:
	var clamped_idx := clampi(ch_idx, 0, CHAPTERS.size() - 1)
	if clamped_idx < _chapter_offsets.size():
		_target_scroll_y = clampf(_chapter_offsets[clamped_idx], 0.0, _max_scroll)
		_active_chapter_idx = clamped_idx
		queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var diff := _target_scroll_y - _scroll_y
	if absf(diff) > 0.25:
		_scroll_y = lerpf(_scroll_y, _target_scroll_y, minf(1.0, delta * 14.0))
	elif diff != 0.0:
		_scroll_y = _target_scroll_y
	else:
		return
	_sync_scroll_visuals()


func _sync_scroll_visuals() -> void:
	if _content_canvas != null:
		_content_canvas.position.y = -_scroll_y
		_content_canvas.queue_redraw()
	var new_active := 0
	for i in range(_chapter_offsets.size()):
		if _scroll_y + 42.0 >= _chapter_offsets[i]:
			new_active = i
	_active_chapter_idx = new_active
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		close_menu()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_DOWN, KEY_S]:
			_target_scroll_y = clampf(_target_scroll_y + 68.0, 0.0, _max_scroll)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_UP, KEY_W]:
			_target_scroll_y = clampf(_target_scroll_y - 68.0, 0.0, _max_scroll)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_PAGEDOWN:
			_target_scroll_y = clampf(_target_scroll_y + 240.0, 0.0, _max_scroll)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_PAGEUP:
			_target_scroll_y = clampf(_target_scroll_y - 240.0, 0.0, _max_scroll)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_LEFT, KEY_A]:
			scroll_to_chapter(_active_chapter_idx - 1)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_RIGHT, KEY_D]:
			scroll_to_chapter(_active_chapter_idx + 1)
			get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		var mp: Vector2 = (event as InputEventMouseMotion).position
		if _dragging_thumb and _max_scroll > 0.0:
			var usable_h := maxf(1.0, _scroll_track_rect.size.y - _scroll_thumb_rect.size.y)
			var frac := clampf((mp.y - _scroll_track_rect.position.y - _drag_thumb_offset) / usable_h, 0.0, 1.0)
			_target_scroll_y = frac * _max_scroll
			_scroll_y = _target_scroll_y
			_sync_scroll_visuals()
			accept_event()
			return
		_hover_close = _close_rect.has_point(mp)
		_hover_prev = _prev_rect.has_point(mp)
		_hover_next = _next_rect.has_point(mp)
		_hover_tab = -1
		for i in range(_tab_rects.size()):
			if _tab_rects[i].has_point(mp):
				_hover_tab = i
				break
		queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_scroll_y = clampf(_target_scroll_y + 58.0, 0.0, _max_scroll)
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_scroll_y = clampf(_target_scroll_y - 58.0, 0.0, _max_scroll)
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if not mb.pressed:
				_dragging_thumb = false
				return
			var mp: Vector2 = mb.position
			if _close_rect.has_point(mp) or not _panel_rect.has_point(mp):
				close_menu()
				accept_event()
				return
			if _max_scroll > 0.0 and _scroll_thumb_rect.grow(4.0).has_point(mp):
				_dragging_thumb = true
				_drag_thumb_offset = mp.y - _scroll_thumb_rect.position.y
				accept_event()
				return
			if _max_scroll > 0.0 and _scroll_track_rect.grow(4.0).has_point(mp):
				var frac := clampf((mp.y - _scroll_track_rect.position.y - _scroll_thumb_rect.size.y * 0.5) / maxf(1.0, _scroll_track_rect.size.y - _scroll_thumb_rect.size.y), 0.0, 1.0)
				_target_scroll_y = frac * _max_scroll
				accept_event()
				return
			if _prev_rect.has_point(mp):
				scroll_to_chapter(_active_chapter_idx - 1)
				accept_event()
				return
			if _next_rect.has_point(mp):
				scroll_to_chapter(_active_chapter_idx + 1)
				accept_event()
				return
			for i in range(_tab_rects.size()):
				if _tab_rects[i].has_point(mp):
					scroll_to_chapter(i)
					accept_event()
					return


func _rebuild_content_layout(content_w: float) -> void:
	_layout_cache.clear()
	_chapter_offsets.clear()
	var font := ThemeDB.fallback_font
	var cur_y: float = 8.0

	for ci in range(CHAPTERS.size()):
		var ch: Dictionary = CHAPTERS[ci]
		_chapter_offsets.append(cur_y)
		_layout_cache.append({
			"kind": "chapter_header",
			"y": cur_y,
			"title": str(ch["title"]),
		})
		cur_y += 28.0

		var entries: Array = ch.get("entries", [])
		for ent_var in entries:
			var ent: Dictionary = ent_var
			var wrapped := _wrap_text(font, str(ent.get("body", "")), FONT_SZ_BODY, content_w - 34.0)
			var card_h := 26.0 + float(wrapped.size()) * LINE_H + 12.0
			_layout_cache.append({
				"kind": "card",
				"y": cur_y,
				"h": card_h,
				"col": ent.get("col", Color(0.95, 0.72, 0.28)),
				"head": str(ent.get("head", "")),
				"lines": wrapped,
			})
			cur_y += card_h + 12.0

		var swatches: Array = ch.get("swatches", [])
		if not swatches.is_empty():
			var sw_rows := int(ceili(float(swatches.size()) / 3.0))
			var sw_h := 34.0 + float(sw_rows) * 25.0 + 12.0
			_layout_cache.append({
				"kind": "swatches",
				"y": cur_y,
				"h": sw_h,
				"swatches": swatches,
			})
			cur_y += sw_h + 14.0

		if ci < CHAPTERS.size() - 1:
			cur_y += 10.0

	_total_content_h = cur_y + 10.0
	_last_layout_w = content_w


func _draw_scrolled_content(canvas: Control) -> void:
	var font := ThemeDB.fallback_font
	var cw := canvas.size.x
	for item in _layout_cache:
		var k := str(item["kind"])
		var y: float = float(item["y"])
		if k == "chapter_header":
			draw_line_on(canvas, Vector2(0.0, y + 20.0), Vector2(cw, y + 20.0), Color(0.26, 0.74, 0.90, 0.30), 1.0)
			canvas.draw_string(font, Vector2(2.0, y + 15.0), str(item["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 4.0, FONT_SZ_TITLE, Color(0.42, 0.92, 1.0))
		elif k == "card":
			var card_h: float = float(item["h"])
			var hcol: Color = item["col"]
			var card_rect := Rect2(0.0, y, cw, card_h)
			canvas.draw_rect(card_rect, Color(0.06, 0.085, 0.125, 0.90), true)
			canvas.draw_rect(Rect2(0.0, y, 4.0, card_h), hcol, true)
			canvas.draw_rect(card_rect, Color(hcol.r, hcol.g, hcol.b, 0.28), false, 1.0)
			canvas.draw_string(font, Vector2(14.0, y + 20.0), str(item["head"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 24.0, FONT_SZ_HEAD, hcol)
			var ly := y + 40.0
			var lines: Array[String] = item["lines"]
			for line in lines:
				canvas.draw_string(font, Vector2(14.0, ly), line, HORIZONTAL_ALIGNMENT_LEFT, cw - 26.0, FONT_SZ_BODY, Color(0.88, 0.92, 0.96))
				ly += LINE_H
		elif k == "swatches":
			var sw_h: float = float(item["h"])
			var sw_accent := Color(0.26, 0.94, 1.0)
			var sw_card := Rect2(0.0, y, cw, sw_h)
			canvas.draw_rect(sw_card, Color(0.06, 0.085, 0.125, 0.90), true)
			canvas.draw_rect(Rect2(0.0, y, 4.0, sw_h), sw_accent, true)
			canvas.draw_rect(sw_card, Color(sw_accent.r, sw_accent.g, sw_accent.b, 0.28), false, 1.0)
			canvas.draw_string(font, Vector2(14.0, y + 20.0), "Unified Radar & Tactical Map Color Key", HORIZONTAL_ALIGNMENT_LEFT, cw - 24.0, FONT_SZ_HEAD, sw_accent)
			var swatches: Array = item["swatches"]
			var cols := 3
			var sw_w := (cw - 28.0) / float(cols)
			for si in range(swatches.size()):
				var sw: Array = swatches[si]
				var col_idx := si % cols
				var row_idx := si / cols
				var sx := 16.0 + float(col_idx) * sw_w
				var sy := y + 44.0 + float(row_idx) * 25.0
				canvas.draw_rect(Rect2(sx, sy - 9.0, 10.0, 10.0), sw[1], true)
				canvas.draw_string(font, Vector2(sx + 16.0, sy), str(sw[0]), HORIZONTAL_ALIGNMENT_LEFT, sw_w - 22.0, 12, Color(0.88, 0.93, 0.97))


func draw_line_on(canvas: Control, a: Vector2, b: Vector2, col: Color, width: float) -> void:
	canvas.draw_line(a, b, col, width)


func _draw() -> void:
	var vw := size.x
	var vh := size.y
	if vw < 320.0 or vh < 240.0:
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.03, 0.72), true)

	var pw := clampf(vw * 0.68, 620.0, 820.0)
	var ph := clampf(vh * 0.84, 480.0, 640.0)
	var px := (vw - pw) * 0.5
	var py := (vh - ph) * 0.5
	_panel_rect = Rect2(px, py, pw, ph)

	var frame_col := Color(0.95, 0.52, 0.16, 0.92)
	HudItemIcons.draw_chamfered_frame(self, Vector2(px, py), Vector2(pw, ph), 12.0, frame_col, Color(0.04, 0.055, 0.08, 0.96), true)

	# Header
	draw_string(font, Vector2(px + 20.0, py + 28.0), "SAR FIELD GUIDE // SECTOR 01", HORIZONTAL_ALIGNMENT_LEFT, pw - 130.0, 16, Color(1.0, 0.66, 0.24))
	draw_string(font, Vector2(px + 20.0, py + 45.0), "Scroll down to read the full manual, or click a chapter tab to jump ahead.", HORIZONTAL_ALIGNMENT_LEFT, pw - 130.0, 11, Color(0.68, 0.80, 0.88))

	_close_rect = Rect2(px + pw - 92.0, py + 14.0, 72.0, 26.0)
	draw_rect(_close_rect, Color(0.32, 0.12, 0.10, 0.95) if _hover_close else Color(0.14, 0.10, 0.12, 0.92), true)
	draw_rect(_close_rect, Color(1.0, 0.42, 0.32) if _hover_close else Color(0.65, 0.36, 0.32, 0.75), false, 1.2)
	draw_string(font, Vector2(_close_rect.position.x, _close_rect.position.y + 18.0), "CLOSE", HORIZONTAL_ALIGNMENT_CENTER, _close_rect.size.x, 12, Color(0.98, 0.90, 0.88))

	# Chapter Quick-Jump Tabs row
	_tab_rects.clear()
	var tab_y := py + 56.0
	var tab_h := 26.0
	var tab_gap := 6.0
	var tab_w := (pw - 40.0 - float(CHAPTERS.size() - 1) * tab_gap) / float(CHAPTERS.size())
	for ti in range(CHAPTERS.size()):
		var tr := Rect2(px + 20.0 + float(ti) * (tab_w + tab_gap), tab_y, tab_w, tab_h)
		_tab_rects.append(tr)
		var is_cur := (ti == _active_chapter_idx)
		var is_hov := (ti == _hover_tab)
		var bg := Color(0.24, 0.13, 0.06, 0.96) if is_cur else (Color(0.11, 0.16, 0.22, 0.94) if is_hov else Color(0.06, 0.085, 0.12, 0.90))
		var bd := frame_col if is_cur else (Color(0.45, 0.82, 0.95, 0.85) if is_hov else Color(0.24, 0.34, 0.44, 0.65))
		draw_rect(tr, bg, true)
		draw_rect(tr, bd, false, 1.4 if is_cur else 1.0)
		draw_string(font, Vector2(tr.position.x, tr.position.y + 18.0), str(CHAPTERS[ti]["tab"]), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 11, Color(1.0, 0.86, 0.56) if is_cur else Color(0.76, 0.86, 0.92))

	var body_top := tab_y + tab_h + 10.0
	draw_line(Vector2(px + 18.0, body_top), Vector2(px + pw - 18.0, body_top), Color(frame_col.r, frame_col.g, frame_col.b, 0.35), 1.0)

	var foot_y := py + ph - 40.0
	var clip_top := body_top + 6.0
	var clip_h := maxf(80.0, foot_y - 12.0 - clip_top)
	var content_w := pw - 54.0
	if absf(_last_layout_w - content_w) > 0.5 or _layout_cache.is_empty():
		_rebuild_content_layout(content_w)

	_max_scroll = maxf(0.0, _total_content_h - clip_h)
	_scroll_y = clampf(_scroll_y, 0.0, _max_scroll)
	_target_scroll_y = clampf(_target_scroll_y, 0.0, _max_scroll)

	if _viewport_clip != null:
		_viewport_clip.position = Vector2(px + 18.0, clip_top)
		_viewport_clip.size = Vector2(content_w, clip_h)
	if _content_canvas != null:
		_content_canvas.position = Vector2(0.0, -_scroll_y)
		_content_canvas.size = Vector2(content_w, _total_content_h)
		_content_canvas.queue_redraw()

	# Vertical Scrollbar on right edge of viewport
	var track_x := px + pw - 26.0
	_scroll_track_rect = Rect2(track_x, clip_top + 4.0, 8.0, maxf(24.0, clip_h - 8.0))
	draw_rect(_scroll_track_rect, Color(0.08, 0.12, 0.18, 0.85), true)
	draw_rect(_scroll_track_rect, Color(0.28, 0.50, 0.64, 0.45), false, 1.0)
	if _max_scroll > 0.0:
		var thumb_frac := clampf(clip_h / maxf(clip_h, _total_content_h), 0.12, 1.0)
		var thumb_h := maxf(26.0, _scroll_track_rect.size.y * thumb_frac)
		var scroll_frac := _scroll_y / _max_scroll
		var thumb_y := _scroll_track_rect.position.y + scroll_frac * (_scroll_track_rect.size.y - thumb_h)
		_scroll_thumb_rect = Rect2(track_x, thumb_y, 8.0, thumb_h)
		draw_rect(_scroll_thumb_rect, frame_col if _dragging_thumb else Color(0.45, 0.86, 0.96, 0.90), true)
	else:
		_scroll_thumb_rect = _scroll_track_rect

	# Footer nav
	draw_line(Vector2(px + 18.0, foot_y - 8.0), Vector2(px + pw - 18.0, foot_y - 8.0), Color(frame_col.r, frame_col.g, frame_col.b, 0.25), 1.0)
	_prev_rect = Rect2(px + 20.0, foot_y, 112.0, 26.0)
	_next_rect = Rect2(px + pw - 132.0, foot_y, 112.0, 26.0)
	draw_rect(_prev_rect, Color(0.12, 0.20, 0.28, 0.94) if _hover_prev else Color(0.07, 0.11, 0.16, 0.92), true)
	draw_rect(_prev_rect, Color(0.45, 0.85, 0.96) if _hover_prev else Color(0.28, 0.50, 0.64, 0.72), false, 1.1)
	draw_string(font, Vector2(_prev_rect.position.x, _prev_rect.position.y + 18.0), "< PREV [A]", HORIZONTAL_ALIGNMENT_CENTER, _prev_rect.size.x, 11, Color(0.86, 0.94, 0.98))

	draw_rect(_next_rect, Color(0.12, 0.20, 0.28, 0.94) if _hover_next else Color(0.07, 0.11, 0.16, 0.92), true)
	draw_rect(_next_rect, Color(0.45, 0.85, 0.96) if _hover_next else Color(0.28, 0.50, 0.64, 0.72), false, 1.1)
	draw_string(font, Vector2(_next_rect.position.x, _next_rect.position.y + 18.0), "NEXT [D] >", HORIZONTAL_ALIGNMENT_CENTER, _next_rect.size.x, 11, Color(0.86, 0.94, 0.98))

	draw_string(font, Vector2(px + 138.0, foot_y + 18.0), "Mouse Wheel / W-S: Scroll  |  [ESC] or [E]: Close  |  [G]: Drop", HORIZONTAL_ALIGNMENT_CENTER, pw - 276.0, 11, Color(0.68, 0.78, 0.86))


func _wrap_text(font: Font, text: String, font_size: int, max_width: float) -> Array[String]:
	var lines: Array[String] = []
	var cur := ""
	for word in text.split(" ", false):
		var cand := word if cur.is_empty() else (cur + " " + word)
		if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
			cur = cand
		else:
			if not cur.is_empty():
				lines.append(cur)
			cur = word
	if not cur.is_empty():
		lines.append(cur)
	return lines
