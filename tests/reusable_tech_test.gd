extends SceneTree
## Reusable-tech regression suite (harbour-builder pivot S0). Covers the kept systems that no longer
## have mission-era tests: the shared clock, the biome engine, ocean swell, control settings, the new
## bay save validator, the 310 m carrier's moving deck and the terrain-grounded rigging probe.

const SkyClock = preload("res://game/sky_clock.gd")
const Biomes = preload("res://game/biomes.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const ControlSettings = preload("res://game/control_settings.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const Flight = preload("res://game/flight.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const Rigging = preload("res://game/rigging.gd")
const CombatHarpoon = preload("res://game/combat_harpoon.gd")
const SkyFortress = preload("res://game/sky_fortress.gd")
const Slipway = preload("res://game/world/living_slipway.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	test_clock()
	test_biomes_and_swell()
	test_controls()
	test_bay_save()
	test_carrier_deck()
	test_bay_surfaces()
	test_kept_combat_rigging_and_shaders()
	if failures == 0:
		print("PASS: reusable_tech_test (clock, biomes, swell, controls, bay save, carrier deck, bay surfaces, combat, rigging, fortress, shaders)")
		quit(0)
	else:
		push_error("reusable_tech_test failed with %d error(s)" % failures)
		quit(1)

func test_clock() -> void:
	var c := SkyClock.new()
	check(is_equal_approx(c.hour_at(0.0), SkyClock.DAWN_HOUR), "Clock starts at dawn")
	check(c.light_at(150.0) > 0.9, "Mid-morning is fully lit")
	check(c.light_at(300.0) < 0.1, "Night is dark")
	check(c.golden_at(225.0) > 0.0 or c.golden_at(230.0) > 0.0, "Dusk has a golden band")
	check(c.report_at(150.0).length() > 6, "Weather report is readable")

func test_biomes_and_swell() -> void:
	check(Biomes.dominant_id(FirstLightBay.CENTER) == Biomes.SUNBREAK, "First Light Bay sits in Sunbreak Shoals (safe haven)")
	var s: Dictionary = Biomes.sample(Vector3(2950.0, 10.0, -520.0))
	check(str(s["name"]) != "", "Biome sample returns a named profile")
	var sw: Dictionary = OceanSwell.sample(Vector2(10.0, 10.0), 12.0)
	check(is_finite(float(sw["height"])) and sw["slope"] is Vector2, "Ocean swell returns height and slope")

func test_controls() -> void:
	var cs := ControlSettings.new()
	var axes: Dictionary = cs.apply_axes(1.0, -1.0, 0.5)
	check(is_equal_approx(float(axes["power"]), 1.0) and is_equal_approx(float(axes["nose"]), -1.0) and is_equal_approx(float(axes["turn"]), 0.5), "Default axes are an identity transform")
	cs.apply_preset("flight_sim")
	var sim_axes: Dictionary = cs.apply_axes(1.0, 0.0, 0.0)
	check(is_equal_approx(float(sim_axes["nose"]), -1.0), "Flight Sim preset swaps W/S onto inverted pitch")
	var restored := ControlSettings.new()
	check(restored.restore(cs.record()) and restored.swap_pitch_throttle, "Control settings round-trip")
	check(cs.footer_summary().contains("Board"), "Footer advertises board / step ashore, not the old job board")

func _fresh_save() -> BaySave:
	var s := BaySave.new()
	s.foot_pos = FirstLightBay.FOOT_SPAWN
	var f := Flight.new()
	f.pos = FirstLightBay.MOORING
	s.craft = f.snapshot()
	return s

func test_bay_save() -> void:
	var s := _fresh_save()
	var data: Dictionary = JSON.parse_string(JSON.stringify(s.record()))
	var r := BaySave.new()
	check(r.restore(data), "Fresh bay save round-trips through JSON")
	check(r.tier == "derelict_cove" and r.scrip == 0 and r.resources["driftwood"] == 0, "New bay is a derelict cove with no scrip or resources")
	var bad_cases := {
		"wrong format": func(d: Dictionary) -> void: d["format"] = "first-light-career",
		"future version": func(d: Dictionary) -> void: d["version"] = 2,
		"negative clock": func(d: Dictionary) -> void: d["clock"] = -1.0,
		"unknown mode": func(d: Dictionary) -> void: d["mode"] = "swim",
		"off-world foot": func(d: Dictionary) -> void: d["foot"]["pos"] = [99999.0, 1.0, 0.0],
		"bad craft": func(d: Dictionary) -> void: d["craft"]["pos"] = [0.0, 1.0],
		"unknown craft id": func(d: Dictionary) -> void: d["craft_id"] = "ironhook",
		"unknown tier": func(d: Dictionary) -> void: d["bay"]["tier"] = "capital",
		"negative resource": func(d: Dictionary) -> void: d["bay"]["resources"]["scrap"] = -3,
		"fractional resource": func(d: Dictionary) -> void: d["bay"]["resources"]["rope"] = 1.5,
		"missing resource": func(d: Dictionary) -> void: d["bay"]["resources"].erase("brass"),
		"unearned scrip": func(d: Dictionary) -> void: d["bay"]["scrip"] = 50,
		"pieces not array": func(d: Dictionary) -> void: d["bay"]["pieces"] = {},
		"peaceful not bool": func(d: Dictionary) -> void: d["settings"]["peaceful_harbour"] = 1,
	}
	for label in bad_cases:
		var d: Dictionary = JSON.parse_string(JSON.stringify(s.record()))
		(bad_cases[label] as Callable).call(d)
		var probe := BaySave.new()
		check(not probe.restore(d), "Bay save rejects %s" % label)
		check(probe.scrip == 0 and probe.tier == "derelict_cove", "Rejected save (%s) leaves the target untouched" % label)
	var earned: Dictionary = JSON.parse_string(JSON.stringify(s.record()))
	earned["bay"]["trade_income"] = 80
	earned["bay"]["scrip"] = 50
	check(BaySave.new().restore(earned), "Scrip backed by visitor trade income is accepted")
	check(not BaySave.new().restore("not a dictionary"), "Non-dictionary payload is rejected")
	# File round trip with atomic rename, plus protection of a rejected file.
	var path := "user://reusable-tech-%d.json" % OS.get_process_id()
	check(s.save_file(path) == OK and not FileAccess.file_exists(path + ".pending"), "Bay save writes atomically")
	var loaded := BaySave.new()
	check(loaded.load_file(path) == "ok", "Bay save loads back from disk")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"format\": \"slipway-bay\", \"version\": 1, \"clock\": \"nope\"}")
	f.close()
	check(BaySave.new().load_file(path) == "rejected", "Corrupt bay save is reported as rejected")
	check(BaySave.new().load_file("user://does-not-exist-%d.json" % OS.get_process_id()) == "missing", "Absent bay save is reported as missing")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_carrier_deck() -> void:
	var c := Leviathan.new()
	var deck_point := c.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.0, 10.0))
	check(c.is_on_deck(deck_point), "Point on the 176 m flight deck is on deck")
	var before := c.pos
	c.tick(1.0)
	check(c.pos.distance_to(before) > 5.0, "Carrier cruises under way")
	var carried := c.carry_point(deck_point)
	check(carried.distance_to(deck_point) > 1.0, "Deck carries a parked craft with the ship")

func test_bay_surfaces() -> void:
	check(FirstLightBay.walkable_floor(FirstLightBay.FOOT_SPAWN) > 0.9, "Foot spawn stands on the wharf")
	check(FirstLightBay.walkable_floor(FirstLightBay.MOORING) < -100.0, "Mooring point is open water, not deck")
	var ashore := FirstLightBay.nearest_step_ashore(FirstLightBay.MOORING)
	check(not ashore.is_empty() and float(ashore["distance"]) < 12.0, "Moored seaplane can step ashore onto the T-head")
	check(FirstLightBay.nearest_step_ashore(FirstLightBay.CENTER + Vector3(0, 0.9, -200)).is_empty(), "Open sea is too far to step ashore")
	check(Slipway.walkable_floor_y(Slipway.TAVERN_BALCONY_POS, 1.0) > 4.0, "Living Slipway balcony remains walkable")
	check(Blackwater.walkable_cave_floor_y(Blackwater.BRUNO_DOCK_POS, 1.2) > 1.0, "Blackwater cave docks remain walkable")

func test_kept_combat_rigging_and_shaders() -> void:
	var rig := Rigging.new()
	check(rig.restore(rig.record()), "Rigging logistics state round-trips")
	var combat := CombatHarpoon.new()
	check(combat.actors.size() >= 4, "Corsair & convoy combat actors initialise")
	combat.tick(0.1, Biomes.DEADMANS_ARCH + Vector3(0.0, 90.0, 0.0), false)
	check(is_equal_approx(SkyFortress.new().boss_hp_fraction(), 1.0), "Sky fortress boss state initialises cleanly")
	for sh_path in [
		"res://game/dawn_sky.gdshader",
		"res://game/mint_water.gdshader",
		"res://game/cloud_bank.gdshader",
		"res://game/shaders/npr_toon.gdshader",
		"res://game/shaders/npr_outline.gdshader",
		"res://game/shaders/cloud_impostor.gdshader",
		"res://game/shaders/hull_wake.gdshader",
		"res://game/shaders/spray_foam.gdshader",
		"res://game/shaders/god_rays.gdshader",
		"res://game/terrain/kiln_rock.gdshader",
		"res://game/terrain/cel_basalt.gdshader",
		"res://game/terrain/weathered_timber.gdshader",
		"res://game/terrain/weathered_metal.gdshader",
		"res://game/terrain/stitched_silk.gdshader",
		"res://game/terrain/volumetric_cone.gdshader",
	]:
		var sh: Shader = load(sh_path)
		check(sh != null and not sh.code.is_empty(), "Shader loads cleanly: " + sh_path)
