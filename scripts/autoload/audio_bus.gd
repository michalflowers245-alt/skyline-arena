extends Node

## Polyphonic procedural SFX + looping combat music bed.
## Single-player streams cut each other off on full-auto — use voice pools.

const POLY := {
	"shoot": 8,
	"shoot_ar": 8,
	"shoot_m4": 8,
	"shoot_dmr": 4,
	"hit": 4,
	"hit_hs": 3,
	"footstep": 4,
	"land": 2,
	"armor": 3,
	"reload": 2,
	"reload_mag_out": 2,
	"reload_mag_in": 2,
	"reload_bolt": 2,
	"reload_end": 2,
}

var _pools: Dictionary = {} ## id -> Array[AudioStreamPlayer]
var _pool_i: Dictionary = {} ## id -> round-robin index
var _cache: Dictionary = {} ## id -> AudioStream (procedural fallback)
var _gun_banks: Dictionary = {} ## id -> Array[AudioStream] sampled variants
var _music: AudioStreamPlayer
var _music_target_db: float = -16.0
var _music_on: bool = false
var _listener: Node3D = null ## player camera / body for distance attenuation


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_gun_samples()
	_build_sfx_banks()
	var ids := [
		"shoot", "shoot_ar", "shoot_m4", "shoot_dmr",
		"hit", "hit_hs", "armor", "death", "hurt",
		"jet", "slide", "jump", "ability", "ui",
		"reload", "reload_mag_out", "reload_mag_in", "reload_bolt", "reload_end",
		"empty", "switch", "kill",
		"footstep", "land",
	]
	for id in ids:
		var n: int = int(POLY.get(id, 1))
		var arr: Array = []
		for i in n:
			var p := AudioStreamPlayer.new()
			p.bus = "Master"
			p.name = "SFX_%s_%d" % [id, i]
			p.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(p)
			arr.append(p)
		_pools[id] = arr
		_pool_i[id] = 0
		if not _gun_banks.has(id):
			_cache[id] = _tone_for(id)

	_music = AudioStreamPlayer.new()
	_music.name = "CombatMusic"
	_music.bus = "Master"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	_music.volume_db = -80.0
	add_child(_music)
	_music.stream = _build_combat_loop()
	call_deferred("_wire_match_music")


func _load_gun_samples() -> void:
	## Real CC0 firearm recordings (processed for FPS layering).
	_gun_banks = {
		"shoot_ar": _load_bank([
			"res://assets/audio/guns/ar_01.wav",
			"res://assets/audio/guns/ar_02.wav",
			"res://assets/audio/guns/ar_03.wav",
			"res://assets/audio/guns/ar_04.wav",
		]),
		"shoot_m4": _load_bank([
			"res://assets/audio/guns/m4_01.wav",
			"res://assets/audio/guns/m4_02.wav",
			"res://assets/audio/guns/m4_03.wav",
			"res://assets/audio/guns/m4_04.wav",
		]),
		"shoot_dmr": _load_bank([
			"res://assets/audio/guns/dmr_01.wav",
			"res://assets/audio/guns/dmr_02.wav",
			"res://assets/audio/guns/dmr_03.wav",
		]),
	}
	# Generic shoot falls back to AR bank
	if _gun_banks["shoot_ar"].size() > 0:
		_gun_banks["shoot"] = _gun_banks["shoot_ar"]


func _build_sfx_banks() -> void:
	## Multiple procedural variants so reload/footsteps don't sound identical every time.
	_gun_banks["footstep"] = [
		_synth_footstep(1.0), _synth_footstep(0.92), _synth_footstep(1.08), _synth_footstep(0.85),
	]
	_gun_banks["reload_mag_out"] = [_synth_reload_stage("out", 0.0), _synth_reload_stage("out", 0.05)]
	_gun_banks["reload_mag_in"] = [_synth_reload_stage("in", 0.0), _synth_reload_stage("in", 0.04)]
	_gun_banks["reload_bolt"] = [_synth_reload_stage("bolt", 0.0), _synth_reload_stage("bolt", 0.03)]
	_gun_banks["reload"] = _gun_banks["reload_mag_out"]
	_gun_banks["reload_end"] = [_synth_reload(true), _synth_reload_stage("bolt", 0.02)]


func set_listener(node: Node3D) -> void:
	_listener = node


func listener_position() -> Vector3:
	if _listener and is_instance_valid(_listener):
		return _listener.global_position
	var tree := get_tree()
	if tree:
		var p := tree.get_first_node_in_group("player")
		if p is Node3D:
			return (p as Node3D).global_position
	return Vector3.ZERO


func _attenuate_db(world_pos: Vector3, base_db: float = 0.0) -> float:
	var lp := listener_position()
	if lp == Vector3.ZERO and (_listener == null or not is_instance_valid(_listener)):
		return base_db
	var d := lp.distance_to(world_pos)
	var t := clampf((d - 4.0) / 36.0, 0.0, 1.0)
	var drop := lerpf(0.0, 28.0, t * t)
	if d > 55.0:
		drop += 8.0
	return base_db - drop


func _load_bank(paths: Array) -> Array:
	var out: Array = []
	for p in paths:
		var s: AudioStream = null
		if ResourceLoader.exists(p):
			var res: Resource = load(p)
			if res is AudioStream:
				s = res
		if s == null:
			s = _load_pcm_wav(p)
		if s != null:
			out.append(s)
	return out


func _load_pcm_wav(res_path: String) -> AudioStreamWAV:
	## Runtime fallback when .import is missing (headless / first boot).
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return null
	var bytes := f.get_buffer(f.get_length())
	if bytes.size() < 44:
		return null
	# Minimal RIFF/WAVE PCM parser
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	if bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var pos := 12
	var channels := 1
	var rate := 44100
	var bits := 16
	var data_offset := -1
	var data_size := 0
	while pos + 8 <= bytes.size():
		var chunk_id := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var chunk_size := bytes.decode_u32(pos + 4)
		pos += 8
		if chunk_id == "fmt ":
			channels = bytes.decode_u16(pos + 2)
			rate = bytes.decode_u32(pos + 4)
			bits = bytes.decode_u16(pos + 14)
		elif chunk_id == "data":
			data_offset = pos
			data_size = chunk_size
			break
		pos += chunk_size
		if chunk_size % 2 == 1:
			pos += 1
	if data_offset < 0 or bits != 16:
		return null
	var pcm := bytes.slice(data_offset, data_offset + data_size)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = channels > 1
	stream.data = pcm
	return stream


func _wire_match_music() -> void:
	if not is_instance_valid(GameState):
		return
	if not GameState.match_started.is_connected(_on_match_started):
		GameState.match_started.connect(_on_match_started)
	if not GameState.match_ended.is_connected(_on_match_ended_music):
		GameState.match_ended.connect(_on_match_ended_music)
	if GameState.match_active and not GameState.match_over:
		start_combat_music()


func _on_match_started() -> void:
	start_combat_music()


func _on_match_ended_music(_winner: int) -> void:
	stop_combat_music(1.2)


func set_master_linear(linear: float) -> void:
	var v := clampf(linear, 0.0, 1.0)
	var db := -80.0 if v <= 0.001 else linear_to_db(v)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), db)


func play(id: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var key := id
	if not _pools.has(key):
		key = "ui" if _pools.has("ui") else ""
	if key == "":
		return
	var arr: Array = _pools[key]
	var i: int = int(_pool_i[key])
	_pool_i[key] = (i + 1) % arr.size()
	var p: AudioStreamPlayer = arr[i]
	var stream: AudioStream = null
	if _gun_banks.has(key) and _gun_banks[key].size() > 0:
		var bank: Array = _gun_banks[key]
		stream = bank[randi() % bank.size()]
	elif _cache.has(key):
		stream = _cache[key]
	else:
		stream = _tone_for(key)
		_cache[key] = stream
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	p.volume_db = volume_db
	p.play()


func play_shoot(weapon_id: String) -> void:
	play_shoot_at(weapon_id, listener_position())


func play_shoot_at(weapon_id: String, world_pos: Vector3) -> void:
	var vol := _attenuate_db(world_pos, 0.0)
	var near := world_pos.distance_to(listener_position()) < 2.5
	match weapon_id:
		"ar":
			play("shoot_ar", randf_range(0.97, 1.03), (1.0 if near else vol))
		"smg":
			play("shoot_m4", randf_range(0.98, 1.05), (0.5 if near else vol - 1.0))
		"dmr":
			play("shoot_dmr", randf_range(0.96, 1.02), (2.0 if near else vol + 1.0))
		_:
			play("shoot", randf_range(0.97, 1.03), (0.5 if near else vol))


func play_footstep(surface: String, pitch: float = 1.0, volume_db: float = -3.0) -> void:
	## Surface-aware footsteps — pitch/volume shaped per material.
	match surface:
		"metal":
			play("footstep", pitch * 1.25, volume_db + 1.0)
		"wood":
			play("footstep", pitch * 0.92, volume_db - 0.5)
		"grass":
			play("footstep", pitch * 0.78, volume_db - 2.5)
		"water":
			play("footstep", pitch * 0.7, volume_db + 0.5)
		_:
			play("footstep", pitch, volume_db) # concrete default


func start_combat_music() -> void:
	_music_on = true
	if _music.stream == null:
		_music.stream = _build_combat_loop()
	if not _music.playing:
		_music.play()
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", _music_target_db, 0.8)


func stop_combat_music(fade: float = 0.6) -> void:
	_music_on = false
	if not is_instance_valid(_music):
		return
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -80.0, maxf(0.05, fade))
	tw.tween_callback(func():
		if not _music_on and is_instance_valid(_music):
			_music.stop()
	)


func _sample_to_bytes(samples: PackedFloat32Array) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var s := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	return data


func _make_wav(samples: PackedFloat32Array, rate: int = 22050) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = _sample_to_bytes(samples)
	return stream


func _tone_for(id: String) -> AudioStreamWAV:
	match id:
		"shoot_ar":
			return _synth_gun(true, false)
		"shoot_m4":
			return _synth_gun(false, false)
		"shoot_dmr":
			return _synth_gun(true, true)
		"shoot":
			return _synth_gun(false, false)
		"footstep":
			return _synth_footstep(1.0)
		"land":
			return _synth_land()
		"hit":
			return _synth_hit(false)
		"hit_hs":
			return _synth_hit(true)
		"armor":
			return _synth_armor()
		"reload", "reload_mag_out":
			return _synth_reload_stage("out")
		"reload_mag_in":
			return _synth_reload_stage("in")
		"reload_bolt":
			return _synth_reload_stage("bolt")
		"reload_end":
			return _synth_reload(true)
		"kill":
			return _synth_kill()
		"death":
			return _synth_death()
		"hurt":
			return _synth_hurt()
		"empty":
			return _synth_click()
		"switch":
			return _synth_switch()
		"jet":
			return _synth_noise_burst(110.0, 0.14, 0.55, 0.32)
		"slide":
			return _synth_noise_burst(90.0, 0.16, 0.35, 0.28)
		"jump":
			return _synth_blip(320.0, 0.07, 0.3)
		"ability":
			return _synth_blip(520.0, 0.16, 0.35)
		"ui":
			return _synth_blip(660.0, 0.05, 0.25)
		_:
			return _synth_blip(440.0, 0.06, 0.2)


func _synth_gun(heavy: bool, sniper: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.22 if sniper else (0.14 if heavy else 0.11)
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var f_boom := 72.0 if heavy else 95.0
	if sniper:
		f_boom = 55.0
	var f_crack := 1800.0 if sniper else (1400.0 if heavy else 2200.0)
	for i in n:
		var t := float(i) / rate
		var env_boom := exp(-t * (8.0 if sniper else 14.0))
		var env_crack := exp(-t * (28.0 if sniper else 42.0))
		var env_noise := exp(-t * (18.0 if sniper else 26.0))
		var boom := sin(TAU * f_boom * t) * 0.55 + sin(TAU * f_boom * 0.5 * t) * 0.25
		var crack := sin(TAU * f_crack * t) * 0.35 + sin(TAU * f_crack * 1.7 * t) * 0.15
		var noise := (randf() * 2.0 - 1.0) * (0.7 if heavy else 0.55)
		# Band-ish: mix high noise less after first ms
		if t > 0.02:
			noise *= 0.55
		var s := boom * env_boom * 0.7 + crack * env_crack * 0.55 + noise * env_noise * 0.45
		if sniper:
			s += sin(TAU * 220.0 * t) * exp(-t * 6.0) * 0.25
		samples[i] = clampf(s * 0.95, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_footstep(pitch_var: float = 1.0) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.085 + randf() * 0.02
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var thud_f := 85.0 * pitch_var
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 28.0)
		var thud := sin(TAU * thud_f * t) * 0.6 + sin(TAU * thud_f * 0.65 * t) * 0.35
		var grit := (randf() * 2.0 - 1.0) * exp(-t * 55.0) * 0.55
		samples[i] = clampf((thud * env + grit) * 0.85, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_reload_stage(kind: String, seed_shift: float = 0.0) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.12
	match kind:
		"out":
			dur = 0.16
		"in":
			dur = 0.11
		"bolt":
			dur = 0.09
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		match kind:
			"out":
				var scrape := (randf() * 2.0 - 1.0) * exp(-t * 12.0) * 0.4
				var low := sin(TAU * (220.0 + seed_shift * 40.0) * t) * exp(-t * 10.0) * 0.35
				s = scrape + low
			"in":
				var clack := sin(TAU * (780.0 + seed_shift * 60.0) * t) * exp(-t * 28.0) * 0.45
				var thump := sin(TAU * 140.0 * t) * exp(-t * 22.0) * 0.3
				s = clack + thump
			"bolt":
				var rack := sin(TAU * (1100.0 + seed_shift * 80.0) * t) * exp(-t * 32.0) * 0.4
				var metal := sin(TAU * 1600.0 * t) * exp(-t * 40.0) * 0.22
				s = rack + metal
			_:
				s = sin(TAU * 400.0 * t) * exp(-t * 20.0) * 0.3
		samples[i] = clampf(s, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_land() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.16
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 12.0)
		var thud := sin(TAU * 48.0 * t) * 0.7 + sin(TAU * 90.0 * t) * 0.3
		var grit := (randf() * 2.0 - 1.0) * exp(-t * 20.0) * 0.5
		samples[i] = clampf((thud * env + grit) * 0.9, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_hit(headshot: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.12 if headshot else 0.1
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		if headshot:
			var ping := sin(TAU * 1450.0 * t) * exp(-t * 22.0) * 0.55
			var body := sin(TAU * 180.0 * t) * exp(-t * 16.0) * 0.35
			var tick := (randf() * 2.0 - 1.0) * exp(-t * 60.0) * 0.25
			samples[i] = clampf(ping + body + tick, -1.0, 1.0)
		else:
			var thud := sin(TAU * 140.0 * t) * exp(-t * 18.0) * 0.55
			var slap := (randf() * 2.0 - 1.0) * exp(-t * 35.0) * 0.5
			var mid := sin(TAU * 420.0 * t) * exp(-t * 28.0) * 0.25
			samples[i] = clampf(thud + slap + mid, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_armor() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.08
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var ring := sin(TAU * 2100.0 * t) * exp(-t * 30.0) * 0.4
		var clack := (randf() * 2.0 - 1.0) * exp(-t * 50.0) * 0.45
		samples[i] = clampf(ring + clack, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_reload(end: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.09 if end else 0.18
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		if end:
			var click := sin(TAU * 900.0 * t) * exp(-t * 35.0) * 0.4
			var metal := sin(TAU * 1400.0 * t) * exp(-t * 40.0) * 0.25
			samples[i] = clampf(click + metal, -1.0, 1.0)
		else:
			var env := sin(PI * clampf(t / dur, 0.0, 1.0))
			var scrape := (randf() * 2.0 - 1.0) * 0.35 + sin(TAU * 280.0 * t) * 0.3
			samples[i] = clampf(scrape * env * 0.7, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_kill() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.14
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var a := sin(TAU * 880.0 * t) * exp(-t * 14.0)
		var b := sin(TAU * 1320.0 * t) * exp(-t * 18.0) * 0.6
		samples[i] = clampf((a + b) * 0.55, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_death() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.35
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var env := pow(1.0 - t / dur, 0.55)
		var wave := sin(TAU * 70.0 * t) * 0.5 + sin(TAU * 40.0 * t) * 0.35
		var noise := (randf() * 2.0 - 1.0) * 0.45
		samples[i] = clampf((wave + noise) * env * 0.7, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_hurt() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.14
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 12.0)
		var wave := sin(TAU * 150.0 * t) * 0.45 + (randf() * 2.0 - 1.0) * 0.4
		samples[i] = clampf(wave * env * 0.75, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_click() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.05
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		samples[i] = clampf(sin(TAU * 1200.0 * t) * exp(-t * 70.0) * 0.35, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_switch() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.08
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var a := sin(TAU * 380.0 * t) * exp(-t * 25.0)
		var b := (randf() * 2.0 - 1.0) * exp(-t * 40.0) * 0.3
		samples[i] = clampf((a + b) * 0.5, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_noise_burst(freq: float, dur: float, noise_amt: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * (1.0 / maxf(dur * 0.35, 0.02)))
		var wave := sin(TAU * freq * t) * (1.0 - noise_amt * 0.5)
		wave += (randf() * 2.0 - 1.0) * noise_amt
		samples[i] = clampf(wave * env * amp, -1.0, 1.0)
	return _make_wav(samples, rate)


func _synth_blip(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * (1.0 / maxf(dur * 0.4, 0.02)))
		samples[i] = clampf(sin(TAU * freq * t) * env * amp, -1.0, 1.0)
	return _make_wav(samples, rate)


func _build_combat_loop() -> AudioStreamWAV:
	## ~4s tense arena bed: bass pulse + noise hats + drone. Seamless loop.
	var rate := 22050
	var bpm := 112.0
	var beat := 60.0 / bpm
	var bars := 8.0 # 2 bars of 4/4
	var dur := beat * bars
	var n := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var beat_pos := fmod(t, beat) / beat
		var bar_beat := int(floor(t / beat)) % 4

		# Sub drone
		var drone := sin(TAU * 55.0 * t) * 0.12 + sin(TAU * 82.5 * t) * 0.06

		# Kick on 1 and 3
		var kick := 0.0
		if bar_beat == 0 or bar_beat == 2:
			kick = sin(TAU * 60.0 * beat_pos * 0.35) * exp(-beat_pos * 14.0) * 0.38

		# Snare-ish noise on 2 and 4
		var snare := 0.0
		if bar_beat == 1 or bar_beat == 3:
			snare = (randf() * 2.0 - 1.0) * exp(-beat_pos * 18.0) * 0.16

		# Offbeat hats
		var hat := 0.0
		var hat_t := fmod(t, beat * 0.5) / (beat * 0.5)
		if fmod(t, beat * 0.5) < 0.04:
			hat = (randf() * 2.0 - 1.0) * exp(-hat_t * 40.0) * 0.07

		# Tension riser tone (slow LFO)
		var tension := sin(TAU * 110.0 * t + sin(TAU * 0.25 * t) * 2.0) * 0.04

		var s := drone + kick + snare + hat + tension
		# Soft edge for seamless loop
		var edge := 0.02
		var fade := 1.0
		if t < edge:
			fade = t / edge
		elif t > dur - edge:
			fade = (dur - t) / edge
		samples[i] = clampf(s * fade * 0.85, -1.0, 1.0)

	var stream := _make_wav(samples, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = n
	return stream
