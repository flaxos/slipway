extends SceneTree
## Sprint D2 Verification Suite:
##  1) True Discrete Hop-by-Hop Conservation of Mass (1-hop vs 3-hop relay chain: ZERO crate duplication!).
##  2) Concurrent Multi-Resource Routing (Driftwood + Scrap), Buffer-Full Backpressure & Visible 3D Depot Stockpiles.
##  3) Physical On-Foot Crate Carry & Drop-Off into Rigging Hoppers & Depots (0 scrip).
##  4) Dynamic Visitor Docking beside custom East Fuel Dock, Rotating Captain Demand + Market Hall Bonus,
##     Finite Cargo Hold Auto-Departure & Rotation, and strict scrip <= trade_income invariant.
##  5) BaySave node_buffers round-trip persistence & corrupt-buffer rejection.

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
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

func _assert_conservation(logi: Node, tag: String) -> void:
	var lhs: int = int(logi.delivered_total) + int(logi.total_buffered_and_in_transit()) + int(logi.discarded_total)
	var rhs: int = int(logi.produced_total) + int(logi.deposited_manual_total)
	_check(lhs == rhs, "Conservation of mass [%s]: del(%d)+buf_transit(%d)+disc(%d)=%d == prod(%d)+manual(%d)=%d" % [
		tag, int(logi.delivered_total), int(logi.total_buffered_and_in_transit()), int(logi.discarded_total), lhs,
		int(logi.produced_total), int(logi.deposited_manual_total), rhs,
	])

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
	scene.clock = 216.0  # warm golden afternoon
	scene.save.resources["driftwood"] = 60
	scene.save.resources["scrap"] = 50
	scene.save.resources["planks"] = 40
	scene.save.resources["rope"] = 30
	scene.save.resources["brass"] = 25
	scene.save.resources["fittings"] = 25
	scene.save.resources["caldera_silk"] = 6
	scene.save.cable_spools = 20
	scene.save.unlocked_blueprints.append_array(["tavern_hall", "crew_bunkhouse", "warehouse_depot", "market_hall"])

	# Place Workbench + 2 Relay Pylons on Beach
	var wb: Dictionary = scene.bay_builder.place_piece("workbench_shed", c + Vector3(-4.0, FirstLightBay.BEACH_Y, 61.0), 0.0, false, scene.save)
	var p1: Dictionary = scene.bay_builder.place_piece("pylon_post", c + Vector3(-14.0, FirstLightBay.BEACH_Y, 63.0), 0.0, false, scene.save)
	var p2: Dictionary = scene.bay_builder.place_piece("pylon_post", c + Vector3(-20.0, FirstLightBay.BEACH_Y, 68.0), 0.0, false, scene.save)
	_check(not wb.is_empty() and not p1.is_empty() and not p2.is_empty(), "Placed Workbench & 2 relay pylons")
	var wb_eid := "piece:" + str(wb["id"])
	var p1_eid := "piece:" + str(p1["id"])
	var p2_eid := "piece:" + str(p2["id"])
	var src_dw := "node:bay_dw_west"
	var src_sc := "node:bay_sc_east"

	# ------------------------------------------------------------------
	# 1. CONSERVATION OF MASS: 1-HOP vs 3-HOP RELAY CHAIN (ZERO DUPLICATION)
	# ------------------------------------------------------------------
	scene.logistics.load_from_save(scene.save, scene.bay, scene.bay_builder, scene.outposts)
	var r1: Dictionary = scene.logistics.add_link(src_dw, wb_eid, scene.save, false)
	_check(bool(r1["ok"]), "1-hop link created (West Driftwood -> Workbench)")
	var clk := 0.0
	for _i in 240:  # 24.0 s at 0.1 s step
		clk += 0.1
		scene.logistics.step(0.1, clk, scene.save)
	_assert_conservation(scene.logistics, "1-hop-24s")
	var del_1hop: int = scene.logistics.delivered_total
	_check(del_1hop >= 4, "1-hop delivered >= 4 crates in 24s (got %d)" % del_1hop)

	# Reset cleanly & test 3-hop chain (Source -> Pylon2 -> Pylon1 -> Workbench) for the EXACT same 24.0 s!
	scene.save.rig_links.clear()
	scene.save.node_buffers.clear()
	scene.logistics.load_from_save(scene.save, scene.bay, scene.bay_builder, scene.outposts)
	_check(bool(scene.logistics.add_link(src_dw, p2_eid, scene.save, false)["ok"]), "3-hop link 1 (Source -> Pylon2)")
	_check(bool(scene.logistics.add_link(p2_eid, p1_eid, scene.save, false)["ok"]), "3-hop link 2 (Pylon2 -> Pylon1)")
	_check(bool(scene.logistics.add_link(p1_eid, wb_eid, scene.save, false)["ok"]), "3-hop link 3 (Pylon1 -> Workbench)")
	clk = 0.0
	for step_i in 240:  # 24.0 s
		clk += 0.1
		scene.logistics.step(0.1, clk, scene.save)
		if step_i % 60 == 59:
			_assert_conservation(scene.logistics, "3-hop-t=%.0fs" % clk)
	var del_3hop: int = scene.logistics.delivered_total
	_check(del_3hop >= 2 and del_3hop <= del_1hop,
		"NO DUPLICATION PROOF: 3-hop delivered (%d) <= 1-hop delivered (%d) across identical 24s window" % [del_3hop, del_1hop])
	_check(del_3hop <= scene.logistics.produced_total,
		"Delivered (%d) never exceeds source produced (%d)" % [del_3hop, scene.logistics.produced_total])

	# ------------------------------------------------------------------
	# 2. CONCURRENT MULTI-RESOURCE ROUTING + BUFFER-FULL BACKPRESSURE + 3D STOCKPILES
	# ------------------------------------------------------------------
	var cr: Dictionary = scene.bay_builder.place_piece("crane_davit", c + Vector3(7.0, FirstLightBay.BEACH_Y, 63.0), 0.0, false, scene.save)
	var wh: Dictionary = scene.bay_builder.place_piece("warehouse_depot", c + Vector3(2.0, FirstLightBay.BEACH_Y, 61.0), 0.0, false, scene.save)
	_check(not cr.is_empty() and not wh.is_empty(), "Placed Crane & Warehouse Depot")
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	var cr_eid := "piece:" + str(cr["id"])
	var wh_eid := "piece:" + str(wh["id"])
	_check(bool(scene.logistics.add_link(src_sc, cr_eid, scene.save, false)["ok"]), "Linked East Scrap -> Crane")
	_check(bool(scene.logistics.add_link(cr_eid, wh_eid, scene.save, false)["ok"]), "Linked Crane -> Warehouse Depot")

	# Saturate p1_eid buffer to NODE_BUFFER_CAP to verify real backpressure!
	var p1_buf: Array = scene.logistics.node_buffers[p1_eid]
	var added_bp := 0
	while p1_buf.size() < BayLogistics.NODE_BUFFER_CAP:
		p1_buf.append("driftwood")
		scene.logistics.deposited_manual_total += 1
		added_bp += 1
	var bp_seen := false
	var sc_before := int(scene.save.resources["scrap"])
	var dw_before := int(scene.save.resources["driftwood"])
	for _i in 120:  # 12.0 s
		clk += 0.1
		var st: Dictionary = scene.logistics.step(0.1, clk, scene.save)
		if int(st.get("buffer_full", 0)) > 0:
			bp_seen = true
		for eid_chk in scene.logistics.node_buffers:
			_check((scene.logistics.node_buffers[eid_chk] as Array).size() <= BayLogistics.NODE_BUFFER_CAP,
				"Buffer cap respected on %s" % str(eid_chk))
	_assert_conservation(scene.logistics, "mixed-backpressure")
	_check(bp_seen, "Observed live BUFFER FULL backpressure when downstream relay buffer saturated")
	_check(int(scene.save.resources["scrap"]) > sc_before and int(scene.save.resources["driftwood"]) > dw_before,
		"Mixed Driftwood (+%d) & Scrap (+%d) flowed concurrently into bay stockpiles" % [
			int(scene.save.resources["driftwood"]) - dw_before, int(scene.save.resources["scrap"]) - sc_before])

	# Verify visible 3D DepotStockpiles crate stack meshes grew visible!
	var vis_crates := 0
	for eid_s in scene.logistics._stockpile_nodes:
		for mi in scene.logistics._stockpile_nodes[eid_s]:
			if (mi as MeshInstance3D).visible:
				vis_crates += 1
	_check(vis_crates >= 8, "Visible 3D DepotStockpiles crate stacks rendered beside depots (visible=%d)" % vis_crates)

	scene.npr.convert_subtree(scene.bay_builder)
	scene.npr.convert_subtree(scene.logistics)
	scene._update_conditions(true)
	_frame_cam(scene, c + Vector3(-16.0, 11.5, 44.0), c + Vector3(-2.0, 3.0, 62.5))
	await _snap("d2-01-multihop-stockpile-depot.png")

	# ------------------------------------------------------------------
	# 3. PHYSICAL ON-FOOT CRATE CARRY & DROP-OFF INTO HOPPER & DEPOT (0 SCRIP)
	# ------------------------------------------------------------------
	_check(scene.bay.carry_crates.size() >= 2, "Bay has >= 2 physical carry crates")
	var cr0: Dictionary = scene.bay.carry_crates[0]
	var cr1: Dictionary = scene.bay.carry_crates[1]
	scene.pilot_walk.enter(cr0["world_pos"], 0.0, "pontoon", "Wharf", c, Vector2(12000, 12000), FirstLightBay.DECK_Y, scene.sim.pos)
	scene._pickup_crate(cr0)
	_check(scene.pilot_walk.is_carrying(), "Picked up physical crate #1")
	# Walk next to Workbench Depot -> drop deposits directly into bay stockpile!
	var wb_p: Vector3 = wb["pos"]
	scene.pilot_walk.pos = wb_p + Vector3(0.0, 0.0, -2.5)
	scene.pilot_walk.yaw = PI
	var res_sum_before := int(scene.save.resources["driftwood"]) + int(scene.save.resources["scrap"]) + int(scene.save.resources["brass"])
	scene._drop_held_crate()
	var res_sum_after := int(scene.save.resources["driftwood"]) + int(scene.save.resources["scrap"]) + int(scene.save.resources["brass"])
	_check(not scene.pilot_walk.is_carrying() and res_sum_after == res_sum_before + 2,
		"Dropping physical crate at Workbench deposited +2 material directly into stockpile (delta=%d)" % (res_sum_after - res_sum_before))

	# Pick up physical crate #2 -> drop beside Pylon #2 hopper -> enters hopper buffer!
	scene._pickup_crate(cr1)
	var p2_p: Vector3 = p2["pos"]
	scene.pilot_walk.pos = p2_p + Vector3(0.0, 0.0, -2.5)
	scene.pilot_walk.yaw = PI
	var p2_pre := (scene.logistics.node_buffers[p2_eid] as Array).size()
	var man_pre: int = scene.logistics.deposited_manual_total
	scene._drop_held_crate()
	_check(scene.logistics.deposited_manual_total > man_pre and (scene.logistics.node_buffers[p2_eid] as Array).size() > p2_pre,
		"Dropping physical crate at Pylon hopper loaded crate into rigging buffer (buf %d -> %d)" % [p2_pre, (scene.logistics.node_buffers[p2_eid] as Array).size()])
	_check(scene.save.scrip == 0, "Zero scrip awarded for logistics or manual crate deposits")
	_assert_conservation(scene.logistics, "after-manual-deposits")

	# ------------------------------------------------------------------
	# 4. DYNAMIC VISITOR DOCKING + ROTATING DEMAND + MARKET BONUS + FINITE HOLD
	# ------------------------------------------------------------------
	# Build a custom East-side Wharf + Fuel Pump Dock far east of the old hardcoded west berth!
	var e_d0: Dictionary = scene.bay_builder.place_piece("wharf_deck", c + Vector3(14.0, FirstLightBay.DECK_Y, 10.0), 0.0, false, scene.save)
	var e_fuel: Dictionary = scene.bay_builder.place_piece("fuel_pump_dock", c + Vector3(14.0, FirstLightBay.DECK_Y, 10.0), 0.0, false, scene.save)
	_check(not e_d0.is_empty() and not e_fuel.is_empty(), "Placed custom East Wharf Deck + Fuel Pump Dock")
	var dyn_berth: Vector3 = scene.visitors.active_dock_pos(scene.bay_builder)
	_check(dyn_berth.x > c.x + 18.0, "Dynamic visitor berth tracks custom East Fuel Dock (berth.x=%.1f vs center.x=%.1f)" % [dyn_berth.x, c.x])

	# Step visitors until Capt. Mara approaches & docks beside our East Fuel Dock
	for _i in 180:  # 18 s
		scene.clock += 0.1
		scene.visitors.step(0.1, scene.clock, scene.save, scene.bay_builder, scene.bay, scene.raids)
	_check(scene.visitors.visitor_state == "docked", "Visiting Moth seaplane docked dynamically (state=%s)" % scene.visitors.visitor_state)
	_check(scene.visitors.visitor_pos.distance_to(dyn_berth) < 1.2,
		"Visitor Moth moored right alongside custom East Fuel Dock (dist=%.2f m)" % scene.visitors.visitor_pos.distance_to(dyn_berth))

	scene.npr.convert_subtree(scene.bay_builder)
	scene._update_conditions(true)
	_frame_cam(scene, c + Vector3(36.0, 9.5, -14.0), c + Vector3(19.0, 1.5, 4.0))
	await _snap("d2-02-dynamic-visitor-fuel-dock.png")

	# Check Capt. Mara's base HIGH DEMAND contract (sell_wreck_brass = 24 + 6 = 30; sell_planks = 22)
	var tr_base: Array = scene.visitors.active_trades(null)
	var mara_wb_base := 0
	var mara_pl_base := 0
	for tr in tr_base:
		if str(tr["id"]) == "sell_wreck_brass":
			mara_wb_base = int(tr["scrip"])
		elif str(tr["id"]) == "sell_planks":
			mara_pl_base = int(tr["scrip"])
	_check(mara_wb_base == 30 and mara_pl_base == 22, "Capt. Mara HIGH DEMAND sell_wreck_brass=30, base sell_planks=22 (got %d, %d)" % [mara_wb_base, mara_pl_base])

	# Build Market Hall -> boosts prices +20% (plus existing Warehouse +10% = +30%!)
	var mkt: Dictionary = scene.bay_builder.place_piece("market_hall", c + Vector3(14.0, FirstLightBay.BEACH_Y, 61.0), 0.0, false, scene.save)
	_check(not mkt.is_empty(), "Placed Harbour Market Hall")
	var tr_mkt: Array = scene.visitors.active_trades(scene.bay_builder)
	var mara_wb_mkt := 0
	for tr in tr_mkt:
		if str(tr["id"]) == "sell_wreck_brass":
			mara_wb_mkt = int(tr["scrip"])
	_check(mara_wb_mkt > mara_wb_base, "Market Hall + Warehouse raised sell_wreck_brass payout (%d -> %d scrip)" % [mara_wb_base, mara_wb_mkt])

	# Open Visitor Trade Board & capture rotating HIGH DEMAND + Hold counter UI
	scene._set_visitor_open(true)
	await _snap("d2-03-rotating-demand-board.png")
	scene._set_visitor_open(false)

	# Fill Capt. Mara's finite hold (VISITOR_HOLD_TRADES = 4) -> auto-depart -> Nils arrives with Planks HIGH DEMAND!
	var scrip_earned := 0
	for ti in BayVisitors.VISITOR_HOLD_TRADES:
		var tres: Dictionary = scene.visitors.execute_trade("sell_wreck_brass", scene.save, scene.bay_builder)
		_check(bool(tres.get("ok", false)), "Executed trade %d/%d (%s)" % [ti + 1, BayVisitors.VISITOR_HOLD_TRADES, str(tres.get("msg", tres.get("reason", "")))])
		scrip_earned += int(tres.get("scrip", 0))
	_check(scene.visitors.visitor_state == "departing", "Capt. Mara automatically cast off once 4/4 hold filled (state=%s)" % scene.visitors.visitor_state)
	_check(scene.save.scrip == scrip_earned and scene.save.scrip == scene.save.trade_income,
		"Trade-only scrip invariant exact: scrip=%d == trade_income=%d" % [scene.save.scrip, scene.save.trade_income])

	# Step until Capt. Mara finishes departing & Nils arrives + docks
	for _i in 220:  # 22 s
		scene.clock += 0.1
		scene.visitors.step(0.1, scene.clock, scene.save, scene.bay_builder, scene.bay, scene.raids)
	_check(scene.visitors.visitor_idx == 1 and scene.visitors.visitor_state == "docked",
		"Next captain rotated & docked: %s (idx=%d, state=%s)" % [scene.visitors.current_captain_name(), scene.visitors.visitor_idx, scene.visitors.visitor_state])
	var tr_nils: Array = scene.visitors.active_trades(null)
	var nils_pl_high := false
	for tr in tr_nils:
		if str(tr["id"]) == "sell_planks":
			nils_pl_high = bool(tr.get("high_demand", false)) and int(tr["scrip"]) == 28
	_check(nils_pl_high, "Nils rotated HIGH DEMAND to sell_planks (28 scrip base)")

	# ------------------------------------------------------------------
	# 5. BAYSAVE node_buffers PERSISTENCE & CORRUPTION REJECTION
	# ------------------------------------------------------------------
	scene.logistics._sync_save_links()
	var rec: Dictionary = scene.save.record()
	var s2 := BaySave.new()
	_check(s2.restore(rec), "BaySave restored D2 record with node_buffers cleanly")
	_check(s2.node_buffers.size() == scene.save.node_buffers.size(), "node_buffers persisted count matches (%d)" % s2.node_buffers.size())

	# Inject corrupt resource name into node_buffers -> must reject cleanly without modifying s2!
	var bad_rec: Dictionary = rec.duplicate(true)
	bad_rec["bay"]["node_buffers"] = {"piece:1": ["unobtainium"]}
	var pre_scrip := s2.scrip
	_check(not s2.restore(bad_rec), "BaySave rejected corrupt node_buffers resource key cleanly")
	_check(s2.scrip == pre_scrip, "Rejected corrupt restore left existing save state untouched")

	scene.queue_free()
	await process_frame
	if _failures.is_empty():
		print("PASS: deep_logistics_economy_test (1hop=%d, 3hop=%d [no_dup], backpressure=ok, crates_vis=%d, manual_drop=ok, east_berth=%.1f, nils_rotated=ok, scrip=%d==trade_income)" % [
			del_1hop, del_3hop, vis_crates, dyn_berth.x, scrip_earned])
		quit(0)
	else:
		printerr("FAILED deep_logistics_economy_test (%d failures)" % _failures.size())
		quit(1)
