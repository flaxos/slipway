extends "res://tests/lb5_lanternmouth_campaign_release_test.gd"
## Civilian release journey on one disposable Slot 1. The opening earns Tier 5
## from scratch. A bounded expedition fixture supplies later career prerequisites.

const BayMainScript = preload("res://game/bay/bay_main.gd")
const Biomes = preload("res://game/biomes.gd")

const EXPEDITION_STOCK := {
	"planks": 90, "fittings": 40, "brass": 24, "driftwood": 40, "scrap": 44,
	"ingot_metal": 24, "gears": 18, "reinforced_cable": 16, "rope": 30,
}
const EXPEDITION_PLANS := [
	"sail_windmill", "foundry_furnace", "skycar_drive_station",
	"skycar_boarding_platform", "skycar_anchor_tower", "funicular_station",
]

func _run() -> void:
	if OS.get_environment("XDG_DATA_HOME").is_empty() or Array(DirAccess.get_files_at("user://")).any(
		func(file: String) -> bool: return file.begins_with("slipway-")
	):
		printerr("MP-6 requires a fresh isolated XDG_DATA_HOME.")
		quit(2)
		return

	var opening_output: Array = []
	var opening_status := OS.execute(OS.get_executable_path(), [
		"--path", ProjectSettings.globalize_path("res://"), "--headless", "--resolution", "1280x720",
		"--script", "tests/first_trader_test.gd", "--", "--sky-harbour",
	], opening_output, true)
	for output in opening_output:
		print(output)
	check(opening_status == 0, "Fresh First Light to Tier 5 normal-input opening replay")
	if opening_status != 0:
		quit(1)
		return

	await _play_earned_career()

func _play_earned_career() -> void:
	var scene := await _boot_scene(BaySave.DEFAULT_PATH)
	var original_pieces: int = scene.bay_builder.placed.size()
	var opening_income: int = scene.save.trade_income
	check(scene.load_status == "ok" and scene.save.tier == "sky_harbour", "Loaded the earned Slot 1 career")
	var opening_stock: Dictionary = scene.save.resources.duplicate()
	var opening_receipts: Array = scene.save.trade_receipts.duplicate(true)
	_tap(scene, KEY_ESCAPE)
	var paused_clock: float = scene.clock
	_tap(scene, KEY_S)
	_step_in(scene, 0.0, 0.0, 0.0, 1.0)
	check(scene.pause_open and scene.clock == paused_clock
		and BaySave.inspect_slot(1).get("status") == "ok", "Pause freezes time and manual save writes Slot 1")
	_tap(scene, KEY_2)
	scene = await _active_scene()
	check(scene.active_slot == 2 and scene.load_status == "missing" and scene.save.trade_income == 0
		and scene.bay_builder.placed.is_empty(), "Slot 2 opens a fresh harbour")
	_tap(scene, KEY_ESCAPE)
	_tap(scene, KEY_S)
	var slot_two := FileAccess.get_file_as_string(BaySave.slot_path(2))
	_tap(scene, KEY_1)
	scene = await _active_scene()
	check(scene.active_slot == 1 and scene.load_status == "ok"
		and scene.save.resources == opening_stock and scene.save.trade_receipts == opening_receipts
		and scene.bay_builder.placed.size() == original_pieces, "Slot 1 reload preserves earned stock, receipts and construction")

	_check_blueprint(scene)
	_prepare_expedition(scene)
	var caldera_id := _claim_caldera(scene)
	check(not caldera_id.is_empty(), "Caldera claim opens a local staging rack")
	if failures.is_empty():
		await _play_lanternmouth_campaign(scene, BaySave.DEFAULT_PATH, "crew_oren")

	if failures.is_empty():
		scene._save_now()
		var final_pieces: int = scene.bay_builder.placed.size()
		var final_income: int = scene.save.trade_income
		scene.free()
		await process_frame
		scene = await _boot_scene(BaySave.DEFAULT_PATH)
		check(scene.load_status == "ok" and scene.save.tier == "sky_harbour"
			and LanternmouthController.harbour_stage(scene.save) == 3
			and LanternmouthController.is_charter_realized(scene.save)
			and caldera_id in scene.save.frontier_claims
			and "covered_pier" in scene.save.unlocked_blueprints
			and scene.bay_builder.placed.size() == final_pieces and final_pieces > original_pieces
			and scene.save.trade_income == final_income and final_income > opening_income,
			"Cold scene reload preserves the same career, Caldera, blueprint and Lanternmouth Stage 3")
		check(FileAccess.get_file_as_string(BaySave.slot_path(2)) == slot_two
			and not slot_two.is_empty() and BaySave.read_active_slot() == 1,
			"Slot 2 bytes and the active career profile survive the expedition")
	scene.free()
	await process_frame
	BayMainScript.clear_engine_exit_caches()
	print("MP-6: %d/%d checks passed" % [checks - failures.size(), checks])
	quit(0 if failures.is_empty() else 1)

func _active_scene() -> Node:
	await process_frame
	for child in root.get_children():
		if child.get_script() == BayMainScript:
			return child
	return null

func _dock_craft(scene: Node, point: Vector3) -> void:
	scene.mode = "craft"
	scene.pilot_walk.exit()
	scene.sim.pos = point
	scene.sim.speed = 0.0
	scene.sim.wet = true
	scene.sim.on_deck = false
	scene.sim.throttle = 0.0
	_step_in(scene)

func _check_blueprint(scene: Node) -> void:
	var scrip: int = scene.save.scrip
	var trade_income: int = scene.save.trade_income
	var purchase: Dictionary = scene.hubs.do_blueprint("far_lantern", scene.save)
	var duplicate_purchase: Dictionary = scene.hubs.do_blueprint("far_lantern", scene.save)
	check(purchase.get("ok", false) and not duplicate_purchase.get("ok", false)
		and scene.save.scrip == scrip - 18 and scene.save.trade_income == trade_income
		and "covered_pier" in scene.save.unlocked_blueprints,
		"Far Lantern blueprint debits exactly 18 earned scrip once")

func _prepare_expedition(scene: Node) -> void:
	print("MP-6 fixture: post-Festival unlock, civilian staff, engineering plans and warehouse stock.")
	scene.save.civic_state = _frontier_ready_civic_state()
	scene.save.peaceful_harbour = true
	for item in EXPEDITION_STOCK:
		scene.save.resources[item] = maxi(int(scene.save.resources.get(item, 0)), EXPEDITION_STOCK[item])
	scene.save.fuel_drums = maxi(scene.save.fuel_drums, 4)
	for plan in EXPEDITION_PLANS:
		if plan not in scene.save.unlocked_blueprints:
			scene.save.unlocked_blueprints.append(plan)
	for crew in [
		{"id": "crew_tomas", "name": "Tomas", "role": "Mechanic", "job": "mechanic"},
		{"id": "crew_oren", "name": "Rigger Oren", "role": "Raft Pontoon & Ferry Hand", "job": "rigging"},
	]:
		if not scene.save.residents.any(func(resident: Dictionary) -> bool: return resident["id"] == crew["id"]):
			scene.save.residents.append(crew)
	scene.visitors.sync_residents(scene.save, scene.bay_builder)
	_tap(scene, KEY_G)
	_tap(scene, KEY_1)
	_tap(scene, KEY_ESCAPE)
	check(scene.save.craft_id == "albatross", "Selected Albatross for the expedition")

func _claim_caldera(scene: Node) -> String:
	var caldera: Dictionary = {}
	for cz in range(-8, 9):
		for cx in range(-8, 9):
			var site := ProcgenFrontier.describe_chunk(cx, cz)
			if site.get("poi") == "outpost" and site.get("biome_id") == Biomes.CALDERA:
				caldera = site
				break
		if not caldera.is_empty():
			break
	if caldera.is_empty():
		return ""
	var dock: Vector3 = caldera["dock_pos"]
	var claim_cost: Dictionary = FrontierContent.OUTPOST_CLAIM_COST
	_dock_craft(scene, FirstLightBay.MOORING)
	_tap(scene, KEY_L)
	check(scene.cargo_load_open and scene.cargo_load_vehicle == "craft"
		and scene._cargo_transfer_context("craft")["mode"] == "first_light", "Loading Edge opens the craft Cargo Ledger")
	var warehouse: Dictionary = scene.save.resources.duplicate()
	for item in claim_cost:
		var pack: Button = scene.cargo_load_panel._btns["pack:" + item]
		for _crate in int(claim_cost[item]):
			pack.pressed.emit()
		check(scene.save.resources[item] == warehouse[item] - claim_cost[item]
			and scene.save.vehicle_items("craft").get(item, 0) == claim_cost[item],
			"Packing %s preserves exact warehouse-to-hold custody" % item)
	_tap(scene, KEY_ESCAPE)
	_tap(scene, KEY_M)
	var span: float = scene.map_panel.get_zoom_span()
	_tap(scene, KEY_Z)
	check(scene.map_open and absf(scene.map_panel.get_zoom_span() - span) > 3000.0,
		"Chart switches between inner and full-frontier scale")
	_tap(scene, KEY_ESCAPE)

	scene.sim.pos = dock + Vector3(-14.0, 0.35, 14.0)
	scene.sim.wet = false
	scene.sim.pos.y = 160.0
	_step_in(scene)
	_tap(scene, KEY_L)
	var airborne_manifest: Dictionary = scene.save.vehicle_items("craft").duplicate()
	_tap(scene, KEY_0)
	check(scene.cargo_load_open and "READ-ONLY AUDIT" in scene.cargo_load_panel._context_lbl.text
		and scene.save.vehicle_items("craft") == airborne_manifest,
		"Airborne Cargo Ledger displays the manifest and refuses unloading")
	_tap(scene, KEY_ESCAPE)
	_dock_craft(scene, dock + Vector3(-14.0, 0.35, 14.0))
	var home_before_claim: Dictionary = scene.save.resources.duplicate()
	_tap(scene, KEY_F)
	var chunk_id := str(caldera["id"])
	var staging_site := BayEngineering.frontier_site_id(chunk_id)
	check(chunk_id in scene.save.frontier_claims and not scene.save.has_vehicle_cargo("craft")
		and BayEngineering.rack_total_count(scene.save, staging_site) == 0,
		"Caldera [F] claim consumes the exact carried kit and opens an empty rack")
	for item in claim_cost:
		check(scene.save.resources[item] == home_before_claim[item],
			"Caldera claim leaves distant warehouse %s untouched" % item)
	return chunk_id if chunk_id in scene.save.frontier_claims else ""

func _stage_via_albatross(scene: Node, site: String, bundle: Dictionary) -> bool:
	var home_before: Dictionary = scene.save.resources.duplicate()
	var rack_before := BayEngineering.rack_items(scene.save, site).duplicate()
	if not super._stage_via_albatross(scene, site, bundle):
		return false
	var rack_after := BayEngineering.rack_items(scene.save, site)
	for item in bundle:
		var amount := int(bundle[item])
		if scene.save.resources[item] != home_before[item] - amount:
			return false
		if rack_after.get(item, 0) != rack_before.get(item, 0) + amount:
			return false
	return not scene.save.has_vehicle_cargo("craft")
