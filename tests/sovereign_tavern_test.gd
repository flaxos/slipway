extends SceneTree

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const Workshop = preload("res://game/workshop.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const Clipper = preload("res://game/clipper_fleet.gd")
const Region = Career.Region
const Service = Career.Service
const Passage = Career.Passage
const Tether = Career.Lanterns
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://sovereign-tavern-%d.json" % OS.get_process_id()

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

func capture(id: String, cam_pos := Vector3.ZERO, cam_look := Vector3.ZERO) -> void:
	if capture_dir.is_empty():
		return
	if cam_pos != Vector3.ZERO:
		scene.cam.position = cam_pos
		scene.cam.look_at(cam_look)
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if frame != null:
		check(frame.save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func seed_e4_hub(c: Career) -> void:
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
	c.kiln.deliver(140.0)
	c.orlov.visited = true
	c.fleet.owned_bases = [FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC]
	c.workshop.owned_relics = [Workshop.GYRO]
	c.workshop.equipped_relics = [Workshop.GYRO]
	c.workshop.owned_liveries = [Workshop.LIVERY_DEFAULT, Workshop.LIVERY_COBALT]
	c.workshop.active_livery = Workshop.LIVERY_COBALT
	c.scrip = 960
	c.clock = 205.0

func test_save_migration_and_validation() -> void:
	var c := Career.new()
	seed_e4_hub(c)
	var pre_e4: Dictionary = c.record()
	pre_e4.erase("clipper_fleet")
	var restored := Career.new()
	check(restored.restore(pre_e4) and not restored.clipper.sovereign_owned and not restored.clipper.tomas_hired,
		"Pre-E4 v2 save restores cleanly without clipper_fleet block")

	var bad_act := c.record()
	bad_act["clipper_fleet"]["sovereign_active"] = true
	check(not Career.new().restore(bad_act), "Rejects piloting Sovereign-6 when not owned")

	var bad_heavy := c.record()
	bad_heavy["clipper_fleet"]["sovereign_owned"] = true
	bad_heavy["clipper_fleet"]["heavy_job"] = Clipper.HeavyJob.ORLOV_TURBINE
	check(not Career.new().restore(bad_heavy), "Rejects active heavy consortium job when not piloting Sovereign-6")

	var bad_dup := c.record()
	bad_dup["clipper_fleet"]["sovereign_owned"] = true
	bad_dup["clipper_fleet"]["sovereign_active"] = true
	bad_dup["clipper_fleet"]["tomas_hired"] = true
	bad_dup["clipper_fleet"]["tomas_route"] = "kiln_freight"
	bad_dup["clipper_fleet"]["tomas_craft"] = Clipper.SOVEREIGN_ID  # player is already piloting Sovereign-6!
	bad_dup["clipper_fleet"]["tomas_departed"] = 180.0
	bad_dup["clipper_fleet"]["tomas_duration"] = 80.0
	bad_dup["clipper_fleet"]["tomas_pay"] = 180
	check(not Career.new().restore(bad_dup), "Rejects Tomas dispatch duplicating player-piloted Sovereign-6")

	var bad_spend := c.record()
	bad_spend["clipper_fleet"]["spent_fleet"] = 5000
	check(not Career.new().restore(bad_spend), "Rejects save where fleet spend exceeds gross income")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_save_migration_and_validation()

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.no_save = true
	root.add_child(scene)
	scene.save_path = save_path
	await physics_frame
	await physics_frame

	seed_e4_hub(scene.career)
	scene.sim = Flight.new()
	scene.sim.pos = Career.HOME + Vector3(2.0, 0.0, 4.0)
	scene.sim.yaw = 0.62
	for _i in 10:
		tick()

	# 1. Verify The Bent Prop Tavern spinning sign, open board (`T`), layout bounds, spiced rum, commission Sovereign-6 & hire Tomas!
	var prop0: float = scene.bent_prop_view.tavern_prop.rotation.x
	for _i in 20:
		tick()
	check(scene.bent_prop_view.tavern_prop.rotation.x > prop0, "The Bent Prop tavern bent-propeller sign rotates")
	check(not scene.bent_prop_view.buoy_root.visible, "Deep Lagoon Buoy stays hidden before commissioning Sovereign-6")

	press_once(KEY_T)
	check(scene.board_mode == "tavern" and scene.board_view.visible, "KEY_T opens The Bent Prop Tavern board at Barnacle Jack's")
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		var br: Rect2 = scene.board_view.get_global_rect()
		var hr: Rect2 = scene.cockpit_hud.hud_panel.get_global_rect()
		var fr: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(br.position.y >= hr.end.y + 4.0 and br.end.y <= fr.position.y + 2.0,
			"Bent Prop Tavern board clears HUD header & bottom controls (y %.0f..%.0f)" % [br.position.y, br.end.y])
	await capture("bent-prop-tavern",
		Vector3(6.0, 7.5, 19.0),
		Vector3(-16.0, 3.8, -1.5))

	# Buy a round of spiced rum (`KEY_5`, -15 scrip) -> Captain Sera cozy neutral-truce rumor card!
	var bal0: int = scene.career.balance()
	press_once(KEY_5)
	check(scene.career.balance() == bal0 - 15 and scene.career.clipper.tavern_rounds == 1,
		"Buying a round of spiced rum debits 15 scrip and logs round")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "sera",
		"First tavern round triggers Captain Sera's neutral-truce rumor & Blink-Island tip")

	# Commission Sovereign-6 Sea Clipper (`KEY_1`, -380 scrip)
	var bal1: int = scene.career.balance()
	press_once(KEY_1)
	check(scene.career.clipper.sovereign_owned and scene.career.balance() == bal1 - 380,
		"Commissioned Sovereign-6 Sea Clipper (-380 scrip)")
	check(scene.bent_prop_view.buoy_root.visible and scene.bent_prop_view.buoy_models[Clipper.SOVEREIGN_ID].visible,
		"Sovereign-6 visibly moors at Wren's Deep Lagoon Buoy upon commissioning")

	# Hire 2nd Freelance Pilot Tomas (`KEY_2`, -160 scrip)
	var bal2: int = scene.career.balance()
	press_once(KEY_2)
	check(scene.career.clipper.tomas_hired and scene.career.balance() == bal2 - 160,
		"Hired 2nd freelance pilot Tomas (-160 scrip)")
	check(scene.cockpit_hud.radio_card.visible and scene.cockpit_hud.radio_card.current_speaker == "tomas",
		"Hiring Tomas triggers Tomas's illustrated Radio Card")
	press_once(KEY_ESCAPE)

	# 2. Approach Wren's Deep Lagoon Buoy -> Unified F boards Sovereign-6 Sea Clipper -> Zero craft duplication!
	scene.sim.pos = Region.LAGOON_BUOY + Vector3(-16.0, 0.0, 12.0)
	scene.sim.yaw = -0.58
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	check(scene.cockpit_hud._primary_btn != null and scene.cockpit_hud._primary_btn.text.contains("Board Sovereign-6"),
		"Unified F primary pill offers boarding Sovereign-6 at Deep Lagoon Buoy")
	press_once(KEY_F)
	tick()
	check(scene.career.clipper.sovereign_active and scene.sovereign_model.visible
		and not scene.albatross_model.visible and not scene.moth_model.visible,
		"Boarding Sovereign-6 switches active 3D hero airframe to 4-engine Sovereign-6 GLB")
	check(not scene.bent_prop_view.buoy_models[Clipper.SOVEREIGN_ID].visible
		and scene.bent_prop_view.buoy_models[Service.ALBATROSS].visible
		and scene.rescue_view.stored_boats[Service.MOTH].visible,
		"Strict single-location ownership: Sovereign-6 vacates buoy, Albatross moors at buoy, Moth stays in cliff hangar")
	check(scene.cockpit_hud.craft_badge.text.to_upper().contains("SOVEREIGN"),
		"Cockpit HUD displays Sovereign-6 craft badge (%s)" % scene.cockpit_hud.craft_badge.text)
	await capture("sovereign-deep-buoy",
		scene.sim.pos + Vector3(-19.0, 9.5, 25.0),
		scene.sim.pos + Vector3(8.0, 2.5, -6.0))

	# 3. Accept Heavy Consortium Mega-Freight (1,100 kg Twin-Turbine Manifold -> Port Orlov, +265 scrip!)
	press_once(KEY_T)
	press_once(KEY_3)
	tick()
	check(scene.career.clipper.heavy_job == Clipper.HeavyJob.ORLOV_TURBINE
		and is_equal_approx(scene.career.cargo_mass(), 1100.0),
		"Loaded 1,100 kg Port Orlov Twin-Turbine Manifold into Sovereign-6")
	check(scene.cockpit_hud.compass_target.text.contains("Port Orlov"),
		"Compass guides directly to Port Orlov with heavy turbine load (%s)" % scene.cockpit_hud.compass_target.text)

	# 4. Concurrent 3-Boat Squadron! Launch Nell 3D Wingman (`U`) + Dispatch Tomas in Albatross (`M -> 3`)!
	press_once(KEY_U)  # Nell launches Moth as 3D Wingman
	tick()
	check(scene.wingman_view.active() and not scene.rescue_view.stored_boats[Service.MOTH].visible,
		"Nell launches Moth as 3D Wingman, vacating Wren's cliff hangar")

	press_once(KEY_M)
	press_once(KEY_3)  # Kiln Bay Steam Freight -> routes to Tomas in Albatross (+138 scrip with Seismic!)
	tick()
	check(scene.career.clipper.tomas_active() and scene.career.clipper.tomas_craft == Service.ALBATROSS
		and scene.career.clipper.tomas_pay == 138,
		"Tomas dispatches autonomously in Albatross (+138 scrip) even while Nell flies 3D Wingman in Moth")
	check(not scene.bent_prop_view.buoy_models[Service.ALBATROSS].visible,
		"Albatross physically vacates Deep Lagoon Buoy while Tomas flies dispatch (ALL 3 boats airborne, zero duplicates!)")

	# Advance 24s so Tomas is visibly halfway to Kiln Bay on Chart Table -> capture `chart-dual-crew-squadron.png`!
	for _i in 60 * 24:
		tick()
	await process_frame
	await process_frame
	if not capture_dir.is_empty():
		var cr: Rect2 = scene.chart_view.get_global_rect()
		var comp_r: Rect2 = scene.cockpit_hud.compass_panel.get_global_rect()
		var foot_r: Rect2 = scene.cockpit_hud.controls_panel.get_global_rect()
		check(cr.position.y >= comp_r.end.y + 4.0 and cr.end.y <= foot_r.position.y + 2.0,
			"4-craft Chart Table with Nell Wingman & Tomas Dispatch clears compass & footer (y %.0f..%.0f)" % [cr.position.y, cr.end.y])
	await capture("chart-dual-crew-squadron")
	press_once(KEY_M)

	# 5. Airborne Sovereign-6 Quad-Engine Flight with 1,100 kg Cargo & Nell's Moth in Starboard Echelon!
	scene.sim.pos = Vector3(-340.0, 56.0, -760.0)
	scene.sim.yaw = -0.68
	scene.sim.wet = false
	scene.sim.speed = 36.0
	scene.sim.throttle = 0.82
	scene.sim.pitch = 0.03
	scene.sim.roll = -0.14
	var fwd := Vector3(sin(scene.sim.yaw), 0.0, -cos(scene.sim.yaw))
	var right := Vector3(cos(scene.sim.yaw), 0.0, sin(scene.sim.yaw))
	scene.wingman_view.pos = Vector3(scene.sim.pos.x, scene.sim.pos.y + 3.2, scene.sim.pos.z) + right * 20.5 + fwd * 5.0
	scene.wingman_view.vel = fwd * 36.0
	scene.wingman_view.yaw = scene.sim.yaw
	scene.cam.position = scene.sim.pos - fwd * 25.0 + right * 7.0 + Vector3.UP * 8.2
	for _i in 20:
		tick(0.0, 0.0, 0.0, {}, true)
	check(is_equal_approx(scene.sim.hull_mass, 8600.0) and is_equal_approx(scene.sim.wing_area, 68.0)
		and is_equal_approx(scene.sim.turn_scale, 0.78),
		"Sovereign-6 applies heavy 4-engine clipper mass, wing area & stately turn rate")
	await capture("sovereign-quad-flight")

	# 6. Cold reload mid-haul on disposable save_path -> preserves Sovereign-6, 1,100 kg cargo, Tomas dispatch & empty buoy!
	scene.no_save = false
	scene.save_career()
	var bal_pre_del: int = scene.career.balance()
	var scrip_pre_del: int = scene.career.scrip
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
	check(scene.career.clipper.sovereign_active and scene.sovereign_model.visible
		and scene.career.clipper.heavy_job == Clipper.HeavyJob.ORLOV_TURBINE
		and is_equal_approx(scene.career.cargo_mass(), 1100.0),
		"Cold reload preserves piloting Sovereign-6 and 1,100 kg heavy turbine load")
	check(scene.career.clipper.tomas_active() and not scene.bent_prop_view.buoy_models[Service.ALBATROSS].visible,
		"Cold reload preserves Tomas dispatch in Albatross with empty Deep Lagoon Buoy")

	# 7. Deliver 1,100 kg Heavy Twin-Turbine Manifold at Port Orlov -> +265 scrip exact-once!
	scene.sim.pos = Region.ORLOV_SLIP + Vector3(14.0, 0.0, 18.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	check(scene.cockpit_hud._primary_btn != null and scene.cockpit_hud._primary_btn.text.contains("Deliver Heavy Consortium"),
		"Unified F offers delivering Heavy Consortium load at Port Orlov")
	press_once(KEY_F)
	check(not scene.career.clipper.heavy_active() and scene.career.clipper.completed_heavy == 1
		and scene.career.balance() == bal_pre_del + 265 and scene.career.scrip == scrip_pre_del,
		"Heavy turbine delivers exact +265 scrip without touching legacy scrip ledger")
	press_once(KEY_F)
	check(scene.career.balance() == bal_pre_del + 265, "Repeated F never double-pays heavy consortium load")

	# 8. Advance 60s -> Tomas completes Kiln Bay dispatch (+138 scrip!) and Albatross returns to Deep Lagoon Buoy!
	for _i in 60 * 60:
		tick()
	check(not scene.career.clipper.tomas_active() and scene.career.clipper.completed_tomas == 1
		and scene.career.balance() == bal_pre_del + 265 + 138,
		"Tomas completes Kiln Bay dispatch for exact +138 scrip")
	check(scene.bent_prop_view.buoy_models[Service.ALBATROSS].visible,
		"Albatross physically reappears at Wren's Deep Lagoon Buoy upon Tomas's return")

	# 9. Step down from Sovereign-6 via Fleet Board (`K -> 5`) & verify Tomas flying Sovereign-6 (+30% Heavy Hold bonus = +203 scrip!)
	scene.sim.pos = Region.LAGOON_BUOY + Vector3(-16.0, 0.0, 12.0)
	scene.sim.wet = true
	scene.sim.speed = 0.0
	press_once(KEY_K)
	press_once(KEY_5)
	tick()
	check(not scene.career.clipper.sovereign_active and scene.albatross_model.visible
		and scene.bent_prop_view.buoy_models[Clipper.SOVEREIGN_ID].visible,
		"K -> 5 moors Sovereign-6 back at Deep Lagoon Buoy and returns helm to Albatross")

	# Dispatch Nell (`KEY_1`) then dispatch Tomas in Sovereign-6 (`KEY_4`: 125 * 1.25 * 1.30 = 203 scrip!)
	press_once(KEY_M)
	press_once(KEY_1)  # Nell takes Moth on Lampwick Mail
	press_once(KEY_4)  # Tomas takes Sovereign-6 on Port Orlov Naphtha Shuttle (+203 scrip!)
	tick()
	check(scene.career.fleet.active() and scene.career.clipper.tomas_active()
		and scene.career.clipper.tomas_craft == Clipper.SOVEREIGN_ID and scene.career.clipper.tomas_pay == 203,
		"Concurrent off-screen dispatches: Nell in Moth + Tomas in Sovereign-6 (+203 scrip with +30% heavy hold & Seismic!)")
	check(not scene.bent_prop_view.buoy_models[Clipper.SOVEREIGN_ID].visible,
		"Sovereign-6 physically vacates Deep Lagoon Buoy while Tomas flies her on dispatch")

	scene.queue_free()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures == 0:
		print("Sovereign-6 Sea Clipper, The Bent Prop Tavern, Tomas crew, and heavy consortium checks passed.")
	quit(failures)
