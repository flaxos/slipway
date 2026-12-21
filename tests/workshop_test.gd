extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Workshop = preload("res://game/workshop.gd")
const Region = Career.Region
const Service = Career.Service
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://workshop-test-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func press_once(code: int) -> void:
	tick(0.0, 0.0, 0.0, {code: true})
	tick(0.0, 0.0, 0.0, {})

func find_material_by_name(root: Node, mat_name: String) -> StandardMaterial3D:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m != null and (m.resource_name == mat_name or mi.name.contains(mat_name)):
				return m
	return null

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func test_save_compatibility_and_validation() -> void:
	# Legacy v1 logbook without workshop key
	var c1 := Career.new()
	var legacy_v1 := {
		"version": 1,
		"leg": Career.Leg.GROTTO_RUN,
		"scrip": 90,
		"clock": 140.0,
		"missed": 0,
		"last_missed": -1,
		"routes_flown": 1,
		"dispatch_remaining": 0.0,
		"lift": false,
		"dispatch_sent": false,
		"dispatch_paid": false,
	}
	check(c1.restore(legacy_v1), "Legacy v1 logbook restores without workshop block")
	check(c1.balance() == 90 and is_equal_approx(c1.workshop.hull, 1.0) and c1.workshop.active_livery == Workshop.LIVERY_DEFAULT,
		"Legacy v1 defaults workshop cleanly")

	# Pre-P3 v2 logbook without workshop key
	var seed_v2 := Career.new()
	seed_v2.leg = Career.Leg.COMPLETE
	seed_v2.lift_working = true
	seed_v2.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	seed_v2.scrip = 225
	seed_v2.charter.total_paid = 65
	seed_v2.clock = 180.0
	var legacy_v2: Dictionary = seed_v2.record()
	legacy_v2.erase("workshop")
	var c2 := Career.new()
	check(c2.restore(legacy_v2), "Pre-P3 v2 logbook restores without workshop block")
	check(c2.balance() == 290 and c2.workshop.spent == 0, "Pre-P3 v2 balance pools story + charter scrip")

	# Corrupted workshop payloads must be rejected
	var bad_spent := legacy_v2.duplicate(true)
	bad_spent["workshop"] = {"hull": 1.0, "owned_relics": [], "equipped_relics": [], "owned_liveries": ["vermilion"], "active_livery": "vermilion", "care_pot": 0, "smooth_streak": 0, "bonus_claimed": 0, "spent": 999}
	check(not Career.new().restore(bad_spent), "Rejects workshop save where spent exceeds total income")

	var bad_hull := legacy_v2.duplicate(true)
	bad_hull["workshop"] = {"hull": 0.05, "owned_relics": [], "equipped_relics": [], "owned_liveries": ["vermilion"], "active_livery": "vermilion"}
	check(not Career.new().restore(bad_hull), "Rejects workshop save with out-of-range hull")

	var bad_equip := legacy_v2.duplicate(true)
	bad_equip["workshop"] = {"hull": 1.0, "owned_relics": [], "equipped_relics": [Workshop.PIEZO], "owned_liveries": ["vermilion"], "active_livery": "vermilion"}
	check(not Career.new().restore(bad_equip), "Rejects workshop save with unowned equipped relic")

	var bad_livery := legacy_v2.duplicate(true)
	bad_livery["workshop"] = {"hull": 1.0, "owned_relics": [], "equipped_relics": [], "owned_liveries": ["vermilion"], "active_livery": "crimson"}
	check(not Career.new().restore(bad_livery), "Rejects workshop save with unowned active livery")

	# Free emergency repair prevents broke soft-lock
	var broke := Workshop.new()
	broke.hull = 0.48
	var patch: Dictionary = broke.repair(0)
	check(bool(patch.get("ok", false)) and is_equal_approx(broke.hull, 0.85) and broke.spent == 0,
		"Broke pilot gets free emergency harbour patch to 85% hull")

func test_mechanical_tuning_effects() -> void:
	# 1. Piezothermal Boiler Core: longer steam boost & 2.2x faster recharge
	var stock_w := Workshop.new()
	var piezo_w := Workshop.new()
	piezo_w.buy_or_toggle_relic(Workshop.PIEZO, 500)
	var s_stock := Flight.new()
	var s_piezo := Flight.new()
	s_stock.apply_tuning(stock_w.flight_tuning())
	s_piezo.apply_tuning(piezo_w.flight_tuning())
	for _i in 60 * 3:
		s_stock.tick(DT, 1.0, 0.0, 0.0, true)
		s_piezo.tick(DT, 1.0, 0.0, 0.0, true)
	var stock_after_burn: float = s_stock.steam
	var piezo_after_burn: float = s_piezo.steam
	check(piezo_after_burn > stock_after_burn + 0.14,
		"Piezo core burns steam slower (%.2f vs %.2f)" % [piezo_after_burn, stock_after_burn])
	for _i in 60 * 3:
		s_stock.tick(DT, 0.5, 0.0, 0.0, false)
		s_piezo.tick(DT, 0.5, 0.0, 0.0, false)
	check(s_piezo.steam - piezo_after_burn > (s_stock.steam - stock_after_burn) * 1.7,
		"Piezo core recharges steam far faster (+%.2f vs +%.2f)" % [s_piezo.steam - piezo_after_burn, s_stock.steam - stock_after_burn])

	# 2. Cavitating Step-Foils: earlier ON STEP and faster heavy-cargo takeoff
	var foils_w := Workshop.new()
	foils_w.buy_or_toggle_relic(Workshop.FOILS, 500)
	var f_stock := Flight.new()
	var f_foils := Flight.new()
	f_stock.cargo_kg = 480.0
	f_foils.cargo_kg = 480.0
	f_stock.apply_tuning(stock_w.flight_tuning())
	f_foils.apply_tuning(foils_w.flight_tuning())
	var stock_step_tick := -1
	var foils_step_tick := -1
	for i in 60 * 14:
		f_stock.tick(DT, 1.0, 0.85 if f_stock.speed >= 29.0 else 0.0, 0.0, false)
		f_foils.tick(DT, 1.0, 0.85 if f_foils.speed >= 29.0 else 0.0, 0.0, false)
		if stock_step_tick < 0 and f_stock.on_step:
			stock_step_tick = i
		if foils_step_tick < 0 and f_foils.on_step:
			foils_step_tick = i
	check(foils_step_tick > 0 and stock_step_tick > 0 and foils_step_tick < stock_step_tick - 60,
		"Step-foils reach ON STEP >1s earlier under 480 kg load (%d vs %d ticks)" % [foils_step_tick, stock_step_tick])
	check(f_foils.pos.y > f_stock.pos.y + 2.0,
		"Step-foils climb away earlier under heavy cargo (%.1f m vs %.1f m)" % [f_foils.pos.y, f_stock.pos.y])

	# 3. Harmonic Supercharger: stronger heavy-cargo climb & acceleration
	var blower_w := Workshop.new()
	blower_w.buy_or_toggle_relic(Workshop.BLOWER, 500)
	var b_stock := Flight.new()
	var b_blower := Flight.new()
	b_stock.cargo_kg = 610.0
	b_blower.cargo_kg = 610.0
	b_stock.wet = false
	b_blower.wet = false
	b_stock.pos = Vector3(0, 18, 0)
	b_blower.pos = Vector3(0, 18, 0)
	b_stock.speed = 32.0
	b_blower.speed = 32.0
	b_stock.throttle = 0.85
	b_blower.throttle = 0.85
	b_stock.apply_tuning(stock_w.flight_tuning())
	b_blower.apply_tuning(blower_w.flight_tuning())
	for _i in 60 * 7:
		b_stock.tick(DT, 1.0, 0.40, 0.0, false)
		b_blower.tick(DT, 1.0, 0.40, 0.0, false)
	check(b_blower.pos.y > b_stock.pos.y + 4.0 and b_blower.speed > b_stock.speed + 2.5,
		"Harmonic supercharger lifts 610 kg load faster (%.1f m / %.1f m/s vs %.1f m / %.1f m/s)" % [
			b_blower.pos.y, b_blower.speed, b_stock.pos.y, b_stock.speed])

	# 4. Hull wear drag/thrust penalty below 80%
	var worn_w := Workshop.new()
	worn_w.hull = 0.40
	var h_clean := Flight.new()
	var h_worn := Flight.new()
	h_clean.apply_tuning(stock_w.flight_tuning())
	h_worn.apply_tuning(worn_w.flight_tuning())
	for _i in 60 * 6:
		h_clean.tick(DT, 1.0, 0.0, 0.0, false)
		h_worn.tick(DT, 1.0, 0.0, 0.0, false)
	check(h_clean.speed > h_worn.speed + 2.5,
		"Hull wear imposes measurable water drag & thrust drag (%.1f vs %.1f m/s)" % [h_clean.speed, h_worn.speed])

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_save_compatibility_and_validation()
	test_mechanical_tuning_effects()

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame

	# Configure Wren's Grotto restored harbour with earned scrip ready to spend
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.service.accept(Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.scrip = 420
	scene.career.charter.total_paid = 65
	scene.career.clock = 172.0  # bright crisp daylight over Wren's Grotto
	scene.sim.pos = Vector3(26.0, 1.6, -390.0)
	scene.sim.yaw = -0.35
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 32.0
	scene.sim.throttle = 0.15
	scene.sim.pitch = 0.14
	scene.sim.vs = -1.2
	tick(0.0, 0.25, 0.0)

	# 1. Execute a genuine smooth splashdown to earn Guild Care Bonus (+15)
	var touched := false
	for _i in 60 * 6:
		tick(-0.3, 0.25, 0.0)
		if scene.sim.wet:
			touched = true
			break
	check(touched and scene.sim.landing_grade == "Smooth splashdown",
		"Gentle water approach logs Smooth splashdown (%s)" % scene.sim.landing_grade)
	check(scene.career.workshop.care_pot == 15 and scene.career.workshop.smooth_streak == 1,
		"Smooth splashdown deposits +15 into Guild Care Bonus pot (%d, streak %d)" % [
			scene.career.workshop.care_pot, scene.career.workshop.smooth_streak])
	check(scene.landing_badge_text.contains("+15 Guild bonus"),
		"Landing HUD banner displays Guild bonus payout (%s)" % scene.landing_badge_text)
	for _i in 10:
		tick(0.0, 0.0, 0.0)
	await capture("landing-bonus-hud")

	# 2. Second smooth landing earns streak (+20 -> pot 35), heavy splashdown hurts hull (-10%) & resets streak
	var r2: Dictionary = scene.career.workshop.record_landing("Smooth splashdown")
	check(int(r2["bonus"]) == 20 and scene.career.workshop.care_pot == 35 and scene.career.workshop.smooth_streak == 2,
		"Consecutive smooth landing awards streak bonus (+20 -> pot 35)")
	var r3: Dictionary = scene.career.workshop.record_landing("Heavy splashdown")
	check(is_equal_approx(float(r3["damage"]), 0.10) and is_equal_approx(scene.career.workshop.hull, 0.90) and scene.career.workshop.smooth_streak == 0,
		"Heavy splashdown dents hull (-10%) and resets streak")
	scene.career.workshop.record_contact(true)
	check(is_equal_approx(scene.career.workshop.hull, 0.68),
		"Hard strike dents hull by -22%% down to 68%% (got %.2f)" % scene.career.workshop.hull)

	# 3. Park at Wren's Grotto slip -> verify Workshop prompt pill & Job Board link
	scene.sim = Flight.new()
	scene.sim.pos = Career.GROTTO + Vector3(-18.0, 0.0, 14.0)
	scene.sim.yaw = -0.82
	scene.landing_badge_time = 0.0
	for _i in 15:
		tick()
	check(scene.workshop_port() == "Wren’s Grotto", "Wren's Grotto is an active workshop port")
	var found_tab_pill := false
	for child in scene.cockpit_hud.pills_row.get_children():
		if child is Button and child.text.contains("Workshop") and child.text.contains("+35"):
			found_tab_pill = true
	check(found_tab_pill, "Docked action tray shows [Tab] Workshop · Claim +35 pill")
	check(scene.cockpit_hud.hull_badge.text == "HULL 68%",
		"Instruments show damaged hull badge (%s)" % scene.cockpit_hud.hull_badge.text)

	# Open Job Board -> verify clickable Workshop quick-action pill
	press_once(KEY_J)
	check(scene.board_mode == "jobs", "J opens Wren's Job Board")
	var job_has_workshop := false
	for child in scene.board_view.quick_bar.get_children():
		if child is Button and child.text.contains("Workshop"):
			job_has_workshop = true
			child.emit_signal("pressed")
			break
	check(job_has_workshop, "Job Board quick-bar includes clickable Workshop link")
	tick()
	tick()
	check(scene.board_mode == "workshop" and scene.board_view.visible,
		"Clicking Workshop quick-bar pill transitions directly into Workshop board")

	# Verify 1280x720 non-overlap layout with Workshop board open (native rendering only; headless has no font metrics)
	if not capture_dir.is_empty():
		await process_frame
		await process_frame
		var board_rect: Rect2 = scene.board_view.get_global_rect()
		var footer_rect: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		var inst_rect: Rect2 = scene.cockpit_hud.instruments_panel.get_global_rect()
		check(board_rect.end.y <= footer_rect.position.y + 2.0,
			"Workshop board clears bottom controls bar (board bottom %.0f <= footer top %.0f)" % [board_rect.end.y, footer_rect.position.y])
		check(board_rect.end.x < inst_rect.position.x - 16.0,
			"Workshop board clears right instruments cluster (%.0f < %.0f)" % [board_rect.end.x, inst_rect.position.x])
		check(footer_rect.end.x < inst_rect.position.x - 12.0,
			"Bottom controls bar clears instruments panel (%.0f < %.0f)" % [footer_rect.end.x, inst_rect.position.x])
	await capture("workshop-board")

	# 4. Claim Guild Care Bonus (+35) via KEY_8, verify exact-once accounting & gross scrip preservation
	var bal_before_claim: int = scene.career.balance()
	press_once(KEY_8)
	check(scene.career.balance() == bal_before_claim + 35 and scene.career.workshop.care_pot == 0,
		"Claiming Guild Care Bonus adds +35 to balance (%d -> %d)" % [bal_before_claim, scene.career.balance()])
	check(scene.career.scrip == 420 and scene.career.charter.total_paid == 65,
		"Story & charter gross ledgers remain untouched for backwards compatibility")
	press_once(KEY_8)
	check(scene.career.balance() == bal_before_claim + 35, "Double-claiming care bonus is idempotent")

	# 5. Repair hull to 100% via KEY_7
	var rcost: int = scene.career.workshop.repair_cost()
	var bal_before_repair: int = scene.career.balance()
	press_once(KEY_7)
	check(is_equal_approx(scene.career.workshop.hull, 1.0) and scene.career.balance() == bal_before_repair - rcost,
		"Hull repair restores 100%% and debits exact cost (%d)" % rcost)
	check(scene.cockpit_hud.hull_badge.text == "HULL 100%", "Hull HUD badge updates to HULL 100%")

	# 6. Purchase Adriatic Cobalt livery (70 scrip) & verify live 3D repaint on active + stored craft
	var bal_before_cobalt: int = scene.career.balance()
	press_once(KEY_4)
	check(scene.career.workshop.active_livery == Workshop.LIVERY_COBALT and scene.career.balance() == bal_before_cobalt - 70,
		"Purchased Adriatic Cobalt livery (-70 scrip)")
	var alb_mat := find_material_by_name(scene.albatross_model, "HandPaintedVermilion")
	var stored_moth_mat := find_material_by_name(scene.rescue_view.stored_boats[Service.MOTH], "CourierSage")
	check(alb_mat != null and alb_mat.albedo_color.is_equal_approx(Workshop.livery_spec(Workshop.LIVERY_COBALT)["albatross"]),
		"Active Albatross 3D livery material repainted to Adriatic Cobalt")
	check(stored_moth_mat != null and stored_moth_mat.albedo_color.is_equal_approx(Workshop.livery_spec(Workshop.LIVERY_COBALT)["moth"]),
		"Stored Moth 3D livery material synced to Adriatic Cobalt")
	press_once(KEY_ESCAPE)
	for _i in 18:
		tick()
	await capture("albatross-cobalt-livery")

	# 7. Reopen Workshop, buy all 3 relics (120 + 95 + 155 = 370), verify insufficient funds check on Crimson (110)
	press_once(KEY_TAB)
	check(scene.board_mode == "workshop", "Tab reopens Workshop board")
	var bal_before_relics: int = scene.career.balance()
	press_once(KEY_1)
	press_once(KEY_2)
	press_once(KEY_3)
	check(scene.career.balance() == bal_before_relics - 370,
		"Buying all three Pre-Surge Relics debits exact 370 scrip (%d -> %d)" % [bal_before_relics, scene.career.balance()])
	check(scene.cockpit_hud.outfit_badge.visible and scene.cockpit_hud.outfit_badge.text == "FITTED  ·  PIEZO · FOILS · BLOWER",
		"Cockpit HUD displays fitted relics badge (%s)" % scene.cockpit_hud.outfit_badge.text)

	# Verify physical visual upgrades: BoilerCopper Piezo glow + StepFoilsFit visible
	var copper_mat := find_material_by_name(scene.albatross_model, "BoilerCopper")
	var foils_rig := scene.albatross_model.get_node_or_null("StepFoilsFit") as Node3D
	check(copper_mat != null and copper_mat.emission_enabled, "Piezo Core enables warm BoilerCopper emission glow")
	check(foils_rig != null and foils_rig.visible, "Step-Foils visibly attach beneath Albatross hull")

	# Toggle Piezo off and back on for free
	var bal_pre_toggle: int = scene.career.balance()
	press_once(KEY_1)
	check(not scene.career.workshop.is_equipped(Workshop.PIEZO) and not copper_mat.emission_enabled and scene.career.balance() == bal_pre_toggle,
		"Owned relic stows for free and clears boiler glow")
	press_once(KEY_1)
	check(scene.career.workshop.is_equipped(Workshop.PIEZO) and copper_mat.emission_enabled and scene.career.balance() == bal_pre_toggle,
		"Owned relic refits for free and restores boiler glow")

	# Attempt Crimson (110) while balance is 64 -> must reject without debit
	var bal_short: int = scene.career.balance()
	check(bal_short < 110, "Balance (%d) is below Crimson cost (110) for affordability check" % bal_short)
	press_once(KEY_6)
	check(scene.career.balance() == bal_short and scene.career.workshop.active_livery == Workshop.LIVERY_COBALT,
		"Insufficient scrip rejects purchase cleanly without debit")

	# Earn one charter payout (+130), purchase Corsair Sun-Crimson, verify repaint & hero screenshot
	scene.career.charter.total_paid += 130
	press_once(KEY_6)
	check(scene.career.workshop.active_livery == Workshop.LIVERY_CRIMSON and scene.career.balance() == bal_short + 20,
		"Corsair Sun-Crimson purchased once affordable")
	check(alb_mat.albedo_color.is_equal_approx(Workshop.livery_spec(Workshop.LIVERY_CRIMSON)["albatross"]),
		"Albatross repainted to Corsair Sun-Crimson")

	# Restore default vermilion for free, then switch back to Crimson for free
	var bal_after_crimson: int = scene.career.balance()
	press_once(KEY_0)
	check(scene.career.workshop.active_livery == Workshop.LIVERY_DEFAULT and scene.career.balance() == bal_after_crimson,
		"Default Vermilion restores for free via KEY_0")
	press_once(KEY_6)
	check(scene.career.workshop.active_livery == Workshop.LIVERY_CRIMSON and scene.career.balance() == bal_after_crimson,
		"Owned Crimson reapplies for free via KEY_6")
	press_once(KEY_TAB)
	check(scene.board_mode.is_empty(), "Tab closes Workshop board")

	# Show Crimson outfitted Albatross climbing off the step in daylight with Piezo glow, Step-Foils & FITTED badge
	scene.sim.pos = Vector3(42.0, 2.2, -260.0)
	scene.sim.yaw = -0.35
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 38.0
	scene.sim.throttle = 0.92
	scene.sim.pitch = 0.14
	scene.sim.vs = 2.4
	scene.flash_time = 0.0
	for _i in 32:
		tick(1.0, 0.35, 0.35, {}, true)
	await capture("albatross-crimson-outfitted")

	# 8. Cold reload persistence test on disposable save path
	scene.no_save = false
	scene.save_career()
	var saved_balance: int = scene.career.balance()
	var saved_spent: int = scene.career.workshop.spent
	var saved_claimed: int = scene.career.workshop.bonus_claimed
	scene.queue_free()
	await process_frame
	await process_frame

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	tick()

	check(scene.career.balance() == saved_balance,
		"Cold reload preserves exact scrip balance (%d == %d)" % [scene.career.balance(), saved_balance])
	check(scene.career.workshop.spent == saved_spent and scene.career.workshop.bonus_claimed == saved_claimed,
		"Cold reload preserves spent & bonus_claimed ledgers")
	check(scene.career.workshop.active_livery == Workshop.LIVERY_CRIMSON,
		"Cold reload preserves Corsair Sun-Crimson livery")
	check(scene.career.workshop.equipped_tags() == "PIEZO · FOILS · BLOWER",
		"Cold reload preserves all 3 equipped relics (%s)" % scene.career.workshop.equipped_tags())
	var reloaded_mat := find_material_by_name(scene.albatross_model, "HandPaintedVermilion")
	var reloaded_copper := find_material_by_name(scene.albatross_model, "BoilerCopper")
	var reloaded_foils := scene.albatross_model.get_node_or_null("StepFoilsFit") as Node3D
	check(reloaded_mat != null and reloaded_mat.albedo_color.is_equal_approx(Workshop.livery_spec(Workshop.LIVERY_CRIMSON)["albatross"]),
		"Cold reload repaints 3D Albatross model to Crimson automatically")
	check(reloaded_copper != null and reloaded_copper.emission_enabled,
		"Cold reload restores Piezo copper glow automatically")
	check(reloaded_foils != null and reloaded_foils.visible,
		"Cold reload restores Step-Foils 3D rig automatically")
	check(scene.career.workshop.claim_care_bonus()["ok"] == false and scene.career.balance() == saved_balance,
		"Claimed Guild Care Bonus cannot be double-claimed after cold reload")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	print("P3 workshop & loop suite: %d failures." % failures)
	quit(1 if failures > 0 else 0)
