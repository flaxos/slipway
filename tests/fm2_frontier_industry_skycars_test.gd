extends SceneTree
## Frontier Mechanical Expansion · Sprint FM-2 Verification Suite (headless & native 1280x720 High/Low).
## Proves:
##   1. Local-custody Frontier Industry (powered Foundry on claimed Caldera Frontier Island refining
##      local Staging Rack stock, visible 6-slot Output Rack full halt, local rack unload, 0 home teleport).
##   2. Steep-grade Frontier Crown -> Wharf Funicular Incline hauling finite Crown Ore Vein directly
##      down to Frontier Staging Rack, real-load commissioning, Tier-2 Twin-Cart upgrade, and Frontier
##      Heavy Reinforced Cableway (paid strictly from local Frontier Staging Rack).
##   3. Earned Frontier Wharf <-> Crown Passenger Skycar with BayNavGraph multi-modal footpath edges,
##      powered test-run commissioning, named Pioneer Operator exclusivity, real simulated commuting
##      (0 cloning/teleporting, reconciled 2-scrip fares -> trade_receipts & frontier_state.commutes),
##      severe-squall safe closure, and power-loss brake-hold + 0.42x Hand-Crank Evacuation.
##   4. Spatial 3D mechanical audio live/silent gating on Frontier vs evicted inner Bay.
##   5. Full chunk eviction/re-entry visibility sync across ALL 7 Frontier visual subsystems + cold reload.

const Bay = preload("res://game/bay/bay_main.tscn")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayCivic = preload("res://game/bay/bay_civic.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const Biomes = preload("res://game/biomes.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var checks_passed := 0
var capture_dir := ""
var is_low := false
var save_path := "user://fm2-frontier-industry-skycars-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok:
		checks_passed += 1
	else:
		failures += 1
		push_error("FAIL: " + label)

func step(keys := {}) -> void:
	scene.step_input(DT, {"power": 0.0, "nose": 0.0, "turn": 0.0, "walk": 0.0, "walk_turn": 0.0, "keys": keys})

func tap(code: int) -> void:
	step({code: true})
	step()

func boot(clean := true) -> void:
	if clean and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func _find_caldera_outpost() -> Dictionary:
	for cx in range(-7, 8):
		for cz in range(-7, 8):
			if not ProcgenFrontier.is_frontier_chunk(cx, cz):
				continue
			var sp := ProcgenFrontier.describe_chunk(cx, cz)
			if str(sp.get("poi", "")) == "outpost" and str(sp.get("biome_id", "")) == Biomes.CALDERA:
				var dp: Vector3 = sp["dock_pos"]
				var cp: Vector3 = ProcgenFrontier.crown_surface(sp)["pos"]
				var hd := Vector2(dp.x - cp.x, dp.z - cp.z).length()
				if hd >= 48.0 and (cp.y - dp.y) / hd <= 0.78:
					return sp
	return {}

func _move_craft(p: Vector3, yaw := 0.0, wet := true, spd := 0.0) -> void:
	scene.mode = "craft"
	scene.pilot_walk.active = false
	scene.pilot_walk.visible = false
	scene.sim.pos = p
	scene.sim.yaw = yaw
	scene.sim.speed = spd
	scene.sim.wet = wet
	scene._update_conditions(true)
	scene._sync_world_views(0.016)

func _stage_cargo_via_albatross(dock_p: Vector3, items: Dictionary) -> void:
	_move_craft(dock_p + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
	var batch: Dictionary = {}
	var batch_n := 0
	for k in items:
		var rem := int(items[k])
		while rem > 0:
			var take := mini(rem, 8 - batch_n)
			batch[k] = int(batch.get(k, 0)) + take
			batch_n += take
			rem -= take
			if batch_n >= 8:
				scene.save.vehicle_cargo["craft"] = {
					"lot_id": scene.save.alloc_lot_id(),
					"origin": "first_light",
					"mark": "FL -> CALDERA FR",
					"items": batch.duplicate(),
				}
				tap(KEY_F)
				batch.clear()
				batch_n = 0
	if batch_n > 0:
		scene.save.vehicle_cargo["craft"] = {
			"lot_id": scene.save.alloc_lot_id(),
			"origin": "first_light",
			"mark": "FL -> CALDERA FR",
			"items": batch.duplicate(),
		}
		tap(KEY_F)

func _capture_at(id: String, cam_pos: Vector3, look_at_pos: Vector3, clock_val: float) -> void:
	if capture_dir.is_empty():
		return
	var saved_clock: float = scene.clock
	scene.clock = clock_val
	scene._update_conditions(true)
	if scene.cockpit_hud != null:
		scene.cockpit_hud.tick_radio(15.0)
	scene._sync_world_views(0.016)
	scene._update_hud(0.016)
	scene.cam.global_position = cam_pos
	scene.cam.look_at(look_at_pos)
	scene.cam.fov = 58.0
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var prefix := "low_" if is_low else ""
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "FM-2 1280x720 frame " + prefix + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(prefix + id + ".png")) == OK, "Saved capture " + prefix + id)
	scene.clock = saved_clock
	scene._update_conditions(true)

func _find_clear_clock() -> float:
	var base_t := maxf(float(scene.clock), 160.0)
	for i in 120:
		var t := base_t + float(i) * 4.0
		if not BaySkycars.is_severe_squall(t, scene.sky_clock):
			return t
	return base_t + 8.0

func _find_squall_clock() -> float:
	for i in 300:
		var t := 120.0 + float(i) * 6.0
		if BaySkycars.is_severe_squall(t, scene.sky_clock):
			return t
	return -1.0

class AudioProbe:
	var last_sources: Dictionary = {}
	func sync_mechanical_audio(src: Dictionary) -> void:
		last_sources = src.duplicate(true)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			is_low = true
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(1280, 720)

	var sp_cal := _find_caldera_outpost()
	check(not sp_cal.is_empty(), "Found deterministic Caldera Frontier Outpost with buildable incline slope")
	var cal_cid := str(sp_cal["id"])
	var cal_sid := BayEngineering.frontier_site_id(cal_cid)
	var cal_dock: Vector3 = sp_cal["dock_pos"]
	var cal_crown_info: Dictionary = ProcgenFrontier.crown_surface(sp_cal)
	var cal_crown: Vector3 = cal_crown_info["pos"]
	var cal_crown_half: Vector2 = cal_crown_info.get("half", Vector2(28.0, 28.0))
	var cal_rim_r := minf(cal_crown_half.x, cal_crown_half.y) * 0.82
	var cal_geo: Vector3 = ProcgenFrontier.frontier_geothermal_pos(sp_cal)
	var cal_out := Vector3(cal_dock.x - cal_crown.x, 0.0, cal_dock.z - cal_crown.z).normalized()
	if cal_out.length_squared() < 0.01:
		cal_out = Vector3.FORWARD
	var cal_side := Vector3(-cal_out.z, 0.0, cal_out.x)

	await boot(true)
	# Seed isolated Frontier unlock, 2 hired crew residents & claim resources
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
	scene.save.resources["planks"] = 10
	scene.save.resources["fittings"] = 8
	scene.save.resources["brass"] = 8
	scene.save.resources["volcanic_ore"] = 10
	scene.save.resources["driftwood"] = 10
	scene.save.resources["ingot_metal"] = 0
	scene.save.cable_spools = 4
	scene.save.residents = [
		{"id": "crew_maren", "name": "Maren", "role": "Rigging Hand", "job": "rigging"},
		{"id": "crew_kip", "name": "Kip", "role": "Deck Gunner", "job": "gunner"},
	]
	scene.visitors.sync_residents(scene.save, scene.bay_builder, scene.skycars)

	# 1. Claim Caldera Frontier Island via real [F] -> registers Crown Vein & NavGraph immediately!
	_move_craft(cal_dock + Vector3(-14.0, 0.35, 14.0), 0.4, true, 0.0)
	tap(KEY_F)
	check(scene.save.frontier_claims.has(cal_cid), "Claimed Caldera Frontier Island (%s) via [F]" % cal_cid)
	# Immediately enlist both Maren & Kip onto Pioneer Crew so zero false First Light bed-path warnings appear!
	check(bool(BayVisitors.assign_pioneer_resident(scene.save, "crew_maren").get("ok", false)), "Posted Maren to Frontier Pioneer Crew before Frontier industrial commissioning")
	check(bool(BayVisitors.assign_pioneer_resident(scene.save, "crew_kip").get("ok", false)), "Posted Kip to Frontier Pioneer Crew (zero cloning)")
	scene.visitors.sync_residents(scene.save, scene.bay_builder, scene.skycars)
	scene.visitors._step_bed_accessibility(scene.save)
	check(not bool((scene.save.residents[0] as Dictionary).get("short_shift", false)) and not bool((scene.save.residents[1] as Dictionary).get("short_shift", false)), "Frontier Pioneers have zero false First Light bed-path short_shift warnings")
	# Bidirectional exclusivity: Frontier Pioneers excluded from inner-Bay AI fleet, Tessa evening ferry & First Light raid gunners!
	check(BayFleet.free_pilot_ids(scene.save).is_empty(), "BayFleet.free_pilot_ids strictly excludes Frontier Pioneers")
	check(BayCivic._find_rested_pilot(scene.save).is_empty(), "BayCivic._find_rested_pilot strictly excludes Frontier Pioneers")
	check(scene.raids._gunner_count(scene.save) == 0, "BayRaids._gunner_count strictly excludes Frontier Pioneers")
	check(str(scene.save.tier) == "derelict_cove", "Frontier claim alone does not falsely promote First Light Bay tier")
	var rem_ep_id := "remote:" + cal_sid
	check(scene.logistics.endpoints.has(rem_ep_id), "Claimed Frontier Crown Vein immediately registered in BayLogistics (%s)" % rem_ep_id)
	var cal_rack_p := BayEngineering.rack_world_pos(cal_sid)
	var cal_dep_p := BayEngineering.deposit_world_pos(cal_sid)

	# 2. LOCAL-CUSTODY FRONTIER INDUSTRY (Geothermal 90 Tq Waterwheel -> Foundry Furnace)
	var home_ore0 := int(scene.save.resources["volcanic_ore"])
	var home_ingot0 := int(scene.save.resources["ingot_metal"])
	_stage_cargo_via_albatross(cal_dock, {"planks": 4, "scrap": 6, "rope": 2, "fittings": 2, "volcanic_ore": 4, "coal_coke": 4})
	var ww_pos := cal_geo + Vector3(-2.0, 0.0, 0.0)
	var fnd_pos := cal_geo + Vector3(2.2, 0.0, 0.0)
	var ww: Dictionary = scene.bay_builder.place_piece("waterwheel_mill", ww_pos, 0.0, false, scene.save)
	var fnd: Dictionary = scene.bay_builder.place_piece("foundry_furnace", fnd_pos, 0.0, false, scene.save)
	check(not ww.is_empty() and not fnd.is_empty(), "Built Geothermal Waterwheel + Foundry Furnace on Frontier Dock paid from local Rack")
	check(int(scene.save.resources["volcanic_ore"]) == home_ore0, "Frontier building untouched Home Warehouse")
	# Switch Foundry to ore smelting (smelt_ore_ingots: 1 volcanic_ore + 1 coal_coke -> 2 ingot_metal + 1 brass) & run strictly from local Rack!
	var cyc: Dictionary = BayIndustry.cycle_recipe(scene.save, scene.bay_builder, str(fnd["id"]), "smelt_ore_ingots")
	check(bool(cyc.get("ok", false)), "Switched Frontier Foundry recipe to smelt_ore_ingots")
	var lb1: Dictionary = BayIndustry.load_batch(scene.save, scene.bay_builder, str(fnd["id"]))
	check(bool(lb1.get("ok", false)), "Loaded Foundry smelt_ore_ingots batch strictly from local Frontier Staging Rack")
	check(int(scene.save.resources["volcanic_ore"]) == home_ore0, "Foundry batch drew zero Home Warehouse Volcanic Ore")
	var clear_t := _find_clear_clock()
	scene.clock = clear_t
	for _i in 660:  # ~11 s -> completes smelt_ore_ingots batch!
		scene.power_net.step(DT, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
		scene.industry.step(DT, scene.save, scene.bay_builder, scene.power_net, scene.logistics)
	var fnd_st: Dictionary = scene.save.industry_stations.get(str(fnd["id"]), {})
	var fnd_rack: Array = fnd_st.get("output_rack", [])
	check(fnd_rack.size() >= 3 and str(fnd_rack[0]) == "ingot_metal", "Frontier Foundry smelted +2 Ingot Metal & +1 Brass onto visible 6-slot Output Rack (got %d)" % fnd_rack.size())

	# Fill Output Rack to 6/6 -> verify OUTPUT RACK FULL halt without burning extra input!
	while fnd_rack.size() < 6:
		fnd_rack.append("ingot_metal")
	var lb2: Dictionary = BayIndustry.load_batch(scene.save, scene.bay_builder, str(fnd["id"]))
	check(bool(lb2.get("ok", false)), "Loaded 2nd Foundry batch into input_buf")
	scene.industry.step(0.5, scene.save, scene.bay_builder, scene.power_net, scene.logistics)
	check(str(fnd_st.get("halted_reason", "")) == "OUTPUT RACK FULL", "Full Frontier Foundry 6/6 Output Rack visibly halts production")
	check(int((fnd_st["input_buf"] as Dictionary).get("volcanic_ore", 0)) == 1, "Halted full Foundry burned zero extra input")
	# Capture Shot 1: Running/loaded Frontier Foundry + 6-slot Output Rack beside 90 Tq Geothermal Waterwheel!
	await _capture_at("fm2-01-frontier-foundry-and-waterwheel", cal_geo + cal_out * 13.5 + cal_side * 10.0 + Vector3(0.0, 5.8, 0.0), cal_geo + Vector3(0.0, 1.8, 0.0), 588.0)

	# Unload outputs -> credits strictly to local Frontier Staging Rack (0 Home Warehouse leak!)
	var rack_ingots_before := int(BayEngineering.rack_items(scene.save, cal_sid).get("ingot_metal", 0))
	var col_res: Dictionary = BayIndustry.collect_output(scene.save, scene.bay_builder, str(fnd["id"]))
	check(bool(col_res.get("ok", false)) and int(col_res.get("count", 0)) == 6, "Collected 6 refined outputs from Frontier Foundry Output Rack")
	check(int(BayEngineering.rack_items(scene.save, cal_sid).get("ingot_metal", 0)) > rack_ingots_before, "Collected Ingot Metal went strictly into local Frontier Staging Rack")
	check(int(scene.save.resources["ingot_metal"]) == home_ingot0, "Zero Ingot Metal leaked into First Light Home Warehouse")

	# 3. STEEP CROWN -> WHARF FRONTIER FUNICULAR INCLINE (hauling Crown Ore Vein!) + TIER-2 + HEAVY CABLEWAY
	# Stage exact Funicular + Counterweight + Waterwheel + Upgrade + Steel Pylon + Heavy Cable bills via real Albatross drops (<= 32 cap each)
	scene.save.staging_racks[cal_sid]["items"] = {}
	_stage_cargo_via_albatross(cal_dock, {"planks": 12, "scrap": 10, "rope": 4, "fittings": 2, "gears": 2, "reinforced_cable": 2})
	var fun_low_pos := cal_rack_p - cal_side * 4.0 + cal_out * 2.0
	var fun_ww_pos := fun_low_pos - cal_side * 3.2
	var fun_hi_pos := cal_dep_p - cal_side * 5.2
	var cw_pos := fun_hi_pos - cal_side * 4.4
	var fun_low: Dictionary = scene.bay_builder.place_piece("funicular_station", fun_low_pos, 0.0, false, scene.save)
	var fun_hi: Dictionary = scene.bay_builder.place_piece("funicular_station", fun_hi_pos, 0.0, false, scene.save)
	var fun_cw: Dictionary = scene.bay_builder.place_piece("stone_counterweight", cw_pos, 0.0, false, scene.save)
	var fun_ww: Dictionary = scene.bay_builder.place_piece("waterwheel_mill", fun_ww_pos, 0.0, false, scene.save)
	check(not fun_low.is_empty() and not fun_hi.is_empty() and not fun_cw.is_empty() and not fun_ww.is_empty(), "Built lower+upper Funicular Terminals, Counterweight & Waterwheel on Frontier Island")
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	var inc_add: Dictionary = scene.freight.add_incline(str(fun_hi["id"]), str(fun_low["id"]), scene.save, scene.bay_builder, fun_low_pos, false)
	check(bool(inc_add.get("ok", false)), "Laid steep-grade Frontier Crown -> Wharf Funicular Incline (%s)" % str(inc_add.get("reason", "ok")))
	var inc_id := str((inc_add.get("incline", {}) as Dictionary).get("id", ""))
	scene.freight.ensure_visuals(scene.save, scene.bay_builder)

	# Top up rack with exact upgrade & heavy cable materials via 2nd real Albatross drop!
	_stage_cargo_via_albatross(cal_dock, {"planks": 4, "scrap": 4, "fittings": 2, "gears": 1, "reinforced_cable": 2})
	var upg_res: Dictionary = scene.freight.upgrade_incline(inc_id, scene.save, scene.bay_builder, fun_low_pos)
	check(bool(upg_res.get("ok", false)), "Upgraded Frontier Funicular to Tier-2 Twin-Cart Drive from local Frontier Rack")

	# Step until Crown Vein ore chutes into upper terminal, descends steep incline, commissions & unloads to Frontier Staging Rack!
	var vein_before := BayEngineering.deposit_charges_left(scene.save, cal_sid)
	var rack_ore_before := int(BayEngineering.rack_items(scene.save, cal_sid).get("volcanic_ore", 0))
	var rack_scrap_before := int(BayEngineering.rack_items(scene.save, cal_sid).get("scrap", 0))
	for _i in 2400:  # up to 40 s real-time steep haul -> reaches 3 deliveries (Lv 0 -> Lv 1 promotion!)
		scene.power_net.step(DT, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
		scene.freight.step(DT, scene.save, scene.bay_builder, scene.power_net, scene.logistics, scene.visitors)
		if scene.freight.total_incline_deliveries >= 3:
			break
	var vein_after := BayEngineering.deposit_charges_left(scene.save, cal_sid)
	var rack_ore_after := int(BayEngineering.rack_items(scene.save, cal_sid).get("volcanic_ore", 0))
	var rack_scrap_after := int(BayEngineering.rack_items(scene.save, cal_sid).get("scrap", 0))
	check(scene.freight.total_incline_deliveries >= 3, "Frontier Funicular completed >= 3 real downhill vein hauls (%d deliveries)" % scene.freight.total_incline_deliveries)
	check(int((scene.save.staging_racks[cal_sid] as Dictionary).get("deposit_spent", 0)) >= 3, "Frontier Crown Vein physically depleted (>= 3 spent, %d left at promoted cap)" % vein_after)
	check((rack_ore_after + rack_scrap_after) > (rack_ore_before + rack_scrap_before), "Delivered Crown Vein cargo unloaded strictly into Frontier Staging Rack")
	var cal_frec: Dictionary = (scene.save.frontier_state["settlements"] as Dictionary)[cal_cid]
	check(int(cal_frec.get("freight_tons", 0)) >= 3 and int(cal_frec.get("served_shifts", 0)) >= 1, "Frontier Funicular delivery organically incremented frontier_state.freight_tons & served_shifts")
	check(int(cal_frec.get("level", 0)) == 1, "Earned >= 3 Frontier freight deliveries promoted Hold cleanly from Lv 0 -> Lv 1")
	check(int(cal_frec.get("vein_charges", -1)) == BayEngineering.deposit_charges_left(scene.save, cal_sid), "Lv 0 -> Lv 1 promotion kept frontier_state.vein_charges strictly locked to max_v - deposit_spent")
	check(BayEngineering.is_piece_commissioned(scene.save, str(fun_hi["id"])), "Frontier Funicular commissioned through real cargo delivery")

	# Capture Shot 2: High Frontier Crown with cleanly spaced fm_frontier_ore_hopper.glb, Crown Vein, Counterweight & Tier-2 Funicular!
	if scene.frontier_content != null:
		scene.frontier_content.sync_from_save(scene.save)
	scene._freight_summary = scene.freight.hud_summary(scene.save)
	await _capture_at("fm2-02-frontier-crown-ore-hopper-funicular", fun_hi_pos + cal_out * 14.5 - cal_side * 12.0 + Vector3(0.0, 8.2, 0.0), fun_hi_pos.lerp(cal_dep_p, 0.45) + Vector3(0.0, 1.8, 0.0), 575.0)

	# Build a Frontier Heavy Reinforced Cableway (Shift+R / use_heavy=true) from Crown Vein to a Frontier Steel Pylon!
	var pyl_pos := cal_crown - cal_side * 4.0 - cal_out * 3.0
	var pyl: Dictionary = scene.bay_builder.place_piece("steel_truss_pylon", pyl_pos, 0.0, false, scene.save)
	check(not pyl.is_empty(), "Built Frontier Steel Truss Pylon on Crown")
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	var hlink: Dictionary = scene.logistics.add_link(rem_ep_id, "piece:" + str(pyl["id"]), scene.save, false, true)
	check(bool(hlink.get("ok", false)), "Strung Frontier Heavy Reinforced Cableway paid from local Frontier Rack (%s)" % str(hlink.get("reason", "ok")))
	var hlink_ok := false
	for lk in scene.logistics.links:
		if bool((lk as Dictionary).get("heavy", false)) and str((lk as Dictionary).get("heavy_paid_site", "")) == cal_sid:
			hlink_ok = true
	check(hlink_ok, "Frontier Heavy Reinforced Cableway records exact origin custody heavy_paid_site = %s" % cal_sid)

	# 4. EARNED FRONTIER WHARF <-> CROWN PASSENGER SKYCAR (with Cliff-Rim Anchor Tower for wide-open aerial clearance!) + PIONEER COMMUTING + SQUALL RECALL + EVACUATION!
	scene.save.staging_racks[cal_sid]["items"] = {}
	_stage_cargo_via_albatross(cal_dock, {"planks": 10, "ingot_metal": 4, "gears": 4, "fittings": 6, "brass": 2, "scrap": 2, "rope": 2, "reinforced_cable": 2})
	# Place lower Skycar station + platform near seaward Frontier Dock edge, Anchor Tower on seaward Crown Lip, and upper Station + Platform behind rim!
	var sc_low_pos := cal_dock + cal_side * 5.0 + cal_out * 8.5
	var sc_pl_low_pos := sc_low_pos + cal_side * 4.4
	var sc_ww_pos := sc_low_pos - cal_out * 3.1
	var sc_tw_pos := cal_crown + cal_out * cal_rim_r + cal_side * 4.6
	var sc_hi_pos := cal_crown + cal_out * maxf(2.0, cal_rim_r - 12.0) + cal_side * 4.6
	var sc_pl_hi_pos := sc_hi_pos - cal_side * 4.4
	var sc_span := sc_low_pos.distance_to(sc_hi_pos)
	var sc_st_a: Dictionary = scene.bay_builder.place_piece("skycar_drive_station", sc_low_pos, 0.0, false, scene.save)
	var sc_pl_a: Dictionary = scene.bay_builder.place_piece("skycar_boarding_platform", sc_pl_low_pos, 0.0, false, scene.save)
	var sc_ww: Dictionary = scene.bay_builder.place_piece("waterwheel_mill", sc_ww_pos, 0.0, false, scene.save)
	scene.save.staging_racks[cal_sid]["items"] = {}
	_stage_cargo_via_albatross(cal_dock, {"planks": 10, "ingot_metal": 4, "gears": 2, "fittings": 5, "brass": 2, "reinforced_cable": 3})
	var sc_tw: Dictionary = scene.bay_builder.place_piece("skycar_anchor_tower", sc_tw_pos, 0.0, false, scene.save)
	var sc_st_b: Dictionary = scene.bay_builder.place_piece("skycar_drive_station", sc_hi_pos, 0.0, false, scene.save)
	var sc_pl_b: Dictionary = scene.bay_builder.place_piece("skycar_boarding_platform", sc_pl_hi_pos, 0.0, false, scene.save)
	check(not sc_st_a.is_empty() and not sc_pl_a.is_empty() and not sc_tw.is_empty() and not sc_st_b.is_empty() and not sc_pl_b.is_empty() and not sc_ww.is_empty(), "Built Frontier Wharf & Crown Skycar Drive Stations, Rim Anchor Tower, Boarding Platforms & Waterwheel (span=%.1f m)" % sc_span)

	# Rebuild NavGraph -> verify BOTH Frontier Boarding Platforms connect to Frontier Wharf & Crown footpaths!
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
	check(scene.visitors.nav_graph.is_platform_connected_to_footpath(str(sc_pl_a["id"]), str(sc_st_a["id"])), "Frontier Wharf Boarding Platform connected to BayNavGraph footpaths")
	check(scene.visitors.nav_graph.is_platform_connected_to_footpath(str(sc_pl_b["id"]), str(sc_st_b["id"])), "Frontier Crown Boarding Platform connected to BayNavGraph footpaths")

	# String Frontier Skycar Line paid strictly from local Frontier Staging Rack!
	var add_sc: Dictionary = scene.skycars.add_line(str(sc_st_a["id"]), str(sc_st_b["id"]), scene.save, scene.bay_builder, scene.visitors.nav_graph, sc_low_pos, false)
	check(bool(add_sc.get("ok", false)), "Strung Frontier Wharf <-> Crown Passenger Skycar (%s)" % str(add_sc.get("reason", "ok")))
	var lid := str((add_sc.get("line", {}) as Dictionary).get("id", ""))
	scene.skycars.ensure_visuals(scene.save, scene.bay_builder)
	var ln_rec: Dictionary = scene.save.skycar_lines[0] if not scene.save.skycar_lines.is_empty() else {}
	check(str(ln_rec.get("name", "")).find("Wharf") >= 0 and str(ln_rec.get("name", "")).find("Crown") >= 0, "Frontier Skycar carries descriptive Wharf <-> Crown name (%s)" % str(ln_rec.get("name", "")))
	check(str(ln_rec.get("paid_site", "")) == cal_sid, "Frontier Skycar recorded exact local custody paid_site = %s" % cal_sid)

	# Power & run Commissioning Test Run!
	scene.clock = clear_t
	scene.power_net.step(0.1, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	var tr_res: Dictionary = scene.skycars.start_test_run(lid, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph, scene.clock, scene.sky_clock)
	check(bool(tr_res.get("ok", false)), "Started Frontier Skycar commissioning test run (%s)" % str(tr_res.get("reason", "ok")))
	for _i in 1200:
		scene.power_net.step(DT, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
		scene.skycars.step(DT, scene.clock, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)
		if bool(ln_rec.get("commissioned", false)):
			break
	check(bool(ln_rec.get("commissioned", false)), "Frontier Skycar commissioned cleanly via real powered test run")

	# Staff Maren as exclusive Pioneer Operator (already posted to Frontier Pioneer Crew)
	var op_res: Dictionary = scene.skycars.assign_operator(lid, "crew_maren", scene.save, scene.bay_builder, scene.visitors.nav_graph)
	check(bool(op_res.get("ok", false)), "Assigned Maren as dedicated Frontier Skycar Operator (%s)" % str(op_res.get("reason", "ok")))
	check("crew_maren" in (scene.save.frontier_state["pioneer_crew"] as Array), "Frontier Skycar operator registered in frontier_state.pioneer_crew")
	# Active Skycar operator cannot be double-booked via assign_pioneer_resident or BayFleet
	check(not bool(BayVisitors.assign_pioneer_resident(scene.save, "crew_maren").get("ok", true)), "assign_pioneer_resident rejects active Skycar operator double-booking")

	# Step open Skycar service & verify Kip commutes in real simulated time (no teleporting/cloning, reconciled 2-scrip fare!)
	scene.skycars.step(0.05, scene.clock, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
	scene.visitors.sync_residents(scene.save, scene.bay_builder, scene.skycars)
	check(bool(ln_rec.get("service_open", false)), "Frontier Skycar open for staffed commuter service")
	check(scene.visitors.resident_ids_unique(scene.save), "Resident integrity verified (0 cloning before commute)")

	var scrip_before := int(scene.save.scrip)
	var saw_kip_riding := false
	var captured_skycar_shot := false
	var max_kip_step := 0.0
	var prev_kip_pos := Vector3.ZERO
	for _i in 2100:  # up to 35 s simulated commuting
		scene.clock += DT
		scene.power_net.step(DT, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
		scene.skycars.step(DT, scene.clock, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)
		scene.visitors.step(DT, scene.clock, scene.save, scene.bay_builder, scene.bay, scene.raids, scene.logistics, scene.sky_clock.forecast_at(scene.clock), scene.skycars)
		var kip_cn := {}
		for cn in scene.visitors._crew_nodes:
			if str(cn.get("id", "")) == "crew_kip":
				kip_cn = cn
				break
		if not kip_cn.is_empty():
			var kp_now: Vector3 = kip_cn["pos"]
			if prev_kip_pos != Vector3.ZERO:
				max_kip_step = maxf(max_kip_step, kp_now.distance_to(prev_kip_pos))
			prev_kip_pos = kp_now
			if str(kip_cn.get("state", "")) == "RIDING_SKYCAR":
				saw_kip_riding = true
				# Capture Shot 3 close-up 3/4 view directly on the live mid-air brass Skycar cabin carrying Kip above the Caldera slope!
				var c0_prog := float(((ln_rec["cabins"] as Array)[0] as Dictionary).get("progress", 0.0))
				var c1_prog := float(((ln_rec["cabins"] as Array)[1] as Dictionary).get("progress", 0.0))
				if not captured_skycar_shot and ((c0_prog >= 0.30 and c0_prog <= 0.52) or (c1_prog >= 0.30 and c1_prog <= 0.52)):
					captured_skycar_shot = true
					scene._skycar_summary = scene.skycars.hud_summary(scene.save)
					scene._freight_summary = scene.freight.hud_summary(scene.save)
					var cab_p: Vector3 = scene.skycars.passenger_world_pos("crew_kip", scene.save, scene.bay_builder)
					if cab_p == Vector3.ZERO:
						cab_p = kp_now
					await _capture_at("fm2-03-frontier-skycar-midair-commute", cab_p + cal_out * 14.5 + cal_side * 12.5 + Vector3(0.0, 2.8, 0.0), cab_p + Vector3(0.0, 0.4, 0.0), scene.clock)
		if int(ln_rec.get("trips_completed", 0)) >= 1:
			break

	if not captured_skycar_shot:
		scene._skycar_summary = scene.skycars.hud_summary(scene.save)
		var mid_fb := sc_low_pos.lerp(sc_hi_pos, 0.45) + Vector3(0.0, 3.5, 0.0)
		await _capture_at("fm2-03-frontier-skycar-midair-commute", mid_fb + cal_out * 15.0 + cal_side * 12.0 + Vector3(0.0, 3.2, 0.0), mid_fb, scene.clock)

	check(saw_kip_riding, "Pioneer commuter Kip physically boarded and rode inside the Frontier Skycar cabin")
	check(max_kip_step <= 1.25, "Continuous simulated commute movement with zero teleportation (max step %.2f m)" % max_kip_step)
	check(int(ln_rec.get("trips_completed", 0)) >= 1 and int(ln_rec.get("fares_collected", 0)) >= 2, "Frontier Skycar completed crossing & collected 2-scrip fare")
	check(int(scene.save.scrip) == scrip_before + int(ln_rec.get("fares_collected", 0)), "Commuter fare scrip matches fares_collected exact 1:1")
	check(scene.save.total_receipts_gross() >= int(ln_rec.get("fares_collected", 0)), "Frontier Skycar fares reconciled in trade_receipts")
	check(int(cal_frec.get("commutes", 0)) >= 1, "Frontier Skycar crossing organically incremented frontier_state.commutes")
	var inner_leaked := 0
	for dk_chk in (scene.save.archipelago_growth["districts"] as Dictionary):
		var dd_chk: Dictionary = (scene.save.archipelago_growth["districts"] as Dictionary)[dk_chk]
		inner_leaked += int(dd_chk.get("freight_tons", 0)) + int(dd_chk.get("commutes", 0))
	check(inner_leaked == 0, "Zero Frontier freight/commutes leaked into inner-Archipelago archipelago_growth (got %d)" % inner_leaked)
	check(scene.visitors.resident_ids_unique(scene.save), "Zero resident cloning after Frontier Skycar crossing")

	# 5. Severe Squall Safe-Closure + Power-Loss Brake Hold & 0.42x Hand-Crank Evacuation!
	var sq_t := _find_squall_clock()
	check(sq_t > 0.0, "Found deterministic squall clock for Frontier Skycar safe-closure test")
	if sq_t > 0.0:
		scene.skycars.step(0.1, sq_t, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)
		check(not bool(ln_rec.get("service_open", true)) and str(ln_rec.get("closed_reason", "")).find("SQUALL") >= 0, "Frontier Skycar safely closes during severe squalls")
	# Restore clear weather (monotonically forward!), board Kip into Cabin 1, move mid-span, cut power -> brake_held -> 0.42x Hand-Crank Evacuate safely!
	scene.clock = _find_clear_clock()
	scene.skycars.step(0.1, scene.clock, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)
	var cab0: Dictionary = (ln_rec["cabins"] as Array)[0]
	cab0["state"] = "in_transit"
	cab0["progress"] = 0.52
	cab0["dir"] = 1
	cab0["origin_end"] = 0
	cab0["passengers"] = ["crew_kip"]
	# Cut Skycar waterwheel power (deconstruct sc_ww temporarily) -> verify brake_held & safe 0.42x evacuation!
	scene.bay_builder.deconstruct_piece(str(sc_ww["id"]), scene.save, true, false)
	scene.power_net.step(0.1, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	scene.skycars.step(0.1, scene.clock, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)
	check(str(cab0.get("state", "")) == "brake_held" and (cab0["passengers"] as Array).has("crew_kip"), "Power loss mid-crossing triggers safe brake_held preserving onboard Pioneer passenger")
	var ev_res: Dictionary = scene.skycars.engage_hand_crank_evac(lid, scene.save)
	check(bool(ev_res.get("ok", false)), "Engaged 0.42x Hand-Crank Evacuation on Frontier Skycar")
	for _i in 2400:
		scene.skycars.step(DT, scene.clock, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)
		if (cab0["passengers"] as Array).is_empty():
			break
	check((cab0["passengers"] as Array).is_empty() and str(cab0.get("state", "")) in ["docked_a", "docked_b"], "0.42x Hand-Crank Evacuation safely docked Frontier Skycar & disembarked Kip")
	# Rebuild Skycar waterwheel so Frontier Skycar runs live again for audio & cold reload!
	sc_ww = scene.bay_builder.place_piece("waterwheel_mill", sc_ww_pos, 0.0, false, scene.save)
	scene.power_net.step(0.1, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	scene.skycars.step(0.1, scene.clock, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)

	# 6. Spatial 3D Mechanical Audio Live vs Silent Gating on Frontier vs Evicted Inner Bay!
	# Ensure Foundry & Funicular are actively running for pre-eviction mech_gears & mech_cable checks!
	fnd_st["output_rack"] = []
	scene.power_net.step(0.1, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
	scene.industry.step(0.1, scene.save, scene.bay_builder, scene.power_net, scene.logistics)
	for _mf in 40:
		scene.freight.step(0.1, scene.save, scene.bay_builder, scene.power_net, scene.logistics, scene.visitors)
		var ist_chk: Dictionary = scene.freight._incline_status.get(inc_id, {}) as Dictionary
		if bool(ist_chk.get("moving", false)):
			break
	var ap := AudioProbe.new()
	scene.bay_ambience.sync_mechanical_audio(ap, scene.bay_builder, scene.power_net, scene.industry, scene.logistics, scene.freight, scene.skycars, scene.archipelago_growth, scene.sky_clock, scene.clock, cal_dock, scene.save)
	check(bool((ap.last_sources["mech_waterwheel"] as Dictionary).get("active", false)), "Spatial audio activates mech_waterwheel on Caldera Frontier Hold")
	check(bool((ap.last_sources["mech_gears"] as Dictionary).get("active", false)), "Spatial audio activates mech_gears while Frontier Foundry actively runs")
	check(bool((ap.last_sources["mech_cable"] as Dictionary).get("active", false)), "Spatial audio activates mech_cable while Frontier Funicular actively hauls")
	check(bool((ap.last_sources["mech_skycar_bell"] as Dictionary).get("active", false)), "Spatial audio activates mech_skycar_bell while Frontier Skycar service is open")

	# P1 Round 2 Regression Guards: Empty active Frontier Staged Site shows 0 phantom pad crates, AND Frontier lantern festoon hides cleanly on eviction!
	var stg_probe: Dictionary = scene.bay_builder.stake_site("watch_lantern_shack", cal_dock - cal_side * 6.5 + cal_out * 4.0, 0.0, scene.save)
	var stg_eid := "site:" + str(stg_probe.get("id", ""))
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	scene.logistics._sync_crane_and_pad_visuals()
	scene._sync_frontier_visibility()
	var phantom_crates := 0
	if scene.logistics._pad_visuals.has(stg_eid):
		for pm_c in (scene.logistics._pad_visuals[stg_eid] as Array):
			if is_instance_valid(pm_c) and (pm_c as Node3D).visible:
				phantom_crates += 1
	check(not stg_probe.is_empty() and phantom_crates == 0, "Active empty Frontier staged site displays 0 phantom delivery-pad crates (got %d)" % phantom_crates)
	if not stg_probe.is_empty():
		scene.bay_builder.deconstruct_piece(str(stg_probe["id"]), scene.save, true, false, scene.logistics)
		scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
	# Spawn a Frontier festoon between two Frontier dock points and verify eviction hides it!
	var f_count_before: int = scene.bay_ambience.lantern_festoons.size()
	scene.bay_ambience._spawn_festoon(cal_dock + Vector3(0.0, 3.0, 0.0), cal_dock + cal_side * 8.0 + Vector3(0.0, 3.0, 0.0))
	var fr_festoon: Node3D = scene.bay_ambience.lantern_festoons[f_count_before] if scene.bay_ambience.lantern_festoons.size() > f_count_before else null
	check(fr_festoon != null and Vector2(fr_festoon.position.x, fr_festoon.position.z).length() >= 4000.0, "Frontier lantern festoon parent positioned at real Frontier coordinates (not origin)")

	# 7. Complete Chunk Eviction Visibility Lifecycle across ALL 7 Frontier Visual Subsystems!
	_move_craft(Vector3(-320.0, 28.0, 620.0), 0.0, false, 24.0)
	check(fr_festoon == null or not fr_festoon.visible, "Evicted Frontier lantern festoon hidden (visible=false) upon return to First Light Bay")
	check(scene.frontier.active_chunks.is_empty(), "Returning to First Light Bay evicted all Frontier chunks")
	check(int(scene.bay_builder.sync_frontier_piece_visibility(scene.frontier)["visible_frontier_pieces"]) == 0, "Evicted Frontier KitPieces hidden (0 visible)")
	check(int(scene.power_net.sync_gauge_visibility(scene.bay_builder)["visible_gauges"]) == 0, "Evicted Frontier PowerGauges hidden (0 visible)")
	check(int(scene.industry.sync_visual_visibility(scene.bay_builder)["visible_station_visuals"]) == 0, "Evicted Frontier Industry 6-slot racks hidden (0 visible)")
	check(int(scene.freight.sync_visual_visibility(scene.bay_builder)["visible_inclines"]) == 0, "Evicted Frontier Funicular tracks/carts hidden (0 visible)")
	check(int(scene.skycars.sync_visual_visibility(scene.bay_builder)["visible_skycars"]) == 0, "Evicted Frontier Skycar cables/cabins hidden (0 visible)")
	check(int(scene.logistics.sync_frontier_visual_visibility(scene.frontier)["visible_frontier_links"]) == 0, "Evicted Frontier Heavy Cableways hidden (0 visible)")
	check(int(scene.visitors.sync_pioneer_visibility(scene.frontier)["visible_pioneers"]) == 0, "Evicted Frontier Pioneer avatars hidden (0 visible)")

	# Verify evicted Frontier waterwheel, foundry, cableway & Skycar bell ALL stay silent at First Light Bay!
	scene.bay_ambience.sync_mechanical_audio(ap, scene.bay_builder, scene.power_net, scene.industry, scene.logistics, scene.freight, scene.skycars, scene.archipelago_growth, scene.sky_clock, scene.clock, Vector3(-320.0, 2.0, 620.0), scene.save)
	check(not bool((ap.last_sources["mech_gears"] as Dictionary).get("active", true)), "Evicted Frontier Foundry stays silent at First Light Bay")
	check(not bool((ap.last_sources["mech_cable"] as Dictionary).get("active", true)), "Evicted Frontier Funicular/Cableway stays silent at First Light Bay")
	check(not bool((ap.last_sources["mech_skycar_bell"] as Dictionary).get("active", true)), "Evicted Frontier Skycar bell stays silent at First Light Bay")

	# 7b. Frontier Deconstruction Refund Conservation, Full-Rack Refusal, Bed-Survey Isolation & Multi-Island Pioneer Check!
	_move_craft(cal_dock + Vector3(-16.0, 0.35, 16.0), 0.4, true, 0.0)
	# Build a Frontier Watch Lantern Shack (bed-providing piece!) & verify First Light Bay's bed_survey reports ZERO blocked inner beds!
	scene.save.staging_racks[cal_sid]["items"] = {}
	_stage_cargo_via_albatross(cal_dock, {"driftwood": 6, "scrap": 4, "planks": 4})
	var fr_bunk: Dictionary = scene.bay_builder.place_piece("watch_lantern_shack", cal_dock - cal_side * 6.5 + cal_out * 4.0, 0.0, false, scene.save)
	check(not fr_bunk.is_empty(), "Built Frontier Watch Lantern Shack (bed piece) from local Frontier Staging Rack")
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder, scene.save)
	check(int(scene.visitors.bed_survey(scene.bay_builder)["blocked_beds"]) == 0, "Frontier bed-providing piece never pollutes First Light Bay bed_survey blocked_beds")
	if not fr_bunk.is_empty():
		# Fill Frontier Staging Rack to 32/32 -> verify BayBuilder.can_deconstruct refuses dismantling Frontier piece!
		var r_it: Dictionary = scene.save.staging_racks[cal_sid]["items"]
		var cur_rk := BayEngineering.rack_total_count(scene.save, cal_sid)
		r_it["driftwood"] = int(r_it.get("driftwood", 0)) + (BayEngineering.RACK_CAP - cur_rk)
		check(not bool(scene.bay_builder.can_deconstruct(str(fr_bunk["id"]), scene.save)["ok"]), "Full Frontier Staging Rack refuses deconstructing Frontier piece (zero item deletion)")
		# Clear rack space -> deconstruct refunds 100% locally into Frontier Rack with ZERO Home Warehouse leak!
		r_it.clear()
		var home_dw_pre_dec := int(scene.save.resources["driftwood"])
		var dec_res: Dictionary = scene.bay_builder.deconstruct_piece(str(fr_bunk["id"]), scene.save, true, false)
		check(not dec_res.is_empty() and not bool(dec_res.get("blocked", false)), "Deconstructed Frontier Watch Shack cleanly when Frontier Rack has room")
		check(int(BayEngineering.rack_items(scene.save, cal_sid).get("driftwood", 0)) > 0 and int(scene.save.resources["driftwood"]) == home_dw_pre_dec, "Deconstruct refund credited strictly to local Frontier Rack (0 Home leak)")
	# Pioneer shift-rollover isolation: inner-Bay missed_shifts_streak stays 0 when all crew are Frontier Pioneers!
	var missed_before_roll := int(scene.save.missed_shifts_streak)
	scene.visitors._resolve_shift_rollover(scene.clock, scene.save, scene.bay_builder, scene.bay)
	check(int(scene.save.missed_shifts_streak) == missed_before_roll, "Shift rollover with Frontier Pioneers never falsely breaks inner-Bay streaks")
	# Negative save guard: pioneer_crew with empty frontier_claims rejected!
	var bad_pc_d: Dictionary = JSON.parse_string(JSON.stringify(scene.save.record()))
	bad_pc_d["bay"]["frontier_claims"] = []
	bad_pc_d["bay"]["staging_racks"] = {}
	bad_pc_d["bay"]["freight_routes"] = {"inclines": [], "commissioned_links": []}
	bad_pc_d["bay"]["skycar_lines"] = []
	bad_pc_d["bay"]["rig_links"] = []
	bad_pc_d["bay"]["frontier_state"] = {"settlements": {}, "pioneer_crew": ["crew_maren"], "frontier_charters_completed": 0}
	check(not BaySave.new().restore(bad_pc_d), "BaySave rejects non-empty pioneer_crew when frontier_claims is empty")

	# Multi-island Pioneer spawn check: verify _pioneer_spawn_pos targets Island B when operating Island B's Skycar!
	var sp_second := {}
	for cx2 in range(-7, 8):
		for cz2 in range(-7, 8):
			if not ProcgenFrontier.is_frontier_chunk(cx2, cz2):
				continue
			var sp2 := ProcgenFrontier.describe_chunk(cx2, cz2)
			if str(sp2.get("poi", "")) == "outpost" and str(sp2["id"]) != cal_cid:
				sp_second = sp2
				break
		if not sp_second.is_empty():
			break
	if not sp_second.is_empty():
		var cid2 := str(sp_second["id"])
		var sid2 := BayEngineering.frontier_site_id(cid2)
		var dock2: Vector3 = sp_second["dock_pos"]
		scene.save.frontier_claims.append(cid2)
		FrontierContent.ensure_settlement(scene.save, cid2)
		BayEngineering.sync_frontier_sites(scene.save)
		var fake_b_pid := "kp_probe_island_b"
		scene.bay_builder.placed.append({"id": fake_b_pid, "kit_id": "skycar_drive_station", "pos": dock2, "yaw": 0.0, "hp": 200, "state": "complete"})
		var sp_b_pos := BayVisitors._pioneer_spawn_pos("crew_maren", scene.save, scene.bay_builder, {"crew_maren": {"station_a_pid": fake_b_pid, "station_b_pid": ""}}, 0)
		check(sp_b_pos.distance_to(dock2) <= 18.0, "Multi-island _pioneer_spawn_pos spawns Frontier Skycar operator directly on Island B's dock apron")
		# Clean up temporary probe island before cold reload
		scene.bay_builder.placed.pop_back()
		scene.save.frontier_claims.erase(cid2)
		(scene.save.frontier_state["settlements"] as Dictionary).erase(cid2)
		BayEngineering.sync_frontier_sites(scene.save)

	# Fly back to Caldera Frontier -> ALL 7 subsystems restore cleanly!
	_move_craft(cal_dock + Vector3(-16.0, 0.35, 16.0), 0.4, true, 0.0)
	check(int(scene.industry.sync_visual_visibility(scene.bay_builder)["visible_station_visuals"]) >= 1, "Re-entry restored Frontier Foundry visual")
	check(int(scene.freight.sync_visual_visibility(scene.bay_builder)["visible_inclines"]) >= 1, "Re-entry restored Frontier Funicular visual")
	check(int(scene.skycars.sync_visual_visibility(scene.bay_builder)["visible_skycars"]) >= 1, "Re-entry restored Frontier Skycar visual")
	check(int(scene.logistics.sync_frontier_visual_visibility(scene.frontier)["visible_frontier_links"]) >= 1, "Re-entry restored Frontier Heavy Cableway visual")
	check(int(scene.visitors.sync_pioneer_visibility(scene.frontier)["visible_pioneers"]) >= 2, "Re-entry restored both Frontier Pioneer crew avatars")

	# 8. Cold Save & Reload preserving ALL FM-2 Frontier Industry, Tier-2 Funicular, Heavy Cableway, Skycar & Pioneer state!
	var saved_ft := int(cal_frec.get("freight_tons", 0))
	var saved_cm := int(cal_frec.get("commutes", 0))
	var saved_lvl := int(cal_frec.get("level", 0))
	var saved_scrip := int(scene.save.scrip)
	scene._save_now()
	scene.queue_free()
	await process_frame

	await boot(false)
	check(scene.load_status == "ok", "Cold FM-2 Frontier save reloaded cleanly")
	check(scene.save.freight_routes["inclines"].size() == 1 and int((scene.save.freight_routes["inclines"][0] as Dictionary).get("tier", 0)) == 2, "Cold reload preserved Tier-2 Frontier Funicular")
	check(scene.save.skycar_lines.size() == 1 and bool((scene.save.skycar_lines[0] as Dictionary).get("commissioned", false)), "Cold reload preserved commissioned Frontier Skycar")
	var rel_frec: Dictionary = (scene.save.frontier_state["settlements"] as Dictionary).get(cal_cid, {})
	check(int(rel_frec.get("freight_tons", -1)) == saved_ft and int(rel_frec.get("commutes", -1)) == saved_cm and int(rel_frec.get("level", -1)) == saved_lvl, "Cold reload preserved exact Lv %d frontier_state freight_tons (%d) & commutes (%d)" % [saved_lvl, saved_ft, saved_cm])
	check(int(scene.save.scrip) == saved_scrip and scene.visitors.resident_ids_unique(scene.save), "Cold reload preserved reconciled scrip & zero resident cloning")

	# Capture Shot 4: Post-cold-reload golden dusk overview of the full Frontier Industrial & Skycar Hold!
	_move_craft(cal_dock + Vector3(-18.0, 0.35, 18.0), 0.5, true, 0.0)
	scene.power_net.step(0.2, 616.0, scene.sky_clock, scene.save, scene.bay_builder)
	scene.freight.step(0.2, scene.save, scene.bay_builder, scene.power_net, scene.logistics, scene.visitors)
	scene.skycars.step(0.2, 616.0, scene.sky_clock, scene.save, scene.bay_builder, scene.power_net, scene.visitors.nav_graph)
	await _capture_at("fm2-04-cold-reload-frontier-industrial-hold", cal_dock + cal_out * 42.0 + cal_side * 24.0 + Vector3(0.0, 22.0, 0.0), cal_dock.lerp(cal_crown, 0.35) + Vector3(0.0, 6.0, 0.0), 616.0)

	scene.queue_free()
	await process_frame

	if failures == 0:
		print("PASS: fm2_frontier_industry_skycars_test (%d/%d checks PASS · Foundry+Rack, T2 Funicular+Vein, Heavy Cableway, Wharf<->Crown Skycar+Pioneer Commute+Squall+Evac, Audio, 7x Eviction & Cold Reload)" % [checks_passed, checks_passed])
		quit(0)
	else:
		push_error("FAIL: fm2_frontier_industry_skycars_test had %d failures (%d passed)" % [failures, checks_passed])
		quit(1)
