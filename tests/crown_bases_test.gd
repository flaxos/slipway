extends SceneTree
## Phase E7 automated + native 1280x720 verification suite:
## - Archipelago-wide mesa overhaul (Wren's, Kettle, Lampwick, Bellwater, Port Orlov, Kiln Bay)
## - Pre-E7 v2 save migration & strict corruption rejection
## - 4-tier modular Crown Mesa Base building, 3D visibility & +15%/mast dispatch bonus
## - Live amphibious hilltop runway landing, braking, cold-reload on deck, and takeoff
## - Crown Plateau Express airmail (+150/+175 scrip) & Plateau Workshop access
## - 3 hidden Volcanic Sea-Cave anchorages (safe cave colliders, exact-once +55 scrip each)
## - 1280x720 board & Chart Table layout bounds + 4 native RTX 3060 visual captures

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const CrownBases = preload("res://game/crown_bases.gd")
const Region = Career.Region
const Service = Career.Service
const Passage = Career.Passage
const Tether = Career.Lanterns
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://crown-bases-e7-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func press_once(code: int) -> void:
	tick(0.0, 0.0, 0.0, {code: true})
	tick(0.0, 0.0, 0.0, {})

func capture(id: String, cam_pos := Vector3.ZERO, cam_look := Vector3.ZERO, hide_hud := false) -> void:
	if capture_dir.is_empty():
		return
	var prev_post: bool = scene.postcard
	var prev_hud: bool = scene.hud_panel.visible
	if hide_hud:
		scene.postcard = true
		scene.hud_panel.visible = false
	if cam_pos != Vector3.ZERO:
		scene.cam.position = cam_pos
		scene.cam.look_at(cam_look)
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Write capture " + id)
	if hide_hud:
		scene.postcard = prev_post
		scene.hud_panel.visible = prev_hud

func seed_e7_hub(c: Career) -> void:
	c.leg = Career.Leg.COMPLETE
	c.lift_working = true
	c.dispatch_sent = true
	c.dispatch_paid = true
	c.lanterns.custody = Tether.Custody.DELIVERED
	c.service = Service.new()
	c.service.accept(Service.Route.LEE)
	c.service.bring_home()
	c.passage.owned = true
	c.passage.caught_underway = true
	c.passage.delivered_to_wren = true
	c.passage.berth = Passage.WREN
	c.passage.pos = Passage.WREN_POS
	c.passage.yaw = Passage.WREN_YAW
	c.escort.accept(Career.Escort.Route.LEE)
	c.escort.traveled = c.escort.route_length()
	c.escort.truce_seen = true
	c.escort.stage = Career.Escort.Stage.SAFE_RETURN
	c.escort.debrief()
	c.survey.home_watch = Career.Survey.Crew.IONA
	c.kiln.start()
	c.kiln.deliver(150.0)
	c.night_shift.call_ferry(120.0)
	c.orlov.visited = true
	c.fleet.owned_bases = [FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC]
	c.scrip = 1400
	c.clock = 216.0

func test_save_migration_and_validation() -> void:
	var c := Career.new()
	seed_e7_hub(c)

	# 1. Pre-E7 v2 save without "crown_bases" and without "on_deck" restores cleanly
	var pre_e7: Dictionary = c.record()
	pre_e7.erase("crown_bases")
	var f_pre := Flight.new().snapshot()
	f_pre.erase("on_deck")
	var rf := Flight.new()
	check(rf.restore(f_pre) and not rf.on_deck, "Pre-E7 flight snapshot restores with on_deck=false")
	var rc := Career.new()
	check(rc.restore(pre_e7) and rc.bases.total_built_tiers() == 0 and rc.bases.charted_caves.is_empty(),
		"Pre-E7 v2 career restores cleanly without crown_bases block")

	# 2. Strict corruption checks
	var bad_site := c.record()
	bad_site["crown_bases"]["sites"]["bogus_mesa"] = {"pad": true, "hangar": false, "mast": false, "town": false}
	check(not Career.new().restore(bad_site), "Rejects unknown mesa base site ID")

	var bad_prereq := c.record()
	bad_prereq["crown_bases"]["sites"]["kiln_nw_mesa"]["hangar"] = true
	bad_prereq["crown_bases"]["spent_bases"] = CrownBases.HANGAR_COST
	check(not Career.new().restore(bad_prereq), "Rejects hangar built without airstrip pad prerequisite")

	var bad_town := c.record()
	bad_town["crown_bases"]["sites"]["kiln_nw_mesa"]["pad"] = true
	bad_town["crown_bases"]["sites"]["kiln_nw_mesa"]["town"] = true
	bad_town["crown_bases"]["spent_bases"] = CrownBases.PAD_COST + CrownBases.TOWN_COST
	check(not Career.new().restore(bad_town), "Rejects settlement town built without hangar prerequisite")

	var bad_spent := c.record()
	bad_spent["crown_bases"]["sites"]["kiln_nw_mesa"]["pad"] = true
	bad_spent["crown_bases"]["spent_bases"] = 10  # mismatched spend!
	check(not Career.new().restore(bad_spent), "Rejects spent_bases mismatch vs built tiers")

	var bad_cave := c.record()
	bad_cave["crown_bases"]["charted_caves"] = ["fake_cave"]
	check(not Career.new().restore(bad_cave), "Rejects unknown charted cave ID")

	var bad_dup_cave := c.record()
	bad_dup_cave["crown_bases"]["charted_caves"] = ["kiln_grotto_cave", "kiln_grotto_cave"]
	check(not Career.new().restore(bad_dup_cave), "Rejects duplicate charted cave IDs")

	var bad_dest := c.record()
	bad_dest["crown_bases"]["express_dest"] = "kiln_nw_mesa"  # pad not built!
	check(not Career.new().restore(bad_dest), "Rejects Crown Express targeting unbuilt mesa site")

	var bad_overspend := c.record()
	bad_overspend["scrip"] = 50
	bad_overspend["crown_bases"]["sites"]["kiln_nw_mesa"]["pad"] = true
	bad_overspend["crown_bases"]["spent_bases"] = CrownBases.PAD_COST
	check(not Career.new().restore(bad_overspend), "Rejects spent_bases exceeding gross income")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_save_migration_and_validation()

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame

	seed_e7_hub(scene.career)
	scene.sim = Flight.new()
	scene.sim.pos = Career.GROTTO + Vector3(-14.0, 0.0, 12.0)
	scene.sim.yaw = -0.6
	scene.sim.wet = true
	scene.sim.speed = 0.0
	scene.sim.apply_tuning(scene.career.workshop.flight_tuning())
	scene.bases_view.sync(scene.career.bases, scene.career.clock)
	tick()

	# 1. Open Tab -> 9 (Wren's Base) -> 7 (Crown Mesa Bases) and verify 1280x720 board bounds
	press_once(KEY_TAB)
	check(scene.board_mode == "workshop", "Workshop opens at Wren's Grotto")
	press_once(KEY_9)
	check(scene.board_mode == "base", "Wren's Base & Wayfarer board opens via 9")
	press_once(KEY_7)
	check(scene.board_mode == "mesa_bases", "Crown Mesa Bases board opens via 7")
	if not capture_dir.is_empty():
		await process_frame
		tick()
		await process_frame
		var mb_rect: Rect2 = scene.board_view.get_global_rect()
		var foot_rect: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		var hud_rect: Rect2 = scene.hud_panel.get_global_rect()
		check(mb_rect.position.y >= hud_rect.end.y - 2.0, "Crown Mesa Bases board clears top-left HUD (board=%.1f, hud=%.1f)" % [mb_rect.position.y, hud_rect.end.y])
		check(mb_rect.end.y <= foot_rect.position.y + 4.0, "Crown Mesa Bases board clears bottom controls footer (board=%.1f, footer=%.1f)" % [mb_rect.end.y, foot_rect.position.y])

	# 2. Build all 4 modular tiers on Kiln NW Mesa via board keys (1 x 4) and verify scrip + 3D visibility
	var bal0: int = scene.career.balance()
	for step_i in 4:
		press_once(KEY_1)
	check(scene.career.bases.site_tier_count("kiln_nw_mesa") == 4, "Built all 4 modular tiers on Kiln NW Mesa")
	var expected_net: int = CrownBases.PAD_COST + CrownBases.HANGAR_COST + CrownBases.MAST_COST + CrownBases.TOWN_COST - CrownBases.TOWN_GRANT
	check(scene.career.balance() == bal0 - expected_net, "Exact scrip accounting for 4-tier Crown Outpost + inauguration grant")
	var nw_groups: Dictionary = scene.bases_view.site_groups["kiln_nw_mesa"]
	check((nw_groups["pad"] as Node3D).visible and (nw_groups["hangar"] as Node3D).visible
		and (nw_groups["mast"] as Node3D).visible and (nw_groups["town"] as Node3D).visible,
		"All 4 modular 3D structures visible on Kiln NW Mesa")
	check(is_equal_approx(scene.career.bases.dispatch_bonus_scale(), 1.15), "Built Airship Mooring Mast grants +15% dispatch bonus")

	# Also grade Kettle Rim Overlook (key 2) so we can showcase it in Wren's mesa view
	press_once(KEY_2)
	check(scene.career.bases.has_tier("kettle_rim_mesa", "pad"), "Graded Kettle Rim Overlook airstrip pad")

	# Verify +15% Mast dispatch bonus applies cleanly to Nell's dispatch payout
	var expected_nell_pay: int = roundi(50.0 * 1.25 * 1.15)  # lampwick_mail (50) * Seismic (1.25) * 1 Mast (1.15) = 72
	press_once(KEY_M)
	check(scene.board_mode == "chart", "Chart Table opens from Mesa Bases board via M")
	if not capture_dir.is_empty():
		await process_frame
		var c_rect: Rect2 = scene.chart_view.get_global_rect()
		var comp_r: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var ctrl_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(c_rect.position.y >= comp_r.end.y - 2.0 and c_rect.end.y <= ctrl_r.position.y + 2.0,
			"Chart Table with Mesa Base markers clears compass and controls footer")
	scene._toggle_chart_pin("mesa:kettle_rim_mesa")
	check(scene.chart_pin_id == "mesa:kettle_rim_mesa", "Chart Table click-to-pin works on Mesa Base site")
	press_once(KEY_1)  # Dispatch Nell on lampwick_mail
	check(scene.career.fleet.active() and scene.career.fleet.pending_pay == expected_nell_pay,
		"Nell dispatch applies +15%% Crown Airship Mast bonus (expected %d, got %d)" % [expected_nell_pay, scene.career.fleet.pending_pay])
	press_once(KEY_ESCAPE)

	# Capture 1: Overhauled Wren's Grotto mesas, Wren's Smuggler Cave & Wren's Crown Village/Airstrip
	await capture("wrens-mesa-overhaul", Vector3(30.0, 88.0, -255.0), Vector3(195.0, 72.0, -430.0), true)

	# 3. Accept Crown Plateau Express airmail (targeting Kiln Crown Airfield) & fly a LIVE amphibious runway landing!
	var ex_res: Dictionary = scene.career.bases.accept_express("wrens_crown_af")
	check(bool(ex_res.get("ok", false)) and scene.career.bases.express_dest == "kiln_crown_af",
		"Accepted Crown Plateau Express for Kiln Crown Airfield")
	scene.sim.cargo_kg = scene.career.cargo_mass()
	check(is_equal_approx(scene.sim.cargo_kg, CrownBases.EXPRESS_MASS), "Express pouch adds 110 kg flight load")

	# Place Albatross on short final above Kiln Crown Hilltop Airfield (y = 112.3 m), descend gently and touch down!
	scene.sim.pos = Vector3(1192.0, 116.0, -530.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.pitch = -0.04
	scene.sim.speed = 29.0
	scene.sim.vs = -2.2
	scene.sim.throttle = 0.0
	scene.sim.wet = false
	scene.sim.on_deck = false
	scene.sim.has_flown = true
	scene.sim.landed = false
	var touched := false
	var hard_hit := false
	for _f in 360:
		tick(-1.0, 0.0, 0.0)
		if scene.sim.hard_strike:
			hard_hit = true
		if scene.sim.on_deck:
			touched = true
		if touched and scene.sim.speed < 2.0:
			break
	check(touched and scene.sim.on_deck and not scene.sim.wet and not hard_hit,
		"Albatross completes smooth amphibious touchdown & braking rollout on Kiln Crown Hilltop Airfield")
	check(absf(scene.sim.pos.y - 113.35) < 0.8 and scene.sim.speed < 4.5,
		"Albatross rests cleanly on hilltop runway surface (y=%.2f, speed=%.2f)" % [scene.sim.pos.y, scene.sim.speed])

	# Deliver Crown Plateau Express via unified F!
	var bal_pre_ex: int = scene.career.balance()
	press_once(KEY_F)
	check(not scene.career.bases.express_active() and scene.career.bases.express_done == 1,
		"Unified F delivers Crown Plateau Express atop Kiln Crown Airfield")
	check(scene.career.balance() == bal_pre_ex + CrownBases.EXPRESS_PAY + CrownBases.EXPRESS_TOWN_BONUS,
		"Exact +175 scrip payout (150 base + 25 Settlement bonus)")

	# Capture 2: Albatross parked on Kiln Crown Hilltop Airfield after delivery with Crown Town & Mara's Radio Card!
	await capture("kiln-airfield-runway-landing", Vector3(1196.0, 132.0, -492.0), Vector3(1244.0, 114.0, -530.0), false)

	# Verify cold reload while parked on hilltop runway preserves on_deck & elevation (never drops through cliff!)
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Save parked on hilltop runway")
	scene.career = Career.new()
	scene.load_career()
	tick()
	check(scene.sim.on_deck and scene.sim.pos.y > 110.0 and not scene.shore.inside_shore(scene.sim.pos, scene.sim.yaw),
		"Cold reload preserves hilltop runway parking cleanly above mesa terrain")

	# Verify smooth hilltop runway takeoff back into open flight (from east threshold facing west over Kiln Bay)!
	scene.sim.pos = Vector3(1278.0, 113.35, -530.0)
	scene.sim.yaw = -PI * 0.5
	scene.sim.speed = 0.0
	var lifted := false
	for _t in 600:
		tick(1.0, 0.90 if scene.sim.speed > 32.0 else 0.0, 0.0, {}, false)
		if not scene.sim.on_deck and scene.sim.pos.y > 116.5:
			lifted = true
			break
	check(lifted and not scene.sim.on_deck and not scene.sim.wet,
		"Albatross takes off cleanly off hilltop runway into flight (pos=%s, spd=%.1f, vs=%.1f, deck=%s)" % [
			scene.sim.pos, scene.sim.speed, scene.sim.vs, str(scene.sim.on_deck)])

	# 4. Park on player-built Kiln NW Mesa Crown Outpost -> verify Workshop access, steam/hull service & capture!
	scene.sim.pos = Vector3(845.0, 97.25, -455.0)
	scene.sim.yaw = PI * 0.5
	scene.sim.speed = 0.0
	scene.sim.vs = 0.0
	scene.sim.wet = false
	scene.sim.on_deck = true
	scene.sim.steam = 0.35
	scene.career.workshop.hull = 0.72
	tick()
	check(scene.workshop_port() == "Kiln NW Mesa", "Built Cliff-Top Hangar unlocks Tab Workshop directly on plateau")
	press_once(KEY_F)
	check(scene.board_mode == "mesa_bases" and scene.sim.steam >= 0.999 and scene.career.workshop.hull >= 0.91,
		"Unified F on built Mesa Base tops up steam to 100%, patches hull +20%, and opens Mesa Builder")
	await capture("kiln-nw-mesa-outpost", Vector3(792.0, 134.0, -408.0), Vector3(845.0, 102.0, -455.0), false)
	press_once(KEY_ESCAPE)

	# 5. Sail into all 3 hidden Volcanic Sea-Caves -> verify under_terrain()==false & exact-once +55 scrip each!
	for cid in ["kiln_grotto_cave", "wrens_smuggler_cave", "bellwater_east_cave"]:
		var cspec: Dictionary = CrownBases.cave_spec(cid)
		scene.sim.pos = cspec["pos"]
		scene.sim.wet = true
		scene.sim.on_deck = false
		scene.sim.speed = 0.0
		scene.sim.vs = 0.0
		tick()
		check(not scene.shore.under_terrain(scene.sim.pos), "Sea-cave water inside %s clears under_terrain()" % cid)
		var b_before: int = scene.career.balance()
		press_once(KEY_F)
		check(cid in scene.career.bases.charted_caves and scene.career.balance() == b_before + CrownBases.CAVE_BOUNTY,
			"Unified F charts %s for exact +%d scrip" % [cid, CrownBases.CAVE_BOUNTY])
		# Pressing F again does NOT double-pay!
		press_once(KEY_F)
		check(scene.career.balance() == b_before + CrownBases.CAVE_BOUNTY, "Sea-cave %s cannot be double-paid" % cid)

	# Cold reload confirms all 3 caves & 5 built mesa tiers persist cleanly
	check(scene.career.save_file(scene.sim.snapshot(), save_path) == OK, "Save final E7 state")
	scene.career = Career.new()
	scene.load_career()
	tick()
	check(scene.career.bases.charted_caves.size() == 3 and scene.career.bases.total_built_tiers() == 5,
		"Cold reload preserves all 3 charted caves and 5 built mesa base tiers")

	# Capture 4: Overhauled Port Orlov mesas, sculpted sea-cave rock crags, expanded citadel & Orlov Crown Airfield!
	await capture("port-orlov-mesa-citadel", Region.ORLOV_SLIP + Vector3(110.0, 148.0, 135.0), Region.ORLOV_SLIP + Vector3(-55.0, 96.0, -90.0), true)

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene.free()
	await process_frame
	print("Phase E7 Archipelago Mesas, Sea Caves & Crown Bases suite: %d failures." % failures)
	quit(1 if failures else 0)
