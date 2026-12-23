extends SceneTree
## Phase V1 · "The Living Slipway" (Concept Video North-Star Overhaul) Automated & Native Suite:
##   1. Save migration (pre-V1 saves restore cleanly) & strict corruption rejection on "living_harbour".
##   2. Golden-hour sunset & lavender-violet twilight sky/cloud/water shader uniforms + ACES tonemap + volumetric cones.
##   3. 3D Spatial Diegetic Soundscape: AudioListener3D + all 6 positioned AudioStreamPlayer3D harbour beds playing & attenuating.
##   4. Beat 1 — Active Clutch-and-Brake Volcanic Reef Derrick Salvage: hook drop, reeling progress, steam-surge strain spike,
##      ratchet brake cooling, shear-pin snap recovery, surface breach with +165 kg physical slung relic & pouring water curtain.
##   5. Beat 2 — Floating Drydock Timber-Cradle Hoist, Blue Arc-Welding Sparks + Cyan Light Pool, Hull Oil-Smoke repair,
##      and Coral-Cooled Pre-Surge Condenser installation (+10% thrust, +240 scrip exact-once).
##   6. Beat 3 — Walkable Two-Story Open-Rafter Bent Prop Tavern: on-foot exterior stair climb to y = 4.65 m upper balcony,
##      10 animated patrons, Edison string lights, and Captain Sera's Dusk Zeppelin Wager (+320 scrip purse).
##   7. Beat 4 — 186 m Faceted-Silver Rigid Zeppelin (LZ-4 Argent Spire), 4 volumetric searchlights, waterfall basalt cliffs,
##      scale-aware low-angle awe camera, mid-air coiled mooring-line grapple (+320 scrip settling Sera's wager), & cold reload!
##   8. Clear takeoff lane from Career.HOME (zero shore contacts!).

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const LivingHarbour = preload("res://game/living_harbour.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://living-harbour-vibe-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func tick(power := 0.0, nose := 0.0, turn := 0.0, keys := {}, boost := false) -> void:
	scene.step_controls(DT, power, nose, turn, boost, keys)

func tap(code: int) -> void:
	tick(0.0, 0.0, 0.0, {code: true})
	tick(0.0, 0.0, 0.0, {})

func capture(id: String, cam_pos := Vector3.ZERO, cam_look := Vector3.ZERO, fov_override := 0.0) -> void:
	if capture_dir.is_empty():
		return
	var saved_pos: Vector3 = scene.cam.position
	var saved_basis: Basis = scene.cam.transform.basis
	var saved_fov: float = scene.cam.fov
	var saved_hud: bool = scene.hud_panel.visible
	for _i in 4:
		if cam_pos != Vector3.ZERO:
			scene.cam.position = cam_pos
			scene.cam.look_at(cam_look)
		if fov_override > 1.0:
			scene.cam.fov = fov_override
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)
	scene.cam.position = saved_pos
	scene.cam.transform.basis = saved_basis
	scene.cam.fov = saved_fov
	scene.hud_panel.visible = saved_hud

func test_migration_and_validation() -> void:
	var c := Career.new()
	c.scrip = 800
	var pre_v1 := c.record()
	pre_v1.erase("living_harbour")
	var migrated := Career.new()
	check(migrated.restore(pre_v1) and not migrated.living_harbour.coral_condenser_fitted and migrated.living_harbour.total_earned == 0,
		"Pre-V1 save migrates cleanly without living_harbour block")

	var bad_state := c.record()
	bad_state["living_harbour"]["relic_state"] = "teleported"
	check(not Career.new().restore(bad_state), "Rejects invalid living_harbour relic_state")

	var bad_cond := c.record()
	bad_cond["living_harbour"]["coral_condenser_fitted"] = true
	bad_cond["living_harbour"]["relics_installed"] = 0
	bad_cond["living_harbour"]["total_earned"] = 240
	check(not Career.new().restore(bad_cond), "Rejects coral_condenser_fitted when relics_installed == 0")

	var bad_earn := c.record()
	bad_earn["living_harbour"]["zeppelin_transfers"] = 1
	bad_earn["living_harbour"]["total_earned"] = 9999
	check(not Career.new().restore(bad_earn), "Rejects forged living_harbour total_earned")

	var bad_wager := c.record()
	bad_wager["living_harbour"]["wagers_won"] = 2
	bad_wager["living_harbour"]["zeppelin_transfers"] = 1
	bad_wager["living_harbour"]["total_earned"] = 530
	check(not Career.new().restore(bad_wager), "Rejects wagers_won exceeding zeppelin_transfers")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_migration_and_validation()

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

	# Seed golden-hour dusk (18:15 -> clock = 232.5) at completed-act harbour
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.service.accept(Career.Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.scrip = 500
	scene.career.clock = 232.5
	scene.last_sky_sample = -999.0
	tick()
	await physics_frame
	await physics_frame

	# 1. Verify Golden-Hour Dusk Shaders, ACES Tonemapping & 6 Spatial 3D Audio Emitters
	check(scene.sky_env.tonemap_mode == Environment.TONE_MAPPER_ACES, "WorldEnvironment uses ACES tonemapping")
	var gold_val: float = scene.sky_clock.golden_at(scene.career.clock)
	var twi_val: float = scene.sky_clock.twilight_at(scene.career.clock)
	check(gold_val > 0.75 and twi_val > 0.40, "18:15 clock activates rich golden-hour (%.2f) & twilight (%.2f) curves" % [gold_val, twi_val])
	var sky_mat := scene.sky_env.sky.sky_material as ShaderMaterial
	check(float(sky_mat.get_shader_parameter("golden")) > 0.75 and float(scene.sea_mat.get_shader_parameter("golden")) > 0.75,
		"Golden-hour uniform propagates to sky and ocean shaders")
	check(scene.audio_cues.listener_3d != null and scene.audio_cues.listener_3d.is_current(),
		"AudioListener3D is attached to camera and active")
	for sid in ["tavern_accordion", "drydock_weld", "drydock_boiler", "salvage_derrick", "pontoon_lap", "zeppelin_hum"]:
		var p3: AudioStreamPlayer3D = scene.audio_cues.spatial_3d.get(sid)
		check(p3 != null and p3.playing, "3D spatial emitter '%s' exists and is playing" % sid)
	check(scene.living_harbour_view.searchlight_pivots.size() == 4 and scene.living_harbour_view.mooring_lines.size() == 3,
		"LZ-4 Argent Spire builds 4 volumetric searchlight cones & 3 coiled mooring lines")

	# 2. Verify clean takeoff lane from Career.HOME (zero shore contacts!)
	scene.sim = Flight.new()
	scene.sim.pos = Career.HOME
	scene.sim.yaw = 0.0
	var takeoff_hits := 0
	for _i in 520:
		tick(1.0, 1.0 if scene.sim.wet else 0.35, 0.0)
		if scene.sim.impact_speed > 0.0:
			takeoff_hits += 1
	check(takeoff_hits == 0 and scene.sim.pos.z < -120.0,
		"North takeoff lane from Career.HOME remains 100%% clear of Living Harbour structures (hits=%d, z=%.1f)" % [takeoff_hits, scene.sim.pos.z])

	# 3. BEAT 1 — Active Clutch-and-Brake Volcanic Reef Derrick Salvage (in open turquoise water)!
	scene.sim = Flight.new()
	scene.sim.pos = LivingHarbour.REEF_HOOK_POS + Vector3(-5.2, 0.0, -3.0)
	scene.sim.yaw = -2.15
	tick()
	tap(KEY_F)
	check(scene.career.living_harbour.relic_state == "reeling", "KEY_F beside piling derrick hooks submerged Coral Relic Engine")

	# Test shear-pin snap if player ignores volcanic steam eruption and keeps pulling!
	scene.career.living_harbour.vent_cycle = 4.65  # inside "erupting" window (4.60..6.00)
	scene.career.living_harbour.relic_progress = 0.55
	scene.career.living_harbour.winch_strain = 0.72
	var snapped_seen := false
	for _i in 35:
		tick(0.0, 0.0, 0.0, {KEY_F: true})
		if scene.career.living_harbour.relic_progress < 0.40:
			snapped_seen = true
			break
	check(snapped_seen, "Over-pulling through a volcanic steam eruption snaps the winch shear-pin")

	# Capture Beat 1 (open turquoise water: steaming lava-cracked volcanic vents on left, moored seaplane & piling derrick hoisting dripping glowing coral relic center-right against golden sunset water!)
	scene.career.living_harbour.vent_cycle = 4.75
	scene.career.living_harbour.relic_progress = 0.64
	scene.career.living_harbour.winch_strain = 0.52
	scene.career.clock = 216.5
	scene.last_sky_sample = -999.0
	tick()
	await capture("beat1-volcanic-reef-derrick-salvage",
		Vector3(24.5, 3.8, 28.0),
		Vector3(14.5, 3.0, 46.5),
		50.0)

	# Now feather brake cleanly during eruption (verify strain cools!), then reel to surface breach!
	var strain_before: float = scene.career.living_harbour.winch_strain
	for _i in 25:
		tick(0.0, 0.0, 0.0, {})
	check(scene.career.living_harbour.winch_strain < strain_before, "Releasing winch clutch cools cable strain")

	for _i in 320:
		var safe_to_pull: bool = not scene.career.living_harbour.is_vent_erupting() or scene.career.living_harbour.winch_strain < 0.55
		tick(0.0, 0.0, 0.0, {KEY_F: safe_to_pull})
		if scene.career.living_harbour.relic_state == "slung":
			break
	check(scene.career.living_harbour.relic_state == "slung" and is_equal_approx(scene.career.cargo_mass(), LivingHarbour.SLUNG_RELIC_MASS),
		"Feathering winch hoists Coral Relic Engine clear (+165 kg physical slung cargo mass)")
	check(scene.wing_salvage_davit.visible and scene.wing_salvage_pod.visible,
		"Wing salvage davit & slung glowing coral relic pod appear beneath port wing")

	# 4. BEAT 2 — Damaged Hull Oil-Smoke -> Floating Drydock Cradle Hoist, Blue Welding Sparks & Relic Install!
	scene.career.workshop.hull = 0.62
	scene.career.clock = 232.0  # 18:14 dusk!
	scene.last_sky_sample = -999.0
	tick()
	check(scene.hull_oil_smoke.emitting, "Damaged hull (<78%) visibly trails nacelle oil smoke")

	# Capture Beat 2 (unobstructed NNW sightline across the planked drydock: sculpted weathered olive flying boat on timber cradle, blinding electric-blue welding sparks & cyan glow, lattice crane, steaming copper boiler, drum rollers, bay trawlers & open-rafter 2-story Bent Prop Tavern!)
	scene.sim.pos = Vector3(18.0, 0.9, 34.0)
	scene.career.clock = 234.1  # active welding burst (cyc = 1.6 inside 0.6..2.9!) + rolling fuel drum!
	scene.last_sky_sample = -999.0
	tick()
	await capture("beat2-living-drydock-blue-welding-boiler",
		Vector3(-0.8, 3.55, 34.8),
		Vector3(-16.2, 3.1, 13.5),
		51.0)

	# Now taxi our own damaged plane + slung relic into the Floating Drydock Cradle and press F!
	scene.sim.pos = LivingHarbour.DRYDOCK_CRADLE_POS + Vector3(2.0, 0.0, 1.0)
	scene.sim.speed = 0.0
	scene.sim.yaw = 0.42
	var bal_pre_dd: int = scene.career.balance()
	var repair_cost: int = scene.career.workshop.repair_cost(false)
	var base_thrust: float = scene.sim.thrust_scale
	tap(KEY_F)
	check(scene.career.living_harbour.coral_condenser_fitted and scene.career.living_harbour.relic_state == "cooldown",
		"Drydock Cradle welds Coral-Cooled Condenser into airframe and clears slung relic")
	check(is_equal_approx(scene.career.workshop.hull, 1.0) and not scene.hull_oil_smoke.emitting,
		"Drydock Cradle repairs hull to 100% and extinguishes nacelle oil smoke")
	check(scene.career.balance() == bal_pre_dd + LivingHarbour.FIRST_RELIC_PAY - repair_cost,
		"Drydock Cradle awards +240 scrip minus hull repair debit exact-once")
	for _i in 45:
		tick()
	check(scene.career.living_harbour.cradle_lift_height() > 1.2 and scene.plane.position.y > 2.0,
		"Floating Drydock Cradle physically lifts aircraft >2.0 m out of the water while blue arc-welders fire")
	check(scene.sim.thrust_scale > base_thrust * 1.08,
		"Coral-Cooled Pre-Surge Condenser increases aircraft sustained thrust by +10%")

	# 5. BEAT 3 — Walkable Two-Story Open-Rafter Bent Prop Tavern & Captain Sera's Dusk Wager!
	scene.career.living_harbour.cradle_timer = 0.0
	scene.sim.pos = Vector3(12.0, 0.9, 28.0)
	scene.sim.speed = 0.0
	scene.career.clock = 236.2  # mug-clinking dockhands + glowing Edison string lanterns!
	scene.last_sky_sample = -999.0
	tick()
	await capture("beat3-two-story-bent-prop-tavern-dusk",
		Vector3(-12.5, 3.5, 6.2),
		Vector3(-21.8, 5.2, -2.6),
		55.0)
	scene.sim.pos = Vector3(-8.0, 0.9, 10.5)
	tick()

	tap(KEY_E)
	check(scene.pilot_walk.active, "KEY_E disembarks pilot onto Barnacle Jack's connected floating harbour")
	# Walk onto the exterior wooden staircase at x = -17.6, z = 6.4 -> walk due north (yaw = 0) up to z = -1.0!
	scene.pilot_walk.pos = Vector3(-17.6, 1.15, 6.4)
	scene.pilot_walk.yaw = 0.0
	for _i in 75:
		tick(1.0, 0.0, 0.0)
	check(scene.pilot_walk.pos.y >= 4.55 and scene.career.living_harbour.near_tavern_balcony(scene.pilot_walk.pos),
		"Pilot physically climbs exterior wooden stairs onto The Bent Prop's 2nd-story open-rafter balcony (y = %.2f m)" % scene.pilot_walk.pos.y)
	tap(KEY_F)
	check(scene.career.living_harbour.wager_active and scene.career.living_harbour.wager_remaining > 170.0,
		"KEY_F on 2nd-story balcony accepts Captain Sera's Dusk Zeppelin Wager face-to-face")
	tap(KEY_ESCAPE)
	check(not scene.pilot_walk.active, "Esc returns cleanly to aircraft cockpit")

	# 6. BEAT 4 — Overhead 186 m Silver Zeppelin (LZ-4 Argent Spire), Searchlights, Waterfalls & Mooring Grapple!
	# At clock = 128.0 + 240.0 = 368.0? Wait: let's check clock where LZ-4 Argent Spire passes NNW right over The Bent Prop during golden dusk!
	# zeppelin_pos(clock): ang = clock * 0.018 + 1.18 -> at clock = 236.5, zpos is overhead; looking NNW from (-10.5, 3.8, 14.5) frames The Bent Prop's open gable + tall tin watchtower cupola + LZ-4 Argent Spire + fjord waterfall cliffs with zero windmill photobomb!
	scene.career.clock = 236.5
	scene.last_sky_sample = -999.0
	tick()
	var zpos: Vector3 = LivingHarbour.zeppelin_pos(scene.career.clock)
	var cam_b4 := Vector3(5.5, 4.0, 4.0)
	var look_b4 := Vector3(-24.0, 17.5, -8.5).lerp(Vector3(zpos.x, zpos.y - 12.0, zpos.z), 0.34)
	await capture("beat4-silver-zeppelin-searchlights-waterfalls",
		cam_b4,
		look_b4,
		56.0)

	await capture("harbour-panorama-golden-dusk",
		Vector3(28.0, 13.5, 33.5),
		Vector3(-18.0, 7.5, 8.0),
		56.0)

	# Fly up beneath LZ-4 Argent Spire's first hanging coiled mooring line and press F!
	var rings := LivingHarbour.zeppelin_mooring_rings(scene.career.clock)
	scene.sim.pos = rings[0] + Vector3(0.0, -4.0, 6.0)
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 24.0
	tick()
	check(scene.cam.fov > 60.5, "Flying beneath LZ-4 Argent Spire triggers scale-aware awe FOV widening (%.1f deg)" % scene.cam.fov)
	var bal_pre_zep: int = scene.career.balance()
	tap(KEY_F)
	check(scene.career.balance() == bal_pre_zep + LivingHarbour.ZEPPELIN_BASE_PAY + LivingHarbour.WAGER_BONUS_PAY,
		"Grappling LZ-4 Argent Spire mooring coil pays +320 scrip (+210 transfer + 110 Sera's Dusk Wager)")
	check(not scene.career.living_harbour.wager_active and scene.career.living_harbour.wagers_won == 1 and scene.career.living_harbour.zeppelin_transfers == 1,
		"Zeppelin mooring grapple settles active tavern wager exact-once")
	# Immediate repeat press on same pass is blocked by manifest cooldown (no payout spam)
	tap(KEY_F)
	check(scene.career.balance() == bal_pre_zep + 320, "Manifest cooldown prevents double-claiming same zeppelin pass")

	# 7. Cold Reload Persistence Proof
	var saved_bal: int = scene.career.balance()
	scene.queue_free()
	await process_frame

	scene = Lagoon.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame
	scene.load_career()
	tick()
	check(scene.career.living_harbour.coral_condenser_fitted
		and scene.career.living_harbour.relics_installed == 1
		and scene.career.living_harbour.wagers_won == 1
		and scene.career.living_harbour.zeppelin_transfers == 1
		and scene.career.balance() == saved_bal,
		"Cold reload preserves Coral-Cooled Condenser, wager victory, zeppelin transfer & scrip balance")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	if failures == 0:
		print("PASS: living_harbour_vibe_test (all 4 concept-video beats, shaders, 3D audio & reload verified)")
		quit(0)
	else:
		push_error("living_harbour_vibe_test failed with %d error(s)" % failures)
		quit(1)
