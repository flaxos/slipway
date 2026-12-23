extends Node3D

const ShoreContact = preload("res://game/shore_contact.gd")
var shore: ShoreContact
var check_restored_position := false
var contact_notice := 0.0
const Escort = preload("res://game/kettle_escort.gd")
var escort_view := preload("res://game/kettle_escort_view.gd").new()
var warned_escort := false
const Passage = preload("res://game/crown_passage.gd")
var cormorant := preload("res://game/cormorant_view.gd").new()
var carrier_chart := false
var mast_target := Passage.WREN
const Service = preload("res://game/grotto_service.gd")
var rescue_view := preload("res://game/grotto_rescue_view.gd").new()
var board_view := preload("res://game/harbour_board.gd").new()
var board_mode := ""
var albatross_model: Node3D
var moth_model: Node3D
var sovereign_model: Node3D
var gannet_model: Node3D
const Region = preload("res://game/region.gd")
var basin := preload("res://game/bellwater.gd").new()
var chart_basin := false
var chart_kiln := false
var chart_south := false
var chart_home := false
const Survey = preload("res://game/outer_survey.gd")
var far_lantern := preload("res://game/far_lantern.gd").new()
const Shift = preload("res://game/kiln_chapter.gd")
const Kiln = preload("res://game/kiln_recovery.gd")
var kiln_bay := preload("res://game/kiln_bay.gd").new()
var region_dressing := preload("res://game/region_dressing.gd").new()
const Flight = preload("res://game/flight.gd")
const SkyClock = preload("res://game/sky_clock.gd")
var sky_clock = SkyClock.new()
var sky_env: Environment
var sunlight: DirectionalLight3D
var lamps: Array[OmniLight3D] = []
var last_sky_sample := -100.0
var _last_biome_pos := Vector3(99999.0, 0.0, 99999.0)
var _current_biome: Dictionary = Biomes.PROFILES[Biomes.SUNBREAK]

const Salvage = preload("res://game/lanterns.gd")
const LagoonAudio = preload("res://game/lagoon_audio.gd")
const Career = preload("res://game/career.gd")
const Charter = preload("res://game/charter.gd")
const Workshop = preload("res://game/workshop.gd")
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
const BlinkBreach = preload("res://game/blink_breach.gd")
const Orlov = preload("res://game/orlov_chapter.gd")
const Clipper = preload("res://game/clipper_fleet.gd")
const Regatta = preload("res://game/regatta.gd")
const Outpost = preload("res://game/outpost_charter.gd")
const CrownBases = preload("res://game/crown_bases.gd")
const Biomes = preload("res://game/biomes.gd")
const GrandRegions = preload("res://game/grand_regions.gd")
const Rigging = preload("res://game/rigging.gd")
const RiggingView = preload("res://game/rigging_view.gd")
const RiggingHud = preload("res://game/rigging_hud.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const LeviathanView = preload("res://game/leviathan_view.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const CombatHarpoon = preload("res://game/combat_harpoon.gd")
const CombatView = preload("res://game/combat_view.gd")
const LivingWorld = preload("res://game/living_world.gd")
const WorldEconomy = preload("res://game/world_economy.gd")
const SkyFortress = preload("res://game/sky_fortress.gd")
const SkyFortressView = preload("res://game/sky_fortress_view.gd")
const ControlSettings = preload("res://game/control_settings.gd")
const SettingsPanel = preload("res://game/settings_panel.gd")
const RigGround = preload("res://game/rig_ground.gd")
const Lifelines = preload("res://game/lifelines.gd")
const LifelinesView = preload("res://game/lifelines_view.gd")
const SalvageHoist = preload("res://game/salvage_hoist.gd")
const SalvageHoistView = preload("res://game/salvage_hoist_view.gd")
const TowGlider = preload("res://game/tow_glider.gd")
const TowGliderView = preload("res://game/tow_glider_view.gd")
const LivingHarbour = preload("res://game/living_harbour.gd")
const LivingHarbourView = preload("res://game/living_harbour_view.gd")
const SmugglerRun = preload("res://game/smuggler_run.gd")
const SmugglerCoveView = preload("res://game/smuggler_cove_view.gd")
const ChartTable = preload("res://game/chart_table.gd")
const Palette = preload("res://game/palette.gd")
const CREAM := Palette.SAIL
const RED := Palette.VERMILION
const GOLD := Palette.LANTERN
var sim = Flight.new()
var career = Career.new()
var no_save := false
var dirty_clock := 0.0
var held_actions: Dictionary = {}
var save_path := Career.SAVE
var flash_time := 0.0
var flash_text := ""
var notice: Label
var blink_shoal: Node3D
var grotto_buildings := preload("res://game/grotto_buildings.gd").new()
var pod_mesh: Node3D
var rope: MeshInstance3D
var rope_material: StandardMaterial3D
var rope_mesh := ImmediateMesh.new()
var mast_lamps: Array[OmniLight3D] = []
var mast_lenses: Array[StandardMaterial3D] = []
var mechanic: Node3D
const VISITOR_BERTH := Career.GROTTO + Vector3(-40, 0, -2)
var visitor: Node3D
var audio_cues := LagoonAudio.new()
var winch_timer := 0.0
const OceanSwell = preload("res://game/ocean_swell.gd")
const CockpitHud = preload("res://game/cockpit_hud.gd")
const RadioCard = preload("res://game/radio_card.gd")
var cockpit_hud := CockpitHud.new()
var chart_view := ChartTable.new()
var breach_view := preload("res://game/blink_breach_view.gd").new()
var wingman_view := preload("res://game/wingman_view.gd").new()
var port_orlov := preload("res://game/port_orlov.gd").new()
var corsair_view := preload("res://game/corsair_view.gd").new()
var bent_prop_view := preload("res://game/bent_prop_view.gd").new()
var regatta_view := preload("res://game/regatta_view.gd").new()
var outpost_view := preload("res://game/outpost_charter_view.gd").new()
var bases_view := preload("res://game/crown_bases_view.gd").new()
var grand_regions := GrandRegions.new()
var rigging_view := RiggingView.new()
var rigging_hud := RiggingHud.new()
var leviathan_view := LeviathanView.new()
var pilot_walk := PilotWalk.new()
var combat_view := CombatView.new()
var living_world := LivingWorld.new()
var sky_fortress_view := SkyFortressView.new()
var control_settings := ControlSettings.new()
var settings_panel := SettingsPanel.new()
var settings_path := ControlSettings.DEFAULT_PATH
var settings_open := false
var _live_mouse_pitch := 0.0
var _live_mouse_turn := 0.0
var lifelines_view := LifelinesView.new()
var salvage_hoist_view := SalvageHoistView.new()
var tow_glider_view := TowGliderView.new()
var living_harbour_view := LivingHarbourView.new()
var smuggler_cove_view := SmugglerCoveView.new()
var hull_oil_smoke: CPUParticles3D
var wing_salvage_davit: Node3D
var wing_salvage_pod: Node3D
var diesel_soot_left: CPUParticles3D
var diesel_soot_right: CPUParticles3D
var step_fan_left: Node3D
var step_fan_right: Node3D
var wing_ribbon_mesh := ImmediateMesh.new()
var wing_ribbon_mi: MeshInstance3D
var _ribbon_pts_l: Array[Vector3] = []
var _ribbon_pts_r: Array[Vector3] = []
var _prop_blur_discs: Array[MeshInstance3D] = []
var _cam_roll_lag := 0.0
var _splash_squat := 0.0
var _soot_burst_timer := 0.0
var glide_thermals: Array[String] = []
var rig_ground: Dictionary = {}
var carrier_turret_mode := false
var carrier_turret_yaw := 0.0
var carrier_turret_pitch := 0.08
var carrier_turret_cd := 0.0
var rigging_mode := false
var rigging_kind := "pontoon"
var rigging_cursor := Vector3.ZERO
var _last_placed_rig_id := ""
var rain_particles: CPUParticles3D
var chart_pin_id := ""
var chart_pin_pos := Vector3.ZERO
var chart_pin_name := ""
var _last_active_target := Vector3.ZERO
var _opening_greeted := false
var _kiln_ferry_announced := false
var _kiln_visit_zone := false
var _kiln_cold_hailed := false
var _breach_warned_cycle := -1
var _breach_active_announced := -1
var _orlov_welcomed := false
var pending_ui_keys: Array[int] = []
var handoff_cooldown := 0.0
var cam_shake := 0.0
var landing_badge_time := 0.0
var landing_badge_text := ""
var landing_badge_heavy := false
var cloud_mat: ShaderMaterial
var step_spray_left: CPUParticles3D
var step_spray_right: CPUParticles3D
var wing_vapor_left: CPUParticles3D
var wing_vapor_right: CPUParticles3D
var target_ring: Node3D
var target_ring_outer: MeshInstance3D
var target_ring_inner: MeshInstance3D
var target_ring_mat: StandardMaterial3D
var target_ring_inner_mat: StandardMaterial3D
var world_signs: Array[Dictionary] = []
var guide: Label3D
var plane: Node3D
var propellers: Array[Node3D] = []
var sovereign_propellers: Array[Node3D] = []
var gannet_propellers: Array[Node3D] = []
var cam: Camera3D
var hud: Label
var control_hint: Label
var _visual_outfit_token := ""
const PLANE_KEYS := "W/S Throttle  ↑/↓ Pitch  A/D Turn  F Interact  I Rigging  N Cable  J Board  M Chart  Tab Workshop  R Tow  C Postcard"
const AIRSHIP_KEYS := "W/S Ahead/Astern   ↑/↓ Ballast   A/D Rudder   U Moor/Cast off   L Launch   M Mast   C Postcard"
var cue: Label
var marker: Node3D
var wake: Node3D
var spray: CPUParticles3D
var touchdown: CPUParticles3D
var exhaust: CPUParticles3D
var welcome_lamp: Node3D
var demo := false
var demo_time := 0.0
var postcard := false
var hud_panel: PanelContainer
var sea_mat: ShaderMaterial

func _ready() -> void:
	shore = ShoreContact.new(get_world_3d())
	make_world()
	make_plane()
	make_wake()
	make_hud()
	make_ports()
	escort_view.name = "LastLightEscort"
	add_child(escort_view)
	rescue_view.name = "NightWatch"
	add_child(rescue_view)
	add_child(region_dressing)
	basin.name = "Bellwater"
	add_child(basin)
	far_lantern.name = "FarLantern"
	add_child(far_lantern)
	kiln_bay.name = "KilnBay"
	add_child(kiln_bay)
	port_orlov.name = "PortOrlov"
	add_child(port_orlov)
	breach_view.name = "BlinkBreach"
	add_child(breach_view)
	wingman_view.name = "WingmanEscort"
	add_child(wingman_view)
	corsair_view.name = "CorsairRival"
	add_child(corsair_view)
	bent_prop_view.name = "BentPropAndBuoy"
	add_child(bent_prop_view)
	regatta_view.name = "VerdigrisRegatta"
	add_child(regatta_view)
	outpost_view.name = "WayfarerAndCharter"
	add_child(outpost_view)
	bases_view.name = "CrownBasesAndCaves"
	add_child(bases_view)
	grand_regions.name = "GrandArchipelago"
	add_child(grand_regions)
	grand_regions.setup(cloud_mat)
	rigging_view.name = "AerialRigging"
	add_child(rigging_view)
	leviathan_view.name = "LeviathanCarrier"
	add_child(leviathan_view)
	pilot_walk.name = "PilotWalk"
	add_child(pilot_walk)
	combat_view.name = "CombatAndPirates"
	add_child(combat_view)
	living_world.name = "LivingWorld"
	add_child(living_world)
	sky_fortress_view.name = "SkyFortressIronhook"
	add_child(sky_fortress_view)
	lifelines_view.name = "Lifelines"
	add_child(lifelines_view)
	salvage_hoist_view.name = "SalvageHoist"
	add_child(salvage_hoist_view)
	tow_glider_view.name = "TowGlider"
	add_child(tow_glider_view)
	living_harbour_view.name = "LivingHarbour"
	add_child(living_harbour_view)
	smuggler_cove_view.name = "SmugglerCoveAndCave"
	add_child(smuggler_cove_view)
	smuggler_cove_view.setup(cloud_mat)
	_attach_plane_salvage_and_wear()
	add_child(audio_cues)
	demo = "--demo" in OS.get_cmdline_user_args()
	no_save = no_save or demo or "--no-save" in OS.get_cmdline_user_args() or "--capture" in OS.get_cmdline_user_args()
	if not no_save:
		control_settings.load_file(settings_path)
	settings_panel.sync_from(control_settings)
	var preview_kiln := "--kiln-preview" in OS.get_cmdline_user_args()
	var preview_survey := "--survey-preview" in OS.get_cmdline_user_args()
	var preview_return := "--return-ferry-preview" in OS.get_cmdline_user_args()
	var preview_evening := "--kiln-evening-preview" in OS.get_cmdline_user_args()
	var preview_breach := "--breach-preview" in OS.get_cmdline_user_args()
	var preview_orlov := "--orlov-preview" in OS.get_cmdline_user_args()
	var preview_clipper := "--clipper-preview" in OS.get_cmdline_user_args()
	var preview_regatta := "--regatta-preview" in OS.get_cmdline_user_args()
	var preview_outpost := "--outpost-preview" in OS.get_cmdline_user_args()
	var preview_crown_bases := "--crown-bases-preview" in OS.get_cmdline_user_args()
	var preview_grand_world := "--grand-world-preview" in OS.get_cmdline_user_args()
	var preview_rigging := "--rigging-preview" in OS.get_cmdline_user_args()
	var preview_carrier := "--carrier-preview" in OS.get_cmdline_user_args()
	var preview_pirates := "--pirate-preview" in OS.get_cmdline_user_args()
	var preview_living := "--living-world-preview" in OS.get_cmdline_user_args()
	var preview_siege := "--siege-preview" in OS.get_cmdline_user_args()
	var preview_lifelines := "--lifelines-preview" in OS.get_cmdline_user_args()
	var preview_contraptions := "--contraptions-preview" in OS.get_cmdline_user_args()
	var preview_awakened := "--awakened-archipelago-preview" in OS.get_cmdline_user_args()
	var preview_tug := "--tug-preview" in OS.get_cmdline_user_args()
	var preview_fleet := "--fleet-preview" in OS.get_cmdline_user_args() or preview_return or preview_evening or preview_breach or preview_orlov or preview_clipper or preview_regatta or preview_outpost or preview_crown_bases or preview_grand_world or preview_rigging or preview_carrier or preview_pirates or preview_living or preview_siege or preview_lifelines or preview_contraptions or preview_awakened or preview_tug
	if "--escort-preview" in OS.get_cmdline_user_args() or preview_survey or preview_kiln or preview_fleet:
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lift_working = true
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.service.accept(Service.Route.LEE)
		career.service.bring_home()
		career.passage.owned = true
		career.passage.caught_underway = true
		career.passage.delivered_to_wren = true
		career.passage.berth = Passage.WREN
		career.passage.pos = Passage.WREN_POS
		career.passage.yaw = Passage.WREN_YAW
		career.clock = 223.0
		sim.pos = Service.STAFF_SLIP
		sim.yaw = -2.05
		if preview_survey or preview_kiln or preview_fleet:
			career.escort.accept(Escort.Route.LEE)
			career.escort.traveled = career.escort.route_length()
			career.escort.truce_seen = true
			career.escort.stage = Escort.Stage.SAFE_RETURN
			career.escort.debrief()
			career.clock = 170.0
			if preview_kiln or preview_fleet:
				career.survey.home_watch = Survey.Crew.IONA
				career.clock = 199.0
				sim.yaw = 1.02
				if preview_fleet:
					career.clock = 216.0 if preview_evening else 165.0
					career.kiln.start()
					career.kiln.deliver(career.clock - Kiln.REBUILD_SECONDS - 1.0)
					if preview_evening:
						career.scrip = 340
					if preview_breach:
						career.clock = 1112.0  # stormy afternoon: passing squall + active Glassbell Guyot Blink-Island breach!
						career.kiln.deliver(1050.0)
						career.scrip = 420
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						sim.pos = Career.GROTTO + Vector3(-16.0, 0.0, 14.0)
						sim.yaw = -0.68
					if preview_orlov:
						career.clock = 212.0  # bright sunlit afternoon at Port Orlov NW citadel!
						career.kiln.deliver(150.0)
						career.scrip = 520
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.orlov.visited = true
						career.passage.berth = Passage.ORLOV
						career.passage.pos = Region.ORLOV_MAST
						career.passage.yaw = career.passage.port_heading(Passage.ORLOV)
						sim.pos = Region.ORLOV_SLIP + Vector3(14.0, 0.0, 18.0)
						sim.yaw = -0.58
					if preview_clipper:
						career.clock = 205.0  # golden morning at Wren's Grotto piloting Sovereign-6 Sea Clipper!
						career.kiln.deliver(140.0)
						career.scrip = 680
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.orlov.visited = true
						career.clipper.sovereign_owned = true
						career.clipper.sovereign_active = true
						career.clipper.tomas_hired = true
						sim.pos = Region.LAGOON_BUOY + Vector3(-24.0, 0.0, 18.0)
						sim.yaw = -0.52
					if preview_regatta:
						career.clock = 218.0  # sunlit Verdigris Cup flight in Gannet Mk.II Skimmer!
						career.kiln.deliver(150.0)
						career.scrip = 720
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.orlov.visited = true
						career.clipper.sovereign_owned = true
						career.clipper.tomas_hired = true
						career.regatta.gannet_owned = true
						career.regatta.gannet_active = true
						career.regatta.start_race("lagoon_sprint")
						sim.pos = Vector3(0.0, 24.0, -145.0)
						sim.yaw = 0.0
						sim.wet = false
						sim.has_flown = true
						sim.speed = 64.0
						sim.throttle = 0.85
					if preview_outpost:
						career.clock = 212.0  # sunlit deep-water staging alongside Wayfarer Mobile Outpost + CSS Ironwake overhead!
						career.kiln.deliver(150.0)
						career.scrip = 850
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.orlov.visited = true
						career.clipper.sovereign_owned = true
						career.clipper.tomas_hired = true
						career.regatta.gannet_owned = true
						career.outpost.owned = true
						career.outpost.derrick_built = true
						career.outpost.anchor_id = "orlov_shelf"
						sim.pos = Outpost.anchor_pos("orlov_shelf") + Vector3(14.0, 0.0, 8.0)
						sim.yaw = -0.62
					if preview_crown_bases:
						career.clock = 216.0  # sunlit afternoon approaching Kiln Crown Hilltop Airfield & Kiln NW Mesa Base!
						career.kiln.deliver(150.0)
						career.scrip = 880
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.orlov.visited = true
						career.bases.build_tier("kiln_nw_mesa", "pad", career.balance(), true)
						career.bases.express_dest = "kiln_crown_af"
						sim.pos = Vector3(1065.0, 134.0, -530.0)
						sim.yaw = PI * 0.5
						sim.wet = false
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 44.0
						sim.throttle = 0.56
					if preview_grand_world:
						career.clock = 215.0  # golden sunlit approach to Solstice Thermal Balloon Sky-Hub over Caldera Hot Springs!
						career.kiln.deliver(150.0)
						career.scrip = 1200
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.orlov.visited = true
						sim.pos = Vector3(2760.0, 304.0, -520.0)
						sim.yaw = PI * 0.5
						sim.wet = false
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 38.0
						sim.throttle = 0.48
					if preview_rigging:
						career.clock = 214.0  # Sulfur Basin Hot Spring ready for hands-on Aerial Rigging & Balloon Building!
						career.kiln.deliver(150.0)
						career.scrip = 1400
						career.lifelines.spools = 4
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						var r1: Dictionary = career.rigging.place_module("pontoon", Biomes.SULFUR_SPRING + Vector3(-55.0, 0.9, 45.0), career.balance())
						var r2: Dictionary = career.rigging.place_module("pulley", Vector3(2282.0, 14.83, -993.0), career.balance())  # seated on the basin rock face
						var r3: Dictionary = career.rigging.place_module("balloon", Biomes.SULFUR_SPRING + Vector3(0.0, 32.0, 0.0), career.balance())
						career.rigging.link_nodes(str(r1.get("id", "")), str(r2.get("id", "")))
						career.rigging.link_nodes(str(r2.get("id", "")), str(r3.get("id", "")))
						for _k in 24:
							career.rigging.tick(0.25)
						sim.pos = Biomes.SULFUR_SPRING + Vector3(-110.0, 120.0, 145.0)
						sim.yaw = 0.58
						sim.wet = false
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 32.0
						sim.throttle = 0.40
					if preview_carrier:
						career.clock = 216.0  # sunlit approach astern of 310 m cruising Carrier Airship CSS Sovereign Dawn!
						career.kiln.deliver(150.0)
						career.scrip = 1350
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.leviathan.pos = Vector3(680.0, 265.0, -780.0)
						career.leviathan.yaw = PI * 0.5
						sim.pos = career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 9.0, 155.0))
						sim.yaw = career.leviathan.yaw
						sim.wet = false
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 34.0
						sim.throttle = 0.42
					if preview_pirates:
						career.clock = 216.0  # Red-Arch Pirate Reef dogfight & multi-purpose Harpoon showcase!
						career.kiln.deliver(150.0)
						career.scrip = 1400
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.combat.hire_gunner(career.balance())
						sim.pos = Biomes.DEADMANS_ARCH + Vector3(240.0, 118.0, 40.0)
						sim.yaw = -PI * 0.5
						sim.wet = false
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 46.0
						sim.throttle = 0.68
					if preview_living:
						career.clock = 214.0  # Living Archipelago showcase: weathered 310 m Carrier, Flak Turret Rigging & Trade!
						career.kiln.deliver(150.0)
						career.scrip = 1600
						career.lifelines.spools = 4
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.combat.hire_gunner(career.balance())
						var p1: Dictionary = career.rigging.place_module("pontoon", Biomes.SULFUR_SPRING + Vector3(-55.0, 0.9, 45.0), career.balance())
						var p2: Dictionary = career.rigging.place_module("turret", Biomes.SULFUR_SPRING + Vector3(45.0, 1.2, 20.0), career.balance())
						var p3: Dictionary = career.rigging.place_module("balloon", Biomes.SULFUR_SPRING + Vector3(0.0, 30.0, 0.0), career.balance())
						career.rigging.link_nodes(str(p1.get("id", "")), str(p2.get("id", "")))
						career.rigging.link_nodes(str(p2.get("id", "")), str(p3.get("id", "")))
						for _j in 24:
							career.rigging.tick(0.25)
						career.leviathan.pos = Vector3(2520.0, 265.0, -760.0)
						career.leviathan.yaw = 0.65
						sim.pos = career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, 18.0))
						sim.yaw = career.leviathan.yaw
						sim.wet = false
						sim.on_deck = true
						sim.has_flown = true
						sim.speed = 0.0
						sim.throttle = 0.0
					if preview_lifelines:
						career.clock = 214.0  # Lifelines showcase: Kiln Bay stranded, rings glowing, two spools aboard
						career.kiln.deliver(150.0)
						career.scrip = 600
						career.lifelines.spools = 2
						sim.pos = Vector3(890.0, 70.0, -300.0)
						sim.yaw = 2.2
						sim.wet = false
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 34.0
						sim.throttle = 0.5
					if preview_contraptions:
						career.clock = 216.0  # Phase L2 Playable Contraptions showcase at Sulfur Basin
						career.kiln.deliver(150.0)
						career.scrip = 1800
						career.lifelines.spools = 4
						var cp1: Dictionary = career.rigging.place_module("pontoon", Vector3(2185.0, 0.9, -1055.0), career.balance())
						var cp2: Dictionary = career.rigging.place_module("lift", Vector3(2320.0, 329.62, -909.0), career.balance())
						career.rigging.link_nodes(str(cp1.get("id", "")), str(cp2.get("id", "")))
						var cb: Dictionary = career.rigging.place_module("balloon", Vector3(2220.0, 38.0, -1085.0), career.balance())
						career.rigging.link_nodes(str(cp1.get("id", "")), str(cb.get("id", "")))
						var cbn: Dictionary = career.rigging.node_by_id(str(cb.get("id", "")))
						if not cbn.is_empty():
							cbn["inflation"] = 1.0
						var cwm: Dictionary = career.rigging.place_module("windmill", Vector3(2345.0, 337.78, -895.0), career.balance())
						career.rigging.link_nodes(str(cp2.get("id", "")), str(cwm.get("id", "")))
						sim.pos = Vector3(2192.0, 0.9, -1042.0)
						sim.yaw = -0.6
						sim.wet = true
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 0.0
						sim.throttle = 0.0
					if preview_awakened:
						career.clock = 216.0  # Phase L3 Cascading 4-Biome Lifelines showcase (4/6 live, barges running, Drydock unlocked!)
						career.kiln.deliver(150.0)
						career.scrip = 2600
						career.lifelines.spools = 4
						# Restore Kiln, Wren, Far Lantern & Deadman's Arch with real grounded rigs!
						var ak1: Dictionary = career.rigging.place_module("pontoon", Vector3(959.0, 0.9, -370.0), career.balance())
						var ak2: Dictionary = career.rigging.place_module("pylon", Vector3(1045.0, 24.5, -381.0), career.balance())
						career.rigging.link_nodes(str(ak1.get("id", "")), str(ak2.get("id", "")))
						var aw1: Dictionary = career.rigging.place_module("pontoon", Vector3(123.0, 0.9, -327.0), career.balance())
						var aw2: Dictionary = career.rigging.place_module("lift", Vector3(153.0, 93.0, -393.0), career.balance())
						career.rigging.link_nodes(str(aw1.get("id", "")), str(aw2.get("id", "")))
						var al1: Dictionary = career.rigging.place_module("pontoon", Vector3(-1112.0, 0.9, -539.0), career.balance())
						var al2: Dictionary = career.rigging.place_module("pylon", Vector3(-1157.0, 7.5, -599.0), career.balance())
						var al3: Dictionary = career.rigging.place_module("pylon", Vector3(-1172.0, 4.2, -474.0), career.balance())
						career.rigging.link_nodes(str(al1.get("id", "")), str(al2.get("id", "")))
						career.rigging.link_nodes(str(al1.get("id", "")), str(al3.get("id", "")))
						var aa1: Dictionary = career.rigging.place_module("pylon", Vector3(-3265.0, 289.0, -835.0), career.balance())
						var aa2: Dictionary = career.rigging.place_module("pylon", Vector3(-2925.0, 272.0, -535.0), career.balance())
						career.rigging.link_nodes(str(aa1.get("id", "")), str(aa2.get("id", "")))
						career.lifelines.check_restorations(career.rigging)
						career.rigging.place_module("drydock", Vector3(2805.0, 0.9, -430.0), career.balance())
						sim.pos = Vector3(2680.0, 115.0, -380.0)
						sim.yaw = 1.95
						sim.wet = false
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 34.0
						sim.throttle = 0.55
					if preview_tug:
						career.clock = 216.0  # Phase L4 Sky-Tugboat Physics showcase: Glider-Barge hitched approaching Kiln Crown Airfield!
						career.kiln.deliver(150.0)
						career.scrip = 1800
						career.lifelines.spools = 4
						var tb: Dictionary = career.rigging.place_module("balloon", Vector3(1010.0, 38.0, -390.0), career.balance())
						var tbn: Dictionary = career.rigging.node_by_id(str(tb.get("id", "")))
						if not tbn.is_empty():
							tbn["inflation"] = 1.0
						sim.pos = Vector3(920.0, 148.0, -530.0)
						sim.yaw = PI * 0.5
						sim.wet = false
						sim.on_deck = false
						sim.has_flown = true
						sim.speed = 36.0
						sim.throttle = 0.58
						career.tow_glider.accept("kiln_airfield_glider", sim.pos, sim.yaw)
					if preview_siege:
						career.clock = 216.0  # R6 Sky-Dreadnought Boss Siege showcase over terracotta Red-Arch Pirate Reef!
						career.kiln.deliver(150.0)
						career.scrip = 2000
						career.lifelines.spools = 4
						career.fleet.owned_bases.assign([FleetDispatch.GEOTHERMAL, FleetDispatch.RAILWAY, FleetDispatch.SEISMIC])
						career.combat.hire_gunner(career.balance())
						var sp_p1: Dictionary = career.rigging.place_module("pontoon", Biomes.SULFUR_SPRING + Vector3(-55.0, 0.9, 45.0), career.balance())
						var sp_p2: Dictionary = career.rigging.place_module("beacon_mast", Vector3(2320.0, 329.62, -909.0), career.balance())  # basin rim ledge
						career.rigging.link_nodes(str(sp_p1.get("id", "")), str(sp_p2.get("id", "")))
						career.fortress.reset_boss()
						career.leviathan.pos = career.fortress.boss_pos + Vector3(235.0, -18.0, 150.0)
						career.leviathan.yaw = -0.82
						sim.pos = career.leviathan.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y + 1.05, 14.0))
						sim.yaw = career.leviathan.yaw
						sim.wet = false
						sim.on_deck = true
						sim.has_flown = true
						sim.speed = 0.0
						sim.throttle = 0.0
					if preview_return:
						career.service.send_to_kiln(career.clock - Service.TRANSFER_SECONDS)
						career.service.advance_transfer(career.clock)
						sim.pos = Region.KILN_SLIP
						sim.yaw = -PI / 2.0
	elif "--airship-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lift_working = true
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.service.accept(Service.Route.LEE)
		career.service.bring_home()
		career.clock = 224.0
		carrier_chart = true
		sim.pos = career.passage.hook_position() - career.passage.heading() * 17.0 + Vector3.UP * 0.9
		sim.yaw = Passage.CROWN_YAW
		sim.wet = false
		sim.has_flown = true
		sim.speed = 24.0
		sim.throttle = 0.17
	elif "--rescue-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lift_working = true
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.clock = 242.0
		sim.pos = Career.GROTTO + Vector3(-21, 0, 10)
		sim.yaw = -1.08
	elif "--basin-preview" in OS.get_cmdline_user_args():
		no_save = true
		chart_basin = true
		career.leg = Career.Leg.COMPLETE
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.lift_working = true
		career.clock = 218.0
		sim.pos = Region.BASIN_PREVIEW
		sim.speed = 43.0
		sim.throttle = 0.49
		sim.wet = false
		sim.has_flown = true
		sim.yaw = atan2(Region.BELLWATER.x - sim.pos.x, sim.pos.z - Region.BELLWATER.z)
	elif "--lanterns-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.LANTERNS_OFFER
		career.lift_working = true
		career.clock = 184.0
		sim.pos = Career.GROTTO
		sim.yaw = atan2(Career.BLINK.x - sim.pos.x, -(Career.BLINK.z - sim.pos.z))
	elif "--lampwick-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.lift_working = true
		career.dispatch_sent = true
		career.dispatch_paid = true
		sim.pos = Career.GROTTO
		sim.yaw = -0.62
	elif "--harbour-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lift_working = true
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.service.accept(Service.Route.LEE)
		career.service.bring_home()
		career.scrip = 680
		career.clock = 233.0  # 18:15 rich golden-hour sunset & lavender twilight over the Living Harbour!
		sim.pos = Vector3(-1.5, 0.9, 31.0)
		sim.yaw = -0.78
	elif "--smuggler-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.leg = Career.Leg.COMPLETE
		career.lift_working = true
		career.lanterns.custody = Salvage.Custody.DELIVERED
		career.service.accept(Service.Route.LEE)
		career.service.bring_home()
		career.scrip = 720
		career.clock = 152.0  # Crisp sunlit cumulonimbus cloud-sea lighting over southern Sunbreak!
		career.smuggler_run.smuggler_livery_unlocked = true
		career.smuggler_run.smuggler_livery_active = true
		sim.pos = SmugglerRun.CLOUD_LAUNCH_POS
		sim.yaw = SmugglerRun.CLOUD_LAUNCH_YAW
		sim.wet = false
		sim.has_flown = true
		sim.speed = 38.0
		sim.throttle = 0.82
		career.smuggler_run.start_cloud_dive(sim.pos)
	elif "--dusk-preview" in OS.get_cmdline_user_args() or "--night-preview" in OS.get_cmdline_user_args():
		no_save = true
		career.clock = 300.0 if "--night-preview" in OS.get_cmdline_user_args() else 235.0
	elif not no_save:
		load_career()
	sim.apply_tuning(career.workshop.flight_tuning())
	sync_workshop_visuals()
	_kiln_ferry_announced = career.night_shift.ferry_home(career.clock)
	_kiln_visit_zone = career.horizontal_distance(sim.pos, Region.KILN_SLIP) < 320.0
	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 14000.0
	add_child(cam)
	cam.current = true
	var init_fwd := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw))
	cam.position = sim.pos - init_fwd * 18.2 + Vector3(0.0, 6.2, 0.0)
	cam.look_at(sim.pos + init_fwd * 10.0 + Vector3(0.0, 1.0, 0.0))
	audio_cues.setup_spatial_harbour(self, cam)
	postcard = "--postcard" in OS.get_cmdline_user_args()
	hud_panel.visible = not postcard

func mat(tint: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.86
	m.emission_enabled = glow
	m.emission = tint
	m.emission_energy_multiplier = 0.8
	return m

func mesh(parent: Node3D, shape: Mesh, where: Vector3, tint: Color, glow := false) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = shape
	obj.material_override = mat(tint, glow)
	parent.add_child(obj)
	obj.position = where
	return obj

func box(parent: Node3D, size: Vector3, where: Vector3, tint: Color, glow := false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent, shape, where, tint, glow)

func barrel(parent: Node3D, top: float, bottom: float, h: float, p: Vector3, tint: Color, sides := 7) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = h
	shape.radial_segments = sides
	return mesh(parent, shape, p, tint)

func make_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	sky_env = env
	var sky := Sky.new()
	var palette := ShaderMaterial.new()
	palette.shader = preload("res://game/dawn_sky.gdshader")
	palette.set_shader_parameter("upper", Palette.SKY.darkened(0.16))
	palette.set_shader_parameter("lower", Palette.DAWN.darkened(0.07))
	sky.sky_material = palette
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c0d9d8")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	env.fog_light_color = Palette.MIST
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sunlight = sun
	sun.rotation_degrees = Vector3(-25, -34, 0)
	sun.light_color = Color("#ffe2b7")
	sun.light_energy = 0.77
	sun.shadow_enabled = true
	add_child(sun)
	var water := PlaneMesh.new()
	water.size = Vector2(26000, 26000)
	var surface := mesh(self, water, Vector3(0.0, 0.0, -2000.0), Color("#0d5c78"))
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = preload("res://game/mint_water.gdshader")
	surface.material_override = sea_mat
	make_clouds()
	var rng := RandomNumberGenerator.new()
	rng.seed = 447
	var coast := preload("res://game/terrain/archipelago.tscn").instantiate()
	add_child(coast)
	coast.set_water_features(sea_mat)
	var jack_plank := LivingWorld.make_timber_material(Color("#765840"), 0.78)
	var jack_wall := LivingWorld.make_timber_material(Color("#8c6244"), 0.86)
	var jack_roof := LivingWorld.make_timber_material(Color("#5c3d32"), 0.92)
	for i in 18:
		var dp := box(self, Vector3(6.8, 0.34, 1.0), Vector3(-9, 0.78, 15.0 - i * 1.07), Color("#7d6350").lerp(CREAM, rng.randf_range(0,0.18)))
		dp.material_override = jack_plank
	for z in [14.0, 6.0, -3.0]:
		for x in [-12.2,-5.8]:
			barrel(self, 0.19, 0.22, 2.8, Vector3(x, 0.45, z), Color("#624f42")).material_override = jack_roof
	box(self, Vector3(8, 0.6, 10), Vector3(-17, 0.95, 12), Color("#755848")).material_override = jack_plank
	solid_box(Vector3(5.7, 3.4, 7.1), Vector3(-17, 2.65, 12), Color("#bd8962")).material_override = jack_wall
	for i in [-1, 1]:
		var roof := box(self, Vector3(3.85, 0.28, 8), Vector3(-17 + i * 1.67, 4.86, 12), Color("#68453e"))
		roof.rotation.z = -float(i) * 0.38
		roof.material_override = jack_roof
	box(self, Vector3(0.07, 1.02, 1.7), Vector3(-14.13, 3.11, 12), GOLD, true)
	box(self, Vector3(0.11, 1.08, 0.09), Vector3(-14.10, 3.11, 12), Color("#3c2a1e")).material_override = jack_roof
	box(self, Vector3(0.11, 0.09, 1.76), Vector3(-14.10, 3.11, 12), Color("#3c2a1e")).material_override = jack_roof
	box(self, Vector3(1.5, 1, 0.08), Vector3(-17, 3.1, 8.42), GOLD, true)
	box(self, Vector3(0.09, 1.06, 0.11), Vector3(-17, 3.1, 8.39), Color("#3c2a1e")).material_override = jack_roof
	box(self, Vector3(1.56, 0.09, 0.11), Vector3(-17, 3.1, 8.39), Color("#3c2a1e")).material_override = jack_roof
	dress_dock()
	var signpost := place_sign(Vector3(-16.8, 6.12, 12), "BARNACLE JACK’S")
	signpost.font_size = 54
	signpost.pixel_size = 0.016
	marker = Node3D.new()
	marker.position = Vector3(0, 0, -185)
	add_child(marker)
	barrel(marker, 1.4, 1.8, 1.2, Vector3.UP * 0.55, RED)
	barrel(marker, 0.11, 0.18, 9, Vector3.UP * 5, CREAM)
	box(marker, Vector3(0.9, 0.75, 0.9), Vector3.UP * 9.6, GOLD, true)

func make_clouds() -> void:
	# Billowing painterly cumulonimbus banks ringing the outer archipelago sky.
	cloud_mat = ShaderMaterial.new()
	cloud_mat.shader = preload("res://game/cloud_bank.gdshader")
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = 16
	shape.rings = 8
	var banks := [
		[Vector3(-360, 148, -680), 1.15],
		[Vector3(45, 182, -790), 1.35],
		[Vector3(420, 155, -720), 1.20],
		[Vector3(-840, 195, -560), 1.45],
		[Vector3(960, 210, -540), 1.40],
		[Vector3(-420, 225, -1820), 1.65],
		[Vector3(310, 190, -1620), 1.50],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for spec in banks:
		var origin: Vector3 = spec[0]
		var s: float = spec[1]
		var group := Node3D.new()
		group.position = origin
		add_child(group)
		# Flat base shelf + rising rounded cumulus domes
		for i in 7:
			var t := (float(i) - 3.0) / 3.0
			var puff := MeshInstance3D.new()
			puff.mesh = shape
			puff.material_override = cloud_mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var dome := 1.0 - t * t * 0.65
			puff.position = Vector3(t * 98.0 * s, dome * 18.0 * s + rng.randf_range(-4.0, 5.0), rng.randf_range(-16.0, 16.0) * s)
			puff.scale = Vector3((28.0 + dome * 24.0) * s, (10.0 + dome * 19.0) * s, (22.0 + dome * 14.0) * s)
			group.add_child(puff)
		for i in 3:
			var turret := MeshInstance3D.new()
			turret.mesh = shape
			turret.material_override = cloud_mat
			turret.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			turret.position = Vector3((float(i) - 1.0) * 34.0 * s, (28.0 + (1.0 - absf(float(i) - 1.0)) * 12.0) * s, rng.randf_range(-8.0, 8.0))
			turret.scale = Vector3((20.0 + (1 - abs(i - 1)) * 8.0) * s, (16.0 + (1 - abs(i - 1)) * 9.0) * s, 18.0 * s)
			group.add_child(turret)

func make_pine(where: Vector3, height: float) -> void:
	barrel(self, height * 0.045, height * 0.07, height * 0.54, where + Vector3.UP * height * 0.24, Palette.TIMBER)
	for i in 3:
		var h := float(i)
		barrel(self, 0.0, height * (0.29 - h * 0.064), height * 0.50, where + Vector3.UP * height * (0.42 + 0.21 * h), Palette.BASALT.lerp(Palette.SAGE, 0.30 + 0.21 * h), 6)

func dress_dock() -> void:
	for p in [Vector3(-6.0, 0.9, 11), Vector3(-12.0, 0.9, -1.8), Vector3(-13.2, 1.12, 8.2)]:
		barrel(self, 0.08, 0.09, 2.35, p + Vector3.UP * 1.15, Palette.INK)
		box(self, Vector3(0.29, 0.41, 0.29), p + Vector3.UP * 2.30, GOLD, true)
		box(self, Vector3(0.4, 0.055, 0.4), p + Vector3.UP * 2.54, Palette.INK)
		var glow := OmniLight3D.new()
		glow.light_color = GOLD
		glow.light_energy = 0.9
		glow.omni_range = 4.5
		add_child(glow)
		lamps.append(glow)
		glow.position = p + Vector3.UP * 2.18
	for i in 4:
		var crate := box(self, Vector3(0.70, 0.61, 0.64), Vector3(-11.1 - (i % 2) * 0.75, 1.25 + (i / 2) * 0.60, 11.35), Palette.TIMBER.lerp(CREAM, 0.20 + 0.14 * i))
		crate.rotation.y = float(i) * 0.06
	# Painted roof seam and lookout pennants repeat the aircraft’s vermilion.
	box(self, Vector3(0.17, 0.14, 8.1), Vector3(-17, 5.57, 12), RED)
	for i in 6:
		var banner := box(self, Vector3(0.45, 0.29, 0.035), Vector3(-15.1 + float(i) * 0.64, 3.74 - sin(float(i) * 0.63) * 0.36, 8.21), [RED, CREAM, Palette.SAGE][i % 3])
		banner.rotation.z = 0.08 * sin(float(i))

var _puff_tex: GradientTexture2D

func _get_puff_texture() -> GradientTexture2D:
	if _puff_tex != null:
		return _puff_tex
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(1, 1, 1, 0.92))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.45, Color(1, 1, 1, 0.55))
	_puff_tex = GradientTexture2D.new()
	_puff_tex.width = 32
	_puff_tex.height = 32
	_puff_tex.fill = GradientTexture2D.FILL_RADIAL
	_puff_tex.fill_from = Vector2(0.5, 0.5)
	_puff_tex.fill_to = Vector2(1.0, 0.5)
	_puff_tex.gradient = grad
	return _puff_tex

func make_wake() -> void:
	wake = Node3D.new()
	add_child(wake)
	var foam_tex := _get_puff_texture()
	for i in 16:
		var offset := float(i) + 1.0
		var fade := 1.0 - smoothstep(1.0, 17.0, offset)
		for side in [-1.0, 1.0]:
			var quad := QuadMesh.new()
			quad.size = Vector2(0.85 + offset * 0.16, 1.55 + offset * 0.24)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_texture = foam_tex
			m.albedo_color = Color("#e3f3e8", 0.56 * fade).lerp(Color("#8cc8bc", 0.16 * fade), offset / 16.0)
			var patch := MeshInstance3D.new()
			patch.mesh = quad
			patch.material_override = m
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.position = Vector3(side * (0.48 + offset * 0.24), 0.06, 2.2 + offset * 0.95)
			patch.rotation = Vector3(-PI * 0.5, side * 0.24, 0.0)
			wake.add_child(patch)

	spray = flight_particles(self, 46, 0.52, Vector3(0, 0.45, 1), Color("#edf6f0"), false, 0.55)
	touchdown = flight_particles(self, 68, 0.78, Vector3.UP, Color("#f4f8f2"), true, 0.72)
	exhaust = flight_particles(plane, 48, 0.58, Vector3(0, -0.15, 1), Color("#eef3ec"), false, 0.68)
	exhaust.position = Vector3(0, 1.48, 0.45)
	step_spray_left = flight_particles(self, 36, 0.46, Vector3(-0.68, 0.34, 1.0), Color("#f2faf4"), false, 0.58)
	step_spray_right = flight_particles(self, 36, 0.46, Vector3(0.68, 0.34, 1.0), Color("#f2faf4"), false, 0.58)
	wing_vapor_left = flight_particles(plane, 36, 0.62, Vector3(0, 0, 1), Color("#f8fbf8"), false, 0.36)
	wing_vapor_right = flight_particles(plane, 36, 0.62, Vector3(0, 0, 1), Color("#f8fbf8"), false, 0.36)
	for v in [wing_vapor_left, wing_vapor_right]:
		v.local_coords = false
		v.spread = 3.0
		v.gravity = Vector3.ZERO
		v.initial_velocity_min = 1.5
		v.initial_velocity_max = 3.2
		v.emission_box_extents = Vector3(0.08, 0.05, 0.08)
	wing_vapor_left.position = Vector3(-6.75, 1.33, -0.35)
	wing_vapor_right.position = Vector3(6.75, 1.33, -0.35)
	_make_rain()

func _make_rain() -> void:
	rain_particles = CPUParticles3D.new()
	rain_particles.amount = 340
	rain_particles.process_mode = Node.PROCESS_MODE_ALWAYS
	rain_particles.lifetime = 0.62
	rain_particles.emitting = false
	rain_particles.direction = Vector3(0.32, -1.0, 0.16)
	rain_particles.spread = 3.5
	rain_particles.gravity = Vector3.ZERO
	rain_particles.initial_velocity_min = 28.0
	rain_particles.initial_velocity_max = 38.0
	rain_particles.angle_min = -16.0
	rain_particles.angle_max = -11.0
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(17.5, 4.5, 17.5)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.042, 1.85)
	var mat_r := StandardMaterial3D.new()
	mat_r.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_r.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_r.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat_r.billboard_keep_scale = true
	mat_r.albedo_color = Color("#dcf1f5", 0.48)
	quad.material = mat_r
	rain_particles.mesh = quad
	rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain_particles)

func flight_particles(parent: Node3D, count: int, seconds: float, direction: Vector3, tint: Color, burst: bool, puff_size := 0.52) -> CPUParticles3D:
	var plume := CPUParticles3D.new()
	plume.amount = count
	plume.process_mode = Node.PROCESS_MODE_ALWAYS
	plume.lifetime = seconds
	plume.one_shot = burst
	plume.explosiveness = 0.92 if burst else 0.0
	plume.emitting = false
	plume.direction = direction
	plume.spread = 75.0 if burst else 24.0
	plume.gravity = Vector3(0, -4, 0) if parent == self else Vector3(0, 0.5, 0)
	plume.initial_velocity_min = 2.5
	plume.initial_velocity_max = 9.5 if burst else 5.8
	plume.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	plume.emission_box_extents = Vector3(1.1, 0.07, 0.5)
	plume.scale_amount_min = 0.75
	plume.scale_amount_max = 1.45
	var fade := Gradient.new()
	fade.set_offset(0, 0.0)
	fade.set_color(0, Color(tint, 0.58))
	fade.set_offset(1, 1.0)
	fade.set_color(1, Color(tint, 0.0))
	fade.add_point(0.55, Color(tint, 0.32))
	plume.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(puff_size, puff_size)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _get_puff_texture()
	quad.material = material
	plume.mesh = quad
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plume)
	return plume

func make_plane() -> void:
	plane = Node3D.new()
	add_child(plane)
	albatross_model = Node3D.new()
	moth_model = Node3D.new()
	sovereign_model = Node3D.new()
	gannet_model = Node3D.new()
	plane.add_child(albatross_model)
	plane.add_child(moth_model)
	plane.add_child(sovereign_model)
	plane.add_child(gannet_model)
	make_airframe(albatross_model, false, true)
	make_airframe(moth_model, true, true)
	make_sovereign_airframe(sovereign_model, true)
	make_gannet_airframe(gannet_model, true)
	moth_model.hide()
	sovereign_model.hide()
	gannet_model.hide()

func _attach_plane_salvage_and_wear() -> void:
	# Deployable brass-and-steel wing salvage davit boom + slung glowing coral relic + low-hull nacelle oil smoke!
	hull_oil_smoke = flight_particles(plane, 32, 1.35, Vector3(0.15, 0.45, 1.0), Color(0.18, 0.17, 0.17, 0.72), false, 0.62)
	hull_oil_smoke.position = Vector3(2.85, 1.32, 0.45)
	hull_oil_smoke.emitting = false
	wing_salvage_davit = Node3D.new()
	wing_salvage_davit.name = "WingSalvageDavit"
	wing_salvage_davit.position = Vector3(-2.65, 1.12, -0.15)
	wing_salvage_davit.visible = false
	plane.add_child(wing_salvage_davit)
	var brass_m := StandardMaterial3D.new()
	brass_m.albedo_color = Color("#cfa04e")
	brass_m.metallic = 0.74
	brass_m.roughness = 0.32
	var davit_arm := MeshInstance3D.new()
	var dbm := BoxMesh.new()
	dbm.size = Vector3(1.85, 0.14, 0.16)
	davit_arm.mesh = dbm
	davit_arm.material_override = brass_m
	davit_arm.position = Vector3(-0.75, 0.25, 0.0)
	davit_arm.rotation.z = 0.22
	wing_salvage_davit.add_child(davit_arm)
	var davit_cable := MeshInstance3D.new()
	var dcm := CylinderMesh.new()
	dcm.top_radius = 0.035
	dcm.bottom_radius = 0.035
	dcm.height = 1.45
	davit_cable.mesh = dcm
	davit_cable.material_override = brass_m
	davit_cable.position = Vector3(-1.52, -0.35, 0.0)
	wing_salvage_davit.add_child(davit_cable)
	wing_salvage_pod = living_harbour_view.build_slung_relic_mini(wing_salvage_davit)
	wing_salvage_pod.position = Vector3(-1.52, -1.25, 0.0)

	# Phase V2 Tactile Arcade Flight Juice FX:
	# 1) Throttle-transient dark heavy-oil diesel soot puffs directly from both radial nacelles!
	diesel_soot_left = flight_particles(plane, 28, 0.85, Vector3(-0.08, 0.12, 1.0), Color(0.14, 0.12, 0.11, 0.84), false, 0.72)
	diesel_soot_left.position = Vector3(-2.35, 1.38, 0.65)
	diesel_soot_left.emitting = false
	diesel_soot_right = flight_particles(plane, 28, 0.85, Vector3(0.08, 0.12, 1.0), Color(0.14, 0.12, 0.11, 0.84), false, 0.72)
	diesel_soot_right.position = Vector3(2.35, 1.38, 0.65)
	diesel_soot_right.emitting = false

	# 2) Motion-blurred translucent propeller discs on active airscrew hubs (spin crisply in flight & cave taxi!)
	var blur_disc_mat := StandardMaterial3D.new()
	blur_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blur_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur_disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	blur_disc_mat.albedo_color = Color(0.88, 0.84, 0.74, 0.24)
	var disc_cyl := CylinderMesh.new()
	disc_cyl.top_radius = 1.28
	disc_cyl.bottom_radius = 1.28
	disc_cyl.height = 0.03
	disc_cyl.radial_segments = 18
	for prop_hub in propellers:
		var dmi := MeshInstance3D.new()
		dmi.mesh = disc_cyl
		dmi.material_override = blur_disc_mat
		dmi.rotation.x = PI * 0.5
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop_hub.add_child(dmi)
		_prop_blur_discs.append(dmi)

	# 3) Dynamic 3D High-G Curling Wingtip Vapor Ribbons (world-space ImmediateMesh strip!)
	var rib_mat := StandardMaterial3D.new()
	rib_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rib_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rib_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rib_mat.vertex_color_use_as_albedo = true
	wing_ribbon_mi = MeshInstance3D.new()
	wing_ribbon_mi.mesh = wing_ribbon_mesh
	wing_ribbon_mi.material_override = rib_mat
	wing_ribbon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wing_ribbon_mi)

	# 4) Crisp Sculpted Swept-Feather Cel-Shaded Spray Sheets erupting off both hull chines when planing ON STEP!
	var fan_mat := StandardMaterial3D.new()
	fan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fan_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fan_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fan_mat.vertex_color_use_as_albedo = true
	for side_f in [-1.0, 1.0]:
		var sf: float = float(side_f)
		var fan_root := Node3D.new()
		fan_root.visible = false
		add_child(fan_root)
		var am := ArrayMesh.new()
		var verts := PackedVector3Array()
		var cols := PackedColorArray()
		# 5 swept anime/Ghibli triangular hydro-spray feathers + low turquoise-white chine foam sheet!
		for fi in 5:
			var t := float(fi) / 4.0
			var ox := sf * (0.45 + t * 1.45)
			var oy := 0.28 + sin(t * PI) * 0.72 + t * 0.35
			var oz := -0.35 + t * 2.85
			var root_p := Vector3(sf * (0.18 + t * 0.22), 0.04, -0.55 + t * 0.85)
			var crest_a := Vector3(ox, oy, oz)
			var crest_b := Vector3(ox + sf * 0.42, oy * 0.48, oz + 0.82)
			var c_base := Color(0.94, 0.99, 1.0, 0.88)
			var c_tip := Color(0.84, 0.98, 0.99, 0.14)
			var c_mid := Color(0.92, 0.99, 1.0, 0.62)
			verts.append_array([root_p, crest_a, crest_b])
			cols.append_array([c_base, c_mid, c_tip])
		# Low horizontal V-wake foam ribbon hugging the water surface
		var w0 := Vector3(sf * 0.15, 0.05, -0.4)
		var w1 := Vector3(sf * 2.15, 0.06, 3.6)
		var w2 := Vector3(sf * 0.55, 0.05, 3.9)
		verts.append_array([w0, w1, w2])
		cols.append_array([Color(0.98, 1.0, 1.0, 0.82), Color(0.75, 0.96, 0.96, 0.08), Color(0.88, 0.99, 0.99, 0.28)])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_COLOR] = cols
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var fmi := MeshInstance3D.new()
		fmi.mesh = am
		fmi.material_override = fan_mat
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fan_root.add_child(fmi)
		if sf < 0.0:
			step_fan_left = fan_root
		else:
			step_fan_right = fan_root

func make_gannet_airframe(model: Node3D, spinning: bool) -> Array[Node3D]:
	var airscrews: Array[Node3D] = []
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file("res://game/assets/aircraft/gannet.glb", state) == OK:
		var craft := document.generate_scene(state) as Node3D
		if craft != null:
			model.add_child(craft)
			for detail in craft.find_children("CloseDetail*", "MeshInstance3D", true, false):
				detail.visibility_range_end = 90.0
				detail.visibility_range_end_margin = 12.0
			for candidate in craft.find_children("Prop*", "Node3D", true, false):
				if not candidate.name.contains("_"):
					airscrews.append(candidate)
					if spinning:
						gannet_propellers.append(candidate)
			if not airscrews.is_empty():
				_attach_step_foils(model, true)
				_attach_gyro_dome(model, true)
				var gd := model.get_node_or_null("GyroDomeFit") as Node3D
				if gd != null:
					gd.position = Vector3(0.0, 0.25, -0.35)
					gd.scale = Vector3.ONE * 0.80
				var sf := model.get_node_or_null("StepFoilsFit") as Node3D
				if sf != null:
					sf.position = Vector3(0.0, -0.58, 0.0)
					sf.scale = Vector3(1.18, 0.90, 0.95)
				return airscrews
	return make_airframe(model, true, spinning)

func make_sovereign_airframe(model: Node3D, spinning: bool) -> Array[Node3D]:
	var airscrews: Array[Node3D] = []
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file("res://game/assets/aircraft/sovereign.glb", state) == OK:
		var craft := document.generate_scene(state) as Node3D
		if craft != null:
			model.add_child(craft)
			for detail in craft.find_children("CloseDetail*", "MeshInstance3D", true, false):
				detail.visibility_range_end = 110.0
				detail.visibility_range_end_margin = 16.0
			for candidate in craft.find_children("Prop*", "Node3D", true, false):
				if not candidate.name.contains("_"):
					airscrews.append(candidate)
					if spinning:
						sovereign_propellers.append(candidate)
			if not airscrews.is_empty():
				_attach_step_foils(model, false)
				_attach_gyro_dome(model, false)
				var gd := model.get_node_or_null("GyroDomeFit") as Node3D
				if gd != null:
					gd.position = Vector3(0.0, 0.68, -0.55)
					gd.scale = Vector3.ONE * 1.25
				var sf := model.get_node_or_null("StepFoilsFit") as Node3D
				if sf != null:
					sf.position = Vector3(0.0, -0.20, 0.0)
					sf.scale = Vector3(1.38, 1.15, 1.25)
				return airscrews
	return make_airframe(model, false, spinning)

func make_airframe(model: Node3D, compact: bool, spinning: bool) -> Array[Node3D]:
	var airscrews: Array[Node3D] = []
	var asset_path := "res://game/assets/aircraft/moth.glb" if compact else "res://game/assets/aircraft/albatross.glb"
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(asset_path, state) == OK:
		var craft := document.generate_scene(state) as Node3D
		if craft != null:
			model.add_child(craft)
			for detail in craft.find_children("CloseDetail*", "MeshInstance3D", true, false):
				detail.visibility_range_end = 90.0
				detail.visibility_range_end_margin = 12.0
			for candidate in craft.find_children("Prop*", "Node3D", true, false):
				if not candidate.name.contains("_"):
					airscrews.append(candidate)
					if spinning:
						propellers.append(candidate)
			if not airscrews.is_empty():
				_attach_step_foils(model, compact)
				_attach_gyro_dome(model, compact)
				return airscrews
	var fallback_screws := _make_primitive_airframe(model, compact, spinning)
	_attach_step_foils(model, compact)
	_attach_gyro_dome(model, compact)
	return fallback_screws

func _attach_gyro_dome(model: Node3D, compact: bool) -> void:
	var rig := Node3D.new()
	rig.name = "GyroDomeFit"
	rig.visible = false
	model.add_child(rig)
	var collar_mat := StandardMaterial3D.new()
	collar_mat.albedo_color = Color("#d4a24e")
	collar_mat.metallic = 0.74
	collar_mat.roughness = 0.28
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color("#f6c96e")
	glass_mat.emission_enabled = true
	glass_mat.emission = Color("#f2b563")
	glass_mat.emission_energy_multiplier = 0.95
	glass_mat.roughness = 0.16
	var pos := Vector3(0.0, 0.96, -1.35) if compact else Vector3(0.0, 1.18, -1.72)
	var r := 0.22 if compact else 0.27
	var collar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 1.12
	cm.bottom_radius = r * 1.24
	cm.height = 0.14
	cm.radial_segments = 14
	collar.mesh = cm
	collar.material_override = collar_mat
	collar.position = pos
	rig.add_child(collar)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 10
	orb.mesh = sm
	orb.material_override = glass_mat
	orb.position = pos + Vector3(0, r * 0.65, 0)
	rig.add_child(orb)

func _attach_step_foils(model: Node3D, compact: bool) -> void:
	var rig := Node3D.new()
	rig.name = "StepFoilsFit"
	rig.visible = false
	model.add_child(rig)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#d4a24e")
	brass.metallic = 0.72
	brass.roughness = 0.34
	var sx := 1.02 if compact else 1.32
	var sy := -0.62 if compact else -0.78
	var sz := -0.52 if compact else -0.65
	var blade_size := Vector3(0.76, 0.048, 0.28) if compact else Vector3(0.96, 0.056, 0.36)
	var strut_size := Vector3(0.055, 0.36, 0.16) if compact else Vector3(0.065, 0.44, 0.20)
	for side in [-1.0, 1.0]:
		var blade_mesh := BoxMesh.new()
		blade_mesh.size = blade_size
		var blade := MeshInstance3D.new()
		blade.mesh = blade_mesh
		blade.material_override = brass
		blade.position = Vector3(side * sx, sy, sz)
		blade.rotation.z = side * 0.22
		rig.add_child(blade)
		var strut_mesh := BoxMesh.new()
		strut_mesh.size = strut_size
		var strut := MeshInstance3D.new()
		strut.mesh = strut_mesh
		strut.material_override = brass
		strut.position = Vector3(side * (sx - 0.18), sy + strut_size.y * 0.45, sz)
		strut.rotation.z = -side * 0.16
		rig.add_child(strut)

func sync_workshop_visuals() -> void:
	var w = career.workshop
	var piezo: bool = w.is_equipped(Workshop.PIEZO)
	var foils: bool = w.is_equipped(Workshop.FOILS)
	var blower: bool = w.is_equipped(Workshop.BLOWER)
	var gyro: bool = w.is_equipped(Workshop.GYRO)
	var smug_liv: bool = bool(career.smuggler_run.smuggler_livery_active)
	var token := "%s|%d|%d|%d|%d|%d" % [w.active_livery, int(piezo), int(foils), int(blower), int(gyro), int(smug_liv)]
	if token == _visual_outfit_token:
		return
	_visual_outfit_token = token
	var alb_col: Color = Color("#1e334f") if smug_liv else w.active_livery_color(false)
	var moth_col: Color = Color("#1e334f") if smug_liv else w.active_livery_color(true)
	_tint_airframe(albatross_model, false, alb_col, piezo, foils, blower, gyro, smug_liv)
	_tint_airframe(moth_model, true, moth_col, piezo, foils, blower, gyro, smug_liv)
	_tint_airframe(sovereign_model, false, alb_col, piezo, foils, blower, gyro, smug_liv)
	_tint_airframe(gannet_model, false, alb_col, piezo, foils, blower, gyro, smug_liv)
	_tint_airframe(regatta_view.gannet_parked, false, alb_col, piezo, foils, blower, gyro, smug_liv)
	if rescue_view.stored_boats.has(Service.ALBATROSS):
		_tint_airframe(rescue_view.stored_boats[Service.ALBATROSS], false, alb_col, piezo, foils, blower, gyro, smug_liv)
	if rescue_view.stored_boats.has(Service.MOTH):
		_tint_airframe(rescue_view.stored_boats[Service.MOTH], true, moth_col, piezo, foils, blower, gyro, smug_liv)
	if wingman_view.models.has(Service.ALBATROSS):
		_tint_airframe(wingman_view.models[Service.ALBATROSS], false, alb_col, piezo, foils, blower, gyro, smug_liv)
	if wingman_view.models.has(Service.MOTH):
		_tint_airframe(wingman_view.models[Service.MOTH], true, moth_col, piezo, foils, blower, gyro, smug_liv)
	for bid in bent_prop_view.buoy_models:
		_tint_airframe(bent_prop_view.buoy_models[bid], bid == Service.MOTH, moth_col if bid == Service.MOTH else alb_col, piezo, foils, blower, gyro, smug_liv)

func _tint_airframe(root: Node, compact: bool, paint_color: Color, piezo_active: bool, foils_active: bool, blower_active: bool, gyro_active := false, smuggler_two_tone := false) -> void:
	if root == null:
		return
	var foils_node := root.get_node_or_null("StepFoilsFit") as Node3D
	if foils_node != null:
		foils_node.visible = foils_active
	var gyro_node := root.get_node_or_null("GyroDomeFit") as Node3D
	if gyro_node != null:
		gyro_node.visible = gyro_active
	var primary_name := "CourierSage" if compact else "HandPaintedVermilion"
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m == null:
				continue
			if m.resource_name == primary_name or mi.name.contains(primary_name):
				if mi.get_surface_override_material(s) == null:
					m = m.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(s, m)
				m.albedo_color = paint_color
			elif m.resource_name == "SailclothCream" or mi.name.contains("SailclothCream"):
				if mi.get_surface_override_material(s) == null:
					m = m.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(s, m)
				m.albedo_color = Color("#e2a832") if smuggler_two_tone else Color("#f5e4bc")
			elif m.resource_name == "BoilerCopper" or mi.name.contains("BoilerCopper"):
				if mi.get_surface_override_material(s) == null:
					m = m.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(s, m)
				m.emission_enabled = piezo_active
				m.emission = Color("#f09848") if piezo_active else Color.BLACK
				m.emission_energy_multiplier = 0.85 if piezo_active else 0.0
			elif m.resource_name == "BurnishedBrass" or mi.name.contains("BurnishedBrass"):
				if mi.get_surface_override_material(s) == null:
					m = m.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(s, m)
				m.roughness = 0.24 if blower_active else 0.34
				m.albedo_color = Color("#e3b55f") if blower_active else Color("#cfa04e")

func _make_primitive_airframe(model: Node3D, compact: bool, spinning: bool) -> Array[Node3D]:
	var airscrews: Array[Node3D] = []
	var livery := Palette.SAGE.darkened(0.16) if compact else RED
	if compact:
		model.scale = Vector3.ONE * 0.81
	var hull := SphereMesh.new()
	hull.radius = 1.0
	hull.height = 2.0
	hull.radial_segments = 16
	hull.rings = 8
	var boat := mesh(model, hull, Vector3(0, 0, 0), CREAM)
	boat.scale = Vector3(1.15, 0.83, 3.35)
	if compact:
		box(model, Vector3(0.20, 0.41, 1.55), Vector3(0, 1.05, 2.60), GOLD)
		for x in [-0.91, 0.91]:
			box(model, Vector3(0.13, 0.18, 2.10), Vector3(x, 0.17, 0.62), Palette.SAGE)
	var cabin := mesh(model, hull, Vector3(0, 0.57, -0.98), Color("#385d60"))
	cabin.scale = Vector3(0.81,0.59,1.55)
	box(model, Vector3(13.4, 0.22, 2.0), Vector3(0, 0.95, -0.12), CREAM)
	box(model, Vector3(4.6, 0.2, 0.95), Vector3(0, 0.83, 2.85), livery)
	box(model, Vector3(0.2, 1.27, 1.3), Vector3(0, 1.1, 2.72), livery)
	for side in [-1, 1]:
		var x: float = 3.25 * side
		box(model, Vector3(1.9, 0.24, 2.05), Vector3(side * 5.95, 0.95, -0.12), livery)
		var engine := mesh(model, hull, Vector3(x, 1.02, -0.54), livery)
		engine.scale = Vector3(0.57,0.52,1.48)
		var pontoon := mesh(model, hull, Vector3(side * 5, -0.52, 0), CREAM)
		pontoon.scale = Vector3(0.38,0.28,1.17)
		box(model, Vector3(0.14,1.31,0.16), Vector3(side*5, 0.24, 0.18), Color("#525b52"))
		var prop := Node3D.new()
		model.add_child(prop)
		prop.position = Vector3(x,1.02,-2.0)
		box(prop, Vector3(0.18, 2.22, 0.11), Vector3.ZERO, Color("#43454a"))
		box(prop, Vector3(0.19, 0.25, 0.12), Vector3(0,1.02,0), GOLD)
		box(prop, Vector3(0.19, 0.25, 0.12), Vector3(0,-1.02,0), GOLD)
		airscrews.append(prop)
		if spinning:
			propellers.append(prop)
	return airscrews

func make_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(cockpit_hud)
	layer.add_child(board_view)
	layer.add_child(chart_view)
	layer.add_child(rigging_hud)
	layer.add_child(settings_panel)
	cockpit_hud.action_requested.connect(_queue_ui_key)
	board_view.action_requested.connect(_queue_ui_key)
	chart_view.action_requested.connect(_queue_ui_key)
	chart_view.pin_requested.connect(_toggle_chart_pin)
	rigging_hud.module_selected.connect(func(k: String) -> void: rigging_kind = k)
	rigging_hud.action_pressed.connect(_on_rigging_hud_action)
	settings_panel.settings_changed.connect(_on_controls_changed)
	settings_panel.close_requested.connect(func() -> void: _set_settings_open(false))
	hud_panel = cockpit_hud.hud_panel
	cue = cockpit_hud.cue
	hud = cockpit_hud.hud
	notice = cockpit_hud.notice
	control_hint = cockpit_hud.control_hint
	control_hint.text = control_settings.footer_summary()

func _queue_ui_key(code: int) -> void:
	if code != 0:
		pending_ui_keys.append(code)

func _toggle_chart_pin(port_id: String) -> void:
	if port_id.is_empty() or port_id == chart_pin_id:
		if not chart_pin_id.is_empty():
			chart_pin_id = ""
			chart_pin_pos = Vector3.ZERO
			chart_pin_name = ""
			flash("Chart pin cleared.")
		return
	if port_id == "blink_breach":
		var site: Dictionary = career.breach.current_site(career.clock)
		chart_pin_id = "blink_breach"
		chart_pin_pos = site["pos"]
		chart_pin_name = str(site["name"])
		carrier_chart = false
		audio_cues.sound("radio_click")
		flash("Compass pinned to Blink-Island: %s." % chart_pin_name)
		return
	if port_id == "wayfarer" and career.outpost.owned:
		chart_pin_id = "wayfarer"
		chart_pin_pos = career.outpost.world_pos(career.clock)
		chart_pin_name = "Wayfarer (%s)" % Outpost.anchor_name(career.outpost.anchor_id)
		carrier_chart = false
		audio_cues.sound("radio_click")
		flash("Compass pinned to %s." % chart_pin_name)
		return
	if port_id == "convoy":
		chart_pin_id = "convoy"
		chart_pin_pos = Outpost.convoy_pose(career.clock)["pos"]
		chart_pin_name = "CSS Ironwake (108 m)"
		carrier_chart = false
		audio_cues.sound("radio_click")
		flash("Compass pinned to Brass Charter dirigible CSS Ironwake (108 m Crown layer).")
		return
	if port_id == "leviathan":
		chart_pin_id = "leviathan"
		chart_pin_pos = career.leviathan.pos + Vector3.UP * Leviathan.DECK_OFFSET_Y
		chart_pin_name = "CSS Sovereign Dawn (310 m Carrier)"
		carrier_chart = false
		audio_cues.sound("radio_click")
		flash("Compass pinned to 310 m carrier CSS Sovereign Dawn (%d m flight deck)." % roundi(career.leviathan.deck_world_y()))
		return
	if port_id == "ironhook" and career.fortress.boss_alive:
		chart_pin_id = "ironhook"
		chart_pin_pos = career.fortress.boss_pos
		chart_pin_name = "The Ironhook (195 m Dreadnought)"
		carrier_chart = false
		audio_cues.sound("flare_whoosh")
		flash("Compass locked onto 195 m pirate sky-dreadnought THE IRONHOOK!")
		return
	if port_id == "sos_flare" and career.outpost.sos_stage == Outpost.SosStage.SIGNAL:
		var ssite: Dictionary = career.outpost.current_sos_site()
		chart_pin_id = "sos_flare"
		chart_pin_pos = ssite["pos"]
		chart_pin_name = "SOS · " + str(ssite["name"])
		carrier_chart = false
		audio_cues.sound("radio_click")
		flash("Compass pinned to %s." % chart_pin_name)
		return
	if port_id.begins_with("mesa:"):
		var mspec := CrownBases.site_spec(port_id.trim_prefix("mesa:"))
		if not mspec.is_empty():
			chart_pin_id = port_id
			chart_pin_pos = mspec["pos"]
			chart_pin_name = str(mspec["name"]) + " (Mesa Base)"
			carrier_chart = false
			audio_cues.sound("radio_click")
			flash("Compass pinned to %s." % chart_pin_name)
		return
	if port_id.begins_with("grand:"):
		var lspec := Biomes.landmark_spec(port_id.trim_prefix("grand:"))
		if not lspec.is_empty():
			chart_pin_id = port_id
			chart_pin_pos = lspec["pos"]
			chart_pin_name = str(lspec["name"])
			carrier_chart = false
			audio_cues.sound("radio_click")
			flash("Compass pinned to %s." % chart_pin_name)
		return
	var spec := ChartTable.port_spec(port_id)
	if spec.is_empty():
		return
	chart_pin_id = port_id
	chart_pin_pos = spec["pos"]
	chart_pin_name = str(spec["name"])
	carrier_chart = false
	audio_cues.sound("radio_click")
	flash("Compass pinned to %s." % chart_pin_name)

func key(code: int) -> float:
	return float(Input.is_physical_key_pressed(code))

func _physics_process(dt: float) -> void:
	var actions := {}
	for code in [KEY_F1, KEY_C, KEY_R, KEY_F, KEY_E, KEY_G, KEY_T, KEY_B, KEY_H, KEY_I, KEY_N, KEY_V, KEY_J, KEY_K, KEY_X, KEY_Y, KEY_U, KEY_L, KEY_M, KEY_O, KEY_P, KEY_Q, KEY_TAB, KEY_ESCAPE, KEY_ENTER, KEY_UP, KEY_DOWN, KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_Z, KEY_CTRL, KEY_SHIFT, KEY_COMMA]:
		actions[code] = bool(key(code))
	# Route custom-rebound action keys cleanly onto canonical action codes
	var remap := {
		"interact": KEY_F,
		"fire_guns": KEY_CTRL,
		"harpoon": KEY_SHIFT,
		"walk_deck": KEY_E,
		"rigging_view": KEY_I,
		"carrier_helm": KEY_H,
		"chart_table": KEY_M,
	}
	for aid in remap:
		var bound := control_settings.key_for(aid)
		if bool(key(bound)):
			actions[int(remap[aid])] = true
	if board_mode.is_empty() and not rigging_mode and not pilot_walk.active and not settings_open:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			actions[KEY_CTRL] = true
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			actions[KEY_SHIFT] = true
	_live_mouse_pitch = 0.0
	_live_mouse_turn = 0.0
	if control_settings.mouse_flight and board_mode.is_empty() and not rigging_mode and not settings_open and not pilot_walk.active:
		var vp := get_viewport().get_visible_rect().size
		if vp.x > 10.0 and vp.y > 10.0:
			var mp := get_viewport().get_mouse_position()
			var nx := clampf((mp.x / vp.x - 0.5) * 2.0, -1.0, 1.0)
			var ny := clampf((0.5 - mp.y / vp.y) * 2.0, -1.0, 1.0)
			_live_mouse_turn = nx if absf(nx) > 0.08 else 0.0
			_live_mouse_pitch = ny if absf(ny) > 0.08 else 0.0
	var raw_power := key(control_settings.key_for("throttle_up")) - key(control_settings.key_for("throttle_down"))
	var raw_nose := key(control_settings.key_for("pitch_up")) - key(control_settings.key_for("pitch_down"))
	var raw_turn := key(control_settings.key_for("turn_right")) - key(control_settings.key_for("turn_left"))
	var raw_boost := bool(key(control_settings.key_for("boost")))
	step_controls(dt, raw_power, raw_nose, raw_turn, raw_boost, actions)

func step_controls(dt: float, power: float, nose: float, turn: float, boost: bool, actions: Dictionary) -> void:
	var compact: bool = career.service.active == Service.MOTH
	var racer_clipper: bool = career.regatta.gannet_active
	shore.set_airframe_scale(0.81 if (compact or racer_clipper) else 1.0)
	if check_restored_position:
		check_restored_position = false
		if not career.passage.occupied():
			check_saved_position()
	contact_notice = maxf(0.0, contact_notice - dt)
	handoff_cooldown = maxf(0.0, handoff_cooldown - dt)
	var pressed := {}
	for code in actions:
		pressed[code] = actions[code] and not held_actions.get(code, false)
	held_actions = actions.duplicate()
	for ui_code in pending_ui_keys:
		pressed[ui_code] = true
	pending_ui_keys.clear()
	if pressed.get(KEY_F1, false) and not settings_panel.is_listening():
		_set_settings_open(not settings_open)
	if settings_open:
		if pressed.get(KEY_ESCAPE, false) and not settings_panel.is_listening():
			_set_settings_open(false)
		power = 0.0
		nose = 0.0
		turn = 0.0
		boost = false
		pressed.clear()
	elif not board_mode.is_empty() or rigging_mode:
		if rigging_mode:
			_step_rigging_mode(dt, power, nose, turn, pressed)
		power = 0.0
		nose = 0.0
		turn = 0.0
		boost = false
	else:
		var mapped_axes: Dictionary = control_settings.apply_axes(power, nose, turn, _live_mouse_pitch, _live_mouse_turn)
		power = float(mapped_axes["power"])
		nose = float(mapped_axes["nose"])
		turn = float(mapped_axes["turn"])
	if pressed.get(KEY_C, false):
		board_mode = ""
		postcard = not postcard
		hud_panel.visible = not postcard
	if career.passage.occupied():
		audio_cues.boat_sound(0, 0, false, false, false)
		spray.emitting = false
		step_spray_left.emitting = false
		step_spray_right.emitting = false
		wing_vapor_left.emitting = false
		wing_vapor_right.emitting = false
		exhaust.emitting = false
		step_cormorant(dt, power, nose, turn, pressed)
		return
	if career.leviathan.helm_active:
		_step_leviathan_helm(dt, power, nose, turn, boost, actions, pressed)
		return
	if carrier_turret_mode:
		_step_carrier_turret(dt, nose, turn, actions, pressed)
		return
	if pilot_walk.active:
		_step_pilot_walk(dt, power, turn, boost, pressed)
		return
	if pressed.get(KEY_O, false) and career.service.staffed():
		carrier_chart = not carrier_chart
	control_hint.text = control_settings.footer_summary()
	var airship_wind: Vector3 = sky_clock.wind_at(career.passage.pos, career.clock)
	career.passage.tick(dt, 0.0, 0.0, 0.0, airship_wind, Career.BLINK, career.clock, shore.tender_motion, career.escort.engine_limit())
	var was_on_leviathan: bool = sim.on_deck and career.leviathan.is_on_deck(sim.pos)
	career.leviathan.tick(dt)
	if was_on_leviathan:
		sim.pos = career.leviathan.carry_point(sim.pos)
		sim.yaw = wrapf(sim.yaw + career.leviathan.last_yaw_delta, -PI, PI)
	if pressed.get(KEY_R, false):
		board_mode = ""
		if career.regatta.racing():
			career.regatta.withdraw_race()
		var dropped: bool = career.current_tether().release()
		var called_escort_tow: bool = career.escort.underway()
		if called_escort_tow:
			career.escort.withdraw()
		sim = Flight.new()
		sim.pos = Service.STAFF_SLIP if called_escort_tow else recovery_point()
		var harbor := "Wren’s sheltered slip" if called_escort_tow else recovery_name()
		flash(("Towed to %s. The load is still afloat." if dropped else "Towed to %s. Logbook and stowed cargo kept.") % harbor)
		save_career()
	sim.cargo_kg = career.cargo_mass()
	var heavy_clipper: bool = career.clipper.sovereign_active
	racer_clipper = career.regatta.gannet_active
	sim.hull_mass = 2450.0 if racer_clipper else (8600.0 if heavy_clipper else (4690.0 if compact else 5400.0))
	sim.wing_area = 34.0 if racer_clipper else (68.0 if heavy_clipper else (40.0 if compact else 44.0))
	var tuning: Dictionary = career.workshop.flight_tuning()
	if career.living_harbour.coral_condenser_fitted:
		tuning["thrust_scale"] = float(tuning.get("thrust_scale", 1.0)) * career.living_harbour.condenser_thrust_scale()
	if racer_clipper:
		tuning["thrust_scale"] = float(tuning.get("thrust_scale", 1.0)) * 1.26
		tuning["turn_scale"] = 1.24
		tuning["step_enter_speed"] = minf(float(tuning.get("step_enter_speed", 18.0)), 14.5)
		tuning["step_exit_speed"] = minf(float(tuning.get("step_exit_speed", 14.5)), 12.0)
		tuning["max_speed"] = float(tuning.get("max_speed", 72.0)) + 10.0
	elif heavy_clipper:
		tuning["thrust_scale"] = float(tuning.get("thrust_scale", 1.0)) * 1.28
		tuning["turn_scale"] = 0.78
		tuning["max_speed"] = float(tuning.get("max_speed", 72.0)) - 4.0
	if career.fleet.has_base(FleetDispatch.GEOTHERMAL) and career.horizontal_distance(sim.pos, Career.GROTTO) <= 65.0:
		tuning["steam_recharge_rate"] = float(tuning.get("steam_recharge_rate", 0.075)) * 1.25
		if sim.wet and sim.speed <= 4.0:
			sim.steam = 1.0
	sim.apply_tuning(tuning)
	sync_workshop_visuals()
	if demo:
		demo_time += dt
		power = 1.0 if demo_time < 18.0 else -1.0
		nose = 1.0 if demo_time < 18.0 else -0.45
		turn = 0.32 if demo_time > 21.0 else 0.0
	var was_wet: bool = sim.wet
	var firing: bool = sim.throttle >= 0.95  # full-power visual plume (boost meter removed)
	var starting: bool = sim.throttle < 0.03 and power > 0.0
	var tether = career.current_tether()
	var towing: bool = tether.custody == Salvage.Custody.TOWED
	var tow_drag: float = sim.speed * (0.075 + 0.18 * tether.tension) if towing else 0.0
	tow_drag += career.tow_glider.tow_drag_force(sim.speed)
	if not career.rigging.tug_balloon_id.is_empty():
		tow_drag += sim.speed * 0.055
	var breach_unlocked: bool = career.leg == Career.Leg.COMPLETE and career.service.staffed()
	var squall: float = sky_clock.squall_at(career.clock)
	var drift: Vector3 = career.charter.wind(sim.pos, career.clock) + sky_clock.wind_at(sim.pos, career.clock)
	drift += sky_clock.squall_wind_at(sim.pos, career.clock)
	drift += career.service.wind(sim.pos, career.clock) + Kiln.wind(sim.pos, career.clock) + Kiln.shoulder_wind(sim.pos, career.clock)
	drift += career.night_shift.exposed_drift(sim.pos, career.clock)
	drift += career.breach.thermal_wind(sim.pos, career.clock, breach_unlocked)
	var lev_deck_y: float = career.leviathan.deck_height_at(sim.pos)
	var runway_y: float = maxf(maxf(maxf(career.bases.runway_height_at(sim.pos), grand_regions.runway_height_at(sim.pos)), career.rigging.runway_height_at(sim.pos)), lev_deck_y)
	var hot_updraft: float = grand_regions.thermal_updraft_at(sim.pos) + career.rigging.beacon_updraft_at(sim.pos)
	if hot_updraft > 0.05 and runway_y <= 2.0 and not sim.wet and not sim.on_deck:
		drift.y += hot_updraft
	var outer_wind := 1.0 - smoothstep(65.0, 240.0, sim.pos.distance_to(Region.RAFT_REACH))
	drift.z += 4.5 * outer_wind * (smoothstep(-545.0, -455.0, sim.pos.z))
	drift *= float(tuning.get("wind_damp_scale", 1.0))
	if towing:
		var pull: Vector3 = tether.pod - sim.pos
		pull.y = 0.0
		drift += pull.normalized() * (tether.tension * 2.2)
	if SmugglerRun.is_inside_cave(sim.pos):
		drift = Vector3.ZERO
	elif SmugglerRun.is_in_canyon_or_cove(sim.pos):
		drift *= 0.22
	cam_shake = maxf(0.0, cam_shake - dt * 1.8)
	landing_badge_time = maxf(0.0, landing_badge_time - dt)
	var was_on_deck: bool = sim.on_deck
	sim.tick(dt, power, nose, turn, boost, drift, tow_drag, shore.aircraft_motion, runway_y)
	if not was_on_deck and sim.on_deck:
		audio_cues.sound("wrench", 0.92)
		cam_shake = maxf(cam_shake, 0.16)
		if lev_deck_y > 2.0 and career.leviathan.is_on_deck(sim.pos):
			var lres: Dictionary = career.leviathan.record_touchdown()
			if bool(lres.get("first", false)):
				audio_cues.sound("coin")
				audio_cues.sound("wayfarer_horn")
			flash(str(lres.get("message", "")))
			save_career()
		if not sim.landing_grade.is_empty():
			var rw_smooth: bool = sim.landing_grade == "Smooth runway touchdown"
			var rw_outcome: Dictionary = career.workshop.record_landing("Smooth splashdown" if rw_smooth else "Clean landing")
			var rw_bonus: int = int(rw_outcome.get("bonus", 0))
			landing_badge_heavy = false
			landing_badge_text = "%s · %d km/h" % [sim.landing_grade, roundi(sim.touchdown_speed * 3.6)]
			if rw_bonus > 0:
				landing_badge_text += " · +%d Guild bonus (pot %d)" % [rw_bonus, career.workshop.care_pot]
				save_career()
			landing_badge_time = 3.8
	if sim.impact_speed > 0.0:
		cam_shake = maxf(cam_shake, 0.52 if sim.hard_strike else 0.22)
		pressed.clear()
		report_contact()
	if starting and sim.throttle >= 0.03:
		audio_cues.sound("prop", 1.28 if racer_clipper else (1.15 if compact else 1.0))
	if sim.just_stepped:
		audio_cues.sound("step_pop", 1.20 if racer_clipper else (1.12 if compact else 0.98))
		cam_shake = maxf(cam_shake, 0.14)
	if not was_wet and sim.wet:
		var heavy: bool = sim.landing_grade == "Heavy splashdown"
		var smooth_land: bool = sim.landing_grade == "Smooth splashdown"
		var in_smuggler_waters: bool = SmugglerRun.is_in_canyon_or_cove(sim.pos)
		var splash_cue := "cave_splash" if in_smuggler_waters else ("heavy_splash" if heavy else ("smooth_splash" if smooth_land else "splash"))
		audio_cues.sound(splash_cue, clampf(1.14 - sim.touchdown_speed / 135.0, 0.77, 1.08))
		_splash_squat = 1.0
		_soot_burst_timer = maxf(_soot_burst_timer, 0.42)
		touchdown.global_position = Vector3(sim.pos.x, 0.25, sim.pos.z)
		touchdown.initial_velocity_max = 12.5 if heavy else (6.5 if smooth_land else 9.5)
		touchdown.restart()
		touchdown.emitting = true
		cam_shake = maxf(cam_shake, 0.48 if heavy else (0.10 if smooth_land else 0.24))
		if not sim.landing_grade.is_empty():
			var outcome: Dictionary = career.workshop.record_landing(sim.landing_grade)
			var bonus_add: int = int(outcome.get("bonus", 0))
			var hull_dmg: float = float(outcome.get("damage", 0.0))
			landing_badge_heavy = heavy
			landing_badge_text = "%s · %d km/h" % [sim.landing_grade, roundi(sim.touchdown_speed * 3.6)]
			if bonus_add > 0:
				landing_badge_text += " · +%d Guild bonus (pot %d)" % [bonus_add, career.workshop.care_pot]
				save_career()
			elif smooth_land and career.workshop.care_pot > 0:
				landing_badge_text += " · Claim +%d at Workshop" % career.workshop.care_pot
			elif hull_dmg > 0.0:
				landing_badge_text += " · Hull %d%% · Ease throttle" % roundi(career.workshop.hull * 100.0)
				save_career()
			elif heavy:
				landing_badge_text += " · Ease throttle before touchdown"
			landing_badge_time = 3.8
	var green_firing: bool = firing and career.workshop.has_green_throttle()
	if green_firing and career.workshop.burn_green_throttle(dt):
		flash("Green-Throttle tank spent (-3% cylinder fouling).")
		save_career()
	var works_was_ready: bool = career.kiln.working(career.clock)
	if career.tick(dt):
		report_ferry_arrival()
	check_dispatch_arrival()
	if not works_was_ready and career.kiln.working(career.clock) and sim.pos.distance_to(Region.KILN_SLIP) < 155.0:
		audio_cues.sound("steam")
		flash("Ada: Brindle’s turning over. The steam slip is open.")
		save_career()
	var previous_pod: Vector3 = tether.pod
	var released: bool = tether.tick_tow(dt, sim.pos)
	if towing and not released and tether.custody == Salvage.Custody.TOWED \
		and (not shore.pod_clear(previous_pod, tether.pod) \
			or not shore.tether_clear(sim.pos, tether.pod)):
		tether.pod = previous_pod
		released = tether.release()
	if released:
		audio_cues.sound("strain")
		flash("The line parted. The load is still afloat.")
		save_career()
	if pressed.get(KEY_Y, false) and career.service.staffed():
		try_trapeze()
		if career.passage.occupied():
			render_cormorant(dt, true)
			return
	if board_mode.is_empty():
		advance_escort(dt, pressed, sim.pos, false)
	else:
		advance_escort(dt, {}, sim.pos, false)
	update_career(dt, pressed)
	update_conditions()
	update_salvage_view(dt)
	var cover_center: Vector3 = career.breach.current_site(career.clock)["pos"] if (breach_unlocked and career.breach.is_active(career.clock) and sim.pos.distance_to(career.breach.current_site(career.clock)["pos"]) < 260.0) else sim.pos
	var home_berth_pos: Vector3 = career.service.berth_position(wingman_view.origin_berth)
	if home_berth_pos == Vector3.ZERO:
		home_berth_pos = Service.STAFF_SLIP
	var in_truce: bool = career.orlov.in_truce_zone(sim.pos, Career.GROTTO, Career.HOME) or career.outpost.in_wayfarer_truce(sim.pos, career.clock)
	var wing_intercepting: bool = wingman_view.active() and wingman_view.mode == wingman_view.Mode.INTERCEPT
	var corsair_ev: Dictionary = corsair_view.tick_corsair(dt, career.orlov.corsair_threat_active(), sim.pos, sim.wet, in_truce, wing_intercepting, wingman_view.pos)
	match str(corsair_ev.get("event", "")):
		"spotted":
			audio_cues.sound("escort_call")
			speak("sera", "Ahoy, Brass Charter runner! Articles of the Pennant — outfly me to the truce buoys or call your wingman [U]!", "RADIO", 9.0)
		"truce":
			audio_cues.sound("lamp")
			speak("sera", "Fair flight inside the Slipway Truce buoys, pilot! Next round at The Bent Prop is on us.", "RADIO", 8.5)
		"graze":
			career.workshop.hull = maxf(0.55, career.workshop.hull - 0.04)
			cam_shake = maxf(cam_shake, 0.35)
			audio_cues.sound("strain")
			speak("sera", "Warning graze across your wing! Climb away hard or launch Nell [U] to shake me!", "RADIO", 8.0)
			save_career()
		"intercepted":
			career.orlov.intercepted_by_nell = true
			audio_cues.sound("lamp")
			speak("nell", "I’ve got Sera’s tail — she’s peeling off! Clear skies straight to Wren’s (+35 escort bonus)!", "RADIO", 9.5)
			save_career()
	var corsair_target: Vector3 = corsair_view.pos if corsair_view.threat_live() else Vector3.ZERO
	if wingman_view.tick_wingman(dt, sim.pos, sim.yaw, sim.speed, sim.wet, cover_center, home_berth_pos, corsair_target):
		audio_cues.sound("lamp")
		flash("Nell: %s secured back in the berth." % career.service.craft_name(str(career.service.parked.get("id", ""))))
	rescue_view.sync(career)
	bent_prop_view.sync(career, dt)
	if career.regatta.racing():
		var rev: Dictionary = career.regatta.tick_race(dt, sim.pos)
		var ev_kind: String = str(rev.get("event", ""))
		if ev_kind == "gate":
			audio_cues.sound("gate_chime", 1.0 + float(int(rev["passed"])) * 0.06)
			flash("Gate %d / %d cleared! (%s)" % [int(rev["passed"]), int(rev["total"]), Regatta.format_time(float(rev["elapsed"]))])
		elif ev_kind == "finish":
			audio_cues.sound("gate_chime", 1.28)
			audio_cues.sound("coin")
			flash(str(rev.get("message", "")))
			save_career()
	regatta_view.sync(career.regatta, career.clock, dt)
	var wf_arrived: String = career.outpost.advance_transit(career.clock)
	if not wf_arrived.is_empty():
		audio_cues.sound("wayfarer_horn")
		audio_cues.sound("lamp")
		flash(wf_arrived)
		save_career()
	outpost_view.sync(career.outpost, career.clock, dt)
	bases_view.sync(career.bases, career.clock)
	grand_regions.tick(career.clock, dt)
	var has_cranes: bool = career.lifelines.has_swivel_cranes()
	var rig_ev: Dictionary = career.rigging.tick(dt, squall, has_cranes)
	if int(rig_ev.get("banked", 0)) > 0 and career.lifelines.restored_count() > 0:
		# Goods flowing along live lifelines pay a dividend into the rigging purse.
		career.rigging.pending_scrip += career.lifelines.dividend_per_lifeline() * career.lifelines.restored_count()
	if not str(rig_ev.get("inflated", "")).is_empty():
		audio_cues.sound("steam")
		audio_cues.sound("lamp")
		flash("Ada: %s fully inflated at 175 m — wooden sky-platform deck is live and landable!" % str(rig_ev["inflated"]))
		save_career()
	elif int(rig_ev.get("banked", 0)) > 0 and career.rigging.cycles_completed == 1:
		audio_cues.sound("coin")
		flash("Wren: Your pulley contraption network completed its first haul (+%d scrip waiting in purse — press I or F near any rig to collect)!" % career.rigging.pending_scrip)
	var hoist_ev: Dictionary = career.salvage_hoist.tick(dt, career.rigging)
	if not (hoist_ev.get("surfaced", {}) as Dictionary).is_empty():
		var hspec: Dictionary = hoist_ev["surfaced"]
		audio_cues.sound("lamp")
		audio_cues.sound("wayfarer_horn")
		speak(str(hspec["speaker"]), str(hspec["surfaced_line"]), "SALVAGE", 8.0)
		flash(str(hspec["surfaced_line"]))
		save_career()
	rigging_view.sync(career.rigging, career.clock, dt, sim.pos, rigging_mode, rig_ground.get("pos", rigging_cursor) if rigging_mode else rigging_cursor, squall, career.salvage_hoist, has_cranes)
	salvage_hoist_view.sync(career.salvage_hoist, career.rigging, career.clock)
	var craft_vel := Vector3(sin(sim.yaw) * sim.speed, sim.vs, -cos(sim.yaw) * sim.speed)
	career.rigging.tick_balloon_tug(dt, sim.pos, sim.yaw, drift)
	var g_ev: Dictionary = career.tow_glider.tick(dt, sim.pos, craft_vel, sim.yaw, sim.wet, drift)
	if bool(g_ev.get("delivered", false)):
		audio_cues.sound("coin")
		audio_cues.sound("lamp")
		audio_cues.sound("wayfarer_horn")
		speak(str(g_ev["spec"]["speaker"]), str(g_ev["message"]), "GLIDER TOW", 8.5)
		flash(str(g_ev["message"]))
		save_career()
	elif bool(g_ev.get("snapped", false)) or bool(g_ev.get("adrift", false)):
		audio_cues.sound("strain", 0.9)
		cam_shake = maxf(cam_shake, 0.24)
		flash(str(g_ev["message"]))
	tow_glider_view.sync(career.tow_glider, sim.pos, career.clock)
	if rigging_mode:
		rigging_view.set_ghost_state(bool(rig_ground.get("ok", true)), rigging_cursor, rig_ground.get("pos", rigging_cursor), true)
	else:
		rigging_view.set_ghost_state(true, rigging_cursor, rigging_cursor, false)
	lifelines_view.sync(career.lifelines, career.rigging, career.clock, rigging_mode)
	leviathan_view.sync(career.leviathan, career.clock, dt, career.fortress)
	# Phase L2 Silent Thermal Highway gliding chain tracker
	if sim.silent_glide:
		var therm_id := _thermal_id_at(sim.pos)
		if not therm_id.is_empty() and not (therm_id in glide_thermals):
			glide_thermals.append(therm_id)
			audio_cues.sound("steam", 1.15)
			if glide_thermals.size() >= 3:
				var tres: Dictionary = career.rigging.award_thermal_chain()
				glide_thermals.clear()
				audio_cues.sound("coin")
				speak("wren", str(tres["message"]), "SOARING", 6.5)
				flash(str(tres["message"]))
				save_career()
			else:
				flash("Silent Thermal Glide %d/3 — keep throttle at 0%% to link thermals (+%d scrip)!" % [glide_thermals.size(), Rigging.THERMAL_CHAIN_BONUS])
	elif sim.wet or sim.on_deck or sim.throttle > 0.25:
		glide_thermals.clear()
	var player_safe_sky: bool = career.combat.in_safe_haven(sim.pos)
	var aim_fwd := Vector3(sin(sim.yaw) * cos(sim.pitch), sin(sim.pitch), -cos(sim.yaw) * cos(sim.pitch)).normalized()
	if board_mode.is_empty() and not rigging_mode:
		if bool(actions.get(KEY_CTRL, false)):
			var gres: Dictionary = career.combat.fire_nose_guns(sim.pos, aim_fwd)
			if bool(gres.get("fired", false)):
				audio_cues.sound("strain", 1.38)
				cam_shake = maxf(cam_shake, 0.08)
			elif bool(gres.get("truce", false)) and pressed.get(KEY_CTRL, false):
				audio_cues.sound("escort_call")
				flash(str(gres.get("message", "")))
		if pressed.get(KEY_SHIFT, false):
			var handled_salvage := _try_harpoon_salvage(aim_fwd)
			var handled_tug := false if handled_salvage else _try_harpoon_balloon_tug(aim_fwd)
			var boss_h: Dictionary = {} if (handled_salvage or handled_tug) else career.fortress.try_harpoon_strike(sim.pos, aim_fwd)
			if handled_salvage or handled_tug:
				pass
			elif bool(boss_h.get("handled", false)):
				audio_cues.sound("hook")
				audio_cues.sound("coin" if bool(boss_h.get("defeated", false)) else "strain")
				cam_shake = maxf(cam_shake, 0.24)
				career.combat.effects.append({"kind": "explosion" if bool(boss_h.get("broken", false)) or bool(boss_h.get("defeated", false)) else "spark", "pos": boss_h.get("pos", career.fortress.boss_pos), "ttl": 0.65})
				if bool(boss_h.get("broken", false)) or bool(boss_h.get("defeated", false)):
					cockpit_hud.show_radio("bram", str(boss_h.get("message", "")), "SIEGE", 6.5)
					save_career()
				flash(str(boss_h.get("message", "")))
			else:
				var bolt_target: Variant = null
				var bolt_hit: Dictionary = shore.trace(sim.pos + aim_fwd * 6.0, sim.pos + aim_fwd * 120.0)
				if not bolt_hit.is_empty() and (bolt_hit["position"] as Vector3).y >= RigGround.TIDE_LINE:
					bolt_target = (bolt_hit["position"] as Vector3) + (bolt_hit["normal"] as Vector3) * 0.6
				var hres: Dictionary = career.combat.fire_harpoon(sim.pos, aim_fwd, career.rigging, bolt_target)
				if bool(hres.get("ok", false)):
					audio_cues.sound("hook")
					audio_cues.sound("coin" if str(hres.get("mode", "")) == "snatch_cut" else "wrench")
					save_career()
				flash(str(hres.get("message", "")))
		if pressed.get(KEY_COMMA, false):
			if not career.combat.gunner_hired and not workshop_port().is_empty():
				var hire_r: Dictionary = career.combat.hire_gunner(career.balance())
				if bool(hire_r.get("ok", false)):
					audio_cues.sound("coin")
					save_career()
				flash(str(hire_r.get("message", "")))
			else:
				flash(career.combat.cycle_gunner_mode())
	var cev: Dictionary = career.combat.tick(dt, sim.pos, player_safe_sky, career.leviathan.pos, false, sim.silent_glide)
	var fev: Dictionary = career.fortress.tick(dt, career.combat, sim.pos, player_safe_sky, career.leviathan.pos)
	for fm in fev.get("events", []):
		audio_cues.sound("coin")
		audio_cues.sound("lamp")
		cam_shake = maxf(cam_shake, 0.35)
		cockpit_hud.show_radio("bram", str(fm), "DREADNOUGHT", 7.0)
		flash(str(fm))
		save_career()
	var adm_ev: Dictionary = career.fortress.check_admiral_commission(career.rigging, career.economy)
	if bool(adm_ev.get("awarded", false)):
		audio_cues.sound("coin")
		audio_cues.sound("lamp")
		cockpit_hud.show_radio("wren", str(adm_ev["message"]), "SKY-ADMIRAL", 8.0)
		flash(str(adm_ev["message"]))
		save_career()
	if career.rigging.tick_turrets(dt, career.combat) > 0:
		audio_cues.sound("strain", 1.48)
	var raid_done: Dictionary = career.economy.check_raid_status(career.combat)
	if bool(raid_done.get("repelled", false)):
		audio_cues.sound("coin")
		audio_cues.sound("lamp")
		flash(str(raid_done.get("message", "")))
		save_career()
	for cm in cev.get("events", []):
		audio_cues.sound("coin")
		flash(str(cm))
		save_career()
	if int(cev.get("player_hits", 0)) > 0:
		career.workshop.hull = maxf(0.35, career.workshop.hull - 0.03 * float(int(cev["player_hits"])))
		cam_shake = maxf(cam_shake, 0.32)
		audio_cues.sound("strain")
	if bool(cev.get("gunner_fired", false)):
		audio_cues.sound("strain", 1.52)
	combat_view.sync(career.combat, sim.pos, dt)
	sky_fortress_view.sync(career.fortress, career.clock, dt, sim.pos)
	living_world.tick(career.clock, career.leviathan)
	var near_derrick_now: bool = sim.wet and sim.speed <= 6.5 and career.living_harbour.near_reef_derrick(sim.pos)
	var reeling_held: bool = career.living_harbour.relic_state == "reeling" and (bool(actions.get(KEY_F, false)) or boost or bool(actions.get(KEY_SPACE, false)))
	var lh_ev: Dictionary = career.living_harbour.tick(dt, reeling_held, near_derrick_now)
	if lh_ev.has("winch_clank"):
		audio_cues.sound("winch_clank", float(lh_ev["winch_clank"]))
	if lh_ev.has("vent_jolt") and sim.wet:
		var jolt_amt := float(lh_ev["vent_jolt"])
		sim.roll = clampf(sim.roll + sin(career.clock * 19.0) * jolt_amt * dt * 8.0, -0.35, 0.35)
		cam_shake = maxf(cam_shake, jolt_amt * 1.35)
	if bool(lh_ev.get("snapped", false)):
		career.workshop.hull = maxf(Workshop.MIN_HULL, career.workshop.hull - 0.05)
		audio_cues.sound("strain", 0.78)
		cam_shake = maxf(cam_shake, 0.42)
		flash(str(lh_ev.get("message", "")))
	elif bool(lh_ev.get("breached", false)):
		sim.cargo_kg = career.cargo_mass()
		audio_cues.sound("harbour_wake")
		audio_cues.sound("coin")
		speak("jack", str(lh_ev.get("message", "")), "SALVAGE", 8.5)
		flash(str(lh_ev.get("message", "")))
		save_career()
	elif lh_ev.has("wager_expired"):
		audio_cues.sound("escort_call")
		flash(str(lh_ev["wager_expired"]))
	if bool(lh_ev.get("cradle_splashed", false)) and sim.wet:
		audio_cues.sound("smooth_splash")
		touchdown.global_position = Vector3(sim.pos.x, 0.25, sim.pos.z)
		touchdown.restart()
		touchdown.emitting = true
	var in_cradle_now: bool = sim.wet and sim.speed <= 6.0 and career.living_harbour.near_drydock_cradle(sim.pos)
	living_harbour_view.sync(career.living_harbour, career.clock, dt, sea_mat, in_cradle_now)
	var sm_ev: Dictionary = career.smuggler_run.tick(dt, sim.pos, sim.speed, sim.wet, sim.on_step, sim.roll, career.clock)
	var drd_wake: float = float(sm_ev.get("wake", 0.0))
	if drd_wake > 0.05 and not sim.wet:
		cam_shake = maxf(cam_shake, drd_wake * 0.22)
	if bool(sm_ev.get("dreadnought_horn", false)):
		audio_cues.sound("dreadnought_horn")
	if bool(sm_ev.get("beat_a", false)):
		speak("bruno", "Nice bank under HMS Leviathan Crown’s propwash (+95 Wake Bonus armed)! Roll straight down into the misty basalt gorge!", "SMUGGLER RUN", 7.5)
		flash("Dreadnought Propwash Wake Banked (+95 bonus armed) — dive for the Volcanic Stone Archway!")
	if sm_ev.has("gate_whoosh"):
		audio_cues.sound("arch_whoosh", 0.92 + float(int(sm_ev["gate_whoosh"])) * 0.08)
	if bool(sm_ev.get("beat_b", false)):
		audio_cues.sound("arch_whoosh", 1.08)
		audio_cues.sound("gate_chime")
		cam_shake = maxf(cam_shake, 0.18)
		flash("Threaded the Volcanic Stone Archway (+115 bonus armed) — flare onto the Emerald Lagoon buoys!")
	if bool(sm_ev.get("beat_c", false)):
		audio_cues.sound("gate_chime", 1.15)
		flash("Crisp Hydro-Step Splashdown (+65 bonus armed) — taxi straight through the Timber Blast-Doors!")
	if bool(sm_ev.get("entered_cave", false)):
		audio_cues.sound("harbour_wake", 0.86)
		speak("bruno", "Blast-doors clear! Bring her down the center canal to my inner slipway [F] — watch the marshaller’s amber wands!", "BLACKWATER CAVE", 8.5)
	smuggler_cove_view.sync(career.clock, dt, sim.pos)
	audio_cues.sync_spatial_harbour(LivingHarbour.zeppelin_pos(career.clock), career.living_harbour.weld_arc_intensity(career.clock), career.living_harbour.relic_state == "reeling", career.living_harbour.cradle_timer > 0.0, SmugglerRun.dreadnought_pos(career.clock))
	if hull_oil_smoke != null:
		hull_oil_smoke.emitting = career.workshop.hull < 0.78 and not postcard
	if wing_salvage_davit != null:
		wing_salvage_davit.visible = career.living_harbour.relic_state in ["reeling", "slung"]
	if wing_salvage_pod != null:
		wing_salvage_pod.visible = career.living_harbour.relic_state == "slung"
	var near_hostile: Dictionary = career.combat.nearest_hostile(sim.pos, 520.0)
	var boss_in_range: bool = career.fortress.boss_alive and sim.pos.distance_to(career.fortress.boss_pos) <= 640.0
	var show_ret: bool = (not player_safe_sky) and (boss_in_range or not near_hostile.is_empty()) and not postcard
	var ret_name: String = "THE IRONHOOK (195m) · %d/3 SUBS" % (3 - career.fortress.broken_subsystems_count()) if boss_in_range else str(near_hostile.get("name", ""))
	var h_frac: float = career.fortress.boss_hp_fraction() if boss_in_range else ((float(near_hostile["hp"]) / maxf(1.0, float(near_hostile["max_hp"]))) if not near_hostile.is_empty() else 1.0)
	cockpit_hud.update_combat_hud(show_ret, ret_name, h_frac, career.combat.gunner_mode_label(), not career.combat.harpoon_target_id.is_empty(), player_safe_sky)
	if rigging_mode:
		var yard_short := _spool_yard_short()
		rigging_hud.sync_rigging(career.rigging, rigging_kind, career.balance(), rigging_cursor, rig_ground, career.lifelines.spools, career.lifelines.spool_cap(_on_carrier_deck()), career.lifelines.objective_text(career.rigging), yard_short, career.lifelines.has_drydock_unlock())
	escort_view.sync(career.escort, sim.pos, career.clock)
	cormorant.sync(career.passage, dt)
	audio_cues.carrier_sound(sim.pos.distance_to(career.passage.pos) < 210.0 and not career.passage.moored(),
		absf(career.passage.throttle), sim.pos.distance_to(career.passage.pos))
	audio_cues.squall_sound(squall)
	albatross_model.visible = not heavy_clipper and not racer_clipper and career.service.active == Service.ALBATROSS
	moth_model.visible = not heavy_clipper and not racer_clipper and career.service.active == Service.MOTH
	sovereign_model.visible = heavy_clipper and not racer_clipper
	gannet_model.visible = racer_clipper
	sea_mat.set_shader_parameter("aircraft_xz", Vector2(sim.pos.x, sim.pos.z))
	sea_mat.set_shader_parameter("shadow_weight", 0.29 * (1.0 - smoothstep(1.0, 24.0, sim.pos.y)))
	var forward := Vector3(sin(sim.yaw), 0, -cos(sim.yaw))
	var side := Vector3(cos(sim.yaw), 0, sin(sim.yaw))
	var swell := OceanSwell.sample(Vector2(sim.pos.x, sim.pos.z), career.clock, 1.0 + squall * 0.72)
	var bob_weight := clampf(1.0 - sim.speed / 26.0, 0.22, 1.0) if sim.wet else 0.0
	var bob_y: float = float(swell["height"]) * bob_weight
	var slope: Vector2 = swell["slope"]
	var wave_pitch := (slope.x * forward.x + slope.y * forward.z) * 0.55 * bob_weight
	var wave_roll := -(slope.x * side.x + slope.y * side.z) * 0.65 * bob_weight
	wake.position = Vector3(sim.pos.x, 0, sim.pos.z)
	wake.rotation.y = -sim.yaw
	wake.visible = sim.wet and sim.speed > 3.0
	wake.scale.z = clampf(sim.speed / 23.0, 0.22, 1.45)
	wake.scale.x = lerpf(0.55, 1.06, smoothstep(6.0, 29.0, sim.speed))
	spray.position = Vector3(sim.pos.x, 0.24, sim.pos.z)
	spray.rotation.y = -sim.yaw
	spray.emitting = sim.wet and sim.on_step
	var spray_span := 1.50 if racer_clipper else (3.15 if heavy_clipper else (1.45 if compact else 2.05))
	step_spray_left.position = Vector3(sim.pos.x, 0.22, sim.pos.z) - side * spray_span - forward * 0.4
	step_spray_left.rotation.y = -sim.yaw
	step_spray_left.emitting = sim.wet and (sim.on_step or sim.speed > 13.5)
	step_spray_right.position = Vector3(sim.pos.x, 0.22, sim.pos.z) + side * spray_span - forward * 0.4
	step_spray_right.rotation.y = -sim.yaw
	step_spray_right.emitting = sim.wet and (sim.on_step or sim.speed > 13.5)
	exhaust.position = Vector3(0.0, 0.82, 0.25) if racer_clipper else (Vector3(0.0, 2.15, 0.35) if heavy_clipper else (Vector3(0.0, 1.72, 0.45) if compact else Vector3(0.0, 1.56, 0.35)))
	exhaust.emission_box_extents = Vector3(0.42, 0.08, 0.30) if racer_clipper else (Vector3(5.6, 0.14, 0.4) if heavy_clipper else (Vector3(0.45, 0.08, 0.35) if compact else Vector3(3.15, 0.08, 0.35)))
	exhaust.emitting = firing
	if exhaust.mesh != null and exhaust.mesh.material is StandardMaterial3D:
		(exhaust.mesh.material as StandardMaterial3D).albedo_color = Color("#4be89c", 0.92) if green_firing else Color("#eef3ec", 0.85)
	var tip_x := 5.15 if racer_clipper else (9.20 if heavy_clipper else (5.32 if compact else 6.76))
	var tip_y := 0.58 if racer_clipper else (2.04 if heavy_clipper else (1.08 if compact else 1.33))
	wing_vapor_left.position = Vector3(-tip_x, tip_y, -0.35)
	wing_vapor_right.position = Vector3(tip_x, tip_y, -0.35)
	var high_g_pull: bool = (not sim.wet) and (not sim.on_deck) and (absf(sim.roll) > 0.24 or sim.dive_ratio > 0.28 or sim.pitch_rate > 0.18 or firing or sim.pitch > 0.23)
	wing_vapor_left.emitting = high_g_pull
	wing_vapor_right.emitting = high_g_pull

	# State-driven heavy-oil diesel soot coughs (firewalling, steep climb load, OR throttle-chop flare!)
	if absf(sim.throttle_rate) > 0.16 or ( not sim.wet and sim.throttle > 0.90 and sim.pitch > 0.12 ):
		_soot_burst_timer = maxf(_soot_burst_timer, 0.28)
	else:
		_soot_burst_timer = maxf(0.0, _soot_burst_timer - dt)
	var soot_active: bool = (_soot_burst_timer > 0.01) and not postcard
	if diesel_soot_left != null and diesel_soot_right != null:
		diesel_soot_left.emitting = soot_active
		diesel_soot_right.emitting = soot_active

	# Stepped V-keel lateral white cel-spray fans & hydrodynamic splashdown hull squat!
	_splash_squat = move_toward(_splash_squat, 0.0, dt * 2.2)
	var show_step_fans: bool = sim.wet and (sim.on_step or (_splash_squat > 0.12 and sim.speed > 10.5))
	if step_fan_left != null and step_fan_right != null:
		step_fan_left.visible = show_step_fans
		step_fan_right.visible = show_step_fans
		if show_step_fans:
			var fan_sc := clampf(sim.speed / 24.0 + _splash_squat * 0.45, 0.65, 1.45)
			step_fan_left.position = Vector3(sim.pos.x, 0.08, sim.pos.z) - side * (spray_span * 0.45)
			step_fan_left.rotation.y = -sim.yaw
			step_fan_left.scale = Vector3.ONE * fan_sc
			step_fan_right.position = Vector3(sim.pos.x, 0.08, sim.pos.z) + side * (spray_span * 0.45)
			step_fan_right.rotation.y = -sim.yaw
			step_fan_right.scale = Vector3.ONE * fan_sc

	var inside_smuggler_cave: bool = SmugglerRun.is_inside_cave(sim.pos)
	audio_cues.boat_sound(sim.throttle, sim.speed, sim.wet, sim.on_step, firing, compact, absf(sim.roll) / 0.58, dt, heavy_clipper, racer_clipper, career.workshop.hull, sim.dive_ratio, inside_smuggler_cave)
	var cradle_y: float = float(career.living_harbour.cradle_lift_height()) if in_cradle_now else 0.0
	var squat_dip: float = -sin(_splash_squat * PI) * 0.24 if sim.wet else 0.0
	var squat_pitch: float = -sin(_splash_squat * PI) * 0.065 if sim.wet else 0.0
	plane.position = sim.pos + Vector3(0.0, (bob_y * (1.0 - clampf(cradle_y, 0.0, 1.0))) + cradle_y + squat_dip, 0.0)
	plane.rotation = Vector3((sim.pitch + sim.plow_pitch + wave_pitch + squat_pitch) * (1.0 - clampf(cradle_y * 0.7, 0.0, 1.0)), -sim.yaw, (sim.roll + wave_roll) * (1.0 - clampf(cradle_y * 0.7, 0.0, 1.0)))
	_update_curling_wingtip_ribbons(tip_x, tip_y, high_g_pull and not postcard)
	var prop_spin_active: bool = (sim.throttle > 0.02 or sim.speed > 1.2 or not sim.wet)
	for d_disc in _prop_blur_discs:
		d_disc.visible = prop_spin_active and albatross_model.visible
	for prop in propellers:
		prop.rotation.z += dt * ((9.5 if prop_spin_active else 1.8) + sim.throttle * 48.0 + (12.0 if firing else 0.0))
	for sprop in sovereign_propellers:
		sprop.rotation.z += dt * (2.2 + sim.throttle * 44.0 + (12.0 if firing else 0.0))
	for gprop in gannet_propellers:
		gprop.rotation.z += dt * (3.0 + sim.throttle * 64.0 + (16.0 if firing else 0.0))

	# Spring-arm chase camera roll lag, steep-dive FOV stretch & splashdown impact compression!
	_cam_roll_lag = lerpf(_cam_roll_lag, float(sim.roll), 1.0 - exp(-dt * 2.4))
	var roll_lag_delta: float = float(sim.roll) - _cam_roll_lag
	var bank_side: float = (4.5 if racer_clipper else (6.6 if heavy_clipper else 5.3)) - float(sim.roll) * 4.2 - roll_lag_delta * 3.4
	var cam_back: float = (15.8 if racer_clipper else (24.5 if heavy_clipper else 18.2)) - sim.dive_ratio * 1.8
	var cam_up: float = (5.2 if racer_clipper else (8.2 if heavy_clipper else 6.2)) + (0.6 if sim.on_step else 0.0) - sin(_splash_squat * PI) * 0.95 + sim.dive_ratio * 1.35
	if inside_smuggler_cave:
		bank_side *= 0.35
		cam_up = minf(cam_up, 5.4)
	# Scale-aware low-angle awe framing near the Living Harbour & beneath LZ-4 Argent Spire!
	var zep_pos: Vector3 = LivingHarbour.zeppelin_pos(career.clock)
	var zep_hd := Vector2(sim.pos.x - zep_pos.x, sim.pos.z - zep_pos.z).length()
	var zep_awe := (1.0 - smoothstep(45.0, 175.0, zep_hd)) * (1.0 - smoothstep(30.0, 95.0, absf((zep_pos.y - 24.0) - sim.pos.y)))
	var harbour_awe: float = (1.0 - smoothstep(18.0, 72.0, float(career.horizontal_distance(sim.pos, Career.HOME)))) * (1.0 if sim.wet and sim.speed < 14.0 else 0.0)
	var awe_blend := clampf(maxf(harbour_awe * 0.75, zep_awe * 0.85), 0.0, 1.0)
	cam_up -= awe_blend * 2.15
	var goal: Vector3 = sim.pos - forward * cam_back + side * bank_side + Vector3.UP * cam_up
	var look_target: Vector3 = sim.pos + forward * 9.0 + Vector3.UP * (0.75 + float(sim.pitch) * 3.5 + awe_blend * 2.95)
	if towing:
		var span: Vector3 = sim.pos.lerp(tether.pod, 0.47)
		goal = span - forward * 8.0 + side * 15.0 + Vector3.UP * 7.0
		look_target = span + forward * 4.0 + Vector3.UP * 1.2
	if postcard:
		goal = sim.pos - forward * 23.0 + side * 10.5 + Vector3.UP * 8.5
		look_target = sim.pos + forward * 12.0 - side * 2.0 + Vector3.UP * 3.4
		look_target.y -= clampf((sim.pos.y - 14.0) * 0.24, 0.0, 16.0)
		if towing:
			var midpoint: Vector3 = sim.pos.lerp(tether.pod, 0.5)
			goal = midpoint - forward * 8.0 + side * 22.0 + Vector3.UP * 7.0
			look_target = midpoint + Vector3.UP * 1.8
	if career.mast_powered() and sim.wet:
		var harbor_range: float = career.horizontal_distance(sim.pos, Career.GROTTO)
		var toward_port: Vector3 = (Career.GROTTO - sim.pos).normalized()
		var look_lift := smoothstep(18.0, 43.0, harbor_range) * (1.0 - smoothstep(105.0, 175.0, harbor_range))
		look_target.y += look_lift * maxf(0.0, forward.dot(toward_port)) * 7.5
	goal.y = maxf(goal.y, 3.0)
	if sim.wet and career.horizontal_distance(sim.pos, Career.GROTTO) < 44.0:
		# Keep the camera out over water when turning beside the cove wall.
		goal.z = maxf(goal.z, Career.GROTTO.z - 4.0)
	var camera_anchor: Vector3 = sim.pos + Vector3.UP * 1.25
	var shake_mag := (cam_shake + (0.045 if firing else 0.0)) * control_settings.camera_shake
	var shake_vec := Vector3(sin(career.clock * 53.0), cos(career.clock * 47.0), 0.0) * shake_mag * 0.35 if not postcard else Vector3.ZERO
	if rigging_mode:
		var snap_c: Vector3 = rig_ground.get("pos", rigging_cursor)
		var rig_cam_goal := snap_c + Vector3(-46.0, 38.0, 54.0)
		cam.position = cam.position.lerp(rig_cam_goal, 1.0 - exp(-dt * 4.5))
		cam.look_at(snap_c + Vector3.UP * 6.0)
	else:
		cam.position = shore.camera_clear(camera_anchor, cam.position.lerp(goal, 1.0 - exp(-dt * 3.1))) + shake_vec
		cam.look_at(look_target)
	if rain_particles != null:
		rain_particles.emitting = squall > 0.15
		if rain_particles.emitting:
			rain_particles.position = cam.global_position + Vector3(0.0, 11.0, 0.0) - cam.global_transform.basis.z * 21.0
	if not postcard:
		cam.rotation.z += sim.roll * 0.13 + roll_lag_delta * 0.16
	var target_fov: float = 59.0 if postcard else (58.0 + clampf(float(sim.speed) / 55.0, 0.0, 1.0) * 4.5 + sim.dive_ratio * 7.8 + (4.5 if firing else 0.0) + (1.2 if sim.step_pop > 0.0 else 0.0) + awe_blend * 4.5)
	cam.fov = lerpf(cam.fov, target_fov, 1.0 - exp(-dt * 4.5))
	var phase := "On runway" if sim.on_deck else ("Afloat" if sim.wet else ("GLIDE %d/3" % glide_thermals.size() if (sim.silent_glide and glide_thermals.size() > 0) else ("SILENT GLIDE" if sim.silent_glide else "Airborne")))
	if sim.on_step:
		phase = "On the step"
	cue.text = active_instruction()
	if flash_time > 0.0:
		cue.text = flash_text
	hud.text = "%s   ·   %3.0f km/h   ·   %3.0f m   ·   Throttle %3.0f%%   ·   %s" % [phase, sim.speed*3.6, maxf(0,sim.pos.y-Flight.WATERLINE), sim.throttle*100, sky_clock.report_at(career.clock)]
	var active_craft_label: String = Regatta.GANNET_NAME if racer_clipper else (Clipper.SOVEREIGN_NAME if heavy_clipper else career.service.craft_name(career.service.active))
	cockpit_hud.update_header(active_craft_label, career.balance(), career.cargo_mass(), sky_clock.report_at(career.clock), flash_time > 0.0, str(_current_biome.get("name", "Sunbreak Shoals")), str(_current_biome.get("danger", "SAFE HAVEN")), bool(_current_biome.get("safe", true)))
	if career.living_harbour.relic_state == "reeling":
		var v_tag: String = "WINCH · SURGE!" if bool(career.living_harbour.is_vent_erupting()) else ("WINCH · VENT!" if bool(career.living_harbour.is_vent_warning()) else "WINCH STRAIN")
		cockpit_hud.set_tow_gauge(float(career.living_harbour.winch_strain), v_tag)
	elif career.tow_glider.is_towing():
		cockpit_hud.set_tow_gauge(career.tow_glider.tension, "TOW TENSION")
	elif not career.rigging.tug_balloon_id.is_empty():
		var tv_frac := clampf(career.rigging.tug_vel.length() / 36.0, 0.15, 1.0)
		cockpit_hud.set_tow_gauge(tv_frac, "BALLOON TUG")
	else:
		cockpit_hud.set_cable_gauge(career.lifelines.spools, career.lifelines.spool_cap(_on_carrier_deck()))
	cockpit_hud.update_flight_instruments(phase, sim.speed, sim.pos.y - Flight.WATERLINE, sim.vs, sim.throttle, sim.steam, firing, sim.on_step, false)
	cockpit_hud.update_workshop_badges(career.workshop.hull, career.workshop.equipped_tags(), false)
	cockpit_hud.update_landing_feedback(landing_badge_text, landing_badge_heavy, landing_badge_time > 0.0)
	update_narrative_beats(dt)
	update_world_signs()

func place_sign(where: Vector3, caption: String) -> Label3D:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = 38
	sign.outline_size = 5
	sign.outline_modulate = Color(Palette.INK, 0.90)
	sign.pixel_size = 0.022
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(CREAM, 0.90)
	add_child(sign)
	sign.position = where
	if caption != "◇":
		world_signs.append({"node": sign, "max_dist": 310.0 if caption.is_empty() else 148.0})
	return sign

func update_world_signs() -> void:
	if cam == null:
		return
	for entry in world_signs:
		var lbl: Label3D = entry["node"]
		if not is_instance_valid(lbl):
			continue
		var alpha := 0.0
		if not postcard:
			var max_d: float = entry["max_dist"]
			var dist := cam.global_position.distance_to(lbl.global_position)
			alpha = 0.90 * (1.0 - smoothstep(max_d * 0.55, max_d, dist))
		lbl.modulate.a = alpha
		lbl.outline_modulate.a = alpha

func make_target_ring() -> void:
	target_ring = Node3D.new()
	add_child(target_ring)
	target_ring_mat = StandardMaterial3D.new()
	target_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	target_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	target_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	target_ring_mat.albedo_color = Color(GOLD, 0.62)
	target_ring_inner_mat = target_ring_mat.duplicate() as StandardMaterial3D
	target_ring_inner_mat.albedo_color = Color(GOLD, 0.35)
	var outer_torus := TorusMesh.new()
	outer_torus.outer_radius = 1.0
	outer_torus.inner_radius = 0.96
	outer_torus.rings = 40
	outer_torus.ring_segments = 6
	target_ring_outer = MeshInstance3D.new()
	target_ring_outer.mesh = outer_torus
	target_ring_outer.material_override = target_ring_mat
	target_ring_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target_ring.add_child(target_ring_outer)
	var inner_torus := TorusMesh.new()
	inner_torus.outer_radius = 0.78
	inner_torus.inner_radius = 0.76
	inner_torus.rings = 32
	inner_torus.ring_segments = 6
	target_ring_inner = MeshInstance3D.new()
	target_ring_inner.mesh = inner_torus
	target_ring_inner.material_override = target_ring_inner_mat
	target_ring_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target_ring.add_child(target_ring_inner)
	target_ring.hide()

func update_target_ring(where: Vector3, airborne: bool, radius: float, ready: bool, shown: bool) -> void:
	if target_ring == null:
		return
	target_ring.visible = shown and not postcard
	if not target_ring.visible:
		return
	var pulse := 0.5 + 0.5 * sin(career.clock * 2.8)
	var base_color := Color("#9df2c6").lerp(GOLD, 0.35) if ready else GOLD
	target_ring_mat.albedo_color = Color(base_color, 0.70 if ready else (0.36 + 0.14 * pulse))
	target_ring_inner_mat.albedo_color = Color(base_color, 0.38 if ready else (0.16 + 0.10 * pulse))
	target_ring.position = where if airborne else Vector3(where.x, 0.30, where.z)
	if airborne and cam != null:
		var flat_to_cam := cam.global_position - target_ring.position
		flat_to_cam.y = 0.0
		if flat_to_cam.length_squared() > 0.01:
			target_ring.rotation = Vector3(PI * 0.5, atan2(flat_to_cam.x, flat_to_cam.z), 0.0)
	else:
		target_ring.rotation = Vector3.ZERO
	target_ring_outer.scale = Vector3.ONE * radius
	target_ring_inner.scale = Vector3.ONE * (radius * (0.76 + 0.14 * pulse))

func make_ports() -> void:
	var crown: Vector3 = Career.CROWN
	for offset in [-7.0, 7.0]:
		solid_box(Vector3(1.7, 33.0, 1.7), crown + Vector3(offset, -16.5, 0), Palette.TIMBER)
	solid_box(Vector3(17.8, 1.0, 6.0), crown, Palette.TIMBER)
	solid_box(Vector3(5.8, 4.4, 5.7), crown + Vector3(0, 2.6, -1.4), CREAM)
	solid_box(Vector3(6.7, 0.55, 6.7), crown + Vector3(0, 4.9, -1.4), RED)
	box(self, Vector3(1.4, 1.25, 0.1), crown + Vector3(0, 2.9, 1.51), GOLD, true)
	place_sign(crown + Vector3(0, 8.8, 0), "CROWN RELAY")
	cormorant.name = "CrownPassage"
	add_child(cormorant)
	var grotto: Vector3 = Career.GROTTO
	grotto_buildings.name = "GrottoBuildings"
	grotto_buildings.position = grotto
	add_child(grotto_buildings)
	place_sign(grotto + Vector3(-2.8, 7.0, -2.25), "WREN’S GROTTO")
	var blink: Vector3 = Career.BLINK
	blink_shoal = Node3D.new()
	add_child(blink_shoal)
	blink_shoal.position = blink + Vector3(-5.0, -4.5, -13.5)
	for i in 7:
		var angle := float(i) * TAU / 7.0
		var height := 1.9 + float(i % 3)
		var rock := barrel(blink_shoal, 2.7, 4.1, height, Vector3(sin(angle) * 5.2, 0.2, cos(angle) * 5.2), Palette.INK, 6)
		ShoreContact.mark_rock(rock, 6, 2.7, 4.1, height)
	make_salvage_view()
	place_sign(blink + Vector3(0, 9.0, 0), "BOILING KETTLE")
	make_lampwick()
	guide = place_sign(Vector3.ZERO, "◇")
	make_target_ring()

func solid_box(size: Vector3, position_in_lagoon: Vector3, tint: Color) -> MeshInstance3D:
	var solid := box(self, size, position_in_lagoon, tint)
	ShoreContact.mark_box(solid)
	return solid

func report_contact() -> void:
	if sim.hard_strike:
		if contact_notice <= 0.0:
			career.workshop.record_contact(true)
		var dropped: bool = career.current_tether().release()
		audio_cues.sound("strain")
		var hull_pct := roundi(career.workshop.hull * 100.0)
		flash(("Hard strike (Hull %d%%). Pod loose and afloat. R calls a tow." if dropped else
			"Hard strike (Hull %d%%). Cargo kept. Repair at Workshop [Tab] or press R for a tow.") % hull_pct)
		contact_notice = 1.0
		save_career()
	elif contact_notice <= 0.0:
		career.workshop.record_contact(false)
		var hull_pct := roundi(career.workshop.hull * 100.0)
		flash("Skimmed a solid surface (Hull %d%%). Ease off and steer clear." % hull_pct)
		contact_notice = 1.0
		save_career()

func check_saved_position() -> void:
	var moved := false
	if shore.inside_shore(sim.pos, sim.yaw):
		career.current_tether().release()
		sim = Flight.new()
		sim.pos = recovery_point()
		moved = true
	if career.lanterns.custody in [Salvage.Custody.TOWED, Salvage.Custody.FLOATING] \
		and shore.pod_inside_shore(career.lanterns.pod):
		career.lanterns.release()
		# A legacy pod inside what is now solid returns to the known water
		# recovery point at the Kettle, still the same cargo and unpaid job.
		career.lanterns.pod = Career.BLINK
		moved = true
	if career.kiln.tow.custody in [Salvage.Custody.TOWED, Salvage.Custody.FLOATING] \
		and shore.pod_inside_shore(career.kiln.tow.pod):
		career.kiln.tow.release()
		career.kiln.tow.pod = Region.KILN_WRECK
		moved = true
	if moved:
		sim.cargo_kg = career.cargo_mass()
		flash("Logbook recovered from a newly solid shoreline. Cargo and progress kept.")
		save_career()

func recovery_point() -> Vector3:
	match career.recovery_mooring:
		Region.NEEDLEHAVEN_ID: return Region.NEEDLEHAVEN
		Region.BELLWATER_ID: return Region.BELLWATER
		Region.RAFT_ID: return Region.RAFT_DESK
		Region.KILN_ID: return Region.KILN_SLIP
		Region.KILN_COVERED_ID: return Region.KILN_COVERED
		Region.ORLOV_ID: return Region.ORLOV_SLIP
		Region.WAYFARER_ID: return career.outpost.world_pos(career.clock) + Vector3(14.0, 0.0, 8.0) if career.outpost.owned else Career.HOME
	return Career.HOME

func recovery_name() -> String:
	match career.recovery_mooring:
		Region.NEEDLEHAVEN_ID: return "Needlehaven"
		Region.BELLWATER_ID: return "Bellwater"
		Region.RAFT_ID: return "Far Lantern"
		Region.KILN_ID: return "Kiln Bay"
		Region.KILN_COVERED_ID: return "Ada’s covered slip"
		Region.ORLOV_ID: return "Port Orlov"
		Region.WAYFARER_ID: return "Wayfarer (%s)" % Outpost.anchor_name(career.outpost.anchor_id)
	return "Jack’s"

func at_wayfarer() -> bool:
	return career.outpost.at_wayfarer(sim.pos, sim.speed, sim.wet, career.clock)

func use_wayfarer_slip() -> void:
	sim.throttle = 0.0
	sim.speed = 0.0
	sim.steam = 1.0
	career.recovery_mooring = Region.WAYFARER_ID
	var patch_note := ""
	if career.workshop.free_touch_up(0.20):
		patch_note = " Field crew patched hull to %d%%." % roundi(career.workshop.hull * 100.0)
	audio_cues.sound("wayfarer_horn")
	audio_cues.sound("lamp")
	flash("Iona: Secured at Wayfarer (%s). Hull serviced, R now tows here.%s" % [Outpost.anchor_name(career.outpost.anchor_id), patch_note])
	save_career()

func at_far_lantern() -> bool:
	return sim.wet and sim.speed <= 8.0 and career.horizontal_distance(sim.pos, Region.RAFT_DESK) <= 18.0

func at_orlov_slip() -> bool:
	return sim.wet and sim.speed <= 8.0 and career.horizontal_distance(sim.pos, Region.ORLOV_SLIP) <= 45.0

func covered_service_available() -> bool:
	return career.night_shift.commissioned() and sim.wet and sim.speed <= 6.0 \
		and career.horizontal_distance(sim.pos, Region.KILN_COVERED) <= 8.0

func kiln_service_available() -> bool:
	return career.kiln.working(career.clock) and career.kiln.is_service_water(sim.pos, sim.speed, sim.wet)

func at_public_slip() -> bool:
	return covered_service_available() or kiln_service_available() or at_orlov_slip() or (sim.wet and sim.speed <= 8.0 and (
		career.horizontal_distance(sim.pos, Region.NEEDLEHAVEN) <= 13.0
		or career.horizontal_distance(sim.pos, Region.BELLWATER) <= 22.0 or at_far_lantern()))

func use_public_slip() -> void:
	# Moor in place in the marked water. A trailing load stays attached.
	sim.throttle = 0.0
	sim.speed = 0.0
	sim.steam = 1.0
	if covered_service_available():
		career.recovery_mooring = Region.KILN_COVERED_ID
	elif kiln_service_available():
		career.recovery_mooring = Region.KILN_ID
	elif at_orlov_slip():
		career.recovery_mooring = Region.ORLOV_ID
		career.orlov.mark_visited()
	elif at_far_lantern():
		career.recovery_mooring = Region.RAFT_ID
	else:
		career.recovery_mooring = Region.BELLWATER_ID if sim.pos.z < -1800.0 else Region.NEEDLEHAVEN_ID
	flash("%s slip. Serviced. R now calls a tow here." % recovery_name())
	save_career()

func report_ferry_arrival() -> void:
	var boat: String = career.service.craft_name(career.service.parked["id"])
	var berth: String = career.service.parked["berth"]
	flash("%s: %s is secured at %s." % [Service.FERRY_CREW, boat, career.service.berth_name(berth)])
	if sim.pos.distance_to(career.service.berth_position(berth)) < 180.0:
		audio_cues.sound("lamp")
	save_career()

func check_dispatch_arrival() -> void:
	var settled: Dictionary = career.advance_dispatch()
	if not settled.is_empty():
		var boat: String = career.service.craft_name(str(settled["craft_id"]))
		var route_name: String = str(settled["route_name"])
		var pay: int = int(settled["pay"])
		audio_cues.sound("coin")
		audio_cues.sound("lamp")
		flash("Nell: Back in the berth with %s! %s settled for +%d scrip." % [boat, route_name, pay])
	var t_settled: Dictionary = career.clipper.advance_tomas(career.clock)
	if not t_settled.is_empty():
		var tboat: String = career.clipper.craft_display_name(str(t_settled["craft_id"]))
		var troute: String = str(t_settled["route_name"])
		var tpay: int = int(t_settled["pay"])
		audio_cues.sound("coin")
		audio_cues.sound("lamp")
		flash("Tomas: Moored %s back at Wren’s buoy! %s settled for +%d scrip." % [tboat, troute, tpay])
	save_career()

func speak(speaker_id: String, line: String, channel := "RADIO", duration := 8.8) -> void:
	if demo:
		return
	cockpit_hud.show_radio(speaker_id, line, channel, duration)
	audio_cues.sound("radio_click")

func flash(message: String) -> void:
	flash_text = message
	flash_time = 4.5
	var parsed: Dictionary = RadioCard.parse_speaker(message)
	if not parsed.is_empty():
		var channel := "QUAYSIDE" if (sim.wet and sim.speed <= 8.0) else "RADIO"
		speak(str(parsed["id"]), str(parsed["line"]), channel, 8.8)

func update_narrative_beats(dt: float) -> void:
	cockpit_hud.tick_radio(dt)
	if demo:
		return
	if not _opening_greeted and career.leg == Career.Leg.LOAD and sim.pos.distance_to(Career.HOME) < 35.0:
		_opening_greeted = true
		speak("jack", "Morning, pilot. Supplies are stacked for Crown Relay — press F when you’re ready to load.", "QUAYSIDE", 8.5)
	var active_pos: Vector3 = career.passage.pos if career.passage.occupied() else sim.pos
	if career.horizontal_distance(active_pos, Region.ORLOV_SLIP) < 220.0:
		if career.orlov.mark_visited():
			save_career()
		if not _orlov_welcomed:
			_orlov_welcomed = true
			speak("vance", "Welcome to Port Orlov, pilot. Sea-level cave slipway below, high dirigible mast above the funicular — open [J] for Charter contracts.", "RADIO", 9.5)
	if career.leg == Career.Leg.COMPLETE and career.service.staffed():
		var cyc: int = career.breach.cycle_index(career.clock)
		var bsite: Dictionary = career.breach.current_site(career.clock)
		if career.fleet.has_base(FleetDispatch.SEISMIC) and career.breach.is_warning(career.clock) and _breach_warned_cycle != cyc:
			_breach_warned_cycle = cyc
			audio_cues.sound("seismic_ping")
			speak("wren", "Seismic Array’s singing! Blink-Island tremor at %s — breaching in %ds. Check the Chart Table [M]." % [str(bsite["name"]), ceili(career.breach.warn_remaining(career.clock))], "RADIO", 9.5)
		elif career.breach.is_active(career.clock) and _breach_active_announced != cyc:
			_breach_active_announced = cyc
			audio_cues.sound("seismic_ping")
			speak("iona", "Steam plume on the horizon! Blink-Island breached at %s — pin it on the Chart Table [M] for a Pre-Surge Vault!" % str(bsite["name"]), "RADIO", 9.5)
	if not career.kiln.working(career.clock):
		return
	var pilot_pos: Vector3 = career.passage.pos if career.passage.occupied() else sim.pos
	var dist_kiln: float = career.horizontal_distance(pilot_pos, Region.KILN_SLIP)
	if career.night_shift.ferry_called() and career.night_shift.ferry_progress(career.clock) >= 0.96 and not _kiln_ferry_announced:
		_kiln_ferry_announced = true
		if dist_kiln < 480.0:
			audio_cues.sound("ferry_horn")
			audio_cues.sound("lamp")
			speak("mara", "Cinder Bell’s fast to the lit walkway and passengers are stepping ashore! You got Kiln Bay working again — Ada’s posting fresh runs if you’re staying.", "QUAYSIDE", 10.5)
	if dist_kiln > 520.0:
		_kiln_visit_zone = false
	elif dist_kiln < 320.0 and not _kiln_visit_zone:
		_kiln_visit_zone = true
		if career.night_shift.ferry_home(career.clock) and _kiln_ferry_announced:
			speak("mara", "Welcome back to Kiln Bay! Cinder Bell’s moored at the lit walkway — our crew’s ashore and the board & workshop are open.", "RADIO", 9.5)
		elif not career.night_shift.ferry_called() and not _kiln_cold_hailed:
			_kiln_cold_hailed = true
			audio_cues.sound("ferry_horn", 0.94)
			speak("mara", "Holding outside the mouth in Cinder Bell — Ada’s recovery slip is cold. Get that hoist kit to her quay and we can steam inside.", "RADIO", 9.5)

func update_career(dt: float, pressed: Dictionary) -> void:
	flash_time = maxf(0.0, flash_time - dt)
	var choice := 1 if pressed.get(KEY_1, false) else (2 if pressed.get(KEY_2, false) else 0)
	if not demo and apply_board_keys(pressed):
		pressed = {}
		choice = 0
	if career.leg == Career.Leg.COMPLETE and choice > 0 and not demo:
		start_charter(choice)
	if not demo:
		if pressed.get(KEY_T, false) and rescue_wait_allowed():
			wait_for_rescue()
		if pressed.get(KEY_Q, false):
			if career.service.active != Service.MOTH:
				flash("South Shoulder chart is for Moth. Use the west pilot lights.")
			elif not chart_south and not Kiln.south_open(career.clock):
				flash("South Shoulder closed. Use the west pilot lights.")
			else:
				chart_south = not chart_south
				chart_kiln = chart_south or chart_kiln
				chart_home = false
		if pressed.get(KEY_V, false) and board_mode.is_empty() and _can_regional_trade():
			_handle_regional_trade()
			return
		if pressed.get(KEY_H, false) and board_mode.is_empty() and sim.on_deck and sim.speed <= 10.0 and career.leviathan.is_on_deck(sim.pos):
			_enter_leviathan_helm()
			return
		if pressed.get(KEY_E, false) and board_mode.is_empty() and career.lanterns.custody != Salvage.Custody.TOWED and _can_walk_here():
			_enter_pilot_walk()
			return
		if pressed.get(KEY_I, false) and board_mode.is_empty():
			_toggle_rigging_mode()
		if pressed.get(KEY_N, false) and board_mode.is_empty():
			if not career.rigging.towing_from_id.is_empty() or not career.rigging.nearest_node(sim.pos, 68.0).is_empty():
				_fly_cable_verb()
			else:
				chart_basin = not chart_basin
				if chart_basin:
					chart_kiln = false
		elif board_port() == "Port Orlov":
			if pressed.get(KEY_1, false):
				var ores: Dictionary = career.orlov.start_plane_contract(Orlov.Contract.NAPHTHA_PEACEFUL)
				if bool(ores.get("ok", false)):
					board_mode = ""
					sim.cargo_kg = career.cargo_mass()
					audio_cues.sound("lamp")
					save_career()
				flash(str(ores.get("message", "")))
			elif pressed.get(KEY_2, false):
				var ores2: Dictionary = career.orlov.start_plane_contract(Orlov.Contract.BLOCKADE_CONTESTED)
				if bool(ores2.get("ok", false)):
					board_mode = ""
					sim.cargo_kg = career.cargo_mass()
					corsair_view.spawn_for_run(sim.pos)
					audio_cues.sound("escort_call")
					save_career()
				flash(str(ores2.get("message", "")))
			elif pressed.get(KEY_3, false):
				var gres: Dictionary = career.workshop.buy_green_throttle(career.balance())
				if bool(gres.get("ok", false)):
					audio_cues.sound("coin")
					audio_cues.sound("steam")
					sim.apply_tuning(career.workshop.flight_tuning())
					save_career()
				else:
					audio_cues.sound("strain", 0.85)
				flash(str(gres.get("message", "")))
			elif pressed.get(KEY_X, false) and career.orlov.active():
				var sres: String = career.orlov.stand_down()
				corsair_view.reset_encounter()
				sim.cargo_kg = career.cargo_mass()
				flash(sres)
				save_career()
		if pressed.get(KEY_V, false):
			var handover: String = career.handle_packet(sim.pos, sim.speed, sim.wet)
			if not handover.is_empty():
				sim.cargo_kg = career.cargo_mass()
				flash(handover)
				save_career()
		if pressed.get(KEY_Z, false):
			var survey_result: String = career.handle_survey(sim.pos, sim.speed, sim.wet)
			if not survey_result.is_empty():
				sim.cargo_kg = career.cargo_mass()
				audio_cues.sound("lamp")
				flash(survey_result)
				save_career()
		salvage_controls(pressed)
		if pressed.get(KEY_U, false):
			handle_wingman_key()
		if pressed.get(KEY_P, false) and board_mode.is_empty():
			var pres: Dictionary = career.regatta.snap_postcard(sim.pos)
			if bool(pres.get("ok", false)):
				audio_cues.sound("shutter")
				audio_cues.sound("coin")
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(pres.get("message", "")))
		if pressed.get(KEY_L, false) and board_mode.is_empty() and sim.wet and SmugglerRun.is_inside_cave(sim.pos):
			var l_res: Dictionary = career.smuggler_run.toggle_smuggler_livery()
			if bool(l_res.get("ok", false)):
				audio_cues.sound("wrench")
				sync_workshop_visuals()
				save_career()
			flash(str(l_res.get("message", "")))
		if pressed.get(KEY_X, false) and board_mode.is_empty():
			if career.regatta.racing():
				var wmsg: String = career.regatta.withdraw_race()
				if not wmsg.is_empty():
					audio_cues.sound("radio_click")
					flash(wmsg)
			elif career.outpost.sos_active():
				var smsg: String = career.outpost.stand_down_sos()
				if not smsg.is_empty():
					sim.cargo_kg = career.cargo_mass()
					audio_cues.sound("radio_click")
					flash(smsg)
					save_career()
			elif career.outpost.mail_aboard:
				var mmsg: String = career.outpost.drop_mail()
				if not mmsg.is_empty():
					sim.cargo_kg = career.cargo_mass()
					audio_cues.sound("radio_click")
					flash(mmsg)
					save_career()
			elif career.bases.express_active():
				var emsg: String = career.bases.cancel_express()
				if not emsg.is_empty():
					sim.cargo_kg = career.cargo_mass()
					audio_cues.sound("radio_click")
					flash(emsg)
					save_career()
		if pressed.get(KEY_H, false) and at_public_slip():
			use_public_slip()
	if pressed.get(KEY_F, false) and not demo:
		var result := ""
		var settled_handoff := false
		var breach_ready: bool = career.leg == Career.Leg.COMPLETE and career.service.staffed()
		var vault_dock: Vector3 = career.outpost.world_pos(career.clock) if (career.outpost.derrick_built and at_wayfarer()) else Career.GROTTO
		if career.breach.can_deliver(sim.pos, sim.speed, sim.wet, vault_dock):
			var bpay: Dictionary = career.breach.deliver(sim.pos, sim.speed, sim.wet, vault_dock)
			result = str(bpay.get("message", ""))
			audio_cues.sound("coin")
			audio_cues.sound("lamp")
			settled_handoff = true
		elif sim.wet and sim.speed <= 12.5 and not career.salvage_hoist.nearest_surfaced(sim.pos).is_empty():
			var sh_res: Dictionary = career.salvage_hoist.claim_surfaced(sim.pos, sim.speed, sim.wet)
			if bool(sh_res.get("ok", false)):
				result = str(sh_res.get("message", ""))
				audio_cues.sound("coin")
				audio_cues.sound("lamp")
				speak(str(sh_res["site"]["speaker"]), result, "SALVAGE", 7.5)
				settled_handoff = true
		elif not sim.wet and not career.living_harbour.nearest_mooring_ring(sim.pos, career.clock).is_empty():
			var zres: Dictionary = career.living_harbour.grapple_zeppelin_mooring()
			if bool(zres.get("ok", false)):
				result = str(zres.get("message", ""))
				audio_cues.sound("zeppelin_horn")
				audio_cues.sound("coin")
				speak("sera" if bool(zres.get("had_wager", false)) else "jack", result, "SKY-LINER", 8.5)
				settled_handoff = true
			else:
				audio_cues.sound("strain", 0.85)
				result = str(zres.get("message", ""))
		elif sim.wet and sim.speed <= 5.5 and career.living_harbour.near_drydock_cradle(sim.pos) and (career.leg == Career.Leg.COMPLETE or career.living_harbour.relic_state == "slung" or career.workshop.needs_repair()):
			var dd_res: Dictionary = career.living_harbour.trigger_drydock_cradle(career.workshop, career.balance())
			if bool(dd_res.get("ok", false)):
				result = str(dd_res.get("message", ""))
				audio_cues.sound("weld_strike")
				audio_cues.sound("winch_clank")
				if int(dd_res.get("pay", 0)) > 0:
					audio_cues.sound("coin")
				speak("wren", result, "DRYDOCK", 8.5)
				settled_handoff = true
			else:
				result = str(dd_res.get("message", ""))
		elif sim.wet and sim.speed <= 6.5 and SmugglerRun.near_cave_slip(sim.pos):
			var s_settle: Dictionary = career.smuggler_run.settle_run_at_cave_slip()
			if bool(s_settle.get("ok", false)):
				career.workshop.free_touch_up(0.35)
				sync_workshop_visuals()
				audio_cues.sound("coin")
				audio_cues.sound("harbour_wake")
				var pay_s: int = int(s_settle["payout"])
				var liv_note := " Unlocked Smuggler Mustard-Gold & Deep Navy livery [L]!" if bool(s_settle.get("unlocked_livery", false)) else ""
				result = "Bruno: Blackwater Smuggler’s Run complete in %.1fs (%d/3 bonus beats) — +%d scrip!%s" % [float(s_settle["elapsed"]), int(s_settle["beats_hit"]), pay_s, liv_note]
				speak("bruno", result, "BLACKWATER CAVE", 9.0)
				settled_handoff = true
			elif not bool(career.smuggler_run.contraband_active):
				var cb_res: Dictionary = career.smuggler_run.accept_contraband()
				sim.cargo_kg = career.cargo_mass()
				audio_cues.sound("hook")
				result = str(cb_res.get("message", ""))
				speak("bruno", result, "BLACKWATER CAVE", 8.5)
				settled_handoff = true
			else:
				result = "Bruno: Deliver that 290 kg Heavy-Oil Manifold to Barnacle Jack’s or Port Orlov [F], or taxi aft to the Cave Hoist [F] to re-launch above the cloud sea!"
		elif sim.wet and sim.speed <= 6.5 and SmugglerRun.near_cave_relaunch(sim.pos):
			sim.pos = SmugglerRun.CLOUD_LAUNCH_POS
			sim.yaw = SmugglerRun.CLOUD_LAUNCH_YAW
			sim.wet = false
			sim.on_step = false
			sim.has_flown = true
			sim.speed = 38.0
			sim.vs = -1.5
			sim.pitch = -0.06
			sim.roll = 0.0
			sim.throttle = 0.82
			var rl_fwd := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw))
			cam.position = sim.pos - rl_fwd * 18.2 + Vector3(0.0, 6.2, 0.0)
			career.smuggler_run.start_cloud_dive(sim.pos)
			audio_cues.sound("dreadnought_horn")
			result = "Bruno: Hoisted clear above the sunlit cumulonimbus sea — bank beneath HMS Leviathan Crown and dive for the Archway!"
			speak("bruno", result, "SMUGGLER RUN", 8.0)
		elif sim.wet and sim.speed <= 6.5 and bool(career.smuggler_run.contraband_active) and (career.horizontal_distance(sim.pos, Career.HOME) <= 34.0 or career.horizontal_distance(sim.pos, Region.ORLOV_SLIP) <= 45.0):
			var p_lbl := "Barnacle Jack’s" if career.horizontal_distance(sim.pos, Career.HOME) <= 34.0 else "Port Orlov"
			var d_cb: Dictionary = career.smuggler_run.deliver_contraband(p_lbl)
			sim.cargo_kg = career.cargo_mass()
			audio_cues.sound("coin")
			audio_cues.sound("lamp")
			result = str(d_cb.get("message", ""))
			speak("jack" if p_lbl.begins_with("Barnacle") else "vance", result, "CONTRABAND", 8.5)
			settled_handoff = true
		elif sim.wet and sim.speed <= 5.5 and career.living_harbour.near_reef_derrick(sim.pos) and career.living_harbour.relic_state != "reeling":
			var dr_res: Dictionary = career.living_harbour.start_derrick_salvage()
			if bool(dr_res.get("ok", false)):
				audio_cues.sound("hook")
				audio_cues.sound("winch_clank")
				result = str(dr_res.get("message", ""))
				speak("jack", result, "REEF DERRICK", 8.0)
			else:
				audio_cues.sound("strain", 0.85)
				result = str(dr_res.get("message", ""))
		elif career.tow_glider.is_adrift() and Vector2(sim.pos.x - career.tow_glider.pos.x, sim.pos.z - career.tow_glider.pos.z).length() <= TowGlider.REHOOK_RADIUS:
			var rh: Dictionary = career.tow_glider.rehook(sim.pos, sim.yaw)
			if bool(rh.get("ok", false)):
				audio_cues.sound("hook")
				result = str(rh.get("message", ""))
		elif career.bases.can_deliver_express(sim.pos, sim.speed, sim.on_deck):
			var epay: Dictionary = career.bases.deliver_express(sim.pos, sim.speed, sim.on_deck)
			result = str(epay.get("message", ""))
			audio_cues.sound("coin")
			audio_cues.sound("lamp")
			settled_handoff = true
		elif career.outpost.can_deliver_sos(sim.pos, sim.speed, sim.wet, Career.GROTTO, career.clock):
			var spay: Dictionary = career.outpost.deliver_sos(sim.pos, sim.speed, sim.wet, Career.GROTTO, career.clock)
			result = str(spay.get("message", ""))
			audio_cues.sound("coin")
			audio_cues.sound("lamp")
			settled_handoff = true
		elif career.outpost.can_deliver_mail(sim.pos, sim.speed, sim.wet, Career.GROTTO, career.clock):
			var mpay: Dictionary = career.outpost.deliver_mail(sim.pos, sim.speed, sim.wet, Career.GROTTO, career.clock)
			result = str(mpay.get("message", ""))
			audio_cues.sound("coin")
			audio_cues.sound("lamp")
			settled_handoff = true
		elif career.outpost.can_pickup_sos(sim.pos, sim.speed, sim.wet):
			var sos_cov: bool = wingman_view.active() and wingman_view.mode == wingman_view.Mode.COVER
			var spick: Dictionary = career.outpost.pickup_sos(sim.pos, sim.speed, sim.wet, sos_cov)
			result = str(spick.get("message", ""))
			if chart_pin_id == "sos_flare":
				chart_pin_id = ""
				chart_pin_pos = Vector3.ZERO
				chart_pin_name = ""
			audio_cues.sound("hook")
			audio_cues.sound("harbour_wake")
			settled_handoff = true
		elif career.outpost.can_snag_mail(sim.pos, sim.wet, career.clock):
			var smail: Dictionary = career.outpost.snag_mail(sim.pos, sim.wet, career.clock)
			result = str(smail.get("message", ""))
			if chart_pin_id == "convoy":
				chart_pin_id = ""
				chart_pin_pos = Vector3.ZERO
				chart_pin_name = ""
			audio_cues.sound("hook")
			audio_cues.sound("lamp")
			settled_handoff = true
		elif career.clipper.can_deliver_heavy(sim.pos, sim.speed, sim.wet):
			var hpay: Dictionary = career.clipper.deliver_heavy(sim.pos, sim.speed, sim.wet)
			result = str(hpay.get("message", ""))
			audio_cues.sound("coin")
			audio_cues.sound("lamp")
			settled_handoff = true
		elif career.orlov.can_deliver_plane(sim.pos, sim.speed, sim.wet, Career.GROTTO):
			var opay: Dictionary = career.orlov.deliver_plane(sim.pos, sim.speed, sim.wet, Career.GROTTO)
			result = str(opay.get("message", ""))
			corsair_view.reset_encounter()
			audio_cues.sound("coin")
			audio_cues.sound("lamp")
			settled_handoff = true
		elif career.breach.can_salvage(sim.pos, sim.speed, sim.wet, career.clock, breach_ready):
			var has_cover: bool = wingman_view.active() and wingman_view.mode == wingman_view.Mode.COVER
			result = career.breach.salvage(sim.pos, sim.speed, sim.wet, career.clock, breach_ready, has_cover)
			if not result.is_empty():
				if chart_pin_id == "blink_breach":
					chart_pin_id = ""
					chart_pin_pos = Vector3.ZERO
					chart_pin_name = ""
				audio_cues.sound("hook")
				audio_cues.sound("harbour_wake")
				settled_handoff = true
		elif career.night_shift.active():
			var returning_gauges: bool = career.night_shift.stage == Shift.Stage.GAUGE_HOME
			var shift_load = career.night_shift.tow
			var was_recovering: bool = career.night_shift.recovering()
			var ferry_was_called: bool = career.night_shift.ferry_called()
			result = career.handle_night_shift(sim.pos, sim.speed, sim.wet, not was_recovering or shore.tether_clear(sim.pos, shift_load.pod))
			if not result.is_empty():
				if returning_gauges and not career.service.transferring():
					chart_south = false
					chart_kiln = false
					chart_home = false
				if not ferry_was_called and career.night_shift.ferry_called():
					chart_south = false
					audio_cues.sound("harbour_wake")
					audio_cues.sound("ferry_horn")
				else:
					audio_cues.sound("hook" if shift_load.custody == Salvage.Custody.TOWED else "lamp")
				settled_handoff = shift_load.custody != Salvage.Custody.TOWED
		elif career.kiln.active() and (career.kiln.tow.custody == Salvage.Custody.TOWED \
			or career.kiln.tow.can_hook(sim.pos, sim.speed, sim.wet, false)):
			var was_towed: bool = career.kiln.tow.custody == Salvage.Custody.TOWED
			result = career.handle_kiln(sim.pos, sim.speed, sim.wet, was_towed or shore.tether_clear(sim.pos, career.kiln.tow.pod))
			if career.kiln.delivered():
				sim.throttle = 0.0
				sim.speed = 0.0
				audio_cues.sound("lamp")
				settled_handoff = true
			elif career.kiln.tow.custody == Salvage.Custody.TOWED:
				audio_cues.sound("winch" if was_towed else "hook")
		elif career.survey.active() and career.survey_action(sim.pos, sim.speed, sim.wet).begins_with("Z"):
			result = career.handle_survey(sim.pos, sim.speed, sim.wet)
			if not result.is_empty():
				audio_cues.sound("lamp")
				settled_handoff = true
		elif career.escort.return_pending() and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
			result = career.escort_debrief()
			settled_handoff = not result.is_empty()
		elif career.service.underway():
			result = career.attend_rescue(sim.pos, sim.speed, sim.wet)
			if not result.is_empty():
				audio_cues.sound("lamp" if career.service.staffed() else "hook")
				settled_handoff = true
		elif career.charter.accepted != Charter.NONE:
			var reward: int = career.charter.deliver(sim.pos, sim.speed, sim.wet, career.clock)
			if reward > 0:
				result = "Lampwick delivery logged. +%d scrip. More work back at the Grotto." % reward
				settled_handoff = true
		elif career.carrying_packet() and not career.packet_offer(sim.pos, sim.speed, sim.wet).is_empty():
			result = career.handle_packet(sim.pos, sim.speed, sim.wet)
			if not result.is_empty():
				audio_cues.sound("lamp")
				settled_handoff = true
		elif career.leg == Career.Leg.BLINK_RUN \
			and career.lanterns.can_hook(sim.pos, sim.speed, sim.wet, career.window_open()) \
			and not shore.tether_clear(sim.pos, career.lanterns.pod):
			result = "The shore blocks the grapple. Approach from open water."
		else:
			var before: int = career.lanterns.custody
			result = career.act(sim.pos, sim.speed, sim.wet)
			if not result.is_empty():
				if career.lanterns.custody == Salvage.Custody.DELIVERED and before != Salvage.Custody.DELIVERED:
					audio_cues.sound("lamp")
					result = "Wren: You brought the relay home. Watch the mast. I’ll signal the incoming tender. +135 scrip."
					settled_handoff = true
				elif career.lanterns.custody == Salvage.Custody.TOWED:
					audio_cues.sound("hook" if before != Salvage.Custody.TOWED else "winch")
				else:
					settled_handoff = true
		if result.is_empty() and not career.bases.cave_at(sim.pos, sim.wet, sim.speed).is_empty():
			var cspot: Dictionary = career.bases.cave_at(sim.pos, sim.wet, sim.speed)
			var cres: Dictionary = career.bases.chart_cave(str(cspot["id"]))
			result = str(cres.get("message", ""))
			audio_cues.sound("coin")
			audio_cues.sound("lamp")
			settled_handoff = true
		if result.is_empty() and handoff_cooldown <= 0.0:
			var packet_pickup: String = career.packet_offer(sim.pos, sim.speed, sim.wet)
			if not packet_pickup.is_empty():
				result = career.handle_packet(sim.pos, sim.speed, sim.wet)
				if not result.is_empty():
					audio_cues.sound("lamp")
					settled_handoff = true
			elif career.service.staffed() and not sim.wet and sim.pos.distance_to(career.passage.hook_position()) <= 42.0 \
				and career.passage.capture_status(sim, career.clock).is_empty():
				try_trapeze()
				if career.passage.occupied():
					render_cormorant(dt, true)
					return
			elif at_lagoon_buoy():
				toggle_sovereign_helm()
				result = "__handled__"
			elif at_gannet_slip():
				toggle_gannet_helm()
				result = "__handled__"
			elif at_wayfarer():
				use_wayfarer_slip()
				result = "__handled__"
			elif sim.on_deck and sim.speed <= 8.0 and not career.bases.site_at(sim.pos).is_empty():
				var msite: Dictionary = career.bases.site_at(sim.pos)
				var msid: String = str(msite["id"])
				if career.bases.has_tier(msid, "pad"):
					sim.steam = 1.0
					if career.workshop.hull < 0.99:
						career.workshop.hull = minf(1.0, career.workshop.hull + 0.20)
				board_mode = "mesa_bases"
				sim.throttle = 0.0
				audio_cues.sound("radio_click")
				result = "__handled__"
			elif sim.on_deck and sim.speed <= 8.0 and not career.bases.airfield_at(sim.pos).is_empty():
				var afs: Dictionary = career.bases.airfield_at(sim.pos)
				sim.steam = 1.0
				if not career.bases.express_active():
					var ares: Dictionary = career.bases.accept_express(str(afs["id"]))
					if bool(ares.get("ok", false)):
						sim.cargo_kg = career.cargo_mass()
						audio_cues.sound("lamp")
						result = str(ares.get("message", ""))
						settled_handoff = true
				else:
					audio_cues.sound("steam")
					result = "%s strip service: ground crew checked you over." % str(afs["name"])
			elif sim.on_deck and sim.speed <= 10.0 and career.leviathan.is_on_deck(sim.pos):
				sim.steam = 1.0
				career.workshop.hull = minf(1.0, career.workshop.hull + 0.30)
				audio_cues.sound("steam")
				result = "CSS Sovereign Dawn flight-deck crew patched your hull. Press [H] for Carrier Helm or [E] to walk deck."
			elif sim.on_deck and sim.speed <= 8.0 and not grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed).is_empty():
				var shub: Dictionary = grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed)
				sim.steam = 1.0
				var patch_s := ""
				if career.workshop.hull < 0.99:
					career.workshop.hull = minf(1.0, career.workshop.hull + 0.25)
					patch_s = " & hull patched to %d%%" % roundi(career.workshop.hull * 100.0)
				audio_cues.sound("steam")
				result = "%s deck crew serviced the aircraft%s. [Tab] Workshop open." % [str(shub["name"]), patch_s]
			elif career.rigging.pending_scrip > 0 and not career.rigging.nearest_node(sim.pos, 85.0).is_empty():
				var cres: Dictionary = career.rigging.collect_earnings()
				if bool(cres.get("ok", false)):
					audio_cues.sound("coin")
					result = str(cres["message"])
			elif at_public_slip():
				use_public_slip()
				result = "__handled__"
			elif career.service.staffed() and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
				berth_at_staff_slip()
				result = "__handled__"
			elif can_berth():
				berth_at_sea_slip()
				result = "__handled__"
		if result == "__handled__":
			pass
		elif not result.is_empty():
			sim.cargo_kg = career.cargo_mass()
			if settled_handoff:
				handoff_cooldown = 0.35
			flash(result)
			save_career()
		else:
			var hint_msg := build_approach_coach(career.target(), career.place(), career.horizontal_distance(sim.pos, career.target()))
			flash(hint_msg if not hint_msg.is_empty() else ("Press J to open the %s board." % board_port() if not board_port().is_empty() else "Close on the beacon ring and match the approach shown."))
	update_world_structures(dt)
	career.service.track(sim.pos)
	var rescue_active: bool = career.service.underway()
	var escort_active: bool = career.escort.underway()
	var surveying: bool = career.survey.active()
	var shift_active: bool = career.night_shift.active()
	var kiln_job: bool = career.kiln.active() or shift_active
	var vault_aboard: bool = career.breach.custody == BlinkBreach.Custody.ABOARD
	var orlov_aboard: bool = career.orlov.plane_active()
	var heavy_aboard: bool = career.clipper.heavy_active()
	var racing_cup: bool = career.regatta.racing()
	var sos_live: bool = career.outpost.sos_active()
	var mail_live: bool = career.outpost.mail_aboard
	var express_live: bool = career.bases.express_active()
	var active: bool = career.charter.accepted != Charter.NONE
	var charting_kiln: bool = chart_kiln and not active and not career.carrying_packet() \
		and not kiln_job and not surveying and not rescue_active and not escort_active and not vault_aboard and not orlov_aboard and not heavy_aboard and not racing_cup and not sos_live and not mail_live and not express_live
	var viewing_carrier: bool = not active and not career.carrying_packet() and not charting_kiln and not kiln_job and not surveying and not escort_active and not vault_aboard and not orlov_aboard and not heavy_aboard and not racing_cup and not sos_live and not mail_live and not express_live and career.service.staffed() \
		and (carrier_chart or (chart_pin_id.is_empty() and sim.pos.distance_to(career.passage.hook_position()) < 135.0)) and not rescue_active
	var to_basin: bool = career.carrying_packet() or (chart_basin and career.leg == Career.Leg.COMPLETE and not active)
	var target: Vector3 = career.charter.target() if active else career.target()
	var sos_dest_wayfarer := false
	var mail_dest_name := "Wren’s Grotto"
	if racing_cup:
		target = career.regatta.current_gate_pos()
	elif heavy_aboard:
		target = career.clipper.heavy_target()
	elif express_live:
		target = career.bases.express_target_pos()
	elif sos_live:
		if career.outpost.sos_stage == Outpost.SosStage.SIGNAL:
			target = career.outpost.current_sos_site()["pos"]
		else:
			target = Career.GROTTO
			if career.outpost.anchored(career.clock) and career.horizontal_distance(sim.pos, career.outpost.world_pos(career.clock)) < career.horizontal_distance(sim.pos, Career.GROTTO):
				target = career.outpost.world_pos(career.clock)
				sos_dest_wayfarer = true
	elif mail_live:
		target = Career.GROTTO
		mail_dest_name = "Wren’s Grotto"
		var best_md: float = career.horizontal_distance(sim.pos, Career.GROTTO)
		if career.horizontal_distance(sim.pos, Region.ORLOV_SLIP) < best_md:
			best_md = career.horizontal_distance(sim.pos, Region.ORLOV_SLIP)
			target = Region.ORLOV_SLIP
			mail_dest_name = "Port Orlov"
		if career.outpost.anchored(career.clock) and career.horizontal_distance(sim.pos, career.outpost.world_pos(career.clock)) < best_md:
			target = career.outpost.world_pos(career.clock)
			mail_dest_name = "Wayfarer Outpost"
	elif vault_aboard or orlov_aboard:
		target = Career.GROTTO
		if vault_aboard and career.outpost.derrick_built and career.outpost.anchored(career.clock) and career.horizontal_distance(sim.pos, career.outpost.world_pos(career.clock)) < career.horizontal_distance(sim.pos, Career.GROTTO):
			target = career.outpost.world_pos(career.clock)
	elif escort_active:
		target = Service.STAFF_SLIP if career.escort.return_pending() else career.passage.hook_position()
	elif shift_active:
		target = career.night_shift.target(sim.pos)
	elif kiln_job:
		target = career.kiln.target(sim.pos)
	elif charting_kiln:
		target = Region.kiln_departure(sim.pos, Service.STAFF_SLIP) if chart_home else Region.kiln_approach(sim.pos, Region.KILN_SLIP)
	elif surveying:
		target = career.survey.waypoint(sim.pos, Service.STAFF_SLIP)
	elif viewing_carrier:
		target = career.passage.hook_position()
	elif rescue_active:
		target = career.service.return_target(sim.pos) if career.service.rescue == Service.Rescue.ABOARD else (Service.PUNT if career.service.reached_mark else career.service.mark())
	elif to_basin:
		target = Region.basin_waypoint(sim.pos, career.packet == Career.Packet.REPLY, Charter.HARBOR)
	var smuggler_hud_active: bool = career.leg == Career.Leg.COMPLETE and not active and not racing_cup and not heavy_aboard and not express_live and not sos_live and not mail_live and not vault_aboard and not orlov_aboard and not escort_active and not shift_active and not kiln_job and not charting_kiln and not surveying and not viewing_carrier and not rescue_active and not to_basin and chart_pin_id.is_empty() and (career.smuggler_run.run_active or career.smuggler_run.contraband_active)
	if smuggler_hud_active:
		if career.smuggler_run.run_active:
			if sim.pos.z < 1275.0:
				target = SmugglerRun.dreadnought_pos(career.clock) + Vector3(0.0, -26.0, 0.0)
			elif sim.pos.z < 1955.0:
				target = SmugglerRun.ARCH_CENTER
			elif sim.pos.z < 2265.0:
				target = SmugglerRun.BLAST_DOOR_POS
			else:
				target = SmugglerRun.CAVE_SLIP_POS
		else:
			target = Region.ORLOV_SLIP if career.horizontal_distance(sim.pos, Region.ORLOV_SLIP) < career.horizontal_distance(sim.pos, Career.HOME) else Career.HOME
	var pin_active: bool = not chart_pin_id.is_empty() and career.leg == Career.Leg.COMPLETE \
		and not racing_cup and not sos_live and not mail_live and not express_live and not vault_aboard and not orlov_aboard and not heavy_aboard and not active and not rescue_active and not escort_active and not surveying and not kiln_job \
		and not charting_kiln and not viewing_carrier and not to_basin
	if pin_active:
		if chart_pin_id == "wayfarer" and career.outpost.owned:
			chart_pin_pos = career.outpost.world_pos(career.clock)
		elif chart_pin_id == "convoy":
			chart_pin_pos = Outpost.convoy_pose(career.clock)["pos"]
		elif chart_pin_id == "leviathan":
			chart_pin_pos = career.leviathan.pos + Vector3.UP * Leviathan.DECK_OFFSET_Y
		elif chart_pin_id == "ironhook" and career.fortress.boss_alive:
			chart_pin_pos = career.fortress.boss_pos
		if career.horizontal_distance(sim.pos, chart_pin_pos) <= (62.0 if chart_pin_id == "convoy" else 48.0):
			var arrived := chart_pin_name
			chart_pin_id = ""
			chart_pin_pos = Vector3.ZERO
			chart_pin_name = ""
			pin_active = false
			audio_cues.sound("lamp")
			flash("Arrived at %s. Chart pin cleared." % arrived)
		else:
			target = chart_pin_pos
	_last_active_target = target
	var south_guidance: bool = chart_south and career.service.active == Service.MOTH \
		and (charting_kiln or career.night_shift.stage == Shift.Stage.GAUGE or (career.night_shift.stage == Shift.Stage.PARTS and career.night_shift.ridge_kit))
	if south_guidance and not Kiln.south_open(career.clock) and sim.pos.z > Region.KILN_SOUTH_SLOT.z + 20.0:
		chart_south = false
		south_guidance = false
		flash("South Shoulder closed. Wave off to the west pilot lights.")
	if south_guidance:
		if sim.pos.z > Region.KILN_SOUTH_LEAD.z + 18.0:
			target = Region.KILN_SOUTH_LEAD
		elif sim.pos.z > Region.KILN_SOUTH_SLOT.z + 15.0:
			target = Region.KILN_SOUTH_SLOT
		elif sim.pos.z > Region.KILN_SOUTH_EXIT.z + 18.0:
			target = Region.KILN_SOUTH_EXIT
	guide.position = target + Vector3.UP * 13
	var range_m: float = career.horizontal_distance(sim.pos, target)
	guide.visible = not postcard and range_m > 50.0
	var bearing := wrapf(atan2(target.x - sim.pos.x, -(target.z - sim.pos.z)) - sim.yaw, -PI, PI)
	var direction := "↑" if absf(bearing) < 0.2 else ("→" if bearing > 0.0 else "←")
	var approach := "Set down below 43 km/h"
	match career.leg:
		Career.Leg.LOAD: approach = "F  Load supplies while afloat"
		Career.Leg.CROWN_RUN: approach = "F  Lower supplies in flight · 8–58 m"
		Career.Leg.GROTTO_RUN: approach = "F  Fit regulator · afloat below 43 km/h"
		Career.Leg.LANTERNS_OFFER: approach = "J  Read the job board or F  Accept"
		Career.Leg.BLINK_RUN:
			approach = "Tow home · F  Unload below 43 km/h" if career.lanterns.custody == Salvage.Custody.TOWED else "F  Grapple within 18 m · afloat below 43 km/h"
		Career.Leg.RETURN_RELIC: approach = "F  Unload · afloat below 43 km/h"
	if active and career.charter.accepted == Charter.PUMPS:
		approach = "Air: 5–47 m"
	var place_name: String = career.charter.title() if active else career.place()
	if racing_cup:
		place_name = "Gate %d/%d · %s" % [career.regatta.gate_index + 1, career.regatta.current_gates().size(), Regatta.format_time(career.regatta.elapsed)]
		approach = "Slice through the golden pylon hoop"
	elif heavy_aboard:
		place_name = career.clipper.heavy_place_name()
		approach = "F  Deliver Heavy Consortium load afloat below 43 km/h"
	elif express_live:
		place_name = career.bases.express_dest_name() + " · Crown Express"
		approach = "Land on the hilltop runway & press F below 43 km/h"
	elif sos_live:
		if career.outpost.sos_stage == Outpost.SosStage.SIGNAL:
			place_name = "SOS · " + str(career.outpost.current_sos_site()["name"])
			approach = "F  Rescue downed crew afloat below 29 km/h"
		else:
			place_name = "Wayfarer · SOS Return" if sos_dest_wayfarer else "Wren’s · SOS Return"
			approach = "F  Bring rescued crew ashore afloat below 43 km/h"
	elif mail_live:
		place_name = mail_dest_name + " · Sky-Mail"
		approach = "F  Deliver CSS Ironwake Sky-Mail afloat below 43 km/h"
	elif vault_aboard:
		place_name = "Wayfarer · Derrick Vault" if target != Career.GROTTO else "Wren’s Grotto · Vault"
		approach = "F  Crack Pre-Surge Vault afloat below 43 km/h"
	elif orlov_aboard:
		place_name = "Wren’s Grotto · Orlov Run"
		approach = "F  Deliver Port Orlov manifest afloat below 43 km/h"
	elif escort_active:
		place_name = "Iona’s debrief slip" if career.escort.return_pending() else "Cormorant · Last Light"
		approach = "F at slip for debrief" if career.escort.return_pending() else "Y to board the escort carrier"
	elif shift_active:
		place_name = "Iona’s slip" if target == Service.STAFF_SLIP else ("South Shoulder" if target in [Region.KILN_SOUTH_LEAD, Region.KILN_SOUTH_SLOT, Region.KILN_SOUTH_EXIT] else "Kiln Bay · Night Shift")
		approach = "F  Handoff afloat below 22 km/h"
		if career.night_shift.recovering() and target != Region.KILN_SLIP:
			approach = "F  Grapple condenser within 18 m"
	elif kiln_job:
		if target == Region.KILN_GATE or target == Region.KILN_MOUTH:
			place_name = "East pilot gate" if target == Region.KILN_GATE else "Kiln Bay entrance"
			approach = "Stay between the pilot lights"
		elif target == Region.KILN_SLIP:
			place_name = "Ada’s engine quay"
			approach = "F when the engine is in the berth"
		else:
			place_name = "Brindle’s engine cradle"
			approach = "F within 18 m, afloat below 43 km/h"
	elif charting_kiln:
		match target:
			Region.KILN_GATE: place_name = "East pilot gate"
			Region.KILN_MOUTH: place_name = "Kiln Bay entrance"
			Region.WRENS_EAST_APPROACH: place_name = "Wren’s east approach"
			Service.STAFF_SLIP: place_name = "Iona’s sheltered slip"
			_: place_name = "Kiln Bay · guest cradle"
		approach = "Land in clear water · K at the slip" if target in [Region.KILN_SLIP, Service.STAFF_SLIP] else "Follow the pilot lights"
	elif surveying:
		place_name = survey_target_name(target)
		approach = "Water: below 29 km/h" if target in [Region.RAFT_DESK, Region.RAFT_FLOAT, Service.STAFF_SLIP] else "Follow the outer pilot mark"
	elif viewing_carrier:
		place_name = "Cormorant trapeze"
		approach = "Y  Hook from astern"
	elif rescue_active:
		place_name = "Wren’s sheltered slip" if target == Service.STAFF_SLIP else ("Iona’s signal punt" if target == Service.PUNT else "Night Watch pilot mark")
		approach = "Water: below 29 km/h" if target in [Service.STAFF_SLIP, Service.PUNT] else "Follow the amber lamps"
	elif to_basin:
		place_name = "Bellwater Gate" if target == Region.BASIN_GATE else (
			"Lampwick reply desk" if target == Charter.HARBOR else "Bellwater Packet Quay")
		approach = "Follow the pilot lights" if target == Region.BASIN_GATE else "Water: below 43 km/h"
	elif pin_active:
		place_name = "Pin · " + chart_pin_name
		approach = "Chart pin · M opens chart"
	elif smuggler_hud_active:
		if career.smuggler_run.run_active:
			if sim.pos.z < 1275.0:
				place_name = "HMS Leviathan Crown · Wake"
				approach = "Bank beneath the dreadnought keel (+95 scrip)"
			elif sim.pos.z < 1955.0:
				place_name = "Volcanic Stone Archway"
				approach = "Dive & thread the 85 m canyon arch (+115 scrip)"
			elif sim.pos.z < 2265.0:
				place_name = "Emerald Lagoon · Blast-Doors"
				approach = "Flare ON STEP between amber buoys (+65 scrip)"
			else:
				place_name = "Blackwater Cave Airbase"
				approach = "F  Settle Smuggler’s Run at Bruno’s slip"
		else:
			place_name = "Port Orlov · Contraband" if target == Region.ORLOV_SLIP else "Barnacle Jack’s · Contraband"
			approach = "F  Offload Heavy-Oil Manifold (+235 scrip)"
	if south_guidance and target in [Region.KILN_SOUTH_LEAD, Region.KILN_SOUTH_SLOT, Region.KILN_SOUTH_EXIT]:
		place_name = "South Shoulder"
		approach = "Hold marked height · Q returns to west lights"
	var line := "%s  %s  %dm  ·  %s" % [direction, place_name, roundi(range_m), approach]
	notice.text = line
	if active and career.charter.may_deliver(sim.pos, sim.speed, sim.wet):
		notice.text = "F  Hand over the Lampwick cargo"
	elif not charting_kiln and not kiln_job and not surveying and not active and not rescue_active and career.can_act(sim.pos, sim.speed, sim.wet):
		notice.text = career.offer(sim.pos, sim.speed, sim.wet)
	elif career.can_wait(sim.pos, sim.speed, sim.wet):
		notice.text = "T  Wait at Wren’s until the Kettle opens"
	elif career.leg == Career.Leg.COMPLETE and not charting_kiln and not kiln_job and not surveying and not rescue_active and not career.carrying_packet() and career.charter.may_load(sim.pos, sim.speed, sim.wet, career.clock):
		notice.text = "1  Mail by water, up to 65 scrip     2  Pumps by crane, up to 130"
	if career.leg == Career.Leg.LANTERNS_OFFER:
		notice.text += "    ·    Mist at the Kettle    ·    Peaceful    ·    Retry next tide"
	if can_berth():
		notice.text += "    ·    B  Assisted slip"
	if career.service.can_pick_up(sim.pos, sim.speed, sim.wet, career.clock):
		notice.text = "F  Bring Iona aboard"
	elif career.service.can_return(sim.pos, sim.speed, sim.wet):
		notice.text = "F  Bring Iona home at the sheltered slip"
	elif rescue_wait_allowed():
		notice.text = "T  Wait at Wren’s until the lamp watch"
	if not board_port().is_empty():
		notice.text += "    ·    J  Jobs"
	if not fleet_port().is_empty():
		notice.text += "    ·    K  Fleet"
	if career.passage.owned and career.passage.berth == Passage.WREN and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
		notice.text += "    ·    Y  Hoist boat to Cormorant"
	var packet_action: String = career.packet_offer(sim.pos, sim.speed, sim.wet)
	if not packet_action.is_empty():
		notice.text = packet_action
	if at_public_slip():
		var slip_name := "Ada’s covered" if covered_service_available() else ("Kiln Bay" if kiln_service_available() else ("Port Orlov" if at_orlov_slip() else ("Far Lantern" if at_far_lantern() else ("Bellwater" if sim.pos.z < -1800.0 else "Needlehaven"))))
		var service := "F/H  %s slip · Service and tow" % slip_name
		notice.text = service if packet_action.is_empty() else packet_action + "    ·    " + service
		if kiln_service_available() and not fleet_port().is_empty():
			notice.text += "   ·   K  Fleet"
	elif career.horizontal_distance(sim.pos, Region.NEEDLEHAVEN) < 82.0 and not active:
		notice.text += "    ·    Needlehaven public slip by the channel lights"
	var survey_offer: String = career.survey_action(sim.pos, sim.speed, sim.wet)
	if not survey_offer.is_empty():
		notice.text = survey_offer + ("    ·    H  Service and tow" if at_far_lantern() else "")
	if career.kiln.delivered() and not career.kiln.working(career.clock) and sim.pos.distance_to(Region.KILN_SLIP) < 85.0:
		notice.text = "Ada is fitting the engine · Steam slip opens in %ds" % ceili(career.kiln.ready_at - career.clock)
	var has_objective: bool = career.leg != Career.Leg.COMPLETE or not career.dispatch_sent or racing_cup or sos_live or mail_live or vault_aboard or orlov_aboard or heavy_aboard or active or rescue_active \
		or escort_active or surveying or kiln_job or charting_kiln or viewing_carrier or to_basin or pin_active or smuggler_hud_active
	cockpit_hud.update_compass(sim.yaw, bearing, place_name, range_m, has_objective)
	var prompts := collect_plane_prompts(target, place_name, range_m, active, rescue_active, escort_active, surveying, kiln_job, charting_kiln, viewing_carrier, to_basin)
	cockpit_hud.update_prompts(prompts["primary"], prompts["secondary"], prompts["coach"], dt)
	var ring_airborne: bool = (career.leg == Career.Leg.CROWN_RUN and not active and not kiln_job and not surveying and not rescue_active and not escort_active) \
		or (active and career.charter.accepted == Charter.PUMPS) or viewing_carrier \
		or express_live or (pin_active and chart_pin_id.begins_with("mesa:")) \
		or (pin_active and chart_pin_id == "convoy") \
		or (south_guidance and target in [Region.KILN_SOUTH_LEAD, Region.KILN_SOUTH_SLOT, Region.KILN_SOUTH_EXIT]) \
		or (smuggler_hud_active and career.smuggler_run.run_active and sim.pos.z < 1955.0)
	var ring_radius := 14.0 if ring_airborne else (9.0 if (target == career.lanterns.pod or target == career.kiln.tow.pod or target == career.night_shift.tow.pod or target == Service.PUNT or target == Region.RAFT_FLOAT) else 12.0)
	var ring_ready: bool = not prompts["primary"].is_empty() and range_m <= (88.0 if ring_airborne else 45.0)
	var show_ring: bool = not racing_cup and (has_objective or not prompts["primary"].is_empty())
	update_target_ring(target, ring_airborne, ring_radius, ring_ready, show_ring)
	update_board()
	dirty_clock += dt
	if dirty_clock > 8.0:
		save_career()

func build_approach_coach(target: Vector3, place_name: String, range_m: float) -> String:
	if career.smuggler_run.run_active and place_name in ["HMS Leviathan Crown · Wake", "Volcanic Stone Archway", "Emerald Lagoon · Blast-Doors", "Blackwater Cave Airbase"]:
		if place_name == "HMS Leviathan Crown · Wake":
			return "Bank beneath HMS Leviathan Crown’s propwash wake (+95 scrip)"
		if place_name == "Volcanic Stone Archway":
			return "Hold canyon dive — thread the 85 m Volcanic Stone Archway (+115 scrip)"
		if place_name == "Emerald Lagoon · Blast-Doors":
			return "Taxi straight through the 26 m Timber Blast-Doors into Blackwater Cave" if sim.wet else "Flare ON STEP onto Emerald Lagoon between the amber buoys (+65 scrip)"
		return "Coast below 23 km/h to Bruno’s inner cave slipway [F]"
	if career.regatta.racing():
		var gate_alt: float = career.regatta.current_gate_pos().y
		var alt_err: float = sim.pos.y - gate_alt
		if sim.wet:
			return "Throttle up (W) and lift off for Gate %d/%d (%dm altitude)" % [
				career.regatta.gate_index + 1, career.regatta.current_gates().size(), roundi(gate_alt)]
		if absf(alt_err) > 14.0:
			return ("Ease down toward Gate %d (%dm)" if alt_err > 0.0 else "Climb toward Gate %d (%dm)") % [
				career.regatta.gate_index + 1, roundi(gate_alt)]
		return ""
	if career.bases.express_active():
		var dest_p: Vector3 = career.bases.express_target_pos()
		if sim.on_deck:
			return "Slow below 43 km/h on %s and press F to deliver Crown Express" % career.bases.express_dest_name()
		if sim.wet:
			return "Take off and climb to %dm for %s’s hilltop runway" % [roundi(dest_p.y + 8.0), career.bases.express_dest_name()]
		if range_m < 320.0:
			return "Align with %s’s hilltop runway (%dm) & ease throttle (S) to land" % [career.bases.express_dest_name(), roundi(dest_p.y)]
		return ""
	if chart_pin_id == "convoy" and career.outpost.mail_available(career.clock):
		var hpos: Vector3 = career.outpost.mail_hook_pos(career.clock)
		if sim.pos.distance_to(hpos) < 260.0 and not career.outpost.can_snag_mail(sim.pos, sim.wet, career.clock):
			return "Climb astern of CSS Ironwake (~100 m altitude) and press F within 58 m to snag Sky-Mail"
	var active: bool = career.charter.accepted != Charter.NONE
	var alt_m := maxf(0.0, sim.pos.y - Flight.WATERLINE)
	var kph := roundi(sim.speed * 3.6)
	if career.kiln.delivered() and not career.kiln.working(career.clock) and sim.pos.distance_to(Region.KILN_SLIP) < 85.0:
		return "Ada is fitting Brindle’s engine · ready in %ds" % ceili(career.kiln.ready_at - career.clock)
	if career.survey.active() and career.survey.stage == Survey.Stage.OUTBOUND and not career.survey.crew_ready(career.clock) and range_m < 140.0:
		return "Crew still preparing approach · ready in %ds" % ceili(career.survey.ready_at - career.clock)
	if career.leg == Career.Leg.CROWN_RUN and not active and range_m < 240.0:
		if sim.wet:
			return "Accelerate onto the step and pull ↑ to climb toward Crown Relay"
		if sim.pos.y < Career.CROWN.y - 25.0 or sim.pos.y > Career.CROWN.y + 25.0:
			return "Pass Crown Relay between 8–58 m altitude (now %d m)" % roundi(alt_m)
		if sim.speed > 58.0:
			return "Ease throttle below 208 km/h past Crown Relay"
		return "Close within 85 m of Crown Relay (%d m)" % roundi(range_m)
	if active and career.charter.accepted == Charter.PUMPS and range_m < 240.0:
		if sim.wet:
			return "Climb to 5–47 m to pass Lampwick Crane"
		if sim.pos.y < Charter.CRANE.y - 21.0 or sim.pos.y > Charter.CRANE.y + 21.0:
			return "Pass Lampwick Crane between 5–47 m altitude (now %d m)" % roundi(alt_m)
		return "Close within 76 m of Lampwick Crane (%d m)" % roundi(range_m)
	if career.leg == Career.Leg.BLINK_RUN and career.lanterns.custody == Salvage.Custody.SHOAL and not career.window_open() and range_m < 220.0:
		return "Kettle tide opens in %ds · Wait at Wren’s [T] or hold clear" % ceili(career.window_seconds())
	if career.service.rescue == Service.Rescue.SEARCH and not career.service.night(career.clock):
		return "Iona’s signal lights after dusk · Wait at Wren’s [T]"
	if career.lanterns.custody == Salvage.Custody.TOWED and range_m < 80.0 and not career.tow_at_grotto(sim.pos, sim.speed, sim.wet):
		if sim.speed > 12.0:
			return "Slow below 43 km/h to unload the archive pod (now %d km/h)" % kph
		if career.horizontal_distance(sim.pos, Career.GROTTO) <= 43.0:
			return "Draw the towed pod inside Wren’s cove to unload"
	if (career.kiln.active() or career.night_shift.recovering()) and career.current_tether().custody == Salvage.Custody.TOWED and range_m < 90.0:
		if sim.speed > 6.0:
			return "Slow below 22 km/h into Ada’s berth (now %d km/h)" % kph
		if career.horizontal_distance(sim.pos, Region.KILN_SLIP) <= 22.0:
			return "Bring the towed cradle inside Ada’s marked berth"
	if range_m < 190.0:
		if not sim.wet:
			return "Ease throttle (S) and set down on open water ahead of %s" % place_name
		var max_mps := 12.0
		if career.night_shift.active():
			max_mps = 6.0
		elif career.service.underway() or career.survey.active():
			max_mps = 8.0
		if sim.speed > max_mps:
			return "Coast below %d km/h afloat (now %d km/h)" % [roundi(max_mps * 3.6), kph]
		var hooking: bool = (career.leg == Career.Leg.BLINK_RUN and career.lanterns.custody in [Salvage.Custody.SHOAL, Salvage.Custody.FLOATING]) \
			or (career.kiln.active() and career.kiln.tow.custody == Salvage.Custody.FLOATING) \
			or (career.night_shift.recovering() and career.night_shift.tow.custody == Salvage.Custody.FLOATING)
		if hooking and range_m > 18.0:
			return "Taxi within 18 m of %s (now %d m)" % [place_name, roundi(range_m)]
	return ""

func collect_plane_prompts(target: Vector3, place_name: String, range_m: float, active: bool, rescue_active: bool, escort_active: bool, surveying: bool, kiln_job: bool, charting_kiln: bool, viewing_carrier: bool, to_basin: bool) -> Dictionary:
	var primary := {}
	var secondary: Array = []
	var tether = career.current_tether()
	var towing: bool = tether.custody == Salvage.Custody.TOWED
	var breach_ready: bool = career.leg == Career.Leg.COMPLETE and career.service.staffed()
	var vault_dock: Vector3 = career.outpost.world_pos(career.clock) if (career.outpost.derrick_built and at_wayfarer()) else Career.GROTTO
	if career.breach.can_deliver(sim.pos, sim.speed, sim.wet, vault_dock):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Crack Pre-Surge Vault at Wayfarer" if vault_dock != Career.GROTTO else "Crack Pre-Surge Vault at Wren’s"}
	elif sim.wet and sim.speed <= 12.5 and not career.salvage_hoist.nearest_surfaced(sim.pos).is_empty():
		var sr_spec: Dictionary = career.salvage_hoist.nearest_surfaced(sim.pos)
		primary = {"key": KEY_F, "key_label": "F", "verb": "Recover %s (+%d)" % [str(sr_spec["name"]), int(sr_spec["pay"])]}
	elif not sim.wet and not career.living_harbour.nearest_mooring_ring(sim.pos, career.clock).is_empty():
		var z_pay: int = LivingHarbour.ZEPPELIN_BASE_PAY + (LivingHarbour.WAGER_BONUS_PAY if bool(career.living_harbour.wager_active) else 0) + (90 if career.living_harbour.relic_state == "slung" else 0)
		primary = {"key": KEY_F, "key_label": "F", "verb": "Grapple LZ-4 Argent Spire Mooring Coil (+%d)" % z_pay}
	elif sim.wet and sim.speed <= 5.5 and career.living_harbour.near_drydock_cradle(sim.pos) and (career.leg == Career.Leg.COMPLETE or career.living_harbour.relic_state == "slung" or career.workshop.needs_repair()):
		var dd_verb: String = "Drydock Cradle · Weld Coral Relic (+%d)" % (LivingHarbour.REPEAT_RELIC_PAY if bool(career.living_harbour.coral_condenser_fitted) else LivingHarbour.FIRST_RELIC_PAY) if career.living_harbour.relic_state == "slung" else "Hoist into Floating Drydock Cradle (Arc-Weld Hull)"
		primary = {"key": KEY_F, "key_label": "F", "verb": dd_verb}
	elif sim.wet and sim.speed <= 6.5 and SmugglerRun.near_cave_slip(sim.pos):
		var c_verb := "Complete Blackwater Smuggler’s Run · Claim Purse" if (bool(career.smuggler_run.run_active) or bool(career.smuggler_run.beat_a_wake) or bool(career.smuggler_run.beat_b_arch) or bool(career.smuggler_run.beat_c_step)) else ("Load Blackwater Heavy-Oil Manifold (+235)" if not bool(career.smuggler_run.contraband_active) else "Bruno’s Slip · Deliver Manifold to Jack’s/Orlov")
		primary = {"key": KEY_F, "key_label": "F", "verb": c_verb}
	elif sim.wet and sim.speed <= 6.5 and SmugglerRun.near_cave_relaunch(sim.pos):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Launch Cloud-Sea Dreadnought Dive Run"}
	elif sim.wet and sim.speed <= 6.5 and bool(career.smuggler_run.contraband_active) and (career.horizontal_distance(sim.pos, Career.HOME) <= 34.0 or career.horizontal_distance(sim.pos, Region.ORLOV_SLIP) <= 45.0):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Offload Blackwater Heavy-Oil Manifold (+235)"}
	elif sim.wet and sim.speed <= 5.5 and career.living_harbour.near_reef_derrick(sim.pos):
		var der_verb: String = ("Hold F · Reel Relic (%d%% · %s)" % [roundi(float(career.living_harbour.relic_progress) * 100.0), "STEAM SURGE!" if bool(career.living_harbour.is_vent_erupting()) else ("VENT!" if bool(career.living_harbour.is_vent_warning()) else "PULL")]) if career.living_harbour.relic_state == "reeling" else "Drop Derrick Hook · Reef Engine"
		primary = {"key": KEY_F, "key_label": "F", "verb": der_verb}
	elif career.tow_glider.is_adrift() and Vector2(sim.pos.x - career.tow_glider.pos.x, sim.pos.z - career.tow_glider.pos.z).length() <= TowGlider.REHOOK_RADIUS:
		primary = {"key": KEY_F, "key_label": "F", "verb": "Re-hook Adrift Glider-Barge"}
	elif career.outpost.can_deliver_sos(sim.pos, sim.speed, sim.wet, Career.GROTTO, career.clock):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Bring rescued crew ashore"}
	elif career.outpost.can_deliver_mail(sim.pos, sim.speed, sim.wet, Career.GROTTO, career.clock):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Deliver Crown Sky-Mail (+155)"}
	elif career.outpost.can_pickup_sos(sim.pos, sim.speed, sim.wet):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Rescue downed freelancer (+175)"}
	elif career.outpost.can_snag_mail(sim.pos, sim.wet, career.clock):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Snag CSS Ironwake Sky-Mail"}
	elif career.clipper.can_deliver_heavy(sim.pos, sim.speed, sim.wet):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Deliver Heavy Consortium load"}
	elif career.orlov.can_deliver_plane(sim.pos, sim.speed, sim.wet, Career.GROTTO):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Deliver Port Orlov manifest"}
	elif career.breach.can_salvage(sim.pos, sim.speed, sim.wet, career.clock, breach_ready):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Winch Pre-Surge Vault Capsule"}
	elif career.night_shift.active():
		var at_quay: bool = sim.wet and sim.speed <= 6.0 and career.horizontal_distance(sim.pos, Region.KILN_SLIP) <= 22.0
		match career.night_shift.stage:
			Shift.Stage.PARTS, Shift.Stage.FREIGHT:
				if at_quay:
					var parts_verb := "Deliver hoist relay to Ada" if (career.night_shift.stage == Shift.Stage.PARTS and career.night_shift.ridge_kit) else "Deliver boiler parts to Ada"
					primary = {"key": KEY_F, "key_label": "F", "verb": parts_verb}
			Shift.Stage.RECOVERY, Shift.Stage.REPEAT_RECOVERY:
				if towing:
					if at_quay and career.horizontal_distance(tether.pod, Region.KILN_SLIP) <= 22.0:
						primary = {"key": KEY_F, "key_label": "F", "verb": "Hand over condenser to Mara"}
					elif not tether.reeling:
						primary = {"key": KEY_F, "key_label": "F", "verb": "Reel in tow line"}
				elif tether.can_hook(sim.pos, sim.speed, sim.wet, false):
					primary = {"key": KEY_F, "key_label": "F", "verb": "Grapple condenser cradle"}
			Shift.Stage.FOLIO:
				if career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
					primary = {"key": KEY_F, "key_label": "F", "verb": "Deliver signed folio to Iona"}
			Shift.Stage.GAUGE:
				if sim.wet and sim.speed <= 6.0 and career.horizontal_distance(sim.pos, Region.KILN_GAUGE) <= 22.0:
					primary = {"key": KEY_F, "key_label": "F", "verb": "Hand over gauges to Mara"}
			Shift.Stage.GAUGE_HOME:
				if career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
					primary = {"key": KEY_F, "key_label": "F", "verb": "Log gauge readings with Iona"}
	elif career.kiln.active():
		if career.kiln.at_crane(sim.pos, sim.speed, sim.wet):
			primary = {"key": KEY_F, "key_label": "F", "verb": "Hand over Brindle’s engine"}
		elif career.kiln.tow.custody == Salvage.Custody.TOWED and not career.kiln.tow.reeling:
			primary = {"key": KEY_F, "key_label": "F", "verb": "Reel in Brindle’s engine"}
		elif career.kiln.tow.can_hook(sim.pos, sim.speed, sim.wet, false):
			primary = {"key": KEY_F, "key_label": "F", "verb": "Grapple Brindle’s engine"}
	elif surveying:
		var s_offer: String = career.survey_action(sim.pos, sim.speed, sim.wet)
		if s_offer.begins_with("Z"):
			primary = {"key": KEY_F, "key_label": "F", "verb": s_offer.substr(3).strip_edges()}
	elif career.escort.return_pending() and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
		primary = {"key": KEY_F, "key_label": "F", "verb": "Iona’s escort debrief"}
	elif rescue_active:
		if career.service.can_pick_up(sim.pos, sim.speed, sim.wet, career.clock):
			primary = {"key": KEY_F, "key_label": "F", "verb": "Bring Iona aboard"}
		elif career.service.can_return(sim.pos, sim.speed, sim.wet):
			primary = {"key": KEY_F, "key_label": "F", "verb": "Bring Iona home to Wren’s"}
	elif active:
		if career.charter.may_deliver(sim.pos, sim.speed, sim.wet):
			primary = {"key": KEY_F, "key_label": "F", "verb": "Hand over Lampwick cargo"}
	elif career.carrying_packet():
		var p_offer: String = career.packet_offer(sim.pos, sim.speed, sim.wet)
		if not p_offer.is_empty():
			primary = {"key": KEY_F, "key_label": "F", "verb": p_offer.substr(3).strip_edges()}
	elif not charting_kiln and not kiln_job and not surveying and not active and not rescue_active and career.can_act(sim.pos, sim.speed, sim.wet):
		var c_offer: String = career.offer(sim.pos, sim.speed, sim.wet)
		if not c_offer.is_empty():
			primary = {"key": KEY_F, "key_label": "F", "verb": c_offer.substr(3).strip_edges()}

	if primary.is_empty():
		var pkt: String = career.packet_offer(sim.pos, sim.speed, sim.wet)
		if not pkt.is_empty():
			primary = {"key": KEY_F, "key_label": "F", "verb": pkt.substr(3).strip_edges()}
		elif viewing_carrier and not sim.wet and sim.pos.distance_to(career.passage.hook_position()) <= 42.0 and career.passage.capture_status(sim, career.clock).is_empty():
			primary = {"key": KEY_F, "key_label": "F", "verb": "Hook Cormorant trapeze"}
		elif at_lagoon_buoy():
			var b_id: String = bent_prop_view.moored_craft_id(career)
			if not b_id.is_empty():
				primary = {"key": KEY_F, "key_label": "F", "verb": "Board %s at Buoy" % career.clipper.craft_display_name(b_id)}
		elif at_gannet_slip():
			var g_verb := ("Moor Gannet Mk.II & board %s" % career.service.craft_name(career.service.active)) if career.regatta.gannet_active else "Board Gannet Mk.II at Racing Slip"
			primary = {"key": KEY_F, "key_label": "F", "verb": g_verb}
		elif at_wayfarer():
			primary = {"key": KEY_F, "key_label": "F", "verb": "Moor, patch & top up · Wayfarer"}
		elif career.bases.can_deliver_express(sim.pos, sim.speed, sim.on_deck):
			primary = {"key": KEY_F, "key_label": "F", "verb": "Deliver Crown Express · %s" % career.bases.express_dest_name()}
		elif not career.bases.cave_at(sim.pos, sim.wet, sim.speed).is_empty():
			var cv_s: Dictionary = career.bases.cave_at(sim.pos, sim.wet, sim.speed)
			primary = {"key": KEY_F, "key_label": "F", "verb": "Chart %s (+55 scrip)" % str(cv_s["name"])}
		elif sim.on_deck and sim.speed <= 8.0 and not career.bases.site_at(sim.pos).is_empty():
			var ms_s: Dictionary = career.bases.site_at(sim.pos)
			primary = {"key": KEY_F, "key_label": "F", "verb": "Build / Expand %s Base" % str(ms_s["name"])}
		elif sim.on_deck and sim.speed <= 8.0 and not career.bases.airfield_at(sim.pos).is_empty():
			var af_s: Dictionary = career.bases.airfield_at(sim.pos)
			var af_v := "Load Crown Express · %s" % str(af_s["name"]) if not career.bases.express_active() else "Service · %s" % str(af_s["name"])
			primary = {"key": KEY_F, "key_label": "F", "verb": af_v}
		elif sim.on_deck and sim.speed <= 10.0 and career.leviathan.is_on_deck(sim.pos):
			primary = {"key": KEY_H, "key_label": "H", "verb": "Take Helm · CSS Sovereign Dawn (310 m)"}
		elif sim.on_deck and sim.speed <= 8.0 and not grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed).is_empty():
			var shub_p: Dictionary = grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed)
			primary = {"key": KEY_F, "key_label": "F", "verb": "Deck service & patch · %s" % str(shub_p["name"])}
		elif career.rigging.pending_scrip > 0 and not career.rigging.nearest_node(sim.pos, 85.0).is_empty():
			primary = {"key": KEY_F, "key_label": "F", "verb": "Collect +%d Rigging Haul Earnings" % career.rigging.pending_scrip}
		elif at_public_slip():
			var slip_name := "Ada’s covered" if covered_service_available() else ("Kiln Bay" if kiln_service_available() else ("Port Orlov" if at_orlov_slip() else ("Far Lantern" if at_far_lantern() else ("Bellwater" if sim.pos.z < -1800.0 else "Needlehaven"))))
			primary = {"key": KEY_F, "key_label": "F", "verb": "Moor & service · %s" % slip_name}
		elif career.service.staffed() and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
			primary = {"key": KEY_F, "key_label": "F", "verb": "Secure boat & service"}
		elif can_berth():
			primary = {"key": KEY_F, "key_label": "F", "verb": "Assisted slip berth"}

	if towing:
		if career.lanterns.custody == Salvage.Custody.TOWED and career.lanterns.can_stow(sim.pos, sim.speed, sim.wet):
			secondary.append({"key": KEY_E, "key_label": "E", "verb": "Stow pod aboard"})
		secondary.append({"key": KEY_G, "key_label": "G", "verb": "Release line"})
	elif career.tow_glider.is_towing():
		secondary.append({"key": KEY_G, "key_label": "G", "verb": "Release Glider-Barge"})
	elif not career.rigging.tug_balloon_id.is_empty():
		secondary.append({"key": KEY_G, "key_label": "G", "verb": "Drop Balloon Anchor"})
	elif _can_hitch_glider_here():
		var next_g: Dictionary = career.tow_glider.next_contract()
		secondary.append({"key": KEY_G, "key_label": "G", "verb": "Hitch Glider-Barge (+%d)" % int(next_g["pay"])})
	if career.can_wait(sim.pos, sim.speed, sim.wet):
		secondary.append({"key": KEY_T, "key_label": "T", "verb": "Wait for Kettle tide"})
	elif rescue_wait_allowed():
		secondary.append({"key": KEY_T, "key_label": "T", "verb": "Wait until dusk"})
	var port := board_port()
	if not port.is_empty() and career.leg != Career.Leg.LOAD:
		secondary.append({"key": KEY_J, "key_label": "J", "verb": "%s Board" % port})
		var chart_verb := "Chart · Nell %ds" % ceili(career.fleet.remaining(career.clock)) if career.fleet.active() else "Chart"
		secondary.append({"key": KEY_M, "key_label": "M", "verb": chart_verb})
	if not workshop_port().is_empty() and (career.leg != Career.Leg.LOAD or career.balance() >= 70 or career.workshop.needs_repair() or career.workshop.care_pot > 0):
		secondary.append({"key": KEY_TAB, "key_label": "Tab", "verb": workshop_pill_label()})
	if not tavern_port().is_empty() and career.leg != Career.Leg.LOAD and not rescue_wait_allowed() and career.leg != Career.Leg.BLINK_RUN:
		secondary.append({"key": KEY_T, "key_label": "T", "verb": "The Bent Prop" if tavern_port() == "The Bent Prop" else "Aviators’ Mess"})
	if not fleet_port().is_empty():
		secondary.append({"key": KEY_K, "key_label": "K", "verb": "Fleet"})
	var at_mast_slip: bool = career.passage.owned and ((career.passage.berth == Passage.WREN and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet)) \
		or (career.passage.berth == Passage.KILN and sim.wet and sim.speed <= 8.0 and career.horizontal_distance(sim.pos, Region.KILN_GUEST_BERTH) < 22.0) \
		or (career.passage.berth == Passage.ORLOV and at_orlov_slip()))
	if at_mast_slip:
		secondary.append({"key": KEY_Y, "key_label": "Y", "verb": "Board Cormorant"})
	if career.service.active == Service.MOTH and (charting_kiln or career.night_shift.stage == Shift.Stage.GAUGE or (career.night_shift.stage == Shift.Stage.PARTS and career.night_shift.ridge_kit)):
		secondary.append({"key": KEY_Q, "key_label": "Q", "verb": "West lights" if chart_south else "South Shoulder"})
	if _can_regional_trade():
		var tr_reg := Biomes.dominant_id(sim.pos)
		var has_sell := false
		for tk in career.economy.hold:
			if int(career.economy.hold[tk]) > 0 and str(WorldEconomy.good_spec(str(tk)).get("origin", "")) != tr_reg:
				has_sell = true
		var tr_spec: Dictionary = WorldEconomy.regional_good(tr_reg)
		secondary.append({"key": KEY_V, "key_label": "V", "verb": "Sell Cargo (2.2×)" if has_sell else "Buy %s (-%d)" % [str(tr_spec["name"]).split(" ")[0], int(tr_spec["buy"])]})
	if _can_walk_here() and career.lanterns.custody != Salvage.Custody.TOWED:
		secondary.append({"key": KEY_E, "key_label": "E", "verb": "Walk On Foot"})
	if not rigging_mode and not career.lifelines.yard_at(sim.pos, _on_carrier_deck()).is_empty() and career.lifelines.spools < career.lifelines.spool_cap(_on_carrier_deck()) and sim.speed < 8.0:
		secondary.append({"key": KEY_I, "key_label": "I", "verb": "Load Cable Spools"})
	if not career.rigging.towing_from_id.is_empty():
		var dst_rig: Dictionary = career.rigging.nearest_node(sim.pos, 72.0, "", career.rigging.towing_from_id)
		secondary.append({"key": KEY_N, "key_label": "N", "verb": ("Splice Cable → %s" % str(dst_rig["label"])) if not dst_rig.is_empty() else "Release Rigging Cable"})
	elif not career.rigging.nearest_node(sim.pos, 68.0).is_empty():
		secondary.append({"key": KEY_N, "key_label": "N", "verb": "Hook Live Rigging Cable"})
	if wingman_view.active():
		secondary.append({"key": KEY_U, "key_label": "U", "verb": "Wingman · " + wingman_view.mode_label()})
	elif corsair_view.threat_live() and career.service.staffed() and not career.fleet.active() and not career.service.transferring():
		secondary.append({"key": KEY_U, "key_label": "U", "verb": "Launch Nell · Intercept"})
	if career.regatta.racing():
		secondary.append({"key": KEY_X, "key_label": "X", "verb": "Withdraw race"})
	elif career.outpost.sos_active():
		secondary.append({"key": KEY_X, "key_label": "X", "verb": "Stand down SOS"})
	elif career.bases.express_active():
		secondary.append({"key": KEY_X, "key_label": "X", "verb": "Cancel Crown Express"})
	elif career.leg != Career.Leg.LOAD:
		var near_lm: Dictionary = career.regatta.nearest_landmark(sim.pos, 280.0)
		if not near_lm.is_empty() and not (str(near_lm["id"]) in career.regatta.postcards):
			secondary.append({"key": KEY_P, "key_label": "P", "verb": "Snap Postcard (+45)"})
	var max_sec := 4 if not primary.is_empty() else 6
	if secondary.size() > max_sec:
		secondary.resize(max_sec)

	var coach := ""
	if primary.is_empty():
		coach = build_approach_coach(target, place_name, range_m)
		if coach.is_empty() and career.lanterns.custody == Salvage.Custody.TOWED and not career.lanterns.can_stow(sim.pos, sim.speed, sim.wet):
			coach = "Tow home to Wren’s, or reel in and slow below 22 km/h to stow [E]"
		elif coach.is_empty() and not port.is_empty() and secondary.size() > 0 and career.leg == Career.Leg.COMPLETE and not active and not rescue_active and not escort_active and not surveying and not kiln_job and not to_basin:
			coach = "Docked at %s · Open the job board [J] for work" % port
	return {"primary": primary, "secondary": secondary, "coach": coach}

func update_world_structures(dt: float) -> void:
	var blink_height := 0.35 if career.lift_working and career.window_open() else -4.5
	blink_shoal.position.y = move_toward(blink_shoal.position.y, blink_height, dt * 0.95)
	grotto_buildings.set_lift_state(career.clock, career.lift_working)
	grotto_buildings.sync_base_upgrades(career.clock,
		career.fleet.has_base(FleetDispatch.GEOTHERMAL),
		career.fleet.has_base(FleetDispatch.RAILWAY),
		career.fleet.has_base(FleetDispatch.SEISMIC))

func load_career() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	var restored_flight := Flight.new()
	if not data is Dictionary or not data.get("flight") is Dictionary \
		or not restored_flight.restore(data["flight"]) or not career.restore(data):
		no_save = true
		flash("Couldn’t read the logbook. This flight won’t overwrite it.")
		return
	sim = restored_flight
	sim.cargo_kg = career.cargo_mass()
	sim.apply_tuning(career.workshop.flight_tuning())
	sync_workshop_visuals()
	_kiln_ferry_announced = career.night_shift.ferry_home(career.clock)
	_kiln_visit_zone = career.horizontal_distance(sim.pos, Region.KILN_SLIP) < 320.0
	_kiln_cold_hailed = false
	cormorant.sync(career.passage, 0.0)
	rescue_view.sync(career)
	bases_view.sync(career.bases, career.clock)
	chart_home = career.service.transfer_destination() in [Service.WATER, Service.HANGAR] or (career.service.parked_at_wrens() and sim.pos.x > Region.KILN_GATE.x)
	chart_kiln = career.service.transferring() or (career.service.parked_at_kiln() and sim.pos.x < Region.KILN_MOUTH.x) \
		or (chart_home and career.kiln.working(career.clock))
	check_restored_position = true

func save_career() -> void:
	dirty_clock = 0
	if no_save:
		return
	var result: int = career.save_file(sim.snapshot(), save_path)
	if result != OK:
		flash("Couldn’t write the logbook this time.")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_career()

func survey_target_name(target: Vector3) -> String:
	match target:
		Region.RAFT_DESK: return "Far Lantern chart quay"
		Region.RAFT_FLOAT: return "Far Lantern drift gauge"
		Region.RAFT_LEE: return "South lee"
		Region.RAFT_REACH: return "Open reach"
		Region.RAFT_ENTRY: return "Far Lantern entry lights"
		Region.OUTER_GATE: return "Outer pilot gate"
		Region.OUTER_HOME_MARK: return "Wren’s south approach"
	return "Iona’s sheltered slip"

func active_instruction() -> String:
	if career.regatta.racing():
		var cspec: Dictionary = Regatta.course_spec(career.regatta.active_course)
		return "Verdigris Cup · %s · Gate %d/%d (%s) — slice through the golden pylon hoop!" % [
			str(cspec.get("name", "Race")), career.regatta.gate_index + 1, career.regatta.current_gates().size(), Regatta.format_time(career.regatta.elapsed)]
	if career.clipper.heavy_active():
		return "Heavy Consortium · Deliver %s (%d kg) afloat with F." % [career.clipper.heavy_place_name(), roundi(career.clipper.cargo_mass())]
	if career.outpost.sos_active():
		if career.outpost.sos_stage == Outpost.SosStage.SIGNAL:
			return "Guild SOS · Splash down at %s below 29 km/h and press F to rescue downed crew." % str(career.outpost.current_sos_site()["name"])
		return "Guild SOS · Downed freelancer aboard (180 kg). Bring them ashore at Wren’s or Wayfarer with F."
	if career.outpost.mail_aboard:
		return "Crown Sky-Mail · 120 kg pouch from CSS Ironwake aboard. Deliver afloat at Wren’s, Port Orlov, or Wayfarer with F."
	if career.breach.custody == BlinkBreach.Custody.ABOARD:
		return "Wren · Pre-Surge Vault aboard (260 kg). Return to Wren’s slip and press F to crack it."
	if career.orlov.plane_active():
		return "Port Orlov · Charter manifest aboard (%d kg). Deliver afloat at Wren’s Grotto with F." % roundi(career.orlov.cargo_mass())
	if career.night_shift.active():
		match career.night_shift.stage:
			Shift.Stage.PARTS, Shift.Stage.FREIGHT:
				if career.night_shift.stage == Shift.Stage.PARTS and career.night_shift.ridge_kit:
					return "Mara · Fly Moth over the South Shoulder (Q) or west lights with the hoist relay."
				return "Ada · Follow the west lights with the boiler parts."
			Shift.Stage.FOLIO, Shift.Stage.GAUGE_HOME:
				return "Iona · Return west with the signed paperwork."
			Shift.Stage.GAUGE:
				return "Mara · Deliver the gauge. Q charts the daylight shoulder for Moth."
			Shift.Stage.RECOVERY, Shift.Stage.REPEAT_RECOVERY:
				return "Mara · Bring both hull and cradle into the marked crane berth." if career.current_tether().custody == Salvage.Custody.TOWED else "Mara · Set down and approach the condenser’s amber float."
	if chart_kiln and career.charter.accepted == Charter.NONE and not career.carrying_packet() and not career.kiln.active() \
		and not career.survey.active() and not career.escort.underway() and not career.service.underway():
		if career.service.transferring():
			return "%s ferrying %s to %s · %ds" % [Service.FERRY_CREW, career.service.craft_name(career.service.parked["id"]),
				career.service.berth_name(career.service.transfer_destination()), ceili(career.service.transfer_remaining(career.clock))]
		if (chart_home and career.service.parked_at_wrens()) or (not chart_home and career.service.parked_at_kiln()):
			return "%s is secured · %s · I closes the chart" % [career.service.craft_name(career.service.parked["id"]),
				career.service.berth_name(career.service.parked["berth"])]
		return "Wren’s · Follow the westbound pilot marks. I closes the chart." if chart_home \
			else "Kiln Bay · Follow the east pilot lights. I closes the chart."
	if career.kiln.active():
		if career.kiln.tow.custody == Salvage.Custody.TOWED:
			return "Kiln Bay · Engine on the line. Tow to Ada’s quay; F reels or hands over."
		return "Kiln Bay · Use the sheltered mouth, set down, then grapple the amber cradle with F."
	if career.kiln.delivered() and sim.pos.distance_to(Region.KILN_SLIP) < 115.0:
		return "Ada’s works · Brindle is back on the harbour run." if career.kiln.working(career.clock) \
			else "Ada’s works · The crew is fitting Brindle’s engine."
	if career.survey.active():
		if career.survey.stage == Survey.Stage.RETURN:
			return "Far Lantern · Cargo aboard. Return to Iona’s slip and log it with Z." if career.survey.job == Survey.Job.SALVAGE \
				else "Far Lantern · Soundings aboard. Return to Iona’s slip and log them with Z."
		var crew := "Iona’s lee lamps" if career.survey.crew == Survey.Crew.IONA else "Plover’s pilot launch"
		if not career.survey.crew_ready(career.clock):
			return "Far Lantern · %s ready in %ds." % [crew, ceili(career.survey.ready_at - career.clock)]
		return "Far Lantern · %s ready. Set down in marked water; Z makes the handoff." % crew
	if career.escort.return_pending():
		return "Last Light · Neutral at Wren’s sheltered slip. F for Iona’s debrief and rig check."
	if career.escort.stage == Escort.Stage.MUSTER:
		return "Last Light · Rejoin Cormorant and sail for Plover’s amber signal outside the Kettle."
	if career.escort.stage == Escort.Stage.CROSSING:
		return "Last Light · Stay with Plover or rejoin Cormorant. X breaks off to Wren’s."
	if career.service.staffed() and not career.service.underway() and career.charter.accepted == Charter.NONE and not career.carrying_packet():
		var gap: float = sim.pos.distance_to(career.passage.hook_position())
		if gap < 135.0:
			var relative: Vector3 = sim.pos - career.passage.hook_position()
			var closing: float = Vector3(sin(sim.yaw) * sim.speed, sim.vs, -cos(sim.yaw) * sim.speed).dot(career.passage.heading()) - career.passage.speed
			return "Trapeze  ·  %.0f m  ·  Height %+.1f m  ·  Closing %+.0f km/h  ·  Y to hook" % [gap, relative.y, closing * 3.6]
		if carrier_chart:
			return "Crown passage · Find Cormorant’s lit trapeze beneath the envelope. O closes the bearing."
	if career.service.rescue == Service.Rescue.SEARCH:
		return "Night Watch · Spot the amber signal, set down, and get within 22 m below 29 km/h." if career.service.night(career.clock) else "Iona will relight the signal at dusk. Wait at Wren’s or return after dark."
	if career.service.rescue == Service.Rescue.ABOARD:
		return "Iona aboard · Follow the pilot mark south of the cliff, then turn into Wren’s sheltered slip."
	if career.carrying_packet():
		return "Bellwater packet · Leave room to splash down outside the quays." if career.packet == Career.Packet.OUTBOUND else "Quaymaster’s reply aboard · Take it to Lampwick’s water desk."
	if chart_basin and career.leg == Career.Leg.COMPLETE and career.charter.accepted == Charter.NONE:
		return "Bellwater · Follow the paired lights north of Lampwick. N closes the chart bearing."
	var active: bool = career.charter.accepted != Charter.NONE
	var site: Vector3 = career.charter.target() if active else career.target()
	var crown_style: bool = career.leg == Career.Leg.CROWN_RUN or (active and career.charter.accepted == Charter.PUMPS)
	var remaining: float = career.horizontal_distance(sim.pos, site)
	if crown_style and sim.wet:
		return "Hold ↑ to lift off. Your cargo needs a little more runway." if sim.on_step else "Throttle up with W and line up with the waypoint."
	if not crown_style and remaining < 170.0 and not career.can_act(sim.pos, sim.speed, sim.wet):
		if active and career.charter.may_deliver(sim.pos, sim.speed, sim.wet):
			return "You’re in the inlet. Hand over the mail when ready."
		if not sim.wet:
			return "Water approach: ease off with S and keep the nose nearly level."
		if sim.speed > 12.0:
			return "Afloat. Ease off and coast below 43 km/h before handing over."
	if active:
		var left := ceili(career.charter.due - career.clock)
		var wind: Vector3 = career.charter.wind(sim.pos, career.clock)
		var breeze := "East drift %.1f m/s" % wind.x
		if left > 0:
			return "%s.  %ds to the full fare." % [breeze, left]
		return "%s.  Full fare expired; you can still deliver." % breeze
	if career.leg == Career.Leg.COMPLETE and career.charter.may_load(sim.pos, sim.speed, sim.wet, career.clock):
		if not career.dispatch_sent:
			return "Grotto office: 1 / 2 pick freight, or F dispatch the courier."
		return "Grotto office: sheltered mail or a heavier crane delivery?"
	if career.leg == Career.Leg.COMPLETE and not (career.dispatch_sent and not career.dispatch_paid):
		return career.lifelines.objective_text(career.rigging)
	return career.instruction()

func make_lampwick() -> void:
	var harbor: Vector3 = Charter.HARBOR
	var crane: Vector3 = Charter.CRANE
	for i in 13:
		box(self, Vector3(0.86, 0.30, 5.8), harbor + Vector3(-15.0 + i * 0.92,-0.05,-5.05), Palette.TIMBER)
	for i in 3:
		var p := harbor + Vector3(-10.0 + i * 3.5, 2.2, -9.2)
		solid_box(Vector3(3.0,2.5,3.4), p, CREAM.lerp(Palette.SAGE, i * 0.14))
		solid_box(Vector3(3.24, 0.22, 4.2), p + Vector3(0, -1.29, 0.32), Palette.TIMBER)
		for x in [-1.22, 1.22]:
			for z in [-1.33, 1.33]:
				barrel(self, 0.115, 0.15, 2.20, Vector3(p.x + x, 0.39, p.z + z), Palette.TIMBER, 7)
		solid_box(Vector3(3.35,0.45,3.8), p + Vector3.UP * 1.42, RED)
		box(self, Vector3(0.48,0.40,0.08), p + Vector3(0,0.28,1.71), GOLD,true)
	place_sign(harbor + Vector3(0,7.0,0), "LAMPWICK INLET")
	var route_sign := place_sign(harbor + Vector3(20, 3.6, -7), "BELLWATER ROUTE · N")
	route_sign.pixel_size = 0.022
	solid_box(Vector3(1.3,28.0,1.3), crane - Vector3.UP * 14.0, Palette.TIMBER)
	solid_box(Vector3(8.5,0.55,1.15), crane, Palette.TIMBER)
	box(self, Vector3(0.12,3.9,0.12), crane + Vector3(-3.6,-1.8,0), Palette.INK)
	box(self, Vector3(0.48,0.5,0.40), crane + Vector3(-3.6,-3.75,0), GOLD,true)
	place_sign(crane + Vector3.UP * 5, "LAMPWICK CRANE")

func update_conditions() -> void:
	if absf(career.clock - last_sky_sample) < 0.25 and sim.pos.distance_squared_to(_last_biome_pos) < 400.0:
		return
	last_sky_sample = career.clock
	_last_biome_pos = sim.pos
	var biome: Dictionary = Biomes.sample(sim.pos)
	_current_biome = biome
	var day: float = sky_clock.light_at(career.clock)
	var gold: float = sky_clock.golden_at(career.clock)
	var twi: float = sky_clock.twilight_at(career.clock)
	var mist: float = sky_clock.mist_at(career.clock)
	var squall: float = sky_clock.squall_at(career.clock)
	mist = maxf(mist, squall * 0.42)
	if career.leg == Career.Leg.BLINK_RUN:
		var kettle_fog := 1.0 - smoothstep(70.0, 200.0, sim.pos.distance_to(Career.BLINK))
		mist = maxf(mist, 0.52 * kettle_fog)
	if career.service.rescue == Service.Rescue.SEARCH and career.service.night(career.clock):
		mist = maxf(mist, 0.36 * (1.0 - smoothstep(60.0, 195.0, sim.pos.distance_to(Service.PUNT))))
	if career.escort.stage == Escort.Stage.CROSSING and career.escort.is_contested(sim.pos):
		mist = maxf(mist, 0.28)
	var sky_mat := sky_env.sky.sky_material as ShaderMaterial
	sky_mat.set_shader_parameter("daylight", day)
	sky_mat.set_shader_parameter("golden", gold)
	sky_mat.set_shader_parameter("twilight", twi)
	sky_mat.set_shader_parameter("sea_mist", mist)
	sky_mat.set_shader_parameter("upper", biome["sky_upper"])
	sky_mat.set_shader_parameter("lower", biome["sky_lower"])
	sky_mat.set_shader_parameter("sun_tint", biome["sun_tint"])
	sky_mat.set_shader_parameter("haze_tint", biome["fog_color"])
	var amb_day: Color = (biome["ambient_color"] as Color).lerp(Color("#7a6894"), clampf(gold * 0.72 + twi * 0.35, 0.0, 0.90))
	sky_env.ambient_light_energy = lerpf(0.30, float(biome["ambient_energy"]) * lerpf(1.0, 0.88, gold), day)
	sky_env.ambient_light_color = Color("#464b74").lerp(amb_day, day)
	sky_env.fog_density = float(biome["fog_density"]) + 0.0028 * mist
	var fog_dusk: Color = (biome["fog_color"] as Color).lerp(Color("#c4846c"), gold * 0.65)
	sky_env.fog_light_color = Color("#1e2440").lerp(fog_dusk, day)
	var sun_dusk: Color = (biome["sun_color"] as Color).lerp(Color("#ffab52"), gold * 0.85)
	sunlight.light_energy = lerpf(0.16, float(biome["sun_energy"]) * lerpf(1.0, 1.18, gold), day) * (1.0 - 0.38 * mist) * (1.0 - 0.28 * squall)
	sunlight.light_color = Color("#889ec8").lerp(sun_dusk, day)
	sunlight.rotation_degrees.x = lerpf(-10.5, lerpf(-43.0, -13.5, gold * 0.82), day)
	sea_mat.set_shader_parameter("daylight", day)
	sea_mat.set_shader_parameter("golden", gold)
	sea_mat.set_shader_parameter("twilight", twi)
	sea_mat.set_shader_parameter("sea_mist", mist)
	sea_mat.set_shader_parameter("distance_haze", fog_dusk)
	if cloud_mat != null:
		cloud_mat.set_shader_parameter("daylight", day)
		cloud_mat.set_shader_parameter("golden", gold)
		cloud_mat.set_shader_parameter("twilight", twi)
		cloud_mat.set_shader_parameter("sea_mist", mist)
		cloud_mat.set_shader_parameter("lit_tint", biome["cloud_lit"])
		cloud_mat.set_shader_parameter("shadow_tint", biome["cloud_shadow"])
		cloud_mat.set_shader_parameter("haze_tint", fog_dusk)
	for lamp in lamps:
		lamp.light_energy = lerpf(1.65, 0.62, clampf(day - gold * 0.45, 0.0, 1.0))


func can_berth() -> bool:
	return career.mast_powered() and career.charter.accepted == Charter.NONE \
		and career.afloat_at(sim.pos, sim.speed, sim.wet, Career.SLIP)

func berth_at_staff_slip() -> void:
	sim = Flight.new()
	sim.pos = Service.STAFF_SLIP
	sim.yaw = -2.05
	var touch_msg := ""
	if career.fleet.has_base(FleetDispatch.RAILWAY) and career.workshop.free_touch_up(0.15):
		touch_msg = " Marine Railway patched hull to %d%%." % roundi(career.workshop.hull * 100.0)
	var report: String = career.escort_debrief()
	flash((report if not report.is_empty() else "Iona caught your line and topped up the boiler. K opens the fleet board.") + touch_msg)
	save_career()

func berth_at_sea_slip() -> void:
	sim = Flight.new()
	sim.pos = Career.SLIP
	sim.yaw = -1.3
	var touch_msg := ""
	if career.fleet.has_base(FleetDispatch.RAILWAY) and career.workshop.free_touch_up(0.15):
		touch_msg = " Marine Railway patched hull to %d%%." % roundi(career.workshop.hull * 100.0)
	flash("Wren’s mechanic caught your line. Secured at the sea slip." + touch_msg)
	save_career()

func salvage_controls(pressed: Dictionary) -> void:
	if pressed.get(KEY_T, false) and career.can_wait(sim.pos, sim.speed, sim.wet):
		career.tick(career.window_seconds() + 0.01)
		flash("The Kettle is exposed. Follow the amber buoy.")
		save_career()
	if pressed.get(KEY_G, false) and career.current_tether().release():
		flash("Line released. The load is afloat.")
		save_career()
	elif pressed.get(KEY_G, false) and career.tow_glider.is_towing():
		var grel: Dictionary = career.tow_glider.release()
		audio_cues.sound("hook")
		flash(str(grel.get("message", "")))
	elif pressed.get(KEY_G, false) and not career.rigging.tug_balloon_id.is_empty():
		var bdrop: Dictionary = career.rigging.drop_balloon_anchor()
		audio_cues.sound("wrench")
		audio_cues.sound("lamp")
		_check_lifelines()
		save_career()
		flash(str(bdrop.get("message", "")))
	elif pressed.get(KEY_G, false) and _can_hitch_glider_here():
		var next_g: Dictionary = career.tow_glider.next_contract()
		var ga: Dictionary = career.tow_glider.accept(str(next_g["id"]), sim.pos, sim.yaw)
		if bool(ga.get("ok", false)):
			audio_cues.sound("hook")
			speak(str(ga["spec"]["speaker"]), str(ga["message"]), "GLIDER TOW", 8.0)
			flash(str(ga["message"]))
	elif pressed.get(KEY_X, false) and board_mode.is_empty() and career.tow_glider.is_active():
		career.tow_glider.cancel()
		flash("Glider-Barge contract stood down.")
	if pressed.get(KEY_E, false) and career.lanterns.custody == Salvage.Custody.TOWED:
		if career.stow_pod(sim.pos, sim.speed, sim.wet):
			audio_cues.sound("hook")
			flash("310 kg secured aboard. Bring the archive relay to Wren’s.")
			save_career()
		else:
			flash("Reel all the way in with F, then slow below 22 km/h to stow.")
	if pressed.get(KEY_B, false) and career.service.staffed() and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet):
		berth_at_staff_slip()
	elif pressed.get(KEY_B, false) and can_berth():
		berth_at_sea_slip()

func make_salvage_view() -> void:
	var blink := Career.BLINK
	barrel(self, 0.65, 0.9, 0.8, blink + Vector3(-9, -0.7, 5), RED)
	barrel(self, 0.10, 0.17, 4.8, blink + Vector3(-9, 1.7, 5), Palette.INK)
	var buoy_lens := blink + Vector3(-9, 4.1, 5)
	box(self, Vector3(1.12, 0.8, 1.12), buoy_lens, GOLD, true)
	var buoy_light := OmniLight3D.new()
	add_child(buoy_light)
	buoy_light.position = buoy_lens
	buoy_light.light_color = GOLD
	buoy_light.omni_range = 15.0
	lamps.append(buoy_light)
	pod_mesh = Node3D.new()
	add_child(pod_mesh)
	var shell := CapsuleMesh.new()
	shell.height = 3.1
	shell.radius = 0.68
	var body := mesh(pod_mesh, shell, Vector3.ZERO, Palette.SAGE)
	body.rotation.z = PI / 2.0
	for x in [-0.73, 0.73]:
		var collar := barrel(pod_mesh, 0.71, 0.71, 0.16, Vector3(x, 0, 0), Palette.INK, 12)
		collar.rotation.z = PI / 2.0
	box(pod_mesh, Vector3(0.65, 0.20, 0.34), Vector3(0, 0.62, 0), GOLD, true)
	rope = MeshInstance3D.new()
	add_child(rope)
	rope_material = mat(CREAM, true)
	rope_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	rope_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rope.material_override = rope_material
	rope.mesh = rope_mesh

	var grotto := Career.GROTTO
	var tower := grotto + Vector3(-13, 0, -15)
	for x in [-2.4, 2.4]:
		var foot := barrel(self, 0.17, 0.48, 27.0, tower + Vector3(x, 13.5, 0), Palette.TIMBER)
		foot.rotation.z = x * 0.020
	box(self, Vector3(16.0, 0.64, 2.75), tower + Vector3(-4, 26.5, 1), Palette.TIMBER)
	for offset in [-10.0, -4.5, 1.0]:
		var point := tower + Vector3(offset, 27.5, 1.0)
		var lens := box(self, Vector3(1.14, 0.92, 0.91), point, Palette.INK, true)
		mast_lenses.append(lens.material_override as StandardMaterial3D)
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = point
		lamp.light_color = GOLD
		lamp.omni_range = 23.0
		lamp.light_energy = 1.7
		mast_lamps.append(lamp)
	place_sign(tower + Vector3(-4, 30.5, 1), "WREN’S MOORING MAST")
	box(self, Vector3(8.4, 0.36, 2.2), Career.SLIP + Vector3(0, -0.36, -3), Palette.TIMBER)
	box(self, Vector3(3.6, 0.18, 2.5), Career.SLIP + Vector3(0, -0.42, 0.0), Palette.TIMBER)
	for offset in [Vector3(-3.9, -0.80, -3.8), Vector3(3.9, -0.80, -3.8), Vector3(-1.6, -0.80, 0.8), Vector3(1.6, -0.80, 0.8)]:
		barrel(self, 0.13, 0.19, 1.7, Career.SLIP + offset, Palette.TIMBER, 8)
	place_sign(Career.SLIP + Vector3(-2, 2.9, -2.15), "SEA SLIP")
	for x in [-4.2, 2.8]:
		var post := Career.SLIP + Vector3(x, -0.1, -3.3)
		barrel(self, 0.10, 0.19, 2.7, post + Vector3.UP * 1.35, Palette.TIMBER)
		var socket := post + Vector3.UP * 2.7
		var lens := box(self, Vector3(0.45, 0.55, 0.45), socket, Palette.INK, true)
		mast_lenses.append(lens.material_override as StandardMaterial3D)
		var spill := OmniLight3D.new()
		add_child(spill)
		spill.position = socket + Vector3(0, -0.25, 0.55)
		spill.light_color = GOLD
		spill.light_energy = 2.2
		spill.omni_range = 15.0
		mast_lamps.append(spill)
	mechanic = Node3D.new()
	add_child(mechanic)
	mechanic.position = Career.SLIP + Vector3(2.6, -0.18, -3.4)
	barrel(mechanic, 0.29, 0.39, 1.04, Vector3.UP * 0.69, RED, 8)
	barrel(mechanic, 0.23, 0.24, 0.35, Vector3.UP * 1.33, CREAM, 12)
	barrel(mechanic, 0.28, 0.37, 0.14, Vector3.UP * 1.54, Palette.INK, 12)

	welcome_lamp = Node3D.new()
	mechanic.add_child(welcome_lamp)
	welcome_lamp.position = Vector3(0.34, 1.0, 0.05)
	box(welcome_lamp, Vector3(0.13, 0.64, 0.13), Vector3(0.24, 0.08, 0), Palette.TIMBER).rotation.z = -0.84
	box(welcome_lamp, Vector3(0.23, 0.35, 0.23), Vector3(0.47, 0.32, 0), GOLD, true)

	var guest_pier := VISITOR_BERTH + Vector3(3.8, -0.35, 0)
	box(self, Vector3(2.1, 0.52, 8.0), guest_pier, Palette.TIMBER)
	for z in [-3.8, 3.8]:
		barrel(self, 0.24, 0.34, 3.0, guest_pier + Vector3(0, -0.28, z), Palette.TIMBER)
	visitor = Node3D.new()
	add_child(visitor)
	var hull := SphereMesh.new()
	hull.radial_segments = 16
	hull.rings = 8
	mesh(visitor, hull, Vector3.ZERO, Palette.SAGE).scale = Vector3(2.0, 1.1, 5.0)
	box(visitor, Vector3(2.7, 1.7, 2.7), Vector3(0, 1.35, 0.8), CREAM)
	box(visitor, Vector3(3.0, 0.24, 3.0), Vector3(0, 2.29, 0.8), RED)
	box(visitor, Vector3(0.66, 0.46, 0.18), Vector3(0, 1.62, -0.62), GOLD, true)
	var cabin_light := OmniLight3D.new()
	visitor.add_child(cabin_light)
	cabin_light.position = Vector3(0, 2.9, -1.1)
	cabin_light.light_color = GOLD
	cabin_light.omni_range = 9.0

func update_salvage_view(dt: float) -> void:
	kiln_bay.sync(career.kiln, career.clock, career.night_shift)
	port_orlov.sync(career.clock, career.passage.moored() and career.passage.berth == Passage.ORLOV)
	breach_view.sync(career.breach, career.clock, career.leg == Career.Leg.COMPLETE and career.service.staffed())
	var salvage = career.current_tether()
	var remote_tow: bool = career.kiln.active() or career.night_shift.recovering()
	var towing: bool = salvage.custody == Salvage.Custody.TOWED
	pod_mesh.visible = not remote_tow and (towing or salvage.custody == Salvage.Custody.FLOATING \
		or (career.leg == Career.Leg.BLINK_RUN and salvage.custody == Salvage.Custody.SHOAL and career.window_open()))
	pod_mesh.position = salvage.pod + Vector3.UP * (-0.36 + 0.09 * sin(career.clock * 2.0))
	rope.visible = towing
	if towing:
		var stern := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw)) * -2.8
		var tail: Vector3 = sim.pos + stern + Vector3.UP * 0.10
		var eye: Vector3 = kiln_bay.engine_eye.global_position if remote_tow else pod_mesh.position + Vector3.UP * 0.64
		rope_mesh.clear_surfaces()
		rope_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var slack := clampf((salvage.line - sim.pos.distance_to(salvage.pod)) * 0.12, 0.0, 0.38)
		var side := Vector3.UP.cross(eye - tail).normalized() * 0.085
		for i in 7:
			var t := float(i) / 6.0
			var point: Vector3 = tail.lerp(eye, t) - Vector3.UP * (sin(t * PI) * slack * (1.0 - salvage.tension))
			rope_mesh.surface_add_vertex(point + side)
			rope_mesh.surface_add_vertex(point - side)
		rope_mesh.surface_end()
		rope_material.albedo_color = CREAM.lerp(GOLD, salvage.tension)
		winch_timer -= dt
		var winching: bool = salvage.reeling and salvage.line > Salvage.MIN_LINE
		if winch_timer <= 0.0 and (winching or salvage.tension > 0.18):
			audio_cues.sound("winch" if winching else "strain", lerpf(0.85, 1.36, salvage.tension))
			winch_timer = lerpf(0.48, 0.21, salvage.tension)
	else:
		winch_timer = 0.0
	var powered: bool = career.mast_powered()
	for i in mast_lamps.size():
		mast_lamps[i].visible = powered
		mast_lenses[i].emission = GOLD if powered else Palette.INK
	mechanic.visible = powered
	region_dressing.sync_restoration(powered)
	region_dressing.update_traffic(career.clock)
	basin.update_traffic(career.clock)
	far_lantern.sync(career.survey, career.clock)
	visitor.visible = powered
	if powered:
		var progress: float = career.visitor_progress()
		welcome_lamp.rotation.z = sin(career.clock * 5.1) * 0.55 * (1.0 - smoothstep(0.7, 1.0, progress))
		mechanic.rotation.y = atan2(visitor.position.x - mechanic.position.x, visitor.position.z - mechanic.position.z)
		visitor.position = (VISITOR_BERTH + Vector3(-66, 0, 117)).lerp(VISITOR_BERTH, smoothstep(0.0, 1.0, progress))
		visitor.rotation.y = -0.51

func start_charter(kind: int) -> void:
	if career.take_charter(kind, sim.pos, sim.speed, sim.wet):
		sim.cargo_kg = career.cargo_mass()
		flash("Charter loaded. Take the low lee or cross the exposed shelf.")
		save_career()
	elif kind == Charter.PUMPS and career.service.active == Service.MOTH:
		flash("The crane load needs Albatross. Switch at Iona’s slip.")
	else:
		flash("Charter unavailable. Berth at Wren’s with a free hold.")

func board_port() -> String:
	if not sim.wet or sim.speed > 4.0:
		return ""
	if career.horizontal_distance(sim.pos, Career.GROTTO) <= 43.0:
		return "Wren’s Grotto"
	if career.horizontal_distance(sim.pos, Career.HOME) <= 31.0:
		return "Barnacle Jack’s"
	if career.horizontal_distance(sim.pos, Charter.HARBOR) <= 43.0:
		return "Lampwick"
	if career.horizontal_distance(sim.pos, Region.BELLWATER) <= 43.0:
		return "Bellwater"
	if at_far_lantern():
		return "Far Lantern"
	if career.kiln.is_service_water(sim.pos, sim.speed, sim.wet):
		return "Kiln Bay"
	if career.horizontal_distance(sim.pos, Region.ORLOV_SLIP) <= 45.0:
		return "Port Orlov"
	return ""

func workshop_port() -> String:
	if sim.on_deck and sim.speed <= 8.0:
		var wp_site: Dictionary = career.bases.at_workshop_plateau(sim.pos, sim.on_deck, sim.speed)
		if not wp_site.is_empty():
			return str(wp_site["name"])
		var shub_w: Dictionary = grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed)
		if not shub_w.is_empty():
			return str(shub_w["name"])
	if not sim.wet or sim.speed > 4.0:
		return ""
	if career.horizontal_distance(sim.pos, Career.GROTTO) <= 43.0:
		return "Wren’s Grotto"
	if career.horizontal_distance(sim.pos, Career.HOME) <= 31.0:
		return "Barnacle Jack’s"
	if kiln_service_available() or covered_service_available():
		return "Kiln Bay"
	if career.horizontal_distance(sim.pos, Region.ORLOV_SLIP) <= 45.0:
		return "Port Orlov"
	if at_wayfarer():
		return "Wayfarer Outpost"
	if not career.rigging.drydock_near(sim.pos, 40.0).is_empty():
		return "Floating Drydock"
	if SmugglerRun.is_inside_cave(sim.pos):
		return "Blackwater Cave Airbase"
	return ""

func workshop_pill_label() -> String:
	if career.workshop.care_pot > 0:
		return "Workshop · Claim +%d" % career.workshop.care_pot
	if career.workshop.hull < 0.85:
		return "Workshop · Repair %d%%" % roundi(career.workshop.hull * 100.0)
	return "Workshop"

func rescue_wait_allowed() -> bool:
	return career.service.rescue == Service.Rescue.SEARCH and not career.service.night(career.clock) \
		and board_port() == "Wren’s Grotto" and sim.speed <= 2.0

func wait_for_rescue() -> void:
	career.tick(career.service.until_night(career.clock) + 0.03)
	flash("The watch has lit the pilot lamps. Iona’s beacon is active.")
	save_career()

func fleet_port() -> String:
	if career.leg != Career.Leg.COMPLETE or not career.service.staffed() or sim.speed > 4.0:
		return ""
	if career.service.at_staff_slip(sim.pos, sim.speed, sim.wet) or at_lagoon_buoy():
		return "Wren’s Grotto"
	if kiln_service_available():
		return "Kiln Bay"
	return ""

func at_lagoon_buoy() -> bool:
	return career.clipper.sovereign_owned and sim.wet and sim.speed <= 8.0 \
		and career.horizontal_distance(sim.pos, Region.LAGOON_BUOY) <= 34.0

func at_gannet_slip() -> bool:
	return career.regatta.gannet_owned and sim.wet and sim.speed <= 8.0 \
		and career.horizontal_distance(sim.pos, Region.GANNET_SLIP) <= 26.0

func tavern_port() -> String:
	if not sim.wet or sim.speed > 4.0:
		return ""
	if career.horizontal_distance(sim.pos, Career.HOME) <= 34.0 or at_gannet_slip():
		return "The Bent Prop"
	if career.leg == Career.Leg.COMPLETE and (career.horizontal_distance(sim.pos, Career.GROTTO) <= 46.0 or at_lagoon_buoy()):
		return "Wren’s Aviators’ Mess"
	return ""

func toggle_gannet_helm() -> void:
	if not can_exchange_craft():
		flash("Finish your active job or race before changing boats.")
		return
	var res := {}
	if career.regatta.gannet_active:
		res = career.regatta.return_from_gannet(career.service.craft_name(career.service.active))
	else:
		if career.clipper.sovereign_active:
			career.clipper.sovereign_active = false
		res = career.regatta.board_gannet()
	if bool(res.get("ok", false)):
		sim = Flight.new()
		sim.pos = Region.GANNET_SLIP + Vector3(8.5, 0.0, 4.0) if career.regatta.gannet_active else Career.HOME
		sim.yaw = 0.0
		audio_cues.sound("prop", 1.32 if career.regatta.gannet_active else 1.0)
		board_mode = ""
		save_career()
	else:
		audio_cues.sound("strain", 0.85)
	flash(str(res.get("message", "")))

func toggle_sovereign_helm() -> void:
	if not can_exchange_craft():
		flash("Finish your active job before changing boats.")
		return
	var res := {}
	if career.clipper.sovereign_active:
		res = career.clipper.return_to_small_boat(career.service.craft_name(career.service.active))
	else:
		if career.regatta.gannet_active:
			career.regatta.gannet_active = false
		res = career.clipper.board_sovereign()
	if bool(res.get("ok", false)):
		sim = Flight.new()
		sim.pos = Region.LAGOON_BUOY + Vector3(-22.0, 0.0, 16.0) if career.clipper.sovereign_active else Service.STAFF_SLIP
		sim.yaw = -0.55 if career.clipper.sovereign_active else -2.05
		audio_cues.sound("prop", 0.78 if career.clipper.sovereign_active else 1.0)
		board_mode = ""
		save_career()
	else:
		audio_cues.sound("strain", 0.85)
	flash(str(res.get("message", "")))

func can_exchange_craft() -> bool:
	return career.charter.accepted == Charter.NONE and not career.carrying_packet() and not career.escort.underway() \
		and not career.kiln.active() and not career.survey.active() and not career.night_shift.active() \
		and not career.orlov.plane_active() and career.breach.custody != BlinkBreach.Custody.ABOARD \
		and not career.clipper.heavy_active() and not career.regatta.racing() \
		and not career.outpost.sos_active() and not career.outpost.mail_aboard

func handle_wingman_key() -> void:
	if wingman_view.active():
		var next_mode: int = wingman_view.cycle_mode(corsair_view.threat_live())
		match next_mode:
			wingman_view.Mode.COVER:
				speak("nell", "Climbing to Cover orbit — dropping illumination flares over your water!", "RADIO", 8.0)
			wingman_view.Mode.INTERCEPT:
				speak("nell", "Breaking to Intercept Captain Sera — sprint for Wren’s truce buoys!", "RADIO", 8.5)
			wingman_view.Mode.RTB:
				speak("nell", "Heading back to %s in %s — press U anytime you want a wing." % [
					career.service.berth_name(wingman_view.origin_berth), career.service.craft_name(wingman_view.craft_id)], "RADIO", 8.0)
			wingman_view.Mode.ECHELON:
				speak("nell", "Rejoining on your starboard wing in Echelon!", "RADIO", 7.5)
		return
	if not career.service.staffed():
		flash("Bring Iona home (Night Watch) before launching Nell as a wingman.")
		return
	if career.fleet.active():
		flash("Nell is out on a dispatch in %s (%ds left)." % [career.service.craft_name(career.fleet.craft_id), ceili(career.fleet.remaining(career.clock))])
		return
	if career.service.transferring():
		flash("Nell is currently ferrying %s between harbours." % career.service.craft_name(str(career.service.parked.get("id", ""))))
		return
	if career.service.parked.is_empty():
		return
	var pid: String = str(career.service.parked["id"])
	var pberth: String = str(career.service.parked["berth"])
	wingman_view.launch(pid, pberth, sim.pos, sim.yaw)
	audio_cues.sound("prop")
	speak("nell", "Airborne in %s! Forming on your starboard wing — press U for Cover flares or RTB." % career.service.craft_name(pid), "RADIO", 8.5)

func exchange_at_fleet_berth(slot: String) -> void:
	if career.clipper.sovereign_active:
		flash("Step down from Sovereign-6 at the Deep Lagoon Buoy (K → 5) before exchanging small craft.")
		return
	if career.regatta.gannet_active:
		flash("Step down from Gannet Mk.II at Jack’s Racing Slip (T → 6) before exchanging small craft.")
		return
	if wingman_view.active():
		flash("Nell is flying wingman in %s. Press U to send her RTB first." % career.service.craft_name(wingman_view.craft_id))
		return
	if career.fleet.active():
		flash("Nell is out flying %s (%ds left)." % [career.service.craft_name(career.fleet.craft_id), ceili(career.fleet.remaining(career.clock))])
		return
	if not can_exchange_craft():
		flash("Finish your active job before changing boats.")
		return
	var incoming: Dictionary = career.service.exchange(slot, sim.steam)
	if incoming.is_empty():
		return
	sim = Flight.new()
	sim.pos = Region.KILN_SLIP if slot == Service.KILN else Service.STAFF_SLIP
	sim.yaw = -PI / 2.0 if slot == Service.KILN else -2.05
	sim.steam = float(incoming["steam"])
	flash("%s ready. %s secured in the %s." % [career.service.craft_name(career.service.active),
		career.service.craft_name(career.service.parked["id"]), career.service.berth_name(slot)])
	board_mode = ""
	save_career()

func apply_board_keys(pressed: Dictionary) -> bool:
	if pressed.get(KEY_ESCAPE, false):
		board_mode = ""
		return true
	if not board_mode.is_empty():
		if pressed.get(KEY_UP, false):
			board_view.move_selection(-1)
			return true
		if pressed.get(KEY_DOWN, false):
			board_view.move_selection(1)
			return true
		if pressed.get(KEY_ENTER, false) and not (board_mode == "jobs" and board_port() == "Wren’s Grotto" and career.leg == Career.Leg.LANTERNS_OFFER):
			var chosen: int = board_view.selected_key()
			if chosen != 0 and chosen != KEY_ENTER:
				pressed = pressed.duplicate()
				pressed[chosen] = true
	if board_mode == "kiln" and board_port() in ["Wren’s Grotto", "Kiln Bay"]:
		var shift = career.night_shift
		var home := board_port() == "Wren’s Grotto"
		var job_started := false
		if career.can_take_night_shift():
			if home and pressed.get(KEY_1, false):
				if career.service.active == Service.ALBATROSS:
					if shift.stage == Shift.Stage.OFFER:
						shift.stage = Shift.Stage.PARTS
						shift.ridge_kit = false
						job_started = true
						speak("ada", "Heavy hoist boiler parts aboard Albatross. Follow the west pilot lights to my quay — Cinder Bell’s waiting outside.", "RADIO", 9.0)
					elif shift.stage == Shift.Stage.COMPLETE:
						shift.stage = Shift.Stage.FREIGHT
						job_started = true
				elif shift.stage in [Shift.Stage.OFFER, Shift.Stage.COMPLETE]:
					flash("Heavy boiler parts need Albatross. Swap boats at Iona’s slip (K).")
			elif home and pressed.get(KEY_2, false):
				if career.service.active == Service.MOTH:
					if shift.stage == Shift.Stage.OFFER:
						shift.start_ridge_run()
						chart_kiln = true
						chart_south = Kiln.south_open(career.clock)
						chart_home = false
						job_started = true
						speak("mara", "Express hoist relay aboard Moth! Take the South Shoulder before daylight fades — Cinder Bell’s holding outside the mouth.", "RADIO", 9.5)
					elif shift.stage == Shift.Stage.COMPLETE:
						shift.stage = Shift.Stage.GAUGE
						job_started = true
				elif shift.stage in [Shift.Stage.OFFER, Shift.Stage.COMPLETE]:
					flash("The South Shoulder ridge run needs Moth. Swap boats at Iona’s slip (K).")
			elif not home and shift.stage == Shift.Stage.RECOVERY_OFFER and career.service.active == Service.ALBATROSS:
				if pressed.get(KEY_3, false) or pressed.get(KEY_4, false):
					job_started = shift.begin_recovery(pressed.get(KEY_4, false), career.clock)
			elif not home and shift.stage == Shift.Stage.COMPLETE and career.service.active == Service.ALBATROSS and pressed.get(KEY_3, false):
				shift.begin_repeat()
				job_started = true
		if not home and pressed.get(KEY_X, false) and shift.divert():
			job_started = true
		if job_started:
			board_mode = ""
			sim.cargo_kg = career.cargo_mass()
			save_career()
			return true
		if pressed.get(KEY_J, false):
			board_mode = "jobs"
		elif pressed.get(KEY_X, false):
			if career.kiln.active() and career.kiln.tow.custody != Salvage.Custody.TOWED:
				career.kiln.accepted = false
				flash("Ada will leave the cradle where it is. The job can be resumed.")
				save_career()
			board_mode = "jobs"
		elif pressed.get(KEY_8, false) and career.can_start_kiln():
			career.kiln.start()
			board_mode = ""
			carrier_chart = false
			chart_basin = false
			flash("Kiln Bay accepted. Follow the pilot gate east of Wren’s.")
			save_career()
		return true
	if board_mode == "survey" and board_port() == "Wren’s Grotto":
		if pressed.get(KEY_X, false) or pressed.get(KEY_J, false):
			board_mode = "jobs"
		elif career.can_assign_survey():
			var watch := Survey.Crew.IONA if pressed.get(KEY_3, false) else (Survey.Crew.PLOVER if pressed.get(KEY_4, false) else Survey.Crew.NONE)
			var kind := Survey.Job.SURVEY if career.survey.finished() else Survey.Job.FINALE
			if pressed.get(KEY_8, false) and career.survey.finished():
				kind = Survey.Job.SALVAGE
				watch = Survey.Crew.IONA
			if career.survey.assign(kind, watch, career.clock):
				board_mode = ""
				sim.cargo_kg = career.cargo_mass()
				flash("Outer job accepted. Steer for the pilot gate west of the Kettle.")
				save_career()
		return true
	if board_mode == "escort" and board_port() == "Wren’s Grotto":
		if pressed.get(KEY_X, false) or pressed.get(KEY_J, false):
			board_mode = "jobs"
		elif (pressed.get(KEY_3, false) or pressed.get(KEY_4, false)) and career.can_take_escort():
			var route := Escort.Route.LEE if pressed.get(KEY_3, false) else Escort.Route.OPEN
			career.escort.accept(route, career.survey.finished())
			board_mode = ""
			flash("Last Light accepted. Board Cormorant at Iona’s slip and rally Plover.")
			save_career()
		return true
	if pressed.get(KEY_J, false) and not board_port().is_empty():
		board_mode = "" if board_mode == "jobs" else "jobs"
		if board_mode == "jobs":
			sim.throttle = 0.0
		return true
	if pressed.get(KEY_K, false) and not fleet_port().is_empty():
		board_mode = "" if board_mode == "fleet" else "fleet"
		sim.throttle = 0.0
		return true
	if board_mode == "regatta":
		if tavern_port().is_empty():
			board_mode = ""
			return false
		if pressed.get(KEY_T, false):
			board_mode = "tavern"
			return true
		if pressed.get(KEY_M, false):
			board_mode = "chart"
			return true
		if pressed.get(KEY_X, false) and career.regatta.racing():
			var wmsg: String = career.regatta.withdraw_race()
			if not wmsg.is_empty():
				audio_cues.sound("radio_click")
				flash(wmsg)
			return true
		if pressed.get(KEY_1, false) or pressed.get(KEY_2, false):
			var cid := "lagoon_sprint" if pressed.get(KEY_1, false) else "caldera_ridge"
			var rres: Dictionary = career.regatta.start_race(cid)
			if bool(rres.get("ok", false)):
				board_mode = ""
				audio_cues.sound("gate_chime")
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(rres.get("message", "")))
			return true
		if pressed.get(KEY_3, false):
			if not career.regatta.gannet_owned:
				var gbuy: Dictionary = career.regatta.buy_gannet(career.balance())
				if bool(gbuy.get("ok", false)):
					audio_cues.sound("coin")
					sync_workshop_visuals()
					save_career()
				else:
					audio_cues.sound("strain", 0.85)
				flash(str(gbuy.get("message", "")))
			else:
				toggle_gannet_helm()
			return true
		return true
	if pressed.get(KEY_T, false) and not tavern_port().is_empty() and not rescue_wait_allowed() and career.leg != Career.Leg.BLINK_RUN and board_mode != "jobs":
		board_mode = "" if board_mode == "tavern" else "tavern"
		if board_mode == "tavern":
			sim.throttle = 0.0
		return true
	if board_mode == "tavern":
		if tavern_port().is_empty():
			board_mode = ""
			return false
		if pressed.get(KEY_6, false):
			board_mode = "regatta"
			return true
		var tres := {}
		var tavail: int = career.balance()
		if pressed.get(KEY_1, false):
			tres = career.clipper.buy_sovereign(tavail, career.service.staffed())
		elif pressed.get(KEY_2, false):
			tres = career.clipper.hire_tomas(tavail, career.service.staffed())
		elif pressed.get(KEY_3, false):
			tres = career.clipper.start_heavy_job(Clipper.HeavyJob.ORLOV_TURBINE, career.kiln.working(career.clock), career.orlov.visited)
			if bool(tres.get("ok", false)):
				board_mode = ""
		elif pressed.get(KEY_4, false):
			tres = career.clipper.start_heavy_job(Clipper.HeavyJob.KILN_DREDGE, career.kiln.working(career.clock), career.orlov.visited)
			if bool(tres.get("ok", false)):
				board_mode = ""
		elif pressed.get(KEY_5, false):
			tres = career.clipper.buy_round(tavail, career.clock, career.breach)
		elif pressed.get(KEY_X, false) and career.clipper.heavy_active():
			var s_msg: String = career.clipper.stand_down_heavy()
			sim.cargo_kg = career.cargo_mass()
			flash(s_msg)
			save_career()
			return true
		if not tres.is_empty():
			if bool(tres.get("ok", false)):
				sim.cargo_kg = career.cargo_mass()
				audio_cues.sound("coin" if int(tres.get("cost", 0)) > 0 else "lamp")
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(tres.get("message", "")))
		return true
	if pressed.get(KEY_M, false):
		board_mode = "" if board_mode == "chart" else "chart"
		if board_mode == "chart":
			sim.throttle = 0.0
		return true
	if board_mode == "chart":
		if pressed.get(KEY_U, false):
			handle_wingman_key()
			return true
		if pressed.get(KEY_0, false):
			_toggle_chart_pin("")
			return true
		if pressed.get(KEY_J, false) and not board_port().is_empty():
			board_mode = "jobs"
			return true
		if pressed.get(KEY_TAB, false) and not workshop_port().is_empty():
			board_mode = "workshop"
			return true
		if pressed.get(KEY_5, false):
			var wres: Dictionary = career.outpost.start_relocate("", career.clock)
			if bool(wres.get("ok", false)):
				audio_cues.sound("wayfarer_horn")
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(wres.get("message", "")))
			return true
		if pressed.get(KEY_6, false):
			var sres: Dictionary = career.outpost.accept_sos(career.service.staffed())
			if bool(sres.get("ok", false)):
				board_mode = ""
				audio_cues.sound("flare_whoosh")
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(sres.get("message", "")))
			return true
		if pressed.get(KEY_7, false):
			var rres: Dictionary = career.economy.start_rig_raid(career.rigging, career.combat)
			if bool(rres.get("ok", false)):
				board_mode = ""
				audio_cues.sound("flare_whoosh")
				cockpit_hud.show_radio("bram", str(rres["message"]), "RED ALERT", 6.5)
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(rres.get("message", "")))
			return true
		if pressed.get(KEY_8, false):
			var bres: Dictionary = career.fortress.launch_dreadnought_hunt()
			board_mode = ""
			_toggle_chart_pin("ironhook")
			audio_cues.sound("wayfarer_horn")
			cockpit_hud.show_radio("bram", str(bres["message"]), "DREADNOUGHT", 7.0)
			flash(str(bres["message"]))
			return true
		var route_idx := 0 if pressed.get(KEY_1, false) else (1 if pressed.get(KEY_2, false) else (2 if pressed.get(KEY_3, false) else (3 if pressed.get(KEY_4, false) else -1)))
		if route_idx >= 0 and route_idx < FleetDispatch.ROUTES.size():
			var rid: String = str(FleetDispatch.ROUTES[route_idx]["id"])
			var dscale: float = career.outpost.dispatch_speed_scale()
			var mbonus: float = career.bases.dispatch_bonus_scale()
			var nell_free: bool = career.service.staffed() and not career.fleet.active() and not career.service.transferring() and not wingman_view.active() and not career.service.parked.is_empty()
			if nell_free:
				var dres: Dictionary = career.fleet.start_dispatch(rid, career.service, career.clock, career.kiln.working(career.clock), career.orlov.visited, dscale, mbonus)
				if bool(dres.get("ok", false)):
					audio_cues.sound("prop")
					save_career()
				else:
					audio_cues.sound("strain", 0.85)
				flash(str(dres.get("message", "")))
				return true
			if career.clipper.tomas_hired and not career.clipper.tomas_active() \
				and not career.clipper.free_craft_for_tomas(career.service, career.fleet, wingman_view.active()).is_empty():
				var tdres: Dictionary = career.clipper.start_tomas_dispatch(rid, career.service, career.fleet, wingman_view.active(), career.clock, career.kiln.working(career.clock), career.orlov.visited, dscale, mbonus)
				if bool(tdres.get("ok", false)):
					audio_cues.sound("prop", 0.80)
					save_career()
				else:
					audio_cues.sound("strain", 0.85)
				flash(str(tdres.get("message", "")))
				return true
			if wingman_view.active():
				audio_cues.sound("strain", 0.85)
				flash("Nell is flying wingman in %s. Press U to send her RTB first." % career.service.craft_name(wingman_view.craft_id))
				return true
			var dres2: Dictionary = career.fleet.start_dispatch(rid, career.service, career.clock, career.kiln.working(career.clock), career.orlov.visited, dscale, mbonus)
			audio_cues.sound("strain", 0.85)
			flash(str(dres2.get("message", "")))
		return true
	if pressed.get(KEY_TAB, false) and not workshop_port().is_empty():
		board_mode = "" if board_mode == "workshop" else "workshop"
		if board_mode == "workshop":
			sim.throttle = 0.0
		return true
	if board_mode == "mesa_bases":
		var at_site_mb: Dictionary = career.bases.site_at(sim.pos) if (sim.on_deck and sim.speed <= 8.0) else {}
		if workshop_port().is_empty() and at_site_mb.is_empty():
			board_mode = ""
			return false
		if pressed.get(KEY_9, false) and not workshop_port().is_empty():
			board_mode = "base"
			return true
		if pressed.get(KEY_TAB, false) and not workshop_port().is_empty():
			board_mode = "workshop"
			return true
		if pressed.get(KEY_M, false):
			board_mode = "chart"
			return true
		var mb_res := {}
		var mb_avail: int = career.balance()
		var site_idx := 0 if pressed.get(KEY_1, false) else (1 if pressed.get(KEY_2, false) else (2 if pressed.get(KEY_3, false) else -1))
		if site_idx >= 0 and site_idx < CrownBases.SITES.size():
			var sid: String = str(CrownBases.SITES[site_idx]["id"])
			var nxt: Dictionary = career.bases.next_upgrade(sid)
			if nxt.is_empty():
				mb_res = {"ok": false, "message": "%s is already a complete 4/4 Crown Outpost." % str(CrownBases.SITES[site_idx]["name"])}
			else:
				mb_res = career.bases.build_tier(sid, str(nxt["tier"]), mb_avail, career.service.staffed())
		elif pressed.get(KEY_4, false):
			var ex_res: Dictionary = career.bases.accept_express(str(at_site_mb.get("id", "")))
			if bool(ex_res.get("ok", false)):
				board_mode = ""
				sim.cargo_kg = career.cargo_mass()
				audio_cues.sound("lamp")
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(ex_res.get("message", "")))
			return true
		if not mb_res.is_empty():
			if bool(mb_res.get("ok", false)):
				audio_cues.sound("coin")
				audio_cues.sound("wrench")
				bases_view.sync(career.bases, career.clock)
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(mb_res.get("message", "")))
		return true
	if board_mode == "base":
		if workshop_port().is_empty():
			board_mode = ""
			return false
		if pressed.get(KEY_7, false):
			board_mode = "mesa_bases"
			return true
		var bres := {}
		var bavail: int = career.balance()
		if pressed.get(KEY_1, false):
			bres = career.fleet.buy_base_upgrade(FleetDispatch.GEOTHERMAL, bavail)
		elif pressed.get(KEY_2, false):
			bres = career.fleet.buy_base_upgrade(FleetDispatch.RAILWAY, bavail)
		elif pressed.get(KEY_3, false):
			bres = career.fleet.buy_base_upgrade(FleetDispatch.SEISMIC, bavail)
		elif pressed.get(KEY_4, false):
			bres = career.workshop.buy_or_toggle_relic(Workshop.GYRO, bavail)
		elif pressed.get(KEY_5, false):
			bres = career.outpost.buy_wayfarer(bavail, career.service.staffed())
		elif pressed.get(KEY_6, false):
			bres = career.outpost.buy_derrick(bavail)
		if not bres.is_empty():
			if bool(bres.get("ok", false)):
				if bool(bres.get("bought", false)):
					audio_cues.sound("coin")
				audio_cues.sound("wayfarer_horn" if pressed.get(KEY_5, false) else "wrench")
				sim.apply_tuning(career.workshop.flight_tuning())
				sync_workshop_visuals()
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(bres.get("message", "")))
		return true
	if board_mode == "workshop":
		if workshop_port().is_empty():
			board_mode = ""
			return false
		if pressed.get(KEY_9, false):
			board_mode = "base"
			return true
		var res := {}
		var avail: int = career.balance()
		if pressed.get(KEY_1, false):
			res = career.workshop.buy_or_toggle_relic(Workshop.PIEZO, avail)
		elif pressed.get(KEY_2, false):
			res = career.workshop.buy_or_toggle_relic(Workshop.FOILS, avail)
		elif pressed.get(KEY_3, false):
			res = career.workshop.buy_or_toggle_relic(Workshop.BLOWER, avail)
		elif pressed.get(KEY_4, false):
			res = career.workshop.buy_or_apply_livery(Workshop.LIVERY_COBALT, avail)
		elif pressed.get(KEY_5, false):
			res = career.workshop.buy_or_apply_livery(Workshop.LIVERY_OCHRE, avail)
		elif pressed.get(KEY_6, false):
			res = career.workshop.buy_or_apply_livery(Workshop.LIVERY_CRIMSON, avail)
		elif pressed.get(KEY_0, false):
			res = career.workshop.buy_or_apply_livery(Workshop.LIVERY_DEFAULT, avail)
		elif pressed.get(KEY_7, false):
			res = career.workshop.repair(avail, career.fleet.has_base(FleetDispatch.RAILWAY))
		elif pressed.get(KEY_8, false):
			res = career.workshop.claim_care_bonus()
		elif pressed.get(KEY_G, false) and (workshop_port() == "Port Orlov" or career.orlov.visited):
			res = career.workshop.buy_green_throttle(avail)
		if not res.is_empty():
			if res.get("ok", false):
				if int(res.get("claimed", 0)) > 0 or bool(res.get("bought", false)):
					audio_cues.sound("coin")
				else:
					audio_cues.sound("wrench")
				sim.apply_tuning(career.workshop.flight_tuning())
				sync_workshop_visuals()
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(res.get("message", "")))
		return true
	if board_mode == "jobs" and not board_port().is_empty():
		if pressed.get(KEY_O, false):
			board_mode = ""
			return true
		if pressed.get(KEY_ENTER, false) and board_port() == "Wren’s Grotto" and career.leg == Career.Leg.LANTERNS_OFFER:
			var accepted: String = career.act(sim.pos, sim.speed, sim.wet)
			if not accepted.is_empty():
				board_mode = ""
				flash(accepted)
				save_career()
			return true
		if pressed.get(KEY_F, false):
			board_mode = ""
			return false
		if pressed.get(KEY_8, false) and board_port() in ["Wren’s Grotto", "Kiln Bay"] and career.survey.finished():
			board_mode = "kiln"
			return true
		if board_port() == "Wren’s Grotto":
			if pressed.get(KEY_7, false) and career.escort.stores_open:
				board_mode = "survey"
			elif pressed.get(KEY_6, false) and career.passage.delivered_to_wren:
				board_mode = "escort"
			elif pressed.get(KEY_X, false) and career.escort.withdraw():
				flash("Escort called off. Return to Iona at Wren’s.")
				save_career()
			elif pressed.get(KEY_1, false) or pressed.get(KEY_2, false):
				start_charter(Charter.MAIL if pressed.get(KEY_1, false) else Charter.PUMPS)
			elif pressed.get(KEY_3, false) or pressed.get(KEY_4, false):
				var selected := Service.Route.LEE if pressed.get(KEY_3, false) else Service.Route.OPEN
				if career.can_accept_rescue() and career.service.accept(selected):
					flash("Night Watch accepted. Follow your route’s pilot lamp." if career.service.night(career.clock)
						else "Night Watch accepted. Press T here to wait for Iona’s signal.")
					save_career()
			elif pressed.get(KEY_X, false) and career.service.decline():
				flash("Night Watch stood down. You can take the call again.")
				save_career()
			elif pressed.get(KEY_T, false) and rescue_wait_allowed():
				wait_for_rescue()
			elif pressed.get(KEY_5, false) and not career.service.underway() and career.leg == Career.Leg.COMPLETE:
				var result: String = career.act(sim.pos, sim.speed, sim.wet)
				if not result.is_empty():
					flash(result)
					save_career()
		elif board_port() == "Port Orlov":
			if pressed.get(KEY_1, false):
				var ores: Dictionary = career.orlov.start_plane_contract(Orlov.Contract.NAPHTHA_PEACEFUL)
				if bool(ores.get("ok", false)):
					board_mode = ""
					sim.cargo_kg = career.cargo_mass()
					audio_cues.sound("lamp")
					save_career()
				flash(str(ores.get("message", "")))
			elif pressed.get(KEY_2, false):
				var ores2: Dictionary = career.orlov.start_plane_contract(Orlov.Contract.BLOCKADE_CONTESTED)
				if bool(ores2.get("ok", false)):
					board_mode = ""
					sim.cargo_kg = career.cargo_mass()
					corsair_view.spawn_for_run(sim.pos)
					audio_cues.sound("escort_call")
					save_career()
				flash(str(ores2.get("message", "")))
			elif pressed.get(KEY_3, false):
				var gres: Dictionary = career.workshop.buy_green_throttle(career.balance())
				if bool(gres.get("ok", false)):
					audio_cues.sound("coin")
					audio_cues.sound("steam")
					sim.apply_tuning(career.workshop.flight_tuning())
					save_career()
				else:
					audio_cues.sound("strain", 0.85)
				flash(str(gres.get("message", "")))
			elif pressed.get(KEY_X, false) and career.orlov.active():
				var sres: String = career.orlov.stand_down()
				corsair_view.reset_encounter()
				sim.cargo_kg = career.cargo_mass()
				flash(sres)
				save_career()
		if pressed.get(KEY_V, false):
			var result: String = career.handle_packet(sim.pos, sim.speed, sim.wet)
			if not result.is_empty():
				flash(result)
				save_career()
		return true
	if board_mode == "fleet":
		var port := fleet_port()
		if port.is_empty():
			board_mode = ""
			return false
		if port == "Wren’s Grotto":
			if pressed.get(KEY_5, false) and career.clipper.sovereign_owned:
				toggle_sovereign_helm()
			elif pressed.get(KEY_3, false) and career.kiln.working(career.clock):
				if wingman_view.active():
					flash("Nell is flying wingman in %s. Press U to send her RTB first." % career.service.craft_name(wingman_view.craft_id))
				elif career.fleet.active():
					flash("Nell is out flying %s (%ds left)." % [career.service.craft_name(career.fleet.craft_id), ceili(career.fleet.remaining(career.clock))])
				elif career.service.send_to_kiln(career.clock):
					start_ferry_chart()
			elif career.service.parked_at_wrens() and (pressed.get(KEY_1, false) or pressed.get(KEY_2, false)):
				exchange_at_fleet_berth(Service.WATER if pressed.get(KEY_1, false) else Service.HANGAR)
		elif career.service.parked_at_kiln():
			if pressed.get(KEY_1, false):
				exchange_at_fleet_berth(Service.KILN)
			elif pressed.get(KEY_3, false) or pressed.get(KEY_4, false):
				if wingman_view.active():
					flash("Nell is flying wingman in %s. Press U to send her RTB first." % career.service.craft_name(wingman_view.craft_id))
				elif career.fleet.active():
					flash("Nell is out flying %s (%ds left)." % [career.service.craft_name(career.fleet.craft_id), ceili(career.fleet.remaining(career.clock))])
				else:
					var berth := Service.WATER if pressed.get(KEY_3, false) else Service.HANGAR
					if career.service.send_to_wrens(berth, career.clock):
						start_ferry_chart()
		return true
	board_mode = ""
	return false

func start_ferry_chart() -> void:
	var landing: String = career.service.transfer_destination()
	chart_kiln = true
	chart_home = landing != Service.KILN
	chart_basin = false
	flash("%s departing in %s · %s in %ds." % [Service.FERRY_CREW, career.service.craft_name(career.service.parked["id"]),
		career.service.berth_name(landing), int(Service.TRANSFER_SECONDS)])
	audio_cues.sound("prop")
	save_career()

func update_board() -> void:
	var chart_open := board_mode == "chart" and not postcard
	chart_view.visible = chart_open
	board_view.visible = not board_mode.is_empty() and not chart_open and not postcard
	cockpit_hud.set_board_open(chart_open or board_view.visible or settings_open)
	if chart_open:
		chart_view.sync_chart(career, sim.pos, sim.yaw, sky_clock.report_at(career.clock), _last_active_target, chart_pin_id,
			wingman_view.active(), wingman_view.mode_label(), wingman_view.pos, corsair_view.threat_live(), corsair_view.pos, lifelines_view.active_barge_positions())
		return
	if not board_view.visible:
		return
	board_view.position.y = maxf(136.0, hud_panel.position.y + maxf(hud_panel.size.y, hud_panel.get_combined_minimum_size().y) + 10.0)
	var service = career.service
	var rows: Array[String] = []
	var quick: Array = []
	if board_mode == "regatta":
		var rport := tavern_port()
		if rport.is_empty():
			board_mode = ""
			board_view.hide()
			cockpit_hud.set_board_open(false)
			return
		var reg = career.regatta
		var ravail: int = career.balance()
		var r_actions: Array = [KEY_1, KEY_2, KEY_3, 0]
		for i in Regatta.COURSES.size():
			var cspec: Dictionary = Regatta.COURSES[i]
			var cid: String = str(cspec["id"])
			var medal_str := str(reg.medals.get(cid, "")).to_upper()
			var c_st := "No medal yet"
			if reg.active_course == cid:
				c_st = "RACING NOW (%s)" % Regatta.format_time(reg.elapsed)
			elif not medal_str.is_empty():
				c_st = "%s · Best %s" % [medal_str, Regatta.format_time(float(reg.best_times.get(cid, 0.0)))]
			rows.append("%d  %s · %s\n%s (+%d scrip)" % [i + 1, str(cspec["name"]), c_st, str(cspec["summary"]), int(cspec["gold_pay"])])
		var g_title := "Commission Gannet Mk.II Skimmer"
		var g_st := "%d scrip" % Regatta.GANNET_COST if ravail >= Regatta.GANNET_COST else "%d scrip · need %d more" % [Regatta.GANNET_COST, Regatta.GANNET_COST - ravail]
		if reg.gannet_owned:
			g_title = "Moor Gannet Mk.II & board %s" % service.craft_name(service.active) if reg.gannet_active else "Board Gannet Mk.II Skimmer"
			g_st = "ACTIVE HELM" if reg.gannet_active else "OWNED (Jack’s Racing Slip)"
		rows.append("3  %s · %s\nCrimson-brass Schneider float-racer · High-rev 4-blade nose prop · %s" % [g_title, g_st, "Jack’s Racing Slip"])
		var lm_tags: PackedStringArray = []
		var short_names := {"jacks": "Jack’s", "wrens": "Wren’s", "crown": "Crown", "far_lantern": "Far Lantern", "kiln_bay": "Kiln Bay", "port_orlov": "Port Orlov"}
		for lm in Regatta.LANDMARKS:
			var lid: String = str(lm["id"])
			var mark := "[✓]" if lid in reg.postcards else "[ ]"
			lm_tags.append("%s %s" % [mark, str(short_names.get(lid, lid))])
		rows.append("Postcard Expedition Logbook · %d / %d stamped · Press P within 280 m (+45 scrip · +150 mastery)\n%s" % [
			reg.postcards.size(), Regatta.LANDMARKS.size(), "  ·  ".join(lm_tags)])
		if reg.racing():
			quick.append({"label": "X · Withdraw Active Race", "key": KEY_X})
		quick.append({"label": "T · Back to Tavern", "key": KEY_T})
		quick.append({"label": "M · Chart Table", "key": KEY_M})
		board_view.present("The Verdigris Cup & Postcard Logbook", "Balance: %d scrip   ·   Races: %d   ·   Postcards: %d/%d" % [
			ravail, reg.races_finished, reg.postcards.size(), Regatta.LANDMARKS.size()], rows, "Click a course or Gannet, or press 1–3  ·  T  Tavern  ·  Esc  Close", r_actions, quick)
		return
	if board_mode == "tavern":
		var tport := tavern_port()
		if tport.is_empty():
			board_mode = ""
			board_view.hide()
			cockpit_hud.set_board_open(false)
			return
		var clip = career.clipper
		var tavail: int = career.balance()
		var t_actions: Array = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
		var sov_st := "COMMISSIONED (Deep Lagoon Buoy)" if clip.sovereign_owned else ("%d scrip" % Clipper.SOVEREIGN_COST if tavail >= Clipper.SOVEREIGN_COST else "%d scrip · need %d more" % [Clipper.SOVEREIGN_COST, Clipper.SOVEREIGN_COST - tavail])
		rows.append("1  Commission Sovereign-6 Sea Clipper · %s\n4-engine heavy clipper · Dual winch (1,150 kg cargo) · Deep Lagoon Buoy berth" % sov_st)
		var tom_st := "HIRED (Chart Table 2nd pilot)" if clip.tomas_hired else ("%d scrip retainer" % Clipper.TOMAS_COST if tavail >= Clipper.TOMAS_COST else "%d scrip · need %d more" % [Clipper.TOMAS_COST, Clipper.TOMAS_COST - tavail])
		rows.append("2  Hire Freelance Pilot Tomas · %s\nRuns independent Chart Table dispatches (+30%% bonus in Sovereign-6) even while Nell flies wingman" % tom_st)
		var h1_st := "Available (+265 scrip)" if (clip.sovereign_active and career.orlov.visited and not clip.heavy_active()) else ("Pilot Sovereign-6 & visit Port Orlov" if not clip.sovereign_active or not career.orlov.visited else "Active")
		rows.append("3  Heavy Consortium: Port Orlov Twin-Turbine Manifold · 1,100 kg · %s" % h1_st)
		var h2_st := "Available (+245 scrip)" if (clip.sovereign_active and career.kiln.working(career.clock) and not clip.heavy_active()) else ("Pilot Sovereign-6 & restore Kiln Bay" if not clip.sovereign_active or not career.kiln.working(career.clock) else "Active")
		rows.append("4  Heavy Consortium: Kiln Caldera Dredge Boiler · 1,150 kg · %s" % h2_st)
		rows.append("5  Buy a Round of Spiced Rum · %d scrip · Hear neutral-truce rumors & next Blink-Island site" % Clipper.ROUND_COST)
		if clip.heavy_active():
			quick.append({"label": "X · Unload Heavy Consortium cargo", "key": KEY_X})
		quick.append({"label": "6 · Verdigris Cup & Postcards", "key": KEY_6})
		quick.append({"label": "M · Chart Table", "key": KEY_M})
		quick.append({"label": "J · Job Board", "key": KEY_J})
		board_view.present(tport + " · Squadron & Heavy Contracts", "Balance: %d scrip   ·   Crew: %s" % [tavail, "Nell & Tomas" if clip.tomas_hired else ("Nell" if service.staffed() else "Solo")], rows, "Click an option or press 1–6  ·  T or Esc  Close", t_actions, quick)
		return
	if board_mode == "mesa_bases":
		var at_site_mb2: Dictionary = career.bases.site_at(sim.pos) if (sim.on_deck and sim.speed <= 8.0) else {}
		if workshop_port().is_empty() and at_site_mb2.is_empty():
			board_mode = ""
			board_view.hide()
			cockpit_hud.set_board_open(false)
			return
		var avail_m: int = career.balance()
		var cb = career.bases
		var m_actions: Array = []
		for i in CrownBases.SITES.size():
			var sp: Dictionary = CrownBases.SITES[i]
			var sid: String = str(sp["id"])
			var built: int = cb.site_tier_count(sid)
			var nxt: Dictionary = cb.next_upgrade(sid)
			var line := ""
			if nxt.is_empty():
				line = "%d  %s (%s) · COMPLETE 4/4 CROWN OUTPOST — Airstrip, Hangar, Airship Mast & Settlement" % [i + 1, str(sp["name"]), str(sp["region"])]
			else:
				var cost: int = int(nxt["cost"])
				var c_tag := "%d scrip" % cost if avail_m >= cost else "%d scrip · need %d more" % [cost, cost - avail_m]
				line = "%d  %s (%d/4) · Build %s (%s) — %s" % [i + 1, str(sp["name"]), built, str(nxt["label"]), c_tag, str(sp["region"])]
			rows.append(line)
			m_actions.append([KEY_1, KEY_2, KEY_3][i])
		var ex_pay: int = CrownBases.EXPRESS_PAY + (CrownBases.EXPRESS_TOWN_BONUS if cb.built_towns() > 0 else 0)
		var ex_st := "ACTIVE → %s" % cb.express_dest_name() if cb.express_active() else "+%d scrip · 110 kg · Climb & land on hilltop strip" % ex_pay
		rows.append("4  Crown Plateau Express Airmail · %s" % ex_st)
		m_actions.append(KEY_4)
		if not workshop_port().is_empty():
			quick.append({"label": "9 · Wren’s Base & Wayfarer", "key": KEY_9})
			quick.append({"label": "Tab · Workshop", "key": KEY_TAB})
		quick.append({"label": "M · Chart Table", "key": KEY_M})
		board_view.present("Crown Mesa Bases & Hilltop Airfields", "Balance: %d scrip   ·   Mesas: %d/12   ·   Masts: +%d%% dispatch   ·   Caves: %d/3" % [
			avail_m, cb.total_built_tiers(), roundi(float(cb.built_masts()) * CrownBases.MAST_DISPATCH_BONUS * 100.0), cb.charted_caves.size()],
			rows, "Click a site or press 1–4  ·  M  Chart  ·  Esc  Close", m_actions, quick)
		return
	if board_mode == "base":
		var bport := workshop_port()
		if bport.is_empty():
			board_mode = ""
			board_view.hide()
			cockpit_hud.set_board_open(false)
			return
		var avail_b: int = career.balance()
		var flt = career.fleet
		var w_b = career.workshop
		var b_actions: Array = []
		for i in FleetDispatch.BASE_UPGRADES.size():
			var spec: Dictionary = FleetDispatch.BASE_UPGRADES[i]
			var bid: String = spec["id"]
			var st := "BUILT" if flt.has_base(bid) else ("%d scrip" % int(spec["cost"]) if avail_b >= int(spec["cost"]) else "%d scrip · need %d more" % [int(spec["cost"]), int(spec["cost"]) - avail_b])
			rows.append("%d  %s · %s — %s" % [i + 1, spec["name"], st, spec["summary"]])
			b_actions.append(int(spec["key"]))
		var gspec: Dictionary = Workshop.ADVANCED_RELIC
		var gst := "%d scrip" % int(gspec["cost"])
		if w_b.is_equipped(Workshop.GYRO):
			gst = "FITTED · stow"
		elif w_b.has_relic(Workshop.GYRO):
			gst = "STOWED · fit"
		elif avail_b < int(gspec["cost"]):
			gst = "%d scrip · need %d more" % [int(gspec["cost"]), int(gspec["cost"]) - avail_b]
		rows.append("4  %s · %s — %s" % [gspec["name"], gst, gspec["summary"]])
		b_actions.append(KEY_4)
		var outp = career.outpost
		var wst := "COMMISSIONED (%s)" % Outpost.anchor_name(outp.anchor_id) if outp.owned else ("%d scrip" % Outpost.WAYFARER_COST if avail_b >= Outpost.WAYFARER_COST else "%d scrip · need %d more" % [Outpost.WAYFARER_COST, Outpost.WAYFARER_COST - avail_b])
		rows.append("5  Wayfarer Mobile Outpost · %s — Deep-water slip, Workshop & truce zone (move M → 5)" % wst)
		b_actions.append(KEY_5)
		var dst := "MOUNTED (-20% dispatch & Vault derrick)" if outp.derrick_built else ("Needs Wayfarer" if not outp.owned else ("%d scrip" % Outpost.DERRICK_COST if avail_b >= Outpost.DERRICK_COST else "%d scrip · need %d more" % [Outpost.DERRICK_COST, Outpost.DERRICK_COST - avail_b]))
		rows.append("6  Wayfarer Salvage Derrick · %s — Crack Vaults at Wayfarer & -20%% crew transit" % dst)
		b_actions.append(KEY_6)
		quick.append({"label": "7 · Crown Mesa Bases (%d/12)" % career.bases.total_built_tiers(), "key": KEY_7})
		quick.append({"label": "Tab · Back to Workshop", "key": KEY_TAB})
		quick.append({"label": "M · Chart Table", "key": KEY_M})
		board_view.present("Wren’s Base, Gyro & Mobile Outpost", "Balance: %d scrip   ·   Wren’s: %d/3   ·   Outpost: %s" % [
			avail_b, flt.owned_bases.size(), Outpost.anchor_name(outp.anchor_id) if outp.owned else "None"], rows, "Click an upgrade or press 1–7  ·  Tab  Workshop  ·  Esc  Close", b_actions, quick)
		return
	if board_mode == "workshop":
		var wport := workshop_port()
		if wport.is_empty():
			board_mode = ""
			board_view.hide()
			cockpit_hud.set_board_open(false)
			return
		var w = career.workshop
		var avail: int = career.balance()
		var hull_pct := roundi(w.hull * 100.0)
		var wear_note := " (drag penalty)" if w.hull < 0.80 else ""
		var summary := "Balance: %d scrip   ·   Hull: %d%%%s   ·   Paint: %s" % [avail, hull_pct, wear_note, w.active_livery_name()]
		if w.care_pot > 0:
			summary += "   ·   Guild bonus: +%d scrip" % w.care_pot
		var actions: Array = []
		for i in Workshop.RELICS.size():
			var spec: Dictionary = Workshop.RELICS[i]
			var rid: String = spec["id"]
			var status := "%d scrip" % int(spec["cost"])
			if w.is_equipped(rid):
				status = "FITTED · click to stow"
			elif w.has_relic(rid):
				status = "STOWED · click to fit"
			elif avail < int(spec["cost"]):
				status = "%d scrip · need %d more" % [int(spec["cost"]), int(spec["cost"]) - avail]
			rows.append("%d  %s  ·  %s\n%s" % [i + 1, spec["name"], status, spec["summary"]])
			actions.append(int(spec["key"]))
		for i in range(1, Workshop.LIVERIES.size()):
			var lspec: Dictionary = Workshop.LIVERIES[i]
			var lid: String = lspec["id"]
			var lstatus := "%d scrip" % int(lspec["cost"])
			if w.active_livery == lid:
				lstatus = "ACTIVE"
			elif w.has_livery(lid):
				lstatus = "OWNED · free repaint"
			rows.append("%d  %s  ·  %s  ·  %s" % [i + 3, lspec["name"], lstatus, lspec["summary"]])
			actions.append(int(lspec["key"]))
		if w.care_pot > 0:
			quick.append({"label": "8 · Claim +%d Guild Care Bonus" % w.care_pot, "key": KEY_8})
		if w.needs_repair():
			var rcost: int = w.repair_cost(career.fleet.has_base(FleetDispatch.RAILWAY))
			if avail >= rcost:
				var rail_tag := " · 50% Railway" if career.fleet.has_base(FleetDispatch.RAILWAY) else ""
				quick.append({"label": "7 · Repair hull to 100%% (%d scrip%s)" % [rcost, rail_tag], "key": KEY_7})
			elif w.hull < 0.85:
				quick.append({"label": "7 · Emergency patch to 85% (free)", "key": KEY_7})
			else:
				quick.append({"label": "7 · Overhaul hull (%d scrip)" % rcost, "key": KEY_7})
		if w.active_livery != Workshop.LIVERY_DEFAULT:
			quick.append({"label": "0 · Restore First Light Vermilion", "key": KEY_0})
		if wport == "Port Orlov" or career.orlov.visited:
			var gt_lbl := "G · Green-Throttle (%d%%)" % roundi(w.green_throttle_charge * 100.0) if w.has_green_throttle() else "G · Green-Throttle (%d scrip)" % Workshop.GREEN_THROTTLE_COST
			quick.append({"label": gt_lbl, "key": KEY_G})
		quick.append({"label": "9 · Wren’s Base & Gyro (%d/3)" % career.fleet.owned_bases.size(), "key": KEY_9})
		quick.append({"label": "J · Job Board", "key": KEY_J})
		board_view.present(wport + " · Workshop & Outfitting", summary, rows, "Click a fitting or paint, use ↑/↓ + Enter, or press its key  ·  Tab or Esc  Close", actions, quick)
		return
	if board_mode == "fleet":
		var parked: Dictionary = service.parked
		var stored: String = service.craft_name(parked["id"])
		var port := fleet_port()
		var active_name: String = Regatta.GANNET_NAME if career.regatta.gannet_active else (Clipper.SOVEREIGN_NAME if career.clipper.sovereign_active else service.craft_name(service.active))
		rows.append("Active · %s    /    %s · %s" % [
			active_name, stored, service.berth_name(parked["berth"])])
		if career.clipper.sovereign_owned:
			var buoy_id: String = bent_prop_view.moored_craft_id(career)
			var buoy_lbl: String = "Empty (Tomas on dispatch)" if buoy_id.is_empty() else (career.clipper.craft_display_name(buoy_id) + " moored")
			rows.append("Deep Lagoon Buoy · %s" % buoy_lbl)
			if port == "Wren’s Grotto" and can_exchange_craft():
				var swap_lbl := ("5  Moor Sovereign-6 at Deep Buoy and board %s" % service.craft_name(service.active)) if career.clipper.sovereign_active else "5  Board Sovereign-6 Sea Clipper at Deep Lagoon Buoy"
				rows.append(swap_lbl)
		if service.transferring():
			rows.append("%s is taking %s to %s · %ds" % [
				Service.FERRY_CREW, stored, service.berth_name(service.transfer_destination()), ceili(service.transfer_remaining(career.clock))])
		if port == "Wren’s Grotto" and service.parked_at_wrens():
			if can_exchange_craft():
				rows.append("1  Store your boat in the water cradle and launch %s" % stored)
				rows.append("2  Store your boat in the cliff hangar and launch %s" % stored)
			if career.kiln.working(career.clock):
				rows.append("3  Send %s with %s to Kiln Bay · %ds" % [stored, Service.FERRY_CREW, int(Service.TRANSFER_SECONDS)])
		elif port == "Kiln Bay" and service.parked_at_kiln():
			if can_exchange_craft():
				rows.append("1  Take %s and leave your current boat in the guest cradle" % stored)
			rows.append("3  Send %s with %s to Wren’s water cradle · %ds" % [stored, Service.FERRY_CREW, int(Service.TRANSFER_SECONDS)])
			rows.append("4  Send %s with %s to Wren’s cliff hangar · %ds" % [stored, Service.FERRY_CREW, int(Service.TRANSFER_SECONDS)])
		if not can_exchange_craft():
			rows.append("Finish your active job before changing boats.")
		var hint := "Click a row or press its key  ·  K or Esc  Close"
		if career.kiln.working(career.clock):
			hint += "  ·  I  Crossing chart"
		board_view.present(port + " · Fleet", "Each boat keeps its name and berth.", rows, hint, [], quick)
		return
	if board_mode == "kiln" and career.kiln.working(career.clock):
		var stage: int = career.night_shift.stage
		rows.append(Kiln.approach_report(career.clock))
		if stage == Shift.Stage.OFFER:
			rows.append("Mara’s ferry Cinder Bell is held outside the caldera while Ada’s recovery slip is cold. Same harbour, two ways in:")
		elif career.night_shift.ferry_home(career.clock):
			rows.append("Cinder Bell is home at the lit walkway. Mara’s ferry crew is ashore and Ada’s works are open.")
		else:
			rows.append("Ada works the crane. Mara rigs the condenser. Iona stamps the return folio.")
		var k_actions: Array = [0, 0]
		if stage == Shift.Stage.RECOVERY_OFFER:
			if career.service.active == Service.ALBATROSS:
				rows.append("3  Mara draws the cradle into the lee · 85 scrip")
				rows.append("4  Exposed plume recovery · opt-in · 130 scrip · daylight lull only")
				k_actions.append(KEY_3)
				k_actions.append(KEY_4)
			else:
				rows.append("Bring Albatross for Mara’s condenser tow.")
				k_actions.append(0)
		elif stage == Shift.Stage.OFFER:
			var alb_note := "" if career.service.active == Service.ALBATROSS else " · Swap to Albatross (K)"
			var moth_note := "" if career.service.active == Service.MOTH else " · Swap to Moth (K)"
			rows.append("1  Albatross · Boiler parts via west pilot lights · 480 kg · +105 scrip" + alb_note)
			rows.append("2  Moth · Express hoist relay over South Shoulder · 85 kg · +125 scrip" + moth_note)
			k_actions.append(KEY_1)
			k_actions.append(KEY_2)
		elif stage == Shift.Stage.COMPLETE:
			rows.append("1  From Wren’s: Albatross boiler parts · 480 kg · west lights")
			rows.append("2  From Wren’s: Moth gauge dispatch · 85 kg · Q charts the south shoulder")
			rows.append("3  At Kiln: Albatross workshop tow · 85 scrip · sheltered water")
			rows.append("Covered slip & lit walkway open · F/H service and tow · Cormorant loads bulk at Wren’s mast")
			k_actions.append(KEY_1)
			k_actions.append(KEY_2)
			k_actions.append(KEY_3)
			k_actions.append(0)
		elif career.night_shift.active():
			rows.append("Manifest active · F handles the next handoff")
			k_actions.append(0)
		if stage == Shift.Stage.RECOVERY and career.night_shift.exposed and board_port() == "Kiln Bay":
			quick.append({"label": "X · Divert cradle to lee", "key": KEY_X})
		quick.append({"label": "J · Back to Jobs", "key": KEY_J})
		var hint := "Click a contract or press its key  ·  Esc  Close"
		if stage == Shift.Stage.RECOVERY:
			hint += " · X  Ask Mara to bring the loose cradle into the lee"
		var subtitle := "Mara’s ferry Cinder Bell waiting outside" if stage == Shift.Stage.OFFER else "Working port · Peaceful freight"
		board_view.present("Kiln Bay · The Night Shift", subtitle, rows, hint, k_actions, quick)
		return
	if board_mode == "kiln":
		rows.append("Ada’s steam tender Brindle needs its engine back. Fly east to the sheltered caldera mouth.")
		rows.append(Kiln.approach_report(career.clock))
		rows.append("F at the amber cradle grapples it. F again reels. G releases without losing the cradle.")
		rows.append("Tow both hull and cradle into the engine berth below 22 km/h. F hands it over for 155 scrip.")
		var status := "8  Accept peaceful salvage    ·    X  Decline" if career.can_start_kiln() else "Clear your active job to accept"
		if career.can_start_kiln():
			quick.append({"label": "8 · Accept Brindle salvage (+155 scrip)", "key": KEY_8})
			quick.append({"label": "X · Decline", "key": KEY_X})
		elif career.kiln.delivered():
			status = "Service and tow is open" if career.kiln.working(career.clock) else "Ada is fitting the recovered engine"
		elif career.kiln.active():
			status = "Salvage in progress    ·    X  Stand down once the line is off"
			quick.append({"label": "X · Stand down", "key": KEY_X})
		quick.append({"label": "J · Back to Jobs", "key": KEY_J})
		board_view.present("Kiln Bay · Brindle’s engine", "Peaceful wreck recovery", rows, status + "    ·    J  Back", [], quick)
		return
	if board_mode == "survey":
		rows.append("Peaceful round trip · Exchange a folio at Far Lantern and log the return at Wren’s.")
		rows.append("3  Assign Iona to the lee lamps · Longer sheltered approach, ready in 32 seconds.")
		rows.append("4  Assign Plover’s launch to the open reach · Shorter approach, crosswind, ready in 19 seconds.")
		rows.append("F or Z  Handoff below 29 km/h from marked water. F or H at the guest berth for service.")
		if career.survey.finished():
			rows.append("8  Drift gauge salvage · Iona marks the floating load in the lee. +75 scrip.")
		var available := "Survey +90 scrip" if career.survey.finished() else "First chart +180 scrip"
		if not career.can_assign_survey():
			available = "Finish active work before assigning a crew"
		quick.append({"label": "X · Decline", "key": KEY_X})
		quick.append({"label": "J · Back to Jobs", "key": KEY_J})
		board_view.present("Far Lantern", "Outer route · " + available, rows, "Click a crew assignment or press its key  ·  J  Back", [], quick)
		return
	if board_mode == "escort":
		rows.append("Contested work   ·   Corsair signal craft outside Wren’s truce buoys.")
		rows.append("Take Cormorant to Plover’s amber lamp. F rallies the working crew. Keep close enough to screen their crossing.")
		rows.append("3  Accept the north lee   ·   Longer dogleg with mist cover")
		rows.append("4  Accept the open reach   ·   Direct crossing with no cover")
		rows.append("P  One steam whistle to settle the crew. X withdraws to Wren’s. Debrief and repairs at the mast or Iona’s slip.")
		var hint := "X  Decline   ·   J  Back" if career.can_take_escort() else "Escort unavailable: finish other work and berth Cormorant at Wren’s. J  Back."
		quick.append({"label": "X · Decline", "key": KEY_X})
		quick.append({"label": "J · Back to Jobs", "key": KEY_J})
		board_view.present("Last Light Escort", "One run for Plover   ·   145 scrip on safe return", rows, hint, [], quick)
		return
	var port := board_port()
	if port == "Wren’s Grotto":
		var rescue_row := "Night Watch   ·   Restore the mast to unlock the rescue call."
		if career.leg == Career.Leg.COMPLETE:
			match service.rescue:
				Service.Rescue.AVAILABLE:
					rescue_row = "Night Watch   ·   Peaceful rescue   ·   +85 scrip
Bellwater mechanic Iona Vale is drifting in a survey punt. Amber signal after dusk; slow water pickup."
					if career.can_accept_rescue():
						rescue_row += "
3  Lee buoys, longer and sheltered   /   4  Open reach, shorter with crosswind"
						quick.append({"label": "3 · Night Watch (Sheltered lee)", "key": KEY_3})
						quick.append({"label": "4 · Night Watch (Open reach)", "key": KEY_4})
					else:
						rescue_row += "
Finish your active work before taking the call."
				Service.Rescue.SEARCH:
					rescue_row = "Night Watch   ·   %s route accepted   ·   %s
X  Stand down and retry later" % [
						"Lee" if service.route == Service.Route.LEE else "Open reach",
						"Signal is lit" if service.night(career.clock) else "T  Wait here until dusk"]
					if rescue_wait_allowed():
						quick.append({"label": "T · Wait until dusk", "key": KEY_T})
					quick.append({"label": "X · Stand down Night Watch", "key": KEY_X})
				Service.Rescue.ABOARD:
					rescue_row = "Night Watch   ·   Iona aboard. F at the sheltered slip to complete."
				Service.Rescue.HOME:
					rescue_row = "Night Watch   ·   Complete. Iona staffs the east slip; K opens fleet at the berth."
		rows.append(rescue_row)
		var lanterns_status: String = "Mast restored" if career.mast_powered() else career.instruction()
		if career.leg == Career.Leg.LANTERNS_OFFER:
			lanterns_status = "Peaceful · Dusk tide and sea mist · Slow to 43 km/h, grapple with F · Tow or stow and return to Wren’s\nEnter or F  Accept"
			quick.append({"label": "Enter · Accept Lanterns in the Kettle", "key": KEY_ENTER})
		rows.append("Lanterns in the Kettle   ·   " + lanterns_status)
		var available: bool = career.leg == Career.Leg.COMPLETE and not service.underway() and not career.carrying_packet() and not career.survey.active() and not career.escort.underway() and not career.kiln.active() 			and career.charter.may_load(sim.pos, sim.speed, sim.wet, career.clock)
		var mail_status := "Available" if available else ("In transit" if career.charter.accepted == Charter.MAIL else "Unavailable")
		var pump_status := "Needs Albatross" if service.active == Service.MOTH else ("Available" if available else (
			"In transit" if career.charter.accepted == Charter.PUMPS else "Unavailable"))
		rows.append("1  Lampwick mail   ·   Peaceful, sheltered water   ·   260 kg / 94 s / up to 65 scrip   ·   " + mail_status)
		rows.append("2  Crane pumps   ·   Peaceful, exposed ridge   ·   610 kg / 51 s / up to 130 scrip   ·   " + pump_status)
		rows.append("5  Grotto courier   ·   %s" % ("Returned" if career.dispatch_paid else (
			"En route" if career.dispatch_sent else ("Uses the lift, +45 scrip on return" if career.leg == Career.Leg.COMPLETE else "Unlocks after mast"))))
		if career.passage.delivered_to_wren:
			rows.append("6  Last Light Escort   ·   Contested outside truce   ·   Read briefing%s" % (
				"   /   Recurring" if career.survey.finished() else ("   /   Completed" if career.escort.stage == Escort.Stage.COMPLETE else "")))
			if career.escort.underway():
				quick.append({"label": "X · Call off escort", "key": KEY_X})
		elif service.staffed():
			rows.append("Crown passage   ·   %s   ·   O charts Cormorant" % ("Wren’s berth commissioned" if career.passage.delivered_to_wren else "Report to the Crown trapeze"))
		if career.escort.stores_open:
			rows.append("7  Far Lantern   ·   " + ("Peaceful survey and salvage" if career.survey.finished() else "Peaceful outer survey · Read briefing"))
		if career.survey.finished():
			rows.append("8  Kiln Bay   ·   " + ("Workshop restored" if career.kiln.delivered() else "Peaceful engine recovery"))
	elif port == "Kiln Bay":
		rows.append("Ada’s workshop   ·   " + ("F or H for service and tow" if career.kiln.working(career.clock) else "Boiler service offline"))
		if career.survey.finished():
			rows.append("8  Kiln Bay operations   ·   Read briefing")
	elif port == "Far Lantern":
		rows.append("Guest berth   ·   F or H for service and tow")
		rows.append("Chart quay   ·   F or Z for signed survey handoffs")
		rows.append("Drift gauge salvage is offered from Wren’s.")
	elif port == "Port Orlov":
		rows.append("Brass Charter Citadel · Twin-track funicular & Crown mast above · Slipway Truce buoys active.")
		rows.append("1  Naphtha Valve Manifest · Peaceful sea-level run to Wren’s · 380 kg · +%d scrip" % Orlov.PEACEFUL_PAY)
		rows.append("2  Red-Pennant Blockade Run · [CONTESTED · OPT-IN · TRUCE SAFE] · 320 kg · +%d scrip (+%d Nell Intercept)" % [Orlov.BLOCKADE_PAY, Orlov.WINGMAN_ESCORT_BONUS])
		var gt_status := "LOADED (%d%%)" % roundi(career.workshop.green_throttle_charge * 100.0) if career.workshop.has_green_throttle() else "%d scrip" % Workshop.GREEN_THROTTLE_COST
		rows.append("3  Spark-Spiked Green-Throttle · +18%% emerald Space boost · %s" % gt_status)
		rows.append("High Mast · Moor Cormorant above the citadel [118 m] for +%d scrip bulk naphtha consignments." % Orlov.MAST_BULK_PAY)
		if career.orlov.active():
			quick.append({"label": "X · Stand down Orlov consignment", "key": KEY_X})
	elif port == "Barnacle Jack’s":
		rows.append("The Crown Run   ·   " + career.instruction())
		rows.append("Wren’s posts salvage, rescue and Lampwick charters once the Grotto is restored.")
	else:
		rows.append("Bellwater packet   ·   Peaceful two-leg coastal work   ·   +110 scrip on return")
		var action: String = career.packet_offer(sim.pos, sim.speed, sim.wet)
		rows.append(action if not action.is_empty() else ("Complete" if career.packet == Career.Packet.COMPLETE else "Packet desk opens when you are berthed with the correct load."))
		if not action.is_empty():
			quick.append({"label": "F · " + action.substr(3).strip_edges(), "key": KEY_V})
		rows.append("Lampwick charter handoffs use F at the marked water desk or crane.")
	if not tavern_port().is_empty() and not rescue_wait_allowed() and career.leg != Career.Leg.BLINK_RUN:
		quick.append({"label": "T · " + tavern_port(), "key": KEY_T})
	if not workshop_port().is_empty():
		var w_label := "Tab · Workshop & Outfitting"
		if career.workshop.care_pot > 0:
			w_label = "Tab · Workshop (+%d bonus)" % career.workshop.care_pot
		elif career.workshop.needs_repair():
			w_label = "Tab · Workshop (Hull %d%%)" % roundi(career.workshop.hull * 100.0)
		quick.append({"label": w_label, "key": KEY_TAB})
	board_view.present(port + " · Job board", "Weather  " + sky_clock.report_at(career.clock), rows, "Click a job, use ↑/↓ + Enter, or press its key  ·  J or Esc  Close", [], quick)

func try_trapeze() -> void:
	var passage = career.passage
	if career.current_tether().custody == Salvage.Custody.TOWED:
		flash("Stow or release the tow before taking the trapeze.")
		return
	var at_mast_slip: bool = (passage.berth == Passage.WREN and career.service.at_staff_slip(sim.pos, sim.speed, sim.wet)) \
		or (passage.berth == Passage.KILN and sim.wet and sim.speed <= 8.0 and career.horizontal_distance(sim.pos, Region.KILN_GUEST_BERTH) < 22.0) \
		or (passage.berth == Passage.ORLOV and at_orlov_slip())
	if passage.owned and at_mast_slip:
		passage.boat_id = career.service.active
		board_mode = ""
		lock_flying_boat()
		audio_cues.sound("mooring")
		var hoist_who := "Port Orlov’s mast crew" if passage.berth == Passage.ORLOV else ("Kiln Bay’s mast crew" if passage.berth == Passage.KILN else "Iona")
		flash("%s hoisted the flying boat aboard. You have the helm." % hoist_who)
		save_career()
		return
	if sim.pos.distance_to(passage.hook_position()) > 42.0:
		flash("Cormorant’s hook is out of range. Use O to chart it.")
		return
	var status: String = passage.capture_status(sim, career.clock)
	if not status.is_empty():
		flash(status)
		return
	if passage.capture(sim, career.service.active, career.clock):
		board_mode = ""
		audio_cues.sound("trapeze")
		lock_flying_boat()
		if passage.moored():
			flash("Trapeze secure. You have the Cormorant’s helm. U casts off.")
		else:
			flash("Flying boat secured underway. You have the Cormorant’s helm.")
		save_career()

func lock_flying_boat() -> void:
	var passage = career.passage
	sim.pos = passage.hook_position()
	sim.yaw = passage.yaw
	sim.pitch = 0.0
	sim.throttle = 0.0
	sim.speed = passage.speed
	sim.vs = passage.heave
	sim.wet = false
	sim.on_step = false

func step_cormorant(dt: float, power: float, vertical: float, turn: float, pressed: Dictionary) -> void:
	var passage = career.passage
	flash_time = maxf(0.0, flash_time - dt)
	if career.tick(dt):
		report_ferry_arrival()
	check_dispatch_arrival()
	var wind: Vector3 = sky_clock.wind_at(passage.pos, career.clock)
	var bulk: bool = career.night_shift.stage == Shift.Stage.BULK or career.orlov.mast_bulk_active()
	var engine_limit: float = career.escort.engine_limit() * (0.86 if bulk else 1.0)
	passage.tick(dt, power, vertical, turn, wind, Career.BLINK, career.clock, shore.tender_motion, engine_limit)
	advance_escort(dt, pressed, passage.pos, true)
	if passage.impact and contact_notice <= 0.0:
		contact_notice = 1.5
		audio_cues.sound("strain")
		flash("Hull contact. Ease astern with S and climb clear.")
	var returned := false
	if pressed.get(KEY_M, false):
		if mast_target == Passage.WREN:
			mast_target = Passage.CROWN
		elif mast_target == Passage.CROWN:
			mast_target = Passage.KILN if career.night_shift.commissioned() else Passage.ORLOV
		elif mast_target == Passage.KILN:
			mast_target = Passage.ORLOV
		else:
			mast_target = Passage.WREN
	if pressed.get(KEY_U, false):
		if passage.moored():
			if career.orlov.mast_bulk_active():
				mast_target = Passage.WREN
			else:
				mast_target = Passage.KILN if career.night_shift.stage == Shift.Stage.BULK else (Passage.WREN if passage.berth != Passage.WREN else Passage.CROWN)
			passage.cast_off()
			audio_cues.sound("mooring")
			flash("Cast off. The crew has drawn the nose clear of the mast.")
			save_career()
		else:
			var port: String = passage.nearest_port(career.night_shift.commissioned(), true)
			var status: String = passage.mooring_status(port)
			if status.is_empty() and passage.moor(port):
				audio_cues.sound("mooring")
				if port == Passage.ORLOV:
					career.orlov.mark_visited()
				var report: String = career.escort_debrief() if port == Passage.WREN else ""
				flash(report if not report.is_empty() else "Made fast at %s. Airship and flying boat secured." % passage.port_name(port))
				save_career()
			else:
				flash(status)
	if pressed.get(KEY_F, false):
		if passage.moored():
			if passage.berth == Passage.ORLOV and not career.orlov.active():
				var mres: Dictionary = career.orlov.start_mast_bulk()
				if bool(mres.get("ok", false)):
					mast_target = Passage.WREN
					audio_cues.sound("lamp")
					save_career()
				flash(str(mres.get("message", "")))
			elif passage.berth == Passage.WREN and career.orlov.mast_bulk_active():
				var mpay: Dictionary = career.orlov.deliver_mast_bulk()
				if not mpay.is_empty():
					audio_cues.sound("coin")
					audio_cues.sound("lamp")
					flash(str(mpay.get("message", "")))
					save_career()
			elif passage.berth == Passage.WREN and career.night_shift.stage == Shift.Stage.COMPLETE and career.can_take_night_shift():
				career.night_shift.stage = Shift.Stage.BULK
				mast_target = Passage.KILN
				flash("Bulk supply manifest aboard Cormorant. F hands it over at Kiln’s high mast.")
				save_career()
			elif passage.berth == Passage.KILN and career.night_shift.stage == Shift.Stage.BULK:
				career.night_shift.stage = Shift.Stage.COMPLETE
				career.scrip += 210
				career.routes_flown += 1
				flash("Kiln mast delivery logged. +210 scrip.")
				save_career()
		elif not career.escort.underway() or career.escort.return_pending():
			var port: String = passage.nearest_port(career.night_shift.commissioned(), true)
			if passage.mooring_status(port).is_empty() and passage.moor(port):
				audio_cues.sound("mooring")
				if port == Passage.ORLOV:
					career.orlov.mark_visited()
				var report: String = career.escort_debrief() if port == Passage.WREN else ""
				flash(report if not report.is_empty() else "Made fast at %s. Airship and flying boat secured." % passage.port_name(port))
				save_career()
	if pressed.get(KEY_R, false):
		flash("Airship recovery: back off with S or climb. The flying boat remains secured.")
	if pressed.get(KEY_B, false) and passage.berth in [Passage.WREN, Passage.KILN, Passage.ORLOV] and not bulk:
		passage.release(career.clock)
		if passage.berth == Passage.ORLOV:
			sim.pos = Region.ORLOV_SLIP + Vector3(14.0, 0.0, 18.0)
			sim.yaw = -0.58
		elif passage.berth == Passage.KILN:
			sim.pos = Region.KILN_GUEST_BERTH + Vector3(-14, 0, 9)
			sim.yaw = -2.05
		else:
			sim.pos = Service.STAFF_SLIP
			sim.yaw = -2.05
		sim.pitch = 0.0
		sim.throttle = 0.0
		sim.speed = 0.0
		sim.vs = 0.0
		sim.wet = true
		audio_cues.sound("mooring")
		flash("Crew lowered your boat into the harbour. Cormorant stays made fast above the slip.")
		save_career()
		returned = true
	if pressed.get(KEY_L, false) and not returned:
		var status: String = "Keep the flying boat aboard until the bulk manifest is handed over." if bulk else passage.launch_status()
		if status.is_empty():
			var heading: Vector3 = passage.heading()
			sim.pos = passage.hook_position() - heading * 13.0 - Vector3.UP * 1.6
			sim.speed = maxf(33.5, passage.speed + 6.0)
			sim.throttle = 0.63
			sim.yaw = passage.yaw
			sim.pitch = 0.08
			sim.vs = -0.7
			sim.wet = false
			sim.has_flown = true
			passage.release(career.clock)
			audio_cues.sound("trapeze")
			flash("Boat away. The carrier holds course, then heaves to. Y recovers from astern.")
			save_career()
			returned = true
		else:
			flash(status)
	if not returned:
		lock_flying_boat()
	update_world_structures(dt)
	update_conditions()
	update_salvage_view(dt)
	rescue_view.sync(career)
	escort_view.sync(career.escort, passage.pos if not returned else sim.pos, career.clock)
	render_cormorant(dt, not returned)
	if not returned and passage.moored() and career.night_shift.commissioned():
		if passage.berth == Passage.WREN and career.night_shift.stage == Shift.Stage.COMPLETE:
			notice.text += "   ·   F  Load Kiln bulk supplies"
		elif passage.berth == Passage.KILN and career.night_shift.stage == Shift.Stage.BULK:
			notice.text += "   ·   F  Hand over bulk supplies"
	dirty_clock += dt
	if dirty_clock > 8.0:
		save_career()

func render_cormorant(dt: float, piloting: bool) -> void:
	var passage = career.passage
	cormorant.sync(passage, dt)
	plane.position = sim.pos
	plane.rotation = Vector3(sim.pitch, -sim.yaw, 0)
	albatross_model.visible = career.service.active == Service.ALBATROSS
	moth_model.visible = career.service.active == Service.MOTH
	sovereign_model.visible = false
	gannet_model.visible = false
	wake.hide()
	guide.hide()
	board_view.hide()
	chart_view.hide()
	audio_cues.carrier_sound(not passage.moored(), absf(passage.throttle), 12.0)
	var forward: Vector3 = passage.heading()
	var side := Vector3(-forward.z, 0, forward.x)
	var camera_goal: Vector3 = passage.pos - forward * (24.0 if postcard else 87.0) + side * (132.0 if postcard else 34.0) + Vector3.UP * (31.0 if postcard else 36.0)
	var look_target: Vector3 = passage.pos + forward * 8.0 - Vector3.UP * 6.0
	if not piloting:
		camera_goal = sim.pos - forward * 20.0 + side * 7.0 + Vector3.UP * 6.0
		look_target = sim.pos + forward * 12.0
	cam.position = cam.position.lerp(camera_goal, 1.0 - exp(-dt * 3.7))
	cam.look_at(look_target)
	cam.fov = lerpf(cam.fov, 59.0, 1.0 - exp(-dt * 4.0))
	cockpit_hud.update_landing_feedback("", false, false)
	if not piloting:
		return
	var bulk: bool = career.night_shift.stage == Shift.Stage.BULK or career.orlov.mast_bulk_active()
	var destination := Passage.WREN if career.orlov.mast_bulk_active() else (Passage.KILN if career.night_shift.stage == Shift.Stage.BULK else mast_target)
	var target: Vector3 = passage.port_position(destination)
	var bearing := wrapf(atan2(target.x - passage.pos.x, -(target.z - passage.pos.z)) - passage.yaw, -PI, PI)
	var arrow := "↑" if absf(bearing) < 0.24 else ("→" if bearing > 0.0 else "←")
	var range_m := roundi(Vector2(target.x - passage.pos.x, target.z - passage.pos.z).length())
	var angle_error := absf(rad_to_deg(wrapf(passage.port_heading(destination) - passage.yaw, -PI, PI)))
	control_hint.text = AIRSHIP_KEYS
	cue.text = flash_text if flash_time > 0.0 else ("CORMORANT   ·   Kiln bulk supplies aboard" if bulk else "CORMORANT   ·   %s secured on the trapeze" % career.service.craft_name(passage.boat_id))
	hud.text = "%s   ·   %3.0f km/h   ·   %3.0f m   ·   Throttle %+3.0f%%   ·   Climb %+.1f m/s" % [
		"Made fast at " + passage.port_name(passage.berth) if passage.moored() else "Under way",
		passage.speed * 3.6, passage.pos.y, passage.throttle * 100.0, passage.heave]
	if passage.moored():
		notice.text = "U  Cast off"
		if not bulk and passage.berth in [Passage.WREN, Passage.KILN]:
			notice.text += "   ·   B  Lower flying boat"
	else:
		notice.text = "%s %s %dm · Δ height %+.0fm · Δ heading %.0f° · U moor" % [
			arrow, passage.port_name(destination), range_m, target.y - passage.pos.y, angle_error]
		if not bulk:
			notice.text += "   M mast   L launch"

	var compass_bearing := bearing
	var compass_name: String = passage.port_name(destination)
	var compass_range := float(range_m)
	var ring_target := target
	var ring_air := true
	var airship_primary := {}
	var airship_secondary: Array = []
	var airship_coach := ""

	if career.escort.underway():
		var orders := escort_orders(passage.pos)
		if flash_time <= 0.0:
			cue.text = orders
		if not passage.moored():
			var waypoint: Vector3 = Service.STAFF_SLIP if career.escort.return_pending() else career.escort.sample(career.escort.traveled)
			var course := wrapf(atan2(waypoint.x - passage.pos.x, passage.pos.z - waypoint.z) - passage.yaw, -PI, PI)
			var pointer := "↑" if absf(course) < 0.24 else ("→" if course > 0.0 else "←")
			if career.escort.return_pending():
				notice.text = "%s Wren’s truce · %dm · U moor for debrief   M mast" % [arrow, range_m] if mast_target == Passage.WREN else "M  Set Wren’s mast for debrief"
			else:
				compass_bearing = course
				compass_name = "Plover"
				compass_range = career.escort.over_water(passage.pos, waypoint)
				ring_target = waypoint
				ring_air = false
				notice.text = "%s Plover %dm   ·   %s" % [pointer, roundi(compass_range),
					"F rally   X withdraw" if career.escort.stage == Escort.Stage.MUSTER else "P whistle   X withdraw"]
				if career.escort.stage == Escort.Stage.MUSTER and compass_range <= 47.0:
					airship_primary = {"key": KEY_F, "key_label": "F", "verb": "Rally Plover"}
				elif career.escort.stage == Escort.Stage.CROSSING and not career.escort.steam_used:
					airship_secondary.append({"key": KEY_P, "key_label": "P", "verb": "Reserve steam whistle"})
				airship_secondary.append({"key": KEY_X, "key_label": "X", "verb": "Withdraw to Wren’s"})

	if passage.moored():
		if passage.berth == Passage.ORLOV and not career.orlov.active():
			airship_primary = {"key": KEY_F, "key_label": "F", "verb": "Load Orlov Crown Bulk (+240 scrip)"}
			airship_secondary.append({"key": KEY_U, "key_label": "U", "verb": "Cast off"})
		elif passage.berth == Passage.WREN and career.orlov.mast_bulk_active():
			airship_primary = {"key": KEY_F, "key_label": "F", "verb": "Deliver Orlov Crown Bulk (+240 scrip)"}
			airship_secondary.append({"key": KEY_U, "key_label": "U", "verb": "Cast off"})
		elif career.night_shift.commissioned() and passage.berth == Passage.WREN and career.night_shift.stage == Shift.Stage.COMPLETE and career.can_take_night_shift():
			airship_primary = {"key": KEY_F, "key_label": "F", "verb": "Load Kiln bulk supplies"}
			airship_secondary.append({"key": KEY_U, "key_label": "U", "verb": "Cast off"})
		elif passage.berth == Passage.KILN and career.night_shift.stage == Shift.Stage.BULK:
			airship_primary = {"key": KEY_F, "key_label": "F", "verb": "Deliver Kiln bulk supplies (+210 scrip)"}
			airship_secondary.append({"key": KEY_U, "key_label": "U", "verb": "Cast off"})
		else:
			airship_primary = {"key": KEY_U, "key_label": "U", "verb": "Cast off from %s" % passage.port_name(passage.berth)}
		if not bulk and passage.berth in [Passage.WREN, Passage.KILN, Passage.ORLOV]:
			airship_secondary.append({"key": KEY_B, "key_label": "B", "verb": "Lower flying boat"})
	else:
		var near_port: String = passage.nearest_port(career.night_shift.commissioned(), true)
		var moor_err: String = passage.mooring_status(near_port)
		if airship_primary.is_empty():
			if moor_err.is_empty():
				airship_primary = {"key": KEY_F, "key_label": "F / U", "verb": "Moor at %s" % passage.port_name(near_port)}
			elif range_m < 140:
				airship_coach = moor_err
		if not bulk and passage.launch_status().is_empty():
			airship_secondary.append({"key": KEY_L, "key_label": "L", "verb": "Launch %s" % career.service.craft_name(passage.boat_id)})
		if not bulk:
			airship_secondary.append({"key": KEY_M, "key_label": "M", "verb": "Switch mast"})

	cockpit_hud.set_board_open(false)
	var ab_biome: Dictionary = Biomes.sample(career.passage.pos)
	cockpit_hud.update_header("Cormorant", career.balance(), 1600.0 if bulk else 0.0, sky_clock.report_at(career.clock), flash_time > 0.0, str(ab_biome.get("name", "Sunbreak Shoals")), str(ab_biome.get("danger", "SAFE HAVEN")), bool(ab_biome.get("safe", true)))
	cockpit_hud.update_compass(passage.yaw, compass_bearing, compass_name, compass_range, not passage.moored())
	cockpit_hud.update_flight_instruments("Made fast" if passage.moored() else "Under way", passage.speed, passage.pos.y, passage.heave, passage.throttle, 1.0, false, false, true)
	cockpit_hud.update_workshop_badges(career.workshop.hull, "", true)
	cockpit_hud.update_prompts(airship_primary, airship_secondary, airship_coach, dt)
	update_narrative_beats(dt)
	update_target_ring(ring_target, ring_air, 16.0 if ring_air else 14.0, not airship_primary.is_empty(), not passage.moored())
	update_world_signs()

func escort_orders(pilot_pos: Vector3) -> String:
	var run = career.escort
	match run.stage:
		Escort.Stage.MUSTER: return "Last Light · Rally Plover at the amber Kettle mark."
		Escort.Stage.CROSSING:
			var radio_status := "TRUCE · crew safe" if run.truce_seen else "Watch the channel"
			if run.threat_active(pilot_pos):
				var bearing: Vector3 = run.signal_position(career.clock) - pilot_pos
				var heading: Vector3 = career.passage.heading() if career.passage.occupied() else Vector3(sin(sim.yaw), 0, -cos(sim.yaw))
				var side := Vector3(-heading.z, 0.0, heading.x)
				var direction := "astern" if bearing.dot(heading) < -2.0 else ("starboard" if bearing.dot(side) > 0 else "port")
				radio_status = "CORSAIR · " + direction
			var screen := "in cover" if run.covering(pilot_pos, career.clock) else ("close the gap" if run.over_water(pilot_pos, run.sample(run.traveled)) > Escort.WATCH_RANGE else "exposed")
			return "%s  ·  Plover %s  ·  Crew resolve %d%%  ·  Steam whistle %s" % [
				radio_status, screen, roundi((1.0 - run.pressure) * 100.0), "spent" if run.steam_used else "ready"]
		Escort.Stage.SAFE_RETURN: return "Plover cleared the truce marks. Moor at Wren’s to settle the escort."
		Escort.Stage.WITHDRAWAL: return "Escort broken off. Return to Wren’s for Iona’s debrief."
		Escort.Stage.LOST_RETURN: return "Plover has turned away. Make for Wren’s for the crew report and rig check."
	return ""

func advance_escort(dt: float, pressed: Dictionary, pilot_pos: Vector3, aboard: bool) -> void:
	var run = career.escort
	if not run.underway():
		warned_escort = false
		return
	var before: int = run.stage
	if pressed.get(KEY_X, false) and run.withdraw():
		flash("Plover turning away. Return to neutral water at Wren’s.")
	elif aboard and pressed.get(KEY_F, false) and run.rally(pilot_pos, true):
		audio_cues.sound("lamp")
		flash("Plover following. Keep the crew in sight beyond the truce marks.")
	elif aboard and pressed.get(KEY_P, false):
		if run.whistle(pilot_pos, career.clock, true):
			audio_cues.sound("steam_whistle")
			flash("Steam whistle sent. Plover holds course in your cover.")
			save_career()
		else:
			flash("Whistle unavailable. Close on Plover inside the contested reach and check your steam charge.")
	run.tick(dt, career.clock, pilot_pos)
	if run.stage != before:
		if run.stage in [Escort.Stage.SAFE_RETURN, Escort.Stage.LOST_RETURN]:
			audio_cues.sound("lamp" if run.stage == Escort.Stage.SAFE_RETURN else "strain")
			flash(escort_orders(pilot_pos))
		save_career()
	var challenge: bool = run.threat_active(pilot_pos)
	if challenge and not warned_escort:
		audio_cues.sound("escort_call")
	warned_escort = challenge

# ==============================================================================
# MILESTONE R2 · HANDS-ON AERIAL RIGGING, PULLEYS & BALLOON BUILDER
# ==============================================================================
func _toggle_rigging_mode() -> void:
	rigging_mode = not rigging_mode
	rigging_hud.visible = rigging_mode
	cockpit_hud.set_board_open(rigging_mode)
	if rigging_mode:
		var fwd := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw))
		rigging_cursor = sim.pos + fwd * 36.0
		audio_cues.sound("radio_click")
		flash("Aerial Rigging — 1–9 Module · WASD/↑↓ Pan · Enter Place (drops to ground) · L Link · B Load Spool · I/Esc Exit.")
	else:
		audio_cues.sound("radio_click")

func _on_rigging_hud_action(act: String) -> void:
	match act:
		"close":
			if rigging_mode:
				_toggle_rigging_mode()
		"place":
			_rigging_place_current()
		"link":
			_rigging_link_nearest()
		"collect":
			var res: Dictionary = career.rigging.collect_earnings()
			if bool(res.get("ok", false)):
				audio_cues.sound("coin")
				save_career()
			flash(str(res.get("message", "")))
		"spool":
			_load_spool()

func _on_carrier_deck() -> bool:
	return sim.on_deck and career.leviathan.is_on_deck(sim.pos)

func _spool_yard_short() -> String:
	var y: Dictionary = career.lifelines.yard_at(sim.pos, _on_carrier_deck())
	if y.is_empty():
		return ""
	var nm := str(y["name"])
	var short := nm.split(" ")[0] if not nm.begins_with("CSS") else "Carrier"
	return "%s · %s" % [short, "free" if int(y["cost"]) == 0 else "%d scrip" % int(y["cost"])]

func _load_spool() -> void:
	var res: Dictionary = career.lifelines.load_spool(sim.pos, _on_carrier_deck(), career.balance())
	if bool(res.get("ok", false)):
		audio_cues.sound("wrench")
		sim.cargo_kg = career.cargo_mass()
		save_career()
	else:
		audio_cues.sound("strain", 0.85)
	flash(str(res.get("message", "")))

func _update_rig_ground() -> void:
	rig_ground = RigGround.resolve(shore, rigging_kind, rigging_cursor)
	if bool(rig_ground.get("ok", false)):
		rig_ground["pos"] = career.rigging.snap_position(rigging_kind, rig_ground["pos"])

static func _cable_attach(n: Dictionary, wp: Vector3) -> Vector3:
	var k := str(n["kind"])
	return wp + Vector3.UP * (14.5 if k in ["pylon", "pulley", "windmill"] else (26.0 if k == "lift" else 3.5))

func _thermal_id_at(pos: Vector3) -> String:
	var springs := [
		{"id": "solstice_spring", "pos": Biomes.SOLSTICE_SPRING},
		{"id": "sulfur_spring", "pos": Biomes.SULFUR_SPRING},
		{"id": "amber_spring", "pos": Biomes.AMBER_SPRING},
		{"id": "kiln_vent", "pos": Vector3(956.0, 0.9, -368.0)},
	]
	for sp in springs:
		var p: Vector3 = sp["pos"]
		if Vector2(pos.x - p.x, pos.z - p.z).length() <= 165.0 and pos.y <= 340.0:
			return str(sp["id"])
	for n in career.rigging.nodes:
		if str(n["kind"]) == "beacon_mast":
			var wp: Vector3 = career.rigging.node_world_pos(n)
			if Vector2(pos.x - wp.x, pos.z - wp.z).length() <= 85.0 and pos.y <= wp.y + 200.0:
				return str(n["id"])
	return ""

func _can_hitch_glider_here() -> bool:
	if career.leg != Career.Leg.COMPLETE or sim.speed > 4.5 or career.tow_glider.is_active() or not career.rigging.tug_balloon_id.is_empty():
		return false
	if career.current_tether().custody == Salvage.Custody.TOWED:
		return false
	if sim.wet and (career.horizontal_distance(sim.pos, Career.HOME) <= 45.0 or career.horizontal_distance(sim.pos, Career.GROTTO) <= 45.0):
		return true
	if sim.on_deck and not grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed).is_empty():
		return true
	return false

func _try_harpoon_balloon_tug(aim_fwd: Vector3) -> bool:
	if not career.rigging.tug_balloon_id.is_empty():
		return false
	var balloon: Dictionary = career.rigging.nearest_node(sim.pos, 155.0, "balloon")
	if balloon.is_empty():
		return false
	var bp: Vector3 = career.rigging.node_world_pos(balloon)
	var to_b: Vector3 = bp - sim.pos
	if to_b.length() > 1.0 and aim_fwd.dot(to_b.normalized()) < 0.50:
		return false
	var tres: Dictionary = career.rigging.start_balloon_tug(str(balloon["id"]))
	if bool(tres.get("ok", false)):
		audio_cues.sound("hook")
		audio_cues.sound("steam", 0.95)
		speak("wren", str(tres["message"]), "SKY TUG", 7.5)
		flash(str(tres["message"]))
		return true
	return false

func _try_harpoon_salvage(aim_fwd: Vector3) -> bool:
	var relic: Dictionary = career.salvage_hoist.nearest_submerged(sim.pos, 175.0)
	if relic.is_empty():
		return false
	var rpos: Vector3 = relic["pos"]
	var to_r: Vector3 = rpos - sim.pos
	var hd := Vector2(to_r.x, to_r.z).length()
	var aligned: bool = to_r.length() < 1.0 or aim_fwd.dot(to_r.normalized()) >= 0.45
	if not aligned and hd > 95.0:
		return false
	var balloon: Dictionary = career.rigging.nearest_balloon_over(rpos, SalvageHoist.BALLOON_MAX_RANGE)
	if balloon.is_empty():
		audio_cues.sound("strain", 0.85)
		flash("%s is too heavy for the plane! Float a Hot-Spring Lift Balloon [I → 5] overhead, then Harpoon [Shift]." % str(relic["name"]))
		return true
	var hres: Dictionary = career.salvage_hoist.start_hoist(str(relic["id"]), balloon)
	if bool(hres.get("ok", false)):
		audio_cues.sound("hook")
		audio_cues.sound("strain", 0.92)
		cam_shake = maxf(cam_shake, 0.20)
		speak(str(relic["speaker"]), str(hres["message"]), "HOIST", 8.0)
		save_career()
	flash(str(hres.get("message", "")))
	return true

func _nearest_zipline_from(walk_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 22.0
	for lk in career.rigging.links:
		var na: Dictionary = career.rigging.node_by_id(str(lk["a"]))
		var nb: Dictionary = career.rigging.node_by_id(str(lk["b"]))
		if na.is_empty() or nb.is_empty():
			continue
		var pa: Vector3 = career.rigging.node_world_pos(na)
		var pb: Vector3 = career.rigging.node_world_pos(nb)
		var da := Vector2(walk_pos.x - pa.x, walk_pos.z - pa.z).length()
		var db := Vector2(walk_pos.x - pb.x, walk_pos.z - pb.z).length()
		if da < best_d and absf(walk_pos.y - pa.y) <= 28.0:
			best_d = da
			best = {"link": lk, "from_n": na, "to_n": nb, "from_p": _cable_attach(na, pa), "to_p": _cable_attach(nb, pb)}
		if db < best_d and absf(walk_pos.y - pb.y) <= 28.0:
			best_d = db
			best = {"link": lk, "from_n": nb, "to_n": na, "from_p": _cable_attach(nb, pb), "to_p": _cable_attach(na, pa)}
	return best

## Every cable goes through here: span, terrain clearance and carried spools all have to agree.
func _try_link(id_a: String, id_b: String) -> Dictionary:
	var na: Dictionary = career.rigging.node_by_id(id_a)
	var nb: Dictionary = career.rigging.node_by_id(id_b)
	if na.is_empty() or nb.is_empty() or id_a == id_b:
		return {"ok": false, "message": "Select two distinct anchors to link."}
	if career.rigging.has_link(id_a, id_b):
		return {"ok": false, "message": "Those anchors are already linked."}
	var pa: Vector3 = _cable_attach(na, career.rigging.node_world_pos(na))
	var pb: Vector3 = _cable_attach(nb, career.rigging.node_world_pos(nb))
	var span := pa.distance_to(pb)
	if span > Rigging.MAX_LINK_SPAN:
		return {"ok": false, "message": "Cable span %.0f m is over the %.0f m limit — add an anchor in between." % [span, Rigging.MAX_LINK_SPAN]}
	var clear: Dictionary = RigGround.cable_clear(shore, pa, pb)
	if not bool(clear["ok"]):
		var bp: Vector3 = clear["block"]
		return {"ok": false, "message": "Cable would foul the rock at %.0f m altitude — move an anchor so the line runs clear." % bp.y}
	var need: int = career.lifelines.spools_for_span(span)
	if career.lifelines.spools < need:
		return {"ok": false, "message": "A %.0f m cable needs %d spool%s — you have %d. Load more at Jack's Rigging Yard (I → B)." % [span, need, "" if need == 1 else "s", career.lifelines.spools]}
	var lres: Dictionary = career.rigging.link_nodes(id_a, id_b)
	if not bool(lres.get("ok", false)):
		return lres
	career.lifelines.consume_for_span(span)
	sim.cargo_kg = career.cargo_mass()
	lres["message"] = "%s  (used %d spool%s · %d left)" % [str(lres["message"]), need, "" if need == 1 else "s", career.lifelines.spools]
	_check_lifelines()
	return lres

func _check_lifelines() -> void:
	var fresh: Array[Dictionary] = career.lifelines.check_restorations(career.rigging)
	for s in fresh:
		audio_cues.sound("wayfarer_horn")
		audio_cues.sound("lamp")
		audio_cues.sound("coin")
		cam_shake = maxf(cam_shake, 0.22)
		var line := "%s  (+%d scrip · %s)" % [str(s["live_line"]), int(s["pay"]), str(s["gift_text"])]
		speak(str(s["speaker"]), line, "LIFELINE LIVE", 10.0)
		flash("LIFELINE LIVE · %s reconnected (%d/%d) — %s" % [str(s["island"]), career.lifelines.restored_count(), Lifelines.SITES.size(), str(s["gift_text"])])
		save_career()

func _fly_cable_verb() -> void:
	var towing_id: String = career.rigging.towing_from_id
	if not towing_id.is_empty():
		var dst: Dictionary = career.rigging.nearest_node(sim.pos, 72.0, "", towing_id)
		if not dst.is_empty():
			var lres: Dictionary = _try_link(towing_id, str(dst["id"]))
			if bool(lres.get("ok", false)):
				career.rigging.towing_from_id = ""
				audio_cues.sound("lamp")
				save_career()
			else:
				audio_cues.sound("strain", 0.85)
			flash(str(lres.get("message", "")))
			return
	var nres: Dictionary = career.rigging.toggle_fly_cable(sim.pos)
	if bool(nres.get("ok", false)):
		audio_cues.sound("hook" if str(nres.get("action", "")) == "hooked" else "lamp")
		save_career()
	flash(str(nres.get("message", "")))

func _rigging_place_current() -> void:
	if rigging_kind == "drydock" and not career.lifelines.has_drydock_unlock():
		audio_cues.sound("strain", 0.85)
		flash("Floating Drydock locked — reconnect Deadman's Arch Watch-Post first to unlock it!")
		return
	_update_rig_ground()
	if not bool(rig_ground.get("ok", false)):
		audio_cues.sound("strain", 0.85)
		flash("Can't anchor here — " + str(rig_ground.get("reason", "no solid ground.")))
		return
	var res: Dictionary = career.rigging.place_module(rigging_kind, rig_ground["pos"], career.balance())
	if bool(res.get("ok", false)):
		_last_placed_rig_id = str(res["id"])
		audio_cues.sound("wrench")
		audio_cues.sound("coin")
		save_career()
	flash(str(res.get("message", "")))

func _rigging_link_nearest() -> void:
	var snap_c: Vector3 = rig_ground.get("pos", rigging_cursor)
	var first: Dictionary = career.rigging.nearest_node(snap_c, 260.0)
	if first.is_empty():
		flash("Move cursor near a placed anchor to link a pulley cable.")
		return
	var first_id := str(first["id"])
	var second: Dictionary = {}
	if not _last_placed_rig_id.is_empty() and _last_placed_rig_id != first_id and not career.rigging.has_link(first_id, _last_placed_rig_id):
		second = career.rigging.node_by_id(_last_placed_rig_id)
	if second.is_empty():
		second = career.rigging.nearest_node(career.rigging.node_world_pos(first), Rigging.MAX_LINK_SPAN, "", first_id)
	if second.is_empty():
		flash("Place a second anchor within 460 m to string a pulley cableway or balloon tether.")
		return
	var lres: Dictionary = _try_link(first_id, str(second["id"]))
	if bool(lres.get("ok", false)):
		audio_cues.sound("hook")
		audio_cues.sound("lamp")
		save_career()
	else:
		audio_cues.sound("strain", 0.85)
	flash(str(lres.get("message", "")))

func _step_rigging_mode(dt: float, power: float, nose: float, turn: float, pressed: Dictionary) -> void:
	if pressed.get(KEY_ESCAPE, false) or pressed.get(KEY_I, false):
		_toggle_rigging_mode()
		pressed[KEY_I] = false
		pressed[KEY_ESCAPE] = false
		return
	var pan_speed := 64.0
	rigging_cursor += Vector3(turn * pan_speed * dt, nose * 36.0 * dt, -power * pan_speed * dt)
	rigging_cursor.y = clampf(rigging_cursor.y, 0.9, 440.0)
	for m in Rigging.MODULES:
		if pressed.get(int(m["key"]), false):
			rigging_kind = str(m["kind"])
	_update_rig_ground()
	if pressed.get(KEY_ENTER, false):
		_rigging_place_current()
	elif pressed.get(KEY_L, false):
		_rigging_link_nearest()
	elif pressed.get(KEY_B, false):
		_load_spool()
	elif pressed.get(KEY_C, false):
		pressed[KEY_C] = false
		_on_rigging_hud_action("collect")

# ==============================================================================
# MILESTONE R3 · COLOSSAL 310 m MOVING CARRIER HELM & HYBRID ON-FOOT PILOT WALK
# ==============================================================================
func _can_walk_here() -> bool:
	if sim.speed > 5.0:
		return false
	if sim.on_deck and career.leviathan.is_on_deck(sim.pos):
		return true
	if sim.on_deck and (not grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed).is_empty() \
		or not career.bases.airfield_at(sim.pos).is_empty() or not career.bases.site_at(sim.pos).is_empty() \
		or career.rigging.runway_height_at(sim.pos) > 2.0):
		return true
	if sim.wet and (career.horizontal_distance(sim.pos, Career.HOME) <= 45.0 \
		or career.horizontal_distance(sim.pos, Biomes.SUNBREAK_SANDBAR) <= 130.0 \
		or SmugglerRun.is_inside_cave(sim.pos) \
		or not career.rigging.nearest_node(sim.pos, 28.0, "pontoon").is_empty()):
		return true
	return false

func _enter_pilot_walk() -> void:
	board_mode = ""
	rigging_mode = false
	rigging_hud.hide()
	sim.throttle = 0.0
	sim.speed = 0.0
	audio_cues.boat_sound(0, 0, false, false, false)
	var side := Vector3(cos(sim.yaw), 0.0, sin(sim.yaw))
	var near_pontoon: Dictionary = career.rigging.nearest_node(sim.pos, 28.0, "pontoon") if sim.wet else {}
	if sim.on_deck and career.leviathan.is_on_deck(sim.pos):
		var spawn: Vector3 = sim.pos + side * 6.5
		pilot_walk.enter(spawn, sim.yaw, "carrier", "CSS Sovereign Dawn Flight Deck", career.leviathan.pos, Vector2(16.0, 84.0), career.leviathan.deck_world_y(), sim.pos)
	elif sim.on_deck:
		var hub: Dictionary = grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed)
		var label := str(hub.get("name", "Crown Sky-Deck"))
		var floor_h := maxf(maxf(career.bases.runway_height_at(sim.pos), grand_regions.runway_height_at(sim.pos)), career.rigging.runway_height_at(sim.pos))
		pilot_walk.enter(sim.pos + side * 6.0, sim.yaw, "sky_hub", label, sim.pos, Vector2(58.0, 44.0), floor_h, sim.pos)
	elif not near_pontoon.is_empty():
		var pp: Vector3 = career.rigging.node_world_pos(near_pontoon)
		pilot_walk.enter(pp + Vector3(0.0, 0.5, 2.0), sim.yaw, "pontoon", str(near_pontoon["label"]), pp, Vector2(12.0, 12.0), pp.y + 0.55, sim.pos)
	elif SmugglerRun.is_inside_cave(sim.pos):
		var east_dock_spawn := Vector3(-760.8, 1.18, clampf(sim.pos.z, 2285.0, 2455.0))
		pilot_walk.enter(east_dock_spawn, 0.0, "pontoon", "Blackwater Subterranean Cave Airbase", Vector3(-780.0, 1.18, 2372.0), Vector2(28.0, 96.0), 1.18, sim.pos)
	else:
		# Stepping ashore onto Barnacle Jack's Wooden Pontoon Village & Yellow Sand Beach!
		var dock_spawn := Vector3(-11.0, 1.15, 11.0) if career.horizontal_distance(sim.pos, Career.HOME) <= 45.0 else (Biomes.SUNBREAK_SANDBAR + Vector3(-78.0, 1.3, -18.0))
		var center := Vector3(-34.0, 1.15, 12.0) if career.horizontal_distance(sim.pos, Career.HOME) <= 45.0 else Biomes.SUNBREAK_SANDBAR
		var half := Vector2(36.0, 34.0) if career.horizontal_distance(sim.pos, Career.HOME) <= 45.0 else Vector2(100.0, 80.0)
		pilot_walk.enter(dock_spawn, -PI * 0.5, "pontoon", "Sunbreak Wooden Pontoon Village", center, half, dock_spawn.y, sim.pos)
	audio_cues.sound("radio_click")
	flash("On foot · %s — W/S Walk · A/D Turn · Space Hop · F Zip/Crew/Hangar/Deck Gun · E Re-board%s." % [
		pilot_walk.surface_name, " · H Carrier Helm" if pilot_walk.surface_kind == "carrier" else ""
	])

func _step_pilot_walk(dt: float, move_fwd: float, move_turn: float, jump: bool, pressed: Dictionary) -> void:
	career.tick(dt)
	var was_carrier := pilot_walk.surface_kind == "carrier"
	var was_zipping := pilot_walk.zip_active
	career.leviathan.tick(dt)
	if was_carrier:
		sim.pos = career.leviathan.carry_point(sim.pos)
		sim.yaw = wrapf(sim.yaw + career.leviathan.last_yaw_delta, -PI, PI)
		plane.position = sim.pos
		plane.rotation = Vector3(0.0, -sim.yaw, 0.0)
	pilot_walk.tick(dt, move_fwd, move_turn, jump, career.clock, career.leviathan if was_carrier else null)
	if was_zipping and not pilot_walk.zip_active:
		audio_cues.sound("wrench", 0.92)
		flash("Arrived at %s via zip-line! Walk around or press [F] to ride another cable." % pilot_walk.surface_name)
	var walk_hoist_ev: Dictionary = career.salvage_hoist.tick(dt, career.rigging)
	if not (walk_hoist_ev.get("surfaced", {}) as Dictionary).is_empty():
		var whs: Dictionary = walk_hoist_ev["surfaced"]
		audio_cues.sound("lamp")
		speak(str(whs["speaker"]), str(whs["surfaced_line"]), "SALVAGE", 8.0)
	grand_regions.tick(career.clock, dt)
	leviathan_view.sync(career.leviathan, career.clock, dt, career.fortress)
	rigging_view.sync(career.rigging, career.clock, dt, pilot_walk.pos, false, Vector3.ZERO, sky_clock.squall_at(career.clock), career.salvage_hoist, career.lifelines.has_swivel_cranes())
	salvage_hoist_view.sync(career.salvage_hoist, career.rigging, career.clock)
	living_world.tick(career.clock, career.leviathan)
	var walk_lh_ev: Dictionary = career.living_harbour.tick(dt, false, false)
	if walk_lh_ev.has("wager_expired"):
		flash(str(walk_lh_ev["wager_expired"]))
	living_harbour_view.sync(career.living_harbour, career.clock, dt, sea_mat, false)
	smuggler_cove_view.sync(career.clock, dt, sim.pos)
	bent_prop_view.sync(career, dt)
	audio_cues.sync_spatial_harbour(LivingHarbour.zeppelin_pos(career.clock), career.living_harbour.weld_arc_intensity(career.clock), false, career.living_harbour.cradle_timer > 0.0, SmugglerRun.dreadnought_pos(career.clock))
	var walk_safe: bool = career.combat.in_safe_haven(pilot_walk.pos)
	career.combat.tick(dt, pilot_walk.pos, walk_safe, career.leviathan.pos, false)
	career.fortress.tick(dt, career.combat, pilot_walk.pos, walk_safe, career.leviathan.pos)
	career.rigging.tick_turrets(dt, career.combat)
	combat_view.sync(career.combat, pilot_walk.pos, dt)
	sky_fortress_view.sync(career.fortress, career.clock, dt, pilot_walk.pos)
	update_conditions()
	var wfwd := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
	var wcam := pilot_walk.pos - wfwd * (9.5 if pilot_walk.zip_active else 7.2) + Vector3.UP * (3.8 if pilot_walk.zip_active else 3.1)
	cam.position = cam.position.lerp(wcam, 1.0 - exp(-dt * 6.5))
	cam.look_at(pilot_walk.pos + wfwd * 4.5 + Vector3.UP * 1.45)
	var near_npc: Dictionary = living_world.nearest_crew(pilot_walk.pos, 8.5)
	var on_tavern_balcony: bool = career.living_harbour.near_tavern_balcony(pilot_walk.pos)
	var on_drydock_walk: bool = career.living_harbour.near_drydock_cradle(pilot_walk.pos, 10.5)
	var near_bruno: bool = SmugglerRun.near_bruno_on_foot(pilot_walk.pos)
	var near_zip: Dictionary = {} if pilot_walk.zip_active else _nearest_zipline_from(pilot_walk.pos)
	var near_relic: Dictionary = {} if pilot_walk.zip_active else career.salvage_hoist.nearest_submerged(pilot_walk.pos, 95.0)
	var near_sponson := was_carrier and _near_carrier_sponson(pilot_walk.pos)
	var near_hangar := was_carrier and _near_carrier_hangar(pilot_walk.pos)
	control_hint.text = ("ZIP-LINE · Riding cable to %s · Esc Return to cockpit" % pilot_walk.zip_dest_label) if pilot_walk.zip_active else ("ON FOOT · W/S Walk  A/D Turn  Space Hop  F Zip/Crew/Hangar/Deck Gun  E Re-board" + ("  H Carrier Helm" if was_carrier else ""))
	var sec: Array = []
	var pri: Dictionary = {}
	if not pilot_walk.zip_active:
		if near_sponson:
			pri = {"key": KEY_F, "key_label": "F", "verb": "Man Heavy Twin-Brass Deck Turret"}
		elif near_hangar:
			var h_verb := "Hangar Refit · Install Broadside Capacitors (-220)" if not career.fortress.upgrade_broadsides else ("Hangar Refit · Install Gantry Crane (-240)" if not career.fortress.upgrade_hangar_crane else "Hangar Refit · Full Repair & Steam")
			pri = {"key": KEY_F, "key_label": "F", "verb": h_verb}
		elif not near_zip.is_empty():
			pri = {"key": KEY_F, "key_label": "F", "verb": "Ride Zip-Line to %s" % str(near_zip["to_n"]["label"])}
		elif not near_relic.is_empty() and not career.rigging.nearest_balloon_over(near_relic["pos"], SalvageHoist.BALLOON_MAX_RANGE).is_empty():
			pri = {"key": KEY_F, "key_label": "F", "verb": "Hook Balloon Hoist to %s" % str(near_relic["name"])}
		elif on_tavern_balcony:
			pri = {"key": KEY_F, "key_label": "F", "verb": "Talk to Captain Sera · Dusk Zeppelin Wager (+320)"}
		elif near_bruno:
			pri = {"key": KEY_F, "key_label": "F", "verb": "Talk to Quartermaster Bruno · Blackwater Smuggler’s Manifest"}
		elif on_drydock_walk and (career.workshop.needs_repair() or career.living_harbour.relic_state == "slung"):
			pri = {"key": KEY_F, "key_label": "F", "verb": "Run Floating Drydock Cradle & Arc-Welder"}
		elif not near_npc.is_empty():
			pri = {"key": KEY_F, "key_label": "F", "verb": "Talk to %s" % str(near_npc["name"])}
		elif pilot_walk.near_craft():
			pri = {"key": KEY_E, "key_label": "E", "verb": "Climb Aboard %s" % career.service.craft_name(career.service.active)}
	if pilot_walk.near_craft() and pri.get("key", 0) != KEY_E and not pilot_walk.zip_active:
		sec.append({"key": KEY_E, "key_label": "E", "verb": "Climb Aboard Aircraft"})
	if was_carrier and not pilot_walk.zip_active:
		sec.append({"key": KEY_H, "key_label": "H", "verb": "Take Helm · CSS Sovereign Dawn"})
	cockpit_hud.update_prompts(pri, sec, ("Zip-lining to %s..." % pilot_walk.zip_dest_label) if pilot_walk.zip_active else ("Walking %s · Press [F] near zip-lines/crew/hangar/turrets or [E] beside your plane" % pilot_walk.surface_name if pri.is_empty() else ""), dt)
	cockpit_hud.update_flight_instruments("ZIP-LINE" if pilot_walk.zip_active else "ON FOOT", pilot_walk.zip_speed if pilot_walk.zip_active else (7.8 if absf(move_fwd) > 0.05 else 0.0), pilot_walk.pos.y, pilot_walk.vy, 0.0, sim.steam, false, false, false)
	cockpit_hud.update_workshop_badges(career.workshop.hull, career.workshop.equipped_tags(), false)
	cockpit_hud.update_header("ZIP-LINE RIDE" if pilot_walk.zip_active else "PILOT ON FOOT", career.balance(), career.cargo_mass(), sky_clock.report_at(career.clock), flash_time > 0.0, str(_current_biome.get("name", "Sunbreak Shoals")), str(_current_biome.get("danger", "SAFE HAVEN")), bool(_current_biome.get("safe", true)))
	cockpit_hud.tick_radio(dt)
	if not pilot_walk.zip_active and pressed.get(KEY_F, false):
		if near_sponson:
			carrier_turret_mode = true
			carrier_turret_yaw = pilot_walk.yaw
			carrier_turret_pitch = 0.06
			audio_cues.sound("wrench")
			flash("Manning CSS Sovereign Dawn Heavy Twin-Brass Deck Turret! A/D Aim · ↑/↓ Elevate · Ctrl/Space Fire · F/Esc Exit.")
			return
		if near_hangar:
			_handle_carrier_hangar_refit()
			return
		if not near_zip.is_empty():
			var to_n: Dictionary = near_zip["to_n"]
			var dwp: Vector3 = career.rigging.node_world_pos(to_n)
			var dk := str(to_n["kind"])
			var d_surface := "sky_hub" if dk in ["balloon", "lift", "pylon", "pulley", "beacon_mast", "windmill"] else "pontoon"
			var d_half := Vector2(36.0, 20.0) if dk == "balloon" else Vector2(18.0, 18.0)
			var d_floor := dwp.y + (0.55 if dk == "pontoon" else 1.1)
			pilot_walk.start_zip(near_zip["from_p"], near_zip["to_p"], str(to_n["label"]), d_surface, dwp, d_half, d_floor)
			audio_cues.sound("hook")
			audio_cues.sound("steam", 1.2)
			flash("Zip-lining to %s!" % str(to_n["label"]))
			return
		if not near_relic.is_empty():
			var bn: Dictionary = career.rigging.nearest_balloon_over(near_relic["pos"], SalvageHoist.BALLOON_MAX_RANGE)
			if not bn.is_empty():
				var hres2: Dictionary = career.salvage_hoist.start_hoist(str(near_relic["id"]), bn)
				if bool(hres2.get("ok", false)):
					audio_cues.sound("hook")
					speak(str(near_relic["speaker"]), str(hres2["message"]), "HOIST", 8.0)
					save_career()
				flash(str(hres2.get("message", "")))
				return
		if on_tavern_balcony:
			var w_res: Dictionary = career.living_harbour.accept_tavern_wager()
			audio_cues.sound("mug_clink")
			speak("sera", str(w_res.get("message", "")), "THE BENT PROP", 9.0)
			flash(str(w_res.get("message", "")))
			save_career()
			return
		if near_bruno:
			var br_res: Dictionary = career.smuggler_run.accept_contraband()
			sim.cargo_kg = career.cargo_mass()
			audio_cues.sound("mug_clink")
			speak("bruno", str(br_res.get("message", "")), "BLACKWATER CAVE", 9.0)
			flash(str(br_res.get("message", "")))
			save_career()
			return
		if on_drydock_walk and (career.workshop.needs_repair() or career.living_harbour.relic_state == "slung"):
			var wd_res: Dictionary = career.living_harbour.trigger_drydock_cradle(career.workshop, career.balance())
			audio_cues.sound("weld_strike")
			audio_cues.sound("winch_clank")
			if int(wd_res.get("pay", 0)) > 0:
				audio_cues.sound("coin")
			speak("wren", str(wd_res.get("message", "")), "DRYDOCK", 8.5)
			flash(str(wd_res.get("message", "")))
			save_career()
			return
		if not near_npc.is_empty():
			audio_cues.sound("radio_click")
			speak(str(near_npc["speaker"]), str(near_npc["line"]), "QUAYSIDE", 9.0)
			flash(str(near_npc["line"]))
			return
	if pressed.get(KEY_H, false) and was_carrier and not pilot_walk.zip_active:
		pilot_walk.exit()
		_enter_leviathan_helm()
	elif (pressed.get(KEY_E, false) or pressed.get(KEY_ESCAPE, false)) and (pilot_walk.near_craft() or pressed.get(KEY_ESCAPE, false)):
		pilot_walk.exit()
		audio_cues.sound("radio_click")
		flash("Back in the cockpit — ready for launch.")

func _enter_leviathan_helm() -> void:
	board_mode = ""
	rigging_mode = false
	rigging_hud.hide()
	career.leviathan.helm_active = true
	career.leviathan.plane_parked = true
	sim.throttle = 0.0
	sim.speed = 0.0
	audio_cues.sound("wayfarer_horn")
	flash("Helm of 310 m Carrier CSS Sovereign Dawn — W/S Ahead/Astern · ↑/↓ Altitude · A/D Rudder · H/L Return to Flight Deck.")

func _step_leviathan_helm(dt: float, power: float, alt_in: float, turn: float, boost: bool, actions: Dictionary, pressed: Dictionary) -> void:
	career.tick(dt)
	career.leviathan.tick(dt, power, alt_in, turn)
	sim.pos = career.leviathan.carry_point(sim.pos)
	sim.yaw = wrapf(sim.yaw + career.leviathan.last_yaw_delta, -PI, PI)
	plane.position = sim.pos
	plane.rotation = Vector3(0.0, -sim.yaw, 0.0)
	grand_regions.tick(career.clock, dt)
	leviathan_view.sync(career.leviathan, career.clock, dt, career.fortress)
	rigging_view.sync(career.rigging, career.clock, dt, career.leviathan.pos, false, Vector3.ZERO)
	var lev_safe: bool = career.combat.in_safe_haven(career.leviathan.pos)
	if boost or bool(actions.get(KEY_CTRL, false)) or pressed.get(KEY_SPACE, false):
		var bs_res: Dictionary = career.fortress.fire_carrier_broadside(career.leviathan, career.combat)
		if bool(bs_res.get("ok", false)):
			audio_cues.sound("wayfarer_horn")
			audio_cues.sound("strain", 0.85)
			cam_shake = maxf(cam_shake, 0.42)
			cockpit_hud.show_radio("bram", str(bs_res["message"]), "BROADSIDE", 4.5)
			flash(str(bs_res["message"]))
		elif bool(bs_res.get("truce", false)) and (pressed.get(KEY_SPACE, false) or pressed.get(KEY_CTRL, false)):
			audio_cues.sound("escort_call")
			flash(str(bs_res.get("message", "")))
	var lev_cev: Dictionary = career.combat.tick(dt, career.leviathan.pos, lev_safe, career.leviathan.pos, true)
	var lev_fev: Dictionary = career.fortress.tick(dt, career.combat, career.leviathan.pos, lev_safe, career.leviathan.pos)
	for lcm in lev_cev.get("events", []):
		audio_cues.sound("coin")
		flash(str(lcm))
		save_career()
	for lfm in lev_fev.get("events", []):
		audio_cues.sound("coin")
		audio_cues.sound("lamp")
		cam_shake = maxf(cam_shake, 0.48)
		cockpit_hud.show_radio("bram", str(lfm), "DREADNOUGHT", 7.0)
		flash(str(lfm))
		save_career()
	var adm_h: Dictionary = career.fortress.check_admiral_commission(career.rigging, career.economy)
	if bool(adm_h.get("awarded", false)):
		audio_cues.sound("coin")
		cockpit_hud.show_radio("wren", str(adm_h["message"]), "SKY-ADMIRAL", 8.0)
		flash(str(adm_h["message"]))
		save_career()
	combat_view.sync(career.combat, career.leviathan.pos, dt)
	sky_fortress_view.sync(career.fortress, career.clock, dt, career.leviathan.pos)
	living_world.tick(career.clock, career.leviathan)
	update_conditions()
	var lf: Vector3 = career.leviathan.forward()
	var lr: Vector3 = career.leviathan.right()
	var hcam: Vector3 = career.leviathan.pos - lf * 215.0 + lr * 75.0 + Vector3.UP * 82.0
	cam.position = cam.position.lerp(hcam, 1.0 - exp(-dt * 3.5))
	cam.look_at(career.leviathan.pos + lf * 30.0 + Vector3.UP * 16.0)
	var boss_near: bool = career.fortress.boss_alive and career.leviathan.pos.distance_to(career.fortress.boss_pos) <= 720.0
	cockpit_hud.update_combat_hud(boss_near and not lev_safe, "THE IRONHOOK (195m) · %d/3 SUBS" % (3 - career.fortress.broken_subsystems_count()), career.fortress.boss_hp_fraction(), "BROADSIDE READY" if career.fortress.broadside_cd <= 0.0 else "RELOAD %.1fs" % career.fortress.broadside_cd, false, lev_safe)
	control_hint.text = "CARRIER HELM (310 m) · W/S Ahead/Astern  ↑/↓ Altitude  A/D Rudder  Space/Ctrl 6-Gun Broadside  H Return to Deck"
	cockpit_hud.update_prompts({"key": KEY_SPACE, "key_label": "Space", "verb": "Fire 6-Gun Brass Broadside Salvo"} if not lev_safe else {"key": KEY_H, "key_label": "H", "verb": "Return to Aircraft on Flight Deck"}, [{"key": KEY_H, "key_label": "H", "verb": "Return to Flight Deck"}] if not lev_safe else [], "", dt)
	cockpit_hud.update_flight_instruments("CARRIER HELM", career.leviathan.speed, career.leviathan.pos.y, 0.0, career.leviathan.throttle, 1.0, career.fortress.last_broadside_flash > 0.0, false, true)
	cockpit_hud.update_header("CSS SOVEREIGN DAWN (310m)", career.balance(), career.cargo_mass(), sky_clock.report_at(career.clock), flash_time > 0.0, str(_current_biome.get("name", "Sunbreak Shoals")), str(_current_biome.get("danger", "SAFE HAVEN")), bool(_current_biome.get("safe", true)))
	cockpit_hud.tick_radio(dt)
	if pressed.get(KEY_H, false) or pressed.get(KEY_L, false) or pressed.get(KEY_ESCAPE, false):
		career.leviathan.helm_active = false
		audio_cues.sound("radio_click")
		flash("Back in cockpit on CSS Sovereign Dawn’s flight deck — W + ↑ to launch or E to walk deck.")

# ==============================================================================
# MILESTONE R5 · REGIONAL TRADE MANIFEST & ON-FOOT CARRIER DECK GUNNERY
# ==============================================================================
func _can_regional_trade() -> bool:
	if sim.speed > 6.0 or career.carrying_packet():
		return false
	if career.horizontal_distance(sim.pos, Charter.HARBOR) <= 65.0 or career.horizontal_distance(sim.pos, Region.BELLWATER) <= 65.0:
		return false
	if sim.on_deck and (career.leviathan.is_on_deck(sim.pos) or not grand_regions.sky_hub_at(sim.pos, sim.on_deck, sim.speed).is_empty()):
		return true
	if sim.wet and (career.horizontal_distance(sim.pos, Career.HOME) <= 45.0 \
		or career.horizontal_distance(sim.pos, Biomes.SUNBREAK_SANDBAR) <= 140.0 \
		or career.horizontal_distance(sim.pos, Biomes.DEADMANS_ARCH) <= 320.0):
		return true
	return false

func _handle_regional_trade() -> void:
	var reg := Biomes.dominant_id(sim.pos)
	var on_carrier: bool = sim.on_deck and career.leviathan.is_on_deck(sim.pos)
	var sres: Dictionary = career.economy.sell_foreign_crates(reg)
	if bool(sres.get("ok", false)):
		audio_cues.sound("coin")
		flash(str(sres["message"]))
		save_career()
		return
	var bres: Dictionary = career.economy.buy_local_crate(reg, career.balance(), on_carrier, career.fortress.carrier_crate_cap())
	if bool(bres.get("ok", false)):
		audio_cues.sound("coin")
		save_career()
	flash(str(bres.get("message", "")))

func _near_carrier_sponson(wpos: Vector3) -> bool:
	var lp: Vector3 = career.leviathan.world_to_local(wpos)
	return absf(lp.x) >= 10.5 and absf(lp.z) >= 52.0

func _near_carrier_hangar(wpos: Vector3) -> bool:
	var lp: Vector3 = career.leviathan.world_to_local(wpos)
	return lp.x <= -4.5 and lp.z >= -36.0 and lp.z <= -8.0

func _handle_carrier_hangar_refit() -> void:
	career.workshop.hull = 1.0
	sim.steam = 1.0
	if not career.fortress.upgrade_broadsides:
		var r1: Dictionary = career.fortress.buy_broadside_upgrade(career.balance())
		if bool(r1.get("ok", false)):
			audio_cues.sound("wrench")
			audio_cues.sound("coin")
			cockpit_hud.show_radio("ada", str(r1["message"]), "HANGAR REFIT", 6.5)
			save_career()
		flash(str(r1.get("message", "")))
		return
	if not career.fortress.upgrade_hangar_crane:
		var r2: Dictionary = career.fortress.buy_hangar_crane(career.balance())
		if bool(r2.get("ok", false)):
			audio_cues.sound("wrench")
			audio_cues.sound("coin")
			cockpit_hud.show_radio("ada", str(r2["message"]), "HANGAR REFIT", 6.5)
			save_career()
		flash(str(r2.get("message", "")))
		return
	audio_cues.sound("wrench")
	audio_cues.sound("steam")
	flash("Port Hangar Crew: Aircraft repaired to 100% hull aboard CSS Sovereign Dawn!")

func _step_carrier_turret(dt: float, nose: float, turn: float, actions: Dictionary, pressed: Dictionary) -> void:
	career.tick(dt)
	career.leviathan.tick(dt)
	sim.pos = career.leviathan.carry_point(sim.pos)
	sim.yaw = wrapf(sim.yaw + career.leviathan.last_yaw_delta, -PI, PI)
	pilot_walk.pos = career.leviathan.carry_point(pilot_walk.pos)
	plane.position = sim.pos
	plane.rotation = Vector3(0.0, -sim.yaw, 0.0)
	carrier_turret_yaw = wrapf(carrier_turret_yaw + turn * dt * 1.45, -PI, PI)
	carrier_turret_pitch = clampf(carrier_turret_pitch + nose * dt * 0.95, -0.35, 0.65)
	carrier_turret_cd = maxf(0.0, carrier_turret_cd - dt)
	var dir := Vector3(sin(carrier_turret_yaw) * cos(carrier_turret_pitch), sin(carrier_turret_pitch), -cos(carrier_turret_yaw) * cos(carrier_turret_pitch)).normalized()
	var gun_pos: Vector3 = pilot_walk.pos + Vector3.UP * 2.4
	if (bool(actions.get(KEY_CTRL, false)) or bool(actions.get(KEY_SPACE, false))) and carrier_turret_cd <= 0.0:
		carrier_turret_cd = 0.22
		var target: Dictionary = career.combat.nearest_hostile(gun_pos, 520.0)
		var aim_dir := dir
		if not target.is_empty():
			var to_t := ((target["pos"] as Vector3) - gun_pos).normalized()
			if to_t.dot(dir) > 0.72:
				aim_dir = to_t
		career.combat.projectiles.append({
			"kind": "player_shell",
			"pos": gun_pos + aim_dir * 7.0,
			"vel": aim_dir * 270.0,
			"dmg": 35.0,
			"ttl": 2.1,
		})
		career.combat.effects.append({"kind": "flak", "pos": gun_pos + aim_dir * 9.5, "ttl": 0.16})
		audio_cues.sound("strain", 1.15)
		cam_shake = maxf(cam_shake, 0.16)
	var t_safe: bool = career.combat.in_safe_haven(gun_pos)
	var cev: Dictionary = career.combat.tick(dt, gun_pos, t_safe, career.leviathan.pos, true)
	var t_fev: Dictionary = career.fortress.tick(dt, career.combat, gun_pos, t_safe, career.leviathan.pos)
	career.rigging.tick_turrets(dt, career.combat)
	for cm in cev.get("events", []):
		audio_cues.sound("coin")
		flash(str(cm))
		save_career()
	for tfm in t_fev.get("events", []):
		audio_cues.sound("coin")
		cockpit_hud.show_radio("bram", str(tfm), "DREADNOUGHT", 7.0)
		flash(str(tfm))
		save_career()
	var rdone: Dictionary = career.economy.check_raid_status(career.combat)
	if bool(rdone.get("repelled", false)):
		audio_cues.sound("coin")
		flash(str(rdone["message"]))
		save_career()
	grand_regions.tick(career.clock, dt)
	leviathan_view.sync(career.leviathan, career.clock, dt, career.fortress)
	rigging_view.sync(career.rigging, career.clock, dt, gun_pos, false, Vector3.ZERO)
	combat_view.sync(career.combat, gun_pos, dt)
	sky_fortress_view.sync(career.fortress, career.clock, dt, gun_pos)
	living_world.tick(career.clock, career.leviathan)
	update_conditions()
	cam.position = gun_pos - dir * 8.5 + Vector3.UP * 3.4
	cam.look_at(gun_pos + dir * 60.0)
	var near_h: Dictionary = career.combat.nearest_hostile(gun_pos, 580.0)
	var h_f: float = (float(near_h["hp"]) / maxf(1.0, float(near_h["max_hp"]))) if not near_h.is_empty() else 1.0
	cockpit_hud.update_combat_hud(true, str(near_h.get("name", "DECK TURRET AIM")), h_f, "MANUAL DECK GUN", false, false)
	control_hint.text = "CARRIER DECK TURRET · A/D Swivel  ↑/↓ Elevate  Ctrl/Space Fire Twin Flak  F / Esc Leave Turret"
	cockpit_hud.update_prompts({"key": KEY_F, "key_label": "F", "verb": "Leave Deck Turret"}, [], "", dt)
	cockpit_hud.update_header("DECK GUNNER · SOVEREIGN DAWN", career.balance(), career.cargo_mass(), sky_clock.report_at(career.clock), flash_time > 0.0, str(_current_biome.get("name", "Sunbreak Shoals")), str(_current_biome.get("danger", "SAFE HAVEN")), bool(_current_biome.get("safe", true)))
	hud.text = flash_text if flash_time > 0.0 else "Manual Twin-Brass Deck Turret — A/D Swivel · ↑/↓ Elevate · Ctrl/Space Fire · F Leave"
	cockpit_hud.tick_radio(dt)
	if pressed.get(KEY_F, false) or pressed.get(KEY_ESCAPE, false):
		carrier_turret_mode = false
		audio_cues.sound("radio_click")
		flash("Stepped off deck gun back onto CSS Sovereign Dawn’s flight deck.")

# ==============================================================================
# MILESTONE R7 · CONTROLS & AXIS CUSTOMISATION OVERLAY (F1)
# ==============================================================================
func _set_settings_open(opened: bool) -> void:
	settings_open = opened
	if settings_open:
		board_mode = ""
		rigging_mode = false
		rigging_hud.hide()
		sim.throttle = 0.0
		settings_panel.sync_from(control_settings)
	settings_panel.visible = settings_open
	cockpit_hud.set_board_open(settings_open or board_view.visible or chart_view.visible)
	audio_cues.sound("radio_click")

func _on_controls_changed() -> void:
	control_hint.text = control_settings.footer_summary()
	if not no_save:
		control_settings.save_file(settings_path)
	audio_cues.sound("radio_click")

func _update_curling_wingtip_ribbons(tip_x: float, tip_y: float, emit_now: bool) -> void:
	if wing_ribbon_mesh == null or plane == null:
		return
	wing_ribbon_mesh.clear_surfaces()
	var pl_world: Vector3 = plane.to_global(Vector3(-tip_x, tip_y, -0.25))
	var pr_world: Vector3 = plane.to_global(Vector3(tip_x, tip_y, -0.25))
	if not _ribbon_pts_l.is_empty() and pl_world.distance_to(_ribbon_pts_l[_ribbon_pts_l.size() - 1]) > 16.0:
		_ribbon_pts_l.clear()
		_ribbon_pts_r.clear()
	if emit_now:
		_ribbon_pts_l.append(pl_world)
		_ribbon_pts_r.append(pr_world)
		if _ribbon_pts_l.size() > 22:
			_ribbon_pts_l.pop_front()
			_ribbon_pts_r.pop_front()
	else:
		if not _ribbon_pts_l.is_empty():
			_ribbon_pts_l.pop_front()
		if not _ribbon_pts_r.is_empty():
			_ribbon_pts_r.pop_front()
	if _ribbon_pts_l.size() < 2 or _ribbon_pts_r.size() < 2:
		return
	var clk: float = float(career.clock)
	var cam_p: Vector3 = cam.global_position if cam != null else (plane.global_position + Vector3(0, 5, -18))
	for side_idx in 2:
		var pts: Array[Vector3] = _ribbon_pts_l if side_idx == 0 else _ribbon_pts_r
		var sgn: float = -1.0 if side_idx == 0 else 1.0
		var n_pts := pts.size()
		wing_ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in n_pts:
			var u := float(i) / float(n_pts - 1)  # 0 = oldest tail, 1 = fresh wingtip
			var age := 1.0 - u
			var curl_ang := clk * 9.0 + age * 8.5 * sgn
			var curl_r := age * 0.24
			var center := pts[i] + Vector3(cos(curl_ang) * curl_r, sin(curl_ang) * curl_r, 0.0)
			var tangent: Vector3 = (pts[min(i + 1, n_pts - 1)] - pts[max(i - 1, 0)])
			if tangent.length_squared() < 1e-5:
				tangent = Vector3.FORWARD
			else:
				tangent = tangent.normalized()
			var to_cam := (cam_p - center)
			var side_ribbon := tangent.cross(to_cam)
			if side_ribbon.length_squared() < 1e-5:
				side_ribbon = Vector3.RIGHT
			else:
				side_ribbon = side_ribbon.normalized()
			var half_w := lerpf(0.05, 0.24, sin(u * PI * 0.85 + 0.15))
			var alpha := pow(u, 1.15) * 0.82
			var off := side_ribbon * half_w
			wing_ribbon_mesh.surface_set_color(Color(0.97, 0.99, 1.0, alpha))
			wing_ribbon_mesh.surface_add_vertex(center - off)
			wing_ribbon_mesh.surface_set_color(Color(0.97, 0.99, 1.0, alpha))
			wing_ribbon_mesh.surface_add_vertex(center + off)
		wing_ribbon_mesh.surface_end()
