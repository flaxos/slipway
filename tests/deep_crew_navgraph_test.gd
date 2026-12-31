extends SceneTree
## Sprint D3 Verification Suite:
##  1) Live BayNavGraph (A*) across Wharf, Beach, Stairs, Rope Bridge & Cliff Cargo Lift.
##  2) Disconnected Island Flak Turret triggers "No walkway to ..." warning on Crew Job Board (T),
##     clearing immediately when a Rope Bridge is snapped across the open water gap.
##  3) Gunner sprints (Sprint_Loop) across the Rope Bridge to man the Island Flak Turret on Corsair raid alarm.
##  4) Beach Salvager completes physical A* walk -> harvest -> visible crate Carry_Walk -> Depot deposit (0 scrip).
##  5) Shipwright Mechanic rides Cliff Cargo Lift (RIDING_LIFT) to reach & mend a damaged Cliff Lookout shack!

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")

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
	scene.clock = 218.0
	scene.save.resources["driftwood"] = 80
	scene.save.resources["scrap"] = 60
	scene.save.resources["planks"] = 50
	scene.save.resources["rope"] = 40
	scene.save.resources["brass"] = 30
	scene.save.resources["fittings"] = 30
	scene.save.unlocked_blueprints.append_array(["tavern_hall", "crew_bunkhouse"])

	# Build Workbench, Fuel Dock, Bunkhouse & Tavern on Bay
	var wb: Dictionary = scene.bay_builder.place_piece("workbench_shed", c + Vector3(-8.0, FirstLightBay.BEACH_Y, 61.0), 0.0, false, scene.save)
	var fuel: Dictionary = scene.bay_builder.place_piece("fuel_pump_dock", c + Vector3(-5.0, FirstLightBay.DECK_Y, 10.5), 0.0, false, scene.save)
	var bunk: Dictionary = scene.bay_builder.place_piece("crew_bunkhouse", c + Vector3(8.0, FirstLightBay.BEACH_Y, 63.0), 0.0, false, scene.save)
	_check(not wb.is_empty() and not fuel.is_empty() and not bunk.is_empty(), "Built base harbour structures")

	# ------------------------------------------------------------------
	# 1. STAIRS & ELEVATED DECK A* CONNECTIVITY TEST
	# ------------------------------------------------------------------
	var st_pos := c + Vector3(-16.0, FirstLightBay.BEACH_Y, 64.0)
	var hi_deck_pos := c + Vector3(-16.0, FirstLightBay.BEACH_Y + 2.4, 60.0)
	var hi_pil: Dictionary = scene.bay_builder.place_piece("piling_post", hi_deck_pos, 0.0, false, scene.save)
	var hi_deck: Dictionary = scene.bay_builder.place_piece("wharf_deck", hi_deck_pos, 0.0, false, scene.save)
	_check(not hi_pil.is_empty() and not hi_deck.is_empty(), "Placed elevated 2nd-story wharf deck on piling")
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	_check(not scene.visitors.nav_graph.is_reachable(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), hi_deck_pos),
		"Elevated +2.4m deck is UNREACHABLE without stairs")
	var st_rec: Dictionary = scene.bay_builder.place_piece("stairs_flight", st_pos, 0.0, false, scene.save)
	_check(not st_rec.is_empty(), "Placed stairs_flight leading up to elevated deck")
	var st_path: Array = scene.visitors.nav_graph.find_path(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), hi_deck_pos)
	var used_stairs := false
	for wp in st_path:
		if str(wp.get("edge_kind", "")) == "stairs":
			used_stairs = true
	_check(not st_path.is_empty() and used_stairs, "Elevated +2.4m deck became reachable via A* stairs edge (hops=%d)" % st_path.size())

	# ------------------------------------------------------------------
	# 2. DISCONNECTED ISLAND FLAK TURRET -> "No walkway" WARNING -> ROPE BRIDGE FIX
	# ------------------------------------------------------------------
	# Open water gap of 6.0 m east of Old Wharf (Old Wharf east edge = x+2.2; Island Deck west edge = x+8.2)
	var isl_pos := c + Vector3(10.2, FirstLightBay.DECK_Y, 24.0)
	var isl_pil: Dictionary = scene.bay_builder.place_piece("piling_post", isl_pos, 0.0, false, scene.save)
	var isl_deck: Dictionary = scene.bay_builder.place_piece("wharf_deck", isl_pos, 0.0, false, scene.save)
	var isl_tur: Dictionary = scene.bay_builder.place_piece("flak_turret_dock", isl_pos, 0.0, false, scene.save)
	_check(not isl_pil.is_empty() and not isl_deck.is_empty() and not isl_tur.is_empty(), "Built isolated Island Pier + Flak Turret across 6m water gap")
	_check(not scene.visitors.nav_graph.is_reachable(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), isl_pos),
		"Island Flak Turret strictly UNREACHABLE across open 6m water channel")

	# Trade legitimately with docked visitor to earn 60 scrip & hire Maren (salvage), Tomas (mechanic), Kip (gunner)
	for _i in 120:
		scene.clock += 0.1
		scene.visitors.step(0.1, scene.clock, scene.save, scene.bay_builder, scene.bay, scene.raids, scene.logistics)
	for _t in 3:
		scene.visitors.execute_trade("sell_planks", scene.save, scene.bay_builder)
	for _h in 3:
		_check(bool(scene.visitors.hire_next_resident(scene.save, scene.bay_builder).get("ok", false)), "Hired resident %d" % (_h + 1))
	_check(scene.save.residents.size() == 3, "3 residents active (Maren, Tomas, Kip)")
	scene.visitors.cycle_resident_job(0, scene.save, scene.bay_builder)  # Maren: rigging -> salvage
	_check(BayVisitors.resident_job(scene.save.residents[0]) == "salvage", "Maren assigned Beach Salvage")

	# Step 1.5 s so Crew AI evaluates reachability -> Kip must warn "No walkway to Harbour Flak Turret"!
	for _i in 15:
		scene.clock += 0.1
		scene.visitors.step(0.1, scene.clock, scene.save, scene.bay_builder, scene.bay, scene.raids, scene.logistics)
	var kip_st0: Dictionary = scene.visitors.crew_status_summary(2)
	_check(str(kip_st0.get("unreachable_msg", "")).find("No walkway") >= 0,
		"Gunner Kip surfaced unreachable walkway warning (%s)" % str(kip_st0.get("unreachable_msg", "")))

	# Capture Crew Job Board (T) showing live amber WARN: No walkway to Harbour Flak Turret!
	scene._set_visitor_open(true)
	var row_txt: String = (scene.visitor_panel._rows["job:2"] as Button).text
	_check(row_txt.find("No walkway") >= 0, "Crew Job Board row [8] displays live walkway warning (%s)" % row_txt)
	await _snap("d3-01-unreachable-turret-warning.png")
	scene._set_visitor_open(false)

	# Snap Rope Bridge across the exact 6.0 m water gap (center x = +5.2, yaw = PI/2)!
	var br_rec: Dictionary = scene.bay_builder.place_piece("rope_bridge", c + Vector3(5.2, FirstLightBay.DECK_Y, 24.0), PI * 0.5, false, scene.save)
	_check(not br_rec.is_empty(), "Snapped Rope Bridge across 6.0 m water gap")
	_check(scene.visitors.nav_graph.is_reachable(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), isl_pos),
		"BayNavGraph auto-rebuilt on bay_changed: Island Flak Turret NOW REACHABLE across Rope Bridge!")

	# ------------------------------------------------------------------
	# 3. GUNNER SPRINTS ACROSS ROPE BRIDGE ON RAID BELL + SALVAGER CARRIES CRATE
	# ------------------------------------------------------------------
	var sc_res: Dictionary = scene.raids.trigger_scout(scene.save)
	_check(bool(sc_res.get("ok", false)), "Triggered Corsair Scout raid bell")
	var pre_mat := int(scene.save.resources["driftwood"]) + int(scene.save.resources["scrap"])
	var pre_scrip := int(scene.save.scrip)
	var saw_sprint := false
	var saw_carry_crate := false
	var captured_mid_action := false

	for step_i in 220:  # 22.0 s
		scene.clock += 0.1
		scene.visitors.step(0.1, scene.clock, scene.save, scene.bay_builder, scene.bay, scene.raids, scene.logistics)
		var m_cn: Dictionary = scene.visitors._crew_nodes[0]
		var k_cn: Dictionary = scene.visitors._crew_nodes[2]
		if str(k_cn.get("task", "")).find("Sprinting") >= 0:
			saw_sprint = true
		if str(m_cn.get("state", "")) == "CARRYING" and (m_cn["crate_mesh"] as MeshInstance3D).visible:
			saw_carry_crate = true
			if not captured_mid_action and bool(k_cn.get("stationed", false)):
				captured_mid_action = true
				scene.npr.convert_subtree(scene.bay_builder)
				scene._update_conditions(true)
				_frame_cam(scene, c + Vector3(18.0, 12.5, 42.0), c + Vector3(4.0, 2.0, 32.0))
				await _snap("d3-02-gunner-bridge-sprint-and-salvage-carry.png")

	var kip_st1: Dictionary = scene.visitors.crew_status_summary(2)
	var maren_st1: Dictionary = scene.visitors.crew_status_summary(0)
	var post_mat := int(scene.save.resources["driftwood"]) + int(scene.save.resources["scrap"])
	_check(str(kip_st1.get("unreachable_msg", "")).is_empty(), "Unreachable turret warning cleared after Rope Bridge built")
	_check(saw_sprint and bool(kip_st1.get("stationed", false)),
		"Gunner Kip sprinted along A* across Rope Bridge & manned Island Flak Turret (sprint=%s, stationed=%s)" % [saw_sprint, kip_st1.get("stationed")])
	_check(saw_carry_crate and int(maren_st1.get("deliveries", 0)) >= 1 and post_mat > pre_mat,
		"Salvager Maren walked, harvested, carried visible crate & deposited real mats (carry=%s, del=%d, mat %d->%d)" % [
			saw_carry_crate, int(maren_st1.get("deliveries", 0)), pre_mat, post_mat])
	if not captured_mid_action:
		scene.npr.convert_subtree(scene.bay_builder)
		scene._update_conditions(true)
		_frame_cam(scene, c + Vector3(18.0, 12.5, 42.0), c + Vector3(4.0, 2.0, 32.0))
		await _snap("d3-02-gunner-bridge-sprint-and-salvage-carry.png")
	scene.raids.clear_active()

	# ------------------------------------------------------------------
	# 4. SHIPWRIGHT MECHANIC RIDES CLIFF CARGO LIFT TO MEND DAMAGED CLIFF SHACK
	# ------------------------------------------------------------------
	var lift_pos := c + Vector3(12.0, FirstLightBay.LOOKOUT_Y, 86.4)
	var cliff_shack_pos := c + Vector3(13.0, FirstLightBay.LOOKOUT_Y, 90.0)
	var lift_rec: Dictionary = scene.bay_builder.place_piece("cliff_cargo_lift", lift_pos, 0.0, false, scene.save)
	var cshack: Dictionary = scene.bay_builder.place_piece("watch_lantern_shack", cliff_shack_pos, 0.0, false, scene.save)
	_check(not lift_rec.is_empty() and not cshack.is_empty(), "Placed Timber Cliff Cargo Lift & Watch Shack on Cliff Lookout")
	# Damage clifftop shack -> Mechanic Tomas must pathfind via Cliff Cargo Lift (RIDING_LIFT) and mend it!
	cshack["hp"] = 45
	var lift_path: Array = scene.visitors.nav_graph.find_path(scene.visitors._crew_nodes[1]["pos"], cliff_shack_pos)
	var uses_lift := false
	for wp in lift_path:
		if str(wp.get("edge_kind", "")) == "lift":
			uses_lift = true
	_check(not lift_path.is_empty() and uses_lift, "A* routed Mechanic Tomas via vertical Cliff Cargo Lift edge (hops=%d)" % lift_path.size())

	for _i in 260:  # 26.0 s
		scene.clock += 0.1
		scene.visitors.step(0.1, scene.clock, scene.save, scene.bay_builder, scene.bay, scene.raids, scene.logistics)
	var tomas_st: Dictionary = scene.visitors.crew_status_summary(1)
	var tomas_pos: Vector3 = scene.visitors._crew_nodes[1]["pos"]
	_check(int(tomas_st.get("lift_rides", 0)) >= 1, "Mechanic Tomas rode Cliff Cargo Lift vertically (rides=%d)" % int(tomas_st.get("lift_rides", 0)))
	_check(tomas_pos.y >= FirstLightBay.LOOKOUT_Y - 1.0 and int(cshack["hp"]) > 45 and int(tomas_st.get("repairs", 0)) >= 1,
		"Mechanic Tomas ascended to Cliff Lookout (y=%.1f) & mended Watch Shack (45 -> %d HP, repairs=%d)" % [
			tomas_pos.y, int(cshack["hp"]), int(tomas_st.get("repairs", 0))])
	_check(scene.save.scrip == pre_scrip and scene.save.scrip <= scene.save.trade_income,
		"Zero unearned scrip across all Crew AI deliveries & repairs")

	scene.clock = 216.0
	scene.npr.convert_subtree(scene.bay_builder)
	scene._update_conditions(true)
	_frame_cam(scene, cliff_shack_pos + Vector3(-10.0, 5.0, -10.5), cliff_shack_pos + Vector3(0.0, 1.4, -1.0))
	await _snap("d3-03-mechanic-cliff-lift-repair.png")

	scene.queue_free()
	await process_frame
	if _failures.is_empty():
		print("PASS: deep_crew_navgraph_test (stairs=ok, island_warn->bridge_fix=ok, gunner_sprint=ok, salvager_carry_del=%d, mechanic_lift_repairs=%d, hp=45->%d)" % [
			int(maren_st1.get("deliveries", 0)), int(tomas_st.get("repairs", 0)), int(cshack["hp"])])
		quit(0)
	else:
		printerr("FAILED deep_crew_navgraph_test (%d failures)" % _failures.size())
		quit(1)
