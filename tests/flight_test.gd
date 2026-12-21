extends SceneTree

const F = preload("res://game/flight.gd")
var failed := 0

func check(ok: bool, details: String) -> void:
	if not ok:
		failed += 1
		push_error(details)

func climb(cargo: float) -> Dictionary:
	var f = F.new()
	f.cargo_kg = cargo
	var step := false
	var t := 0.0
	while t < 50.0 and not f.has_flown:
		f.tick(1.0/60, 1.0, 1.0, 0.0, false)
		step = step or f.on_step
		t += 1.0 / 60
	return {"sim":f, "time":t, "stepped":step}

func _initialize() -> void:
	var f = F.new()
	for i in 240:
		f.tick(1.0/60, 0,0,0,false)
	check(f.wet and f.pos.y > 0.5 and f.pos.y <= F.WATERLINE and absf(f.vs) < 0.01, "Resting float failed")
	var light := climb(0)
	var heavy := climb(600)
	check(light.stepped and light.sim.has_flown, "Empty craft did not step and lift without steam")
	check(heavy.stepped and heavy.sim.has_flown and heavy.time > light.time + 0.5, "Cargo did not delay takeoff")
	f = light.sim
	var height: float = f.pos.y
	for i in 1080:
		f.tick(1.0/60, -1,-0.45,0.3,false)
	check(f.wet and f.landed and f.touchdown_speed > 0 and f.pos.y < height, "Throttle-down return did not splash down")
	var regular = F.new()
	var boosted = F.new()
	for i in 300:
		regular.tick(1.0/60,1,0.9,0,false)
		boosted.tick(1.0/60,1,0.9,0,true)
	check(boosted.speed > regular.speed and boosted.steam < 0.65, "Steam did not trade charge for speed")
	for i in 360:
		boosted.tick(1.0/60,0,0,0,false)
	check(boosted.steam > 0.4, "Steam did not recover")
	print("Empty climb %.2fs; loaded climb %.2fs; touchdown %.1fm/s; failures %d." % [light.time, heavy.time, f.touchdown_speed, failed])
	quit(1 if failed else 0)
