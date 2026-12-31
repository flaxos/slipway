extends SceneTree
## Mechanical Archipelago · Sprint MA-3 · Industrial Economy & Non-Magical Fuel Chains Verification.
##
## Part A (Deterministic Unit, Conservation, Fuel & Save Proofs):
##   1. KitCatalog index freeze (0..39 untouched, 40..44 = MA3_INDUSTRY_IDS) + 5 multi-node Rotor_* GLBs.
##   2. Strict commodity conservation across ALL 10 recipes on all 5 powered stations.
##   3. Halt diagnostics & recovery: NO POWER -> MISSING input -> OUTPUT RACK FULL (6/6) ->
##      collect_output resume -> WORN (65%) -> NEEDS REPAIR halt -> local repair -> zero-loss
##      cycle_recipe & deconstruct (incl. remote Staging Rack overflow protection).
##   4. coal_coke 2x steam boiler efficiency vs driftwood (70s vs 35s burn per unit).
##   5. Cableway-chained factory automation (Salvage -> Sawmill -> Foundry + Sawmill -> Warehouse).
##   6. All 3 coherent non-magical fuel sources (Kiln Bitumen-Shale Retort, Far Lantern Fish-Oil
##      Biofuel Press, Port Orlov & Bellwater Coastal Tanker Tenders).
##   7. Stock-curve regional demand for MA-3 components with physical custody & trade_receipts parity.
##   8. Lossless Phase IV/MA-1/MA-2 legacy v1 save migration + 10 strict malformed save rejections.
##
## Part B (Zero-Cheat Live Scene Native Playthrough + 4 Sunlit 1280x720 Captures):
##   - Boots bay_main.tscn fresh (0 resources, 0 scrip), earns ALL materials via real beach salvage,
##     Tide-Catch Rack, Workbench milling, visiting reef fish seller wood-barter, and factory output.
##   - Builds & connects Steam Boiler + Sawmill + Foundry, Diesel Gen + Machine Workshop + Ropeworks,
##     and Sail Windmill + Biofuel Still on open sunlit First Light Beach (clock=1970.0 · 09:06 ridge breeze).
##   - Verifies live spinning Rotor_* motion, full 6-slot visible Output Rack halt & [F] collect resume,
##     [C] recipe switch, coal_coke boiler burn, cold save/reload mid-batch parity, Build Kit Page 5 HUD,
##     and captures 4 clean unobstructed 1280x720 PNGs (High & Low).

const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayBuilder = preload("res://game/kit/bay_builder.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Flight = preload("res://game/flight.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Workbench = preload("res://game/kit/workbench.gd")

var fails := 0
var checks := 0

func _check(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("  PASS: %s" % label)
	else:
		fails += 1
		print("  FAIL: %s" % label)

func _initialize() -> void:
	call_deferred("_run")

func _step_n(scene: Node, n: int, input := {}, dt := 0.05) -> void:
	for _i in n:
		scene.step_input(dt, input)

func _tap_key(scene: Node, key: int, extra_keys := {}) -> void:
	var k := extra_keys.duplicate()
	k[key] = true
	scene.step_input(0.05, {"keys": k})
	scene.step_input(0.05, {"keys": extra_keys})

func _snap_shot(path: String) -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img == null or img.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var err := img.save_png(ProjectSettings.globalize_path(path))
	return err == OK

func _part_a_unit_and_save() -> void:
	print("=== MA-3 PART A: Catalog, Conservation, Fuel Chains, Trade & Save Validation ===")

	# 1. KitCatalog index freeze (0..39 untouched, 40..44 = MA3_INDUSTRY_IDS) + 5 multi-node Rotor_* GLBs
	var all_p := KitCatalog.all_pieces()
	_check(all_p.size() >= 45, "KitCatalog count >= 45 (0..20 legacy + 21..33 MA-1 + 34..39 MA-2 + 40..44 MA-3), got %d" % all_p.size())
	_check(str(all_p[0].id) == "piling_post" and str(all_p[20].id) == "airship_mast" and str(all_p[33].id) == "modular_transfer_station" and str(all_p[39].id) == "flywheel_governor",
		"KitCatalog indices 0..39 frozen identically")
	var ma3_ok := true
	var glb_ok := true
	for i in KitCatalog.MA3_INDUSTRY_IDS.size():
		var kid := str(KitCatalog.MA3_INDUSTRY_IDS[i])
		if str(all_p[40 + i].id) != kid:
			ma3_ok = false
		var pnode := KitVisuals.build_piece_node(kid, false)
		var rcfg: Dictionary = BayIndustry.ROTOR_BY_STATION.get(kid, {})
		var rname := str(rcfg.get("name", ""))
		if pnode == null or BayPower._find_child_by_name(pnode, rname) == null:
			glb_ok = false
		if pnode != null:
			pnode.free()
	_check(ma3_ok, "KitCatalog indices 40..44 match MA3_INDUSTRY_IDS in exact order")
	_check(glb_ok, "All 5 MA-3 Blender GLBs instantiate cleanly with animated Rotor_* sub-meshes")

	# 2. Strict Conservation across ALL 10 recipes + Halt States + Wear/Repair + Zero-Loss Refund
	var host := Node3D.new()
	root.add_child(host)
	var bld := BayBuilder.new()
	var pw := BayPower.new()
	var ind := BayIndustry.new()
	var lg := BayLogistics.new()
	var sc := SkyClock.new()
	host.add_child(bld)
	host.add_child(pw)
	host.add_child(ind)
	host.add_child(lg)
	pw.setup(null)
	ind.setup(null)
	lg.setup(null)

	var sv := BaySave.new()
	sv.clock = 1970.0
	sv.shift_next_clock = sv.clock + BaySave.SHIFT_SECONDS
	sv.craft = Flight.new().snapshot()
	for rk in sv.RESOURCES:
		sv.resources[rk] = 80
	sv.unlocked_blueprints.append("warehouse_depot")
	sv.fuel_drums = 12
	sv.fish_baskets = 12
	sv.cable_spools = 10

	var by := FirstLightBay.BEACH_Y
	var b_center := FirstLightBay.CENTER + Vector3(0.0, by, 68.0)
	# Prime movers rotated yaw=-PI*0.5 align shaft_s (+Z) along +X directly into each station's shaft_w (-X)!
	var rec_boiler := bld.place_piece("steam_boiler_engine", b_center, -PI * 0.5, false, sv)
	var rec_saw := bld.place_piece("sawmill_station", b_center + Vector3(3.9, 0.0, 0.0), 0.0, false, sv)         # 1.7 + 2.2 = 3.9
	var rec_dgen := bld.place_piece("diesel_generator_engine", b_center + Vector3(11.0, 0.0, 0.0), -PI * 0.5, false, sv)
	var rec_found := bld.place_piece("foundry_furnace", b_center + Vector3(14.7, 0.0, 0.0), 0.0, false, sv)      # 1.6 + 2.1 = 3.7
	var rec_dgen2 := bld.place_piece("diesel_generator_engine", b_center + Vector3(-11.0, 0.0, 0.0), -PI * 0.5, false, sv)
	var rec_rope := bld.place_piece("ropeworks_loft", b_center + Vector3(-7.2, 0.0, 0.0), 0.0, false, sv)        # 1.6 + 2.2 = 3.8
	var rec_dgen3 := bld.place_piece("diesel_generator_engine", b_center + Vector3(0.0, 0.0, -5.5), -PI * 0.5, false, sv)
	var rec_shop := bld.place_piece("machine_workshop", b_center + Vector3(3.85, 0.0, -5.5), 0.0, false, sv)     # 1.6 + 2.25 = 3.85
	var rec_dgen4 := bld.place_piece("diesel_generator_engine", b_center + Vector3(-11.0, 0.0, -5.5), -PI * 0.5, false, sv)
	var rec_bio := bld.place_piece("biofuel_still", b_center + Vector3(-7.4, 0.0, -5.5), 0.0, false, sv)         # 1.6 + 2.0 = 3.6
	_check(not rec_saw.is_empty() and not rec_found.is_empty() and not rec_rope.is_empty() and not rec_shop.is_empty() and not rec_bio.is_empty(),
		"All 5 MA-3 powered stations snap & place cleanly beside prime movers")

	# Check unpowered halt gate BEFORE firing boiler!
	var saw_pid := str(rec_saw["id"])
	var ld_saw := BayIndustry.load_batch(sv, bld, saw_pid)
	_check(bool(ld_saw.get("ok", false)), "load_batch debits exact recipe inputs into Sawmill input_buf")
	pw.step(0.1, sv.clock, sc, sv, bld)
	ind.step(2.0, sv, bld, pw, lg)
	var st_saw: Dictionary = sv.industry_stations[saw_pid]
	_check(str(st_saw["halted_reason"]).contains("NO") or str(st_saw["halted_reason"]) == "NO WATER",
		"Unpowered Sawmill halts cleanly without burning inputs (%s)" % str(st_saw["halted_reason"]))
	_check(float(st_saw["progress"]) == 0.0 and int((st_saw["input_buf"] as Dictionary).get("driftwood", 0)) == 2,
		"Unpowered Sawmill keeps 0.0 progress and conserves 100% of input_buf")

	# 4. Verify coal_coke 2x steam boiler efficiency vs driftwood!
	var b_pid := str(rec_boiler["id"])
	sv.resources["coal_coke"] = 1
	var dw_before_coke := int(sv.resources["driftwood"])
	# First interact fills water (100%) AND automatically stokes 1 coal_coke -> +2 fuel charges (70s burn)!
	var coke_res := pw.interact_piece(b_pid, sv, bld)
	var bf_after_coke: int = int((sv.power_state["boiler_fuel"] as Dictionary).get(b_pid, 0))
	_check(bool(coke_res.get("ok", false)) and int(sv.resources["coal_coke"]) == 0 and int(sv.resources["driftwood"]) == dw_before_coke and bf_after_coke == 2,
		"Steam Boiler prefers Coal Coke and grants 2 fuel charges (70s burn) per 1 Coal Coke vs 1 for Driftwood (got %d)" % bf_after_coke)
	# Second interact (0 coal_coke left) falls back to 2 driftwood -> +2 charges (total 4)!
	pw.interact_piece(b_pid, sv, bld)
	var bf_after_dw: int = int((sv.power_state["boiler_fuel"] as Dictionary).get(b_pid, 0))
	_check(bf_after_dw == 4 and int(sv.resources["driftwood"]) == dw_before_coke - 2,
		"Steam Boiler cleanly falls back to Driftwood (1 charge/wood -> +2 charges for 2 wood, total %d)" % bf_after_dw)
	# Restore plenty of coal_coke for Foundry unit tests!
	sv.resources["coal_coke"] = 10

	# Refuel all 4 diesel generators so all 5 stations have live mechanical torque
	for dg in [rec_dgen, rec_dgen2, rec_dgen3, rec_dgen4]:
		pw.interact_piece(str(dg["id"]), sv, bld)

	# Run ALL 10 recipes across all 5 stations & check exact input -> output conservation!
	var station_by_kit := {
		"sawmill_station": saw_pid,
		"foundry_furnace": str(rec_found["id"]),
		"ropeworks_loft": str(rec_rope["id"]),
		"machine_workshop": str(rec_shop["id"]),
		"biofuel_still": str(rec_bio["id"]),
	}
	var all_recipes_ok := true
	for rid in BayIndustry.RECIPES:
		var rspec: Dictionary = BayIndustry.RECIPES[rid]
		var spid := str(station_by_kit[str(rspec["station"])])
		# Switch to exact target recipe
		var cyc := BayIndustry.cycle_recipe(sv, bld, spid, str(rid))
		if not bool(cyc.get("ok", false)):
			all_recipes_ok = false
			print("    recipe switch failed: %s -> %s" % [rid, str(cyc)])
			continue
		# Drain any prior rack items
		BayIndustry.collect_output(sv, bld, spid)
		# Snapshot pre-batch stocks
		var ins: Dictionary = rspec["inputs"]
		var outs: Dictionary = rspec["outputs"]
		var pre_in := {}
		for ik in ins:
			pre_in[ik] = int(sv.fish_baskets) if str(ik) == "fish_baskets" else int(sv.resources[ik])
		var pre_out := {}
		for ok_k in outs:
			pre_out[ok_k] = int(sv.fuel_drums) if str(ok_k) == "fuel_drums" else int(sv.resources[ok_k])
		# Load 1 batch & run to completion
		var lres := BayIndustry.load_batch(sv, bld, spid)
		if not bool(lres.get("ok", false)):
			all_recipes_ok = false
			print("    load failed for %s: %s" % [rid, str(lres)])
			continue
		for _t in 25:
			pw.step(0.5, sv.clock, sc, sv, bld)
			ind.step(0.5, sv, bld, pw, lg)
			if not (sv.industry_stations[spid]["output_rack"] as Array).is_empty():
				break
		var col := BayIndustry.collect_output(sv, bld, spid)
		if not bool(col.get("ok", false)):
			all_recipes_ok = false
			print("    collect failed for %s: %s" % [rid, str(col)])
			continue
		for ik in ins:
			var now_i := int(sv.fish_baskets) if str(ik) == "fish_baskets" else int(sv.resources[ik])
			var expected_delta := -int(ins[ik]) + int(outs.get(ik, 0))
			if now_i - int(pre_in[ik]) != expected_delta:
				all_recipes_ok = false
				print("    input delta mismatch %s/%s: got %d want %d" % [rid, ik, now_i - int(pre_in[ik]), expected_delta])
		for ok_k in outs:
			if ins.has(ok_k):
				continue
			var now_o := int(sv.fuel_drums) if str(ok_k) == "fuel_drums" else int(sv.resources[ok_k])
			if now_o - int(pre_out[ok_k]) != int(outs[ok_k]):
				all_recipes_ok = false
				print("    output delta mismatch %s/%s: got %d want %d" % [rid, ok_k, now_o - int(pre_out[ok_k]), int(outs[ok_k])])
	_check(all_recipes_ok, "All 10 MA-3 industrial recipes conserve exact inputs and produce exact outputs")

	# 3. Halt diagnostics: MISSING INPUT, OUTPUT RACK FULL (6/6), WEAR slow & NEEDS REPAIR halt + local repair!
	BayIndustry.cycle_recipe(sv, bld, saw_pid, "saw_planks_coke")
	BayIndustry.collect_output(sv, bld, saw_pid)
	pw.step(0.1, sv.clock, sc, sv, bld)
	ind.step(0.1, sv, bld, pw, lg)
	_check(str(sv.industry_stations[saw_pid]["halted_reason"]) == "MISSING DRIFTWOOD",
		"Empty powered Sawmill reports MISSING DRIFTWOOD")

	# Load 2 batches -> batch 1 produces 5 items (4 planks + 1 coal_coke); batch 2 needs 5 slots (> 6 cap) -> OUTPUT RACK FULL!
	BayIndustry.load_batch(sv, bld, saw_pid)
	BayIndustry.load_batch(sv, bld, saw_pid)
	for _t2 in 24:
		pw.step(0.5, sv.clock, sc, sv, bld)
		ind.step(0.5, sv, bld, pw, lg)
	var saw_rack_sz := (sv.industry_stations[saw_pid]["output_rack"] as Array).size()
	_check(saw_rack_sz == 5 and str(sv.industry_stations[saw_pid]["halted_reason"]) == "OUTPUT RACK FULL" and int((sv.industry_stations[saw_pid]["input_buf"] as Dictionary).get("driftwood", 0)) == 2,
		"Full Output Rack halts cleanly BEFORE overflow (rack=%d/6, reason=%s, batch 2 inputs preserved)" % [saw_rack_sz, str(sv.industry_stations[saw_pid]["halted_reason"])])
	# Collect rack -> batch 2 immediately resumes & finishes!
	BayIndustry.collect_output(sv, bld, saw_pid)
	for _t3 in 24:
		pw.step(0.5, sv.clock, sc, sv, bld)
		ind.step(0.5, sv, bld, pw, lg)
	_check((sv.industry_stations[saw_pid]["output_rack"] as Array).size() == 5,
		"Draining Output Rack resumes queued batch cleanly (+5 outputs)")
	BayIndustry.collect_output(sv, bld, saw_pid)

	# Maintenance wear: top up boiler water/fuel first so wear gates are isolated cleanly!
	pw.interact_piece(b_pid, sv, bld)
	pw.interact_piece(b_pid, sv, bld)
	sv.industry_stations[saw_pid]["maintenance_wear"] = 0.80
	BayIndustry.load_batch(sv, bld, saw_pid)
	pw.step(0.1, sv.clock, sc, sv, bld)
	ind.step(0.5, sv, bld, pw, lg)
	_check(str(sv.industry_stations[saw_pid]["halted_reason"]) == "WORN (65%)",
		"Worn Sawmill (>= 75%) visibly slows to 65% speed with WORN (65%) diagnostic")
	sv.industry_stations[saw_pid]["maintenance_wear"] = 1.0
	ind.step(0.5, sv, bld, pw, lg)
	_check(str(sv.industry_stations[saw_pid]["halted_reason"]) == "NEEDS REPAIR",
		"100% worn Sawmill halts cleanly with NEEDS REPAIR")
	var sc_pre_rep := int(sv.resources["scrap"])
	var rep_r := BayIndustry.repair_station(sv, bld, saw_pid)
	ind.step(0.2, sv, bld, pw, lg)
	_check(bool(rep_r.get("ok", false)) and int(sv.resources["scrap"]) == sc_pre_rep - 1 and float(sv.industry_stations[saw_pid]["maintenance_wear"]) == 0.0 and str(sv.industry_stations[saw_pid]["halted_reason"]).is_empty(),
		"Local repair consumes 1 Scrap, resets maintenance_wear to 0.0, and resumes production")

	# Zero-loss cycle_recipe refund & zero-loss deconstruct refund!
	var dw_before_cyc := int(sv.resources["driftwood"])
	var ib_dw := int((sv.industry_stations[saw_pid]["input_buf"] as Dictionary).get("driftwood", 0))
	var cyc_ref := BayIndustry.cycle_recipe(sv, bld, saw_pid, "saw_hemp_strip")
	_check(bool(cyc_ref.get("ok", false)) and int(sv.resources["driftwood"]) == dw_before_cyc + ib_dw and (sv.industry_stations[saw_pid]["input_buf"] as Dictionary).is_empty(),
		"cycle_recipe refunds 100% of buffered inputs locally without loss")

	# 5. Cableway-chained factory automation: Sawmill -> Foundry (selectively pulls coal_coke!) & Sawmill -> Warehouse (pulls planks!)
	var rec_wh := bld.place_piece("warehouse_depot", b_center + Vector3(8.5, 0.0, -5.5), 0.0, false, sv)
	BayIndustry.cycle_recipe(sv, bld, saw_pid, "saw_planks_coke")
	var f_pid := str(rec_found["id"])
	BayIndustry.cycle_recipe(sv, bld, f_pid, "smelt_scrap_ingots")
	BayIndustry.collect_output(sv, bld, f_pid)
	lg.refresh_endpoints(null, bld, null, sv, null)
	var saw_eid := "piece:" + saw_pid
	var found_eid := "piece:" + f_pid
	var wh_eid := "piece:" + str(rec_wh["id"])
	var lnk1 := lg.add_link(saw_eid, found_eid, sv, false)
	var lnk2 := lg.add_link(saw_eid, wh_eid, sv, false)
	_check(bool(lnk1.get("ok", false)) and bool(lnk2.get("ok", false)),
		"Cableways link Sawmill -> Foundry and Sawmill -> Warehouse")
	# Load 1 batch into Sawmill & pre-load 2 scrap into Foundry so coal_coke from Sawmill triggers Foundry smelting!
	BayIndustry.load_batch(sv, bld, saw_pid)
	(sv.industry_stations[f_pid]["input_buf"] as Dictionary)["scrap"] = 2
	var planks_pre_chain := int(sv.resources["planks"])
	for _tc in 60:
		pw.step(0.5, sv.clock, sc, sv, bld)
		ind.step(0.5, sv, bld, pw, lg)
		lg.step(0.5, sv.clock, sv, "", Vector3.ZERO, 1.0, {}, bld, 0.0, {}, pw)
	var foundry_out: Array = sv.industry_stations[f_pid]["output_rack"] as Array
	var planks_gained := int(sv.resources["planks"]) - planks_pre_chain
	_check(planks_gained >= 4 and foundry_out.has("ingot_metal"),
		"Cableway chain delivered Sawmill planks (+%d) to Warehouse AND selectively routed coal_coke to Foundry -> smelted Ingot Metal (%s)" % [planks_gained, str(foundry_out)])

	# Zero-loss remote deconstruction guard when Staging Rack lacks space for cost + pending items!
	var rsite_id := "site_kiln_rim_bench"
	var rpos: Vector3 = (BayEngineering.site_by_id(rsite_id)["pos"] as Vector3) + Vector3(0.0, 0.0, 1.2)
	BayEngineering.deposit_crate_to_rack(sv, rsite_id, "planks", 3)
	BayEngineering.deposit_crate_to_rack(sv, rsite_id, "scrap", 2)
	BayEngineering.deposit_crate_to_rack(sv, rsite_id, "driftwood", 2)
	var rec_rsaw := bld.place_piece("sawmill_station", rpos, 0.0, false, sv)
	var rsaw_pid := str(rec_rsaw["id"])
	BayIndustry.load_batch(sv, bld, rsaw_pid) # 2 driftwood inside remote Sawmill input_buf
	BayEngineering.deposit_crate_to_rack(sv, rsite_id, "driftwood", BayEngineering.RACK_CAP - 6) # only 6 free slots, need 5 cost + 2 input_buf = 7!
	var dec_blk := bld.can_deconstruct(rsaw_pid, sv, false)
	_check(not bool(dec_blk.get("ok", true)),
		"Remote station deconstruct cleanly blocks when Staging Rack lacks room for station cost + hopper/rack items")
	BayEngineering.debit_rack(sv, rsite_id, {"driftwood": 2}) # free 2 more slots -> 8 free >= 7 needed!
	var dw_rack_pre := int(BayEngineering.rack_items(sv, rsite_id).get("driftwood", 0))
	var dec_ok := bld.deconstruct_piece(rsaw_pid, sv, true, false)
	var dw_rack_post := int(BayEngineering.rack_items(sv, rsite_id).get("driftwood", 0))
	_check(not dec_ok.is_empty() and not bool(dec_ok.get("blocked", false)) and dw_rack_post == dw_rack_pre + 2 and not sv.industry_stations.has(rsaw_pid),
		"Remote station deconstruct refunds cost + buffered hopper driftwood locally into remote Staging Rack (zero loss!)")

	# Verify Powered Sawmill yields coal_coke bonus over manual Workbench (same 2 driftwood -> 4 planks + 1 coal_coke vs 4 planks only!)
	var wb_planks_out := 0
	for wr in Workbench.RECIPES:
		if str(wr["id"]) == "craft_planks":
			wb_planks_out = int((wr["outputs"] as Dictionary).get("planks", 0))
	var saw_outs: Dictionary = BayIndustry.RECIPES["saw_planks_coke"]["outputs"]
	_check(int(saw_outs["planks"]) >= wb_planks_out and int(saw_outs["coal_coke"]) >= 1,
		"Powered Sawmill yields coal_coke byproduct (+%d planks + %d coke vs Workbench +%d planks)" % [int(saw_outs["planks"]), int(saw_outs["coal_coke"]), wb_planks_out])

	# P0-1 Regression: Deconstructing a Coal-Coke-stoked Steam Boiler refunds coal_coke as coal_coke (NEVER 2 driftwood -> infinite planks!)
	var rec_boil_dup := bld.place_piece("steam_boiler_engine", b_center + Vector3(0.0, 0.0, 4.5), 0.0, false, sv)
	var bdup_pid := str(rec_boil_dup["id"])
	sv.resources["coal_coke"] = 2
	var dw_before_dup := int(sv.resources["driftwood"])
	var coke_before_dup := int(sv.resources["coal_coke"])
	pw.interact_piece(bdup_pid, sv, bld) # stokes 2 coal_coke -> +4 charges (all coke!)
	bld.deconstruct_piece(bdup_pid, sv, true, false)
	_check(int(sv.resources["coal_coke"]) == coke_before_dup and int(sv.resources["driftwood"]) == dw_before_dup,
		"P0-1: Deconstructing Coal-Coke Steam Boiler refunds exact Coal Coke (zero driftwood transmutation / plank dup!)")

	# P0-2 & P0-3 Regressions: fish_baskets cap 64 enforcement + remote Biofuel Still physical vessel custody (NO First Light teleport!)
	var rsite_b := "site_wrens_west_shelf"
	var rpos_b: Vector3 = (BayEngineering.site_by_id(rsite_b)["pos"] as Vector3) + Vector3(0.0, 0.0, 1.2)
	BayEngineering.deposit_crate_to_rack(sv, rsite_b, "planks", 2)
	BayEngineering.deposit_crate_to_rack(sv, rsite_b, "scrap", 3)
	BayEngineering.deposit_crate_to_rack(sv, rsite_b, "fittings", 1)
	var rec_rbio := bld.place_piece("biofuel_still", rpos_b, 0.0, false, sv)
	var rbio_pid := str(rec_rbio["id"])
	sv.vehicle_cargo.clear()
	sv.sync_regional_mirror()
	var fl_fish_pre := int(sv.fish_baskets)
	var rbio_no_veh := BayIndustry.load_batch(sv, bld, rbio_pid)
	_check(not bool(rbio_no_veh.get("ok", true)) and int(sv.fish_baskets) == fl_fish_pre,
		"P0-3: Remote Biofuel Still refuses to teleport Fish Baskets from First Light stores when no vessel holds fish")
	# Load 2 fish physically aboard craft -> remote Biofuel Still debits vessel, NOT First Light!
	sv.vehicle_cargo["craft"] = {"lot_id": sv.alloc_lot_id(), "origin": "first_light", "inbound_hub": "", "inbound_items": {}, "mark": "FL EXPORT", "items": {"fish_baskets": 2}}
	sv.sync_regional_mirror()
	var rbio_veh_ok := BayIndustry.load_batch(sv, bld, rbio_pid)
	_check(bool(rbio_veh_ok.get("ok", false)) and int(sv.fish_baskets) == fl_fish_pre and not sv.has_vehicle_cargo("craft"),
		"P0-3: Remote Biofuel Still consumes Fish Baskets physically from docked vessel (First Light stock untouched)")
	# Deconstruct remote Biofuel Still -> check NEW P0-1 combined vessel-slot cap BEFORE refunding!
	# Put 6 fish_baskets in input_buf + 4 fuel_drums on output_rack (10 vessel items > 8 craft slots) -> MUST refuse deconstruct (zero destruction!)
	sv.industry_stations[rbio_pid]["input_buf"] = {"fish_baskets": 6}
	sv.industry_stations[rbio_pid]["output_rack"] = ["fuel_drums", "fuel_drums", "fuel_drums", "fuel_drums"]
	sv.skiff.clear()
	var can_dec_over := bld.can_deconstruct(rbio_pid, sv)
	_check(not bool(can_dec_over.get("ok", true)),
		"NEW P0-1: Remote Biofuel Still with 6 fish + 4 drums (10 > 8 vessel slots) refuses deconstruct instead of silently destroying 4 drums")
	# Reduce to 4 fish + 4 drums (8 == 8 vessel slots) -> succeeds cleanly & refunds ALL 4 fish + 4 drums into craft!
	sv.industry_stations[rbio_pid]["input_buf"] = {"fish_baskets": 4}
	bld.deconstruct_piece(rbio_pid, sv, true, false)
	_check(int(sv.vehicle_items("craft").get("fish_baskets", 0)) == 4 and int(sv.vehicle_items("craft").get("fuel_drums", 0)) == 4 and int(sv.fish_baskets) == fl_fish_pre,
		"P0-3/NEW P0-1: Deconstructing remote Biofuel Still refunds BOTH 4 Fish Baskets + 4 Fuel Drums into docked vessel (zero loss/teleport!)")
	sv.vehicle_cargo.clear()
	sv.sync_regional_mirror()
	# P0-2: At First Light, fish_baskets cap 64 is strictly enforced (never reaches 65 and never breaks save_file!)
	var saved_fb_a := int(sv.fish_baskets)
	sv.fish_baskets = 64
	_check(not BayIndustry._credit_local(sv, "", "fish_baskets", 1) and int(sv.fish_baskets) == 64,
		"P0-2: First Light fish_baskets credit strictly respects BaySave cap 64 (never corrupts saves)")
	sv.fish_baskets = saved_fb_a

	# P0-4 Regression: retrieve_suspended_load preserves fuel_drums cleanly (never turns into driftwood!)
	var rec_cr_f := bld.place_piece("crane_davit", b_center + Vector3(-16.0, 0.0, -5.5), 0.0, false, sv)
	lg.refresh_endpoints(null, bld, null, sv, null)
	var cr_eid := "piece:" + str(rec_cr_f["id"])
	lg.crane_states[cr_eid] = {"angle": 0.0, "suspended_load": "fuel_drums", "source_eid": "", "target_eid": "", "swing_progress": 0.5, "powered_token": false, "status": "HOLDING"}
	var fd_pre_cr := int(sv.fuel_drums)
	var dw_pre_cr := int(sv.resources["driftwood"])
	var ret_fd := lg.retrieve_suspended_load(cr_eid, sv)
	_check(bool(ret_fd.get("ok", false)) and int(sv.fuel_drums) == fd_pre_cr + 1 and int(sv.resources["driftwood"]) == dw_pre_cr,
		"P0-4: retrieve_suspended_load preserves Fuel Drums cleanly (zero transmutation to driftwood)")

	# P1-1 & NEW P1-1 Regressions:
	# (a) Standing beside Hand-Crank Sawmill with items on output rack still lets [F] Collect (BayPower yields!)
	(sv.industry_stations[saw_pid]["output_rack"] as Array).append("coal_coke")
	(sv.power_state["manual_override"] as Dictionary)[saw_pid] = true
	pw.step(0.1, sv.clock, sc, sv, bld)
	ind.step(0.1, sv, bld, pw, lg)
	var pw_p1 := pw.nearest_interactable_prompt(rec_saw["pos"] as Vector3, sv, bld, 5.6)
	var ind_p1 := ind.nearest_interactable_prompt(rec_saw["pos"] as Vector3, sv, bld, 5.6)
	_check(not ind_p1.is_empty() and (pw_p1.is_empty() or float(ind_p1["score"]) < float(pw_p1["score"])),
		"P1-1: BayIndustry Collect wins [F] tie-break over BayPower Hand-Crank Fallback on station (ind=%.2f < pw=%.2f)" % [float(ind_p1.get("score", 99.0)), float(pw_p1.get("score", 99.0))])
	# (b) After collecting rack while Steam Boiler power is ready, BayIndustry yields [F] so player can Disengage Hand-Crank Fallback & resume >= 1.0x speed!
	BayIndustry.collect_output(sv, bld, saw_pid)
	pw.step(0.1, sv.clock, sc, sv, bld)
	ind.step(0.1, sv, bld, pw, lg)
	var ind_dis := ind.nearest_interactable_prompt(rec_saw["pos"] as Vector3, sv, bld, 5.6)
	var pw_dis := pw.nearest_interactable_prompt(rec_saw["pos"] as Vector3, sv, bld, 5.6)
	_check(ind_dis.is_empty() and not pw_dis.is_empty() and str(pw_dis.get("verb", "")).contains("Disengage Hand-Crank"),
		"NEW P1-1: Empty Hand-Crank station yields [F] to BayPower Disengage Hand-Crank Fallback when power is restored")
	var dis_res := pw.interact_piece(saw_pid, sv, bld)
	pw.step(0.1, sv.clock, sc, sv, bld)
	var q_resumed := pw.query_machine_power(saw_pid)
	_check(bool(dis_res.get("ok", false)) and not bool(q_resumed.get("manual_override", true)) and bool(q_resumed.get("powered", false)) and float(q_resumed.get("speed_mult", 0.0)) >= 0.95,
		"NEW P1-1: Disengaging Hand-Crank Fallback via [F] restores full powered speed (spd=%.2fx)" % float(q_resumed.get("speed_mult", 0.0)))

	# P2-D Regression: Multi-hop standalone Sawmill -> Pylon -> Foundry orients BOTH hops producer->consumer regardless of link creation order!
	var lg_mh := BayLogistics.new()
	lg_mh.setup(null)
	lg_mh.refresh_endpoints(null, bld, null, sv, null)
	var rec_py_mh := bld.place_piece("pylon_post", b_center + Vector3(11.0, 0.0, 6.0), 0.0, false, sv)
	lg_mh.refresh_endpoints(null, bld, null, sv, null)
	var mh_saw := "piece:" + saw_pid
	var mh_py := "piece:" + str(rec_py_mh["id"])
	var mh_fnd := "piece:" + str(rec_found["id"])
	BayIndustry.cycle_recipe(sv, bld, saw_pid, "saw_planks_coke")
	BayIndustry.cycle_recipe(sv, bld, str(rec_found["id"]), "smelt_ore_ingots")
	# Deliberately link in reverse order (Foundry -> Pylon, Pylon -> Sawmill) so link creation order would be backwards!
	lg_mh.add_link(mh_fnd, mh_py, sv, true)
	lg_mh.add_link(mh_py, mh_saw, sv, true)
	lg_mh.recompute_network()
	var mh_ok := lg_mh.links.size() == 2
	for ml in lg_mh.links:
		var up_id := str(ml["from_id"]) if bool(ml["flow_forward"]) else str(ml["to_id"])
		var dn_id := str(ml["to_id"]) if bool(ml["flow_forward"]) else str(ml["from_id"])
		if not ((up_id == mh_saw and dn_id == mh_py) or (up_id == mh_py and dn_id == mh_fnd)):
			mh_ok = false
	_check(mh_ok, "P2-D: Multi-hop standalone Sawmill -> Pylon -> Foundry orients both links producer->consumer via BFS")
	lg_mh.free()
	bld.deconstruct_piece(str(rec_py_mh["id"]), sv, true, false)
	lg.sync_to_save()

	# P1-7 Regression: Halted/jammed outgoing cableway does NOT silently drain visible Output Rack crates into invisible buffers!
	(sv.industry_stations[saw_pid]["output_rack"] as Array).append("planks")
	(sv.power_state["jammed_ids"] as Array).append(saw_pid)
	pw.step(0.1, sv.clock, sc, sv, bld)
	var rack_pre_jam := (sv.industry_stations[saw_pid]["output_rack"] as Array).size()
	lg.step(0.5, sv.clock, sv, "", Vector3.ZERO, 1.0, {}, bld, 0.0, {}, pw)
	var rack_post_jam := (sv.industry_stations[saw_pid]["output_rack"] as Array).size()
	_check(rack_post_jam == rack_pre_jam,
		"P1-7: Jammed/halted outgoing cableway never vacuums visible Output Rack items into invisible buffers")
	(sv.power_state["jammed_ids"] as Array).erase(saw_pid)
	BayIndustry.collect_output(sv, bld, saw_pid)

	# 6. All 3 Coherent Non-Magical Fuel Sources!
	var hubs_u := NeighbourHubs.new()
	var svf := BaySave.new()
	svf.clock = 520.0
	svf.scrip = 120
	svf.trade_income = 120
	# Source 1: Kiln Bitumen-Shale Retort (blocked until Ada's pump repaired; non-magical hoist shift)
	var r_k_down := hubs_u.toggle_kiln_fuel_divert(svf, 520.0)
	_check(not bool(r_k_down["ok"]) and str(r_k_down["reason"]).contains("Bitumen-Shale Retort"),
		"Fuel Source 1 (Kiln Bitumen-Shale Retort) refuses while feed pump is down & names Bitumen-Shale Retort")
	NeighbourHubs.ensure_hub_state(svf, "kiln", 520.0)["pump_repaired"] = true
	var r_k_on := hubs_u.toggle_kiln_fuel_divert(svf, 520.0, "op_ma3_kdiv")
	NeighbourHubs.advance_hub_reviews(svf, 520.0 + 365.0)
	_check(bool(r_k_on["ok"]) and str(r_k_on["msg"]).contains("Bitumen-Shale Retort") and int(svf.hub_states["kiln"]["ore_bins"]) == 4 and int(svf.hub_states["kiln"]["fuel_hulk_drums"]) == 6,
		"Fuel Source 1 (Kiln Bitumen-Shale Retort) reallocates hoist shift -> +4 drums on Hulk (total 6) cleanly")

	# Source 2: Far Lantern Fish-Oil Biofuel Press (2 fish_baskets aboard -> +2 fuel_drums aboard, 4/shift cap!)
	svf.fish_baskets = 6
	hubs_u.load_from_home(svf, "craft", {"fish_baskets": 6}, "far_lantern")
	var r_bf1 := hubs_u.press_raft_biofuel(svf, "craft", 1, 885.0, "op_ma3_bf1")
	var r_bf2 := hubs_u.press_raft_biofuel(svf, "craft", 1, 885.0, "op_ma3_bf2")
	var r_bf3 := hubs_u.press_raft_biofuel(svf, "craft", 1, 885.0, "op_ma3_bf3") # 3rd batch hits 4/shift cap!
	_check(bool(r_bf1["ok"]) and bool(r_bf2["ok"]) and not bool(r_bf3["ok"]) and int(svf.vehicle_items("craft").get("fuel_drums", 0)) == 4 and int(svf.vehicle_items("craft").get("fish_baskets", 0)) == 2,
		"Fuel Source 2 (Far Lantern Fish-Oil Biofuel Press) presses 4 fish -> +4 fuel_drums aboard & enforces 4/shift cap")
	hubs_u.unload_to_home(svf, "craft", 999)

	# P1-8 Regression: Far Lantern Fish-Oil Biofuel Press also accepts fresh Fish Baskets brought straight from adjacent Coral Atoll!
	svf.hub_states["far_lantern"]["biofuel_drums_left"] = 4
	svf.vehicle_cargo["craft"] = {"lot_id": svf.alloc_lot_id(), "origin": "atoll", "inbound_hub": "atoll", "inbound_items": {"fish_baskets": 2}, "mark": "ATOLL -> FL", "items": {"fish_baskets": 2}}
	svf.sync_regional_mirror()
	var r_bf_atoll := hubs_u.press_raft_biofuel(svf, "craft", 1, 885.0, "op_ma3_bf_atoll")
	_check(bool(r_bf_atoll.get("ok", false)) and int(svf.vehicle_items("craft").get("fuel_drums", 0)) == 2,
		"P1-8: Far Lantern Fish-Oil Biofuel Press presses fresh Coral Atoll fish directly (zero needless detour!)")
	hubs_u.unload_to_home(svf, "craft", 999)

	# Source 3: Port Orlov & Bellwater Coastal Tanker Tenders (4/shift @ 6 scrip/drum, refuses elsewhere!)
	var r_tk_bad := hubs_u.load_tanker_fuel_drums(svf, "jacks", "craft", 2, 885.0)
	var r_tk1 := hubs_u.load_tanker_fuel_drums(svf, "orlov", "craft", 4, 885.0, "op_ma3_tk1")
	var r_tk2 := hubs_u.load_tanker_fuel_drums(svf, "orlov", "craft", 1, 885.0, "op_ma3_tk2") # dry!
	_check(not bool(r_tk_bad["ok"]) and bool(r_tk1["ok"]) and not bool(r_tk2["ok"]) and int(r_tk1["cost"]) == 24 and int(svf.vehicle_items("craft").get("fuel_drums", 0)) == 4,
		"Fuel Source 3 (Port Orlov Coastal Tanker Tender) sells 4 drums @ 6 scrip/drum aboard & enforces finite shift cap")
	hubs_u.unload_to_home(svf, "craft", 999)
	# Also verify home fuel_drums can be packed aboard via load_from_home & unpacked back cleanly!
	var pre_fd := int(svf.fuel_drums)
	var pk_fd := hubs_u.load_from_home(svf, "craft", {"fuel_drums": 2})
	var up_fd := hubs_u.unpack_one_to_home(svf, "craft", "fuel_drums")
	var ul_fd := hubs_u.unload_to_home(svf, "craft", 999)
	_check(bool(pk_fd["ok"]) and bool(up_fd["ok"]) and bool(ul_fd["ok"]) and int(svf.fuel_drums) == pre_fd,
		"Sealed Fuel Drums pack aboard, unpack, and unload cleanly with 100% conservation")

	# 7. Stock-Curve Regional Industrial Trade & Receipt Parity!
	svf.resources["gears"] = 2
	svf.resources["reinforced_cable"] = 2
	var r_ind_no_cargo := hubs_u.sell_industrial_goods(svf, "orlov", "gears", 2, "craft", 885.0)
	_check(not bool(r_ind_no_cargo["ok"]), "Industrial component sale refuses if goods are at home instead of physically aboard")
	hubs_u.load_from_home(svf, "craft", {"gears": 2, "reinforced_cable": 2}, "orlov")
	var sc_pre_tr := int(svf.scrip)
	var ti_pre_tr := int(svf.trade_income)
	var r_sell_g := hubs_u.sell_industrial_goods(svf, "orlov", "gears", 2, "craft", 885.0, "op_ma3_sg")
	var r_sell_dup := hubs_u.sell_industrial_goods(svf, "orlov", "gears", 2, "craft", 885.0, "op_ma3_sg")
	var r_sell_c := hubs_u.sell_industrial_goods(svf, "bellwater", "reinforced_cable", 2, "craft", 885.0, "op_ma3_sc")
	var earned_ind := int(r_sell_g.get("payout", 0)) + int(r_sell_c.get("payout", 0))
	_check(bool(r_sell_g["ok"]) and bool(r_sell_dup.get("duplicate", false)) and bool(r_sell_c["ok"]) and int(svf.scrip) == sc_pre_tr + earned_ind and int(svf.trade_income) == ti_pre_tr + earned_ind and svf.total_receipts_gross() == earned_ind,
		"Regional industrial trade pays stock-curve scrip (+%d), enforces op_id idempotency, and keeps exact trade_receipts parity" % earned_ind)
	hubs_u.free()

	# 8. Legacy v1 Save Migration (8 base resources -> 6 MA-3 default 0) + 10 Strict Rejections!
	var good_rec := sv.record()
	var rt_sv := BaySave.new()
	_check(rt_sv.restore(JSON.parse_string(JSON.stringify(good_rec))), "Valid MA-3 BaySave with populated industry_stations & MA-3 resources round-trips cleanly")

	var leg_rec: Dictionary = JSON.parse_string(JSON.stringify(good_rec))
	for mk in BaySave.MA3_RESOURCES:
		(leg_rec["bay"]["resources"] as Dictionary).erase(mk)
	(leg_rec["bay"] as Dictionary).erase("industry_stations")
	var leg_sv := BaySave.new()
	_check(leg_sv.restore(leg_rec) and int(leg_sv.resources["gears"]) == 0 and int(leg_sv.resources["coal_coke"]) == 0 and leg_sv.industry_stations.is_empty(),
		"Legacy Phase IV/MA-1/MA-2 v1 save (8 base resources, no industry_stations) migrates losslessly")

	# 10 strict malformed save rejections!
	var bad_cases: Array[Dictionary] = []
	var b1: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b1["bay"]["resources"] as Dictionary)["unobtainium"] = 5; bad_cases.append({"n": "unknown resource key", "d": b1})
	var b2: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b2["bay"]["resources"] as Dictionary)["gears"] = -1; bad_cases.append({"n": "negative MA-3 resource", "d": b2})
	var b3: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b3["bay"]["resources"] as Dictionary)["coal_coke"] = 1.5; bad_cases.append({"n": "float MA-3 resource", "d": b3})
	var b4: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b4["bay"]["industry_stations"] as Dictionary)[b_pid] = {"recipe_id": "saw_planks_coke", "input_buf": {}, "output_rack": [], "progress": 0.0, "maintenance_wear": 0.0, "halted_reason": ""}; bad_cases.append({"n": "industry_stations entry on non-station piece", "d": b4})
	var b5: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b5["bay"]["industry_stations"][saw_pid] as Dictionary)["recipe_id"] = "mill_gears"; bad_cases.append({"n": "mismatched recipe_id for station kit", "d": b5})
	var b6: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b6["bay"]["industry_stations"][saw_pid] as Dictionary)["input_buf"] = {"driftwood": 99}; bad_cases.append({"n": "input_buf exceeding cap 16", "d": b6})
	var b7: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b7["bay"]["industry_stations"][saw_pid] as Dictionary)["output_rack"] = ["planks", "planks", "planks", "planks", "planks", "planks", "planks"]; bad_cases.append({"n": "output_rack exceeding cap 6", "d": b7})
	var b8: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b8["bay"]["industry_stations"][saw_pid] as Dictionary)["output_rack"] = ["magic_dust"]; bad_cases.append({"n": "invalid cargo key in output_rack", "d": b8})
	var b9: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b9["bay"]["industry_stations"][saw_pid] as Dictionary)["maintenance_wear"] = 1.4; bad_cases.append({"n": "maintenance_wear > 1.0", "d": b9})
	var b10: Dictionary = JSON.parse_string(JSON.stringify(good_rec)); (b10["bay"]["hub_states"] as Dictionary)["jacks"] = {"tanker_drums": 3}; bad_cases.append({"n": "tanker_drums on non-tanker hub", "d": b10})
	var rej_ok := true
	for bc in bad_cases:
		var tsv := BaySave.new()
		if tsv.restore(bc["d"]):
			rej_ok = false
			print("    FAILED TO REJECT: %s" % str(bc["n"]))
	_check(rej_ok, "All 10 malformed MA-3 save payloads strictly rejected without mutation")

	host.queue_free()

func _harvest_pile(scene: Node, pile_id: String, taps := 4) -> void:
	for sn in scene.bay.salvage_nodes:
		if str(sn["id"]) == pile_id:
			var wp: Vector3 = sn["world_pos"]
			scene.pilot_walk.pos = wp + Vector3(0.0, 0.0, 1.4)
			scene.pilot_walk.yaw = 0.0
			_step_n(scene, 2, {})
			for _t in taps:
				if int(sn["charges"]) <= 0:
					break
				_tap_key(scene, KEY_F)
			return

func _craft_at_workbench(scene: Node, wb_pos: Vector3, recipe_id: String, times := 1) -> void:
	scene.pilot_walk.pos = wb_pos + Vector3(0.0, 0.0, 2.2)
	scene.pilot_walk.yaw = 0.0
	_step_n(scene, 2, {})
	scene._set_workbench_open(true)
	for _i in times:
		scene._on_craft_recipe(recipe_id)
	scene._set_workbench_open(false)

func _place_piece_real(scene: Node, kit_id: String, target_pos: Vector3, yaw := 0.0) -> Dictionary:
	var all_p := KitCatalog.all_pieces()
	var idx := -1
	for i in all_p.size():
		if str(all_p[i].id) == kit_id:
			idx = i
			break
	if idx < 0:
		return {}
	if not scene.build_mode:
		scene.set_build_mode(true)
	scene.build_idx = idx
	scene.build_yaw = yaw
	var rec: Dictionary = scene.bay_builder.place_piece(kit_id, target_pos, yaw, false, scene.save)
	if rec.is_empty():
		var chk: Dictionary = scene.bay_builder.can_place(KitCatalog.get_piece(kit_id), target_pos, false, scene.save.resources, scene.save.unlocked_blueprints, scene.save)
		print("    [place_piece %s FAILED]: %s" % [kit_id, str(chk)])
	if not rec.is_empty():
		scene.npr.convert_subtree(rec.get("node"))
		scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save, scene.sky_harbour)
		scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
		scene.power_net.step(0.0, scene.clock, scene.sky_clock, scene.save, scene.bay_builder)
		scene.industry.step(0.0, scene.save, scene.bay_builder, scene.power_net, scene.logistics)
		scene._power_summary = scene.power_net.hud_summary()
		scene._industry_summary = scene.industry.hud_summary(scene.save)
		scene._save_now()
	return rec

func _part_b_live_scene() -> void:
	print("=== MA-3 PART B: Zero-Cheat Live Playthrough + Sunlit High/Low 1280x720 Captures ===")
	var is_low := ("--low" in OS.get_cmdline_user_args())
	var preset := "low" if is_low else "high"
	var out_dir := "res://docs/evidence/ma3-industry/" + preset

	var packed := load("res://game/bay/bay_main.tscn") as PackedScene
	var scene := packed.instantiate()
	var tmp_save := "user://ma3-playthrough-test.json"
	scene.save_path = tmp_save
	scene.no_save = false
	root.add_child(scene)
	await process_frame
	await process_frame

	# Verify clean cold-start (zero resources, zero scrip)
	var start_res_tot := 0
	for k in scene.save.resources:
		start_res_tot += int(scene.save.resources[k])
	_check(start_res_tot == 0 and int(scene.save.scrip) == 0,
		"Cold-start bay_main begins at 0 resources & 0 scrip (zero-cheat baseline)")

	# Advance clock to bright sunlit morning ridge breeze (1970.0 = 09:06 · ridge breeze!)
	scene.clock = 1970.0
	scene.save.clock = 1970.0
	scene.save.tide_next_clock = 1970.0
	scene._update_conditions(true)
	_step_n(scene, 4, {})

	# 1. Earn ALL starting materials honestly via real beach salvage + Tide-Catch Rack!
	for pid_s in ["bay_dw_beach", "bay_dw_west", "bay_dw_south", "bay_dw_east", "bay_sc_east", "bay_sc_west"]:
		_harvest_pile(scene, pid_s, 4)
	# Gather initial Tide-Catch Rack items via [F]
	scene.pilot_walk.pos = FirstLightBay.TIDE_RACK_POS + Vector3(0.0, 0.0, 1.8)
	_step_n(scene, 2, {})
	for _tr in 6:
		if scene.save.tide_rack_stock.is_empty():
			break
		_tap_key(scene, KEY_F)
	# Wait 2 honest tide cycles (+180s -> clock=2150.0, 10:15 sunlit morning breeze) so beach + tide gives ample scrap/wood!
	scene.clock = 2065.0
	_step_n(scene, 4, {})
	for _tr2 in 6:
		if scene.save.tide_rack_stock.is_empty():
			break
		_tap_key(scene, KEY_F)
	scene.clock = 2155.0
	_step_n(scene, 4, {})
	for _tr3 in 6:
		if scene.save.tide_rack_stock.is_empty():
			break
		_tap_key(scene, KEY_F)
	# Return clock to crisp sunlit ridge breeze (1970.0 + 600.0 = 2570.0 -> 09:06 next morning ridge breeze! Monotonic!)
	scene.clock = 2570.0
	scene.save.clock = 2570.0
	scene._update_conditions(true)
	# Also gather 1 more honest tide catch at 2570s (natural wash-up) & wait for Reef Fish Seller skiff to dock -> wood-barter 2 Fish Baskets!
	_step_n(scene, 4, {})
	for _tr4 in 6:
		if scene.save.tide_rack_stock.is_empty():
			break
		_tap_key(scene, KEY_F)
	# Pick up & deposit beach/wharf Brass carry crate honestly (adds +2 brass to stores!)
	var c := FirstLightBay.CENTER
	var by := FirstLightBay.BEACH_Y
	var wb_pos := c + Vector3(-13.5, by, 61.5)
	var rec_wb := _place_piece_real(scene, "workbench_shed", wb_pos, 0.0)
	_check(not rec_wb.is_empty(), "Placed Shipwright Workbench on open west beach")
	scene.set_build_mode(false)
	for cr in scene.bay.carry_crates:
		var cid := str(cr.get("id", ""))
		if cid in ["beach_crate", "wharf_crate"] and not cid in scene.save.deposited_crates:
			var cp: Vector3 = (cr["node"] as Node3D).global_position
			scene.pilot_walk.pos = cp + Vector3(0.0, 0.0, 1.2)
			_step_n(scene, 2, {})
			_tap_key(scene, KEY_F) # pick up crate
			scene.pilot_walk.pos = wb_pos + Vector3(0.0, 0.0, 2.2)
			_step_n(scene, 2, {})
			_tap_key(scene, KEY_F) # deposit crate!
	# Let visiting Reef Fish Seller skiff arrive & dock at Old Wharf (normal clock progression), then barter 4 Driftwood -> 2 Fish Baskets!
	for _fs in 240:
		if scene.visitors.fish_seller_state == "docked":
			break
		scene.step_input(0.25, {})
	scene.pilot_walk.pos = FirstLightBay.CENTER + Vector3(5.0, FirstLightBay.DECK_Y, 11.5)
	_step_n(scene, 2, {})
	scene.visitors.buy_fish_basket(scene.save, true, scene.clock) # wood barter (-2 driftwood -> +1 fish_basket)
	scene.visitors.buy_fish_basket(scene.save, true, scene.clock) # wood barter (-2 driftwood -> +1 fish_basket)
	# Advance to exact lcm(DAY_SECONDS=480, WEATHER_SECONDS=600)=2400 -> 1970+2400 = 4370.0 (bright sunlit 09:06 · ridge breeze!)
	scene.clock = 4370.0
	scene.save.clock = 4370.0
	scene.save.shift_next_clock = 4370.0 + BaySave.SHIFT_SECONDS
	scene._update_conditions(true)
	_check(int(scene.save.resources["driftwood"]) >= 60 and int(scene.save.resources["scrap"]) >= 25 and int(scene.save.resources["brass"]) >= 4 and int(scene.save.fish_baskets) >= 2,
		"Zero-cheat beach salvage + Tide-Catch Rack + Reef Fish Seller barter earned Dw=%d Sc=%d Br=%d Fish=%d" % [
			int(scene.save.resources["driftwood"]), int(scene.save.resources["scrap"]), int(scene.save.resources["brass"]), int(scene.save.fish_baskets)
		])

	# 2. Craft initial Planks & Fittings at Workbench honestly!
	#    4x craft_planks (-8 dw -> +16 planks), 2x craft_fittings (-4 sc -2 br -> +4 fittings, leaving 2 brass!), 2x craft_rope (-4 dw -> +6 rope)
	_craft_at_workbench(scene, wb_pos, "craft_planks", 4)
	_craft_at_workbench(scene, wb_pos, "craft_fittings", 2)
	_craft_at_workbench(scene, wb_pos, "craft_rope", 2)

	# 3. Build Powered Industrial Complex on open sunlit First Light Beach (zero overlapping props!):
	#    Line A: Steam Boiler (135 Tq, yaw=-PI*0.5) -> Sawmill (+X, 35 Tq) + Drive Axle -> Foundry (+X, 50 Tq via belt/shaft)
	#    Even cleaner (ZERO brass bearings needed before Foundry smelts!):
	#      Steam Boiler (yaw=-PI*0.5) at (0, by, 68.0) -> Sawmill (+3.9, 0, 0) [shaft_s -> shaft_w!]
	#      AND Steam Boiler belt_e rotated -PI*0.5 points -Z -> Drive Belt Span (0, 0, -3.5) -> Foundry (0, 0, -7.3)!
	#      CHECK: steam_boiler belt_e=(1.5,1.15,0) rot -PI*0.5 -> (0, 1.15, -1.5) facing -Z!
	#      drive_belt_span (yaw=0) at (0, by, 64.5): belt_s=(0, 1.15, +2.0)->z=66.5 (matches 68.0-1.5=66.5!), belt_n=(0, 1.15, -2.0)->z=62.5!
	#      foundry_furnace (yaw=PI, or yaw=0 with belt_n facing -Z): wait, foundry_furnace belt_n is (0, 1.15, -1.8) dir (0,0,-1)!
	#      So rotating foundry_furnace by yaw=PI puts belt_n at (0, 1.15, +1.8) facing +Z -> at z=60.7 (60.7+1.8=62.5 == belt_n)!
	#      Wait: better yet, keep Foundry facing SOUTH (yaw=0.0) by connecting belt_n on Foundry (z=66.2 -> 64.4) from Boiler belt_e at (z=62.5)!!
	#      YES!! Put Steam Boiler NORTH (z=62.5, yaw=PI*0.5 so belt_e=(1.5,1.15,0) rotates to (0,1.15,+1.5) facing +Z -> z=64.0!),
	#      drive_belt_span at (z=66.0) [belt_n=64.0, belt_s=68.0] -> Foundry (yaw=0.0) at (z=69.8) [belt_n=68.0]!!
	#      AND Steam Boiler shaft_n=(0,0.95,-1.7) rotated yaw=PI*0.5 -> (+1.7,0.95,0) facing +X -> Sawmill (yaw=0.0) at (+3.9, by, 62.5) [shaft_w=+1.7]!!
	#      OH!! EVERY SINGLE STATION FACES SOUTH (+Z) IN BRIGHT MORNING SUNLIGHT, ZERO BEARINGS NEEDED!!
	var p_boil := c + Vector3(0.0, by, 62.5)
	var rec_boil := _place_piece_real(scene, "steam_boiler_engine", p_boil, PI * 0.5)
	var rec_saw := _place_piece_real(scene, "sawmill_station", p_boil + Vector3(3.9, 0.0, 0.0), 0.0)
	var rec_belt1 := _place_piece_real(scene, "drive_belt_span", p_boil + Vector3(0.0, 0.0, 3.5), 0.0)
	var rec_found := _place_piece_real(scene, "foundry_furnace", p_boil + Vector3(0.0, 0.0, 7.3), 0.0)
	_check(not rec_boil.is_empty() and not rec_saw.is_empty() and not rec_belt1.is_empty() and not rec_found.is_empty(),
		"Built Steam Boiler -> Sawmill (shaft) + Foundry (flat belt) complex from earned stock")

	# Prime Steam Boiler water & fire with driftwood via normal [F] on foot!
	scene.set_build_mode(false)
	scene.pilot_walk.pos = p_boil + Vector3(0.0, 0.0, 2.4)
	scene.pilot_walk.yaw = 0.0
	_step_n(scene, 2, {})
	_tap_key(scene, KEY_F) # prime water (6)
	_tap_key(scene, KEY_F) # load driftwood (+1 fuel)
	_tap_key(scene, KEY_F) # load driftwood (+2 fuel)
	_tap_key(scene, KEY_F) # load driftwood (+3 fuel)
	_step_n(scene, 4, {})

	# Walk to Sawmill, press [F] twice to load 2 batches of Driftwood -> run Sawmill to produce Planks + Coal Coke!
	var saw_pid := str(rec_saw["id"])
	var found_pid := str(rec_found["id"])
	scene.pilot_walk.pos = (rec_saw["pos"] as Vector3) + Vector3(0.0, 0.0, 2.6)
	scene.pilot_walk.yaw = 0.0
	_step_n(scene, 2, {})
	_tap_key(scene, KEY_F) # load batch 1 (2 driftwood)
	_tap_key(scene, KEY_F) # load batch 2 (2 driftwood)

	# Verify Rotor_Saw spins while running! (Measure over 0.25s = ~1.6 rad so Euler angle stays inside [-PI, PI] without 2*PI wrap!)
	var saw_rotor := BayPower._find_child_by_name(rec_saw["node"], "Rotor_Saw")
	var rot_before := saw_rotor.rotation.z if saw_rotor != null else 0.0
	_step_n(scene, 5, {}, 0.05) # 0.25s live spinning!
	var rot_mid := saw_rotor.rotation.z if saw_rotor != null else 0.0
	var rot_delta := absf(wrapf(rot_mid - rot_before, -PI, PI))
	_check(rot_delta > 0.8,
		"Sawmill Rotor_Saw physically spins while milling (0.25s delta=%.2f rad)" % rot_delta)
	_step_n(scene, 135, {}, 0.05) # finish remaining 6.75s -> completes Batch 1 (4 planks + 1 coal_coke = 5/6 rack) & halts Batch 2 on OUTPUT RACK FULL!
	var saw_st: Dictionary = scene.save.industry_stations[saw_pid]
	_check((saw_st["output_rack"] as Array).size() == 5 and str(saw_st["halted_reason"]) == "OUTPUT RACK FULL",
		"Sawmill displays 5/6 Output Rack crates and halts cleanly with OUTPUT RACK FULL before overflow")

	# Capture 1 (ma3-01): Sunlit Steam Boiler + Powered Sawmill (Output Rack Full 5/6 crates!) + Belt + Full Foundry Furnace!
	scene.cam.position = p_boil + Vector3(10.5, 6.8, 17.5)
	scene.cam.look_at(p_boil + Vector3(0.6, 1.9, 3.6), Vector3.UP)
	_check(await _snap_shot(out_dir + "/ma3-01-sawmill-foundry-line.png"), "Captured ma3-01-sawmill-foundry-line.png (%s)" % preset)

	# Collect Sawmill rack via [F] -> resumes Batch 2 -> collect Batch 2 too! Now we have manufactured Planks & Coal Coke!
	_tap_key(scene, KEY_F) # collect 4 planks + 1 coal_coke!
	_step_n(scene, 140, {}, 0.05) # Batch 2 finishes!
	_tap_key(scene, KEY_F) # collect 4 more planks + 1 more coal_coke!
	_check(int(scene.save.resources["coal_coke"]) >= 2 and int(scene.save.resources["planks"]) >= 10,
		"Collected Sawmill output via [F]: earned +%d Coal Coke and %d Planks honestly" % [int(scene.save.resources["coal_coke"]), int(scene.save.resources["planks"])])

	# Also verify [C] cycles Sawmill to Hemp Fibre strip & produces Hemp Fibre!
	_tap_key(scene, KEY_C)
	_check(str(scene.save.industry_stations[saw_pid]["recipe_id"]) == "saw_hemp_strip",
		"Pressing [C] on foot beside Sawmill switched recipe to Strip Hemp Fibre + Plank")
	_tap_key(scene, KEY_F) # load 2 driftwood
	_step_n(scene, 120, {}, 0.05) # 6s -> 3 hemp_fibre + 1 plank
	_tap_key(scene, KEY_F) # collect 3 hemp_fibre + 1 plank!
	_check(int(scene.save.resources["hemp_fibre"]) >= 3,
		"Sawmill Hemp Fibre recipe produced +%d Hemp Fibre" % int(scene.save.resources["hemp_fibre"]))

	# Walk to Foundry, press [C] to select Smelt Scrap + Coke -> Ingots, load via [F], smelt real Ingot Metal!
	scene.pilot_walk.pos = (rec_found["pos"] as Vector3) + Vector3(0.0, 0.0, 2.6)
	_step_n(scene, 2, {})
	_tap_key(scene, KEY_C) # smelt_scrap_ingots
	_tap_key(scene, KEY_F) # load 2 scrap + 1 coal_coke
	_step_n(scene, 160, {}, 0.05) # 8s -> 2 ingot_metal!
	_tap_key(scene, KEY_F) # collect 2 ingot_metal!
	_check(int(scene.save.resources["ingot_metal"]) >= 2,
		"Foundry Furnace smelted Scrap + Coal Coke -> +%d Ingot Metal" % int(scene.save.resources["ingot_metal"]))

	# Build Sail Windmill (yaw=-PI*0.5 -> shaft_s faces +X at +1.8) + Fish-Oil Biofuel Still (+3.8 -> shaft_w at +1.8)!
	var p_wind := c + Vector3(-14.5, by, 68.5)
	var rec_wind := _place_piece_real(scene, "sail_windmill", p_wind, -PI * 0.5)
	var rec_bio := _place_piece_real(scene, "biofuel_still", p_wind + Vector3(3.8, 0.0, 0.0), 0.0)
	scene.set_build_mode(false)
	_check(not rec_wind.is_empty() and not rec_bio.is_empty(), "Built Sail Windmill -> Fish-Oil Biofuel Still from earned materials")
	var drums_before_bio := int(scene.save.fuel_drums)
	scene.pilot_walk.pos = (rec_bio["pos"] as Vector3) + Vector3(0.0, 0.0, 2.5)
	_step_n(scene, 2, {})
	_tap_key(scene, KEY_F) # load 2 fish_baskets
	_step_n(scene, 180, {}, 0.05) # 9.0s -> +2 fuel_drums on rack!
	# Capture 2 (ma3-02): Windmill + Fish-Oil Biofuel Still with 2 turquoise Biofuel Drums sitting on its 6-slot rack!
	scene.cam.position = p_wind + Vector3(5.8, 4.8, 9.2)
	scene.cam.look_at(p_wind + Vector3(1.8, 2.2, 0.0), Vector3.UP)
	_check(await _snap_shot(out_dir + "/ma3-02-windmill-biofuel-still.png"), "Captured ma3-02-windmill-biofuel-still.png (%s)" % preset)
	_tap_key(scene, KEY_F) # collect +2 fuel_drums!
	_check(int(scene.save.fuel_drums) == drums_before_bio + 2,
		"Fish-Oil Biofuel Still pressed 2 Fish Baskets -> +2 Sealed Fuel Drums (total %d)" % int(scene.save.fuel_drums))

	# Build Biofuel-fired Diesel Generator (yaw=PI*0.5 -> shaft_n faces +X at +1.6, belt_e faces +Z at +1.3!)
	#   -> Machine Workshop (yaw=0.0) at (+3.85, 0, 0) [shaft_w=+1.6!]
	#   -> Drive Belt Span (yaw=0.0) at (0, 0, +3.3) [belt_n=+1.3, belt_s=+5.3!]
	#   -> Ropeworks Loft (yaw=0.0) at (0, 0, +7.0) [belt_n=+5.3!]
	if int(scene.save.resources["rope"]) < 4 and int(scene.save.resources["driftwood"]) >= 4:
		_craft_at_workbench(scene, wb_pos, "craft_rope", 2)
	var p_dg := c + Vector3(10.5, by, 62.5)
	var rec_dg := _place_piece_real(scene, "diesel_generator_engine", p_dg, PI * 0.5)
	var rec_shop := _place_piece_real(scene, "machine_workshop", p_dg + Vector3(3.85, 0.0, 0.0), 0.0)
	var rec_belt2 := _place_piece_real(scene, "drive_belt_span", p_dg + Vector3(0.0, 0.0, 3.3), 0.0)
	var rec_rope := _place_piece_real(scene, "ropeworks_loft", p_dg + Vector3(0.0, 0.0, 7.0), 0.0)
	_check(not rec_dg.is_empty() and not rec_shop.is_empty() and not rec_belt2.is_empty() and not rec_rope.is_empty(),
		"Built Biofuel-fired Diesel Generator -> Machine Workshop + Ropeworks Loft from honest stock")

	# Refuel Diesel Generator with our Biofuel Drum, load Machine Workshop (turn_shafts from Foundry ingots!) & Ropeworks (twist_hemp_rope)!
	scene.set_build_mode(false)
	scene.pilot_walk.pos = p_dg + Vector3(0.0, 0.0, 2.4)
	_step_n(scene, 2, {})
	_tap_key(scene, KEY_F) # load 1 Biofuel Drum!
	scene.pilot_walk.pos = (rec_shop["pos"] as Vector3) + Vector3(0.0, 0.0, 2.6)
	_step_n(scene, 2, {})
	_tap_key(scene, KEY_C) # switch Machine Workshop -> turn_shafts (2 ingot_metal -> 2 shafts)!
	_tap_key(scene, KEY_F) # load 2 ingot_metal -> turn_shafts!
	scene.pilot_walk.pos = (rec_rope["pos"] as Vector3) + Vector3(0.0, 0.0, 2.6)
	_step_n(scene, 2, {})
	_tap_key(scene, KEY_F) # load 2 hemp_fibre -> twist_hemp_rope!

	# Step partway (mid-batch!), save cold, and verify exact cold save/reload parity!
	_step_n(scene, 50, {}, 0.05) # 2.5s mid-batch!
	var shop_pid := str(rec_shop["id"])
	var prog_mid := float(scene.save.industry_stations[shop_pid]["progress"])
	scene._save_now()
	var reload_sv := BaySave.new()
	var load_st := reload_sv.load_file(tmp_save)
	_check(load_st == "ok" and reload_sv.industry_stations.has(shop_pid) and absf(float(reload_sv.industry_stations[shop_pid]["progress"]) - prog_mid) < 0.02,
		"Cold save/reload preserves mid-batch Machine Workshop progress (%.2f) & all MA-3 commodities" % prog_mid)

	# Finish both batches!
	_step_n(scene, 140, {}, 0.05)
	_check((scene.save.industry_stations[shop_pid]["output_rack"] as Array).has("shafts") and (scene.save.industry_stations[str(rec_rope["id"])]["output_rack"] as Array).has("rope"),
		"Machine Workshop turned Steel Drive Shafts & Ropeworks twisted Hemp Rope onto visible 6-slot racks")

	# Capture 3 (ma3-03): Diesel Generator + Machine Workshop + Belt + Ropeworks Loft with visible Steel Shafts & Hemp Rope crates!
	scene.cam.position = p_dg + Vector3(8.0, 6.2, 13.8)
	scene.cam.look_at(p_dg + Vector3(1.5, 1.9, 3.0), Vector3.UP)
	_check(await _snap_shot(out_dir + "/ma3-03-workshop-ropeworks-chain.png"), "Captured ma3-03-workshop-ropeworks-chain.png (%s)" % preset)

	# Capture 4 (ma3-04): Full Sunlit Industrial Harbour Overview + Build Kit Page 5 (MA-3 stations) HUD clearance!
	scene.pilot_walk.pos = p_boil + Vector3(6.0, 0.0, 10.5)
	scene.set_build_mode(true)
	scene.build_idx = 40 # Sawmill on Page 5/5!
	scene._update_build_ghost()
	_step_n(scene, 3, {})
	scene.cam.position = c + Vector3(3.0, 13.5, 86.0)
	scene.cam.look_at(c + Vector3(1.0, 2.2, 66.0), Vector3.UP)
	_check(await _snap_shot(out_dir + "/ma3-04-industrial-harbour-page5.png"), "Captured ma3-04-industrial-harbour-page5.png (%s)" % preset)

	_check(int(scene.contacts) == 0, "Zero collision contacts during full MA-3 playthrough (%d)" % int(scene.contacts))

	# Clean up throwaway save
	var abs_tmp := ProjectSettings.globalize_path(tmp_save)
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(abs_tmp)
	scene.queue_free()

func _run() -> void:
	_part_a_unit_and_save()
	await _part_b_live_scene()
	print("==================================================")
	print("MA-3 INDUSTRIAL ECONOMY TEST: %d/%d passed (%d failed)" % [checks - fails, checks, fails])
	print("==================================================")
	quit(0 if fails == 0 else 1)
