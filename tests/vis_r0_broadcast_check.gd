extends SceneTree
## Headless qualification check for the VIS-R0 Arena Broadcast prototype.
##
## Verifies:
## - Broadcast telemetry purity (no future leakage on seeks/steps, exact spawn geometry,
##   exact phase classification, exact post-match summaries on s202/s303/s606/s101/s404/showcase)
## - Strict Broadcast vs Agent A isolation across every new VIS-R0 visual surface
##   (BroadcastHud, StoryTimeline, RingView.broadcast_snap, _victory_bar, _chip_bar)
## - Technical Inspector mode toggle (I), Auto-Focus Camera toggle (V), Slow-Mo toggle (S),
##   and real-key Tab focus freedom with every new control visible
## - Seek determinism of telemetry snapshots and story chips.

var failures: PackedStringArray = []
var checks := 0
var _main: Node
var _frame := 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: ", message)


func _initialize() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var started := Time.get_ticks_msec()
		_run(_main)
		print("VIS-R0 broadcast checks run in %d ms" % (Time.get_ticks_msec() - started))
	if _frame < 3:
		return false
	print("%d checks, %d failures" % [checks, failures.size()])
	print("VIS-R0 BROADCAST CHECK %s" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)
	return true


func _press(main: Node, code: int) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		main.get_viewport().push_input(e)


func _run(main: Node) -> void:
	var r02 := OS.get_environment("SPECTATOR_R02_DIR").strip_edges()
	var proto := OS.get_environment("SPECTATOR_PROTO_DIR").strip_edges()

	# 1. Default presentation mode is Arena Broadcast; I toggles Technical Inspector cleanly.
	check(not main.inspector_open and main._ring.presentation_style == "arena", "starts in Arena Broadcast stage")
	check(not main._inspector_column.visible, "Technical Inspector column starts collapsed")
	_press(main, KEY_I)
	check(main.inspector_open and main._inspector_column.visible and main._ring.presentation_style == "technical", "I opens Technical Inspector with technical ring renderer")
	_press(main, KEY_I)
	check(not main.inspector_open and not main._inspector_column.visible and main._ring.presentation_style == "arena", "I returns cleanly to Arena Broadcast")

	# 2. Camera toggle (V) and Slow-Mo toggle (S).
	check(not main._ring.auto_camera, "camera defaults to Wide full-ring")
	_press(main, KEY_V)
	check(main._ring.auto_camera and main._camera_button.text == "Cam: Focus", "V enables Auto-Focus camera")
	_press(main, KEY_V)
	check(not main._ring.auto_camera and main._camera_button.text == "Cam: Wide", "V returns to Wide camera")
	check(not main.slow_mo, "Slow-Mo defaults OFF")
	_press(main, KEY_S)
	check(main.slow_mo and main._slow_mo_button.text == "Slow-Mo: ON", "S enables Slow-Mo")
	_press(main, KEY_S)
	check(not main.slow_mo, "S disables Slow-Mo")

	# 3. Showcase long-match turning-point completeness (tick 320 must have full history, not truncated at 500).
	check(main.load_fixture("res://fixtures/showcase/presentation") == "", "showcase loads")
	main.seek_tick(320)
	var sc_chips: Array = main._ring.broadcast_snap["story_chips"]
	check(sc_chips.size() > 100 and int(sc_chips[0]["t"]) < 20, "showcase tick 320 retains full early turning points (%d chips, first t%d)" % [sc_chips.size(), int(sc_chips[0]["t"]) if not sc_chips.is_empty() else -1])
	check(main._ring.broadcast_snap["phase"]["label"] == "BASE RACE", "showcase tick 320 classifies as BASE RACE")
	main.jump_to_end()
	check(main._victory_bar.visible, "Broadcast Arena shows Victory action bar at recorded end")
	check(not main._ring.broadcast_snap["summary"].is_empty(), "Broadcast snapshot includes factual summary at recorded end")

	# 4. Strict Agent A isolation across every VIS-R0 UI surface.
	main.set_perspective("agent_a")
	check(main._ring.broadcast_snap.is_empty(), "Agent A clears RingView.broadcast_snap")
	check(main._hud.perspective == "agent_a" and main._hud._snap.is_empty(), "Agent A clears BroadcastHud._snap")
	check(main._story_timeline.perspective == "agent_a" and main._story_timeline._telemetry == null, "Agent A clears StoryTimeline._telemetry")
	check(not main._victory_bar.visible, "Agent A never shows Victory action bar")
	check(not main._camera_button.visible, "Agent A hides Broadcast camera button")
	# Check Tab still never traps focus even with Inspector open or closed.
	main.set_perspective("broadcast")
	for insp in [false, true]:
		main.set_inspector_open(insp)
		main.get_viewport().gui_release_focus()
		_press(main, KEY_TAB)
		check(main.perspective == "agent_a" and main.get_viewport().gui_get_focus_owner() == null, "Tab switches to Agent A with zero trapped focus (inspector=%s)" % insp)
		_press(main, KEY_TAB)
		check(main.perspective == "broadcast" and main.get_viewport().gui_get_focus_owner() == null, "Tab returns to Broadcast with zero trapped focus (inspector=%s)" % insp)
	main.set_inspector_open(false)
	_check_timeline_context(main)
	_check_finale_reason(main)

	# 5. Reference R02 & short-match factual telemetry checks.
	if r02 != "":
		_check_match(main, r02.path_join("s202_v6_pulse_hunter_vs_v6_sonar_squad"), "s202", 252, false, "PHOTO FINISH", 13, "BASE RACE")
		_check_match(main, r02.path_join("s303_v6_pulse_hunter_vs_v6_sonar_squad"), "s303", 234, false, "CLEAN SWEEP", 16, "CRITICAL SIEGE")
		_check_match(main, r02.path_join("s606_v6_pulse_hunter_vs_v6_sonar_squad"), "s606", 238, false, "BASE RACE VICTORY", 17, "BASE RACE")
	if proto != "":
		_check_match(main, proto.path_join("s101_v6_pulse_hunter_vs_v6_sonar_squad"), "s101", 105, true, "BLITZ KNOCKOUT", 2, "CRITICAL SIEGE")
		_check_match(main, proto.path_join("s404_v6_pulse_hunter_vs_v6_sonar_squad"), "s404", 100, true, "BLITZ KNOCKOUT", 1, "CRITICAL SIEGE")

	# 6. Slow-Mo Replay flow (resets on new fixture load, advances deterministically at 0.35x).
	if proto != "":
		main.open_presentation(proto.path_join("s404_v6_pulse_hunter_vs_v6_sonar_squad"))
		check(not main.slow_mo, "opening new presentation resets slow_mo to false")
		main.jump_to_end()
		main.start_slow_mo_replay()
		check(main.playing and main.slow_mo and main.current_tick() == 0 and main.intro_left() == 0.0, "Slow-Mo Replay starts playing immediately from tick 0 at 0.35x")
		for k in 60:
			main._process(1.0 / 60.0)
		check(main.playing and main.current_tick() < 2, "s404 at 2 tps * 0.35x is still mid-match after 1.0s (tick %d)" % main.current_tick())
		main.set_playing(false)
		main.set_slow_mo(false)


func _check_match(main: Node, dir: String, label: String, exp_dist: int, exp_close: bool, exp_tagline: String, mid_tick: int, exp_phase: String) -> void:
	check(main.open_presentation(dir) == "", "%s opens cleanly" % label)
	var s0: Dictionary = main._ring.broadcast_snap
	check(int(s0["spawn_distance"]) == exp_dist and bool(s0["close_spawn"]) == exp_close, "%s spawn geometry (%d, close=%s)" % [label, int(s0["spawn_distance"]), s0["close_spawn"]])
	check((s0["summary"] as Dictionary).is_empty() and not main._victory_bar.visible, "%s tick 0 reveals no summary or victory bar" % label)
	main.seek_tick(mid_tick)
	var sm: Dictionary = main._ring.broadcast_snap
	check(String(sm["phase"]["label"]) == exp_phase, "%s tick %d phase is %s (got %s)" % [label, mid_tick, exp_phase, sm["phase"]["label"]])
	check((sm["summary"] as Dictionary).is_empty(), "%s tick %d has no future summary" % [label, mid_tick])
	main.jump_to_end()
	var se: Dictionary = main._ring.broadcast_snap
	check(String(se["summary"]["tagline"]).contains(exp_tagline), "%s finale tagline contains '%s' (got '%s')" % [label, exp_tagline, se["summary"]["tagline"]])
	check(main._victory_bar.visible, "%s finale shows Victory action bar" % label)
	# Deterministic seek back to mid_tick must reproduce exact snapshot.
	main.seek_tick(mid_tick)
	check(JSON.stringify(main._ring.broadcast_snap) == JSON.stringify(sm), "%s seeking back to tick %d reproduces identical telemetry snapshot" % [label, mid_tick])


func _check_timeline_context(main: Node) -> void:
	main.load_fixture("res://fixtures/showcase/presentation")
	var timeline: Control = main._story_timeline
	var changed_tick := 0
	for t in range(1, main.broadcast.max_tick + 1):
		if main.telemetry.tick_core[t] != main.telemetry.tick_core[t - 1]:
			changed_tick = t
			break
	check(changed_tick > 0, "showcase supplies an independently identified core ownership change")
	var prior_end: int = main.broadcast.index_for_tick_end(changed_tick - 1)
	main.seek_frame(prior_end + 1)
	check(main.current_tick() == changed_tick and not main.broadcast.is_tick_end(main.index), "probe is within the next tick, before its completed sample")
	check(timeline.get("_series_tick") == changed_tick - 1, "plot withholds the unfinished tick-end core and momentum sample")
	main.seek_tick(changed_tick)
	check(timeline.get("_series_tick") == changed_tick, "plot includes the sample on the tick-end frame")
	main.seek_frame(prior_end + 1)
	check(timeline.get("_series_tick") == changed_tick - 1, "seeking back withholds the tick-end sample again")

	var pointer := InputEventMouseMotion.new()
	pointer.position = Vector2(timeline.size.x - 14.0, 12.0)
	timeline._gui_input(pointer)
	check(timeline._hover_tick == main.broadcast.max_tick, "hover selects the recorded Broadcast endpoint")
	main.set_perspective("agent_a")
	check(timeline._hover_tick == -1 and timeline.max_value == main.tick_limit, "switch to Agent A clears the Broadcast hover tick")
	timeline._gui_input(pointer)
	check(timeline._hover_tick == main.tick_limit, "Agent A hover uses the public tick limit")
	main.load_fixture("res://missing-vis-r1-presentation")
	check(timeline.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a rejected presentation disables the custom scrubber")
	main.load_fixture("res://fixtures/showcase/presentation")
	check(timeline.mouse_filter == Control.MOUSE_FILTER_STOP and timeline._hover_tick == -1, "a valid load restores the scrubber with fresh pointer state")


func _check_finale_reason(main: Node) -> void:
	main.load_fixture("res://fixtures/production_sample/presentation")
	main.jump_to_end()
	check(main._ring.broadcast_snap["summary"]["tagline"].begins_with("TICK LIMIT DRAW"), "the production sample's tick-limit draw keeps its label")
	# Exercise verified result shapes over a copy of the in-memory data.
	main.broadcast.result = {"winner": "A", "termination_reason": "tick_limit", "ticks": main.broadcast.max_tick}
	main.jump_to_end()
	check(main._ring.broadcast_snap["summary"]["tagline"].begins_with("TICK LIMIT VICTORY"), "a tick-limit winner gets a score-based finale instead of a core-capture label")
	main.broadcast.result = {"winner": "tie", "termination_reason": "all_agents_dead", "ticks": main.broadcast.max_tick}
	main.jump_to_end()
	var snap: Dictionary = main._ring.broadcast_snap
	check(snap["summary"]["tagline"].begins_with("ALL AGENTS ELIMINATED"), "a mutual elimination gets its recorded ending in the finale")
	check(snap["phase"]["sublabel"] == "ALL AGENTS ELIMINATED", "a mutual elimination gets its recorded ending in the phase HUD")
