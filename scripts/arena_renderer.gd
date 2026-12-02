extends RefCounted
## High-craft Arena Broadcast & Agent A Blind-Cockpit visual renderer.
##
## Stateless drawing module invoked by RingView when presentation_style == "arena"
## and rendering_mode == "filled_arcs". Never caches Broadcast state across
## perspective switches; Agent A rendering receives strictly Agent A state alone.

const BroadcastTelemetry := preload("res://scripts/broadcast_telemetry.gd")

const BG_BROADCAST := Color("#070b14")
const BG_AGENT := Color("#050a11")
const VAULT_UNOWNED := Color("#111726")
const VAULT_UNKNOWN := Color("#0c1421")
const BEZEL_OUTER := Color("#2a3a54")
const BEZEL_INNER := Color("#1b263b")
const GRID_LINE := Color("#152033")
const TEXT_BRIGHT := Color("#eef5ff")
const TEXT_SUB := Color("#8aa1be")
const GOLD := Color("#ffd166")
const CRIMSON := Color("#ff4655")
const RECOVERY := Color("#7bf2c3")
const AGENT_CYAN := Color("#38c9ff")
const AGE_ALPHA: Array[float] = [1.0, 0.52, 0.26]

# Broadcast wing cards. The Squad Roster sizes both entrant cards to the larger
# squad (squads of 3 or fewer keep the 224 px card) and shows each process's
# recorded activity; see roster_geometry and roster_card_model.
const CARD_TOP := 14.0
const CARD_H := 224.0
const ROSTER_TOP := 132.0  # first roster row, below the card top
const ROW_PITCH := 26.0
const ROW_H := 22.0
const COMPACT_PITCH := 20.0
const COMPACT_ROW_H := 17.0
const ROW_BOTTOM_PAD := 8.0  # a row ends at least 8 px above the card edge
const FEED_MIN := 120.0
const FEED_MAX := 214.0
const FEED_COMFORT := 192.0  # the feed still shows its 6 turning points
const WING_GAP := 8.0
const STANDARD_ROWS := 3  # rows of the 224 px card


static func _alpha(age: int) -> float:
	return AGE_ALPHA[clampi(age, 0, AGE_ALPHA.size() - 1)]


static func _angle(cell: float, arena_size: int) -> float:
	return -PI / 2.0 + TAU * cell / float(arena_size)


static func _at(center: Vector2, radius: float, cell: float, arena_size: int) -> Vector2:
	return center + Vector2.from_angle(_angle(cell, arena_size)) * radius


static func _span_arc(canvas: CanvasItem, center: Vector2, radius: float, from_cell: float, to_cell: float, arena_size: int, color: Color, width: float) -> void:
	var span := absf(to_cell - from_cell)
	var pts := maxi(4, int(ceil(span / 1.5)))
	canvas.draw_arc(center, radius, _angle(from_cell, arena_size), _angle(to_cell, arena_size), pts, color, width, true)


static func _dashed_arc(canvas: CanvasItem, center: Vector2, radius: float, from_cell: float, to_cell: float, arena_size: int, color: Color, width: float) -> void:
	var c := from_cell
	while c < to_cell:
		_span_arc(canvas, center, radius, c, minf(c + 3.0, to_cell), arena_size, color, width)
		c += 5.2


static func _dashed_line(canvas: CanvasItem, start: Vector2, end: Vector2, color: Color, width: float) -> void:
	var delta := end - start
	var total := delta.length()
	if total <= 1.0:
		return
	var dir := delta / total
	var pos := 0.0
	while pos < total:
		var seg_end := minf(pos + 7.5, total)
		canvas.draw_line(start + dir * pos, start + dir * seg_end, color, width, true)
		pos += 12.5


static func _bezier_chord(canvas: CanvasItem, start: Vector2, ctrl: Vector2, end: Vector2, color: Color, width: float, steps: int = 16) -> void:
	var pts := PackedVector2Array()
	pts.resize(steps + 1)
	for k in range(steps + 1):
		var u := float(k) / float(steps)
		var inv := 1.0 - u
		pts[k] = inv * inv * start + 2.0 * inv * u * ctrl + u * u * end
	canvas.draw_polyline(pts, color, width, true)


static func _draw_sector_fan(canvas: CanvasItem, center: Vector2, inner_r: float, outer_r: float, from_cell: float, to_cell: float, arena_size: int, color: Color) -> void:
	var span := absf(to_cell - from_cell)
	var steps := maxi(6, int(ceil(span / 2.2)))
	var pts := PackedVector2Array()
	for k in range(steps + 1):
		pts.append(_at(center, outer_r, lerpf(from_cell, to_cell, float(k) / float(steps)), arena_size))
	for k in range(steps, -1, -1):
		pts.append(_at(center, inner_r, lerpf(from_cell, to_cell, float(k) / float(steps)), arena_size))
	canvas.draw_colored_polygon(pts, color)


static func _draw_role_vessel(canvas: CanvasItem, center: Vector2, radius: float, cell: float, arena_size: int, role: String, color: Color, style: String) -> void:
	var ang := _angle(cell + 0.5, arena_size)
	var outward := Vector2.from_angle(ang)
	var inward := -outward
	var side := outward.orthogonal()
	var tip := center + outward * radius
	var mid := tip + outward * 9.0
	var filled := style == "active"
	var draw_col := color.darkened(0.65) if style == "eliminated" else color
	var pts := PackedVector2Array()
	match role:
		"recon":
			# Swept-wing scout chevron with forward radar notch.
			pts = PackedVector2Array([
				tip - outward * 1.5,
				mid + outward * 7.0 + side * 9.5,
				mid + outward * 2.5,
				mid + outward * 7.0 - side * 9.5,
			])
		"striker":
			# Aggressive twin-fin spearhead pointing into the ring.
			pts = PackedVector2Array([
				tip - outward * 2.5,
				mid + side * 7.5,
				mid + outward * 8.5 + side * 3.5,
				mid + outward * 5.0,
				mid + outward * 8.5 - side * 3.5,
				mid - side * 7.5,
			])
		"warden":
			# Fortified hexagonal bastion shield.
			pts = PackedVector2Array([
				tip,
				mid - outward * 2.0 + side * 8.0,
				mid + outward * 5.0 + side * 7.5,
				mid + outward * 9.0,
				mid + outward * 5.0 - side * 7.5,
				mid - outward * 2.0 - side * 8.0,
			])
		_:
			# Crisp diamond hull.
			pts = PackedVector2Array([
				tip - outward * 1.5,
				mid + side * 7.5,
				mid + outward * 8.5,
				mid - side * 7.5,
			])
	# Dark halo backing for sharp legibility over effects.
	var outline := pts.duplicate()
	outline.append(pts[0])
	canvas.draw_polyline(outline, Color(0.03, 0.05, 0.09, 0.92), 4.5, true)
	if filled:
		canvas.draw_colored_polygon(pts, draw_col)
		canvas.draw_polyline(outline, draw_col.lightened(0.42), 1.6, true)
		canvas.draw_circle(mid + inward * 1.5, 2.3, Color(1, 1, 1, 0.85))
	else:
		canvas.draw_colored_polygon(pts, Color(draw_col, 0.14))
		canvas.draw_polyline(outline, draw_col, 2.0, true)
	if style == "disrupted":
		# Crackling disruption warning ring + jagged spark ticks.
		canvas.draw_arc(mid, 12.5, 0.0, TAU, 16, Color(CRIMSON, 0.85), 1.6, true)
		for k in 6:
			var d := Vector2.from_angle(ang + TAU * float(k) / 6.0)
			canvas.draw_line(mid + d * 10.5, mid + d * 15.5, Color(GOLD, 0.9), 1.5, true)
	elif style == "eliminated":
		var c_half := 7.0
		canvas.draw_line(mid + Vector2(-c_half, -c_half), mid + Vector2(c_half, c_half), Color(0.85, 0.85, 0.9, 0.8), 2.0, true)
		canvas.draw_line(mid + Vector2(-c_half, c_half), mid + Vector2(c_half, -c_half), Color(0.85, 0.85, 0.9, 0.8), 2.0, true)


static func _draw_reticle(canvas: CanvasItem, at: Vector2, half: float, color: Color, width: float = 2.0) -> void:
	var arm := half * 0.45
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := at + Vector2(sx * half, sy * half)
			canvas.draw_line(corner, corner + Vector2(-sx * arm, 0.0), color, width, true)
			canvas.draw_line(corner, corner + Vector2(0.0, -sy * arm), color, width, true)


static func _draw_diamond(canvas: CanvasItem, at: Vector2, half: float, color: Color, filled: bool) -> void:
	var pts := PackedVector2Array([
		at + Vector2(0.0, -half),
		at + Vector2(half, 0.0),
		at + Vector2(0.0, half),
		at + Vector2(-half, 0.0),
	])
	if filled:
		canvas.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	canvas.draw_polyline(pts, color.lightened(0.35) if filled else color, 2.0, true)


static func _draw_pill(canvas: CanvasItem, rect: Rect2, fill: Color, border: Color, border_w: float = 1.0) -> void:
	canvas.draw_rect(rect, fill)
	if border.a > 0.0:
		canvas.draw_rect(rect, border, false, border_w)


## Places a label box near `ideal_center` inside `bounds` without intersecting any
## rectangle in `placed`. Nudges radially outward, tangentially, or vertically.
static func _place_label(ideal_center: Vector2, box_size: Vector2, outward: Vector2, bounds: Rect2, placed: Array) -> Rect2:
	var dir := outward.normalized() if outward.length_squared() > 0.001 else Vector2(0.0, -1.0)
	var tang := dir.orthogonal()
	var offsets: Array[Vector2] = [
		Vector2.ZERO,
		dir * 16.0,
		tang * (box_size.x * 0.55 + 8.0),
		-tang * (box_size.x * 0.55 + 8.0),
		dir * 32.0,
		Vector2(0.0, -18.0),
		Vector2(0.0, 18.0),
		dir * 18.0 + tang * (box_size.x * 0.6 + 8.0),
		dir * 18.0 - tang * (box_size.x * 0.6 + 8.0),
		Vector2(0.0, -34.0),
		Vector2(0.0, 34.0),
		tang * (box_size.x + 14.0),
		-tang * (box_size.x + 14.0),
		dir * 48.0,
	]
	var fallback := Rect2()
	for idx in offsets.size():
		var c := ideal_center + offsets[idx]
		var rx := clampf(c.x - box_size.x * 0.5, bounds.position.x, maxf(bounds.position.x, bounds.end.x - box_size.x))
		var ry := clampf(c.y - box_size.y * 0.5, bounds.position.y, maxf(bounds.position.y, bounds.end.y - box_size.y))
		var cand := Rect2(Vector2(rx, ry), box_size)
		if idx == 0:
			fallback = cand
		var padded := cand.grow(2.0)
		var collides := false
		for existing in placed:
			if padded.intersects(existing):
				collides = true
				break
		if not collides:
			placed.append(cand)
			return cand
	placed.append(fallback)
	return fallback


static func _draw_contact_ghost(canvas: CanvasItem, center: Vector2, radius: float, cell: float, arena_size: int, color: Color, stale: bool) -> void:
	var ang := _angle(cell + 0.5, arena_size)
	var outward := Vector2.from_angle(ang)
	var at := center + outward * (radius + 7.0)
	var half := 7.0 if not stale else 5.5
	var pts := PackedVector2Array([
		at + Vector2(0.0, -half),
		at + Vector2(half, 0.0),
		at + Vector2(0.0, half),
		at + Vector2(-half, 0.0),
		at + Vector2(0.0, -half),
	])
	canvas.draw_polyline(pts, Color(0.02, 0.05, 0.09, 0.85), 3.6, true)
	canvas.draw_polyline(pts, color, 1.8 if not stale else 1.3, true)
	if not stale:
		canvas.draw_circle(at, 2.0, color)


# =============================================================================
# BROADCAST ARENA RENDERING
# =============================================================================

static func broadcast_layout(size: Vector2, cam_center: Vector2, cam_zoom: float, compact: bool) -> Dictionary:
	var base_center := size * 0.5
	var base_radius := minf(size.x * (0.30 if compact else 0.28), size.y * 0.345)
	var radius := base_radius * cam_zoom
	var width := clampf(radius * 0.11, 8.0, 26.0)
	var outer_r := radius + width * 0.5
	return {
		"center": base_center + (base_center - cam_center) * (cam_zoom - 1.0),
		"radius": radius,
		"width": width,
		"outer": outer_r,
		"inner": maxf(24.0, outer_r - clampf(radius * 0.19, 28.0, 46.0)),
	}


static func draw_broadcast_geometry(
	canvas: CanvasItem,
	state: Dictionary,
	entrants: Array,
	arena_size: int,
	effects: Dictionary,
	cores: Array,
	snap: Dictionary,
	flashes: Dictionary,
	layout: Dictionary,
	retain_radar: bool
) -> void:
	var profiles: Array = snap.get("profiles", [])
	var tick := int(state["tick"])
	var center: Vector2 = layout["center"]
	var outer_r: float = layout["outer"]
	var inner_r: float = layout["inner"]
	var width: float = layout["width"]

	# Owned territory, capture flashes and the core armor crowns.
	_draw_broadcast_memory(canvas, center, outer_r, inner_r, arena_size, state["owners"], flashes, profiles)
	_draw_broadcast_cores(canvas, center, outer_r, inner_r, width, arena_size, state["owners"], state["alive"], entrants, cores, profiles)

	# 4. Pre-Match Spawn Geometry Vector (Tick 0 / Intro only).
	if tick == 0 and profiles.size() >= 2:
		var p0 := _at(center, inner_r - 6.0, float(profiles[0]["core_center"]), arena_size)
		var p1 := _at(center, inner_r - 6.0, float(profiles[1]["core_center"]), arena_size)
		var close := bool(snap.get("close_spawn", false))
		_dashed_line(canvas, p0, p1, Color(GOLD if close else BEZEL_OUTER, 0.55 if close else 0.4), 1.8)

	if retain_radar and not effects.is_empty():
		_draw_broadcast_senses(canvas, center, layout["radius"], inner_r, outer_r, width, arena_size, effects, profiles, ThemeDB.fallback_font)


static func draw_broadcast_backdrop(canvas: CanvasItem, layout: Dictionary, snap: Dictionary, arena_size: int) -> void:
	var center: Vector2 = layout["center"]
	var outer_r: float = layout["outer"]
	var inner_r: float = layout["inner"]
	_draw_arena_atmosphere(canvas, center, outer_r, inner_r, snap["tension"], snap["momentum"], snap["profiles"], snap["at_end"])
	_draw_orbital_bezel_geometry(canvas, center, outer_r, inner_r, arena_size, BEZEL_OUTER)


static func draw_broadcast_ruler(canvas: CanvasItem, layout: Dictionary, shake: Vector2, arena_size: int) -> void:
	_draw_orbital_bezel_labels(canvas, layout["center"] + shake, layout["outer"] + 3.0, arena_size, ThemeDB.fallback_font)


static func radar_has_text(effects: Dictionary) -> bool:
	for sense in effects.get("senses", []):
		if sense["state"] == "delivered" and int(sense["age"]) == 0 and not (sense["sensed"] as Array).is_empty():
			var kind := String(sense.get("sense_kind", ""))
			if kind == "first_contact" or kind == "reacquire":
				return true
	return false


static func draw_broadcast_foreground(
	canvas: Control, size: Vector2, state: Dictionary, entrants: Array, arena_size: int,
	banner: String, effects: Dictionary, cores: Array, snap: Dictionary, layout: Dictionary,
	shake: Vector2, intro_progress: float, wing_w: float, retain_radar: bool, highlight: Array = []
) -> void:
	var font := ThemeDB.fallback_font
	var profiles: Array = snap.get("profiles", [])
	var center: Vector2 = layout["center"] + shake
	var outer_r: float = layout["outer"]
	var inner_r: float = layout["inner"]
	var width: float = layout["width"]
	var wide_wings := wing_w > 0.0
	var label_bounds := Rect2(wing_w + 22.0 if wide_wings else 8.0, 6.0, maxf(120.0, size.x - (wing_w * 2.0 + 44.0 if wide_wings else 16.0)), maxf(80.0, size.y - 12.0))
	var placed_labels: Array = []
	if not effects.is_empty():
		var radius: float = layout["radius"]
		if not retain_radar:
			_draw_broadcast_senses(canvas, center, radius, inner_r, outer_r, width, arena_size, effects, profiles, font)
		_draw_broadcast_actions(canvas, center, radius, inner_r, outer_r, width, arena_size, effects, profiles, font, label_bounds, placed_labels)

	# 6. Process Vessels + Anti-Collision Grouped Callsign Tags + Disruption Bursts.
	_draw_broadcast_processes(canvas, center, outer_r, width, arena_size, snap.get("processes", []), effects, profiles, font, label_bounds, placed_labels, highlight)

	# 6b. Core Fortress Callout Tags (placed after combat/process labels so nothing collides).
	for spec in _draw_broadcast_cores(null, center, outer_r, inner_r, width, arena_size, state["owners"], state["alive"], entrants, cores, profiles):
		var tag := String(spec["tag"])
		var t_sz := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var box_sz := Vector2(t_sz.x + 10.0, 15.0)
		var box := _place_label(spec["ideal"], box_sz, spec["outward"], label_bounds, placed_labels)
		_draw_pill(canvas, box, Color("#0a101d", 0.9), Color(spec["border"], 0.85), 1.2)
		canvas.draw_string(font, box.position + Vector2(5.0, 11.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, spec["text_col"])

	# 7. Center Vault Hub (Momentum Halo, Pre-Match Card, Live Callout Stinger, or Victory Ceremony).
	_draw_broadcast_center_hub(canvas, center, inner_r, width, snap, banner, intro_progress, font)


static func _draw_arena_atmosphere(canvas: CanvasItem, center: Vector2, outer_r: float, inner_r: float, tension: float, mom: float, profiles: Array, at_end: bool) -> void:
	# Subtle concentric studio lighting behind the memory vault.
	var glow_col := Color("#162947")
	if tension >= 0.78:
		glow_col = CRIMSON.lerp(GOLD, 0.2)
	elif profiles.size() >= 2 and absf(mom) > 0.12:
		glow_col = (profiles[0]["palette"]["glow"] if mom > 0.0 else profiles[1]["palette"]["glow"])
	var intensity := 0.09 + tension * 0.10 if not at_end else 0.14
	for step in range(4, 0, -1):
		var frac := float(step) / 4.0
		canvas.draw_circle(center, outer_r * (0.95 + frac * 0.42), Color(glow_col, intensity * (1.0 - frac * 0.72)))
	# Subtle interior vault shadow disc so foreground arcs pop cleanly.
	canvas.draw_circle(center, inner_r, Color("#060a13"))
	# Concentric range rings inside the vault.
	for ring_frac in [0.38, 0.62, 0.84]:
		canvas.draw_arc(center, inner_r * ring_frac, 0.0, TAU, 96, Color(GRID_LINE, 0.7), 1.0, true)
	# Subtle crosshairs.
	for k in 4:
		var ang := float(k) * PI * 0.5
		var d := Vector2.from_angle(ang)
		canvas.draw_line(center + d * (inner_r * 0.38), center + d * (inner_r * 0.96), Color(GRID_LINE, 0.45), 1.0, true)


static func _draw_orbital_bezel(canvas: CanvasItem, center: Vector2, outer_r: float, inner_r: float, arena_size: int, font: Font, is_agent: bool) -> void:
	var bezel := Color("#1a3c52") if is_agent else BEZEL_OUTER
	_draw_orbital_bezel_geometry(canvas, center, outer_r, inner_r, arena_size, bezel)
	_draw_orbital_bezel_labels(canvas, center, outer_r + 3.0, arena_size, font)


static func _draw_orbital_bezel_geometry(canvas: CanvasItem, center: Vector2, outer_r: float, inner_r: float, arena_size: int, bezel: Color) -> void:
	var ruler_r := outer_r + 3.0
	canvas.draw_arc(center, outer_r, 0.0, TAU, 160, bezel, 1.5, true)
	canvas.draw_arc(center, inner_r, 0.0, TAU, 144, Color(bezel, 0.55), 1.2, true)
	# 64 fine perimeter ticks and 8 cardinal address labels.
	var step := maxi(1, arena_size / 64)
	var label_step := maxi(1, arena_size / 8)
	var ticks := PackedVector2Array()
	for cell in range(0, arena_size, step):
		var major := (cell % label_step) == 0
		var p0 := _at(center, ruler_r, float(cell), arena_size)
		var p1 := _at(center, ruler_r + (7.0 if major else 3.5), float(cell), arena_size)
		ticks.append(p0)
		ticks.append(p1)
	canvas.draw_multiline(ticks, Color(bezel, 0.65), 1.0)


static func _draw_orbital_bezel_labels(canvas: CanvasItem, center: Vector2, ruler_r: float, arena_size: int, font: Font) -> void:
	var label_step := maxi(1, arena_size / 8)
	for cell in range(0, arena_size, label_step):
		var lbl := str(cell)
		var l_pos := _at(center, ruler_r + 17.0, float(cell), arena_size)
		var l_sz := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		canvas.draw_string(font, l_pos - Vector2(l_sz.x * 0.5, -3.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(TEXT_SUB, 0.48))


static func _draw_broadcast_memory(canvas: CanvasItem, center: Vector2, outer_r: float, inner_r: float, arena_size: int, owners: PackedInt32Array, flashes: Dictionary, profiles: Array) -> void:
	# Base unowned memory ring band (single smooth annulus fill via contiguous run loop).
	var band_mid := (outer_r + inner_r) * 0.5
	var band_w := outer_r - inner_r
	canvas.draw_arc(center, band_mid, 0.0, TAU, 160, VAULT_UNOWNED, band_w, false)

	# Draw contiguous owned territory runs + individual bright flash cells.
	var cell := 0
	while cell < arena_size:
		var code := owners[cell]
		if code < 0:
			cell += 1
			continue
		var run_start := cell
		while cell < arena_size and owners[cell] == code:
			cell += 1
		var run_end := cell
		var pal: Dictionary = profiles[code % profiles.size()]["palette"] if not profiles.is_empty() else BroadcastTelemetry.TEAM_PALETTES[code % BroadcastTelemetry.TEAM_PALETTES.size()]
		var terr_col: Color = pal["territory"]
		var edge_col: Color = pal["primary"]
		# Filled territory ribbon.
		_draw_sector_fan(canvas, center, inner_r + 1.0, outer_r - 1.0, float(run_start), float(run_end), arena_size, terr_col)
		# Luminous inner energy rim & crisp outer frontier highlight.
		_span_arc(canvas, center, inner_r + 2.5, float(run_start), float(run_end), arena_size, Color(edge_col, 0.85), 2.5)
		_span_arc(canvas, center, outer_r - 2.0, float(run_start), float(run_end), arena_size, Color(edge_col, 0.55), 2.0)

	# Fresh ownership capture flashes (exact 3-tick fade from ownership_flashes()).
	for f_cell in flashes:
		var c := int(f_cell)
		if c < 0 or c >= arena_size:
			continue
		var code := owners[c]
		if code < 0:
			continue
		var intensity := float(flashes[f_cell])
		var pal: Dictionary = profiles[code % profiles.size()]["palette"] if not profiles.is_empty() else BroadcastTelemetry.TEAM_PALETTES[code % BroadcastTelemetry.TEAM_PALETTES.size()]
		var bright: Color = (pal["primary"] as Color).lightened(0.45 * intensity)
		_draw_sector_fan(canvas, center, inner_r + 1.0, outer_r - 1.0, float(c), float(c) + 1.0, arena_size, Color(bright, 0.55 + 0.45 * intensity))


static func _draw_broadcast_cores(
	canvas: CanvasItem, center: Vector2, outer_r: float, inner_r: float, width: float,
	arena_size: int, owners: PackedInt32Array, alive: Array, entrants: Array, cores: Array, profiles: Array
) -> Array:
	var crown_r := outer_r + width * 0.55
	var crown_w := clampf(width * 0.46, 5.0, 11.0)
	var tag_specs: Array = []
	for e in entrants.size():
		var pal: Dictionary = profiles[e]["palette"] if e < profiles.size() else BroadcastTelemetry.TEAM_PALETTES[e % BroadcastTelemetry.TEAM_PALETTES.size()]
		var team_col: Color = pal["primary"]
		var is_alive := alive.has(entrants[e]["id"])
		var status: Dictionary = cores[e] if e < cores.size() else {"held": 0, "size": 8, "level": "ok"}
		var level := String(status.get("level", "ok"))
		var core_cells: Array = entrants[e]["core"]
		if core_cells.is_empty():
			continue
		var c_base := float(core_cells[0])
		var c_span := float(core_cells.size())
		var halo_col := CRIMSON if level == "critical" else (team_col.darkened(0.6) if not is_alive else team_col)
		if canvas != null:
			_span_arc(canvas, center, crown_r, c_base - 0.8, c_base + c_span + 0.8, arena_size, Color(halo_col, 0.25 if is_alive else 0.1), crown_w + 8.0)
			for cell in core_cells:
				var c := int(cell)
				var held := owners[c] == e
				var cell_col := team_col if held else (Color("#27161c") if owners[c] < 0 else (profiles[owners[c] % profiles.size()]["palette"]["primary"] as Color).darkened(0.45))
				if not is_alive:
					cell_col = cell_col.darkened(0.55)
				_span_arc(canvas, center, crown_r, float(c) + 0.08, float(c) + 0.92, arena_size, cell_col, crown_w)
				if held and is_alive:
					_span_arc(canvas, center, inner_r + 2.5, float(c), float(c) + 1.0, arena_size, Color(pal["bright"], 0.95), 3.5)
			continue
		var mid_cell := c_base + c_span * 0.5
		var outward := Vector2.from_angle(_angle(mid_cell, arena_size))
		var tag := "%s CORE %d/%d" % [entrants[e]["id"], int(status["held"]), int(status["size"])]
		if level == "critical":
			tag += " !"
		elif not is_alive:
			tag = "%s CORE LOST" % entrants[e]["id"]
		tag_specs.append({
			"tag": tag,
			"ideal": _at(center, crown_r + crown_w + 26.0, mid_cell, arena_size),
			"outward": outward,
			"border": halo_col,
			"text_col": CRIMSON if (level == "critical" or not is_alive) else pal["bright"],
		})
	return tag_specs


static func _draw_broadcast_senses(
	canvas: CanvasItem, center: Vector2, radius: float, inner_r: float, outer_r: float, width: float,
	arena_size: int, effects: Dictionary, profiles: Array, font: Font
) -> void:
	for sense in effects.get("senses", []):
		var e := int(sense["entrant"])
		var pal: Dictionary = profiles[e % profiles.size()]["palette"] if not profiles.is_empty() else BroadcastTelemetry.TEAM_PALETTES[e % BroadcastTelemetry.TEAM_PALETTES.size()]
		var col: Color = pal["primary"]
		var c := float(sense["address"])
		var h := float(sense["half_width"]) if int(sense["half_width"]) >= 0 else 0.5
		var delivered: bool = String(sense["state"]) == "delivered"
		var age := int(sense["age"])
		var alpha := _alpha(age)
		var lane := inner_r - 12.0 - 15.0 * float(e)
		var fan_inner := maxf(24.0, lane - 18.0)

		if delivered:
			var positive := not (sense["sensed"] as Array).is_empty()
			var fan_col := Color(GOLD if positive else col, (0.16 if positive else 0.08) * alpha)
			_draw_sector_fan(canvas, center, fan_inner, inner_r - 1.0, c - h, c + h + 1.0, arena_size, fan_col)
			_span_arc(canvas, center, lane, c - h, c + h + 1.0, arena_size, Color(GOLD if positive else col, (0.78 if positive else 0.42) * alpha), 3.0 if positive else 2.0)
		else:
			# Pending radar sweep fan awaiting delivery.
			_draw_sector_fan(canvas, center, fan_inner, inner_r - 1.0, c - h, c + h + 1.0, arena_size, Color(col, 0.11))
			_dashed_arc(canvas, center, lane, c - h, c + h + 1.0, arena_size, Color(col, 0.92), 2.8)

		# Contact pings & gold lock-on brackets for detected anchors.
		var s_kind := String(sense.get("sense_kind", ""))
		var tagged_lock := false
		for anchor in sense["sensed"]:
			var a_cell := float(anchor) + 0.5
			var at := _at(center, lane, a_cell, arena_size)
			if delivered:
				canvas.draw_circle(at, 4.2, Color(Color.WHITE, alpha))
				canvas.draw_arc(at, 7.5, 0.0, TAU, 16, Color(GOLD, 0.85 * alpha), 1.8, true)
				if s_kind == "first_contact" or s_kind == "reacquire":
					_draw_reticle(canvas, at, 11.0, Color(GOLD, alpha), 1.8)
					if age == 0 and not tagged_lock:
						tagged_lock = true
						var l_tag := "LOCK" if s_kind == "first_contact" else "REACQ"
						var l_pos := _at(center, lane - 17.0, a_cell, arena_size)
						var l_sz := font.get_string_size(l_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
						var lb := Rect2(l_pos - Vector2(l_sz.x * 0.5 + 3.0, 6.5), Vector2(l_sz.x + 6.0, 12.0))
						_draw_pill(canvas, lb, Color("#080d18", 0.85 * alpha), Color(GOLD, 0.65 * alpha), 1.0)
						canvas.draw_string(font, lb.position + Vector2(3.0, 9.0), l_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(GOLD, alpha))
			else:
				canvas.draw_arc(at, 4.5, 0.0, TAU, 12, Color(Color.WHITE, 0.85), 1.5, true)

		if bool(sense["current"]) or (delivered and age == 0):
			var sweep_mid := _at(center, lane, c + 0.5, arena_size)
			if delivered:
				var recv := _at(center, outer_r + width * 1.15, float(sense["receiver"]) + 0.5, arena_size)
				canvas.draw_line(sweep_mid, recv, Color(GOLD if not (sense["sensed"] as Array).is_empty() else col, 0.72 * alpha), 1.6, true)
			else:
				var src := _at(center, inner_r - 2.0, float(sense["source"]) + 0.5, arena_size)
				canvas.draw_line(src, sweep_mid, Color(col, 0.55), 1.2, true)


static func _draw_broadcast_actions(
	canvas: Control, center: Vector2, radius: float, inner_r: float, outer_r: float, width: float,
	arena_size: int, effects: Dictionary, profiles: Array, font: Font,
	label_bounds: Rect2, placed_labels: Array
) -> void:
	var decisive: Dictionary = {}
	var read_callouts: Array = []
	for action in effects.get("actions", []):
		var e := int(action["entrant"])
		if e < 0:
			continue
		var pal: Dictionary = profiles[e % profiles.size()]["palette"] if not profiles.is_empty() else BroadcastTelemetry.TEAM_PALETTES[e % BroadcastTelemetry.TEAM_PALETTES.size()]
		var col: Color = pal["primary"]
		var age := int(action["age"])
		var alpha := _alpha(age)
		var current := bool(action["current"])
		var kind := String(action["kind"])
		if action["outcome"] == "refused":
			var r_cell := float(action["address"]) if int(action["address"]) >= 0 else float(action["source"])
			var at := _at(center, radius, r_cell + 0.5, arena_size)
			canvas.draw_line(at + Vector2(-4, -4), at + Vector2(4, 4), Color(col, alpha * 0.7), 1.5, true)
			canvas.draw_line(at + Vector2(-4, 4), at + Vector2(4, -4), Color(col, alpha * 0.7), 1.5, true)
			continue

		if kind == "write":
			var target := float(action["address"]) + 0.5
			var is_core_dmg: bool = String(action["core_change"]) == "damage"
			var is_core_rec: bool = String(action["core_change"]) == "recovery"
			if age == 0:
				var src_p := _at(center, inner_r - 2.0, float(action["source"]) + 0.5, arena_size)
				var dst_p := _at(center, inner_r - 2.0, target, arena_size)
				var chord_mid := (src_p + dst_p) * 0.5
				var ctrl := chord_mid.lerp(center, 0.34)
				var beam_col := CRIMSON.lerp(col, 0.35) if is_core_dmg else (RECOVERY if is_core_rec else col)
				var beam_a := 0.92 if (current or is_core_dmg or is_core_rec) else 0.24
				var beam_w := 2.6 if (current or is_core_dmg or is_core_rec) else 1.15
				if current or is_core_dmg or is_core_rec:
					_bezier_chord(canvas, src_p, ctrl, dst_p, Color(beam_col, beam_a * 0.25), beam_w + 4.0)
				_bezier_chord(canvas, src_p, ctrl, dst_p, Color(beam_col, beam_a), beam_w)
			var hit_at := _at(center, (inner_r + outer_r) * 0.5, target, arena_size)
			if action["outcome"] == "took":
				canvas.draw_circle(hit_at, 4.2, Color(pal["bright"], alpha))
			else:
				canvas.draw_arc(hit_at, 4.2, 0.0, TAU, 12, Color(pal["bright"], alpha * 0.7), 1.4, true)
			if is_core_dmg:
				var ring_at := _at(center, outer_r + width * 0.55, target, arena_size)
				var expand := 1.0 + float(age) * 0.45
				canvas.draw_arc(ring_at, width * 0.58 * expand, 0.0, TAU, 20, Color(CRIMSON, alpha), 2.8 if age == 0 else 1.8, true)
				canvas.draw_arc(ring_at, width * 0.95 * expand, 0.0, TAU, 20, Color(GOLD, alpha * 0.55), 1.5, true)
			elif is_core_rec:
				var ring_at := _at(center, outer_r + width * 0.55, target, arena_size)
				var expand := 1.0 + float(age) * 0.4
				canvas.draw_arc(ring_at, width * 0.55 * expand, 0.0, TAU, 20, Color(RECOVERY, alpha), 2.6, true)
				canvas.draw_arc(ring_at, width * 0.92 * expand, 0.0, TAU, 20, Color(Color.WHITE, alpha * 0.75), 1.8, true)
			if bool(action["decisive"]):
				decisive = action

		elif kind == "read" and bool(action.get("read_discovery", false)):
			var target := float(action["address"]) + 0.5
			var r_kind := String(action.get("read_kind", ""))
			var mark_col: Color = GOLD if r_kind == "enemy_core" else (CRIMSON if r_kind == "own_core_damaged" else pal["bright"])
			if age == 0 and int(action["source"]) >= 0:
				var src_p := _at(center, inner_r - 2.0, float(action["source"]) + 0.5, arena_size)
				var dst_p := _at(center, inner_r - 2.0, target, arena_size)
				_dashed_line(canvas, src_p, dst_p, Color(mark_col, 0.95 if current else 0.55), 2.2 if current else 1.5)
			var at_mid := _at(center, (inner_r + outer_r) * 0.5, target, arena_size)
			_draw_diamond(canvas, at_mid, 8.5, Color(mark_col, alpha), r_kind == "enemy_core")
			_draw_reticle(canvas, at_mid, 14.0, Color(mark_col, alpha * 0.85), 1.8)
			if r_kind == "enemy_core" or r_kind == "own_core_damaged":
				_draw_diamond(canvas, _at(center, outer_r + width * 0.55, target, arena_size), 10.5, Color(mark_col, alpha), false)
			if age <= 1:
				var tag := "CORE FOUND!" if r_kind == "enemy_core" else ("BREACH READ" if r_kind == "own_core_damaged" else "PROBE")
				read_callouts.append([target, tag, mark_col, alpha])

		elif kind == "move":
			var deploy := bool(action.get("deployment", false))
			var m_from := float(action["from"])
			var m_delta := float(action["delta"])
			if m_delta != 0.0:
				var orbit_r := outer_r + width * 1.95
				var start_c := m_from + 0.5
				var end_c := m_from + m_delta + 0.5
				var trail_col := Color(pal["bright"] if deploy else col, alpha * (0.95 if deploy else 0.62))
				_span_arc(canvas, center, orbit_r, minf(start_c, end_c), maxf(start_c, end_c), arena_size, trail_col, (3.4 if deploy else 2.2) if current else (2.4 if deploy else 1.5))
				var tip := _at(center, orbit_r, end_c, arena_size)
				var tan_dir := Vector2.from_angle(_angle(end_c, arena_size) + (PI * 0.5 if m_delta > 0.0 else -PI * 0.5))
				var side := tan_dir.orthogonal() * 4.5
				canvas.draw_colored_polygon(PackedVector2Array([tip + tan_dir * 6.0, tip - tan_dir * 4.0 + side, tip - tan_dir * 4.0 - side]), trail_col)

	# Decisive capture knockout explosion on the ring (highest label priority).
	if not decisive.is_empty():
		var d_cell := float(decisive["address"]) + 0.5
		var d_at := _at(center, outer_r + width * 0.55, d_cell, arena_size)
		canvas.draw_circle(d_at, width * 1.4, Color(CRIMSON, 0.22))
		canvas.draw_arc(d_at, width * 0.95, 0.0, TAU, 28, GOLD, 3.2, true)
		canvas.draw_arc(d_at, width * 1.45, 0.0, TAU, 32, CRIMSON, 2.5, true)
		var tag := "DECISIVE CAPTURE"
		var out_d := Vector2.from_angle(_angle(d_cell, arena_size))
		var tag_at := _at(center, outer_r + width * 2.9, d_cell, arena_size)
		var sz := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var box := _place_label(tag_at, Vector2(sz.x + 14.0, 19.0), out_d, label_bounds, placed_labels)
		_draw_pill(canvas, box, Color("#24090f", 0.94), CRIMSON, 1.8)
		canvas.draw_string(font, box.position + Vector2(7.0, 13.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)

	# Floating crisp READ discovery tags (deduplicated & non-overlapping).
	var seen_read_tags := {}
	for rc in read_callouts:
		var rc_cell := float(rc[0])
		var txt := String(rc[1])
		# Keep the decisive knockout zone uncluttered when DECISIVE CAPTURE is active.
		if not decisive.is_empty() and BroadcastTelemetry.circular_distance(rc_cell, float(decisive["address"]), arena_size) < 24.0:
			continue
		var dedup_key := "%s/%d" % [txt, int(round(rc_cell / 12.0))]
		if seen_read_tags.has(dedup_key):
			continue
		seen_read_tags[dedup_key] = true
		var out_r := Vector2.from_angle(_angle(rc_cell, arena_size))
		var pos := _at(center, outer_r + width * 2.6, rc_cell, arena_size)
		var col: Color = rc[2]
		var a := float(rc[3])
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var box := _place_label(pos, Vector2(sz.x + 12.0, 16.0), out_r, label_bounds, placed_labels)
		_draw_pill(canvas, box, Color("#0a101d", 0.92 * a), Color(col, a), 1.3)
		canvas.draw_string(font, box.position + Vector2(6.0, 11.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(col, a))


static func _draw_broadcast_processes(
	canvas: Control, center: Vector2, outer_r: float, width: float, arena_size: int,
	processes: Array, effects: Dictionary, profiles: Array, font: Font,
	label_bounds: Rect2, placed_labels: Array, highlight: Array = []
) -> void:
	var vessel_r := outer_r + width * 1.15
	var marks := roster_marks(processes, highlight)
	# Draw all process hulls first, then place grouped non-overlapping nameplates.
	var groups := {}  # "entrant/cell" -> Dictionary {"entrant", "actor", "cell", "names": Array, "disrupted", "eliminated"}
	for p in processes:
		var e := int(p["entrant"])
		var pal: Dictionary = profiles[e % profiles.size()]["palette"] if not profiles.is_empty() else BroadcastTelemetry.TEAM_PALETTES[e % BroadcastTelemetry.TEAM_PALETTES.size()]
		var col: Color = pal["primary"]
		var cell := float(p["cell"])
		var style := "eliminated" if bool(p["eliminated"]) else ("disrupted" if bool(p["disrupted"]) else "active")
		_draw_role_vessel(canvas, center, vessel_r, cell, arena_size, String(p["role"]), col, style)
		var gkey := "%d/%d" % [e, int(p["cell"])]
		if not groups.has(gkey):
			groups[gkey] = {"entrant": e, "actor": String(p["actor"]), "cell": cell, "names": [], "disrupted": false, "eliminated": true}
		(groups[gkey]["names"] as Array).append(String(p["name"]))
		if not marks.is_empty() and marks.has(process_key(p)):
			# The roster row the viewer points at or pinned: a gold reticle on its
			# hull, at the cell it occupies in this frame, and a gold nameplate border.
			groups[gkey]["highlight"] = true
			var mid := _at(center, vessel_r, cell + 0.5, arena_size) + Vector2.from_angle(_angle(cell + 0.5, arena_size)) * 9.0
			_draw_reticle(canvas, mid, 17.0, GOLD, 2.2)
		if bool(p["disrupted"]):
			groups[gkey]["disrupted"] = true
		if not bool(p["eliminated"]):
			groups[gkey]["eliminated"] = false

	for g in groups.values():
		var e := int(g["entrant"])
		var pal: Dictionary = profiles[e % profiles.size()]["palette"] if not profiles.is_empty() else BroadcastTelemetry.TEAM_PALETTES[e % BroadcastTelemetry.TEAM_PALETTES.size()]
		var col: Color = pal["primary"]
		var cell := float(g["cell"])
		var names_arr: Array = g["names"]
		var packed := PackedStringArray()
		for n in names_arr:
			packed.append(String(n))
		var lbl := "%s/%s" % [g["actor"], packed[0]] if packed.size() == 1 else "%s: %s" % [g["actor"], " · ".join(packed)]
		var l_sz := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var out_p := Vector2.from_angle(_angle(cell + 0.5, arena_size))
		var ideal := _at(center, vessel_r + 24.0, cell + 0.5, arena_size)
		var box := _place_label(ideal, Vector2(l_sz.x + 8.0, 14.0), out_p, label_bounds, placed_labels)
		var is_dis := bool(g["disrupted"])
		var is_elim := bool(g["eliminated"])
		var box_border := CRIMSON if is_dis else (Color(col, 0.35) if is_elim else Color(col, 0.72))
		if g.has("highlight"):
			box_border = GOLD
		_draw_pill(canvas, box, Color("#080d18", 0.88), box_border, 1.0 if not g.has("highlight") else 2.0)
		canvas.draw_string(font, box.position + Vector2(4.0, 10.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(col, 0.5) if is_elim else pal["bright"])

	# Tick-end disruption shockwaves.
	for hit in effects.get("disruptions", []):
		var h_age := int(hit["age"])
		var h_alpha := _alpha(h_age)
		var at := _at(center, vessel_r + 8.0, float(hit["anchor"]) + 0.5, arena_size)
		var reach := 16.0 + float(h_age) * 5.0
		for k in 8:
			var d := Vector2.from_angle(TAU * float(k) / 8.0)
			canvas.draw_line(at + d * (reach * 0.45), at + d * reach, Color(GOLD if k % 2 == 0 else Color.WHITE, h_alpha * 0.9), 2.0, true)


static func _draw_broadcast_center_hub(
	canvas: Control, center: Vector2, inner_r: float, width: float,
	snap: Dictionary, banner: String, intro_progress: float, font: Font
) -> void:
	var profiles: Array = snap.get("profiles", [])
	var tick := int(snap.get("tick", 0))
	var at_end := bool(snap.get("at_end", false))
	var mom := float(snap.get("momentum", 0.0))
	var hub_r := inner_r * 0.62

	# Inner Momentum Balance Halo Arc (live A cyan vs B amber).
	if profiles.size() >= 2:
		var col_a: Color = profiles[0]["palette"]["primary"]
		var col_b: Color = profiles[1]["palette"]["primary"]
		var a_share := clampf(0.5 + mom * 0.46, 0.06, 0.94)
		var a_rad := TAU * a_share
		canvas.draw_arc(center, hub_r, -PI * 0.5, -PI * 0.5 + a_rad, 64, Color(col_a, 0.42), 3.0, true)
		canvas.draw_arc(center, hub_r, -PI * 0.5 + a_rad, -PI * 0.5 + TAU, 64, Color(col_b, 0.42), 3.0, true)

	# Arena intro charge sweep ring when playing opening sequence.
	if intro_progress > 0.0 and intro_progress < 1.0:
		canvas.draw_arc(center, hub_r + 6.0, -PI * 0.5, -PI * 0.5 + TAU * intro_progress, 72, GOLD, 3.5, true)

	# STATE A: FINALE — Broadcast Victory Ceremony Card.
	if at_end and not snap.get("summary", {}).is_empty():
		_draw_victory_card(canvas, center, inner_r, snap, banner, font)
		return

	# STATE B: PRE-MATCH / OPENING INTRO — Tale of the Tape + Spawn Geometry Alert.
	if tick == 0 or intro_progress > 0.0:
		_draw_prematch_card(canvas, center, inner_r, snap, intro_progress, font)
		return

	# STATE C: LIVE COMBAT — Minimal unobtrusive Phase Pill + Active Turning-Point Callout Stinger.
	var callout: Dictionary = snap.get("callout", {})
	if not callout.is_empty():
		var badge := String(callout.get("badge", ""))
		var headline := String(callout.get("headline", ""))
		var detail := String(callout.get("detail", ""))
		var accent: Color = callout.get("accent", GOLD)
		var card_w := clampf(inner_r * 1.42, 180.0, 290.0)
		var card_h := 62.0
		var box := Rect2(center - Vector2(card_w * 0.5, card_h * 0.5), Vector2(card_w, card_h))
		_draw_pill(canvas, box, Color("#080d18", 0.84), Color(accent, 0.85), 1.6)
		canvas.draw_rect(Rect2(box.position, Vector2(card_w, 3.0)), accent)
		var b_sz := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		canvas.draw_string(font, Vector2(center.x - b_sz.x * 0.5, box.position.y + 18.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, accent)
		var h_sz := font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var h_fit := minf(h_sz.x, card_w - 16.0)
		canvas.draw_string(font, Vector2(center.x - h_fit * 0.5, box.position.y + 37.0), headline, HORIZONTAL_ALIGNMENT_LEFT, card_w - 16.0, 13, TEXT_BRIGHT)
		var d_sz := font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var d_fit := minf(d_sz.x, card_w - 16.0)
		canvas.draw_string(font, Vector2(center.x - d_fit * 0.5, box.position.y + 53.0), detail, HORIZONTAL_ALIGNMENT_LEFT, card_w - 16.0, 10, TEXT_SUB)


static func _draw_prematch_card(canvas: Control, center: Vector2, inner_r: float, snap: Dictionary, intro_progress: float, font: Font) -> void:
	var profiles: Array = snap.get("profiles", [])
	if profiles.size() < 2:
		return
	var card_w := clampf(inner_r * 1.48, 210.0, 304.0)
	var card_h := 118.0
	var box := Rect2(center - Vector2(card_w * 0.5, card_h * 0.5), Vector2(card_w, card_h))
	var close := bool(snap.get("close_spawn", false))
	_draw_pill(canvas, box, Color("#090f1d", 0.90), Color(GOLD if close else BEZEL_OUTER, 0.85), 1.6)

	var top_txt := "ARENA CHARGING..." if intro_progress > 0.0 else "MATCHUP READY"
	var t_sz := font.get_string_size(top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	canvas.draw_string(font, Vector2(center.x - t_sz.x * 0.5, box.position.y + 18.0), top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD if intro_progress > 0.0 else TEXT_SUB)

	var name_a := String(profiles[0]["display_name"])
	var name_b := String(profiles[1]["display_name"])
	var col_a: Color = profiles[0]["palette"]["primary"]
	var col_b: Color = profiles[1]["palette"]["primary"]
	var na_sz := font.get_string_size(name_a, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	var nb_sz := font.get_string_size(name_b, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	canvas.draw_string(font, Vector2(center.x - na_sz.x * 0.5, box.position.y + 42.0), name_a, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col_a)
	var vs_sz := font.get_string_size("VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	canvas.draw_string(font, Vector2(center.x - vs_sz.x * 0.5, box.position.y + 57.0), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT_SUB)
	canvas.draw_string(font, Vector2(center.x - nb_sz.x * 0.5, box.position.y + 74.0), name_b, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col_b)

	var spawn_txt := String(snap.get("spawn_banner", ""))
	if spawn_txt != "":
		var sp_box := Rect2(box.position.x + 12.0, box.end.y - 30.0, card_w - 24.0, 22.0)
		_draw_pill(canvas, sp_box, Color("#261c0a", 0.92) if close else Color("#111a2c", 0.9), Color(GOLD if close else BEZEL_OUTER, 0.8), 1.0)
		var sp_sz := font.get_string_size(spawn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		canvas.draw_string(font, Vector2(center.x - sp_sz.x * 0.5, sp_box.position.y + 15.0), spawn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD if close else TEXT_BRIGHT)


static func _draw_victory_card(canvas: Control, center: Vector2, inner_r: float, snap: Dictionary, _banner: String, font: Font) -> void:
	var summary: Dictionary = snap.get("summary", {})
	var profiles: Array = snap.get("profiles", [])
	var wi := int(summary.get("winner_index", -1))
	var accent := GOLD
	if wi >= 0 and wi < profiles.size():
		accent = profiles[wi]["palette"]["primary"]

	var card_w := clampf(inner_r * 1.62, 240.0, 326.0)
	var card_h := 214.0
	var box := Rect2(center - Vector2(card_w * 0.5, card_h * 0.5), Vector2(card_w, card_h))
	_draw_pill(canvas, box, Color("#080d19", 0.93), accent, 2.0)
	canvas.draw_rect(Rect2(box.position, Vector2(card_w, 4.0)), accent)

	var headline := ("%s WINS" % String(summary["winner_name"])) if wi >= 0 else "MATCH DRAW"
	var h_sz := font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	canvas.draw_string(font, Vector2(center.x - h_sz.x * 0.5, box.position.y + 30.0), headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, accent)

	var tagline := String(summary.get("tagline", ""))
	var tg_sz := font.get_string_size(tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	canvas.draw_string(font, Vector2(center.x - tg_sz.x * 0.5, box.position.y + 48.0), tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)

	var decisive := String(summary.get("decisive_text", ""))
	if decisive != "":
		var dec_box := Rect2(box.position.x + 14.0, box.position.y + 56.0, card_w - 28.0, 20.0)
		_draw_pill(canvas, dec_box, Color("#1f0d14", 0.9), Color(CRIMSON, 0.75), 1.0)
		var d_sz := font.get_string_size(decisive, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		canvas.draw_string(font, Vector2(center.x - d_sz.x * 0.5, dec_box.position.y + 14.0), decisive, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffb3ba"))

	# Compact factual comparison table.
	var stats: Array = summary.get("stats", [])
	if stats.size() >= 2:
		var col_a: Color = profiles[0]["palette"]["primary"]
		var col_b: Color = profiles[1]["palette"]["primary"]
		var rows := [
			["CORE LEFT", "%d/%d" % [stats[0]["core_held"], stats[0]["core_size"]], "%d/%d" % [stats[1]["core_held"], stats[1]["core_size"]]],
			["PEAK CELLS", str(stats[0]["peak_territory"]), str(stats[1]["peak_territory"])],
			["CONTACTS", str(stats[0]["contacts"]), str(stats[1]["contacts"])],
			["CORE FINDS / REC", "%d / %d" % [stats[0]["core_finds"], stats[0]["recoveries"]], "%d / %d" % [stats[1]["core_finds"], stats[1]["recoveries"]]],
		]
		var y := box.position.y + 96.0
		for row in rows:
			var label := String(row[0])
			var va := String(row[1])
			var vb := String(row[2])
			var l_sz := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var vb_sz := font.get_string_size(vb, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			canvas.draw_string(font, Vector2(box.position.x + 18.0, y), va, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col_a)
			canvas.draw_string(font, Vector2(center.x - l_sz.x * 0.5, y - 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, TEXT_SUB)
			canvas.draw_string(font, Vector2(box.end.x - 18.0 - vb_sz.x, y), vb, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col_b)
			y += 18.0
	# Bottom 38px reserved cleanly for interactive Replay / Slow-Mo Replay buttons overlaid by main.gd.


static func core_wing_events(effects: Dictionary) -> Dictionary:
	var cell_events := {}  # cell -> "damage" | "recovery"
	for action in effects.get("actions", []):
		if int(action["age"]) == 0 and action["kind"] == "write" and action["core_change"] != "":
			cell_events[int(action["address"])] = String(action["core_change"])
	return cell_events


## `roster` holds the Squad Roster's geometry (roster_geometry), its recorded
## activity (roster_activity) and the pointed-at and pinned processes. An empty
## dictionary draws the 224 px cards with no activity.
static func draw_core_wings(canvas: Control, size: Vector2, wing_w: float, owners: PackedInt32Array, snap: Dictionary, cell_events: Dictionary, roster: Dictionary = {}) -> void:
	var profiles: Array = snap["profiles"]
	var cores: Array = snap["cores"]
	var processes: Array = snap["processes"]
	var font := ThemeDB.fallback_font
	var card_h := float(roster.get("card_h", CARD_H))
	var left_top := Rect2(CARD_TOP, CARD_TOP, wing_w, card_h)
	_draw_entrant_wing_card(canvas, left_top, profiles[0], cores[0], owners, processes, profiles, cell_events, font, roster)
	var right_top := Rect2(size.x - CARD_TOP - wing_w, CARD_TOP, wing_w, card_h)
	_draw_entrant_wing_card(canvas, right_top, profiles[1], cores[1], owners, processes, profiles, cell_events, font, roster)


## `feed_h` < 0 keeps the original feed height for the window.
static func draw_feed_wing(canvas: Control, size: Vector2, wing_w: float, chips: Array, feed_h: float = -1.0) -> void:
	if feed_h < 0.0:
		feed_h = clampf(size.y - 262.0, 120.0, 214.0)
	var feed_rect := Rect2(14.0, size.y - feed_h - 14.0, wing_w, feed_h)
	_draw_race_control_feed(canvas, feed_rect, chips, ThemeDB.fallback_font, "MATCH FEED  •  TURNING POINTS")


static func draw_telemetry_wing(canvas: Control, size: Vector2, wing_w: float, snap: Dictionary, feed_h: float = -1.0) -> void:
	if feed_h < 0.0:
		feed_h = clampf(size.y - 262.0, 120.0, 214.0)
	var tel_rect := Rect2(size.x - 14.0 - wing_w, size.y - feed_h - 14.0, wing_w, feed_h)
	_draw_telemetry_key_card(canvas, tel_rect, snap, ThemeDB.fallback_font)


static func _draw_entrant_wing_card(
	canvas: Control, rect: Rect2, profile: Dictionary, core: Dictionary,
	owners: PackedInt32Array, processes: Array, all_profiles: Array, cell_events: Dictionary, font: Font,
	roster: Dictionary = {}
) -> void:
	var e := int(profile["index"])
	var pal: Dictionary = profile["palette"]
	var col: Color = pal["primary"]
	var level := String(core.get("level", "ok"))
	var crit := level == "critical"
	var elim := level == "eliminated"

	_draw_pill(canvas, rect, Color("#0a101d", 0.86), CRIMSON if crit else Color(col, 0.35 if elim else 0.6), 1.5 if crit else 1.0)
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3.0)), CRIMSON if crit else (col.darkened(0.55) if elim else col))

	# Header.
	canvas.draw_string(font, rect.position + Vector2(12.0, 22.0), "%s  %s" % [profile["id"], profile["display_name"]], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 13, col.darkened(0.45) if elim else pal["bright"])
	var core_cells: Array = profile["core_cells"]
	var range_txt := "CORE FORTRESS  •  CELLS %d–%d" % [int(core_cells[0]), int(core_cells[-1])] if not core_cells.is_empty() else "CORE FORTRESS"
	canvas.draw_string(font, rect.position + Vector2(12.0, 38.0), range_txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 10, TEXT_SUB)

	# MAGNIFIED 8-CELL CORE ARMOR STRIP (each cell clearly visible with owner & hit/recovery flash!).
	var c_count := maxi(1, core_cells.size())
	var inner_w := rect.size.x - 24.0
	var gap := 4.0
	var tile_w := (inner_w - gap * float(c_count - 1)) / float(c_count)
	var tile_h := 34.0
	var tile_y := rect.position.y + 46.0
	for k in core_cells.size():
		var c := int(core_cells[k])
		var tx := rect.position.x + 12.0 + float(k) * (tile_w + gap)
		var tr := Rect2(tx, tile_y, tile_w, tile_h)
		var owner_code := owners[c] if c >= 0 and c < owners.size() else -1
		var held := owner_code == e
		var ev := String(cell_events.get(c, ""))
		var fill := Color(col, 0.88) if held else (Color("#171f30") if owner_code < 0 else Color(all_profiles[owner_code % all_profiles.size()]["palette"]["territory"], 0.9))
		if elim and held:
			fill = fill.darkened(0.6)
		var border: Color = CRIMSON if ev == "damage" else (RECOVERY if ev == "recovery" else (pal["bright"] if held else Color("#2f3e59")))
		_draw_pill(canvas, tr, fill, border, 2.2 if ev != "" else 1.0)
		if held and not elim:
			canvas.draw_rect(Rect2(tx + 2.0, tile_y + 2.0, tile_w - 4.0, 3.0), Color(1, 1, 1, 0.4))
		# Tiny cell number label.
		var c_str := str(c)
		var cs := font.get_string_size(c_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		canvas.draw_string(font, Vector2(tx + (tile_w - cs.x) * 0.5, tile_y + 23.0), c_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#050912") if held else Color("#d2deef"))

	# Status line under armor strip.
	var status_txt := "ELIMINATED (0/%d)" % c_count if elim else ("CRITICAL — %d/%d CELLS HELD" % [int(core["held"]), c_count] if crit else "%d/%d CORE INTEGRITY" % [int(core["held"]), c_count])
	canvas.draw_string(font, Vector2(rect.position.x + 12.0, tile_y + tile_h + 16.0), status_txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 11, CRIMSON if (crit or elim) else TEXT_BRIGHT)

	# Process Squad Roster.
	canvas.draw_line(Vector2(rect.position.x + 12.0, tile_y + tile_h + 25.0), Vector2(rect.end.x - 12.0, tile_y + tile_h + 25.0), Color(BEZEL_OUTER, 0.55), 1.0)
	_draw_roster_section(canvas, rect, e, pal, processes, roster, font)


# =============================================================================
# SQUAD ROSTER (BROADCAST WINGS ONLY)
# =============================================================================

## Card and feed geometry of the Squad Roster for a stage of `size`. `counts`
## holds each entrant's process count (a roster is fixed for the whole match,
## so the geometry never changes during playback).
##
## Squads of 3 or fewer keep the 224 px cards and the original feed. Larger
## squads size both cards to the larger squad: standard rows while the feed
## keeps its 6 turning points, compact rows (same text size, less padding)
## beyond that, and an explicit "+N MORE" row only when even compact rows
## cannot fit. Both cards always share one height, and the feed and key cards
## below them never shrink below FEED_MIN.
static func roster_geometry(size: Vector2, counts: Array) -> Dictionary:
	var feed_h := clampf(size.y - 262.0, FEED_MIN, FEED_MAX)
	var squad := 0
	for c in counts:
		squad = maxi(squad, int(c))
	var geo := {
		"card_h": CARD_H, "feed_h": feed_h, "pitch": ROW_PITCH, "row_h": ROW_H,
		"rows": roster_capacity(CARD_H, ROW_PITCH, ROW_H), "squad": squad,
		"compact": false, "overflow": false,
	}
	if squad <= int(geo["rows"]):
		return geo
	var column_h := size.y - CARD_TOP * 2.0  # card + gap + feed
	var max_card := maxf(CARD_H, column_h - FEED_MIN - WING_GAP)
	var comfort_card := maxf(CARD_H, column_h - minf(feed_h, FEED_COMFORT) - WING_GAP)
	var pitch := ROW_PITCH
	var row_h := ROW_H
	var need := roster_card_height(squad, pitch, row_h)
	if need > comfort_card:
		pitch = COMPACT_PITCH
		row_h = COMPACT_ROW_H
		need = roster_card_height(squad, pitch, row_h)
		geo["compact"] = true
	var card_h := minf(maxf(need, CARD_H), max_card)
	geo["card_h"] = card_h
	geo["pitch"] = pitch
	geo["row_h"] = row_h
	geo["rows"] = roster_capacity(card_h, pitch, row_h)
	geo["feed_h"] = clampf(column_h - card_h - WING_GAP, FEED_MIN, feed_h)
	geo["overflow"] = squad > int(geo["rows"])
	return geo


static func roster_card_height(rows: int, pitch: float, row_h: float) -> float:
	return ROSTER_TOP + float(maxi(1, rows) - 1) * pitch + row_h + ROW_BOTTOM_PAD


static func roster_capacity(card_h: float, pitch: float, row_h: float) -> int:
	return maxi(0, int(floor((card_h - ROSTER_TOP - row_h - ROW_BOTTOM_PAD) / pitch)) + 1)


static func process_key(p: Dictionary) -> String:
	return "%s/%s" % [p["actor"], p["name"]]


## What one roster card shows for entrant `e`: its rows (always in roster
## order), the processes it leaves out, its heading, the right-hand ACTIVE note
## and, when processes are left out, the "+N MORE" summary that names them.
## Pure, so the drawing code, the pointer hit test and the checks share it.
static func roster_card_model(processes: Array, e: int, roster: Dictionary) -> Dictionary:
	var own: Array = []
	for p in processes:
		if int(p["entrant"]) == e:
			own.append(p)
	var count := own.size()
	var capacity := int(roster.get("rows", STANDARD_ROWS))
	var activity: Dictionary = roster.get("activity", {})
	var active := 0
	for p in own:
		# Acting this tick, and not shown as DISRUPTED or ELIMINATED in its row.
		if not bool(p["disrupted"]) and not bool(p["eliminated"]) and int((activity.get(process_key(p), {}) as Dictionary).get("age", 9)) == 0:
			active += 1
	var model := {
		"count": count, "rows": own, "hidden": [], "summary": "", "active": active,
		"heading": "SQUAD ROSTER  •  %d %s" % [count, "PROCESS" if count == 1 else "PROCESSES"],
		"note": ("%d ACTIVE" % active) if active > 0 else "",
	}
	if count > capacity:
		# Keep the pinned process and then the most recently active ones in view,
		# still in roster order; the last row names the rest, so nothing is left
		# out silently.
		var pin := String(roster.get("pin", ""))
		var order: Array = range(count)
		order.sort_custom(func(a: int, b: int) -> bool:
			var ra := _activity_rank(activity, own[a], pin)
			var rb := _activity_rank(activity, own[b], pin)
			return ra < rb if ra != rb else a < b)
		var keep: Array = order.slice(0, maxi(0, capacity - 1))
		keep.sort()
		var rows: Array = []
		var hidden: Array = []
		for k in count:
			(rows if keep.has(k) else hidden).append(own[k])
		model["rows"] = rows
		model["hidden"] = hidden
		var names := PackedStringArray()
		for p in hidden:
			names.append(String(p["name"]))
		model["summary"] = "+%d MORE  •  %s" % [hidden.size(), ", ".join(names)]
	return model


## Lower ranks stay in view first: the pinned process, then the most recent and
## most significant activity (age * 100 - significance), then disrupted, then idle.
static func _activity_rank(activity: Dictionary, p: Dictionary, pin: String) -> int:
	if pin != "" and process_key(p) == pin:
		return -1000
	if bool(p["disrupted"]):
		return 0
	var act: Dictionary = activity.get(process_key(p), {})
	if act.is_empty():
		return 1000
	return int(act["age"]) * 100 - int(act["sig"])


## Each process's recorded activity over the ring's effect window (the last
## BroadcastEffects.EFFECT_TICKS ticks, at the same ages the ring fades by):
## the verb of its latest action (the most significant one when it acted
## several times in that tick), the most recent core recovery or breach it
## made, and a per-tick trail, oldest first. Built only from `effects`
## (BroadcastEffects.at for the current frame) and the current tick, so it
## shows nothing after the current frame and rebuilds exactly on any seek.
static func roster_activity(effects: Dictionary, tick: int) -> Dictionary:
	var out := {}
	for action in effects.get("actions", []):
		if action["outcome"] == "refused":
			continue
		var age := int(action["age"])
		if age < 0 or age > 2:
			continue
		_note_activity(out, "%s/%s" % [action["actor"], action["process"]], age, _activity_verb(action), String(action.get("core_change", "")))
	for sense in effects.get("senses", []):
		var key := "%s/%s" % [sense["actor"], sense["process"]]
		var s_age := tick - int(sense["t"])
		if s_age >= 0 and s_age <= 2:
			_note_activity(out, key, s_age, ["SCANNING", 3, "gold"], "")
		var kind := String(sense.get("sense_kind", ""))
		if sense["state"] == "delivered" and (kind == "first_contact" or kind == "reacquire"):
			var d_age := int(sense["age"])
			if d_age >= 0 and d_age <= 2:
				_note_activity(out, key, d_age, ["CONTACT" if kind == "first_contact" else "REACQUIRED", 5, "gold"], "")
	return out


## [verb, significance, tone] of one applied action, from its recorded fields only.
static func _activity_verb(action: Dictionary) -> Array:
	match String(action["kind"]):
		"write":
			var change := String(action["core_change"])
			if change == "recovery":
				return ["RECOVERING", 9, "recovery"]
			if change == "damage":
				return ["BREACHING", 8, "breach"]
			var before := int(action["before_owner"])
			var own := int(action["entrant"])
			if action["outcome"] == "took" and before >= 0 and before != own:
				return ["ATTACKING", 7, "attack"]
			if not (action["hits"] as Array).is_empty():
				return ["ATTACKING", 6, "attack"]
			if action["outcome"] == "took":
				return ["CLAIMING", 5, "claim"]
			return ["WRITING", 2, "plain"]
		"read":
			var r_kind := String(action.get("read_kind", ""))
			if r_kind == "enemy_core" and bool(action.get("read_discovery", false)):
				return ["CORE FOUND", 6, "gold"]
			if r_kind == "own_core_damaged":
				return ["BREACH READ", 5, "breach"]
			return ["PROBING", 4, "gold"]
		"move":
			if bool(action.get("deployment", false)):
				return ["DEPLOYING", 3, "claim"]
			return ["MOVING", 1, "plain"]
	return ["ACTING", 0, "plain"]


static func _note_activity(out: Dictionary, key: String, age: int, act: Array, core_change: String) -> void:
	var rec: Dictionary = out.get(key, {})
	if rec.is_empty():
		rec = {"verb": "", "tone": "plain", "age": 9, "sig": -1, "event": "", "event_age": 9,
			"trail": ["", "", ""], "trail_sig": [-1, -1, -1]}
		out[key] = rec
	var sig := int(act[1])
	if age < int(rec["age"]) or (age == int(rec["age"]) and sig > int(rec["sig"])):
		rec["verb"] = act[0]
		rec["tone"] = act[2]
		rec["age"] = age
		rec["sig"] = sig
	var slot := 2 - age
	if sig > int(rec["trail_sig"][slot]):
		rec["trail_sig"][slot] = sig
		rec["trail"][slot] = act[2]
	if core_change != "" and (age < int(rec["event_age"]) or (age == int(rec["event_age"]) and core_change == "recovery")):
		rec["event"] = core_change
		rec["event_age"] = age


static func _tone_color(tone: String, pal: Dictionary) -> Color:
	match tone:
		"recovery":
			return RECOVERY
		"breach":
			return CRIMSON
		"attack":
			return pal["bright"]
		"claim":
			return pal["primary"]
		"gold":
			return GOLD
		"idle":
			return Color(TEXT_SUB, 0.6)
		"dead":
			return Color(TEXT_SUB, 0.45)
	return TEXT_SUB


## Left and right card rectangles, matching draw_core_wings.
static func roster_card_rects(size: Vector2, wing_w: float, card_h: float) -> Array:
	return [
		Rect2(CARD_TOP, CARD_TOP, wing_w, card_h),
		Rect2(size.x - CARD_TOP - wing_w, CARD_TOP, wing_w, card_h),
	]


static func roster_row_rect(card: Rect2, slot: int, pitch: float, row_h: float) -> Rect2:
	return Rect2(card.position.x + 12.0, card.position.y + ROSTER_TOP + float(slot) * pitch, card.size.x - 24.0, row_h)


## The ring cells the roster highlight marks: process key -> the cell that
## process occupies in this frame, for every highlighted key the roster holds.
## Shared by the ring drawing and the checks.
static func roster_marks(processes: Array, highlight: Array) -> Dictionary:
	var marks := {}
	if highlight.is_empty():
		return marks
	for p in processes:
		var key := process_key(p)
		if highlight.has(key):
			marks[key] = int(p["cell"])
	return marks


static func _draw_roster_section(canvas: Control, rect: Rect2, e: int, pal: Dictionary, processes: Array, roster: Dictionary, font: Font) -> void:
	var model := roster_card_model(processes, e, roster)
	var head_y := rect.position.y + ROSTER_TOP - 11.0
	var note := String(model["note"])
	var note_w := 0.0
	if note != "":
		var n_sz := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		canvas.draw_string(font, Vector2(rect.end.x - 12.0 - n_sz.x, head_y), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, pal["bright"])
		note_w = n_sz.x + 8.0
	var heading := _fit(font, String(model["heading"]), rect.size.x - 24.0 - note_w, 10)
	canvas.draw_string(font, Vector2(rect.position.x + 12.0, head_y), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, TEXT_SUB)
	var pitch := float(roster.get("pitch", ROW_PITCH))
	var row_h := float(roster.get("row_h", ROW_H))
	var rows: Array = model["rows"]
	var activity: Dictionary = roster.get("activity", {})
	var hover := String(roster.get("hover", ""))
	var pin := String(roster.get("pin", ""))
	for k in rows.size():
		var key := process_key(rows[k])
		_draw_activity_row(canvas, roster_row_rect(rect, k, pitch, row_h), rows[k], pal, activity.get(key, {}), font, key == hover, key == pin)
	var summary := String(model["summary"])
	if summary != "":
		var r := roster_row_rect(rect, rows.size(), pitch, row_h)
		_draw_pill(canvas, r, Color("#0b1220", 0.9), Color(GOLD, 0.45), 1.0)
		canvas.draw_string(font, Vector2(r.position.x + 8.0, r.position.y + (15.0 if row_h >= ROW_H else 13.0)), _fit(font, summary, r.size.x - 16.0, 10), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD)


## One roster row: a three-tick activity trail, the recorded process id and
## cell, and the verb of its latest recorded action, fading over the effect
## window. A core recovery or breach tints the row for as long as the ring
## shows it. The row the pointer is over gets a gold border and a lighter
## fill; a pinned row keeps a gold border and a gold bar on its left edge.
static func _draw_activity_row(canvas: Control, r: Rect2, p: Dictionary, pal: Dictionary, act: Dictionary, font: Font, hovered: bool = false, pinned: bool = false) -> void:
	var verb := String(act.get("verb", ""))
	var tone := String(act.get("tone", "plain"))
	var age := int(act.get("age", 9))
	var eliminated := bool(p["eliminated"])
	if eliminated:
		verb = "ELIMINATED"
		tone = "dead"
		age = 0
	elif bool(p["disrupted"]):
		verb = "DISRUPTED"
		tone = "breach"
		age = 0
	elif verb == "":
		verb = "READY"
		tone = "idle"
		age = 0
	var tone_col := _tone_color(tone, pal)
	var event := String(act.get("event", ""))
	var ev_age := int(act.get("event_age", 9))
	var has_event := event != "" and ev_age <= 2 and not eliminated
	var ev_col := RECOVERY if event == "recovery" else CRIMSON
	var fill := Color("#18233a", 0.95) if hovered else Color("#0f1728", 0.9)
	var border := Color("#1c283e")
	var border_w := 1.0
	if has_event:
		fill = fill.lerp(Color(ev_col, 0.9), [0.30, 0.18, 0.09][ev_age])
		border = Color(ev_col, [0.95, 0.6, 0.4][ev_age])
		border_w = 1.6 if ev_age == 0 else 1.0
	elif age == 0 and tone != "idle" and tone != "plain" and tone != "dead":
		border = Color(tone_col, 0.75)
	if hovered or pinned:
		border = GOLD
		border_w = 1.6
	_draw_pill(canvas, r, fill, border, border_w)
	if pinned:
		canvas.draw_rect(Rect2(r.position, Vector2(3.0, r.size.y)), GOLD)
	# Activity trail: one pip per tick of the effect window, oldest first.
	var trail: Array = act.get("trail", ["", "", ""])
	for k in 3:
		var t_tone := String(trail[k])
		var pc := Color(_tone_color(t_tone, pal), 0.95) if t_tone != "" else Color("#26344d")
		if eliminated:
			pc = Color("#1d2638")
		canvas.draw_rect(Rect2(r.position.x + 6.0 + float(k) * 5.0, r.position.y + 4.0, 3.0, r.size.y - 8.0), pc)
	var text_y := r.position.y + (15.0 if r.size.y >= ROW_H else 13.0)
	var v_col := Color(tone_col, [1.0, 0.66, 0.46][clampi(age, 0, 2)])
	var v_sz := font.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	canvas.draw_string(font, Vector2(r.end.x - v_sz.x - 8.0, text_y), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, v_col)
	var label := _fit(font, "%s  @%d" % [String(p["name"]), int(p["cell"])], r.size.x - 25.0 - v_sz.x - 14.0, 11)
	canvas.draw_string(font, Vector2(r.position.x + 25.0, text_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT_SUB if eliminated else TEXT_BRIGHT)


## `text`, shortened with an ellipsis to fit `max_w` at `font_size`.
static func _fit(font: Font, text: String, max_w: float, font_size: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
		return text
	var cut := text.length()
	while cut > 1 and font.get_string_size(text.substr(0, cut) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_w:
		cut -= 1
	return text.substr(0, cut) + "…"


static func _draw_race_control_feed(canvas: Control, rect: Rect2, chips: Array, font: Font, heading: String) -> void:
	_draw_pill(canvas, rect, Color("#0a101d", 0.84), Color(BEZEL_OUTER, 0.55), 1.0)
	canvas.draw_string(font, rect.position + Vector2(12.0, 20.0), heading, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 10, TEXT_SUB)
	canvas.draw_line(rect.position + Vector2(12.0, 27.0), Vector2(rect.end.x - 12.0, rect.position.y + 27.0), Color(BEZEL_OUTER, 0.45), 1.0)
	if chips.is_empty():
		canvas.draw_string(font, rect.position + Vector2(12.0, 48.0), "Awaiting first turning point...", HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 11, Color(TEXT_SUB, 0.7))
		return
	var max_rows := maxi(3, int((rect.size.y - 36.0) / 26.0))
	var start_idx := maxi(0, chips.size() - max_rows)
	var y := rect.position.y + 44.0
	for k in range(chips.size() - 1, start_idx - 1, -1):
		var c: Dictionary = chips[k]
		var acc: Color = c.get("accent", GOLD)
		var is_latest := k == chips.size() - 1
		if is_latest:
			canvas.draw_rect(Rect2(rect.position.x + 8.0, y - 13.0, rect.size.x - 16.0, 22.0), Color(acc, 0.14))
		canvas.draw_rect(Rect2(rect.position.x + 10.0, y - 10.0, 3.0, 14.0), acc)
		var txt := String(c.get("feed", c["text"]))
		canvas.draw_string(font, Vector2(rect.position.x + 19.0, y + 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 26.0, 10, TEXT_BRIGHT if is_latest else Color(TEXT_BRIGHT, 0.78))
		y += 26.0


static func _draw_telemetry_key_card(canvas: Control, rect: Rect2, snap: Dictionary, font: Font) -> void:
	_draw_pill(canvas, rect, Color("#0a101d", 0.84), Color(BEZEL_OUTER, 0.55), 1.0)
	canvas.draw_string(font, rect.position + Vector2(12.0, 20.0), "ARENA TELEMETRY & KEY", HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 10, TEXT_SUB)
	canvas.draw_line(rect.position + Vector2(12.0, 27.0), Vector2(rect.end.x - 12.0, rect.position.y + 27.0), Color(BEZEL_OUTER, 0.45), 1.0)

	# Tension meter.
	var tens := float(snap.get("tension", 0.0))
	var t_pct := int(round(tens * 100.0))
	var t_col := CRIMSON if tens >= 0.75 else (GOLD if tens >= 0.45 else AGENT_CYAN)
	canvas.draw_string(font, rect.position + Vector2(12.0, 44.0), "MATCH TENSION", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, TEXT_SUB)
	var pct_str := "%d%%" % t_pct
	var p_sz := font.get_string_size(pct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	canvas.draw_string(font, Vector2(rect.end.x - 12.0 - p_sz.x, rect.position.y + 44.0), pct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, t_col)
	var bar := Rect2(rect.position.x + 12.0, rect.position.y + 50.0, rect.size.x - 24.0, 8.0)
	canvas.draw_rect(bar, Color("#141e30"))
	canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * tens, bar.size.y)), t_col)

	# Concise Broadcast Visual Key.
	var items := [
		[GOLD, "◆", "READ Discovery (Core / Cell)"],
		[GOLD, "[ ]", "SENSE Lock / Reacquire"],
		[CRIMSON, "◎", "Core Breach / Disruption"],
		[RECOVERY, "◎", "Core Cell Recovery"],
		[GOLD, "ROW", "Point / click: mark on ring"],
		[TEXT_SUB, "I / V / S", "Inspector / Camera / Slow-Mo"],
	]
	var y := rect.position.y + 76.0
	for item in items:
		if y > rect.end.y - 8.0:
			break
		var ic: Color = item[0]
		canvas.draw_string(font, Vector2(rect.position.x + 12.0, y), String(item[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ic)
		canvas.draw_string(font, Vector2(rect.position.x + 56.0, y), String(item[2]), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 66.0, 11, Color(TEXT_BRIGHT, 0.82))
		y += 20.0


# =============================================================================
# AGENT A BLIND-COCKPIT RENDERING (STRICTLY RECEIPT-ONLY — ZERO BROADCAST DATA)
# =============================================================================

static func draw_agent(
	canvas: Control,
	state: Dictionary,
	arena_size: int,
	sense_half_width: int,
	agent_info: Dictionary,
	inspector_open: bool
) -> void:
	var size := canvas.size
	var font := ThemeDB.fallback_font
	canvas.draw_rect(Rect2(Vector2.ZERO, size), BG_AGENT)

	var center := size * 0.5
	var radius := minf(size.x * (0.30 if inspector_open else 0.28), size.y * 0.345)
	var width := clampf(radius * 0.11, 8.0, 26.0)
	var outer_r := radius + width * 0.5
	var inner_r := maxf(24.0, outer_r - clampf(radius * 0.19, 28.0, 46.0))

	# Subtle submarine sonar scope atmosphere.
	for step in range(3, 0, -1):
		var frac := float(step) / 3.0
		canvas.draw_circle(center, outer_r * (0.95 + frac * 0.35), Color("#0d364d", 0.09 * (1.0 - frac * 0.65)))
	canvas.draw_circle(center, inner_r, Color("#040910"))
	for ring_frac in [0.35, 0.60, 0.84]:
		canvas.draw_arc(center, inner_r * ring_frac, 0.0, TAU, 96, Color("#112c3d", 0.75), 1.0, true)
	for k in 4:
		var d := Vector2.from_angle(float(k) * PI * 0.5)
		canvas.draw_line(center + d * (inner_r * 0.35), center + d * (inner_r * 0.96), Color("#112c3d", 0.5), 1.0, true)

	_draw_orbital_bezel(canvas, center, outer_r, inner_r, arena_size, font, true)

	# Uncharted fog-of-war memory ring (ownership is NEVER delivered in Agent A).
	var band_mid := (outer_r + inner_r) * 0.5
	canvas.draw_arc(center, band_mid, 0.0, TAU, 160, VAULT_UNKNOWN, outer_r - inner_r, false)

	# Own core blueprint outline (location known, ownership NOT delivered).
	var core_base := int(state["core_base"])
	var core_size := int(state["core_size"])
	var crown_r := outer_r + width * 0.55
	for offset in core_size:
		var cell := (core_base + offset) % arena_size
		_span_arc(canvas, center, crown_r - width * 0.22, float(cell), float(cell) + 0.92, arena_size, Color(AGENT_CYAN, 0.85), 1.8)
		_span_arc(canvas, center, crown_r + width * 0.22, float(cell), float(cell) + 0.92, arena_size, Color(AGENT_CYAN, 0.85), 1.8)
	var core_tag_pos := _at(center, crown_r + 24.0, float(core_base) + float(core_size) * 0.5, arena_size)
	var core_tag := "OWN CORE (UNOBSERVED)"
	var ct_sz := font.get_string_size(core_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	_draw_pill(canvas, Rect2(core_tag_pos - Vector2(ct_sz.x * 0.5 + 5.0, 8.0), Vector2(ct_sz.x + 10.0, 15.0)), Color("#06131f", 0.9), Color(AGENT_CYAN, 0.65), 1.0)
	canvas.draw_string(font, core_tag_pos - Vector2(ct_sz.x * 0.5, -3.5), core_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, AGENT_CYAN)

	# Latest delivered sample volumetric sonar cone.
	var lane := inner_r - 14.0
	var sample: Variant = state["latest_sample"]
	if sample != null:
		var status := String(sample["status"])
		var s_col := GOLD if status == "POSITIVE" else (CRIMSON if status == "REFUSED" else Color("#7c8db5"))
		var c := float(sample["center"])
		var h := float(sample["half_width"])
		_draw_sector_fan(canvas, center, maxf(24.0, lane - 24.0), inner_r - 1.0, c - h, c + h + 1.0, arena_size, Color(s_col, 0.20 if status == "POSITIVE" else 0.10))
		_span_arc(canvas, center, lane, c - h, c + h + 1.0, arena_size, Color(s_col, 0.82), 3.5)
		if String(sample.get("sample_kind", "")) == "reacquire":
			for addr in sample.get("addresses", []):
				var at := _at(center, outer_r + width * 1.15, float(addr) + 0.5, arena_size)
				_draw_reticle(canvas, at, 14.0, GOLD, 2.0)

	# Own pending senses.
	var own: Dictionary = state["own_actions"]
	for pending in own["pending_senses"]:
		var c := float(pending[1])
		var h := float(sense_half_width) if sense_half_width >= 0 else 0.5
		_draw_sector_fan(canvas, center, maxf(24.0, lane - 20.0), inner_r - 1.0, c - h, c + h + 1.0, arena_size, Color(AGENT_CYAN, 0.10))
		_dashed_arc(canvas, center, lane, c - h, c + h + 1.0, arena_size, Color(AGENT_CYAN, 0.92), 2.8)

	# Own writes (outline only: outcome not delivered).
	for write in own["writes"]:
		var age := int(write[4])
		var alpha := _alpha(age)
		var target := float(write[2]) + 0.5
		if write[3] != "APPLIED":
			var at := _at(center, band_mid, target, arena_size)
			canvas.draw_line(at + Vector2(-4, -4), at + Vector2(4, 4), Color(CRIMSON, alpha), 1.5, true)
			canvas.draw_line(at + Vector2(-4, 4), at + Vector2(4, -4), Color(CRIMSON, alpha), 1.5, true)
			continue
		if age == 0:
			var src_p := _at(center, inner_r - 2.0, float(write[1]) + 0.5, arena_size)
			var dst_p := _at(center, inner_r - 2.0, target, arena_size)
			_bezier_chord(canvas, src_p, ((src_p + dst_p) * 0.5).lerp(center, 0.32), dst_p, Color(AGENT_CYAN, 0.32), 1.3)
		canvas.draw_arc(_at(center, band_mid, target, arena_size), 4.5, 0.0, TAU, 12, Color(AGENT_CYAN.lightened(0.35), alpha), 1.6, true)

	# Delivered notable READ discoveries (strictly receipt-only!).
	for read_item in own.get("notable_reads", []):
		var r_source := float(read_item[1]) + 0.5
		var r_target := float(read_item[2]) + 0.5
		var r_kind := String(read_item[3])
		var r_age := int(read_item[5])
		var r_alpha := _alpha(r_age)
		var r_col := CRIMSON if r_kind == "own_core_damaged" else (RECOVERY if r_kind == "own_core_recovered" else GOLD)
		if r_age == 0 and int(read_item[1]) >= 0:
			_dashed_line(canvas, _at(center, inner_r - 2.0, r_source, arena_size), _at(center, inner_r - 2.0, r_target, arena_size), Color(r_col, 0.8), 1.8)
		var d_at := _at(center, band_mid, r_target, arena_size)
		_draw_diamond(canvas, d_at, 8.5, Color(r_col, r_alpha), r_kind == "enemy_owned")
		_draw_reticle(canvas, d_at, 13.0, Color(r_col, r_alpha * 0.85), 1.6)
		if r_kind == "own_core_damaged" or r_kind == "own_core_recovered":
			_draw_diamond(canvas, _at(center, crown_r, r_target, arena_size), 10.0, Color(r_col, r_alpha), false)

	# Own moves.
	for move in own["moves"]:
		var deploy: bool = (move as Array).size() > 4 and int(move[4]) == 1
		var m_from := float(move[1])
		var m_delta := float(move[2])
		if m_delta != 0.0:
			var orbit_r := outer_r + width * 1.95
			var col := Color(AGENT_CYAN.lightened(0.28) if deploy else AGENT_CYAN, _alpha(int(move[3])))
			_span_arc(canvas, center, orbit_r, minf(m_from + 0.5, m_from + m_delta + 0.5), maxf(m_from + 0.5, m_from + m_delta + 0.5), arena_size, col, 2.8 if deploy else 2.0)

	# Own process vessels + reach arcs + nameplates.
	var vessel_r := outer_r + width * 1.15
	for process in state["processes"]:
		var p_name := String(process[0])
		var anchor := float(process[1])
		var reach := float(process[2])
		_span_arc(canvas, center, inner_r - 28.0, anchor - reach, anchor + reach + 1.0, arena_size, Color(AGENT_CYAN, 0.22), 3.0)
		_draw_role_vessel(canvas, center, vessel_r, anchor, arena_size, BroadcastTelemetry.process_role(p_name), AGENT_CYAN, "active")
		var l_pos := _at(center, vessel_r + 24.0, anchor + 0.5, arena_size)
		var l_sz := font.get_string_size(p_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		_draw_pill(canvas, Rect2(l_pos - Vector2(l_sz.x * 0.5 + 4.0, 7.5), Vector2(l_sz.x + 8.0, 14.0)), Color("#06131f", 0.88), Color(AGENT_CYAN, 0.72), 1.0)
		canvas.draw_string(font, l_pos - Vector2(l_sz.x * 0.5, -3.0), p_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, AGENT_CYAN.lightened(0.3))

	# Remembered anonymous contacts (clean hollow amber sonar ghosts; dimmed slate when stale/absent).
	for contact in state["contacts"]:
		var age := float(contact["age_ticks"])
		var alpha := clampf(1.0 - age / 360.0, 0.35, 1.0)
		var stale := contact["stale_since"] != null
		var c_col := Color(0.55, 0.62, 0.72, 0.5) if stale else Color(GOLD, alpha)
		var addr := float(contact["address"])
		_draw_contact_ghost(canvas, center, vessel_r, addr, arena_size, c_col, stale)
		var c_tag := "t%d" % int(contact["sampled"][0])
		var c_pos := _at(center, vessel_r + 22.0, addr + 0.5, arena_size)
		var c_sz := font.get_string_size(c_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		canvas.draw_string(font, c_pos - Vector2(c_sz.x * 0.5, -3.0), c_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, c_col)

	# Center Cockpit Readout (strictly Agent A receipts — zero opponent/outcome info!).
	var latest_tp: Dictionary = agent_info.get("latest_tp", {})
	var c_w := clampf(inner_r * 1.54, 210.0, 290.0)
	var c_box := Rect2(center - Vector2(c_w * 0.5, 28.0), Vector2(c_w, 56.0))
	_draw_pill(canvas, c_box, Color("#06131f", 0.86), Color(AGENT_CYAN, 0.55), 1.2)
	var top_l := "DELIVERED KNOWLEDGE ONLY"
	var tl_sz := font.get_string_size(top_l, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	canvas.draw_string(font, Vector2(center.x - tl_sz.x * 0.5, c_box.position.y + 18.0), top_l, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, AGENT_CYAN)
	var sub_l := String(latest_tp.get("text", "Receipt: %s" % String(state["receipt"]))).replace(" delivered: ", ": ")
	var sl_sz := font.get_string_size(sub_l, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	canvas.draw_string(font, Vector2(center.x - minf(sl_sz.x, c_w - 16.0) * 0.5, c_box.position.y + 39.0), sub_l, HORIZONTAL_ALIGNMENT_LEFT, c_w - 16.0, 11, TEXT_BRIGHT)

	# Wide-stage Agent A Side Wings (strictly Agent A delivered data only!).
	if not inspector_open and size.x >= 960.0:
		var wing_w := clampf((size.x - minf(size.x, size.y) * 1.12) * 0.45, 224.0, 278.0)
		var pad := 16.0
		_draw_agent_left_wing(canvas, Rect2(pad, 14.0, wing_w, size.y - 28.0), state, font)
		var a_tps: Array = agent_info.get("turning_points", [])
		_draw_race_control_feed(canvas, Rect2(size.x - pad - wing_w, 14.0, wing_w, size.y - 28.0), a_tps, font, "DELIVERED TURNING POINTS")


static func _draw_agent_left_wing(canvas: Control, rect: Rect2, state: Dictionary, font: Font) -> void:
	_draw_pill(canvas, rect, Color("#06111c", 0.86), Color("#1b435c", 0.7), 1.0)
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3.0)), AGENT_CYAN)
	canvas.draw_string(font, rect.position + Vector2(12.0, 22.0), "OWN PROCESSES & REACH", HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 11, AGENT_CYAN)
	var y := rect.position.y + 34.0
	for p in state["processes"]:
		var row := Rect2(rect.position.x + 12.0, y, rect.size.x - 24.0, 24.0)
		_draw_pill(canvas, row, Color("#0b1c2c", 0.9), Color(AGENT_CYAN, 0.45), 1.0)
		canvas.draw_string(font, row.position + Vector2(10.0, 16.0), "%s  @%d" % [String(p[0]).to_upper(), int(p[1])], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT_BRIGHT)
		var r_txt := "REACH %d" % int(p[2])
		var rs := font.get_string_size(r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		canvas.draw_string(font, Vector2(row.end.x - rs.x - 8.0, row.position.y + 16.0), r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, TEXT_SUB)
		y += 28.0
	y += 10.0
	canvas.draw_line(Vector2(rect.position.x + 12.0, y), Vector2(rect.end.x - 12.0, y), Color("#183c52"), 1.0)
	y += 18.0
	var contacts: Array = state["contacts"]
	canvas.draw_string(font, Vector2(rect.position.x + 12.0, y), "ANONYMOUS CONTACTS (%d)" % contacts.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	y += 12.0
	if contacts.is_empty():
		canvas.draw_string(font, Vector2(rect.position.x + 12.0, y + 14.0), "No contacts delivered yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT_SUB)
	else:
		for contact in contacts:
			if y + 22.0 > rect.end.y - 10.0:
				break
			var stale := contact["stale_since"] != null
			var c_col := TEXT_SUB if stale else GOLD
			var c_txt := "Cell %d  •  t%d (age %d)%s" % [int(contact["address"]), int(contact["sampled"][0]), int(contact["age_ticks"]), " [absent]" if stale else ""]
			canvas.draw_string(font, Vector2(rect.position.x + 12.0, y + 14.0), c_txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 11, c_col)
			y += 20.0
