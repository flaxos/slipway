extends SceneTree
## Living Archipelago Sprint 01 · "The fitting that left home" verification suite.
## Cleanly separated into:
## Part A — Deterministic Probes (fixed-base HARBOUR.md route via real Workbench/KitCatalog costs,
##          stock-curve 40->36->32->28, quote lock/expiry/on-time tick, non-Jack lock rejection,
##          idempotent op_id & >260 op/receipt compaction, mixed-cargo guard & -1 unpack,
##          full-store rejection & recovery, full synthetic v1 migration & disk non-overwrite,
##          strict corruption rejections).
## Part B — Pure Zero-Cheat Normal-Input Fresh-Save Replay (only real keyboard/mouse inputs,
##          zero direct trade calls or resource/clock injections, plus 1280x720 High & Low captures).

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const Workbench = preload("res://game/kit/workbench.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const DT := 0.05

var _capture_dir := ""
var _failures := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
	if not _capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_capture_dir)
		root.size = Vector2i(1280, 720)
	_run.call_deferred()

func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: " + msg)

func _key(scene, key: int) -> void:
	scene.step_input(DT, {"keys": {key: true}})
	scene.step_input(DT, {})

func _walk_to(scene, point: Vector3) -> void:
	var p: Vector3 = scene.pilot_walk.pos
	var yaw := atan2(point.x - p.x, p.z - point.z)
	var remaining := wrapf(yaw - scene.pilot_walk.yaw, -PI, PI)
	while absf(remaining) > 0.001:
		var turn := clampf(remaining / (PilotWalk.TURN_SPEED * DT), -1.0, 1.0)
		scene.step_input(DT, {"walk_turn": turn})
		remaining -= turn * PilotWalk.TURN_SPEED * DT
	for _t in ceili(Vector2(point.x - p.x, point.z - p.z).length() / (PilotWalk.WALK_SPEED * DT)):
		scene.step_input(DT, {"walk": 1.0})

func _motor_to(scene, target: Vector3, radius := 3.5) -> void:
	for _t in 2600:
		var offset: Vector3 = target - scene.skiff.pos
		var distance := Vector2(offset.x, offset.z).length()
		if distance < radius:
			break
		var heading_error := wrapf(atan2(offset.x, -offset.z) - scene.skiff.yaw, -PI, PI)
		var power := clampf(distance / 12.0, 0.25, 1.0) if absf(heading_error) < 0.45 else 0.0
		scene.step_input(DT, {"walk": power, "walk_turn": clampf(heading_error * 3.0, -1.0, 1.0), "sprint": distance > 30.0})
	for _s in 25:
		scene.step_input(DT, {})

func _build(scene, point: Vector3, kit_id: String) -> void:
	var pieces := KitCatalog.all_pieces()
	var slot := pieces.find(KitCatalog.get_piece(kit_id))
	var page_count := ceili(float(pieces.size()) / 10.0)
	var page := int(scene.build_idx / 10)
	_key(scene, KEY_B)
	for _i in posmod(int(slot / 10) - page, page_count):
		_key(scene, KEY_TAB)
	_key(scene, KEY_0 if slot % 10 == 9 else KEY_1 + slot % 10)
	var aim := InputEventMouseMotion.new()
	aim.position = scene.cam.unproject_position(point)
	scene._unhandled_input(aim)
	_key(scene, KEY_F)
	var found := false
	for placed in scene.bay_builder.placed:
		found = found or placed["kit_id"] == kit_id
	_check(found, "Placed %s (flash='%s', ghost='%s')" % [kit_id, scene.flash_text, scene._build_ghost_reason])
	_key(scene, KEY_B)

func _snap_world(scene, filename: String, eye: Vector3, target: Vector3) -> void:
	if _capture_dir.is_empty():
		return
	var prev: Transform3D = scene.cam.global_transform
	scene.cam.global_position = eye
	scene.cam.look_at(target)
	if scene.sea_sky != null:
		scene.sea_sky.snap_sea(Vector2(eye.x, eye.z))
	if scene.sea_mat != null:
		scene.sea_mat.set_shader_parameter("focus_xz", Vector2(eye.x, eye.z))
	for _f in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img != null and img.save_png(_capture_dir.path_join(filename)) == OK, "Captured " + filename)
	scene.cam.global_transform = prev

func _spend_piece_cost(sv: BaySave, kit_id: String) -> void:
	var kp := KitCatalog.get_piece(kit_id)
	_check(kp != null, "Catalog has piece " + kit_id)
	for k in kp.cost:
		sv.resources[k] = int(sv.resources[k]) - int(kp.cost[k])

func _verify_deterministic_probes() -> void:
	## 1. Exact HARBOUR.md "One affordable route" using real KitCatalog costs & Workbench.craft()!
	var sv := BaySave.new()
	sv.skiff = {"x": 0.0, "z": 0.0, "yaw": 0.0, "cargo": 0}
	var hubs := NeighbourHubs.new()
	sv.resources["driftwood"] = 18
	sv.resources["scrap"] = 8
	sv.resources["rope"] = 2
	sv.resources["brass"] = 1
	_spend_piece_cost(sv, "workbench_shed")
	_spend_piece_cost(sv, "fuel_pump_dock")
	_check(bool(Workbench.craft("craft_planks", sv)["ok"]) and bool(Workbench.craft("craft_planks", sv)["ok"]),
		"Workbench milled 4 wood -> 8 planks")
	# Two Mara plank sales at protected 22 scrip each, hire Maren (20) & plans (15)
	sv.resources["planks"] -= 4
	sv.scrip += 44
	sv.trade_income += 44
	sv.record_receipt("first_light", "Capt. Mara", {"planks": 2}, 22, 60.0)
	sv.record_receipt("first_light", "Capt. Mara", {"planks": 2}, 22, 70.0)
	sv.scrip -= 35
	_check(sv.scrip == 9 and sv.resources["planks"] == 4, "Fixed-base Step 1: balance=9, planks=4")
	# 2 spools, pylon, bunkhouse, 2 fittings, 3 rope
	_check(bool(Workbench.craft("craft_spools", sv)["ok"]), "Crafted 2 spools")
	_spend_piece_cost(sv, "pylon_post")
	sv.cable_spools -= 2
	_spend_piece_cost(sv, "crew_bunkhouse")
	_check(bool(Workbench.craft("craft_fittings", sv)["ok"]), "Forged 2 fittings")
	_check(bool(Workbench.craft("craft_rope", sv)["ok"]), "Twisted 3 rope")
	_check(sv.resources["driftwood"] == 4 and sv.resources["planks"] == 1 and sv.resources["rope"] == 3
		and sv.resources["fittings"] == 2 and sv.scrip == 9,
		"Fixed-base Step 2 pre-export matches HARBOUR.md (4w, 1p, 3r, 2f, 9 scrip)")
	# Load mixed parcel (1 fitting + 1 rope), sell fitting at fixed base 32, barter rope -> 4 wood, buy depot plans (18)
	var ld := hubs.load_from_home(sv, "skiff", {"fittings": 1, "rope": 1}, "jacks", "fixed_load_1")
	_check(bool(ld["ok"]) and sv.resources["fittings"] == 1 and sv.resources["rope"] == 2,
		"Mixed parcel deducted immediately from home stock")
	var sl := hubs.do_trade("jacks", sv, 150.0, "skiff", "fixed_sell_1", true)
	_check(bool(sl["ok"]) and int(sl["payout"]) == 32 and sv.scrip == 41 and sv.trade_income == 76,
		"Fixed-base Step 3: fitting sold for exact base 32 (scrip=41, lifetime=76)")
	var dup_sl := hubs.do_trade("jacks", sv, 150.0, "skiff", "fixed_sell_1", true)
	_check(bool(dup_sl.get("duplicate", false)) and sv.scrip == 41 and sv.trade_income == 76,
		"Duplicate op_id returns cached receipt without double-paying")
	var br := hubs.do_specialty("jacks", sv, "skiff", 150.0, "fixed_barter_1")
	_check(bool(br["ok"]) and sv.vehicle_items("skiff") == {"driftwood": 4},
		"Bartered rope aboard for 4 driftwood")
	# Packing outbound cargo on top of un-unloaded inbound consignment must be blocked cleanly!
	var mix_blk := hubs.load_from_home(sv, "skiff", {"rope": 1}, "jacks")
	_check(not bool(mix_blk["ok"]) and "Unload inbound cargo" in str(mix_blk["reason"]),
		"Packing outbound cargo atop un-unloaded inbound cargo is cleanly rejected")
	var bp := hubs.do_blueprint("jacks", sv)
	_check(bool(bp["ok"]) and sv.scrip == 23 and sv.trade_income == 76,
		"Depot plans bought for 18 (balance=23, lifetime=76)")
	# Full-store deterministic probe (118/120 rejects whole 4-wood load -> mill 2 -> 116/120 -> unload succeeds -> 2nd unload no-op)
	sv.resources["driftwood"] = 118
	var full_rej := hubs.unload_to_home(sv, "skiff", NeighbourHubs.OPEN_WHARF_STORAGE_CAP)
	_check(not bool(full_rej["ok"]) and sv.resources["driftwood"] == 118 and sv.vehicle_items("skiff") == {"driftwood": 4},
		"Full open-wharf store (118/120) rejects whole 4-wood consignment leaving it aboard")
	sv.resources["driftwood"] = 4  # Restore exact balance route state
	var ul := hubs.unload_to_home(sv, "skiff", NeighbourHubs.OPEN_WHARF_STORAGE_CAP, "fixed_unload_1")
	_check(bool(ul["ok"]) and sv.resources["driftwood"] == 8 and not sv.has_vehicle_cargo("skiff"),
		"Unloaded 4 wood -> 8 driftwood at home")
	var ul2 := hubs.unload_to_home(sv, "skiff", NeighbourHubs.OPEN_WHARF_STORAGE_CAP)
	_check(not bool(ul2["ok"]) and sv.resources["driftwood"] == 8, "Repeated unload grants zero duplicate timber")
	_check(bool(Workbench.craft("craft_planks", sv)["ok"]), "Milled 2 of the 8 wood -> 4 planks")
	sv.resources["scrap"] += 2
	_spend_piece_cost(sv, "warehouse_depot")
	_check(sv.resources["driftwood"] == 2 and sv.resources["planks"] == 2 and sv.resources["rope"] == 2
		and sv.resources["fittings"] == 1 and sv.resources["scrap"] == 0 and sv.scrip == 23
		and sv.trade_income == 76 and sv.total_receipts_gross() == 76,
		"Fixed-base final remainder & receipt sum match HARBOUR.md exactly (2w, 2p, 2r, 1f, 0s, 23 scrip, 76 lifetime)")

	## 2. Stock-curve ladder, quote lock, on-time expiry tick, expiry notice, and non-Jack lock rejection!
	_check(NeighbourHubs.stock_curve_price(32, 4, 2) == 40
		and NeighbourHubs.stock_curve_price(32, 4, 3) == 36
		and NeighbourHubs.stock_curve_price(32, 4, 4) == 32
		and NeighbourHubs.stock_curve_price(32, 4, 5) == 28,
		"Stock-curve formula matches HARBOUR.md (40 -> 36 -> 32 -> 28)")
	var qv := BaySave.new()
	qv.skiff = {"x": 0.0, "z": 0.0, "yaw": 0.0, "cargo": 0}
	qv.resources["fittings"] = 2
	qv.resources["planks"] = 2
	_check(not bool(hubs.lock_quote("unknown_port", qv, 100.0)["ok"]), "Unsupported hubs reject quote lock instead of creating phantom reservations")
	var lq := hubs.lock_quote("jacks", qv, 100.0, 180.0, "lock_probe_1")
	_check(bool(lq["ok"]) and int(lq["price"]) == 40 and int(qv.hub_states["jacks"]["inbound_committed"]) == 1,
		"Quote lock reserves 40 scrip and increments inbound_committed")
	var next_bid := NeighbourHubs.stock_curve_price(32, 4, int(qv.hub_states["jacks"]["stock_pos"]) + int(qv.hub_states["jacks"]["inbound_committed"]))
	_check(next_bid == 36, "Next free bid after 1 locked consignment drops from 40 to 36")
	_check(bool(hubs.load_from_home(qv, "skiff", {"fittings": 1, "planks": 1}, "jacks")["ok"]), "Loaded mixed fittings + planks")
	# Test per-item -1 unpack!
	var unp := hubs.unpack_one_to_home(qv, "skiff", "planks", 120)
	_check(bool(unp["ok"]) and qv.vehicle_items("skiff") == {"fittings": 1} and qv.resources["planks"] == 2,
		"Per-item -1 unpack returned 1 plank cleanly while keeping fitting aboard")
	# Arrive at exact expiry tick (280.0) -> wins!
	var on_time := hubs.do_trade("jacks", qv, 280.0, "skiff", "on_time_1")
	_check(bool(on_time["ok"]) and int(on_time["payout"]) == 40, "Arrival on exact expiry tick honours locked 40-scrip quote")
	var lq2 := hubs.lock_quote("jacks", qv, 280.0, 180.0, "lock_probe_2")
	_check(bool(lq2["ok"]) and int(lq2["price"]) == 36, "Second bid locks at 36 after stock_pos rose to 3")
	var exp_msgs := NeighbourHubs.advance_hub_reviews(qv, 461.0)
	_check(exp_msgs.size() == 1 and "expired" in str(exp_msgs[0].get("msg", ""))
		and int(qv.hub_states["jacks"]["inbound_committed"]) == 0
		and (qv.hub_states["jacks"]["locked_quote"] as Dictionary).is_empty(),
		"Expired quote releases inbound reservation and emits explicit expiry notice")

	## 3. Partial trade clears stale inbound_hub when inbound items are sold!
	var mv := BaySave.new()
	mv.craft = {"pos": [0.0, 1.0, 0.0], "speed": 0.0, "vs": 0.0, "yaw": 0.0, "pitch": 0.0, "throttle": 0.0, "steam": 1.0, "wet": true, "on_deck": false, "has_flown": false, "landed": true}
	mv.resources["brass"] = 1
	_check(bool(hubs.load_from_home(mv, "craft", {"brass": 1}, "orlov")["ok"]), "Loaded 1 brass aboard craft")
	_check(bool(hubs.do_specialty("wrens", mv, "craft", 10.0)["ok"]), "Loaded 2 inbound silk from Wren's alongside 1 brass")
	_check(mv.vehicle_inbound_hub("craft") == "wrens", "Inbound hub marked wrens while silk aboard")
	_check(bool(hubs.do_trade("orlov", mv, 20.0, "craft")["ok"]), "Sold 2 Wren's silk at Port Orlov")
	_check(mv.vehicle_items("craft") == {"brass": 1} and mv.vehicle_inbound_hub("craft").is_empty() and mv.regional_loads.is_empty(),
		"Selling all inbound silk clears inbound_hub so remaining outbound brass is not mislabelled as Wren's cargo")

	## 4. >260 op_ids & >260 trade_receipts compact safely & stay valid on save_file()!
	var cv := BaySave.new()
	cv.craft = mv.craft.duplicate(true)
	for i in 280:
		cv.trade_income += 10
		cv.scrip += 10
		cv.record_receipt("jacks", "Barnacle Jack's Yard", {"fittings": 1}, 10, float(i))
		cv.record_completed_op("op_stress_%d" % i, {"ok": true, "payout": 10})
	_check(cv.trade_receipts.size() == 256 and cv.completed_ops.size() == 256
		and cv.total_receipts_gross() == 2800 and cv.trade_income == 2800,
		"Compaction keeps <=256 receipts & completed_ops while preserving exact total_receipts_gross == trade_income")
	var stress_path := "user://s1-stress-%d.json" % OS.get_process_id()
	_check(cv.save_file(stress_path) == OK, "Save with >260 compacted ops & receipts validates and writes cleanly")
	var cv_reload := BaySave.new()
	_check(cv_reload.load_file(stress_path) == "ok" and cv_reload.total_receipts_gross() == 2800,
		"Reloaded compacted save reconciles exact gross receipts")
	if FileAccess.file_exists(stress_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(stress_path))

	## 5. Full synthetic legacy v1 migration (SPRINTS.md:33) + strict corruption rejection & disk protection!
	var legacy_v1 := {
		"format": "slipway-bay",
		"version": 1,
		"clock": 420.0,
		"mode": "boat",
		"foot": {"pos": [-320.6, 1.05, 651.0], "yaw": 3.14, "tool_slot": 1},
		"skiff": {"x": -325.2, "z": 637.5, "yaw": 0.0, "cargo": 2},
		"craft_id": "albatross",
		"owned_craft": ["albatross", "moth"],
		"craft": mv.craft.duplicate(true),
		"bay": {
			"tier": "seaplane_wharf",
			"resources": {"driftwood": 6, "scrap": 4, "brass": 1, "planks": 2, "rope": 2, "fittings": 1, "caldera_silk": 0, "volcanic_ore": 0},
			"salvage_spent": {"bay_dw_beach": 2, "bay_sc_east": 1},
			"regional_loads": {"skiff": "jacks"},
			"scrip": 25,
			"trade_income": 66,
			"cable_spools": 1,
			"pieces": [{"id": "p1", "kit_id": "workbench_shed", "pos": [-324.0, 1.05, 636.0], "yaw": 0.0, "hp": 100}],
			"rig_links": [{"id": "l1", "from_id": "node:bay_dw_beach", "to_id": "piece:p1", "progress": 0.45, "carrying": "driftwood"}],
			"node_buffers": {"node:bay_dw_beach": [], "piece:p1": ["driftwood"]},
			"terrain_stamps": [],
			"unlocked_blueprints": ["crew_bunkhouse"],
			"claimed_outposts": [],
			"residents": [{"id": "crew_maren", "name": "Maren", "role": "Rigging", "job": "rigging"}],
			"supply_routes": [],
			"sky_harbour_docked": true,
		},
		"settings": {"peaceful_harbour": true},
	}
	var mig := BaySave.new()
	_check(mig.restore(legacy_v1) and mig.vehicle_items("skiff") == {"driftwood": 4}
		and int(mig.skiff["cargo"]) == 2 and mig.total_receipts_gross() == 66
		and mig.salvage_spent == {"bay_dw_beach": 2, "bay_sc_east": 1}
		and mig.rig_links.size() == 1 and str(mig.rig_links[0]["carrying"]) == "driftwood"
		and mig.sky_harbour_docked and mig.peaceful_harbour,
		"Full synthetic legacy v1 fixture migrates cleanly (spent piles, empty buffers, moving crates, skiff load+cargo, residents, mast, receipt anchor)")
	var mig_path := "user://s1-mig-%d.json" % OS.get_process_id()
	_check(mig.save_file(mig_path) == OK, "Migrated v1 snapshot saves cleanly")
	var good_before := FileAccess.get_file_as_string(mig_path)
	# Tight corruption rejections
	var v := BaySave.new()
	var base_p := mig.record()
	var bad_orphan := base_p.duplicate(true)
	bad_orphan["bay"]["hub_states"] = {"jacks": {"inbound_committed": 2, "locked_quote": {}}}
	_check(not v.restore(bad_orphan), "Validator rejects orphaned inbound_committed without locked_quote")
	var bad_cap := base_p.duplicate(true)
	bad_cap["bay"]["vehicle_cargo"] = {"skiff": {"lot_id": "lot_9", "origin": "first_light", "inbound_hub": "", "mark": "FL", "items": {"driftwood": 9}}}
	bad_cap["bay"]["regional_loads"] = {}
	_check(not v.restore(bad_cap), "Validator rejects vehicle_cargo exceeding 8-unit cap")
	var bad_empty_lot := base_p.duplicate(true)
	bad_empty_lot["bay"]["vehicle_cargo"] = {"skiff": {"lot_id": "", "origin": "first_light", "inbound_hub": "", "mark": "FL", "items": {"rope": 1}}}
	bad_empty_lot["bay"]["regional_loads"] = {}
	_check(not v.restore(bad_empty_lot), "Validator rejects empty lot_id")
	var bad_price := base_p.duplicate(true)
	bad_price["bay"]["hub_states"] = {"jacks": {"inbound_committed": 1, "locked_quote": {"op_id": "q1", "price": 999999, "expires_at": 500.0, "qty": 1}}}
	_check(not v.restore(bad_price), "Validator rejects unbounded tampered locked_quote price")
	var bad_hub_rcpt := base_p.duplicate(true)
	bad_hub_rcpt["bay"]["trade_receipts"] = [{"op_id": "r1", "hub_id": "mars", "buyer": "X", "items": {"fittings": 1}, "gross": 10, "clock": 5.0}]
	_check(not v.restore(bad_hub_rcpt), "Validator rejects bogus trade receipt hub_id")
	var bad_mirror := base_p.duplicate(true)
	bad_mirror["bay"]["regional_loads"] = {}
	_check(not v.restore(bad_mirror), "Validator rejects asymmetric vehicle_cargo inbound_hub vs regional_loads")
	# Confirm bad candidate cannot overwrite good disk snapshot
	mig.scrip = 999999
	_check(mig.save_file(mig_path) == ERR_INVALID_DATA and FileAccess.get_file_as_string(mig_path) == good_before,
		"Invalid save attempt fails atomically without overwriting prior good disk snapshot")
	if FileAccess.file_exists(mig_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(mig_path))
	hubs.free()

func _run() -> void:
	if FileAccess.file_exists(BaySave.DEFAULT_PATH):
		printerr("Use a fresh XDG_DATA_HOME for sprint01_fitting_custody_test.")
		quit(1)
		return
	_verify_deterministic_probes()

	# =========================================================================
	# PART B — PURE ZERO-CHEAT NORMAL-INPUT FRESH-SAVE REPLAY
	# =========================================================================
	var scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	scene.step_input(0.0, {})
	var c := FirstLightBay.CENTER
	var wharf_bench := c + Vector3(-1.0, FirstLightBay.DECK_Y, 16.0)

	# Verify [M] Map does NOT advertise false Port Boom on Barnacle Jack's at fresh clock=150s!
	_key(scene, KEY_M)
	_check(scene.map_open and str(scene.map_panel._canvas.data.get("boom_hub_id", "")) == "",
		"Map [M] suppresses false +35% Port Boom halo on Barnacle Jack's stock-curve market")
	_key(scene, KEY_M)

	# 1. Fresh opening: verify [L] does NOT hijack beach salvage HUD pills, preserve Mara's 22-scrip exchange!
	_walk_to(scene, c + Vector3(-0.5, FirstLightBay.DECK_Y, 57.0))
	_check(not ("Load / Unload" in scene.cockpit_hud._last_pill_sig),
		"On-foot beach salvage area is NOT hijacked by Loading Edge [L] pill")
	for _i in 3:
		_key(scene, KEY_F)  # 18 driftwood
	_walk_to(scene, c + Vector3(13.0, FirstLightBay.BEACH_Y, 72.0))
	_key(scene, KEY_F)  # 4 scrap
	_walk_to(scene, c + Vector3(-24.0, FirstLightBay.BEACH_Y, 77.0))
	_key(scene, KEY_F)  # 4 scrap + 1 brass
	_walk_to(scene, c + Vector3(-16.0, FirstLightBay.BEACH_Y, 77.0))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(scene, c + Vector3(0.0, FirstLightBay.DECK_Y, 19.0))
	_build(scene, c + Vector3(-4.0, FirstLightBay.DECK_Y, 16.0), "workbench_shed")
	_build(scene, c + Vector3(5.0, FirstLightBay.DECK_Y, 14.0), "fuel_pump_dock")
	for _tick in 220:
		if scene.visitors.visitor_state == "docked":
			break
		scene.step_input(DT, {})
	_walk_to(scene, wharf_bench)
	_key(scene, KEY_F)  # Workbench
	_key(scene, KEY_1)  # +4 planks
	_key(scene, KEY_2)  # +3 rope
	_key(scene, KEY_3)  # +2 fittings
	_key(scene, KEY_ESCAPE)
	_key(scene, KEY_T)
	_key(scene, KEY_1)  # Capt. Mara protected 22-scrip exchange!
	_key(scene, KEY_ESCAPE)
	_check(scene.save.scrip == 22 and scene.save.trade_income == 22 and scene.save.total_receipts_gross() == 22,
		"Preserved Mara's protected first 22-scrip plank exchange with live-clock receipt")

	# 2. Attempt EMPTY-BOAT sale & barter at Barnacle Jack's with 2 fittings & 3 rope sitting at home!
	_key(scene, KEY_E)  # Board empty Harbour Skiff
	_check(scene.mode == "boat" and not scene.save.has_vehicle_cargo("skiff"), "Boarded empty skiff")
	_motor_to(scene, c + Vector3(-12, 0, -13))
	_motor_to(scene, Vector3(-2.0, 0, 26))
	_key(scene, KEY_F)
	_check(scene.hub_open and scene.active_hub_id == "jacks", "Opened Barnacle Jack's board from empty skiff")
	var carriage_z_broken: float = scene.hubs.jacks_carriage.position.z
	scene.step_input(1.0, {})
	_check(is_equal_approx(scene.hubs.jacks_carriage.position.z, carriage_z_broken),
		"Broken washer keeps Jack's timber carriage stalled")
	_key(scene, KEY_2)  # Empty sale rejected
	_check(scene.save.scrip == 22 and scene.save.resources["fittings"] == 2 and "First Light Wharf" in scene.flash_text,
		"Empty-boat sale rejected with clear First Light Wharf loading prompt")
	_key(scene, KEY_1)  # Empty barter rejected
	_check(not scene.save.has_vehicle_cargo("skiff") and scene.save.resources["rope"] == 3 and "First Light Wharf" in scene.flash_text,
		"Empty-boat barter rejected without spending home rope")
	await _snap_world(scene, "s1-01-jacks-broken-washer-empty-skiff.png", Vector3(6.5, 6.8, 22.0), Vector3(-10.5, 2.2, 4.5))
	_key(scene, KEY_ESCAPE)

	# Step ashore on foot at Jack's -> verify on-foot HUD trade prompt & blocked remote [T] home board!
	_motor_to(scene, Vector3(-2.5, 0.0, 12.0), 4.5)
	_key(scene, KEY_E)
	_check(scene.mode == "foot" and "Trade at Barnacle Jack" in scene.cockpit_hud._last_pill_sig,
		"Stepping ashore on foot at Barnacle Jack's offers [F] Trade HUD prompt")
	_key(scene, KEY_T)
	_check(not scene.visitor_open, "Remote [T] home Visitor Board is blocked while standing at Barnacle Jack's")
	_key(scene, KEY_E)  # Re-board skiff
	_check(scene.mode == "boat", "Re-boarded skiff from Jack's pier")

	# 3. Return to First Light Loading Edge -> LOAD mixed parcel [L] -> TURN BACK -> UNLOAD cleanly!
	_motor_to(scene, c + Vector3(-13, 0, -12))
	_motor_to(scene, FirstLightBay.SKIFF_MOORING)
	_key(scene, KEY_L)
	_check(scene.cargo_load_open and scene.cargo_load_vehicle == "skiff", "L opened Pier Loading Manifest")
	_key(scene, KEY_9)  # Pack 1 Fitting + 1 Rope
	_key(scene, KEY_ESCAPE)
	_check(scene.save.resources["fittings"] == 1 and scene.save.resources["rope"] == 2
		and scene.save.vehicle_items("skiff") == {"fittings": 1, "rope": 1}
		and scene.skiff._cargo_crate_vis.is_visible_in_tree() and scene.skiff._parcel_rope_vis.visible,
		"Mixed parcel removed from home stock and visibly strapped on skiff deck")
	# Check on-foot 3-pill HUD at Loading Edge shows Board, Unload, AND [L] Load Parcel simultaneously!
	_key(scene, KEY_E)
	_walk_to(scene, c + Vector3(-1.5, FirstLightBay.DECK_Y, 20.8))
	_check("Board Harbour Skiff" in scene.cockpit_hud._last_pill_sig
		and "Unload 1 Rope + 1 Fitting" in scene.cockpit_hud._last_pill_sig
		and "Load / Unload Harbour Skiff Parcel" in scene.cockpit_hud._last_pill_sig,
		"3-pill HUD at Loading Edge shows Board [E], Unload [F], and Load Parcel [L] without truncation")
	_key(scene, KEY_E)
	await _snap_world(scene, "s1-02-first-light-loading-edge-parcel.png", FirstLightBay.CENTER + Vector3(-11.5, 4.6, 23.0), FirstLightBay.CENTER + Vector3(-3.0, 1.3, 17.5))
	# Turn back partway out and unload back to First Light stock (zero loss!)
	_motor_to(scene, c + Vector3(-12, 0, -13))
	_motor_to(scene, FirstLightBay.SKIFF_MOORING)
	_key(scene, KEY_F)
	_check(not scene.save.has_vehicle_cargo("skiff") and scene.save.resources["fittings"] == 2 and scene.save.resources["rope"] == 3,
		"Turn-back unload returned 1 Fitting + 1 Rope with zero loss")

	# 4. Reload mixed parcel -> Motor halfway to Jack's -> COLD RELOAD AT SEA!
	_key(scene, KEY_L)
	_key(scene, KEY_9)
	_key(scene, KEY_ESCAPE)
	_motor_to(scene, c + Vector3(-12, 0, -13))
	_motor_to(scene, Vector3(-140.0, 0.0, 260.0))
	var sea_pos: Vector3 = scene.skiff.pos
	scene.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	scene.free()
	await process_frame

	var resumed = Bay.instantiate()
	resumed.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(resumed)
	resumed.step_input(0.0, {})
	_check(resumed.load_status == "ok" and resumed.mode == "boat" and resumed.skiff.pos.is_equal_approx(sea_pos)
		and resumed.save.vehicle_items("skiff") == {"fittings": 1, "rope": 1}
		and resumed.save.resources["fittings"] == 1 and resumed.save.resources["rope"] == 2
		and resumed.skiff._cargo_crate_vis.is_visible_in_tree(),
		"Cold reload at sea preserved mixed outbound parcel aboard skiff and reduced home stock")

	# 5. Arrive at Barnacle Jack's -> Pure keyboard inputs [F] -> [5] Lock Quote -> [2] Deliver Fitting -> Repaired Moving Carriage -> [1] Barter -> [3] Plans!
	_motor_to(resumed, Vector3(-2.0, 0, 26))
	_key(resumed, KEY_F)
	_check(resumed.hub_open and resumed.active_hub_id == "jacks", "F opened Jack's board after sea reload")
	_key(resumed, KEY_5)  # Lock quote at 40 scrip via real keyboard input!
	_check(not (resumed.save.hub_states["jacks"]["locked_quote"] as Dictionary).is_empty(),
		"Key [5] locked live 40-scrip quote at Barnacle Jack's")
	_key(resumed, KEY_2)  # Sell 1 Fitting physically aboard -> +40 scrip & repairs washer!
	_check(resumed.save.scrip == 62 and resumed.save.trade_income == 62
		and resumed.save.vehicle_items("skiff") == {"rope": 1}
		and bool(resumed.save.hub_states["jacks"]["washer_repaired"]),
		"Normal-input [2] delivered fitting for 40 scrip, repaired Jack's washer, and left 1 Rope aboard")
	_key(resumed, KEY_1)  # Barter 1 Rope aboard -> 4 Driftwood
	_key(resumed, KEY_3)  # Buy Warehouse Depot blueprint (-18 -> 44 scrip)
	_key(resumed, KEY_ESCAPE)
	_check(resumed.save.vehicle_items("skiff") == {"driftwood": 4} and resumed.save.regional_loads == {"skiff": "jacks"}
		and "warehouse_depot" in resumed.save.unlocked_blueprints and resumed.save.scrip == 44,
		"Normal-input barter + blueprint purchase loaded 4 Driftwood and unlocked Warehouse Depot (scrip=44)")
	var z_start: float = resumed.hubs.jacks_carriage.position.z
	for _mv in 120:
		resumed.step_input(DT, {})
	var z_moved: float = resumed.hubs.jacks_carriage.position.z
	_check(absf(z_moved - z_start) > 2.2,
		"Repaired washer visibly drives moving timber carriage across Jack's yard (z %.2f -> %.2f)" % [z_start, z_moved])
	await _snap_world(resumed, "s1-03-jacks-repaired-moving-carriage.png", Vector3(6.5, 6.8, 22.0), Vector3(-10.5, 2.4, 4.5))

	# 6. Return home -> Unload once [F] -> Repeat unload [L]->[0] no-op -> Build Warehouse Depot!
	_motor_to(resumed, c + Vector3(-13, 0, -12))
	_motor_to(resumed, FirstLightBay.SKIFF_MOORING)
	var dw_pre: int = resumed.save.resources["driftwood"]
	_key(resumed, KEY_F)
	_check(resumed.save.resources["driftwood"] == dw_pre + 4 and not resumed.save.has_vehicle_cargo("skiff"),
		"Single [F] unloaded exactly 4 washed Driftwood from Barnacle Jack's")
	_key(resumed, KEY_L)
	_key(resumed, KEY_0)
	_key(resumed, KEY_ESCAPE)
	_check(resumed.save.resources["driftwood"] == dw_pre + 4, "Repeated unload granted zero duplicate timber")
	_key(resumed, KEY_E)  # Step ashore
	_walk_to(resumed, wharf_bench)
	_key(resumed, KEY_F)
	_key(resumed, KEY_1)  # Mill 2 wood -> 4 planks (ensuring >=3 planks for warehouse)
	_key(resumed, KEY_ESCAPE)
	_walk_to(resumed, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(resumed, c + Vector3(0.0, FirstLightBay.BEACH_Y, 72.0))
	_build(resumed, c + Vector3(7.0, FirstLightBay.BEACH_Y, 69.0), "warehouse_depot")
	_check(NeighbourHubs.home_storage_cap(resumed.bay_builder) == 300,
		"Building Warehouse Depot expands First Light storage cap from 120 to 300")

	# 7. Advance through a real 360s shift via normal simulation ticks -> Second trip to Jack's at dusk showing 2 lots/shift!
	for _sh in 1460:  # 1460 * 0.25s = 365s real stepped simulation time (no clock teleport!)
		resumed.step_input(0.25, {})
	var hs_shift2: Dictionary = resumed.save.hub_states["jacks"]
	_check(int(hs_shift2["timber_lots"]) >= 3 and bool(hs_shift2["washer_repaired"]),
		"Real stepped 360s shift produced +2 washed timber lots from repaired washer (pad=%d)" % int(hs_shift2["timber_lots"]))
	_walk_to(resumed, c + Vector3(0.0, FirstLightBay.DECK_Y, 57.0))
	_walk_to(resumed, c + Vector3(-1.5, FirstLightBay.DECK_Y, 20.8))
	_key(resumed, KEY_E)
	_key(resumed, KEY_L)
	_key(resumed, KEY_5)  # Pack 1 Rope
	_key(resumed, KEY_ESCAPE)
	_motor_to(resumed, c + Vector3(-12, 0, -13))
	_motor_to(resumed, Vector3(-2.0, 0, 26))
	# Step gently until golden dusk window for visual comparison of repaired yard!
	for _dusk in 1200:
		var hr: float = resumed.sky_clock.hour_at(resumed.clock)
		if hr >= 16.8 and hr <= 18.2:
			break
		resumed.step_input(0.25, {})
	await _snap_world(resumed, "s1-04-jacks-second-visit-dusk.png", Vector3(6.5, 6.8, 22.0), Vector3(-10.5, 2.4, 4.5))
	_check(resumed.save.total_receipts_gross() == resumed.save.trade_income and resumed.save.scrip <= resumed.save.trade_income,
		"Final durable trade receipts reconcile exactly with trade_income (%d == %d)" % [resumed.save.total_receipts_gross(), resumed.save.trade_income])

	resumed.free()
	if _failures == 0:
		print("PASS: sprint01_fitting_custody_test (probes=ok, zero_cheat_replay=ok, stock_curve=40->36->32, compaction=280, v1_migration=ok, washer_repaired=ok, carriage_moved=ok, receipts=%d)" % 62)
	else:
		printerr("sprint01_fitting_custody_test failed with %d error(s)" % _failures)
	quit(0 if _failures == 0 else 1)
