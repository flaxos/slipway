extends SceneTree
## Comprehensive Shore Clipping & Land-to-Water Traversal Playtest Suite
## Covers headless verification + native 1280x720 High/Low visual captures across:
##   1. First Light Beach heightfield vs physics collider exactness, Wharf Beach Ramp, Fish Steps & rear berm
##   2. Seamless walk -> wade -> swim -> wade -> dry beach round-trips (front, east flank, west flank, fish steps)
##   3. Swim collision & tangent slide against wharves, pilings, cliffs, built docks, Jack's, Wren's, Far Lantern & Atoll
##   4. Airborne jump ([Space]) off docks into open water + low-dock haul-out ([Space]/[F]) across all hubs
##   5. Player-built KitPiece dock collision (Skiff, Albatross, Swimmer) & Skiff step-ashore onto built docks
##   6. Harbour Skiff head-on & glancing collision + tangential sliding across beaches, docks, rafts & reefs
##   7. Albatross seaplane shoreline & dock grounding stops (zero sand burying)
##   8. Barnacle Jack's -> Living Drydock -> Bent Prop (ground/stairs/balcony) -> Sunbreak Pontoons -> West Beach wade
##   9. Coral Atoll sculpted NE Sand Cay -> Blue Lagoon wade -> swim -> pier haul-out
##  10. Port Orlov, Bellwater & Blackwater step-ashore, on-foot walk & re-board
##  11. Cold save/reload mid-wade, mid-swim, and on Barnacle Jack's Dock
##  12. Golden dusk shoreline verification

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const Slipway = preload("res://game/world/living_slipway.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const RaftLayout = preload("res://game/world/far_lantern_layout.gd")
const AtollReef = preload("res://game/world/atoll_reef.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")
const ShoreContact = preload("res://game/shore_contact.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var checks_run := 0
var capture_dir := ""
var save_path := "user://shore-traversal-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks_run += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step(power := 0.0, nose := 0.0, turn := 0.0, walk := 0.0, walk_turn := 0.0, keys := {}, sprint := false) -> void:
	scene.step_input(DT, {
		"power": power, "nose": nose, "turn": turn,
		"walk": walk, "walk_turn": walk_turn, "sprint": sprint, "keys": keys,
	})

func tap(code: int) -> void:
	step(0.0, 0.0, 0.0, 0.0, 0.0, {code: true})
	step()

func boot(clean_save := true) -> void:
	if clean_save and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func reboot() -> void:
	if scene != null and is_instance_valid(scene):
		root.remove_child(scene)
		scene.queue_free()
	await process_frame
	await process_frame
	await boot(false)

func set_daylight(clk := 112.0) -> void:
	scene.clock = clk
	scene._update_conditions(true)

func frame_cam(look_at_pos: Vector3, cam_pos: Vector3) -> void:
	if capture_dir.is_empty() or scene.cam == null:
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)

func capture(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Native 1280x720 frame " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)

func place_foot(world_pos: Vector3, yaw := 0.0) -> void:
	scene.mode = "foot"
	if scene.skiff != null:
		scene.skiff.seated = false
	var fy: float = scene._walk_floor_query(world_pos, world_pos.y)
	var sy := fy if fy > -100.0 else world_pos.y
	scene.pilot_walk.enter(Vector3(world_pos.x, sy, world_pos.z), yaw, "pontoon", scene._surface_name_at(world_pos), world_pos, Vector2(12000.0, 12000.0), sy, scene.sim.pos)
	step()

func place_swim(world_pos: Vector3, yaw := 0.0) -> void:
	scene.mode = "foot"
	if scene.skiff != null:
		scene.skiff.seated = false
	scene.pilot_walk.enter(world_pos, yaw, "water", "Cove Water", world_pos, Vector2(12000.0, 12000.0), PilotWalk.SWIM_SURFACE_Y, scene.sim.pos)
	scene.pilot_walk.enter_swim(world_pos)
	scene.pilot_walk.yaw = yaw
	step()

func place_skiff(world_pos: Vector3, yaw := 0.0) -> void:
	scene.mode = "boat"
	scene.pilot_walk.active = false
	scene.pilot_walk.visible = true
	scene.skiff.seated = true
	scene.skiff.pos = Vector3(world_pos.x, 0.0, world_pos.z)
	scene.skiff.yaw = yaw
	scene.skiff.speed = 0.0
	scene.skiff.sync_visual(scene.clock, 0.0, 0.0)
	step()

func place_craft(world_pos: Vector3, yaw := 0.0) -> void:
	scene.mode = "craft"
	scene.pilot_walk.exit()
	if scene.skiff != null:
		scene.skiff.seated = false
	scene.sim.pos = Vector3(world_pos.x, 0.9, world_pos.z)
	scene.sim.yaw = yaw
	scene.sim.speed = 0.0
	scene.sim.throttle = 0.0
	scene.sim.wet = true
	scene.sim.on_deck = false
	step()

func steer_walk_to(target: Vector3, max_ticks := 240, sprint := false, stop_dist := 1.2) -> void:
	for _i in max_ticks:
		var delta: Vector3 = target - scene.pilot_walk.pos
		if Vector2(delta.x, delta.z).length() <= stop_dist:
			break
		var want := atan2(delta.x, -delta.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(0.0, 0.0, 0.0, 1.0 if absf(err) < 0.7 else 0.25, clampf(err * 2.8, -1.0, 1.0), {}, sprint)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await boot(true)
	set_daylight(592.0)  # Day 2 bright noon (clock strictly >= 150.0 so autosaves stay monotonic!)

	# =========================================================================
	# 1. FIRST LIGHT BEACH HEIGHTFIELD == PHYSICS COLLIDER == WALKABLE FLOOR
	# =========================================================================
	var fl_probes := [
		["Beach center bowl", Vector2(0.0, 74.0), 1.25],
		["Front foreshore slope", Vector2(8.0, 54.5), FirstLightBay.beach_height_at(8.0, 54.5)],
		["East flank foreshore", Vector2(49.0, 72.0), FirstLightBay.beach_height_at(49.0, 72.0)],
		["West flank foreshore", Vector2(-49.0, 72.0), FirstLightBay.beach_height_at(-49.0, 72.0)],
		["Rear berm bridge (no moat)", Vector2(0.0, 95.0), FirstLightBay.beach_height_at(0.0, 95.0)],
	]
	for pr in fl_probes:
		var lxz: Vector2 = pr[1]
		var exp_y: float = float(pr[2])
		var wp := FirstLightBay.CENTER + Vector3(lxz.x, 0.0, lxz.y)
		var hit: Dictionary = scene.shore.trace(wp + Vector3.UP * 30.0, wp - Vector3.UP * 5.0, ShoreContact.TERRAIN)
		check(not hit.is_empty(), "Beach terrain collider exists at %s" % pr[0])
		if not hit.is_empty():
			var hit_y := float((hit["position"] as Vector3).y)
			check(absf(hit_y - exp_y) <= 0.16, "Beach collider matches heightfield at %s (hit=%.2f vs exp=%.2f)" % [pr[0], hit_y, exp_y])
	check(FirstLightBay.beach_height_at(0.0, 95.0) >= 1.25, "Rear coastal berm eliminates water moat behind beach")

	# Wharf ramp continuity (z=53.5..58.2) & Fish Steps above foreshore
	var prev_ry := FirstLightBay.walkable_floor(FirstLightBay.CENTER + Vector3(0.0, 1.05, 53.0))
	for zi in range(53, 59):
		var ry := FirstLightBay.walkable_floor(FirstLightBay.CENTER + Vector3(0.0, 1.15, float(zi) + 0.5))
		check(ry > 0.9 and absf(ry - prev_ry) <= 0.15, "Old Wharf Beach Ramp smooth at z=%.1f (y=%.2f)" % [float(zi) + 0.5, ry])
		prev_ry = ry
	for st in 5:
		var sz_st := lerpf(57.4, 52.8, float(st) / 4.0)
		var fy_st := FirstLightBay.walkable_floor(FirstLightBay.CENTER + Vector3(11.5, 0.8, sz_st), true)
		var bh_st := FirstLightBay.beach_height_at(11.5, sz_st)
		check(fy_st >= bh_st - 0.02, "Fish step %d sits cleanly above foreshore (step=%.2f, sand=%.2f)" % [st, fy_st, bh_st])

	# Corner step-ashore points must always land on guaranteed dry walkable ground
	for corner in [Vector3(-42.0, 0.0, 48.0), Vector3(42.0, 0.0, 48.0), Vector3(-56.0, 0.0, 68.0)]:
		var sp := FirstLightBay.nearest_step_ashore(FirstLightBay.CENTER + corner, 24.0)
		check(not sp.is_empty(), "Beach corner step-ashore returns spot for %s" % str(corner))
		if not sp.is_empty():
			var sp_p: Vector3 = sp["pos"]
			check(FirstLightBay.walkable_floor(sp_p, false) >= 0.45, "Beach corner step-ashore is dry & walkable (y=%.2f)" % sp_p.y)

	# Daylight capture 01: First Light Beach, Wharf Beach Ramp, Fish Steps & moored Fish Seller
	place_foot(FirstLightBay.CENTER + Vector3(4.0, 1.25, 62.0), 0.15)
	for _i in 10:
		step()
	frame_cam(FirstLightBay.CENTER + Vector3(4.0, 0.8, 54.0), FirstLightBay.CENTER + Vector3(-16.0, 7.5, 36.0))
	await capture("01_first_light_beach_and_steps")

	# =========================================================================
	# 2. SEAMLESS WALK -> WADE -> SWIM -> WADE -> DRY BEACH (4 VECTORS!)
	# =========================================================================
	var vectors := [
		["Front beach", FirstLightBay.CENTER + Vector3(6.0, 1.25, 60.0), 0.0],
		["Fish steps", FirstLightBay.CENTER + Vector3(11.5, 1.25, 60.0), 0.0],
		["NE beach flank", FirstLightBay.CENTER + Vector3(32.0, 1.25, 63.0), 0.55],
		["NW beach flank", FirstLightBay.CENTER + Vector3(-32.0, 1.25, 63.0), -0.55],
	]
	for vi in vectors.size():
		var vspec: Array = vectors[vi]
		var vname: String = str(vspec[0])
		var start_p: Vector3 = vspec[1]
		var out_yaw: float = float(vspec[2])
		place_foot(start_p, out_yaw)
		var saw_wade_out := false
		var saw_swim := false
		var max_dy := 0.0
		var under_sand := false
		var prev_y: float = scene.pilot_walk.pos.y
		for _i in 210:
			step(0.0, 0.0, 0.0, 1.0, 0.0)
			var cur_p: Vector3 = scene.pilot_walk.pos
			max_dy = maxf(max_dy, absf(cur_p.y - prev_y))
			prev_y = cur_p.y
			var loc_p := cur_p - FirstLightBay.CENTER
			var sand_h := FirstLightBay.beach_height_at(loc_p.x, loc_p.z)
			if cur_p.y < sand_h - 0.16:
				under_sand = true
			if scene.pilot_walk.is_wading:
				saw_wade_out = true
				if vi == 0 and not capture_dir.is_empty() and cur_p.y < -0.10 and cur_p.y > -0.35:
					frame_cam(cur_p + Vector3(0.0, 0.85, 0.0), cur_p + Vector3(-5.2, 2.5, -4.4))
					await capture("02_first_light_wading_shallows")
					capture_dir = capture_dir # keep
			if scene.pilot_walk.travel_state == "swim":
				saw_swim = true
				break
		check(saw_wade_out, "%s enters shallow wading before swimming" % vname)
		check(saw_swim, "%s transitions cleanly from wading to swimming" % vname)
		check(not under_sand, "%s never clips underground inside sand while wading out" % vname)
		check(max_dy <= 0.38, "%s has zero vertical teleport pop wading out (max_dy=%.2f)" % [vname, max_dy])
		# Swim slightly further out, then turn 180 deg and swim straight back ashore!
		for _i in 25:
			step(0.0, 0.0, 0.0, 1.0, 0.0)
		scene.pilot_walk.yaw = wrapf(out_yaw + PI, -PI, PI)
		var saw_wade_in := false
		var reached_dry := false
		var under_sand_in := false
		var max_dy_in := 0.0
		prev_y = scene.pilot_walk.pos.y
		for _i in 260:
			step(0.0, 0.0, 0.0, 1.0, 0.0)
			var cur_p: Vector3 = scene.pilot_walk.pos
			max_dy_in = maxf(max_dy_in, absf(cur_p.y - prev_y))
			prev_y = cur_p.y
			var loc_p := cur_p - FirstLightBay.CENTER
			var sand_h := FirstLightBay.beach_height_at(loc_p.x, loc_p.z)
			if cur_p.y < sand_h - 0.18:
				under_sand_in = true
			if scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.is_wading:
				saw_wade_in = true
			if scene.pilot_walk.travel_state == "ground" and cur_p.y >= 1.15:
				reached_dry = true
				break
		check(saw_wade_in, "%s transitions cleanly from swimming to shallow wading on return" % vname)
		check(reached_dry, "%s walks smoothly from wading back onto dry beach (y=%.2f)" % [vname, scene.pilot_walk.pos.y])
		check(not under_sand_in, "%s never clips underground inside sand returning ashore" % vname)
		check(max_dy_in <= 0.38, "%s has zero vertical teleport pop returning ashore (max_dy=%.2f)" % [vname, max_dy_in])

	# =========================================================================
	# 3. SWIM COLLISIONS AGAINST WHARVES, CLIFFS & HUBS (ZERO PENETRATION!)
	# =========================================================================
	# 3a. First Light Old Wharf (x in [-2.3, 2.3], z in [6, 52])
	place_swim(FirstLightBay.CENTER + Vector3(-5.8, -0.35, 30.0), PI * 0.5)  # swim straight east into Old Wharf
	for _i in 90:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	var fl_wharf_lx := float(scene.pilot_walk.pos.x) - FirstLightBay.CENTER.x
	check(fl_wharf_lx <= -2.25, "Swimmer blocked cleanly outside First Light Old Wharf (lx=%.2f <= -2.25)" % fl_wharf_lx)
	frame_cam(scene.pilot_walk.pos + Vector3(1.5, 0.6, 0.0), scene.pilot_walk.pos + Vector3(-4.5, 2.8, -5.5))
	await capture("03_cove_swim_along_wharf")

	# 3b. First Light West Headland basalt cliff
	place_swim(FirstLightBay.CENTER + Vector3(-30.0, -0.35, 16.0), -PI * 0.5)
	for _i in 180:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(not scene.shore.under_terrain(scene.pilot_walk.pos + Vector3.UP * 0.4), "Swimmer cannot swim inside First Light West Headland cliff")

	# 3c. Barnacle Jack's Dock (x in [-12.4, -5.6], z in [-3.7, 15.5])
	place_swim(Vector3(-1.5, -0.35, 6.0), -PI * 0.5)
	for _i in 90:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.pilot_walk.pos.x) >= -5.65, "Swimmer blocked cleanly outside Barnacle Jack's Dock (x=%.2f >= -5.65)" % scene.pilot_walk.pos.x)

	# 3d. Wren's Sea-Cave Pier (X [100.5, 119.5], Z [-347.7, -341.5])
	place_swim(Vector3(109.0, -0.35, -337.5), 0.0)  # swim north into pier
	for _i in 90:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.pilot_walk.pos.z) >= -341.55, "Swimmer blocked cleanly south of Wren's Sea-Cave Pier (z=%.2f >= -341.55)" % scene.pilot_walk.pos.z)

	# 3e. Far Lantern East Barge (Z [-610.3, -587.7])
	place_swim(Vector3(-1165.0, -0.35, -583.5), 0.0)
	for _i in 90:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.pilot_walk.pos.z) >= -588.0, "Swimmer blocked cleanly outside Far Lantern East Barge (z=%.2f >= -588.0)" % scene.pilot_walk.pos.z)

	# =========================================================================
	# 4. JUMPING OFF DOCKS INTO WATER ([SPACE]) & LOW-DOCK HAUL-OUT ([SPACE]/[F])
	# =========================================================================
	var dock_jumps := [
		["First Light Old Wharf", FirstLightBay.CENTER + Vector3(-1.4, FirstLightBay.DECK_Y, 28.0), -PI * 0.5],
		["Barnacle Jack's Dock", Vector3(-6.4, 0.98, 6.0), PI * 0.5],
		["Wren's Sea-Cave Pier", Vector3(109.0, WrensLayout.QUAY_Y, -342.4), PI],
		["Kiln Engine Quay Dock", Vector3(1156.0, KilnLayout.DOCK_Y, -277.8), PI],
		["Far Lantern Wide Berth", Vector3(-1165.0, RaftLayout.DECK_Y, -588.5), PI],
		["Coral Atoll Fish Pier", AtollReef.ATOLL_CENTER + Vector3(49.0, AtollReef.PIER_Y, -26.2), PI],
	]
	for di in dock_jumps.size():
		var dj: Array = dock_jumps[di]
		var dname: String = str(dj[0])
		var dpos: Vector3 = dj[1]
		var dyaw: float = float(dj[2])
		place_foot(dpos, dyaw)
		# Jump forward off the dock edge into open water!
		step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SPACE: true})
		var entered_swim := false
		for _i in 85:
			step(0.0, 0.0, 0.0, 1.0, 0.0)
			if scene.pilot_walk.travel_state == "swim":
				entered_swim = true
				break
		check(entered_swim, "Jumping off %s cleanly splashes into swim" % dname)
		# Turn back toward dock, swim right up to edge, and press [Space] to haul back onto dock!
		scene.pilot_walk.yaw = wrapf(dyaw + PI, -PI, PI)
		for _i in 45:
			step(0.0, 0.0, 0.0, 1.0, 0.0)
		if di == 0:
			frame_cam(scene.pilot_walk.pos + Vector3(1.4, 0.7, 0.0), scene.pilot_walk.pos + Vector3(-4.2, 2.4, -3.5))
			await capture("04_dock_jump_and_haulout")
		var haul: Dictionary = scene._nearest_swim_haulout(scene.pilot_walk.pos, 3.8)
		check(not haul.is_empty(), "Swim haul-out detects %s within reach" % dname)
		tap(KEY_SPACE)
		check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.grounded and scene.pilot_walk.pos.y >= 0.85,
			"Pressing [Space] hauls swimmer cleanly up onto %s (state=%s, y=%.2f)" % [dname, scene.pilot_walk.travel_state, scene.pilot_walk.pos.y])

	# =========================================================================
	# 5. PLAYER-BUILT KITPIECE COLLIDERS & SKIFF STEP-ASHORE ONTO BUILT DOCK
	# =========================================================================
	var built_pos := FirstLightBay.CENTER + Vector3(-4.2, FirstLightBay.DECK_Y, 24.0)
	var built_rec: Dictionary = scene.bay_builder.place_piece("wharf_deck", built_pos, 0.0, true, scene.save)
	check(not built_rec.is_empty(), "Placed player-built Wharf Deck beside Old Wharf")
	await physics_frame
	await physics_frame

	# 5a. Harbour Skiff must collide outside built Wharf Deck (x in [-6.2, -2.2], z in [22.0, 26.0])
	place_skiff(FirstLightBay.CENTER + Vector3(-11.5, 0.0, 24.0), PI * 0.5)
	for _i in 120:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	var sk_built_lx := float(scene.skiff.pos.x) - FirstLightBay.CENTER.x
	check(sk_built_lx <= -6.8, "Skiff collides cleanly outside player-built Wharf Deck (lx=%.2f <= -6.8)" % sk_built_lx)
	frame_cam(built_pos + Vector3(-1.5, 0.5, 0.0), built_pos + Vector3(-10.5, 5.2, -8.5))
	await capture("05_built_dock_skiff_berth")

	# 5b. Pressing [E] from Skiff beside built Wharf Deck must step ashore ONTO the built dock!
	tap(KEY_E)
	check(scene.mode == "foot" and scene.pilot_walk.travel_state == "ground", "Skiff [E] steps ashore cleanly onto built Wharf Deck")
	var dist_to_built := Vector2(scene.pilot_walk.pos.x - built_pos.x, scene.pilot_walk.pos.z - built_pos.z).length()
	check(dist_to_built <= 2.4, "Aviator stepped directly onto built Wharf Deck (dist=%.2f m)" % dist_to_built)

	# 5c. Swimmer cannot clip through built Wharf Deck & can haul onto it
	place_swim(FirstLightBay.CENTER + Vector3(-8.5, -0.35, 24.0), PI * 0.5)
	for _i in 80:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.pilot_walk.pos.x) - FirstLightBay.CENTER.x <= -6.2, "Swimmer blocked outside built Wharf Deck")
	tap(KEY_SPACE)
	check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.pos.y >= 0.95, "Swimmer hauls up onto player-built Wharf Deck")

	# 5d. BayBuilder.ground_support_y must NOT treat underwater wading shallows as dry land!
	var wet_probe := FirstLightBay.CENTER + Vector3(12.0, -0.30, 50.8)
	check(scene.bay_builder.ground_support_y(wet_probe, scene.save) <= -100.0, "BayBuilder rejects underwater wading shallows as dry ground foundation")

	# Remove test piece so bay stays clean for subsequent checks
	scene.bay_builder.deconstruct_piece(str(built_rec["id"]), scene.save, false, true)
	await physics_frame

	# =========================================================================
	# 6. HARBOUR SKIFF SHORE, DOCK & REEF COLLISIONS + TANGENTIAL SLIDING
	# =========================================================================
	# Flush physics server so docked Reef Fish Skiff collider sits cleanly at FISH_SELLER_POS
	await physics_frame
	await physics_frame
	# 6a. Head-on into First Light Beach & docked Reef Fish Skiff (open sand at x=20 & Fish Skiff at x=11.5)
	place_skiff(FirstLightBay.CENTER + Vector3(11.5, 0.0, 36.0), PI)
	for _i in 180:
		step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SHIFT: true}, true)
	var sk_fish_d := Vector2(scene.skiff.pos.x - scene.visitors.FISH_SELLER_POS.x, scene.skiff.pos.z - scene.visitors.FISH_SELLER_POS.z).length()
	check(sk_fish_d >= 2.1, "Harbour Skiff stopped cleanly outside docked Reef Fish Skiff hull (dist=%.2f m)" % sk_fish_d)
	# Also drive head-on into open golden sand east of Fish Skiff (x=20)
	place_skiff(FirstLightBay.CENTER + Vector3(20.0, 0.0, 36.0), PI)
	for _i in 180:
		step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SHIFT: true}, true)
	var sk_loc: Vector3 = scene.skiff.pos - FirstLightBay.CENTER
	var sk_sand_h := FirstLightBay.beach_height_at(sk_loc.x, sk_loc.z)
	check(sk_sand_h <= 0.25 and sk_loc.z <= 55.5, "Skiff stops cleanly at First Light Beach waterline (z=%.2f, sand_h=%.2f)" % [sk_loc.z, sk_sand_h])
	frame_cam(scene.skiff.pos + Vector3(-2.5, 0.5, 3.0), scene.skiff.pos + Vector3(-12.5, 5.2, -9.5))
	await capture("06_skiff_beach_and_wharf_contact")

	# 6a2. Audit Regression Guards:
	# - Jumping toward excluded Atoll Cistern / Bent Prop Cabin / First Light Rear Berm NEVER falls forever or swims indoors!
	place_foot(AtollReef.ATOLL_CENTER + Vector3(58.0, 2.05, -49.5), 0.0)  # facing north into Cistern Cottage
	tap(KEY_SPACE)
	for _j in 45:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.pos.y >= 1.5,
		"Airborne jump toward Coral Atoll Cistern never falls infinitely (state=%s, y=%.2f)" % [scene.pilot_walk.travel_state, scene.pilot_walk.pos.y])
	place_foot(Vector3(-23.5, 1.16, -7.5), PI * 0.5)  # facing east into Bent Prop ground cabin
	tap(KEY_SPACE)
	for _j in 45:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.pos.y >= 0.8,
		"Airborne jump toward Bent Prop Cabin never clips into indoor swim (state=%s, y=%.2f)" % [scene.pilot_walk.travel_state, scene.pilot_walk.pos.y])
	# - Jumping onto flush/low-rise solids (First Light rear berm, Living Drydock cradle, Far Lantern lip release) NEVER falls infinitely!
	place_foot(FirstLightBay.CENTER + Vector3(0.0, 1.50, 95.5), PI)  # facing south into First Light rear berm
	step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SPACE: true})
	for _j in 65:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.grounded and scene.pilot_walk.pos.y >= 0.8,
		"Airborne jump south into First Light rear berm stays grounded (state=%s, grounded=%s, y=%.2f)" % [scene.pilot_walk.travel_state, str(scene.pilot_walk.grounded), scene.pilot_walk.pos.y])
	place_foot(Vector3(-14.5, 1.15, 31.5), 0.0)  # valid Drydock south apron facing north into excluded cradle
	step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SPACE: true})
	for _j in 65:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.grounded and scene.pilot_walk.pos.y >= 0.8,
		"Airborne jump onto Living Drydock cradle stays grounded (state=%s, grounded=%s, y=%.2f)" % [scene.pilot_walk.travel_state, str(scene.pilot_walk.grounded), scene.pilot_walk.pos.y])
	place_foot(Vector3(-1165.0, RaftLayout.DECK_Y, -588.15), PI)  # tiny hop onto Far Lantern 0.3m lip then release W
	step(0.0, 0.0, 0.0, 1.0, 0.0, {KEY_SPACE: true})
	for _j in 5:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	for _j in 65:
		step(0.0, 0.0, 0.0, 0.0, 0.0)
	check(scene.pilot_walk.pos.y >= -0.6 and (scene.pilot_walk.grounded or scene.pilot_walk.travel_state == "swim"),
		"Releasing W on flush Far Lantern barge lip never falls infinitely (state=%s, grounded=%s, y=%.2f)" % [scene.pilot_walk.travel_state, str(scene.pilot_walk.grounded), scene.pilot_walk.pos.y])
	# - On-foot SOLIDS collision blocks RustedFuelShed & wading beside Old Wharf NEVER pops +1.4m up onto deck!
	place_foot(FirstLightBay.CENTER + Vector3(19.0, FirstLightBay.BEACH_Y, 66.0), PI * 0.5)
	for _r in 55:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.pos.x < FirstLightBay.CENTER.x + 22.8, "On-foot SOLIDS collider blocks walking through RustedFuelShed (lx=%.2f)" % (scene.pilot_walk.pos.x - FirstLightBay.CENTER.x))
	place_foot(FirstLightBay.CENTER + Vector3(3.2, -0.30, 50.8), -PI * 0.5)  # wading west into Old Wharf side
	for _w in 35:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(scene.pilot_walk.pos.y < 0.40, "Wading into Old Wharf side never pops +1.4m onto deck (y=%.2f)" % scene.pilot_walk.pos.y)
	# - Bent Prop 2nd-storey balcony excludes watchtower cabin; Blackwater Cave Docks have solid colliders!
	check(Slipway.walkable_floor_near(Vector3(-19.0, 4.65, -7.5), 4.65) <= -100.0, "Bent Prop 2nd-storey watchtower cabin excluded from balcony floor")
	var bw_dock_hit: Dictionary = scene.shore.boat_motion(Vector3(-765.0, 0.0, 2320.0), Vector3(12.0, 0.0, 0.0), PI * 0.5)
	check(bool(bw_dock_hit.get("hit", false)), "Blackwater Cave Dock blocks boats/swimmers solidly")

	# 6b. Glancing 35-deg slide along First Light Beach curved shoreline
	place_skiff(FirstLightBay.CENTER + Vector3(10.0, 0.0, 48.0), PI - 0.85)
	var gl_x0: float = scene.skiff.pos.x
	for _i in 110:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	var gl_loc: Vector3 = scene.skiff.pos - FirstLightBay.CENTER
	check(float(scene.skiff.pos.x) > gl_x0 + 4.0 and FirstLightBay.beach_height_at(gl_loc.x, gl_loc.z) <= 0.25,
		"Skiff glides tangentially along First Light shoreline without burying (dx=%.2f, sand_h=%.2f)" % [scene.skiff.pos.x - gl_x0, FirstLightBay.beach_height_at(gl_loc.x, gl_loc.z)])

	# 6c. Skiff into Barnacle Jack's Dock, Living Drydock, Bent Prop & Sunbreak West Beach
	place_skiff(Vector3(0.0, 0.0, 6.0), -PI * 0.5)
	for _i in 120:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.skiff.pos.x) >= -5.6, "Skiff stopped cleanly outside Barnacle Jack's Dock (x=%.2f)" % scene.skiff.pos.x)

	place_skiff(Vector3(-1.0, 0.0, 23.0), -PI * 0.5)
	for _i in 120:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.skiff.pos.x) >= -5.8, "Skiff stopped cleanly outside Living Floating Drydock (x=%.2f)" % scene.skiff.pos.x)

	place_skiff(Vector3(-50.0, 0.0, 46.0), -0.65)
	for _i in 160:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(Slipway.sunbreak_west_beach_height(scene.skiff.pos.x, scene.skiff.pos.z) <= 0.30,
		"Skiff stopped cleanly at Sunbreak West Beach waterline (h=%.2f)" % Slipway.sunbreak_west_beach_height(scene.skiff.pos.x, scene.skiff.pos.z))

	# 6d. Skiff into Wren's Sea-Cave Pier
	place_skiff(Vector3(109.0, 0.0, -334.0), 0.0)
	for _i in 120:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.skiff.pos.z) >= -341.4, "Skiff stopped cleanly south of Wren's Sea-Cave Pier (z=%.2f)" % scene.skiff.pos.z)

	# 6e. Far Lantern Second Pontoon collider toggles off when unbuilt, on when built!
	place_skiff(Vector3(-1115.0, 0.0, -603.0), -PI * 0.5)
	for _i in 95:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.skiff.pos.x) < -1124.0, "Far Lantern unbuilt 2nd pontoon site is passable water (x=%.2f)" % scene.skiff.pos.x)
	scene.save.hub_states["far_lantern"]["second_pontoon"] = true
	scene._sync_world_views(DT)
	await physics_frame
	place_skiff(Vector3(-1112.0, 0.0, -603.0), -PI * 0.5)
	for _i in 110:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	check(float(scene.skiff.pos.x) >= -1120.2, "Far Lantern built 2nd pontoon blocks Skiff solidly (x=%.2f >= -1120.2)" % scene.skiff.pos.x)
	scene.save.hub_states["far_lantern"]["second_pontoon"] = false
	scene._sync_world_views(DT)

	# 6f. Skiff into Coral Atoll NE Sand Cay & Fish Pier
	place_skiff(AtollReef.ATOLL_CENTER + Vector3(68.0, 0.0, -24.0), 0.0)
	for _i in 150:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
	var at_loc: Vector3 = scene.skiff.pos - AtollReef.ATOLL_CENTER
	check(AtollReef.cay_height_at(at_loc.x, at_loc.z) <= 0.30,
		"Skiff stops cleanly at Coral Atoll sculpted NE Sand Cay waterline (h=%.2f)" % AtollReef.cay_height_at(at_loc.x, at_loc.z))

	# =========================================================================
	# 7. ALBATROSS SEAPLANE SHORELINE & DOCK GROUNDING (ZERO SAND BURYING!)
	# =========================================================================
	place_craft(FirstLightBay.CENTER + Vector3(16.0, 0.9, 28.0), PI)
	scene.sim.speed = 11.0
	for _i in 180:
		step(0.55, 0.0, 0.0)
	var al_loc: Vector3 = scene.sim.pos - FirstLightBay.CENTER
	var al_sand_h := FirstLightBay.beach_height_at(al_loc.x, al_loc.z)
	check(al_sand_h <= 0.30 and al_loc.z <= 55.5, "Albatross stops cleanly at First Light sandy shore (z=%.2f, sand_h=%.2f)" % [al_loc.z, al_sand_h])
	frame_cam(scene.sim.pos + Vector3(0.0, 1.2, 2.0), scene.sim.pos + Vector3(-16.0, 6.8, -14.0))
	await capture("07_albatross_shoreline_stop")

	# Albatross into Barnacle Jack's dock
	place_craft(Vector3(6.0, 0.9, 7.0), -PI * 0.5)
	scene.sim.speed = 9.0
	for _i in 120:
		step(0.45, 0.0, 0.0)
	check(float(scene.sim.pos.x) >= -5.6, "Albatross stops cleanly outside Barnacle Jack's Dock (x=%.2f)" % scene.sim.pos.x)

	# =========================================================================
	# 8. BARNACLE JACK'S -> DRYDOCK -> BENT PROP -> SUNBREAK PONTOONS & BEACH
	# =========================================================================
	# Park Albatross back at First Light so E from Skiff at Jack's steps ashore instead of boarding Albatross
	scene.sim.pos = FirstLightBay.MOORING
	scene.sim.speed = 0.0
	place_skiff(Vector3(-2.5, 0.0, -1.0), -PI * 0.5)
	tap(KEY_E)
	check(scene.mode == "foot" and scene.pilot_walk.travel_state == "ground", "Stepped ashore from Skiff onto Barnacle Jack's Dock")
	check(float(scene.pilot_walk.pos.z) >= -3.5 and float(scene.pilot_walk.pos.z) <= 15.2, "Jack's step-ashore lands on actual dock planks (z=%.2f)" % scene.pilot_walk.pos.z)
	var j_start: Vector3 = scene.pilot_walk.pos
	steer_walk_to(Vector3(-9.0, 0.98, 12.0), 180, true, 1.2)
	check(Vector2(scene.pilot_walk.pos.x - j_start.x, scene.pilot_walk.pos.z - j_start.z).length() > 8.0, "Aviator walks freely along Barnacle Jack's Dock")
	# Walk onto Living Floating Drydock
	steer_walk_to(Vector3(-9.5, 1.15, 22.0), 160, true, 1.4)
	check(float(scene.pilot_walk.pos.z) >= 19.5 and scene.pilot_walk.surface_name == "Living Floating Drydock",
		"Aviator walks seamlessly onto Living Floating Drydock (z=%.2f, surf=%s)" % [scene.pilot_walk.pos.z, scene.pilot_walk.surface_name])
	# Walk back north along the east side of Bent Prop gangway (clear of stairs) -> Ground Veranda Deck (must stay at ~1.16 m, NOT snap to 4.65 m balcony!)
	steer_walk_to(Vector3(-15.2, 1.16, 10.0), 180, true, 1.0)
	steer_walk_to(Vector3(-15.2, 1.16, 2.4), 160, true, 1.0)
	steer_walk_to(Vector3(-23.0, 1.16, 2.2), 160, true, 1.2)
	steer_walk_to(Vector3(-23.0, 1.16, -2.0), 160, true, 1.2)
	check(absf(float(scene.pilot_walk.pos.y) - 1.16) <= 0.35, "Bent Prop ground deck stays at ground level without balcony pop (y=%.2f)" % scene.pilot_walk.pos.y)
	# Climb Bent Prop exterior stairs to 2nd-storey open balcony (y=4.65 m!)
	place_foot(Vector3(-17.6, 1.16, 6.4), 0.0)
	steer_walk_to(Vector3(-17.6, 4.65, -0.5), 180, false, 1.0)
	check(float(scene.pilot_walk.pos.y) >= 4.45 and scene.pilot_walk.surface_name == "The Bent Prop · Upper Balcony",
		"Climbed Bent Prop stairs onto 2nd-storey balcony (y=%.2f, surf=%s)" % [scene.pilot_walk.pos.y, scene.pilot_walk.surface_name])
	frame_cam(Vector3(-16.0, 3.0, 10.0), Vector3(12.0, 11.5, 26.0))
	await capture("08_jacks_bent_prop_and_drydock")

	# Verify ALL 4 Sunbreak floating pontoons sit in open water (ZERO sandbar clipping through planks!)
	for pc in [Vector3(-34.0, 0.85, 16.0), Vector3(-47.0, 0.85, 6.0), Vector3(-44.0, 0.85, 31.0), Vector3(-32.0, 0.85, -17.0)]:
		var sand_under := Slipway.sunbreak_west_beach_height(pc.x, pc.z)
		check(sand_under < 0.0, "Sunbreak pontoon %s floats cleanly over water (sand_y=%.2f < 0)" % [str(pc), sand_under])
	# Walk across Sunbreak Rope Bridges -> Pontoon 0 -> Pontoon 1 -> Span 3 -> Sunbreak West Beach -> wade -> swim!
	place_foot(Vector3(-21.5, 1.22, 13.0), -PI * 0.5)
	steer_walk_to(Vector3(-30.0, 1.22, 16.0), 160, true, 1.4)
	steer_walk_to(Vector3(-34.0, 1.22, 12.2), 140, true, 1.4)
	steer_walk_to(Vector3(-43.0, 1.22, 9.0), 160, true, 1.4)
	steer_walk_to(Vector3(-48.0, 1.22, 11.0), 120, true, 1.4)
	steer_walk_to(Vector3(-56.5, 1.55, 16.5), 180, true, 1.2)
	steer_walk_to(Vector3(-59.5, 1.85, 18.0), 140, true, 1.4)
	check(Slipway.sunbreak_beach_walk_floor(scene.pilot_walk.pos, false) >= 1.0,
		"Walked across Sunbreak pontoons & rope bridges onto Sunbreak West Beach (pos=%s)" % str(scene.pilot_walk.pos))
	frame_cam(Vector3(-52.0, 1.6, 15.0), Vector3(-28.0, 11.0, 38.0))
	await capture("09_sunbreak_pontoons_and_beach")

	# Wade north off Sunbreak West Beach into turquoise water -> swim!
	scene.pilot_walk.yaw = 0.25
	var sb_waded := false
	var sb_swam := false
	for _i in 240:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
		if scene.pilot_walk.is_wading:
			sb_waded = true
		if scene.pilot_walk.travel_state == "swim":
			sb_swam = true
			break
	check(sb_waded and sb_swam, "Sunbreak West Beach supports seamless walk -> wade -> swim")

	# =========================================================================
	# 9. CORAL ATOLL SCULPTED NE SAND CAY -> BLUE LAGOON WADE -> SWIM -> PIER
	# =========================================================================
	place_foot(AtollReef.PIER_STEP_POS, 0.0)
	steer_walk_to(AtollReef.ATOLL_CENTER + Vector3(52.0, AtollReef.PIER_Y, -44.0), 180, true, 1.5)
	frame_cam(AtollReef.ATOLL_CENTER + Vector3(52.0, 1.5, -46.0), AtollReef.ATOLL_CENTER + Vector3(24.0, 12.0, -14.0))
	await capture("10_coral_atoll_cay_and_lagoon")
	# Walk east-southeast down sculpted sandy cay foreshore into Blue Lagoon!
	place_foot(AtollReef.ATOLL_CENTER + Vector3(68.0, AtollReef.PIER_Y, -46.0), PI * 0.65)
	var at_waded := false
	var at_swam := false
	for _i in 240:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
		if scene.pilot_walk.is_wading:
			at_waded = true
		if scene.pilot_walk.travel_state == "swim":
			at_swam = true
			break
	check(at_waded and at_swam, "Coral Atoll NE Sand Cay supports seamless walk -> wade -> swim into Blue Lagoon")
	# Turn 180 and wade straight back ashore onto Atoll Cay!
	scene.pilot_walk.yaw = wrapf(scene.pilot_walk.yaw + PI, -PI, PI)
	var at_back := false
	for _i in 220:
		step(0.0, 0.0, 0.0, 1.0, 0.0)
		if scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.pos.y >= 1.2:
			at_back = true
			break
	check(at_back, "Swimmer wades cleanly back ashore onto Coral Atoll NE Sand Cay")

	# =========================================================================
	# 10. PORT ORLOV, BELLWATER & BLACKWATER STEP-ASHORE, WALK & RE-BOARD
	# =========================================================================
	var extra_hubs := [
		["Port Orlov Service Quay", Vector3(-1198.0, 0.9, -1392.0), Vector3(-1210.0, 2.70, -1388.0)],
		["Bellwater Packet Pier", Vector3(-354.0, 0.9, -2352.0), Vector3(-378.0, 1.59, -2352.0)],
		["Blackwater Cave Dock", Vector3(-772.0, 0.9, 2388.0), Vector3(-761.2, 1.18, 2402.0)],
	]
	for eh in extra_hubs:
		var hname: String = str(eh[0])
		var moor_p: Vector3 = eh[1]
		var walk_t: Vector3 = eh[2]
		place_craft(moor_p, 0.0)
		check(scene.can_step_ashore(), "Albatross can step ashore at %s" % hname)
		tap(KEY_E)
		check(scene.mode == "foot" and scene.pilot_walk.travel_state == "ground", "Stepped ashore at %s" % hname)
		steer_walk_to(walk_t, 140, false, 2.2)
		check(Vector2(scene.pilot_walk.pos.x - walk_t.x, scene.pilot_walk.pos.z - walk_t.z).length() <= 3.0,
			"Aviator walks cleanly along %s" % hname)
		check(scene.near_craft(), "Aviator can re-board Albatross from %s" % hname)
		tap(KEY_E)
		check(scene.mode == "craft", "Re-boarded Albatross at %s" % hname)

	# =========================================================================
	# 11. COLD SAVE/RELOAD MID-WADE, MID-SWIM & ON BARNACLE JACK'S DOCK
	# =========================================================================
	# 11a. Mid-wade reload
	var wade_spot := FirstLightBay.CENTER + Vector3(8.0, -0.25, 51.0)
	var wade_exp_y := FirstLightBay.beach_height_at(8.0, 51.0)
	place_foot(wade_spot, 0.4)
	check(scene.pilot_walk.is_wading and absf(scene.pilot_walk.pos.y - wade_exp_y) <= 0.12,
		"Mid-wade setup valid before save (y=%.2f, exp=%.2f)" % [scene.pilot_walk.pos.y, wade_exp_y])
	scene._save_now()
	await reboot()
	check(scene.load_status == "ok" and scene.mode == "foot" and scene.pilot_walk.travel_state == "ground" and scene.pilot_walk.is_wading,
		"Cold reload restores mid-wade cleanly (state=%s, wading=%s, y=%.2f)" % [scene.pilot_walk.travel_state, str(scene.pilot_walk.is_wading), scene.pilot_walk.pos.y])

	# 11b. Mid-swim reload
	place_swim(FirstLightBay.CENTER + Vector3(-16.0, -0.35, 32.0), 1.1)
	scene._save_now()
	await reboot()
	check(scene.load_status == "ok" and scene.mode == "foot" and scene.pilot_walk.travel_state == "swim",
		"Cold reload restores mid-swim directly in swimming state (state=%s)" % scene.pilot_walk.travel_state)

	# 11c. Barnacle Jack's Dock reload
	place_foot(Vector3(-9.0, 0.98, 6.0), 0.0)
	scene._save_now()
	await reboot()
	check(scene.load_status == "ok" and scene.mode == "foot" and scene.pilot_walk.travel_state == "ground" and absf(scene.pilot_walk.pos.y - 0.98) <= 0.15,
		"Cold reload restores Barnacle Jack's Dock cleanly (y=%.2f)" % scene.pilot_walk.pos.y)

	# =========================================================================
	# 12. GOLDEN DUSK SHORELINE VISUAL VERIFICATION
	# =========================================================================
	set_daylight(698.0)
	place_foot(FirstLightBay.CENTER + Vector3(7.0, FirstLightBay.beach_height_at(7.0, 52.8), 52.8), 0.1)
	for _i in 12:
		step()
	frame_cam(FirstLightBay.CENTER + Vector3(4.0, 0.6, 54.0), FirstLightBay.CENTER + Vector3(-18.0, 6.5, 32.0))
	await capture("11_dusk_first_light_shoreline")

	place_foot(Vector3(-9.0, 0.98, 8.0), -0.6)
	for _i in 12:
		step()
	frame_cam(Vector3(-18.0, 2.8, 12.0), Vector3(12.0, 10.5, 28.0))
	await capture("12_dusk_jacks_living_slipway")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures > 0:
		push_error("shore_traversal_and_clipping_test FAILED with %d error(s) out of %d checks" % [failures, checks_run])
		quit(1)
		return
	print("shore_traversal_and_clipping_test OK (%d/%d checks passed)" % [checks_run, checks_run])
	quit(0)
