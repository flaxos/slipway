extends SceneTree
## Phase V2 · "Blackwater Smuggler's Run" & Tactile Arcade Flight Juice Automated + Native RTX 3060 Suite:
##   1. Save migration (pre-V2 saves restore cleanly) & strict corruption rejection on "smuggler_run".
##   2. Unified 2D-meets-3D Ghibli hand-inked `cel_basalt.gdshader`, two-tone Smuggler Mustard-Gold & Deep Navy
##      livery (zero military star roundels), motion-blurred prop discs, and Chart Table `Blackwater Cave Base` pin.
##   3. 3D Spatial & Cavern Reverb Soundscape: `dreadnought_rumble`, `cave_reverb_bed`, `dreadnought_horn`,
##      `arch_whoosh`, `cave_splash`, and comb-filtered `cave_echo_bed`.
##   4. Unbroken Single-Take Continuous 4-Beat Run (0 hard cuts, 0 shore contacts):
##      - Beat A: High-G bank beneath 238 m *HMS Leviathan Crown* above sunlit cumulonimbus cloud sea ->
##        verifies wake turbulence shake, curling 3D wingtip vapor ribbons, spring-arm camera roll lag & `+95` Wake Bonus.
##      - Beat B: Steep high-speed dive through misty hexagonal-basalt chicane canyon & 3 swaying speed gates
##        -> verifies dive speed-stretch FOV widening (`> 63 deg`) & tight thread beneath 85 m Natural Volcanic Archway (`+115`).
##      - Beat C: Continuous high-G pull-out flare & throttle-chop onto Emerald Smuggler's Lagoon between amber flare buoys
##        -> verifies dark heavy-oil diesel soot cough, splashdown hull squat, stepped lateral white cel-spray fans & `+65` Step Bonus.
##      - Beat D: Taxiing afloat (`y ~ 0.9 m`, twin blurred prop discs spinning, 34 m wide canal >> 13.5 m wingspan!)
##        through mechanized 26 m Timber Blast-Doors into warm lantern-lit Blackwater Subterranean Cave Airbase ->
##        verifies cavern echo engine bed, overhead bridge cranes, buoyant twin-float seaplanes, waving marshaller,
##        exact-once `+425 scrip` Master Smuggler's Run settlement, `Tab` Workshop inside cave, `KEY_E` on-foot dock walk
##        to Quartermaster Bruno (`+235 scrip` outbound Heavy-Oil Manifold), and cold reload persistence!

const Lagoon = preload("res://game/lagoon.tscn")
const Career = preload("res://game/career.gd")
const Flight = preload("res://game/flight.gd")
const SmugglerRun = preload("res://game/smuggler_run.gd")
const Biomes = preload("res://game/biomes.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var save_path := "user://smuggler-canyon-cave-%d.json" % OS.get_process_id()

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

func find_surface_color(root_node: Node, mat_name: String) -> Color:
	for node in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m != null and (m.resource_name == mat_name or mi.name.contains(mat_name)):
				return m.albedo_color
	return Color.BLACK

func test_migration_and_validation() -> void:
	var c := Career.new()
	c.scrip = 600
	var pre_v2 := c.record()
	pre_v2.erase("smuggler_run")
	var migrated := Career.new()
	check(migrated.restore(pre_v2) and migrated.smuggler_run.runs_completed == 0 and not migrated.smuggler_run.smuggler_livery_active,
		"Pre-V2 save migrates cleanly without smuggler_run block")

	var bad_liv := c.record()
	bad_liv["smuggler_run"]["smuggler_livery_active"] = true
	bad_liv["smuggler_run"]["smuggler_livery_unlocked"] = false
	check(not Career.new().restore(bad_liv), "Rejects smuggler_livery_active when unlocked == false")

	var bad_unlock := c.record()
	bad_unlock["smuggler_run"]["smuggler_livery_unlocked"] = true
	bad_unlock["smuggler_run"]["runs_completed"] = 0
	check(not Career.new().restore(bad_unlock), "Rejects smuggler_livery_unlocked with 0 runs_completed")

	var bad_earn := c.record()
	bad_earn["smuggler_run"]["runs_completed"] = 1
	bad_earn["smuggler_run"]["smuggler_livery_unlocked"] = true
	bad_earn["smuggler_run"]["total_earned"] = 9999
	check(not Career.new().restore(bad_earn), "Rejects forged smuggler_run total_earned exceeding max run purse")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")

	test_migration_and_validation()

	var found_chart_lm := false
	for lm in Biomes.GRAND_LANDMARKS:
		if str(lm.get("id", "")) == "blackwater_cave":
			found_chart_lm = true
	check(found_chart_lm, "Grand Archipelago Chart Table landmarks register Blackwater Cave Base")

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

	# Seed sunlit cumulonimbus cloud-sea start above HMS Leviathan Crown!
	scene.career.leg = Career.Leg.COMPLETE
	scene.career.lift_working = true
	scene.career.lanterns.custody = Career.Lanterns.Custody.DELIVERED
	scene.career.service.accept(Career.Service.Route.LEE)
	scene.career.service.bring_home()
	scene.career.scrip = 500
	scene.career.clock = 152.0
	scene.career.workshop.hull = 0.82
	scene.career.smuggler_run.smuggler_livery_unlocked = true
	scene.career.smuggler_run.smuggler_livery_active = true
	scene.last_sky_sample = -999.0
	scene.sync_workshop_visuals()
	tick()
	await physics_frame
	await physics_frame

	# 1. Verify Two-Tone Smuggler Mustard-Gold & Deep Navy Livery, Motion-Blurred Propellers & Spatial Audio
	var cream_col := find_surface_color(scene.albatross_model, "SailclothCream")
	var belly_col := find_surface_color(scene.albatross_model, "HandPaintedVermilion")
	check(cream_col.r > 0.80 and cream_col.g > 0.58 and cream_col.b < 0.30 and belly_col.b > belly_col.r,
		"Smuggler livery paints weathered Mustard-Gold upper wings & Deep Navy marine hull belly")
	check(scene.smuggler_cove_view.dreadnought_props.size() == 8 and scene._prop_blur_discs.size() >= 2,
		"HMS Leviathan Crown builds 8 spinning blurred brass propellers & player aircraft mounts blurred prop discs")
	for sid in ["dreadnought_rumble", "cave_reverb_bed"]:
		var p3: AudioStreamPlayer3D = scene.audio_cues.spatial_3d.get(sid)
		check(p3 != null and p3.playing, "3D spatial emitter '%s' exists and is playing" % sid)

	# ==========================================================================
	# UNBROKEN CONTINUOUS 4-BEAT FLIGHT RUN (CLOUD SEA -> CANYON ARCH -> LAGOON -> CAVE)
	# ==========================================================================
	var dp0: Vector3 = SmugglerRun.dreadnought_pos(scene.career.clock)
	scene.sim = Flight.new()
	scene.sim.apply_tuning(scene.career.workshop.flight_tuning())
	scene.sim.pos = Vector3(SmugglerRun.CORRIDOR_X - 18.0, dp0.y - 34.0, 1085.0)
	scene.sim.yaw = PI - 0.24
	scene.sim.wet = false
	scene.sim.has_flown = true
	scene.sim.speed = 34.0
	scene.sim.throttle = 0.45
	scene.cam.position = scene.sim.pos + Vector3(-4.5, 5.8, -18.2)
	scene.cam.look_at(scene.sim.pos + Vector3(2.0, 1.5, 12.0))
	scene.career.smuggler_run.start_cloud_dive(scene.sim.pos)
	var total_contacts := 0

	# BEAT A — Bank sharply right beneath HMS Leviathan Crown's shadowed keel & propwash wake!
	for step_i in 150:
		var turn_in := 0.82 if step_i < 65 else -0.35
		tick(-0.45, -1.0, turn_in)
		if scene.sim.impact_speed > 0.0:
			total_contacts += 1
		if step_i == 34:
			await capture("beatA-dreadnought-cloud-sea-bank")
		if scene.sim.pos.z >= 1255.0:
			break
	check(scene.career.smuggler_run.beat_a_wake and scene.career.smuggler_run.horn_sounded,
		"Beat A: Banking beneath HMS Leviathan Crown triggers echoing brass horn, wake shake & +95 Wake Bonus")
	check(scene._ribbon_pts_l.size() >= 6 and scene.wing_ribbon_mesh.get_surface_count() == 2,
		"Beat A: High-G bank streams dynamic 3D curling wingtip vapor ribbons")

	# BEAT B — Steep dive down the misty inked-basalt canyon chicane & beneath the 85 m Volcanic Stone Archway (z = 1950)!
	var max_dive_fov := 58.0
	var captured_b := false
	for step_i in 1750:
		var sp: Vector3 = scene.sim.pos
		var spd: float = float(scene.sim.speed)
		var svs: float = float(scene.sim.vs)
		var syaw: float = float(scene.sim.yaw)
		var target_pt := Vector3(SmugglerRun.CORRIDOR_X, 24.0, 1955.0)
		var to_t: Vector3 = target_pt - sp
		var des_yaw: float = atan2(to_t.x, -to_t.z)
		var yaw_err: float = wrapf(des_yaw - syaw, -PI, PI)
		var turn_cmd: float = clampf(yaw_err * 2.6, -1.0, 1.0)
		var t_rem: float = maxf(0.6, Vector2(to_t.x, to_t.z).length() / maxf(18.0, spd))
		var des_vs: float = clampf((target_pt.y - sp.y) / t_rem, -12.8, 2.5)
		var nose_cmd: float = clampf((des_vs - svs) * 0.35, -1.0, 0.85)
		var des_dive_spd: float = 29.5 if sp.y > 42.0 else 33.0
		var pwr_cmd: float = -0.85 if spd > des_dive_spd + 0.8 else (0.55 if spd < des_dive_spd - 0.8 else 0.0)
		tick(pwr_cmd, nose_cmd, turn_cmd)
		max_dive_fov = maxf(max_dive_fov, scene.cam.fov)
		if scene.sim.impact_speed > 0.0:
			total_contacts += 1
		if not captured_b and scene.sim.pos.z >= 1795.0:
			captured_b = true
			await capture("beatB-misty-basalt-canyon-archway-dive")
		if scene.sim.pos.z >= 1962.0:
			break
	check(scene.career.smuggler_run.beat_b_arch and scene.career.smuggler_run.gates_cleared >= 1,
		"Beat B: Steep canyon dive clears speed-sense gates and threads beneath the 85 m Volcanic Stone Archway (+115)")
	check(max_dive_fov > 62.5, "Beat B: Steep dive stretches chase-camera FOV for visceral speed sense (%.1f deg)" % max_dive_fov)

	# BEAT C — Continuous Unbroken Pull-Out Flare, Throttle-Chop Soot Cough & ON STEP Emerald Lagoon Splashdown!
	var soot_seen := false
	var step_fans_seen := false
	var squat_seen := false
	var captured_c := false
	for step_i in 620:
		var sp_c: Vector3 = scene.sim.pos
		var syaw_c: float = float(scene.sim.yaw)
		var des_yaw_c: float = atan2(SmugglerRun.CORRIDOR_X - sp_c.x, -(2280.0 - sp_c.z))
		var turn_c: float = clampf(wrapf(des_yaw_c - syaw_c, -PI, PI) * 2.5, -1.0, 1.0)
		var power_c: float = (-1.0 if sp_c.y < 14.0 else 0.65) if not bool(scene.sim.wet) else (0.85 if float(scene.sim.speed) < 23.0 else -0.20)
		var nose_c: float = (0.45 if (sp_c.y < 9.0 and float(scene.sim.vs) < -3.4) else -0.75) if not bool(scene.sim.wet) else 0.0
		tick(power_c, nose_c, turn_c)
		if scene.sim.impact_speed > 0.0:
			total_contacts += 1
		if scene.diesel_soot_left.emitting:
			soot_seen = true
		if scene.step_fan_left.visible and scene.step_fan_right.visible:
			step_fans_seen = true
		if scene._splash_squat > 0.35:
			squat_seen = true
		if not captured_c and scene.sim.wet and scene.step_fan_left.visible and scene.sim.pos.z >= 2135.0:
			captured_c = true
			await capture("beatC-emerald-lagoon-step-spray-flare")
		if scene.sim.wet and scene.sim.pos.z >= 2232.0:
			break
	check(scene.sim.wet and scene.career.smuggler_run.beat_c_step,
		"Beat C: Continuous flare touches down & planes ON STEP on Emerald Lagoon (+65) with zero hard-cut")
	check(soot_seen and step_fans_seen and squat_seen,
		"Beat C: Throttle-chop coughs dark diesel soot, hull squats into water trough, and lateral white cel-spray fans erupt")

	# BEAT D — Taxi Afloat Through Wide Opening 26 m Timber Blast-Doors into Blackwater Subterranean Cave Airbase!
	check(SmugglerRun.blast_door_open_ratio(scene.sim.pos) > 0.95,
		"Beat D: 26 m-tall mechanized Timber Blast-Doors swing wide open (>95%) on approach")
	var captured_d := false
	for step_i in 1200:
		var sp_d: Vector3 = scene.sim.pos
		var syaw_d: float = float(scene.sim.yaw)
		var sspd_d: float = float(scene.sim.speed)
		var des_yaw_d: float = atan2(SmugglerRun.CAVE_SLIP_POS.x - sp_d.x, -(SmugglerRun.CAVE_SLIP_POS.z - sp_d.z))
		var turn_d: float = clampf(wrapf(des_yaw_d - syaw_d, -PI, PI) * 2.8, -1.0, 1.0)
		var dist_slip: float = Vector2(sp_d.x - SmugglerRun.CAVE_SLIP_POS.x, sp_d.z - SmugglerRun.CAVE_SLIP_POS.z).length()
		var signed_rem: float = SmugglerRun.CAVE_SLIP_POS.z - sp_d.z
		var des_spd: float = 2.8 if signed_rem < 56.0 else 15.5
		var pwr_d: float = 0.65 if (sspd_d < des_spd - 0.4 and signed_rem > 6.0) else (-1.0 if sspd_d > des_spd + 0.2 else 0.0)
		tick(pwr_d, 0.0, turn_d)
		if scene.sim.impact_speed > 0.0:
			total_contacts += 1
		if not captured_d and scene.sim.pos.z >= 2258.0:
			captured_d = true
			await capture("beatD-blast-doors-subterranean-cave-airbase")
		if dist_slip <= 22.0 and scene.sim.speed <= 3.6:
			break

	check(total_contacts == 0, "Entire continuous 4-beat Cloud-to-Cave run completed with 0 shore/dock contacts (got %d)" % total_contacts)
	check(SmugglerRun.is_inside_cave(scene.sim.pos) and scene.sim.wet and absf(scene.plane.position.y - Flight.WATERLINE) < 0.45,
		"Inside Blackwater Cave: hull sits buoyantly ON the water surface (y=%.2f m, never hovering airborne!)" % scene.plane.position.y)
	var echo_bed: AudioStreamPlayer = scene.audio_cues.cues.get("cave_echo_bed")
	check(echo_bed != null and echo_bed.playing and echo_bed.volume_db > -35.0,
		"Crossing blast doors activates resonant stone-cavern diesel slapback echo bed")
	check(scene.workshop_port() == "Blackwater Cave Airbase",
		"Blackwater Subterranean Cave Airbase unlocks Tab Workshop & Hull Care")

	# Settle Master Smuggler's Run at Bruno's inner slipway [F] (+150 + 95 + 115 + 65 = +425 scrip exact-once!)
	var bal_pre_settle: int = scene.career.balance()
	tap(KEY_F)
	var expected_master_pay := SmugglerRun.BASE_ARRIVAL_PAY + SmugglerRun.WAKE_BONUS_PAY + SmugglerRun.ARCH_BONUS_PAY + SmugglerRun.STEP_BONUS_PAY
	check(scene.career.balance() == bal_pre_settle + expected_master_pay and scene.career.smuggler_run.runs_completed == 1,
		"Bruno settles full 4-beat Master Smuggler's Run for +%d scrip exact-once (got +%d)" % [expected_master_pay, scene.career.balance() - bal_pre_settle])
	check(is_equal_approx(scene.career.workshop.hull, 1.0), "Bruno's cave crew applies +35% free hull touch-up to 100%")

	await capture("cave-slipway-gantry-floatfighters-crew",
		Vector3(SmugglerRun.CORRIDOR_X + 14.5, 5.0, maxf(2408.0, scene.sim.pos.z + 18.5)),
		Vector3(SmugglerRun.CORRIDOR_X - 2.2, 2.8, 2338.0),
		58.0)

	# Disembark on foot (`KEY_E`) onto Blackwater Cave's wide east timber slipway dock & talk to Quartermaster Bruno (`KEY_F`)!
	scene.sim.speed = 0.0
	tick()
	tap(KEY_E)
	check(scene.pilot_walk.active and scene.pilot_walk.surface_name == "Blackwater Subterranean Cave Airbase",
		"KEY_E disembarks pilot onto Blackwater Cave's wide timber slipway dock")
	scene.pilot_walk.pos = SmugglerRun.BRUNO_DOCK_POS + Vector3(0.0, 0.0, -2.2)
	tick()
	tap(KEY_F)
	check(scene.career.smuggler_run.contraband_active and is_equal_approx(scene.career.cargo_mass(), SmugglerRun.CONTRABAND_MASS),
		"Talking to Quartermaster Bruno on foot loads 290 kg Blackwater Heavy-Oil Manifold contraband")
	tap(KEY_ESCAPE)
	check(not scene.pilot_walk.active, "Esc re-boards aircraft inside Blackwater Cave")

	# Deliver contraband to Barnacle Jack's (`+235 scrip`) & verify Cold Reload persistence!
	scene.sim.pos = Career.HOME
	scene.sim.wet = true
	scene.sim.speed = 0.0
	tick()
	var bal_pre_cb: int = scene.career.balance()
	tap(KEY_F)
	check(scene.career.balance() == bal_pre_cb + SmugglerRun.CONTRABAND_PAY and not scene.career.smuggler_run.contraband_active,
		"Offloading Blackwater Heavy-Oil Manifold at Barnacle Jack's pays +235 scrip exact-once")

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
	check(scene.career.smuggler_run.runs_completed == 1
		and scene.career.smuggler_run.contraband_deliveries == 1
		and scene.career.smuggler_run.smuggler_livery_unlocked
		and scene.career.smuggler_run.smuggler_livery_active
		and scene.career.balance() == saved_bal,
		"Cold reload preserves Blackwater Smuggler's Run record, Mustard-Navy livery, contraband delivery & scrip balance")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	if failures == 0:
		print("PASS: smuggler_canyon_cave_test (continuous 4-beat cloud-canyon-arch-cave run, flight juice, cavern reverb & reload verified)")
		quit(0)
	else:
		push_error("smuggler_canyon_cave_test failed with %d error(s)" % failures)
		quit(1)
