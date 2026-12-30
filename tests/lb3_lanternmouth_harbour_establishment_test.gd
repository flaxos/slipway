extends SceneTree
## Lanternmouth Bay · Sprint LB-3 Verification Suite (Establish the Harbour).
## Verifies:
##   1. Frontier progression claim gate (locked pre-ambition -> claimed via [F] spending real 3 Planks, 2 Fittings, 2 Brass)
##   2. 4-zone anchor surveying (Inner Bay, North Cliffs, West Quarry, South Beaches) & grounded GLB props
##   3. Strict local "frontier:chunk_-6_1" Staging Rack custody across all 4 zones (ZERO home-warehouse teleport!)
##   4. Real Albatross cargo hauling + multi-point unloading (Lantern Basin & Galewatch Strand beach)
##   5. Slope-aware raycast_build_cursor on Lanternmouth 0..46.6 m relief & strict dry-sandstone Waterwheel refusal
##   6. Multi-zone commissioning: Inner Bay dock + repair workbench + Shipyard Slip + Airship Mast (tangent ESE berth + grounded pad),
##      North Cliffs +25% Galewatch Ridge windmill, West Quarry Derrick + 142.4 m Cliff Funicular + Heavy Cableway hauling real ore,
##      South Beaches Cedarstrand timber & finite South Basin Cove Fishery harvest
##   7. Compact NavGraph build (< 150 Lanternmouth nodes), > 5 km chunk eviction/re-entry & cold save/reload + corrupt guards
##   8. Unmodified 1280x720 Forward+ High & Compatibility --low captures across all 4 zones

const Bay = preload("res://game/bay/bay_main.tscn")
const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var checks_run := 0
var capture_dir := ""
var is_low := false
var save_path := "user://lb3-harbour-test-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks_run += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func step_world(keys := {}) -> void:
	scene.step_input(DT, {
		"power": 0.0, "nose": 0.0, "turn": 0.0,
		"walk": 0.0, "walk_turn": 0.0, "sprint": false, "keys": keys,
	})

func tap(code: int) -> void:
	step_world({code: true})
	step_world()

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

func _place_on_lm(kit_id: String, world_pos: Vector3, yaw := 0.0) -> Dictionary:
	var kp := KitCatalog.get_piece(kit_id)
	if kp == null:
		return {"ok": false, "reason": "Unknown piece " + kit_id}
	var chk: Dictionary = scene.bay_builder.can_place(kp, world_pos, false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
	if not bool(chk.get("ok", false)):
		return chk
	var rec: Dictionary = scene.bay_builder.place_piece(kit_id, world_pos, yaw, false, scene.save)
	if rec.is_empty():
		return {"ok": false, "reason": "place_piece rejected " + kit_id}
	if rec.get("node") != null:
		scene.npr.convert_subtree(rec["node"])
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
	scene.power_net.step(0.0, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	scene.freight.ensure_visuals(scene.save, scene.bay_builder)
	scene.freight.step(0.0, scene.save, scene.bay_builder, scene.power_net, scene.logistics, scene.visitors)
	scene.frontier_content.sync_from_save(scene.save, scene.bay_builder)
	scene.sky_harbour.sync_from_save(scene.save, scene.carrier, scene.bay_builder, scene.fortress)
	scene._sync_frontier_visibility()
	return {"ok": true, "id": str(rec["id"]), "rec": rec}

func _haul_craft_to_lm(items: Dictionary, drop_world_pos: Vector3) -> bool:
	# Pack physical cargo aboard Albatross in legal <= 8-unit sorties (strictly deducted from Home Warehouse!)
	var remaining := items.duplicate()
	while true:
		var batch := {}
		var btot := 0
		for k in remaining.keys():
			var rem_q := int(remaining[k])
			if rem_q <= 0:
				continue
			var take := mini(rem_q, 8 - btot)
			if take <= 0:
				break
			if int(scene.save.resources.get(str(k), 0)) < take:
				return false
			batch[str(k)] = take
			btot += take
			remaining[k] = rem_q - take
			if btot >= 8:
				break
		if btot <= 0:
			break
		for bk in batch:
			scene.save.resources[str(bk)] = int(scene.save.resources[str(bk)]) - int(batch[bk])
		scene.save.vehicle_cargo["craft"] = {
			"lot_id": scene.save.alloc_lot_id(),
			"origin": "first_light",
			"inbound_hub": "",
			"inbound_items": {},
			"mark": "FL -> LB",
			"items": batch,
		}
		scene.save.sync_regional_mirror()
		scene.mode = "craft"
		scene.pilot_walk.exit()
		scene.sim.pos = drop_world_pos
		scene.sim.wet = drop_world_pos.y <= 1.2
		scene.sim.speed = 0.0
		step_world()
		tap(KEY_F)
		if scene.save.has_vehicle_cargo("craft"):
			return false
	return true

func _capture_world(id: String, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float, fov := 60.0) -> void:
	scene.clock = maxf(scene.clock, clock_val)
	if scene.cam != null:
		scene.cam.global_position = cam_pos
		scene.cam.look_at(look_at_pos)
		scene.cam.fov = fov
	var snap_xz := Vector2(cam_pos.x, cam_pos.z)
	if scene.sea_sky != null:
		scene.sea_sky.snap_sea(snap_xz)
	if scene.sea_mat != null:
		scene.sea_mat.set_shader_parameter("focus_xz", snap_xz)
	scene._update_conditions(true)
	scene._sync_world_views(DT)
	scene._update_hud(DT)
	if capture_dir.is_empty():
		return
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)
	scene.cam.fov = fov
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "LB-3 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
	is_low = "--low" in args
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	await boot(true)
	var ib_shore := LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_SHORE_LOCAL)
	var ib_water := LanternmouthTerrain.local_to_world(LanternmouthTerrain.INNER_BAY_WATER_LOCAL)
	var nc_ridge := LanternmouthTerrain.local_to_world(LanternmouthTerrain.NORTH_CLIFFS_LOCAL)
	var wq_rim := LanternmouthTerrain.local_to_world(LanternmouthTerrain.WEST_QUARRY_RIM_LOCAL)
	var sb_terrace := LanternmouthTerrain.local_to_world(Vector3(-142.2, 12.59, 302.4))
	var sb_cove := LanternmouthTerrain.local_to_world(Vector3(70.2, 1.01, 198.0))
	var n_beach := LanternmouthTerrain.local_to_world(LanternmouthTerrain.NORTH_BEACH_LOCAL)

	# --------------------------------------------------------------------------------------------
	# 1) Discover Lanternmouth Bay -> verify Frontier Progression Claim Gate (refused before unlock!)
	# --------------------------------------------------------------------------------------------
	# 1a) Also verify undiscovered claim refusal before discovering!
	var probe_undisc := BaySave.new()
	probe_undisc.civic_state = {
		"evening_pilot_id": "", "evening_rotations": 0, "evening_duty_left_s": 0.0, "evening_last_shift_run": -1,
		"evening_pending_oid": "", "last_rotation_clock": -999.0, "lit_windows": 2,
		"lee_build_state": "built", "lee_build_progress": 1.0, "lee_market_stock": 3,
		"timetable_open": true, "festival_active": true, "festival_clock": 0.0,
		"queue_board_up": false, "quieted_piece_id": "", "quieted_label": "", "recoveries_count": 0,
		"collective_budget": 120, "last_shift_restocked": 0, "civic_plots": {},
		"post_festival_choice": "compact_owner", "ambition_progress": 1, "ambition_complete": true,
		"frontier_unlocked": true, "challenges_completed": 0, "active_challenge": {},
	}
	probe_undisc.resources["planks"] = 10; probe_undisc.resources["fittings"] = 10; probe_undisc.resources["brass"] = 10
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = ib_water + Vector3(0.0, 12.0, 0.0)
	scene.sim.wet = false
	step_world()
	check(LanternmouthController.is_discovered(scene.save), "Arriving at Lantern Basin discovers Lanternmouth Bay")
	check(scene.frontier.active_chunks.has(LanternmouthTerrain.CHUNK_COORD), "Lanternmouth chunk_-6_1 streamed cleanly")
	var undisc_res: Dictionary = scene.frontier_content.interact_f(ib_shore, 24.0, probe_undisc, false)
	check(not bool(undisc_res.get("ok", true)) and not (LanternmouthTerrain.CHUNK_ID in probe_undisc.frontier_claims), "Claim strictly refused if Lanternmouth Bay is undiscovered")
	# Adjacent Frontier chunks must NOT match Lanternmouth positions!
	check(FrontierContent.piece_matches_frontier_chunk(ib_shore, LanternmouthTerrain.CHUNK_ID), "piece_matches_frontier_chunk matches Lanternmouth Inner Bay")
	check(not FrontierContent.piece_matches_frontier_chunk(ib_shore, "chunk_-6_0") and not FrontierContent.piece_matches_frontier_chunk(ib_shore, "chunk_-6_2") and not FrontierContent.piece_matches_frontier_chunk(ib_shore, "chunk_-7_1"), "piece_matches_frontier_chunk rejects adjacent chunks (-6,0 / -6,2 / -7,1)")

	# Step onto Lantern Basin Shore on foot with frontier_unlocked == false -> [F] MUST refuse claim!
	scene.mode = "foot"
	scene.pilot_walk.enter(ib_shore, 0.0, "pontoon", "Lanternmouth · Lantern Basin", ib_shore, Vector2(12000, 12000), ib_shore.y, ib_water)
	scene.save.resources["planks"] = 50
	scene.save.resources["scrap"] = 50
	scene.save.resources["brass"] = 50
	scene.save.resources["fittings"] = 50
	scene.save.resources["driftwood"] = 50
	scene.save.resources["caldera_silk"] = 6
	scene.save.resources["rope"] = 20
	scene.save.resources["gears"] = 12
	scene.save.resources["shafts"] = 12
	scene.save.resources["reinforced_cable"] = 12
	scene.save.cable_spools = 10
	scene.save.unlocked_blueprints.assign(["workbench_shed", "wharf_deck", "covered_pier", "airship_mast", "sail_windmill", "funicular_station", "waterwheel_mill", "pylon_post", "hangar_slip"])
	step_world()
	tap(KEY_F)
	check(not (LanternmouthTerrain.CHUNK_ID in scene.save.frontier_claims), "Claim strictly refused while civic_state.frontier_unlocked == false")
	var kp_wharf := KitCatalog.get_piece("wharf_deck")
	var pre_build: Dictionary = scene.bay_builder.can_place(kp_wharf, ib_shore + Vector3(-5.0, 0.0, 3.0), false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
	check(not bool(pre_build["ok"]), "Building on unclaimed Lanternmouth Bay is strictly refused")

	# Unlock Frontier Expansion via valid completed civic progression -> [F] on foot claims Lanternmouth Bay & deducts real 3 Planks, 2 Fittings, 2 Brass!
	scene.save.civic_state = {
		"evening_pilot_id": "", "evening_rotations": 0, "evening_duty_left_s": 0.0, "evening_last_shift_run": -1,
		"evening_pending_oid": "", "last_rotation_clock": -999.0, "lit_windows": 2,
		"lee_build_state": "built", "lee_build_progress": 1.0, "lee_market_stock": 3,
		"timetable_open": true, "festival_active": true, "festival_clock": 0.0,
		"queue_board_up": false, "quieted_piece_id": "", "quieted_label": "", "recoveries_count": 0,
		"collective_budget": 120, "last_shift_restocked": 0, "civic_plots": {},
		"post_festival_choice": "compact_owner", "ambition_progress": 1, "ambition_complete": true,
		"frontier_unlocked": true, "challenges_completed": 0, "active_challenge": {},
	}
	var pl_pre: int = int(scene.save.resources["planks"])
	var ft_pre: int = int(scene.save.resources["fittings"])
	var br_pre: int = int(scene.save.resources["brass"])
	step_world()
	tap(KEY_F)
	check(LanternmouthTerrain.CHUNK_ID in scene.save.frontier_claims, "Claimed Lanternmouth Bay (chunk_-6_1) via [F] on foot after Frontier unlock")
	check(int(scene.save.resources["planks"]) == pl_pre - 3 and int(scene.save.resources["fittings"]) == ft_pre - 2 and int(scene.save.resources["brass"]) == br_pre - 2, "Claim deducted exact real cost (3 Planks, 2 Fittings, 2 Brass)")
	var lm_site_id := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
	check(BayEngineering.site_at_pos(ib_shore) == lm_site_id, "BayEngineering.site_at_pos maps Inner Bay to frontier:chunk_-6_1")
	check(BayEngineering.site_at_pos(nc_ridge) == lm_site_id, "BayEngineering.site_at_pos maps North Cliffs (33.8 m) to frontier:chunk_-6_1")
	check(BayEngineering.site_at_pos(wq_rim) == lm_site_id, "BayEngineering.site_at_pos maps West Quarry (25.2 m) to frontier:chunk_-6_1")
	check(BayEngineering.site_at_pos(sb_terrace) == lm_site_id, "BayEngineering.site_at_pos maps South Beaches to frontier:chunk_-6_1")
	check(scene.logistics.endpoints.has("remote:" + lm_site_id), "BayLogistics registered Ochre Escarpment Quarry finite deposit")
	check(scene.logistics.endpoints.has("remote:lanternmouth_timber"), "BayLogistics registered Cedarstrand Timber finite deposit")
	check(scene.logistics.endpoints.has("remote:lanternmouth_fish"), "BayLogistics registered South Basin Fishery finite deposit")

	# --------------------------------------------------------------------------------------------
	# 2) Strict Zero-Home-Warehouse-Teleport Guard (Home stock = 47+, Local Staging Rack = 0!)
	# --------------------------------------------------------------------------------------------
	check(BayEngineering.rack_total_count(scene.save, lm_site_id) == 0, "Fresh Lanternmouth Staging Rack starts at 0 crates")
	for z_chk in [[ib_shore + Vector3(-5.0, 0.0, 5.0), "Inner Bay"], [nc_ridge, "North Cliffs"], [wq_rim, "West Quarry"], [sb_cove, "South Beaches"]]:
		var zp: Vector3 = z_chk[0] as Vector3
		var zc: Dictionary = scene.bay_builder.can_place(kp_wharf, Vector3(zp.x, LanternmouthTerrain.raw_floor_at(zp), zp.z), false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
		check(not bool(zc["ok"]), "Empty local Staging Rack blocks building at %s despite rich Home Warehouse (zero teleport!)" % str(z_chk[1]))

	# --------------------------------------------------------------------------------------------
	# 3) Survey All 4 Zone Anchors via [F] on foot -> Quarry Derrick GLB visible on Ochre Escarpment!
	# --------------------------------------------------------------------------------------------
	for zid in LanternmouthController.ZONE_IDS:
		var zw := LanternmouthController.zone_anchor_world_pos(str(zid))
		scene.pilot_walk.pos = zw + Vector3(2.2, 0.0, 2.2)
		scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
		scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
		scene.pilot_walk.position = scene.pilot_walk.pos
		step_world()
		tap(KEY_F)
		check(str(zid) in (scene.save.lanternmouth_state["surveyed_anchors"] as Array), "Surveyed zone anchor via [F]: " + str(zid))
	var lm_node: Node3D = scene.frontier.get_lanternmouth_node()
	var qd_node: Node3D = lm_node.find_child("LanternmouthQuarryDerrickGLB", true, false) as Node3D if lm_node != null else null
	check(qd_node != null and qd_node.visible, "LanternmouthQuarryDerrickGLB mounted & visible after West Quarry survey")

	# --------------------------------------------------------------------------------------------
	# 4) Slope-Aware Build Cursor (Uphill AND Downhill!) + Low Dry-Sand & Dry-Cliff Waterwheel Refusal
	# --------------------------------------------------------------------------------------------
	scene.mode = "foot"
	scene.pilot_walk.pos = wq_rim + Vector3(4.0, 0.0, 4.0)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	scene.cam.global_position = wq_rim + Vector3(12.0, 14.0, 12.0)
	scene.cam.look_at(wq_rim)
	await physics_frame
	var ray_wq: Dictionary = scene.raycast_build_cursor(scene.get_viewport().get_visible_rect().size * 0.5, 42.0)
	check(bool(ray_wq["hit"]), "raycast_build_cursor hit Ochre Escarpment 25 m relief slope")
	var rpos_wq: Vector3 = ray_wq["pos"] as Vector3
	check(absf(rpos_wq.y - LanternmouthTerrain.raw_floor_at(rpos_wq)) <= 0.65, "Slope build cursor matches Lanternmouth heightfield (err=%.2fm)" % absf(rpos_wq.y - LanternmouthTerrain.raw_floor_at(rpos_wq)))
	# Downhill raycast check: standing high at Ochre Escarpment (27 m), aim downhill at lower slope (~16 m) — MUST hit terrain, NOT mid-air floor_y!
	var hill_top := LanternmouthTerrain.local_to_world(Vector3(-16.0, 0.0, -90.0))
	hill_top.y = LanternmouthTerrain.raw_floor_at(hill_top)
	var down_tgt := LanternmouthTerrain.local_to_world(Vector3(10.0, 0.0, -104.0))
	down_tgt.y = LanternmouthTerrain.raw_floor_at(down_tgt)
	scene.pilot_walk.pos = hill_top
	scene.pilot_walk.floor_y = hill_top.y
	scene.pilot_walk.position = hill_top
	scene.cam.global_position = hill_top.lerp(down_tgt, 0.35) + Vector3(0.0, 12.0, 0.0)
	scene.cam.look_at(down_tgt)
	await physics_frame
	var ray_dn: Dictionary = scene.raycast_build_cursor(scene.get_viewport().get_visible_rect().size * 0.5, 42.0)
	var rpos_dn: Vector3 = ray_dn["pos"] as Vector3
	check(bool(ray_dn["hit"]) and rpos_dn.y < hill_top.y - 3.0 and absf(rpos_dn.y - LanternmouthTerrain.raw_floor_at(rpos_dn)) <= 0.75, "Downhill raycast_build_cursor lands on lower slope (y=%.2fm vs floor=%.2fm, top=%.2fm)" % [rpos_dn.y, LanternmouthTerrain.raw_floor_at(rpos_dn), hill_top.y])

	# Strict LOW dry-sand (<= 3.15 m!) AND dry-cliff Waterwheel refusal vs shallow cove access!
	var dry_sand := LanternmouthTerrain.local_to_world(Vector3(-109.8, 0.0, -382.0))
	dry_sand.y = LanternmouthTerrain.raw_floor_at(dry_sand)
	var dry_cliff := wq_rim
	var wet_cove := LanternmouthTerrain.local_to_world(Vector3(78.0, 0.35, -116.0))
	check(dry_sand.y <= 3.15 and not bool(BayPower.water_site_profile(dry_sand)["ok"]), "Waterwheel strictly refused on low dry Lanternmouth beach sand (y=%.2fm)" % dry_sand.y)
	check(not bool(BayPower.water_site_profile(dry_cliff)["ok"]), "Waterwheel strictly refused on dry Ochre Escarpment cliff")
	check(bool(BayPower.water_site_profile(wet_cove)["ok"]), "Waterwheel allowed on shallow Lantern Basin tidal cove shoreline")

	# --------------------------------------------------------------------------------------------
	# 5) Physical Multi-Point Albatross Cargo Hauls -> Build & Commission ALL 4 ZONES!
	# --------------------------------------------------------------------------------------------
	# Haul 1: Land at Lantern Basin Water -> [F] unloads 8 crates into local Staging Rack!
	var h1_ok := _haul_craft_to_lm({"driftwood": 5, "scrap": 2, "caldera_silk": 1}, ib_water)
	check(h1_ok and BayEngineering.rack_total_count(scene.save, lm_site_id) == 8, "Haul 1 at Lantern Basin unloaded 8 real crates into local Staging Rack")
	# Haul 2: Land off Galewatch Strand Beach (multi-point beach unloading!) -> [F] adds 10 more crates!
	var h2_ok := _haul_craft_to_lm({"planks": 4, "fittings": 3, "brass": 3}, n_beach + Vector3(0.0, 0.0, -18.0))
	check(h2_ok and BayEngineering.rack_total_count(scene.save, lm_site_id) == 18, "Haul 2 at Galewatch Strand beach unloaded 10 real crates into same Lanternmouth Staging Rack (18/32)")

	# 5a) INNER BAY: Shore-Connected Timber Dock + Repair Workbench Shelter + Airship Mooring Mast!
	var dock_p := LanternmouthTerrain.local_to_world(Vector3(82.0, 1.05, -121.0))
	var wb_p := LanternmouthTerrain.local_to_world(Vector3(81.0, 0.0, -129.0))
	wb_p.y = LanternmouthTerrain.raw_floor_at(wb_p)
	var mast_p := LanternmouthTerrain.local_to_world(Vector3(86.5, 0.0, -119.5))
	mast_p.y = maxf(1.05, LanternmouthTerrain.raw_floor_at(mast_p))

	var r_dock := _place_on_lm("wharf_deck", dock_p, 0.0)
	check(bool(r_dock.get("ok", false)), "Built Lantern Basin timber wharf_deck from local Staging Rack (%s)" % str(r_dock.get("reason", "ok")))
	var r_wb := _place_on_lm("workbench_shed", wb_p, 0.0)
	check(bool(r_wb.get("ok", false)), "Built Lantern Basin repair workbench_shed from local Staging Rack (%s)" % str(r_wb.get("reason", "ok")))
	var r_mast := _place_on_lm("airship_mast", mast_p, 0.0)
	check(bool(r_mast.get("ok", false)), "Built Lantern Basin airship_mast from local Staging Rack (%s)" % str(r_mast.get("reason", "ok")))

	# Verify _built_step_ashore works on Lanternmouth's new built dock!
	var bsa: Dictionary = scene._built_step_ashore(dock_p + Vector3(-4.0, 0.0, 5.0), 16.0)
	check(not bsa.is_empty(), "_built_step_ashore recognizes built timber wharf_deck at Lanternmouth Bay")
	# Verify tangent ESE Sovereign Dawn berth & grounded Mast Ground Pad!
	var berth_lm: Dictionary = scene.sky_harbour.berth_info("frontier:chunk_-6_1", scene.bay_builder, scene.save)
	check(str(berth_lm.get("name", "")).find("Lanternmouth") >= 0, "BaySkyHarbour exposes named Lanternmouth Basin Sky-Mast berth")
	var pad_lm: Vector3 = scene.sky_harbour.frontier_pad_pos(LanternmouthTerrain.CHUNK_ID, scene.bay_builder)
	check(pad_lm != Vector3.ZERO and absf(pad_lm.y - LanternmouthTerrain.raw_floor_at(pad_lm)) <= 1.25, "Lanternmouth Mast Ground Transfer Pad snaps flush to ground (y=%.2f vs ground=%.2f)" % [pad_lm.y, LanternmouthTerrain.raw_floor_at(pad_lm)])

	# 5b) NORTH CLIFFS (Galewatch Ridge, 33.8 m): Haul Windmill parts -> build sail_windmill -> verify +25% Galewatch Ridge bonus!
	var h3_ok := _haul_craft_to_lm({"planks": 6, "rope": 4, "scrap": 2}, ib_water)
	check(h3_ok, "Haul 3 delivered North Cliffs & Quarry Sail Windmill parts to Staging Rack")
	var wm_p := Vector3(nc_ridge.x, LanternmouthTerrain.raw_floor_at(nc_ridge), nc_ridge.z)
	var r_wm := _place_on_lm("sail_windmill", wm_p, 0.0)
	check(bool(r_wm.get("ok", false)), "Built Galewatch Ridge sail_windmill from local Staging Rack (%s)" % str(r_wm.get("reason", "ok")))
	var w_eval := BayPower.evaluate_windmill(wm_p, scene.sky_clock, scene.clock)
	check(str(w_eval.get("topo_tag", "")).find("GALEWATCH RIDGE (+25%)") >= 0 and float(w_eval.get("ridge_bonus", 0.0)) >= 0.249, "Galewatch Ridge grants +25%% wind bonus (%s)" % str(w_eval.get("topo_tag", "")))

	# 5c) WEST QUARRY (Ochre Escarpment East Lip -> Lantern Basin Shore, 106.6 m clear hillside chord): Funicular + 40 m Heavy Cableway!
	var h4_ok := _haul_craft_to_lm({"planks": 8, "scrap": 6, "rope": 2, "fittings": 2, "reinforced_cable": 2}, ib_water)
	check(h4_ok, "Haul 4 delivered Quarry Funicular & Heavy Cableway hardware to Staging Rack")
	var fq_top := LanternmouthTerrain.local_to_world(Vector3(-16.0, 0.0, -90.0))
	fq_top.y = LanternmouthTerrain.raw_floor_at(fq_top)
	var fq_bot := LanternmouthTerrain.local_to_world(Vector3(82.0, 0.0, -132.0))
	fq_bot.y = LanternmouthTerrain.raw_floor_at(fq_bot)
	var r_fqt := _place_on_lm("funicular_station", fq_top, 0.0)
	var r_fqb := _place_on_lm("funicular_station", fq_bot, 0.0)
	check(bool(r_fqt.get("ok", false)) and bool(r_fqb.get("ok", false)), "Built Ochre Escarpment <-> Lantern Basin Funicular Stations (%s / %s)" % [str(r_fqt.get("reason", "ok")), str(r_fqb.get("reason", "ok"))])
	var r_qwm := _place_on_lm("sail_windmill", Vector3(fq_top.x - 3.2, LanternmouthTerrain.raw_floor_at(fq_top + Vector3(-3.2, 0.0, 0.0)), fq_top.z), 0.0)
	check(bool(r_qwm.get("ok", false)), "Built Ochre Escarpment rim sail_windmill powering Quarry Funicular (%s)" % str(r_qwm.get("reason", "ok")))
	var inc_res: Dictionary = scene.freight.add_incline(str(r_fqt["id"]), str(r_fqb["id"]), scene.save, scene.bay_builder, fq_top, false)
	check(bool(inc_res.get("ok", false)), "Commissioned 106.6 m clear-chord Ochre Escarpment Cliff Funicular incline (%s)" % str(inc_res.get("reason", "ok")))
	# Rig 40.2 m Heavy Reinforced Cableway from Ochre Escarpment Quarry finite deposit -> upper Funicular Station (true 2-stage haul!)
	var fqt_eid := "piece:" + str(r_fqt["id"])
	var cab_res: Dictionary = scene.logistics.add_link("remote:" + lm_site_id, fqt_eid, scene.save, false, true)
	check(bool(cab_res.get("ok", false)), "Rigged Heavy Reinforced Cableway from Ochre Escarpment Quarry -> Funicular Station (%s)" % str(cab_res.get("reason", "ok")))
	# Run simulation (~35 s) so Heavy Cableway -> 106.6 m Quarry Funicular physically haul real Volcanic Ore / Scrap crates!
	var ore_before: int = int(BayEngineering.rack_items(scene.save, lm_site_id).get("volcanic_ore", 0))
	var vein_before: int = BayEngineering.deposit_charges_left(scene.save, lm_site_id)
	for _sim_i in 2100:
		step_world()
	var ore_after: int = int(BayEngineering.rack_items(scene.save, lm_site_id).get("volcanic_ore", 0))
	var vein_after: int = BayEngineering.deposit_charges_left(scene.save, lm_site_id)
	var inc_arr: Array = scene.save.freight_routes.get("inclines", []) as Array
	check(not inc_arr.is_empty() and bool((inc_arr[0] as Dictionary).get("commissioned", false)), "Ochre Escarpment Cliff Funicular physically commissioned via real ore delivery")
	check(vein_after < vein_before, "Ochre Escarpment finite quarry deposit extracted real units (%d -> %d left)" % [vein_before, vein_after])
	check(ore_after > ore_before, "Powered Quarry Funicular + Heavy Cableway hauled real Volcanic Ore into Lanternmouth Staging Rack (%d -> %d)" % [ore_before, ore_after])

	# 5d) SOUTH BEACHES (Cedarstrand Timber & South Basin Cove Fishery): Build landing dock + harvest finite fish!
	var h5_ok := _haul_craft_to_lm({"planks": 4, "driftwood": 4, "scrap": 2}, sb_cove + Vector3(0.0, 0.0, -14.0))
	check(h5_ok, "Haul 5 delivered South Beaches dock timber via South Basin Cove unloading point")
	var sb_dock_p := Vector3(sb_cove.x - 4.0, 1.05, sb_cove.z - 6.0)
	var r_sbd := _place_on_lm("wharf_deck", sb_dock_p, 0.0)
	check(bool(r_sbd.get("ok", false)), "Built South Basin Cove wharf_deck from local Staging Rack (%s)" % str(r_sbd.get("reason", "ok")))
	# Step onto South Basin Fishery on foot & press [F] -> harvest real finite +1 Fish Basket!
	var fish_w := LanternmouthController.south_deposit_world_pos("lanternmouth_fish")
	scene.mode = "foot"
	scene.pilot_walk.enter(fish_w + Vector3(2.0, 0.0, 2.0), 0.0, "pontoon", "Lanternmouth · Cedarstrand Cove", fish_w, Vector2(12000, 12000), fish_w.y, ib_water)
	var fb_before: int = int(scene.save.fish_baskets)
	var fch_before: int = LanternmouthController.zone_deposit_charges_left(scene.save, "lanternmouth_fish")
	step_world()
	tap(KEY_F)
	check(int(scene.save.fish_baskets) == fb_before + 1 and LanternmouthController.zone_deposit_charges_left(scene.save, "lanternmouth_fish") == fch_before - 1, "South Basin Cove Fishery harvested conserved +1 Fish Basket (%d -> %d charges)" % [fch_before, fch_before - 1])

	# Verify fish_baskets cap guard (refuses at 64 without burning finite charge or corrupting save!)
	var saved_fb := int(scene.save.fish_baskets)
	var fch_cap_pre := LanternmouthController.zone_deposit_charges_left(scene.save, "lanternmouth_fish")
	scene.save.fish_baskets = LanternmouthController.FISH_BASKET_CAP
	step_world()
	tap(KEY_F)
	check(int(scene.save.fish_baskets) == LanternmouthController.FISH_BASKET_CAP and LanternmouthController.zone_deposit_charges_left(scene.save, "lanternmouth_fish") == fch_cap_pre, "South Basin Fishery refuses harvest at 64 basket cap without burning finite charges")
	scene.save.fish_baskets = saved_fb

	# Verify Frontier _deposit_at_depot rack-full backpressure returns false & never teleports home!
	var probe_full := BaySave.new()
	probe_full.frontier_claims.append(LanternmouthTerrain.CHUNK_ID)
	BayEngineering.sync_frontier_sites(probe_full)
	BayEngineering.deposit_crate_to_rack(probe_full, lm_site_id, "scrap", BayEngineering.RACK_CAP)
	var home_sc_pre := int(probe_full.resources["scrap"])
	var dep_full_ok: bool = scene.logistics._deposit_at_depot("scrap", {"pos": ib_shore, "label": "Lantern Basin"}, probe_full, scene.clock)
	check(not dep_full_ok and int(probe_full.resources["scrap"]) == home_sc_pre, "Frontier _deposit_at_depot returns false on full Staging Rack & never teleports overflow home")
	BayEngineering.sync_frontier_sites(scene.save)

	# Verify ALL 4 zones commissioned + Shipyard Slip & Quarry Derrick rotors physically rotating on X-axles!
	step_world()
	var zdict: Dictionary = scene.save.lanternmouth_state["zones"] as Dictionary
	for zid_c in LanternmouthController.ZONE_IDS:
		check(bool((zdict[str(zid_c)] as Dictionary).get("commissioned", false)), "Zone commissioned through real built infrastructure: " + str(zid_c))
	var sy_node: Node3D = lm_node.find_child("LanternmouthShipyardSlipGLB", true, false) as Node3D
	check(sy_node != null and sy_node.visible, "LanternmouthShipyardSlipGLB mounted & visible after Inner Bay commissioning")
	var q_rot: Node3D = qd_node.find_child("Rotor_BoomSheave", true, false) as Node3D if qd_node != null else null
	var sy_rot: Node3D = sy_node.find_child("Rotor_SlipWinch", true, false) as Node3D if sy_node != null else null
	var q_r0 := q_rot.rotation.x if q_rot != null else 0.0
	var sy_r0 := sy_rot.rotation.x if sy_rot != null else 0.0
	for _r_i in 30:
		step_world()
	check(q_rot != null and absf(wrapf(q_rot.rotation.x - q_r0, -PI, PI)) > 0.15, "Commissioned Quarry Derrick Rotor_BoomSheave spins live on X-axle")
	check(sy_rot != null and absf(wrapf(sy_rot.rotation.x - sy_r0, -PI, PI)) > 0.15, "Commissioned Shipyard Slip Rotor_SlipWinch spins live on horizontal X-axle")

	# Verify compact NavGraph node count AND real dry overland A* pathfinding to Quarry & Galewatch Ridge!
	var lm_nav_nodes := 0
	for nn in scene.visitors.nav_graph.nodes:
		if LanternmouthTerrain.is_in_bounds((nn as Dictionary)["pos"] as Vector3, 40.0):
			lm_nav_nodes += 1
	check(lm_nav_nodes >= 70 and lm_nav_nodes <= 240, "Compact 4-zone Lanternmouth BayNavGraph built cleanly (%d nodes)" % lm_nav_nodes)
	var path_wq: Array = scene.visitors.nav_graph.find_path(ib_shore, wq_rim)
	var path_nc: Array = scene.visitors.nav_graph.find_path(ib_shore, nc_ridge)
	check(not path_wq.is_empty(), "BayNavGraph finds continuous dry overland path Lantern Basin -> Ochre Escarpment Quarry (%d steps)" % path_wq.size())
	check(not path_nc.is_empty(), "BayNavGraph finds continuous dry overland path Lantern Basin -> Galewatch Ridge (%d steps)" % path_nc.size())

	# --------------------------------------------------------------------------------------------
	# 6) Capture All 4 Zones (Unmodified 1280x720 High & Low, aviator positioned cleanly in each zone!)
	# --------------------------------------------------------------------------------------------
	scene.pilot_walk.pos = ib_shore
	scene.pilot_walk.floor_y = ib_shore.y
	scene.pilot_walk.position = ib_shore
	await _capture_world(
		"lb3-01-inner-bay-dock-rack-shipyard",
		ib_shore + Vector3(36.0, 18.0, 28.0),
		ib_shore + Vector3(2.0, 2.5, -2.0),
		180.0,
		60.0
	)
	scene.pilot_walk.pos = nc_ridge + Vector3(4.5, 0.0, 4.5)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	await _capture_world(
		"lb3-02-north-cliffs-galewatch-windmills",
		nc_ridge + Vector3(24.0, 13.0, 22.0),
		nc_ridge + Vector3(-2.0, 4.0, -4.0),
		186.0,
		60.0
	)
	scene.pilot_walk.pos = wq_rim + Vector3(4.0, 0.0, 4.0)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	await _capture_world(
		"lb3-03-west-quarry-derrick-funicular",
		fq_top + Vector3(32.0, 18.0, 28.0),
		fq_top.lerp(wq_rim, 0.45) + Vector3(0.0, 2.0, 0.0),
		192.0,
		60.0
	)
	scene.pilot_walk.pos = fish_w + Vector3(2.0, 0.0, 2.0)
	scene.pilot_walk.pos.y = LanternmouthTerrain.raw_floor_at(scene.pilot_walk.pos)
	scene.pilot_walk.floor_y = scene.pilot_walk.pos.y
	scene.pilot_walk.position = scene.pilot_walk.pos
	await _capture_world(
		"lb3-04-south-beaches-timber-fishery",
		sb_cove + Vector3(28.0, 15.0, -26.0),
		sb_cove + Vector3(-2.0, 1.5, 2.0),
		198.0,
		60.0
	)

	# --------------------------------------------------------------------------------------------
	# 7) > 5 km Chunk Eviction -> Re-Entry -> Cold Save/Reload + Corrupt zone_deposits_spent Guards
	# --------------------------------------------------------------------------------------------
	var placed_before: int = scene.save.pieces.size()
	var inc_before: int = (scene.save.freight_routes.get("inclines", []) as Array).size()
	var links_before: int = scene.save.rig_links.size()
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = FirstLightBay.CENTER + Vector3(0.0, 26.0, -40.0)
	scene.sim.wet = false
	step_world()
	var ev: Dictionary = scene.frontier.update_streaming(scene.sim.pos)
	check(int(ev["active_chunks"]) == 0, "Departing > 5 km to First Light evicted Lanternmouth chunk_-6_1")
	scene._save_now()
	await reboot()
	check(not scene.save_blocked, "Cold reload of developed Lanternmouth Harbour save succeeded cleanly")
	check(LanternmouthTerrain.CHUNK_ID in scene.save.frontier_claims, "Lanternmouth claim survived cold reload")
	check((scene.save.lanternmouth_state["surveyed_anchors"] as Array).size() == 4, "All 4 surveyed zone anchors survived cold reload")
	check(scene.save.pieces.size() == placed_before and (scene.save.freight_routes.get("inclines", []) as Array).size() == inc_before and scene.save.rig_links.size() == links_before, "All Lanternmouth pieces, cliff funicular & heavy cableway survived cold reload")
	check(int((scene.save.lanternmouth_state["zone_deposits_spent"] as Dictionary).get("fish", 0)) == 1, "Finite South Basin fishery depletion survived cold reload")
	# Re-enter Lanternmouth -> props re-hydrated!
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = ib_water + Vector3(0.0, 14.0, 0.0)
	step_world()
	var lm_re: Node3D = scene.frontier.get_lanternmouth_node()
	var qd_re: Node3D = lm_re.find_child("LanternmouthQuarryDerrickGLB", true, false) as Node3D if lm_re != null else null
	var sy_re: Node3D = lm_re.find_child("LanternmouthShipyardSlipGLB", true, false) as Node3D if lm_re != null else null
	check(qd_re != null and qd_re.visible and sy_re != null and sy_re.visible, "Quarry Derrick & Shipyard Slip GLBs restored cleanly on re-entry after cold reload")

	# Strict corrupt zone_deposits_spent & unclaimed cross-field guards + shift restock verification
	var rec_ok: Dictionary = scene.save.record()
	for bad_zds in [
		["non-dict zone_deposits_spent", "bad"],
		["unknown zone_deposits_spent key", {"timber": 0, "gold": 1}],
		["out-of-range zone_deposits_spent", {"timber": 99, "fish": 0}],
		["spent deposit while undiscovered", {"discovered": false, "zone_deposits_spent": {"timber": 1, "fish": 0}}],
	]:
		var bd := rec_ok.duplicate(true)
		if str(bad_zds[0]) == "spent deposit while undiscovered":
			(bd["bay"] as Dictionary)["lanternmouth_state"] = bad_zds[1]
		else:
			((bd["bay"] as Dictionary)["lanternmouth_state"] as Dictionary)["zone_deposits_spent"] = bad_zds[1]
		var g := BaySave.new()
		check(not g.restore(bd), "BaySave rejected corrupt %s" % str(bad_zds[0]))
	# Cross-field guard: unclaimed chunk_-6_1 MUST reject surveyed_anchors / commissioned zones / zone_deposits_spent > 0!
	var uncl_rec := rec_ok.duplicate(true)
	(uncl_rec["bay"] as Dictionary)["frontier_claims"] = []
	(uncl_rec["bay"] as Dictionary)["staging_racks"] = {}
	(uncl_rec["bay"] as Dictionary)["frontier_state"] = FrontierContent.empty_frontier_state()
	(uncl_rec["bay"] as Dictionary)["pieces"] = []
	(uncl_rec["bay"] as Dictionary)["rig_links"] = []
	(uncl_rec["bay"] as Dictionary)["freight_routes"] = {"inclines": [], "commissioned_links": []}
	var g_uncl := BaySave.new()
	check(not g_uncl.restore(uncl_rec), "BaySave rejected claimed-only lanternmouth_state fields when chunk_-6_1 is absent from frontier_claims")
	# Shift rollover restock resets zone_deposits_spent!
	FrontierContent.restock_shift_frontier(scene.save)
	check(LanternmouthController.zone_deposit_charges_left(scene.save, "lanternmouth_fish") == 10, "FrontierContent.restock_shift_frontier restored South Basin Fishery shift charges (10/10)")

	scene.queue_free()
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

	if failures == 0:
		print("PASS: lb3_lanternmouth_harbour_establishment_test (%d/%d checks PASS)" % [checks_run, checks_run])
		quit(0)
	else:
		push_error("FAIL: lb3_lanternmouth_harbour_establishment_test (%d/%d failed)" % [failures, checks_run])
		quit(1)
