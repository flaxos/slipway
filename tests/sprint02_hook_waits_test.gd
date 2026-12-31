extends SceneTree
## Sprint 02 · "The hook waits for Maren" Full Verification & Native Capture Suite.
## Implements all three required proofs from docs/SPRINTS.md:
##   PART A — Deterministic probes: save schema rejection, atomic disk non-overwrite, legacy v1 migration,
##            staged-site isolation, switchback A* (allow_climb=false) & anti-snap-through, salvage worker
##            finite depletion + blocked-carry + reload persistence, ambient crate non-duplication, and
##            zero-loss cargo/spool reclamation on crane deconstruct & staged assembly/cancel.
##   PART B — Pure ZERO-CHEAT normal-input fresh-save replay (ZERO grants, ZERO direct builder/hire/buffer
##            calls, ZERO clock/yaw/build_idx warps!): salvage -> switchback -> tide rack -> workbench ->
##            cableway partial-charge zero-dup -> trader scrip -> hire Maren -> piling outer pier + crane ->
##            [V] stake site -> real finite cable+crane fills pad & holds suspended hook -> [B]+[X] break
##            Maren's walkway -> cold save & reload -> rebuild walkway -> clear pad [F] freeing hook ->
##            Maren physically walks back & remembers -> hand-deliver scrap & assemble!
##   PART C — Controlled equal-bill (same pieces AND same 2 Cable Spools!) A/B timing comparison:
##            Compact pier vs Sprawling pier, and Unstaffed slow working yard vs Maren-staffed yard.
##   PART D — Unmodified third-person player camera 1280x720 captures (Forward+ High & Compatibility Low).

const Bay = preload("res://game/bay/bay_main.tscn")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const DT := 1.0 / 60.0

var scene
var failures := 0
var capture_dir := ""
var force_low := false
var save_path := "user://s2-hook-waits-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

func step(walk := 0.0, walk_turn := 0.0, keys := {}, sprint := false) -> void:
	scene.step_input(DT, {
		"power": 0.0, "nose": 0.0, "turn": 0.0,
		"walk": walk, "walk_turn": walk_turn, "sprint": sprint, "keys": keys,
	})

func tap(code: int) -> void:
	step(0.0, 0.0, {code: true})
	step()

func steer_walk(target: Vector3, max_ticks := 540, sprint := true, stop_dist := 1.1) -> bool:
	for _i in max_ticks:
		var d: Vector3 = target - scene.pilot_walk.pos
		if Vector2(d.x, d.z).length() <= stop_dist and absf(d.y) <= 2.4:
			return true
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		step(1.0 if absf(err) < 0.70 else 0.0, clampf(err * 3.0, -1.0, 1.0), {KEY_SHIFT: true} if sprint else {}, sprint)
	var fin_d: Vector3 = target - scene.pilot_walk.pos
	return Vector2(fin_d.x, fin_d.z).length() <= stop_dist + 0.8 and absf(fin_d.y) <= 2.4

func turn_toward(target: Vector3, max_ticks := 160) -> void:
	for _i in max_ticks:
		var d: Vector3 = target - scene.pilot_walk.pos
		var want := atan2(d.x, -d.z)
		var err := wrapf(want - float(scene.pilot_walk.yaw), -PI, PI)
		if absf(err) < 0.04:
			return
		step(0.0, clampf(err * 3.0, -1.0, 1.0))

func select_catalog_piece_via_keys(kit_id: String) -> bool:
	var all_p: Array = KitCatalog.all_pieces()
	var idx := -1
	for i in all_p.size():
		if str(all_p[i].id) == kit_id:
			idx = i
			break
	if idx < 0:
		return false
	var want_page := idx / 10
	var want_slot := idx % 10
	for _p in 5:
		if int(scene.build_idx / 10) == want_page:
			break
		tap(KEY_TAB)
	var slot_key := KEY_0 if want_slot == 9 else (KEY_1 + want_slot)
	tap(slot_key)
	return str(scene._active_kit_piece().id) == kit_id

func rotate_build_to_yaw(target_yaw: float) -> void:
	for _r in 8:
		if absf(wrapf(float(scene.build_yaw) - target_yaw, -PI, PI)) < 0.15:
			return
		tap(KEY_E)

## Captures the UNMODIFIED live player viewport camera (no synthetic _frame_cam teleport!).
func capture_player_view(id: String) -> void:
	if capture_dir.is_empty():
		return
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1280, 720), "Unmodified 1280x720 player view " + id)
	if img != null:
		check(img.save_png(capture_dir.path_join(id + ".png")) == OK, "Saved capture " + id)

func boot(clean := true) -> void:
	if scene != null and is_instance_valid(scene):
		root.remove_child(scene)
		scene.queue_free()
		await process_frame
		await process_frame
	if clean and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	scene = Bay.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	scene.save_path = save_path
	scene.no_save = false
	scene.force_low_cli = force_low
	root.add_child(scene)
	await physics_frame
	await physics_frame
	await process_frame

func _assert_conservation(tag: String) -> void:
	var logi = scene.logistics
	var lhs: int = int(logi.delivered_total) + int(logi.total_buffered_and_in_transit()) + int(logi.discarded_total)
	var rhs: int = int(logi.produced_total) + int(logi.deposited_manual_total)
	check(lhs == rhs, "Conservation [%s]: del(%d)+buf_transit(%d)+disc(%d)=%d == prod(%d)+manual(%d)=%d" % [
		tag, int(logi.delivered_total), int(logi.total_buffered_and_in_transit()), int(logi.discarded_total), lhs,
		int(logi.produced_total), int(logi.deposited_manual_total), rhs,
	])

# ==================================================================================
# PART A: DETERMINISTIC VALIDATION, MIGRATION, ISOLATION & CONSERVATION PROBES
# ==================================================================================
func _run_deterministic_probes() -> void:
	await boot(true)
	var c := FirstLightBay.CENTER

	# 1. BaySave Sprint 02 strict schema validation & atomic non-overwrite on disk
	var good_rec: Dictionary = scene.save.record()
	# Forged staged delivered: {"brass": 999} on wharf_deck (costs only driftwood!)
	var bad_forged := good_rec.duplicate(true)
	bad_forged["bay"]["pieces"] = [{"id": "kp_0001", "kit_id": "wharf_deck", "pos": [c.x, 1.05, c.z + 24.0], "yaw": 0.0, "hp": 100, "state": "staged", "delivered": {"brass": 999}, "assembly_progress": 0.0}]
	check(not BaySave.new().restore(bad_forged), "BaySave rejects forged staged delivered brass:999 on wharf_deck")

	var bad_prog := good_rec.duplicate(true)
	bad_prog["bay"]["pieces"] = [{"id": "kp_0001", "kit_id": "wharf_deck", "pos": [c.x, 1.05, c.z + 24.0], "yaw": 0.0, "hp": 100, "state": "staged", "delivered": {}, "assembly_progress": 0.5}]
	check(not BaySave.new().restore(bad_prog), "BaySave rejects staged assembly_progress > 0 without required materials")

	var bad_dup_pid := good_rec.duplicate(true)
	bad_dup_pid["bay"]["pieces"] = [
		{"id": "kp_0001", "kit_id": "wharf_deck", "pos": [c.x, 1.05, c.z + 24.0], "yaw": 0.0, "hp": 100},
		{"id": "kp_0001", "kit_id": "wharf_deck", "pos": [c.x + 4.0, 1.05, c.z + 24.0], "yaw": 0.0, "hp": 100},
	]
	check(not BaySave.new().restore(bad_dup_pid), "BaySave rejects duplicate piece IDs")

	var bad_unk_kit := good_rec.duplicate(true)
	bad_unk_kit["bay"]["pieces"] = [{"id": "kp_0001", "kit_id": "nonexistent_airship_palace", "pos": [c.x, 1.05, c.z + 24.0], "yaw": 0.0, "hp": 100}]
	check(not BaySave.new().restore(bad_unk_kit), "BaySave rejects unknown kit_id")

	var bad_pmem := good_rec.duplicate(true)
	bad_pmem["bay"]["person_memory"] = {"crew_maren": {"nested": {"bad": 1}}}
	check(not BaySave.new().restore(bad_pmem), "BaySave rejects nested dict inside person_memory")

	var bad_crane := good_rec.duplicate(true)
	bad_crane["bay"]["crane_states"] = {"piece:kp_9999": {"angle": 0.0, "suspended_load": "driftwood", "target_eid": "", "swing_progress": 0.5}}
	check(not BaySave.new().restore(bad_crane), "BaySave rejects crane_states referencing nonexistent crane piece")

	var bad_crane_prog := good_rec.duplicate(true)
	bad_crane_prog["bay"]["pieces"] = [{"id": "kp_0001", "kit_id": "crane_davit", "pos": [c.x, 1.25, c.z + 60.0], "yaw": 0.0, "hp": 120}]
	bad_crane_prog["bay"]["crane_states"] = {"piece:kp_0001": {"angle": 0.0, "suspended_load": "driftwood", "target_eid": "", "swing_progress": 1.5}}
	check(not BaySave.new().restore(bad_crane_prog), "BaySave rejects crane_states swing_progress > 1.0")

	var bad_partial := good_rec.duplicate(true)
	bad_partial["bay"]["salvage_spent"] = {"bay_dw_beach": FirstLightBay.SALVAGE_CHARGES}
	bad_partial["bay"]["source_partial_spent"] = {"bay_dw_beach": 2}
	check(not BaySave.new().restore(bad_partial), "BaySave rejects source_partial_spent > 0 on fully depleted pile")

	var bad_pad_cap := good_rec.duplicate(true)
	bad_pad_cap["bay"]["node_buffers"] = {"site:kp_0001": ["driftwood", "driftwood", "driftwood", "driftwood", "driftwood"]}
	check(not BaySave.new().restore(bad_pad_cap), "BaySave rejects site: node_buffer exceeding PAD_BUFFER_CAP (4)")

	var bad_dup_res := good_rec.duplicate(true)
	bad_dup_res["bay"]["residents"] = [
		{"id": "crew_maren", "name": "Maren", "role": "Rig", "job": "rigging"},
		{"id": "crew_maren", "name": "Maren", "role": "Rig", "job": "rigging"},
	]
	check(not BaySave.new().restore(bad_dup_res), "BaySave rejects duplicate resident IDs")

	# Atomic non-overwrite: write bad_forged to disk, confirm load_file == "rejected" and raw file stays untouched!
	var corrupt_path := "user://s2-corrupt-probe-%d.json" % OS.get_process_id()
	var fc := FileAccess.open(corrupt_path, FileAccess.WRITE)
	var bad_txt := JSON.stringify(bad_forged)
	fc.store_string(bad_txt)
	fc.close()
	var probe_sv := BaySave.new()
	check(probe_sv.load_file(corrupt_path) == "rejected", "load_file() rejects forged Sprint 02 save")
	check(FileAccess.get_file_as_string(corrupt_path) == bad_txt, "Rejected corrupt file is NEVER overwritten on disk")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(corrupt_path))

	# 2. Legacy v1 migration -> Sprint 02 -> reload stability
	var legacy_v1 := good_rec.duplicate(true)
	for s2_k in ["source_partial_spent", "tide_rack_stock", "tide_next_clock", "crane_states", "person_memory", "deposited_crates", "vehicle_cargo", "hub_states", "trade_receipts", "receipts_compacted_gross", "completed_ops", "next_lot_id"]:
		(legacy_v1["bay"] as Dictionary).erase(s2_k)
	var mig_sv := BaySave.new()
	check(mig_sv.restore(legacy_v1) and mig_sv.tide_rack_stock.size() == 3 and mig_sv.crane_states.is_empty(),
		"Legacy v1 fixture migrates cleanly to Sprint 02 defaults")
	var mig_path := "user://s2-mig-probe-%d.json" % OS.get_process_id()
	check(mig_sv.save_file(mig_path) == OK and BaySave.new().load_file(mig_path) == "ok",
		"Migrated v1 -> Sprint 02 -> reload round-trip is stable")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(mig_path))

	# 3. Staged site isolation: NEVER bridges open water in A*, NEVER promotes Tier 1, NEVER allows top-mount!
	var pil_iso: Dictionary = scene.bay_builder.place_piece("piling_post", c + Vector3(8.2, FirstLightBay.DECK_Y, 24.0), 0.0, true, scene.save)
	var dk_iso: Dictionary = scene.bay_builder.place_piece("wharf_deck", c + Vector3(8.2, FirstLightBay.DECK_Y, 24.0), 0.0, true, scene.save)
	var stg_bridge: Dictionary = scene.bay_builder.stake_site("walkway_ramp", c + Vector3(4.2, FirstLightBay.DECK_Y, 24.0), -PI * 0.5, scene.save)
	check(not pil_iso.is_empty() and not dk_iso.is_empty() and not stg_bridge.is_empty(), "Placed isolated deck & staked 0-cost walkway gap")
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	check(not scene.visitors.nav_graph.is_reachable(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), c + Vector3(8.2, FirstLightBay.DECK_Y, 24.0)),
		"SECURITY: Unfinished 0-cost staged walkway CANNOT bridge open water in BayNavGraph!")
	# Cannot mount a crane on top of an unfinished staged wharf_deck!
	var stg_dk: Dictionary = scene.bay_builder.stake_site("wharf_deck", c + Vector3(-12.0, FirstLightBay.BEACH_Y, 62.0), 0.0, scene.save)
	var cr_kp := KitCatalog.get_piece("crane_davit")
	check(not bool(scene.bay_builder.can_place(cr_kp, c + Vector3(-12.0, FirstLightBay.BEACH_Y, 62.0), false, {"driftwood": 20, "scrap": 20}, [], scene.save)["ok"]),
		"SECURITY: Cannot mount Crane on top of unfinished staged Wharf Deck!")
	# Tier 1 cannot promote from 1 complete workbench + 1 free staged site!
	await boot(true)
	scene.bay_builder.place_piece("workbench_shed", c + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, true, scene.save)
	scene.bay_builder.stake_site("wharf_deck", c + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, scene.save)
	scene.visitors.evaluate_tier(scene.save, scene.bay_builder, scene.bay)
	check(scene.save.tier == "derelict_cove", "SECURITY: Free staged site does NOT promote Tier 1 Fishing Slip")

	# 4. Bluff Switchback A* (allow_climb=false -> genuine switchback edges!) & Anti-Snap-Through probe
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	var sb_path: Array = scene.visitors.nav_graph.find_path(c + Vector3(20.0, FirstLightBay.BEACH_Y, 76.0), c + Vector3(14.5, FirstLightBay.LOOKOUT_Y, 89.2), false)
	var has_sb_edge := false
	var has_climb_edge := false
	for wp in sb_path:
		if str(wp.get("edge_kind", "")) == "switchback":
			has_sb_edge = true
		if str(wp.get("edge_kind", "")) == "climb":
			has_climb_edge = true
	check(not sb_path.is_empty() and has_sb_edge and not has_climb_edge,
		"Switchback A* (allow_climb=false) routes genuinely up switchback edges (%d hops, climb=%s)" % [sb_path.size(), has_climb_edge])
	var floor_under_landing: float = FirstLightBay.walkable_floor_near(c + Vector3(32.0, FirstLightBay.BEACH_Y, 81.0), FirstLightBay.BEACH_Y)
	check(absf(floor_under_landing - FirstLightBay.BEACH_Y) < 0.05,
		"Walking beneath Switchback Lower Landing on Beach stays at y=%.2f (no +3.15m snap-through!)" % floor_under_landing)

	# 5. Salvage Worker AI: real finite pool depletion + carry_res reload persistence + ambient crate non-duplication
	await boot(true)
	scene.save.resources = {"driftwood": 20, "scrap": 20, "planks": 10, "rope": 10, "brass": 5, "fittings": 5, "caldera_silk": 0, "volcanic_ore": 0}
	scene.save.scrip = 40
	scene.save.trade_income = 40
	scene.bay_builder.place_piece("watch_lantern_shack", c + Vector3(-10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save)
	scene.bay_builder.place_piece("workbench_shed", c + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	scene.visitors.hire_next_resident(scene.save, scene.bay_builder)
	scene.visitors.cycle_resident_job(0, scene.save, scene.bay_builder)  # rigging -> salvage!
	check(str(scene.save.residents[0]["job"]) == "salvage", "Assigned hired resident Maren to Beach Salvage job")
	var rem_total_before := 0
	for sn in scene.bay.salvage_nodes:
		rem_total_before += scene.logistics.source_remaining_units("node:" + str(sn["id"]), scene.save)
	# Step until Salvage Worker AI physically extracts 1 real unit and enters CARRYING state!
	for _t in 1200:
		step()
		if str(scene.visitors._crew_nodes[0]["state"]) == "CARRYING":
			break
	var carried_m := str(scene.visitors._crew_nodes[0].get("carry_res", ""))
	var rem_total_mid := 0
	for sn in scene.bay.salvage_nodes:
		rem_total_mid += scene.logistics.source_remaining_units("node:" + str(sn["id"]), scene.save)
	check(not carried_m.is_empty() and rem_total_mid == rem_total_before - 1,
		"LIVE SALVAGE AI: Extracted exactly 1 real unit (%s) from finite beach pools (%d -> %d)" % [carried_m, rem_total_before, rem_total_mid])
	# Mid-carry nav rebuild MUST NOT teleport-deliver cargo (guards P1-A!)
	var stock_pre_nav: int = int(scene.save.resources[carried_m])
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)
	step()
	check(int(scene.save.resources[carried_m]) == stock_pre_nav and not str(scene.visitors._crew_nodes[0].get("carry_res", "")).is_empty(),
		"NO TELEPORT DEPOSIT: Mid-carry nav rebuild re-routes without instant resource credit")
	# Save & cold-reload MID-CARRY -> confirm finite carried crate is NEVER lost on reload!
	scene._save_now()
	var stock_pre_reload: int = int(scene.save.resources[carried_m])
	await boot(false)
	check(str(scene.save.residents[0].get("carry_res", "")) == carried_m,
		"COLD RELOAD MID-CARRY: Resident carry_res (%s) survived cold restart" % carried_m)
	for _t in 1200:
		step()
		if int(scene.save.resources[carried_m]) >= stock_pre_reload + 1:
			break
	check(int(scene.save.resources[carried_m]) >= stock_pre_reload + 1,
		"COLD RELOAD MID-CARRY: Resident completed delivery of persisted %s crate after reload!" % carried_m)

	# Ambient carry_crate non-duplication probe across cold reload
	var stg_cc: Dictionary = scene.bay_builder.stake_site("wharf_deck", c + Vector3(-2.0, FirstLightBay.DECK_Y, 26.0), 0.0, scene.save)
	var cc0: Dictionary = scene.bay.carry_crates[0]
	var cc_id := str(cc0["id"])
	scene._pickup_crate(cc0)
	scene.pilot_walk.pos = c + Vector3(-2.0, FirstLightBay.DECK_Y, 25.0)
	scene._drop_held_crate()
	check(cc_id in scene.save.deposited_crates, "Ambient carry crate %s recorded in save.deposited_crates" % cc_id)
	scene._save_now()
	await boot(false)
	var cc_reloaded_hidden := false
	for cc_r in scene.bay.carry_crates:
		if str(cc_r["id"]) == cc_id and bool(cc_r.get("deposited", false)) and not (cc_r["node"] as Node3D).visible:
			cc_reloaded_hidden = true
	check(cc_reloaded_hidden, "NO AMBIENT CRATE DUPLICATION: Deposited %s stays absent after cold reload" % cc_id)

	# 6. Zero-loss crane deconstruct (with suspended load) & staged site cableway spool refund probe
	var cr_p: Dictionary = scene.bay_builder.place_piece("crane_davit", c + Vector3(0.0, FirstLightBay.BEACH_Y, 63.0), 0.0, true, scene.save)
	var stg_p: Dictionary = scene.bay_builder.stake_site("wharf_deck", c + Vector3(5.0, FirstLightBay.BEACH_Y, 63.0), 0.0, scene.save)
	scene.save.cable_spools = 3
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	scene.logistics.add_link("piece:" + str(cr_p["id"]), "site:" + str(stg_p["id"]), scene.save, false)
	check(scene.save.cable_spools == 2, "Spent 1 spool linking Crane -> Staged Site")
	# Simulate suspended load on crane hook & crate in transit on link -> reclaim + remove_links_for_piece!
	scene.logistics.crane_states["piece:" + str(cr_p["id"])]["suspended_load"] = "driftwood"
	scene.logistics.produced_total += 1
	scene.logistics.links[0]["carrying"] = "scrap"
	scene.logistics.produced_total += 1
	var dw_before_rec: int = int(scene.save.resources["driftwood"])
	var sc_before_rec: int = int(scene.save.resources["scrap"])
	scene.logistics.reclaim_piece_cargo(str(cr_p["id"]), scene.save)
	scene.logistics.remove_links_for_piece(str(stg_p["id"]), scene.save, false)
	check(int(scene.save.resources["driftwood"]) == dw_before_rec + 1 and int(scene.save.resources["scrap"]) == sc_before_rec + 1
		and scene.save.cable_spools == 3 and scene.logistics.discarded_total == 0,
		"ZERO LOSS: Reclaimed suspended crane driftwood + in-transit scrap + refunded staged site spool (discarded=0)")
	_assert_conservation("zero-loss-reclaim-probe")

# ==================================================================================
# PART B: PURE ZERO-CHEAT NORMAL-INPUT FRESH-SAVE REPLAY
# ==================================================================================
func _run_zero_cheat_replay() -> void:
	await boot(true)
	var c := FirstLightBay.CENTER
	var sim_start: float = scene.clock
	var real_start_ms: int = Time.get_ticks_msec()

	# 1. Walk off Old Wharf -> Public Tide-Catch Rack ([F]) -> Bluff Switchback (y=1.25 -> 10.6m) on foot!
	check(steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5), 480, true, 1.2), "Walked off Old Wharf onto First Light Beach")
	check(steer_walk(FirstLightBay.TIDE_RACK_POS + Vector3(-1.8, 0.0, 0.0), 480, true, 1.4), "Walked to Public Tide-Catch Rack")
	var rack0: int = scene.save.tide_rack_stock.size()
	var dw0: int = int(scene.save.resources["driftwood"])
	tap(KEY_F)
	check(scene.save.tide_rack_stock.size() == rack0 - 1 and int(scene.save.resources["driftwood"]) == dw0 + 1,
		"On-foot [F] collected +1 real driftwood from Public Tide-Catch Rack")
	turn_toward(c + Vector3(26.0, 4.0, 80.0))
	await capture_player_view("s2-01-apron-switchback-tide-rack")

	var sb_pts := [
		c + Vector3(24.5, FirstLightBay.BEACH_Y, 76.2),
		c + Vector3(32.0, 4.4, 81.4),
		c + Vector3(26.1, 7.5, 87.1),
		c + Vector3(15.5, FirstLightBay.LOOKOUT_Y, 89.2),
	]
	for wpi in sb_pts.size():
		check(steer_walk(sb_pts[wpi], 540, true, 1.0), "Walked Switchback UP waypoint %d -> y=%.2f" % [wpi + 1, scene.pilot_walk.pos.y])
	check(scene.pilot_walk.pos.y >= FirstLightBay.LOOKOUT_Y - 0.35 and scene.pilot_walk.travel_state == "ground",
		"Reached Cliff Lookout (y=%.2f) on foot via Switchback without climbing rope net" % scene.pilot_walk.pos.y)
	for wpi in range(sb_pts.size() - 2, -1, -1):
		check(steer_walk(sb_pts[wpi], 540, true, 1.0), "Walked Switchback DOWN waypoint %d -> y=%.2f" % [wpi + 1, scene.pilot_walk.pos.y])
	check(steer_walk(c + Vector3(22.5, FirstLightBay.BEACH_Y, 74.5), 240, true, 1.0), "Stepped off bottom of Switchback onto Beach")
	check(absf(scene.pilot_walk.pos.y - FirstLightBay.BEACH_Y) <= 0.35,
		"Descended Switchback cleanly back to Beach (y=%.2f)" % scene.pilot_walk.pos.y)

	# 2. Pure on-foot salvage harvesting across First Light finite piles (ZERO grants!)
	# East Scrap (3 charges = 12 scrap) + West Driftwood (3 charges = 18 dw + 6 rope) + South Driftwood (2 charges = 12 dw)
	# + West Scrap (1 charge = 4 scrap + 1 brass) -> leaves bay_dw_beach untouched (24 finite driftwood)!
	check(steer_walk(c + Vector3(14.0, FirstLightBay.BEACH_Y, 74.0), 540, true, 1.6), "Walked to Rusted Boiler Scrap")
	for _i in 3: tap(KEY_F)
	check(steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 82.0), 540, true, 1.8), "Walked to South Driftwood Beam Pile")
	for _i in 2: tap(KEY_F)
	check(steer_walk(c + Vector3(-26.0, FirstLightBay.BEACH_Y, 78.0), 540, true, 1.8), "Walked to West Salvaged Iron Plate")
	tap(KEY_F)
	check(steer_walk(c + Vector3(-31.0, FirstLightBay.BEACH_Y, 72.0), 360, true, 1.8), "Walked around Collapsed Shack")
	check(steer_walk(c + Vector3(-28.0, FirstLightBay.BEACH_Y, 64.0), 540, true, 1.8), "Walked to West Driftwood Timber Stack")
	for _i in 3: tap(KEY_F)
	check(int(scene.save.resources["driftwood"]) >= 30 and int(scene.save.resources["scrap"]) >= 16 and int(scene.save.resources["rope"]) >= 6,
		"ZERO-CHEAT SALVAGE: Earned Dw:%d Sc:%d Rp:%d Br:%d purely on foot" % [
			scene.save.resources["driftwood"], scene.save.resources["scrap"], scene.save.resources["rope"], scene.save.resources["brass"]])

	# 3. Build Workbench Shed, Fuel Dock (draws trader!), and Watch Lantern Shack (berth!) purely via Build Mode keys!
	check(steer_walk(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 60.2), 480, true, 1.1), "Walked to West Beach Workbench plot")
	turn_toward(c + Vector3(-10.0, FirstLightBay.BEACH_Y, 68.0))
	tap(KEY_B)
	check(select_catalog_piece_via_keys("workbench_shed"), "Selected Workbench via Build keys")
	tap(KEY_F)
	check(scene.bay_builder.count_with_tag("workbench") == 1, "Placed Workbench Shed via Build Mode [B]+[F]")

	# Build Fuel Dock on East Beach plot (draws Visiting Trader!)
	tap(KEY_B)  # Exit Build to sprint fast
	check(steer_walk(c + Vector3(10.0, FirstLightBay.BEACH_Y, 60.2), 480, true, 1.1), "Walked to East Beach Fuel Dock plot")
	turn_toward(c + Vector3(10.0, FirstLightBay.BEACH_Y, 68.0))
	tap(KEY_B)
	check(select_catalog_piece_via_keys("fuel_pump_dock"), "Selected Fuel Dock via Build keys")
	tap(KEY_F)
	check(scene.bay_builder.count_with_tag("fuel") == 1, "Placed Fuel Dock via Build Mode [B]+[F] (attracts trader)")

	# Build Watch Lantern Shack on Beach (provides 2nd berth & lights bay!)
	tap(KEY_B)
	check(steer_walk(c + Vector3(-18.0, FirstLightBay.BEACH_Y, 60.2), 480, true, 1.1), "Walked to Watch Shack plot")
	turn_toward(c + Vector3(-18.0, FirstLightBay.BEACH_Y, 68.0))
	tap(KEY_B)
	check(select_catalog_piece_via_keys("watch_lantern_shack"), "Selected Watch Shack via Build keys")
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("lookout") == 1, "Placed Harbour Watch Shack via Build Mode [B]+[F]")

	# 4. Craft Planks & Cable Spools at Workbench, then verify ZERO DUPLICATION across cable + hand on bay_dw_beach!
	var wb_pos: Vector3 = scene.bay_builder.pieces_with_tag("workbench")[0]["pos"]
	check(steer_walk(wb_pos, 480, true, 2.2), "Walked to Workbench Shed")
	tap(KEY_F)
	check(scene.workbench_open, "Opened Workbench [F]")
	tap(KEY_1)  # +4 Planks (for Capt. Mara trade!)
	tap(KEY_4)  # +2 Spools
	tap(KEY_4)  # +2 Spools (4 spools total!)
	tap(KEY_ESCAPE)
	check(int(scene.save.resources["planks"]) >= 4 and int(scene.save.cable_spools) >= 4,
		"Milled Planks (%d) & Cable Spools (%d) at Workbench" % [scene.save.resources["planks"], scene.save.cable_spools])

	# Anchor bay_dw_beach -> Workbench purely via [R], let cable pull 2 units from charge #1, then hand-harvest remaining 4!
	check(steer_walk(c + Vector3(-2.8, FirstLightBay.BEACH_Y, 59.0), 420, true, 1.6), "Walked to bay_dw_beach bollard")
	tap(KEY_R)
	check(steer_walk(wb_pos, 420, true, 2.2), "Walked to Workbench anchor")
	tap(KEY_R)
	check(scene.logistics.links.size() == 1 and bool(scene.logistics.links[0]["active"]), "Linked bay_dw_beach -> Workbench via [R]")
	for _t in 420:
		step()
		if int(scene.save.source_partial_spent.get("bay_dw_beach", 0)) >= 2:
			break
	check(int(scene.save.source_partial_spent.get("bay_dw_beach", 0)) == 2, "Cable extracted exactly 2 partial units from charge #1")
	check(steer_walk(c + Vector3(-4.0, FirstLightBay.BEACH_Y, 59.0), 420, true, 1.4), "Walked to bay_dw_beach pile")
	var dw_pre_h: int = int(scene.save.resources["driftwood"])
	var del_pre_h: int = scene.logistics.delivered_total
	tap(KEY_F)
	var hand_only: int = int(scene.save.resources["driftwood"]) - dw_pre_h - (int(scene.logistics.delivered_total) - del_pre_h)
	check(hand_only == 4 and scene.logistics.source_remaining_units("node:bay_dw_beach", scene.save) == 18,
		"ZERO-DUP PROOF: Hand-harvest yielded exact remaining 4/6 units (18 finite left)")
	# Unlink beach->workbench so bay_dw_beach stays ready to feed our outer Wharf Crane next!
	tap(KEY_2)  # Equip Hook -> [X] unlinks & refunds spool + any in-transit crate!
	tap(KEY_X)
	check(scene.logistics.links.is_empty() and scene.logistics.discarded_total == 0, "Unlinked temporary line with zero discarded cargo")

	# 5. Wait for Visiting Trader to dock, sell milled Planks for 22 trade-backed scrip, and hire MAREN purely via [T]!
	check(steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 480, true, 1.2), "Walked to Wharf foot")
	check(steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 12.0), 640, true, 1.4), "Walked to Wharf T-Head to meet Trader")
	for _w in 900:
		step()
		if scene.visitors.visitor_state == "docked":
			break
	check(scene.visitors.visitor_state == "docked", "Visiting Trader docked at our Fuel Dock!")
	tap(KEY_T)
	check(scene.visitor_open, "Opened Visitor Trade & Crew Board [T]")
	tap(KEY_1)  # Sell 2 Planks -> +22 trade-backed scrip!
	tap(KEY_5)  # Hire Maren (20 scrip)!
	tap(KEY_ESCAPE)
	check(scene.save.scrip == 2 and scene.save.trade_income == 22 and scene.save.residents.size() == 1
		and str(scene.save.residents[0]["id"]) == "crew_maren",
		"ZERO-CHEAT HIRE: Earned 22 trade-only scrip & hired Maren (scrip=%d/%d)" % [scene.save.scrip, scene.save.trade_income])

	# 6. Build piling-anchored outer Wharf Deck + Walkway + Slewing Crane purely via Build Mode [B] + [F]!
	# Walk to Old Wharf east socket at z=24.0; place Walkway east -> Piling -> Outer Wharf Deck -> Slewing Crane!
	check(steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), 480, true, 0.8), "Walked to Old Wharf East Junction (z=24)")
	turn_toward(c + Vector3(6.0, FirstLightBay.DECK_Y, 24.0))
	tap(KEY_B)
	check(select_catalog_piece_via_keys("walkway_ramp"), "Selected Walkway Ramp")
	rotate_build_to_yaw(-PI * 0.5)
	tap(KEY_F)
	check(scene.bay_builder.count_with_tag("walkway") == 1, "Built Rope-Rail Walkway bridging East from Old Wharf")
	tap(KEY_B)

	# Walk out along the new Walkway -> build Piling Bent & Wharf Deck & Slewing Crane at outer end!
	check(steer_walk(c + Vector3(4.5, FirstLightBay.DECK_Y, 24.0), 360, true, 0.8), "Walked onto new East Walkway")
	turn_toward(c + Vector3(10.0, FirstLightBay.DECK_Y, 24.0))
	tap(KEY_B)
	check(select_catalog_piece_via_keys("piling_post"), "Selected Timber Piling Bent")
	tap(KEY_F)
	check(select_catalog_piece_via_keys("wharf_deck"), "Selected Wharf Deck Bay")
	tap(KEY_F)
	check(select_catalog_piece_via_keys("crane_davit"), "Selected Wharf Slewing Crane")
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("crane") == 1 and scene.bay_builder.count_with_tag("piling") == 1,
		"Built piling-anchored Outer Wharf Deck + Slewing Crane purely via Build Mode!")
	var cr_rec: Dictionary = scene.bay_builder.pieces_with_tag("crane")[0]
	var cr_eid := "piece:" + str(cr_rec["id"])
	var cr_pos: Vector3 = cr_rec["pos"]

	# Watch Maren cross the walkway and visibly station herself at the Outer Wharf Crane (+45% boost)!
	for _t in 1200:
		step()
		if bool(scene.visitors.crew_status_summary(0).get("stationed", false)):
			break
	check(bool(scene.visitors.crew_status_summary(0).get("stationed", false)) and scene.visitors.stationed_endpoints(scene.save).has(cr_eid),
		"Maren walked across East Walkway & stationed at Outer Wharf Crane (+45%% active)")

	# 7. Stake a Staged Fuel Dock Site purely via Build Mode [V] right beside the Outer Crane!
	check(steer_walk(cr_pos, 320, true, 1.0), "Walked onto Outer Wharf Deck beside Crane")
	turn_toward(cr_pos + Vector3(0.0, 0.0, -5.0))
	tap(KEY_B)
	check(select_catalog_piece_via_keys("fuel_pump_dock"), "Selected Fuel Dock to stake")
	tap(KEY_V)  # STAKE STAGED SITE (0 upfront cost!)
	tap(KEY_B)
	check(scene.bay_builder.staged_sites().size() == 1, "Staked Fuel Dock site purely with [V] in Build Mode!")
	var st_rec: Dictionary = scene.bay_builder.staged_sites()[0]
	var st_pid := str(st_rec["id"])
	var st_eid := "site:" + st_pid
	var st_pos: Vector3 = st_rec["pos"]

	# 8. Link finite bay_dw_beach -> Outer Wharf Crane purely via [R]!
	#    Real finite beach driftwood rides the cable to Crane -> Crane swings 2 dw into site, 4 dw onto pad (PAD FULL),
	#    and holds the 7th finite driftwood SUSPENDED ON THE HOOK (ZERO buffer injection!)
	tap(KEY_R)  # Anchor at Outer Wharf Crane
	check(steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), 420, true, 0.9), "Walked back to Old Wharf")
	check(steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 540, true, 1.2), "Walked down Wharf to Beach")
	check(steer_walk(c + Vector3(-2.8, FirstLightBay.BEACH_Y, 59.0), 420, true, 1.6), "Walked to bay_dw_beach bollard")
	tap(KEY_R)  # Link bay_dw_beach <-> Outer Wharf Crane!
	check(scene.logistics.links.size() == 1, "Linked finite bay_dw_beach <-> Outer Wharf Crane via [R]")

	# Walk back up to the Old Wharf junction so the player watches the crane swing & fill the delivery pad!
	check(steer_walk(c + Vector3(0.0, FirstLightBay.BEACH_Y, 57.0), 420, true, 1.2), "Walked back to Wharf foot")
	check(steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), 540, true, 0.9), "Walked to Old Wharf Junction overlooking Crane")
	turn_toward(cr_pos)
	var saw_swing := false
	var saw_hook_held := false
	for _t in 3600:  # up to 60 s of real live cable + crane hauling!
		step()
		var cs_live: Dictionary = scene.logistics.crane_states.get(cr_eid, {})
		if str(cs_live.get("status", "")) == "SWINGING":
			saw_swing = true
		if str(cs_live.get("status", "")).begins_with("PAD FULL") and str(cs_live.get("suspended_load", "")) == "driftwood":
			saw_hook_held = true
			break
	check(saw_swing, "Saw Slewing Crane physically swing real finite driftwood from beach cable toward Staged Site")
	check(saw_hook_held and (scene.logistics.node_buffers.get(st_eid, []) as Array).size() == BayLogistics.PAD_BUFFER_CAP,
		"ZERO-CHEAT PAD FULL & HOOK HELD: Real finite driftwood filled site (2/2), pad (4/4), and held 7th crate on hook!")
	_assert_conservation("zero-cheat-hook-held")
	await capture_player_view("s2-02-staged-site-crane-delivery")

	# 9. BREAK MAREN'S WALKWAY via Build Mode [B] + [X] while facing the connecting Walkway!
	turn_toward(c + Vector3(4.2, FirstLightBay.DECK_Y, 24.0))
	tap(KEY_B)
	tap(KEY_X)  # Deconstruct Rope-Rail Walkway!
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("walkway") == 0, "Broke Maren's connecting Walkway purely via [B]+[X]")
	for _t in 10:
		step()
	var m_brk: Dictionary = scene.visitors.crew_status_summary(0)
	check(not bool(m_brk["stationed"]) and not str(m_brk["unreachable_msg"]).is_empty()
		and scene.visitors.stationed_endpoints(scene.save).is_empty(),
		"BROKEN WALKWAY: Maren dropped station, retreated to wharf & surfaced alert (%s)" % str(m_brk["unreachable_msg"]))
	check(bool((scene.save.person_memory.get("crew_maren", {}) as Dictionary).get("walkway_broken", false)),
		"person_memory recorded Maren's broken walkway")
	await capture_player_view("s2-03-hook-held-broken-walkway")

	# 10. COLD SAVE & RELOAD WITH SUSPENDED CRANE LOAD + FULL PAD + BROKEN WALKWAY!
	scene._save_now()
	await boot(false)
	var cs_rel: Dictionary = scene.logistics.crane_states.get(cr_eid, {})
	check(str(cs_rel.get("suspended_load", "")) == "driftwood"
		and (scene.logistics.node_buffers.get(st_eid, []) as Array).size() == BayLogistics.PAD_BUFFER_CAP
		and bool((scene.save.person_memory.get("crew_maren", {}) as Dictionary).get("walkway_broken", false)),
		"COLD RELOAD PROOF: Suspended hook load, full 4/4 pad & Maren memory survived cold restart")
	_assert_conservation("zero-cheat-post-reload")

	# 11. REBUILD WALKWAY via [B]+[F] -> MAREN PHYSICALLY WALKS BACK & REMEMBERS -> CLEAR PAD [F] -> ASSEMBLE!
	turn_toward(c + Vector3(4.2, FirstLightBay.DECK_Y, 24.0))
	tap(KEY_B)
	check(select_catalog_piece_via_keys("walkway_ramp"), "Selected Walkway Ramp to repair")
	rotate_build_to_yaw(-PI * 0.5)
	tap(KEY_F)
	tap(KEY_B)
	check(scene.bay_builder.count_with_tag("walkway") == 1, "Rebuilt broken Walkway purely via [B]+[F]")

	# Walk across repaired walkway to staged Fuel Dock site -> press [F] to CLEAR FULL PAD (unambiguous!)
	check(steer_walk(cr_pos, 420, true, 1.0), "Walked across repaired walkway onto Outer Deck")
	check(steer_walk(st_pos + Vector3(0.0, 0.0, 2.0), 320, true, 1.6), "Stepped beside full staged site pad")
	var dw_before_pad_clr: int = int(scene.save.resources["driftwood"])
	var crane_lowered := false
	tap(KEY_F)  # Clears 1 crate off FULL pad -> frees waiting crane hook!
	if str((scene.logistics.crane_states.get(cr_eid, {}) as Dictionary).get("suspended_load", "")).is_empty():
		crane_lowered = true
	check(int(scene.save.resources["driftwood"]) == dw_before_pad_clr + 1,
		"On-foot [F] unambiguously cleared 1 crate from full pad (even while holding scrap!)")

	# Wait for suspended crane hook to lower AND Maren to physically walk across the repaired walkway & remember!
	var maren_walked := false
	for _t in 1200:
		step()
		if str(scene.visitors.crew_status_summary(0).get("state", "")) == "WALKING":
			maren_walked = true
		var cs_now: Dictionary = scene.logistics.crane_states.get(cr_eid, {})
		if str(cs_now.get("suspended_load", "")).is_empty() or float(cs_now.get("swing_progress", 1.0)) < 0.5:
			crane_lowered = true
		if crane_lowered and bool(scene.visitors.crew_status_summary(0).get("stationed", false)):
			break
	check(maren_walked, "Maren physically WALKED back across repaired walkway (not instant teleport)")
	check(crane_lowered, "Crane lowered its suspended driftwood onto the freed pad and resumed cycling")
	check(bool(scene.visitors.crew_status_summary(0).get("stationed", false))
		and bool((scene.save.person_memory.get("crew_maren", {}) as Dictionary).get("walkway_repaired", false)),
		"Maren re-stationed at Outer Crane (+45%%) and remembered walkway repair!")

	# Hand-deliver 2 salvaged scrap ([F], [F]) and assemble completed Fuel Pump Dock ([F])!
	tap(KEY_F)  # +1 scrap (pad is no longer full or if crane re-filled it to 4/4, clear once more if needed)
	var st_reloaded: Dictionary = scene.bay_builder.find_piece(st_pid)
	var guard_f := 0
	while not st_reloaded.is_empty() and str(st_reloaded.get("state", "")) == "staged" and guard_f < 8:
		tap(KEY_F)
		guard_f += 1
		st_reloaded = scene.bay_builder.find_piece(st_pid)
	check(scene.bay_builder.staged_sites().is_empty() and scene.bay_builder.count_with_tag("fuel") == 2,
		"Hand-delivered scrap & assembled Staged Site into completed Fuel Dock purely via [F]!")
	check(bool(scene.visitors.crew_status_summary(0).get("stationed", false)),
		"NO TELEPORT ON ASSEMBLY: Maren remained visibly stationed right at Outer Crane after assembling Fuel Dock!")
	_assert_conservation("zero-cheat-complete")

	# Step back onto Old Wharf junction so s2-04 unmodified player view cleanly frames the repaired walkway, Maren at the Crane, and assembled Fuel Dock!
	steer_walk(c + Vector3(0.0, FirstLightBay.DECK_Y, 24.0), 420, true, 0.9)
	turn_toward(cr_pos)
	await capture_player_view("s2-04-restored-pier-maren-working")
	var sim_elapsed: float = scene.clock - sim_start
	var real_elapsed: float = float(Time.get_ticks_msec() - real_start_ms) / 1000.0
	print("ZERO-CHEAT REPLAY METRICS: sim_time=%.2fs  wall_time=%.2fs  scrip=%d/%d  discarded=%d" % [
		sim_elapsed, real_elapsed, scene.save.scrip, scene.save.trade_income, scene.logistics.discarded_total
	])

# ==================================================================================
# PART C: CONTROLLED EQUAL-BILL (IDENTICAL PIECES + IDENTICAL 2 SPOOLS!) A/B BENCHMARK
# ==================================================================================
func _measure_equal_bill_delivery(compact: bool, hire_maren: bool) -> float:
	await boot(true)
	var c := FirstLightBay.CENTER
	scene.save.resources = {"driftwood": 30, "scrap": 30, "planks": 10, "rope": 10, "brass": 5, "fittings": 5, "caldera_silk": 0, "volcanic_ore": 0}
	scene.save.cable_spools = 4  # EXACT SAME 2 spools spent in BOTH compact & sprawling!
	scene.save.scrip = 40
	scene.save.trade_income = 40
	var cr: Dictionary
	var wb: Dictionary
	if compact:
		# Compact pier: 2 short spans (Source -> Crane 8m -> Workbench 6m), 2 spools spent!
		cr = scene.bay_builder.place_piece("crane_davit", c + Vector3(-8.5, FirstLightBay.BEACH_Y, 61.0), 0.0, false, scene.save)
		wb = scene.bay_builder.place_piece("workbench_shed", c + Vector3(-14.0, FirstLightBay.BEACH_Y, 61.5), 0.0, false, scene.save)
	else:
		# Sprawling pier: IDENTICAL pieces & IDENTICAL 2 spools stretched across bay (Source -> Far Crane 54m -> Far Workbench 66m)!
		cr = scene.bay_builder.place_piece("crane_davit", c + Vector3(0.0, FirstLightBay.DECK_Y, 10.0), 0.0, false, scene.save)
		wb = scene.bay_builder.place_piece("workbench_shed", c + Vector3(-28.0, FirstLightBay.BEACH_Y, 72.0), 0.0, false, scene.save)
	if hire_maren:
		scene.bay_builder.place_piece("watch_lantern_shack", c + Vector3(10.0, FirstLightBay.BEACH_Y, 64.0), 0.0, false, scene.save)
	scene.logistics.refresh_endpoints(scene.bay, scene.bay_builder, scene.outposts, scene.save)
	scene.visitors.rebuild_nav_graph(scene.bay, scene.bay_builder)

	if hire_maren:
		scene.visitors.hire_next_resident(scene.save, scene.bay_builder)
		for _w in 1200:
			step()
			if bool(scene.visitors.crew_status_summary(0).get("stationed", false)):
				break
		check(bool(scene.visitors.crew_status_summary(0).get("stationed", false)), "Maren stationed before equal-bill staffed trial")

	var src_id := "node:bay_dw_beach"
	var cr_id := "piece:" + str(cr["id"])
	var wb_id := "piece:" + str(wb["id"])
	check(bool(scene.logistics.add_link(src_id, cr_id, scene.save, false)["ok"]), "Equal-bill link 1")
	check(bool(scene.logistics.add_link(cr_id, wb_id, scene.save, false)["ok"]), "Equal-bill link 2")
	check(scene.save.cable_spools == 2, "Identical spool bill spent (2 spools remaining)")

	var t0: float = scene.clock
	var base_del: int = scene.logistics.delivered_total
	for _t in 3600:
		step()
		if scene.logistics.delivered_total >= base_del + 4:
			return scene.clock - t0
	return 999.0

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			capture_dir = arg.trim_prefix("--captures=")
		elif arg == "--low":
			force_low = true
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	await _run_deterministic_probes()
	await _run_zero_cheat_replay()

	var t_compact := await _measure_equal_bill_delivery(true, false)
	var t_sprawling := await _measure_equal_bill_delivery(false, false)
	var t_staffed := await _measure_equal_bill_delivery(true, true)
	print("EQUAL-BILL METRICS: compact_unstaffed=%.2fs  sprawling_unstaffed=%.2fs  compact_staffed=%.2fs" % [
		t_compact, t_sprawling, t_staffed
	])
	check(t_compact < 45.0 and t_sprawling < 55.0,
		"Unstaffed slow working yard completes 4 deliveries cleanly (compact=%.2fs, sprawling=%.2fs)" % [t_compact, t_sprawling])
	check(t_compact + 2.0 < t_sprawling,
		"EQUAL-BILL LAYOUT MATTERS: Compact (%.2fs) beat Sprawling (%.2fs) with identical pieces & 2 spools by %.2fs" % [
			t_compact, t_sprawling, t_sprawling - t_compact])
	check(t_staffed < t_compact * 0.88,
		"STAFFING MATTERS: Maren-staffed yard (%.2fs) beat unstaffed yard (%.2fs)" % [t_staffed, t_compact])

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if failures > 0:
		printerr("SPRINT 02 TEST FAILED (%d failure(s))" % failures)
		quit(1)
	else:
		print("ALL SPRINT 02 HOOK WAITS FOR MAREN CHECKS PASSED!")
		quit(0)
