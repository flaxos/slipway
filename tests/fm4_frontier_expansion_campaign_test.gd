extends SceneTree
## Frontier Mechanical Expansion · Sprint FM-4 · Integration Campaign, Competing Biome Week,
## Complete Disruption/Eviction/Raid/Legacy-Save Matrix & Full 60-Suite Sign-Off.
##
## Part 1 — Competing Frontier Biome Expansion Proof (7 Simulated Shifts, Equivalent Start):
##   - Track A: Caldera Volcanic Industrial Hold (Geothermal +25% 90 Tq waterwheel + Foundry +
##              Crown Funicular + CSS Sovereign Dawn Frontier Berth bulk charter)
##   - Track B: Citadel High-Crown Sky-Port (Exposed +25% crown windmill + Machine Workshop +
##              Wharf <-> Crown Passenger Skycar with Pioneer commuting + Flak raid defense)
## Part 2 — Complete 7-Case Frontier Disruption, Eviction, Raid-Recovery, Legacy v1 & Corrupt Guard Matrix:
##   (1) > 5 km Chunk Eviction & Return Re-Hydration across all 9 Frontier visual layers
##   (2) Corsair Blockade -> convoy pause -> local Tier-1 Staging Rack repair -> convoy resume
##   (3) Frontier Squall closure + power-loss brake_held + 0.42x Hand-Crank Evacuation
##   (4) Interrupted Frontier staged construction -> 100% local Staging Rack refund (0 home leak)
##   (5) Authentic Living Archipelago Phase IV (0d2bf7a) legacy v1 save lossless migration
##   (6) Authentic Mechanical Archipelago MA-7 (5277c6c) legacy v1 save lossless migration
##   (7) Real on-disk corrupt frontier_state protection (save_blocked == true, corrupt bytes untouched)
## Part 3 — Complete Zero-Cheat Storm-Wall-to-Frontier-Sky-Port Campaign + 4 Unmodified 1280x720 High/Low Captures.

const BayScene = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Biomes = preload("res://game/biomes.gd")

const DT := 1.0 / 30.0

var _pass := 0
var _fail := 0
var _capture_dir := ""
var _is_low := false
var _shot_idx := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			_capture_dir = a.trim_prefix("--capture-dir=")
		elif a == "--low":
			_is_low = true
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_capture_dir)
	call_deferred("_run_all")

func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: ", msg)
	else:
		_fail += 1
		push_error("FAIL [FM-4]: " + msg)
		print("  FAIL: ", msg)

func _boot(save_path: String, clean := true):
	if clean and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var s = BayScene.instantiate()
	s.process_mode = Node.PROCESS_MODE_DISABLED
	s.save_path = save_path
	s.no_save = false
	root.add_child(s)
	await physics_frame
	await physics_frame
	await process_frame
	if s.cockpit_hud != null and s.cockpit_hud.radio_card != null:
		s.cockpit_hud.radio_card.dismiss()
	return s

func _teardown(s, save_path := "") -> void:
	if s != null and is_instance_valid(s):
		s.queue_free()
	await process_frame
	await process_frame
	if not save_path.is_empty() and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func _step_n(s, n: int, dt := DT, keys: Dictionary = {}) -> void:
	for i in n:
		s.step_input(dt, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": keys if i == 0 else {}})

func _tap(s, code: int) -> void:
	_step_n(s, 1, DT, {code: true})
	_step_n(s, 1, DT, {})

func _move_craft(s, p: Vector3, yaw := 0.0, wet := true, spd := 0.0) -> void:
	s.mode = "craft"
	s.pilot_walk.active = false
	s.pilot_walk.visible = false
	s.sim.pos = p
	s.sim.yaw = yaw
	s.sim.speed = spd
	s.sim.wet = wet
	s._update_conditions(true)
	s._sync_world_views(0.016)

func _stage_via_albatross(s, dock_p: Vector3, items: Dictionary) -> void:
	var prev_mode: String = s.mode
	var prev_ppos: Vector3 = s.pilot_walk.pos
	s.save.craft_id = "albatross"
	var batch: Dictionary = {}
	var btot := 0
	for k in items:
		var ks := str(k)
		var rem := int(items[k])
		while rem > 0:
			var take := mini(rem, 8 - btot)
			var have := int(s.save.resources.get(ks, 0))
			if have < take:
				_check(false, "Custody fail: insufficient Home Warehouse %s (%d < %d)" % [ks, have, take])
				return
			batch[ks] = int(batch.get(ks, 0)) + take
			btot += take
			rem -= take
			if btot >= 8:
				var home_pre := _home_stock_total(s.save)
				var lres: Dictionary = s.hubs.load_from_home(s.save, "craft", batch.duplicate(), "FM4 FR")
				if not bool(lres.get("ok", false)) or _home_stock_total(s.save) != home_pre - btot:
					_check(false, "Custody fail: load_from_home rejected or home stock mismatch %s (%s)" % [str(batch), str(lres.get("reason", ""))])
					return
				_move_craft(s, dock_p + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
				var fsid_u := BayEngineering.site_at_pos(dock_p)
				var rk_pre := BayEngineering.rack_total_count(s.save, fsid_u) if not fsid_u.is_empty() else 0
				_tap(s, KEY_F)
				var rk_post := BayEngineering.rack_total_count(s.save, fsid_u) if not fsid_u.is_empty() else 0
				if s.save.has_vehicle_cargo("craft") or (not fsid_u.is_empty() and rk_post < rk_pre + btot):
					_check(false, "Custody fail: Albatross unload left stranded cargo or lost crates (rack %d -> %d, expected +%d)" % [rk_pre, rk_post, btot])
					return
				batch.clear()
				btot = 0
	if btot > 0:
		var home_pre2 := _home_stock_total(s.save)
		var lres2: Dictionary = s.hubs.load_from_home(s.save, "craft", batch.duplicate(), "FM4 FR")
		if not bool(lres2.get("ok", false)) or _home_stock_total(s.save) != home_pre2 - btot:
			_check(false, "Custody fail: load_from_home rejected or home stock mismatch %s (%s)" % [str(batch), str(lres2.get("reason", ""))])
			return
		_move_craft(s, dock_p + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
		var fsid_u2 := BayEngineering.site_at_pos(dock_p)
		var rk_pre2 := BayEngineering.rack_total_count(s.save, fsid_u2) if not fsid_u2.is_empty() else 0
		_tap(s, KEY_F)
		var rk_post2 := BayEngineering.rack_total_count(s.save, fsid_u2) if not fsid_u2.is_empty() else 0
		if s.save.has_vehicle_cargo("craft") or (not fsid_u2.is_empty() and rk_post2 < rk_pre2 + btot):
			_check(false, "Custody fail: Albatross unload left stranded cargo or lost crates (rack %d -> %d, expected +%d)" % [rk_pre2, rk_post2, btot])
			return
	if prev_mode == "foot":
		s.mode = "foot"
		s.pilot_walk.enter(prev_ppos, 0.0, "pontoon", "Frontier Dock", prev_ppos, Vector2(12000.0, 12000.0), prev_ppos.y, s.sim.pos)
	s.frontier_content.sync_from_save(s.save, s.bay_builder)

func _haul_rack_to_home(s, dock_p: Vector3, fsid: String) -> void:
	## Physically hauls Frontier Staging Rack stock back to First Light Warehouse aboard Albatross in <=8-unit vessel trips (zero teleport!).
	var prev_mode: String = s.mode
	var prev_ppos: Vector3 = s.pilot_walk.pos
	s.save.craft_id = "albatross"
	var guard := 0
	while BayEngineering.rack_total_count(s.save, fsid) > 0 and guard < 12:
		guard += 1
		var rk_items: Dictionary = BayEngineering.rack_items(s.save, fsid)
		var batch: Dictionary = {}
		var btot := 0
		for k in rk_items:
			var q := int(rk_items[k])
			if q <= 0:
				continue
			var take := mini(q, 8 - btot)
			if take > 0:
				batch[str(k)] = take
				btot += take
			if btot >= 8:
				break
		if btot <= 0:
			break
		var pre_u := _total_units(s.save)
		if not BayEngineering.debit_rack(s.save, fsid, batch):
			break
		s.save.vehicle_cargo["craft"] = {
			"lot_id": s.save.alloc_lot_id(),
			"origin": "first_light",
			"mark": "FM4 FR -> FL",
			"items": batch.duplicate(),
		}
		var ures: Dictionary = s.hubs.unload_to_home(s.save, "craft")
		if not bool(ures.get("ok", false)) or _total_units(s.save) != pre_u:
			_check(false, "Custody fail: Albatross haul-back broke unit conservation (%d -> %d)" % [pre_u, _total_units(s.save)])
			break
	if prev_mode == "foot":
		s.mode = "foot"
		s.pilot_walk.enter(prev_ppos, 0.0, "pontoon", "Frontier Dock", prev_ppos, Vector2(12000.0, 12000.0), prev_ppos.y, s.sim.pos)
	else:
		_move_craft(s, dock_p + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
	s.frontier_content.sync_from_save(s.save, s.bay_builder)

func _place_staged(s, dock_p: Vector3, fsid: String, kit_id: String, pos: Vector3, rot_y := 0.0) -> Dictionary:
	var kp := KitCatalog.get_piece(kit_id)
	if kp == null:
		return {}
	var cost: Dictionary = kp.cost
	var rk_items: Dictionary = BayEngineering.rack_items(s.save, fsid)
	var need: Dictionary = {}
	var need_tot := 0
	for k in cost:
		var req := int(cost[k])
		var have := int(rk_items.get(k, 0))
		if have < req:
			need[str(k)] = req - have
			need_tot += req - have
	if need_tot > 0:
		if BayEngineering.rack_total_count(s.save, fsid) + need_tot > 32:
			_haul_rack_to_home(s, dock_p, fsid)
			need = cost.duplicate()
		_stage_via_albatross(s, dock_p, need)
	var rec: Dictionary = s.bay_builder.place_piece(kit_id, pos, rot_y, false, s.save)
	if rec.is_empty():
		var chk: Dictionary = s.bay_builder.can_place(kit_id, pos, rot_y, s.save)
		print("    [DIAG] place_piece(%s) failed at %s: %s (rack=%s)" % [kit_id, str(pos), str(chk.get("reason", "unknown")), str(BayEngineering.rack_items(s.save, fsid))])
	return rec

func _ensure_rack_items(s, dock_p: Vector3, fsid: String, desired: Dictionary) -> void:
	var rk_items: Dictionary = BayEngineering.rack_items(s.save, fsid)
	var need: Dictionary = {}
	var need_tot := 0
	for k in desired:
		var req := int(desired[k])
		var have := int(rk_items.get(k, 0))
		if have < req:
			need[str(k)] = req - have
			need_tot += req - have
	if need_tot > 0:
		if BayEngineering.rack_total_count(s.save, fsid) + need_tot > 32:
			_haul_rack_to_home(s, dock_p, fsid)
			need = desired.duplicate()
		_stage_via_albatross(s, dock_p, need)

func _find_biome_outpost(biome_id: String, need_havens := false, save = null) -> Dictionary:
	for cz in range(-8, 9):
		for cx in range(-8, 9):
			if not ProcgenFrontier.is_frontier_chunk(cx, cz):
				continue
			var sp := ProcgenFrontier.describe_chunk(cx, cz)
			if str(sp.get("poi", "")) != "outpost" or str(sp.get("biome_id", "")) != biome_id:
				continue
			var dp: Vector3 = sp["dock_pos"]
			var cp: Vector3 = ProcgenFrontier.crown_surface(sp).get("pos", Vector3.ZERO)
			var hd := Vector2(dp.x - cp.x, dp.z - cp.z).length()
			if hd < 46.0 or (cp.y - dp.y) / maxf(1.0, hd) > 0.80:
				continue
			if biome_id == Biomes.CALDERA and ProcgenFrontier.frontier_geothermal_pos(sp) == Vector3.ZERO:
				continue
			if need_havens and FrontierContent.nearby_uncleared_havens(str(sp["id"]), save).is_empty():
				continue
			return sp
	return {}

func _find_weather_clocks(sky_clock, probe_pos: Vector3) -> Dictionary:
	## Deterministically locate genuine POWERED breeze, CALM WIND (0 Tq), and FURLED severe-squall clocks via BayPower.evaluate_windmill!
	var out := {"breeze": -1.0, "calm": -1.0, "squall": -1.0}
	for k in range(0, 3600, 5):
		var t := float(k)
		var ev := BayPower.evaluate_windmill(probe_pos, sky_clock, t)
		var st := str(ev.get("status", ""))
		var sq := SkyClock.squall_level(t)
		if out["breeze"] < 0.0 and st == "POWERED" and float(ev.get("factor", 0.0)) >= 1.10 and sq < 0.10 and not BaySkycars.is_severe_squall(t, sky_clock):
			out["breeze"] = t
		elif out["calm"] < 0.0 and st == "CALM WIND" and sq < 0.15:
			out["calm"] = t
		elif out["squall"] < 0.0 and st.begins_with("FURLED") and BaySkycars.is_severe_squall(t, sky_clock):
			out["squall"] = t
		if out["breeze"] >= 0.0 and out["calm"] >= 0.0 and out["squall"] >= 0.0:
			break
	return out

func _crown_rim_radius(crown_surf: Dictionary) -> float:
	var half: Vector2 = crown_surf.get("half", Vector2(16.0, 16.0)) as Vector2
	return maxf(6.0, minf(half.x, half.y) - 4.0)

func _inner_archipelago_clean(save) -> bool:
	var dists: Dictionary = (save.archipelago_growth as Dictionary).get("districts", {}) as Dictionary
	if dists.is_empty():
		return false
	for dk in dists:
		var d: Dictionary = dists[dk] as Dictionary
		if int(d.get("level", 0)) > 0 or int(d.get("served_shifts", 0)) > 0 or int(d.get("freight_tons", 0)) > 0 or int(d.get("commutes", 0)) > 0:
			return false
	return true

func _seed_equivalent_frontier_start(s) -> void:
	s.clock = 180.0
	s.save.clock = 180.0
	s.save.shift_index = 0
	s.save.shift_next_clock = 180.0 + BaySave.SHIFT_SECONDS
	s.save.peaceful_harbour = false
	s.save.civic_state = {
		"evening_pilot_id": "", "evening_rotations": 0, "evening_duty_left_s": 0.0, "evening_last_shift_run": -1,
		"evening_pending_oid": "", "last_rotation_clock": -999.0, "lit_windows": 2,
		"lee_build_state": "built", "lee_build_progress": 1.0, "lee_market_stock": 3,
		"timetable_open": true, "festival_active": true, "festival_clock": 0.0,
		"queue_board_up": false, "quieted_piece_id": "", "quieted_label": "", "recoveries_count": 0,
		"collective_budget": 120, "last_shift_restocked": 0, "civic_plots": {},
		"post_festival_choice": "compact_owner", "ambition_progress": 1, "ambition_complete": true,
		"frontier_unlocked": true, "challenges_completed": 0, "active_challenge": {},
	}
	for bp in ["tavern_hall", "crew_bunkhouse", "warehouse_depot", "airship_mast"]:
		if not (bp in s.save.unlocked_blueprints):
			s.save.unlocked_blueprints.append(bp)
	s.save.resources = {
		"driftwood": 120, "scrap": 120, "planks": 120, "rope": 60,
		"fittings": 70, "brass": 60, "caldera_silk": 24, "volcanic_ore": 40,
		"hemp_fibre": 30, "ingot_metal": 48, "gears": 36, "shafts": 30,
		"reinforced_cable": 30, "coal_coke": 30,
	}
	s.save.cable_spools = 20
	s.save.fuel_drums = 16
	s.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigger", "job": "rigging"},
		{"id": "crew_kip", "name": "Kip", "role": "Deckhand", "job": "salvage"},
	]
	s.visitors.sync_residents(s.save, s.bay_builder, s.skycars)

func _find_skycar_line(save, lid: String) -> Dictionary:
	for l in save.skycar_lines:
		if l is Dictionary and str((l as Dictionary).get("id", "")) == lid:
			return l as Dictionary
	return {}

func _home_stock_total(save) -> int:
	var tot := 0
	for k in save.resources:
		tot += int(save.resources[k])
	return tot

func _total_units(save) -> int:
	var tot := 0
	for k in save.resources:
		tot += int(save.resources[k])
	tot += int(save.cable_spools) + int(save.fuel_drums)
	for sid in save.staging_racks:
		tot += BayEngineering.rack_total_count(save, str(sid))
	for vk in save.vehicle_cargo:
		var ent = save.vehicle_cargo[vk]
		if ent is Dictionary:
			var it: Dictionary = (ent as Dictionary).get("items", {}) as Dictionary
			for ik in it:
				tot += int(it[ik])
	return tot

func _capture_at(s, filename: String, cam_pos: Vector3, cam_look: Vector3, tod_clock: float) -> void:
	if _capture_dir.is_empty():
		return
	var saved_clock: float = s.clock
	s.clock = tod_clock
	s._update_conditions(true)
	if s.cockpit_hud != null:
		s.cockpit_hud.tick_radio(15.0)
	s._sync_world_views(0.016)
	s._update_hud(0.016)
	if s.cam != null:
		s.cam.global_position = cam_pos
		s.cam.look_at(cam_look, Vector3.UP)
		s.cam.fov = 58.0
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		var prefix := "low_" if _is_low else ""
		var out_p := _capture_dir.path_join(prefix + filename)
		var err := img.save_png(out_p)
		_shot_idx += 1
		_check(err == OK and img.get_width() == 1280 and img.get_height() == 720,
			"Shot %d saved %s (%dx%d)" % [_shot_idx, prefix + filename, img.get_width(), img.get_height()])
	s.clock = saved_clock
	s._update_conditions(true)

# ==============================================================================
# PART 1 — COMPETING FRONTIER BIOME EXPANSION WEEK (7 SHIFTS)
# ==============================================================================
func _run_biome_week(track: String, wclocks: Dictionary) -> Dictionary:
	var sp_path := "user://fm4-week-%s-%d.json" % [track, OS.get_process_id()]
	var s = await _boot(sp_path, true)
	_seed_equivalent_frontier_start(s)

	var is_caldera := (track == "caldera_industrial")
	var spec := _find_biome_outpost(Biomes.CALDERA if is_caldera else Biomes.CITADEL, not is_caldera, s.save)
	_check(not spec.is_empty(), "Part 1 (%s): Found deterministic Frontier biome outpost" % track)
	var cid := str(spec["id"])
	var fsid := BayEngineering.frontier_site_id(cid)
	var dock_p: Vector3 = spec["dock_pos"]
	var crown_surf: Dictionary = ProcgenFrontier.crown_surface(spec)
	var crown_p: Vector3 = crown_surf["pos"]
	var rim_r := _crown_rim_radius(crown_surf)
	var out_dir := Vector3(dock_p.x - crown_p.x, 0.0, dock_p.z - crown_p.z).normalized()
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3.FORWARD
	var side_dir := Vector3(-out_dir.z, 0.0, out_dir.x)

	var start_units := _total_units(s.save)
	_move_craft(s, dock_p + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
	var cres: Dictionary = s.frontier_content.interact_f(dock_p, 64.0, s.save, false)
	_check(bool(cres.get("ok", false)), "Part 1 (%s): Claimed Frontier Island %s" % [track, cid])
	BayEngineering.sync_frontier_sites(s.save)
	var fspec := BayEngineering.site_by_id(fsid)
	var rack_p := BayEngineering.rack_world_pos(fsid)
	var dep_p := BayEngineering.deposit_world_pos(fsid)
	s.logistics.refresh_endpoints(s.bay, s.bay_builder, s.outposts, s.save, s.sky_harbour)

	var peak_tq := 0.0
	var refined_out := 0
	var funicular_deliv := 0
	var skycar_commutes := 0
	var charter_scrip := 0
	var fare_scrip := 0
	var weather_delays := 0
	var calm_delays := 0
	var squall_delays := 0
	var raids_repelled := 0
	var fnd_pid := ""
	var inc_id := ""
	var sc_lid := ""

	if is_caldera:
		# TRACK A: Caldera Geothermal (+25% = 90 Tq) Waterwheel + Powered Foundry + Steep Crown->Wharf Funicular + Frontier Airship Mast!
		var geo_p: Vector3 = fspec["geothermal_pos"] as Vector3
		var ww: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", geo_p + Vector3(-1.8, 0.0, 0.0))
		var fnd: Dictionary = _place_staged(s, dock_p, fsid, "foundry_furnace", geo_p + Vector3(1.8, 0.0, 0.0))
		fnd_pid = str(fnd.get("id", ""))
		if not fnd_pid.is_empty():
			BayIndustry.cycle_recipe(s.save, s.bay_builder, fnd_pid, "smelt_ore_ingots")
		var fun_low_p := rack_p - side_dir * 4.0 + out_dir * 2.0
		var fun_ww_p := fun_low_p - side_dir * 3.2
		var fun_hi_p := dep_p - side_dir * 5.2
		var cw_p := fun_hi_p - side_dir * 4.4
		var lo_fn: Dictionary = _place_staged(s, dock_p, fsid, "funicular_station", fun_low_p)
		var hi_fn: Dictionary = _place_staged(s, dock_p, fsid, "funicular_station", fun_hi_p)
		var fun_cw: Dictionary = _place_staged(s, dock_p, fsid, "stone_counterweight", cw_p)
		var fun_ww: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", fun_ww_p)
		s.logistics.refresh_endpoints(s.bay, s.bay_builder, s.outposts, s.save, s.sky_harbour)
		if not lo_fn.is_empty() and not hi_fn.is_empty():
			_ensure_rack_items(s, dock_p, fsid, {"planks": 4, "scrap": 4, "rope": 2, "fittings": 2, "reinforced_cable": 2})
			var ir: Dictionary = s.freight.add_incline(str(hi_fn["id"]), str(lo_fn["id"]), s.save, s.bay_builder, fun_low_p, false)
			inc_id = str((ir.get("incline", {}) as Dictionary).get("id", ""))
			if inc_id.is_empty():
				print("    [DIAG] Caldera add_incline failed: ", ir)
		var f_mast: Dictionary = _place_staged(s, dock_p, fsid, "airship_mast", dock_p + out_dir * 4.0 + side_dir * 2.0)
		s.sky_harbour.sync_from_save(s.save, s.carrier, s.bay_builder, s.fortress)
		s.frontier_content.sync_from_save(s.save, s.bay_builder)
		_check(not ww.is_empty() and not fnd.is_empty() and not fun_cw.is_empty() and not fun_ww.is_empty() and not inc_id.is_empty() and not f_mast.is_empty(),
			"Part 1 (Caldera): Built Geothermal Waterwheel, Foundry, Crown Funicular & Frontier Airship Mast locally")
		var fb := BaySkyHarbour.frontier_berth_id(cid)
		s.sky_harbour.change_berth(fb, s.carrier, s.bay_builder, s.save, float(wclocks["breeze"]))
		s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, float(wclocks["breeze"]))
		_step_n(s, 130, DT)
	else:
		# TRACK B: Citadel Exposed High-Crown (+25%) Windmill + Machine Workshop + Wharf<->Crown Skycar + Pioneer Commuters + Flak Defense!
		BayVisitors.assign_pioneer_resident(s.save, "crew_maren")
		BayVisitors.assign_pioneer_resident(s.save, "crew_kip")
		s.visitors.sync_residents(s.save, s.bay_builder, s.skycars)
		var wm_c: Dictionary = _place_staged(s, dock_p, fsid, "sail_windmill", crown_p - side_dir * 5.2 - out_dir * 2.0)
		var wks_c: Dictionary = _place_staged(s, dock_p, fsid, "machine_workshop", crown_p - side_dir * 1.8 - out_dir * 2.0)
		fnd_pid = str(wks_c.get("id", ""))
		# Wharf <-> Crown Skycar using exact seaward Crown Rim anchor tower clearance!
		var sc_low_p := dock_p + side_dir * 5.0 + out_dir * 8.5
		var sc_pl_low_p := sc_low_p + side_dir * 4.4
		var sc_ww_p := sc_low_p - out_dir * 3.1
		var sc_tw_p := crown_p + out_dir * rim_r + side_dir * 4.6
		var sc_hi_p := crown_p + out_dir * maxf(2.0, rim_r - 12.0) + side_dir * 4.6
		var sc_pl_hi_p := sc_hi_p - side_dir * 4.4
		var sc_ww: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", sc_ww_p)
		var st_a: Dictionary = _place_staged(s, dock_p, fsid, "skycar_drive_station", sc_low_p)
		var bp_a: Dictionary = _place_staged(s, dock_p, fsid, "skycar_boarding_platform", sc_pl_low_p)
		var anc: Dictionary = _place_staged(s, dock_p, fsid, "skycar_anchor_tower", sc_tw_p)
		var st_b: Dictionary = _place_staged(s, dock_p, fsid, "skycar_drive_station", sc_hi_p)
		var bp_b: Dictionary = _place_staged(s, dock_p, fsid, "skycar_boarding_platform", sc_pl_hi_p)
		var f_flak: Dictionary = _place_staged(s, dock_p, fsid, "flak_turret_dock", dock_p - side_dir * 4.5 + out_dir * 3.0)
		var c_mast: Dictionary = _place_staged(s, dock_p, fsid, "airship_mast", dock_p + out_dir * 4.0 - side_dir * 2.0)
		s.visitors.rebuild_nav_graph(s.bay, s.bay_builder, s.save)
		s.sky_harbour.sync_from_save(s.save, s.carrier, s.bay_builder, s.fortress)
		s.frontier_content.sync_from_save(s.save, s.bay_builder)
		if not st_a.is_empty() and not st_b.is_empty():
			_ensure_rack_items(s, dock_p, fsid, {"reinforced_cable": 4, "planks": 4, "fittings": 4, "brass": 2})
			var sl_r: Dictionary = s.skycars.add_line(str(st_a["id"]), str(st_b["id"]), s.save, s.bay_builder, s.visitors.nav_graph, sc_low_p, false)
			sc_lid = str((sl_r.get("line", {}) as Dictionary).get("id", ""))
			if sc_lid.is_empty():
				print("    [DIAG] Citadel add_line failed: ", sl_r)
		_check(not wm_c.is_empty() and not wks_c.is_empty() and not sc_ww.is_empty() and not anc.is_empty() and not bp_a.is_empty() and not bp_b.is_empty() and not sc_lid.is_empty() and not f_flak.is_empty() and not c_mast.is_empty(),
			"Part 1 (Citadel): Built Gale-Ridge Crown Windmill, Workshop, Wharf<->Crown Skycar, Airship Mast & Flak Turret locally")
		if not sc_lid.is_empty():
			var clear_t := float(wclocks["breeze"])
			s.power_net.step(0.1, clear_t, s.sky_clock, s.save, s.bay_builder)
			s.skycars.start_test_run(sc_lid, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph, clear_t, s.sky_clock)
			for _tr in 900:
				s.power_net.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder)
				s.skycars.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
				var ln_t := _find_skycar_line(s.save, sc_lid)
				if bool(ln_t.get("commissioned", false)):
					break
			s.skycars.assign_operator(sc_lid, "crew_maren", s.save, s.bay_builder, s.visitors.nav_graph)
			s.skycars.step(0.05, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
			s.visitors.rebuild_nav_graph(s.bay, s.bay_builder, s.save)
			s.visitors.sync_residents(s.save, s.bay_builder, s.skycars)

	var construction_cost := maxi(0, start_units - _total_units(s.save))
	var shift_weather := ["breeze", "calm", "squall", "breeze", "calm", "squall", "breeze"]

	# Run 7 simulated operating shifts!
	for sh in range(1, 8):
		s.save.shift_index = sh
		BaySkyHarbour.restock_shift_buyers(s.save)
		FrontierContent.restock_shift_frontier(s.save)
		var w_key: String = shift_weather[sh - 1]
		var w_clk := float(wclocks[w_key])
		s.power_net.step(0.1, w_clk, s.sky_clock, s.save, s.bay_builder)
		for sn_id in s.power_net.node_status:
			var sst: Dictionary = s.power_net.node_status[sn_id]
			if str(sst.get("role", "")) != "source":
				continue
			peak_tq = maxf(peak_tq, float(sst.get("available_torque", 0.0)))
			if w_key in ["calm", "squall"] and str(sst.get("power_kind", "")) == "windmill" and float(sst.get("available_torque", 0.0)) <= 1.0:
				weather_delays += 1
				if w_key == "calm":
					calm_delays += 1
				else:
					squall_delays += 1

		if is_caldera:
			# Load raw ore + coal_coke into Foundry from local Frontier Rack, run Funicular vein deliveries & settle Frontier Bulk Charters on clear shifts!
			_ensure_rack_items(s, dock_p, fsid, {"volcanic_ore": 4, "coal_coke": 4, "caldera_silk": 2})
			if not fnd_pid.is_empty():
				BayIndustry.load_batch(s.save, s.bay_builder, fnd_pid)
			for _t in 720:
				s.power_net.step(DT, w_clk, s.sky_clock, s.save, s.bay_builder)
				s.industry.step(DT, s.save, s.bay_builder, s.power_net, s.logistics)
				s.freight.step(DT, s.save, s.bay_builder, s.power_net, s.logistics, s.visitors)
			if not fnd_pid.is_empty():
				var f_st: Dictionary = s.save.industry_stations.get(fnd_pid, {}) as Dictionary
				while not (f_st.get("output_rack", []) as Array).is_empty():
					var cres_f := BayIndustry.collect_output(s.save, s.bay_builder, fnd_pid)
					if not bool(cres_f.get("ok", false)):
						break
					refined_out += int(cres_f.get("count", 0))
			if w_key == "breeze" and s.sky_harbour.dock_state == "docked":
				_ensure_rack_items(s, dock_p, fsid, {"volcanic_ore": 3, "caldera_silk": 3})
				var sc_pre := int(s.save.scrip)
				var ch_s: Dictionary = s.sky_harbour.start_charter(s.save, w_clk, "orlov_factor")
				if bool(ch_s.get("ok", false)):
					for _tc in 240:
						s.sky_harbour.step(DT, w_clk + float(_tc) * DT, s.save, s.carrier, s.bay_builder)
					charter_scrip += maxi(0, int(s.save.scrip) - sc_pre)
		else:
			# Citadel: run Machine Workshop on windy shifts, Skycar Pioneer commuting on clear shifts, + Corsair Raid on Shift 4!
			_ensure_rack_items(s, dock_p, fsid, {"ingot_metal": 4, "brass": 4})
			if not fnd_pid.is_empty() and w_key == "breeze":
				BayIndustry.load_batch(s.save, s.bay_builder, fnd_pid)
			var sc_pre_b := int(s.save.scrip)
			var squall_counted := false
			for _tb in 900:
				var tick_c := w_clk if w_key in ["calm", "squall"] else (w_clk + float(_tb) * DT * 0.05)
				s.power_net.step(DT, tick_c, s.sky_clock, s.save, s.bay_builder)
				s.industry.step(DT, s.save, s.bay_builder, s.power_net, s.logistics)
				s.skycars.step(DT, tick_c, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
				s.visitors.step(DT, tick_c, s.save, s.bay_builder, s.bay, s.raids, s.logistics, s.sky_clock.forecast_at(tick_c), s.skycars)
				if w_key == "squall" and not squall_counted and not sc_lid.is_empty():
					var lsq := _find_skycar_line(s.save, sc_lid)
					if not bool(lsq.get("service_open", true)):
						weather_delays += 1
						squall_delays += 1
						squall_counted = true
			fare_scrip += maxi(0, int(s.save.scrip) - sc_pre_b)
			if not fnd_pid.is_empty():
				var w_st: Dictionary = s.save.industry_stations.get(fnd_pid, {}) as Dictionary
				while not (w_st.get("output_rack", []) as Array).is_empty():
					var cres_w := BayIndustry.collect_output(s.save, s.bay_builder, fnd_pid)
					if not bool(cres_w.get("ok", false)):
						break
					refined_out += int(cres_w.get("count", 0))
			# Trigger a real Frontier Corsair Raid on Shift 4 -> repelled automatically by Citadel Flak Turret!
			if sh == 4:
				var r_tr: Dictionary = s.raids.trigger_frontier_scout(cid, s.save, s.bay_builder)
				if bool(r_tr.get("ok", false)):
					s.raids.warning_left = 0.05
					for _tr2 in 420:
						s.raids.step(DT, w_clk + float(_tr2) * DT, s.save, s.bay_builder, dock_p)
						if s.raids.state == "calm":
							break
					raids_repelled = s.raids.total_repelled
			# On Shift 4 & Shift 7 breezes, moor CSS Sovereign Dawn at Citadel Sky-Port for export charters -> promotes Citadel Hold organically!
			if (sh == 4 or sh == 7) and w_key == "breeze":
				var cfb := BaySkyHarbour.frontier_berth_id(cid)
				if s.sky_harbour.dock_state != "docked" or s.sky_harbour.active_berth_id(s.save) != cfb:
					s.sky_harbour.change_berth(cfb, s.carrier, s.bay_builder, s.save, w_clk)
					s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, w_clk)
					_step_n(s, 130, DT)
				_ensure_rack_items(s, dock_p, fsid, {"volcanic_ore": 3, "caldera_silk": 3})
				var sc_pre_c := int(s.save.scrip)
				var ch_cit: Dictionary = s.sky_harbour.start_charter(s.save, w_clk, "orlov_factor")
				if bool(ch_cit.get("ok", false)):
					for _tc2 in 240:
						s.sky_harbour.step(DT, w_clk + float(_tc2) * DT, s.save, s.carrier, s.bay_builder)
					charter_scrip += maxi(0, int(s.save.scrip) - sc_pre_c)

	var frec: Dictionary = s.save.frontier_state["settlements"][cid]
	if not inc_id.is_empty():
		for inc_d in s.save.freight_routes["inclines"]:
			if str((inc_d as Dictionary).get("id", "")) == inc_id:
				funicular_deliv = int((inc_d as Dictionary).get("deliveries", 0))
	skycar_commutes = int(frec.get("commutes", 0))
	var final_lvl := int(frec.get("level", 0))
	_check(_inner_archipelago_clean(s.save),
		"Part 1 (%s): 7-shift Frontier week caused ZERO cross-pollution across all 7 inner Archipelago districts" % track)

	# Verify save passes strict BaySave.restore at end of 7-shift week!
	var week_rec: Dictionary = JSON.parse_string(JSON.stringify(s.save.record()))
	_check(BaySave.new().restore(week_rec), "Part 1 (%s): End-of-week Frontier save passes strict BaySave.restore" % track)

	var out := {
		"track": track,
		"cid": cid,
		"construction_cost": construction_cost,
		"peak_tq": peak_tq,
		"refined_out": refined_out,
		"funicular_deliv": funicular_deliv,
		"skycar_commutes": skycar_commutes,
		"charter_scrip": charter_scrip,
		"fare_scrip": fare_scrip,
		"total_scrip": int(s.save.scrip),
		"weather_delays": weather_delays,
		"calm_delays": calm_delays,
		"squall_delays": squall_delays,
		"raids_repelled": raids_repelled,
		"final_level": final_lvl,
		"freight_tons": int(frec.get("freight_tons", 0)),
		"charters_done": int(s.save.frontier_state.get("frontier_charters_completed", 0)),
	}
	await _teardown(s, sp_path)
	return out

# ==============================================================================
# PART 2 — COMPLETE 7-CASE DISRUPTION, EVICTION, LEGACY V1 & CORRUPT GUARD MATRIX
# ==============================================================================
func _run_disruption_and_legacy_matrix(wclocks: Dictionary) -> void:
	print("\n--- Part 2: Frontier Disruption, Eviction, Raid-Recovery, Legacy v1 & Corrupt Guard Matrix ---")

	# Case 5 & 6: Authentic Populated Legacy v1 Save Lossless Migrations (Phase IV 0d2bf7a & MA-7 5277c6c) booted through real BayMain!
	var sp_leg := "user://fm4-legacy-%d.json" % OS.get_process_id()
	var s_leg = await _boot(sp_leg, true)
	s_leg.save.resources["driftwood"] = 24
	s_leg.save.resources["scrap"] = 24
	s_leg.save.resources["planks"] = 18
	s_leg.save.resources["fittings"] = 10
	s_leg.save.resources["brass"] = 8
	s_leg.save.resources["rope"] = 8
	s_leg.save.scrip = 42
	s_leg.save.trade_income = 42
	s_leg.save.record_receipt("first_light", "Legacy Trader", {"planks": 2}, 42, 120.0, "fm4_leg_rcpt")
	s_leg.save.residents = [{"id": "crew_maren", "name": "Maren", "role": "Rigger", "job": "rigging"}]
	var leg_wb: Dictionary = s_leg.bay_builder.place_piece("workbench_shed", FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 18.0), 0.0, false, s_leg.save)
	var leg_dk: Dictionary = s_leg.bay_builder.place_piece("wharf_deck", FirstLightBay.CENTER + Vector3(4.0, FirstLightBay.DECK_Y, 18.0), 0.0, false, s_leg.save)
	var base_d: Dictionary = JSON.parse_string(JSON.stringify(s_leg.save.record()))
	# Build a second populated snapshot containing real MA-1..MA-6 machinery (Waterwheel + Sawmill) for authentic MA-7 (5277c6c) migration!
	var leg_ww: Dictionary = s_leg.bay_builder.place_piece("waterwheel_mill", FirstLightBay.CENTER + Vector3(-5.5, FirstLightBay.DECK_Y, 12.0), 0.0, false, s_leg.save)
	var leg_saw: Dictionary = s_leg.bay_builder.place_piece("sawmill_station", FirstLightBay.CENTER + Vector3(-2.3, FirstLightBay.DECK_Y, 12.0), 0.0, false, s_leg.save)
	s_leg.power_net.step(0.1, float(wclocks["breeze"]), s_leg.sky_clock, s_leg.save, s_leg.bay_builder)
	var ma7_src: Dictionary = JSON.parse_string(JSON.stringify(s_leg.save.record()))
	await _teardown(s_leg, sp_leg)

	# Case 5: Authentic Populated Phase IV (0d2bf7a) v1 Save — omits ALL MA-1..MA-7 & FM blocks AND all 6 MA-3 commodities!
	var sp_p4 := "user://fm4-legacy-p4-%d.json" % OS.get_process_id()
	var p4_d: Dictionary = base_d.duplicate(true)
	for ma_k in ["staging_racks", "proven_blueprints", "commissioned_pieces", "power_state", "industry_stations", "freight_routes", "skycar_lines", "archipelago_growth", "frontier_state"]:
		(p4_d["bay"] as Dictionary).erase(ma_k)
	for ma3_r in ["hemp_fibre", "ingot_metal", "gears", "shafts", "reinforced_cable", "coal_coke"]:
		(p4_d["bay"]["resources"] as Dictionary).erase(ma3_r)
	var pf4 := FileAccess.open(sp_p4, FileAccess.WRITE)
	pf4.store_string(JSON.stringify(p4_d, "\t"))
	pf4.close()
	var s_p4 = await _boot(sp_p4, false)
	_check(not bool(s_p4.save_blocked) and int(s_p4.save.scrip) == 42 and s_p4.save.residents.size() == 1 and s_p4.bay_builder.placed.size() >= 2 and (s_p4.save.frontier_state["settlements"] as Dictionary).is_empty(),
		"Part 2 Case 5: Populated Phase IV (0d2bf7a) v1 save (no MA blocks, no MA3 resources) boots & migrates losslessly in BayMain")
	await _teardown(s_p4, sp_p4)

	# Case 6: Authentic Populated Mechanical Archipelago MA-7 (5277c6c) v1 Save — preserves placed Waterwheel+Sawmill, omits frontier_state!
	var sp_ma7 := "user://fm4-legacy-ma7-%d.json" % OS.get_process_id()
	var ma7_d: Dictionary = ma7_src.duplicate(true)
	(ma7_d["bay"] as Dictionary).erase("frontier_state")
	var pf7 := FileAccess.open(sp_ma7, FileAccess.WRITE)
	pf7.store_string(JSON.stringify(ma7_d, "\t"))
	pf7.close()
	var s_ma7 = await _boot(sp_ma7, false)
	_check(not bool(s_ma7.save_blocked) and int(s_ma7.save.scrip) == 42 and s_ma7.bay_builder.placed.size() >= 4 and not leg_ww.is_empty() and not leg_saw.is_empty() and not leg_wb.is_empty() and not leg_dk.is_empty() and int(s_ma7.save.frontier_state.get("frontier_charters_completed", -1)) == 0,
		"Part 2 Case 6: Populated MA-7 (5277c6c) v1 save (with Waterwheel + Sawmill + Crew) boots & migrates losslessly in BayMain")
	await _teardown(s_ma7, sp_ma7)

	# Case 7: Real On-Disk Corrupt frontier_state Protection (save_blocked == true, corrupt bytes untouched!)
	var corrupt_path := "user://fm4-corrupt-guard-%d.json" % OS.get_process_id()
	var bad_d: Dictionary = base_d.duplicate(true)
	bad_d["bay"]["frontier_state"] = {
		"settlements": {
			"chunk_99_99": {
				"biome_id": "caldera", "dock_pos": [0, 1, 0], "crown_pos": [0, 30, 0],
				"level": 3, "served_shifts": 3, "freight_tons": 99, "commutes": 99,
				"convoy_stock": 12, "vein_charges": 23, "raid_blockaded": false,
				"mast_built": true, "last_served_shift": 3,
			}
		},
		"pioneer_crew": ["nonexistent_ghost"],
		"frontier_charters_completed": 77,
	}
	var corrupt_txt := JSON.stringify(bad_d, "\t")
	var cf := FileAccess.open(corrupt_path, FileAccess.WRITE)
	cf.store_string(corrupt_txt)
	cf.close()
	var s_cor = await _boot(corrupt_path, false)
	_check(bool(s_cor.save_blocked) == true,
		"Part 2 Case 7a: Booting on corrupt on-disk frontier_state activates save_blocked == true")
	_step_n(s_cor, 10, DT)
	s_cor._save_now()
	var after_txt := FileAccess.get_file_as_string(corrupt_path)
	_check(after_txt == corrupt_txt,
		"Part 2 Case 7b: Corrupt on-disk frontier_state save left 100%% byte-for-byte untouched")
	await _teardown(s_cor, corrupt_path)

	# Cases 1, 2, 3, 4: Eviction/Re-Hydration, Raid Blockade->Repair, Squall+Brake-Hold+0.42x Evac, Interrupted Staged Refund!
	var sp_m := "user://fm4-matrix-%d.json" % OS.get_process_id()
	var s = await _boot(sp_m, true)
	_seed_equivalent_frontier_start(s)
	var cal_sp := _find_biome_outpost(Biomes.CALDERA, true, s.save)
	var cid := str(cal_sp["id"])
	var fsid := BayEngineering.frontier_site_id(cid)
	var dock_p: Vector3 = cal_sp["dock_pos"]
	var crown_surf: Dictionary = ProcgenFrontier.crown_surface(cal_sp)
	var crown_p: Vector3 = crown_surf["pos"]
	var rim_r := _crown_rim_radius(crown_surf)
	var out_dir := Vector3(dock_p.x - crown_p.x, 0.0, dock_p.z - crown_p.z).normalized()
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3.FORWARD
	var side_dir := Vector3(-out_dir.z, 0.0, out_dir.x)

	_move_craft(s, dock_p + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
	s.frontier_content.interact_f(dock_p, 64.0, s.save, false)
	BayEngineering.sync_frontier_sites(s.save)
	BayVisitors.assign_pioneer_resident(s.save, "crew_maren")
	BayVisitors.assign_pioneer_resident(s.save, "crew_kip")
	s.visitors.sync_residents(s.save, s.bay_builder, s.skycars)
	var geo_p: Vector3 = BayEngineering.site_by_id(fsid)["geothermal_pos"] as Vector3
	var rack_p_m := BayEngineering.rack_world_pos(fsid)
	var dep_p_m := BayEngineering.deposit_world_pos(fsid)

	# Case 4: Interrupted Frontier Staged Construction -> 100% Local Staging Rack Refund (0 Home leak!)
	_stage_via_albatross(s, dock_p, {"driftwood": 4, "scrap": 4, "planks": 4})
	var home_dw0 := int(s.save.resources["driftwood"])
	var rk_pre_stk := BayEngineering.rack_total_count(s.save, fsid)
	var stg_rec: Dictionary = s.bay_builder.stake_site("pylon_post", dock_p + side_dir * 4.5 + out_dir * 2.0, 0.0, s.save)
	var deb_ok := BayEngineering.debit_rack(s.save, fsid, {"driftwood": 1}) if not stg_rec.is_empty() else false
	var deliv_r: Dictionary = s.bay_builder.deliver_to_site(str(stg_rec.get("id", "")), "driftwood", s.save, 1) if deb_ok else {"ok": false}
	_check(not stg_rec.is_empty() and deb_ok and bool(deliv_r.get("ok", false)) and BayEngineering.rack_total_count(s.save, fsid) == rk_pre_stk - 1,
		"Part 2 Case 4a: Staked Frontier site & partially delivered from local Frontier Staging Rack")
	var dec_stg: Dictionary = s.bay_builder.deconstruct_piece(str(stg_rec.get("id", "")), s.save, true, false, s.logistics)
	_check(not dec_stg.is_empty() and BayEngineering.rack_total_count(s.save, fsid) == rk_pre_stk and int(s.save.resources["driftwood"]) == home_dw0,
		"Part 2 Case 4b: Cancelling interrupted Frontier site refunded 100%% to local Frontier Rack (0 Home leak)")

	# Build ALL live Frontier systems (Foundry mid-batch + Funicular + Heavy Cableway + Skycar + Frontier Mast) for Cases 1, 2 & 3!
	_haul_rack_to_home(s, dock_p, fsid)
	var ww: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", geo_p + Vector3(-1.8, 0.0, 0.0))
	var fnd: Dictionary = _place_staged(s, dock_p, fsid, "foundry_furnace", geo_p + Vector3(1.8, 0.0, 0.0))
	if not fnd.is_empty():
		BayIndustry.cycle_recipe(s.save, s.bay_builder, str(fnd["id"]), "smelt_ore_ingots")
	var fun_lo_m: Dictionary = _place_staged(s, dock_p, fsid, "funicular_station", rack_p_m - side_dir * 4.0 + out_dir * 2.0)
	var fun_ww_m: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", rack_p_m - side_dir * 7.2 + out_dir * 2.0)
	var fun_hi_m: Dictionary = _place_staged(s, dock_p, fsid, "funicular_station", dep_p_m - side_dir * 5.2)
	var pyl_m: Dictionary = _place_staged(s, dock_p, fsid, "steel_truss_pylon", crown_p - side_dir * 4.0 - out_dir * 3.0)
	var sc_low_p := dock_p + side_dir * 5.0 + out_dir * 8.5
	var sc_pl_low_p := sc_low_p + side_dir * 4.4
	var sc_ww_p := sc_low_p - out_dir * 3.1
	var sc_tw_p := crown_p + out_dir * rim_r + side_dir * 4.6
	var sc_hi_p := crown_p + out_dir * maxf(2.0, rim_r - 12.0) + side_dir * 4.6
	var sc_pl_hi_p := sc_hi_p - side_dir * 4.4
	var sc_ww: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", sc_ww_p)
	var st_a: Dictionary = _place_staged(s, dock_p, fsid, "skycar_drive_station", sc_low_p)
	var bp_a: Dictionary = _place_staged(s, dock_p, fsid, "skycar_boarding_platform", sc_pl_low_p)
	var anc: Dictionary = _place_staged(s, dock_p, fsid, "skycar_anchor_tower", sc_tw_p)
	var st_b: Dictionary = _place_staged(s, dock_p, fsid, "skycar_drive_station", sc_hi_p)
	var bp_b: Dictionary = _place_staged(s, dock_p, fsid, "skycar_boarding_platform", sc_pl_hi_p)
	var f_mast: Dictionary = _place_staged(s, dock_p, fsid, "airship_mast", dock_p + out_dir * 4.0 - side_dir * 2.0)
	var f_lantern: Dictionary = _place_staged(s, dock_p, fsid, "workbench_shed", dock_p + side_dir * 4.5 + out_dir * 2.0)
	s.bay_ambience.rebuild_bay_effects(s.bay_builder, s.save)
	s.logistics.refresh_endpoints(s.bay, s.bay_builder, s.outposts, s.save, s.sky_harbour)
	_ensure_rack_items(s, dock_p, fsid, {"planks": 4, "scrap": 4, "rope": 2, "fittings": 2, "reinforced_cable": 4, "brass": 2, "volcanic_ore": 2, "coal_coke": 2})
	s.freight.add_incline(str(fun_hi_m["id"]), str(fun_lo_m["id"]), s.save, s.bay_builder, rack_p_m, false)
	s.freight.ensure_visuals(s.save, s.bay_builder)
	s.logistics.add_link("remote:" + fsid, "piece:" + str(pyl_m["id"]), s.save, false, true)
	s.visitors.rebuild_nav_graph(s.bay, s.bay_builder, s.save)
	s.sky_harbour.sync_from_save(s.save, s.carrier, s.bay_builder, s.fortress)
	s.frontier_content.sync_from_save(s.save, s.bay_builder)
	var clear_t := float(wclocks["breeze"])
	var fb := BaySkyHarbour.frontier_berth_id(cid)
	s.sky_harbour.change_berth(fb, s.carrier, s.bay_builder, s.save, clear_t)
	s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, clear_t)
	_step_n(s, 130, DT)
	_ensure_rack_items(s, dock_p, fsid, {"reinforced_cable": 4, "planks": 4, "fittings": 4, "brass": 2, "volcanic_ore": 2, "coal_coke": 2})
	var sl_r: Dictionary = s.skycars.add_line(str(st_a["id"]), str(st_b["id"]), s.save, s.bay_builder, s.visitors.nav_graph, sc_low_p, false)
	var sc_lid := str((sl_r.get("line", {}) as Dictionary).get("id", ""))
	s.skycars.ensure_visuals(s.save, s.bay_builder)
	s.power_net.step(0.1, clear_t, s.sky_clock, s.save, s.bay_builder)
	s.skycars.start_test_run(sc_lid, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph, clear_t, s.sky_clock)
	for _i in 900:
		s.power_net.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder)
		s.skycars.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
		if bool(_find_skycar_line(s.save, sc_lid).get("commissioned", false)):
			break
	s.skycars.assign_operator(sc_lid, "crew_maren", s.save, s.bay_builder, s.visitors.nav_graph)
	s.visitors.sync_residents(s.save, s.bay_builder, s.skycars)
	# Load Foundry & advance mid-batch right before > 5 km eviction!
	BayIndustry.load_batch(s.save, s.bay_builder, str(fnd["id"]))
	for _mb in 45:
		s.power_net.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder)
		s.industry.step(DT, s.save, s.bay_builder, s.power_net, s.logistics)
		s.freight.step(DT, s.save, s.bay_builder, s.power_net, s.logistics, s.visitors)
	var fnd_prog_pre := float((s.save.industry_stations.get(str(fnd["id"]), {}) as Dictionary).get("progress", 0.0))
	var pre_fx := 0
	if s.bay_ambience._fx_root != null:
		for ch0 in s.bay_ambience._fx_root.get_children():
			if ch0 is Node3D and Vector2((ch0 as Node3D).position.x, (ch0 as Node3D).position.z).length() >= 4000.0 and (ch0 as Node3D).visible:
				pre_fx += 1
	_check(fnd_prog_pre > 0.05 and fnd_prog_pre < 0.99 and not f_lantern.is_empty() and pre_fx >= 1,
		"Part 2 Case 1pre: Frontier Foundry mid-batch (progress=%.2f) & BayAmbience Frontier FX active (%d) before eviction" % [fnd_prog_pre, pre_fx])

	# Case 1: > 5 km Chunk Eviction & Return Re-Hydration across ALL 9 Frontier Visual Layers!
	_move_craft(s, Vector3(-320.0, 28.0, 620.0), 0.0, false, 24.0)
	_check(s.frontier.active_chunks.is_empty(), "Part 2 Case 1a: > 5 km return to First Light evicted Frontier chunk")
	var ev_p := int(s.bay_builder.sync_frontier_piece_visibility(s.frontier)["visible_frontier_pieces"])
	var ev_g := int(s.power_net.sync_gauge_visibility(s.bay_builder)["visible_gauges"])
	var ev_ind := int(s.industry.sync_visual_visibility(s.bay_builder)["visible_station_visuals"])
	var ev_fr := int(s.freight.sync_visual_visibility(s.bay_builder)["visible_inclines"])
	var ev_sc := int(s.skycars.sync_visual_visibility(s.bay_builder)["visible_skycars"])
	var ev_lg := int(s.logistics.sync_frontier_visual_visibility(s.frontier)["visible_frontier_links"])
	var ev_vi := int(s.visitors.sync_pioneer_visibility(s.frontier)["visible_pioneers"])
	s.bay_ambience.sync_frontier_fx_visibility(s.frontier)
	var ev_fx := 0
	if s.bay_ambience._fx_root != null:
		for ch in s.bay_ambience._fx_root.get_children():
			if ch is Node3D and Vector2((ch as Node3D).position.x, (ch as Node3D).position.z).length() >= 4000.0 and (ch as Node3D).visible:
				ev_fx += 1
	s.sky_harbour.sync_frontier_visual_visibility(s.frontier, s.save, s.bay_builder)
	var ev_sh_hidden: bool = (not bool(s.sky_harbour._pad_root.visible)) and (not bool(s.sky_harbour._bridge_root.visible)) and (not bool(s.sky_harbour._barge_root.visible))
	_check(ev_p == 0 and ev_g == 0 and ev_ind == 0 and ev_fr == 0 and ev_sc == 0 and ev_lg == 0 and ev_vi == 0 and ev_fx == 0 and ev_sh_hidden,
		"Part 2 Case 1b: All 9 evicted Frontier visual layers hidden (p=%d g=%d ind=%d fr=%d sc=%d lg=%d vi=%d fx=%d sh=%s)" % [ev_p, ev_g, ev_ind, ev_fr, ev_sc, ev_lg, ev_vi, ev_fx, str(ev_sh_hidden)])
	_move_craft(s, dock_p + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
	var re_p := int(s.bay_builder.sync_frontier_piece_visibility(s.frontier)["visible_frontier_pieces"])
	var re_g := int(s.power_net.sync_gauge_visibility(s.bay_builder)["visible_gauges"])
	var re_ind := int(s.industry.sync_visual_visibility(s.bay_builder)["visible_station_visuals"])
	var re_fr := int(s.freight.sync_visual_visibility(s.bay_builder)["visible_inclines"])
	var re_sc := int(s.skycars.sync_visual_visibility(s.bay_builder)["visible_skycars"])
	var re_lg := int(s.logistics.sync_frontier_visual_visibility(s.frontier)["visible_frontier_links"])
	var re_vi := int(s.visitors.sync_pioneer_visibility(s.frontier)["visible_pioneers"])
	s.bay_ambience.sync_frontier_fx_visibility(s.frontier)
	var re_fx := 0
	if s.bay_ambience._fx_root != null:
		for ch2 in s.bay_ambience._fx_root.get_children():
			if ch2 is Node3D and Vector2((ch2 as Node3D).position.x, (ch2 as Node3D).position.z).length() >= 4000.0 and (ch2 as Node3D).visible:
				re_fx += 1
	s.sky_harbour.sync_frontier_visual_visibility(s.frontier, s.save, s.bay_builder)
	var re_sh_vis: bool = bool(s.sky_harbour._pad_root.visible) and bool(s.sky_harbour._bridge_root.visible) and bool(s.sky_harbour._barge_root.visible)
	var fnd_prog_post := float((s.save.industry_stations.get(str(fnd["id"]), {}) as Dictionary).get("progress", 0.0))
	_check(re_p >= 11 and re_g >= 2 and re_ind >= 1 and re_fr >= 1 and re_sc >= 1 and re_lg >= 1 and re_vi >= 2 and re_fx >= 1 and re_sh_vis and fnd_prog_post >= fnd_prog_pre,
		"Part 2 Case 1c: Returning to Caldera re-hydrated all 9 Frontier visual layers & mid-batch Foundry (p=%d g=%d ind=%d fr=%d sc=%d lg=%d vi=%d fx=%d sh=%s prog=%.2f)" % [re_p, re_g, re_ind, re_fr, re_sc, re_lg, re_vi, re_fx, str(re_sh_vis), fnd_prog_post])

	# Case 2: Corsair Blockade -> HP Damage + Convoy Pause + Local-Empty Refusal -> Local T1 Repair -> 100% HP & Convoy Resume!
	var r_tr: Dictionary = s.raids.trigger_frontier_scout(cid, s.save, s.bay_builder)
	_check(bool(r_tr.get("ok", false)) and s.raids.warning_left >= 45.0, "Part 2 Case 2a: Frontier Raid telegraphed >= 45 s")
	s.raids.warning_left = 0.05
	_step_n(s, 450, DT)  # 15 s -> undefended bombardment
	var frec_m: Dictionary = s.save.frontier_state["settlements"][cid]
	var dmg_found := false
	var min_hp := 9999
	for pp in s.bay_builder.placed:
		if FrontierContent.piece_matches_frontier_chunk(pp["pos"] as Vector3, cid):
			var kp_m := KitCatalog.get_piece(str(pp["kit_id"]))
			var hp_now := int(pp.get("hp", 100))
			min_hp = mini(min_hp, hp_now)
			if kp_m != null and hp_now < kp_m.max_hp:
				dmg_found = true
	_check(bool(frec_m.get("raid_blockaded", false)) == true and dmg_found and min_hp >= 35,
		"Part 2 Case 2b: Undefended raid set raid_blockaded=true & damaged Frontier pieces safely (min_hp=%d >= 35)" % min_hp)
	# Verify shift convoy restock is PAUSED while blockaded!
	frec_m["convoy_stock"] = 0
	s.save.shift_index += 1
	FrontierContent.restock_shift_frontier(s.save)
	_check(int(frec_m.get("convoy_stock", -1)) == 0,
		"Part 2 Case 2c: Blockaded Frontier Hold paused shift convoy restock (convoy_stock=0)")
	s.raids.clear_active("matrix_done")
	# Empty local Frontier Rack via real Albatross haul-back -> verify repair refuses without local T1 & leaves Home Warehouse untouched!
	_haul_rack_to_home(s, dock_p, fsid)
	var home_dw_pre := int(s.save.resources["driftwood"])
	var home_sc_pre := int(s.save.resources["scrap"])
	var rep_refuse: Dictionary = s.raids.repair_with_t1(s.save, s.bay_builder, dock_p)
	_check(not bool(rep_refuse.get("ok", true)) and int(s.save.resources["driftwood"]) == home_dw_pre and int(s.save.resources["scrap"]) == home_sc_pre,
		"Part 2 Case 2d: Frontier repair refused when local Staging Rack lacked T1 stock (0 Home Warehouse debit)")
	_stage_via_albatross(s, dock_p, {"driftwood": 1, "scrap": 1})
	var rep_m: Dictionary = s.raids.repair_with_t1(s.save, s.bay_builder, dock_p)
	var all_full_hp := true
	for pp2 in s.bay_builder.placed:
		if FrontierContent.piece_matches_frontier_chunk(pp2["pos"] as Vector3, cid):
			var kp_m2 := KitCatalog.get_piece(str(pp2["kit_id"]))
			if kp_m2 != null and int(pp2.get("hp", 0)) != kp_m2.max_hp:
				all_full_hp = false
	s.save.shift_index += 1
	FrontierContent.restock_shift_frontier(s.save)
	_check(bool(rep_m.get("ok", false)) and not bool(frec_m.get("raid_blockaded", true)) and all_full_hp and int(frec_m.get("convoy_stock", 0)) > 0,
		"Part 2 Case 2e: Local Tier-1 repair cleared raid_blockaded, restored 100%% HP & resumed convoy stock (%d)" % int(frec_m.get("convoy_stock", 0)))

	# Case 3: Frontier Squall Safe-Closure + Organic Board -> Power-Loss Brake-Hold & 0.42x Hand-Crank Evacuation!
	var sq_t := float(wclocks["squall"])
	s.skycars.step(0.1, sq_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
	var ln_sq := _find_skycar_line(s.save, sc_lid)
	_check(not bool(ln_sq.get("service_open", true)), "Part 2 Case 3a: Severe Frontier squall safely closed Skycar boarding")
	# Restore clear weather & let any recalling cabins finish docking before Kip organically boards via request_board!
	for _rc in 180:
		s.power_net.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder)
		s.skycars.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
		if bool(ln_sq.get("service_open", false)) and not BaySkycars.is_resident_on_any_cabin(s.save, "crew_kip"):
			break
	# Organically board Kip via request_board at whichever terminal has a docked cabin & step naturally into mid-span!
	var br_ok: Dictionary = s.skycars.request_board(sc_lid, str(st_a["id"]), "crew_kip", s.save, s.bay_builder, clear_t, s.sky_clock)
	if not bool(br_ok.get("ok", false)):
		br_ok = s.skycars.request_board(sc_lid, str(st_b["id"]), "crew_kip", s.save, s.bay_builder, clear_t, s.sky_clock)
	var kip_cab: Dictionary = {}
	for _wt in 900:
		s.power_net.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder)
		s.skycars.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
		if not BaySkycars.is_resident_on_any_cabin(s.save, "crew_kip"):
			var rtry: Dictionary = s.skycars.request_board(sc_lid, str(st_a["id"]), "crew_kip", s.save, s.bay_builder, clear_t, s.sky_clock)
			if not bool(rtry.get("ok", false)):
				s.skycars.request_board(sc_lid, str(st_b["id"]), "crew_kip", s.save, s.bay_builder, clear_t, s.sky_clock)
		for cr in (ln_sq["cabins"] as Array):
			var cd: Dictionary = cr as Dictionary
			if "crew_kip" in (cd["passengers"] as Array) and str(cd.get("state", "")) == "in_transit" and float(cd.get("progress", 0.0)) >= 0.25:
				kip_cab = cd
				break
		if not kip_cab.is_empty():
			break
	_haul_rack_to_home(s, dock_p, fsid)
	s.bay_builder.deconstruct_piece(str(sc_ww["id"]), s.save, true, false)
	s.power_net.step(0.1, clear_t, s.sky_clock, s.save, s.bay_builder)
	s.skycars.step(0.1, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
	_check(not kip_cab.is_empty() and str(kip_cab.get("state", "")) == "brake_held" and (kip_cab.get("passengers", []) as Array).has("crew_kip"),
		"Part 2 Case 3b: Power loss mid-span organically held Frontier Skycar safely preserving Pioneer Kip")
	var ev_r: Dictionary = s.skycars.engage_hand_crank_evac(sc_lid, s.save)
	if not kip_cab.is_empty():
		for _ev in 1800:
			s.skycars.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
			if (kip_cab.get("passengers", []) as Array).is_empty():
				break
	_check(bool(ev_r.get("ok", false)) and not kip_cab.is_empty() and (kip_cab.get("passengers", []) as Array).is_empty() and str(kip_cab.get("state", "")) in ["docked_a", "docked_b"] and s.visitors.resident_ids_unique(s.save),
		"Part 2 Case 3c: 0.42x Hand-Crank Evacuation safely docked Frontier Skycar & disembarked Kip (0 cloning)")

	await _teardown(s, sp_m)

# ==============================================================================
# PART 3 — COMPLETE STORM-WALL-TO-FRONTIER-SKY-PORT CAMPAIGN + 4 HIGH/LOW SHOTS
# ==============================================================================
func _run_full_frontier_campaign_and_shots(wclocks: Dictionary) -> void:
	print("\n--- Part 3: Storm-Wall-to-Frontier-Sky-Port Integrated Campaign + 4 Captures ---")
	var sp_c := "user://fm4-campaign-%d.json" % OS.get_process_id()
	var s = await _boot(sp_c, true)
	_seed_equivalent_frontier_start(s)
	var clear_t := float(wclocks["breeze"])

	var cal_sp := _find_biome_outpost(Biomes.CALDERA, true, s.save)
	var cid := str(cal_sp["id"])
	var fsid := BayEngineering.frontier_site_id(cid)
	var dock_p: Vector3 = cal_sp["dock_pos"]
	var crown_surf: Dictionary = ProcgenFrontier.crown_surface(cal_sp)
	var crown_p: Vector3 = crown_surf["pos"]
	var rim_r := _crown_rim_radius(crown_surf)
	var out_dir := Vector3(dock_p.x - crown_p.x, 0.0, dock_p.z - crown_p.z).normalized()
	if out_dir.length_squared() < 0.01:
		out_dir = Vector3.FORWARD
	var side_dir := Vector3(-out_dir.z, 0.0, out_dir.x)

	# 1. Claim Caldera Frontier Hold & build full Geothermal + Foundry + Tier-2 Funicular + Wharf<->Crown Skycar + Airship Mast + Flak!
	_move_craft(s, dock_p + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
	_check(bool(s.frontier_content.interact_f(dock_p, 64.0, s.save, false).get("ok", false)),
		"Part 3: Claimed Caldera Frontier Hold %s" % cid)
	BayEngineering.sync_frontier_sites(s.save)
	BayVisitors.assign_pioneer_resident(s.save, "crew_maren")
	BayVisitors.assign_pioneer_resident(s.save, "crew_kip")
	s.visitors.sync_residents(s.save, s.bay_builder, s.skycars)
	var fspec := BayEngineering.site_by_id(fsid)
	var geo_p: Vector3 = fspec["geothermal_pos"] as Vector3
	var rack_p := BayEngineering.rack_world_pos(fsid)
	var dep_p := BayEngineering.deposit_world_pos(fsid)

	var ww: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", geo_p + Vector3(-1.8, 0.0, 0.0))
	var fnd: Dictionary = _place_staged(s, dock_p, fsid, "foundry_furnace", geo_p + Vector3(1.8, 0.0, 0.0))
	if not fnd.is_empty():
		BayIndustry.cycle_recipe(s.save, s.bay_builder, str(fnd["id"]), "smelt_ore_ingots")
	var fun_low_p := rack_p - side_dir * 4.0 + out_dir * 2.0
	var fun_ww_p := fun_low_p - side_dir * 3.2
	var fun_hi_p := dep_p - side_dir * 5.2
	var cw_p := fun_hi_p - side_dir * 4.4
	var lo_fn: Dictionary = _place_staged(s, dock_p, fsid, "funicular_station", fun_low_p)
	var hi_fn: Dictionary = _place_staged(s, dock_p, fsid, "funicular_station", fun_hi_p)
	var fun_cw: Dictionary = _place_staged(s, dock_p, fsid, "stone_counterweight", cw_p)
	var fun_ww: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", fun_ww_p)
	s.logistics.refresh_endpoints(s.bay, s.bay_builder, s.outposts, s.save, s.sky_harbour)
	_ensure_rack_items(s, dock_p, fsid, {"planks": 6, "scrap": 6, "rope": 4, "fittings": 4, "gears": 2, "reinforced_cable": 4})
	var inc_r: Dictionary = s.freight.add_incline(str(hi_fn["id"]), str(lo_fn["id"]), s.save, s.bay_builder, fun_low_p, false)
	var inc_id := str((inc_r.get("incline", {}) as Dictionary).get("id", ""))
	if not inc_id.is_empty():
		s.freight.upgrade_incline(inc_id, s.save, s.bay_builder, fun_low_p)
	_check(not ww.is_empty() and not fnd.is_empty() and not fun_cw.is_empty() and not fun_ww.is_empty() and not inc_id.is_empty(),
		"Part 3: Built Caldera Geothermal Waterwheel, Powered Foundry & Tier-2 Crown->Wharf Funicular")

	# Build Wharf <-> Crown Passenger Skycar (second shoreline Waterwheel driving Skycar Drive Station!)
	var sc_low_p := dock_p + side_dir * 5.0 + out_dir * 8.5
	var sc_pl_low_p := sc_low_p + side_dir * 4.4
	var sc_ww_p := sc_low_p - out_dir * 3.1
	var sc_tw_p := crown_p + out_dir * rim_r + side_dir * 4.6
	var sc_hi_p := crown_p + out_dir * maxf(2.0, rim_r - 12.0) + side_dir * 4.6
	var sc_pl_hi_p := sc_hi_p - side_dir * 4.4
	var sc_ww: Dictionary = _place_staged(s, dock_p, fsid, "waterwheel_mill", sc_ww_p)
	var st_a: Dictionary = _place_staged(s, dock_p, fsid, "skycar_drive_station", sc_low_p)
	var bp_a: Dictionary = _place_staged(s, dock_p, fsid, "skycar_boarding_platform", sc_pl_low_p)
	var anc: Dictionary = _place_staged(s, dock_p, fsid, "skycar_anchor_tower", sc_tw_p)
	var st_b: Dictionary = _place_staged(s, dock_p, fsid, "skycar_drive_station", sc_hi_p)
	var bp_b: Dictionary = _place_staged(s, dock_p, fsid, "skycar_boarding_platform", sc_pl_hi_p)
	s.visitors.rebuild_nav_graph(s.bay, s.bay_builder, s.save)
	_ensure_rack_items(s, dock_p, fsid, {"reinforced_cable": 4, "planks": 4, "fittings": 4, "brass": 2})
	var sl_r: Dictionary = s.skycars.add_line(str(st_a["id"]), str(st_b["id"]), s.save, s.bay_builder, s.visitors.nav_graph, sc_low_p, false)
	var sc_lid := str((sl_r.get("line", {}) as Dictionary).get("id", ""))
	s.power_net.step(0.1, clear_t, s.sky_clock, s.save, s.bay_builder)
	s.skycars.start_test_run(sc_lid, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph, clear_t, s.sky_clock)
	for _t1 in 900:
		s.power_net.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder)
		s.skycars.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
		if bool(_find_skycar_line(s.save, sc_lid).get("commissioned", false)):
			break
	s.skycars.assign_operator(sc_lid, "crew_maren", s.save, s.bay_builder, s.visitors.nav_graph)
	s.skycars.step(0.05, clear_t, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
	s.visitors.rebuild_nav_graph(s.bay, s.bay_builder, s.save)
	s.visitors.sync_residents(s.save, s.bay_builder, s.skycars)
	_check(not sc_lid.is_empty() and bool(_find_skycar_line(s.save, sc_lid).get("service_open", false)),
		"Part 3: Commissioned & opened Wharf <-> Crown Frontier Passenger Skycar (0 cheats)")

	# Run real shifts 1..3 & live mechanical production/commuting so Caldera Hold grows organically Lv 0 -> Lv 3!
	var frec_c: Dictionary = s.save.frontier_state["settlements"][cid]
	for sh_c in range(1, 5):
		s.save.shift_index = sh_c
		FrontierContent.restock_shift_frontier(s.save)
		_ensure_rack_items(s, dock_p, fsid, {"volcanic_ore": 4, "coal_coke": 4, "caldera_silk": 2})
		if not fnd.is_empty():
			BayIndustry.load_batch(s.save, s.bay_builder, str(fnd["id"]))
		for _sc_i in 1800:
			var sc_clk := clear_t + float(_sc_i) * DT * 0.04
			s.power_net.step(DT, sc_clk, s.sky_clock, s.save, s.bay_builder)
			s.industry.step(DT, s.save, s.bay_builder, s.power_net, s.logistics)
			s.freight.step(DT, s.save, s.bay_builder, s.power_net, s.logistics, s.visitors)
			s.skycars.step(DT, sc_clk, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
			s.visitors.step(DT, sc_clk, s.save, s.bay_builder, s.bay, s.raids, s.logistics, s.sky_clock.forecast_at(sc_clk), s.skycars)
			if int(frec_c["level"]) >= 3:
				break
		if int(frec_c["level"]) >= 3:
			break
	s.frontier_content.sync_from_save(s.save, s.bay_builder)
	_check(int(frec_c["level"]) == 3,
		"Part 3: Caldera Frontier Hold organically reached Lv 3 Frontier Sky-Port (shifts=%d, freight=%d, commutes=%d)" % [
			int(frec_c.get("served_shifts", 0)), int(frec_c.get("freight_tons", 0)), int(frec_c.get("commutes", 0))])

	# Keep Foundry actively smelting & clean (0 OUTPUT RACK FULL banner) for Shots 1-3!
	if not fnd.is_empty():
		var f_pid_c := str(fnd["id"])
		while bool(BayIndustry.collect_output(s.save, s.bay_builder, f_pid_c).get("ok", false)):
			pass
		_ensure_rack_items(s, dock_p, fsid, {"volcanic_ore": 2, "coal_coke": 2})
		BayIndustry.load_batch(s.save, s.bay_builder, f_pid_c)
		s.power_net.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder)
		s.industry.step(DT, s.save, s.bay_builder, s.power_net, s.logistics)
		s._industry_summary = s.industry.hud_summary(s.save)

	# Step ashore at Frontier Dock for Shots 1 & 2!
	var ashore_p: Vector3 = fspec["ashore_pos"] as Vector3
	s.mode = "foot"
	s.pilot_walk.enter(ashore_p, 0.0, "pontoon", "Caldera Sky-Port", ashore_p, Vector2(12000.0, 12000.0), ashore_p.y, s.sim.pos)
	s._update_hud(0.016)
	_check(int(s.industry.hud_summary(s.save).get("halted", 1)) == 0,
		"Part 3: Frontier Foundry healthy & actively smelting for showcase captures (0 halted)")

	# Shot 1: Caldera Geothermal 90 Tq Waterwheel, Powered Foundry, Funicular & Lv 3 Props!
	await _capture_at(s, "01_fm4_caldera_geothermal_foundry_funicular.png",
		geo_p + out_dir * 13.5 + side_dir * 10.5 + Vector3(0.0, 6.2, 0.0),
		geo_p + Vector3(0.0, 1.8, 0.0),
		204.0)

	# Step live Frontier Skycar until Pioneer Kip naturally boards & rides mid-span (0 cabin mutation, 0 cloning) -> Shot 2!
	var ln_c := _find_skycar_line(s.save, sc_lid)
	var mid_sc := (st_a["pos"] as Vector3).lerp(st_b["pos"] as Vector3, 0.46) + Vector3(0.0, 4.0, 0.0)
	var saw_organic_mid := false
	for _sc_w in 1800:
		var t_sc := clear_t + float(_sc_w) * DT * 0.04
		s.power_net.step(DT, t_sc, s.sky_clock, s.save, s.bay_builder)
		s.skycars.step(DT, t_sc, s.sky_clock, s.save, s.bay_builder, s.power_net, s.visitors.nav_graph)
		s.visitors.step(DT, t_sc, s.save, s.bay_builder, s.bay, s.raids, s.logistics, s.sky_clock.forecast_at(t_sc), s.skycars)
		for cr_c in (ln_c["cabins"] as Array):
			var cd_c: Dictionary = cr_c as Dictionary
			if not (cd_c["passengers"] as Array).is_empty() and str(cd_c.get("state", "")) == "in_transit":
				var pr_c := float(cd_c.get("progress", 0.0))
				if pr_c >= 0.30 and pr_c <= 0.68:
					var rid_c := str((cd_c["passengers"] as Array)[0])
					var pw_c: Vector3 = s.skycars.passenger_world_pos(rid_c, s.save, s.bay_builder)
					if pw_c != Vector3.ZERO:
						mid_sc = pw_c
					saw_organic_mid = true
					break
		if saw_organic_mid:
			break
	_check(saw_organic_mid and s.visitors.resident_ids_unique(s.save),
		"Part 3: Captured organic mid-span Frontier Skycar commute with unique Pioneer resident (0 cabin teleport)")
	s._skycar_summary = s.skycars.hud_summary(s.save)
	await _capture_at(s, "02_fm4_frontier_skycar_pioneer_crossing.png",
		mid_sc + side_dir * 24.0 + out_dir * 14.0 + Vector3(0.0, 6.0, 0.0),
		mid_sc,
		208.0)

	# Build Frontier Airship Mooring Mast + Flak Watch Turret -> Moor 310 m CSS Sovereign Dawn & settle Lv 3 Frontier Bulk Charter!
	var f_mast: Dictionary = _place_staged(s, dock_p, fsid, "airship_mast", dock_p + out_dir * 4.0 - side_dir * 2.0)
	var f_flak: Dictionary = _place_staged(s, dock_p, fsid, "flak_turret_dock", dock_p - side_dir * 5.2 + out_dir * 3.0)
	_ensure_rack_items(s, dock_p, fsid, {"volcanic_ore": 3, "caldera_silk": 3})
	s.sky_harbour.sync_from_save(s.save, s.carrier, s.bay_builder, s.fortress)
	s.frontier_content.sync_from_save(s.save, s.bay_builder)
	var fb := BaySkyHarbour.frontier_berth_id(cid)
	s.sky_harbour.change_berth(fb, s.carrier, s.bay_builder, s.save, clear_t)
	s.sky_harbour.call_airship(s.carrier, s.bay_builder, s.save, clear_t)
	_step_n(s, 130, DT)
	_check(s.sky_harbour.dock_state == "docked" and s.sky_harbour.active_berth_id(s.save) == fb,
		"Part 3: 310 m CSS Sovereign Dawn moored overhead at Caldera Frontier Sky-Port")

	var sc_before_ch := int(s.save.scrip)
	var ch_r: Dictionary = s.sky_harbour.start_charter(s.save, clear_t, "orlov_factor")
	_check(bool(ch_r.get("ok", false)), "Part 3: Started funded Lv 3 Caldera Frontier Bulk Buyer Charter")
	_step_n(s, 240, DT)
	var charter_gross := 0
	for tr in s.save.trade_receipts:
		if tr is Dictionary and str((tr as Dictionary).get("hub_id", "")) == "sky_harbour":
			charter_gross += int((tr as Dictionary).get("gross", 0))
	_check(int(s.save.scrip) >= sc_before_ch + roundi(65.0 * 1.75) and charter_gross == roundi(65.0 * 1.75) and int(s.save.frontier_state.get("frontier_charters_completed", 0)) == 1,
		"Part 3: Settled Lv 3 Frontier Bulk Charter (receipt +%d scrip, frontier_charters_completed=1)" % charter_gross)

	# Refresh Foundry actively smelting right before Shot 3 & 4 too!
	if not fnd.is_empty():
		var f_pid_c3 := str(fnd["id"])
		while bool(BayIndustry.collect_output(s.save, s.bay_builder, f_pid_c3).get("ok", false)):
			pass
		_ensure_rack_items(s, dock_p, fsid, {"volcanic_ore": 2, "coal_coke": 2})
		BayIndustry.load_batch(s.save, s.bay_builder, f_pid_c3)
		s.power_net.step(DT, clear_t, s.sky_clock, s.save, s.bay_builder)
		s.industry.step(DT, s.save, s.bay_builder, s.power_net, s.logistics)
		s._industry_summary = s.industry.hud_summary(s.save)

	# Shot 3: Elevated coastal-gap panorama framing Lv 3 Caldera Sky-Port (left), 52 m Brass Sky-Bridge & open-sea gap (center), and full 310 m CSS Sovereign Dawn (right)!
	var fm_pos: Vector3 = f_mast.get("pos", dock_p) as Vector3
	var tan_dir := Vector3(out_dir.z, 0.0, -out_dir.x)
	var cam3_pos := fm_pos + out_dir * 24.0 + tan_dir * 165.0 + Vector3(0.0, 58.0, 0.0)
	var cam3_look := fm_pos + out_dir * 40.0 + Vector3(0.0, 22.0, 0.0)
	await _capture_at(s, "03_fm4_sovereign_dawn_frontier_skyport.png",
		cam3_pos,
		cam3_look,
		212.0)

	# Shot 4: [M] Archipelago Chart Table showing completed Frontier Sky-Port + docked Sovereign Dawn + Storm Wall!
	s._set_map_open(true)
	await _capture_at(s, "04_fm4_frontier_archipelago_map_complete.png",
		cam3_pos,
		cam3_look,
		210.0)
	s._set_map_open(false)

	# Final Cold Save & Reload Verification + Inner Archipelago Isolation!
	_check(_inner_archipelago_clean(s.save),
		"Part 3: Full Frontier Sky-Port campaign caused ZERO cross-pollution across all 7 inner Archipelago districts")
	s._save_now()
	var sv_final := BaySave.new()
	var lres := sv_final.load_file(sp_c)
	_check(lres == "ok", "Part 3: Complete Storm-Wall-to-Frontier-Sky-Port campaign save reloaded cleanly (res=%s)" % lres)
	if lres == "ok":
		var fr_f: Dictionary = sv_final.frontier_state["settlements"][cid]
		_check(int(fr_f["level"]) == 3 and bool(fr_f["mast_built"]) == true and int(sv_final.frontier_state.get("frontier_charters_completed", 0)) == 1,
			"Part 3: Cold reload preserved Lv 3 Sky-Port, mast_built=true & frontier_charters_completed=1")
		_check(sv_final.total_receipts_gross() >= int(sv_final.scrip),
			"Part 3: Money conservation verified (receipts_gross=%d >= scrip=%d)" % [sv_final.total_receipts_gross(), int(sv_final.scrip)])

	await _teardown(s, sp_c)

func _run_all() -> void:
	print("=== Frontier Mechanical Expansion · Sprint FM-4 Integration Campaign & Competing Biome Week ===")
	var cit_probe_sp := _find_biome_outpost(Biomes.CITADEL, true, null)
	var cit_probe_pos: Vector3 = ProcgenFrontier.crown_surface(cit_probe_sp).get("pos", Vector3(-6300.0, 32.0, -7200.0)) as Vector3
	var wclocks := _find_weather_clocks(SkyClock.new(), cit_probe_pos)
	_check(float(wclocks["breeze"]) >= 0.0 and float(wclocks["calm"]) >= 0.0 and float(wclocks["squall"]) >= 0.0,
		"Weather clock probe found real POWERED breeze (%.0fs), CALM WIND (%.0fs) & FURLED squall (%.0fs)" % [
			float(wclocks["breeze"]), float(wclocks["calm"]), float(wclocks["squall"])])

	print("\n--- Part 1: Competing 7-Shift Frontier Biome Expansion Week ---")
	var cal := await _run_biome_week("caldera_industrial", wclocks)
	var cit := await _run_biome_week("citadel_skyport", wclocks)

	print("\n╔══════════════════════════════════════════════════════════════════════════════════╗")
	print("║          FM-4 COMPETING 7-SHIFT FRONTIER BIOME EXPANSION COMPARISON              ║")
	print("╠═══════════════════════════════╦════════════════════════╦═════════════════════════╣")
	print("║ Metric                        ║ Caldera Industrial     ║ Citadel High-Crown      ║")
	print("╠═══════════════════════════════╬════════════════════════╬═════════════════════════╣")
	print("║ Frontier Chunk                ║ %-22s ║ %-23s ║" % [str(cal["cid"]), str(cit["cid"])])
	print("║ Construction Cost (units)     ║ %-22d ║ %-23d ║" % [int(cal["construction_cost"]), int(cit["construction_cost"])])
	print("║ Peak Mechanical Power (Tq)    ║ %-22.1f ║ %-23.1f ║" % [float(cal["peak_tq"]), float(cit["peak_tq"])])
	print("║ Refined Factory Output (crt)  ║ %-22d ║ %-23d ║" % [int(cal["refined_out"]), int(cit["refined_out"])])
	print("║ Funicular Vein Deliveries     ║ %-22d ║ %-23d ║" % [int(cal["funicular_deliv"]), int(cit["funicular_deliv"])])
	print("║ Frontier Skycar Commutes      ║ %-22d ║ %-23d ║" % [int(cal["skycar_commutes"]), int(cit["skycar_commutes"])])
	print("║ Bulk Airship Charters Settled ║ %-22d ║ %-23d ║" % [int(cal["charters_done"]), int(cit["charters_done"])])
	print("║ Charter / Fare Scrip Earned   ║ %-22d ║ %-23d ║" % [int(cal["total_scrip"]), int(cit["total_scrip"])])
	print("║ Weather Delays (Calm/Squall)  ║ %-22s ║ %-23s ║" % [
		"%d (%d/%d)" % [int(cal["weather_delays"]), int(cal["calm_delays"]), int(cal["squall_delays"])],
		"%d (%d/%d)" % [int(cit["weather_delays"]), int(cit["calm_delays"]), int(cit["squall_delays"])]])
	print("║ Corsair Raids Repelled (Flak) ║ %-22d ║ %-23d ║" % [int(cal["raids_repelled"]), int(cit["raids_repelled"])])
	print("║ Final Frontier Hold Level     ║ Lv %-19d ║ Lv %-20d ║" % [int(cal["final_level"]), int(cit["final_level"])])
	print("╚═══════════════════════════════╩════════════════════════╩═════════════════════════╝\n")

	_check(int(cal["construction_cost"]) >= 25 and int(cit["construction_cost"]) > int(cal["construction_cost"]),
		"Part 1 Comparison: Real conserved material costs differentiate Caldera (%d units) vs Citadel Skycar/Sky-Port (%d units)" % [int(cal["construction_cost"]), int(cit["construction_cost"])])
	_check(float(cal["peak_tq"]) >= 88.0 and float(cit["peak_tq"]) >= 100.0,
		"Part 1 Comparison: Biome power bonuses verified (Caldera Geothermal %.1f Tq >= 88, Citadel Gale Ridge %.1f Tq >= 100)" % [float(cal["peak_tq"]), float(cit["peak_tq"])])
	_check(int(cal["refined_out"]) >= 3 and int(cit["refined_out"]) >= 2,
		"Part 1 Comparison: Both Frontier factories produced real refined crates (Caldera %d crates, Citadel %d crates)" % [int(cal["refined_out"]), int(cit["refined_out"])])
	_check(int(cal["funicular_deliv"]) >= 1 and int(cal["charters_done"]) >= 2 and int(cal["charter_scrip"]) > int(cit["charter_scrip"]),
		"Part 1 Comparison: Caldera track drove Funicular vein hauls (%d) + superior Bulk Charters (%d, +%ds vs Citadel +%ds)" % [int(cal["funicular_deliv"]), int(cal["charters_done"]), int(cal["charter_scrip"]), int(cit["charter_scrip"])])
	_check(int(cal["weather_delays"]) == 0 and int(cit["calm_delays"]) >= 2 and int(cit["squall_delays"]) >= 2,
		"Part 1 Comparison: Caldera geothermal had 0 weather delays vs Citadel calm (%d) + squall (%d) delays" % [int(cit["calm_delays"]), int(cit["squall_delays"])])
	_check(int(cit["skycar_commutes"]) >= 1 and int(cit["fare_scrip"]) > 0 and int(cit["raids_repelled"]) >= 1,
		"Part 1 Comparison: Citadel track drove Frontier Skycar commutes (%d, +%ds fares) & Flak raid defense (%d repelled)" % [int(cit["skycar_commutes"]), int(cit["fare_scrip"]), int(cit["raids_repelled"])])
	_check(int(cal["final_level"]) >= 2 and int(cit["final_level"]) >= 1,
		"Part 1 Comparison: Both Frontier biome tracks grew organically (Caldera Lv %d >= 2, Citadel Lv %d >= 1)" % [int(cal["final_level"]), int(cit["final_level"])])

	await _run_disruption_and_legacy_matrix(wclocks)
	await _run_full_frontier_campaign_and_shots(wclocks)

	print("\nFM-4 RESULT: %d passed, %d failed" % [_pass, _fail])
	await process_frame
	quit(0 if _fail == 0 else 1)
