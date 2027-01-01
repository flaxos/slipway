extends Node
## Original synthesized coastal & aviation soundscape + 3D Spatial Living Harbour Audio (Phase V1).
const RATE := 22050
const SPATIAL_RATE := 22050
var cues := {}
var spatial_3d := {}
var spatial_rms := {}
var _mech_audio_state := {}
var listener_3d: AudioListener3D
var buoy_timer := 6.5
const MECH_AUDIO_IDS := ["mech_waterwheel", "mech_windmill", "mech_steam", "mech_diesel", "mech_gears", "mech_cable", "mech_skycar_bell"]
const LOOP_BED_IDS := ["engine_bed", "cave_echo_bed", "water_bed", "wind_bed", "rain_bed", "sea_ambience", "carrier", "kiln_boiler"]

## Value-only PCM caches (PackedByteArray + scalars — zero Object/Resource leaks at exit, instant <1 ms scene reloads!)
static var _pcm_2d: Dictionary = {}
static var _pcm_3d: Dictionary = {}
var _audio_paused := false

func _ready() -> void:
	if not _pcm_2d.is_empty():
		for cid in _pcm_2d:
			var rec: Dictionary = _pcm_2d[cid]
			_spawn_2d_player(str(cid), rec["data"] as PackedByteArray, int(rec["samples"]), bool(rec["loop"]))
		return
	# Starter cough-catch, splashes, flash-steam relief valve, and mechanical cues
	make_starter("prop")
	make_splash("splash", 0.56, 0.78, 0.24)
	make_splash("smooth_splash", 0.44, 0.62, 0.19)
	make_splash("heavy_splash", 0.78, 0.92, 0.33)
	make_cue("step_pop", 0.42, 165.0, 410.0, 0.86, 0.21)
	make_steam_cue("steam")
	make_cue("hook", 0.19, 630.0, 250.0, 0.19, 0.25)
	make_cue("winch", 0.11, 245.0, 155.0, 0.41, 0.22)
	make_cue("strain", 0.34, 108.0, 46.0, 0.38, 0.26)
	make_cue("trapeze", 0.47, 282.0, 130.0, 0.27, 0.29)
	make_cue("mooring", 0.83, 96.0, 59.0, 0.38, 0.26)
	make_cue("escort_call", 0.93, 104.0, 158.0, 0.16, 0.26)
	make_cue("steam_whistle", 1.37, 474.0, 408.0, 0.11, 0.29)
	make_chime("lamp", 1.15, [330.0, 415.3, 495.0], 0.24)
	make_chime("buoy_bell", 1.60, [293.66, 440.0, 587.33], 0.12)
	make_chime("coin", 0.58, [523.25, 659.25, 783.99], 0.24)
	make_wrench("wrench")
	make_winch_clank("winch_clank")
	make_weld_strike("weld_strike")
	make_mug_clink("mug_clink")
	make_zeppelin_horn("zeppelin_horn")
	make_dreadnought_horn("dreadnought_horn")
	make_arch_whoosh("arch_whoosh")
	make_cave_splash("cave_splash")
	make_ferry_horn("ferry_horn")
	make_radio_click("radio_click")
	make_harbour_wake("harbour_wake")
	make_cue("flare_pop", 0.36, 480.0, 190.0, 0.72, 0.22)
	make_chime("seismic_ping", 0.95, [220.0, 329.63, 440.0], 0.22)
	make_gate_chime("gate_chime")
	make_shutter("shutter")
	make_cue("flare_whoosh", 0.65, 220.0, 880.0, 0.78, 0.24)
	make_ferry_horn("wayfarer_horn")
	# Layered continuous aviation & coastal beds
	make_radial_engine("engine_bed")
	make_cave_echo_engine("cave_echo_bed")
	make_filtered_bed("water_bed", 1.6, 0.24, 0.12, 0.22)
	make_filtered_bed("wind_bed", 1.8, 0.16, 0.08, 0.19)
	make_filtered_bed("rain_bed", 1.9, 0.42, 0.20, 0.20)
	make_sea_ambience("sea_ambience")
	make_cue("carrier", 1.12, 57.0, 57.0, 0.09, 0.20, true)
	make_cue("kiln_boiler", 1.6, 63.0, 63.0, 0.56, 0.19, true)
	make_cue("kiln_vent", 1.15, 360.0, 92.0, 0.89, 0.22)
	make_cue("kiln_crane", 0.32, 240.0, 81.0, 0.31, 0.27)

func _register(id: String, data: PackedByteArray, samples: int, loop := false) -> void:
	_pcm_2d[id] = {"data": data, "samples": samples, "loop": loop}
	_spawn_2d_player(id, data, samples, loop)

func _spawn_2d_player(id: String, data: PackedByteArray, samples: int, loop: bool) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	cues[id] = player

func _register_3d(parent: Node3D, id: String, data: PackedByteArray, samples: int, pos: Vector3, unit_size: float, max_dist: float, base_db := -4.0) -> AudioStreamPlayer3D:
	var rms := 0.0
	if _pcm_3d.has(id):
		rms = float((_pcm_3d[id] as Dictionary)["rms"])
	else:
		var sum_sq := 0.0
		var step_s := maxi(1, samples / 2048)
		var n_acc := 0
		var idx := 0
		while idx < samples:
			var v := float(data.decode_s16(idx * 2)) / 32767.0
			sum_sq += v * v
			n_acc += 1
			idx += step_s
		rms = sqrt(sum_sq / float(maxi(1, n_acc)))
		_pcm_3d[id] = {
			"data": data, "samples": samples, "rms": rms,
			"pos": pos, "unit_size": unit_size, "max_dist": max_dist, "base_db": base_db,
		}
	return _spawn_3d_player(parent, id, data, samples, rms, pos, unit_size, max_dist, base_db)

func _spawn_3d_player(parent: Node3D, id: String, data: PackedByteArray, samples: int, rms: float, pos: Vector3, unit_size: float, max_dist: float, base_db: float) -> AudioStreamPlayer3D:
	spatial_rms[id] = rms
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SPATIAL_RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples
	var p3 := AudioStreamPlayer3D.new()
	p3.name = "Spatial_" + id
	p3.stream = stream
	p3.position = pos
	p3.unit_size = unit_size
	p3.max_distance = max_dist
	p3.volume_db = base_db
	p3.max_db = 2.0
	p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p3.attenuation_filter_cutoff_hz = 4200.0
	p3.attenuation_filter_db = -18.0
	parent.add_child(p3)
	if base_db > -50.0:
		p3.play()
	spatial_3d[id] = p3
	return p3

## Attaches an AudioListener3D to the active camera and builds all spatialized 3D harbour soundbeds!
func setup_spatial_harbour(world_3d: Node3D, cam: Camera3D) -> void:
	if cam != null and listener_3d == null:
		listener_3d = AudioListener3D.new()
		listener_3d.name = "HarbourAudioListener3D"
		cam.add_child(listener_3d)
		listener_3d.make_current()
	if not spatial_3d.is_empty():
		return
	if not _pcm_3d.is_empty():
		for sid in _pcm_3d:
			var rec3: Dictionary = _pcm_3d[sid]
			_spawn_3d_player(
				world_3d, str(sid), rec3["data"] as PackedByteArray, int(rec3["samples"]),
				float(rec3["rms"]), rec3["pos"] as Vector3, float(rec3["unit_size"]),
				float(rec3["max_dist"]), float(rec3["base_db"])
			)
		for mid in MECH_AUDIO_IDS:
			_mech_audio_state[mid] = {"active": false, "pos": Vector3.ZERO, "db": -60.0, "pitch": 1.0, "rms": float(spatial_rms.get(mid, 0.0))}
		return
	_build_tavern_accordion_3d(world_3d)
	_build_drydock_weld_3d(world_3d)
	_build_drydock_boiler_3d(world_3d)
	_build_salvage_derrick_3d(world_3d)
	_build_pontoon_lap_3d(world_3d)
	_build_zeppelin_hum_3d(world_3d)
	_build_dreadnought_rumble_3d(world_3d)
	_build_cave_reverb_3d(world_3d)
	_build_mechanical_archipelago_3d(world_3d)

func _accordion_reed(phase: float) -> float:
	# Dual-detuned musette reed harmonics for warm Adriatic harbour accordion timbre
	return sin(phase) * 0.52 + sin(phase * 2.0) * 0.27 + sin(phase * 3.0) * 0.14 + sin(phase * 4.0) * 0.07

func _build_tavern_accordion_3d(world_3d: Node3D) -> void:
	# 9.6 s seamless 3/4 Adriatic musette waltz (16 beats @ 100 BPM = 8 bars of 2 beats or 4 waltz phrases)
	# layered with warm tavern chatter murmur & occasional glass clinks!
	var duration := 9.6
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1929
	# Nostalgic Porco-style D-minor / F-major waltz melody (12 dotted-quarter/waltz steps across 9.6s)
	var melody := [293.66, 349.23, 440.00, 392.00, 349.23, 329.63, 293.66, 261.63, 349.23, 440.00, 523.25, 440.00]
	var bass_roots := [146.83, 146.83, 174.61, 130.81, 174.61, 110.00, 146.83, 130.81, 174.61, 174.61, 130.81, 146.83]
	var chord_thirds := [174.61, 174.61, 220.00, 164.81, 220.00, 138.59, 174.61, 164.81, 220.00, 220.00, 164.81, 174.61]
	var murmur_lp := 0.0
	var murmur_bp := 0.0
	var mel_phase_a := 0.0
	var mel_phase_b := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var step_len := duration / float(melody.size())  # 0.80 s per waltz bar
		var bar := mini(int(sec / step_len), melody.size() - 1)
		var bar_t := fposmod(sec, step_len) / step_len
		var f_mel: float = melody[bar] * (1.0 + 0.004 * sin(TAU * 5.2 * sec))
		mel_phase_a += TAU * f_mel / SPATIAL_RATE
		mel_phase_b += TAU * (f_mel * 1.0035) / SPATIAL_RATE
		var bellows := smoothstep(0.0, 0.14, bar_t) * (1.0 - 0.25 * smoothstep(0.76, 1.0, bar_t))
		var lead := (_accordion_reed(mel_phase_a) + _accordion_reed(mel_phase_b)) * 0.5 * bellows * 0.28

		# 3/4 oom-pah-pah accompaniment inside each 0.80 s bar
		var beat := int(bar_t * 3.0)
		var beat_t := fposmod(bar_t * 3.0, 1.0)
		var b_env := smoothstep(0.0, 0.08, beat_t) * exp(-beat_t * 3.4)
		var acc := 0.0
		if beat == 0:
			acc = _accordion_reed(TAU * float(bass_roots[bar]) * sec) * b_env * 0.22
		else:
			acc = (_accordion_reed(TAU * float(chord_thirds[bar]) * 2.0 * sec) * 0.6 + _accordion_reed(TAU * float(bass_roots[bar]) * 3.0 * sec) * 0.4) * b_env * 0.14

		# Warm low-passed aviator tavern chatter & periodic mug clink resonance
		var voice_mod := 0.55 + 0.45 * sin(TAU * 1.7 * sec + sin(TAU * 0.4 * sec) * 2.0)
		murmur_lp = lerpf(murmur_lp, rng.randf_range(-1.0, 1.0), 0.085)
		murmur_bp = lerpf(murmur_bp, murmur_lp, 0.025)
		var chatter := (murmur_lp - murmur_bp) * voice_mod * 0.22
		var clink_t := fposmod(sec + 0.35, 3.2)
		var clink := (sin(TAU * 1480.0 * clink_t) + sin(TAU * 2120.0 * clink_t) * 0.5) * exp(-clink_t * 34.0) * (0.08 if clink_t < 0.18 else 0.0)

		var s := clampf(lead + acc + chatter + clink, -0.95, 0.95)
		data.encode_s16(i * 2, clampi(int(32767.0 * s * 0.62), -32767, 32767))
	_register_3d(world_3d, "tavern_accordion", data, samples, Vector3(-22.0, 4.6, -4.5), 14.0, 175.0, -5.0)

func _build_drydock_weld_3d(world_3d: Node3D) -> void:
	# Crisp electric arc-welding crackle & 100 Hz transformer buzz loop (modulated live by welder arc!)
	var duration := 2.4
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6042
	var hp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var n := rng.randf_range(-1.0, 1.0)
		hp = lerpf(hp, n, 0.48)
		var crackle_gate := 1.0 if (sin(TAU * 13.0 * sec) * 0.5 + sin(TAU * 29.0 * sec) * 0.5 + rng.randf_range(-0.35, 0.55)) >= 0.58 else 0.0
		var sizzle := (n - hp) * crackle_gate * 0.55
		var buzz := (sin(TAU * 100.0 * sec) * 0.5 + sin(TAU * 200.0 * sec) * 0.35 + sin(TAU * 300.0 * sec) * 0.15) * 0.14
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(sizzle + buzz, -0.95, 0.95) * 0.48), -32767, 32767))
	_register_3d(world_3d, "drydock_weld", data, samples, Vector3(-13.3, 2.4, 26.7), 10.0, 120.0, -10.0)

func _build_drydock_boiler_3d(world_3d: Node3D) -> void:
	# Riveted copper steam boiler kettle rumble + rhythmic twin-flue steam valve chuff/hiss (3.0 s loop)
	var duration := 3.0
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8112
	var lp := 0.0
	var hp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var rumble := (sin(TAU * 58.0 * sec) * 0.55 + sin(TAU * 116.0 * sec) * 0.30) * (0.7 + 0.3 * sin(TAU * 1.0 * sec)) * 0.20
		var chuff_t := fposmod(sec, 1.5)
		var hiss_env := smoothstep(0.0, 0.06, chuff_t) * exp(-chuff_t * 2.8)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.54)
		hp = lerpf(hp, lp, 0.20)
		var hiss := (lp - hp) * (0.16 + 0.68 * hiss_env)
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(rumble + hiss, -0.95, 0.95) * 0.44), -32767, 32767))
	_register_3d(world_3d, "drydock_boiler", data, samples, Vector3(-11.7, 2.8, 18.4), 11.0, 130.0, -9.0)

func _build_salvage_derrick_3d(world_3d: Node3D) -> void:
	# Volcanic reef bubbling fumarole hiss + cascading water wash at the harbour salvage derrick (3.2 s loop)
	var duration := 3.2
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3309
	var lp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.22 + 0.14 * sin(TAU * 2.5 * sec))
		var bubble := sin(TAU * (135.0 + 55.0 * sin(TAU * 7.0 * sec)) * sec) * maxf(0.0, sin(TAU * 3.5 * sec)) * 0.16
		var wash := lp * (0.45 + 0.35 * sin(TAU * 0.625 * sec)) * 0.34
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(wash + bubble, -0.95, 0.95) * 0.46), -32767, 32767))
	_register_3d(world_3d, "salvage_derrick", data, samples, Vector3(16.0, 2.4, 44.0), 12.0, 135.0, -9.0)

func _build_pontoon_lap_3d(world_3d: Node3D) -> void:
	# Hollow wooden pontoon & steel oil-drum water slap + hemp rope creak (4.0 s loop)
	var duration := 4.0
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5190
	var lp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var slap_t := fposmod(sec, 2.0)
		var slap_env := smoothstep(0.0, 0.04, slap_t) * exp(-slap_t * 4.2)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.16 + 0.22 * slap_env)
		var drum_res := sin(TAU * 112.0 * slap_t) * exp(-slap_t * 14.0) * 0.22
		var creak_t := maxf(0.0, sec - 2.2)
		var creak := sin(TAU * (185.0 + 24.0 * sin(creak_t * 18.0)) * creak_t) * smoothstep(0.0, 0.15, creak_t) * (1.0 - smoothstep(0.55, 0.85, creak_t)) * 0.08
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(lp * (0.18 + 0.48 * slap_env) + drum_res + creak, -0.95, 0.95) * 0.46), -32767, 32767))
	_register_3d(world_3d, "pontoon_lap", data, samples, Vector3(-16.0, 0.7, 9.0), 14.0, 110.0, -8.0)

func _build_zeppelin_hum_3d(world_3d: Node3D) -> void:
	# Deep 44 Hz + 88 Hz + 132 Hz beating Maybach rigid-dirigible engine & slow wooden-propeller drone (2.0 s loop)
	var duration := 2.0
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7404
	var lp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var beat := 0.72 + 0.28 * sin(TAU * 4.0 * sec)
		var drone := (sin(TAU * 44.0 * sec) * 0.54 + sin(TAU * 88.0 * sec) * 0.30 + sin(TAU * 132.0 * sec) * 0.14 + sin(TAU * 66.0 * sec) * 0.18) * beat
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.12)
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(drone * 0.52 + lp * 0.12, -0.95, 0.95) * 0.68), -32767, 32767))
	_register_3d(world_3d, "zeppelin_hum", data, samples, Vector3(-22.0, 78.0, -4.5), 38.0, 580.0, -3.5)

func sync_spatial_harbour(zeppelin_pos: Vector3, weld_intensity: float, salvage_active: bool, cradle_active: bool, dreadnought_pos := Vector3(-780.0, 266.0, 1205.0)) -> void:
	if spatial_3d.is_empty():
		return
	var zep: AudioStreamPlayer3D = spatial_3d.get("zeppelin_hum")
	if zep != null:
		zep.position = zeppelin_pos
	var drd: AudioStreamPlayer3D = spatial_3d.get("dreadnought_rumble")
	if drd != null:
		drd.position = dreadnought_pos
	var weld: AudioStreamPlayer3D = spatial_3d.get("drydock_weld")
	if weld != null:
		var target_db := lerpf(-28.0, -2.5, clampf(weld_intensity, 0.0, 1.0)) if (weld_intensity > 0.05 or cradle_active) else -36.0
		weld.volume_db = lerpf(weld.volume_db, target_db, 0.25)
	var der: AudioStreamPlayer3D = spatial_3d.get("salvage_derrick")
	if der != null:
		der.volume_db = lerpf(der.volume_db, -3.0 if salvage_active else -9.5, 0.18)

func _build_mechanical_archipelago_3d(world_3d: Node3D) -> void:
	## Sprint MA-6 · 7 distinct procedural spatial AudioStreamPlayer3D beds for working mechanical equipment.
	## All start muted at -60 dB and activate live at the exact world position of the nearest active machine!
	_build_mech_waterwheel_3d(world_3d)
	_build_mech_windmill_3d(world_3d)
	_build_mech_steam_3d(world_3d)
	_build_mech_diesel_3d(world_3d)
	_build_mech_gears_3d(world_3d)
	_build_mech_cable_3d(world_3d)
	_build_mech_skycar_bell_3d(world_3d)
	for mid in MECH_AUDIO_IDS:
		_mech_audio_state[mid] = {"active": false, "pos": Vector3.ZERO, "db": -60.0, "pitch": 1.0, "rms": float(spatial_rms.get(mid, 0.0))}

func _build_mech_waterwheel_3d(world_3d: Node3D) -> void:
	# Rhythmic timber paddle-splash + flume water rush + oak axle creak (2.4 s loop)
	var duration := 2.4
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6101
	var lp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var pad_t := fposmod(sec, 0.40)
		var splash_env := smoothstep(0.0, 0.03, pad_t) * exp(-pad_t * 5.2)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18 + 0.34 * splash_env)
		var trough := lp * (0.26 + 0.56 * splash_env)
		var timber_thud := sin(TAU * 96.0 * pad_t) * exp(-pad_t * 16.0) * 0.24
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(trough + timber_thud, -0.95, 0.95) * 0.62), -32767, 32767))
	_register_3d(world_3d, "mech_waterwheel", data, samples, Vector3.ZERO, 12.0, 125.0, -60.0)

func _build_mech_windmill_3d(world_3d: Node3D) -> void:
	# Sweeping canvas sail whoosh + wooden spar creak (2.8 s loop)
	var duration := 2.8
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6102
	var lp := 0.0
	var hp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var sweep := 0.38 + 0.62 * pow(0.5 + 0.5 * sin(TAU * (sec / 0.70)), 1.8)
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.14 + 0.24 * sweep)
		hp = lerpf(hp, lp, 0.06)
		var sail := (lp - hp) * sweep * 0.78
		var creak_t := fposmod(sec, 1.4)
		var creak := sin(TAU * (175.0 + 18.0 * sin(creak_t * 14.0)) * creak_t) * smoothstep(0.0, 0.08, creak_t) * exp(-creak_t * 4.5) * 0.18
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(sail + creak, -0.95, 0.95) * 0.64), -32767, 32767))
	_register_3d(world_3d, "mech_windmill", data, samples, Vector3.ZERO, 14.0, 145.0, -60.0)

func _build_mech_steam_3d(world_3d: Node3D) -> void:
	# Pressurized copper steam boiler chug-chuff piston + relief hiss (2.0 s loop)
	var duration := 2.0
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6103
	var lp := 0.0
	var hp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var stroke_t := fposmod(sec, 0.50)
		var chuff := smoothstep(0.0, 0.03, stroke_t) * exp(-stroke_t * 6.5)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.56)
		hp = lerpf(hp, lp, 0.18)
		var hiss := (lp - hp) * (0.18 + 0.76 * chuff)
		var boiler := (sin(TAU * 64.0 * sec) * 0.52 + sin(TAU * 128.0 * sec) * 0.28) * 0.26
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(hiss + boiler, -0.95, 0.95) * 0.58), -32767, 32767))
	_register_3d(world_3d, "mech_steam", data, samples, Vector3.ZERO, 13.0, 135.0, -60.0)

func _build_mech_diesel_3d(world_3d: Node3D) -> void:
	# Heavy industrial marine diesel generator pulse + iron crankcase hum (1.6 s loop)
	var duration := 1.6
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6104
	var lp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var cyc := TAU * sec
		var fire := 0.45 + 0.55 * pow(0.5 + 0.5 * sin(cyc * 10.0), 1.5)
		var thrum := (sin(cyc * 52.0) * 0.50 + sin(cyc * 104.0) * 0.34 + sin(cyc * 156.0) * 0.18) * fire
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.24)
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(thrum * 0.68 + lp * 0.16, -0.95, 0.95) * 0.66), -32767, 32767))
	_register_3d(world_3d, "mech_diesel", data, samples, Vector3.ZERO, 14.0, 150.0, -60.0)

func _build_mech_gears_3d(world_3d: Node3D) -> void:
	# Interlocking brass gear-wheel tooth tick + lathe/shaft bearing whirr (1.8 s loop)
	var duration := 1.8
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6105
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var tooth_t := fposmod(sec, 0.15)
		var clack := (sin(TAU * 680.0 * tooth_t) * 0.55 + sin(TAU * 1120.0 * tooth_t) * 0.35 + rng.randf_range(-0.4, 0.4)) * exp(-tooth_t * 36.0) * 0.46
		var whirr := (sin(TAU * 140.0 * sec) * 0.45 + sin(TAU * 280.0 * sec) * 0.30) * 0.24
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(clack + whirr, -0.95, 0.95) * 0.58), -32767, 32767))
	_register_3d(world_3d, "mech_gears", data, samples, Vector3.ZERO, 11.0, 115.0, -60.0)

func _build_mech_cable_3d(world_3d: Node3D) -> void:
	# Tensioned braided haul-cable wire sing + cast-iron sheave pulley click (2.2 s loop)
	var duration := 2.2
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6106
	var lp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var sheave_t := fposmod(sec, 0.275)
		var click := (sin(TAU * 820.0 * sheave_t) * 0.5 + sin(TAU * 1340.0 * sheave_t) * 0.3) * exp(-sheave_t * 32.0) * 0.34
		var wire := (sin(TAU * 232.0 * sec) * 0.42 + sin(TAU * 464.0 * sec) * 0.22) * (0.72 + 0.28 * sin(TAU * 2.5 * sec)) * 0.28
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.28)
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(click + wire + lp * 0.14, -0.95, 0.95) * 0.58), -32767, 32767))
	_register_3d(world_3d, "mech_cable", data, samples, Vector3.ZERO, 14.0, 145.0, -60.0)

func _build_mech_skycar_bell_3d(world_3d: Node3D) -> void:
	# Warm brass Skycar departure bell double-chime + smooth overhead traction carriage glide (3.0 s loop)
	var duration := 3.0
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		var b1 := (sin(TAU * 587.33 * sec) * 0.55 + sin(TAU * 1174.66 * sec) * 0.28 + sin(TAU * 1762.0 * sec) * 0.15) * exp(-sec * 3.8)
		var s2 := maxf(0.0, sec - 0.38)
		var b2 := ((sin(TAU * 739.99 * s2) * 0.55 + sin(TAU * 1479.98 * s2) * 0.28) * exp(-s2 * 3.4)) if sec >= 0.38 else 0.0
		var glide := (sin(TAU * 196.0 * sec) * 0.45 + sin(TAU * 294.0 * sec) * 0.25) * 0.22
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(b1 * 0.45 + b2 * 0.48 + glide, -0.95, 0.95) * 0.62), -32767, 32767))
	_register_3d(world_3d, "mech_skycar_bell", data, samples, Vector3.ZERO, 16.0, 170.0, -60.0)

func sync_mechanical_audio(sources: Dictionary) -> void:
	## Modulates & positions the 7 spatial mechanical AudioStreamPlayer3D beds based on live machinery state.
	for mid in MECH_AUDIO_IDS:
		var p3: AudioStreamPlayer3D = spatial_3d.get(mid) as AudioStreamPlayer3D
		var spec: Dictionary = sources.get(mid, {}) as Dictionary
		var active := bool(spec.get("active", false))
		var pos: Vector3 = spec.get("pos", Vector3.ZERO) as Vector3
		var intensity := clampf(float(spec.get("intensity", 0.75)), 0.0, 1.0)
		var pitch := clampf(float(spec.get("pitch", 1.0)), 0.55, 1.65)
		var target_db := lerpf(-15.0, -3.5, intensity) if active else -60.0
		if p3 != null and is_instance_valid(p3):
			if active:
				p3.position = pos
				p3.volume_db = target_db
				p3.pitch_scale = pitch
				if not p3.playing:
					p3.play()
			else:
				p3.volume_db = -60.0
				if p3.playing:
					p3.stop()
		_mech_audio_state[mid] = {
			"active": active,
			"pos": pos,
			"db": target_db,
			"pitch": pitch,
			"rms": float(spatial_rms.get(mid, 0.0)),
		}

func mechanical_audio_telemetry() -> Dictionary:
	var out: Dictionary = {}
	for mid in MECH_AUDIO_IDS:
		if _mech_audio_state.has(mid):
			out[mid] = (_mech_audio_state[mid] as Dictionary).duplicate()
		else:
			out[mid] = {"active": false, "pos": Vector3.ZERO, "db": -60.0, "pitch": 1.0, "rms": float(spatial_rms.get(mid, 0.0))}
	return out

func _build_dreadnought_rumble_3d(world_3d: Node3D) -> void:
	# Thundering 8-propeller heavy-oil sky-dreadnought bass drone (36 Hz + 72 Hz + prop blade beat)
	var duration := 2.4
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / float(samples)
		var ph := TAU * t
		var blade_beat := 0.65 + 0.35 * sin(ph * 16.0)
		var drone := (sin(ph * 86.0) * 0.50 + sin(ph * 172.0) * 0.28 + sin(ph * 258.0) * 0.14) * blade_beat
		data.encode_s16(i * 2, clampi(int(32767.0 * drone * 0.62), -32767, 32767))
	_register_3d(world_3d, "dreadnought_rumble", data, samples, Vector3(-780.0, 258.0, 1175.0), 42.0, 480.0, -3.0)

func _build_cave_reverb_3d(world_3d: Node3D) -> void:
	# Subterranean flooded stone-cavern ambience: echoing water drips, hollow lagoon resonance & gantry chain clinks!
	var duration := 4.8
	var samples := int(duration * SPATIAL_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2048
	var lp := 0.0
	for i in samples:
		var sec := float(i) / SPATIAL_RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.04)
		var cave_hum := (sin(TAU * 62.5 * sec) * 0.35 + sin(TAU * 93.75 * sec) * 0.22 + lp * 0.45) * 0.22
		var drip_a := fposmod(sec, 1.6)
		var drip_b := fposmod(sec + 0.72, 2.4)
		var drip := sin(TAU * (1180.0 + drip_a * 900.0) * drip_a) * exp(-drip_a * 28.0) * (0.28 if drip_a < 0.18 else 0.0)
		drip += sin(TAU * (920.0 + drip_b * 750.0) * drip_b) * exp(-drip_b * 24.0) * (0.22 if drip_b < 0.18 else 0.0)
		# Slapback stone echo on the drip (110 ms & 230 ms delay!)
		var d_echo := maxf(0.0, drip_a - 0.12)
		var echo := sin(TAU * 1340.0 * d_echo) * exp(-d_echo * 22.0) * (0.12 if (drip_a >= 0.12 and drip_a < 0.32) else 0.0)
		var chain_t := fposmod(sec + 0.3, 4.8)
		var chain := (sin(TAU * 520.0 * chain_t) + sin(TAU * 790.0 * chain_t) * 0.6) * exp(-chain_t * 14.0) * (0.16 if chain_t < 0.35 else 0.0)
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(cave_hum + drip + echo + chain, -0.95, 0.95) * 0.68), -32767, 32767))
	_register_3d(world_3d, "cave_reverb_bed", data, samples, Vector3(-780.0, 6.5, 2375.0), 34.0, 265.0, -3.5)

func make_dreadnought_horn(id: String) -> void:
	# Colossal brass-and-iron sky-dreadnought foghorn blast with canyon echo tail (E1 41.2Hz + B1 61.7Hz + E2 82.4Hz + G#2 103.8Hz)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8812
	var duration := 2.35
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / RATE
		var main_env := smoothstep(0.0, 0.14, sec) * (1.0 - smoothstep(1.15, 1.55, sec))
		var echo_env := smoothstep(1.35, 1.52, sec) * exp(-maxf(0.0, sec - 1.45) * 3.2) * 0.42
		var chord := sin(TAU * 41.20 * sec) * 0.42 + sin(TAU * 82.41 * sec) * 0.34 + sin(TAU * 123.47 * sec) * 0.16 + sin(TAU * 164.81 * sec) * 0.10
		var brass_growl := tanh(chord * 1.65) + rng.randf_range(-1.0, 1.0) * 0.04
		data.encode_s16(i * 2, clampi(int(32767.0 * brass_growl * (main_env + echo_env) * 0.38), -32767, 32767))
	_register(id, data, samples, false)

func make_arch_whoosh(id: String) -> void:
	# Rushing Doppler canyon/archway wind shear whoosh
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var duration := 0.92
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	var hp := 0.0
	for i in samples:
		var t := float(i) / float(samples)
		var n := rng.randf_range(-1.0, 1.0)
		var cutoff := lerpf(0.14, 0.58, sin(t * PI))
		lp = lerpf(lp, n, cutoff)
		hp = lerpf(hp, lp, cutoff * 0.38)
		var env := sin(pow(t, 0.78) * PI)
		var whistle := sin(TAU * lerpf(320.0, 185.0, t) * (t * duration)) * 0.16
		data.encode_s16(i * 2, clampi(int(32767.0 * ((lp - hp) * 0.85 + whistle) * env * 0.36), -32767, 32767))
	_register(id, data, samples, false)

func make_cave_splash(id: String) -> void:
	# Punchy hydrodynamic V-keel hull slap followed by crisp spray & cavern stone slapback echo!
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	var duration := 1.15
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in samples:
		var sec := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.42)
		var hull_thump := sin(TAU * lerpf(135.0, 48.0, minf(1.0, sec * 5.0)) * sec) * exp(-sec * 16.0) * 0.68
		var spray_burst := lp * smoothstep(0.0, 0.02, sec) * exp(-sec * 4.2) * 0.55
		var s_echo := maxf(0.0, sec - 0.16)
		var cavern_tail := lp * exp(-s_echo * 2.8) * (0.26 if sec >= 0.16 else 0.0)
		data.encode_s16(i * 2, clampi(int(32767.0 * clampf(hull_thump + spray_burst + cavern_tail, -0.95, 0.95) * 0.44), -32767, 32767))
	_register(id, data, samples, false)

func make_cave_echo_engine(id: String) -> void:
	# Comb-filtered resonant stone-cavern slapback echo of the heavy-oil radial diesel chug!
	var rng := RandomNumberGenerator.new()
	rng.seed = 4412
	var duration := 1.5
	var samples := int(duration * RATE)
	var raw := PackedFloat32Array()
	raw.resize(samples)
	var filtered := 0.0
	for i in samples:
		var t := float(i) / float(samples)
		var cyc := TAU * t
		var chug := 0.55 + 0.45 * sin(cyc * 18.0)
		var base := sin(cyc * 66.0) * 0.38 + sin(cyc * 132.0) * 0.34 + sin(cyc * 264.0) * 0.18
		filtered = lerpf(filtered, rng.randf_range(-1.0, 1.0), 0.16)
		raw[i] = (base * chug + filtered * 0.12) * 0.26
	var data := PackedByteArray()
	data.resize(samples * 2)
	var d1 := int(0.088 * RATE)
	var d2 := int(0.178 * RATE)
	for i in samples:
		var s := raw[i] * 0.45 + raw[(i - d1 + samples) % samples] * 0.36 + raw[(i - d2 + samples) % samples] * 0.22
		data.encode_s16(i * 2, clampi(int(32767.0 * s), -32767, 32767))
	_register(id, data, samples, true)

func make_winch_clank(id: String) -> void:
	# Gritty iron ratchet pawl clank for active derrick & drydock cradle winching
	var rng := RandomNumberGenerator.new()
	rng.seed = 9182
	var samples := int(0.14 * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / RATE
		var ring := (sin(TAU * 485.0 * sec) * 0.55 + sin(TAU * 910.0 * sec) * 0.35) * exp(-sec * 38.0)
		var impact := rng.randf_range(-1.0, 1.0) * exp(-sec * 65.0) * 0.52
		data.encode_s16(i * 2, clampi(int(32767 * (ring + impact) * 0.34), -32767, 32767))
	_register(id, data, samples, false)

func make_weld_strike(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4419
	var samples := int(0.45 * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var hp := 0.0
	for i in samples:
		var sec := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		hp = lerpf(hp, n, 0.45)
		var env := smoothstep(0.0, 0.015, sec) * exp(-sec * 3.8)
		var arc := ((n - hp) * 0.78 + sin(TAU * 120.0 * sec) * 0.22) * env
		data.encode_s16(i * 2, clampi(int(32767 * arc * 0.36), -32767, 32767))
	_register(id, data, samples, false)

func make_mug_clink(id: String) -> void:
	var samples := int(0.42 * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / RATE
		var g1 := (sin(TAU * 1320.0 * sec) * 0.6 + sin(TAU * 1985.0 * sec) * 0.4) * exp(-sec * 16.0)
		var s2 := maxf(0.0, sec - 0.09)
		var g2 := ((sin(TAU * 1490.0 * s2) * 0.6 + sin(TAU * 2210.0 * s2) * 0.4) * exp(-s2 * 15.0)) if sec >= 0.09 else 0.0
		data.encode_s16(i * 2, clampi(int(32767 * (g1 + g2) * 0.28), -32767, 32767))
	_register(id, data, samples, false)

func make_zeppelin_horn(id: String) -> void:
	# Majestic low rigid-dirigible brass arrival chord (D2 + A2 + F#3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6610
	var duration := 1.65
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / RATE
		var env := smoothstep(0.0, 0.16, sec) * (1.0 - smoothstep(1.22, 1.65, sec))
		var chord := sin(TAU * 73.42 * sec) * 0.52 + sin(TAU * 110.0 * sec) * 0.32 + sin(TAU * 185.0 * sec) * 0.18
		var breath := rng.randf_range(-1.0, 1.0) * 0.05
		data.encode_s16(i * 2, clampi(int(32767 * (chord + breath) * env * 0.32), -32767, 32767))
	_register(id, data, samples, false)

func make_cue(id: String, duration: float, start: float, finish: float, noise: float, gain: float, loop := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var data := PackedByteArray()
	var samples := int(duration * RATE)
	data.resize(samples * 2)
	var phase := 0.0
	var filtered := 0.0
	for i in samples:
		var t := float(i) / samples
		phase += TAU * lerpf(start, finish, t) / RATE
		filtered = lerpf(filtered, rng.randf_range(-1.0, 1.0), 0.37)
		var envelope := (0.72 + 0.28 * sin(TAU * 4.0 * t)) if loop else smoothstep(0.0, 0.05, t) * pow(1.0 - t, 1.4)
		var tone := sin(phase) * 0.68 + sin(phase * 2.02) * 0.32
		data.encode_s16(i * 2, clampi(int(32767 * lerpf(tone, filtered, noise) * envelope * gain), -32767, 32767))
	_register(id, data, samples, loop)

func make_radial_engine(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411
	var duration := 1.5
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var filtered := 0.0
	for i in samples:
		var t := float(i) / samples
		var cyc := TAU * t
		var chug := 0.64 + 0.36 * sin(cyc * 18.0)
		var base := sin(cyc * 66.0) * 0.45 + sin(cyc * 132.0) * 0.28 + sin(cyc * 198.0) * 0.14 + sin(cyc * 33.0) * 0.22
		filtered = lerpf(filtered, rng.randf_range(-1.0, 1.0), 0.22)
		var sample := (base * chug + filtered * 0.18) * 0.24
		data.encode_s16(i * 2, clampi(int(32767 * sample), -32767, 32767))
	_register(id, data, samples, true)

func make_filtered_bed(id: String, duration: float, cutoff: float, low_cut: float, gain: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	var hp := 0.0
	var raw := PackedFloat32Array()
	raw.resize(samples)
	for i in samples:
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), cutoff)
		hp = lerpf(hp, lp, low_cut)
		raw[i] = (lp - hp * 0.72)
	var fade := mini(1200, samples / 8)
	for i in samples:
		var s := raw[i]
		if i < fade:
			var w := float(i) / fade
			s = lerpf(raw[samples - fade + i], s, w)
		data.encode_s16(i * 2, clampi(int(32767 * s * gain * 1.45), -32767, 32767))
	_register(id, data, samples, true)

func make_sea_ambience(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9021
	var samples := int(4.0 * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in samples:
		var t := float(i) / samples
		var swell := 0.45 + 0.55 * pow(0.5 + 0.5 * sin(TAU * t * 1.0), 1.6)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.11 + 0.10 * swell)
		var sample := lp * swell * 0.16
		data.encode_s16(i * 2, clampi(int(32767 * sample), -32767, 32767))
	_register(id, data, samples, true)

func make_starter(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 773
	var samples := int(0.85 * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	var lp := 0.0
	for i in samples:
		var t := float(i) / samples
		var freq := lerpf(34.0, 88.0, smoothstep(0.22, 0.85, t))
		phase += TAU * freq / RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.28)
		var cough := 0.35 + 0.65 * maxf(0.0, sin(TAU * t * 4.5)) if t < 0.42 else 1.0
		var env := smoothstep(0.0, 0.04, t) * pow(1.0 - t, 0.85) * cough
		var tone := sin(phase) * 0.6 + sin(phase * 2.0) * 0.28 + lp * 0.35
		data.encode_s16(i * 2, clampi(int(32767 * tone * env * 0.19), -32767, 32767))
	_register(id, data, samples, false)

func make_splash(id: String, duration: float, heaviness: float, gain: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	var spray := 0.0
	for i in samples:
		var t := float(i) / samples
		phase += TAU * lerpf(92.0 * (1.2 - 0.4 * heaviness), 36.0, t) / RATE
		spray = lerpf(spray, rng.randf_range(-1.0, 1.0), lerpf(0.55, 0.18, t))
		var thump := sin(phase) * exp(-t * 9.5) * heaviness * 0.65
		var wash := spray * smoothstep(0.0, 0.03, t) * pow(1.0 - t, 1.55) * 0.85
		data.encode_s16(i * 2, clampi(int(32767 * (thump + wash) * gain), -32767, 32767))
	_register(id, data, samples, false)

func make_steam_cue(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 552
	var samples := int(0.88 * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	var lp := 0.0
	var hp := 0.0
	for i in samples:
		var t := float(i) / samples
		phase += TAU * lerpf(560.0, 260.0, t) / RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.62)
		hp = lerpf(hp, lp, 0.18)
		var hiss := (lp - hp) * 1.4
		var env := smoothstep(0.0, 0.03, t) * pow(1.0 - t, 1.2)
		var val := (hiss * 0.85 + sin(phase) * 0.15) * env * 0.21
		data.encode_s16(i * 2, clampi(int(32767 * val), -32767, 32767))
	_register(id, data, samples, false)

func make_chime(id: String, duration: float, freqs: Array, gain: float) -> void:
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / samples
		var sec := t * duration
		var sum := 0.0
		for idx in freqs.size():
			var f: float = freqs[idx]
			var decay := exp(-sec * (2.6 + idx * 1.1))
			sum += sin(TAU * f * sec) * decay / float(freqs.size())
		var env := smoothstep(0.0, 0.015, t) * (1.0 - smoothstep(0.82, 1.0, t))
		data.encode_s16(i * 2, clampi(int(32767 * sum * env * gain), -32767, 32767))
	_register(id, data, samples, false)

func make_wrench(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3141
	var samples := int(0.38 * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / samples
		var sec := t * 0.38
		var hit1 := exp(-sec * 24.0) * sin(TAU * 620.0 * sec)
		var sec2 := maxf(0.0, sec - 0.14)
		var hit2 := (exp(-sec2 * 22.0) * sin(TAU * 840.0 * sec2)) if sec >= 0.14 else 0.0
		var clack := rng.randf_range(-1.0, 1.0) * (exp(-sec * 42.0) + (exp(-sec2 * 40.0) if sec >= 0.14 else 0.0)) * 0.35
		data.encode_s16(i * 2, clampi(int(32767 * (hit1 * 0.55 + hit2 * 0.65 + clack) * 0.26), -32767, 32767))
	_register(id, data, samples, false)

func make_ferry_horn(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4077
	var duration := 1.40
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / RATE
		var b1 := smoothstep(0.0, 0.08, sec) * (1.0 - smoothstep(0.44, 0.58, sec))
		var b2 := smoothstep(0.68, 0.76, sec) * (1.0 - smoothstep(1.18, 1.38, sec))
		var env := b1 + b2
		var tone := sin(TAU * 146.83 * sec) * 0.55 + sin(TAU * 185.0 * sec) * 0.34 + sin(TAU * 293.66 * sec) * 0.14
		var breath := rng.randf_range(-1.0, 1.0) * 0.07
		data.encode_s16(i * 2, clampi(int(32767 * (tone + breath) * env * 0.28), -32767, 32767))
	_register(id, data, samples, false)

func make_radio_click(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7701
	var duration := 0.16
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / RATE
		var click := rng.randf_range(-1.0, 1.0) * exp(-sec * 82.0) * 0.18
		var chime := sin(TAU * 740.0 * sec) * exp(-maxf(0.0, sec - 0.02) * 28.0) * (0.24 if sec >= 0.02 else 0.0)
		data.encode_s16(i * 2, clampi(int(32767 * (click + chime) * 0.45), -32767, 32767))
	_register(id, data, samples, false)

func make_harbour_wake(id: String) -> void:
	var duration := 1.05
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / RATE
		var pulse := fposmod(sec, 0.11)
		var winch := sin(TAU * 410.0 * pulse) * exp(-pulse * 44.0) * (0.34 if sec < 0.58 else 0.0)
		var swell := smoothstep(0.28, 0.45, sec) * exp(-maxf(0.0, sec - 0.44) * 3.4)
		var chord := (sin(TAU * 392.0 * sec) * 0.44 + sin(TAU * 493.88 * sec) * 0.34 + sin(TAU * 587.33 * sec) * 0.26) * swell
		data.encode_s16(i * 2, clampi(int(32767 * (winch + chord) * 0.34), -32767, 32767))
	_register(id, data, samples, false)

func make_gate_chime(id: String) -> void:
	var duration := 0.42
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var sec := float(i) / RATE
		var n1 := sin(TAU * 659.25 * sec) * exp(-sec * 11.0)
		var n2 := (sin(TAU * 987.77 * sec) * exp(-maxf(0.0, sec - 0.08) * 9.5)) if sec >= 0.08 else 0.0
		data.encode_s16(i * 2, clampi(int(32767 * (n1 * 0.45 + n2 * 0.55) * 0.38), -32767, 32767))
	_register(id, data, samples, false)

func make_shutter(id: String) -> void:
	var duration := 0.22
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4077
	for i in samples:
		var sec := float(i) / RATE
		var snap := rng.randf_range(-1.0, 1.0) * exp(-sec * 75.0) * 0.65
		var click2 := (sin(TAU * 1350.0 * sec) * exp(-maxf(0.0, sec - 0.06) * 55.0) * 0.45) if sec >= 0.06 else 0.0
		data.encode_s16(i * 2, clampi(int(32767 * (snap + click2) * 0.42), -32767, 32767))
	_register(id, data, samples, false)

func carrier_sound(audible: bool, rpm: float, distance: float) -> void:
	var player: AudioStreamPlayer = cues["carrier"]
	if audible:
		player.volume_db = lerpf(-23.0, -7.0, 1.0 - smoothstep(33.0, 200.0, distance))
		player.pitch_scale = lerpf(0.78, 1.34, rpm)
		if not player.playing:
			player.play()
	elif player.playing:
		player.stop()

func sound(id: String, pitch := 1.0) -> void:
	if not cues.has(id):
		return
	var player: AudioStreamPlayer = cues[id]
	player.pitch_scale = pitch
	player.play()

func boat_sound(throttle: float, speed: float, wet: bool, stepping: bool, boost: bool, compact := false, bank_load := 0.0, dt := 0.016, heavy := false, racer := false, hull_wear := 1.0, dive_ratio := 0.0, inside_cave := false) -> void:
	var pitch_mul := 1.36 if racer else (0.76 if heavy else (1.18 if compact else 1.0))
	var sputter := 0.0
	if hull_wear < 0.65 and throttle > 0.08:
		sputter = (0.65 - hull_wear) * 0.22 * sin(Time.get_ticks_msec() * 0.031)
	# Reactive dive RPM shift: throttling back in a steep canyon dive drops cylinder torque pitch while airspeed unloads the prop!
	var dive_pitch_shift := -0.14 * dive_ratio * (1.0 - throttle * 0.65) + 0.10 * dive_ratio * throttle
	var eng_pitch := maxf(0.40, (0.62 + 0.84 * throttle + clampf(speed / 120.0, 0.0, 0.25) + dive_pitch_shift) * pitch_mul + sputter)
	bed_level("engine_bed", -30.5 + 13.5 * throttle + (2.5 if boost else 0.0) + 1.8 * dive_ratio,
		eng_pitch, wet or speed > 0.0 or throttle > 0.0)
	# Stone-cavern echoing diesel chug bed activates automatically inside Blackwater Subterranean Cave Airbase!
	bed_level("cave_echo_bed", -19.5 + 9.0 * throttle, eng_pitch * 0.98, inside_cave and (wet or speed > 0.0 or throttle > 0.0))
	var rush := smoothstep(0.0, 31.0, speed)
	bed_level("water_bed", -41.0 + 19.0 * rush + (4.5 if stepping else 0.0) + (2.5 if inside_cave else 0.0),
		0.76 + 0.68 * rush + (0.16 if stepping else 0.0), wet and speed > 1.2)
	var air_rush := smoothstep(14.0, 56.0, speed)
	bed_level("wind_bed", -44.0 + 18.0 * air_rush + 3.5 * clampf(bank_load, 0.0, 1.0) + 5.0 * dive_ratio,
		0.75 + 0.55 * air_rush + 0.14 * bank_load + 0.22 * dive_ratio, not wet and speed > 12.0)
	var calm_sea := 1.0 - smoothstep(12.0, 32.0, speed)
	bed_level("sea_ambience", -28.0 + 4.0 * calm_sea, 0.96, (not inside_cave) and (wet or speed < 22.0))
	if wet and speed < 14.0:
		buoy_timer -= dt
		if buoy_timer <= 0.0:
			buoy_timer = 15.5
			var bell: AudioStreamPlayer = cues["buoy_bell"]
			bell.volume_db = -18.0
			bell.pitch_scale = 0.96 + 0.08 * sin(Time.get_ticks_msec() * 0.001)
			bell.play()

func bed_level(id: String, gain: float, pitch: float, enabled: bool) -> void:
	var bed: AudioStreamPlayer = cues[id]
	var target := gain if enabled else -75.0
	if enabled and not bed.playing:
		bed.volume_db = -60.0
		bed.play()
	bed.volume_db = lerpf(bed.volume_db, target, 0.14)
	bed.pitch_scale = lerpf(bed.pitch_scale, pitch, 0.11)
	if not enabled and bed.volume_db < -69.0:
		bed.stop()

func squall_sound(intensity: float) -> void:
	bed_level("rain_bed", lerpf(-34.0, -14.0, clampf(intensity, 0.0, 1.0)), 0.96 + 0.10 * intensity, intensity > 0.12)

## Pauses/resumes continuous engine, sea, wind, carrier, and 3D spatial loops while Esc / Modal pause is open,
## keeping one-shot UI click/chime cues responsive without frozen engine drone!
func set_paused_audio(paused: bool) -> void:
	if _audio_paused == paused:
		return
	_audio_paused = paused
	for bid in LOOP_BED_IDS:
		if cues.has(bid):
			var p := cues[bid] as AudioStreamPlayer
			if p != null:
				p.stream_paused = paused
	for sid in spatial_3d:
		var p3 := spatial_3d[sid] as AudioStreamPlayer3D
		if p3 != null and is_instance_valid(p3):
			p3.stream_paused = paused

func is_audio_paused() -> bool:
	return _audio_paused
