extends Node
## Original synthesized coastal & aviation soundscape, generated once on launch.
const RATE := 22050
var cues := {}
var buoy_timer := 6.5

func _ready() -> void:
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
	make_filtered_bed("water_bed", 1.6, 0.24, 0.12, 0.22)
	make_filtered_bed("wind_bed", 1.8, 0.16, 0.08, 0.19)
	make_filtered_bed("rain_bed", 1.9, 0.42, 0.20, 0.20)
	make_sea_ambience("sea_ambience")
	make_cue("carrier", 1.12, 57.0, 57.0, 0.09, 0.20, true)
	make_cue("kiln_boiler", 1.6, 63.0, 63.0, 0.56, 0.19, true)
	make_cue("kiln_vent", 1.15, 360.0, 92.0, 0.89, 0.22)
	make_cue("kiln_crane", 0.32, 240.0, 81.0, 0.31, 0.27)

func _register(id: String, data: PackedByteArray, samples: int, loop := false) -> void:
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
	# Warm multi-harmonic twin-radial diesel chug (1.5 s seamless loop)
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
		# Integer cycle counts ensure click-free seamless looping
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
	# Crossfade tail into head for clickless looping
	var fade := mini(1200, samples / 8)
	for i in samples:
		var s := raw[i]
		if i < fade:
			var w := float(i) / fade
			s = lerpf(raw[samples - fade + i], s, w)
		data.encode_s16(i * 2, clampi(int(32767 * s * gain * 1.45), -32767, 32767))
	_register(id, data, samples, true)

func make_sea_ambience(id: String) -> void:
	# Slow rhythmic lagoon lapping & harbour hush (4.0 s seamless loop)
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
	# Lazy radial prop cough-cough-catch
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
	# Crisp double metallic ratchet clink-clack for workshop installs & hull repairs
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
	# Warm twin-tone harbour steam ferry whistle (two welcoming blasts)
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
	# Hoist winch chain taking up followed by a warm harbour bell swell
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
	# Bright dual-note brass regatta bell chime on gate pass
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
	# Crisp vintage brass camera shutter click + advance pawl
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

func boat_sound(throttle: float, speed: float, wet: bool, stepping: bool, boost: bool, compact := false, bank_load := 0.0, dt := 0.016, heavy := false, racer := false) -> void:
	var pitch_mul := 1.36 if racer else (0.76 if heavy else (1.18 if compact else 1.0))
	bed_level("engine_bed", -31.0 + 13.5 * throttle + (2.5 if boost else 0.0),
		(0.62 + 0.84 * throttle + clampf(speed / 120.0, 0.0, 0.25)) * pitch_mul,
		wet or speed > 0.0 or throttle > 0.0)
	var rush := smoothstep(0.0, 31.0, speed)
	bed_level("water_bed", -41.0 + 19.0 * rush + (4.5 if stepping else 0.0),
		0.76 + 0.68 * rush + (0.16 if stepping else 0.0), wet and speed > 1.2)
	var air_rush := smoothstep(14.0, 56.0, speed)
	bed_level("wind_bed", -44.0 + 18.0 * air_rush + 3.5 * clampf(bank_load, 0.0, 1.0),
		0.75 + 0.55 * air_rush + 0.14 * bank_load, not wet and speed > 12.0)
	var calm_sea := 1.0 - smoothstep(12.0, 32.0, speed)
	bed_level("sea_ambience", -28.0 + 4.0 * calm_sea, 0.96, wet or speed < 22.0)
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
