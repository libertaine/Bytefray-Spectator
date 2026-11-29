extends SceneTree
## Agent A startup isolation: an Agent A start never reads, verifies, parses or
## prepares broadcast.json, and behaves exactly like an Agent A view reached
## through Broadcast. Broadcast's file is prepared on its first entry, once,
## and a Broadcast file that fails verification then rejects the presentation.
##
## Run: godot --headless --path . --script res://tests/agent_a_startup_check.gd
## Exit code 0 = pass, 1 = failure (each failure is printed).
## Modified copies are written under user://agent_a_startup_check only.

const SHOWCASE := "res://fixtures/showcase/presentation"
const DEV := "res://fixtures/dev/presentation"
const SAMPLE := "res://fixtures/production_sample/presentation"
const WORK := "user://agent_a_startup_check"
const FILES := ["manifest.json", "broadcast.json", "agent_a.json"]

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
		_main.set_process(false)  # playback is driven explicitly below
		_main.set_sound_enabled(true)
		_run(_main)
		_main.set_playing(false)
		_main.queue_free()
	if _frame < 4:
		return false
	print("%d checks, %d failures" % [checks, failures.size()])
	print("AGENT A STARTUP CHECK %s" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)
	return true


func _run(main: Node) -> void:
	for dir in [SHOWCASE, DEV, SAMPLE]:
		_check_restricted_start(main, dir)
		_check_agent_workflows(main, dir)
		_check_first_broadcast_entry(main, dir)
	_check_keyboard(main)
	_check_speed_policy(main)
	_check_reloading(main)
	_check_switch_during_playback(main)
	_check_content_independence(main)
	_check_deferred_rejections(main)
	_check_eager_rejections(main)


# --- helpers ---------------------------------------------------------------

## True when nothing derived from broadcast.json exists in the viewer.
func _restricted(main: Node) -> bool:
	return (
		main.broadcast == null and main.effects == null and main.telemetry == null
		and main._ring.entrants.is_empty() and main._ring.broadcast_snap.is_empty()
		and main._ring.effects.is_empty() and main._ring.cores.is_empty() and main._ring.banner == ""
		and main._hud._snap.is_empty() and main._story_timeline._telemetry == null
	)


func _broadcast_first(main: Node, dir: String) -> String:
	var error: String = main.load_fixture(dir)
	main.apply_launch_options(main.launch_options(PackedStringArray(["--perspective=agent_a"])))
	return error


func _restricted_start(main: Node, dir: String) -> String:
	# The same calls _ready() makes for `-- --fixture=<dir> --perspective=agent_a`.
	var error: String = main.load_fixture(dir, "agent_a")
	main.apply_launch_options(main.launch_options(PackedStringArray(["--perspective=agent_a"])))
	return error


## Everything an Agent A viewer can see or hear about its position and controls.
func _agent_surface(main: Node) -> Array:
	var chips: Array = []
	for child in main._chip_bar.get_children():
		chips.append(String(child.get("text")))
	return [
		main.perspective, main.index, main.current_tick(), main.ticks_per_second, main._speed_button.selected,
		main._perspective_button.selected, main._title.text, main._caption.text, main._side.text,
		main._position_label.text, main.get_window().title, main._timeline.max_value, main._timeline.value,
		main._ring.agent_info.duplicate(true), main._hud._agent_info.duplicate(true),
		main._story_timeline._story_chips.duplicate(true), main._story_timeline.max_value, chips,
		main._footer.text, main.inspector_open, main._ring.rendering_mode, main._ring.presentation_style,
		main._ring.auto_camera, main._camera_button.visible, main._victory_bar.visible, main.slow_mo, main.playing,
	]


func _broadcast_surface(main: Node) -> Array:
	return [
		main.perspective, main.index, main.current_tick(), main.ticks_per_second, main._speed_button.selected,
		main._title.text, main._caption.text, main._side.text, main._position_label.text, main.get_window().title,
		main._timeline.max_value, main._timeline.value, JSON.stringify(main._ring.broadcast_snap).sha256_text(),
		JSON.stringify(main._hud._snap).sha256_text(), main._story_timeline.max_value,
		main._story_timeline._story_chips.size(), main._footer.text, main._victory_bar.visible,
	]


func _key(main: Node, code: Key, shift := false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = pressed
		main.get_viewport().push_input(event)


func _copy(source: String, name: String) -> String:
	var target := WORK.path_join(name)
	DirAccess.make_dir_recursive_absolute(target)
	for file in FILES:
		var from := source.path_join(file)
		if FileAccess.file_exists(from):
			_write(target, file, FileAccess.get_file_as_bytes(from))
	return target


func _write(dir: String, file: String, bytes: PackedByteArray) -> void:
	var out := FileAccess.open(dir.path_join(file), FileAccess.WRITE)
	out.store_buffer(bytes)
	out.close()


func _manifest(dir: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("manifest.json")))


func _save_manifest(dir: String, manifest: Dictionary) -> void:
	_write(dir, "manifest.json", JSON.stringify(manifest).to_utf8_buffer())


## Replaces broadcast.json and records the new bytes in the manifest, so the
## file passes size and digest checks and fails only where intended.
func _replace_broadcast(dir: String, bytes: PackedByteArray, frames := -1) -> void:
	_write(dir, "broadcast.json", bytes)
	var manifest := _manifest(dir)
	var entry: Dictionary = manifest["presentation"]["broadcast"]
	entry["bytes"] = bytes.size()
	entry["sha256"] = _sha256(bytes)
	if frames >= 0:
		entry["frames"] = frames
	_save_manifest(dir, manifest)


static func _sha256(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()


## A shorter, still verified copy: both documents end at `last_tick`.
func _truncated(source: String, name: String, last_tick: int, tick_limit: int) -> String:
	var dir := _copy(source, name)
	var manifest := _manifest(dir)
	for key in ["broadcast", "agent_a"]:
		var entry: Dictionary = manifest["presentation"][key]
		var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(entry["path"])))
		document["frames"] = (document["frames"] as Array).filter(func(f: Dictionary) -> bool: return int(f["t"]) <= last_tick)
		if key == "broadcast":
			document["result"]["ticks"] = last_tick
		var bytes := JSON.stringify(document).to_utf8_buffer()
		_write(dir, entry["path"], bytes)
		entry["bytes"] = bytes.size()
		entry["sha256"] = _sha256(bytes)
		entry["frames"] = (document["frames"] as Array).size()
	manifest["match"]["tick_limit"] = tick_limit
	manifest["match"]["ticks"] = last_tick
	_save_manifest(dir, manifest)
	return dir


func _rejected_state(main: Node, label: String) -> void:
	check(main.broadcast == null and main.effects == null and main.telemetry == null and main.agent == null and main.manifest.is_empty(), "%s: nothing from it is kept" % label)
	check(main._title.text == "Fixture rejected" and main._ring.state.is_empty() and main._footer.text == "Nothing is shown from an unverified fixture.", "%s: nothing from it is shown" % label)
	check(main._play_button.disabled and main._perspective_button.disabled and main._speed_button.disabled and not main._jump.editable, "%s: controls are disabled" % label)
	check(main.get_window().title.ends_with("presentation rejected"), "%s: the window title says it was rejected" % label)
	check(not main.playing and not main.slow_mo and main.sound.active_voices() == 0 and main.intro_left() == 0.0, "%s: playback and sound stop" % label)


# --- restricted start --------------------------------------------------------

func _check_restricted_start(main: Node, dir: String) -> void:
	var label: String = dir.get_base_dir().get_file()
	check(_restricted_start(main, dir) == "", "%s: Agent A start succeeds" % label)
	check(main.perspective == "agent_a" and main._perspective_button.selected == 1, "%s: starts in Agent A" % label)
	check(main.index == 0 and main.current_tick() == 0 and not main.playing, "%s: starts paused at tick 0" % label)
	check(_restricted(main), "%s: Agent A start prepares nothing from broadcast.json" % label)
	check(main.agent != null and main.tick_limit == int(main.manifest["match"]["tick_limit"]), "%s: Agent A model and public limit" % label)
	var expected: int = main.SHORT_MATCH_SPEED if main.tick_limit <= main.SHORT_MATCH_MAX_TICKS else main.DEFAULT_SPEED
	check(main._speed_button.selected == expected and not main._speed_is_explicit, "%s: automatic speed from the public limit" % label)
	var restricted := _agent_surface(main)
	check(_broadcast_first(main, dir) == "", "%s: Broadcast-first reload" % label)
	check(main.broadcast != null, "%s: a Broadcast-first load prepares Broadcast" % label)
	check(_agent_surface(main) == restricted, "%s: the Agent A start shows exactly what Broadcast-then-Agent A shows" % label)


## Every Agent A workflow, on a restricted start and on a Broadcast-first start:
## the surfaces and sounds must match step by step, and the restricted start
## must never prepare Broadcast.
func _check_agent_workflows(main: Node, dir: String) -> void:
	var label: String = dir.get_base_dir().get_file()
	var runs: Array = []
	for restricted in [true, false]:
		if restricted:
			_restricted_start(main, dir)
		else:
			_broadcast_first(main, dir)
		var steps: Array = []
		var still_restricted := true
		var actions: Array = [
			func() -> void: main.seek_tick(20),
			func() -> void: main.step_frame(1),
			func() -> void: main.step_tick(1),
			func() -> void: main.step_tick(-1),
			func() -> void: main.step_frame(-1),
			func() -> void: main.jump_to_end(),
			func() -> void: main.restart(),
			func() -> void: main.jump_to_tick("12"),
			func() -> void: main.set_inspector_open(true),
			func() -> void: main.set_rendering_mode("classic"),
			func() -> void: main.seek_tick(3),
			func() -> void: main.set_rendering_mode("filled_arcs"),
			func() -> void: main.set_inspector_open(false),
			func() -> void: main.set_auto_camera(true),
			func() -> void: main.set_slow_mo(true),
			func() -> void: main.set_slow_mo(false),
			func() -> void: main.set_speed_index(4),
			func() -> void: main.set_speed_index(main.DEFAULT_SPEED, false),
		]
		for action in actions:
			action.call()
			steps.append(_agent_surface(main))
			still_restricted = still_restricted and (not restricted or _restricted(main))
		main.sound.take_played()
		main.start_standard_replay()
		var played: Array = []
		for i in 240:
			main._process(1.0 / 30.0)
			played.append([main.index, main.sound.take_played()])
			still_restricted = still_restricted and (not restricted or _restricted(main))
		steps.append(_agent_surface(main))
		main.start_slow_mo_replay()
		for i in 30:
			main._process(1.0 / 30.0)
			played.append([main.index, main.sound.take_played()])
		steps.append(_agent_surface(main))
		main.set_playing(false)
		main.set_slow_mo(false)
		main.set_speed_index(main.SPEEDS.size() - 1)
		main.restart()
		main.set_playing(true)
		for i in 600:
			main._process(0.25)
			if not main.playing:
				break
		steps.append(_agent_surface(main))
		still_restricted = still_restricted and (not restricted or _restricted(main))
		main.set_playing(false)
		main.set_auto_camera(false)
		if restricted:
			check(still_restricted, "%s: no Agent A workflow prepares Broadcast" % label)
		runs.append([steps, played])
	check(runs[0][0] == runs[1][0], "%s: Agent A workflows show the same thing either way" % label)
	check(runs[0][1] == runs[1][1], "%s: Agent A playback and sounds are the same either way" % label)


# --- first Broadcast entry and switching -------------------------------------

func _check_first_broadcast_entry(main: Node, dir: String) -> void:
	var label: String = dir.get_base_dir().get_file()
	_broadcast_first(main, dir)
	var expected_ticks: int = main.broadcast.max_tick
	main.set_perspective("broadcast")
	var eager_broadcast := _broadcast_surface(main)
	main.seek_tick(7)
	var eager_seek := _broadcast_surface(main)

	_restricted_start(main, dir)
	main.set_perspective("broadcast")
	check(main.perspective == "broadcast" and main.load_error.is_empty(), "%s: first Broadcast entry succeeds" % label)
	check(main.broadcast != null and main.broadcast.max_tick == expected_ticks, "%s: Broadcast prepared on first entry" % label)
	check(_broadcast_surface(main) == eager_broadcast, "%s: first Broadcast entry shows what an eager load shows" % label)
	main.seek_tick(7)
	check(_broadcast_surface(main) == eager_seek, "%s: seeking after first entry matches" % label)
	var prepared: Array = [main.broadcast, main.effects, main.telemetry]
	for i in 10:
		main.set_perspective("agent_a" if main.perspective == "broadcast" else "broadcast")
	check(main.perspective == "broadcast", "%s: ten switches end in Broadcast" % label)
	check(is_same(prepared[0], main.broadcast) and is_same(prepared[1], main.effects) and is_same(prepared[2], main.telemetry), "%s: Broadcast is prepared once and kept" % label)
	check(main.prepare_broadcast() == "" and is_same(prepared[0], main.broadcast), "%s: preparing again reuses the models" % label)
	main.restart()
	check(main.current_tick() == 0 and main.perspective == "broadcast", "%s: restart in Broadcast after first entry" % label)
	main.set_perspective("agent_a")
	main.restart()
	check(main.current_tick() == 0 and main.perspective == "agent_a", "%s: restart in Agent A after Broadcast was prepared" % label)


func _check_keyboard(main: Node) -> void:
	_restricted_start(main, SAMPLE)
	var keys := [KEY_RIGHT, KEY_LEFT, KEY_END, KEY_HOME, KEY_I, KEY_V, KEY_S, KEY_S, KEY_MINUS, KEY_EQUAL, KEY_L, KEY_L, KEY_M, KEY_M, KEY_H, KEY_H, KEY_I]
	for code in keys:
		_key(main, code)
	_key(main, KEY_RIGHT, true)
	_key(main, KEY_SPACE)
	for i in 30:
		main._process(1.0 / 30.0)
	_key(main, KEY_SPACE)
	check(main.perspective == "agent_a" and _restricted(main), "every Agent A key leaves Broadcast unprepared")
	_key(main, KEY_TAB)
	check(main.perspective == "broadcast" and main.broadcast != null, "Tab prepares and shows Broadcast")
	_key(main, KEY_TAB)
	_key(main, KEY_TAB)
	check(main.perspective == "broadcast" and main.load_error.is_empty(), "repeated Tab keeps switching")
	main.set_perspective("agent_a")
	main._perspective_button.item_selected.emit(0)
	check(main.perspective == "broadcast", "the perspective menu switches into Broadcast")


func _check_speed_policy(main: Node) -> void:
	var short := _truncated(SAMPLE, "short_40", 40, 1000)  # hidden length 40, public limit 1000
	var limited := _copy(SAMPLE, "limit_60")  # hidden length 120, public limit 60
	var manifest := _manifest(limited)
	manifest["match"]["tick_limit"] = 60
	_save_manifest(limited, manifest)
	var tps := func() -> float: return main.SPEEDS[main._speed_button.selected]

	check(_restricted_start(main, short) == "", "a truncated presentation opens in Agent A")
	check(main.ticks_per_second == 5.0 and tps.call() == 5.0 and _restricted(main), "Agent A judges a 40-tick match by its public limit 1000")
	main.set_perspective("broadcast")
	check(main.broadcast.max_tick == 40 and main.ticks_per_second == 2.0 and tps.call() == 2.0, "automatic Broadcast judges by the prepared duration")
	main.set_perspective("agent_a")
	check(main.ticks_per_second == 5.0, "automatic Agent A again after the switch back")
	main.start_standard_replay()
	check(main.ticks_per_second == 5.0 and main.current_tick() == 0, "replay keeps the automatic Agent A rate")
	main.set_playing(false)

	check(_restricted_start(main, limited) == "", "a limit-60 presentation opens in Agent A")
	check(main.ticks_per_second == 2.0 and _restricted(main), "Agent A at public limit 60 is 2 ticks/s")
	main.set_perspective("broadcast")
	check(main.ticks_per_second == 5.0, "Broadcast of the 120-tick match is 5 ticks/s")
	main.set_perspective("agent_a")
	check(main.ticks_per_second == 2.0, "Agent A returns to 2 ticks/s")

	_restricted_start(main, short)
	main._speed_button.item_selected.emit(main.SPEEDS.find(5.0))  # reselect the displayed rate
	main.set_perspective("broadcast")
	check(main.ticks_per_second == 5.0 and main._speed_is_explicit, "an explicit selection made before Broadcast was prepared persists")
	main.load_fixture(short, "agent_a")
	main.apply_launch_options(main.launch_options(PackedStringArray(["--perspective=agent_a", "--speed=20"])))
	main.set_perspective("broadcast")
	main.set_perspective("agent_a")
	check(main.ticks_per_second == 20.0 and tps.call() == 20.0, "--speed persists through the first Broadcast entry")


func _check_reloading(main: Node) -> void:
	_restricted_start(main, SHOWCASE)
	main.set_perspective("broadcast")
	check(main.broadcast.max_tick == 477, "showcase prepared")
	check(main.load_fixture(SAMPLE, "agent_a") == "", "Agent A reload of another presentation")
	check(_restricted(main) and main.perspective == "agent_a" and main.current_tick() == 0, "an Agent A reload drops the previous Broadcast and prepares none")
	main.set_perspective("broadcast")
	check(main.broadcast.max_tick == 120, "the reloaded presentation's own Broadcast is prepared")
	main.set_perspective("agent_a")
	main.seek_tick(30)
	main.set_playing(true)
	main._process(0.2)
	check(main.load_fixture(SHOWCASE, "agent_a") == "" and not main.playing and main.current_tick() == 0, "an Agent A reload during playback starts paused at the beginning")
	check(_restricted(main) and main.sound.active_voices() == 0, "nothing carries over into the Agent A reload")
	check(main.load_fixture(SAMPLE) == "" and main.perspective == "broadcast" and main.broadcast != null, "a default reload opens and prepares Broadcast")
	main.set_perspective("agent_a")
	check(main.open_presentation(SHOWCASE) == "" and main.perspective == "broadcast" and main.broadcast != null, "File > Open from Agent A opens in Broadcast, as before")
	check(main.load_fixture(SAMPLE, "inspector") == "" and main.perspective == "broadcast", "an unknown perspective opens Broadcast")


## Preparing Broadcast during playback must not count as playback time.
func _check_switch_during_playback(main: Node) -> void:
	var positions: Array = []
	for restricted in [true, false]:
		if restricted:
			_restricted_start(main, SHOWCASE)
		else:
			_broadcast_first(main, SHOWCASE)
		main.set_speed_index(main.SPEEDS.find(20.0))
		main.seek_tick(10)
		main.set_playing(true)
		for i in 6:
			main._process(1.0 / 60.0)
		main.set_perspective("broadcast")
		var stall: float = main._stall_left
		if restricted:
			check(stall > 0.0, "a switch during playback records the preparation time (%.3f s)" % stall)
		else:
			check(stall == 0.0, "no preparation time when Broadcast was already prepared")
		var at_switch: int = main.index
		# The frames after the switch carry the preparation time; split so the
		# comparison does not depend on floating-point rounding of a sum.
		main._process(stall * 0.5)
		main._process(stall * 0.5)
		check(main._stall_left < 1e-9 and main.index == at_switch, "the preparation time is used up without advancing playback")
		main._process(0.1)
		positions.append([at_switch, main.index, main.current_tick()])
		main.set_playing(false)
	check(positions[0] == positions[1], "playback continues from the switch as if Broadcast had been prepared: %s" % [positions])
	_restricted_start(main, SHOWCASE)
	main.set_perspective("broadcast")
	check(main._stall_left == 0.0, "a paused switch records no playback time")


# --- malformed and tampered Broadcast files ----------------------------------

func _check_content_independence(main: Node) -> void:
	for source in [SAMPLE, SHOWCASE]:
		var label: String = source.get_base_dir().get_file()
		_restricted_start(main, source)
		var reference := _agent_surface(main)
		var tampered := _copy(source, "same_size_" + label)
		var bytes := FileAccess.get_file_as_bytes(tampered.path_join("broadcast.json"))
		bytes.fill(0x78)  # same size, nothing like the verified file
		_write(tampered, "broadcast.json", bytes)
		check(_restricted_start(main, tampered) == "", "%s: Agent A starts with replaced Broadcast contents" % label)
		check(_restricted(main) and _agent_surface(main) == reference, "%s: Agent A shows the same thing whatever broadcast.json contains" % label)
		main.seek_tick(25)
		var later := _agent_surface(main)
		_restricted_start(main, source)
		main.seek_tick(25)
		check(_agent_surface(main) == later, "%s: and at a later position" % label)
		_restricted_start(main, tampered)
		main.set_perspective("broadcast")
		check(main.load_error == "broadcast.json SHA-256 does not match the manifest", "%s: first Broadcast entry rejects the replaced file (%s)" % [label, main.load_error])
		_rejected_state(main, "%s replaced Broadcast" % label)
		check(main.load_fixture(tampered) == "broadcast.json SHA-256 does not match the manifest", "%s: an eager load rejects it as before" % label)


func _check_deferred_rejections(main: Node) -> void:
	var cases := {
		"not JSON": [_not_json, "broadcast.json is not a JSON object"],
		"wrong schema": [_wrong_schema, "broadcast.json has an unexpected schema"],
		"frame count": [_wrong_frame_count, "broadcast.json frame count does not match the manifest"],
		"changed byte": [_changed_byte, "broadcast.json SHA-256 does not match the manifest"],
	}
	for label in cases:
		var dir := _copy(SAMPLE, "deferred_" + label.replace(" ", "_"))
		cases[label][0].call(dir)
		check(_restricted_start(main, dir) == "" and _restricted(main), "%s: Agent A starts without reading broadcast.json" % label)
		main.seek_tick(15)
		main.set_playing(true)
		main._process(0.3)
		main.set_perspective("broadcast")
		check(main.load_error == cases[label][1], "%s: rejected on first Broadcast entry (%s)" % [label, main.load_error])
		_rejected_state(main, label)
		check(main.prepare_broadcast() == cases[label][1], "%s: preparing again reports the same rejection" % label)
		main.set_perspective("agent_a")
		_key(main, KEY_SPACE)
		_key(main, KEY_TAB)
		check(main.load_error == cases[label][1] and not main.playing and main._title.text == "Fixture rejected", "%s: a rejected presentation ignores playback keys" % label)
		check(main.load_fixture(dir) == cases[label][1], "%s: an eager load reports the same rejection" % label)
	check(main.open_presentation(SAMPLE) == "" and main.broadcast != null and not main._play_button.disabled, "a good presentation opens after a deferred rejection")


func _not_json(dir: String) -> void:
	_replace_broadcast(dir, "not json at all".to_utf8_buffer())


func _wrong_schema(dir: String) -> void:
	_replace_broadcast(dir, JSON.stringify({"schema": "x", "schema_version": 1, "frames": []}).to_utf8_buffer(), 0)


func _wrong_frame_count(dir: String) -> void:
	var manifest := _manifest(dir)
	manifest["presentation"]["broadcast"]["frames"] = int(manifest["presentation"]["broadcast"]["frames"]) + 1
	_save_manifest(dir, manifest)


func _changed_byte(dir: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(dir.path_join("broadcast.json"))
	bytes[bytes.size() / 2] = bytes[bytes.size() / 2] ^ 1
	_write(dir, "broadcast.json", bytes)


## Problems visible without reading broadcast.json still reject an Agent A start.
func _check_eager_rejections(main: Node) -> void:
	var missing := _copy(SAMPLE, "missing_broadcast")
	DirAccess.remove_absolute(missing.path_join("broadcast.json"))
	var truncated := _copy(SAMPLE, "truncated_broadcast")
	var bytes := FileAccess.get_file_as_bytes(truncated.path_join("broadcast.json"))
	_write(truncated, "broadcast.json", bytes.slice(0, bytes.size() - 1))
	var unsafe := _copy(SAMPLE, "unsafe_broadcast_path")
	var manifest := _manifest(unsafe)
	manifest["presentation"]["broadcast"]["path"] = "../broadcast.json"
	_save_manifest(unsafe, manifest)
	var version := _copy(SAMPLE, "broadcast_version_2")
	manifest = _manifest(version)
	manifest["presentation"]["broadcast"]["schema_version"] = 2
	_save_manifest(version, manifest)
	var unlisted := _copy(SAMPLE, "unlisted_broadcast")
	manifest = _manifest(unlisted)
	(manifest["presentation"] as Dictionary).erase("broadcast")
	_save_manifest(unlisted, manifest)
	var agent := _copy(SAMPLE, "changed_agent")
	bytes = FileAccess.get_file_as_bytes(agent.path_join("agent_a.json"))
	bytes[bytes.size() / 2] = bytes[bytes.size() / 2] ^ 1
	_write(agent, "agent_a.json", bytes)
	var cases := {
		missing: "broadcast.json is missing",
		truncated: "broadcast.json size does not match the manifest",
		unsafe: "unsafe presentation path",
		version: "broadcast.json has an unexpected schema",
		unlisted: "manifest lists no broadcast presentation",
		agent: "agent_a.json SHA-256 does not match the manifest",
	}
	for dir in cases:
		var label: String = String(dir).get_file()
		main.open_presentation(SAMPLE)
		var error: String = main.load_fixture(dir, "agent_a")
		check(error == cases[dir], "%s: an Agent A start is rejected with '%s' (got '%s')" % [label, cases[dir], error])
		_rejected_state(main, label)
		check(main.load_fixture(dir) == cases[dir], "%s: a Broadcast start is rejected the same way" % label)
