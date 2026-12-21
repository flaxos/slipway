extends SceneTree

const C = preload("res://game/career.gd")
const T = preload("res://game/charter.gd")
const F = preload("res://game/flight.gd")
var cases := 0
var failures := 0

func check(value: bool, details: String) -> void:
	cases += 1
	if not value:
		failures += 1
		push_error(details)

func _initialize() -> void:
	var career = C.new()
	career.leg = C.Leg.COMPLETE
	career.lift_working = true
	career.lanterns.custody = C.Lanterns.Custody.DELIVERED
	var job = career.charter
	check(not job.load(T.PUMPS, T.HARBOR, 0, true, 10), "Can't accept remotely")
	check(job.load(T.MAIL, T.INIT, 5, true, 10) and career.cargo_mass() == 260.0, "Mail load")
	check(not job.load(T.PUMPS, T.INIT, 0, true, 10), "No second simultaneous job")
	check(not job.may_deliver(T.HARBOR + Vector3.UP * 14.0, 20, false), "Mail needs a water arrival")
	check(job.wind(T.HARBOR, 30).length() < job.wind(T.CRANE, 30).length(), "Inlet has a lee")
	check(job.deliver(T.HARBOR, 3, true, 50) == 65, "Pay full mail fare")
	check(job.deliver(T.HARBOR, 3, true, 51) == 0 and not job.may_load(T.INIT, 0, true, 55), "No duplicate; refill delay")
	check(job.load(T.PUMPS, T.INIT, 0, true, 75) and career.cargo_mass() == 610.0, "A new heavy load becomes available")
	var f = F.new()
	f.pos = T.INIT
	f.cargo_kg = career.cargo_mass()
	f.yaw = atan2(T.CRANE.x - f.pos.x, -(T.CRANE.z - f.pos.z))
	var now := 75.0
	for i in 2100:
		var control := 1.0 if f.wet else clampf((28.0 - f.pos.y - f.vs * 2.0) * 0.058 + 0.26, -1, 1)
		var change := wrapf(atan2(T.CRANE.x - f.pos.x, -(T.CRANE.z - f.pos.z)) - f.yaw, -PI, PI)
		var steer := clampf(change * 1.3, -0.6, 0.6)
		f.tick(1.0/60, 1.0 if f.speed < 49 or f.wet else -0.25, control, steer, f.wet and f.speed > 29.0, job.wind(f.pos, now))
		now += 1.0 / 60
		if job.may_deliver(f.pos, f.speed, f.wet):
			break
	print("Pump approach: %.1fs, %.1fm above sea, %.1fm from crane." % [now - 75.0, f.pos.y, job.range_to(f.pos,T.CRANE)])
	check(job.may_deliver(f.pos, f.speed, f.wet) and now <= job.due, "Heavy climb through wind lands the full fare")
	var clone = C.new()
	var file := "user://charter-test-%d.json" % OS.get_process_id()
	check(career.save_file(f.snapshot(), file) == OK, "Write route mid-voyage")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	check(saved is Dictionary and clone.restore(saved), "Cold reload accepts the charter")
	check(clone.charter.accepted == T.PUMPS and clone.charter.done == 1 and clone.charter.total_paid == 65 and clone.cargo_mass() == 610.0, "Contract, cargo and proceeds survive")
	check(clone.charter.deliver(f.pos, f.speed, f.wet, now) == 130, "Heavy job pays exactly once")
	check(clone.charter.deliver(f.pos, f.speed, f.wet, now) == 0 and clone.charter.total_paid == 195, "Retry is safe")
	check(clone.charter.load(T.PUMPS, T.INIT, 0, true, 250) and clone.charter.deliver(T.CRANE, 40, false, 400) == 52, "Late heavy run still pays reduced fare")
	var legacy: Dictionary = career.record()
	legacy.erase("charter")
	legacy.erase(C.Lanterns.ID)
	legacy["version"] = 1
	var old = C.new()
	check(old.restore(legacy) and old.charter.accepted == T.NONE and old.lift_working, "Original chapter save remains usable")
	DirAccess.remove_absolute(file)
	print("%d charter checks; %d failures." % [cases, failures])
	quit(1 if failures else 0)
