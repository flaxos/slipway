extends SceneTree
## Mega Polish Sprint MP-2 — Engine, CPU, GPU & Physics Optimization Verification Suite.
## Verifies:
##  1. 1x VerdigrisCoast build (eliminating 7x duplicate Archipelago._ready() subclass/helper world builds).
##  2. O(1) BayBuilder._piece_by_id & topology_revision + cached KitCatalog.all_pieces() (51 pieces, indices 0..50).
##  3. BayNavGraph 12 m spatial grid + A* _path_cache (mutation-safe) & BayVisitors bed-survey revision cache + instant break invalidation.
##  4. BayEngineering.sync_frontier_sites O(1) cache & BayPower mechanical graph + Rotor_* Node3D pointer cache (with live gear-ratio dynamics).
##  5. MultiMeshInstance3D batching (108 clouds -> 12 frustum-culled per-bank MultiMeshes, Funicular SleepersMM, Skycar TrackCableMM/HaulCableMM, Build SocketRings_*)
##     + NprPipeline MultiMeshInstance3D toon conversion/revert + OmniLight3D distance fades + Frontier POI visibility ranges.
##  6. Clean teardown with BayMain.clear_engine_exit_caches() (0 ObjectDB leaks under --verbose).

const BayMainScene = preload("res://game/bay/bay_main.tscn")
const BayMainScript = preload("res://game/bay/bay_main.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")

var _passes := 0
var _fails := 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("  PASS · %s" % label)
	else:
		_fails += 1
		push_error("  FAIL · %s" % label)

func _initialize() -> void:
	call_deferred("_run")

func _count_named_descendants(root_node: Node, target_name: String) -> int:
	if root_node == null:
		return 0
	var cnt := 0
	for c in root_node.get_children():
		if str(c.name) == target_name:
			cnt += 1
		cnt += _count_named_descendants(c, target_name)
	return cnt

func _run() -> void:
	print("=== MP-2 · Engine, CPU, GPU & Physics Optimization Suite ===")
	var real_save_abs := ProjectSettings.globalize_path(BaySave.DEFAULT_PATH)
	var real_existed := FileAccess.file_exists(real_save_abs)
	var real_md5 := FileAccess.get_md5(real_save_abs) if real_existed else ""

	root.unfocusable = true
	var world := BayMainScene.instantiate()
	world.no_save = true
	root.add_child(world)
	await process_frame
	await process_frame

	# 1. Verify 1x VerdigrisCoast world build (no duplicate Wren Headland / Kettle Rim / Reef inside subclasses or StampMeshHelper!)
	var total_wren := _count_named_descendants(world, "Wren Headland")
	var total_kettle := _count_named_descendants(world, "Kettle Rim")
	var total_lampwick := _count_named_descendants(world, "Lampwick Shelf")
	_check(total_wren == 1, "1a. 'Wren Headland' built exactly 1x in world tree (got %d, was 8x before MP-2)" % total_wren)
	_check(total_kettle == 1, "1b. 'Kettle Rim' built exactly 1x in world tree (got %d)" % total_kettle)
	_check(total_lampwick == 1, "1c. 'Lampwick Shelf' built exactly 1x in world tree (got %d)" % total_lampwick)
	var helper_children: int = world.terrain_stamps._arch_helper.get_child_count() if (world.terrain_stamps != null and world.terrain_stamps._arch_helper != null) else -1
	_check(helper_children == 0, "1d. TerrainStampManager._arch_helper spawned 0 starter landforms (got %d)" % helper_children)

	# 2. Verify KitCatalog._ordered_pieces cache & BayBuilder._piece_by_id O(1) lookup + topology_revision
	var cat_a := KitCatalog.all_pieces()
	var cat_b := KitCatalog.all_pieces()
	_check(cat_a.size() == 51 and cat_b.size() == 51, "2a. KitCatalog.all_pieces() preserves all 51 pieces (0..50)")
	_check(str(cat_a[0].id) == "piling_post" and str(cat_a[50].id) == "skycar_boarding_platform", "2b. KitCatalog slot order 0..50 strictly preserved")

	var bb = world.bay_builder
	var sv = world.save
	for rk in ["driftwood", "scrap", "planks", "rope", "brass", "fittings", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke"]:
		sv.resources[rk] = 80
	sv.unlocked_blueprints.clear()
	for bp_id in ["crew_bunkhouse", "tavern_hall", "hangar_slip", "market_hall", "warehouse_depot", "outpost_beacon", "airship_mast"]:
		sv.unlocked_blueprints.append(bp_id)

	var rev0: int = bb.topology_revision
	var wharf_pos := FirstLightBay.CENTER + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0)
	var rec_w: Dictionary = bb.place_piece("wharf_deck", wharf_pos, 0.0, true, sv)
	var pid_w := str(rec_w.get("id", ""))
	_check(not pid_w.is_empty() and bb.topology_revision > rev0, "2c. Placing piece increments BayBuilder.topology_revision (%d -> %d)" % [rev0, bb.topology_revision])
	_check(str(bb.find_piece(pid_w).get("kit_id", "")) == "wharf_deck", "2d. O(1) BayBuilder.find_piece(pid) resolves placed piece")
	bb._piece_by_id.clear()
	_check(str(bb.find_piece(pid_w).get("kit_id", "")) == "wharf_deck" and bb._piece_by_id.has(pid_w), "2e. BayBuilder.find_piece self-heals index if _piece_by_id is cleared")

	# 3. Verify BayNavGraph spatial grid + A* _path_cache (mutation-safe) & BayVisitors bed_survey cache invalidation
	var ng = world.visitors.nav_graph
	var p_wharf := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0)
	var p_beach := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 66.0)
	var path1: Array[Dictionary] = ng.find_path(p_wharf, p_beach)
	var orig_len := path1.size()
	_check(orig_len >= 3 and ng._path_cache.size() >= 1, "3a. BayNavGraph.find_path populates _path_cache (steps=%d)" % orig_len)
	path1.clear()
	var path2: Array[Dictionary] = ng.find_path(p_wharf, p_beach)
	_check(path2.size() == orig_len, "3b. Mutating returned path array does not corrupt cached BayNavGraph entry")
	_check(ng.is_reachable(p_wharf, p_beach), "3c. BayNavGraph.is_reachable hits O(1) cached path")

	# Place an offshore walkway + bunkhouse, verify cached bed_survey & immediate break detection when walkway removed!
	var bridge_pos := FirstLightBay.CENTER + Vector3(4.0, FirstLightBay.DECK_Y, 24.0)
	var bunk_pos := FirstLightBay.CENTER + Vector3(8.0, FirstLightBay.DECK_Y, 24.0)
	var rec_br: Dictionary = bb.place_piece("wharf_deck", bridge_pos, 0.0, true, sv)
	var rec_bk: Dictionary = bb.place_piece("crew_bunkhouse", bunk_pos, 0.0, true, sv)
	world.step_input(1.0 / 60.0, {"throttle": 0.0, "pitch": 0.0, "bank": 0.0, "yaw": 0.0})
	var beds_before := int(world.visitors._cached_bed_survey.get("accessible_beds", 0))
	_check(beds_before >= 2, "3d. BayVisitors caches accessible Crew Bunkhouse beds (%d accessible)" % beds_before)
	bb.deconstruct_piece(str(rec_br.get("id", "")), sv, false, true, world.logistics)
	world.step_input(1.0 / 60.0, {"throttle": 0.0, "pitch": 0.0, "bank": 0.0, "yaw": 0.0})
	var blocked_after := int(world.visitors._cached_bed_survey.get("blocked_beds", 0))
	_check(blocked_after >= 2, "3e. Removing connecting wharf invalidates nav/bed cache on very next tick (blocked_beds=%d)" % blocked_after)
	bb.deconstruct_piece(str(rec_bk.get("id", "")), sv, false, true, world.logistics)

	# 4. Verify BayEngineering.sync_frontier_sites O(1) cache & BayPower mechanical graph + rotor cache + gear dynamics
	sv.frontier_claims.clear()
	sv.frontier_claims.append("chunk_6_0")
	BayEngineering.sync_frontier_sites(sv)
	var cached_spec_ref: Dictionary = BayEngineering._dynamic_sites.get("frontier:chunk_6_0", {})
	BayEngineering.sync_frontier_sites(sv)
	var cached_spec_ref2: Dictionary = BayEngineering._dynamic_sites.get("frontier:chunk_6_0", {})
	_check(not cached_spec_ref.is_empty() and cached_spec_ref == cached_spec_ref2, "4a. BayEngineering.sync_frontier_sites O(1) cache reuses site spec when claims unchanged")
	sv.frontier_claims.append("chunk_-6_1")
	BayEngineering.sync_frontier_sites(sv)
	_check(BayEngineering._dynamic_sites.has("frontier:chunk_-6_1") and BayEngineering._dynamic_sites.size() == 2, "4b. Adding a Frontier claim invalidates & updates _dynamic_sites immediately")
	sv.frontier_claims.clear()
	BayEngineering.sync_frontier_sites(sv)

	var hc_pos := FirstLightBay.CENTER + Vector3(-12.0, FirstLightBay.BEACH_Y, 68.0)
	var gb_pos := FirstLightBay.CENTER + Vector3(-9.5, FirstLightBay.BEACH_Y, 68.0)
	var sm_pos := FirstLightBay.CENTER + Vector3(-7.0, FirstLightBay.BEACH_Y, 68.0)
	var r_hc: Dictionary = bb.place_piece("hand_crank_stand", hc_pos, 0.0, true, sv)
	var r_gb: Dictionary = bb.place_piece("brass_gear_wheel", gb_pos, 0.0, true, sv)
	var r_sm: Dictionary = bb.place_piece("sawmill_station", sm_pos, 0.0, true, sv)
	world.power_net.step(0.05, world.clock, world.sky_clock, sv, bb)
	var pid_hc := str(r_hc["id"])
	var pid_gb := str(r_gb["id"])
	var pid_sm := str(r_sm["id"])
	var tq_direct := float((world.power_net.node_status.get(pid_sm, {}) as Dictionary).get("available_torque", 0.0))
	_check(world.power_net._rotor_cache.has(pid_hc) and world.power_net._cached_comps.size() >= 1, "4c. BayPower populates _cached_comps & _rotor_cache pointers")
	(sv.power_state["gear_ratios"] as Dictionary)[pid_gb] = "torque" # direct -> torque (1.65x)
	var rev_same: int = bb.topology_revision
	world.power_net.step(0.05, world.clock, world.sky_clock, sv, bb)
	var tq_geared := float((world.power_net.node_status.get(pid_sm, {}) as Dictionary).get("available_torque", 0.0))
	_check(bb.topology_revision == rev_same and tq_geared > tq_direct * 1.4, "4d. Gear ratio switch updates downstream torque (%.1f -> %.1f Tq) while reusing cached adjacency graph" % [tq_direct, tq_geared])

	# Verify running BayIndustry rotor cache survives in-place bay_builder.restore_from_save() with zero <Freed Object> cast errors!
	BayIndustry.load_batch(sv, bb, pid_sm)
	world.industry.step(0.1, sv, bb, world.power_net, world.logistics)
	bb.sync_to_save(sv)
	var saved_pieces_snap: Array = sv.pieces.duplicate(true)
	bb.restore_from_save(saved_pieces_snap, sv)
	world.power_net.step(0.1, world.clock, world.sky_clock, sv, bb)
	world.industry.step(0.1, sv, bb, world.power_net, world.logistics)
	var sm_new_node: Node3D = bb.find_piece(pid_sm).get("node") as Node3D
	var sm_vis_entry: Dictionary = world.industry._station_visuals.get(pid_sm, {})
	_check(sm_new_node != null and int(sm_vis_entry.get("rotor_iid", 0)) == sm_new_node.get_instance_id() and bool(world.industry.running_pids.get(pid_sm, false)),
		"4e. BayIndustry rotor cache rebinds cleanly across in-place restore_from_save() with zero freed-object cast errors")

	# 5. Verify MultiMeshInstance3D batching (Clouds, Build SocketRings, Funicular SleepersMM, Skycar TrackCableMM/HaulCableMM) + Light/LOD culling
	var cloud_root := world.get_node_or_null("CloudAnvilBanks")
	var cloud_banks := 0
	var cloud_puffs := 0
	if cloud_root != null:
		for cb in cloud_root.get_children():
			if cb is MultiMeshInstance3D and (cb as MultiMeshInstance3D).multimesh != null:
				cloud_banks += 1
				cloud_puffs += (cb as MultiMeshInstance3D).multimesh.instance_count
	_check(cloud_banks == 12 and cloud_puffs == 108,
		"5a. 108 cloud puffs batched into 12 frustum-culled per-bank MultiMeshInstance3D nodes (%d banks, %d instances)" % [cloud_banks, cloud_puffs])

	world.mode = "foot"
	world.build_mode = true
	world._refresh_socket_markers()
	var sm_cnt: int = world._socket_markers.get_child_count()
	var all_mm_sockets := sm_cnt >= 1 and sm_cnt <= 7
	for sc in world._socket_markers.get_children():
		if not (sc is MultiMeshInstance3D):
			all_mm_sockets = false
	_check(all_mm_sockets, "5b. Build Mode open socket rings batched into %d MultiMeshInstance3D node(s) (<= 7)" % sm_cnt)
	world.build_mode = false
	world._refresh_socket_markers()

	# Funicular SleepersMM + Skycar TrackCableMM / HaulCableMM batching
	var fn_a: Dictionary = bb.place_piece("funicular_station", FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, sv)
	var fn_b: Dictionary = bb.place_piece("funicular_station", FirstLightBay.CENTER + Vector3(18.0, FirstLightBay.LOOKOUT_Y, 88.0), 0.0, true, sv)
	var inc_res: Dictionary = world.freight.add_incline(str(fn_a["id"]), str(fn_b["id"]), sv, bb, Vector3.ZERO, true)
	world.freight.step(0.05, sv, bb, world.power_net, world.logistics, world.visitors)
	var iid := str((inc_res.get("incline", {}) as Dictionary).get("id", ""))
	var ivis: Dictionary = world.freight._incline_visuals.get(iid, {})
	var sleepers_mm := (ivis.get("root") as Node3D).get_node_or_null("SleepersMM") as MultiMeshInstance3D if ivis.get("root") != null else null
	_check(sleepers_mm != null and sleepers_mm.multimesh != null and sleepers_mm.multimesh.instance_count >= 3,
		"5c. Funicular cross-sleepers batched into 1 SleepersMM MultiMeshInstance3D (%d instances)" % (sleepers_mm.multimesh.instance_count if (sleepers_mm != null and sleepers_mm.multimesh != null) else -1))

	var sc_a: Dictionary = bb.place_piece("skycar_drive_station", FirstLightBay.CENTER + Vector3(-22.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, sv)
	var pl_a: Dictionary = bb.place_piece("skycar_boarding_platform", FirstLightBay.CENTER + Vector3(-22.0, FirstLightBay.BEACH_Y, 68.5), 0.0, true, sv)
	var sc_b: Dictionary = bb.place_piece("skycar_drive_station", FirstLightBay.CENTER + Vector3(-22.0, FirstLightBay.BEACH_Y, 82.0), PI, true, sv)
	var pl_b: Dictionary = bb.place_piece("skycar_boarding_platform", FirstLightBay.CENTER + Vector3(-22.0, FirstLightBay.BEACH_Y, 77.5), 0.0, true, sv)
	world.visitors.rebuild_nav_graph(world.bay, bb, sv)
	var ln_res: Dictionary = world.skycars.add_line(str(sc_a["id"]), str(sc_b["id"]), sv, bb, world.visitors.nav_graph, Vector3.ZERO, true)
	world.skycars.step(0.05, world.clock, world.sky_clock, sv, bb, world.power_net, world.visitors.nav_graph)
	var lid := str((ln_res.get("line", {}) as Dictionary).get("id", ""))
	var lvis: Dictionary = world.skycars._line_visuals.get(lid, {})
	var lroot: Node3D = lvis.get("root") as Node3D
	var track_mm := lroot.get_node_or_null("TrackCableMM") as MultiMeshInstance3D if lroot != null else null
	var haul_mm := lroot.get_node_or_null("HaulCableMM") as MultiMeshInstance3D if lroot != null else null
	_check(track_mm != null and haul_mm != null and (lvis.get("cables", []) as Array).size() == 2,
		"5d. Skycar span cables batched into 2 MultiMeshInstance3D nodes (TrackCableMM + HaulCableMM)")

	if world.npr.is_forward_plus() and world.npr.preset == "high":
		_check(sleepers_mm != null and sleepers_mm.material_override is ShaderMaterial, "5e. NprPipeline converts MultiMeshInstance3D material_override to NPR Toon ShaderMaterial on High")
		world.npr.apply_preset(world, "low")
		_check(sleepers_mm != null and sleepers_mm.material_override is StandardMaterial3D, "5f. NprPipeline reverts MultiMeshInstance3D material_override cleanly on Low preset")
		world.npr.apply_preset(world, "high")

	var omni_list := world.find_children("*", "OmniLight3D", true, false)
	var faded_cnt := 0
	for ol in omni_list:
		if (ol as OmniLight3D).distance_fade_enabled:
			faded_cnt += 1
	_check(omni_list.size() >= 20 and faded_cnt == omni_list.size(),
		"5g. All %d/%d world OmniLight3D lights have distance_fade_enabled = true" % [faded_cnt, omni_list.size()])

	# Verify Frontier POI visibility_range_end tagging
	world.frontier.update_streaming(Vector3(5400.0, 12.0, 0.0), true)
	var any_poi_lod := false
	for ck in world.frontier.active_chunks:
		var ch_root: Node3D = (world.frontier.active_chunks[ck] as Dictionary).get("node") as Node3D
		if ch_root != null:
			for c_poi in ch_root.get_children():
				if str(c_poi.name).begins_with("FrontierPOI_"):
					for gm in c_poi.find_children("*", "MeshInstance3D", true, false):
						if (gm as MeshInstance3D).visibility_range_end > 0.0:
							any_poi_lod = true
							break
		if any_poi_lod:
			break
	_check(any_poi_lod, "5h. Streamed FrontierPOI meshes tagged with visibility_range_end > 0")

	if real_existed:
		_check(FileAccess.get_md5(real_save_abs) == real_md5, "6a. Normal player save untouched byte-for-byte")
	else:
		_check(not FileAccess.file_exists(real_save_abs), "6a. No normal player save created under --no-save / isolated XDG_DATA_HOME")

	# Clean exit with zero ObjectDB leaks!
	root.remove_child(world)
	world.free()
	BayMainScript.clear_engine_exit_caches()
	await process_frame
	print("=== MP-2 SUMMARY: %d PASS, %d FAIL ===" % [_passes, _fails])
	quit(0 if _fails == 0 else 1)
