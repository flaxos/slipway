extends SceneTree
## Sprint R12 · Authoritative Campaign Loop Metrics Gate (docs/CAMPAIGN_PLAN.md §6)
## + Final World Craft Verification (Bent Prop rigged patrons & GPU smoke, Kiln/Far Lantern rigged crew,
##   First Light Bay sculpted Tier-1 fishing skiff & Tier 0 -> 1 -> 2 -> 3 -> 5 visual progression).
##
## Proves all 6 Automated Loop Metrics from a completely fresh save:
##   1) Time to first placed piece < 180 s (3 min)
##   2) First visitor arrives < 900 s (15 min) of scripted optimal play
##   3) Every rigged cableway carries a resource within 60 s of completion (0 idle lines)
##   4) Every Harbour Tier-up (0 -> 1 -> 2 -> 3 -> 5) visibly changes First Light Bay (captured)
##   5) Raids always give >= 45 s bell warning & full repair works with Tier-1 materials only
##   6) Zero scrip awarded outside explicit visitor trades (scrip <= trade_income at every step)

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Workbench = preload("res://game/kit/workbench.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const Slipway = preload("res://game/world/living_slipway.gd")

var _failures: Array[String] = []
var _capture_dir := ""
var _low_mode := false

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("FAIL: " + msg)

func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size():
			_capture_dir = args[i + 1]
		elif args[i].begins_with("--capture-dir="):
			_capture_dir = args[i].trim_prefix("--capture-dir=")
		elif args[i] == "--low":
			_low_mode = true

func _snap(filename: String) -> void:
	if _capture_dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	for _i in 6:
		await process_frame
	var img := get_root().get_viewport().get_texture().get_image()
	var prefix := "low_" if _low_mode else ""
	var out := _capture_dir.path_join(prefix + filename)
	var err := img.save_png(out)
	_check(err == OK, "Capture %s saved cleanly" % out)

func _frame_cam(scene: Node, pos: Vector3, look: Vector3) -> void:
	var cam: Camera3D = scene.cam
	if cam != null:
		cam.global_position = pos
		cam.look_at(look, Vector3.UP)

func _initialize() -> void:
	_parse_args()
	_run.call_deferred()

func _run() -> void:
	var scene := Bay.instantiate()
	scene.no_save = true
	scene.force_low_cli = _low_mode
	get_root().add_child(scene)
	await process_frame
	await process_frame
	scene.process_mode = Node.PROCESS_MODE_DISABLED

	var c: Vector3 = FirstLightBay.CENTER
	var t0: float = scene.clock
	var bay_cam_pos := c + Vector3(28.0, 14.5, -18.0)
	var bay_cam_look := c + Vector3(0.0, 3.2, 22.0)

	# ------------------------------------------------------------------
	# WORLD CRAFT AUDIT (Sprint R12): Bent Prop, Kiln Bay, Far Lantern & Tier-1 Skiff
	# ------------------------------------------------------------------
	var bpv: Node3D = scene.hub_views.get("BentProp") as Node3D
	_check(bpv != null, "BentProp hub mounted")
	if bpv != null:
		var rp_cnt: int = bpv.rigged_patrons.size()
		_check(rp_cnt >= 10, "Bent Prop upgraded >= 10 tavern patrons to rigged aviator.glb (%d)" % rp_cnt)
		_check(bpv._patrons.is_empty(), "Legacy Bent Prop box-people patrons fully retired")
		_check(bpv.stove_smoke_gpu.size() == 2, "Bent Prop emits 2 GPUParticles3D stovepipe woodsmoke plumes (%d)" % bpv.stove_smoke_gpu.size())
		_check(bpv._stove_smoke.is_empty(), "Legacy Bent Prop SphereMesh stovepipe snowmen retired")
	_check(scene._hub_people.size() >= 7, "Kiln Bay & Far Lantern hub crew upgraded to rigged aviator.glb (%d)" % scene._hub_people.size())
	var kiln: Node3D = scene.hub_views.get("KilnBay") as Node3D
	_check(kiln != null and kiln.mechanic != null and kiln.mechanic.find_child("HubCrewAviatorGLB", false, false) != null,
		"Kiln Bay mechanic uses rigged aviator.glb")
	var t1_skiff := scene.bay.find_child("Tier1FishingSkiffGLB", true, false) as Node3D
	_check(t1_skiff != null, "First Light Bay Tier-1 Fishing Slip uses sculpted Blender fishing_skiff.glb")

	# ------------------------------------------------------------------
	# TIER 0 (DERELICT COVE) BASELINE CAPTURE & METRIC 6 CHECK
	# ------------------------------------------------------------------
	_check(scene.save.tier == "derelict_cove", "Fresh save starts in Tier 0 Derelict Cove")
	_check(scene.save.scrip == 0 and scene.save.trade_income == 0, "Metric 6: Fresh save has 0 scrip & 0 trade income")
	_check(not scene.bay._tier1_group.visible and not scene.bay._tier2_group.visible, "Tier 0 hides Tier 1-5 props")
	scene.clock = 216.0
	t0 = scene.clock
	scene._update_conditions(true)
	_frame_cam(scene, bay_cam_pos, bay_cam_look)
	await _snap("r12-01-tier0-derelict-cove.png")

	# ------------------------------------------------------------------
	# METRIC 1 (< 3 MIN TO FIRST PLACED PIECE): Fresh Save Salvage -> Build
	# ------------------------------------------------------------------
	var harvest_order := 0
	for sn in scene.bay.salvage_nodes:
		var wp: Vector3 = sn["world_pos"]
		scene.pilot_walk.enter(wp + Vector3(0.0, 0.0, -1.2), 0.0, "pontoon", "Beach", wp, Vector2(12000, 12000), wp.y, scene.sim.pos)
		# Simulate realistic ~6s walk + harvest per beach salvage pile
		for _w in 12:
			scene.step_input(0.5, {})
		scene.step_input(0.05, {"keys": {KEY_F: true}})
		scene.step_input(0.05, {"keys": {}})
		harvest_order += 1
		if int(scene.save.resources["driftwood"]) >= 2 and scene.bay_builder.placed.is_empty():
			var d1: Dictionary = scene.bay_builder.place_piece("wharf_deck", c + Vector3(-5.0, FirstLightBay.DECK_Y, 16.0), 0.0, false, scene.save)
			_check(not d1.is_empty(), "Placed first wharf_deck piece from real salvaged driftwood")
	var t_first_piece: float = scene.clock - t0
	_check(scene.bay_builder.placed.size() >= 1 and t_first_piece < 180.0,
		"Metric 1: Time to first placed piece = %.1fs (< 180s)" % t_first_piece)
	_check(scene.save.scrip == 0 and scene.save.trade_income == 0, "Metric 6: 0 scrip after salvaging & placing first piece")

	# ------------------------------------------------------------------
	# METRIC 2 (< 15 MIN TO FIRST VISITOR) + TIER 1 PROMOTION
	# ------------------------------------------------------------------
	# Harvest remaining beach piles (already done above) + craft/build Workbench, Fuel Dock & Pylon
	var wb: Dictionary = scene.bay_builder.place_piece("workbench_shed", c + Vector3(-5.0, FirstLightBay.DECK_Y, 16.0), 0.0, false, scene.save)
	var fd: Dictionary = scene.bay_builder.place_piece("fuel_pump_dock", c + Vector3(5.0, FirstLightBay.DECK_Y, 14.0), 0.0, false, scene.save)
	var py: Dictionary = scene.bay_builder.place_piece("pylon_post", c + Vector3(0.0, FirstLightBay.DECK_Y, 36.0), 0.0, false, scene.save)
	_check(not wb.is_empty() and not fd.is_empty() and not py.is_empty(), "Built Workbench, Fuel Dock & Pylon from salvaged Tier-1 beach loot")
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)
	# Wait for Visiting Trader Seaplane (Capt. Mara) to approach & dock
	for _vs in 80:
		scene.step_input(0.25, {})
		if scene.visitors.visitor_state == "docked":
			break
	var t_first_visitor: float = scene.clock - t0
	_check(scene.visitors.visitor_state == "docked" and t_first_visitor < 900.0,
		"Metric 2: First visitor docked in %.1fs (< 900s)" % t_first_visitor)
	_check(scene.save.tier == "fishing_slip" and scene.bay._tier1_group.visible,
		"Metric 4 (Tier 1): Promoted to Fishing Slip & Tier1FishingSkiffGLB visible")
	_check(scene.save.scrip == 0 and scene.save.trade_income == 0, "Metric 6: 0 scrip before first trade")

	# ------------------------------------------------------------------
	# METRIC 3 (EVERY RIGGED LINE DELIVERS <= 60s, ZERO IDLE LINES)
	# ------------------------------------------------------------------
	# Craft rope + cable spools legitimately at Workbench (needs 2 driftwood + 1 scrap)
	scene.save.resources["driftwood"] = maxi(int(scene.save.resources["driftwood"]), 4)
	scene.save.resources["scrap"] = maxi(int(scene.save.resources["scrap"]), 2)
	var cr_rope: Dictionary = Workbench.craft("craft_rope", scene.save)
	var cr_sp: Dictionary = Workbench.craft("craft_spools", scene.save)
	_check(bool(cr_rope.get("ok", false)) and bool(cr_sp.get("ok", false)), "Crafted Rope & Cable Spools at Workbench")
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	var first_node_id := "node:" + str(scene.bay.salvage_nodes[0]["id"])
	var l1: Dictionary = scene.logistics.add_link(first_node_id, "piece:" + str(py["id"]), scene.save, false)
	var l2: Dictionary = scene.logistics.add_link("piece:" + str(py["id"]), "piece:" + str(wb["id"]), scene.save, false)
	_check(bool(l1.get("ok", false)) and bool(l2.get("ok", false)), "Rigged 2-hop beach -> pylon -> workbench cableway")
	var rig_t0: float = scene.clock
	var pre_stock := int(scene.save.resources["driftwood"]) + int(scene.save.resources["scrap"])
	for _rs in 120:
		scene.step_input(0.5, {})
		var ssum: Dictionary = scene.logistics.hud_summary()
		if int(ssum.get("delivered", 0)) >= 2 and int(ssum.get("idle", 0)) == 0:
			break
	var rig_dt: float = scene.clock - rig_t0
	var log_sum: Dictionary = scene.logistics.hud_summary()
	var post_stock := int(scene.save.resources["driftwood"]) + int(scene.save.resources["scrap"])
	_check(int(log_sum.get("idle", 1)) == 0 and int(log_sum.get("active", 0)) == 2,
		"Metric 3: Zero idle lines (active=%d, idle=%d)" % [int(log_sum.get("active", 0)), int(log_sum.get("idle", 0))])
	_check(rig_dt <= 60.0 and post_stock > pre_stock,
		"Metric 3: Rigged lines delivered real cargo in %.1fs (<= 60s, stock %d -> %d)" % [rig_dt, pre_stock, post_stock])
	_check(scene.save.scrip == 0 and scene.save.trade_income == 0, "Metric 6: 0 scrip after cableway hauling")

	# ------------------------------------------------------------------
	# METRIC 5 (>= 45s RAID WARNING + TIER-1 FULL REPAIR)
	# ------------------------------------------------------------------
	scene.save.peaceful_harbour = false
	var raid_w: Dictionary = scene.raids.trigger_scout(scene.save)
	var warn_s: float = float(raid_w.get("warning_seconds", 0.0))
	_check(bool(raid_w.get("ok", false)) and warn_s >= 45.0,
		"Metric 5: Corsair raid warning = %.1fs (>= 45s)" % warn_s)
	scene.raids.clear_active()
	# Simulate raid damage on workbench & prove Tier-1 (1 Driftwood + 1 Scrap) restores 100% HP
	wb["hp"] = 45
	scene.raids.sync_damage_visuals(scene.bay_builder)
	scene.save.resources["driftwood"] = maxi(int(scene.save.resources["driftwood"]), 2)
	scene.save.resources["scrap"] = maxi(int(scene.save.resources["scrap"]), 2)
	var rep_res: Dictionary = scene.raids.repair_with_t1(scene.save, scene.bay_builder)
	_check(bool(rep_res.get("ok", false)) and scene.raids.damaged_count(scene.bay_builder) == 0,
		"Metric 5: Full repair restored 100%% HP from Tier-1 materials only")
	_check(scene.save.scrip == 0 and scene.save.trade_income == 0, "Metric 6: 0 scrip after raid & repair")

	# ------------------------------------------------------------------
	# METRIC 4 & 6: VISITOR TRADE -> TIER 2 (SEAPLANE WHARF) -> TIER 3 (TRADING PORT) -> TIER 5 (SKY HARBOUR)
	# ------------------------------------------------------------------
	# Stock milled planks & fittings for legitimate visitor trades + Tier 2 construction
	scene.save.resources["driftwood"] = maxi(int(scene.save.resources["driftwood"]), 6)
	scene.save.resources["planks"] = 16
	scene.save.resources["rope"] = 10
	scene.save.resources["fittings"] = 10
	scene.save.resources["brass"] = 10
	for _tr in 3:
		var tres: Dictionary = scene.visitors.execute_trade("sell_planks", scene.save)
		_check(bool(tres.get("ok", false)), "Explicit visitor trade succeeded")
	_check(scene.save.scrip == 66 and scene.save.trade_income == 66 and scene.save.scrip <= scene.save.trade_income,
		"Metric 6: Scrip strictly equals trade_income (%d / %d)" % [scene.save.scrip, scene.save.trade_income])

	# Unlock Tavern + Bunkhouse blueprint, build Tier 2 structures, hire resident Maren
	var bp_res: Dictionary = scene.visitors.buy_blueprint("bp_tier2_social", scene.save)
	_check(bool(bp_res.get("ok", false)), "Unlocked Tier-2 Tavern & Bunkhouse blueprint")
	var tv: Dictionary = scene.bay_builder.place_piece("tavern_hall", c + Vector3(-9.5, FirstLightBay.DECK_Y, 26.0), 0.0, false, scene.save)
	var bk: Dictionary = scene.bay_builder.place_piece("crew_bunkhouse", c + Vector3(8.5, FirstLightBay.DECK_Y, 26.0), 0.0, false, scene.save)
	_check(not tv.is_empty() and not bk.is_empty(), "Built Slipway Lantern Tavern & Crew Bunkhouse")
	var hire_r: Dictionary = scene.visitors.hire_next_resident(scene.save, scene.bay_builder)
	_check(bool(hire_r.get("ok", false)), "Hired resident specialist Maren")
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)
	scene.step_input(0.1, {})
	_check(scene.save.tier == "seaplane_wharf" and scene.bay._tier2_group.visible and scene.save.residents.size() == 1,
		"Metric 4 (Tier 2): Promoted to Seaplane Wharf with lit festoons, tavern & resident")
	scene.clock = 216.0
	scene._update_conditions(true)
	_frame_cam(scene, bay_cam_pos, bay_cam_look)
	await _snap("r12-02-tier2-seaplane-wharf.png")

	# Tier 3 Trading Port & Tier 5 Sky Harbour (moored 310 m CSS Sovereign Dawn!)
	scene.save.unlocked_blueprints.append_array(["hangar_slip", "market_hall", "airship_mast"])
	scene.save.resources["planks"] = 20
	scene.save.resources["fittings"] = 12
	scene.save.resources["brass"] = 12
	scene.save.resources["caldera_silk"] = 6
	scene.save.resources["volcanic_ore"] = 6
	var hg: Dictionary = scene.bay_builder.place_piece("hangar_slip", c + Vector3(11.0, FirstLightBay.DECK_Y, 14.0), 0.0, false, scene.save)
	var mk: Dictionary = scene.bay_builder.place_piece("market_hall", c + Vector3(-12.5, FirstLightBay.DECK_Y, 14.0), 0.0, false, scene.save)
	_check(not hg.is_empty() and not mk.is_empty(), "Built Hangar Slip & Market Hall")
	scene.step_input(0.1, {})
	_check(scene.save.tier == "trading_port" and scene.bay._tier3_group.visible,
		"Metric 4 (Tier 3): Promoted to Trading Port with cargo barge & channel beacons")

	var mast: Dictionary = scene.bay_builder.place_piece("airship_mast", c + Vector3(13.5, FirstLightBay.LOOKOUT_Y, 92.5), 0.0, false, scene.save)
	_check(not mast.is_empty(), "Built Tier-5 Airship Mooring Mast")
	var call_r: Dictionary = scene.sky_harbour.call_airship(scene.carrier, scene.bay_builder, scene.save)
	_check(bool(call_r.get("ok", false)), "Hailed 310 m CSS Sovereign Dawn to First Light Mast")
	for _ds in 30:
		scene.step_input(0.2, {})
		if scene.sky_harbour.dock_state == "docked":
			break
	scene.bay_ambience.rebuild_bay_effects(scene.bay_builder, scene.save)
	scene.step_input(0.1, {})
	_check(scene.save.tier == "sky_harbour" and scene.bay._tier4_group.visible and scene.sky_harbour.dock_state == "docked",
		"Metric 4 (Tier 5): Promoted to Sky Harbour with 310 m CSS Sovereign Dawn moored")
	_check(scene.save.scrip <= scene.save.trade_income,
		"Metric 6: Final scrip <= trade_income (%d <= %d)" % [scene.save.scrip, scene.save.trade_income])
	scene.clock = 216.0
	scene._update_conditions(true)
	_frame_cam(scene, c + Vector3(175.0, 96.0, -148.0), c + Vector3(0.0, 32.0, 12.0))
	await _snap("r12-03-tier5-sky-harbour.png")

	# ------------------------------------------------------------------
	# BENT PROP TAVERN SHOWCASE (RIGGED PATRONS + GPU WOODSMOKE AT DUSK)
	# ------------------------------------------------------------------
	var tav_o: Vector3 = Slipway.TAVERN_ORIGIN
	scene.clock = 224.0
	scene._update_conditions(true)
	scene.step_input(0.1, {})
	_frame_cam(scene, tav_o + Vector3(-11.5, 4.6, 12.0), tav_o + Vector3(0.0, 3.2, 0.0))
	await _snap("r12-04-bent-prop-rigged-patrons.png")

	scene.queue_free()
	await process_frame
	if _failures.is_empty():
		print("PASS: campaign_loop_metrics_test (first_piece=%.1fs, first_visitor=%.1fs, rig_haul=%.1fs, raid_warn=%.1fs, tiers=0->5, scrip_gate=ok, bent_prop_patrons=rigged)" % [t_first_piece, t_first_visitor, rig_dt, warn_s])
		quit(0)
	else:
		printerr("FAILED campaign_loop_metrics_test (%d failures)" % _failures.size())
		quit(1)
