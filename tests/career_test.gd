extends SceneTree

const C = preload("res://game/career.gd")
const F = preload("res://game/flight.gd")
var failures := 0
var total := 0

func check(value: bool, label: String) -> void:
	total += 1
	if not value:
		failures += 1
		push_error(label)

func cold(c, f, path: String) -> Array:
	check(c.save_file(f.snapshot(), path) == OK, "Write logbook")
	var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(payload is Dictionary, "Read saved data")
	var restored = C.new()
	var restored_f = F.new()
	if payload is Dictionary:
		check(restored.restore(payload), "Restore career")
		check(restored_f.restore(payload["flight"]), "Restore flight")
		restored_f.cargo_kg = restored.cargo_mass()
	return [restored, restored_f]

func _initialize() -> void:
	var c = C.new()
	var f = F.new()
	var path := "user://career-test-%d.json" % OS.get_process_id()
	check(not c.can_act(C.CROWN, 0, true), "Can't load at Crown")
	check(not c.act(f.pos, f.speed, f.wet).is_empty() and c.cargo_mass() == 480.0, "Load one freight lot")
	f.cargo_kg = c.cargo_mass()
	var reached := false
	var airborne_seconds := 0.0
	for i in 3300:
		var nose := 1.0 if f.wet else clampf((32.0 - f.pos.y - f.vs * 2.0) * 0.06 + 0.26, -0.9, 1.0)
		f.tick(1.0/60, 1.0 if f.wet or f.speed < 48 else -0.12, nose, 0, false)
		c.tick(1.0/60)
		if not f.wet:
			airborne_seconds += 1.0/60
		if c.can_act(f.pos, f.speed, f.wet):
			reached = true
			break
	print("Loaded Crown approach: %.1fm from relay, %.1fm altitude, %.2fs airborne." % [c.horizontal_distance(f.pos, C.CROWN), f.pos.y, airborne_seconds])
	check(reached and f.has_flown and f.steam >= 0.999, "Crown approach reachable under own power")
	var restored: Array = cold(c, f, path)
	c = restored[0]
	f = restored[1]
	check(c.act(f.pos, f.speed, f.wet) != "" and c.scrip == 90 and c.cargo_mass() == 190, "One Crown delivery hands back regulator")
	restored = cold(c, f, path)
	c = restored[0]
	check(c.act(f.pos, f.speed, f.wet) == "" and c.scrip == 90, "No duplicate delivery after cold reload")
	check(c.act(C.GROTTO, 18.0, true) == "" and not c.lift_working, "Grotto requires slow water approach")
	check(c.act(C.GROTTO, 6.0, true) != "" and c.lift_working, "Regulator restores lift")
	check(c.act(C.GROTTO, 0.0, true) != "" and c.can_wait(C.GROTTO, 0.0, true), "Accept Lanterns and wait safely")
	c.tick(c.window_seconds() + C.CLOSE - C.OPEN + 0.1)
	check(not c.window_open() and c.missed_windows == 1 and c.act(C.BLINK, 6.0, true) == "", "Missed window blocks salvage")
	restored = cold(c, f, path)
	c = restored[0]
	check(not c.window_open() and c.missed_windows == 1, "Missed window survives reload")
	c.tick(c.window_seconds() + 0.1)
	check(c.window_open() and c.act(C.BLINK, 6.0, true) != "" and c.lanterns.custody == C.Lanterns.Custody.TOWED, "Next breach yields one archive pod")
	restored = cold(c, f, path)
	c = restored[0]
	check(c.lanterns.custody == C.Lanterns.Custody.TOWED and c.cargo_mass() == 0, "Cold reload keeps one attached pod")
	c.act(C.BLINK, 0, true)
	c.lanterns.tick_tow(1.0, C.BLINK)
	check(c.stow_pod(C.BLINK, 0, true) and c.cargo_mass() == 310, "Reeled pod can be stowed once")
	check(c.act(C.GROTTO, 5.0, true) != "" and c.cargo_mass() == 0 and c.scrip == 225, "Bring pod home exactly once")
	check(c.act(C.GROTTO, 5.0, true) != "" and c.dispatch_sent and not c.dispatch_paid, "Dispatch consumes a single order")
	c.tick(16)
	restored = cold(c, f, path)
	c = restored[0]
	check(is_equal_approx(c.dispatch_remaining, 16) and c.scrip == 225, "In-transit courier restored without paying")
	c.tick(16)
	c.tick(300)
	check(c.dispatch_paid and c.scrip == 270 and c.act(C.GROTTO, 1, true) == "", "Exactly one dispatch settlement")
	check(not c.restore({"version": 99}), "Reject unsupported save")
	DirAccess.remove_absolute(path)
	print("%d career checks; %d failures." % [total, failures])
	quit(1 if failures else 0)
