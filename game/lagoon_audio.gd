extends Node
## Short original synthesized cues, generated once on launch.
const RATE := 22050
var cues := {}

func _ready() -> void:
	make_cue("prop", 0.65, 45.0, 102.0, 0.33, 0.13)
	make_cue("splash", 0.5, 80.0, 42.0, 0.83, 0.24)
	make_cue("steam", 0.7, 490.0, 210.0, 0.86, 0.16)
	make_cue("hook", 0.19, 630.0, 250.0, 0.19, 0.25)
	make_cue("winch", 0.11, 245.0, 155.0, 0.41, 0.22)
	make_cue("strain", 0.32, 104.0, 49.0, 0.36, 0.25)
	make_cue("trapeze", 0.47, 282.0, 130.0, 0.27, 0.29)
	make_cue("mooring", 0.83, 96.0, 59.0, 0.38, 0.26)
	make_cue("escort_call", 0.93, 104.0, 158.0, 0.16, 0.26)
	make_cue("steam_whistle", 1.37, 474.0, 408.0, 0.11, 0.29)
	make_cue("carrier", 1.12, 57.0, 57.0, 0.09, 0.20, true)
	make_cue("engine_bed", 1.0, 52.0, 52.0, 0.13, 0.23, true)
	make_cue("water_bed", 1.0, 86.0, 86.0, 0.96, 0.22, true)
	make_cue("lamp", 0.95, 330.0, 495.0, 0.02, 0.26)
	make_cue("kiln_boiler", 1.6, 63.0, 63.0, 0.56, 0.19, true)
	make_cue("kiln_vent", 1.15, 360.0, 92.0, 0.89, 0.22)
	make_cue("kiln_crane", 0.32, 240.0, 81.0, 0.31, 0.27)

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
		data.encode_s16(i * 2, int(32767 * lerpf(tone, filtered, noise) * envelope * gain))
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
	var player: AudioStreamPlayer = cues[id]
	player.pitch_scale = pitch
	player.play()


func boat_sound(throttle: float, speed: float, wet: bool, stepping: bool, boost: bool) -> void:
	bed_level("engine_bed", -30.0 + 13.0 * throttle + (2.0 if boost else 0.0),
		0.63 + 0.81 * throttle, wet or speed > 0.0 or throttle > 0.0)
	var rush := smoothstep(0.0, 31.0, speed)
	bed_level("water_bed", -42.0 + 20.0 * rush + (4.0 if stepping else 0.0),
		0.78 + 0.62 * rush, wet)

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
