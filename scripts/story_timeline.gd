extends Control
## Custom interactive broadcast telemetry scrubber.
##
## In Broadcast mode, renders a progressive dual-core integrity & territory
## silhouette from tick 0 through the last completed tick (preserving live
## suspense on first watch) alongside turning-point diamond markers. Clicking
## or dragging seeks smoothly to any tick.
##
## In Agent A mode, renders ONLY the public tick_limit span and Agent A's own
## delivered turning-point ticks up to the current tick — never opponent curves,
## match length, or Broadcast turning points.

signal seek_requested(tick: int)

const BroadcastTelemetry := preload("res://scripts/broadcast_telemetry.gd")

const BG := Color("#0a0f1a")
const BORDER := Color("#1f2c42")
const TRACK_BG := Color("#121a2a")
const TRACK_PLAYED := Color("#20324d")
const PLAYHEAD := Color("#f2f7ff")
const AGENT_CYAN := Color("#38c9ff")

var perspective := "broadcast"
var current_tick := 0
var max_value := 100
var _series_tick := -1
var _telemetry: BroadcastTelemetry = null
var _story_chips: Array = []  # strictly <= current index!
var _dragging := false
var _hover_tick := -1
var _broadcast_buckets: Dictionary = {}
var _bucket_count := 0
var _bucket_width := -1.0


func _init() -> void:
	custom_minimum_size = Vector2(0, 44)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_broadcast_state(tick: int, completed_tick: int, max_tick: int, telemetry: BroadcastTelemetry, story_chips: Array) -> void:
	var tick_max := maxi(1, max_tick)
	# For one telemetry instance, the visible story is a prefix of immutable points.
	if perspective == "broadcast" and current_tick == tick and _series_tick == completed_tick \
			and max_value == tick_max and _telemetry == telemetry and _story_chips.size() == story_chips.size():
		return
	if perspective != "broadcast":
		_reset_pointer()
	if _telemetry != telemetry or max_value != tick_max or tick < current_tick or story_chips.size() < _bucket_count:
		_reset_buckets()
	perspective = "broadcast"
	current_tick = tick
	_series_tick = completed_tick
	max_value = tick_max
	_telemetry = telemetry
	_story_chips = story_chips
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func set_agent_state(tick: int, tick_limit: int, agent_tps: Array) -> void:
	var tick_max := maxi(1, tick_limit)
	if perspective == "agent_a" and mouse_filter == Control.MOUSE_FILTER_STOP \
			and current_tick == tick and max_value == tick_max and _story_chips == agent_tps:
		return
	if perspective != "agent_a":
		_reset_pointer()
		_reset_buckets()
	perspective = "agent_a"
	current_tick = tick
	_series_tick = -1
	max_value = tick_max
	_telemetry = null
	_story_chips = agent_tps
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func clear_state() -> void:
	_telemetry = null
	_story_chips = []
	current_tick = 0
	_series_tick = -1
	max_value = 1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_pointer()
	_reset_buckets()
	queue_redraw()


func _reset_pointer() -> void:
	_dragging = false
	_hover_tick = -1


func _reset_buckets() -> void:
	_broadcast_buckets.clear()
	_bucket_count = 0


func _track_rect() -> Rect2:
	return Rect2(14.0, 8.0, maxf(20.0, size.x - 28.0), maxf(16.0, size.y - 16.0))


func _tick_from_x(x: float) -> int:
	var r := _track_rect()
	var u := clampf((x - r.position.x) / maxf(1.0, r.size.x), 0.0, 1.0)
	return int(round(u * float(max_value)))


func _x_for_tick(t: int, r: Rect2) -> float:
	return r.position.x + r.size.x * clampf(float(t) / float(maxi(1, max_value)), 0.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			seek_requested.emit(_tick_from_x(event.position.x))
		else:
			_dragging = false
		accept_event()
	elif event is InputEventMouseMotion:
		_hover_tick = _tick_from_x(event.position.x)
		if _dragging:
			seek_requested.emit(_hover_tick)
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_tick = -1
		queue_redraw()


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, BG)
	draw_rect(full, BORDER, false, 1.0)
	var r := _track_rect()
	draw_rect(r, TRACK_BG)

	var head_x := _x_for_tick(current_tick, r)
	var played_w := maxf(0.0, head_x - r.position.x)
	draw_rect(Rect2(r.position, Vector2(played_w, r.size.y)), Color(TRACK_PLAYED, 0.55))

	if perspective == "broadcast" and _telemetry != null:
		_draw_broadcast_curves(r)
	else:
		_draw_agent_bar(r, head_x)

	# Turning-point diamond markers strictly up to current_tick, priority-deduplicated by pixel bucket.
	var bucket_best := _turning_point_buckets(r)
	for bucket in bucket_best:
		var b: Dictionary = bucket_best[bucket]
		var px := float(b["px"])
		var col: Color = b["accent"]
		var cy := r.position.y + r.size.y * 0.5
		var d := 4.5
		var pts := PackedVector2Array([
			Vector2(px, cy - d), Vector2(px + d, cy), Vector2(px, cy + d), Vector2(px - d, cy),
		])
		draw_colored_polygon(pts, col)
		pts.append(pts[0])
		draw_polyline(pts, Color(0.05, 0.07, 0.12, 0.9), 1.0)

	# Subtle tick ruler notches.
	var step := 1 if max_value <= 20 else (5 if max_value <= 60 else (20 if max_value <= 200 else 100))
	var t := 0
	while t <= max_value:
		var nx := _x_for_tick(t, r)
		draw_line(Vector2(nx, r.position.y + r.size.y - 4.0), Vector2(nx, r.position.y + r.size.y), Color(1, 1, 1, 0.14), 1.0)
		t += step

	# Hover indicator & tooltip.
	if _hover_tick >= 0:
		var hx := _x_for_tick(_hover_tick, r)
		draw_line(Vector2(hx, r.position.y), Vector2(hx, r.position.y + r.size.y), Color(1, 1, 1, 0.35), 1.0)
		var font := ThemeDB.fallback_font
		var h_label := "T%d" % _hover_tick
		var h_size := font.get_string_size(h_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var bx := clampf(hx - h_size.x * 0.5 - 5.0, r.position.x, r.position.x + r.size.x - h_size.x - 10.0)
		draw_rect(Rect2(Vector2(bx, 1.0), Vector2(h_size.x + 10.0, 15.0)), Color("#162236"))
		draw_string(font, Vector2(bx + 5.0, 12.0), h_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#dce8ff"))

	# Playhead needle + jewel cap.
	draw_line(Vector2(head_x, r.position.y - 3.0), Vector2(head_x, r.position.y + r.size.y + 3.0), PLAYHEAD, 2.2)
	var cap := PackedVector2Array([
		Vector2(head_x - 5.0, r.position.y - 4.0),
		Vector2(head_x + 5.0, r.position.y - 4.0),
		Vector2(head_x, r.position.y + 3.0),
	])
	draw_colored_polygon(cap, AGENT_CYAN if perspective == "agent_a" else PLAYHEAD)


func _turning_point_buckets(r: Rect2) -> Dictionary:
	if perspective == "agent_a":
		var receipt_buckets := {}
		_add_buckets(receipt_buckets, 0, r)
		return receipt_buckets
	if _bucket_width != r.size.x:
		_reset_buckets()
		_bucket_width = r.size.x
	# Playback only appends to the visible prefix. Rewind and layout changes
	# discard the bounded set of pixel buckets and rebuild it at the new point.
	_bucket_count = _add_buckets(_broadcast_buckets, _bucket_count, r)
	return _broadcast_buckets


func _add_buckets(buckets: Dictionary, start: int, r: Rect2) -> int:
	for i in range(start, _story_chips.size()):
		var chip: Dictionary = _story_chips[i]
		var ct := int(chip["t"])
		if ct > current_tick:
			return i
		var px := _x_for_tick(ct, r)
		var bucket := int(round(px / 14.0))
		var prio := int(chip.get("prio", 1))
		if not buckets.has(bucket) or prio >= int(buckets[bucket]["prio"]):
			buckets[bucket] = {"px": px, "prio": prio, "accent": chip.get("accent", BroadcastTelemetry.COLOR_GOLD)}
	return _story_chips.size()


func _draw_broadcast_curves(r: Rect2) -> void:
	var upto := mini(_series_tick, _telemetry.tick_core.size() - 1)
	if upto < 0:
		return
	var mid_y := r.position.y + r.size.y * 0.5
	draw_line(Vector2(r.position.x, mid_y), Vector2(r.position.x + r.size.x, mid_y), Color(1, 1, 1, 0.08), 1.0)

	# Progressive momentum wash strictly up to current_tick (safe against zero-area or bowtie quads).
	var sample_step := maxi(1, int(ceil(float(maxi(1, upto)) / 180.0)))
	if upto >= 1:
		var col_a: Color = _telemetry.profiles[0]["palette"]["primary"]
		var col_b: Color = _telemetry.profiles[1]["palette"]["primary"]
		var wash_points := PackedVector2Array()
		var wash_colors := PackedColorArray()
		var wash_indices := PackedInt32Array()
		var t := 0
		while t < upto:
			var nt := mini(upto, t + sample_step)
			var x0 := _x_for_tick(t, r)
			var x1 := _x_for_tick(nt, r)
			var m0 := _telemetry.tick_momentum[t]
			var m1 := _telemetry.tick_momentum[nt]
			if x1 - x0 >= 0.5 and (absf(m0) > 0.015 or absf(m1) > 0.015):
				var y0 := mid_y - m0 * (r.size.y * 0.42)
				var y1 := mid_y - m1 * (r.size.y * 0.42)
				if m0 * m1 < 0.0:
					var xz := lerpf(x0, x1, absf(m0) / (absf(m0) + absf(m1)))
					if absf(xz - x0) >= 0.5 and absf(y0 - mid_y) >= 0.5:
						_append_wash(PackedVector2Array([Vector2(x0, mid_y), Vector2(x0, y0), Vector2(xz, mid_y)]), Color(col_a if m0 > 0.0 else col_b, 0.22), wash_points, wash_colors, wash_indices)
					if absf(x1 - xz) >= 0.5 and absf(y1 - mid_y) >= 0.5:
						_append_wash(PackedVector2Array([Vector2(xz, mid_y), Vector2(x1, y1), Vector2(x1, mid_y)]), Color(col_a if m1 > 0.0 else col_b, 0.22), wash_points, wash_colors, wash_indices)
				else:
					var fill_col := col_a if (m0 + m1) >= 0.0 else col_b
					var poly := PackedVector2Array()
					if absf(y0 - mid_y) < 0.5:
						poly = PackedVector2Array([Vector2(x0, mid_y), Vector2(x1, y1), Vector2(x1, mid_y)])
					elif absf(y1 - mid_y) < 0.5:
						poly = PackedVector2Array([Vector2(x0, mid_y), Vector2(x0, y0), Vector2(x1, mid_y)])
					else:
						poly = PackedVector2Array([Vector2(x0, mid_y), Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, mid_y)])
					_append_wash(poly, Color(fill_col, 0.22), wash_points, wash_colors, wash_indices)
			t = nt
		if not wash_indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), wash_indices, wash_points, wash_colors)

	# Progressive dual-core integrity lines (A and B) strictly up to current_tick.
	for e in mini(2, _telemetry.profiles.size()):
		var col: Color = _telemetry.profiles[e]["palette"]["primary"]
		var c_size := maxf(1.0, float(_telemetry.profiles[e]["core_size"]))
		var pts := PackedVector2Array()
		var t := 0
		while t <= upto:
			var held := float((_telemetry.tick_core[t] as PackedInt32Array)[e]) / c_size
			var y := r.position.y + r.size.y - 3.0 - held * (r.size.y - 6.0)
			pts.append(Vector2(_x_for_tick(t, r), y))
			if t == upto:
				break
			t = mini(upto, t + sample_step)
		if pts.size() >= 2:
			draw_polyline(pts, Color(col, 0.9), 2.0, true)
		elif pts.size() == 1:
			draw_circle(pts[0], 2.5, col)


func _append_wash(polygon: PackedVector2Array, color: Color, points: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	# Use the same triangulation as draw_colored_polygon. The momentum samples
	# keep their exact bounds and blending order in a single canvas command.
	var offset := points.size()
	for index in Geometry2D.triangulate_polygon(polygon):
		indices.append(offset + index)
	points.append_array(polygon)
	for vertex in polygon.size():
		colors.append(color)


func _draw_agent_bar(r: Rect2, head_x: float) -> void:
	var cy := r.position.y + r.size.y * 0.5
	draw_line(Vector2(r.position.x, cy), Vector2(r.position.x + r.size.x, cy), Color(AGENT_CYAN, 0.16), 3.0)
	draw_line(Vector2(r.position.x, cy), Vector2(head_x, cy), Color(AGENT_CYAN, 0.72), 3.0)
