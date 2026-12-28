extends Node

# Lightweight procedural audio engine (zero external asset files required)
# Synthesizes Mumbai rain patter, ocean surf, vehicle engine hum, footsteps, horn & chimes.

var muted: bool = false
var master_volume: float = 0.45

var amb_player: AudioStreamPlayer
var amb_playback: AudioStreamGeneratorPlayback
var sfx_player: AudioStreamPlayer
var sfx_playback: AudioStreamGeneratorPlayback

var phase_ocean: float = 0.0
var phase_engine: float = 0.0
var rain_level: float = 0.6
var engine_pitch: float = 0.0
var driving: bool = false
var footstep_timer: float = 0.0
var horn_timer: float = 0.0
var chime_timer: float = 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 1337
	amb_player = AudioStreamPlayer.new()
	var amb_stream := AudioStreamGenerator.new()
	amb_stream.mix_rate = 16000.0
	amb_stream.buffer_length = 0.25
	amb_player.stream = amb_stream
	amb_player.volume_db = -8.0
	add_child(amb_player)
	amb_player.play()
	amb_playback = amb_player.get_stream_playback() as AudioStreamGeneratorPlayback

	sfx_player = AudioStreamPlayer.new()
	var sfx_stream := AudioStreamGenerator.new()
	sfx_stream.mix_rate = 16000.0
	sfx_stream.buffer_length = 0.18
	sfx_player.stream = sfx_stream
	sfx_player.volume_db = -6.0
	add_child(sfx_player)
	sfx_player.play()
	sfx_playback = sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback


func set_muted(m: bool) -> void:
	muted = m
	if amb_player != null:
		amb_player.stream_paused = m
	if sfx_player != null:
		sfx_player.stream_paused = m


func play_horn() -> void:
	horn_timer = 0.28


func play_chime() -> void:
	chime_timer = 0.36


func play_footstep() -> void:
	footstep_timer = 0.06


func _process(_delta: float) -> void:
	if muted:
		return
	_fill_ambience()
	_fill_sfx()


func _fill_ambience() -> void:
	if amb_playback == null:
		return
	var frames := amb_playback.get_frames_available()
	var dt := 1.0 / 16000.0
	for i in range(frames):
		phase_ocean += dt
		var ocean_env := 0.5 + 0.5 * sin(phase_ocean * 0.55)
		var n := rng.randf_range(-1.0, 1.0)
		var rain := n * rain_level * 0.11
		var surf := n * ocean_env * 0.065
		var eng := 0.0
		if driving:
			phase_engine += (52.0 + engine_pitch * 95.0) * dt
			eng = (sin(phase_engine * TAU) * 0.55 + sin(phase_engine * TAU * 2.0) * 0.25) * 0.09
		var s := clampf((rain + surf + eng) * master_volume, -0.8, 0.8)
		amb_playback.push_frame(Vector2(s, s))


func _fill_sfx() -> void:
	if sfx_playback == null:
		return
	var frames := sfx_playback.get_frames_available()
	var dt := 1.0 / 16000.0
	for i in range(frames):
		var s := 0.0
		if horn_timer > 0.0:
			horn_timer -= dt
			var env := clampf(horn_timer * 6.0, 0.0, 1.0)
			var t := horn_timer * TAU
			s += (sin(t * 390.0) + sin(t * 495.0)) * 0.18 * env
		if chime_timer > 0.0:
			chime_timer -= dt
			var env2 := clampf(chime_timer * 3.2, 0.0, 1.0)
			var f := 587.0 if chime_timer > 0.18 else 880.0
			s += sin(chime_timer * TAU * f) * 0.22 * env2
		if footstep_timer > 0.0:
			footstep_timer -= dt
			s += rng.randf_range(-0.18, 0.18) * (footstep_timer / 0.06)
		s = clampf(s * master_volume, -0.8, 0.8)
		sfx_playback.push_frame(Vector2(s, s))
