extends Node
## Subtle procedural ambient tension bed for live Broadcast playback.
##
## Deterministic 16-bit mono PCM loop routed through SoundEffects.BUS so the
## viewer's Sound toggle and volume slider govern it automatically. It never
## reads or modifies SoundEffects.played, SoundEffects.active_voices(), or
## SoundCues, and in Agent A mode plays only a constant-level sonar room tone
## independent of Broadcast match tension.

const SoundEffects := preload("res://scripts/sound_effects.gd")
const MIX_RATE := 22050
const LOOP_SECONDS := 2.0

var _player: AudioStreamPlayer
var _stream: AudioStreamWAV
var _target_db := -60.0
var _target_pitch := 1.0
var _active := false


func _ready() -> void:
	name = "AmbientAudio"
	_stream = _build_loop()
	_player = AudioStreamPlayer.new()
	_player.bus = SoundEffects.BUS
	_player.stream = _stream
	_player.volume_db = -60.0
	add_child(_player)


func update_bed(playing: bool, audible: bool, in_intro: bool, at_end: bool, perspective: String, tension: float) -> void:
	if _player == null or DisplayServer.get_name() == "headless":
		return
	var should_run := playing and audible and not in_intro and not at_end
	if not should_run:
		stop_bed()
		return
	if perspective == "agent_a":
		# Strictly constant low cockpit room tone: zero Broadcast tension signal.
		_target_db = -31.0
		_target_pitch = 0.88
	else:
		# Quiet in recon, taut pulse during siege, urgent heartbeat at critical climax.
		var t := clampf(tension, 0.0, 1.0)
		if t < 0.20:
			_target_db = -36.0
			_target_pitch = 0.85
		else:
			_target_db = lerpf(-28.0, -15.5, (t - 0.20) / 0.80)
			_target_pitch = lerpf(0.90, 1.24, (t - 0.20) / 0.80)
	if not _active:
		_active = true
		_player.volume_db = _target_db
		_player.pitch_scale = _target_pitch
		if _player.is_inside_tree():
			_player.play()
	else:
		_player.volume_db = lerpf(_player.volume_db, _target_db, 0.14)
		_player.pitch_scale = lerpf(_player.pitch_scale, _target_pitch, 0.14)


func stop_bed() -> void:
	_active = false
	if _player != null and _player.playing:
		_player.stop()


static func _build_loop() -> AudioStreamWAV:
	var count := int(round(LOOP_SECONDS * MIX_RATE))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	# Seamless integer-cycle frequencies over LOOP_SECONDS (2.0s) so loop clicks are zero.
	for n in count:
		var t := float(n) / MIX_RATE
		var pulse := 0.55 + 0.45 * pow(0.5 + 0.5 * sin(TAU * 2.0 * t - PI * 0.5), 2.5)
		var sub := sin(TAU * 52.0 * t)
		var fifth := 0.35 * sin(TAU * 78.0 * t)
		var shimmer := 0.12 * sin(TAU * 156.0 * t) * (0.5 + 0.5 * sin(TAU * 1.0 * t))
		var sample := clampf((sub + fifth + shimmer) * pulse * 0.28, -1.0, 1.0)
		bytes.encode_s16(n * 2, int(round(sample * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = bytes
	return wav
