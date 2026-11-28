extends Control
## Top broadcast scoreboard (Broadcast mode) and blind cockpit header (Agent A mode).
##
## Strictly isolated by perspective: set_agent_state() clears every Broadcast
## reference so Agent A can never display opponent identity, scores, territory,
## momentum, or match length.

const BroadcastTelemetry := preload("res://scripts/broadcast_telemetry.gd")

const BG := Color("#0a0f1a")
const BG_AGENT := Color("#061018")
const BORDER := Color("#1c2940")
const BORDER_AGENT := Color("#15354a")
const TEXT_MAIN := Color("#eef4ff")
const TEXT_MUTED := Color("#7f94b0")
const AGENT_CYAN := Color("#38c9ff")
const CRITICAL_RED := Color("#ff4655")
const GOLD := Color("#ffd166")

var perspective := "broadcast"
var _snap: Dictionary = {}
var _agent_info: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(0, 66)
	focus_mode = Control.FOCUS_NONE


func set_broadcast_state(snap: Dictionary) -> void:
	perspective = "broadcast"
	_snap = snap
	_agent_info = {}
	custom_minimum_size = Vector2(0, 66)
	queue_redraw()


func set_agent_state(info: Dictionary) -> void:
	perspective = "agent_a"
	_snap = {}
	_agent_info = info
	custom_minimum_size = Vector2(0, 50)
	queue_redraw()


func clear_state() -> void:
	_snap = {}
	_agent_info = {}
	queue_redraw()


func _draw() -> void:
	if perspective == "agent_a":
		_draw_agent_header()
	else:
		_draw_broadcast_scoreboard()


func _draw_broadcast_scoreboard() -> void:
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, BG)
	draw_line(Vector2(0, size.y - 1.0), Vector2(size.x, size.y - 1.0), BORDER, 1.0)
	if _snap.is_empty():
		return
	var profiles: Array = _snap.get("profiles", [])
	if profiles.size() < 2:
		return
	var font := ThemeDB.fallback_font
	var cores: Array = _snap.get("cores", [])
	var owned: PackedInt32Array = _snap.get("owned", PackedInt32Array())
	var phase: Dictionary = _snap.get("phase", {})
	var tick := int(_snap.get("tick", 0))
	var max_t := int(_snap.get("max_tick", 0))
	var mom := float(_snap.get("momentum", 0.0))

	var center_w := clampf(size.x * 0.27, 250.0, 340.0)
	var wing_w := (size.x - center_w) * 0.5
	var center_x := wing_w

	# Team wings (left = A, right = B).
	_draw_team_wing(Rect2(0.0, 0.0, wing_w, size.y), profiles[0], cores[0], int(owned[0]), true, font)
	_draw_team_wing(Rect2(center_x + center_w, 0.0, wing_w, size.y), profiles[1], cores[1], int(owned[1]), false, font)

	# Center broadcast bridge: Match Phase + Clock + Momentum Tug-of-War.
	var bridge := Rect2(center_x, 3.0, center_w, size.y - 6.0)
	draw_rect(bridge, Color("#0f1728"))
	var phase_accent: Color = phase.get("accent", TEXT_MUTED)
	var urgent: bool = bool(phase.get("urgent", false))
	draw_rect(bridge, Color(phase_accent, 0.7 if urgent else 0.35), false, 1.5 if urgent else 1.0)

	# Phase label + tick counter on top row of bridge.
	var phase_label := String(phase.get("label", "MATCH"))
	var clock_text := "TICK %d / %d" % [tick, max_t]
	var p_size := font.get_string_size(phase_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var c_size := font.get_string_size(clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var top_y := 21.0
	draw_string(font, Vector2(bridge.position.x + 12.0, top_y), phase_label, HORIZONTAL_ALIGNMENT_LEFT, bridge.size.x * 0.55, 13, phase_accent)
	draw_string(font, Vector2(bridge.end.x - c_size.x - 12.0, top_y), clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT_MAIN)

	# Momentum & Territory Tug-of-War bar.
	var bar_rect := Rect2(bridge.position.x + 12.0, 30.0, bridge.size.x - 24.0, 10.0)
	draw_rect(bar_rect, Color("#172235"))
	var col_a: Color = profiles[0]["palette"]["primary"]
	var col_b: Color = profiles[1]["palette"]["primary"]
	var split := clampf(0.5 + mom * 0.48, 0.04, 0.96)
	var split_x := bar_rect.position.x + bar_rect.size.x * split
	draw_rect(Rect2(bar_rect.position, Vector2(split_x - bar_rect.position.x - 1.0, bar_rect.size.y)), Color(col_a, 0.88))
	draw_rect(Rect2(Vector2(split_x + 1.0, bar_rect.position.y), Vector2(bar_rect.end.x - split_x - 1.0, bar_rect.size.y)), Color(col_b, 0.88))
	# Center notch and live balance marker.
	var mid_x := bar_rect.position.x + bar_rect.size.x * 0.5
	draw_line(Vector2(mid_x, bar_rect.position.y - 2.0), Vector2(mid_x, bar_rect.end.y + 2.0), Color(1, 1, 1, 0.35), 1.0)
	draw_rect(Rect2(Vector2(split_x - 2.0, bar_rect.position.y - 2.0), Vector2(4.0, bar_rect.size.y + 4.0)), TEXT_MAIN)

	# Sub-label row (spawn geometry or phase descriptor).
	var sub := String(phase.get("sublabel", ""))
	var s_size := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	draw_string(font, Vector2(bridge.position.x + (bridge.size.x - s_size.x) * 0.5, 55.0), sub, HORIZONTAL_ALIGNMENT_LEFT, bridge.size.x - 16.0, 11, TEXT_MUTED if not urgent else phase_accent.lightened(0.25))


func _draw_team_wing(rect: Rect2, profile: Dictionary, core: Dictionary, cells_owned: int, left_side: bool, font: Font) -> void:
	var palette: Dictionary = profile["palette"]
	var col: Color = palette["primary"]
	var level := String(core.get("level", "ok"))
	var held := int(core.get("held", 0))
	var c_size := int(core.get("size", 8))
	var delta := int(core.get("delta", 0))
	var elim := level == "eliminated"
	var crit := level == "critical"

	# Subtle team wash & accent edge.
	var wash := Color(CRITICAL_RED, 0.16) if crit else (Color(col, 0.04) if elim else Color(col, 0.08))
	draw_rect(rect, wash)
	var stripe_x := rect.position.x if left_side else rect.end.x - 4.0
	draw_rect(Rect2(stripe_x, 0.0, 4.0, rect.size.y), CRITICAL_RED if crit else (col.darkened(0.6) if elim else col))

	var seat_id := String(profile["id"])
	var callsign := String(profile["display_name"])
	var pad := 14.0

	# Top row: Seat pill + Callsign + Territory & Core count.
	var badge_size := Vector2(22.0, 20.0)
	var badge_x := rect.position.x + pad if left_side else rect.end.x - pad - badge_size.x
	draw_rect(Rect2(Vector2(badge_x, 9.0), badge_size), col.darkened(0.55) if elim else col)
	var id_sz := font.get_string_size(seat_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_string(font, Vector2(badge_x + (badge_size.x - id_sz.x) * 0.5, 24.0), seat_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#070b14"))

	var name_col := col.darkened(0.45) if elim else TEXT_MAIN
	var name_sz := font.get_string_size(callsign, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	var name_x := badge_x + badge_size.x + 9.0 if left_side else badge_x - 9.0 - name_sz.x
	draw_string(font, Vector2(name_x, 25.0), callsign, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, name_col)

	# Core readout on the inner side of the wing.
	var core_txt := "ELIMINATED" if elim else ("CORE %d/%d" % [held, c_size])
	if crit and not elim:
		core_txt += "  CRITICAL"
	elif delta < 0 and not elim:
		core_txt += "  (%d)" % delta
	elif delta > 0 and not elim:
		core_txt += "  (+%d)" % delta
	var core_col := CRITICAL_RED if (crit or elim) else (BroadcastTelemetry.COLOR_RECOVERY if delta > 0 else TEXT_MAIN)
	var core_sz := font.get_string_size(core_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var core_x := rect.end.x - pad - core_sz.x if left_side else rect.position.x + pad
	draw_string(font, Vector2(core_x, 24.0), core_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, core_col)

	# Second row: 8 core armor pips + Territory count.
	var pip_w := 14.0
	var pip_h := 10.0
	var pip_gap := 4.0
	var pips_total := float(c_size) * (pip_w + pip_gap) - pip_gap
	var pips_x := rect.position.x + pad if left_side else rect.end.x - pad - pips_total
	var pips_y := 40.0
	for k in c_size:
		var idx := k if left_side else (c_size - 1 - k)
		var px := pips_x + float(k) * (pip_w + pip_gap)
		var is_held := idx < held
		var pr := Rect2(px, pips_y, pip_w, pip_h)
		if is_held:
			draw_rect(pr, CRITICAL_RED if crit else col)
			draw_rect(Rect2(px + 2.0, pips_y + 1.5, pip_w - 4.0, 2.0), Color(1, 1, 1, 0.45))
		else:
			draw_rect(pr, Color("#151e30"))
			draw_rect(pr, Color(col, 0.22), false, 1.0)

	var terr_txt := "%d CELLS OWNED" % cells_owned
	var terr_sz := font.get_string_size(terr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	var terr_x := rect.end.x - pad - terr_sz.x if left_side else rect.position.x + pad
	draw_string(font, Vector2(terr_x, 49.0), terr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT_MUTED)


func _draw_agent_header() -> void:
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, BG_AGENT)
	draw_line(Vector2(0, size.y - 1.0), Vector2(size.x, size.y - 1.0), BORDER_AGENT, 1.0)
	draw_rect(Rect2(0, 0, 4.0, size.y), AGENT_CYAN)
	if _agent_info.is_empty():
		return
	var font := ThemeDB.fallback_font
	var callsign := String(_agent_info.get("display_name", "AGENT A"))
	var seat := String(_agent_info.get("entrant_id", "A"))
	var tick := int(_agent_info.get("tick", 0))
	var limit := int(_agent_info.get("tick_limit", 0))
	var receipt := String(_agent_info.get("receipt", "NONE"))
	var core_base := int(_agent_info.get("core_base", 0))
	var core_size := int(_agent_info.get("core_size", 8))
	var arena := int(_agent_info.get("arena_size", 512))
	var contacts_n := int(_agent_info.get("contacts_count", 0))

	draw_rect(Rect2(14.0, 13.0, 22.0, 22.0), AGENT_CYAN)
	var id_sz := font.get_string_size(seat, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_string(font, Vector2(14.0 + (22.0 - id_sz.x) * 0.5, 29.0), seat, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#051018"))
	draw_string(font, Vector2(45.0, 24.0), "%s  •  BLIND DELIVERED COCKPIT" % callsign, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TEXT_MAIN)
	draw_string(font, Vector2(45.0, 41.0), "OWN CORE CELLS %d–%d (OWNERSHIP UNOBSERVED)   |   CONTACTS MEMORY: %d" % [
		core_base, (core_base + core_size - 1) % maxi(1, arena), contacts_n,
	], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#7ab4d1"))

	var right_top := "TICK %d  (LIMIT %d)" % [tick, limit]
	var rt_sz := font.get_string_size(right_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	draw_string(font, Vector2(size.x - rt_sz.x - 16.0, 24.0), right_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, AGENT_CYAN)
	var right_sub := "RECEIPT: %s  |  OUTCOME HIDDEN" % receipt
	var rs_sz := font.get_string_size(right_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	draw_string(font, Vector2(size.x - rs_sz.x - 16.0, 41.0), right_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT_MUTED)
