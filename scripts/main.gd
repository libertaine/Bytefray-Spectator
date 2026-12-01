extends Control
## Bytefray Spectator main screen: loads a verified fixture and plays it back
## in the broadcast or Agent A perspective.
##
## VIS-R0 Arena Broadcast presentation wraps the verified models in a televised
## broadcast stage (scoreboard, luminous arena ring, core fortress armor strips,
## squad roster, progressive telemetry scrubber, clickable turning-point chips,
## victory ceremony with slow-mo replay, and subtle tension audio) while
## preserving a 1-key Technical Inspector mode (`I`) and strict Broadcast vs.
## Agent A information isolation.
##
## Perspectives are separate models built from separate files. Switching maps
## the position on tick boundaries only (never a global decision index), so the
## agent perspective cannot be positioned by hidden opponent activity. The agent
## perspective shows only the public tick limit, never when the match ends.
##
## Each perspective starts from its own file. An Agent A start (launch option
## or load_fixture(dir, "agent_a")) verifies and parses manifest.json and
## agent_a.json only; broadcast.json is checked for presence and size without
## being read. Broadcast's file is read, verified, parsed and prepared on its
## first use (the first switch into Broadcast, or --check), on demand and never
## in the background, so nothing Agent A's start does or waits for depends on
## the hidden match. A Broadcast file that fails verification then rejects the
## whole presentation, exactly as it would have when opened in Broadcast.
##
## Playback gives every recorded frame of a tick an equal, in-order share of
## that tick's time, so at slow speeds each action of a tick appears in turn.
## (At faster speeds a display frame can span several recorded frames; the
## effects persist for 3 ticks, so the ring still shows them.) Each
## perspective is paced by its own frames only.
##
## Launch options (after `--`): --fixture=showcase|dev|<dir> (default
## showcase), --perspective=broadcast|agent_a, --tick=<n>, --speed=<ticks/s>
## (one of SPEEDS), --rendering=classic|filled_arcs, --play and --check
## (report whether the presentation verifies, then exit 0 or 1). The same
## viewer opens any presentation directory from File > Open Presentation
## (Ctrl+O) or by dropping the folder (or its manifest.json) on the window;
## how it was started makes no difference to what it shows.
##
## Sound effects play only while playing, for the recorded frames playback has
## just passed, from the current perspective's own model (Agent A's from
## agent_a.json alone). Every seek, step, restart, perspective switch or
## fixture load cuts them, so a jump never replays the past. Pausing holds
## them; resuming at the same position continues them.
##
## The announcer's opening sequence (rumble, then FIGHT) plays when playback
## starts at tick 0 with sound on; playing from any later tick skips it. It
## holds the match clock: the match starts only once it has finished. Pausing
## holds it, and a seek, a switch or turning sound off ends it. The victory call
## is a broadcast sound cue at the recorded end (see sound_cues.gd).

const FixtureLoader := preload("res://scripts/fixture_loader.gd")
const BroadcastModel := preload("res://scripts/broadcast_model.gd")
const BroadcastEffects := preload("res://scripts/broadcast_effects.gd")
const BroadcastTelemetry := preload("res://scripts/broadcast_telemetry.gd")
const BroadcastHud := preload("res://scripts/broadcast_hud.gd")
const StoryTimeline := preload("res://scripts/story_timeline.gd")
const AmbientAudio := preload("res://scripts/ambient_audio.gd")
const AgentModel := preload("res://scripts/agent_model.gd")
const RingView := preload("res://scripts/ring_view.gd")
const LegendView := preload("res://scripts/legend_view.gd")
const SoundCues := preload("res://scripts/sound_cues.gd")
const SoundEffects := preload("res://scripts/sound_effects.gd")

const FIXTURES := {
	"showcase": "res://fixtures/showcase/presentation",
	"dev": "res://fixtures/dev/presentation",
	"sample": "res://fixtures/production_sample/presentation",
}
const DEFAULT_FIXTURE := "res://fixtures/showcase/presentation"
const SPEEDS := [1.0, 2.0, 5.0, 10.0, 20.0, 60.0, 200.0]  # ticks per second
const DEFAULT_SPEED := 2  # index of 5 ticks/s
const SHORT_MATCH_MAX_TICKS := 60
const SHORT_MATCH_SPEED := 1  # index of 2 ticks/s for short matches <= 60 ticks
const SLOW_MO_FACTOR := 0.35
const PHASE_NAMES := ["OBSERVATION", "ACTION", "TICK_END"]
const PERSPECTIVES := ["broadcast", "agent_a"]
const REASONS := {
	"last_agent_standing": "last agent standing",
	"all_agents_dead": "all agents eliminated",
	"tick_limit": "tick limit reached",
}
const RECENT_ACTIONS := 6
const MENU_OPEN := 1
const MENU_SHOWCASE := 2
const MENU_QUIT := 3
# Per-viewer convenience only (the last folder opened); losing it changes nothing shown.
const SETTINGS_PATH := "user://spectator_settings.cfg"
# Options read by the test and capture scripts, not by the viewer.
const TEST_OPTIONS := ["--out=", "--ticks=", "--core-log=", "--fps=", "--frames="]
const NO_COUNTS := {"writes": 0, "took": 0, "core_hits": 0, "recovered": 0, "hits": 0, "moves": 0, "senses": 0, "reads": 0, "read_discoveries": 0, "refused": 0}
# Static text: the same at every position, so it reveals nothing about the match.
const INTRO_CAPTION := "Get ready...  (the match starts after the opening cue; seek to skip)"
const AGENT_NOTE := "Agent A is never told the outcome. Switch to Broadcast (Tab) to see it."
const KEY_HINT := "Space play  |  Left/Right step  |  Shift+Left/Right tick  |  Home/End  |  G jump to tick  |  Tab perspective  |  I inspector  |  V camera  |  S slow-mo  |  -/+ speed  |  L legend  |  M sound  |  H help"
const HELP := """Keyboard
  Ctrl+O                 Open a presentation folder (File menu)
  Space                  Play / pause
  Right / Left           Step one recorded frame
  Shift+Right / Left     Step one tick
  Home / End             Restart / jump to the last tick
  G                      Jump to a tick (type it, then Enter)
  Tab                    Switch Broadcast / Agent A
  I                      Toggle Arena Broadcast / Technical Inspector
  V                      Toggle Wide / Auto-Focus Broadcast Camera
  S                      Toggle Slow-Mo (0.35x) playback speed
  - / +                  Slower / faster playback
  L                      Show or hide the legend
  M                      Sound effects and arcade cues on / off (volume beside it)
  H or F1                Show or hide this help

Playback gives every recorded action of a tick an equal, in-order share
of its time: at 1 tick/s each one appears in turn. Short matches (60 ticks
or fewer) open at 2 ticks/s; longer matches open at 5 ticks/s. Effects fade
over 3 ticks; any seek redraws them from the record. Sounds play only
while playing; a seek never replays them. Playing from tick 0
starts with the opening cue; from a later tick it is skipped."""
# Shown beside the keyboard help in Broadcast only, where the Squad Roster is
# drawn; the keyboard help itself is the same in both perspectives. Static: it
# names no match or process.
const ROSTER_HELP := """Squad Roster (Broadcast wing cards): every process of each entrant
  Heading                Number of processes; N ACTIVE = acting this tick
  Row                    Activity trail (last 3 ticks), process @cell, verb
  RECOVERING             Retook one of its own core cells (row tinted mint)
  BREACHING              Took a cell of the opponent's core (row tinted red)
  ATTACKING              Took an opponent's cell, or hit an opponent process
  CLAIMING               Took an unowned cell
  Other verbs            The latest recorded WRITE, READ, SENSE or MOVE
  Point at a row         Marks that process on the ring in gold
  Click a row            Pins the mark (click the row again to remove it)
  +N MORE                Names the processes a very large squad cannot fit"""

var manifest: Dictionary = {}
var tick_limit := 0
var sense_half_width := -1  # public ruleset constant (manifest ruleset)
var broadcast: BroadcastModel
var effects: BroadcastEffects
var telemetry: BroadcastTelemetry  # broadcast mode only
var sound: SoundEffects
var ambient: AmbientAudio
var agent: AgentModel
var perspective := "broadcast"
var index := 0
var playing := false
var ticks_per_second: float = SPEEDS[DEFAULT_SPEED]:
	set(value):
		ticks_per_second = value
		_speed_is_explicit = true
		if _speed_button:
			_speed_button.select(SPEEDS.find(value))
var _speed_is_explicit := false
var load_error := ""
var inspector_open := false
var slow_mo := false

var _play_base := 0  # last completed tick boundary of the playback interval
var _play_progress := 0.0  # ticks elapsed since that boundary, in [0, 1)
var _play_index := -1  # index playback last set (anything else means a seek)
var _syncing_slider := false
var _sound_paused_at: Array = []  # [perspective, index] where playback paused the sound
var _stall_left := 0.0  # seconds spent preparing Broadcast during playback, not yet excluded from playback time
var _intro_left := 0.0  # seconds of the opening sequence still to play (0 = none)
var _intro_total := 0.0
var _last_tension := 0.0
var _chip_signature := ""

var _bg_rect: ColorRect
var _hud: BroadcastHud
var _ring: RingView
var _legend: LegendView
var _floating_legend: LegendView
var _floating_legend_panel: PanelContainer
var _inspector_column: VBoxContainer
var _inspector_button: Button
var _camera_button: Button
var _slow_mo_button: Button
var _chip_bar: HBoxContainer
var _story_timeline: StoryTimeline
var _victory_bar: HBoxContainer
var _title: Label
var _position_label: Label
var _caption: Label
var _side: RichTextLabel
var _hint: Label
var _footer: Label
var _help: PanelContainer
var _roster_help: PanelContainer
var _play_button: Button
var _perspective_button: OptionButton
var _rendering_button: OptionButton
var _speed_button: OptionButton
var _timeline: HSlider
var _jump: LineEdit
var _sound_toggle: CheckButton
var _volume: HSlider
var _controls: Array[Control] = []
var _file_menu: MenuButton
var _open_dialog: FileDialog
var fixture_dir := ""  # the presentation directory currently loaded (or rejected)


func _ready() -> void:
	_build_ui()
	get_window().files_dropped.connect(_on_files_dropped)
	var options := launch_options(OS.get_cmdline_user_args())
	# Start in the requested perspective, so an Agent A start never prepares Broadcast.
	var error := load_fixture(options["fixture"], options["perspective"])
	if error.is_empty():
		apply_launch_options(options)
	if options["check"]:
		# Installation check (also for exported builds, which carry no test
		# scripts): report whether the presentation verifies (exit 1 if not)
		# and whether the packaged cue bank verifies (exit 2 if not). Every
		# file is verified, whichever perspective was requested.
		if error.is_empty():
			error = prepare_broadcast()
		if error.is_empty():
			print("PRESENTATION OK: %s, %d broadcast frames, %d Agent A frames, manifest version %d" % [
				_match_title(), broadcast.frame_count(), agent.frame_count(), FixtureLoader.manifest_version(manifest),
			])
		else:
			printerr("PRESENTATION REJECTED: ", error)
		var clips: int = SoundEffects.Announcer.voice().size()
		var problems: PackedStringArray = SoundEffects.Announcer.load_problems
		if problems.is_empty():
			print("CUE BANK OK: %d clips verified" % clips)
		else:
			printerr("CUE BANK PROBLEMS: ", ", ".join(problems))
		get_tree().quit(1 if not error.is_empty() else 2 if not problems.is_empty() else 0)


## Parses launch options; an unrecognised value is reported and ignored.
static func launch_options(args: PackedStringArray) -> Dictionary:
	var options := {"fixture": DEFAULT_FIXTURE, "perspective": "broadcast", "tick": -1, "speed": -1, "play": false, "rendering": "filled_arcs", "check": false}
	for arg in args:
		# Everything after the first "=", so a directory may itself contain "=".
		var value := arg.substr(arg.find("=") + 1) if arg.contains("=") else ""
		if arg.begins_with("--fixture="):
			options["fixture"] = FIXTURES.get(value, value)
		elif arg.begins_with("--perspective=") and PERSPECTIVES.has(value):
			options["perspective"] = value
		elif arg.begins_with("--tick=") and value.is_valid_int() and int(value) >= 0:
			options["tick"] = int(value)
		elif arg.begins_with("--speed=") and value.is_valid_float() and SPEEDS.has(float(value)):
			options["speed"] = SPEEDS.find(float(value))
		elif arg.begins_with("--rendering=") and RingView.RENDER_MODES.has(value):
			options["rendering"] = value
		elif arg == "--play":
			options["play"] = true
		elif arg == "--check":
			options["check"] = true
		elif not TEST_OPTIONS.any(func(prefix: String) -> bool: return arg.begins_with(prefix)):
			printerr("Ignoring unrecognised launch option: ", arg)
	return options


func apply_launch_options(options: Dictionary) -> void:
	set_rendering_mode(options.get("rendering", "filled_arcs"))
	set_perspective(options["perspective"])
	if int(options["tick"]) >= 0:
		seek_tick(int(options["tick"]))
	if int(options["speed"]) >= 0:
		set_speed_index(int(options["speed"]))
	set_playing(options["play"])


## A presentation setting only: changing it never jumps, pauses or cuts sound.
func set_rendering_mode(value: String) -> void:
	if RingView.RENDER_MODES.has(value):
		_ring.set_rendering_mode(value)
		_rendering_button.select(RingView.RENDER_MODES.find(value))
		_update_victory_overlay()


## Toggle between full-bleed Arena Broadcast and Technical Inspector mode.
func set_inspector_open(open: bool) -> void:
	inspector_open = open
	_inspector_column.visible = inspector_open
	_ring.inspector_open = inspector_open
	_ring.set_presentation_style("technical" if inspector_open else "arena")
	_inspector_button.text = "Broadcast View" if inspector_open else "Inspector"
	if inspector_open:
		_legend.visible = true
		_floating_legend_panel.visible = false
	else:
		_legend.visible = false
		_floating_legend_panel.visible = false
	_rendering_button.visible = inspector_open or _ring.rendering_mode == "classic"
	_position_label.visible = inspector_open
	_refresh()


func set_auto_camera(enabled: bool) -> void:
	_ring.set_auto_camera(enabled)
	_camera_button.text = "Cam: Focus" if enabled else "Cam: Wide"


func set_slow_mo(enabled: bool) -> void:
	slow_mo = enabled
	_slow_mo_button.text = "Slow-Mo: ON" if slow_mo else "Slow-Mo"


func start_slow_mo_replay() -> void:
	if not load_error.is_empty():
		return
	set_slow_mo(true)
	restart()
	set_playing(true)
	# Skip opening rumble on instant slow-mo replay so the viewer jumps straight into action.
	if _intro_left > 0.0:
		sound.stop_all()
		_intro_left = 0.0
		_intro_total = 0.0
		_sync_play_position()
		_refresh()


func start_standard_replay() -> void:
	if not load_error.is_empty():
		return
	set_slow_mo(false)
	restart()
	set_playing(true)


func set_speed_index(i: int, explicit: bool = true) -> void:
	i = clampi(i, 0, SPEEDS.size() - 1)
	ticks_per_second = SPEEDS[i]
	_speed_is_explicit = explicit


## Default speed index for the loaded presentation: 2 ticks/s for short matches
## (60 ticks or fewer) and 5 ticks/s for longer matches. Broadcast judges by
## the match's actual length. Agent A uses only the public tick limit, so it
## never needs Broadcast's file. Without the perspective's model (nothing
## loaded, or Broadcast not yet prepared) it is the standard 5 ticks/s.
func default_speed_index(for_perspective: String = "broadcast") -> int:
	var ticks: int
	if for_perspective == "agent_a":
		if agent == null:
			return DEFAULT_SPEED
		ticks = tick_limit
	else:
		if broadcast == null:
			return DEFAULT_SPEED
		ticks = broadcast.max_tick
	return SHORT_MATCH_SPEED if ticks <= SHORT_MATCH_MAX_TICKS else DEFAULT_SPEED


## Opens a presentation from its start, paused, in `target_perspective`
## (Broadcast unless Agent A is asked for). An Agent A start leaves
## Broadcast's file unread until Broadcast is first shown.
func load_fixture(dir: String, target_perspective: String = "broadcast") -> String:
	if not PERSPECTIVES.has(target_perspective):
		target_perspective = "broadcast"
	playing = false
	slow_mo = false
	if _slow_mo_button:
		_slow_mo_button.text = "Slow-Mo"
	if _play_button:
		_play_button.text = "Play"  # a presentation opened during playback starts paused
	broadcast = null
	effects = null
	telemetry = null
	agent = null
	manifest = {}
	_stall_left = 0.0
	_chip_signature = ""
	_story_timeline.clear_state()
	_ring.reset_roster_view()
	_jumped()
	fixture_dir = dir if dir.begins_with("res://") or dir.begins_with("user://") else dir.replace("\\", "/")
	load_error = _load(fixture_dir, target_perspective)
	_set_controls_enabled(load_error.is_empty())
	if load_error.is_empty():
		perspective = target_perspective
		_perspective_button.select(PERSPECTIVES.find(perspective))
		set_speed_index(default_speed_index(perspective), false)
		index = 0
		_refresh(true)  # also sets the window title for the perspective
	else:
		_show_rejected()
	return load_error


func _set_controls_enabled(enabled: bool) -> void:
	for control in _controls:
		control.set("disabled", not enabled)
	_jump.editable = enabled


func _show_rejected() -> void:
	_ring.clear()
	_hud.clear_state()
	_clear_chips()
	_victory_bar.visible = false
	_title.text = "Fixture rejected"
	_position_label.text = ""
	_caption.text = load_error
	_side.text = ""
	_footer.text = "Nothing is shown from an unverified fixture."
	get_window().title = "Bytefray Spectator - presentation rejected"
	_sync_roster_help()


## A Broadcast file that fails verification when it is first prepared rejects
## the presentation as opening it would: nothing from it is kept or shown.
func _reject(error: String) -> void:
	load_error = error
	playing = false
	if _play_button:
		_play_button.text = "Play"
	set_slow_mo(false)
	_jumped()
	broadcast = null
	effects = null
	telemetry = null
	agent = null
	manifest = {}
	_stall_left = 0.0
	_chip_signature = ""
	_story_timeline.clear_state()
	_set_controls_enabled(false)
	_show_rejected()


## Reads, verifies, parses and prepares Broadcast's file if this presentation
## has not yet done so: on the first switch into Broadcast after an Agent A
## start, or for --check. It runs only when asked, never in the background,
## and its models stay prepared until another presentation is opened. If the
## file fails verification, the presentation is rejected. Returns the error,
## or "" when Broadcast is ready.
func prepare_broadcast() -> String:
	if not load_error.is_empty() or broadcast != null:
		return load_error
	var started := Time.get_ticks_usec()
	var b := FixtureLoader.load_presentation(fixture_dir, manifest, "broadcast")
	if b.has("error"):
		_reject(b["error"])
		return load_error
	_build_broadcast(b["document"])
	if playing:
		# Preparing is not playback time: _process leaves it out.
		_stall_left += float(Time.get_ticks_usec() - started) / 1000000.0
	return ""


func _build_broadcast(document: Dictionary) -> void:
	broadcast = BroadcastModel.new(document)
	effects = BroadcastEffects.new(broadcast)
	telemetry = BroadcastTelemetry.new(broadcast, effects)


## Opens a presentation chosen by the user (File menu, drop or a test) the same
## way a launch option does, from the start of the match, paused.
func open_presentation(dir: String) -> String:
	var error := load_fixture(dir)
	if error.is_empty() and not dir.begins_with("res://"):
		_remember_directory(fixture_dir)
	return error


func _match_title() -> String:
	var names: PackedStringArray = []
	for entrant in broadcast.entrants:
		names.append(String(entrant["name"]))
	return "%s (%s)" % [" vs ".join(names), String(manifest["match"]["ruleset_id"])]


## The window title follows the perspective: Agent A's names only Agent A,
## because the opponent's identity is not part of what Agent A was delivered.
func _window_title() -> String:
	if perspective == "agent_a":
		return "Bytefray Spectator - Agent %s (%s) - delivered information" % [agent.entrant_id, agent.entrant_name]
	return "Bytefray Spectator - %s" % _match_title()


func _load(dir: String, target_perspective: String) -> String:
	var loaded := FixtureLoader.load_manifest(dir)
	if loaded.has("error"):
		return loaded["error"]
	var candidate: Dictionary = loaded["manifest"]
	# An Agent A start checks Broadcast's entry, presence and size without
	# reading the file; prepare_broadcast() reads it when Broadcast is shown.
	var b: Dictionary = (
		FixtureLoader.load_presentation(dir, candidate, "broadcast") if target_perspective == "broadcast"
		else FixtureLoader.check_presentation_entry(dir, candidate, "broadcast")
	)
	if b.has("error"):
		return b["error"]
	var a := FixtureLoader.load_presentation(dir, candidate, "agent_a")
	if a.has("error"):
		return a["error"]
	manifest = candidate
	tick_limit = int(candidate["match"]["tick_limit"])
	sense_half_width = int(BroadcastEffects.SENSE_HALF_WIDTH.get(String(candidate["match"]["ruleset_id"]), -1))
	if b.has("document"):
		_build_broadcast(b["document"])
	agent = AgentModel.new(a["document"])
	return ""


func current_model():  # BroadcastModel or AgentModel (same duck-typed API)
	return broadcast if perspective == "broadcast" else agent


func frame_count() -> int:
	return current_model().frame_count()


func current_tick() -> int:
	return current_model().tick_of(index)


func set_perspective(target: String) -> void:
	if not load_error.is_empty() or target == perspective or not PERSPECTIVES.has(target):
		return
	if target == "broadcast" and not prepare_broadcast().is_empty():
		return  # Broadcast's file failed verification: the presentation is rejected
	var model = current_model()
	# Land on the other model's last completed tick boundary at or before here.
	var tick: int = model.tick_of(index)
	var boundary: int = tick if model.is_tick_end(index) else tick - 1
	perspective = target
	_perspective_button.select(PERSPECTIVES.find(target))
	if not _speed_is_explicit:
		set_speed_index(default_speed_index(perspective), false)
	index = current_model().index_for_tick_end(boundary)
	_chip_signature = ""
	_jumped()  # resume playback from this boundary, paced by this perspective
	_refresh(true)


func restart() -> void:
	index = 0
	_jumped()
	_refresh(true)


func step_frame(delta: int) -> void:
	index = clampi(index + delta, 0, frame_count() - 1)
	_jumped()
	_refresh(true)


func seek_frame(target_index: int) -> void:
	if not load_error.is_empty():
		return
	index = clampi(target_index, 0, frame_count() - 1)
	_jumped()
	_refresh(true)


func step_tick(delta: int) -> void:
	var model = current_model()
	seek_tick(model.tick_of(index) + delta if model.is_tick_end(index) or delta < 0 else model.tick_of(index))


func seek_tick(tick: int) -> void:
	if not load_error.is_empty():
		return
	index = current_model().index_for_tick_end(tick)
	_jumped()
	_refresh(true)


## The last tick of the timeline. In Agent A this is the public tick limit,
## which the model clamps to the end of Agent A's own record, like any seek.
func jump_to_end() -> void:
	seek_tick(int(_timeline.max_value))


## Seeks to a typed tick number; anything else is ignored.
func jump_to_tick(text: String) -> bool:
	var value := text.strip_edges()
	if load_error.is_empty() and value.is_valid_int() and int(value) >= 0:
		seek_tick(int(value))
		return true
	return false


## Plays or pauses. Pausing holds the sound; playing again at the same
## position continues it, anywhere else starts from silence. At the recorded
## end (`ring_out`) the last sounds are left to finish.
func set_playing(value: bool, ring_out: bool = false) -> void:
	var was_playing := playing
	playing = value and load_error.is_empty()
	_play_index = -1
	if _play_button:
		_play_button.text = "Pause" if playing else "Play"
	if playing and not was_playing:
		if _sound_paused_at == [perspective, index]:
			sound.resume()  # an opening sequence in progress continues too
		else:
			sound.stop_all()
			_intro_left = 0.0
			_intro_total = 0.0
			if load_error.is_empty() and current_tick() == 0:
				_intro_left = sound.play_intro(index)
				_intro_total = _intro_left
		_sound_paused_at = []
	elif was_playing and not playing and not ring_out:
		sound.pause()
		_sound_paused_at = [perspective, index]
	if not playing and ambient:
		ambient.stop_bed()
	if not load_error.is_empty():
		return
	if playing:
		_sync_play_position()
	_refresh()  # the broadcast caption differs between playing and paused


## Any change of position other than playback: nothing heard before it continues.
func _jumped() -> void:
	_play_index = -1
	_sound_paused_at = []
	_intro_left = 0.0
	_intro_total = 0.0
	if sound:
		sound.stop_all()
	if ambient:
		ambient.stop_bed()
	if _ring:
		_ring.reset_motion()


func set_sound_enabled(value: bool) -> void:
	sound.set_enabled(value)
	_sound_toggle.set_pressed_no_signal(value)
	_sound_settings_changed()


## Seconds of the opening sequence still to play (0 when none is playing).
func intro_left() -> float:
	return _intro_left


## Turning sound off or the volume to zero ends the opening sequence: the match starts.
func _sound_settings_changed() -> void:
	if not sound.is_audible() and ambient:
		ambient.stop_bed()
	if _intro_left > 0.0 and not sound.is_audible():
		sound.stop_all()
		_intro_left = 0.0
		_intro_total = 0.0
		if playing:
			_sync_play_position()
		_refresh()


## Playback position from the current index: the last completed tick boundary
## and how far through the next tick's frames the index is.
func _sync_play_position() -> void:
	var model = current_model()
	if model.is_tick_end(index):
		_play_base = model.tick_of(index)
		_play_progress = 0.0
	else:
		_play_base = model.tick_of(index) - 1
		var start: int = model.index_for_tick_end(_play_base)
		var count: int = model.index_for_tick_end(_play_base + 1) - start
		_play_progress = float(index - start) / float(count)
	_play_index = index


func _process(delta: float) -> void:
	if _stall_left > 0.0:
		# Time spent preparing Broadcast on its first entry is not playback time.
		var absorbed := minf(delta, _stall_left)
		_stall_left -= absorbed
		delta -= absorbed
	if not playing:
		return
	var model = current_model()
	if index != _play_index:
		_jumped()  # moved by something other than playback
		_sync_play_position()
	if _intro_left > 0.0:
		# The opening sequence holds the match clock; its time is not match time.
		_intro_left -= delta
		sound.play_cues([], delta)
		if _intro_left <= 0.0:
			_intro_left = 0.0
			_intro_total = 0.0
			_sync_play_position()
		_refresh()
		return
	var from := index
	var effective_tps := ticks_per_second * (SLOW_MO_FACTOR if slow_mo else 1.0)
	_play_progress += delta * effective_tps
	var whole := int(floor(_play_progress))
	_play_base += whole
	_play_progress -= whole
	if _play_base >= model.max_tick:
		index = model.index_for_tick_end(model.max_tick)
		_play_sounds(from, delta)
		_trigger_live_impacts(from, index)
		set_playing(false, true)
		return
	# Each frame of the next tick, its TICK_END included, gets an equal share.
	var start: int = model.index_for_tick_end(_play_base)
	var count: int = model.index_for_tick_end(_play_base + 1) - start
	index = start + int(floor(_play_progress * count))
	_play_index = index
	_play_sounds(from, delta)
	_trigger_live_impacts(from, index)
	if index != from:
		_refresh()
	else:
		_update_ambient_bed(current_tick())


func _trigger_live_impacts(from: int, to: int) -> void:
	if perspective != "broadcast" or to <= from:
		return
	var hit_strength := 0.0
	for i in range(maxi(from + 1, 1), mini(to, broadcast.frame_count() - 1) + 1):
		var frame: Dictionary = broadcast.frames[i]
		var p := int(frame["p"])
		if p == 2 and not broadcast.eliminated_at(i).is_empty():
			hit_strength = maxf(hit_strength, 7.5)
		elif p == 1:
			var act := effects.action_at(i)
			if not act.is_empty() and act["kind"] == "write" and act["core_change"] == "damage":
				hit_strength = maxf(hit_strength, 3.8)
	if hit_strength > 0.0:
		_ring.trigger_impact(hit_strength)


## Sounds of the recorded frames playback just passed, (from, index], from the
## current perspective's own model.
func _play_sounds(from: int, elapsed: float) -> void:
	var cues: Array
	if perspective == "broadcast":
		cues = SoundCues.broadcast_cues(broadcast, effects, from, index)
	else:
		cues = SoundCues.agent_cues(agent, from, index)
	sound.play_cues(cues, elapsed)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	if event.keycode == KEY_O and event.is_command_or_control_pressed():
		show_open_dialog()  # also from a rejected presentation: the way out of it
		get_viewport().set_input_as_handled()
		return
	if not load_error.is_empty():
		return
	match event.keycode:
		KEY_SPACE:
			set_playing(not playing)
		KEY_RIGHT, KEY_LEFT:
			var direction := 1 if event.keycode == KEY_RIGHT else -1
			if event.shift_pressed:
				step_tick(direction)
			else:
				step_frame(direction)
		KEY_HOME:
			restart()
		KEY_END:
			jump_to_end()
		KEY_TAB:
			set_perspective("agent_a" if perspective == "broadcast" else "broadcast")
		KEY_G:
			_jump.grab_focus()
			_jump.select_all()
		KEY_I:
			set_inspector_open(not inspector_open)
		KEY_V:
			set_auto_camera(not _ring.auto_camera)
		KEY_S:
			set_slow_mo(not slow_mo)
		KEY_MINUS, KEY_KP_SUBTRACT:
			set_speed_index(SPEEDS.find(ticks_per_second) - 1)
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			set_speed_index(SPEEDS.find(ticks_per_second) + 1)
		KEY_L:
			_legend.visible = not _legend.visible
			if not inspector_open:
				_floating_legend_panel.visible = _legend.visible
		KEY_M:
			set_sound_enabled(not sound.is_enabled())
		KEY_H, KEY_F1, KEY_SLASH:
			_help.visible = not _help.visible
		_:
			return
	get_viewport().set_input_as_handled()


func _refresh(snap_camera: bool = false) -> void:
	if not load_error.is_empty():
		return
	var model = current_model()
	var state: Dictionary = model.state(index)
	var tick := int(state["tick"])
	var phase: String = PHASE_NAMES[int(state["phase"])]
	_legend.set_perspective(perspective)
	_floating_legend.set_perspective(perspective)
	_sync_roster_help()
	var intro_pct := 0.0
	if _intro_left > 0.0 and _intro_total > 0.0:
		intro_pct = clampf(1.0 - _intro_left / _intro_total, 0.01, 0.99)

	if perspective == "broadcast":
		var shown := effects.at(index)
		var cores := effects.cores(index)
		var snap := telemetry.snapshot(index, state, shown, cores)
		_last_tension = float(snap["tension"])
		_bg_rect.color = Color("#070b14")
		_ring.show_broadcast(state, broadcast.entrants, broadcast.arena_size, _result_banner(tick), shown, cores)
		_ring.set_broadcast_context(snap, intro_pct, snap_camera)
		_hud.set_broadcast_state(snap)
		var completed_tick := tick if broadcast.is_tick_end(index) else tick - 1
		_story_timeline.set_broadcast_state(tick, completed_tick, broadcast.max_tick, telemetry, snap["story_chips"])
		_update_story_chips(snap["story_chips"])
		_title.text = "Broadcast - full world state"
		_caption.text = _broadcast_caption()
		if inspector_open or not playing:
			_side.text = _broadcast_panel(state, shown, cores)
	else:
		_last_tension = 0.0
		_bg_rect.color = Color("#050a11")
		var agent_tps := agent.turning_points(index, 20)
		agent_tps.reverse()
		var agent_chips := _agent_story_chips(agent_tps)
		var agent_info := {
			"entrant_id": agent.entrant_id,
			"display_name": BroadcastTelemetry.format_callsign(agent.entrant_name),
			"tick": tick,
			"tick_limit": tick_limit,
			"receipt": state["receipt"],
			"core_base": int(state["core_base"]),
			"core_size": int(state["core_size"]),
			"arena_size": agent.arena_size,
			"contacts_count": (state["contacts"] as Array).size(),
			"latest_tp": agent.latest_turning_point(index, 2),
			"turning_points": agent_chips,
		}
		_ring.show_agent(state, agent.arena_size, sense_half_width)
		_ring.set_agent_context(agent_info)
		_hud.set_agent_state(agent_info)
		_story_timeline.set_agent_state(tick, tick_limit, agent_chips)
		_update_story_chips(agent_chips)
		_title.text = "Agent %s (%s) - delivered information only" % [agent.entrant_id, agent.entrant_name]
		_caption.text = _agent_caption(state)
		_side.text = _agent_panel(state)

	_camera_button.visible = perspective == "broadcast" and not inspector_open
	_update_ambient_bed(tick)

	var window_title := _window_title()
	if get_window().title != window_title:
		get_window().title = window_title
	if _intro_left > 0.0:
		_caption.text = INTRO_CAPTION
	if perspective == "broadcast":
		_position_label.text = "Tick %d / %d   %s   frame %d / %d" % [tick, model.max_tick, phase, index + 1, model.frame_count()]
	else:
		# No match length or frame total: either would reveal when the match ends.
		_position_label.text = "Tick %d (limit %d)   %s   step %d" % [tick, tick_limit, phase, index + 1]
	_syncing_slider = true
	_timeline.max_value = broadcast.max_tick if perspective == "broadcast" else tick_limit
	_timeline.value = tick
	_syncing_slider = false
	var match_info: Dictionary = manifest["match"]
	# Version 1 (pinned prototype fixtures) keeps its original wording exactly.
	_footer.text = "%s  |  Bytefray %s  |  %s  |  arena %d  |  seed %d  |  manifest digests OK" % [
		"Verified fixture" if FixtureLoader.manifest_version(manifest) == 1 else "Verified Bytefray match",
		FixtureLoader.source_label(manifest), match_info["ruleset_id"],
		int(match_info["arena_size"]), int(match_info["seed"]),
	]
	_update_victory_overlay()


## The Squad Roster help accompanies the keyboard help in Broadcast only,
## beside it.
func _sync_roster_help() -> void:
	var show := _help.visible and perspective == "broadcast" and load_error.is_empty()
	if show:
		_roster_help.position = Vector2(_help.position.x + _help.size.x + 8.0, _help.position.y).floor()
	_roster_help.visible = show


func _update_ambient_bed(tick: int) -> void:
	if ambient:
		var at_end := perspective == "broadcast" and _at_recorded_end(tick)
		ambient.update_bed(playing, sound.is_audible(), _intro_left > 0.0, at_end, perspective, _last_tension)


func _update_victory_overlay() -> void:
	if _victory_bar == null:
		return
	var show_victory := (
		load_error.is_empty()
		and perspective == "broadcast"
		and not inspector_open
		and _ring.presentation_style == "arena"
		and _ring.rendering_mode == "filled_arcs"
		and broadcast != null
		and _at_recorded_end(current_tick())
	)
	_victory_bar.visible = show_victory
	if show_victory:
		_position_victory_bar()


func _position_victory_bar() -> void:
	if _victory_bar == null or _ring == null:
		return
	var r_size := _ring.size
	if r_size.x <= 1.0 or r_size.y <= 1.0:
		return
	var bar_w := maxf(_victory_bar.get_combined_minimum_size().x, 220.0)
	_victory_bar.size = Vector2(bar_w, 28.0)
	_victory_bar.position = Vector2(r_size.x * 0.5 - bar_w * 0.5, r_size.y * 0.5 + 68.0).floor()


static func _agent_story_chips(agent_tps: Array) -> Array:
	var out: Array = []
	for tp in agent_tps:
		var kind := String(tp["kind"])
		var t := int(tp["t"])
		var acc := Color("#38c9ff")
		var lbl := "t%d Event" % t
		match kind:
			"deployment":
				lbl = "t%d Deploy" % t
			"first_contact":
				lbl = "t%d Contact" % t
				acc = BroadcastTelemetry.COLOR_GOLD
			"reacquire":
				lbl = "t%d Reacquire" % t
				acc = BroadcastTelemetry.COLOR_GOLD
			"read_enemy_owned":
				lbl = "t%d Enemy Read" % t
				acc = BroadcastTelemetry.COLOR_GOLD
			"read_own_core_damaged":
				lbl = "t%d Core Breach" % t
				acc = BroadcastTelemetry.COLOR_CRIMSON
			"read_own_core_recovered":
				lbl = "t%d Core Restored" % t
				acc = BroadcastTelemetry.COLOR_RECOVERY
		out.append({"i": int(tp["i"]), "t": t, "kind": kind, "label": lbl, "text": String(tp["text"]), "accent": acc})
	return out


func _clear_chips() -> void:
	_chip_signature = ""
	if _chip_bar == null:
		return
	for child in _chip_bar.get_children():
		_chip_bar.remove_child(child)
		child.free()


func _update_story_chips(chips: Array) -> void:
	if _chip_bar == null:
		return
	var recent := chips.slice(maxi(0, chips.size() - 6), chips.size())
	var sig := "%s|%d" % [perspective, chips.size()]
	if not recent.is_empty():
		sig += "|%d" % int(recent[-1]["i"])
	if sig == _chip_signature:
		return
	_chip_signature = sig
	for child in _chip_bar.get_children():
		_chip_bar.remove_child(child)
		child.free()
	var prefix := Label.new()
	prefix.text = "TURNING POINTS" if perspective == "broadcast" else "DELIVERED MOMENTS"
	prefix.add_theme_font_size_override("font_size", 10)
	prefix.add_theme_color_override("font_color", Color("#7d93b0"))
	_chip_bar.add_child(prefix)
	if recent.is_empty():
		var empty := Label.new()
		empty.text = "  Press Space to watch  •  Tab for Agent A cockpit  •  I for Technical Inspector  •  V for Focus Camera" if perspective == "broadcast" else "  Delivered sensing and read turning points appear here as Agent A receives them."
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", Color("#607694"))
		_chip_bar.add_child(empty)
		return
	for chip in recent:
		var btn := Button.new()
		btn.text = String(chip["label"])
		btn.tooltip_text = String(chip["text"])
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		var acc: Color = chip.get("accent", BroadcastTelemetry.COLOR_GOLD)
		var st := _flat_box(Color("#10192b"), Color(acc, 0.72), 1, 3, 7, 2)
		var st_h := _flat_box(Color("#192845"), acc, 1, 3, 7, 2)
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_stylebox_override("hover", st_h)
		btn.add_theme_stylebox_override("pressed", st_h)
		btn.add_theme_color_override("font_color", acc.lightened(0.32))
		var target_i := int(chip["i"])
		btn.pressed.connect(func() -> void: seek_frame(target_i))
		_chip_bar.add_child(btn)


## While playing, mid-tick frames go by too fast to read, so the caption holds
## the summary of the last completed tick plus any recent tactical turning point.
## Paused, it describes this frame.
func _broadcast_caption() -> String:
	if playing and not broadcast.is_tick_end(index):
		var last: int = broadcast.tick_of(index) - 1
		var base := frame_caption(broadcast.index_for_tick_end(last)) if last >= 0 else ""
		var tp := effects.latest_turning_point(index, 1)
		if not tp.is_empty():
			var headline := "Turning point: %s" % String(tp["text"])
			return "%s  |  %s" % [base, headline] if base != "" else headline
		return base
	return frame_caption(index)


func _agent_caption(state: Dictionary) -> String:
	var text := "Receipt: %s   Opponent activity: %s" % [state["receipt"], agent.opponent_activity]
	var tp := agent.latest_turning_point(index, 1)
	if not tp.is_empty():
		text += "   |   Turning point: %s" % String(tp["text"])
	return text


## The broadcast caption of frame `at`: the recorded fact and its recorded
## outcome; at a tick end, the summary of that tick.
func frame_caption(at: int) -> String:
	var text := broadcast.caption(at)
	if broadcast.is_tick_end(at):
		for action in effects.decisive_at(at):
			text += "  -  decisive capture: %s/%s WRITE %d" % [action["actor"], action["process"], int(action["address"])]
		var summary := summary_text(effects.tick_summary(at))
		return text + ("  -  " + summary if summary != "" else "")
	var action := effects.action_at(at)
	if not action.is_empty():
		return text + _outcome_text(action)
	var sense := effects.delivery_at(at)
	if not sense.is_empty():
		var s_kind := String(sense.get("sense_kind", ""))
		var tag := " (%s)" % ("first contact" if s_kind == "first_contact" else "reacquired") if s_kind in ["first_contact", "reacquire"] else ""
		text += "  -  SENSE sample from tick %d delivered (%s)%s" % [int(sense["t"]), _anchors_text(sense["sensed"]), tag]
	return text


func _outcome_text(action: Dictionary) -> String:
	var parts: PackedStringArray = []
	match String(action["kind"]):
		"write":
			if action["outcome"] == "took":
				parts.append("took the cell")
			elif action["outcome"] == "kept":
				parts.append("owner unchanged")
			var owner := int(action["core_owner"])
			if action["core_change"] == "damage":
				parts.append("%s core cell lost" % broadcast.entrants[owner]["id"])
			elif action["core_change"] == "recovery":
				parts.append("%s core cell regained" % broadcast.entrants[owner]["id"])
			for hit in action["hits"]:
				parts.append("hits %s/%s" % [hit[0], hit[1]])
			if action["decisive"]:
				parts.append("DECISIVE CAPTURE")
		"move":
			if action["outcome"] != "refused":
				var move_text := "%d -> %d" % [int(action["from"]), posmod(int(action["from"]) + int(action["delta"]), broadcast.arena_size)]
				if bool(action.get("deployment", false)):
					move_text += " (deploys from core)"
				parts.append(move_text)
		"sense":
			if action["outcome"] != "refused":
				parts.append("sampled %s" % _anchors_text(action["sensed"]))
		"read":
			if action["outcome"] != "refused":
				var r_kind := String(action.get("read_kind", "routine"))
				var before_owner := int(action.get("before_owner", -1))
				var owner_id := String(broadcast.entrants[before_owner]["id"]) if before_owner >= 0 else "none"
				match r_kind:
					"enemy_core":
						parts.append("found %s-owned cell (%s core)" % [owner_id, owner_id])
					"enemy_cell":
						parts.append("found %s-owned cell" % owner_id)
					"own_core_damaged":
						parts.append("own core cell held by %s" % owner_id)
					_:
						if before_owner < 0:
							parts.append("unowned cell")
						elif int(action.get("core_owner", -1)) == int(action.get("entrant", -2)):
							parts.append("own core cell held")
						else:
							parts.append("own cell")
	return "" if parts.is_empty() else "  -  " + ", ".join(parts)


static func _anchors_text(anchors: Array) -> String:
	if anchors.is_empty():
		return "nothing"
	var cells: PackedStringArray = []
	for anchor in anchors:
		cells.append(str(int(anchor)))
	return "%s at %s" % ["1 anchor" if anchors.size() == 1 else "%d anchors" % anchors.size(), ", ".join(cells)]


## One line per entrant with actions: "A: 7 writes (took 3, 2 core), 1 sense".
func summary_text(summary: Array) -> String:
	var entrant_parts: PackedStringArray = []
	for e in summary.size():
		var counts: Dictionary = summary[e]
		var parts: PackedStringArray = []
		if counts["writes"] > 0:
			var detail: PackedStringArray = []
			if counts["took"] > 0:
				detail.append("took %d" % counts["took"])
			if counts["core_hits"] > 0:
				detail.append("%d core" % counts["core_hits"])
			if counts["recovered"] > 0:
				detail.append("%d own core back" % counts["recovered"])
			if counts["hits"] > 0:
				detail.append("%d hit%s" % [counts["hits"], "" if counts["hits"] == 1 else "s"])
			parts.append("%d write%s%s" % [counts["writes"], "" if counts["writes"] == 1 else "s", " (%s)" % ", ".join(detail) if not detail.is_empty() else ""])
		for key in ["senses", "moves", "reads", "refused"]:
			if counts[key] > 0:
				if key == "reads":
					var disc := int(counts.get("read_discoveries", 0))
					var suffix := " (%d discovery)" % disc if disc == 1 else (" (%d discoveries)" % disc if disc > 1 else "")
					parts.append("%d %s%s" % [counts["reads"], "read" if counts["reads"] == 1 else "reads", suffix])
				else:
					parts.append("%d %s" % [counts[key], key.trim_suffix("s") if counts[key] == 1 else key])
		if not parts.is_empty():
			entrant_parts.append("%s: %s" % [broadcast.entrants[e]["id"], ", ".join(parts)])
	return "   ".join(entrant_parts)


func _broadcast_panel(state: Dictionary, shown: Dictionary, cores: Array) -> String:
	var lines: PackedStringArray = []
	var tick := int(state["tick"])
	var alive: Array = state["alive"]
	for i in broadcast.entrants.size():
		var entrant: Dictionary = broadcast.entrants[i]
		var color := RingView.ENTRANT_COLORS[i % RingView.ENTRANT_COLORS.size()].to_html(false)
		var note := RingView.core_note(cores[i])
		lines.append("[color=#%s]%s[/color] %s  %s  core %d/%d%s" % [
			color, entrant["id"], entrant["name"],
			"alive" if alive.has(entrant["id"]) else "eliminated",
			int(cores[i]["held"]), int(cores[i]["size"]),
			"" if note == "" or note == "ELIMINATED" else "  (%s)" % note,
		])
	lines.append("")
	lines.append("Tactical turning points:")
	var tps: Array = effects.turning_points(index)
	if tps.is_empty():
		lines.append("  none yet")
	else:
		for tp in tps:
			var e := int(tp["entrant"])
			if e >= 0:
				var tp_color := RingView.ENTRANT_COLORS[e % RingView.ENTRANT_COLORS.size()].to_html(false)
				lines.append("  [color=#%s]%s[/color]" % [tp_color, tp["text"]])
			else:
				lines.append("  %s" % tp["text"])
	lines.append("")
	lines.append("Tick %d so far:" % tick)
	var summary: Array = effects.tick_summary(index)
	for i in summary.size():
		var only: Array = []
		for e in summary.size():
			only.append(summary[e] if e == i else NO_COUNTS)
		var text := summary_text(only)
		lines.append("  %s" % (text if text != "" else "%s: no actions" % broadcast.entrants[i]["id"]))
	lines.append("")
	lines.append("Recent actions:")
	for action in _recent_actions(shown):
		var color := RingView.ENTRANT_COLORS[int(action["entrant"]) % RingView.ENTRANT_COLORS.size()].to_html(false)
		lines.append("  t%d [color=#%s]%s/%s[/color] %s%s%s" % [
			int(action["t"]), color, action["actor"], action["process"], String(action["kind"]).to_upper(),
			" %d" % int(action["address"]) if int(action["address"]) >= 0 else "", _outcome_text(action),
		])
	if _at_recorded_end(tick):
		lines.append("")
		var reason := String(broadcast.result["termination_reason"])
		lines.append("Result: %s (%s, tick %d)" % [_winner_text(), REASONS.get(reason, reason), int(broadcast.result["ticks"])])
	return "\n".join(lines)


## The latest recorded actions at or before this frame, newest first.
func _recent_actions(shown: Dictionary) -> Array:
	var recent: Array = shown["actions"] + shown["senses"]
	recent.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["i"]) > int(b["i"]))
	return recent.slice(0, RECENT_ACTIONS)


func _at_recorded_end(tick: int) -> bool:
	return tick >= broadcast.max_tick and broadcast.is_tick_end(index)


func _winner_text() -> String:
	var winner := String(broadcast.result["winner"])
	if not broadcast.entrant_index.has(winner):
		return winner
	return "%s %s wins" % [winner, broadcast.entrants[int(broadcast.entrant_index[winner])]["name"]]


func _result_banner(tick: int) -> String:
	if not _at_recorded_end(tick):
		return ""
	var winner := String(broadcast.result["winner"])
	return _winner_text().to_upper() if broadcast.entrant_index.has(winner) else "RESULT: " + winner.to_upper()


func _agent_panel(state: Dictionary) -> String:
	var lines: PackedStringArray = ["[color=#8a8f98]%s[/color]" % AGENT_NOTE, "", "Own core location: cells %d-%d (ownership not shown)" % [
		int(state["core_base"]), (int(state["core_base"]) + int(state["core_size"]) - 1) % agent.arena_size,
	]]
	for process in state["processes"]:
		lines.append("Process %s at %d (reach %d)" % [process[0], int(process[1]), int(process[2])])
	lines.append("Contacts (historical, anonymous): %d" % (state["contacts"] as Array).size())
	for contact in state["contacts"]:
		lines.append("  cell %d, sampled tick %d, age %d ticks%s" % [
			int(contact["address"]), int(contact["sampled"][0]), int(contact["age_ticks"]),
			" (absent in a newer sample)" if contact["stale_since"] != null else "",
		])
	lines.append("")
	lines.append("Tactical turning points (delivered):")
	var tps: Array = agent.turning_points(index)
	if tps.is_empty():
		lines.append("  none yet")
	else:
		for tp in tps:
			lines.append("  %s" % tp["text"])
	lines.append("")
	lines.append("Recent own events:")
	for event in state["recent_events"]:
		var action: bool = event["status"] != null
		var text := "t%d %s %s" % [int(event["t"]), event["process"], String(event["kind"]).to_upper() if action else String(event["kind"])]
		if event["address"] != null:
			text += " %d" % int(event["address"])
		if action:
			text += " -> %s" % event["status"]
		if event["detail"] != "":
			text += (" (%s)" if action else ": %s") % event["detail"]
		lines.append("  " + text)
	return "\n".join(lines)


static func _flat_box(bg: Color, border: Color, border_w: int = 1, radius: int = 4, pad_x: int = 9, pad_y: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _build_broadcast_theme() -> Theme:
	var t := Theme.new()
	var btn_n := _flat_box(Color("#121b2d"), Color("#263854"), 1, 4, 9, 4)
	var btn_h := _flat_box(Color("#1b2a44"), Color("#38c9ff"), 1, 4, 9, 4)
	var btn_p := _flat_box(Color("#0e223a"), Color("#38c9ff"), 1, 4, 9, 4)
	var btn_d := _flat_box(Color("#0d1320"), Color("#1a2436"), 1, 4, 9, 4)
	for cls in ["Button", "OptionButton", "MenuButton", "CheckButton"]:
		t.set_stylebox("normal", cls, btn_n)
		t.set_stylebox("hover", cls, btn_h)
		t.set_stylebox("pressed", cls, btn_p)
		t.set_stylebox("focus", cls, btn_h)
		t.set_stylebox("disabled", cls, btn_d)
		t.set_color("font_color", cls, Color("#dce8fa"))
		t.set_color("font_hover_color", cls, Color("#ffffff"))
		t.set_color("font_pressed_color", cls, Color("#8ce6ff"))
		t.set_color("font_disabled_color", cls, Color("#4c5d75"))
		t.set_font_size("font_size", cls, 12)
	var edit_n := _flat_box(Color("#0c1322"), Color("#263854"), 1, 4, 7, 3)
	var edit_f := _flat_box(Color("#0f1a2e"), Color("#38c9ff"), 1, 4, 7, 3)
	t.set_stylebox("normal", "LineEdit", edit_n)
	t.set_stylebox("focus", "LineEdit", edit_f)
	t.set_color("font_color", "LineEdit", Color("#eef5ff"))
	t.set_font_size("font_size", "LineEdit", 12)
	var panel := _flat_box(Color("#0a101d", 0.96), Color("#263854"), 1, 6, 14, 12)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("font_color", "Label", Color("#d2dff2"))
	return t


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = _build_broadcast_theme()

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color("#070b14")
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	margin.add_child(root)

	# 1. Slim Top Broadcast Bar.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root.add_child(header)
	_file_menu = MenuButton.new()
	_file_menu.text = "File"
	_file_menu.flat = false
	_file_menu.focus_mode = Control.FOCUS_NONE
	var file_popup := _file_menu.get_popup()
	file_popup.add_item("Open Presentation...", MENU_OPEN)
	file_popup.set_item_shortcut(file_popup.get_item_index(MENU_OPEN), _shortcut(KEY_O))
	file_popup.add_item("Open Bundled Showcase", MENU_SHOWCASE)
	file_popup.add_separator()
	file_popup.add_item("Quit", MENU_QUIT)
	file_popup.id_pressed.connect(_on_file_menu)
	header.add_child(_file_menu)

	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", 13)
	_title.add_theme_color_override("font_color", Color("#9ab0cc"))
	header.add_child(_title)

	_perspective_button = OptionButton.new()
	_perspective_button.focus_mode = Control.FOCUS_NONE
	_perspective_button.add_item("Broadcast")
	_perspective_button.add_item("Agent A")
	_perspective_button.item_selected.connect(func(i: int) -> void: set_perspective(PERSPECTIVES[i]))
	header.add_child(_perspective_button)

	_camera_button = _add_button(header, "Cam: Wide", func() -> void: set_auto_camera(not _ring.auto_camera))
	_camera_button.tooltip_text = "Toggle Wide Full-Ring / Dynamic Auto-Focus Camera (V)"

	_slow_mo_button = _add_button(header, "Slow-Mo", func() -> void: set_slow_mo(not slow_mo))
	_slow_mo_button.tooltip_text = "Toggle 0.35x Slow-Motion Playback (S)"

	_inspector_button = _add_button(header, "Inspector", func() -> void: set_inspector_open(not inspector_open))
	_inspector_button.tooltip_text = "Toggle Technical Inspector Drawer & Classic/Filled Arcs Ring (I)"

	_rendering_button = OptionButton.new()
	_rendering_button.focus_mode = Control.FOCUS_NONE
	_rendering_button.add_item("Classic")
	_rendering_button.add_item("Filled Arcs")
	_rendering_button.select(1)
	_rendering_button.visible = false
	_rendering_button.tooltip_text = "Memory rendering (same arena coordinates)"
	_rendering_button.item_selected.connect(func(i: int) -> void: set_rendering_mode(RingView.RENDER_MODES[i]))
	header.add_child(_rendering_button)

	# 2. Top Broadcast Scoreboard / Agent A Blind Cockpit Header.
	_hud = BroadcastHud.new()
	root.add_child(_hud)

	# 3. Main Stage Body (Full-Width Arena + Collapsible Technical Inspector Drawer).
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	root.add_child(body)

	_ring = RingView.new()
	_ring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ring.size_flags_stretch_ratio = 2.0
	_ring.resized.connect(_position_victory_bar)
	body.add_child(_ring)

	# Victory Ceremony interactive replay buttons (floating inside the Victory Card at recorded end only).
	_victory_bar = HBoxContainer.new()
	_victory_bar.visible = false
	_victory_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_victory_bar.add_theme_constant_override("separation", 8)
	var slow_replay_btn := Button.new()
	slow_replay_btn.text = "Slow-Mo Replay (0.35x)"
	slow_replay_btn.focus_mode = Control.FOCUS_NONE
	slow_replay_btn.add_theme_stylebox_override("normal", _flat_box(Color("#12314a"), Color("#38c9ff"), 1, 4, 10, 4))
	slow_replay_btn.add_theme_stylebox_override("hover", _flat_box(Color("#194568"), Color("#8ce6ff"), 1, 4, 10, 4))
	slow_replay_btn.pressed.connect(start_slow_mo_replay)
	_victory_bar.add_child(slow_replay_btn)
	var replay_btn := Button.new()
	replay_btn.text = "Replay"
	replay_btn.focus_mode = Control.FOCUS_NONE
	replay_btn.pressed.connect(start_standard_replay)
	_victory_bar.add_child(replay_btn)
	var insp_btn := Button.new()
	insp_btn.text = "Inspect"
	insp_btn.focus_mode = Control.FOCUS_NONE
	insp_btn.pressed.connect(func() -> void: set_inspector_open(true))
	_victory_bar.add_child(insp_btn)
	_ring.add_child(_victory_bar)

	# Collapsible Technical Inspector Column (full R1-A side panel + legend).
	_inspector_column = VBoxContainer.new()
	_inspector_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_column.custom_minimum_size = Vector2(360, 0)
	_inspector_column.visible = false
	body.add_child(_inspector_column)

	var side_panel := PanelContainer.new()
	side_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_panel.add_theme_stylebox_override("panel", _flat_box(Color("#0a101d"), Color("#1e2d45"), 1, 4, 8, 6))
	_inspector_column.add_child(side_panel)
	_side = RichTextLabel.new()
	_side.bbcode_enabled = true
	_side.focus_mode = Control.FOCUS_NONE
	_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_theme_font_size_override("normal_font_size", 13)
	side_panel.add_child(_side)

	_legend = LegendView.new()
	_legend.set_perspective("broadcast")
	_legend.visible = false
	_inspector_column.add_child(_legend)

	# 4. Turning-Point Clickable Story Chips Bar.
	_chip_bar = HBoxContainer.new()
	_chip_bar.custom_minimum_size = Vector2(0, 24)
	_chip_bar.add_theme_constant_override("separation", 6)
	root.add_child(_chip_bar)

	# 5. Progressive Telemetry Scrubber + Hidden Synced HSlider for Test Compatibility.
	_story_timeline = StoryTimeline.new()
	_story_timeline.seek_requested.connect(func(t: int) -> void: seek_tick(t))
	root.add_child(_story_timeline)

	_timeline = HSlider.new()
	_timeline.step = 1
	_timeline.focus_mode = Control.FOCUS_NONE
	_timeline.visible = false
	_timeline.value_changed.connect(
		func(value: float) -> void:
			if not _syncing_slider:
				seek_tick(int(value))
	)
	root.add_child(_timeline)

	# 6. Live Caption + Position Readout Row.
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 12)
	root.add_child(status_row)
	_caption = Label.new()
	_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_caption.clip_text = true
	_caption.add_theme_font_size_override("font_size", 12)
	_caption.add_theme_color_override("font_color", Color("#c9dbf2"))
	status_row.add_child(_caption)
	_position_label = Label.new()
	_position_label.visible = false
	_position_label.add_theme_font_size_override("font_size", 12)
	_position_label.add_theme_color_override("font_color", Color("#7f94b0"))
	status_row.add_child(_position_label)

	# 7. Compact Broadcast Transport Deck.
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 5)
	root.add_child(controls)
	_add_button(controls, "Restart", restart)
	_add_button(controls, "<< Tick", func() -> void: step_tick(-1))
	_add_button(controls, "< Step", func() -> void: step_frame(-1))
	_play_button = _add_button(controls, "Play", func() -> void: set_playing(not playing))
	_play_button.add_theme_stylebox_override("normal", _flat_box(Color("#12304a"), Color("#38c9ff"), 1, 4, 14, 4))
	_play_button.add_theme_stylebox_override("hover", _flat_box(Color("#1b4568"), Color("#8ce6ff"), 1, 4, 14, 4))
	_add_button(controls, "Step >", func() -> void: step_frame(1))
	_add_button(controls, "Tick >>", func() -> void: step_tick(1))
	_add_button(controls, "End", jump_to_end)
	_speed_button = OptionButton.new()
	_speed_button.focus_mode = Control.FOCUS_NONE
	_speed_button.allow_reselect = true
	for speed in SPEEDS:
		_speed_button.add_item("%d ticks/s" % int(speed))
	_speed_button.select(DEFAULT_SPEED)
	_speed_button.item_selected.connect(set_speed_index)
	controls.add_child(_speed_button)
	var jump_label := Label.new()
	jump_label.text = "  Tick"
	jump_label.add_theme_font_size_override("font_size", 12)
	jump_label.add_theme_color_override("font_color", Color("#8aa1be"))
	controls.add_child(jump_label)
	_jump = LineEdit.new()
	_jump.custom_minimum_size = Vector2(56, 0)
	_jump.placeholder_text = "G"
	# G or a click focuses the field; Tab focus navigation never parks in it, so
	# Tab always reaches the perspective shortcut in _unhandled_input.
	_jump.focus_mode = Control.FOCUS_CLICK
	_jump.text_submitted.connect(
		func(text: String) -> void:
			jump_to_tick(text)
			_jump.release_focus()
	)
	_jump.gui_input.connect(
		func(ev: InputEvent) -> void:
			if ev is InputEventKey and ev.pressed:
				if ev.keycode == KEY_ESCAPE:
					_jump.release_focus()
					get_viewport().set_input_as_handled()
				elif ev.keycode == KEY_TAB:
					_jump.release_focus()
					set_perspective("agent_a" if perspective == "broadcast" else "broadcast")
					get_viewport().set_input_as_handled()
	)
	controls.add_child(_jump)
	_add_button(controls, "Go", func() -> void: jump_to_tick(_jump.text))
	_add_button(controls, "Help", func() -> void: _help.visible = not _help.visible)
	_controls.append_array([_perspective_button, _speed_button, _timeline])

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(spacer)

	# Sound settings belong to the session, not the fixture, so they stay enabled.
	sound = SoundEffects.new()
	add_child(sound)
	ambient = AmbientAudio.new()
	add_child(ambient)
	_sound_toggle = CheckButton.new()
	_sound_toggle.text = "Sound"
	_sound_toggle.focus_mode = Control.FOCUS_NONE
	_sound_toggle.button_pressed = sound.is_enabled()
	_sound_toggle.toggled.connect(set_sound_enabled)
	controls.add_child(_sound_toggle)
	_volume = HSlider.new()
	_volume.min_value = 0
	_volume.max_value = 100
	_volume.step = 5
	_volume.value = round(sound.volume() * 100.0)
	_volume.custom_minimum_size = Vector2(86, 0)
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.focus_mode = Control.FOCUS_NONE  # Left/Right stay playback keys
	_volume.tooltip_text = "Sound effects volume"
	_volume.value_changed.connect(
		func(value: float) -> void:
			sound.set_volume(value / 100.0)
			_sound_settings_changed()
	)
	controls.add_child(_volume)

	# 8. Compact Footer / Provenance Line (single sleek bottom row).
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 12)
	root.add_child(bottom_row)
	_footer = Label.new()
	_footer.add_theme_font_size_override("font_size", 11)
	_footer.add_theme_color_override("font_color", Color("#647a96"))
	bottom_row.add_child(_footer)
	_hint = Label.new()
	_hint.text = KEY_HINT
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint.clip_text = true
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.add_theme_color_override("font_color", Color("#556982"))
	bottom_row.add_child(_hint)

	# Floating Legend Overlay (for pressing L while in Arena Broadcast mode).
	_floating_legend_panel = PanelContainer.new()
	_floating_legend_panel.visible = false
	_floating_legend_panel.custom_minimum_size = Vector2(440, 0)
	_floating_legend = LegendView.new()
	_floating_legend.set_perspective("broadcast")
	_floating_legend_panel.add_child(_floating_legend)
	add_child(_floating_legend_panel)
	_floating_legend_panel.resized.connect(func() -> void: _floating_legend_panel.position = Vector2(size.x - _floating_legend_panel.size.x - 20.0, 106.0).floor())

	# Keyboard Help Overlay.
	_help = PanelContainer.new()
	_help.visible = false
	var help_text := Label.new()
	help_text.text = HELP
	help_text.add_theme_font_size_override("font_size", 14)
	_help.add_child(help_text)
	add_child(_help)
	_help.resized.connect(func() -> void: _help.position = ((size - _help.size) / 2.0).floor())

	# Squad Roster help, beside the keyboard help in Broadcast.
	_roster_help = PanelContainer.new()
	_roster_help.visible = false
	var roster_text := Label.new()
	roster_text.text = ROSTER_HELP
	roster_text.add_theme_font_size_override("font_size", 14)
	_roster_help.add_child(roster_text)
	add_child(_roster_help)
	_help.visibility_changed.connect(_sync_roster_help)


static func _shortcut(keycode: Key) -> Shortcut:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.command_or_control_autoremap = true
	var shortcut := Shortcut.new()
	shortcut.events = [key]
	return shortcut


func _on_file_menu(id: int) -> void:
	match id:
		MENU_OPEN:
			show_open_dialog()
		MENU_SHOWCASE:
			open_presentation(DEFAULT_FIXTURE)
		MENU_QUIT:
			get_tree().quit()


## File > Open Presentation: choose a presentation folder (manifest.json,
## broadcast.json, agent_a.json). Nothing is shown unless it verifies.
func show_open_dialog() -> void:
	if _open_dialog == null:
		_open_dialog = FileDialog.new()
		_open_dialog.title = "Open Presentation Folder"
		_open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
		_open_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_open_dialog.use_native_dialog = DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)
		_open_dialog.dir_selected.connect(func(dir: String) -> void: open_presentation(dir))
		add_child(_open_dialog)
	var last := _last_directory()
	if last != "" and DirAccess.dir_exists_absolute(last):
		_open_dialog.current_dir = last
	_open_dialog.popup_centered_ratio(0.6)


## A folder (or a manifest.json inside one) dropped on the window opens like File > Open.
func _on_files_dropped(files: PackedStringArray) -> void:
	if files.is_empty():
		return
	var path := files[0].replace("\\", "/")
	if not DirAccess.dir_exists_absolute(path):
		path = path.get_base_dir()
	open_presentation(path)


func _last_directory() -> String:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) != OK:
		return ""
	return String(settings.get_value("open", "last_parent", ""))


func _remember_directory(dir: String) -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)  # a missing or unreadable file just starts empty
	settings.set_value("open", "last_parent", dir.get_base_dir())
	settings.save(SETTINGS_PATH)


func _add_button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	_controls.append(button)
	return button
