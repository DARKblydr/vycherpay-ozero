extends Node

const RATE := 22050
const TAU_F := 6.28318530718
const SETTINGS_PATH := "user://audio_settings.cfg"
const SETTINGS_SECTION := "audio"

var _sounds: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _sfx_cursor := 0
var _ui_cursor := 0
var _ambient: AudioStreamPlayer
var _music: AudioStreamPlayer
var _settings_dirty := false
var _settings_save_delay := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_load_settings()
	_build_sounds()
	_start_ambient()
	_start_music()


func _process(delta: float) -> void:
	if not _settings_dirty:
		return
	_settings_save_delay -= delta
	if _settings_save_delay <= 0.0:
		_save_settings()


func _setup_buses() -> void:
	_ensure_bus("SFX", -4.0)
	_ensure_bus("UI", -6.0)
	_ensure_bus("Ambient", -14.0)
	_ensure_bus("Music", -20.0)

	var sfx_index := AudioServer.get_bus_index("SFX")
	if sfx_index >= 0:
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.32
		reverb.damping = 0.55
		reverb.wet = 0.16
		reverb.dry = 0.92
		AudioServer.add_bus_effect(sfx_index, reverb)

	for index in range(10):
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_sfx_players.append(player)

	for index in range(4):
		var player := AudioStreamPlayer.new()
		player.bus = "UI"
		add_child(player)
		_ui_players.append(player)


func _ensure_bus(bus_name: String, volume_db: float) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	AudioServer.set_bus_volume_db(index, volume_db)


func _build_sounds() -> void:
	_sounds["click"] = _tone(1180.0, 0.055, 0.30, 42.0, 0.02)
	_sounds["hover"] = _tone(760.0, 0.045, 0.16, 36.0)
	_sounds["scoop"] = _splash(0.28, 0.55, 95.0)
	_sounds["pour"] = _pour_sound()
	_sounds["coin"] = _coin_sound()
	_sounds["buy"] = _arpeggio([523.25, 659.25, 783.99], 0.11, 0.22)
	_sounds["level"] = _arpeggio([523.25, 659.25, 783.99, 1046.5], 0.16, 0.28)
	_sounds["error"] = _tone(150.0, 0.22, 0.28, 9.0, 0.0, 90.0)
	_sounds["valve"] = _tone(420.0, 0.18, 0.18, 16.0, 0.28, 260.0)
	_sounds["step"] = _tone(85.0, 0.10, 0.16, 22.0, 0.18)
	_sounds["event"] = _tone(300.0, 0.45, 0.18, 4.0, 0.05, 620.0)


func _start_ambient() -> void:
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = "Ambient"
	_ambient.stream = _ambient_loop()
	add_child(_ambient)
	_ambient.play()


func _start_music() -> void:
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.stream = _music_loop()
	add_child(_music)
	_music.play()


func play_sfx(sound_name: String, pitch := 1.0, volume_db := 0.0) -> void:
	var stream: AudioStream = _sounds.get(sound_name)
	if stream == null or _sfx_players.is_empty():
		return
	var player := _next_player(_sfx_players, true)
	player.stream = stream
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	player.volume_db = volume_db
	player.play()


func set_bus_linear(bus_name: String, value: float) -> void:
	_apply_bus_linear(bus_name, value)
	_settings_dirty = true
	_settings_save_delay = 0.35


func _apply_bus_linear(bus_name: String, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var linear := clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(index, linear <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.001)))


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for bus_name in ["Master", "Music", "SFX"]:
		if config.has_section_key(SETTINGS_SECTION, bus_name):
			var value := float(config.get_value(SETTINGS_SECTION, bus_name, 1.0))
			_apply_bus_linear(bus_name, value)


func _save_settings() -> void:
	_settings_dirty = false
	var config := ConfigFile.new()
	for bus_name in ["Master", "Music", "SFX"]:
		var index := AudioServer.get_bus_index(bus_name)
		if index < 0:
			continue
		var linear := clampf(db_to_linear(AudioServer.get_bus_volume_db(index)), 0.0, 1.0)
		if AudioServer.is_bus_mute(index):
			linear = 0.0
		config.set_value(SETTINGS_SECTION, bus_name, linear)
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_error("Не удалось сохранить настройки звука: %s" % error_string(error))


func play_ui(sound_name := "click") -> void:
	var stream: AudioStream = _sounds.get(sound_name)
	if stream == null or _ui_players.is_empty():
		return
	var player := _next_player(_ui_players, false)
	player.stream = stream
	player.pitch_scale = 1.0
	player.volume_db = 0.0
	player.play()


func _next_player(pool: Array[AudioStreamPlayer], use_cursor: bool) -> AudioStreamPlayer:
	for player in pool:
		if not player.playing:
			return player
	if use_cursor:
		var player := pool[_sfx_cursor % pool.size()]
		_sfx_cursor += 1
		return player
	var ui_player := pool[_ui_cursor % pool.size()]
	_ui_cursor += 1
	return ui_player


func _tone(freq: float, duration: float, volume: float, decay: float,
		noise := 0.0, end_freq := 0.0) -> AudioStreamWAV:
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var target := end_freq if end_freq > 0.0 else freq
	for index in range(count):
		var t := float(index) / float(RATE)
		var f := lerpf(freq, target, t / maxf(duration, 0.001))
		var env := exp(-decay * t)
		var value := sin(TAU_F * f * t) * volume * env
		if noise > 0.0:
			value += randf_range(-1.0, 1.0) * noise * env
		samples[index] = value
	return _stream_from_samples(samples, false)


func _splash(duration: float, volume: float, low_freq: float) -> AudioStreamWAV:
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for index in range(count):
		var t := float(index) / float(RATE)
		var env := exp(-7.0 * t)
		var noise := randf_range(-1.0, 1.0) * 0.22 * env
		var low := sin(TAU_F * low_freq * t) * 0.10 * env
		samples[index] = noise + low
	return _stream_from_samples(samples, false)


func _pour_sound() -> AudioStreamWAV:
	var duration := 0.55
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for index in range(count):
		var t := float(index) / float(RATE)
		var env := minf(1.0, t * 8.0) * exp(-2.0 * t)
		var noise := randf_range(-1.0, 1.0) * 0.12 * env
		var rumble := sin(TAU_F * 72.0 * t) * 0.18 * env
		var hiss := sin(TAU_F * 640.0 * t + sin(t * 18.0)) * 0.03 * env
		samples[index] = noise + rumble + hiss
	return _stream_from_samples(samples, false)


func _coin_sound() -> AudioStreamWAV:
	var duration := 0.24
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for index in range(count):
		var t := float(index) / float(RATE)
		var env := exp(-9.0 * t)
		var first := sin(TAU_F * 1046.5 * t) * 0.22
		var second := 0.0
		if t > 0.06:
			second = sin(TAU_F * 1568.0 * (t - 0.06)) * 0.16 * exp(-10.0 * (t - 0.06))
		samples[index] = (first + second) * env
	return _stream_from_samples(samples, false)


func _arpeggio(notes: Array, step: float, volume: float) -> AudioStreamWAV:
	var duration := step * float(notes.size()) + 0.35
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for index in range(count):
		var t := float(index) / float(RATE)
		var value := 0.0
		for note_index in range(notes.size()):
			var start := float(note_index) * step
			if t >= start:
				var local := t - start
				var env := exp(-6.0 * local)
				value += sin(TAU_F * float(notes[note_index]) * local) * volume * env
		samples[index] = value
	return _stream_from_samples(samples, false)


func _ambient_loop() -> AudioStreamWAV:
	var duration := 6.0
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for index in range(count):
		var t := float(index) / float(RATE)
		var wind := sin(TAU_F * 110.0 * t) * 0.025
		wind += sin(TAU_F * 164.0 * t + 1.2) * 0.018
		wind += sin(TAU_F * 73.0 * t + 2.4) * 0.015
		var swell := 0.75 + 0.25 * sin(TAU_F * (1.0 / duration) * t)
		samples[index] = wind * swell
	return _stream_from_samples(samples, true)


func _music_loop() -> AudioStreamWAV:
	var duration := 8.0
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var notes := [261.63, 329.63, 392.0, 523.25, 392.0, 329.63]
	for index in range(count):
		var t := float(index) / float(RATE)
		var value := sin(TAU_F * 130.81 * t) * 0.018
		var step := 0.66
		var note_index := int(t / step) % notes.size()
		var local := fmod(t, step)
		var env := exp(-3.2 * local) * (1.0 - exp(-20.0 * local))
		value += sin(TAU_F * notes[note_index] * local) * 0.075 * env
		samples[index] = value
	return _stream_from_samples(samples, true)


func _stream_from_samples(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for index in range(samples.size()):
		data.encode_s16(index * 2, int(clampf(samples[index], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream
