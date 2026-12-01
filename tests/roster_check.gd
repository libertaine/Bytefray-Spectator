extends SceneTree
## Squad Roster check: the Broadcast wing cards (arena_renderer.gd roster_*),
## their recorded-activity verbs, the arena process highlight (ring_view.gd
## pointer and pin) and their isolation from Agent A.
##
##   godot --headless --path . --script res://tests/roster_check.gd
##
## Always: card and feed geometry at every supported stage size for squads of
## 1-16 processes, the row models (SYNTHETIC squads beyond 7 included), text
## fit, the recorded-activity rules, the pointer and pin paths, the help and
## legend, and Agent A isolation on the bundled presentations. With
## SPECTATOR_GT_DIR set to the AGENT-R1 Grand Tournament `showcase` folder, it
## also checks process identity, counts, recorded core events, the highlight
## following each process through playback, restart and timeline scrubbing,
## and sequential loading on the 1-, 2-, 3-, 5- and 7-process presentations.

const ArenaRenderer := preload("res://scripts/arena_renderer.gd")
const LegendView := preload("res://scripts/legend_view.gd")
const SHOWCASE := "res://fixtures/showcase/presentation"
const DEV := "res://fixtures/dev/presentation"
## Ring stage sizes: the project's logical stage is at least 1280x800 (canvas_items
## stretch, expand), so the ring is 547 px tall at 16:10, 16:9 and 21:9, and taller
## only on taller windows (4:3, 5:4, portrait).
const STAGES := [Vector2(1268, 547), Vector2(1410, 547), Vector2(1884, 547), Vector2(1268, 707), Vector2(1268, 771), Vector2(1268, 1347)]
const GT := {
	"01-1024-1536": [3, 2],  # Riposte vs Pyre Berserker
	"02-256-1356": [5, 3],  # Mirage vs Mirage Weaver
	"03-512-1586": [7, 3],  # Kudzu vs Lattice Architect
	"08-256-1153": [2, 5],  # Practice Hunter vs Mirage
	"09-256-1708": [5, 7],  # Mirage vs Kudzu
	"14-256-0002": [1, 1],  # Watchful Keeper vs Window Scout
}
## Every process id the Grand Tournament showcase records.
const GT_NAMES := ["guard", "lunge", "parry", "fury_lance", "rage_blade", "dagger", "phantom_1", "phantom_2",
	"phantom_3", "veil", "decoy_scout", "phantom_blade", "veil_warden", "taproot", "tendril_1", "tendril_2",
	"tendril_3", "tendril_4", "tendril_5", "tendril_6", "citadel_warden", "lattice_probe", "siege_lance",
	"hunter", "keeper", "main"]
const VERBS := ["READY", "MOVING", "WRITING", "CLAIMING", "ATTACKING", "BREACHING", "RECOVERING", "PROBING",
	"BREACH READ", "CORE FOUND", "SCANNING", "CONTACT", "REACQUIRED", "DEPLOYING", "DISRUPTED", "ELIMINATED"]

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
	if _frame == 2:
		var started := Time.get_ticks_msec()
		_check_geometry()
		_check_models()
		_check_text_fit()
		_check_activity_rules()
		_check_viewer(_main)
		_check_synthetic_viewer(_main)
		var gt := OS.get_environment("SPECTATOR_GT_DIR").strip_edges()
		if gt != "":
			_check_grand_tournament(_main, gt)
		else:
			print("SPECTATOR_GT_DIR not set: Grand Tournament checks skipped")
		print("roster checks run in %d ms" % (Time.get_ticks_msec() - started))
	if _frame < 3:
		return false
	print("%d checks, %d failures" % [checks, failures.size()])
	print("ROSTER CHECK %s" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)
	return true


## SYNTHETIC processes (p_00, p_01, ...) for the model checks.
func _synthetic(counts: Array) -> Array:
	var out: Array = []
	for e in counts.size():
		for k in int(counts[e]):
			out.append({"entrant": e, "actor": "AB"[e], "name": "p_%02d" % k, "role": "unit", "cell": k, "disrupted": false, "eliminated": false})
	return out


# --- geometry ----------------------------------------------------------------

func _check_geometry() -> void:
	for stage in STAGES:
		var original_feed := clampf(stage.y - 262.0, 120.0, 214.0)
		for squad in range(1, 17):
			var tag := "%s n=%d" % [stage, squad]
			var g := ArenaRenderer.roster_geometry(stage, [squad, 2])
			var card_h := float(g["card_h"])
			var feed_h := float(g["feed_h"])
			var rows := int(g["rows"])
			if squad <= 3:
				check(card_h == 224.0 and feed_h == original_feed and rows == 3 and not bool(g["overflow"]), "%s keeps the 224 px card and feed" % tag)
				continue
			check(ArenaRenderer.CARD_TOP + card_h + ArenaRenderer.WING_GAP <= stage.y - feed_h - ArenaRenderer.CARD_TOP + 0.01, "%s card stays above the feed" % tag)
			check(feed_h >= ArenaRenderer.FEED_MIN and feed_h <= original_feed, "%s feed height %.0f within range" % [tag, feed_h])
			check(ArenaRenderer.CARD_TOP + float(ArenaRenderer.ROSTER_TOP) + float(rows - 1) * float(g["pitch"]) + float(g["row_h"]) + ArenaRenderer.ROW_BOTTOM_PAD <= ArenaRenderer.CARD_TOP + card_h + 0.01, "%s every row fits inside the card" % tag)
			check(bool(g["overflow"]) == (squad > rows), "%s says exactly when processes do not fit" % tag)
			if squad <= 7:
				# Every bundled agent (at most 7 processes) fits at standard size, and the
				# turning-point feed keeps its 6 rows.
				check(squad <= rows and not bool(g["compact"]), "%s lists all %d at standard row size" % [tag, squad])
				check(int((feed_h - 36.0) / 26.0) >= 6, "%s keeps the 6-row match feed (%.0f px)" % [tag, feed_h])
			if squad <= 12:
				check(squad <= rows, "%s shows up to 12 processes on every stage" % tag)
			check(float(ArenaRenderer.roster_geometry(stage, [2, squad])["card_h"]) == card_h, "%s both cards share one height" % tag)


# --- row models ----------------------------------------------------------------

func _check_models() -> void:
	for n in range(1, 17):
		var procs := _synthetic([n, 3])
		var names: Array = []
		for p in procs:
			if int(p["entrant"]) == 0:
				names.append(p["name"])
		var roster := ArenaRenderer.roster_geometry(Vector2(1268, 547), [n, 3])
		var activity := {}
		for k in n:
			if k % 3 == 1:
				activity["A/p_%02d" % k] = {"age": k % 2, "sig": 5}
		roster["activity"] = activity
		var ma := ArenaRenderer.roster_card_model(procs, 0, roster)
		var shown := _names(ma["rows"])
		var hidden := _names(ma["hidden"])
		check(int(ma["count"]) == n and shown.size() + hidden.size() == n and _is_subsequence(shown, names), "n=%d rows stay in roster order and lose nothing" % n)
		check(String(ma["heading"]) == "SQUAD ROSTER  •  %d %s" % [n, "PROCESS" if n == 1 else "PROCESSES"], "n=%d heading states the squad size" % n)
		if n <= int(roster["rows"]):
			check(shown == names and hidden.is_empty() and String(ma["summary"]) == "", "n=%d lists every process with no summary" % n)
		else:
			check(shown.size() == int(roster["rows"]) - 1, "n=%d SYNTHETIC overflow keeps one row for the summary" % n)
			check(String(ma["summary"]).begins_with("+%d MORE" % hidden.size()) and hidden.all(func(x: String) -> bool: return String(ma["summary"]).contains(x)), "n=%d SYNTHETIC overflow names every process it leaves out" % n)
			for k in n:
				var key := "A/p_%02d" % k
				if activity.has(key) and int(activity[key]["age"]) == 0:
					check(shown.has("p_%02d" % k), "n=%d SYNTHETIC overflow keeps the active p_%02d in view" % [n, k])
			# A pinned process stays in view even while it is idle.
			for k in [0, n - 1]:
				var pinned := roster.duplicate()
				pinned["pin"] = "A/p_%02d" % k
				var mp := ArenaRenderer.roster_card_model(procs, 0, pinned)
				check(_names(mp["rows"]).has("p_%02d" % k) and _is_subsequence(_names(mp["rows"]), names), "n=%d SYNTHETIC overflow keeps the pinned p_%02d in view, in order" % [n, k])
		var active := 0
		for key in activity:
			if int(activity[key]["age"]) == 0:
				active += 1
		check(int(ma["active"]) == active and String(ma["note"]) == (("%d ACTIVE" % active) if active > 0 else ""), "n=%d counts %d active" % [n, active])
		if n >= 5:
			# A process shown as DISRUPTED or ELIMINATED is not counted as active (p_04 acts this tick).
			var marked := procs.duplicate(true)
			marked[4]["disrupted"] = true
			var mm := ArenaRenderer.roster_card_model(marked, 0, roster)
			check(int(mm["active"]) == active - 1, "n=%d does not count a disrupted process as active" % n)
	# The ring marks exactly the highlighted processes, at the cells they hold.
	var procs := _synthetic([4, 2])
	check(ArenaRenderer.roster_marks(procs, []).is_empty(), "no highlight marks nothing")
	check(ArenaRenderer.roster_marks(procs, ["A/p_02", "B/p_01", "B/zz"]) == {"A/p_02": 2, "B/p_01": 1}, "the ring marks each highlighted process at its own cell, and nothing unknown")


func _names(rows: Array) -> Array:
	var out: Array = []
	for p in rows:
		out.append(String(p["name"]))
	return out


func _is_subsequence(part: Array, whole: Array) -> bool:
	var k := 0
	for x in whole:
		if k < part.size() and part[k] == x:
			k += 1
	return k == part.size()


## Recorded process ids are never shortened in a row, at any stage size and
## beside any verb (a 4-digit cell number may be); the heading always keeps
## the process count.
func _check_text_fit() -> void:
	var font := ThemeDB.fallback_font
	for stage in STAGES:
		var wing := clampf((stage.x - minf(stage.x, stage.y) * 1.12) * 0.45, 232.0, 286.0)
		for name in GT_NAMES:
			for verb in VERBS:
				var v_sz := font.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
				var shown := ArenaRenderer._fit(font, "%s  @1023" % name, wing - 24.0 - 25.0 - v_sz.x - 14.0, 11)
				check(shown.begins_with(name + "  "), "%s %s beside %s keeps its whole name (%s)" % [stage, name, verb, shown])
		for n in [1, 2, 3, 5, 7, 12, 16]:
			var note := "%d ACTIVE" % n
			var heading := "SQUAD ROSTER  •  %d %s" % [n, "PROCESS" if n == 1 else "PROCESSES"]
			var shown := ArenaRenderer._fit(font, heading, wing - 24.0 - font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x - 8.0, 10)
			check(shown.begins_with("SQUAD ROSTER  •  %d " % n), "%s heading keeps the count %d (%s)" % [stage, n, shown])
			if n <= 7:
				check(shown == heading, "%s heading for %d processes is shown in full" % [stage, n])


# --- recorded activity ------------------------------------------------------------

func _action(process: String, kind: String, age: int, extra: Dictionary = {}) -> Dictionary:
	var a := {"actor": "A", "process": process, "entrant": 0, "kind": kind, "age": age, "outcome": "kept",
		"core_change": "", "before_owner": 0, "hits": [], "read_kind": "", "read_discovery": false, "deployment": false}
	a.merge(extra, true)
	return a


func _check_activity_rules() -> void:
	var effects := {"actions": [
		_action("rec", "write", 0, {"outcome": "took", "core_change": "recovery", "before_owner": 1}),
		_action("brk", "write", 1, {"outcome": "took", "core_change": "damage", "before_owner": 1}),
		_action("atk", "write", 0, {"outcome": "took", "before_owner": 1}),
		_action("clm", "write", 0, {"outcome": "took", "before_owner": -1}),
		_action("kpt", "write", 0),
		_action("hit", "write", 0, {"hits": [["B", "x"]]}),
		_action("ref", "write", 0, {"outcome": "refused", "core_change": "recovery"}),
		_action("old", "write", 3, {"outcome": "took", "before_owner": 1}),
		_action("mix", "write", 1, {"outcome": "took", "core_change": "recovery", "before_owner": 1}),
		_action("mix", "move", 0),
		_action("fnd", "read", 2, {"read_kind": "enemy_core", "read_discovery": true}),
		_action("prb", "read", 0, {"read_kind": "enemy_cell"}),
		_action("brd", "read", 0, {"read_kind": "own_core_damaged"}),
		_action("dep", "move", 0, {"deployment": true}),
	], "senses": [
		{"actor": "A", "process": "scn", "entrant": 0, "t": 10, "state": "pending", "age": 0, "sense_kind": ""},
		{"actor": "A", "process": "lck", "entrant": 0, "t": 9, "state": "delivered", "age": 0, "sense_kind": "reacquire"},
		{"actor": "A", "process": "fst", "entrant": 0, "t": 9, "state": "delivered", "age": 0, "sense_kind": "first_contact"},
	]}
	var act := ArenaRenderer.roster_activity(effects, 10)
	var expect := {
		"rec": ["RECOVERING", 0], "brk": ["BREACHING", 1], "atk": ["ATTACKING", 0], "clm": ["CLAIMING", 0],
		"kpt": ["WRITING", 0], "hit": ["ATTACKING", 0], "mix": ["MOVING", 0], "fnd": ["CORE FOUND", 2],
		"prb": ["PROBING", 0], "brd": ["BREACH READ", 0], "dep": ["DEPLOYING", 0], "scn": ["SCANNING", 0],
		"lck": ["REACQUIRED", 0], "fst": ["CONTACT", 0],
	}
	for p in expect:
		var rec: Dictionary = act.get("A/" + p, {})
		check(not rec.is_empty() and rec["verb"] == expect[p][0] and int(rec["age"]) == expect[p][1], "activity %s is %s at age %d (got %s)" % [p, expect[p][0], expect[p][1], rec])
	check(not act.has("A/ref") and not act.has("A/old"), "refused actions and actions older than the effect window show nothing")
	check(act["A/rec"]["event"] == "recovery" and act["A/brk"]["event"] == "damage" and int(act["A/brk"]["event_age"]) == 1, "core recovery and breach events keep their age")
	check(act["A/mix"]["event"] == "recovery" and int(act["A/mix"]["event_age"]) == 1, "a newer move keeps the earlier recovery visible as an event")
	check(act["A/mix"]["trail"] == ["", "recovery", "plain"] and act["A/fnd"]["trail"] == ["gold", "", ""], "trails are per tick, oldest first")
	# A core recovery is never labelled ATTACKING, whatever else the write did.
	var recovery := ArenaRenderer.roster_activity({"actions": [_action("r", "write", 0, {"outcome": "took", "core_change": "recovery", "before_owner": 1, "hits": [["B", "x"]]})], "senses": []}, 0)
	check(recovery["A/r"]["verb"] == "RECOVERING", "a recovery that also took an opponent's cell and hit a process reads RECOVERING")


# --- viewer: pointer, pin, help, legend, Agent A ------------------------------

func _press(main: Node, code: int) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		main.get_viewport().push_input(e)


func _click(ring: Control, pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.button_index = button
	e.pressed = true
	ring._gui_input(e)


func _hover(ring: Control, pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	ring._gui_input(e)


## Centre of `key`'s row in the drawn roster, or (-1, -1) when it has none.
func _row_center(ring: Control, key: String) -> Vector2:
	if ring._roster.is_empty():
		return Vector2(-1, -1)
	var cards: Array = ArenaRenderer.roster_card_rects(ring.size, ring._wing_width(), float(ring._roster["card_h"]))
	for e in 2:
		var rows: Array = ArenaRenderer.roster_card_model(ring.broadcast_snap["processes"], e, ring._roster)["rows"]
		for slot in rows.size():
			if ArenaRenderer.process_key(rows[slot]) == key:
				return ArenaRenderer.roster_row_rect(cards[e], slot, float(ring._roster["pitch"]), float(ring._roster["row_h"])).get_center()
	return Vector2(-1, -1)


func _anchor_cell(main: Node, key: String) -> int:
	for a in main.broadcast.state(main.index)["anchors"]:
		if "%s/%s" % [a[0], a[1]] == key:
			return int(a[2])
	return -1


func _check_viewer(main: Node) -> void:
	var ring: Control = main._ring
	# The SPEC-R0 research scaffolding is gone: no treatment switch, option or key.
	check(not main.has_method("roster_option") and not main.has_method("set_roster_style") and not ring.has_method("set_roster_style") and not ring.has_method("toggle_roster_expanded"), "no roster treatment switch remains")
	check(main.launch_options(PackedStringArray(["--roster=r0-b"])) == main.launch_options(PackedStringArray([])), "--roster= is an ignored, unrecognised option")
	check(main.load_fixture(SHOWCASE) == "", "showcase loads")
	print("test stage: ring %s" % ring.size)
	check(ring._core_wing.visible and ring.size.x >= 960.0, "the Broadcast wings are shown on the test stage (%s)" % ring.size)
	main.seek_tick(200)
	check(not ring._roster.is_empty() and ring._roster.has("activity") and float(ring._roster["card_h"]) == 224.0, "the Squad Roster draws with its activity (2 vs 2 keeps the 224 px card)")
	var before: Dictionary = ring._roster.duplicate(true)
	_press(main, KEY_F6)
	_press(main, KEY_R)
	check(ring._roster == before and ring._roster_pin == "", "F6 and R do nothing to the roster")

	# Pointing at a row marks that process on the ring; a click pins it.
	var procs: Array = ring.broadcast_snap["processes"]
	var first_key := ArenaRenderer.process_key(ArenaRenderer.roster_card_model(procs, 0, ring._roster)["rows"][0])
	var row0 := _row_center(ring, first_key)
	_hover(ring, row0)
	check(ring._roster_hover == first_key and ring._roster_highlight() == [first_key], "pointing at a row marks that process on the ring")
	check(ArenaRenderer.roster_marks(ring.broadcast_snap["processes"], ring._roster_highlight()) == {first_key: _anchor_cell(main, first_key)}, "the mark sits at the process's recorded cell")
	check(ring._roster["hover"] == first_key, "the pointed-at row is drawn highlighted")
	check(ring.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "a row shows the pointing hand")
	_click(ring, row0)
	check(ring._roster_pin == first_key and ring._roster["pin"] == first_key, "clicking a row pins it")
	_click(ring, row0)
	check(ring._roster_pin == "", "clicking it again unpins it")
	_hover(ring, Vector2(ring.size.x * 0.5, ring.size.y * 0.5))
	check(ring._roster_hover == "" and ring._roster_highlight().is_empty() and ring.mouse_default_cursor_shape == Control.CURSOR_ARROW, "leaving the roster clears the pointer")
	_click(ring, Vector2(ring.size.x * 0.5, ring.size.y * 0.5))
	var card_b: Rect2 = ArenaRenderer.roster_card_rects(ring.size, ring._wing_width(), float(ring._roster["card_h"]))[1]
	_click(ring, card_b.position + Vector2(20.0, 20.0))
	check(ring._roster_pin == "", "clicks off the rows pin nothing")
	_click(ring, row0, MOUSE_BUTTON_RIGHT)
	check(ring._roster_pin == "", "only the left button pins")
	# Pointing at one row while another is pinned marks both, once each.
	var b_key := ArenaRenderer.process_key(ArenaRenderer.roster_card_model(procs, 1, ring._roster)["rows"][0])
	_hover(ring, row0)
	_click(ring, row0)
	_hover(ring, _row_center(ring, b_key))
	check(ring._roster_highlight() == [first_key, b_key], "a pinned and a pointed-at process are both marked")
	_hover(ring, _row_center(ring, first_key))
	check(ring._roster_highlight() == [first_key], "the pinned process pointed at is marked once")
	# The pointer leaving the stage clears the pointed-at row but not the pin.
	ring.notification(Control.NOTIFICATION_MOUSE_EXIT)
	check(ring._roster_hover == "" and ring._roster_pin == first_key, "the pointer leaving the stage keeps only the pin")

	# The Technical Inspector hides the roster: no marks or targets until it closes.
	main.set_inspector_open(true)
	check(ring._roster.is_empty() and ring._roster_highlight().is_empty() and ring.roster_hit(row0).is_empty(), "the Inspector hides the roster, its marks and its targets")
	main.set_inspector_open(false)
	check(ring._roster_highlight() == [first_key], "closing the Inspector shows the pinned mark again")

	# Help and legend explain the roster in Broadcast only.
	_press(main, KEY_H)
	check(main._help.visible and main._roster_help.visible and (main._roster_help.get_child(0) as Label).text.contains("RECOVERING") and (main._roster_help.get_child(0) as Label).text.contains("Click a row"), "Broadcast help includes the Squad Roster section")
	check((main._help.get_child(0) as Label).text == main.HELP, "the keyboard help is unchanged")
	check(main._legend.text().contains("RECOVERING") and main._legend.text().contains("BREACHING") and main._legend.text().contains("pinned"), "the Broadcast legend explains the roster")

	# Agent A: nothing of the Broadcast roster survives, and nothing reacts to it.
	_hover(ring, _row_center(ring, b_key))  # an opponent process pointed at while one is pinned
	check(ring._roster_pin == first_key and ring._roster_hover == b_key, "a pin and an opponent pointer before switching")
	main.set_perspective("agent_a")
	check(ring._roster_pin == "" and ring._roster_hover == "" and ring._roster.is_empty() and ring._roster_highlight().is_empty(), "Agent A drops the pinned and pointed-at Broadcast processes")
	check(ring.roster_hit(row0).is_empty(), "Agent A has no roster hit targets")
	check(main._help.visible and not main._roster_help.visible, "the Squad Roster help is not shown in Agent A")
	check(main._legend.text() == "\n".join(LegendView.AGENT.map(func(r: Array) -> String: return r[1])), "the Agent A legend is unchanged")
	_hover(ring, row0)
	_click(ring, row0)
	check(ring._roster_pin == "" and ring._roster_hover == "", "pointer input in Agent A changes nothing")
	main.set_perspective("broadcast")
	check(ring._roster_pin == "" and ring._roster_hover == "" and ring._roster_highlight().is_empty(), "returning to Broadcast restores neither pin nor pointer")
	check(main._roster_help.visible, "the Squad Roster help returns with Broadcast")
	check(main.load_fixture("res://fixtures/no-such-presentation") != "" and main._help.visible and not main._roster_help.visible, "a rejected presentation shows no Squad Roster help")
	check(main.load_fixture(SHOWCASE) == "" and main._roster_help.visible, "the Squad Roster help returns with the next presentation")
	_press(main, KEY_H)
	check(not main._help.visible and not main._roster_help.visible, "H hides both help panels")

	# An Agent A start never prepares Broadcast, whatever the roster input.
	check(main.load_fixture(DEV, "agent_a") == "" and main.broadcast == null, "an Agent A start leaves Broadcast unread")
	_hover(ring, Vector2(40, 200))
	_click(ring, Vector2(40, 200))
	_press(main, KEY_F6)
	_press(main, KEY_R)
	main.seek_tick(5)
	check(main.broadcast == null and ring.broadcast_snap.is_empty() and ring._roster.is_empty() and ring._roster_pin == "", "roster input in Agent A leaves Broadcast unread")


## SYNTHETIC: a squad too large for the test stage, in the viewer (the
## showcase with entrant A replaced), to check overflow hit-testing: when
## activity reorders the rows, the pointed-at process is re-derived from the
## row actually under the pointer, and a pin keeps its process in view.
func _check_synthetic_viewer(main: Node) -> void:
	var ring: Control = main._ring
	check(main.load_fixture(SHOWCASE) == "", "showcase loads for the SYNTHETIC overflow")
	main.seek_tick(10)
	var n := 13
	while not bool(ArenaRenderer.roster_geometry(ring.size, [n, 2])["overflow"]) and n < 64:
		n += 1
	var procs: Array = []
	var all_names: Array = []
	for k in n:
		all_names.append("synthetic_%02d" % k)
		procs.append({"entrant": 0, "actor": "A", "name": all_names[k], "role": "unit", "cell": 10 + k, "disrupted": false, "eliminated": false})
	for p in ring.broadcast_snap["processes"]:
		if int(p["entrant"]) == 1:
			procs.append(p)
	ring.broadcast_snap["processes"] = procs
	# Recorded-shape actions (a real write record, re-attributed), so the ring can draw them.
	var template: Dictionary = {}
	for a in main.effects.actions:
		if a["kind"] == "write" and a["outcome"] != "refused":
			template = a
			break
	var real_effects: Dictionary = ring.effects.duplicate(true)
	var active := func(names: Array) -> Dictionary:
		var actions: Array = []
		for name in names:
			var a: Dictionary = template.duplicate(true)
			a.merge({"actor": "A", "process": name, "entrant": 0, "kind": "write", "age": 0, "outcome": "took", "before_owner": -1, "core_change": "", "hits": []}, true)
			actions.append(a)
		var fx: Dictionary = real_effects.duplicate(true)
		fx["actions"] = actions
		fx["senses"] = []
		return fx
	var last_two := [all_names[n - 2], all_names[n - 1]]
	ring.effects = active.call(last_two)
	ring._core_wing_inputs = []
	ring._update_wings()
	check(bool(ring._roster["overflow"]), "SYNTHETIC %d-process squad overflows the test stage %s" % [n, ring.size])
	var model := ArenaRenderer.roster_card_model(ring.broadcast_snap["processes"], 0, ring._roster)
	check(String(model["heading"]) == "SQUAD ROSTER  •  %d PROCESSES" % n and (model["hidden"] as Array).size() + (model["rows"] as Array).size() == n, "SYNTHETIC overflow counts all %d" % n)
	check(_names(model["rows"]).has(last_two[0]) and _names(model["rows"]).has(last_two[1]), "SYNTHETIC overflow keeps the active processes in view")
	var slot := (model["rows"] as Array).size() - 1
	var cards: Array = ArenaRenderer.roster_card_rects(ring.size, ring._wing_width(), float(ring._roster["card_h"]))
	var at := ArenaRenderer.roster_row_rect(cards[0], slot, float(ring._roster["pitch"]), float(ring._roster["row_h"])).get_center()
	_hover(ring, at)
	var first: String = ring._roster_hover
	check(first == ArenaRenderer.process_key(model["rows"][slot]), "SYNTHETIC overflow: the pointed-at row is the process drawn there")
	var more := ArenaRenderer.roster_row_rect(cards[0], slot + 1, float(ring._roster["pitch"]), float(ring._roster["row_h"])).get_center()
	check(ring.roster_hit(more).get("kind", "") == "more", "SYNTHETIC overflow: the +N MORE row is not a process target")
	# New activity reorders the rows under the stationary pointer.
	ring.effects = active.call(["synthetic_01", "synthetic_02"])
	ring._update_wings()
	var reordered := ArenaRenderer.roster_card_model(ring.broadcast_snap["processes"], 0, ring._roster)
	var now := ArenaRenderer.process_key(reordered["rows"][slot])
	check(now != first and ring._roster_hover == now and ring._roster_highlight() == [now], "SYNTHETIC overflow: after rows reorder, the highlight follows the row under the pointer (%s, was %s)" % [now, first])
	# A pin stays listed while idle, and is marked, when every other process acts.
	_click(ring, at)
	var pinned: String = ring._roster_pin
	ring.effects = active.call(all_names.filter(func(x: String) -> bool: return "A/" + x != pinned))
	ring._update_wings()
	var later := ArenaRenderer.roster_card_model(ring.broadcast_snap["processes"], 0, ring._roster)
	check(pinned != "" and _names(later["rows"]).has(pinned.get_slice("/", 1)) and ring._roster_highlight().has(pinned), "SYNTHETIC overflow: the pinned process stays in view and marked while idle (pin %s, rows %s, highlight %s)" % [pinned, _names(later["rows"]), ring._roster_highlight()])
	main.seek_tick(10)  # restores the recorded roster
	check(not bool(ring._roster["overflow"]), "the recorded roster replaces the SYNTHETIC one on the next frame")


# --- Grand Tournament presentations -------------------------------------------

func _check_grand_tournament(main: Node, base: String) -> void:
	var ring: Control = main._ring
	for name in GT:
		var dir := base.path_join(name).path_join("presentation")
		check(main.load_fixture(dir) == "", "%s loads" % name)
		if main.load_error != "":
			continue
		var counts: Array = GT[name]
		for tick in [0, 1, main.broadcast.max_tick / 2, main.broadcast.max_tick]:
			main.seek_tick(tick)
			_check_identity(main, "%s t%d" % [name, tick], counts)
		_check_pointing(main, name)
		_check_follow(main, name)
		# The process that makes a recorded core recovery or breach is listed, with
		# that verb, at the recorded frame, and never before it.
		var checked := 0
		for action in main.effects.actions:
			if action["outcome"] == "refused" or String(action["core_change"]) == "" or checked >= 12:
				continue
			checked += 1
			var key := "%s/%s" % [action["actor"], action["process"]]
			var verb := "RECOVERING" if action["core_change"] == "recovery" else "BREACHING"
			main.seek_frame(int(action["i"]))
			var rec: Dictionary = ring._roster["activity"].get(key, {})
			var e := int(action["entrant"])
			var model := ArenaRenderer.roster_card_model(ring.broadcast_snap["processes"], e, ring._roster)
			check(_names(model["rows"]).has(String(action["process"])), "%s t%d %s is listed when it makes a %s" % [name, int(action["t"]), key, action["core_change"]])
			check(rec.get("event", "") == action["core_change"] and int(rec.get("event_age", 9)) == 0, "%s t%d %s shows its %s at the recorded frame" % [name, int(action["t"]), key, action["core_change"]])
			# A recovery outranks a breach made earlier in the same tick, so either core verb may lead.
			check(rec.get("verb", "") == verb or rec.get("verb", "") in ["RECOVERING", "BREACHING"], "%s t%d %s reads %s (got %s)" % [name, int(action["t"]), key, verb, rec.get("verb", "")])
			if action["core_change"] == "recovery":
				check(rec.get("verb", "") != "ATTACKING", "%s t%d %s: a core recovery never reads ATTACKING" % [name, int(action["t"]), key])
			if _first_core_change_in_tick(main, action):
				main.seek_frame(int(action["i"]) - 1)
				var before: Dictionary = ring._roster["activity"].get(key, {})
				check(not (before.get("event", "") == action["core_change"] and int(before.get("event_age", 9)) == 0), "%s t%d %s is not shown before it happens" % [name, int(action["t"]), key])
		if name != "14-256-0002":
			check(checked > 0, "%s has recorded core events to check" % name)
	_check_sequential(main, base)


## True when the process made no earlier change of this kind to a core in the same tick.
func _first_core_change_in_tick(main: Node, action: Dictionary) -> bool:
	for other in main.effects.actions:
		if int(other["i"]) >= int(action["i"]):
			break
		if other["actor"] == action["actor"] and other["process"] == action["process"] and int(other["t"]) == int(action["t"]) and other["core_change"] == action["core_change"] and other["outcome"] != "refused":
			return false
	return true


func _check_identity(main: Node, tag: String, counts: Array) -> void:
	var ring: Control = main._ring
	var state: Dictionary = main.broadcast.state(main.index)
	var procs: Array = ring.broadcast_snap["processes"]
	for e in 2:
		var anchors: Array = []
		for a in state["anchors"]:
			if int(main.broadcast.entrant_index[String(a[0])]) == e:
				anchors.append("%s/%s@%d" % [a[0], a[1], int(a[2])])
		var model := ArenaRenderer.roster_card_model(procs, e, ring._roster)
		var listed: Array = []
		for p in model["rows"]:
			listed.append("%s/%s@%d" % [p["actor"], p["name"], int(p["cell"])])
		check(int(model["count"]) == counts[e] and anchors.size() == counts[e], "%s entrant %d has %d processes (got %d)" % [tag, e, counts[e], int(model["count"])])
		check(String(model["heading"]) == "SQUAD ROSTER  •  %d %s" % [counts[e], "PROCESS" if counts[e] == 1 else "PROCESSES"], "%s entrant %d heading counts %d" % [tag, e, counts[e]])
		check(listed == anchors, "%s entrant %d lists every recorded anchor, in order" % [tag, e])
		check(String(model["summary"]) == "" and (model["hidden"] as Array).is_empty(), "%s entrant %d hides nothing" % [tag, e])


## Pointing at each row marks exactly that process, at its recorded cell.
func _check_pointing(main: Node, name: String) -> void:
	var ring: Control = main._ring
	main.seek_tick(maxi(1, main.broadcast.max_tick / 3))
	for e in 2:
		for p in ArenaRenderer.roster_card_model(ring.broadcast_snap["processes"], e, ring._roster)["rows"]:
			var key := ArenaRenderer.process_key(p)
			_hover(ring, _row_center(ring, key))
			check(ring._roster_hover == key and ring._roster_highlight() == [key], "%s pointing at %s marks it" % [name, key])
			check(ArenaRenderer.roster_marks(ring.broadcast_snap["processes"], ring._roster_highlight()) == {key: _anchor_cell(main, key)}, "%s %s is marked at its recorded cell" % [name, key])
	_hover(ring, Vector2(ring.size.x * 0.5, ring.size.y * 0.5))


## A pinned process stays marked at its own recorded cell through playback,
## timeline scrubbing in both directions and restart; the mark moves with it.
func _check_follow(main: Node, name: String) -> void:
	var ring: Control = main._ring
	var last: int = main.broadcast.max_tick
	# Pin the process of entrant B (the restricted perspective's opponent) whose
	# anchor moves most often, so the check sees the mark move.
	var key := _busiest_mover(main, 1)
	main.seek_tick(1)
	_hover(ring, _row_center(ring, key))
	_click(ring, _row_center(ring, key))
	_hover(ring, Vector2(ring.size.x * 0.5, ring.size.y * 0.5))
	check(ring._roster_pin == key, "%s pins %s" % [name, key])
	var cells := {}
	var order: Array = []
	for k in 12:
		order.append(int(float(last) * float(k) / 11.0))
	order += [last / 2, 3, last, 1, last / 3, last - 1]  # scrub backwards and forwards
	for tick in order:
		main.seek_tick(tick)
		var want := _anchor_cell(main, key)
		cells[want] = true
		check(ArenaRenderer.roster_marks(ring.broadcast_snap["processes"], ring._roster_highlight()) == {key: want}, "%s t%d the pinned %s is marked at its cell %d" % [name, tick, key, want])
	# Playback from the middle: each drawn frame marks the process where it is.
	main.seek_tick(maxi(1, last / 2 - 2))
	main.set_playing(true)
	for f in 20:
		main._process(1.0 / 20.0)
		check(ArenaRenderer.roster_marks(ring.broadcast_snap["processes"], ring._roster_highlight()) == {key: _anchor_cell(main, key)}, "%s playback frame %d marks %s where it is" % [name, main.index, key])
	main.set_playing(false)
	main.restart()
	check(ring._roster_pin == key and ArenaRenderer.roster_marks(ring.broadcast_snap["processes"], ring._roster_highlight()) == {key: _anchor_cell(main, key)}, "%s restart keeps the pin on %s at its opening cell" % [name, key])
	if name != "14-256-0002":
		check(cells.size() > 1, "%s the pinned %s moved during the checks (%d cells)" % [name, key, cells.size()])
	_click(ring, _row_center(ring, key))
	check(ring._roster_pin == "", "%s unpins %s" % [name, key])


func _busiest_mover(main: Node, entrant: int) -> String:
	var moves := {}
	var last := {}
	for i in main.broadcast.frame_count():
		for a in main.broadcast.state(i)["anchors"]:
			if int(main.broadcast.entrant_index[String(a[0])]) != entrant:
				continue
			var key := "%s/%s" % [a[0], a[1]]
			moves[key] = int(moves.get(key, 0)) + (1 if last.has(key) and int(last[key]) != int(a[2]) else 0)
			last[key] = int(a[2])
	var best := ""
	for key in moves:
		if best == "" or int(moves[key]) > int(moves[best]):
			best = key
	return best


## Opening presentations one after another (from Agent A, from an Agent A
## start, with a pin and an opponent pointed at): each starts with nothing
## pinned or pointed at, shows only its own processes, and sizes its cards for
## its own squads.
func _check_sequential(main: Node, base: String) -> void:
	var ring: Control = main._ring
	var order := ["08-256-1153", "03-512-1586", "01-1024-1536", "09-256-1708", "14-256-0002", "08-256-1153", "02-256-1356"]
	for k in order.size():
		var name: String = order[k]
		if ring.mode == "broadcast" and not ring._roster.is_empty():
			var procs: Array = ring.broadcast_snap["processes"]
			var pin := ArenaRenderer.process_key(procs[procs.size() - 1])
			_hover(ring, _row_center(ring, pin))
			_click(ring, _row_center(ring, pin))
			_hover(ring, _row_center(ring, ArenaRenderer.process_key(procs[0])))
			check(ring._roster_pin == pin and ring._roster_hover != "", "sequential %d pin and pointer set before loading %s" % [k, name])
		main.set_perspective("agent_a" if k % 2 == 1 else "broadcast")
		var dir := base.path_join(name).path_join("presentation")
		# Every third one is an Agent A start (Broadcast prepared on the switch below).
		var error: String = main.load_fixture(dir, "agent_a") if k % 3 == 2 else main.open_presentation(dir)
		check(error == "", "sequential %s opens" % name)
		check(ring._roster_pin == "" and ring._roster_hover == "" and ring._roster_highlight().is_empty(), "sequential %s starts with nothing pinned or pointed at" % name)
		main.set_perspective("broadcast")
		main.seek_tick(1)
		check(ring._roster_pin == "" and ring._roster_highlight().is_empty(), "sequential %s Broadcast shows no carried-over mark" % name)
		var counts: Array = GT[name]
		var expect := ArenaRenderer.roster_geometry(ring.size, counts)
		check(float(ring._roster["card_h"]) == float(expect["card_h"]), "sequential %s cards sized for its own squads" % name)
		_check_identity(main, "sequential %s" % name, counts)
