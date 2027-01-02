extends Node3D
## Slipway & Spire — harbour-builder runtime (pivot sprint S0).
## Boots free-roam on foot into First Light Bay beside the battered Albatross. The player can walk the
## beach and wharf, board the seaplane (E), fly the archipelago with the kept flight model, land, taxi
## back alongside any walkable dock or beach and step ashore (E). The authored neighbour hubs (Barnacle
## Jack's, Wren's Grotto, Kiln Bay, Port Orlov, Far Lantern, Bellwater, the Blackwater cave) are live
## ambient scenery. There is no mission board and no scrip for errands (pivot decision 5).
##
## Tests drive `step_input(dt, input)` directly; `_physics_process` only gathers keyboard input.

const WorldSign = preload("res://game/rendering/world_sign.gd")
const Flight = preload("res://game/flight.gd")
const ShoreContact = preload("res://game/shore_contact.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Biomes = preload("res://game/biomes.gd")
const Palette = preload("res://game/palette.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const LagoonAudio = preload("res://game/lagoon_audio.gd")
const CockpitHud = preload("res://game/cockpit_hud.gd")
const ControlSettings = preload("res://game/control_settings.gd")
const SettingsPanel = preload("res://game/settings_panel.gd")
const GrandRegions = preload("res://game/grand_regions.gd")
const LivingWorld = preload("res://game/living_world.gd")
const Leviathan = preload("res://game/leviathan_carrier.gd")
const LeviathanView = preload("res://game/leviathan_view.gd")
const CombatHarpoon = preload("res://game/combat_harpoon.gd")
const CombatView = preload("res://game/combat_view.gd")
const SkyFortress = preload("res://game/sky_fortress.gd")
const SkyFortressView = preload("res://game/sky_fortress_view.gd")
const Slipway = preload("res://game/world/living_slipway.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const KilnLayout = preload("res://game/world/kiln_bay_layout.gd")
const RaftLayout = preload("res://game/world/far_lantern_layout.gd")
const AtollReef = preload("res://game/world/atoll_reef.gd")
const BaySkiff = preload("res://game/world/bay_skiff.gd")
const WreckField = preload("res://game/world/wreck_field.gd")
const Workbench = preload("res://game/kit/workbench.gd")
const WorkbenchPanel = preload("res://game/kit/workbench_panel.gd")
const BayLogistics = preload("res://game/bay/bay_logistics.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayRaids = preload("res://game/bay/bay_raids.gd")
const BayAmbience = preload("res://game/bay/bay_ambience.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayOutposts = preload("res://game/bay/bay_outposts.gd")
const BaySkyHarbour = preload("res://game/bay/bay_sky_harbour.gd")
const BayCivic = preload("res://game/bay/bay_civic.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const BayPower = preload("res://game/bay/bay_power.gd")
const BayIndustry = preload("res://game/bay/bay_industry.gd")
const BayFreight = preload("res://game/bay/bay_freight.gd")
const BaySkycars = preload("res://game/bay/bay_skycars.gd")
const BayArchipelagoGrowth = preload("res://game/bay/bay_archipelago_growth.gd")
const ProcgenFrontier = preload("res://game/frontier/procgen_frontier.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")
const LanternmouthDeskPanel = preload("res://game/lanternmouth/lanternmouth_desk_panel.gd")
const HorizonImpostors = preload("res://game/rendering/horizon_impostors.gd")
const VisitorBoardPanel = preload("res://game/bay/visitor_board_panel.gd")
const HubPanel = preload("res://game/bay/hub_panel.gd")
const CargoLoadPanel = preload("res://game/bay/cargo_load_panel.gd")
const HangarPanel = preload("res://game/bay/hangar_panel.gd")
const SkyHarbourPanel = preload("res://game/bay/sky_harbour_panel.gd")
const TimetablePanel = preload("res://game/bay/timetable_panel.gd")
const BayMapPanel = preload("res://game/bay/bay_map_panel.gd")
const PauseMenuPanel = preload("res://game/bay/pause_menu_panel.gd")
const TerrainStampManager = preload("res://game/terrain/terrain_stamp_manager.gd")
const AuthorStudioPanel = preload("res://game/bay/author_studio_panel.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const BayBuilder = preload("res://game/kit/bay_builder.gd")
const NprPipeline = preload("res://game/rendering/npr_pipeline.gd")
const SeaSkyFx = preload("res://game/rendering/sea_sky_fx.gd")
const NavBeacons = preload("res://game/world/nav_beacons.gd")

const JACKS := Vector3(0.0, 0.9, 10.0)
const WRENS := Vector3(106.0, 0.9, -343.0)
const CRAFT_NAME := "Albatross"
const SKIFF_NAME := "Harbour Skiff"
const BOARD_RANGE := 18.0
const SKIFF_BOARD_RANGE := 9.8
const DECK_ASHORE_SPEED := 14.0
const STEP_ASHORE_SPEED := 3.2
const TRADE_DOCK_SPEED := 6.0
const REGIONAL_CARGO_KG := 80.0
const AUTOSAVE_SECONDS := 8.0
const UI_KEY_HEAVY_UPGRADE := KEY_R | KEY_MASK_SHIFT
const UI_KEY_SKYCAR_RELIEVE := KEY_F | KEY_MASK_SHIFT

var save := BaySave.new()
var save_path := BaySave.DEFAULT_PATH
var no_save := false
var save_blocked := false
var load_status := "missing"
var active_slot := 1
var use_profile_slots := false
var _slot_locked_by_caller := false
var last_saved_msec := -1
var last_save_error := ""
var sim = Flight.new()
var shore: ShoreContact
var sky_clock = SkyClock.new()
var mode := "foot"
var clock := 150.0
var autosave_timer := 0.0
var flash_time := 0.0
var flash_text := ""
var last_landing_grade := ""
var contacts := 0
var _skiff_bump_cd := 0.0
var _current_biome: Dictionary = Biomes.PROFILES[Biomes.SUNBREAK]
var _last_sky_sample := -100.0

# World
var sky_env: Environment
var _sky_material: ShaderMaterial
var sunlight: DirectionalLight3D
var sea_mat: ShaderMaterial
var cloud_mat: ShaderMaterial
var lamps: Array[OmniLight3D] = []
var bay: Node3D
var grand_regions: Node3D
var living_world: Node3D
var frontier: ProcgenFrontier
var frontier_content: FrontierContent
var horizon_impostors: HorizonImpostors
var carrier = Leviathan.new()
var carrier_view: Node3D
var combat = CombatHarpoon.new()
var combat_view: Node3D
var fortress = SkyFortress.new()
var fortress_view: Node3D
var nav_beacons: NavBeacons
var ironhook_salvages_claimed := 0
var _helm_power := 0.0
var _helm_alt := 0.0
var _helm_turn := 0.0
var _prev_combat_defeats := 0
var _prev_combat_prizes := 0
var slipway_ambience = Slipway.new()
var hub_views := {}
var _hub_people: Array[Dictionary] = []
var _dist_view_accum := 99.0

# Player
var pilot_walk: PilotWalk
var skiff: BaySkiff
var bay_builder: BayBuilder
var terrain_stamps: TerrainStampManager
var studio_panel: AuthorStudioPanel
var logistics: BayLogistics
var visitors: BayVisitors
var raids: BayRaids
var bay_ambience: BayAmbience
var hubs: NeighbourHubs
var fleet: BayFleet
var outposts: BayOutposts
var sky_harbour: BaySkyHarbour
var visitor_panel: VisitorBoardPanel
var hub_panel: HubPanel
var cargo_load_panel: CargoLoadPanel
var hangar_panel: HangarPanel
var sky_harbour_panel: SkyHarbourPanel
var lanternmouth_desk_panel: LanternmouthDeskPanel
var timetable_panel: TimetablePanel
var civic: BayCivic
var engineering: BayEngineering
var power_net: BayPower
var _power_summary := {}
var industry: BayIndustry
var _industry_summary := {}
var freight: BayFreight
var _freight_summary := {}
var skycars: BaySkycars
var _skycar_summary := {}
var archipelago_growth: BayArchipelagoGrowth
var _growth_summary := {}
var map_panel: BayMapPanel
var pause_panel: PauseMenuPanel
var modal_scrim: ColorRect
var _dev_studio_cli_enabled := false
var boss_mode := false
var pause_open := false
var visitor_open := false
var hub_open := false
var cargo_load_open := false
var cargo_load_vehicle := "skiff"
var hangar_open := false
var hangar_policy_standing := true
var hangar_min_home_stock := 2
var sky_harbour_open := false
var lanternmouth_desk_open := false
var timetable_open := false
var last_return_brief := ""
var _away_from_home := false
var map_open := false
var compass_pin_custom := false
var compass_pin_name := ""
var compass_pin_pos := Vector3.ZERO
var lanternmouth := LanternmouthController.new()
var active_hub_id := ""
var wrens_grotto = null
var kiln_bay = null
var far_lantern = null
var port_orlov = null
var atoll_reef: Node3D = null
var rig_anchor_id := ""
var _logistics_summary := {}
var wreck_field: WreckField
var workbench_panel: WorkbenchPanel
var workbench_open := false
var craft_slung_crates: Array[Dictionary] = []
var _slung_pod_node: Node3D
var _regional_cargo_node: Node3D
var _craft_parcel_label: Label3D
var _skiff_cargo_buffer: Array[Dictionary] = []
var plane: Node3D
var _held_crate: Dictionary = {}
var _last_valid_foot_pos := FirstLightBay.FOOT_SPAWN

# P2 Build Mode & D4 World/Town Author Studio (F9)
const BUILD_CAM_MIN_PITCH := 0.30   ## ~17 deg above horizon
const BUILD_CAM_MAX_PITCH := 1.24   ## ~71 deg overhead (prevents nadir gimbal spin)
const BUILD_CAM_MIN_DIST := 8.0
const BUILD_CAM_MAX_DIST := 34.0
const BUILD_CAM_MAX_PAN := 32.0
const BUILD_ORBIT_SENS := 0.0052    ## rad/px (~0.30 deg/px -> 300 px = smooth 90 deg)
const BUILD_PITCH_SENS := 0.0044
const BUILD_MAX_MOUSE_DELTA := 80.0 ## clamps focus-change / cursor-warp spikes

var _footer_mode := ""
var build_mode := false
var town_author := false
var studio_tab := "kit"  ## "kit" | "stamps" | "prefabs"
var studio_stamp_kind := "plateau"
var studio_scale_w := 1.0
var studio_scale_h := 1.0
var studio_cam_pos := FirstLightBay.FOOT_SPAWN + Vector3(0.0, 14.0, 16.0)
var studio_cam_yaw := 0.0
var studio_cam_pitch := -0.45
var _studio_moved := false
var _stamp_ghost: MeshInstance3D
var build_idx := 1  # wharf_deck default
var build_yaw := 0.0
var build_y_offset := 0.0
var _build_mouse_active := false
var _build_mouse_pos := Vector2.ZERO
var _build_cam_yaw := 0.0
var _build_cam_pitch := 0.68
var _build_cam_dist := 14.5
var _build_cam_pan := Vector3.ZERO
var _build_cam_user_orbited := false
var _build_orbiting := false
var _build_panning := false
var _build_drag_px := 0.0
var _build_free_snap := false
var _build_last_marker_focus := Vector3.ZERO
var _build_ghost: Node3D
var _build_ghost_id := ""
var _build_ghost_socket_type := "structural"
var _active_bp_idx := 0
var _build_ghost_pos := Vector3.ZERO
var _build_ghost_yaw := 0.0
var _build_ghost_snapped := false
var _build_ghost_snap_pos := Vector3.ZERO
var _build_ghost_auto_rot := false
var _build_ghost_valid := false
var _build_ghost_can_stake := false
var _build_ghost_stake_support := ""
var _build_ghost_reason := ""
var _build_ghost_support := ""
var _socket_markers: Node3D
var _frontier_vis_dirty := true
var _frontier_vis_timer := 0.0
var _modal_sync_timer := 0.20
var _snap_highlight: Node3D
var _ghost_arrow: Node3D
var propellers: Array[Node3D] = []
var cam: Camera3D
var audio_cues: Node
var wake: Node3D
var spray: GPUParticles3D
var touchdown: GPUParticles3D
var sea_sky := SeaSkyFx.new()

# UI
var cockpit_hud: Control
var control_settings := ControlSettings.new()
var settings_panel: Control
var settings_path := ControlSettings.DEFAULT_PATH
var settings_open := false
var npr := NprPipeline.new()
var force_low_cli := false
var pending_ui_keys: Array[int] = []
var _held := {}

func _ready() -> void:
	shore = ShoreContact.new(get_world_3d())
	var args := OS.get_cmdline_user_args()
	no_save = no_save or "--no-save" in args
	force_low_cli = force_low_cli or "--low" in args
	if not no_save:
		control_settings.load_file(settings_path)
	if force_low_cli:
		control_settings.graphics_preset = "low"
	# Aviator and audio exist before the hub views, which read focus_pos() and audio cues in _ready.
	pilot_walk = PilotWalk.new()
	pilot_walk.name = "Aviator"
	pilot_walk.floor_query = _walk_floor_query
	add_child(pilot_walk)
	audio_cues = LagoonAudio.new()
	audio_cues.name = "Audio"
	add_child(audio_cues)
	_make_world()
	_make_plane()
	_make_fx()
	_make_hud()
	_start_session(args)
	cam = Camera3D.new()
	cam.name = "ChaseCamera"
	cam.fov = 60.0
	cam.far = 14000.0
	add_child(cam)
	cam.current = true
	_snap_camera()
	audio_cues.setup_spatial_harbour(self, cam)
	npr.bind_water_material(sea_mat)
	npr.setup(self, cam, sky_env, "low" if force_low_cli else control_settings.graphics_preset)
	_update_conditions(true)
	_update_presentation(0.0)
	_snap_camera()

# ------------------------------------------------------------------------------------------------
# Host helpers used by the authored hub views (kiln_bay, port_orlov, far_lantern, bellwater, ...).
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

func solid_box(size: Vector3, where: Vector3, tint: Color) -> MeshInstance3D:
	var solid := box(self, size, where, tint)
	ShoreContact.mark_box(solid)
	return solid

func place_sign(where: Vector3, caption: String) -> Label3D:
	var sign := WorldSign.new()
	sign.text = caption
	sign.font_size = 38
	sign.outline_size = 5
	sign.outline_modulate = Color(Palette.INK, 0.90)
	sign.pixel_size = 0.022
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(Palette.SAIL, 0.90)
	add_child(sign)
	sign.position = where
	return sign

func _tint_hub_person(node: Node, coat_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null and sm.resource_name == "AviatorJacket":
					mi.set_surface_override_material(si, coat_mat)
	for c in node.get_children():
		_tint_hub_person(c, coat_mat)

func person(parent: Node3D, coat: Color) -> Node3D:
	var person_root := Node3D.new()
	parent.add_child(person_root)
	var av_tmpl := BayVisitors._get_aviator_template()
	if av_tmpl != null:
		var inst := av_tmpl.instantiate() as Node3D
		if inst != null:
			inst.name = "HubCrewAviatorGLB"
			person_root.add_child(inst)
			_tint_hub_person(inst, mat(coat, false))
			var ap := BayVisitors._find_anim_player(inst)
			if ap != null:
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				var clip := "Walk_Loop" if ap.has_animation("Walk_Loop") else "Idle_Loop"
				if ap.has_animation(clip):
					var anim := ap.get_animation(clip)
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
					ap.play(clip)
					ap.advance(float(_hub_people.size()) * 0.55)
				_hub_people.append({"anim": ap, "root": person_root})
			return person_root
	for x in [-0.13, 0.13]:
		box(person_root, Vector3(0.15, 0.48, 0.21), Vector3(x, 0.28, 0), Palette.INK)
	barrel(person_root, 0.27, 0.36, 0.76, Vector3(0, 0.84, 0), coat, 10)
	barrel(person_root, 0.20, 0.23, 0.35, Vector3(0, 1.34, 0), Palette.SAIL, 10)
	barrel(person_root, 0.23, 0.31, 0.17, Vector3(0, 1.57, 0), Palette.INK, 10)
	return person_root

func focus_pos() -> Vector3:
	if mode == "carrier":
		return carrier.pos + Vector3.UP * Leviathan.DECK_OFFSET_Y
	if mode == "boat" and skiff != null:
		return skiff.pos
	return pilot_walk.pos if mode == "foot" else sim.pos

# ------------------------------------------------------------------------------------------------
func _make_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	sky_env = env
	_sky_material = ShaderMaterial.new()
	_sky_material.shader = preload("res://game/dawn_sky.gdshader")
	_sky_material.set_shader_parameter("upper", Palette.SKY.darkened(0.16))
	_sky_material.set_shader_parameter("lower", Palette.DAWN.darkened(0.07))
	if DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# Godot 4.4.1 leaves freed, unprocessed skies in Compatibility's dirty list.
		# A bay replaced before its first draw should never queue a sky there.
		RenderingServer.frame_pre_draw.connect(_attach_sky, CONNECT_ONE_SHOT)
	else:
		_attach_sky()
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
	sunlight = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-25, -34, 0)
	sunlight.light_color = Color("#ffe2b7")
	sunlight.light_energy = 0.77
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sunlight.directional_shadow_max_distance = 750.0
	add_child(sunlight)
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = preload("res://game/mint_water.gdshader")
	sea_sky.build_gerstner_sea(self, sea_mat)
	_make_clouds()
	sea_sky.build_cumulonimbus_impostors(self)
	var allow_vol := RenderingServer.get_current_rendering_method() != "gl_compatibility" and not RenderingServer.get_current_rendering_method().contains("compatibility")
	sea_sky.build_volumetric_atmosphere(self, allow_vol)
	sea_sky.build_coastal_gulls(self)
	var coast := preload("res://game/terrain/archipelago.tscn").instantiate()
	coast.name = "Archipelago"
	add_child(coast)
	coast.set_water_features(sea_mat)
	_make_barnacle_jacks()
	bay = FirstLightBay.new()
	add_child(bay)
	skiff = BaySkiff.new()
	skiff.pos = FirstLightBay.SKIFF_MOORING
	skiff.yaw = FirstLightBay.SKIFF_MOORING_YAW
	add_child(skiff)
	bay_builder = BayBuilder.new()
	bay_builder.name = "BayBuilder"
	add_child(bay_builder)
	terrain_stamps = TerrainStampManager.new()
	terrain_stamps.name = "TerrainStampManager"
	add_child(terrain_stamps)
	terrain_stamps.setup(npr)
	terrain_stamps.stamps_changed.connect(func() -> void:
		if bay_builder != null:
			bay_builder.recompute_support(save)
		if visitors != null:
			visitors.rebuild_nav_graph(bay, bay_builder, save)
		if town_author:
			_sync_studio_panel()
	)
	logistics = BayLogistics.new()
	logistics.name = "BayLogistics"
	add_child(logistics)
	logistics.setup(npr)
	visitors = BayVisitors.new()
	visitors.name = "BayVisitors"
	add_child(visitors)
	visitors.setup(npr)
	bay_builder.bay_changed.connect(func() -> void:
		_frontier_vis_dirty = true
		if visitors != null:
			visitors.rebuild_nav_graph(bay, bay_builder, save)
		if nav_beacons != null:
			nav_beacons.sync_player_outpost_beacons(bay_builder)
	)
	raids = BayRaids.new()
	raids.name = "BayRaids"
	add_child(raids)
	raids.setup(npr)
	bay_ambience = BayAmbience.new()
	bay_ambience.name = "BayAmbience"
	add_child(bay_ambience)
	bay_ambience.setup(npr, allow_vol)
	hubs = NeighbourHubs.new()
	hubs.name = "NeighbourHubs"
	add_child(hubs)
	hubs.setup(npr)
	fleet = BayFleet.new()
	fleet.name = "BayFleet"
	add_child(fleet)
	fleet.setup(npr)
	outposts = BayOutposts.new()
	outposts.name = "BayOutposts"
	add_child(outposts)
	outposts.setup(npr)
	sky_harbour = BaySkyHarbour.new()
	sky_harbour.name = "BaySkyHarbour"
	add_child(sky_harbour)
	sky_harbour.setup(npr)
	civic = BayCivic.new()
	civic.name = "BayCivic"
	add_child(civic)
	civic.setup(npr)
	engineering = BayEngineering.new()
	engineering.name = "BayEngineering"
	add_child(engineering)
	engineering.setup(npr)
	power_net = BayPower.new()
	power_net.name = "BayPower"
	add_child(power_net)
	power_net.setup(npr)
	industry = BayIndustry.new()
	industry.name = "BayIndustry"
	add_child(industry)
	industry.setup(npr)
	freight = BayFreight.new()
	freight.name = "BayFreight"
	add_child(freight)
	freight.setup(npr)
	skycars = BaySkycars.new()
	skycars.name = "BaySkycars"
	add_child(skycars)
	skycars.setup(npr)
	archipelago_growth = BayArchipelagoGrowth.new()
	archipelago_growth.name = "BayArchipelagoGrowth"
	add_child(archipelago_growth)
	archipelago_growth.setup(npr, allow_vol)
	wreck_field = WreckField.new()
	add_child(wreck_field)
	_socket_markers = Node3D.new()
	_socket_markers.name = "BuildSocketMarkers"
	add_child(_socket_markers)
	# Authored neighbour hubs (ambient NPC scenery until P7 turns them into trade/recruit hubs).
	var grotto := preload("res://game/grotto_buildings.gd").new()
	grotto.name = "WrensGrotto"
	grotto.position = WRENS
	add_child(grotto)
	wrens_grotto = grotto
	hub_views["WrensGrotto"] = grotto
	if npr != null and grotto.s4_root != null:
		npr.convert_subtree(grotto.s4_root)
	place_sign(WRENS + Vector3(-2.8, 7.0, -2.25), "WREN’S GROTTO")
	for spec in [
		["RegionDressing", "res://game/region_dressing.gd"],
		["Bellwater", "res://game/bellwater.gd"],
		["FarLantern", "res://game/far_lantern.gd"],
		["KilnBay", "res://game/kiln_bay.gd"],
		["PortOrlov", "res://game/port_orlov.gd"],
		["BentProp", "res://game/bent_prop_view.gd"],
		["LivingSlipway", "res://game/living_harbour_view.gd"],
	]:
		var view: Node3D = load(str(spec[1])).new()
		view.name = str(spec[0])
		add_child(view)
		hub_views[str(spec[0])] = view
	kiln_bay = hub_views.get("KilnBay")
	if npr != null and kiln_bay != null and kiln_bay.get("s5_root") != null:
		npr.convert_subtree(kiln_bay.s5_root)
	far_lantern = hub_views.get("FarLantern")
	port_orlov = hub_views.get("PortOrlov")
	if npr != null and far_lantern != null and far_lantern.get("s6_root") != null:
		npr.convert_subtree(far_lantern.s6_root)
	atoll_reef = AtollReef.new()
	atoll_reef.name = "AtollReefGroup"
	add_child(atoll_reef)
	if npr != null:
		npr.convert_subtree(atoll_reef)
	var cove: Node3D = preload("res://game/smuggler_cove_view.gd").new()
	cove.name = "BlackwaterCove"
	add_child(cove)
	cove.setup(cloud_mat)
	hub_views["BlackwaterCove"] = cove
	grand_regions = GrandRegions.new()
	grand_regions.name = "GrandArchipelago"
	add_child(grand_regions)
	grand_regions.setup(cloud_mat)
	frontier = ProcgenFrontier.new()
	frontier.name = "ProcgenFrontier"
	add_child(frontier)
	frontier.setup(npr)
	frontier_content = FrontierContent.new()
	frontier_content.name = "FrontierContent"
	add_child(frontier_content)
	frontier.set_poi_builder(frontier_content.build_chunk_poi)
	if bay_builder != null:
		bay_builder.set_world_context(outposts, frontier_content, terrain_stamps)
	horizon_impostors = HorizonImpostors.new()
	horizon_impostors.name = "HorizonImpostors"
	add_child(horizon_impostors)
	horizon_impostors.setup(cloud_mat)
	living_world = LivingWorld.new()
	living_world.name = "LivingWorld"
	add_child(living_world)
	carrier_view = LeviathanView.new()
	carrier_view.name = "SovereignDawn"
	add_child(carrier_view)
	combat_view = CombatView.new()
	combat_view.name = "SandboxCombatView"
	add_child(combat_view)
	combat_view.setup(npr)
	fortress_view = SkyFortressView.new()
	fortress_view.name = "TheIronhookDreadnought"
	add_child(fortress_view)
	nav_beacons = NavBeacons.new()
	nav_beacons.name = "NavBeacons"
	add_child(nav_beacons)
	nav_beacons.setup(npr, true)
	var hlod_targets := hub_views.duplicate()
	hlod_targets["GrandArchipelago"] = grand_regions
	hlod_targets["LivingWorld"] = living_world
	hlod_targets["NavBeacons"] = nav_beacons
	hlod_targets["FirstLightBay"] = bay
	hlod_targets["AtollReef"] = atoll_reef
	hlod_targets["BrassWreckField"] = wreck_field
	hlod_targets["BayOutposts"] = outposts
	hlod_targets["BayEngineering"] = engineering
	hlod_targets["NeighbourHubs"] = hubs
	horizon_impostors.apply_hlod_pass(hlod_targets)

func _make_clouds() -> void:
	cloud_mat = ShaderMaterial.new()
	cloud_mat.shader = preload("res://game/cloud_bank.gdshader")
	cloud_mat.render_priority = -20
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = 24
	shape.rings = 12
	var banks := [
		[Vector3(-360, 248, -680), 1.35], [Vector3(45, 295, -790), 1.55], [Vector3(420, 258, -720), 1.35],
		[Vector3(-840, 315, -560), 1.65], [Vector3(960, 325, -540), 1.60], [Vector3(-420, 345, -1820), 1.85],
		[Vector3(310, 305, -1620), 1.65], [Vector3(-760, 290, 1080), 1.50], [Vector3(120, 315, 1260), 1.70],
		[Vector3(-920, 335, 160), 1.72], [Vector3(-580, 280, -220), 1.45], [Vector3(780, 315, 420), 1.52],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var cloud_root := Node3D.new()
	cloud_root.name = "CloudAnvilBanks"
	add_child(cloud_root)
	for bi in banks.size():
		var spec: Array = banks[bi]
		var gpos: Vector3 = spec[0]
		var s: float = spec[1]
		var bank_mm := MultiMesh.new()
		bank_mm.transform_format = MultiMesh.TRANSFORM_3D
		bank_mm.mesh = shape
		bank_mm.instance_count = 9
		# 9-lobe towering cumulonimbus anvil stack batched per bank so off-screen banks frustum-cull cleanly!
		for i in 9:
			var t := (float(i) - 4.0) / 4.0
			var dome := 1.0 - t * t * 0.72
			var crown := 1.0 if absf(t) < 0.36 else 0.0
			var p_pos := Vector3(t * 108.0 * s, dome * 24.0 * s + crown * 22.0 * s + rng.randf_range(-4.0, 6.0), rng.randf_range(-18.0, 18.0) * s)
			var p_scl := Vector3((30.0 + dome * 26.0) * s, (12.0 + dome * 22.0 + crown * 14.0) * s, (24.0 + dome * 16.0) * s)
			bank_mm.set_instance_transform(i, Transform3D(Basis.from_scale(p_scl), p_pos))
		var bank_mmi := MultiMeshInstance3D.new()
		bank_mmi.name = "CloudBankMM_%d" % bi
		bank_mmi.position = gpos
		bank_mmi.multimesh = bank_mm
		bank_mmi.material_override = cloud_mat
		bank_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud_root.add_child(bank_mmi)

func _make_barnacle_jacks() -> void:
	# Barnacle Jack's yard: the nearest living harbour, now a neighbour hub (P7) rather than a job board.
	var plank := LivingWorld.make_timber_material(Color("#765840"), 0.78)
	var wall := LivingWorld.make_timber_material(Color("#8c6244"), 0.86)
	var roof := LivingWorld.make_timber_material(Color("#5c3d32"), 0.92)
	var rng := RandomNumberGenerator.new()
	rng.seed = 447
	for i in 18:
		var dp := box(self, Vector3(6.8, 0.34, 1.0), Vector3(-9, 0.78, 15.0 - i * 1.07), Color("#7d6350").lerp(Palette.SAIL, rng.randf_range(0, 0.18)))
		dp.material_override = plank
	for z in [14.0, 6.0, -3.0]:
		for x in [-12.2, -5.8]:
			barrel(self, 0.19, 0.22, 2.8, Vector3(x, 0.45, z), Color("#624f42")).material_override = roof
	box(self, Vector3(8, 0.6, 10), Vector3(-17, 0.95, 12), Color("#755848")).material_override = plank
	var jdock_sh := BoxShape3D.new()
	jdock_sh.size = Vector3(6.8, 1.5, 19.2)
	ShoreContact.solid(self, jdock_sh, Vector3(-9.0, 0.20, 5.9))
	var jshed_sh := BoxShape3D.new()
	jshed_sh.size = Vector3(8.0, 1.7, 10.0)
	ShoreContact.solid(self, jshed_sh, Vector3(-17.0, 0.40, 12.0))
	solid_box(Vector3(5.7, 3.4, 7.1), Vector3(-17, 2.65, 12), Color("#bd8962")).material_override = wall
	for i in [-1, 1]:
		var r := box(self, Vector3(3.85, 0.28, 8), Vector3(-17 + i * 1.67, 4.86, 12), Color("#68453e"))
		r.rotation.z = -float(i) * 0.38
		r.material_override = roof
	box(self, Vector3(0.07, 1.02, 1.7), Vector3(-14.13, 3.11, 12), Palette.LANTERN, true)
	box(self, Vector3(1.5, 1, 0.08), Vector3(-17, 3.1, 8.42), Palette.LANTERN, true)
	for p in [Vector3(-6.0, 0.9, 11), Vector3(-12.0, 0.9, -1.8), Vector3(-13.2, 1.12, 8.2)]:
		barrel(self, 0.08, 0.09, 2.35, p + Vector3.UP * 1.15, Palette.INK)
		box(self, Vector3(0.29, 0.41, 0.29), p + Vector3.UP * 2.30, Palette.LANTERN, true)
		var glow := OmniLight3D.new()
		glow.light_color = Palette.LANTERN
		glow.light_energy = 0.9
		glow.omni_range = 4.5
		add_child(glow)
		glow.position = p + Vector3.UP * 2.18
		lamps.append(glow)
	var signpost := place_sign(Vector3(-16.8, 6.12, 12), "BARNACLE JACK’S")
	signpost.font_size = 54
	signpost.pixel_size = 0.016

func _make_plane() -> void:
	plane = Node3D.new()
	plane.name = "PlayerCraft"
	add_child(plane)
	_swap_craft_visual("albatross")
	# P3 Slung Aero-Grapple Relic Crate suspended below keel
	_slung_pod_node = Node3D.new()
	_slung_pod_node.name = "SlungWreckPod"
	_slung_pod_node.visible = false
	plane.add_child(_slung_pod_node)
	barrel(_slung_pod_node, 0.03, 0.03, 2.4, Vector3(0, -1.2, 0.0), Palette.BRASS, 6)
	var sling_relic := KitVisuals.build_hero_prop("wreck_relic_engine")
	if sling_relic != null:
		sling_relic.position = Vector3(0.0, -3.55, 0.0)
		sling_relic.scale = Vector3.ONE * 0.78
		sling_relic.rotation = Vector3(0.10, 0.45, -0.08)
		_slung_pod_node.add_child(sling_relic)
	else:
		box(_slung_pod_node, Vector3(1.45, 1.15, 1.45), Vector3(0, -2.6, 0.0), Color("#8c5e36"))
		box(_slung_pod_node, Vector3(1.55, 0.18, 1.55), Vector3(0, -2.1, 0.0), Palette.BRASS)
	# Lashed physical cargo parcel visible under forward belly whenever carrying outbound or inbound cargo
	_regional_cargo_node = Node3D.new()
	_regional_cargo_node.name = "RegionalCargoBundle"
	_regional_cargo_node.visible = false
	plane.add_child(_regional_cargo_node)
	var craft_crate := KitVisuals.build_hero_prop("sealed_parcel_crate")
	if craft_crate != null:
		craft_crate.position = Vector3(0.0, -0.92, 0.42)
		craft_crate.scale = Vector3(1.35, 1.05, 1.45)
		_regional_cargo_node.add_child(craft_crate)
	else:
		box(_regional_cargo_node, Vector3(1.18, 0.72, 1.48), Vector3(0.0, -0.58, 0.42), Color("#9d6b3f"))
		box(_regional_cargo_node, Vector3(1.24, 0.12, 1.54), Vector3(0.0, -0.34, 0.42), Palette.BRASS)
	_craft_parcel_label = WorldSign.new()
	_craft_parcel_label.visibility_range_end = 32.0
	_craft_parcel_label.text = ""
	_craft_parcel_label.font_size = 34
	_craft_parcel_label.pixel_size = 0.0075
	_craft_parcel_label.modulate = Color("#ffe7b0")
	_craft_parcel_label.position = Vector3(0.0, -1.25, 0.42)
	_craft_parcel_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_regional_cargo_node.add_child(_craft_parcel_label)
	npr.convert_subtree(_regional_cargo_node)

func active_craft_spec() -> Dictionary:
	return BayFleet.spec_for(save.craft_id if save != null else "albatross")

func active_craft_name() -> String:
	return str(active_craft_spec()["name"])

func active_craft_sling_cap() -> int:
	return BayFleet.sling_cap_for(save.craft_id if save != null else "albatross")

func _swap_craft_visual(craft_id: String) -> void:
	if sim != null:
		sim.apply_tuning(BayFleet.tuning_for(craft_id))
	if plane == null:
		return
	for c in plane.get_children():
		if c != _slung_pod_node and c != _regional_cargo_node:
			c.queue_free()
	propellers.clear()
	var loaded := BayFleet.load_craft_model(craft_id, propellers)
	if loaded != null and loaded.get_child_count() > 0:
		plane.add_child(loaded)
	elif loaded != null:
		loaded.free()
	if propellers.is_empty():
		box(plane, Vector3(13.4, 0.22, 2.0), Vector3(0, 0.95, -0.12), Palette.SAIL)
		var hull := box(plane, Vector3(2.2, 1.6, 6.6), Vector3.ZERO, Palette.SAIL)
		hull.name = "StandInHull"
		for side in [-1.0, 1.0]:
			var prop := Node3D.new()
			prop.position = Vector3(3.25 * side, 1.02, -2.0)
			plane.add_child(prop)
			box(prop, Vector3(0.18, 2.22, 0.11), Vector3.ZERO, Palette.INK)
			propellers.append(prop)
	npr.convert_subtree(plane)

func _make_fx() -> void:
	var fx := sea_sky.build_wake_and_gpu_spray(self)
	wake = fx["wake"]
	spray = fx["spray"]
	touchdown = fx["touchdown"]
	sea_sky.build_aircraft_flight_fx(self)

func _make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	cockpit_hud = CockpitHud.new()
	layer.add_child(cockpit_hud)
	modal_scrim = ColorRect.new()
	modal_scrim.name = "ModalBackdropScrim"
	modal_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_scrim.color = Color(0.04, 0.06, 0.09, 0.64)
	modal_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_scrim.visible = false
	modal_scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mpos: Vector2 = (ev as InputEventMouseButton).global_position
			if cockpit_hud != null and cockpit_hud.company_ribbon != null and cockpit_hud.company_ribbon.is_visible_in_tree():
				for cid_r in cockpit_hud._ribbon_buttons:
					var rb: Button = cockpit_hud._ribbon_buttons[cid_r]
					if rb != null and rb.is_visible_in_tree() and rb.get_global_rect().has_point(mpos):
						_on_ribbon_action(str(cid_r))
						return
	)
	layer.add_child(modal_scrim)
	var all_args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	_dev_studio_cli_enabled = ("--dev" in all_args) or ("--studio" in all_args)
	if "--boss" in all_args:
		boss_mode = true
	settings_panel = SettingsPanel.new()
	layer.add_child(settings_panel)
	settings_panel.sync_from(control_settings)
	settings_panel.visible = false
	workbench_panel = WorkbenchPanel.new()
	layer.add_child(workbench_panel)
	workbench_panel.recipe_chosen.connect(_on_craft_recipe)
	workbench_panel.close_requested.connect(func() -> void: _set_workbench_open(false))
	visitor_panel = VisitorBoardPanel.new()
	layer.add_child(visitor_panel)
	visitor_panel.action_chosen.connect(_on_visitor_action)
	visitor_panel.close_requested.connect(func() -> void: _set_visitor_open(false))
	hub_panel = HubPanel.new()
	layer.add_child(hub_panel)
	hub_panel.action_chosen.connect(_on_hub_action)
	hub_panel.close_requested.connect(func() -> void: _set_hub_open(false))
	cargo_load_panel = CargoLoadPanel.new()
	layer.add_child(cargo_load_panel)
	cargo_load_panel.action_chosen.connect(_on_cargo_load_action)
	cargo_load_panel.close_requested.connect(func() -> void: _set_cargo_load_open(false))
	hangar_panel = HangarPanel.new()
	layer.add_child(hangar_panel)
	hangar_panel.action_chosen.connect(_on_hangar_action)
	hangar_panel.close_requested.connect(func() -> void: _set_hangar_open(false))
	sky_harbour_panel = SkyHarbourPanel.new()
	layer.add_child(sky_harbour_panel)
	sky_harbour_panel.action_chosen.connect(_on_sky_harbour_action)
	sky_harbour_panel.close_requested.connect(func() -> void: _set_sky_harbour_open(false))
	lanternmouth_desk_panel = LanternmouthDeskPanel.new()
	layer.add_child(lanternmouth_desk_panel)
	lanternmouth_desk_panel.action_chosen.connect(_on_lanternmouth_desk_action)
	lanternmouth_desk_panel.close_requested.connect(func() -> void: _set_lanternmouth_desk_open(false))
	timetable_panel = TimetablePanel.new()
	layer.add_child(timetable_panel)
	timetable_panel.action_chosen.connect(_on_timetable_action)
	timetable_panel.close_requested.connect(func() -> void: _set_timetable_open(false))
	map_panel = BayMapPanel.new()
	layer.add_child(map_panel)
	map_panel.pin_chosen.connect(_on_map_pin_chosen)
	map_panel.close_requested.connect(func() -> void: _set_map_open(false))
	pause_panel = PauseMenuPanel.new()
	layer.add_child(pause_panel)
	pause_panel.action_chosen.connect(_on_pause_action)
	pause_panel.close_requested.connect(func() -> void: _set_pause_open(false))
	if cockpit_hud != null and cockpit_hud.company_ribbon != null:
		var ribbon_overlay := Control.new()
		ribbon_overlay.name = "CompanyRibbonOverlay"
		ribbon_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(ribbon_overlay)
		ribbon_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cockpit_hud.remove_child(cockpit_hud.company_ribbon)
		ribbon_overlay.add_child(cockpit_hud.company_ribbon)
	studio_panel = AuthorStudioPanel.new()
	layer.add_child(studio_panel)
	studio_panel.tab_changed.connect(_on_studio_tab_changed)
	studio_panel.kit_selected.connect(func(idx: int) -> void:
		build_idx = clampi(idx, 0, KitCatalog.all_pieces().size() - 1)
		_update_build_ghost()
		_sync_studio_panel()
	)
	studio_panel.stamp_kind_selected.connect(func(k: String) -> void:
		studio_stamp_kind = k
		_update_build_ghost()
		_sync_studio_panel()
	)
	studio_panel.scale_adjusted.connect(func(dw: float, dh: float) -> void:
		studio_scale_w = clampf(studio_scale_w + dw, 0.5, 2.5)
		studio_scale_h = clampf(studio_scale_h + dh, 0.5, 2.5)
		_update_build_ghost()
		_sync_studio_panel()
	)
	studio_panel.action_requested.connect(_on_studio_action)
	studio_panel.close_requested.connect(func() -> void: set_town_author(false))
	cockpit_hud.action_requested.connect(func(code: int) -> void: pending_ui_keys.append(code))
	cockpit_hud.ribbon_action_requested.connect(_on_ribbon_action)
	cockpit_hud.build_piece_selected.connect(func(g_idx: int) -> void:
		build_idx = clampi(g_idx, 0, KitCatalog.all_pieces().size() - 1)
		_refresh_socket_markers()
		_update_build_ghost()
	)
	cockpit_hud.build_page_stepped.connect(func(delta: int) -> void:
		_step_build_page(delta)
	)
	cockpit_hud.build_category_selected.connect(func(cat_id: String) -> void:
		var filt: Array = cockpit_hud.filtered_build_indices(KitCatalog.all_pieces(), cat_id)
		if not filt.is_empty() and not (build_idx in filt):
			build_idx = int(filt[0])
		_refresh_socket_markers()
		_update_build_ghost()
	)
	cockpit_hud.build_milestone_selected.connect(func(kit_id: String) -> void:
		_on_build_milestone_selected(kit_id)
	)
	cockpit_hud.boss_mode_toggled.connect(func() -> void:
		set_boss_mode(not boss_mode)
	)
	settings_panel.settings_changed.connect(_on_controls_changed)
	settings_panel.peaceful_toggled.connect(_on_peaceful_toggled)
	settings_panel.boss_toggled.connect(set_boss_mode)
	settings_panel.close_requested.connect(func() -> void: _set_settings_open(false))

# ------------------------------------------------------------------------------------------------
func _start_session(args: PackedStringArray) -> void:
	save_blocked = false
	_away_from_home = false
	_dist_view_accum = 99.0
	last_save_error = ""
	load_status = "missing"
	lanternmouth.reset_session_state()
	BayEngineering.clear_dynamic_sites()
	BayEngineering.set_live_vehicles_active(true)
	if not no_save:
		if save_path == BaySave.DEFAULT_PATH and not _slot_locked_by_caller:
			use_profile_slots = true
			active_slot = BaySave.read_active_slot()
			save_path = BaySave.slot_path(active_slot)
		else:
			active_slot = BaySave.slot_for_path(save_path)
		load_status = save.load_file(save_path)
		if load_status == "rejected":
			save_blocked = true
		elif load_status == "ok":
			last_saved_msec = Time.get_ticks_msec()
	if load_status != "ok":
		save = BaySave.new()
		save.clock = 150.0
		save.mode = "foot"
		save.foot_pos = FirstLightBay.FOOT_SPAWN
		save.foot_yaw = FirstLightBay.FOOT_SPAWN_YAW
		save.tool_slot = 0
		var moored = Flight.new()
		moored.pos = FirstLightBay.MOORING
		moored.yaw = FirstLightBay.MOORING_YAW
		save.craft = moored.snapshot()
		save.skiff = {"x": FirstLightBay.SKIFF_MOORING.x, "z": FirstLightBay.SKIFF_MOORING.z, "yaw": FirstLightBay.SKIFF_MOORING_YAW}
	clock = save.clock
	sim = Flight.new()
	sim.restore(save.craft)
	if skiff != null and not save.skiff.is_empty():
		skiff.restore(save.skiff)
	_sync_live_vessels_to_save()
	mode = save.mode
	craft_slung_crates.clear()
	for sc_raw in save.slung_crates:
		if sc_raw is Dictionary:
			var sc_copy := (sc_raw as Dictionary).duplicate(true)
			craft_slung_crates.append(sc_copy)
			if wreck_field != null:
				wreck_field.collect_crate(str(sc_copy.get("id", "")))
	if _slung_pod_node != null:
		_slung_pod_node.visible = not craft_slung_crates.is_empty()
	for pile in bay.salvage_nodes:
		pile["charges"] = int(pile["max_charges"]) - int(save.salvage_spent.get(pile["id"], 0))
		bay.sync_salvage_pile(pile)
	for cc in bay.carry_crates:
		if str(cc.get("id", "")) in save.deposited_crates:
			cc["deposited"] = true
			cc["held"] = true
			var cn_n: Node3D = cc.get("node")
			if cn_n != null and is_instance_valid(cn_n):
				cn_n.visible = false
	bay.sync_tide_rack_visuals(save.tide_rack_stock)
	if terrain_stamps != null:
		terrain_stamps.load_from_save(save)
	BayEngineering.sync_frontier_sites(save)
	if bay_builder != null:
		bay_builder.restore_from_save(save.pieces, save)
	if outposts != null:
		outposts.sync_from_save(save)
	if logistics != null:
		logistics.load_from_save(save, bay, bay_builder, outposts, sky_harbour)
		_logistics_summary = logistics.hud_summary()
	if visitors != null:
		visitors.evaluate_tier(save, bay_builder, bay)
		visitors.rebuild_nav_graph(bay, bay_builder, save)
		visitors.sync_residents(save, bay_builder)
		if bay != null and bay.has_method("sync_society_visuals"):
			bay.sync_society_visuals(save, bay_builder, npr)
	if raids != null:
		raids.sync_damage_visuals(bay_builder)
	if bay_ambience != null:
		bay_ambience.rebuild_bay_effects(bay_builder, save)
	if nav_beacons != null:
		nav_beacons.sync_player_outpost_beacons(bay_builder)
	if fleet != null:
		_swap_craft_visual(save.craft_id)
		fleet.rebuild_from_save(save, bay_builder)
	if sky_harbour != null:
		sky_harbour.sync_from_save(save, carrier, bay_builder, fortress)
	if civic != null:
		civic.sync_from_save(save, bay_builder)
		if civic.nav_dirty and visitors != null:
			civic.nav_dirty = false
			visitors.rebuild_nav_graph(bay, bay_builder, save)
	BayEngineering.sync_frontier_sites(save)
	if engineering != null:
		engineering.sync_from_save(save)
	if power_net != null:
		power_net.step(0.0, clock, sky_clock, save, bay_builder)
		_power_summary = power_net.hud_summary()
	if industry != null:
		industry.step(0.0, save, bay_builder, power_net, logistics)
		_industry_summary = industry.hud_summary(save)
	if freight != null:
		freight.ensure_visuals(save, bay_builder)
		freight.step(0.0, save, bay_builder, power_net, logistics, visitors)
		_freight_summary = freight.hud_summary(save)
	if skycars != null:
		skycars.ensure_visuals(save, bay_builder)
		skycars.step(0.0, clock, sky_clock, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null)
		_skycar_summary = skycars.hud_summary(save)
		if visitors != null and not (save.skycar_lines as Array).is_empty():
			visitors.rebuild_nav_graph(bay, bay_builder, save)
			visitors.sync_residents(save, bay_builder, skycars)
	if archipelago_growth != null:
		archipelago_growth.sync_from_save(save)
		_growth_summary = BayArchipelagoGrowth.hud_summary(save, clock)
	if frontier_content != null:
		frontier_content.sync_from_save(save, bay_builder)
	_sync_frontier_visibility()
	if settings_panel != null:
		settings_panel.sync_peaceful(save.peaceful_harbour)
	pilot_walk.set_tool_slot(save.tool_slot)
	if mode == "foot":
		var on_deck_spawn: bool = save.foot_pos.y > 18.0 and carrier.is_on_deck(save.foot_pos)
		var reload_floor: float = _walk_floor_query(save.foot_pos, save.foot_pos.y) if not on_deck_spawn else float(carrier.pos.y) + Leviathan.DECK_OFFSET_Y
		var in_named_precinct: bool = WrensLayout.is_at_wrens_precinct(save.foot_pos) or KilnLayout.is_at_kiln_precinct(save.foot_pos) or RaftLayout.is_at_raft_precinct(save.foot_pos) or AtollReef.is_at_atoll(save.foot_pos)
		var saved_swimming: bool = (not on_deck_spawn) and reload_floor <= -100.0 and (save.foot_pos.y <= 0.15 or (not in_named_precinct and save.foot_pos.y <= 4.5))
		if not on_deck_spawn and not saved_swimming and reload_floor <= -100.0:
			if WrensLayout.is_at_wrens_precinct(save.foot_pos):
				save.foot_pos = WrensLayout.FUNICULAR_TOP if save.foot_pos.y >= 14.0 else WrensLayout.FUNICULAR_BOTTOM
			elif KilnLayout.is_at_kiln_precinct(save.foot_pos):
				if save.foot_pos.y >= 55.0:
					save.foot_pos = KilnLayout.CROWN_LIFT_TOP
				elif save.foot_pos.y >= 8.0:
					save.foot_pos = KilnLayout.CROWN_LIFT_BOT
				else:
					save.foot_pos = KilnLayout.DOCK_STEP_POS
			elif RaftLayout.is_at_raft_precinct(save.foot_pos):
				save.foot_pos = RaftLayout.STEP_ASHORE_POS
			elif AtollReef.is_at_atoll(save.foot_pos):
				save.foot_pos = AtollReef.PIER_STEP_POS
			reload_floor = _walk_floor_query(save.foot_pos, save.foot_pos.y)
		if saved_swimming:
			pilot_walk.enter(save.foot_pos, save.foot_yaw, "water", "Cove Water", save.foot_pos, Vector2(12000.0, 12000.0), PilotWalk.SWIM_SURFACE_Y, sim.pos)
			pilot_walk.enter_swim(save.foot_pos)
		else:
			var kind := "carrier" if on_deck_spawn else "pontoon"
			var spawn_y: float = reload_floor if reload_floor > -100.0 else maxf(save.foot_pos.y, 1.05)
			var sname := "CSS Sovereign Dawn" if on_deck_spawn else _surface_name_at(save.foot_pos)
			pilot_walk.enter(save.foot_pos, save.foot_yaw, kind, sname, save.foot_pos, Vector2(12000.0, 12000.0), spawn_y, sim.pos)
			pilot_walk.pos = Vector3(save.foot_pos.x, spawn_y, save.foot_pos.z)
			pilot_walk.position = pilot_walk.pos
	elif mode == "boat" and skiff != null:
		skiff.seated = true
		skiff.sync_visual(clock, 0.0, sky_clock.golden_at(clock))
		pilot_walk.sync_seated_boat(skiff.seat_anchor.global_transform, 0.0, 0.0)
	if save_blocked:
		flash("Your bay logbook couldn’t be read, so it’s been left untouched. This session won’t save.")
	elif load_status == "missing":
		show_radio("Welcome to First Light Bay. Follow the wharf to the beach for timber and scrap. Build a Shipwright Workbench [B] -> [8] to mill planks, then light a Fuel Dock [9] to draw our first trader.")
	elif load_status == "ok":
		var nav_r = visitors.nav_graph if visitors != null else null
		var brief_lines := BayCivic.return_summary_lines(save, bay_builder, nav_r)
		if not brief_lines.is_empty():
			last_return_brief = " | ".join(brief_lines)
			show_radio("HARBOUR RETURN BRIEF · " + last_return_brief, "tessa", "FIRST LIGHT TIMETABLE")

func flash(message: String) -> void:
	flash_text = message
	flash_time = 5.0

func show_radio(line: String, speaker := "jack", loc := "FIRST LIGHT BAY") -> void:
	if cockpit_hud != null:
		cockpit_hud.show_radio(speaker, line, loc, 9.0)

func _beach_wade_floor(pos: Vector3) -> float:
	var b := FirstLightBay.beach_walk_floor(pos, true)
	if b > -100.0:
		return b
	var a := AtollReef.cay_walk_floor(pos, true)
	if a > -100.0:
		return a
	var lm := LanternmouthTerrain.beach_wade_floor(pos)
	if lm > -100.0:
		return lm
	return Slipway.sunbreak_beach_walk_floor(pos, true)

func _port_orlov_floor_y(pos: Vector3, current_y: float) -> float:
	# Port Orlov western service timber quay (Region.ORLOV_SLIP = (-1180, 0.9, -1380))
	if pos.x >= -1220.8 and pos.x <= -1207.2 and pos.z >= -1410.8 and pos.z <= -1385.2:
		var in_shed := pos.x >= -1220.4 and pos.x <= -1209.6 and pos.z >= -1406.6 and pos.z <= -1397.4
		if not in_shed and (current_y < -500.0 or absf(2.70 - current_y) <= 2.4):
			return 2.70
	return -1000.0

func _bellwater_floor_y(pos: Vector3, current_y: float) -> float:
	if pos.x >= -408.0 and pos.x <= -351.0 and pos.z >= -2495.0 and pos.z <= -2200.0:
		if pos.x >= -394.0 and pos.x <= -358.0 and pos.z >= -2359.0 and pos.z <= -2345.0:
			if current_y < -500.0 or absf(1.59 - current_y) <= 2.2:
				return 1.59
		if pos.x >= -394.0 and pos.x <= -352.0 and pos.z >= -2395.0 and pos.z <= -2387.0:
			if current_y < -500.0 or absf(1.59 - current_y) <= 2.2:
				return 1.59
		if pos.x >= -406.0 and pos.x <= -393.5:
			if current_y < -500.0 or absf(2.57 - current_y) <= 2.2:
				return 2.57
	return -1000.0

func _other_hub_step_ashore(vessel_pos: Vector3) -> Dictionary:
	if vessel_pos.y > 6.5:
		return {}
	# Port Orlov western timber service quay
	var d_orl := Vector2(vessel_pos.x - (-1208.5), vessel_pos.z - (-1392.0)).length()
	if d_orl <= 48.0:
		return {"pos": Vector3(-1208.5, 2.70, -1392.0), "name": "Port Orlov Service Quay", "distance": d_orl}
	# Bellwater low packet piers
	var d_bw_s := Vector2(vessel_pos.x - (-364.0), vessel_pos.z - (-2352.0)).length()
	var d_bw_n := Vector2(vessel_pos.x - (-360.0), vessel_pos.z - (-2391.0)).length()
	if d_bw_s <= 56.0 and d_bw_s <= d_bw_n:
		return {"pos": Vector3(-364.0, 1.59, -2352.0), "name": "Bellwater Packet Pier", "distance": d_bw_s}
	if d_bw_n <= 56.0:
		return {"pos": Vector3(-360.0, 1.59, -2391.0), "name": "Bellwater North Pier", "distance": d_bw_n}
	# Blackwater Cave Airbase interior docks
	if absf(vessel_pos.x - Blackwater.CORRIDOR_X) <= 36.0 and vessel_pos.z >= 2274.0 and vessel_pos.z <= 2472.0:
		var side_x := -761.2 if vessel_pos.x >= Blackwater.CORRIDOR_X else -798.8
		var cz := clampf(vessel_pos.z, 2280.0, 2466.0)
		var d_bwc := Vector2(vessel_pos.x - side_x, vessel_pos.z - cz).length()
		if d_bwc <= 36.0:
			return {"pos": Vector3(side_x, 1.18, cz), "name": "Blackwater Cave Dock", "distance": d_bwc}
	return {}

func _surface_name_at(pos: Vector3) -> String:
	var w_nm := WrensLayout.surface_name(pos)
	if not w_nm.is_empty():
		return w_nm
	var k_nm := KilnLayout.surface_name(pos)
	if not k_nm.is_empty():
		return k_nm
	var r_nm := RaftLayout.surface_name(pos, _far_lantern_has_second_pontoon())
	if not r_nm.is_empty():
		return r_nm
	var a_nm := AtollReef.surface_name(pos)
	if not a_nm.is_empty():
		return a_nm
	var sl_nm := Slipway.surface_name(pos)
	if not sl_nm.is_empty():
		return sl_nm
	if _port_orlov_floor_y(pos, pos.y) > -100.0:
		return "Port Orlov · Service Quay"
	if _bellwater_floor_y(pos, pos.y) > -100.0:
		return "Bellwater · Packet Pier"
	if Blackwater.walkable_cave_floor_y(pos, pos.y) > -100.0:
		return "Blackwater · Cave Dock"
	var fl_nm := FirstLightBay.surface_name(pos)
	if not fl_nm.is_empty():
		return fl_nm
	var lm_nm := LanternmouthTerrain.surface_name(pos)
	if not lm_nm.is_empty():
		return lm_nm
	return "Built Wharf"

func _nearest_swim_haulout(swim_pos: Vector3, reach := 3.8) -> Dictionary:
	var best := {}
	var best_score := 999.0
	var fwd := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
	var radii := [1.25, 2.15, 3.00, reach]
	for ri in radii:
		var rad := float(ri)
		for di in 12:
			var ang := float(di) * (TAU / 12.0) + pilot_walk.yaw
			var dir := Vector3(sin(ang), 0.0, -cos(ang))
			var cand := Vector3(swim_pos.x + dir.x * rad, 1.2, swim_pos.z + dir.z * rad)
			var fy := _walk_floor_query(cand, 1.35)
			if fy < 0.45 or fy > 2.95:
				continue
			# Skip sloping beaches (swimmers wade directly ashore on beaches without a haul-out button)
			if _beach_wade_floor(cand) > -100.0 and absf(fy - _beach_wade_floor(cand)) < 0.15:
				continue
			# Skip raw Lanternmouth sandstone cliffs/shores (swimmers wade onto beaches; built wharves still haul out!)
			if LanternmouthTerrain.is_in_bounds(cand, 0.0) and absf(fy - LanternmouthTerrain.raw_floor_at(cand)) < 0.15:
				continue
			var land_p := Vector3(cand.x, fy, cand.z)
			if shore != null and shore.under_terrain(land_p + Vector3.UP * 0.8):
				continue
			var align_pen := (1.0 - dir.dot(fwd)) * 0.35
			var score := rad + align_pen
			if score < best_score:
				best_score = score
				best = {"pos": land_p, "name": _surface_name_at(land_p), "distance": rad}
		if not best.is_empty():
			break
	return best

func _haul_out_from_swim(haul: Dictionary) -> void:
	if haul.is_empty():
		return
	var dest: Vector3 = haul["pos"]
	var lbl := str(haul.get("name", "Dock"))
	pilot_walk.travel_state = "ground"
	pilot_walk.is_wading = false
	pilot_walk.grounded = true
	pilot_walk.vy = 0.0
	pilot_walk.pos = dest
	pilot_walk.floor_y = dest.y
	pilot_walk.surface_kind = "pontoon"
	pilot_walk.surface_name = lbl
	pilot_walk.position = dest
	pilot_walk.set_tool_slot(pilot_walk.tool_slot)
	audio_cues.sound("mooring")
	flash("Climbed out onto %s." % lbl)

func _walk_floor_query(pos: Vector3, current: float, ignore_carrier := false) -> float:
	if not ignore_carrier and mode == "foot" and pilot_walk != null and pilot_walk.surface_kind == "carrier":
		return carrier.pos.y + Leviathan.DECK_OFFSET_Y
	var f := FirstLightBay.walkable_floor_near(pos, current, true)
	f = maxf(f, BayEngineering.walkable_floor_near(pos, current))
	if terrain_stamps != null:
		f = maxf(f, terrain_stamps.walkable_floor_near(pos, current))
	if bay_builder != null:
		var kf := bay_builder.walkable_floor_y(pos, current)
		if kf > f:
			f = kf
	for s in BayOutposts.SITES:
		var sp: Vector3 = s["pos"]
		if Vector2(pos.x - sp.x, pos.z - sp.z).length() <= 7.8 and absf(sp.y - current) <= 4.5:
			f = maxf(f, sp.y + 0.18)
	if f > -100.0:
		return f
	var wf := WrensLayout.walkable_floor_y(pos, current)
	if wf > -100.0:
		return wf
	var kf_kiln := KilnLayout.walkable_floor_y(pos, current)
	if kf_kiln > -100.0:
		return kf_kiln
	var rf_raft := RaftLayout.walkable_floor_y(pos, current, _far_lantern_has_second_pontoon())
	if rf_raft > -100.0:
		return rf_raft
	var af_atoll := AtollReef.walkable_floor_y(pos, current, true)
	if af_atoll > -100.0:
		return af_atoll
	var slip := Slipway.walkable_floor_near(pos, current, true)
	if slip > -100.0:
		return slip
	var orl := _port_orlov_floor_y(pos, current)
	if orl > -100.0:
		return orl
	var bwl := _bellwater_floor_y(pos, current)
	if bwl > -100.0:
		return bwl
	var lm_f := LanternmouthTerrain.walkable_floor_y(pos, current, true)
	if lm_f > -100.0:
		return lm_f
	return Blackwater.walkable_cave_floor_y(pos, current)

func _far_lantern_has_second_pontoon() -> bool:
	if save == null:
		return false
	return bool((save.hub_states.get("far_lantern", {}) as Dictionary).get("second_pontoon", false))

## Any walkable surface the aviator can stand on (beach, wharf, built kit decks, lookout deck, outposts, carrier deck, Wren's Grotto, Jack's, cave docks).
func walkable_at(pos: Vector3) -> bool:
	if mode == "foot" and pilot_walk != null and pilot_walk.surface_kind == "carrier":
		return carrier.walkable_on_deck(pos)
	if _walk_floor_query(pos, pos.y) > -100.0:
		return true
	if bay_builder != null and bay_builder.has_walkable_at(pos):
		return true
	return false

func _on_wrens_sea_pier() -> bool:
	if pilot_walk == null:
		return false
	var p: Vector3 = pilot_walk.pos
	return absf(p.y - WrensLayout.QUAY_Y) <= 2.5 and p.x >= 100.5 and p.x <= 125.5 and p.z >= -351.0 and p.z <= -342.0

func _on_kiln_lower_pier() -> bool:
	if pilot_walk == null:
		return false
	return KilnLayout.on_kiln_lower_pier(pilot_walk.pos)

func _on_raft_lower_edge(vessel_pos := Vector3(99999.0, 0.0, 99999.0)) -> bool:
	if pilot_walk == null:
		return false
	return RaftLayout.on_raft_lower_edge(pilot_walk.pos, vessel_pos)

func _on_atoll_pier() -> bool:
	if pilot_walk == null:
		return false
	return AtollReef.on_atoll_pier(pilot_walk.pos)

func near_craft() -> bool:
	if mode != "foot":
		return false
	if pilot_walk.pos.distance_to(sim.pos) <= BOARD_RANGE:
		return true
	if _on_wrens_sea_pier() and sim.wet and sim.speed <= STEP_ASHORE_SPEED and not WrensLayout.step_ashore_spot(sim.pos, 28.0).is_empty():
		return true
	if _on_kiln_lower_pier() and sim.wet and sim.speed <= STEP_ASHORE_SPEED and not KilnLayout.step_ashore_spot(sim.pos, 36.0).is_empty():
		return true
	if _on_raft_lower_edge(sim.pos) and sim.wet and sim.speed <= STEP_ASHORE_SPEED and not RaftLayout.step_ashore_spot(sim.pos, 36.0).is_empty():
		return true
	if _on_atoll_pier() and sim.wet and sim.speed <= STEP_ASHORE_SPEED and not AtollReef.step_ashore_spot(sim.pos, 54.0).is_empty():
		return true
	if sim.wet and sim.speed <= STEP_ASHORE_SPEED:
		var oh_c := _other_hub_step_ashore(sim.pos)
		if not oh_c.is_empty() and Vector2(pilot_walk.pos.x - (oh_c["pos"] as Vector3).x, pilot_walk.pos.z - (oh_c["pos"] as Vector3).z).length() <= 26.0:
			return true
		var rem_c := BayEngineering.step_ashore_spot(sim.pos, 46.0)
		if not rem_c.is_empty():
			var rc_p: Vector3 = rem_c["pos"]
			if Vector2(pilot_walk.pos.x - rc_p.x, pilot_walk.pos.z - rc_p.z).length() <= 26.0 and absf(pilot_walk.pos.y - rc_p.y) <= 4.5:
				return true
		var lm_c := LanternmouthTerrain.step_ashore_spot(sim.pos, 52.0)
		if not lm_c.is_empty():
			var lmc_p: Vector3 = lm_c["pos"]
			if Vector2(pilot_walk.pos.x - lmc_p.x, pilot_walk.pos.z - lmc_p.z).length() <= 32.0 and absf(pilot_walk.pos.y - lmc_p.y) <= 5.0:
				return true
	return false

func near_skiff() -> bool:
	if mode != "foot" or skiff == null:
		return false
	if pilot_walk.pos.distance_to(skiff.pos) <= SKIFF_BOARD_RANGE:
		return true
	if _on_wrens_sea_pier() and not WrensLayout.step_ashore_spot(skiff.pos, 28.0).is_empty():
		return true
	if _on_kiln_lower_pier() and not KilnLayout.step_ashore_spot(skiff.pos, 36.0).is_empty():
		return true
	if _on_raft_lower_edge(skiff.pos) and not RaftLayout.step_ashore_spot(skiff.pos, 36.0).is_empty():
		return true
	if _on_atoll_pier() and not AtollReef.step_ashore_spot(skiff.pos, 54.0).is_empty():
		return true
	var rem_sk := BayEngineering.step_ashore_spot(skiff.pos, 46.0)
	if not rem_sk.is_empty():
		var rs_p: Vector3 = rem_sk["pos"]
		if Vector2(pilot_walk.pos.x - rs_p.x, pilot_walk.pos.z - rs_p.z).length() <= 26.0 and absf(pilot_walk.pos.y - rs_p.y) <= 4.5:
			return true
	var oh_s := _other_hub_step_ashore(skiff.pos)
	if not oh_s.is_empty() and Vector2(pilot_walk.pos.x - (oh_s["pos"] as Vector3).x, pilot_walk.pos.z - (oh_s["pos"] as Vector3).z).length() <= 26.0:
		return true
	var lm_s := LanternmouthTerrain.step_ashore_spot(skiff.pos, 52.0)
	if not lm_s.is_empty():
		var lms_p: Vector3 = lm_s["pos"]
		if Vector2(pilot_walk.pos.x - lms_p.x, pilot_walk.pos.z - lms_p.z).length() <= 32.0 and absf(pilot_walk.pos.y - lms_p.y) <= 5.0:
			return true
	return false

func boat_near_craft() -> bool:
	return mode == "boat" and skiff != null and skiff.pos.distance_to(sim.pos) <= BOARD_RANGE

func _built_step_ashore(pos: Vector3, reach := 16.0) -> Dictionary:
	if bay_builder == null:
		return {}
	var near_fl := Vector2(pos.x - FirstLightBay.CENTER.x, pos.z - FirstLightBay.CENTER.z).length() <= 145.0
	var near_lm := LanternmouthTerrain.is_in_bounds(pos, 60.0)
	if not near_fl and not near_lm:
		return {}
	var best := {}
	var best_d := reach
	for rec in bay_builder.placed:
		if str(rec.get("state", "complete")) != "complete":
			continue
		var kp: Resource = KitCatalog.get_piece(str(rec["kit_id"]))
		if kp == null or kp.walkable_half.x <= 0.1 or kp.walkable_half.y <= 0.1:
			continue
		if not (kp.has_tag("dock") or kp.has_tag("hangar") or kp.has_tag("fuel") or kp.has_tag("walkway")):
			continue
		var p: Vector3 = rec["pos"]
		if p.y > 3.2:
			continue
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = {"pos": Vector3(p.x, p.y + float(kp.walkable_top_y), p.z), "name": str(kp.display_name), "distance": d}
	return best

func can_step_ashore() -> bool:
	if mode != "craft":
		return false
	if sim.on_deck and sim.speed <= DECK_ASHORE_SPEED:
		return carrier.is_on_deck(sim.pos) or WrensLayout.is_on_crown_strip(sim.pos) or KilnLayout.is_on_crown_strip(sim.pos)
	if not sim.wet or sim.speed > STEP_ASHORE_SPEED:
		return false
	return not FirstLightBay.nearest_step_ashore(sim.pos, BOARD_RANGE).is_empty() \
		or not _built_step_ashore(sim.pos, BOARD_RANGE).is_empty() \
		or not WrensLayout.step_ashore_spot(sim.pos, 28.0).is_empty() \
		or not KilnLayout.step_ashore_spot(sim.pos, 36.0).is_empty() \
		or not RaftLayout.step_ashore_spot(sim.pos, 36.0).is_empty() \
		or not AtollReef.step_ashore_spot(sim.pos, 54.0).is_empty() \
		or not BayEngineering.step_ashore_spot(sim.pos, 46.0).is_empty() \
		or not LanternmouthTerrain.step_ashore_spot(sim.pos, 52.0).is_empty() \
		or not _other_hub_step_ashore(sim.pos).is_empty() \
		or _jacks_step_point().length() > 0.0

func _jacks_step_point(from_pos := Vector3.INF) -> Vector3:
	var p: Vector3 = sim.pos if from_pos == Vector3.INF else from_pos
	var d := Vector2(p.x - (-9.0), p.z - 6.0).length()
	return Vector3(-9.0, 0.98, clampf(p.z, -3.0, 14.8)) if d <= 24.0 else Vector3.ZERO

func board() -> bool:
	if mode == "boat" and boat_near_craft():
		return board_from_boat()
	if not near_craft():
		return false
	if build_mode:
		set_build_mode(false)
	mode = "craft"
	if skiff != null:
		skiff.seated = false
	if pilot_walk.surface_kind == "carrier" or WrensLayout.is_on_crown_strip(sim.pos) or KilnLayout.is_on_crown_strip(sim.pos):
		sim.on_deck = true
	pilot_walk.exit()
	audio_cues.sound("prop")
	flash("Aboard the %s. W throttle, ↑/↓ pitch, A/D turn. Land on a cove or the carrier deck, then press E to step out." % active_craft_name())
	_save_now()
	return true

func board_skiff() -> bool:
	if not near_skiff():
		return false
	if build_mode:
		set_build_mode(false)
	if pilot_walk.is_carrying():
		_drop_held_crate()
	mode = "boat"
	pilot_walk.travel_state = "ground"
	pilot_walk.active = false
	pilot_walk.visible = true
	skiff.seated = true
	skiff.sync_visual(clock, 0.0, sky_clock.golden_at(clock))
	pilot_walk.sync_seated_boat(skiff.seat_anchor.global_transform, 0.0, 0.0)
	audio_cues.sound("mooring")
	flash("Aboard the %s. W/S motor, A/D steer, Shift surge, E step ashore or board %s." % [SKIFF_NAME, active_craft_name()])
	_save_now()
	return true

func board_from_boat() -> bool:
	if not boat_near_craft():
		return false
	skiff.seated = false
	skiff.speed = 0.0
	mode = "craft"
	pilot_walk.exit()
	audio_cues.sound("prop")
	flash("Stepped from %s straight aboard the %s!" % [SKIFF_NAME, active_craft_name()])
	_save_now()
	return true

func step_ashore_from_boat() -> bool:
	if mode != "boat" or skiff == null:
		return false
	var spot := FirstLightBay.nearest_step_ashore(skiff.pos, 11.0)
	var bspot := _built_step_ashore(skiff.pos, 14.0)
	if not bspot.is_empty() and (spot.is_empty() or float(bspot.get("distance", 999.0)) < float(spot.get("distance", 999.0))):
		spot = bspot
	if spot.is_empty():
		spot = WrensLayout.step_ashore_spot(skiff.pos, 28.0)
	if spot.is_empty():
		spot = KilnLayout.step_ashore_spot(skiff.pos, 36.0)
	if spot.is_empty():
		spot = RaftLayout.step_ashore_spot(skiff.pos, 36.0)
	if spot.is_empty():
		spot = AtollReef.step_ashore_spot(skiff.pos, 54.0)
	if spot.is_empty():
		spot = BayEngineering.step_ashore_spot(skiff.pos, 46.0)
	if spot.is_empty():
		spot = LanternmouthTerrain.step_ashore_spot(skiff.pos, 52.0)
	if spot.is_empty():
		spot = _other_hub_step_ashore(skiff.pos)
	var jp := _jacks_step_point(skiff.pos)
	var dest := Vector3.ZERO
	var label := ""
	if not spot.is_empty():
		dest = spot["pos"]
		label = str(spot["name"])
	elif jp.length() > 0.0:
		dest = jp
		label = "Barnacle Jack’s Yard"
	skiff.seated = false
	skiff.speed = 0.0
	mode = "foot"
	if dest != Vector3.ZERO:
		var face := atan2(skiff.pos.x - dest.x, -(skiff.pos.z - dest.z)) + PI
		pilot_walk.enter(dest, face, "pontoon", label, dest, Vector2(12000.0, 12000.0), dest.y, sim.pos)
		audio_cues.sound("mooring")
		flash("Stepped ashore at %s." % label)
		_maybe_show_return_brief(dest)
	else:
		var splash_p := skiff.pos + Vector3(cos(skiff.yaw), 0.0, sin(skiff.yaw)) * 2.2
		pilot_walk.enter(splash_p, skiff.yaw, "water", "Cove Water", splash_p, Vector2(12000.0, 12000.0), -0.35, sim.pos)
		pilot_walk.enter_swim(splash_p)
		audio_cues.sound("smooth_splash")
		flash("Slipped into Cove Water for a swim.")
	_save_now()
	return true

func step_ashore() -> bool:
	if mode == "boat":
		if boat_near_craft():
			return board_from_boat()
		return step_ashore_from_boat()
	if not can_step_ashore():
		if mode == "craft" and sim.on_deck and sim.speed > DECK_ASHORE_SPEED:
			flash("Brake below %d km/h on deck to step out." % roundi(DECK_ASHORE_SPEED * 3.6))
		elif mode == "craft" and sim.wet and sim.speed > STEP_ASHORE_SPEED:
			flash("Slow down below %d km/h to step ashore." % roundi(STEP_ASHORE_SPEED * 3.6))
		elif mode == "craft" and sim.wet:
			flash("Taxi alongside a dock or beach to step ashore.")
		return false
	if sim.on_deck and carrier.is_on_deck(sim.pos):
		var deck_y: float = carrier.pos.y + Leviathan.DECK_OFFSET_Y
		var right := Vector3(cos(sim.yaw), 0.0, sin(sim.yaw))
		var deck_dest: Vector3 = sim.pos + right * 4.2
		deck_dest.y = deck_y
		if not carrier.is_on_deck(deck_dest):
			deck_dest = sim.pos - right * 4.2
			deck_dest.y = deck_y
		if not carrier.is_on_deck(deck_dest):
			deck_dest = carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, clampf(carrier.world_to_local(sim.pos).z, -Leviathan.DECK_HALF_LEN + 3.0, Leviathan.DECK_HALF_LEN - 3.0)))
			deck_dest.y = deck_y
		sim.throttle = 0.0
		sim.speed = 0.0
		mode = "foot"
		pilot_walk.enter(deck_dest, sim.yaw, "carrier", "CSS Sovereign Dawn Deck", deck_dest, Vector2(12000.0, 12000.0), deck_y, sim.pos)
		audio_cues.sound("mooring")
		flash("Stepped onto moving CSS Sovereign Dawn flight deck (%d km/h cruise). Press E by %s to re-board." % [roundi(carrier.speed * 3.6), active_craft_name()])
		_save_now()
		return true
	if sim.on_deck and WrensLayout.is_on_crown_strip(sim.pos):
		var right_c := Vector3(cos(sim.yaw), 0.0, sin(sim.yaw))
		var strip_dest := Vector3(
			clampf(sim.pos.x + right_c.x * 3.8, WrensLayout.CROWN_STRIP_CENTER.x - WrensLayout.CROWN_STRIP_HALF.x + 2.0, WrensLayout.CROWN_STRIP_CENTER.x + WrensLayout.CROWN_STRIP_HALF.x - 2.0),
			WrensLayout.CROWN_Y,
			clampf(sim.pos.z + right_c.z * 3.8, WrensLayout.CROWN_STRIP_CENTER.z - WrensLayout.CROWN_STRIP_HALF.y + 2.0, WrensLayout.CROWN_STRIP_CENTER.z + WrensLayout.CROWN_STRIP_HALF.y - 2.0)
		)
		sim.throttle = 0.0
		sim.speed = 0.0
		mode = "foot"
		pilot_walk.enter(strip_dest, sim.yaw, "pontoon", "Wren's Crown Airstrip", strip_dest, Vector2(12000.0, 12000.0), WrensLayout.CROWN_Y, sim.pos)
		var whs_c: Dictionary = NeighbourHubs.ensure_hub_state(save, "wrens")
		whs_c["crown_walked"] = true
		audio_cues.sound("mooring")
		flash("Stepped onto Wren's Crown Airstrip. Follow the Crown Viewpoint stairs east to Sora's High Loom Door!")
		_save_now()
		return true
	if sim.on_deck and KilnLayout.is_on_crown_strip(sim.pos):
		var right_k := Vector3(cos(sim.yaw), 0.0, sin(sim.yaw))
		var kstrip_dest := Vector3(
			clampf(sim.pos.x + right_k.x * 3.8, KilnLayout.CROWN_STRIP_CENTER.x - KilnLayout.CROWN_STRIP_HALF.x + 2.0, KilnLayout.CROWN_STRIP_CENTER.x + KilnLayout.CROWN_STRIP_HALF.x - 2.0),
			KilnLayout.CROWN_Y,
			clampf(sim.pos.z + right_k.z * 3.8, KilnLayout.CROWN_STRIP_CENTER.z - KilnLayout.CROWN_STRIP_HALF.y + 2.0, KilnLayout.CROWN_STRIP_CENTER.z + KilnLayout.CROWN_STRIP_HALF.y - 2.0)
		)
		sim.throttle = 0.0
		sim.speed = 0.0
		mode = "foot"
		pilot_walk.enter(kstrip_dest, sim.yaw, "pontoon", "Kiln Crown Airfield", kstrip_dest, Vector2(12000.0, 12000.0), KilnLayout.CROWN_Y, sim.pos)
		audio_cues.sound("mooring")
		flash("Stepped onto Kiln Crown Airfield. Walk south along the Rim Promenade to Kiln Crown Lift [Z] down to Ada's Works!")
		_save_now()
		return true
	var spot := FirstLightBay.nearest_step_ashore(sim.pos, BOARD_RANGE)
	var built_c := _built_step_ashore(sim.pos, BOARD_RANGE)
	if not built_c.is_empty() and (spot.is_empty() or float(built_c["distance"]) < float(spot["distance"])):
		spot = built_c
	if spot.is_empty():
		spot = WrensLayout.step_ashore_spot(sim.pos, 28.0)
	if spot.is_empty():
		spot = KilnLayout.step_ashore_spot(sim.pos, 36.0)
	if spot.is_empty():
		spot = RaftLayout.step_ashore_spot(sim.pos, 36.0)
	if spot.is_empty():
		spot = AtollReef.step_ashore_spot(sim.pos, 54.0)
	if spot.is_empty():
		spot = BayEngineering.step_ashore_spot(sim.pos, 46.0)
	if spot.is_empty():
		spot = LanternmouthTerrain.step_ashore_spot(sim.pos, 52.0)
	if spot.is_empty():
		spot = _other_hub_step_ashore(sim.pos)
	var dest: Vector3 = spot["pos"] if not spot.is_empty() else _jacks_step_point()
	var label: String = str(spot.get("name", "Barnacle Jack’s Yard"))
	sim.throttle = 0.0
	sim.speed = 0.0
	mode = "foot"
	var face := atan2(sim.pos.x - dest.x, -(sim.pos.z - dest.z)) + PI
	pilot_walk.enter(dest, face, "pontoon", label, dest, Vector2(12000.0, 12000.0), dest.y, sim.pos)
	audio_cues.sound("mooring")
	flash("Stepped ashore at %s." % label)
	_maybe_show_return_brief(dest)
	_save_now()
	return true

func _maybe_show_return_brief(land_pos: Vector3) -> void:
	if not _away_from_home or save == null:
		return
	if Vector2(land_pos.x - FirstLightBay.CENTER.x, land_pos.z - FirstLightBay.CENTER.z).length() > 140.0:
		return
	_away_from_home = false
	var nav_r = visitors.nav_graph if visitors != null else null
	var brief_lines := BayCivic.return_summary_lines(save, bay_builder, nav_r)
	if not brief_lines.is_empty():
		last_return_brief = " | ".join(brief_lines)
		show_radio("HARBOUR RETURN BRIEF · " + last_return_brief, "tessa", "FIRST LIGHT TIMETABLE")

func _sync_modal_chrome() -> void:
	var any_open := _any_modal_open()
	if modal_scrim != null:
		modal_scrim.visible = any_open and not pause_open
	if cockpit_hud != null:
		cockpit_hud.set_board_open(any_open)
	_refresh_company_ribbon()

func _pin_hub_by_id(hub_id: String) -> String:
	if hubs == null or hub_id.is_empty():
		return ""
	for i in NeighbourHubs.HUBS.size():
		var h: Dictionary = NeighbourHubs.HUBS[i]
		if str(h.get("id", "")) == hub_id:
			compass_pin_custom = false
			hubs.compass_idx = i + 1
			return str(h.get("name", hub_id))
	return ""

func _focus_build_kit_id(kit_id: String, open_build := true) -> bool:
	var idx := KitCatalog.index_of(kit_id)
	if idx < 0:
		return false
	if open_build and mode == "foot" and not build_mode:
		set_build_mode(true)
	build_idx = idx
	if cockpit_hud != null and cockpit_hud.build_category != "all" and not CockpitHud.piece_matches_category(KitCatalog.get_piece(kit_id), cockpit_hud.build_category):
		cockpit_hud.set_build_category("all")
	_refresh_socket_markers()
	_update_build_ghost()
	_update_hud(0.0)
	return true

func _active_milestone_build_spec() -> Dictionary:
	if bay_builder == null or save == null or town_author:
		return {}
	if bay_builder.count_with_tag("workbench") == 0:
		return {"kit_id": "workbench_shed", "short": "Workbench"}
	if bay_builder.count_with_tag("fuel") == 0:
		return {"kit_id": "fuel_pump_dock", "short": "Fuel Dock"}
	if save.tier in ["derelict_cove", "fishing_slip"] and bay_builder.count_with_tag("bunk") == 0 and bay_builder.count_with_tag("tavern") == 0:
		return {"kit_id": "crew_bunkhouse", "short": "Bunkhouse"}
	if bay_builder.count_with_tag("hangar") == 0:
		return {"kit_id": "hangar_slip", "short": "Twin Hangar"}
	if bay_builder.count_with_tag("warehouse") == 0 and bay_builder.count_with_tag("market") == 0:
		if ("market_hall" in save.unlocked_blueprints) and not ("warehouse_depot" in save.unlocked_blueprints):
			return {"kit_id": "market_hall", "short": "Market Hall"}
		return {"kit_id": "warehouse_depot", "short": "Warehouse"}
	if save.tier == "trading_port" and bay_builder.count_with_tag("market") == 0 and ("market_hall" in save.unlocked_blueprints):
		return {"kit_id": "market_hall", "short": "Market Hall"}
	if sky_harbour != null and not sky_harbour.has_mast(bay_builder):
		return {"kit_id": "airship_mast", "short": "Sky Mast"}
	return {}

func _on_build_milestone_selected(kit_id: String) -> void:
	var kp := KitCatalog.get_piece(kit_id)
	if kp == null:
		return
	_focus_build_kit_id(kit_id, true)
	var is_locked := (not town_author) and (not boss_mode) and bool(kp.requires_blueprint) and not (kit_id in save.unlocked_blueprints)
	if is_locked:
		var v_hid := KitCatalog.blueprint_vendor_hub_id(kit_id)
		var v_name := _pin_hub_by_id(v_hid)
		var pin_note := " [Compass -> %s]" % v_name if not v_name.is_empty() else ""
		flash("%s requires blueprint — buy at %s%s ( trade [F] -> [3] )." % [str(kp.display_name), KitCatalog.blueprint_source_label(kit_id), pin_note])
		audio_cues.sound("radio_click")
	elif boss_mode:
		flash("★ BOSS MODE · Selected %s (FREE) — snap to water/wharf & LMB/[F] Place!" % str(kp.display_name))
		audio_cues.sound("radio_click")
	else:
		var mg_m := KitCatalog.missing_materials_guide(kp, save.resources)
		if not bool(mg_m["ready"]):
			flash("Selected %s — Missing %s · %s (or [F8] Boss Mode)." % [str(kp.display_name), str(mg_m["missing_short"]), str(mg_m["first_how"])])
		else:
			flash("Selected %s (%s) — snap to water/wharf & LMB/[F] Place or [V] Stake Site." % [str(kp.display_name), str(kp.cost_text())])
		audio_cues.sound("radio_click")

func set_boss_mode(enabled: bool) -> void:
	boss_mode = enabled
	if settings_panel != null:
		settings_panel.sync_boss(boss_mode)
	if pause_open:
		_sync_pause_panel()
	if build_mode:
		_update_build_ghost()
	_refresh_company_ribbon()
	_update_hud(0.0)
	if audio_cues != null:
		audio_cues.sound("gate_chime" if boss_mode else "radio_click")
	if boss_mode:
		flash("★ BOSS MODE ON [F8] — Free Build & All Blueprints active! (Open [Esc] Pause Menu -> 'Boss Supply Crate' for +24 Stock & +200 Scrip.)")
	else:
		flash("Boss Mode OFF — standard material costs & blueprint progression active.")

func grant_boss_supplies() -> void:
	if save == null:
		return
	boss_mode = true
	for rk in [
		"driftwood", "scrap", "brass", "planks", "rope", "fittings",
		"caldera_silk", "volcanic_ore", "hemp_fibre", "ingot_metal",
		"gears", "shafts", "reinforced_cable", "coal_coke",
	]:
		save.resources[rk] = maxi(int(save.resources.get(rk, 0)), 24)
	save.cable_spools = maxi(int(save.cable_spools), 12)
	save.fuel_drums = maxi(int(save.fuel_drums), 8)
	for bp_id in [
		"tavern_hall", "crew_bunkhouse", "warehouse_depot", "hangar_slip",
		"market_hall", "outpost_beacon", "airship_mast", "covered_pier",
	]:
		if not (bp_id in save.unlocked_blueprints):
			save.unlocked_blueprints.append(bp_id)
	save.scrip += 200
	save.trade_income += 200
	save.receipts_compacted_gross += 200
	if logistics != null:
		logistics.sync_stockpiles(save)
	if settings_panel != null:
		settings_panel.sync_boss(boss_mode)
	if build_mode:
		_update_build_ghost()
	_refresh_company_ribbon()
	_update_hud(0.0)
	_save_now()
	if pause_open:
		_sync_pause_panel()
	if audio_cues != null:
		audio_cues.sound("gate_chime")
	flash("★ Boss Supply Crate delivered! +24 All Materials, +12 Spools, +8 Fuel, All Blueprints & +200 Scrip.")

func _refresh_company_ribbon() -> void:
	if cockpit_hud == null or control_settings == null:
		return
	var in_home_rib := mode == "foot" and pilot_walk != null and Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length() <= 145.0
	var has_hangar_rib := bay_builder != null and bay_builder.count_with_tag("hangar") >= 1
	var hangar_bp_rib := save != null and (boss_mode or ("hangar_slip" in save.unlocked_blueprints)) and not has_hangar_rib
	var has_mast_rib := sky_harbour != null and sky_harbour.has_mast(bay_builder)
	var mast_bp_rib := save != null and (boss_mode or ("airship_mast" in save.unlocked_blueprints)) and not has_mast_rib
	var act_rib := "menu" if pause_open else ("chart" if map_open else ("cargo" if cargo_load_open else ("harbour" if visitor_open else ("civic" if timetable_open else ("fleet" if hangar_open else ("sky" if sky_harbour_open else ("build" if build_mode else "")))))))
	cockpit_hud.update_company_ribbon({
		"active": act_rib,
		"k_chart": ControlSettings.key_label(control_settings.key_for("chart_table")),
		"k_cargo": ControlSettings.key_label(control_settings.key_for("cargo_ledger")),
		"k_civic": ControlSettings.key_label(control_settings.key_for("timetable")),
		"can_build": mode == "foot",
		"tip_build": "Construction & Mechanical Kit [%s]" % ControlSettings.key_label(control_settings.key_for("build_mode")) if mode == "foot" else "Step ashore [E] to enter Build Mode",
		"can_harbour": in_home_rib,
		"tip_harbour": "Visitor Trade & Crew Board [%s]" % ControlSettings.key_label(control_settings.key_for("visitor_board")) if in_home_rib else "Step ashore at First Light Wharf to open Visitor Board",
		"has_hangar": has_hangar_rib,
		"hangar_bp_ready": hangar_bp_rib,
		"can_fleet": has_hangar_rib and in_home_rib,
		"tip_fleet": "Fleet Hangar & AI Pilots [%s]" % ControlSettings.key_label(control_settings.key_for("fleet_hangar")) if (has_hangar_rib and in_home_rib) else ("Step ashore at First Light Twin Hangar" if has_hangar_rib else ("Hangar Plans Owned! Click to build Twin Seaplane Hangar [B]" if hangar_bp_rib else "Locked — Buy Hangar Plans at Wren's Grotto (20 scrip) & build Twin Seaplane Hangar")),
		"has_mast": has_mast_rib,
		"mast_bp_ready": mast_bp_rib,
		"can_sky": _can_open_sky_harbour(),
		"tip_sky": "Sky Harbour Mast & Sovereign Dawn [%s]" % ControlSettings.key_label(control_settings.key_for("sky_harbour")) if _can_open_sky_harbour() else ("Stand near Airship Mooring Mast or aboard Sovereign Dawn" if has_mast_rib else ("Sky Mast Charter Owned! Click to build Airship Mooring Mast [B]" if mast_bp_rib else "Locked — Buy Sky Mast Charter at Kiln Bay (24 scrip) & build Airship Mooring Mast")),
	})

func _close_all_modals() -> void:
	if pause_open:
		_set_pause_open(false)
	if settings_open:
		_set_settings_open(false)
	if workbench_open:
		_set_workbench_open(false)
	if visitor_open:
		_set_visitor_open(false)
	if hub_open:
		_set_hub_open(false)
	if cargo_load_open:
		_set_cargo_load_open(false)
	if hangar_open:
		_set_hangar_open(false)
	if sky_harbour_open:
		_set_sky_harbour_open(false)
	if lanternmouth_desk_open:
		_set_lanternmouth_desk_open(false)
	if timetable_open:
		_set_timetable_open(false)
	if map_open:
		_set_map_open(false)

func _on_ribbon_action(cmd_id: String) -> void:
	match cmd_id:
		"menu":
			if pause_open:
				_set_pause_open(false)
			else:
				_close_all_modals()
				_set_pause_open(true)
		"chart":
			if map_open:
				_set_map_open(false)
			else:
				_close_all_modals()
				_set_map_open(true)
		"cargo":
			if cargo_load_open:
				_set_cargo_load_open(false)
			else:
				_close_all_modals()
				_set_cargo_load_open(true)
		"build":
			_close_all_modals()
			if mode != "foot":
				flash("Step ashore on foot [E] to enter Construction & Mechanical Kit Mode [B].")
				audio_cues.sound("radio_click")
			else:
				set_build_mode(not build_mode)
		"harbour":
			if visitor_open:
				_set_visitor_open(false)
			else:
				_close_all_modals()
				var in_home_r := pilot_walk != null and Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length() <= 145.0
				if mode != "foot" or not in_home_r:
					flash("Step ashore at First Light Wharf to open the home Visitor Trade & Crew Board [T].")
					audio_cues.sound("radio_click")
				else:
					_set_visitor_open(true)
		"civic":
			if timetable_open:
				_set_timetable_open(false)
			else:
				_close_all_modals()
				_set_timetable_open(true)
		"fleet":
			if hangar_open:
				_set_hangar_open(false)
			else:
				_close_all_modals()
				var has_h := bay_builder != null and bay_builder.count_with_tag("hangar") >= 1
				var at_fl_h := pilot_walk != null and Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length() <= 145.0
				if not has_h:
					if save != null and (boss_mode or ("hangar_slip" in save.unlocked_blueprints)):
						if mode == "foot" and at_fl_h:
							_focus_build_kit_id("hangar_slip", true)
							if boss_mode:
								flash("★ BOSS MODE · Twin Seaplane Hangar selected (FREE)! Snap to water/wharf & LMB/[F] Place.")
							else:
								var mg_hf := KitCatalog.missing_materials_guide(KitCatalog.get_piece("hangar_slip"), save.resources)
								if not bool(mg_hf["ready"]):
									flash("Twin Hangar needs %s · %s (or [F8] Boss Mode)." % [str(mg_hf["missing_short"]), str(mg_hf["first_how"])])
								else:
									flash("Twin Seaplane Hangar plans unlocked! Snap ghost to water/wharf & LMB/[F] Place or [V] Stake Site.")
						else:
							flash("Twin Seaplane Hangar plans unlocked! Step ashore at First Light Bay [E] and press [B] -> ★ Twin Hangar to build it.")
					else:
						_pin_hub_by_id("wrens")
						flash("Fleet Hangar locked — buy Hangar Plans at Wren's Grotto (20 scrip) [Compass Pinned] & build Twin Seaplane Hangar.")
					audio_cues.sound("radio_click")
				elif mode != "foot" or not at_fl_h:
					flash("Step ashore at First Light Twin Seaplane Hangar to open Fleet Hangar [G].")
					audio_cues.sound("radio_click")
				else:
					_set_hangar_open(true)
		"sky":
			if sky_harbour_open:
				_set_sky_harbour_open(false)
			else:
				_close_all_modals()
				var has_m := sky_harbour != null and sky_harbour.has_mast(bay_builder)
				if not has_m:
					if save != null and (boss_mode or ("airship_mast" in save.unlocked_blueprints)):
						var can_build_sky := mode == "foot" and pilot_walk != null and bay_builder != null and bay_builder.is_in_buildable_zone(pilot_walk.pos, save)
						if can_build_sky:
							_focus_build_kit_id("airship_mast", true)
							flash("★ BOSS MODE · Airship Mooring Mast selected (FREE)!" if boss_mode else "Airship Sky Mast Charter unlocked! Place or stake Airship Mooring Mast [LMB/F or V] to open Sky Harbour [K].")
						else:
							flash("Airship Sky Mast Charter unlocked! Step ashore at First Light Bay or a claimed Frontier Harbour and press [B] -> ★ Sky Mast to build it.")
					else:
						_pin_hub_by_id("kiln")
						flash("Sky Harbour locked — buy Sky Mast Charter at Kiln Bay (24 scrip) [Compass Pinned] & build Airship Mooring Mast.")
					audio_cues.sound("radio_click")
				elif not _can_open_sky_harbour():
					flash("Approach an Airship Mooring Mast or step aboard CSS Sovereign Dawn to open Sky Harbour [K].")
					audio_cues.sound("radio_click")
				else:
					_set_sky_harbour_open(true)

func _set_settings_open(opened: bool) -> void:
	_reset_build_pointer_state()
	settings_open = opened
	settings_panel.visible = opened
	if opened:
		settings_panel.sync_from(control_settings)
		settings_panel.sync_peaceful(save.peaceful_harbour)
		settings_panel.sync_boss(boss_mode)
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _on_peaceful_toggled(enabled: bool) -> void:
	save.peaceful_harbour = enabled
	if raids != null and enabled:
		raids.clear_active("Peaceful Harbour enabled — Corsair raids disabled.")
	flash("Peaceful Harbour %s." % ("ON (raids disabled)" if enabled else "OFF (raids active)"))
	_save_now()

func _set_workbench_open(opened: bool) -> void:
	_reset_build_pointer_state()
	workbench_open = opened and mode == "foot"
	if workbench_panel != null:
		workbench_panel.visible = workbench_open
		if workbench_open:
			workbench_panel.sync_from(save)
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _set_visitor_open(opened: bool) -> void:
	_reset_build_pointer_state()
	var in_home_bay := Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length() <= 145.0
	visitor_open = opened and mode == "foot" and in_home_bay
	if opened and mode == "foot" and not in_home_bay:
		flash("Return to First Light Wharf to use the home Visitor Board.")
	if visitor_panel != null:
		visitor_panel.visible = visitor_open
		if visitor_open:
			visitor_panel.sync_from(save, visitors, bay_builder, clock, sky_clock.forecast_at(clock))
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _set_hub_open(opened: bool, hub := {}) -> void:
	_reset_build_pointer_state()
	hub_open = opened and not hub.is_empty()
	active_hub_id = str(hub["id"]) if hub_open else ""
	if hub_open and active_hub_id == "wrens":
		var has_h: bool = bay_builder != null and int(bay_builder.count_with_tag("hangar")) >= 1
		var sora_rc := NeighbourHubs.on_wrens_visit(save, has_h, clock)
		if not sora_rc.is_empty():
			show_radio(str(sora_rc["body"]), str(sora_rc["speaker"]), str(sora_rc["title"]))
			_save_now()
	elif hub_open and active_hub_id == "kiln":
		var ada_rc := NeighbourHubs.on_kiln_visit(save, clock)
		if not ada_rc.is_empty():
			show_radio(str(ada_rc["body"]), str(ada_rc["speaker"]), str(ada_rc["title"]))
			_save_now()
	elif hub_open and active_hub_id == "far_lantern":
		var tessa_rc := NeighbourHubs.on_far_lantern_visit(save, clock)
		if not tessa_rc.is_empty():
			show_radio(str(tessa_rc["body"]), str(tessa_rc["speaker"]), str(tessa_rc["title"]))
			_save_now()
	if hub_panel != null:
		hub_panel.visible = hub_open
		if hub_open and visitors != null:
			hub_panel.set_status("Physical custody active: deliver goods physically aboard your vessel. Unload imports at First Light Wharf.")
			hub_panel.sync_from(hub, save, visitors.max_berths(bay_builder), clock, _regional_vehicle(), hubs)
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _loading_edge_vehicle() -> String:
	if mode == "boat":
		return "skiff" if _near_first_light_berth(skiff.pos, 16.0) else ""
	if mode == "craft":
		return "craft" if (sim.wet and sim.speed <= TRADE_DOCK_SPEED and _near_first_light_berth(sim.pos, 22.0)) else ""
	if mode == "foot" and pilot_walk.travel_state == "ground":
		var fl_dist := Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length()
		if fl_dist <= 110.0:
			var west_edge := FirstLightBay.CENTER + Vector3(-1.8, FirstLightBay.DECK_Y, 17.6)
			var east_edge := FirstLightBay.CENTER + Vector3(6.1, FirstLightBay.DECK_Y, 9.6)
			var near_west := Vector2(pilot_walk.pos.x - west_edge.x, pilot_walk.pos.z - west_edge.z).length() <= 6.5
			var near_east := Vector2(pilot_walk.pos.x - east_edge.x, pilot_walk.pos.z - east_edge.z).length() <= 6.5
			var sk_ok: bool = skiff != null and _near_first_light_berth(skiff.pos, 18.0) and (near_skiff() or near_west)
			var cr_ok: bool = bool(sim.wet) and float(sim.speed) <= TRADE_DOCK_SPEED and _near_first_light_berth(sim.pos, 24.0) and (near_craft() or near_east)
			if sk_ok and cr_ok:
				return "skiff" if pilot_walk.pos.distance_to(skiff.pos) <= pilot_walk.pos.distance_to(sim.pos) else "craft"
			if sk_ok:
				return "skiff"
			if cr_ok:
				return "craft"
	return ""

func _default_cargo_vehicle() -> String:
	var le := _loading_edge_vehicle()
	if not le.is_empty():
		return le
	if mode == "boat":
		return "skiff"
	if mode == "craft":
		return "craft"
	if skiff != null and pilot_walk != null:
		var d_sk := Vector2(pilot_walk.pos.x - skiff.pos.x, pilot_walk.pos.z - skiff.pos.z).length()
		var d_cr := Vector2(pilot_walk.pos.x - sim.pos.x, pilot_walk.pos.z - sim.pos.z).length()
		if d_sk <= 24.0 and d_sk < d_cr:
			return "skiff"
	return "craft" if save.has_vehicle_cargo("craft") and not save.has_vehicle_cargo("skiff") else ("skiff" if save.has_vehicle_cargo("skiff") and not save.has_vehicle_cargo("craft") else "craft")

func _is_vehicle_moored_at_first_light(veh: String) -> bool:
	if veh == "skiff":
		return skiff != null and _near_first_light_berth(skiff.pos, 20.0)
	return sim != null and bool(sim.wet) and float(sim.speed) <= TRADE_DOCK_SPEED and _near_first_light_berth(sim.pos, 26.0)

func _cargo_transfer_context(veh: String) -> Dictionary:
	_sync_live_vessels_to_save()
	BayEngineering.sync_frontier_sites(save)
	var le := _loading_edge_vehicle()
	var player_near_fl := Vector2(focus_pos().x - FirstLightBay.CENTER.x, focus_pos().z - FirstLightBay.CENTER.z).length() <= 115.0
	if (not le.is_empty() or (player_near_fl and mode in ["foot", "boat", "craft"] and not _loading_edge_vehicle().is_empty())) and _is_vehicle_moored_at_first_light(veh):
		return {"mode": "first_light", "site_id": ""}
	var fpos := focus_pos()
	var lsite := BayEngineering.site_at_pos(fpos)
	if not lsite.is_empty() and BayEngineering.is_frontier_site_id(lsite) and not BayEngineering.is_valid_site_id_for_claims(lsite, save.frontier_claims):
		lsite = ""
	if not lsite.is_empty():
		var veh_ok := BayEngineering.is_vehicle_at_site(save, veh, lsite)
		if veh == "craft":
			veh_ok = veh_ok and (bool(sim.wet) or bool(sim.on_deck)) and float(sim.speed) <= TRADE_DOCK_SPEED
		return {"mode": ("remote_rack" if veh_ok else "read_only"), "site_id": lsite}
	return {"mode": "read_only", "site_id": ""}

func _sync_cargo_load_panel() -> void:
	if cargo_load_panel == null or save == null:
		return
	var ctx := _cargo_transfer_context(cargo_load_vehicle)
	cargo_load_panel.sync_from(
		save, cargo_load_vehicle, active_craft_name(),
		NeighbourHubs.home_storage_cap(bay_builder),
		str(ctx["mode"]), str(ctx["site_id"]), craft_slung_crates.size()
	)

func _set_cargo_load_open(opened: bool, veh := "") -> void:
	_reset_build_pointer_state()
	var target_v := veh if not veh.is_empty() else _default_cargo_vehicle()
	cargo_load_open = opened and not target_v.is_empty()
	if cargo_load_open:
		cargo_load_vehicle = target_v
	if cargo_load_panel != null:
		cargo_load_panel.visible = cargo_load_open
		if cargo_load_open:
			var ctx := _cargo_transfer_context(cargo_load_vehicle)
			var vlabel := NeighbourHubs.vehicle_label(cargo_load_vehicle, active_craft_name())
			if str(ctx["mode"]) == "first_light":
				cargo_load_panel.set_status("Pack outbound parcels onto %s. Loaded goods leave home building stock immediately." % vlabel)
			elif str(ctx["mode"]) == "remote_rack":
				cargo_load_panel.set_status("Load or unload directly between the local Staging Rack and docked %s." % vlabel)
			else:
				cargo_load_panel.set_status("Inspecting live custody across First Light, Local Racks & Vessel Holds. Moor at First Light Pier or a Remote Site to transfer.")
			_sync_cargo_load_panel()
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _sync_vessel_cargo_visuals() -> void:
	if _regional_cargo_node != null:
		var has_c: bool = save.has_vehicle_cargo("craft")
		_regional_cargo_node.visible = has_c
		if _craft_parcel_label != null:
			if has_c:
				var mk := NeighbourHubs.vehicle_mark(save, "craft")
				var mf := NeighbourHubs.vehicle_manifest_label(save, "craft")
				_craft_parcel_label.text = "[%s]\n%s" % [mk, mf] if not mk.is_empty() else mf
			else:
				_craft_parcel_label.text = ""
	if skiff != null:
		skiff.sync_parcel_manifest(save.vehicle_items("skiff"), NeighbourHubs.vehicle_mark(save, "skiff"))

func _on_cargo_load_action(action_id: String) -> void:
	if not cargo_load_open or hubs == null or cargo_load_vehicle.is_empty():
		return
	if action_id == "swap_vehicle":
		cargo_load_vehicle = "craft" if cargo_load_vehicle == "skiff" else "skiff"
		audio_cues.sound("radio_click")
		_sync_cargo_load_panel()
		return
	var ctx := _cargo_transfer_context(cargo_load_vehicle)
	var tmode := str(ctx["mode"])
	var lsite := str(ctx["site_id"])
	var res := {}
	if tmode == "read_only":
		res = {"ok": false, "reason": "Moor %s at First Light Wharf Loading Edge or a Remote Staging Site berth to transfer crates." % NeighbourHubs.vehicle_label(cargo_load_vehicle, active_craft_name())}
	elif tmode == "remote_rack":
		if action_id.begins_with("pack:"):
			var rid_r := action_id.trim_prefix("pack:")
			res = BayEngineering.load_rack_to_vehicle(save, lsite, cargo_load_vehicle, rid_r, 1)
		elif action_id.begins_with("unpack:"):
			var rid_ur := action_id.trim_prefix("unpack:")
			res = BayEngineering.unload_one_from_vehicle_to_rack(save, lsite, cargo_load_vehicle, rid_ur)
		elif action_id == "preset:jacks":
			res = {"ok": false, "reason": "Barnacle Jack mixed parcel preset is sealed at First Light Wharf."}
		elif action_id == "unload_all":
			res = BayEngineering.unload_vehicle_to_rack(save, lsite, cargo_load_vehicle)
	else:
		var op_id := "op_load_%d" % save.next_lot_id
		save.next_lot_id += 1
		if action_id.begins_with("pack:"):
			var rid := action_id.trim_prefix("pack:")
			res = hubs.load_from_home(save, cargo_load_vehicle, {rid: 1}, "jacks" if rid in ["fittings", "rope"] else "", op_id)
		elif action_id.begins_with("unpack:"):
			var rid_u := action_id.trim_prefix("unpack:")
			res = hubs.unpack_one_to_home(save, cargo_load_vehicle, rid_u, NeighbourHubs.home_storage_cap(bay_builder), op_id)
		elif action_id == "preset:jacks":
			res = hubs.load_from_home(save, cargo_load_vehicle, {"fittings": 1, "rope": 1}, "jacks", op_id)
		elif action_id == "unload_all":
			var ai_chk := fleet.attempt_manual_unload_ai_hull(save.craft_id, save) if (cargo_load_vehicle == "craft" and fleet != null) else {"ok": true}
			if not bool(ai_chk.get("ok", true)):
				res = ai_chk
			else:
				res = hubs.unload_to_home(save, cargo_load_vehicle, NeighbourHubs.home_storage_cap(bay_builder), op_id)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		if logistics != null:
			logistics.sync_stockpiles(save)
		if frontier_content != null:
			frontier_content.sync_from_save(save, bay_builder)
		_sync_vessel_cargo_visuals()
		if skiff != null:
			skiff.sync_visual(clock, 0.0, sky_clock.golden_at(clock))
		var msg := str(res.get("msg", "Done"))
		flash(msg)
		if cargo_load_panel != null:
			cargo_load_panel.set_status(msg)
			_sync_cargo_load_panel()
		_save_now()
	else:
		var reason := str(res.get("reason", "Unavailable"))
		if cargo_load_panel != null:
			cargo_load_panel.set_status(reason)
		flash(reason)
	_update_hud(0.0)

func _regional_vehicle() -> String:
	if mode == "boat" or (near_skiff() and (not near_craft() or pilot_walk.pos.distance_to(skiff.pos) < pilot_walk.pos.distance_to(sim.pos))):
		return "skiff"
	if mode == "craft" or (near_craft() and (sim.wet or sim.on_deck) and sim.speed <= TRADE_DOCK_SPEED):
		return "craft"
	if mode == "foot" and hubs != null:
		if WrensLayout.is_at_wrens_precinct(pilot_walk.pos):
			var sk_w: bool = skiff != null and WrensLayout.is_wrens_berth(skiff.pos)
			var cr_w: bool = (bool(sim.wet) or bool(sim.on_deck)) and float(sim.speed) <= TRADE_DOCK_SPEED and WrensLayout.is_wrens_berth(sim.pos)
			if sk_w and cr_w:
				return "craft" if save.has_vehicle_cargo("craft") and not save.has_vehicle_cargo("skiff") else ("skiff" if pilot_walk.pos.distance_to(skiff.pos) <= pilot_walk.pos.distance_to(sim.pos) else "craft")
			if cr_w:
				return "craft"
			if sk_w:
				return "skiff"
		if KilnLayout.is_at_kiln_precinct(pilot_walk.pos):
			var sk_k: bool = skiff != null and KilnLayout.is_kiln_berth(skiff.pos)
			var cr_k: bool = (bool(sim.wet) or bool(sim.on_deck)) and float(sim.speed) <= TRADE_DOCK_SPEED and KilnLayout.is_kiln_berth(sim.pos)
			if sk_k and cr_k:
				return "craft" if save.has_vehicle_cargo("craft") and not save.has_vehicle_cargo("skiff") else ("skiff" if pilot_walk.pos.distance_to(skiff.pos) <= pilot_walk.pos.distance_to(sim.pos) else "craft")
			if cr_k:
				return "craft"
			if sk_k:
				return "skiff"
		if RaftLayout.is_at_raft_precinct(pilot_walk.pos):
			var sk_r: bool = skiff != null and RaftLayout.is_raft_berth(skiff.pos)
			var cr_r: bool = bool(sim.wet) and float(sim.speed) <= TRADE_DOCK_SPEED and RaftLayout.is_raft_berth(sim.pos)
			if sk_r and cr_r:
				return "craft" if save.has_vehicle_cargo("craft") and not save.has_vehicle_cargo("skiff") else ("skiff" if pilot_walk.pos.distance_to(skiff.pos) <= pilot_walk.pos.distance_to(sim.pos) else "craft")
			if cr_r:
				return "craft"
			if sk_r:
				return "skiff"
		if AtollReef.is_at_atoll(pilot_walk.pos):
			var sk_a: bool = skiff != null and AtollReef.is_atoll_dock(skiff.pos)
			var cr_a: bool = bool(sim.wet) and float(sim.speed) <= TRADE_DOCK_SPEED and AtollReef.is_atoll_dock(sim.pos)
			if sk_a and cr_a:
				return "skiff" if pilot_walk.pos.distance_to(skiff.pos) <= pilot_walk.pos.distance_to(sim.pos) else "craft"
			if sk_a:
				return "skiff"
			if cr_a:
				return "craft"
		var nh: Dictionary = hubs.nearest_hub(pilot_walk.pos)
		if not nh.is_empty():
			var hp: Vector3 = nh["pos"]
			var sk_at_hub: bool = skiff != null and Vector2(skiff.pos.x - hp.x, skiff.pos.z - hp.z).length() <= 48.0
			var cr_at_hub: bool = (bool(sim.wet) or bool(sim.on_deck)) and float(sim.speed) <= TRADE_DOCK_SPEED and Vector2(sim.pos.x - hp.x, sim.pos.z - hp.z).length() <= 54.0
			if sk_at_hub and cr_at_hub:
				return "skiff" if pilot_walk.pos.distance_to(skiff.pos) <= pilot_walk.pos.distance_to(sim.pos) else "craft"
			if sk_at_hub:
				return "skiff"
			if cr_at_hub:
				return "craft"
	return ""

func _near_first_light_berth(pos: Vector3, reach: float) -> bool:
	if not FirstLightBay.nearest_step_ashore(pos, reach).is_empty():
		return true
	if bay_builder != null and Vector2(pos.x - FirstLightBay.CENTER.x, pos.z - FirstLightBay.CENTER.z).length() <= 145.0:
		for tag in ["dock", "hangar", "fuel", "warehouse"]:
			for rec in bay_builder.pieces_with_tag(tag):
				var p: Vector3 = rec["pos"]
				if Vector2(p.x - pos.x, p.z - pos.z).length() <= reach + 6.0:
					return true
	return false

func _loaded_foot_vehicle() -> String:
	if mode != "foot" or pilot_walk.travel_state != "ground":
		return ""
	if near_skiff() and save.has_vehicle_cargo("skiff") and _near_first_light_berth(skiff.pos, 16.0):
		return "skiff"
	if near_craft() and sim.wet and sim.speed <= TRADE_DOCK_SPEED and save.has_vehicle_cargo("craft") and _near_first_light_berth(sim.pos, 20.0):
		return "craft"
	return ""

func _regional_unload_ready() -> bool:
	if mode == "boat":
		return absf(skiff.speed) <= TRADE_DOCK_SPEED and _near_first_light_berth(skiff.pos, 14.0)
	if mode == "craft":
		return sim.wet and sim.speed <= TRADE_DOCK_SPEED and _near_first_light_berth(sim.pos, 18.0)
	return not _loaded_foot_vehicle().is_empty()

func _unload_regional(vehicle_override := "") -> void:
	var veh := vehicle_override if not vehicle_override.is_empty() else _regional_vehicle()
	if veh == "craft" and fleet != null:
		var ai_chk := fleet.attempt_manual_unload_ai_hull(save.craft_id, save)
		if not bool(ai_chk.get("ok", true)):
			flash(str(ai_chk.get("reason", "AI aircraft manifest locked!")))
			return
	var op_id := "op_ul_%d" % save.next_lot_id
	save.next_lot_id += 1
	var res: Dictionary = hubs.unload_to_home(save, veh, NeighbourHubs.home_storage_cap(bay_builder), op_id)
	if bool(res["ok"]):
		logistics.sync_stockpiles(save)
		_sync_vessel_cargo_visuals()
		if skiff != null:
			skiff.sync_visual(clock, 0.0, sky_clock.golden_at(clock))
		audio_cues.sound("mooring")
		_save_now()
	flash(str(res.get("msg", res.get("reason", ""))))

func _on_hub_action(action_kind: String) -> void:
	if not hub_open or hubs == null or active_hub_id.is_empty():
		return
	var berths := visitors.max_berths(bay_builder) if visitors != null else 1
	var veh := _regional_vehicle()
	var op_id := "op_hub_%s_%d" % [action_kind, save.next_lot_id]
	save.next_lot_id += 1
	var res := {}
	match action_kind:
		"specialty": res = hubs.do_specialty(active_hub_id, save, veh, clock, op_id)
		"trade": res = hubs.do_trade(active_hub_id, save, clock, veh, op_id)
		"blueprint": res = hubs.do_blueprint(active_hub_id, save)
		"recruit": res = hubs.do_recruit(active_hub_id, save, berths)
		"lock_quote": res = hubs.lock_quote(active_hub_id, save, clock, NeighbourHubs.QUOTE_LOCK_WINDOW_S, op_id)
		"repair_frame":
			if active_hub_id == "kiln":
				if _is_towing_kiln_casting(veh):
					res = hubs.deliver_kiln_towed_casting(save, veh, clock, op_id)
				else:
					res = hubs.install_kiln_local_pump(save, veh, clock, op_id)
			elif active_hub_id == "far_lantern":
				res = hubs.set_far_lantern_priority(save, "ferry", clock, op_id)
			elif active_hub_id in ["orlov", "bellwater"]:
				res = hubs.load_tanker_fuel_drums(save, active_hub_id, veh, 2, clock, op_id)
			else:
				res = hubs.repair_wrens_frame(save, veh, clock, op_id)
		"raft_biofuel":
			res = hubs.press_raft_biofuel(save, veh, 1, clock, op_id)
		"sell_industrial":
			var ind_dem_a: Array = NeighbourHubs.HUB_INDUSTRIAL_DEMAND.get(active_hub_id, []) as Array
			var ab_a: Dictionary = save.vehicle_items(veh) if not veh.is_empty() else {}
			var sold_m := ""
			var sold_q := 0
			for dm_a in ind_dem_a:
				if int(ab_a.get(str(dm_a), 0)) > 0:
					sold_m = str(dm_a)
					sold_q = int(ab_a[str(dm_a)])
					break
			if sold_m.is_empty():
				res = {"ok": false, "reason": "No demanded industrial components physically aboard %s." % NeighbourHubs.vehicle_label(veh)}
			else:
				var iq_a: Dictionary = hubs.industrial_quote(save, active_hub_id, sold_m, clock)
				var up_a := maxi(1, int(iq_a.get("unit_price", 12)))
				var bud_a := int(iq_a.get("budget", 0))
				var cap_q := mini(sold_q, maxi(1, bud_a / up_a))
				res = hubs.sell_industrial_goods(save, active_hub_id, sold_m, cap_q, veh, clock, op_id)
		"kiln_divert":
			if active_hub_id == "far_lantern":
				res = hubs.build_far_lantern_second_pontoon(save, veh, RaftLayout.SECOND_PONTOON_CENTER, clock, op_id)
			else:
				res = hubs.toggle_kiln_fuel_divert(save, clock, op_id)
		"kiln_fuel":
			if active_hub_id == "far_lantern":
				res = hubs.deliver_far_lantern_fish(save, veh, clock, op_id)
			else:
				res = hubs.load_kiln_fuel_drums(save, veh, 2, clock, op_id)
		"raft_spare":
			res = hubs.barter_far_lantern_tender_spare(save, veh, clock, op_id)
		"raft_tender_vote":
			res = hubs.set_far_lantern_priority(save, "tender", clock, op_id)
		"urgent_dispatch":
			res = BayArchipelagoGrowth.fulfill_urgent_dispatch(active_hub_id, veh, save, clock)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		if bool(res.get("pump_started", false)):
			audio_cues.sound("horn")
		var ch_rc: Variant = res.get("chapter_radio", {})
		if ch_rc is Dictionary and not (ch_rc as Dictionary).is_empty():
			show_radio(str(ch_rc["body"]), str(ch_rc["speaker"]), str(ch_rc["title"]))
		var msg := str(res.get("msg", "Done"))
		if action_kind == "specialty" or action_kind == "kiln_fuel":
			compass_pin_custom = false
			hubs.compass_idx = 0
		elif action_kind == "trade":
			logistics.sync_stockpiles(save)
		_sync_vessel_cargo_visuals()
		if skiff != null:
			skiff.sync_visual(clock, 0.0, sky_clock.golden_at(clock))
		hubs.sync_hub_visuals(save, clock, 0.0)
		if archipelago_growth != null:
			archipelago_growth.sync_from_save(save)
			_growth_summary = BayArchipelagoGrowth.hud_summary(save, clock)
		flash(msg)
		if visitors != null:
			visitors.sync_residents(save, bay_builder)
		if hub_panel != null:
			hub_panel.set_status(msg)
			hub_panel.sync_from(NeighbourHubs._by_id(active_hub_id), save, berths, clock, veh, hubs)
		_save_now()
	else:
		var reason := str(res.get("reason", "Unavailable"))
		if hub_panel != null:
			hub_panel.set_status(reason)
		flash(reason)
	_update_hud(0.0)

func _set_hangar_open(opened: bool) -> void:
	_reset_build_pointer_state()
	var at_fl_h := pilot_walk != null and Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length() <= 145.0
	var has_h := bay_builder != null and bay_builder.count_with_tag("hangar") >= 1
	hangar_open = opened and mode == "foot" and at_fl_h and has_h
	if hangar_panel != null:
		hangar_panel.visible = hangar_open
		if hangar_open:
			hangar_panel.reset_status()
			hangar_panel.sync_from(save, fleet, bay_builder, visitors, hangar_policy_standing, hangar_min_home_stock)
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _first_active_ai_craft() -> String:
	if save == null:
		return ""
	for r_raw in save.supply_routes:
		if r_raw is Dictionary and not (str((r_raw as Dictionary).get("stage", "")) in ["paused", "relieved"]):
			return str((r_raw as Dictionary).get("craft_id", ""))
	return ""

func _on_hangar_action(action_id: String) -> void:
	if fleet == null:
		return
	var res := {}
	var craft_at_fl := sim != null and Vector2(sim.pos.x - FirstLightBay.CENTER.x, sim.pos.z - FirstLightBay.CENTER.z).length() <= 165.0
	var has_slung_or_tow := (not craft_slung_crates.is_empty()) or _is_towing_kiln_casting("craft")
	if action_id.begins_with("craft:"):
		var cid := action_id.trim_prefix("craft:")
		if cid != save.craft_id and (save.has_vehicle_cargo("craft") or has_slung_or_tow):
			res = {"ok": false, "reason": "Unload slung crates, towed gear, and cargo parcel before switching aircraft."}
		elif cid != save.craft_id and not craft_at_fl:
			res = {"ok": false, "reason": "Return %s to First Light Bay before switching active slip hulls." % active_craft_name()}
		else:
			res = fleet.buy_or_select_craft(cid, save, bay_builder)
		if bool(res.get("ok", false)):
			_swap_craft_visual(save.craft_id)
			if mode == "foot" and sim != null and sim.pos.distance_to(FirstLightBay.MOORING) <= 65.0:
				sim.pos = FirstLightBay.MOORING
				sim.yaw = FirstLightBay.MOORING_YAW
				sim.speed = 0.0
				sim.wet = true
			fleet.rebuild_from_save(save, bay_builder)
	elif action_id.begins_with("route:"):
		var parts := action_id.trim_prefix("route:").split(":")
		if parts.size() == 2:
			if parts[0] == str(save.craft_id) and (save.has_vehicle_cargo("craft") or has_slung_or_tow):
				res = {"ok": false, "reason": "Unload slung crates, towed gear, and cargo from %s before dispatching it!" % active_craft_name()}
			elif parts[0] == str(save.craft_id) and not craft_at_fl:
				res = {"ok": false, "reason": "Bring %s back to First Light Bay before assigning it to an AI pilot!" % active_craft_name()}
			else:
				var prev_active_cid := str(save.craft_id)
				res = fleet.dispatch_supply_route(parts[0], parts[1], save, bay_builder, hubs, visitors, "", hangar_policy_standing, hangar_min_home_stock, 0, 0, clock)
				if bool(res.get("ok", false)) and str(save.craft_id) != prev_active_cid:
					_swap_craft_visual(save.craft_id)
	elif action_id == "ops:policy":
		if hangar_policy_standing and hangar_min_home_stock == 2:
			hangar_min_home_stock = 6
		elif hangar_policy_standing:
			hangar_policy_standing = false
			hangar_min_home_stock = 0
		else:
			hangar_policy_standing = true
			hangar_min_home_stock = 2
		var p_txt := ("Standing (Keep %d Reserve)" % hangar_min_home_stock) if hangar_policy_standing else "One-Shot (Single Rotation)"
		res = {"ok": true, "msg": "Dispatch Policy set to %s." % p_txt}
	elif action_id.begins_with("maint:"):
		var tgt := action_id.trim_prefix("maint:")
		if tgt == "due":
			tgt = ""
			var fallback_worn := ""
			for cid_m in save.owned_craft:
				var hm := BayFleet.hull_state(save, str(cid_m))
				if not bool(hm.get("in_maintenance", false)) and not BayFleet.is_craft_ai_locked(save, str(cid_m)):
					if bool(hm.get("service_due", false)):
						tgt = str(cid_m)
						break
					elif int(hm.get("rotations", 0)) > 0 and fallback_worn.is_empty():
						fallback_worn = str(cid_m)
			if tgt.is_empty():
				tgt = fallback_worn
		if tgt.is_empty():
			res = {"ok": false, "reason": "No worn idle aircraft currently needs Hangar Maintenance."}
		elif tgt == str(save.craft_id) and (save.has_vehicle_cargo("craft") or has_slung_or_tow or not craft_at_fl):
			res = {"ok": false, "reason": "Return %s empty to First Light slip before hauling it onto the Maintenance Trestle." % active_craft_name()}
		else:
			var prev_cid_m := str(save.craft_id)
			res = fleet.service_hull(tgt, save, bay_builder, visitors)
			if bool(res.get("ok", false)) and str(save.craft_id) != prev_cid_m:
				_swap_craft_visual(save.craft_id)
	elif action_id == "ops:divert_home":
		var ac := _first_active_ai_craft()
		res = fleet.divert_route(ac, "first_light", save, bay_builder) if not ac.is_empty() else {"ok": false, "reason": "No active AI flight to divert."}
	elif action_id == "ops:takeover":
		var ac_t := _first_active_ai_craft()
		if ac_t.is_empty():
			res = {"ok": false, "reason": "No active AI flight to take over."}
		elif save.has_vehicle_cargo("craft") or has_slung_or_tow:
			res = {"ok": false, "reason": "Unload slung crates, towed gear, and cargo parcel before taking over another aircraft!"}
		elif not craft_at_fl:
			res = {"ok": false, "reason": "Return %s to First Light Bay before taking over another aircraft!" % active_craft_name()}
		else:
			res = fleet.takeover_route(ac_t, save, sim, bay_builder, visitors)
			if bool(res.get("ok", false)):
				_swap_craft_visual(save.craft_id)
				_set_hangar_open(false)
				mode = "craft"
				pilot_walk.exit()
				_sync_vessel_cargo_visuals()
				audio_cues.sound("prop")
				flash(str(res.get("msg", "Took over craft!")))
				_save_now()
				return
	elif action_id == "ops:relieve":
		var ac_r := _first_active_ai_craft()
		res = fleet.relieve_pilot(ac_r, "", save, bay_builder, visitors) if not ac_r.is_empty() else {"ok": false, "reason": "No active AI pilot to relieve."}
	elif action_id == "ops:swap_pilot":
		var ac_s := _first_active_ai_craft()
		var free_ps := BayFleet.free_pilot_ids(save)
		if ac_s.is_empty():
			res = {"ok": false, "reason": "No active AI flight to relieve."}
		elif free_ps.is_empty():
			res = {"ok": false, "reason": "No rested free relief pilot available — use [R] to stand down on return."}
		else:
			res = fleet.relieve_pilot(ac_s, free_ps[0], save, bay_builder, visitors)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		var msg := str(res.get("msg", "Done"))
		flash(msg)
		if hangar_panel != null:
			hangar_panel.set_status(msg)
			hangar_panel.sync_from(save, fleet, bay_builder, visitors, hangar_policy_standing, hangar_min_home_stock)
		_save_now()
	else:
		var reason := str(res.get("reason", "Unavailable"))
		if hangar_panel != null:
			hangar_panel.set_status(reason)
		flash(reason)

func _can_open_sky_harbour() -> bool:
	if mode != "foot" or sky_harbour == null or not sky_harbour.has_mast(bay_builder):
		return false
	if pilot_walk != null and pilot_walk.surface_kind == "carrier":
		return true
	return pilot_walk != null and sky_harbour.near_mast(pilot_walk.pos, bay_builder, 26.0, save)

func _set_sky_harbour_open(opened: bool) -> void:
	_reset_build_pointer_state()
	sky_harbour_open = opened and _can_open_sky_harbour()
	if sky_harbour_panel != null:
		sky_harbour_panel.visible = sky_harbour_open
		if sky_harbour_open:
			sky_harbour_panel.reset_status()
			var on_car := pilot_walk != null and pilot_walk.surface_kind == "carrier"
			var near_act := on_car or sky_harbour.near_active_berth_mast(pilot_walk.pos, bay_builder, 26.0, save)
			sky_harbour_panel.sync_from(save, sky_harbour, bay_builder, on_car, clock, near_act)
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _sync_live_vessels_to_save() -> void:
	if save == null:
		return
	if sim != null:
		save.craft = sim.snapshot()
	if skiff != null:
		save.skiff = skiff.snapshot()

func _near_lanternmouth_harbour_desk(pos: Vector3, reach := 5.2) -> bool:
	if lanternmouth == null or save == null:
		return false
	if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return false
	var dp := LanternmouthController.harbour_desk_world_pos()
	return Vector2(pos.x - dp.x, pos.z - dp.z).length() <= reach and absf(pos.y - dp.y) <= 3.8

func _set_lanternmouth_desk_open(opened: bool) -> void:
	_reset_build_pointer_state()
	var can_open := save != null and (LanternmouthTerrain.CHUNK_ID in save.frontier_claims)
	lanternmouth_desk_open = opened and can_open
	if lanternmouth_desk_panel != null:
		lanternmouth_desk_panel.visible = lanternmouth_desk_open
		if lanternmouth_desk_open:
			_sync_live_vessels_to_save()
			lanternmouth_desk_panel.reset_status()
			lanternmouth_desk_panel.sync_from(save)
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _on_lanternmouth_desk_action(action_id: String) -> void:
	if save == null or not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
		return
	_sync_live_vessels_to_save()
	var res := {}
	if action_id.begins_with("charter:"):
		var cpath := action_id.trim_prefix("charter:")
		res = LanternmouthController.choose_harbour_charter(save, cpath, clock)
	elif action_id.begins_with("trade:"):
		var oid := action_id.trim_prefix("trade:")
		res = LanternmouthController.execute_trade_order(save, oid, clock)
	elif action_id.begins_with("load:"):
		var vk := action_id.trim_prefix("load:")
		var mat := LanternmouthDeskPanel.next_loadable_rack_mat(save)
		if mat.is_empty():
			res = {"ok": false, "reason": "Lanternmouth Staging Rack has no crates available to load."}
		else:
			var fsid := BayEngineering.frontier_site_id(LanternmouthTerrain.CHUNK_ID)
			res = BayEngineering.load_rack_to_vehicle(save, fsid, vk, mat, 1)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		var msg := str(res.get("msg", "Done"))
		flash(msg)
		if res.get("radio") is Dictionary and not (res["radio"] as Dictionary).is_empty():
			var rmd: Dictionary = res["radio"]
			show_radio(str(rmd["line"]), str(rmd.get("speaker", "mara")), str(rmd.get("loc", "LANTERNMOUTH BAY")))
		if frontier_content != null:
			frontier_content.sync_from_save(save, bay_builder)
		_sync_vessel_cargo_visuals()
		if skiff != null:
			skiff.sync_visual(clock, 0.0, sky_clock.golden_at(clock))
		if lanternmouth_desk_panel != null:
			lanternmouth_desk_panel.set_status(msg)
			lanternmouth_desk_panel.sync_from(save)
		_save_now()
	else:
		var reason := str(res.get("reason", "Unavailable"))
		if lanternmouth_desk_panel != null:
			lanternmouth_desk_panel.set_status(reason)
		flash(reason)
		audio_cues.sound("radio_click")
	_update_hud(0.0)

func _set_timetable_open(opened: bool) -> void:
	_reset_build_pointer_state()
	timetable_open = opened
	if timetable_panel != null:
		timetable_panel.visible = timetable_open
		if timetable_open:
			timetable_panel.reset_status()
			timetable_panel.sync_from(save, civic, bay_builder, visitors, clock, sky_clock)
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _on_timetable_action(action_id: String) -> void:
	if civic == null or save == null:
		return
	var res := {}
	var nav_g = visitors.nav_graph if visitors != null else null
	var pid_act := civic.next_actionable_plot_id(save)
	match action_id:
		"branch_a_evening":
			res = civic.commit_or_run_evening_berth(save, bay_builder, visitors, clock)
		"branch_b_lee":
			res = civic.commission_or_trade_lee_interchange(save, bay_builder, clock)
		"decline_chapter":
			res = civic.decline_evening_crossing(save)
		"civic_primary":
			res = civic.respond_civic_plot(pid_act, "accept_primary", save, bay_builder, nav_g, clock)
		"civic_alternate":
			res = civic.respond_civic_plot(pid_act, "accept_alternate", save, bay_builder, nav_g, clock)
		"civic_postpone":
			res = civic.respond_civic_plot(pid_act, "postpone", save, bay_builder, nav_g, clock)
		"service_challenge":
			res = civic.fulfil_service_challenge(save, clock)
		"choose_ambition":
			res = civic.choose_or_cycle_ambition(save)
		"advance_ambition":
			var fp_amb: Vector3 = focus_pos()
			res = civic.advance_ambition(save, bay_builder, clock, fp_amb)
		"toggle_peaceful":
			save.peaceful_harbour = not save.peaceful_harbour
			if settings_panel != null:
				settings_panel.sync_peaceful(save.peaceful_harbour)
			res = {"ok": true, "msg": "Peaceful Harbour %s — optional raids & combat %s." % ["ENABLED" if save.peaceful_harbour else "DISABLED", "turned off" if save.peaceful_harbour else "re-enabled"]}
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		var msg := str(res.get("msg", "Done"))
		flash(msg)
		if not civic.last_radio_line.is_empty():
			show_radio(civic.last_radio_line, civic.last_radio_speaker if not civic.last_radio_speaker.is_empty() else "tessa")
			civic.last_radio_line = ""
			civic.last_radio_speaker = ""
		if logistics != null:
			logistics.sync_stockpiles(save)
		if civic.nav_dirty and visitors != null:
			civic.nav_dirty = false
			visitors.rebuild_nav_graph(bay, bay_builder, save)
		if timetable_panel != null:
			timetable_panel.set_status(msg)
			timetable_panel.sync_from(save, civic, bay_builder, visitors, clock, sky_clock)
		_save_now()
	else:
		var reason := str(res.get("reason", "Unavailable"))
		audio_cues.sound("radio_click")
		if timetable_panel != null:
			timetable_panel.set_status(reason)
			timetable_panel.sync_from(save, civic, bay_builder, visitors, clock, sky_clock)
		flash(reason)

func _active_compass_target() -> Dictionary:
	if compass_pin_custom and not compass_pin_name.is_empty():
		var pos_v := compass_pin_pos
		if compass_pin_name == "CSS Sovereign Dawn" and carrier != null:
			pos_v = carrier.pos
		return {"name": compass_pin_name, "pos": pos_v}
	return hubs.active_compass_target() if hubs != null else {"name": "First Light Bay", "pos": FirstLightBay.CENTER + Vector3(0.0, 0.0, 30.0)}

func _sync_map_panel() -> void:
	if map_panel == null:
		return
	var ct := _active_compass_target()
	var heading: float = sim.yaw if mode == "craft" else (skiff.yaw if mode == "boat" and skiff != null else pilot_walk.yaw)
	map_panel.sync_from(save, bay_builder, logistics, visitors, outposts, carrier, sky_harbour, fleet, raids, frontier_content, focus_pos(), heading, str(ct["name"]), ct["pos"] as Vector3, fortress, clock)

func _set_map_open(opened: bool) -> void:
	_reset_build_pointer_state()
	map_open = opened
	if map_panel != null:
		map_panel.visible = map_open
		if map_open:
			_update_hud(0.0)
			_sync_map_panel()
	_sync_modal_chrome()
	audio_cues.sound("radio_click")

func _on_map_pin_chosen(lbl: String, wp: Vector3) -> void:
	compass_pin_custom = true
	compass_pin_name = lbl
	compass_pin_pos = wp
	flash("Pinned Compass Beacon -> %s" % lbl)
	audio_cues.sound("radio_click")
	_update_hud(0.0)
	if map_open:
		_sync_map_panel()

func _on_sky_harbour_action(action_id: String) -> void:
	if sky_harbour == null:
		return
	var res := {}
	match action_id:
		"dock_toggle":
			res = sky_harbour.release_airship(carrier, save) if sky_harbour.dock_state != "patrol" else sky_harbour.call_airship(carrier, bay_builder, save, clock)
		"sky_smelt_bulk", "sky_rig_bulk":
			res = sky_harbour.run_bulk_recipe(action_id, save, bay_builder, clock)
		"start_charter":
			res = sky_harbour.start_charter(save, clock)
		"cancel_charter":
			res = sky_harbour.cancel_bulk_contract(save)
		"refit_broadsides":
			res = sky_harbour.buy_carrier_refit("broadsides", save, fortress)
		"refit_hangar_crane":
			res = sky_harbour.buy_carrier_refit("hangar_crane", save, fortress)
		"cycle_berth":
			res = sky_harbour.cycle_berth(carrier, bay_builder, save, clock)
		"cycle_buyer":
			res = sky_harbour.cycle_buyer(save)
		"pad_or_load":
			if not _can_open_sky_harbour():
				res = {"ok": false, "reason": "Stand near the Airship Mooring Mast or aboard Sovereign Dawn to handle Mast stores."}
			elif BaySkyHarbour.pad_crate_count(save) > 0:
				res = sky_harbour.collect_pad_crate(save)
			else:
				var cur_b_h: String = sky_harbour.active_berth_id(save)
				var pool_h: Dictionary = save.resources
				if BaySkyHarbour.is_frontier_berth(cur_b_h):
					BayEngineering.sync_frontier_sites(save)
					pool_h = BayEngineering.rack_items(save, BayEngineering.frontier_site_id(BaySkyHarbour.frontier_chunk_from_berth(cur_b_h)))
				var load_r := ""
				for cand_r in BaySkyHarbour.HOISTABLE_MATS:
					if int(pool_h.get(cand_r, 0)) >= 1:
						load_r = str(cand_r)
						break
				if not load_r.is_empty():
					res = sky_harbour.load_onboard_store(load_r, 1, save, bay_builder)
				else:
					res = {"ok": false, "reason": "No local stock available to hoist into Onboard Sky-Workshop stores"}
		"board_carrier":
			if pilot_walk.surface_kind == "carrier" and sky_harbour.dock_state == "docked":
				var cur_bid: String = sky_harbour.active_berth_id(save)
				var base_p := Vector3.ZERO
				var fy := -1000.0
				var dest_label := str(sky_harbour.berth_info(cur_bid, bay_builder, save).get("name", "Airship Mooring Mast"))
				if cur_bid == "kiln_crown":
					base_p = Vector3(1242.0, KilnLayout.CROWN_Y, -536.0)
					fy = _walk_floor_query(base_p, KilnLayout.CROWN_Y, true)
					dest_label = "Kiln Crown Airfield"
				elif cur_bid == "orlov_berth":
					var omp: Vector3 = sky_harbour.mast_pos(bay_builder, save)
					base_p = omp + Vector3(0.0, 0.0, 4.0)
					fy = _walk_floor_query(base_p, omp.y, true)
					dest_label = "Port Orlov Crown Mast"
				elif BaySkyHarbour.is_frontier_berth(cur_bid):
					var fmp: Vector3 = sky_harbour.mast_pos(bay_builder, save)
					base_p = fmp + Vector3(0.0, 0.0, 3.8)
					fy = _walk_floor_query(base_p, fmp.y, true)
					if fy < 0.40:
						base_p = fmp
						fy = fmp.y
				else:
					var mp: Vector3 = sky_harbour.mast_pos(bay_builder, save)
					base_p = mp + Vector3(0.0, 0.0, 3.8)
					fy = _walk_floor_query(base_p, mp.y, true)
					if fy < 0.40:
						for off in [Vector3(0.0, 0.0, -3.8), Vector3(3.8, 0.0, 0.0), Vector3(-3.8, 0.0, 0.0), Vector3.ZERO]:
							var cand: Vector3 = mp + (off as Vector3)
							var cfy := _walk_floor_query(cand, mp.y, true)
							if cfy >= 0.40:
								base_p = cand
								fy = cfy
								break
					if fy < 0.40:
						base_p = FirstLightBay.FOOT_SPAWN
						fy = FirstLightBay.DECK_Y
				if fy < 0.40:
					res = {"ok": false, "reason": "%s has no walkable foot apron — launch your aircraft [E] or shift berth [8] to First Light / Kiln Crown." % dest_label}
				else:
					base_p.y = fy
					pilot_walk.enter(base_p, PI, "pontoon", dest_label, base_p, Vector2(12000.0, 12000.0), base_p.y, sim.pos)
					_set_sky_harbour_open(false)
					audio_cues.sound("mooring")
					flash("Rode Mooring Mast lift back down to %s." % dest_label)
					_save_now()
					return
			elif sky_harbour.dock_state == "docked":
				if not sky_harbour.near_active_berth_mast(pilot_walk.pos, bay_builder, 26.0, save):
					var b_nm := str(sky_harbour.berth_info(sky_harbour.active_berth_id(save), bay_builder, save).get("name", "Airship Mast"))
					res = {"ok": false, "reason": "CSS Sovereign Dawn is moored at %s — shift berth [8] to your mast or fly out to her deck!" % b_nm}
				else:
					var deck_p: Vector3 = carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, 72.0))
					pilot_walk.enter(deck_p, 0.0, "carrier", "CSS Sovereign Dawn (Moored)", deck_p, Vector2(12000.0, 12000.0), carrier.deck_world_y(), sim.pos)
					_set_sky_harbour_open(false)
					audio_cues.sound("mooring")
					flash("Stepped aboard moored 310 m CSS Sovereign Dawn Flight Deck!")
					_save_now()
					return
			else:
				res = {"ok": false, "reason": "Moor CSS Sovereign Dawn [1] before boarding carrier deck"}
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		var msg := str(res.get("msg", "Done"))
		flash(msg)
		if logistics != null:
			logistics.sync_stockpiles(save)
		if frontier_content != null:
			frontier_content.sync_from_save(save, bay_builder)
		if sky_harbour_panel != null:
			sky_harbour_panel.set_status(msg)
			var on_car2 := pilot_walk != null and pilot_walk.surface_kind == "carrier"
			var near_act2 := on_car2 or sky_harbour.near_active_berth_mast(pilot_walk.pos, bay_builder, 26.0, save)
			sky_harbour_panel.sync_from(save, sky_harbour, bay_builder, on_car2, clock, near_act2)
		_save_now()
	else:
		var reason := str(res.get("reason", "Unavailable"))
		if sky_harbour_panel != null:
			sky_harbour_panel.set_status(reason)
		flash(reason)

func _on_visitor_action(action_id: String) -> void:
	if visitors == null:
		return
	var res := {}
	if action_id == "bp_tier2_social":
		var t2_owned := ("tavern_hall" in save.unlocked_blueprints) and ("crew_bunkhouse" in save.unlocked_blueprints)
		if t2_owned:
			var next_bp := VisitorBoardPanel.next_regional_blueprint_guide(save)
			if not next_bp.is_empty():
				_pin_hub_by_id(str(next_bp["hub_id"]))
				var pin_msg := "Pinned %s on Compass — travel there & press [F] -> [3] to buy %s Blueprint (%d scrip%s)." % [
					str(next_bp["vendor"]), str(next_bp["name"]), int(next_bp["scrip"]), str(next_bp.get("alt", ""))
				]
				audio_cues.sound("radio_click")
				if visitor_panel != null:
					visitor_panel.set_status(pin_msg)
				flash(pin_msg)
				_update_hud(0.0)
				return
		res = visitors.buy_blueprint("bp_tier2_social", save)
	elif action_id == "hire_crew":
		res = visitors.hire_next_resident(save, bay_builder)
	elif action_id == "buy_fish_scrip":
		res = visitors.buy_fish_basket(save, false, clock)
	elif action_id == "barter_fish_wood":
		res = visitors.buy_fish_basket(save, true, clock)
	elif action_id == "cook_meals":
		res = visitors.cook_tavern_meals(save, bay_builder)
	elif action_id == "barter_fuel_wood":
		res = visitors.barter_fuel_drum(save)
	elif action_id == "commuter_accept":
		res = visitors.resolve_commuter_offer("accept", save, bay_builder, bay)
	elif action_id == "commuter_defer":
		res = visitors.resolve_commuter_offer("defer", save, bay_builder, bay)
	elif action_id == "commuter_route":
		res = visitors.resolve_commuter_offer("commuter_route", save, bay_builder, bay)
	elif action_id.begins_with("job:"):
		var ji := int(action_id.trim_prefix("job:"))
		res = visitors.cycle_resident_job(ji, save, bay_builder)
	else:
		res = visitors.execute_trade(action_id, save, bay_builder, clock)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		var msg := str(res.get("msg", "Done"))
		flash(msg)
		visitors.evaluate_tier(save, bay_builder, bay)
		if not visitors.last_radio_line.is_empty():
			show_radio(visitors.last_radio_line, visitors.last_radio_speaker if not visitors.last_radio_speaker.is_empty() else "maren")
			visitors.last_radio_line = ""
			visitors.last_radio_speaker = ""
		if visitor_panel != null:
			visitor_panel.set_status(msg)
			visitor_panel.sync_from(save, visitors, bay_builder, clock, sky_clock.forecast_at(clock))
		_save_now()
	else:
		var reason := str(res.get("reason", "Unavailable"))
		if visitor_panel != null:
			visitor_panel.set_status(reason)
		flash(reason)

func _on_craft_recipe(recipe_id: String) -> void:
	var res: Dictionary = Workbench.craft(recipe_id, save, bay_builder)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		var msg := "Crafted %s!" % str(res.get("name", recipe_id))
		if raids != null:
			raids.sync_damage_visuals(bay_builder)
		flash(msg)
		if workbench_panel != null:
			workbench_panel.set_status(msg)
			workbench_panel.sync_from(save)
		_save_now()
	else:
		var reason := str(res.get("reason", "Cannot craft"))
		if workbench_panel != null:
			workbench_panel.set_status(reason)
		flash(reason)

func _near_workbench(reach := 4.4) -> Dictionary:
	if bay_builder == null or mode != "foot":
		return {}
	for rec in bay_builder.pieces_with_tag("workbench"):
		var wp: Vector3 = rec["pos"]
		if absf(wp.y - pilot_walk.pos.y) <= 2.4 and Vector2(wp.x - pilot_walk.pos.x, wp.z - pilot_walk.pos.z).length() <= reach:
			return rec
	return {}

func _hook_interacts_with_endpoint(workbench: Dictionary) -> bool:
	if pilot_walk.tool_slot != 1:
		return false
	if not rig_anchor_id.is_empty():
		return true
	if not workbench.is_empty():
		return false
	if not _nearest_salvage_node().is_empty() or _near_tide_rack():
		return false
	if visitors != null and visitors.near_fish_seller(pilot_walk.pos):
		return false
	if bay_builder != null and not bay_builder.nearest_staged_site(pilot_walk.pos, 5.2).is_empty():
		return false
	if sky_harbour != null and sky_harbour.near_ground_pad(pilot_walk.pos, bay_builder, 5.8, save) and BaySkyHarbour.pad_crate_count(save) > 0:
		return false
	if freight != null and not freight.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6).is_empty():
		return false
	if skycars != null and not skycars.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, power_net, 6.2).is_empty():
		return false
	if industry != null and not industry.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6).is_empty():
		return false
	if power_net != null and not power_net.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6).is_empty():
		return false
	return true

func _unload_skiff_cargo() -> int:
	if skiff == null or skiff.cargo_count <= 0:
		return 0
	var cnt: int = skiff.cargo_count
	skiff.cargo_count = 0
	save.resources["brass"] = mini(99999, int(save.resources.get("brass", 0)) + cnt * 2)
	save.resources["scrap"] = mini(99999, int(save.resources.get("scrap", 0)) + cnt * 3)
	if logistics != null:
		logistics.sync_stockpiles(save)
	audio_cues.sound("mooring")
	flash("Unloaded %d Brass Wreck Crate%s (+%d Brass, +%d Scrap)." % [cnt, "s" if cnt > 1 else "", cnt * 2, cnt * 3])
	_save_now()
	return cnt

func _unload_craft_cargo() -> int:
	if craft_slung_crates.is_empty():
		return 0
	var cnt := craft_slung_crates.size()
	var totals: Dictionary = {}
	for pod_raw in craft_slung_crates:
		var y_dict: Dictionary = {}
		if pod_raw is Dictionary and (pod_raw as Dictionary).get("yield") is Dictionary and not ((pod_raw as Dictionary)["yield"] as Dictionary).is_empty():
			y_dict = (pod_raw as Dictionary)["yield"] as Dictionary
		else:
			y_dict = {"brass": 2, "scrap": 3}
		for rk_v in y_dict:
			var rk := str(rk_v)
			if save.resources.has(rk):
				var q := maxi(0, int(y_dict[rk_v]))
				if q > 0:
					totals[rk] = int(totals.get(rk, 0)) + q
	craft_slung_crates.clear()
	if _slung_pod_node != null:
		_slung_pod_node.visible = false
	var parts: Array[String] = []
	for rk_c in totals:
		var add_q := int(totals[rk_c])
		save.resources[rk_c] = mini(99999, int(save.resources.get(rk_c, 0)) + add_q)
		parts.append("+%d %s" % [add_q, str(rk_c).replace("_", " ").capitalize()])
	if logistics != null:
		logistics.sync_stockpiles(save)
	audio_cues.sound("mooring")
	flash("Unloaded %d grappled Wreck Pod%s at First Light (%s)." % [cnt, "s" if cnt > 1 else "", ", ".join(parts)])
	_save_now()
	return cnt

func _on_controls_changed() -> void:
	cockpit_hud.control_hint.text = control_settings.footer_summary(mode == "foot", mode == "boat", mode == "foot" and build_mode)
	npr.apply_preset(self, control_settings.graphics_preset)
	_update_conditions(true)
	if not no_save and not force_low_cli:
		control_settings.save_file(settings_path)

# ------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	var raw_power := float(Input.is_physical_key_pressed(control_settings.key_for("throttle_up"))) - float(Input.is_physical_key_pressed(control_settings.key_for("throttle_down")))
	var raw_nose := float(Input.is_physical_key_pressed(control_settings.key_for("pitch_up"))) - float(Input.is_physical_key_pressed(control_settings.key_for("pitch_down")))
	var raw_turn := float(Input.is_physical_key_pressed(control_settings.key_for("turn_right"))) - float(Input.is_physical_key_pressed(control_settings.key_for("turn_left")))
	var axes: Dictionary = control_settings.apply_axes(raw_power, raw_nose, raw_turn)
	var keys := {}
	for code in [KEY_F1, KEY_F8, KEY_ESCAPE]:
		keys[code] = Input.is_physical_key_pressed(code)
	keys[KEY_E] = Input.is_physical_key_pressed(control_settings.key_for("walk_deck"))
	keys[KEY_F] = Input.is_physical_key_pressed(control_settings.key_for("interact"))
	keys[KEY_SPACE] = Input.is_physical_key_pressed(control_settings.key_for("boost"))
	keys[KEY_SHIFT] = Input.is_physical_key_pressed(control_settings.key_for("harpoon"))
	keys[KEY_1] = Input.is_physical_key_pressed(control_settings.key_for("tool_1"))
	keys[KEY_2] = Input.is_physical_key_pressed(control_settings.key_for("tool_2"))
	keys[KEY_3] = Input.is_physical_key_pressed(control_settings.key_for("tool_3"))
	keys[KEY_Q] = Input.is_physical_key_pressed(control_settings.key_for("tool_next"))
	keys[KEY_W] = Input.is_physical_key_pressed(KEY_W)
	var in_modal := _any_modal_open()
	keys[KEY_B] = Input.is_physical_key_pressed(KEY_B) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("build_mode"))
	keys[KEY_R] = Input.is_physical_key_pressed(KEY_R) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("rig_cable"))
	keys[KEY_T] = (Input.is_physical_key_pressed(KEY_T) or Input.is_physical_key_pressed(control_settings.key_for("visitor_board"))) if visitor_open else (Input.is_physical_key_pressed(KEY_T) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("visitor_board")))
	keys[KEY_G] = (Input.is_physical_key_pressed(KEY_G) or Input.is_physical_key_pressed(control_settings.key_for("fleet_hangar"))) if hangar_open else (Input.is_physical_key_pressed(KEY_G) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("fleet_hangar")))
	keys[KEY_H] = Input.is_physical_key_pressed(KEY_H) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("carrier_helm"))
	keys[KEY_J] = (Input.is_physical_key_pressed(KEY_J) or Input.is_physical_key_pressed(control_settings.key_for("timetable"))) if timetable_open else (Input.is_physical_key_pressed(KEY_J) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("timetable")))
	keys[KEY_K] = (Input.is_physical_key_pressed(KEY_K) or Input.is_physical_key_pressed(control_settings.key_for("sky_harbour"))) if sky_harbour_open else (Input.is_physical_key_pressed(KEY_K) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("sky_harbour")))
	keys[KEY_L] = (Input.is_physical_key_pressed(KEY_L) or Input.is_physical_key_pressed(control_settings.key_for("cargo_ledger"))) if cargo_load_open else (Input.is_physical_key_pressed(KEY_L) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("cargo_ledger")))
	keys[KEY_V] = Input.is_physical_key_pressed(control_settings.key_for("stake_site"))
	keys[KEY_U] = Input.is_physical_key_pressed(KEY_U)
	keys[KEY_Y] = Input.is_physical_key_pressed(KEY_Y)
	keys[KEY_I] = Input.is_physical_key_pressed(KEY_I)
	keys[KEY_O] = Input.is_physical_key_pressed(KEY_O)
	keys[KEY_P] = Input.is_physical_key_pressed(KEY_P)
	keys[KEY_N] = Input.is_physical_key_pressed(KEY_N) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("cycle_compass"))
	keys[KEY_M] = (Input.is_physical_key_pressed(KEY_M) or Input.is_physical_key_pressed(control_settings.key_for("chart_table"))) if map_open else (Input.is_physical_key_pressed(KEY_M) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("chart_table")))
	keys[KEY_Z] = Input.is_physical_key_pressed(KEY_Z) if in_modal else Input.is_physical_key_pressed(control_settings.key_for("ride_zip"))
	keys[KEY_CTRL] = Input.is_physical_key_pressed(control_settings.key_for("fire_guns"))
	keys[KEY_X] = Input.is_physical_key_pressed(control_settings.key_for("deconstruct"))
	keys[KEY_F9] = _dev_studio_cli_enabled and Input.is_physical_key_pressed(KEY_F9)
	keys[KEY_QUOTELEFT] = Input.is_physical_key_pressed(KEY_QUOTELEFT)
	keys[KEY_TAB] = Input.is_physical_key_pressed(KEY_TAB)
	keys[KEY_PAGEUP] = Input.is_physical_key_pressed(KEY_PAGEUP)
	keys[KEY_PAGEDOWN] = Input.is_physical_key_pressed(KEY_PAGEDOWN)
	keys[KEY_BRACKETLEFT] = Input.is_physical_key_pressed(KEY_BRACKETLEFT)
	keys[KEY_BRACKETRIGHT] = Input.is_physical_key_pressed(KEY_BRACKETRIGHT)
	keys[KEY_C] = Input.is_physical_key_pressed(KEY_C)
	keys[KEY_D] = Input.is_physical_key_pressed(KEY_D)
	keys[KEY_S] = Input.is_physical_key_pressed(KEY_S)
	keys[KEY_ALT] = Input.is_physical_key_pressed(KEY_ALT)
	keys[KEY_LEFT] = Input.is_physical_key_pressed(KEY_LEFT)
	keys[KEY_RIGHT] = Input.is_physical_key_pressed(KEY_RIGHT)
	keys[KEY_UP] = Input.is_physical_key_pressed(KEY_UP)
	keys[KEY_DOWN] = Input.is_physical_key_pressed(KEY_DOWN)
	for kc in [KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]:
		keys[kc] = Input.is_physical_key_pressed(kc)
	step_input(dt, {
		"power": float(axes["power"]), "nose": float(axes["nose"]), "turn": float(axes["turn"]),
		"walk": raw_power, "walk_turn": raw_turn, "sprint": bool(keys[KEY_SHIFT]), "keys": keys,
	})

## One simulation step. `input`: power/nose/turn (flight axes), walk/walk_turn/sprint (on-foot/boat), keys {code: held}.
func step_input(dt: float, input: Dictionary) -> void:
	BayEngineering.set_live_vehicles_active(true)
	_sync_live_vessels_to_save()
	var keys: Dictionary = input.get("keys", {})
	var pressed := {}
	for code in keys:
		if bool(keys[code]) and not bool(_held.get(code, false)):
			pressed[code] = true
	_held = keys.duplicate()
	for code in pending_ui_keys:
		pressed[code] = true
	pending_ui_keys.clear()
	if pressed.has(KEY_F8) and ( settings_panel == null or not settings_panel.is_listening() ):
		set_boss_mode(not boss_mode)
		return
	if _any_modal_open() and audio_cues != null and audio_cues.has_method("set_paused_audio"):
		audio_cues.set_paused_audio(true)
	if pause_open:
		if audio_cues != null and audio_cues.has_method("set_paused_audio"):
			audio_cues.set_paused_audio(true)
		if pressed.has(KEY_ESCAPE):
			_set_pause_open(false)
			return
		if pressed.has(KEY_S):
			_on_pause_action("save_now")
		elif pressed.has(KEY_B):
			_on_pause_action("create_backup")
		elif pressed.has(KEY_R) and save_blocked:
			_on_pause_action("archive_corrupt")
		elif pressed.has(KEY_1):
			_on_pause_action("load_slot:1")
		elif pressed.has(KEY_2):
			_on_pause_action("load_slot:2")
		elif pressed.has(KEY_3):
			_on_pause_action("load_slot:3")
		return
	if pressed.has(KEY_F1) or (settings_open and pressed.has(KEY_ESCAPE)):
		_set_settings_open(not settings_open)
		return
	if settings_open:
		return
	if workbench_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_F):
			_set_workbench_open(false)
			return
		for i in Workbench.RECIPES.size():
			if pressed.has(KEY_1 + i):
				_on_craft_recipe(str(Workbench.RECIPES[i]["id"]))
		return
	if visitor_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_T) or pressed.has(KEY_F):
			_set_visitor_open(false)
			return
		for i in BayVisitors.TRADES.size():
			if pressed.has(KEY_1 + i):
				_on_visitor_action(str(BayVisitors.TRADES[i]["id"]))
		if pressed.has(KEY_4):
			_on_visitor_action("bp_tier2_social")
		if pressed.has(KEY_5):
			_on_visitor_action("hire_crew")
		for ji in 3:
			if pressed.has(KEY_6 + ji):
				_on_visitor_action("job:%d" % ji)
		if pressed.has(KEY_9):
			_on_visitor_action("buy_fish_scrip")
		if pressed.has(KEY_0):
			_on_visitor_action("barter_fish_wood")
		if pressed.has(KEY_O):
			_on_visitor_action("cook_meals")
		if pressed.has(KEY_P):
			_on_visitor_action("barter_fuel_wood")
		if pressed.has(KEY_Y) and not (save.pending_commuter as Dictionary).is_empty():
			_on_visitor_action("commuter_accept")
		if pressed.has(KEY_U) and not (save.pending_commuter as Dictionary).is_empty():
			_on_visitor_action("commuter_defer")
		if pressed.has(KEY_I) and not (save.pending_commuter as Dictionary).is_empty():
			_on_visitor_action("commuter_route")
		return
	if map_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_M):
			_set_map_open(false)
			return
		if pressed.has(KEY_Z) and map_panel != null:
			var nsp: float = float(map_panel.toggle_zoom_preset())
			flash("Chart Zoom -> %s" % ("Inner Archipelago (2.2 km)" if nsp <= 3400.0 else "Full Frontier (6.0 km)"))
			audio_cues.sound("radio_click")
			return
		for mi in 9:
			if pressed.has(KEY_1 + mi) and map_panel != null:
				map_panel.trigger_pin_slot(mi)
		return
	if cargo_load_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_L):
			_set_cargo_load_open(false)
			return
		if pressed.has(KEY_TAB):
			_on_cargo_load_action("swap_vehicle")
			return
		var pack_keys := ["pack:driftwood", "pack:scrap", "pack:brass", "pack:planks", "pack:rope", "pack:fittings", "pack:caldera_silk", "pack:volcanic_ore", "preset:jacks"]
		for i in pack_keys.size():
			if pressed.has(KEY_1 + i):
				_on_cargo_load_action(pack_keys[i])
		if pressed.has(KEY_B):
			_on_cargo_load_action("pack:fish_baskets")
		elif pressed.has(KEY_D):
			_on_cargo_load_action("pack:fuel_drums")
		elif pressed.has(KEY_C):
			_on_cargo_load_action("pack:coal_coke")
		elif pressed.has(KEY_H):
			_on_cargo_load_action("pack:hemp_fibre")
		elif pressed.has(KEY_I):
			_on_cargo_load_action("pack:ingot_metal")
		elif pressed.has(KEY_G):
			_on_cargo_load_action("pack:gears")
		elif pressed.has(KEY_S):
			_on_cargo_load_action("pack:shafts")
		elif pressed.has(KEY_R):
			_on_cargo_load_action("pack:reinforced_cable")
		if pressed.has(KEY_0):
			_on_cargo_load_action("unload_all")
		return
	if hub_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_F):
			_set_hub_open(false)
			return
		var keys_map := ["specialty", "trade", "blueprint", "recruit", "lock_quote"]
		if active_hub_id in ["wrens", "orlov", "bellwater"]:
			keys_map.append("repair_frame")
		elif active_hub_id == "kiln":
			keys_map.append("repair_frame")
			keys_map.append("kiln_divert")
			keys_map.append("kiln_fuel")
		elif active_hub_id == "far_lantern":
			keys_map.append("repair_frame")
			keys_map.append("kiln_divert")
			keys_map.append("kiln_fuel")
			keys_map.append("raft_spare")
		for i in keys_map.size():
			if pressed.has(KEY_1 + i):
				_on_hub_action(keys_map[i])
		if active_hub_id == "far_lantern" and pressed.has(KEY_0):
			_on_hub_action("raft_tender_vote")
		if active_hub_id == "far_lantern" and pressed.has(KEY_P):
			_on_hub_action("raft_biofuel")
		if pressed.has(KEY_I):
			_on_hub_action("sell_industrial")
		if pressed.has(KEY_U):
			_on_hub_action("urgent_dispatch")
		return
	if hangar_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_G) or pressed.has(KEY_F):
			_set_hangar_open(false)
			return
		var h_map := ["craft:albatross", "craft:moth", "craft:gannet", "craft:sovereign", "route:moth:wrens", "route:albatross:kiln", "route:gannet:kiln", "route:sovereign:wrens", "route:moth:jacks"]
		for i in h_map.size():
			if pressed.has(KEY_1 + i):
				_on_hangar_action(h_map[i])
		if pressed.has(KEY_0):
			_on_hangar_action("route:moth:crown_express")
		elif pressed.has(KEY_M):
			_on_hangar_action("maint:due")
		elif pressed.has(KEY_S):
			_on_hangar_action("ops:policy")
		elif pressed.has(KEY_D):
			_on_hangar_action("ops:divert_home")
		elif pressed.has(KEY_T):
			_on_hangar_action("ops:takeover")
		elif pressed.has(KEY_R):
			_on_hangar_action("ops:relieve")
		elif pressed.has(KEY_P):
			_on_hangar_action("ops:swap_pilot")
		return
	if sky_harbour_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_K) or pressed.has(KEY_F):
			_set_sky_harbour_open(false)
			return
		var sh_map := ["dock_toggle", "sky_smelt_bulk", "sky_rig_bulk", "start_charter", "board_carrier", "refit_broadsides", "refit_hangar_crane", "cycle_berth", "cycle_buyer"]
		for i in sh_map.size():
			if pressed.has(KEY_1 + i):
				_on_sky_harbour_action(sh_map[i])
		if pressed.has(KEY_0):
			_on_sky_harbour_action("pad_or_load")
		elif pressed.has(KEY_C):
			_on_sky_harbour_action("cancel_charter")
		return
	if lanternmouth_desk_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_F):
			_set_lanternmouth_desk_open(false)
			return
		if pressed.has(KEY_Q):
			_on_lanternmouth_desk_action("charter:quarry_foundry")
		elif pressed.has(KEY_W):
			_on_lanternmouth_desk_action("charter:timber_fishery")
		var lm_map := [
			"trade:export_quarry_ore",
			"trade:export_ingot_metal",
			"trade:export_timber_planks",
			"trade:export_fish_catch",
			"trade:export_harbour_hardware",
			"trade:import_coal_coke",
			"trade:import_caldera_silk",
			"trade:import_fuel_drums",
			"load:craft",
		]
		for i in lm_map.size():
			if pressed.has(KEY_1 + i):
				_on_lanternmouth_desk_action(lm_map[i])
		if pressed.has(KEY_0):
			_on_lanternmouth_desk_action("load:skiff")
		return
	if timetable_open:
		if pressed.has(KEY_ESCAPE) or pressed.has(KEY_J):
			_set_timetable_open(false)
			return
		var tt_map := [
			"branch_a_evening", "branch_b_lee", "decline_chapter",
			"civic_primary", "civic_alternate", "civic_postpone",
			"service_challenge", "choose_ambition", "advance_ambition",
		]
		for i in tt_map.size():
			if pressed.has(KEY_1 + i):
				_on_timetable_action(tt_map[i])
		if pressed.has(KEY_0):
			_on_timetable_action("toggle_peaceful")
		return
	if pressed.has(KEY_ESCAPE) and not town_author and not build_mode and not rig_anchor_id.is_empty():
		rig_anchor_id = ""
		flash("Cleared cableway anchor.")
		return
	if pressed.has(KEY_ESCAPE) and not town_author and not build_mode and rig_anchor_id.is_empty():
		_set_pause_open(true)
		return
	if audio_cues != null and audio_cues.has_method("set_paused_audio"):
		audio_cues.set_paused_audio(false)
	if pressed.has(KEY_QUOTELEFT) and cockpit_hud != null:
		var exp_on: bool = bool(cockpit_hud.toggle_engineering_details())
		flash("Engineering Readout: %s" % ("EXPANDED" if exp_on else "COMPACT"))
		audio_cues.sound("radio_click")
		_update_hud(0.0)
	if pressed.has(KEY_J) and not build_mode and not town_author:
		_set_timetable_open(true)
		return
	if pressed.has(KEY_L) and not build_mode and not town_author:
		_set_cargo_load_open(true, _loading_edge_vehicle())
		return
	if pressed.has(KEY_M):
		_set_map_open(not map_open)
		return
	if pressed.has(KEY_N) and hubs != null:
		if compass_pin_custom and compass_pin_name == "Lanternmouth Bay":
			compass_pin_custom = false
			hubs.compass_idx = 0
			var ct_home: Dictionary = hubs.active_compass_target()
			flash("Compass Beacon -> %s" % str(ct_home["name"]))
		else:
			var prev_idx: int = hubs.compass_idx
			compass_pin_custom = false
			var ct: Dictionary = hubs.cycle_compass_target()
			if prev_idx > 0 and hubs.compass_idx == 0 and LanternmouthController.is_discovered(save):
				compass_pin_custom = true
				compass_pin_name = "Lanternmouth Bay"
				compass_pin_pos = LanternmouthTerrain.local_to_world(LanternmouthTerrain.NARROWS_HARBOUR_LOCAL)
				flash("Compass Beacon -> Lanternmouth Bay")
			else:
				flash("Compass Beacon -> %s" % str(ct["name"]))
		audio_cues.sound("radio_click")
	if pressed.has(KEY_U) and raids != null and raids.state != "calm":
		var tres: Dictionary = raids.negotiate_tribute(save)
		flash(str(tres.get("msg", tres.get("reason", ""))))
		audio_cues.sound("mooring" if bool(tres.get("ok", false)) else "radio_click")
		if bool(tres.get("ok", false)):
			if frontier_content != null:
				frontier_content.sync_from_save(save, bay_builder)
			_save_now()
		return
	clock += dt
	flash_time = maxf(0.0, flash_time - dt)
	if mode == "foot":
		_step_foot(dt, input, pressed)
	elif mode == "boat":
		_step_boat(dt, input, pressed)
	elif mode == "carrier":
		_step_carrier(dt, input, pressed)
	else:
		_step_craft(dt, input, pressed)
	_step_world(dt)
	_update_presentation(dt)
	autosave_timer += dt
	if autosave_timer >= AUTOSAVE_SECONDS:
		_save_now()

func _nearest_crate(reach := 2.8) -> Dictionary:
	if bay == null:
		return {}
	var best := {}
	var best_d := reach
	for c in bay.carry_crates:
		if bool(c.get("held", false)):
			continue
		var wp: Vector3 = c["world_pos"]
		if absf(wp.y - pilot_walk.pos.y) > 2.2:
			continue
		var d := Vector2(wp.x - pilot_walk.pos.x, wp.z - pilot_walk.pos.z).length()
		if d < best_d:
			best_d = d
			best = c
	return best

func _pickup_crate(crate: Dictionary) -> void:
	if crate.is_empty() or pilot_walk.is_carrying():
		return
	crate["held"] = true
	var n: Node3D = crate["node"]
	n.visible = false
	_held_crate = crate
	pilot_walk.start_carry(str(crate["id"]), str(crate["label"]))
	audio_cues.sound("mooring")
	flash("Carrying %s — carry to a Workbench, Warehouse, Rigging Hopper, or Staged Site and press [F] to deposit." % str(crate["label"]))

func _crate_yield_bundle(crate: Dictionary) -> Dictionary:
	if crate.get("yield") is Dictionary and not (crate["yield"] as Dictionary).is_empty():
		return (crate["yield"] as Dictionary).duplicate()
	var cid := str(crate.get("id", ""))
	if cid == "beach_crate":
		return {"brass": 1, "scrap": 1}
	if cid == "lookout_crate":
		return {"brass": 1, "driftwood": 1}
	var rk := "scrap" if cid.find("scrap") >= 0 else ("brass" if cid.find("brass") >= 0 else "driftwood")
	return {rk: 2}

func _drop_held_crate() -> void:
	if not pilot_walk.is_carrying() or _held_crate.is_empty():
		return
	var fwd := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
	var drop_p: Vector3 = pilot_walk.pos + fwd * 0.9
	var cid := str(_held_crate.get("id", ""))
	var bundle := _crate_yield_bundle(_held_crate)
	# Sprint 02 + MP-3: If dropped beside a Staged Construction Site, hand-deliver matching resources onto the site and store any remainder!
	if bay_builder != null:
		var near_site: Dictionary = bay_builder.nearest_staged_site(drop_p, 6.0)
		if not near_site.is_empty():
			var any_accepted := false
			var last_msg := ""
			var leftover: Dictionary = {}
			for rk_v in bundle:
				var rk_s := str(rk_v)
				var q_v := maxi(0, int(bundle[rk_v]))
				if q_v <= 0:
					continue
				if bay_builder.site_accepts_resource(near_site, rk_s):
					var d_res: Dictionary = bay_builder.deliver_to_site(str(near_site["id"]), rk_s, save, q_v)
					if bool(d_res.get("ok", false)):
						any_accepted = true
						last_msg = str(d_res.get("msg", "Delivered crate to construction site."))
						var used_n := int(d_res.get("accepted", 1))
						if used_n < q_v:
							leftover[rk_s] = q_v - used_n
					else:
						leftover[rk_s] = q_v
				else:
					leftover[rk_s] = q_v
			if any_accepted:
				for lk in leftover:
					save.resources[lk] = mini(99999, int(save.resources.get(lk, 0)) + int(leftover[lk]))
				var n_site: Node3D = _held_crate["node"]
				if n_site != null and is_instance_valid(n_site):
					n_site.visible = false
				_held_crate["deposited"] = true
				if not cid.is_empty() and not (cid in save.deposited_crates):
					save.deposited_crates.append(cid)
				_held_crate = {}
				pilot_walk.drop_carry()
				audio_cues.sound("mooring")
				flash(last_msg)
				_save_now()
				return
	# Sprint D2 + MP-3: If dropped beside a Workbench, Warehouse, or rigged Hopper endpoint, physically deposit its multi-resource bundle!
	if logistics != null:
		var dep := logistics.deposit_manual_crate_bundle(drop_p, bundle, save, 6.0)
		if bool(dep.get("ok", false)):
			var n_dep: Node3D = _held_crate["node"]
			if n_dep != null and is_instance_valid(n_dep):
				n_dep.visible = false
			_held_crate["deposited"] = true
			if not cid.is_empty() and not (cid in save.deposited_crates):
				save.deposited_crates.append(cid)
			_held_crate = {}
			pilot_walk.drop_carry()
			audio_cues.sound("mooring")
			flash(str(dep.get("msg", "Deposited crate.")))
			_save_now()
			return
	var fy := _walk_floor_query(drop_p, pilot_walk.pos.y)
	if fy > -100.0:
		drop_p.y = fy
	else:
		drop_p = pilot_walk.pos
	_held_crate["held"] = false
	_held_crate["world_pos"] = drop_p
	var n: Node3D = _held_crate["node"]
	n.position = drop_p - FirstLightBay.CENTER
	n.visible = true
	var lbl := str(_held_crate["label"])
	_held_crate = {}
	pilot_walk.drop_carry()
	audio_cues.sound("mooring")
	flash("Set down %s." % lbl)

func _nearest_salvage_node(reach := 4.2) -> Dictionary:
	if bay == null:
		return {}
	var best := {}
	var best_d := reach
	for sn in bay.salvage_nodes:
		if int(sn.get("charges", 0)) <= 0:
			continue
		var wp: Vector3 = sn["world_pos"]
		if absf(wp.y - pilot_walk.pos.y) > 2.4:
			continue
		var d := Vector2(wp.x - pilot_walk.pos.x, wp.z - pilot_walk.pos.z).length()
		if d < best_d:
			best_d = d
			best = sn
	return best

func _harvest_salvage_node(sn: Dictionary) -> void:
	if sn.is_empty() or int(sn.get("charges", 0)) <= 0:
		return
	var pile_id := str(sn["id"])
	var units: Array[String] = FirstLightBay.pile_charge_units(sn.get("yield", {}) as Dictionary)
	var partial := int(save.source_partial_spent.get(pile_id, 0))
	var counts: Dictionary = {}
	for i in range(mini(partial, units.size()), units.size()):
		var rk := units[i]
		counts[rk] = int(counts.get(rk, 0)) + 1
	save.source_partial_spent.erase(pile_id)
	sn["charges"] = int(sn["charges"]) - 1
	save.salvage_spent[pile_id] = int(sn["max_charges"]) - int(sn["charges"])
	var parts: Array[String] = []
	for k in counts:
		var amt := int(counts[k])
		save.resources[k] = int(save.resources.get(k, 0)) + amt
		parts.append("+%d %s" % [amt, str(k).capitalize()])
	bay.sync_salvage_pile(sn)
	pilot_walk.swing_tool()
	audio_cues.sound("mooring")
	flash("Salvaged %s (%s)." % [str(sn["label"]), ", ".join(parts)])
	_save_now()

func _near_tide_rack(reach := 4.4) -> bool:
	if bay == null or save == null:
		return false
	if absf(FirstLightBay.TIDE_RACK_POS.y - pilot_walk.pos.y) > 2.4:
		return false
	return Vector2(FirstLightBay.TIDE_RACK_POS.x - pilot_walk.pos.x, FirstLightBay.TIDE_RACK_POS.z - pilot_walk.pos.z).length() <= reach

func _harvest_tide_rack() -> void:
	if save == null:
		return
	if save.tide_rack_stock.is_empty():
		var rem_s := maxi(1, roundi(maxf(0.0, float(save.tide_next_clock) - clock)))
		flash("Public Tide-Catch Rack is empty — next tide wash-up in ~%ds." % rem_s)
		audio_cues.sound("radio_click")
		return
	var mat := ""
	if logistics != null and logistics.has_method("consume_one_source_unit"):
		mat = str(logistics.consume_one_source_unit("node:" + FirstLightBay.TIDE_RACK_ID, save))
	elif not save.tide_rack_stock.is_empty():
		mat = str(save.tide_rack_stock.pop_front())
		bay.sync_tide_rack_visuals(save.tide_rack_stock)
	if mat.is_empty():
		return
	save.resources[mat] = mini(99999, int(save.resources.get(mat, 0)) + 1)
	pilot_walk.swing_tool()
	audio_cues.sound("mooring")
	flash("Gathered +1 %s from Public Tide-Catch Rack (%d/%d left)." % [mat.capitalize(), save.tide_rack_stock.size(), FirstLightBay.TIDE_RACK_CAP])
	_save_now()

func _any_modal_open() -> bool:
	return pause_open or settings_open or map_open or workbench_open or visitor_open or hub_open or cargo_load_open or hangar_open or sky_harbour_open or lanternmouth_desk_open or timetable_open

func _reset_build_pointer_state() -> void:
	_build_orbiting = false
	_build_panning = false
	_build_drag_px = 0.0
	_build_free_snap = false
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _is_pointer_over_hud(screen_pos: Vector2) -> bool:
	var panels: Array = []
	if cockpit_hud != null:
		panels.append(cockpit_hud.build_panel)
		panels.append(cockpit_hud.company_ribbon)
		panels.append(cockpit_hud.pills_row)
		panels.append(cockpit_hud.controls_panel)
		panels.append(cockpit_hud.controls_btn)
	if studio_panel != null:
		panels.append(studio_panel)
	for ctrl in panels:
		if ctrl is Control and (ctrl as Control).is_visible_in_tree():
			if (ctrl as Control).get_global_rect().has_point(screen_pos):
				return true
	return false

func _apply_build_drag(rel: Vector2) -> void:
	_build_drag_px += rel.length()
	if _build_orbiting:
		if town_author:
			_studio_moved = true
			studio_cam_yaw = wrapf(studio_cam_yaw + rel.x * 0.0045, -PI, PI)
			studio_cam_pitch = clampf(studio_cam_pitch - rel.y * 0.0040, -1.28, -0.10)
			_sync_studio_panel()
		else:
			_build_cam_user_orbited = true
			_build_cam_yaw = wrapf(_build_cam_yaw + rel.x * BUILD_ORBIT_SENS, -PI, PI)
			_build_cam_pitch = clampf(_build_cam_pitch + rel.y * BUILD_PITCH_SENS, BUILD_CAM_MIN_PITCH, BUILD_CAM_MAX_PITCH)
	elif _build_panning:
		if town_author:
			_studio_moved = true
			var s_fwd := Vector3(sin(studio_cam_yaw), 0.0, -cos(studio_cam_yaw))
			var s_right := Vector3(cos(studio_cam_yaw), 0.0, sin(studio_cam_yaw))
			studio_cam_pos += (-s_right * rel.x + s_fwd * rel.y) * 0.06
			_sync_studio_panel()
		else:
			_build_cam_user_orbited = true
			var b_fwd := Vector3(sin(_build_cam_yaw), 0.0, -cos(_build_cam_yaw))
			var b_right := Vector3(cos(_build_cam_yaw), 0.0, sin(_build_cam_yaw))
			var pan_scale := _build_cam_dist * 0.0014
			_build_cam_pan += (-b_right * rel.x + b_fwd * rel.y) * pan_scale
			var flat_pan := Vector2(_build_cam_pan.x, _build_cam_pan.z)
			if flat_pan.length() > BUILD_CAM_MAX_PAN:
				flat_pan = flat_pan.normalized() * BUILD_CAM_MAX_PAN
			_build_cam_pan = Vector3(flat_pan.x, 0.0, flat_pan.y)
			if _build_cam_focus_world().distance_to(_build_last_marker_focus) > 4.0:
				_refresh_socket_markers()

func _input(event: InputEvent) -> void:
	# Guarantee active camera orbit/pan drags NEVER get stuck if cursor sweeps or releases over a UI control.
	if not (_build_orbiting or _build_panning):
		return
	if not build_mode or _any_modal_open():
		_reset_build_pointer_state()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed and (mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE):
			_build_orbiting = false
			_build_panning = false
			_build_drag_px = 0.0
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _build_orbiting and (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT) == 0:
			_build_orbiting = false
			_build_drag_px = 0.0
			return
		if _build_panning and (mm.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT)) == 0:
			_build_panning = false
			_build_drag_px = 0.0
			return
		_apply_build_drag(mm.relative.limit_length(BUILD_MAX_MOUSE_DELTA))
		get_viewport().set_input_as_handled()

func _build_cam_focus_world() -> Vector3:
	var wf := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
	var lead := wf * 3.8 if not _build_cam_user_orbited else Vector3.ZERO
	var base := pilot_walk.pos + lead + _build_cam_pan
	return Vector3(base.x, pilot_walk.pos.y + 0.65 + clampf(build_y_offset * 0.4, -1.5, 6.0), base.z)

func _unhandled_input(event: InputEvent) -> void:
	if not build_mode or _any_modal_open():
		if _build_orbiting or _build_panning:
			_reset_build_pointer_state()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				if _is_pointer_over_hud(mb.position):
					return
				_build_drag_px = 0.0
				if mb.shift_pressed:
					_build_panning = true
					_build_orbiting = false
				else:
					_build_orbiting = true
					_build_panning = false
			else:
				_build_orbiting = false
				_build_panning = false
				_build_drag_px = 0.0
			return
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				if _is_pointer_over_hud(mb.position):
					return
				_build_panning = true
				_build_orbiting = false
				_build_drag_px = 0.0
			else:
				_build_panning = false
				_build_drag_px = 0.0
			return
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _is_pointer_over_hud(mb.position):
				return
			var dir_s := 1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			if mb.shift_pressed:
				var rot_step := (PI * 0.25) if (town_author and studio_tab == "stamps") else (PI * 0.5)
				build_yaw = wrapf(build_yaw + dir_s * rot_step, -PI, PI)
				_update_build_ghost()
				_update_hud(0.0)
			elif town_author:
				_studio_moved = true
				var fwd_s := Vector3(sin(studio_cam_yaw) * cos(studio_cam_pitch), sin(studio_cam_pitch), -cos(studio_cam_yaw) * cos(studio_cam_pitch)).normalized()
				studio_cam_pos += fwd_s * (dir_s * 5.5)
				studio_cam_pos.y = clampf(studio_cam_pos.y, 4.0, 180.0)
				_update_build_ghost()
				_update_hud(0.0)
				_sync_studio_panel()
			else:
				_build_cam_dist = clampf(_build_cam_dist - dir_s * 1.8, BUILD_CAM_MIN_DIST, BUILD_CAM_MAX_DIST)
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if _build_orbiting or _build_panning or _is_pointer_over_hud(mb.position):
				return
			_build_mouse_active = true
			_build_mouse_pos = mb.position
			if town_author and studio_tab == "stamps":
				_try_place_active_stamp()
			else:
				_try_place_active_piece()
			_update_hud(0.0)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _build_orbiting and (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT) == 0:
			_build_orbiting = false
		if _build_panning and (mm.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT)) == 0:
			_build_panning = false
		if _build_orbiting or _build_panning:
			_apply_build_drag(mm.relative.limit_length(BUILD_MAX_MOUSE_DELTA))
			return
		if _is_pointer_over_hud(mm.position):
			return
		_build_mouse_active = true
		_build_mouse_pos = mm.position
		_update_build_ghost()
		_update_hud(0.0)

func raycast_build_cursor(screen_pos: Vector2, max_reach := 42.0) -> Dictionary:
	if cam == null:
		return {"hit": false, "pos": Vector3.ZERO}
	var ro := cam.project_ray_origin(screen_pos)
	var rd := cam.project_ray_normal(screen_pos)
	if rd.length_squared() < 0.001:
		return {"hit": false, "pos": Vector3.ZERO}
	var anchor_p: Vector3 = pilot_walk.pos if not town_author else cam.global_position
	var best_t := 99999.0
	var best_pos := Vector3.ZERO
	var found := false
	# 1) Check intersection against existing placed KitPiece walkable decks first
	if bay_builder != null and absf(rd.y) > 0.01:
		for p in bay_builder.placed:
			if str(p.get("state", "complete")) != "complete":
				continue
			var kp := KitCatalog.get_piece(str(p["kit_id"]))
			if kp == null or kp.walkable_half == Vector2.ZERO:
				continue
			var ppos: Vector3 = p["pos"]
			var top_y := ppos.y + float(kp.walkable_top_y) + build_y_offset
			var t := (top_y - ro.y) / rd.y
			if t > 0.5 and t < best_t:
				var hp := ro + rd * t
				if Vector2(hp.x - anchor_p.x, hp.z - anchor_p.z).length() <= max_reach:
					var lp: Vector3 = Basis(Vector3.UP, float(p["yaw"])) * (hp - ppos)
					if absf(lp.x) <= kp.walkable_half.x + 0.5 and absf(lp.z) <= kp.walkable_half.y + 0.5:
						best_t = t
						best_pos = Vector3(hp.x, top_y, hp.z)
						found = true
	# 2) Check elevated natural ledges (Cliff Lookout & authored TerrainStamp plateaus) when not elevation-nudged
	if absf(build_y_offset) < 0.05 and absf(rd.y) > 0.01:
		var cand_ys: Array[float] = [FirstLightBay.LOOKOUT_Y]
		if terrain_stamps != null:
			for st in terrain_stamps.placed:
				var ty := float(st.get("top_y", -1000.0))
				if ty > 2.5 and not (ty in cand_ys):
					cand_ys.append(ty)
		for cy in cand_ys:
			var t_el := (cy - ro.y) / rd.y
			if t_el > 0.5 and t_el < best_t:
				var hp := ro + rd * t_el
				if Vector2(hp.x - anchor_p.x, hp.z - anchor_p.z).length() <= max_reach:
					var gy := bay_builder.ground_support_y(hp, save) if bay_builder != null else -1000.0
					if gy > 2.0 and absf(gy - cy) <= 0.75:
						best_t = t_el
						best_pos = Vector3(hp.x, gy, hp.z)
						found = true
	# 2b) LB-3 · Terrain Slope Raycast for Lanternmouth Bay relief slopes (0..46.6 m) via ShoreContact.TERRAIN + analytical fallback!
	var hit_lm_slope := false
	if absf(build_y_offset) < 0.05 and LanternmouthTerrain.is_in_bounds(anchor_p, 80.0):
		var hit_lm := false
		var lm_pt := Vector3.ZERO
		var lm_t := 99999.0
		if shore != null and shore.has_method("trace"):
			var thit: Dictionary = shore.trace(ro, ro + rd * (max_reach * 2.2), ShoreContact.TERRAIN)
			if not thit.is_empty():
				var hp_t: Vector3 = thit["position"] as Vector3
				var n_t: Vector3 = thit.get("normal", Vector3.UP) as Vector3
				if LanternmouthTerrain.is_in_bounds(hp_t, 0.0) and n_t.y >= 0.58 and Vector2(hp_t.x - anchor_p.x, hp_t.z - anchor_p.z).length() <= max_reach:
					lm_t = ro.distance_to(hp_t)
					lm_pt = hp_t
					hit_lm = true
		if not hit_lm:
			# Deterministic heightfield ray-march fallback (works identically headless & when HeightMapShape is mid-frame)
			var prev_s := 1.0
			var prev_d := (ro + rd * prev_s).y - LanternmouthTerrain.raw_floor_at(ro + rd * prev_s)
			var max_s := max_reach * 2.0
			var s_cur := 2.2
			while s_cur <= max_s:
				var p_s := ro + rd * s_cur
				if LanternmouthTerrain.is_in_bounds(p_s, 0.0):
					var d_s := p_s.y - LanternmouthTerrain.raw_floor_at(p_s)
					if d_s <= 0.0 and prev_d > 0.0:
						var frac := prev_d / maxf(0.001, prev_d - d_s)
						var exact_s := lerpf(prev_s, s_cur, frac)
						var hp_a := ro + rd * exact_s
						var gy_a := LanternmouthTerrain.raw_floor_at(hp_a)
						if gy_a >= 0.20 and Vector2(hp_a.x - anchor_p.x, hp_a.z - anchor_p.z).length() <= max_reach:
							lm_t = exact_s
							lm_pt = Vector3(hp_a.x, gy_a, hp_a.z)
							hit_lm = true
						break
					prev_s = s_cur
					prev_d = d_s
				s_cur += 1.2
		if hit_lm and lm_t < best_t:
			best_t = lm_t
			best_pos = lm_pt
			found = true
			hit_lm_slope = true
	# 3) Intersect primary build plane (player floor height or First Light wharf waterline + elevation nudge)
	# Never overwrite a valid Lanternmouth relief slope hit with a mid-air flat floor_y plane when aiming downhill!
	var base_y := (pilot_walk.floor_y if pilot_walk.grounded else FirstLightBay.DECK_Y) + build_y_offset
	if not hit_lm_slope and absf(rd.y) > 0.01:
		var t_plane := (base_y - ro.y) / rd.y
		if t_plane > 0.5 and (not found or t_plane < best_t):
			var hp := ro + rd * t_plane
			var delta := Vector3(hp.x - anchor_p.x, 0.0, hp.z - anchor_p.z)
			if delta.length() > max_reach:
				hp = Vector3(anchor_p.x, base_y, anchor_p.z) + delta.normalized() * max_reach
			var gy := bay_builder.ground_support_y(hp, save) if bay_builder != null else -1000.0
			if gy > -100.0 and absf(build_y_offset) < 0.1 and absf(gy - hp.y) <= 2.4:
				hp.y = gy
			best_pos = hp
			found = true
	return {"hit": found, "pos": best_pos}

func set_build_mode(enabled: bool) -> void:
	_reset_build_pointer_state()
	build_mode = enabled and mode == "foot"
	if build_mode:
		cam.set_meta(&"building", true)
	else:
		cam.remove_meta(&"building")
	if build_mode and cockpit_hud != null:
		cockpit_hud.set_build_category("all")
	build_y_offset = 0.0
	_build_mouse_active = false
	_build_cam_pan = Vector3.ZERO
	_build_cam_user_orbited = false
	_build_cam_yaw = pilot_walk.yaw
	_build_cam_pitch = 0.68
	_build_cam_dist = 14.5
	if not build_mode:
		if _build_ghost != null and is_instance_valid(_build_ghost):
			_build_ghost.queue_free()
		_build_ghost = null
		_build_ghost_id = ""
		if _snap_highlight != null and is_instance_valid(_snap_highlight):
			_snap_highlight.visible = false
		if _ghost_arrow != null and is_instance_valid(_ghost_arrow):
			_ghost_arrow.visible = false
		for c in _socket_markers.get_children():
			c.queue_free()
		_refresh_company_ribbon()
		return
	_update_build_ghost()
	_refresh_socket_markers()
	_refresh_company_ribbon()
	flash("Build Mode (%s) · RMB Orbit · MMB/Shift+RMB Pan · Wheel Zoom · Q/E Rotate · LMB/F Place · V Stake Site · Esc Exit." % ("TOWN STUDIO" if town_author else "Standard"))

func set_town_author(enabled: bool) -> void:
	_reset_build_pointer_state()
	town_author = enabled
	if enabled:
		studio_tab = "kit"
		_studio_moved = false
		var wf := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
		studio_cam_pos = pilot_walk.pos - wf * 14.0 + Vector3.UP * 14.0
		studio_cam_yaw = pilot_walk.yaw
		studio_cam_pitch = -0.45
		if not build_mode and mode == "foot":
			set_build_mode(true)
		elif build_mode:
			_update_build_ghost()
		if studio_panel != null:
			studio_panel.select_tab("kit")
			studio_panel.visible = true
			_sync_studio_panel()
		if cockpit_hud != null and cockpit_hud.get("radio_card") != null:
			cockpit_hud.radio_card.visible = false
	else:
		if studio_panel != null:
			studio_panel.visible = false
		if _stamp_ghost != null and is_instance_valid(_stamp_ghost):
			_stamp_ghost.queue_free()
			_stamp_ghost = null
		if build_mode:
			_update_build_ghost()
	flash("World & Town Studio (F9): %s (Free-fly cam, Terrain Stamps & JSON v2 Prefabs)." % ("ON" if town_author else "OFF"))

func _available_prefab_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in ProcgenFrontier.CURATED_PREFAB_PATHS:
		if FileAccess.file_exists(p):
			out.append({"name": p.get_file().get_basename(), "path": p, "source": "built-in"})
	var udir := DirAccess.open("user://prefabs")
	if udir != null:
		udir.list_dir_begin()
		var fn := udir.get_next()
		while not fn.is_empty():
			if fn.ends_with(".json"):
				out.append({"name": fn.get_basename(), "path": "user://prefabs/" + fn, "source": "user"})
			fn = udir.get_next()
		udir.list_dir_end()
	return out

func _sync_studio_panel() -> void:
	if studio_panel == null or not town_author:
		return
	var sc := terrain_stamps.placed.size() if terrain_stamps != null else 0
	var pc := bay_builder.placed.size() if bay_builder != null else 0
	studio_panel.sync_studio(build_idx, studio_stamp_kind, studio_scale_w, studio_scale_h, studio_cam_pos, sc, pc, _available_prefab_entries())

func _on_studio_tab_changed(tid: String) -> void:
	studio_tab = tid
	_update_build_ghost()
	_sync_studio_panel()

func _studio_cursor_pos() -> Vector3:
	if _build_mouse_active and cam != null:
		var rc := raycast_build_cursor(_build_mouse_pos, 220.0 if town_author else 42.0)
		if bool(rc.get("hit", false)):
			return rc["pos"] as Vector3
	if town_author and _studio_moved:
		var fwd := Vector3(sin(studio_cam_yaw) * cos(studio_cam_pitch), sin(studio_cam_pitch), -cos(studio_cam_yaw) * cos(studio_cam_pitch)).normalized()
		var plane_y := FirstLightBay.DECK_Y + build_y_offset
		if fwd.y < -0.05:
			var t := clampf((plane_y - studio_cam_pos.y) / fwd.y, 4.0, 180.0)
			var hp := studio_cam_pos + fwd * t
			var gy := bay_builder.ground_support_y(hp, save) if bay_builder != null else -1000.0
			if gy > -100.0 and absf(build_y_offset) < 0.1:
				hp.y = gy
			return hp
		return Vector3(studio_cam_pos.x + sin(studio_cam_yaw) * 28.0, plane_y, studio_cam_pos.z - cos(studio_cam_yaw) * 28.0)
	var wf := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
	var c_pos: Vector3 = pilot_walk.pos + wf * 4.8
	c_pos.y = (pilot_walk.floor_y if pilot_walk.grounded else FirstLightBay.DECK_Y) + build_y_offset
	return c_pos

func _try_place_active_stamp() -> Dictionary:
	if terrain_stamps == null:
		return {}
	var cp := _studio_cursor_pos()
	var rec := terrain_stamps.place_stamp(studio_stamp_kind, cp, build_yaw, studio_scale_w, studio_scale_h, save)
	if not rec.is_empty():
		audio_cues.sound("mooring")
		var msg := "Stamped %s (%.1fx%.1f) at (%.0f, %.0f)." % [studio_stamp_kind, studio_scale_w, studio_scale_h, cp.x, cp.z]
		flash(msg)
		if studio_panel != null:
			studio_panel.set_status(msg)
		_sync_studio_panel()
		_save_now()
	return rec

func _try_remove_nearest_stamp() -> Dictionary:
	if terrain_stamps == null:
		return {"ok": false}
	var cp := _studio_cursor_pos()
	var res := terrain_stamps.remove_nearest(cp, 55.0, save)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		var msg := "Removed Terrain Stamp: %s." % str(res.get("label", ""))
		flash(msg)
		if studio_panel != null:
			studio_panel.set_status(msg)
		_sync_studio_panel()
		_save_now()
	else:
		flash(str(res.get("reason", "No stamp nearby.")))
	return res

func _on_studio_action(action_id: String, payload: String) -> void:
	if action_id == "place_stamp":
		if not payload.is_empty():
			studio_stamp_kind = payload
		_try_place_active_stamp()
	elif action_id == "remove_stamp":
		_try_remove_nearest_stamp()
	elif action_id == "save_prefab":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://prefabs"))
		var out_p := "user://prefabs/%s.json" % (payload if not payload.is_empty() else "studio_bay")
		if save_town_prefab(payload, out_p, FirstLightBay.CENTER) == OK:
			var msg := "Saved JSON v2 Prefab -> %s" % out_p
			flash(msg)
			if studio_panel != null:
				studio_panel.set_status(msg)
			_sync_studio_panel()
	elif action_id == "stamp_prefab":
		var cp := _studio_cursor_pos()
		var cnt := load_town_prefab(payload, Vector3(cp.x, 0.0, cp.z), build_yaw, false)
		var msg := "Stamped prefab %s (%d pieces + terrain)." % [payload.get_file().get_basename(), cnt]
		flash(msg)
		if studio_panel != null:
			studio_panel.set_status(msg)
		_sync_studio_panel()
		_save_now()

func save_town_prefab(prefab_name: String, path: String, origin := FirstLightBay.CENTER) -> Error:
	if bay_builder == null:
		return ERR_UNAVAILABLE
	return bay_builder.save_prefab_file(prefab_name, path, origin, terrain_stamps)

func load_town_prefab(path: String, origin := FirstLightBay.CENTER, rot_yaw := 0.0, replace := true) -> int:
	if bay_builder == null:
		return 0
	var count: int = bay_builder.load_prefab_file(path, origin, rot_yaw, replace, save, terrain_stamps)
	for rec in bay_builder.placed:
		npr.convert_subtree(rec.get("node"))
	if build_mode:
		_refresh_socket_markers()
	if town_author:
		_sync_studio_panel()
	return count

func _active_kit_piece() -> Resource:
	var pieces: Array = KitCatalog.all_pieces()
	if pieces.is_empty():
		return null
	return pieces[clampi(build_idx, 0, pieces.size() - 1)]

func _update_build_ghost() -> void:
	if not build_mode or bay_builder == null:
		return
	var cursor: Vector3 = _studio_cursor_pos()
	if town_author and studio_tab == "stamps":
		if _build_ghost != null and is_instance_valid(_build_ghost):
			_build_ghost.visible = false
		if _stamp_ghost == null or not is_instance_valid(_stamp_ghost):
			_stamp_ghost = MeshInstance3D.new()
			_stamp_ghost.name = "StampGhostPreview"
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color("#46efc0", 0.38)
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.emission_enabled = true
			gm.emission = Color("#46efc0")
			gm.emission_energy_multiplier = 0.85
			_stamp_ghost.material_override = gm
			add_child(_stamp_ghost)
		var meta: Dictionary = TerrainStampManager.STAMP_META.get(studio_stamp_kind, TerrainStampManager.STAMP_META["plateau"])
		var h: float = float(meta["height"]) * studio_scale_h
		var w: float = (float(meta["half"].x) * 2.0 if meta.has("half") else (float(meta["span"]) if meta.has("span") else float(meta["radius"]) * 2.0)) * studio_scale_w
		var d: float = (float(meta["half"].y) * 2.0 if meta.has("half") else w * 0.75) * studio_scale_w
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		_stamp_ghost.mesh = bm
		_stamp_ghost.visible = true
		_stamp_ghost.position = Vector3(cursor.x, h * 0.5, cursor.z)
		_stamp_ghost.rotation.y = -build_yaw
		_build_ghost_pos = Vector3(cursor.x, 0.0, cursor.z)
		_build_ghost_valid = true
		_build_ghost_support = "STAMP %.1fx%.1f" % [studio_scale_w, studio_scale_h]
		return
	if _stamp_ghost != null and is_instance_valid(_stamp_ghost):
		_stamp_ghost.visible = false
	var kp: Resource = _active_kit_piece()
	if kp == null:
		return
	var snap_reach := 3.2 if _build_mouse_active else 4.8
	var snap: Dictionary = bay_builder.resolve_snap(cursor, build_yaw, kp, snap_reach, _build_free_snap)
	_build_ghost_pos = snap["pos"]
	_build_ghost_yaw = float(snap["yaw"])
	_build_ghost_snapped = bool(snap["snapped"])
	_build_ghost_snap_pos = snap.get("socket_pos", Vector3.ZERO) as Vector3
	_build_ghost_socket_type = str(snap.get("socket_type", "structural"))
	_build_ghost_auto_rot = bool(snap.get("auto_rotated", false))
	var chk: Dictionary = bay_builder.can_place(kp, _build_ghost_pos, town_author, save.resources, save.unlocked_blueprints, save, boss_mode)
	_build_ghost_valid = bool(chk["ok"])
	_build_ghost_reason = str(chk["reason"])
	_build_ghost_support = str(chk.get("support", ""))
	var stake_chk: Dictionary = bay_builder.can_stake(kp, _build_ghost_pos, save.unlocked_blueprints, save, false, boss_mode) if not town_author else {"ok": false, "support": ""}
	_build_ghost_can_stake = bool(stake_chk.get("ok", false))
	_build_ghost_stake_support = str(stake_chk.get("support", ""))
	var ghost_ok_vis := _build_ghost_valid or _build_ghost_can_stake
	if _build_ghost == null or not is_instance_valid(_build_ghost) or _build_ghost_id != str(kp.id):
		if _build_ghost != null and is_instance_valid(_build_ghost):
			_build_ghost.queue_free()
		_build_ghost_id = str(kp.id)
		_build_ghost = KitVisuals.build_piece_node(_build_ghost_id, true, ghost_ok_vis)
		add_child(_build_ghost)
	else:
		_build_ghost.visible = true
		KitVisuals.update_ghost_tint(_build_ghost, ghost_ok_vis)
	_build_ghost.position = _build_ghost_pos
	_build_ghost.rotation.y = -_build_ghost_yaw
	# Highlight active snapped socket ring in bright gold so magnetic snap lock is unmistakable
	if _snap_highlight == null or not is_instance_valid(_snap_highlight):
		_snap_highlight = KitVisuals.build_snap_highlight()
		add_child(_snap_highlight)
	_snap_highlight.visible = _build_ghost_snapped
	if _build_ghost_snapped:
		_snap_highlight.position = _build_ghost_snap_pos
	# Floating forward orientation chevron above the ghost piece
	if _ghost_arrow == null or not is_instance_valid(_ghost_arrow):
		_ghost_arrow = KitVisuals.build_orientation_chevron(ghost_ok_vis)
		add_child(_ghost_arrow)
	else:
		KitVisuals.update_ghost_tint(_ghost_arrow, ghost_ok_vis)
	_ghost_arrow.visible = true
	var fp_h: float = maxf(1.4, float(kp.footprint.y))
	_ghost_arrow.position = _build_ghost_pos + Vector3(0.0, fp_h * 0.55 + 0.45, 0.0)
	_ghost_arrow.rotation.y = -_build_ghost_yaw

func _refresh_socket_markers() -> void:
	if _socket_markers == null or bay_builder == null:
		return
	for c in _socket_markers.get_children():
		c.queue_free()
	if not build_mode:
		return
	var focus_pt := _build_cam_focus_world()
	_build_last_marker_focus = focus_pt
	var kp: Resource = _active_kit_piece()
	var socket_colors := {
		"structural": Color("#46efc0"),
		"shaft": Color("#ffbf38"),
		"belt": Color("#e87d3c"),
		"cable": Color("#4de2ff"),
		"rail": Color("#d0dce8"),
		"water_intake": Color("#38b8ff"),
		"steam_pipe": Color("#f5d7b0"),
	}
	var ring_mats: Dictionary = {}
	var ring := TorusMesh.new()
	ring.inner_radius = 0.28
	ring.outer_radius = 0.44
	ring.rings = 16
	ring.ring_segments = 6
	var by_type: Dictionary = {}
	for ws in bay_builder.open_world_sockets(kp):
		var wp: Vector3 = ws["world_pos"]
		if wp.distance_to(focus_pt) > 44.0 and wp.distance_to(pilot_walk.pos) > 44.0:
			continue
		var stype := str(ws.get("socket_type", "structural"))
		if not ring_mats.has(stype):
			var c_st: Color = socket_colors.get(stype, Color("#46efc0"))
			var m_st := StandardMaterial3D.new()
			m_st.albedo_color = Color(c_st.r, c_st.g, c_st.b, 0.82)
			m_st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m_st.emission_enabled = true
			m_st.emission = c_st
			m_st.emission_energy_multiplier = 1.65
			ring_mats[stype] = m_st
		if not by_type.has(stype):
			by_type[stype] = []
		(by_type[stype] as Array).append(wp + Vector3.UP * 0.10)
	for stype_k in by_type:
		var pts_s: Array = by_type[stype_k]
		var mm_s := MultiMesh.new()
		mm_s.transform_format = MultiMesh.TRANSFORM_3D
		mm_s.mesh = ring
		mm_s.instance_count = pts_s.size()
		for si in pts_s.size():
			mm_s.set_instance_transform(si, Transform3D(Basis.IDENTITY, pts_s[si] as Vector3))
		var mmi_s := MultiMeshInstance3D.new()
		mmi_s.name = "SocketRings_" + str(stype_k)
		mmi_s.multimesh = mm_s
		mmi_s.material_override = ring_mats[stype_k] as StandardMaterial3D
		mmi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_socket_markers.add_child(mmi_s)

func _try_stake_active_piece() -> bool:
	_update_build_ghost()
	var kp: Resource = _active_kit_piece()
	if kp == null:
		return false
	var chk: Dictionary = bay_builder.can_stake(kp, _build_ghost_pos, save.unlocked_blueprints, save, false, boss_mode)
	if not bool(chk["ok"]):
		flash(str(chk.get("reason", "Cannot stake construction site here.")))
		audio_cues.sound("radio_click")
		return false
	var rec: Dictionary = bay_builder.stake_site(str(kp.id), _build_ghost_pos, _build_ghost_yaw, save, false, boss_mode)
	if rec.is_empty():
		return false
	npr.convert_subtree(rec.get("node"))
	if logistics != null:
		logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
	if visitors != null:
		visitors.rebuild_nav_graph(bay, bay_builder, save)
		if bay != null and bay.has_method("sync_society_visuals"):
			bay.sync_society_visuals(save, bay_builder, npr)
	BayEngineering.sync_frontier_sites(save)
	if engineering != null:
		engineering.sync_from_save(save)
	if power_net != null:
		power_net.step(0.0, clock, sky_clock, save, bay_builder)
		_power_summary = power_net.hud_summary()
	if industry != null:
		industry.step(0.0, save, bay_builder, power_net, logistics)
		_industry_summary = industry.hud_summary(save)
	if freight != null:
		freight.ensure_visuals(save, bay_builder)
		freight.step(0.0, save, bay_builder, power_net, logistics, visitors)
		_freight_summary = freight.hud_summary(save)
	if skycars != null:
		skycars.ensure_visuals(save, bay_builder)
		skycars.step(0.0, clock, sky_clock, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null)
		_skycar_summary = skycars.hud_summary(save)
	if frontier_content != null:
		frontier_content.sync_from_save(save, bay_builder)
	if sky_harbour != null:
		sky_harbour.sync_from_save(save, carrier, bay_builder, fortress)
	if fleet != null:
		fleet.rebuild_from_save(save, bay_builder)
	if bay_ambience != null:
		bay_ambience.rebuild_bay_effects(bay_builder, save)
	_sync_frontier_visibility()
	if nav_beacons != null:
		nav_beacons.sync_player_outpost_beacons(bay_builder)
	_refresh_socket_markers()
	_update_build_ghost()
	audio_cues.sound("mooring")
	flash("Staked %s site (%s) — haul by cable/crane or hand-deliver [F]." % [str(kp.display_name), kp.cost_text()])
	_save_now()
	return true

func _interact_staged_site(site: Dictionary) -> bool:
	if site.is_empty() or bay_builder == null:
		return false
	var pid := str(site["id"])
	var site_eid := "site:" + pid
	var kp := KitCatalog.get_piece(str(site["kit_id"]))
	var sname: String = str(kp.display_name) if kp != null else str(site["kit_id"])
	var pad_buf: Array = logistics.node_buffers.get(site_eid, []) if logistics != null else []
	var rsite_s := BayEngineering.site_at_pos(site["pos"] as Vector3)
	if bay_builder.site_materials_ready(site):
		# Reclaim any excess buffered pad crates & refund attached cable spools before assembly removes the site endpoint (zero loss!)
		if logistics != null:
			logistics.reclaim_piece_cargo(pid, save)
			logistics.remove_links_for_piece(pid, save, false)
		if engineering != null:
			engineering.sync_from_save(save)
		if frontier_content != null:
			frontier_content.sync_from_save(save)
		if rig_anchor_id == site_eid:
			rig_anchor_id = ""
		var a_res: Dictionary = bay_builder.assemble_site(pid, save, 1.0)
		if bool(a_res.get("completed", false)):
			if a_res.get("node") != null:
				npr.convert_subtree(a_res.get("node"))
			if logistics != null:
				logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
			if visitors != null:
				visitors.evaluate_tier(save, bay_builder, bay)
				visitors.rebuild_nav_graph(bay, bay_builder, save)
				if bay != null and bay.has_method("sync_society_visuals"):
					bay.sync_society_visuals(save, bay_builder, npr)
			if bay_ambience != null:
				bay_ambience.rebuild_bay_effects(bay_builder, save)
			_sync_frontier_visibility()
			if nav_beacons != null:
				nav_beacons.sync_player_outpost_beacons(bay_builder)
			if fleet != null:
				_swap_craft_visual(save.craft_id)
				fleet.rebuild_from_save(save, bay_builder)
			if str(site.get("kit_id", "")) == "hangar_slip":
				var h_rc := NeighbourHubs.on_hangar_built(save, clock)
				if not h_rc.is_empty():
					show_radio(str(h_rc["body"]), str(h_rc["speaker"]), str(h_rc["title"]))
			if sky_harbour != null:
				sky_harbour.sync_from_save(save, carrier, bay_builder, fortress)
			if frontier_content != null:
				frontier_content.sync_from_save(save, bay_builder)
			if power_net != null:
				power_net.step(0.0, clock, sky_clock, save, bay_builder)
				_power_summary = power_net.hud_summary()
			if industry != null:
				industry.step(0.0, save, bay_builder, power_net, logistics)
				_industry_summary = industry.hud_summary(save)
			pilot_walk.swing_tool()
			audio_cues.sound("mooring")
			flash(str(a_res.get("msg", "Assembled %s!" % sname)))
			_save_now()
			return true
		return false
	# Unambiguous pad-full clearance: if the delivery pad is full (blocking crane hook!), [F] clears 1 excess crate FIRST!
	if logistics != null and pad_buf.size() >= BayLogistics.PAD_BUFFER_CAP:
		if not rsite_s.is_empty() and BayEngineering.rack_total_count(save, rsite_s) >= BayEngineering.RACK_CAP:
			flash("%s Staging Rack is full — build or clear rack space before emptying delivery pad." % str(BayEngineering.site_by_id(rsite_s).get("short", rsite_s)))
			audio_cues.sound("radio_click")
			return true
		var taken_full: String = logistics.take_from_pad(site_eid)
		if not taken_full.is_empty():
			if not rsite_s.is_empty():
				BayEngineering.deposit_crate_to_rack(save, rsite_s, taken_full, 1)
				if engineering != null:
					engineering.sync_from_save(save)
				if frontier_content != null:
					frontier_content.sync_from_save(save)
			else:
				save.resources[taken_full] = mini(99999, int(save.resources.get(taken_full, 0)) + 1)
			logistics.sync_stockpiles(save)
			pilot_walk.swing_tool()
			audio_cues.sound("mooring")
			flash("Cleared +1 %s from full %s delivery pad (%d/%d left — crane hook freed)." % [taken_full.capitalize(), sname, pad_buf.size(), BayLogistics.PAD_BUFFER_CAP])
			_save_now()
			return true
	# Otherwise check if player has a needed material in stock (local Staging Rack on remote sites, NEVER home warehouse!)
	var needs: Dictionary = bay_builder.site_needed_counts(site)
	for nk in needs:
		if not rsite_s.is_empty():
			if BayEngineering.debit_rack(save, rsite_s, {str(nk): 1}):
				var d_res_r: Dictionary = bay_builder.deliver_to_site(pid, str(nk), save, 1)
				if engineering != null:
					engineering.sync_from_save(save)
				if frontier_content != null:
					frontier_content.sync_from_save(save)
				if logistics != null:
					logistics.sync_stockpiles(save)
				pilot_walk.swing_tool()
				audio_cues.sound("mooring")
				flash(str(d_res_r.get("msg", "Delivered +1 %s from %s Rack to %s site." % [str(nk).capitalize(), str(BayEngineering.site_by_id(rsite_s).get("short", rsite_s)), sname])))
				_save_now()
				return true
		elif int(save.resources.get(nk, 0)) > 0:
			save.resources[nk] = int(save.resources[nk]) - 1
			var d_res: Dictionary = bay_builder.deliver_to_site(pid, str(nk), save, 1)
			if logistics != null:
				logistics.sync_stockpiles(save)
			pilot_walk.swing_tool()
			audio_cues.sound("mooring")
			flash(str(d_res.get("msg", "Delivered +1 %s to %s site." % [str(nk).capitalize(), sname])))
			_save_now()
			return true
	# If player lacks needed material but excess crates sit on the pad, clear 1 crate off the pad!
	if logistics != null and not pad_buf.is_empty():
		if not rsite_s.is_empty() and BayEngineering.rack_total_count(save, rsite_s) >= BayEngineering.RACK_CAP:
			flash("%s Staging Rack is full — free rack space before clearing delivery pad." % str(BayEngineering.site_by_id(rsite_s).get("short", rsite_s)))
			audio_cues.sound("radio_click")
			return true
		var taken: String = logistics.take_from_pad(site_eid)
		if not taken.is_empty():
			if not rsite_s.is_empty():
				BayEngineering.deposit_crate_to_rack(save, rsite_s, taken, 1)
				if engineering != null:
					engineering.sync_from_save(save)
				if frontier_content != null:
					frontier_content.sync_from_save(save)
			else:
				save.resources[taken] = mini(99999, int(save.resources.get(taken, 0)) + 1)
			logistics.sync_stockpiles(save)
			pilot_walk.swing_tool()
			audio_cues.sound("mooring")
			flash("Cleared +1 %s from %s delivery pad (%d/%d left)." % [taken.capitalize(), sname, pad_buf.size(), BayLogistics.PAD_BUFFER_CAP])
			_save_now()
			return true
	var need_k: String = bay_builder.site_needed_resource(site)
	if not rsite_s.is_empty():
		flash("%s site needs %s — fly & unload materials into %s Staging Rack [F]." % [sname, need_k.capitalize(), str(BayEngineering.site_by_id(rsite_s).get("short", rsite_s))])
	else:
		flash("%s site needs %s — haul via cable/crane or gather at Tide Rack." % [sname, need_k.capitalize()])
	audio_cues.sound("radio_click")
	return true

func _try_place_active_piece() -> bool:
	_update_build_ghost()
	var kp: Resource = _active_kit_piece()
	if kp == null or not _build_ghost_valid:
		if kp != null and (not town_author) and (not boss_mode):
			if bool(kp.requires_blueprint) and not (str(kp.id) in save.unlocked_blueprints):
				var v_hid_p := KitCatalog.blueprint_vendor_hub_id(str(kp.id))
				var v_name_p := _pin_hub_by_id(v_hid_p)
				var pin_suffix := " [Compass -> %s]" % v_name_p if not v_name_p.is_empty() else ""
				flash("Locked Blueprint: buy %s at %s%s." % [str(kp.display_name), KitCatalog.blueprint_source_label(str(kp.id)), pin_suffix])
				audio_cues.sound("radio_click")
				return false
			var rsite_p := BayEngineering.site_at_pos(_build_ghost_pos)
			var pool_p: Dictionary = BayEngineering.rack_items(save, rsite_p) if not rsite_p.is_empty() else save.resources
			var m_guide_p := KitCatalog.missing_materials_guide(kp, pool_p, not rsite_p.is_empty())
			if not bool(m_guide_p["ready"]):
				flash("Missing %s — %s (or [V] Stake Site / [F8] Boss Mode)." % [str(m_guide_p["missing_short"]), str(m_guide_p["first_how"])])
				audio_cues.sound("radio_click")
				return false
		flash(_build_ghost_reason if not _build_ghost_reason.is_empty() else "Cannot place here.")
		return false
	var rec: Dictionary = bay_builder.place_piece(str(kp.id), _build_ghost_pos, _build_ghost_yaw, town_author, save, boss_mode)
	if rec.is_empty():
		return false
	npr.convert_subtree(rec.get("node"))
	if logistics != null:
		logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
	if visitors != null:
		visitors.evaluate_tier(save, bay_builder, bay)
		visitors.rebuild_nav_graph(bay, bay_builder, save)
		if bay != null and bay.has_method("sync_society_visuals"):
			bay.sync_society_visuals(save, bay_builder, npr)
	if bay_ambience != null:
		bay_ambience.rebuild_bay_effects(bay_builder, save)
	if nav_beacons != null:
		nav_beacons.sync_player_outpost_beacons(bay_builder)
	if fleet != null:
		_swap_craft_visual(save.craft_id)
		fleet.rebuild_from_save(save, bay_builder)
	if str(kp.id) == "hangar_slip":
		var h_rc := NeighbourHubs.on_hangar_built(save, clock)
		if not h_rc.is_empty():
			show_radio(str(h_rc["body"]), str(h_rc["speaker"]), str(h_rc["title"]))
	if sky_harbour != null:
		sky_harbour.sync_from_save(save, carrier, bay_builder, fortress)
	if civic != null:
		civic.sync_from_save(save, bay_builder)
		if civic.nav_dirty and visitors != null:
			civic.nav_dirty = false
			visitors.rebuild_nav_graph(bay, bay_builder, save)
	BayEngineering.sync_frontier_sites(save)
	if engineering != null:
		engineering.sync_from_save(save)
	if power_net != null:
		power_net.step(0.0, clock, sky_clock, save, bay_builder)
		_power_summary = power_net.hud_summary()
	if industry != null:
		industry.step(0.0, save, bay_builder, power_net, logistics)
		_industry_summary = industry.hud_summary(save)
	if freight != null:
		freight.ensure_visuals(save, bay_builder)
		freight.step(0.0, save, bay_builder, power_net, logistics, visitors)
		_freight_summary = freight.hud_summary(save)
	if skycars != null:
		skycars.ensure_visuals(save, bay_builder)
		skycars.step(0.0, clock, sky_clock, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null)
		_skycar_summary = skycars.hud_summary(save)
	if frontier_content != null:
		frontier_content.sync_from_save(save, bay_builder)
	_sync_frontier_visibility()
	_refresh_socket_markers()
	_update_build_ghost()
	audio_cues.sound("mooring")
	flash("Placed %s (%d total pieces)." % [str(kp.display_name), bay_builder.placed.size()])
	_save_now()
	return true

func _try_deconstruct_nearest() -> bool:
	if bay_builder == null:
		return false
	var rec: Dictionary = {}
	if _build_mouse_active:
		rec = bay_builder.nearest_placed(_build_ghost_pos, 4.2)
	if rec.is_empty():
		var wf := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
		var probe := pilot_walk.pos + wf * 3.8
		rec = bay_builder.nearest_placed(probe, 5.5)
	if rec.is_empty():
		rec = bay_builder.nearest_placed(pilot_walk.pos, 5.5)
	if rec.is_empty():
		flash("No built kit piece in reach to deconstruct.")
		return false
	var kp := KitCatalog.get_piece(str(rec["kit_id"]))
	var pid_dec := str(rec["id"])
	var was_staged := (str(rec.get("state", "complete")) == "staged")
	var site_eid := "site:" + pid_dec
	# Sync live logistics into save & validate structural support + combined rack capacity BEFORE any mutation!
	if logistics != null:
		logistics.sync_to_save()
	var chk_dec: Dictionary = bay_builder.can_deconstruct(pid_dec, save, town_author, logistics)
	if not bool(chk_dec.get("ok", false)):
		audio_cues.sound("radio_click")
		flash(str(chk_dec.get("reason", "Cannot deconstruct load-bearing structure.")))
		return false
	var pos_rec_d: Vector3 = rec["pos"] as Vector3
	var inner_mast_cnt := 0
	for pm_d in bay_builder.pieces_with_tag("airship_mast"):
		var pp_d: Vector3 = pm_d["pos"] as Vector3
		if Vector2(pp_d.x, pp_d.z).length() < 4000.0:
			inner_mast_cnt += 1
	var was_last_mast := str(rec.get("kit_id", "")) == "airship_mast" and Vector2(pos_rec_d.x, pos_rec_d.z).length() < 4000.0 and inner_mast_cnt <= 1
	if logistics != null and not town_author:
		logistics.reclaim_piece_cargo(pid_dec, save)
		if was_last_mast:
			logistics.reclaim_endpoint_cargo("mast_pad:first_light", save)
	var pos_dec: Vector3 = rec["pos"]
	if freight != null:
		freight.on_piece_removed(pid_dec, save, bay_builder, logistics, pos_dec, not town_author)
	if skycars != null:
		skycars.on_piece_removed(pid_dec, save, bay_builder, not town_author)
	var res := bay_builder.deconstruct_piece(pid_dec, save, not town_author, town_author, logistics)
	if res.is_empty() or bool(res.get("blocked", false)):
		if bool(res.get("blocked", false)):
			audio_cues.sound("radio_click")
			flash(str(res.get("reason", "Cannot deconstruct right now.")))
		return false
	if freight != null:
		_freight_summary = freight.hud_summary(save)
	if skycars != null:
		_skycar_summary = skycars.hud_summary(save)
	if save != null and save.civic_state is Dictionary and str((save.civic_state as Dictionary).get("quieted_piece_id", "")) == pid_dec:
		(save.civic_state as Dictionary)["quieted_piece_id"] = ""
		(save.civic_state as Dictionary)["quieted_label"] = ""
		if civic != null:
			BayCivic.sync_shift_rollover(save, bay_builder, clock)
			civic.sync_from_save(save, bay_builder)
	if logistics != null:
		logistics.remove_links_for_piece(pid_dec, save, town_author)
		if was_last_mast:
			logistics.remove_links_for_endpoint("mast_pad:first_light", save, town_author)
		logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
		if rig_anchor_id == "piece:" + pid_dec or rig_anchor_id == site_eid or (was_last_mast and rig_anchor_id == "mast_pad:first_light"):
			rig_anchor_id = ""
	if visitors != null:
		visitors.rebuild_nav_graph(bay, bay_builder, save)
		if bay != null and bay.has_method("sync_society_visuals"):
			bay.sync_society_visuals(save, bay_builder, npr)
	BayEngineering.sync_frontier_sites(save)
	if engineering != null:
		engineering.sync_from_save(save)
	if power_net != null:
		power_net.step(0.0, clock, sky_clock, save, bay_builder)
		_power_summary = power_net.hud_summary()
	if industry != null:
		industry.step(0.0, save, bay_builder, power_net, logistics)
		_industry_summary = industry.hud_summary(save)
	if freight != null:
		freight.ensure_visuals(save, bay_builder)
		freight.step(0.0, save, bay_builder, power_net, logistics, visitors)
		_freight_summary = freight.hud_summary(save)
	if skycars != null:
		skycars.ensure_visuals(save, bay_builder)
		skycars.step(0.0, clock, sky_clock, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null)
		_skycar_summary = skycars.hud_summary(save)
	if frontier_content != null:
		frontier_content.sync_from_save(save, bay_builder)
	if sky_harbour != null:
		sky_harbour.sync_from_save(save, carrier, bay_builder, fortress)
	if fleet != null:
		fleet.rebuild_from_save(save, bay_builder)
	if bay_ambience != null:
		bay_ambience.rebuild_bay_effects(bay_builder, save)
	_sync_frontier_visibility()
	if nav_beacons != null:
		nav_beacons.sync_player_outpost_beacons(bay_builder)
	_refresh_socket_markers()
	_update_build_ghost()
	audio_cues.sound("radio_click")
	var tag := "Delivered materials refunded" if was_staged else ("100%% cost refunded (%s)" % kp.cost_text() if kp != null and not town_author else "Removed")
	flash("Deconstructed %s · %s." % [kp.display_name if kp != null else str(rec["kit_id"]), tag])
	_save_now()
	return true

func _try_claim_outpost_at(pos: Vector3, reach: float) -> bool:
	if outposts == null:
		return false
	var site := outposts.nearest_unclaimed(pos, reach)
	if site.is_empty():
		return false
	var res := outposts.claim_site(str(site["id"]), save, town_author)
	flash(str(res.get("msg", res.get("reason", ""))))
	audio_cues.sound("mooring" if bool(res.get("ok", false)) else "radio_click")
	if bool(res.get("ok", false)):
		if logistics != null:
			logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
		_save_now()
		return true
	return false

func _try_rig_interact_at(pos: Vector3, reach: float, v_tol: float, shift_held := false) -> bool:
	if logistics == null:
		return false
	var ep: Dictionary = logistics.nearest_endpoint(pos, reach, v_tol)
	if ep.is_empty():
		if not rig_anchor_id.is_empty():
			rig_anchor_id = ""
			flash("Cleared cableway anchor.")
			audio_cues.sound("radio_click")
		else:
			flash("Approach a Salvage Bollard, Outpost, Pylon, Crane, Lift, or Workbench to anchor a line.")
		return false
	var eid := str(ep["id"])
	if rig_anchor_id.is_empty():
		if mode == "foot" and (shift_held or Input.is_key_pressed(KEY_SHIFT)):
			for l_up in logistics.links:
				if (str(l_up["from_id"]) == eid or str(l_up["to_id"]) == eid) and not bool(l_up.get("heavy", false)):
					var hres := BayFreight.upgrade_link_heavy(str(l_up["id"]), save, logistics, pos)
					flash(str(hres.get("msg", hres.get("reason", ""))))
					audio_cues.sound("mooring" if bool(hres.get("ok", false)) else "radio_click")
					if bool(hres.get("ok", false)):
						if engineering != null:
							engineering.sync_from_save(save)
						if frontier_content != null:
							frontier_content.sync_from_save(save)
						_sync_frontier_visibility()
						_save_now()
					return bool(hres.get("ok", false))
		rig_anchor_id = eid
		if mode == "foot":
			pilot_walk.set_tool_slot(1)
		audio_cues.sound("radio_click")
		flash("Anchored cable at %s — go to Pylon, Funicular, Lift, Warehouse, or Workbench and press R/F." % str(ep["label"]))
		return true
	if rig_anchor_id == eid:
		rig_anchor_id = ""
		audio_cues.sound("radio_click")
		flash("Cancelled cable anchor at %s." % str(ep["label"]))
		return false
	# Sprint MA-4: Linking two Funicular Terminals lays a physical Inclined Rail Funicular!
	var ep_from: Dictionary = logistics.endpoints.get(rig_anchor_id, {})
	if freight != null and str(ep_from.get("kit_id", "")) == "funicular_station" and str(ep.get("kit_id", "")) == "funicular_station":
		var pid_a := str(ep_from.get("piece_id", ""))
		var pid_b := str(ep.get("piece_id", ""))
		var inc_res := freight.add_incline(pid_a, pid_b, save, bay_builder, pos, town_author)
		if bool(inc_res.get("ok", false)):
			rig_anchor_id = ""
			if power_net != null:
				power_net.step(0.0, clock, sky_clock, save, bay_builder)
				_power_summary = power_net.hud_summary()
			freight.step(0.0, save, bay_builder, power_net, logistics, visitors)
			_freight_summary = freight.hud_summary(save)
			if logistics != null:
				logistics.recompute_network()
				logistics.rebuild_visuals()
				_logistics_summary = logistics.hud_summary()
			if engineering != null:
				engineering.sync_from_save(save)
			if frontier_content != null:
				frontier_content.sync_from_save(save)
			_sync_frontier_visibility()
			audio_cues.sound("mooring")
			flash(str(inc_res.get("msg", "Laid Funicular Rail Incline!")))
			_save_now()
			return true
		flash(str(inc_res.get("reason", "Cannot lay funicular incline here.")))
		audio_cues.sound("radio_click")
		return false
	# Sprint MA-5: Linking two Skycar Drive Stations strings an aerial Passenger Skycar line!
	if skycars != null and str(ep_from.get("kit_id", "")) == "skycar_drive_station" and str(ep.get("kit_id", "")) == "skycar_drive_station":
		var sp_a := str(ep_from.get("piece_id", ""))
		var sp_b := str(ep.get("piece_id", ""))
		if visitors != null:
			visitors.rebuild_nav_graph(bay, bay_builder, save)
		var sc_res := skycars.add_line(sp_a, sp_b, save, bay_builder, visitors.nav_graph if visitors != null else null, pos, town_author)
		if bool(sc_res.get("ok", false)):
			rig_anchor_id = ""
			if power_net != null:
				power_net.step(0.0, clock, sky_clock, save, bay_builder)
				_power_summary = power_net.hud_summary()
			skycars.step(0.0, clock, sky_clock, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null)
			_skycar_summary = skycars.hud_summary(save)
			if visitors != null:
				visitors.rebuild_nav_graph(bay, bay_builder, save)
			if engineering != null:
				engineering.sync_from_save(save)
			if frontier_content != null:
				frontier_content.sync_from_save(save)
			_sync_frontier_visibility()
			audio_cues.sound("mooring")
			flash(str(sc_res.get("msg", "Strung Passenger Skycar Line!")))
			_save_now()
			return true
		flash(str(sc_res.get("reason", "Cannot string Passenger Skycar line here.")))
		audio_cues.sound("radio_click")
		return false
	var res: Dictionary = logistics.add_link(rig_anchor_id, eid, save, town_author)
	if bool(res.get("ok", false)):
		var from_lbl := str(logistics.endpoints.get(rig_anchor_id, {}).get("label", rig_anchor_id))
		rig_anchor_id = ""
		_logistics_summary = logistics.hud_summary()
		if frontier_content != null:
			frontier_content.sync_from_save(save)
		_sync_frontier_visibility()
		var warn := str(_logistics_summary.get("warning", ""))
		audio_cues.sound("mooring")
		if warn.is_empty():
			flash("Rigged live cableway %s <-> %s! Moving crates active." % [from_lbl, str(ep["label"])])
		else:
			flash("Linked %s <-> %s (%s)." % [from_lbl, str(ep["label"]), warn])
		_save_now()
		return true
	flash(str(res.get("reason", "Cannot string cable here.")))
	return false

func _try_capture_proven_blueprint() -> bool:
	if bay_builder == null or save == null:
		return false
	var rec: Dictionary = {}
	if _build_mouse_active:
		rec = bay_builder.nearest_placed(_build_ghost_pos, 4.8)
	if rec.is_empty():
		rec = bay_builder.nearest_placed(pilot_walk.pos, 7.5)
	if rec.is_empty():
		flash("Aim or stand beside a commissioned mechanical assembly to save a Proven Blueprint [P].")
		audio_cues.sound("radio_click")
		return false
	var res := BayEngineering.capture_proven_blueprint(save, bay_builder, str(rec["id"]))
	flash(str(res.get("msg", res.get("reason", ""))))
	audio_cues.sound("mooring" if bool(res.get("ok", false)) else "radio_click")
	if bool(res.get("ok", false)):
		_active_bp_idx = maxi(0, save.proven_blueprints.size() - 1)
		_save_now()
		return true
	return false

func _try_stamp_proven_blueprint(staged := false) -> bool:
	if bay_builder == null or save == null:
		return false
	if save.proven_blueprints.is_empty():
		flash("No Proven Blueprints saved yet — build, commission via real haul, then press [P] in Build Mode.")
		audio_cues.sound("radio_click")
		return false
	_active_bp_idx = clampi(_active_bp_idx, 0, save.proven_blueprints.size() - 1)
	var bp: Dictionary = save.proven_blueprints[_active_bp_idx] as Dictionary
	var res := BayEngineering.stamp_blueprint(save, bay_builder, str(bp["id"]), _build_ghost_pos, _build_ghost_yaw, staged)
	flash(str(res.get("msg", res.get("reason", ""))))
	audio_cues.sound("mooring" if bool(res.get("ok", false)) else "radio_click")
	if bool(res.get("ok", false)):
		for rec in (res.get("created", []) as Array):
			npr.convert_subtree((rec as Dictionary).get("node"))
		if logistics != null:
			logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
		if visitors != null:
			visitors.evaluate_tier(save, bay_builder, bay)
			visitors.rebuild_nav_graph(bay, bay_builder, save)
		if engineering != null:
			engineering.sync_from_save(save)
		if frontier_content != null:
			frontier_content.sync_from_save(save)
		_sync_frontier_visibility()
		if power_net != null:
			power_net.step(0.0, clock, sky_clock, save, bay_builder)
			_power_summary = power_net.hud_summary()
		if industry != null:
			industry.step(0.0, save, bay_builder, power_net, logistics)
			_industry_summary = industry.hud_summary(save)
		_refresh_socket_markers()
		_update_build_ghost()
		_save_now()
		return true
	return false

func _try_rig_interact(shift_held := false) -> bool:
	if pilot_walk.travel_state != "ground":
		return false
	return _try_rig_interact_at(pilot_walk.pos, BayLogistics.ENDPOINT_REACH_M, 4.8, shift_held)

func _try_rig_unlink() -> bool:
	if logistics == null or pilot_walk.travel_state != "ground":
		return false
	var res: Dictionary = logistics.unlink_nearest(pilot_walk.pos, BayLogistics.ENDPOINT_REACH_M, save, town_author)
	if bool(res.get("ok", false)):
		_logistics_summary = logistics.hud_summary()
		if engineering != null:
			engineering.sync_from_save(save)
		if frontier_content != null:
			frontier_content.sync_from_save(save)
		audio_cues.sound("radio_click")
		var ref_tag := "Heavy Reinforced Cable + Fittings + Spool refunded" if (bool(res.get("heavy", false)) and bool(res.get("upgraded_from_spool", false))) else ("Reinforced Cable refunded" if bool(res.get("heavy", false)) else "Cable Spool refunded")
		flash("Unlinked cableway %s (%s)." % [str(res.get("label", "")), ref_tag])
		_save_now()
		return true
	if not str(res.get("reason", "")).is_empty():
		flash(str(res.get("reason", "")))
		audio_cues.sound("radio_click")
	return false

func _nearest_cliff_lift(reach := 5.2) -> Dictionary:
	if bay_builder == null or mode != "foot":
		return {}
	var best := {}
	var best_d := reach
	for rec in bay_builder.pieces_with_tag("lift"):
		var lp: Vector3 = rec["pos"]
		var top_y := lp.y + 5.15
		var d_xz := Vector2(lp.x - pilot_walk.pos.x, lp.z - pilot_walk.pos.z).length()
		if d_xz > best_d:
			continue
		if absf(pilot_walk.pos.y - lp.y) <= 2.6:
			best_d = d_xz
			best = {"id": str(rec["id"]), "from_pos": Vector3(lp.x, lp.y, lp.z), "to_pos": Vector3(lp.x, top_y, lp.z), "dir_label": "Up to Hoist Deck"}
		elif absf(pilot_walk.pos.y - top_y) <= 2.6:
			best_d = d_xz
			best = {"id": str(rec["id"]), "from_pos": Vector3(lp.x, top_y, lp.z), "to_pos": Vector3(lp.x, lp.y, lp.z), "dir_label": "Down to Base Wharf"}
	return best

func _try_ride_zipline_or_lift() -> bool:
	if mode != "foot" or pilot_walk.travel_state != "ground" or pilot_walk.zip_active:
		return false
	if logistics != null:
		var zl := logistics.nearest_zipline_from(pilot_walk.pos, 7.2)
		if not zl.is_empty():
			var dest_lbl := str(zl["to_label"])
			var land_p: Vector3 = zl.get("land_pos", zl["to_pos"] as Vector3)
			var sag_m := float(zl.get("sag", 2.0))
			pilot_walk.start_zip(zl["from_pos"] as Vector3, zl["to_pos"] as Vector3, float(zl["duration"]), func() -> void:
				pilot_walk.pos = land_p
				pilot_walk.floor_y = land_p.y
				pilot_walk.position = land_p
				audio_cues.sound("mooring")
				flash("Arrived via Zip-Line at %s!" % dest_lbl)
			, -sag_m, "zipline")
			audio_cues.sound("mooring")
			flash("Zip-lining across cableway -> %s!" % dest_lbl)
			return true
	var w_fun := WrensLayout.near_funicular(pilot_walk.pos, 2.8)
	if not w_fun.is_empty():
		var dir_lbl := str(w_fun["dir_label"])
		var dest_nm := str(w_fun["dest_name"])
		pilot_walk.start_zip(w_fun["from_pos"] as Vector3, w_fun["to_pos"] as Vector3, 2.8, func() -> void:
			pilot_walk.surface_name = dest_nm
			if wrens_grotto != null:
				wrens_grotto.set_lift_override(-1000.0)
			var whs_f: Dictionary = NeighbourHubs.ensure_hub_state(save, "wrens")
			whs_f["crown_walked"] = true
			audio_cues.sound("mooring")
			flash("Funicular arrived at %s!" % dest_nm)
			_save_now()
		, 0.0, "lift")
		audio_cues.sound("mooring")
		flash("Riding Wren's Cliff Funicular (%s)..." % dir_lbl)
		return true
	var k_lift := KilnLayout.near_crown_lift(pilot_walk.pos, 4.2)
	if not k_lift.is_empty():
		var kdir_lbl := str(k_lift["dir_label"])
		var kdest_nm := str(k_lift["dest_name"])
		pilot_walk.start_zip(k_lift["from_pos"] as Vector3, k_lift["to_pos"] as Vector3, 3.2, func() -> void:
			pilot_walk.surface_name = kdest_nm
			var khs: Dictionary = NeighbourHubs.ensure_hub_state(save, "kiln")
			var first_walk := not bool(khs.get("crown_lift_walked", false))
			khs["crown_lift_walked"] = true
			audio_cues.sound("mooring")
			flash("Kiln Crown Lift arrived at %s!%s" % [kdest_nm, " Crown Strip Express service unlocked in Hangar [G]!" if first_walk else ""])
			_save_now()
		, 0.0, "lift")
		audio_cues.sound("mooring")
		flash("Riding Kiln Crown Cliff Lift (%s)..." % kdir_lbl)
		return true
	var lift := _nearest_cliff_lift(5.2)
	if not lift.is_empty():
		var dir_lbl := str(lift["dir_label"])
		pilot_walk.start_zip(lift["from_pos"] as Vector3, lift["to_pos"] as Vector3, 1.35, func() -> void:
			audio_cues.sound("mooring")
			flash("Cliff Hoist arrived (%s)!" % dir_lbl)
		, 0.0, "lift")
		audio_cues.sound("mooring")
		flash("Riding Timber Cliff Hoist (%s)..." % dir_lbl)
		return true
	return false

func _step_foot(dt: float, input: Dictionary, pressed: Dictionary) -> void:
	if pressed.has(KEY_F9):
		set_town_author(not town_author)
		return
	if town_author and pressed.has(KEY_ESCAPE):
		set_town_author(false)
		return
	if town_author:
		var keys_d: Dictionary = input.get("keys", {})
		var walk_a := float(input.get("walk", 0.0))
		var turn_a := float(input.get("walk_turn", 0.0))
		var elev := (1.0 if bool(keys_d.get(KEY_SPACE, false)) else 0.0) - (1.0 if (bool(keys_d.get(KEY_C, false)) or bool(keys_d.get(KEY_CTRL, false))) else 0.0)
		var orb_y := (1.0 if bool(keys_d.get(KEY_RIGHT, false)) else 0.0) - (1.0 if bool(keys_d.get(KEY_LEFT, false)) else 0.0)
		var orb_p := (1.0 if bool(keys_d.get(KEY_UP, false)) else 0.0) - (1.0 if bool(keys_d.get(KEY_DOWN, false)) else 0.0)
		if absf(walk_a) > 0.01 or absf(turn_a) > 0.01 or absf(elev) > 0.01 or absf(orb_y) > 0.01 or absf(orb_p) > 0.01:
			_studio_moved = true
			var spd := 68.0 if bool(input.get("sprint", false)) else 34.0
			studio_cam_yaw = wrapf(studio_cam_yaw + orb_y * 1.45 * dt, -PI, PI)
			studio_cam_pitch = clampf(studio_cam_pitch + orb_p * 1.15 * dt, -1.28, -0.10)
			var fwd := Vector3(sin(studio_cam_yaw), 0.0, -cos(studio_cam_yaw))
			var right := Vector3(cos(studio_cam_yaw), 0.0, sin(studio_cam_yaw))
			studio_cam_pos += (fwd * walk_a + right * turn_a) * spd * dt + Vector3.UP * elev * 24.0 * dt
			studio_cam_pos.y = clampf(studio_cam_pos.y, 4.0, 180.0)
			_update_build_ghost()
			_sync_studio_panel()
		if pressed.has(KEY_BRACKETLEFT):
			studio_scale_w = clampf(studio_scale_w - 0.2, 0.5, 2.5)
			studio_scale_h = clampf(studio_scale_h - 0.2, 0.5, 2.5)
			_update_build_ghost()
			_sync_studio_panel()
		elif pressed.has(KEY_BRACKETRIGHT):
			studio_scale_w = clampf(studio_scale_w + 0.2, 0.5, 2.5)
			studio_scale_h = clampf(studio_scale_h + 0.2, 0.5, 2.5)
			_update_build_ghost()
			_sync_studio_panel()
		if studio_tab == "stamps":
			for si in TerrainStampManager.STAMP_KINDS.size():
				if pressed.has(KEY_1 + si):
					studio_stamp_kind = str(TerrainStampManager.STAMP_KINDS[si])
					_update_build_ghost()
					_sync_studio_panel()
			if pressed.has(KEY_Q):
				build_yaw = wrapf(build_yaw - PI * 0.25, -PI, PI)
				_update_build_ghost()
			elif pressed.has(KEY_E):
				build_yaw = wrapf(build_yaw + PI * 0.25, -PI, PI)
				_update_build_ghost()
			if pressed.has(KEY_F):
				_try_place_active_stamp()
			elif pressed.has(KEY_X):
				_try_remove_nearest_stamp()
			return
	if pressed.has(KEY_B) and pilot_walk.travel_state == "ground":
		set_build_mode(not build_mode)
		return

	if build_mode:
		var keys_b: Dictionary = input.get("keys", {})
		_build_free_snap = bool(keys_b.get(KEY_ALT, false))
		if not town_author:
			if pressed.has(KEY_ESCAPE):
				set_build_mode(false)
				return
			if pressed.has(KEY_C):
				_build_cam_pan = Vector3.ZERO
				_build_cam_pitch = 0.68
				_build_cam_dist = 14.5
				_build_cam_yaw = pilot_walk.yaw
				_build_cam_user_orbited = false
				_refresh_socket_markers()
				flash("Build camera recentered.")
			var orb_y_b := (1.0 if bool(keys_b.get(KEY_RIGHT, false)) else 0.0) - (1.0 if bool(keys_b.get(KEY_LEFT, false)) else 0.0)
			var orb_p_b := (1.0 if bool(keys_b.get(KEY_UP, false)) else 0.0) - (1.0 if bool(keys_b.get(KEY_DOWN, false)) else 0.0)
			if absf(orb_y_b) > 0.01 or absf(orb_p_b) > 0.01:
				_build_cam_user_orbited = true
				_build_cam_yaw = wrapf(_build_cam_yaw + orb_y_b * 1.55 * dt, -PI, PI)
				_build_cam_pitch = clampf(_build_cam_pitch + orb_p_b * 1.15 * dt, BUILD_CAM_MIN_PITCH, BUILD_CAM_MAX_PITCH)
		if pressed.has(KEY_TAB):
			_step_build_page(-1 if bool(keys_b.get(KEY_SHIFT, false)) else 1)
		for i in 9:
			if pressed.has(KEY_1 + i):
				_select_build_slot(i)
		if pressed.has(KEY_0):
			_select_build_slot(9)
		var rot_step_b := (PI * 0.25) if _build_free_snap else (PI * 0.5)
		if pressed.has(KEY_Q):
			build_yaw = wrapf(build_yaw - rot_step_b, -PI, PI)
			_update_build_ghost()
		elif pressed.has(KEY_E):
			build_yaw = wrapf(build_yaw + rot_step_b, -PI, PI)
			_update_build_ghost()
		elif pressed.has(KEY_PAGEUP):
			build_y_offset = clampf(build_y_offset + 1.2, -3.6, 18.0)
			_update_build_ghost()
		elif pressed.has(KEY_PAGEDOWN):
			build_y_offset = clampf(build_y_offset - 1.2, -3.6, 18.0)
			_update_build_ghost()
		if pressed.has(KEY_F):
			_try_place_active_piece()
		elif pressed.has(KEY_V) and not town_author:
			_try_stake_active_piece()
		elif pressed.has(KEY_P) and not town_author:
			_try_capture_proven_blueprint()
		elif pressed.has(KEY_U) and not town_author:
			_try_stamp_proven_blueprint(bool(keys_b.get(KEY_SHIFT, false)))
		elif pressed.has(KEY_Y) and not town_author:
			if save.proven_blueprints.size() > 1:
				_active_bp_idx = (_active_bp_idx + 1) % save.proven_blueprints.size()
				var cyc_bp: Dictionary = save.proven_blueprints[_active_bp_idx] as Dictionary
				flash("Selected Proven Blueprint (%d/%d): %s (%s)." % [_active_bp_idx + 1, save.proven_blueprints.size(), str(cyc_bp["name"]), BayEngineering.format_cost(cyc_bp["total_cost"] as Dictionary)])
				audio_cues.sound("radio_click")
			elif save.proven_blueprints.size() == 1:
				var only_bp: Dictionary = save.proven_blueprints[0] as Dictionary
				flash("Active Proven Blueprint: %s (%s)." % [str(only_bp["name"]), BayEngineering.format_cost(only_bp["total_cost"] as Dictionary)])
		elif pressed.has(KEY_X):
			_try_deconstruct_nearest()
		if town_author:
			return
	else:
		if pressed.has(KEY_1):
			pilot_walk.set_tool_slot(0)
		elif pressed.has(KEY_2):
			pilot_walk.set_tool_slot(1)
		elif pressed.has(KEY_3):
			if pilot_walk.tool_slot == 2:
				var hi_b := pilot_walk.toggle_lantern_beam()
				audio_cues.sound("radio_click")
				flash("Brass Oil Lantern beam raised (24 m night & cave reach)." if hi_b else "Brass Oil Lantern set to warm watch glow (16 m).")
			else:
				pilot_walk.set_tool_slot(2)
				flash("Brass Oil Lantern lit (press [3] or open-air [F] to toggle 24 m high beam).")
		elif pressed.has(KEY_Q):
			var nxt_t := pilot_walk.cycle_tool(1)
			if nxt_t == 2:
				flash("Brass Oil Lantern lit (press [F] in open air to toggle 24 m high beam).")
		elif pressed.has(KEY_R) or pressed.has(UI_KEY_HEAVY_UPGRADE):
			var keys_f: Dictionary = input.get("keys", {})
			_try_rig_interact(pressed.has(UI_KEY_HEAVY_UPGRADE) or bool(keys_f.get(KEY_SHIFT, false)))
			return
		elif pressed.has(KEY_C) and industry != null and pilot_walk.travel_state == "ground":
			var ind_c := industry.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6)
			if not ind_c.is_empty():
				var cyc_res := BayIndustry.cycle_recipe(save, bay_builder, str(ind_c["pid"]))
				industry.step(0.0, save, bay_builder, power_net, logistics)
				_industry_summary = industry.hud_summary(save)
				if engineering != null:
					engineering.sync_from_save(save)
				if frontier_content != null:
					frontier_content.sync_from_save(save)
				if logistics != null:
					logistics.sync_stockpiles(save)
					logistics.recompute_network()
				audio_cues.sound("mooring" if bool(cyc_res.get("ok", false)) else "radio_click")
				flash(str(cyc_res.get("msg", cyc_res.get("reason", ""))))
				if bool(cyc_res.get("ok", false)):
					_save_now()
				return
		elif pressed.has(KEY_T):
			_set_visitor_open(not visitor_open)
			return
		elif pressed.has(KEY_G):
			var fl_g := Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length() <= 145.0
			if bay_builder == null or bay_builder.count_with_tag("hangar") < 1:
				if fl_g and (boss_mode or ("hangar_slip" in save.unlocked_blueprints)):
					_focus_build_kit_id("hangar_slip", true)
					if boss_mode:
						flash("★ BOSS MODE · Twin Seaplane Hangar selected (FREE)! Snap to water/wharf & LMB/[F] Place.")
					else:
						var mg_gk := KitCatalog.missing_materials_guide(KitCatalog.get_piece("hangar_slip"), save.resources)
						flash(("Twin Hangar needs %s · %s (or [F8] Boss Mode)." % [str(mg_gk["missing_short"]), str(mg_gk["first_how"])]) if not bool(mg_gk["ready"]) else "Twin Seaplane Hangar plans unlocked! Snap ghost to water/wharf & LMB/[F] Place or [V] Stake Site.")
				elif boss_mode or ("hangar_slip" in save.unlocked_blueprints):
					flash("Return to First Light Bay and press [B] -> ★ Twin Hangar to build your Twin Seaplane Hangar.")
				else:
					_pin_hub_by_id("wrens")
					flash("Fleet Hangar locked — buy Hangar Plans at Wren's Grotto (20 scrip) [Compass Pinned] & build Twin Seaplane Hangar.")
			elif not fl_g:
				flash("Return to First Light Bay's Twin Seaplane Hangar to open Fleet Ops [G].")
			else:
				_set_hangar_open(not hangar_open)
			return
		elif pressed.has(KEY_K):
			if sky_harbour == null or not sky_harbour.has_mast(bay_builder):
				if boss_mode or ("airship_mast" in save.unlocked_blueprints):
					if bay_builder != null and bay_builder.is_in_buildable_zone(pilot_walk.pos, save):
						_focus_build_kit_id("airship_mast", true)
						flash("★ BOSS MODE · Airship Mooring Mast selected (FREE)!" if boss_mode else "Airship Sky Mast Charter unlocked! Place or stake Airship Mooring Mast [LMB/F or V] to open Sky Harbour [K].")
					else:
						flash("Airship Sky Mast Charter unlocked! Return to First Light Bay or a claimed Frontier Harbour and press [B] -> ★ Sky Mast to build it.")
				else:
					_pin_hub_by_id("kiln")
					flash("Construct Airship Mooring Mast — buy Sky Mast Charter at Kiln Bay (24 scrip) [Compass Pinned].")
			elif not _can_open_sky_harbour():
				flash("Approach the Airship Mooring Mast or step aboard CSS Sovereign Dawn to open Sky Harbour ops [K].")
			else:
				_set_sky_harbour_open(not sky_harbour_open)
			return
		elif pressed.has(KEY_ESCAPE) and not rig_anchor_id.is_empty():
			rig_anchor_id = ""
			flash("Cleared cableway anchor.")
			return
		elif pressed.has(KEY_X) and pilot_walk.tool_slot == 1:
			if _try_rig_unlink():
				return
		elif pressed.has(KEY_Z) and pilot_walk.travel_state == "ground":
			if _try_ride_zipline_or_lift():
				return
		elif pressed.has(KEY_H):
			if toggle_carrier_helm():
				return

		if pressed.has(KEY_E):
			if near_skiff() and (not near_craft() or pilot_walk.pos.distance_to(skiff.pos) < pilot_walk.pos.distance_to(sim.pos)):
				if board_skiff():
					return
			if board():
				return

		if pressed.has(KEY_F) or pressed.has(UI_KEY_SKYCAR_RELIEVE):
			var keys_sc: Dictionary = input.get("keys", {})
			var shift_f_sc: bool = pressed.has(UI_KEY_SKYCAR_RELIEVE) or bool(keys_sc.get(KEY_SHIFT, false))
			if shift_f_sc and skycars != null and pilot_walk.travel_state == "ground":
				var sc_rel_pr := skycars.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, power_net, 6.2)
				if not sc_rel_pr.is_empty() and bool(sc_rel_pr.get("has_operator", false)):
					var rel_res := skycars.interact_piece(str(sc_rel_pr["pid"]), save, bay_builder, power_net, visitors.nav_graph if visitors != null else null, clock, sky_clock, true)
					skycars.step(0.0, clock, sky_clock, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null)
					_skycar_summary = skycars.hud_summary(save)
					if visitors != null:
						visitors.rebuild_nav_graph(bay, bay_builder, save)
					audio_cues.sound("mooring" if bool(rel_res.get("ok", false)) else "radio_click")
					flash(str(rel_res.get("msg", rel_res.get("reason", ""))))
					if bool(rel_res.get("ok", false)):
						_save_now()
					return
			if not pressed.has(KEY_F):
				return
			if pilot_walk.travel_state == "climb":
				var mid_y := (float(pilot_walk.active_climbable.get("bottom_y", 0.0)) + float(pilot_walk.active_climbable.get("top_y", 1.0))) * 0.5
				pilot_walk.release_climb(pilot_walk.pos.y >= mid_y)
				return
			if pilot_walk.is_carrying():
				var near_rk_c := BayEngineering.nearest_site(pilot_walk.pos, BayEngineering.REMOTE_BUILD_RADIUS_M)
				if not near_rk_c.is_empty() and pilot_walk.pos.distance_to(BayEngineering.rack_world_pos(str(near_rk_c["id"]))) <= BayEngineering.FOOT_RACK_REACH_M:
					var hc_id := str(_held_crate.get("id", ""))
					var hc_rk := str(_held_crate.get("resource", ""))
					if hc_rk.is_empty():
						hc_rk = "scrap" if hc_id.find("scrap") >= 0 else ("brass" if hc_id.find("brass") >= 0 else "driftwood")
					var rk_res := BayEngineering.deposit_crate_to_rack(save, str(near_rk_c["id"]), hc_rk, 1)
					if bool(rk_res.get("ok", false)):
						var hc_node: Node3D = _held_crate.get("node") as Node3D
						if hc_node != null and is_instance_valid(hc_node):
							hc_node.visible = false
						_held_crate["deposited"] = true
						if not hc_id.is_empty() and not (hc_id in save.deposited_crates):
							save.deposited_crates.append(hc_id)
						_held_crate = {}
						pilot_walk.drop_carry()
						if engineering != null:
							engineering.sync_from_save(save)
						if frontier_content != null:
							frontier_content.sync_from_save(save)
						audio_cues.sound("mooring")
						flash(str(rk_res["msg"]))
						_save_now()
						return
				_drop_held_crate()
				return
			var wb := _near_workbench()
			if _hook_interacts_with_endpoint(wb) and pilot_walk.travel_state == "ground" and logistics != null and not logistics.nearest_endpoint(pilot_walk.pos).is_empty():
				_try_rig_interact()
				return
			if not wb.is_empty() and pilot_walk.travel_state == "ground":
				_set_workbench_open(true)
				return
			if pilot_walk.tool_slot == 0 and pilot_walk.travel_state == "ground" and raids != null:
				var near_dmg: Dictionary = bay_builder.nearest_placed(pilot_walk.pos, 5.2) if bay_builder != null else {}
				var can_rep_here := false
				if not near_dmg.is_empty():
					var kp_d := KitCatalog.get_piece(str(near_dmg["kit_id"]))
					if kp_d != null and int(near_dmg.get("hp", kp_d.max_hp)) < kp_d.max_hp:
						can_rep_here = true
				if not can_rep_here and save != null and Vector2(pilot_walk.pos.x, pilot_walk.pos.z).length() >= 4000.0:
					BayEngineering.sync_frontier_sites(save)
					var fsid_r := BayEngineering.site_at_pos(pilot_walk.pos)
					if BayEngineering.is_frontier_site_id(fsid_r):
						var frec_r := FrontierContent.ensure_settlement(save, BayEngineering.chunk_id_from_site(fsid_r))
						if bool(frec_r.get("raid_blockaded", false)):
							can_rep_here = true
				if can_rep_here:
					var rep: Dictionary = raids.repair_with_t1(save, bay_builder, pilot_walk.pos)
					flash(str(rep.get("msg", rep.get("reason", ""))))
					audio_cues.sound("mooring" if bool(rep.get("ok", false)) else "radio_click")
					if bool(rep.get("ok", false)):
						if frontier_content != null:
							frontier_content.sync_from_save(save, bay_builder)
						_save_now()
					return
			var foot_load_veh := _loaded_foot_vehicle()
			if not foot_load_veh.is_empty():
				_unload_regional(foot_load_veh)
				return
			if fleet != null and pilot_walk.travel_state == "ground" and fleet.near_hangar(pilot_walk.pos, bay_builder):
				_set_hangar_open(true)
				return
			if sky_harbour != null and pilot_walk.travel_state == "ground":
				if sky_harbour.near_ground_pad(pilot_walk.pos, bay_builder, 5.8, save) and BaySkyHarbour.pad_crate_count(save) > 0:
					var pres := sky_harbour.collect_pad_crate(save)
					if bool(pres.get("ok", false)):
						audio_cues.sound("mooring")
						flash(str(pres["msg"]))
						if logistics != null:
							logistics.sync_stockpiles(save)
						if frontier_content != null:
							frontier_content.sync_from_save(save, bay_builder)
						_save_now()
						return
				if not _near_lanternmouth_harbour_desk(pilot_walk.pos, 5.2) and (sky_harbour.near_mast(pilot_walk.pos, bay_builder, 9.0, save) or (pilot_walk.surface_kind == "carrier" and (sky_harbour.dock_state == "docked" or carrier.near_deck_workshop(pilot_walk.pos, 9.5)))):
					_set_sky_harbour_open(true)
					return
			if civic != null and pilot_walk.travel_state == "ground" and not civic.near_civic_board(pilot_walk.pos, save).is_empty():
				_set_timetable_open(true)
				return
			if hubs != null and pilot_walk.travel_state == "ground" and WrensLayout.is_at_wrens_precinct(pilot_walk.pos):
				if not pilot_walk.zip_active and not WrensLayout.near_funicular(pilot_walk.pos, 2.8).is_empty():
					if _try_ride_zipline_or_lift():
						return
				if WrensLayout.near_sora_door(pilot_walk.pos, 3.8):
					_set_hub_open(true, NeighbourHubs._by_id("wrens"))
					return
			elif hubs != null and pilot_walk.travel_state == "ground" and KilnLayout.is_at_kiln_precinct(pilot_walk.pos):
				if KilnLayout.near_ada_door(pilot_walk.pos, 6.2):
					_set_hub_open(true, NeighbourHubs._by_id("kiln"))
					return
				if not pilot_walk.zip_active and not KilnLayout.near_crown_lift(pilot_walk.pos, 4.2).is_empty():
					if _try_ride_zipline_or_lift():
						return
			elif hubs != null and pilot_walk.travel_state == "ground" and RaftLayout.is_at_raft_precinct(pilot_walk.pos):
				if RaftLayout.near_lantern_table(pilot_walk.pos, 9.5):
					_set_hub_open(true, NeighbourHubs._by_id("far_lantern"))
					return
			elif hubs != null and pilot_walk.travel_state == "ground" and AtollReef.is_at_atoll(pilot_walk.pos):
				if AtollReef.near_fish_rack(pilot_walk.pos, 11.0):
					_try_load_atoll_fish(_regional_vehicle())
					return
			elif hubs != null and pilot_walk.travel_state == "ground":
				var nh: Dictionary = hubs.nearest_hub(pilot_walk.pos)
				if not nh.is_empty():
					_set_hub_open(true, nh)
					return
			var salv := _nearest_salvage_node()
			if not salv.is_empty() and pilot_walk.travel_state == "ground":
				_harvest_salvage_node(salv)
				return
			if _near_tide_rack() and pilot_walk.travel_state == "ground":
				_harvest_tide_rack()
				return
			if visitors != null and pilot_walk.travel_state == "ground" and visitors.near_fish_seller(pilot_walk.pos):
				var use_b := int(save.scrip) < BayVisitors.FISH_BASKET_SCRIP and int(save.resources.get("driftwood", 0)) >= BayVisitors.FISH_BASKET_WOOD
				var fres_fish: Dictionary = visitors.buy_fish_basket(save, use_b, clock)
				flash(str(fres_fish.get("msg", fres_fish.get("reason", ""))))
				audio_cues.sound("mooring" if bool(fres_fish.get("ok", false)) else "radio_click")
				if bool(fres_fish.get("ok", false)):
					_save_now()
				return
			var near_site: Dictionary = bay_builder.nearest_staged_site(pilot_walk.pos, 5.2) if (bay_builder != null and pilot_walk.travel_state == "ground") else {}
			if not near_site.is_empty():
				_interact_staged_site(near_site)
				return
			if logistics != null and pilot_walk.travel_state == "ground":
				var held_cr: Dictionary = logistics.nearest_held_crane(pilot_walk.pos, 5.2)
				if not held_cr.is_empty():
					var ret_cr: Dictionary = logistics.retrieve_suspended_load(str(held_cr["eid"]), save)
					if bool(ret_cr.get("ok", false)):
						if engineering != null:
							engineering.sync_from_save(save)
						if frontier_content != null:
							frontier_content.sync_from_save(save)
						pilot_walk.swing_tool()
						audio_cues.sound("mooring")
						flash(str(ret_cr.get("msg", "Retrieved crane load.")))
						_save_now()
						return
			if (power_net != null or industry != null or freight != null or skycars != null) and pilot_walk.travel_state == "ground":
				var pw_pr := power_net.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6) if power_net != null else {}
				var ind_pr := industry.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6) if industry != null else {}
				var fr_pr := freight.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6) if freight != null else {}
				var sc_pr := skycars.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, power_net, 6.2) if skycars != null else {}
				var best_kind := ""
				var best_sc := 99999.0
				if not sc_pr.is_empty() and float(sc_pr.get("score", 99.0)) < best_sc:
					best_sc = float(sc_pr["score"])
					best_kind = "sc"
				if not ind_pr.is_empty() and float(ind_pr.get("score", 99.0)) < best_sc:
					best_sc = float(ind_pr["score"])
					best_kind = "ind"
				if not fr_pr.is_empty() and float(fr_pr.get("score", 99.0)) < best_sc:
					best_sc = float(fr_pr["score"])
					best_kind = "fr"
				if not pw_pr.is_empty() and float(pw_pr.get("score", 99.0)) < best_sc:
					best_sc = float(pw_pr["score"])
					best_kind = "pw"
				if best_kind == "sc":
					var sc_pid := str(sc_pr["pid"])
					var sc_rec_f: Dictionary = bay_builder.find_piece(sc_pid) if bay_builder != null else {}
					var is_frontier_sc := (not sc_rec_f.is_empty()) and BayEngineering.is_frontier_site_id(BayEngineering.site_at_pos(sc_rec_f["pos"] as Vector3))
					if visitors != null:
						visitors.rebuild_nav_graph(bay, bay_builder, save)
					var sc_res := skycars.interact_piece(sc_pid, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null, clock, sky_clock, false)
					skycars.step(0.0, clock, sky_clock, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null)
					_skycar_summary = skycars.hud_summary(save)
					if visitors != null and skycars.nav_dirty:
						skycars.nav_dirty = false
						visitors.rebuild_nav_graph(bay, bay_builder, save)
						if is_frontier_sc:
							visitors.sync_residents(save, bay_builder, skycars)
						_sync_frontier_visibility()
					pilot_walk.swing_tool()
					audio_cues.sound("mooring" if bool(sc_res.get("ok", false)) else "radio_click")
					flash(str(sc_res.get("msg", sc_res.get("reason", ""))))
					if bool(sc_res.get("ok", false)):
						_save_now()
					return
				elif best_kind == "ind":
					var ind_res := BayIndustry.interact_piece(save, bay_builder, str(ind_pr["pid"]))
					industry.step(0.0, save, bay_builder, power_net, logistics)
					_industry_summary = industry.hud_summary(save)
					if engineering != null:
						engineering.sync_from_save(save)
					if frontier_content != null:
						frontier_content.sync_from_save(save)
					if logistics != null:
						logistics.sync_stockpiles(save)
					pilot_walk.swing_tool()
					audio_cues.sound("mooring" if bool(ind_res.get("ok", false)) else "radio_click")
					flash(str(ind_res.get("msg", ind_res.get("reason", ""))))
					if bool(ind_res.get("ok", false)):
						_save_now()
					return
				elif best_kind == "fr":
					var fr_res := freight.interact_piece(str(fr_pr["pid"]), save, bay_builder, pilot_walk.pos)
					freight.step(0.0, save, bay_builder, power_net, logistics, visitors)
					_freight_summary = freight.hud_summary(save)
					if engineering != null:
						engineering.sync_from_save(save)
					if frontier_content != null:
						frontier_content.sync_from_save(save)
					pilot_walk.swing_tool()
					audio_cues.sound("mooring" if bool(fr_res.get("ok", false)) else "radio_click")
					flash(str(fr_res.get("msg", fr_res.get("reason", ""))))
					if bool(fr_res.get("ok", false)):
						_save_now()
					return
				elif best_kind == "pw":
					var pw_res := power_net.interact_piece(str(pw_pr["pid"]), save, bay_builder)
					if not pw_res.is_empty():
						power_net.step(0.0, clock, sky_clock, save, bay_builder)
						_power_summary = power_net.hud_summary()
						if industry != null:
							industry.step(0.0, save, bay_builder, power_net, logistics)
							_industry_summary = industry.hud_summary(save)
						if engineering != null:
							engineering.sync_from_save(save)
						if frontier_content != null:
							frontier_content.sync_from_save(save)
						pilot_walk.swing_tool()
						audio_cues.sound("mooring" if bool(pw_res.get("ok", false)) else "radio_click")
						flash(str(pw_res.get("msg", pw_res.get("reason", ""))))
						if bool(pw_res.get("ok", false)):
							_save_now()
						return
			if visitors != null and pilot_walk.travel_state == "ground" and visitors.near_visitor_or_desk(pilot_walk.pos, bay_builder):
				_set_visitor_open(true)
				return
			if outposts != null and pilot_walk.travel_state == "ground" and not outposts.nearest_unclaimed(pilot_walk.pos, 10.5).is_empty():
				_try_claim_outpost_at(pilot_walk.pos, 10.5)
				return
			if frontier_content != null and pilot_walk.travel_state == "ground" and not frontier_content.nearest_interactable(pilot_walk.pos, 24.0).is_empty():
				var fres_f := frontier_content.interact_f(pilot_walk.pos, 24.0, save, town_author)
				if not fres_f.is_empty():
					pilot_walk.swing_tool()
					flash(str(fres_f.get("msg", fres_f.get("reason", ""))))
					audio_cues.sound("mooring" if bool(fres_f.get("ok", false)) else "radio_click")
					if bool(fres_f.get("ok", false)):
						if logistics != null:
							logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
						if visitors != null:
							visitors.rebuild_nav_graph(bay, bay_builder, save)
						_sync_frontier_visibility()
						_save_now()
					return
			if lanternmouth != null and pilot_walk.travel_state == "ground":
				_sync_live_vessels_to_save()
				var lm_f := lanternmouth.interact_f(pilot_walk.pos, "foot", save, clock, frontier.get_lanternmouth_node() if frontier != null else null)
				if not lm_f.is_empty():
					if str(lm_f.get("kind", "")) == "open_harbour_desk":
						_set_lanternmouth_desk_open(true)
						return
					pilot_walk.swing_tool()
					flash(str(lm_f.get("msg", lm_f.get("reason", ""))))
					audio_cues.sound("mooring" if bool(lm_f.get("ok", false)) else "radio_click")
					if lm_f.get("radio") is Dictionary and not (lm_f["radio"] as Dictionary).is_empty():
						var rlm: Dictionary = lm_f["radio"]
						show_radio(str(rlm["line"]), str(rlm.get("speaker", "mara")), str(rlm.get("loc", "LANTERNMOUTH BAY")))
					if bool(lm_f.get("ok", false)):
						if frontier_content != null:
							frontier_content.sync_from_save(save, bay_builder)
						_sync_vessel_cargo_visuals()
						_save_now()
					return
			if engineering != null and pilot_walk.travel_state == "ground":
				var rem_f := BayEngineering.nearest_site(pilot_walk.pos, BayEngineering.REMOTE_BUILD_RADIUS_M)
				if not rem_f.is_empty():
					var rsid_f := str(rem_f["id"])
					if pilot_walk.pos.distance_to(BayEngineering.deposit_world_pos(rsid_f)) <= 6.5:
						if BayEngineering.rack_total_count(save, rsid_f) >= BayEngineering.RACK_CAP:
							flash("%s Staging Rack is full (%d/%d) — build or haul crates out before mining more." % [str(rem_f["short"]), BayEngineering.rack_total_count(save, rsid_f), BayEngineering.RACK_CAP])
							audio_cues.sound("radio_click")
							return
						var dep_mat := BayEngineering.consume_one_deposit_unit(save, rsid_f)
						if not dep_mat.is_empty():
							BayEngineering.deposit_crate_to_rack(save, rsid_f, dep_mat, 1)
							engineering.sync_from_save(save)
							if frontier_content != null:
								frontier_content.sync_from_save(save)
							pilot_walk.swing_tool()
							audio_cues.sound("mooring")
							flash("Mined +1 %s into %s Rack (%d left)." % [dep_mat.capitalize(), str(rem_f["short"]), BayEngineering.deposit_charges_left(save, rsid_f)])
							_save_now()
							return
						else:
							flash("%s deposit is depleted." % str(rem_f["deposit_label"]))
							return
			var crate := _nearest_crate()
			if not crate.is_empty() and pilot_walk.travel_state == "ground":
				_pickup_crate(crate)
				return
			if hubs != null and pilot_walk.travel_state == "ground":
				if WrensLayout.is_wrens_trade_zone(pilot_walk.pos):
					_set_hub_open(true, NeighbourHubs._by_id("wrens"))
					return
				if KilnLayout.is_on_crown_strip(pilot_walk.pos, 6.0) and KilnLayout.near_crown_lift(pilot_walk.pos, 4.2).is_empty():
					_set_hub_open(true, NeighbourHubs._by_id("kiln"))
					return
			var climb := FirstLightBay.nearest_climbable(pilot_walk.pos)
			if not climb.is_empty():
				pilot_walk.start_climb(climb)
				flash("Climbing %s (W/S climb, Space/F release)." % str(climb["label"]))
				return
			if pilot_walk.travel_state == "swim":
				var haul_f := _nearest_swim_haulout(pilot_walk.pos, 3.8)
				if not haul_f.is_empty():
					_haul_out_from_swim(haul_f)
					return
			if _try_ride_zipline_or_lift():
				return
			if pilot_walk.travel_state == "ground":
				if pilot_walk.tool_slot == 2:
					var hi := pilot_walk.toggle_lantern_beam()
					audio_cues.sound("radio_click")
					flash("Brass Oil Lantern beam raised (24 m night & cave reach)." if hi else "Brass Oil Lantern set to warm watch glow (16 m).")
				else:
					pilot_walk.swing_tool()
					audio_cues.sound("radio_click")
					flash("%s swing." % pilot_walk.active_tool_name())

	var prev: Vector3 = pilot_walk.pos
	var prev_state: String = pilot_walk.travel_state
	var prev_zip: bool = pilot_walk.zip_active
	var walk_v := float(input.get("walk", 0.0))
	var turn_v := float(input.get("walk_turn", 0.0))
	var jump_b := bool(pressed.get(KEY_SPACE, false))
	var sprint_b := bool(input.get("sprint", false)) or bool(input.get("keys", {}).get(KEY_SHIFT, false))

	if pilot_walk.surface_kind == "carrier":
		pilot_walk.pos = carrier.carry_point(pilot_walk.pos)
		pilot_walk.yaw = wrapf(pilot_walk.yaw + float(carrier.last_yaw_delta), -PI, PI)
		prev = pilot_walk.pos

	pilot_walk.craft_ref_pos = sim.pos
	pilot_walk.tick(dt, walk_v, turn_v, jump_b, clock, sprint_b)

	if pilot_walk.surface_kind == "carrier":
		var loc: Vector3 = carrier.world_to_local(pilot_walk.pos)
		loc.x = clampf(loc.x, -Leviathan.DECK_HALF_WID + 1.4, Leviathan.DECK_HALF_WID - 1.4)
		loc.z = clampf(loc.z, -Leviathan.DECK_HALF_LEN + 2.2, Leviathan.DECK_HALF_LEN - 2.2)
		if loc.x > 9.4 and absf(loc.z - Leviathan.WORKSHOP_LOCAL.z) < 4.5:
			loc.x = 9.4
		var deck_p: Vector3 = carrier.local_to_world(Vector3(loc.x, Leviathan.DECK_OFFSET_Y, loc.z))
		pilot_walk.pos.x = deck_p.x
		pilot_walk.pos.z = deck_p.z
		pilot_walk.floor_y = carrier.pos.y + Leviathan.DECK_OFFSET_Y
		if pilot_walk.grounded:
			pilot_walk.pos.y = pilot_walk.floor_y
		pilot_walk.position = pilot_walk.pos
		return

	if pilot_walk.travel_state == "swim":
		if jump_b:
			var haul_sp := _nearest_swim_haulout(pilot_walk.pos, 3.8)
			if not haul_sp.is_empty():
				_haul_out_from_swim(haul_sp)
				return
		# Always resolve steep obstacle/dock/pier/cliff collisions FIRST so swimmers cannot wade into solids!
		# (`swim_motion` ignores gentle sloping sandy beaches with |n.y| >= 0.58.)
		if shore != null:
			var sw_hit: Dictionary = shore.swim_motion(prev, pilot_walk.pos - prev, 0.52)
			if bool(sw_hit.get("hit", false)):
				var sw_pos: Vector3 = sw_hit.get("pos", pilot_walk.pos)
				pilot_walk.pos.x = sw_pos.x
				pilot_walk.pos.z = sw_pos.z
				pilot_walk.position = pilot_walk.pos
		var wade_y := _beach_wade_floor(pilot_walk.pos)
		if wade_y >= PilotWalk.SWIM_TO_WADE_Y:
			pilot_walk.travel_state = "ground"
			pilot_walk.grounded = true
			pilot_walk.vy = 0.0
			pilot_walk.floor_y = wade_y
			pilot_walk.pos.y = wade_y
			pilot_walk.is_wading = wade_y <= PilotWalk.WADE_ENTER_Y
			pilot_walk.surface_kind = "pontoon"
			pilot_walk.surface_name = _surface_name_at(pilot_walk.pos)
			pilot_walk.position = pilot_walk.pos
			pilot_walk.set_tool_slot(pilot_walk.tool_slot)
			flash("Waded ashore onto %s." % pilot_walk.surface_name)
	elif pilot_walk.travel_state == "ground":
		if prev_state == "climb" or prev_zip or pilot_walk.zip_active:
			return
		# Smooth horizontal obstacle wall-sliding against steep rocks, sheds, cabins, piers & pylons
		if shore != null and Vector2(pilot_walk.pos.x - prev.x, pilot_walk.pos.z - prev.z).length_squared() > 0.000004 and not WrensLayout.is_at_wrens_precinct(pilot_walk.pos):
			var on_sb := float(FirstLightBay._switchback_floor(pilot_walk.pos - FirstLightBay.CENTER, pilot_walk.floor_y)["y"]) > -100.0
			if not on_sb:
				var slid := shore.foot_obstacle_slide(prev, pilot_walk.pos, pilot_walk.floor_y, 0.36)
				pilot_walk.pos.x = slid.x
				pilot_walk.pos.z = slid.z
				pilot_walk.position = pilot_walk.pos
		# Keep the aviator on real walkable surfaces, or smoothly wade/jump into open water!
		var prev_floor := _walk_floor_query(prev, pilot_walk.floor_y)
		if prev_floor > -100.0:
			_last_valid_foot_pos = Vector3(prev.x, prev_floor, prev.z)
		var floor_here := _walk_floor_query(pilot_walk.pos, pilot_walk.floor_y)
		if floor_here <= -100.0:
			var prev_wade := _beach_wade_floor(prev)
			var wading_deep := bool(pilot_walk.grounded) and prev_wade > -100.0 and prev_wade <= 0.25 and (shore == null or not shore.under_terrain(pilot_walk.pos + Vector3.UP * 0.4))
			if wading_deep:
				pilot_walk.enter_swim(pilot_walk.pos)
				audio_cues.sound("smooth_splash")
				flash("Swimming (Shift fast swim · Space/F climb dock · E board nearby skiff/plane).")
				return
			elif not bool(pilot_walk.grounded) and pilot_walk.floor_y <= 3.6:
				# Guard against jumping off into any solid building/hull/terrain above waterline (prevents infinite fall & indoor swim!)
				# Allow leaping cleanly over thin flush pier/barge fender lips into open water, while blocking inland berms, walls, or descending onto solids.
				var solid_below := false
				if shore != null:
					var top_ray := Vector3(pilot_walk.pos.x, maxf(pilot_walk.pos.y + 0.5, 4.5), pilot_walk.pos.z)
					var bot_ray := Vector3(pilot_walk.pos.x, 0.05, pilot_walk.pos.z)
					var s_hit: Dictionary = shore.trace(top_ray, bot_ray, ShoreContact.SOLIDS)
					if not s_hit.is_empty():
						var hit_y := float((s_hit["position"] as Vector3).y)
						if hit_y > pilot_walk.floor_y + 0.25 or float(pilot_walk.pos.y) < hit_y - 0.05 or (float(pilot_walk.vy) <= 0.0 and float(pilot_walk.pos.y) <= hit_y + 0.12):
							solid_below = true
						else:
							var hdir := Vector2(pilot_walk.pos.x - prev.x, pilot_walk.pos.z - prev.z)
							if hdir.length_squared() < 0.0001:
								hdir = Vector2(sin(pilot_walk.yaw), -cos(pilot_walk.yaw))
							else:
								hdir = hdir.normalized()
							var ahead := pilot_walk.pos + Vector3(hdir.x * 0.85, 0.0, hdir.y * 0.85)
							var ahead_top := Vector3(ahead.x, maxf(pilot_walk.pos.y + 0.5, 4.5), ahead.z)
							if not shore.trace(ahead_top, Vector3(ahead.x, 0.05, ahead.z), ShoreContact.SOLIDS).is_empty():
								solid_below = true
				if solid_below:
					var try_x_air := Vector3(pilot_walk.pos.x, pilot_walk.pos.y, prev.z)
					var try_z_air := Vector3(prev.x, pilot_walk.pos.y, pilot_walk.pos.z)
					if _walk_floor_query(try_x_air, pilot_walk.floor_y) > -100.0:
						pilot_walk.pos = try_x_air
					elif _walk_floor_query(try_z_air, pilot_walk.floor_y) > -100.0:
						pilot_walk.pos = try_z_air
					elif _walk_floor_query(Vector3(prev.x, pilot_walk.pos.y, prev.z), pilot_walk.floor_y) > -100.0:
						pilot_walk.pos = Vector3(prev.x, pilot_walk.pos.y, prev.z)
					else:
						pilot_walk.pos = Vector3(_last_valid_foot_pos.x, maxf(pilot_walk.pos.y, _last_valid_foot_pos.y), _last_valid_foot_pos.z)
					pilot_walk.position = pilot_walk.pos
				elif float(pilot_walk.pos.y) <= 0.08 and float(pilot_walk.vy) <= 0.0:
					pilot_walk.enter_swim(pilot_walk.pos)
					audio_cues.sound("smooth_splash")
					flash("Splashed into water! (Shift fast swim · Space/F climb dock · E board skiff/plane).")
					return
			else:
				# Smooth axis-separated slide along sharp dock/cliff edges instead of hard dead-stopping
				var try_x := Vector3(pilot_walk.pos.x, pilot_walk.pos.y, prev.z)
				var try_z := Vector3(prev.x, pilot_walk.pos.y, pilot_walk.pos.z)
				if _walk_floor_query(try_x, pilot_walk.floor_y) > -100.0:
					pilot_walk.pos = try_x
				elif _walk_floor_query(try_z, pilot_walk.floor_y) > -100.0:
					pilot_walk.pos = try_z
				else:
					pilot_walk.pos = Vector3(prev.x, pilot_walk.pos.y, prev.z)
				pilot_walk.position = pilot_walk.pos
			floor_here = _walk_floor_query(pilot_walk.pos, pilot_walk.floor_y)
		if floor_here > -100.0:
			_last_valid_foot_pos = Vector3(pilot_walk.pos.x, floor_here, pilot_walk.pos.z)
			pilot_walk.floor_y = floor_here
			if not pilot_walk.grounded and pilot_walk.pos.y <= floor_here and pilot_walk.vy <= 0.0:
				pilot_walk.pos.y = floor_here
				pilot_walk.vy = 0.0
				pilot_walk.grounded = true
				pilot_walk.position = pilot_walk.pos
			pilot_walk.is_wading = pilot_walk.grounded and floor_here <= PilotWalk.WADE_ENTER_Y and floor_here >= PilotWalk.WADE_TO_SWIM_Y - 0.08
			pilot_walk.surface_name = _surface_name_at(pilot_walk.pos)
	if build_mode:
		_update_build_ghost()

func _step_build_page(delta: int) -> void:
	var all_p: Array = KitCatalog.all_pieces()
	if cockpit_hud != null and str(cockpit_hud.build_category) != "all":
		var filt: Array = cockpit_hud.filtered_build_indices(all_p)
		if filt.is_empty():
			return
		var t_pages := maxi(1, ceili(float(filt.size()) / 10.0))
		var cur_p := clampi(int(cockpit_hud.build_cat_page), 0, t_pages - 1)
		var fpos: int = filt.find(build_idx)
		if fpos >= 0:
			cur_p = fpos / 10
		var nxt_p := posmod(cur_p + delta, t_pages)
		cockpit_hud.build_cat_page = nxt_p
		build_idx = int(filt[mini(nxt_p * 10, filt.size() - 1)])
	else:
		var total_pieces := all_p.size()
		var total_pages := maxi(1, ceili(float(total_pieces) / 10.0))
		var next_page := posmod((build_idx / 10) + delta, total_pages)
		build_idx = mini(next_page * 10, total_pieces - 1)
	_refresh_socket_markers()
	_update_build_ghost()

func _select_build_slot(slot_i: int) -> void:
	var all_p: Array = KitCatalog.all_pieces()
	if cockpit_hud != null and str(cockpit_hud.build_category) != "all":
		var filt: Array = cockpit_hud.filtered_build_indices(all_p)
		var base_f := clampi(int(cockpit_hud.build_cat_page), 0, maxi(0, ceili(float(filt.size()) / 10.0) - 1)) * 10
		if base_f + slot_i < filt.size():
			build_idx = int(filt[base_f + slot_i])
			_refresh_socket_markers()
			_update_build_ghost()
	else:
		var page_base := (build_idx / 10) * 10
		if page_base + slot_i < all_p.size():
			build_idx = page_base + slot_i
			_refresh_socket_markers()
			_update_build_ghost()

func _kiln_casting_state() -> String:
	return str((save.kiln_tow as Dictionary).get("casting_state", "floating")) if save != null else "floating"

func _kiln_casting_pos() -> Vector3:
	if save == null:
		return KilnLayout.CASTING_START_POS
	var arr: Variant = (save.kiln_tow as Dictionary).get("pos", [KilnLayout.CASTING_START_POS.x, 0.9, KilnLayout.CASTING_START_POS.z])
	if arr is Array and (arr as Array).size() == 3:
		return Vector3(float(arr[0]), 0.9, float(arr[2]))
	return KilnLayout.CASTING_START_POS

func _set_kiln_casting_pos(p: Vector3) -> void:
	if save == null:
		return
	save.kiln_tow["pos"] = [p.x, 0.9, p.z]

func _near_floating_kiln_casting(v_pos: Vector3) -> bool:
	if _kiln_casting_state() != "floating":
		return false
	var cp := _kiln_casting_pos()
	return Vector2(v_pos.x - cp.x, v_pos.z - cp.z).length() <= KilnLayout.CASTING_GRAPPLE_RANGE

func _is_towing_kiln_casting(veh: String) -> bool:
	return _kiln_casting_state() == "towed" and str((save.kiln_tow as Dictionary).get("towed_by", "")) == veh

func _kiln_casting_delivery_ready(veh: String, v_pos: Vector3, v_speed: float) -> bool:
	if not _is_towing_kiln_casting(veh) or v_speed > TRADE_DOCK_SPEED + 2.5:
		return false
	return Vector2(v_pos.x - KilnLayout.SLIP_WATER_ANCHOR.x, v_pos.z - KilnLayout.SLIP_WATER_ANCHOR.z).length() <= KilnLayout.CASTING_DELIVERY_RANGE

func _try_kiln_casting_grapple_or_release(veh: String, v_pos: Vector3, v_speed: float, wet_ok: bool) -> Dictionary:
	if save == null:
		return {"ok": false}
	if _is_towing_kiln_casting(veh):
		var cp := _kiln_casting_pos()
		save.kiln_tow["casting_state"] = "floating"
		save.kiln_tow["towed_by"] = ""
		_set_kiln_casting_pos(cp)
		audio_cues.sound("mooring")
		flash("Released Ada's Feed-Pump Casting at (%.0f, %.0f) — return anytime to re-grapple." % [cp.x, cp.z])
		_save_now()
		return {"ok": true, "mode": "casting_release"}
	if _kiln_casting_state() == "floating" and wet_ok and v_speed <= 14.0 and _near_floating_kiln_casting(v_pos):
		save.kiln_tow["casting_state"] = "towed"
		save.kiln_tow["towed_by"] = veh
		audio_cues.sound("mooring")
		flash("Grappled Ada's Lost Feed-Pump Casting! Tow east to Ada's Quay [F Deliver · Shift Release].")
		_save_now()
		return {"ok": true, "mode": "casting_grapple"}
	return {"ok": false}

func _try_deliver_kiln_casting(veh: String, v_pos: Vector3, v_speed: float) -> bool:
	if hubs == null or not _kiln_casting_delivery_ready(veh, v_pos, v_speed):
		return false
	var op_id := "op_kiln_cast_%d" % save.next_lot_id
	save.next_lot_id += 1
	var res: Dictionary = hubs.deliver_kiln_towed_casting(save, veh, clock, op_id)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		if bool(res.get("pump_started", false)):
			audio_cues.sound("horn")
		var ch_rc: Variant = res.get("chapter_radio", {})
		if ch_rc is Dictionary and not (ch_rc as Dictionary).is_empty():
			show_radio(str(ch_rc["body"]), str(ch_rc["speaker"]), str(ch_rc["title"]))
		_sync_vessel_cargo_visuals()
		flash(str(res.get("msg", "Delivered Feed-Pump Casting to Ada's Quay!")))
		_save_now()
		return true
	flash(str(res.get("reason", "")))
	return false

func _try_load_atoll_fish(veh: String) -> bool:
	if hubs == null or save == null:
		return false
	# Sprint MA-6: If an Urgent Aerial Dispatch targets Coral Atoll and player docked a loaded Seaplane ("craft"), fulfill it first!
	# (Never block a Harbour Skiff from loading reef fish at Atoll.)
	if veh == "craft":
		var udisp := BayArchipelagoGrowth.active_urgent_dispatch(save, clock)
		if not udisp.is_empty() and bool(udisp.get("active", false)) and str(udisp.get("hub_id", "")) == "atoll":
			var ureq: Dictionary = udisp.get("inputs", {}) as Dictionary
			var ab: Dictionary = save.vehicle_items(veh)
			var has_u := true
			for uk in ureq:
				if int(ab.get(uk, 0)) < int(ureq[uk]):
					has_u = false
					break
			if has_u:
				var ures := BayArchipelagoGrowth.fulfill_urgent_dispatch("atoll", veh, save, clock)
				if bool(ures.get("ok", false)):
					audio_cues.sound("mooring")
					_sync_vessel_cargo_visuals()
					if archipelago_growth != null:
						archipelago_growth.sync_from_save(save)
						_growth_summary = BayArchipelagoGrowth.hud_summary(save, clock)
					flash(str(ures.get("msg", "Delivered Urgent Atoll Dispatch!")))
					_save_now()
					return true
	var op_id := "op_atoll_fish_%d" % save.next_lot_id
	save.next_lot_id += 1
	var res: Dictionary = hubs.load_atoll_fish(save, veh, 2, clock, op_id)
	if bool(res.get("ok", false)):
		audio_cues.sound("mooring")
		compass_pin_custom = false
		hubs.compass_idx = 0
		_sync_vessel_cargo_visuals()
		if skiff != null:
			skiff.sync_visual(clock, 0.0, sky_clock.golden_at(clock))
		flash(str(res.get("msg", "Loaded Reef Fish Baskets at Coral Atoll.")))
		_save_now()
		return true
	flash(str(res.get("reason", "Unavailable")))
	return false

func _step_boat(dt: float, input: Dictionary, pressed: Dictionary) -> void:
	if pressed.has(KEY_E):
		if skiff != null and skiff.cargo_count > 0 and (not FirstLightBay.nearest_step_ashore(skiff.pos, 14.0).is_empty() or _jacks_step_point(skiff.pos).length() > 0.0):
			_unload_skiff_cargo()
		if step_ashore():
			return
	if pressed.has(KEY_SHIFT) and skiff != null:
		if _is_towing_kiln_casting("skiff") or _near_floating_kiln_casting(skiff.pos):
			var ct_b := _try_kiln_casting_grapple_or_release("skiff", skiff.pos, absf(skiff.speed), true)
			if bool(ct_b.get("ok", false)):
				return
	if pressed.has(KEY_R) and skiff != null:
		_try_rig_interact_at(skiff.pos, 26.0, 16.0)
		return
	if pressed.has(KEY_F) and skiff != null:
		if _kiln_casting_delivery_ready("skiff", skiff.pos, absf(skiff.speed)):
			if _try_deliver_kiln_casting("skiff", skiff.pos, absf(skiff.speed)):
				return
		if _near_floating_kiln_casting(skiff.pos):
			var ct_bf := _try_kiln_casting_grapple_or_release("skiff", skiff.pos, absf(skiff.speed), true)
			if bool(ct_bf.get("ok", false)):
				return
		if save.has_vehicle_cargo("skiff") and _regional_unload_ready():
			_unload_regional("skiff")
			return
		if save.has_vehicle_cargo("skiff"):
			var rem_sb := BayEngineering.nearest_site(skiff.pos, BayEngineering.DROP_INTERACT_REACH_M)
			if not rem_sb.is_empty():
				var st_b := BayEngineering.unload_vehicle_to_rack(save, str(rem_sb["id"]), "skiff")
				flash(str(st_b.get("msg", st_b.get("reason", ""))))
				audio_cues.sound("mooring" if bool(st_b.get("ok", false)) else "radio_click")
				if bool(st_b.get("ok", false)):
					if engineering != null:
						engineering.sync_from_save(save)
					if frontier_content != null:
						frontier_content.sync_from_save(save)
					_sync_vessel_cargo_visuals()
					_save_now()
				return
		if skiff.cargo_count > 0 and (not FirstLightBay.nearest_step_ashore(skiff.pos, 14.0).is_empty() or _jacks_step_point(skiff.pos).length() > 0.0):
			_unload_skiff_cargo()
			return
		if outposts != null and not outposts.nearest_unclaimed(skiff.pos, 32.0).is_empty():
			_try_claim_outpost_at(skiff.pos, 32.0)
			return
		if hubs != null and absf(skiff.speed) <= TRADE_DOCK_SPEED:
			if AtollReef.is_atoll_dock(skiff.pos):
				_try_load_atoll_fish("skiff")
				return
			var nhb: Dictionary = hubs.nearest_hub(skiff.pos)
			if not nhb.is_empty():
				_set_hub_open(true, nhb)
				return
		if frontier_content != null and not frontier_content.nearest_interactable(skiff.pos, 48.0).is_empty():
			var fres_b := frontier_content.interact_f(skiff.pos, 48.0, save, town_author)
			if not fres_b.is_empty():
				flash(str(fres_b.get("msg", fres_b.get("reason", ""))))
				audio_cues.sound("mooring" if bool(fres_b.get("ok", false)) else "radio_click")
				if bool(fres_b.get("ok", false)):
					if logistics != null:
						logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
					if visitors != null:
						visitors.rebuild_nav_graph(bay, bay_builder, save)
					_sync_frontier_visibility()
					_save_now()
				return
		if lanternmouth != null:
			_sync_live_vessels_to_save()
			var lm_b := lanternmouth.interact_f(skiff.pos, "boat", save, clock, frontier.get_lanternmouth_node() if frontier != null else null)
			if not lm_b.is_empty():
				if str(lm_b.get("kind", "")) == "open_harbour_desk":
					_set_lanternmouth_desk_open(true)
					return
				flash(str(lm_b.get("msg", lm_b.get("reason", ""))))
				if lm_b.has("radio") and not (lm_b["radio"] as Dictionary).is_empty():
					var rmb: Dictionary = lm_b["radio"]
					show_radio(str(rmb.get("line", "")), str(rmb.get("speaker", "mara")), str(rmb.get("loc", "LANTERNMOUTH BAY")))
				audio_cues.sound("mooring" if bool(lm_b.get("ok", false)) else "radio_click")
				if bool(lm_b.get("ok", false)):
					if frontier_content != null:
						frontier_content.sync_from_save(save, bay_builder)
					_sync_vessel_cargo_visuals()
					_save_now()
				return
		if wreck_field != null and skiff.cargo_count < 4:
			var wc: Dictionary = wreck_field.nearest_crate(skiff.pos, 16.0)
			if not wc.is_empty():
				wreck_field.collect_crate(str(wc["id"]))
				skiff.cargo_count += 1
				audio_cues.sound("mooring")
				flash("Hauled Brass Wreck Crate onto Skiff (%d/4). Return to First Light Wharf to unload." % skiff.cargo_count)
				return
	var power := float(input.get("walk", input.get("power", 0.0)))
	var turn := float(input.get("walk_turn", input.get("turn", 0.0)))
	var surge := (bool(input.get("sprint", false)) or bool(input.get("keys", {}).get(KEY_SHIFT, false))) and not _is_towing_kiln_casting("skiff")
	_skiff_bump_cd = maxf(0.0, _skiff_bump_cd - dt)
	skiff.tick(dt, power, turn, surge, shore.boat_motion if shore != null else Callable())
	if skiff.last_contact_speed > 2.2 and _skiff_bump_cd <= 0.0:
		_skiff_bump_cd = 0.65
		audio_cues.sound("strain", 0.42)
	if _is_towing_kiln_casting("skiff"):
		skiff.speed = clampf(skiff.speed, -5.5, 9.5)
	skiff.sync_visual(clock, dt, sky_clock.golden_at(clock))
	pilot_walk.sync_seated_boat(skiff.seat_anchor.global_transform, skiff.speed, dt)

func can_take_carrier_helm() -> bool:
	if mode == "carrier":
		return true
	if mode == "foot" and (pilot_walk.surface_kind == "carrier" or carrier.is_on_deck(pilot_walk.pos)):
		return true
	if mode == "craft" and carrier.is_on_deck(sim.pos):
		return true
	return false

func toggle_carrier_helm() -> bool:
	if mode == "carrier":
		carrier.helm_active = false
		_helm_power = 0.0
		_helm_alt = 0.0
		_helm_turn = 0.0
		mode = "foot"
		var deck_p: Vector3 = carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, 10.0))
		pilot_walk.enter(deck_p, carrier.yaw, "carrier", "CSS Sovereign Dawn", carrier.pos, Vector2(Leviathan.DECK_HALF_WID, Leviathan.DECK_HALF_LEN), carrier.deck_world_y(), sim.pos)
		audio_cues.sound("mooring")
		flash("Auto-helm engaged on CSS Sovereign Dawn — stepped out onto flight deck (press [E] to board %s)." % active_craft_name())
		_save_now()
		return true
	if not can_take_carrier_helm():
		return false
	if build_mode:
		set_build_mode(false)
	if sky_harbour != null and sky_harbour.dock_state != "patrol":
		var rel_h: Dictionary = sky_harbour.release_airship(carrier, save)
		if not bool(rel_h.get("ok", false)):
			audio_cues.sound("radio_click")
			flash(str(rel_h.get("reason", "Cannot cast off CSS Sovereign Dawn right now.")))
			return false
	carrier.external_control = false
	carrier.helm_active = true
	if carrier.is_on_deck(sim.pos) or sim.on_deck:
		carrier.plane_parked = true
		sim.on_deck = true
		sim.speed = 0.0
		carrier.parked_local = carrier.world_to_local(sim.pos)
		carrier.parked_local.y = Leviathan.DECK_OFFSET_Y + 1.05
		carrier.parked_local_yaw = wrapf(sim.yaw - carrier.yaw, -PI, PI)
	if mode == "foot":
		pilot_walk.exit()
	mode = "carrier"
	audio_cues.sound("mooring")
	flash("Helm of 310 m CSS Sovereign Dawn! W/S Throttle · A/D Rudder · ↑/↓ Altitude · Space/Ctrl 6-Gun Broadside · H/E Disembark.")
	_save_now()
	return true

func _step_carrier(dt: float, input: Dictionary, pressed: Dictionary) -> void:
	if pressed.has(KEY_H):
		toggle_carrier_helm()
		return
	if pressed.has(KEY_E):
		carrier.helm_active = false
		_helm_power = 0.0
		_helm_alt = 0.0
		_helm_turn = 0.0
		mode = "craft"
		if carrier.plane_parked:
			sim.pos = carrier.local_to_world(carrier.parked_local)
			sim.yaw = wrapf(carrier.yaw + carrier.parked_local_yaw, -PI, PI)
			sim.on_deck = true
			sim.wet = false
			sim.speed = maxf(0.0, carrier.speed)
		audio_cues.sound("prop")
		flash("Launched to %s cockpit on CSS Sovereign Dawn runway — firewall W to scramble!" % active_craft_name())
		return
	var p_in := float(input.get("power", 0.0))
	if absf(p_in) < 0.01:
		p_in = float(input.get("walk", 0.0))
	var t_in := float(input.get("turn", 0.0))
	if absf(t_in) < 0.01:
		t_in = float(input.get("walk_turn", 0.0))
	_helm_power = p_in
	_helm_alt = float(input.get("nose", 0.0))
	_helm_turn = t_in
	if pressed.has(KEY_SPACE) or pressed.has(KEY_CTRL):
		if save.peaceful_harbour:
			flash("Peaceful Harbour is ON — carrier broadsides standing down.")
		else:
			var bres: Dictionary = fortress.fire_carrier_broadside(carrier, combat)
			flash(str(bres.get("message", "")))
			if bool(bres.get("ok", false)):
				audio_cues.sound("cannon")

func _fire_craft_harpoon() -> Dictionary:
	if _is_towing_kiln_casting("craft") or (sim.wet and _near_floating_kiln_casting(sim.pos)):
		var k_tow := _try_kiln_casting_grapple_or_release("craft", sim.pos, sim.speed, sim.wet)
		if bool(k_tow.get("ok", false)):
			return k_tow
	var fwd := Vector3(sin(sim.yaw) * cos(sim.pitch), sin(sim.pitch), -cos(sim.yaw) * cos(sim.pitch)).normalized()
	# 1) Strike 195 m Sky-Dreadnought "The Ironhook" (balloons / dorsal flak / belly vault) outside Sunbreak Truce!
	if not save.peaceful_harbour and fortress.boss_alive and sim.pos.distance_to(fortress.boss_pos) <= 245.0:
		if combat.in_safe_haven(sim.pos):
			flash("SLIPWAY TRUCE: Harpoon combat lock active inside neutral Sunbreak Shoals.")
			return {"ok": false, "truce": true}
		var hres: Dictionary = fortress.try_harpoon_strike(sim.pos, fwd)
		if bool(hres.get("handled", false)):
			combat.effects.append({"kind": "explosion" if bool(hres.get("broken", false) or hres.get("defeated", false)) else "spark", "pos": hres.get("pos", fortress.boss_pos), "ttl": 0.6})
			audio_cues.sound("cannon")
			_sync_ironhook_salvage_drop()
			flash(str(hres.get("message", "Harpoon struck The Ironhook!")))
			return hres
	# 2) Tether & yank Bay Corsair Raiders during active raid
	if raids != null and not raids.raiders.is_empty():
		var best_r := {}
		var best_d := 165.0
		for r in raids.raiders:
			if float(r.get("hp", 0.0)) <= 0.0:
				continue
			var rp: Vector3 = r["pos"]
			var to_r: Vector3 = rp - (sim.pos as Vector3)
			var d: float = to_r.length()
			if d < best_d and to_r.normalized().dot(fwd) >= 0.65:
				best_d = d
				best_r = r
		if not best_r.is_empty():
			best_r["hp"] = maxf(0.0, float(best_r["hp"]) - 45.0)
			combat.effects.append({"kind": "spark", "pos": best_r["pos"], "ttl": 0.55})
			audio_cues.sound("mooring")
			flash("Harpoon tethered Corsair raider (-45 HP, speed yanked)!")
			return {"ok": true, "mode": "raid_tether"}
	# 3) Roaming outer-region Corsair Skiffs / Pirate Gunboat / Charter Convoy via CombatHarpoon (physical salvage, 0 scrip!)
	if not save.peaceful_harbour:
		var cres: Dictionary = combat.fire_harpoon(sim.pos, fwd)
		if bool(cres.get("ok", false)) or bool(cres.get("truce", false)):
			audio_cues.sound("mooring" if bool(cres.get("ok", false)) else "radio_click")
			_sync_combat_salvage_drops()
			flash(str(cres.get("message", "")))
			return cres
	# 4) Long-range Wreck Field Pod grapple (68 m harpoon reach!)
	var pod_cap: int = active_craft_sling_cap()
	if wreck_field != null and craft_slung_crates.size() < pod_cap and sim.pos.y <= 48.0:
		var wc: Dictionary = wreck_field.nearest_crate(sim.pos, 68.0)
		if not wc.is_empty():
			wreck_field.collect_crate(str(wc["id"]))
			craft_slung_crates.append({"id": str(wc["id"]), "yield": (wc["yield"] as Dictionary).duplicate()})
			audio_cues.sound("mooring")
			flash("Harpoon reeled Brass Wreck Pod onto %s wing sling (%d/%d)!" % [active_craft_name(), craft_slung_crates.size(), pod_cap])
			return {"ok": true, "mode": "wreck_grapple"}
	# 5) Aerial cliff/outpost rigging anchor bolt (85 m reach)
	if logistics != null and _try_rig_interact_at(sim.pos, 85.0, 48.0):
		return {"ok": true, "mode": "rig_anchor"}
	flash("Harpoon fired clear — aim at The Ironhook, a Corsair, a Wreck Pod, or an Outpost Rig.")
	return {"ok": false}

func _sync_ironhook_salvage_drop() -> void:
	if int(fortress.dreadnoughts_sunk) > ironhook_salvages_claimed:
		var drops: int = int(fortress.dreadnoughts_sunk) - ironhook_salvages_claimed
		ironhook_salvages_claimed = int(fortress.dreadnoughts_sunk)
		var crane_bonus: int = 2 if (fortress != null and bool(fortress.upgrade_hangar_crane)) else 0
		var brass_gain: int = (6 + crane_bonus) * drops
		var ore_gain: int = (4 + crane_bonus) * drops
		var silk_gain: int = 4 * drops
		save.resources["brass"] = mini(99999, int(save.resources.get("brass", 0)) + brass_gain)
		save.resources["volcanic_ore"] = mini(99999, int(save.resources.get("volcanic_ore", 0)) + ore_gain)
		save.resources["caldera_silk"] = mini(99999, int(save.resources.get("caldera_silk", 0)) + silk_gain)
		if logistics != null:
			logistics.sync_stockpiles(save)
		audio_cues.sound("mooring")
		var bonus_tag := " [+Crane Gantry Bonus]" if crane_bonus > 0 else ""
		flash("THE IRONHOOK VAULT CRACKED! Salvaged +%d Brass, +%d Volcanic Ore, +%d Caldera Silk%s (trade for scrip!)." % [brass_gain, ore_gain, silk_gain, bonus_tag])
		_save_now()

func _sync_combat_salvage_drops() -> void:
	var new_def: int = int(combat.pirates_defeated) - _prev_combat_defeats
	var new_prz: int = int(combat.prizes_snatched) - _prev_combat_prizes
	if new_def > 0 or new_prz > 0:
		_prev_combat_defeats = int(combat.pirates_defeated)
		_prev_combat_prizes = int(combat.prizes_snatched)
		var mats: int = new_def + new_prz
		save.resources["scrap"] = mini(99999, int(save.resources.get("scrap", 0)) + 2 * mats)
		save.resources["brass"] = mini(99999, int(save.resources.get("brass", 0)) + mats)
		if logistics != null:
			logistics.sync_stockpiles(save)

func _step_craft(dt: float, input: Dictionary, pressed: Dictionary) -> void:
	if pressed.has(KEY_H):
		if toggle_carrier_helm():
			return
	if pressed.has(KEY_E):
		if not craft_slung_crates.is_empty() and sim.pos.distance_to(FirstLightBay.CENTER) <= 105.0:
			_unload_craft_cargo()
		if step_ashore():
			return
	if pressed.has(KEY_R):
		_try_rig_interact_at(sim.pos, 42.0, 34.0)
	if pressed.has(KEY_SHIFT):
		var h_out := _fire_craft_harpoon()
		if bool(h_out.get("ok", false)) or bool(h_out.get("handled", false)) or bool(h_out.get("truce", false)):
			return
	if pressed.has(KEY_F):
		if _kiln_casting_delivery_ready("craft", sim.pos, sim.speed):
			if _try_deliver_kiln_casting("craft", sim.pos, sim.speed):
				return
		if sim.wet and _near_floating_kiln_casting(sim.pos):
			var kt_cf := _try_kiln_casting_grapple_or_release("craft", sim.pos, sim.speed, sim.wet)
			if bool(kt_cf.get("ok", false)):
				return
		var crown_hub_ready: bool = bool(sim.on_deck) and float(sim.speed) <= DECK_ASHORE_SPEED and (WrensLayout.is_on_crown_strip(sim.pos, 10.0) or KilnLayout.is_on_crown_strip(sim.pos, 10.0))
		if save.has_vehicle_cargo("craft") and _regional_unload_ready():
			_unload_regional("craft")
			return
		if save.has_vehicle_cargo("craft") and not crown_hub_ready:
			var rem_sc := BayEngineering.nearest_site(sim.pos, BayEngineering.DROP_INTERACT_REACH_M)
			var rem_top_y := maxf(float((rem_sc["pos"] as Vector3).y), float((rem_sc.get("crown_pos", rem_sc["pos"]) as Vector3).y)) if not rem_sc.is_empty() else 0.0
			if not rem_sc.is_empty() and (sim.wet or sim.pos.y <= rem_top_y + 30.0):
				var st_c := BayEngineering.unload_vehicle_to_rack(save, str(rem_sc["id"]), "craft")
				flash(str(st_c.get("msg", st_c.get("reason", ""))))
				audio_cues.sound("mooring" if bool(st_c.get("ok", false)) else "radio_click")
				if bool(st_c.get("ok", false)):
					if engineering != null:
						engineering.sync_from_save(save)
					if frontier_content != null:
						frontier_content.sync_from_save(save)
					_sync_vessel_cargo_visuals()
					_save_now()
				return
		if not craft_slung_crates.is_empty() and sim.pos.distance_to(FirstLightBay.CENTER) <= 85.0:
			_unload_craft_cargo()
			return
		if pressed.has(KEY_F) and outposts != null and not outposts.nearest_unclaimed(sim.pos, 46.0).is_empty() and (sim.wet or sim.speed < 28.0 or sim.pos.y < 36.0):
			_try_claim_outpost_at(sim.pos, 46.0)
			return
		elif wreck_field != null and craft_slung_crates.size() < active_craft_sling_cap() and sim.pos.y <= 32.0:
			var wc: Dictionary = wreck_field.nearest_crate(sim.pos, 46.0)
			if not wc.is_empty():
				wreck_field.collect_crate(str(wc["id"]))
				craft_slung_crates.append({"id": str(wc["id"]), "yield": (wc["yield"] as Dictionary).duplicate()})
				audio_cues.sound("mooring")
				flash("Grappled Brass Wreck Pod underneath %s (%d/%d). Fly home to First Light Bay!" % [active_craft_name(), craft_slung_crates.size(), active_craft_sling_cap()])
				return
		if hubs != null and ((sim.wet and sim.speed <= TRADE_DOCK_SPEED) or crown_hub_ready):
			if sim.wet and AtollReef.is_atoll_dock(sim.pos):
				_try_load_atoll_fish("craft")
				return
			var nhc: Dictionary = hubs.nearest_hub(sim.pos)
			if not nhc.is_empty():
				_set_hub_open(true, nhc)
				return
		if pressed.has(KEY_F) and lanternmouth != null and (sim.wet or (sim.speed < 28.0 and sim.pos.y < 32.0)):
			_sync_live_vessels_to_save()
			var lm_c := lanternmouth.interact_f(sim.pos, "craft", save, clock, frontier.get_lanternmouth_node() if frontier != null else null)
			if not lm_c.is_empty():
				if str(lm_c.get("kind", "")) == "open_harbour_desk":
					_set_lanternmouth_desk_open(true)
					return
				flash(str(lm_c.get("msg", lm_c.get("reason", ""))))
				audio_cues.sound("mooring" if bool(lm_c.get("ok", false)) else "radio_click")
				if lm_c.get("radio") is Dictionary and not (lm_c["radio"] as Dictionary).is_empty():
					var rlm_c: Dictionary = lm_c["radio"]
					show_radio(str(rlm_c["line"]), str(rlm_c.get("speaker", "mara")), str(rlm_c.get("loc", "LANTERNMOUTH BAY")))
				if bool(lm_c.get("ok", false)):
					if frontier_content != null:
						frontier_content.sync_from_save(save, bay_builder)
					_sync_vessel_cargo_visuals()
					_save_now()
				return
		if pressed.has(KEY_F) and frontier_content != null and not frontier_content.nearest_interactable(sim.pos, 64.0).is_empty() and (sim.wet or sim.speed < 36.0 or sim.pos.y < 52.0):
			var fres_c := frontier_content.interact_f(sim.pos, 64.0, save, town_author)
			if not fres_c.is_empty():
				flash(str(fres_c.get("msg", fres_c.get("reason", ""))))
				audio_cues.sound("mooring" if bool(fres_c.get("ok", false)) else "radio_click")
				if bool(fres_c.get("ok", false)):
					if logistics != null:
						logistics.refresh_endpoints(bay, bay_builder, outposts, save, sky_harbour)
					if visitors != null:
						visitors.rebuild_nav_graph(bay, bay_builder, save)
					_sync_frontier_visibility()
					_save_now()
				return
	if pressed.has(KEY_CTRL):
		var hit_haven := {}
		if frontier_content != null:
			hit_haven = frontier_content.fire_at_haven(sim.pos, save)
		if not hit_haven.is_empty():
			audio_cues.sound("cannon")
			flash(str(hit_haven.get("msg", "")))
			if bool(hit_haven.get("cleared", false)):
				_save_now()
		elif raids != null and not raids.raiders.is_empty():
			var gmsg: String = raids.fire_player_guns(sim.pos, sim.yaw, clock, bay_builder, save)
			audio_cues.sound("cannon")
			if not gmsg.is_empty():
				flash(gmsg)
		elif not save.peaceful_harbour:
			var fwd_g := Vector3(sin(sim.yaw) * cos(sim.pitch), sin(sim.pitch), -cos(sim.yaw) * cos(sim.pitch)).normalized()
			var gres: Dictionary = combat.fire_nose_guns(sim.pos, fwd_g)
			if bool(gres.get("ok", false)):
				audio_cues.sound("cannon")
			elif bool(gres.get("truce", false)):
				flash(str(gres.get("message", "")))
		elif raids != null:
			var gmsg: String = raids.fire_player_guns(sim.pos, sim.yaw, clock, bay_builder, save)
			audio_cues.sound("cannon")
			if not gmsg.is_empty():
				flash(gmsg)
	var drift: Vector3 = sky_clock.wind_at(sim.pos, clock) + sky_clock.squall_wind_at(sim.pos, clock)
	var deck_y: float = carrier.deck_height_at(sim.pos)
	var runway_y: float = maxf(maxf(WrensLayout.runway_height_at(sim.pos), KilnLayout.runway_height_at(sim.pos)), maxf(grand_regions.runway_height_at(sim.pos), deck_y))
	var updraft: float = grand_regions.thermal_updraft_at(sim.pos)
	if updraft > 0.05 and runway_y <= 2.0 and not sim.wet and not sim.on_deck:
		drift.y += updraft
	if Blackwater.is_inside_cave(sim.pos):
		drift = Vector3.ZERO
	elif Blackwater.is_in_canyon_or_cove(sim.pos):
		drift *= 0.22
	var power := float(input.get("power", 0.0))
	var nose := float(input.get("nose", 0.0))
	var turn := float(input.get("turn", 0.0))
	sim.cargo_kg = REGIONAL_CARGO_KG if save.has_vehicle_cargo("craft") else 0.0
	var kiln_tow_drag: float = (1.8 + 0.14 * float(sim.speed)) if (_is_towing_kiln_casting("craft") and bool(sim.wet)) else 0.0
	sim.tick(dt, power, nose, turn, false, drift, kiln_tow_drag, shore.aircraft_motion, runway_y)
	if _is_towing_kiln_casting("craft") and not sim.wet and sim.pos.y > 4.5:
		var cp_air := _kiln_casting_pos()
		save.kiln_tow["casting_state"] = "floating"
		save.kiln_tow["towed_by"] = ""
		_set_kiln_casting_pos(cp_air)
		flash("Tow line parted on liftoff — Feed-Pump Casting stayed afloat at (%.0f, %.0f)." % [cp_air.x, cp_air.z])
		_save_now()
	if sim.on_deck and carrier.is_on_deck(sim.pos):
		sim.pos = carrier.carry_point(sim.pos)
		sim.yaw = wrapf(sim.yaw + float(carrier.last_yaw_delta), -PI, PI)
	if sim.impact_speed > 0.0:
		contacts += 1
		audio_cues.sound("strain", 0.8)
		if sim.hard_strike:
			flash("Hard strike! Turn clear of the rocks.")
	if sim.just_splashed:
		sea_sky.trigger_touchdown_burst(sim.pos)
		audio_cues.sound("heavy_splash" if sim.touchdown_vs > 6.2 else "smooth_splash")
	if not sim.landing_grade.is_empty():
		last_landing_grade = sim.landing_grade
		flash(sim.landing_grade)
		_save_now()

func _step_world(dt: float) -> void:
	_sync_live_vessels_to_save()
	_modal_sync_timer += dt
	var sync_modals_now := _modal_sync_timer >= 0.20
	if sync_modals_now:
		_modal_sync_timer = 0.0
	var pre_cpos: Vector3 = carrier.pos if carrier != null else Vector3.ZERO
	var pre_cyaw: float = float(carrier.yaw) if carrier != null else 0.0
	var plane_was_on_deck: bool = carrier != null and sim != null and mode != "carrier" and sim.on_deck and carrier.is_on_deck(sim.pos)
	var pre_plane_loc: Vector3 = carrier.world_to_local(sim.pos) if plane_was_on_deck else Vector3.ZERO
	var pre_plane_lyaw: float = wrapf(sim.yaw - pre_cyaw, -PI, PI) if plane_was_on_deck else 0.0
	if sky_harbour != null:
		sky_harbour.step(dt, clock, save, carrier, bay_builder)
		var sh_event_fired := not sky_harbour.last_event_msg.is_empty() or sky_harbour.pad_changed_flag
		if not sky_harbour.last_event_msg.is_empty():
			flash(sky_harbour.last_event_msg)
			audio_cues.sound("mooring")
			if frontier_content != null:
				frontier_content.sync_from_save(save, bay_builder)
			_save_now()
		if sky_harbour.pad_changed_flag:
			if logistics != null:
				logistics.sync_stockpiles(save)
			if frontier_content != null:
				frontier_content.sync_from_save(save, bay_builder)
			_save_now()
		if sky_harbour_open and sky_harbour_panel != null and (sync_modals_now or sh_event_fired):
			var on_car_w := pilot_walk != null and pilot_walk.surface_kind == "carrier"
			var near_act_w := on_car_w or sky_harbour.near_active_berth_mast(pilot_walk.pos, bay_builder, 26.0, save)
			sky_harbour_panel.sync_from(save, sky_harbour, bay_builder, on_car_w, clock, near_act_w)
		if carrier_view != null:
			var sh_st: Dictionary = BaySkyHarbour.ensure_state(save)
			var sh_job: Dictionary = sh_st["workshop_job"]
			var j_act: bool = bool(sh_job.get("active", false))
			var j_lbl := "ONBOARD SKY-WORKSHOP · %d%%\nFORGING -> MAST CARGO LIFT" % roundi(float(sh_job.get("progress", 0.0)) * 100.0) if j_act else "ONBOARD SKY-WORKSHOP [F / K]\nONBOARD: %s" % BaySkyHarbour.onboard_stores_summary(save)
			carrier_view.sync_workshop_visual(j_act, j_lbl, clock)
	carrier.tick(dt, _helm_power if mode == "carrier" else 0.0, _helm_alt if mode == "carrier" else 0.0, _helm_turn if mode == "carrier" else 0.0)
	if carrier != null:
		carrier.last_move_delta = carrier.pos - pre_cpos
		carrier.last_yaw_delta = wrapf(carrier.yaw - pre_cyaw, -PI, PI)
		if mode == "carrier" and carrier.plane_parked:
			sim.pos = carrier.local_to_world(carrier.parked_local)
			sim.yaw = wrapf(carrier.yaw + carrier.parked_local_yaw, -PI, PI)
		elif plane_was_on_deck and mode != "craft":
			sim.pos = carrier.local_to_world(pre_plane_loc)
			sim.yaw = wrapf(carrier.yaw + pre_plane_lyaw, -PI, PI)
	if not save.peaceful_harbour:
		var fp_c := focus_pos()
		var safe_c: bool = combat.in_safe_haven(fp_c)
		combat.tick(dt, fp_c, safe_c, carrier.pos, mode == "carrier", false)
		fortress.tick(dt, combat, fp_c, safe_c, carrier.pos)
		_sync_ironhook_salvage_drop()
		_sync_combat_salvage_drops()
	slipway_ambience.tick(dt)
	if wreck_field != null:
		wreck_field.tick(clock, dt)
	var forecast_now: Dictionary = sky_clock.forecast_at(clock)
	var rain_now: float = float(forecast_now.get("rain", 0.0))
	if bay != null and bay.has_method("sync_weather_flags"):
		bay.sync_weather_flags(forecast_now, clock)
	var stationed_map: Dictionary = {}
	if visitors != null:
		var was_docked := visitors.visitor_state == "docked"
		var prev_sh_v := int(save.shift_index)
		visitors.step(dt, clock, save, bay_builder, bay, raids, logistics, forecast_now, skycars, industry)
		if int(save.shift_index) != prev_sh_v and frontier_content != null:
			frontier_content.sync_from_save(save)
		stationed_map = visitors.stationed_endpoints(save)
		if not visitors.last_radio_line.is_empty():
			show_radio(visitors.last_radio_line, visitors.last_radio_speaker if not visitors.last_radio_speaker.is_empty() else "maren")
			visitors.last_radio_line = ""
			visitors.last_radio_speaker = ""
		if not visitors.tier_just_promoted.is_empty():
			flash("★ Harbour Promoted to %s!" % BayVisitors.tier_label(visitors.tier_just_promoted))
			visitors.tier_just_promoted = ""
		elif not was_docked and visitors.visitor_state == "docked":
			flash("%s has docked. Press T to open the trade board." % visitors.current_captain_name())
		elif not visitors.last_job_msg.is_empty():
			flash(visitors.last_job_msg)
		if visitors.society_visuals_dirty:
			visitors.society_visuals_dirty = false
			if bay != null and bay.has_method("sync_society_visuals"):
				bay.sync_society_visuals(save, bay_builder, npr)
		if visitors.site_just_assembled:
			visitors.site_just_assembled = false
			if bay_ambience != null:
				bay_ambience.rebuild_bay_effects(bay_builder, save)
			_sync_frontier_visibility()
			if nav_beacons != null:
				nav_beacons.sync_player_outpost_beacons(bay_builder)
			if fleet != null:
				_swap_craft_visual(save.craft_id)
				fleet.rebuild_from_save(save, bay_builder)
			if bay_builder != null and bay_builder.count_with_tag("hangar") >= 1:
				var h_rc := NeighbourHubs.on_hangar_built(save, clock)
				if not h_rc.is_empty():
					show_radio(str(h_rc["body"]), str(h_rc["speaker"]), str(h_rc["title"]))
			if sky_harbour != null:
				sky_harbour.sync_from_save(save, carrier, bay_builder, fortress)
			if frontier_content != null:
				frontier_content.sync_from_save(save, bay_builder)
			if power_net != null:
				power_net.step(0.0, clock, sky_clock, save, bay_builder)
				_power_summary = power_net.hud_summary()
			if industry != null:
				industry.step(0.0, save, bay_builder, power_net, logistics)
				_industry_summary = industry.hud_summary(save)
			_save_now()
	if civic != null:
		var c_sh_msg := BayCivic.sync_shift_rollover(save, bay_builder, clock)
		if not c_sh_msg.is_empty():
			flash(c_sh_msg)
		civic.step(dt, clock, save, bay_builder, visitors)
		var track_p: Vector3 = sim.pos if mode == "craft" else (skiff.pos if (mode == "boat" and skiff != null) else pilot_walk.pos)
		if Vector2(track_p.x - FirstLightBay.CENTER.x, track_p.z - FirstLightBay.CENTER.z).length() > 240.0:
			_away_from_home = true
		if not civic.last_radio_line.is_empty():
			show_radio(civic.last_radio_line, civic.last_radio_speaker if not civic.last_radio_speaker.is_empty() else "tessa")
			civic.last_radio_line = ""
			civic.last_radio_speaker = ""
		var civ_event_fired := not c_sh_msg.is_empty() or not civic.last_event_msg.is_empty() or civic.nav_dirty
		if not civic.last_event_msg.is_empty():
			flash(civic.last_event_msg)
			audio_cues.sound("mooring")
			_save_now()
		if civic.nav_dirty and visitors != null:
			civic.nav_dirty = false
			visitors.rebuild_nav_graph(bay, bay_builder, save)
		if timetable_open and timetable_panel != null and (sync_modals_now or civ_event_fired):
			timetable_panel.sync_from(save, civic, bay_builder, visitors, clock, sky_clock)
	if power_net != null:
		power_net.step(dt, clock, sky_clock, save, bay_builder)
		_power_summary = power_net.hud_summary()
	if industry != null:
		industry.step(dt, save, bay_builder, power_net, logistics)
		_industry_summary = industry.hud_summary(save)
	if freight != null:
		freight.step(dt, save, bay_builder, power_net, logistics, visitors)
		if freight.deposit_drawn_dirty:
			freight.deposit_drawn_dirty = false
			if engineering != null:
				engineering.sync_from_save(save)
			if frontier_content != null:
				frontier_content.sync_from_save(save)
		_freight_summary = freight.hud_summary(save)
	if skycars != null:
		skycars.step(dt, clock, sky_clock, save, bay_builder, power_net, visitors.nav_graph if visitors != null else null)
		if not skycars.last_event_msg.is_empty():
			flash(skycars.last_event_msg)
			audio_cues.sound("mooring")
			_save_now()
		if skycars.nav_dirty and visitors != null:
			skycars.nav_dirty = false
			visitors.rebuild_nav_graph(bay, bay_builder, save)
		_skycar_summary = skycars.hud_summary(save)
	if logistics != null:
		logistics.sync_endpoint_health(bay_builder)
		var preview_end: Vector3 = pilot_walk.pos + Vector3(0.0, 1.35, 0.0)
		if mode == "boat" and skiff != null:
			preview_end = skiff.pos + Vector3(0.0, 1.5, 0.0)
		elif mode == "craft":
			preview_end = sim.pos
		var quieted_eids: Dictionary = BayCivic.quieted_endpoint_ids(save)
		_logistics_summary = logistics.step(dt, clock, save, rig_anchor_id, preview_end, 1.0, stationed_map, bay_builder, rain_now, quieted_eids, power_net)
		if logistics.remote_deposit_dirty:
			logistics.remote_deposit_dirty = false
			if engineering != null:
				engineering.sync_from_save(save)
			if frontier_content != null:
				frontier_content.sync_from_save(save)
		var revents: Array = _logistics_summary.get("rain_events", [])
		if not revents.is_empty() and visitors != null:
			for rev in revents:
				if visitors.on_sheltered_rain_transfer(str((rev as Dictionary).get("method", "")), clock, save, bay, bay_builder):
					if not visitors.last_radio_line.is_empty():
						show_radio(visitors.last_radio_line, visitors.last_radio_speaker if not visitors.last_radio_speaker.is_empty() else "maren")
						visitors.last_radio_line = ""
						visitors.last_radio_speaker = ""
					if not visitors.last_job_msg.is_empty():
						flash(visitors.last_job_msg)
					audio_cues.sound("mooring")
					_save_now()
					break
	if bay_ambience != null:
		bay_ambience.step(dt, clock, bay, skiff, rain_now, focus_pos())
	if archipelago_growth != null:
		archipelago_growth.step(dt, clock, sky_clock, save)
		_growth_summary = BayArchipelagoGrowth.hud_summary(save, clock)
	if fleet != null:
		var prev_del := fleet.deliveries_total
		var prev_msg := fleet.last_delivery_msg
		fleet.step(dt, clock, save, logistics, hubs, visitors, sky_clock, focus_pos(), bay_builder)
		var flt_event_fired := (fleet.deliveries_total > prev_del or fleet.last_delivery_msg != prev_msg) and not fleet.last_delivery_msg.is_empty()
		if flt_event_fired:
			flash(fleet.last_delivery_msg)
			audio_cues.sound("mooring")
		if hangar_open and hangar_panel != null and (sync_modals_now or flt_event_fired):
			hangar_panel.sync_from(save, fleet, bay_builder, visitors, hangar_policy_standing, hangar_min_home_stock)
	if hubs != null:
		hubs.step(save, clock)
		if not hubs.last_expiry_msg.is_empty():
			flash(hubs.last_expiry_msg)
			audio_cues.sound("radio_click")
			if hub_open and hub_panel != null and active_hub_id == hubs.last_expired_hub:
				hub_panel.set_status(hubs.last_expiry_msg)
				hub_panel.sync_from(NeighbourHubs._by_id(active_hub_id), save, visitors.max_berths(bay_builder) if visitors != null else 1, clock, _regional_vehicle(), hubs)
		hubs.sync_boom_beacons(clock, save)
		hubs.sync_hub_visuals(save, clock, dt)
	if save != null and _kiln_casting_state() == "towed":
		var tb := str((save.kiln_tow as Dictionary).get("towed_by", ""))
		var anchor_v: Vector3 = sim.pos if tb == "craft" else (skiff.pos if tb == "skiff" and skiff != null else Vector3.ZERO)
		if anchor_v != Vector3.ZERO:
			var cp_now := _kiln_casting_pos()
			var diff_xz := Vector3(cp_now.x - anchor_v.x, 0.0, cp_now.z - anchor_v.z)
			var d_tow := diff_xz.length()
			if d_tow > KilnLayout.TOW_ROPE_LEN:
				var pulled := Vector3(anchor_v.x, 0.9, anchor_v.z) + diff_xz.normalized() * KilnLayout.TOW_ROPE_LEN
				var cand := cp_now.lerp(pulled, clampf(dt * 8.5, 0.0, 1.0))
				if shore == null or not shore.pod_inside_shore(Vector3(cand.x, 1.2, cand.z)):
					_set_kiln_casting_pos(cand)
	if wrens_grotto != null:
		if mode == "foot" and pilot_walk != null and pilot_walk.zip_active and pilot_walk.zip_kind == "lift" and WrensLayout.is_at_wrens_precinct(pilot_walk.pos):
			wrens_grotto.set_lift_override(pilot_walk.pos.y)
		else:
			wrens_grotto.set_lift_override(-1000.0)
		wrens_grotto.set_lift_state(clock, true)
		var whs: Dictionary = save.hub_states.get("wrens", {}) if save != null else {}
		wrens_grotto.sync_loom_state(
			clock,
			int(whs.get("silk_lots", 2)),
			bool(whs.get("frame_broken", false)),
			bool(whs.get("refurbished", false)),
			int(whs.get("weavers_active", 2))
		)
	if raids != null:
		var prev_rst := raids.state
		var prev_rhit := raids.total_raids_hit
		raids.step(dt, clock, save, bay_builder, focus_pos())
		if (raids.state != prev_rst or raids.total_raids_hit != prev_rhit) and not raids.last_event_msg.is_empty():
			flash(raids.last_event_msg)
			if frontier_content != null:
				frontier_content.sync_from_save(save, bay_builder)
			if raids.state == "warning" or raids.state == "raid":
				audio_cues.sound("radio_click")
	if frontier_content != null:
		frontier_content.step(dt, clock, focus_pos(), save)
		if not frontier_content.last_event_msg.is_empty():
			flash(frontier_content.last_event_msg)
			audio_cues.sound("mooring")

# ------------------------------------------------------------------------------------------------
func _update_presentation(dt: float) -> void:
	var swell: Dictionary = OceanSwell.sample(Vector2(sim.pos.x, sim.pos.z), clock)
	var wet_bob: float = float(swell["height"]) * (0.55 if sim.speed < 6.0 else 0.2) if sim.wet else 0.0
	plane.position = sim.pos + Vector3(0.0, wet_bob, 0.0)
	var slope: Vector2 = swell["slope"]
	var wave_pitch: float = slope.y * 0.25 if sim.wet else 0.0
	var wave_roll: float = slope.x * 0.25 if sim.wet else 0.0
	plane.rotation = Vector3(sim.pitch + sim.plow_pitch + wave_pitch, -sim.yaw, sim.roll + wave_roll)
	if _slung_pod_node != null:
		_slung_pod_node.visible = not craft_slung_crates.is_empty()
	_sync_vessel_cargo_visuals()
	if skiff != null:
		skiff.sync_visual(clock, dt, sky_clock.golden_at(clock))
		if mode == "boat":
			pilot_walk.sync_seated_boat(skiff.seat_anchor.global_transform, skiff.speed, dt)
	var spin: float = 1.8 if mode != "craft" else (9.5 + sim.throttle * 48.0)
	for prop in propellers:
		prop.rotation.z += dt * spin
	var forward := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw))
	sea_sky.update_wake_and_spray(sim.pos, sim.yaw, sim.speed, sim.roll, sim.wet, sim.on_step)
	sea_sky.update_aircraft_flight_fx(plane.global_transform, sim.speed, sim.roll, sim.throttle, sim.wet, sim.dive_ratio, save.craft_id, mode == "craft")
	_update_camera(dt, forward)
	var snap_xz := Vector2(cam.global_position.x, cam.global_position.z) if cam != null else Vector2(focus_pos().x, focus_pos().z)
	sea_sky.snap_sea(snap_xz)
	sea_mat.set_shader_parameter("focus_xz", snap_xz)
	_update_conditions(false)
	_sync_world_views(dt)
	_update_hud(dt)
	audio_cues.boat_sound(sim.throttle if mode == "craft" else 0.0, sim.speed, sim.wet, sim.on_step, false, false, absf(sim.roll) / 0.58, dt, false, false, 1.0, sim.dive_ratio, Blackwater.is_inside_cave(sim.pos))

func _update_camera(dt: float, forward: Vector3) -> void:
	var goal: Vector3
	var look: Vector3
	if town_author:
		var fwd_s := Vector3(sin(studio_cam_yaw) * cos(studio_cam_pitch), sin(studio_cam_pitch), -cos(studio_cam_yaw) * cos(studio_cam_pitch)).normalized()
		cam.position = cam.position.lerp(studio_cam_pos, 1.0 - exp(-dt * 8.0))
		cam.look_at(cam.position + fwd_s * 30.0)
		cam.fov = lerpf(cam.fov, 62.0, 1.0 - exp(-dt * 5.0))
		return
	if mode == "foot":
		var wf := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
		if build_mode:
			if not _build_cam_user_orbited:
				_build_cam_yaw = lerp_angle(_build_cam_yaw, pilot_walk.yaw, 1.0 - exp(-dt * 6.0))
			var focus_pt := _build_cam_focus_world()
			var horiz := cos(_build_cam_pitch) * _build_cam_dist
			var vert := sin(_build_cam_pitch) * _build_cam_dist
			var back := Vector3(-sin(_build_cam_yaw), 0.0, cos(_build_cam_yaw))
			goal = focus_pt + back * horiz + Vector3.UP * vert
			look = focus_pt
		else:
			var dist := 7.2 if pilot_walk.travel_state == "climb" else 6.4
			var height := 2.4 if pilot_walk.travel_state == "swim" else 3.1
			goal = pilot_walk.pos - wf * dist + Vector3.UP * height
			look = pilot_walk.pos + wf * 2.5 + Vector3.UP * (0.95 if pilot_walk.travel_state == "swim" else 1.45)
	elif mode == "carrier":
		var cf: Vector3 = carrier.forward()
		goal = carrier.pos - cf * 195.0 + Vector3.UP * 82.0
		look = carrier.pos + cf * 55.0 + Vector3.UP * 14.0
	elif mode == "boat" and skiff != null:
		var bf := Vector3(sin(skiff.yaw), 0.0, -cos(skiff.yaw))
		goal = skiff.pos - bf * 9.2 + Vector3.UP * 4.1
		look = skiff.pos + bf * 4.0 + Vector3.UP * 1.15
	else:
		var side := Vector3(cos(sim.yaw), 0.0, sin(sim.yaw))
		goal = sim.pos - forward * (18.2 - sim.dive_ratio * 1.8) + side * (5.3 - sim.roll * 4.2) + Vector3.UP * (6.2 + sim.dive_ratio * 1.35)
		look = sim.pos + forward * 9.0 + Vector3.UP * (0.75 + sim.pitch * 3.5)
	var sea_cam_h := OceanSwell.height_at(Vector2(goal.x, goal.z), clock)
	var min_cam_y := maxf(1.8, sea_cam_h + 1.65)
	var sand_cam_h := _beach_wade_floor(goal)
	if sand_cam_h > -100.0:
		min_cam_y = maxf(min_cam_y, sand_cam_h + 1.45)
	goal.y = maxf(goal.y, min_cam_y)
	if mode == "foot" and build_mode:
		var next_bpos := cam.position.lerp(goal, 1.0 - exp(-dt * 18.0))
		var bhit: Dictionary = shore.trace(look + Vector3.UP * 0.8, next_bpos, ShoreContact.TERRAIN)
		if not bhit.is_empty():
			next_bpos = (bhit["position"] as Vector3).move_toward(look + Vector3.UP * 0.8, 0.85)
		next_bpos.y = maxf(next_bpos.y, look.y + 2.2)
		cam.position = next_bpos
	else:
		var anchor: Vector3 = (skiff.pos if mode == "boat" and skiff != null else (pilot_walk.pos if mode == "foot" else sim.pos)) + Vector3.UP * 1.25
		var stiffness := 5.0 if mode != "craft" else 3.1
		var clear_p := shore.camera_clear(anchor, cam.position.lerp(goal, 1.0 - exp(-dt * stiffness)))
		clear_p.y = maxf(clear_p.y, OceanSwell.height_at(Vector2(clear_p.x, clear_p.z), clock) + 1.25)
		cam.position = clear_p
	if mode == "craft" and not sim.wet:
		var buffet := clampf(sim.dive_ratio * 0.85 + maxf(0.0, (sim.speed - 38.0) / 36.0) * 0.50 + absf(sim.roll) * 0.24, 0.0, 1.0)
		if buffet > 0.05:
			cam.position += Vector3(sin(clock * 23.0) * 0.07, cos(clock * 29.0) * 0.06, sin(clock * 19.0) * 0.05) * buffet
	cam.look_at(look)
	if mode == "craft":
		var roll_buf := sin(clock * 21.0) * 0.004 * clampf(sim.dive_ratio + maxf(0.0, (sim.speed - 42.0) / 34.0), 0.0, 1.0) if not sim.wet else 0.0
		cam.rotation.z += sim.roll * 0.13 + roll_buf
	var target_fov: float = (62.0 if pilot_walk.sprinting else 60.0) if mode != "craft" else 58.0 + clampf(sim.speed / 55.0, 0.0, 1.0) * 4.5 + sim.dive_ratio * 7.8
	cam.fov = lerpf(cam.fov, target_fov, 1.0 - exp(-dt * 4.5))

func _snap_camera() -> void:
	if cam == null:
		return
	if mode == "foot":
		var wf := Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw))
		cam.position = pilot_walk.pos - wf * 6.4 + Vector3.UP * 3.1
		cam.look_at(pilot_walk.pos + wf * 2.5 + Vector3.UP * 1.45)
	elif mode == "carrier":
		var cf: Vector3 = carrier.forward()
		cam.position = carrier.pos - cf * 195.0 + Vector3.UP * 82.0
		cam.look_at(carrier.pos + cf * 55.0 + Vector3.UP * 14.0)
	elif mode == "boat" and skiff != null:
		var bf := Vector3(sin(skiff.yaw), 0.0, -cos(skiff.yaw))
		cam.position = skiff.pos - bf * 9.2 + Vector3.UP * 4.1
		cam.look_at(skiff.pos + bf * 4.0 + Vector3.UP * 1.15)
	else:
		var f := Vector3(sin(sim.yaw), 0.0, -cos(sim.yaw))
		cam.position = sim.pos - f * 18.2 + Vector3.UP * 6.2
		cam.look_at(sim.pos + f * 9.0)
	var snap_xz := Vector2(cam.global_position.x, cam.global_position.z)
	sea_sky.snap_sea(snap_xz)
	if sea_mat != null:
		sea_mat.set_shader_parameter("focus_xz", snap_xz)

func _update_conditions(force: bool) -> void:
	var fp := focus_pos()
	if not force and absf(clock - _last_sky_sample) < 0.25:
		return
	_last_sky_sample = clock
	var biome: Dictionary = Biomes.sample(fp)
	_current_biome = biome
	var day: float = sky_clock.light_at(clock)
	var gold: float = sky_clock.golden_at(clock)
	var twi: float = sky_clock.twilight_at(clock)
	var squall: float = sky_clock.squall_at(clock)
	var mist: float = maxf(sky_clock.mist_at(clock), squall * 0.42)
	var sun_y := lerpf(0.058, 0.42, clampf(day * (1.0 - gold * 0.64), 0.0, 1.0))
	var sun_dir := Vector3(-0.62 - 0.14 * gold, sun_y, -0.76 + 0.12 * gold).normalized()
	var sky_mat := _sky_material
	sky_mat.set_shader_parameter("linear_space", 1.0 if npr.is_forward_plus() else 0.0)
	sky_mat.set_shader_parameter("daylight", day)
	sky_mat.set_shader_parameter("golden", gold)
	sky_mat.set_shader_parameter("twilight", twi)
	sky_mat.set_shader_parameter("sea_mist", mist)
	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	sky_mat.set_shader_parameter("upper", biome["sky_upper"])
	sky_mat.set_shader_parameter("lower", biome["sky_lower"])
	sky_mat.set_shader_parameter("sun_tint", biome["sun_tint"])
	sky_mat.set_shader_parameter("haze_tint", biome["fog_color"])
	var amb_day: Color = (biome["ambient_color"] as Color).lerp(Color("#8c7ba8"), clampf(gold * 0.72 + twi * 0.35, 0.0, 0.90))
	sky_env.ambient_light_energy = lerpf(0.42, float(biome["ambient_energy"]) * lerpf(1.0, 1.12, gold), day)
	sky_env.ambient_light_color = Color("#545c88").lerp(amb_day, day)
	sky_env.fog_density = float(biome["fog_density"]) + 0.0028 * mist
	var fog_dusk: Color = (biome["fog_color"] as Color).lerp(Color("#c4846c"), gold * 0.65)
	sky_env.fog_light_color = Color("#1e2440").lerp(fog_dusk, day)
	var sun_dusk: Color = (biome["sun_color"] as Color).lerp(Color("#ffaa4a"), gold * 0.88)
	sunlight.light_energy = lerpf(0.16, float(biome["sun_energy"]) * lerpf(1.0, 1.18, gold), day) * (1.0 - 0.38 * mist) * (1.0 - 0.28 * squall)
	sunlight.light_color = Color("#889ec8").lerp(sun_dusk, day)
	var sun_z := sun_dir
	var sun_x := Vector3.UP.cross(sun_z).normalized()
	var sun_y_b := sun_z.cross(sun_x).normalized()
	sunlight.basis = Basis(sun_x, sun_y_b, sun_z)
	for target in [sea_mat, cloud_mat]:
		target.set_shader_parameter("daylight", day)
		target.set_shader_parameter("golden", gold)
		target.set_shader_parameter("twilight", twi)
		target.set_shader_parameter("sea_mist", mist)
		target.set_shader_parameter("sun_dir", sun_dir)
	var snap_xz := Vector2(cam.global_position.x, cam.global_position.z) if cam != null else Vector2(fp.x, fp.z)
	sea_sky.snap_sea(snap_xz)
	sea_mat.set_shader_parameter("distance_haze", fog_dusk)
	sea_mat.set_shader_parameter("aircraft_xz", Vector2(sim.pos.x, sim.pos.z))
	sea_mat.set_shader_parameter("sea_state", lerpf(1.0, 1.65, squall))
	sea_mat.set_shader_parameter("focus_xz", snap_xz)
	cloud_mat.set_shader_parameter("lit_tint", biome["cloud_lit"])
	cloud_mat.set_shader_parameter("shadow_tint", biome["cloud_shadow"])
	cloud_mat.set_shader_parameter("haze_tint", fog_dusk)
	var use_vol := (npr.preset == "high" and npr.is_forward_plus())
	sea_sky.sync_atmosphere(use_vol, sky_env, sunlight, sun_dir, day, gold, twi, mist, squall, biome, fog_dusk)
	if bay_ambience != null:
		bay_ambience.sync_atmosphere(day, gold, twi)
	if grand_regions != null:
		grand_regions.sync_atmosphere(day, gold, twi)
	if wreck_field != null:
		wreck_field.sync_atmosphere(day, gold, twi)
	if raids != null:
		raids.sync_atmosphere(day, gold, twi)
	if carrier_view != null:
		carrier_view.sync_atmosphere(day, gold, twi)
	if combat_view != null:
		combat_view.sync_atmosphere(day, gold, twi)
	if fortress_view != null:
		fortress_view.sync_atmosphere(day, gold, twi)
	if frontier_content != null:
		frontier_content.sync_atmosphere(day, gold, twi)
	if frontier != null:
		frontier.sync_atmosphere(day, gold, twi, squall, fog_dusk, 0.0)
	if outposts != null:
		outposts.sync_atmosphere(day, gold, twi)
	if living_world != null:
		living_world.sync_atmosphere(day, gold, twi)
	if nav_beacons != null:
		nav_beacons.sync_atmosphere(day, gold, twi)
	if archipelago_growth != null:
		archipelago_growth.sync_atmosphere(day, gold, twi)
	if hub_views.has("BentProp"):
		var bpv := hub_views["BentProp"] as Node3D
		if bpv != null and bpv.has_method("sync_atmosphere"):
			bpv.call("sync_atmosphere", day, gold, twi)
	if hub_views.has("LivingSlipway"):
		var lsv := hub_views["LivingSlipway"] as Node3D
		if lsv != null and lsv.has_method("sync_atmosphere"):
			lsv.call("sync_atmosphere", day, gold, twi)
	if hub_views.has("BlackwaterCove"):
		var bwc := hub_views["BlackwaterCove"] as Node3D
		if bwc != null and bwc.has_method("sync_atmosphere"):
			bwc.call("sync_atmosphere", day, gold, twi)
	for lamp in lamps:
		lamp.light_energy = lerpf(1.65, 0.62, clampf(day - gold * 0.45, 0.0, 1.0))
	npr.update_biome_lut(fp, force)

func _sync_frontier_visibility() -> void:
	if frontier == null:
		return
	if bay_builder != null:
		bay_builder.sync_frontier_piece_visibility(frontier)
	if power_net != null and bay_builder != null:
		power_net.sync_gauge_visibility(bay_builder)
	if industry != null and bay_builder != null:
		industry.sync_visual_visibility(bay_builder)
	if freight != null and bay_builder != null:
		freight.sync_visual_visibility(bay_builder)
	if skycars != null and bay_builder != null:
		skycars.sync_visual_visibility(bay_builder)
	if logistics != null:
		logistics.sync_frontier_visual_visibility(frontier)
	if visitors != null:
		visitors.sync_pioneer_visibility(frontier)
	if bay_ambience != null:
		bay_ambience.sync_frontier_fx_visibility(frontier)
	if sky_harbour != null:
		sky_harbour.sync_frontier_visual_visibility(frontier, save, bay_builder)

func _sync_world_views(dt: float) -> void:
	var fp := focus_pos()
	sea_sky.tick_gulls(clock)
	grand_regions.tick(clock, dt)
	if frontier != null:
		var f_stat: Dictionary = frontier.update_streaming(fp)
		if int(f_stat.get("loaded_now", 0)) > 0 and frontier_content != null:
			frontier_content.sync_from_save(save)
		var lm_day: float = sky_clock.light_at(clock)
		var lm_gold: float = sky_clock.golden_at(clock)
		var lm_twi: float = sky_clock.twilight_at(clock)
		var lm_sq: float = sky_clock.squall_at(clock)
		var lm_fog: Color = (_current_biome.get("fog_color", Color("#8ecce0")) as Color).lerp(Color("#c4846c"), lm_gold * 0.65)
		frontier.sync_atmosphere(lm_day, lm_gold, lm_twi, lm_sq, lm_fog, dt)
		if lanternmouth != null and save != null:
			var lm_comm_dirty := LanternmouthController.reconcile_zone_commissioning(save, bay_builder, power_net, freight)
			var lm_step := lanternmouth.step(dt, clock, fp, mode, save, frontier.get_lanternmouth_node(), npr)
			for lm_ev in (lm_step.get("events", []) as Array):
				flash(str(lm_ev))
				audio_cues.sound("mooring")
			if lm_step.get("radio") is Dictionary and not (lm_step["radio"] as Dictionary).is_empty():
				var lmr: Dictionary = lm_step["radio"]
				show_radio(str(lmr["line"]), str(lmr.get("speaker", "mara")), str(lmr.get("loc", "LANTERNMOUTH BAY")))
			if lm_comm_dirty or bool(lm_step.get("save_dirty", false)):
				_frontier_vis_dirty = true
				_save_now()
		_frontier_vis_timer += dt
		var has_fclaims := save != null and not (save.frontier_claims as Array).is_empty()
		if int(f_stat.get("loaded_now", 0)) > 0 or int(f_stat.get("unloaded_now", 0)) > 0 or _frontier_vis_dirty or (has_fclaims and _frontier_vis_timer >= 0.25):
			_frontier_vis_dirty = false
			_frontier_vis_timer = 0.0
			_sync_frontier_visibility()
	if outposts != null:
		outposts.tick(dt)
	living_world.tick(clock, carrier, dt)
	carrier_view.sync(carrier, clock, dt, fortress)
	if combat_view != null:
		combat_view.visible = not save.peaceful_harbour
		if combat_view.visible:
			combat_view.sync(combat, focus_pos(), dt)
	if fortress_view != null:
		fortress_view.visible = (not save.peaceful_harbour) and fortress.boss_alive
		if fortress_view.visible:
			fortress_view.sync(fortress, clock, dt, focus_pos())
	if nav_beacons != null:
		nav_beacons.tick(clock, fp)
	_dist_view_accum += dt
	var sync_distant := _dist_view_accum >= 0.20
	var dist_dt := _dist_view_accum if sync_distant else dt
	if sync_distant:
		_dist_view_accum = 0.0
	var fp_xz := Vector2(fp.x, fp.z)
	for hp in _hub_people:
		var ap: AnimationPlayer = hp.get("anim") as AnimationPlayer
		if ap == null or not is_instance_valid(ap):
			continue
		var pr: Node3D = hp.get("root") as Node3D
		if pr != null and is_instance_valid(pr):
			var gp := pr.global_position
			var d2 := fp_xz.distance_squared_to(Vector2(gp.x, gp.z))
			if d2 <= 220.0 * 220.0:
				ap.advance(dt * 0.90)
			elif sync_distant and d2 <= 520.0 * 520.0:
				ap.advance(dist_dt * 0.90)
		else:
			ap.advance(dt * 0.90)
	var c_st := _kiln_casting_state()
	var near_kiln := (c_st == "towed") or (fp_xz.distance_squared_to(Vector2(1149.0, -261.0)) <= 520.0 * 520.0)
	if near_kiln or sync_distant:
		if kiln_bay != null and kiln_bay.has_method("sync_kiln_state"):
			var khs_v: Dictionary = save.hub_states.get("kiln", {}) if save != null else {}
			var tb_v := str((save.kiln_tow as Dictionary).get("towed_by", "")) if save != null else ""
			var t_anc: Vector3 = (sim.pos as Vector3) if (c_st == "towed" and tb_v == "craft") else ((skiff.pos as Vector3) if (c_st == "towed" and tb_v == "skiff" and skiff != null) else Vector3.ZERO)
			kiln_bay.sync_kiln_state(
				clock,
				bool(khs_v.get("pump_repaired", false)),
				int(khs_v.get("ore_bins", 2)),
				bool(khs_v.get("fuel_divert", false)),
				int(khs_v.get("fuel_hulk_drums", 2)),
				c_st,
				_kiln_casting_pos(),
				t_anc
			)
		else:
			(hub_views["KilnBay"] as Node3D).call("sync", clock)
	if sync_distant or fp_xz.distance_squared_to(Vector2(-1161.0, -568.0)) <= 520.0 * 520.0:
		if far_lantern != null and far_lantern.has_method("sync_raft_state"):
			var fls_v: Dictionary = save.hub_states.get("far_lantern", {}) if save != null else {}
			var fl_prio := str(fls_v.get("berth_priority", "unassigned"))
			var fl_p2 := bool(fls_v.get("second_pontoon", false))
			var fl_rb := int(fls_v.get("reef_baskets", 2))
			var fl_comm := (fl_p2 or fl_prio == "ferry") and save != null and (int(save.served_shifts_streak) >= 1 or int(save.tavern_meals) > 0)
			far_lantern.sync_raft_state(clock, fl_prio, fl_p2, fl_rb, fl_comm)
		else:
			(hub_views["FarLantern"] as Node3D).call("sync", clock)
	if sync_distant or fp_xz.distance_squared_to(Vector2(-1180.0, -1380.0)) <= 520.0 * 520.0:
		if port_orlov != null and port_orlov.has_method("sync_orlov_state"):
			var ohs_v: Dictionary = save.hub_states.get("orlov", {}) if save != null else {}
			var opay: Dictionary = hubs.trade_payout("orlov", -1.0, save) if hubs != null else {}
			port_orlov.sync_orlov_state(clock, false, int(ohs_v.get("awnings_built", 0)), int(opay.get("open_orders", 2)), int(opay.get("payout", 48)))
		else:
			(hub_views["PortOrlov"] as Node3D).call("sync", clock, false)
	if sync_distant or fp_xz.distance_squared_to(Vector2(-341.0, -2348.0)) <= 520.0 * 520.0:
		var bell_v: Node3D = hub_views.get("Bellwater") as Node3D
		if bell_v != null and bell_v.has_method("sync_bellwater_state"):
			var bpay: Dictionary = hubs.trade_payout("bellwater", -1.0, save) if hubs != null else {}
			bell_v.call("sync_bellwater_state", int(bpay.get("open_orders", 2)), int(bpay.get("payout", 55)), bool(bpay.get("high_demand", true)))
	if sync_distant or fp_xz.distance_squared_to(Vector2(-560.0, -1140.0)) <= 520.0 * 520.0:
		if atoll_reef != null and atoll_reef.has_method("sync_atoll_state"):
			var rcv: Dictionary = save.reef_circuit if save != null else {}
			var aw_spd := (sky_clock.wind_at(AtollReef.ATOLL_CENTER + Vector3(0.0, 22.0, 0.0), clock) + sky_clock.squall_wind_at(AtollReef.ATOLL_CENTER + Vector3(0.0, 22.0, 0.0), clock)).length()
			atoll_reef.sync_atoll_state(clock, int(rcv.get("atoll_baskets", 4)), bool(rcv.get("missed_delivery", false)), bool(rcv.get("second_ferry", false)), aw_spd)
	var near_jacks := fp_xz.distance_squared_to(Vector2(0.0, 10.0)) <= 360.0 * 360.0
	if near_jacks or sync_distant:
		var j_dt := dt if near_jacks else dist_dt
		(hub_views["BentProp"] as Node3D).call("sync", clock, j_dt)
		(hub_views["LivingSlipway"] as Node3D).call("sync", slipway_ambience, clock, j_dt, sea_mat, false)
	var near_bw := fp_xz.distance_squared_to(Vector2(-780.0, 2390.0)) <= 520.0 * 520.0
	if near_bw or sync_distant:
		(hub_views["BlackwaterCove"] as Node3D).call("sync", clock, dt if near_bw else dist_dt, fp)
	var w_int: float = bay_ambience.weld_intensity(clock) if bay_ambience != null and not bay_ambience.weld_arcs.is_empty() else slipway_ambience.weld_arc_intensity(clock)
	var zep_p: Vector3 = bay_ambience.dirigible_pos if bay_ambience != null and focus_pos().distance_to(FirstLightBay.CENTER) < 350.0 else Slipway.zeppelin_pos(clock)
	var salv_on: bool = logistics != null and not logistics.links.is_empty()
	audio_cues.sync_spatial_harbour(zep_p, w_int, salv_on, w_int > 0.1, Blackwater.dreadnought_pos(clock))
	if bay_ambience != null:
		bay_ambience.sync_mechanical_audio(audio_cues, bay_builder, power_net, industry, logistics, freight, skycars, archipelago_growth, sky_clock, clock, fp, save)

func _first_harbour_hint() -> String:
	if pilot_walk.travel_state != "ground":
		return ""
	var build_key := ControlSettings.key_label(control_settings.key_for("build_mode"))
	if LanternmouthTerrain.is_in_bounds(pilot_walk.pos, 110.0):
		var lm_st := LanternmouthController.ensure_state(save)
		if not bool(lm_st.get("beacon_lit", false)):
			return "Lanternmouth Bay · Relight Watchfire Head Beacon [F] (1 Scrap, 1 Fuel Drum) or salvage beaches"
		if not (LanternmouthTerrain.CHUNK_ID in save.frontier_claims):
			return "Lanternmouth Bay · File Harbour Claim [F] at Lantern Basin (3 Planks, 2 Fittings, 2 Brass)"
		var surv_lm: Array = lm_st.get("surveyed_anchors", []) as Array
		if surv_lm.size() < 4:
			return "Lanternmouth Claimed · Survey Zone Anchors [F] (%d/4) & unload materials [F] into Lantern Basin Rack" % surv_lm.size()
		return "Lanternmouth Stage %d/3 · %s" % [LanternmouthController.harbour_stage(save), LanternmouthController.next_stage_requirement_text(save)]
	var offset: Vector3 = pilot_walk.pos - FirstLightBay.CENTER
	if Vector2(offset.x, offset.z).length() > 320.0:
		var rsite_f := BayEngineering.site_at_pos(pilot_walk.pos)
		if not rsite_f.is_empty():
			var sname_f := str(BayEngineering.site_by_id(rsite_f).get("short", rsite_f))
			return "%s · Unload Vessel Cargo [F] to Staging Rack (%d/%d) · [%s] Build Power, Industry & Cableways" % [
				sname_f, BayEngineering.rack_total_count(save, rsite_f), BayEngineering.RACK_CAP, build_key,
			]
		return ""
	if save.tier == "sky_harbour":
		if sky_harbour != null and sky_harbour.dock_state != "docked":
			return "Tier 5 Sky Harbour · [K] Mast -> [1] Hail & moor 310 m CSS Sovereign Dawn"
		if sky_harbour != null and sky_harbour.charters_completed == 0:
			return "Tier 5 Sky Harbour · [K] CSS Sovereign Dawn Moored · Run Sky-Foundry [2], Bulk Buyer [4], or Board Deck [5]"
		var cs_sh: Dictionary = save.civic_state if save.civic_state is Dictionary else {}
		if not bool(cs_sh.get("festival_active", false)):
			return "Long Game [J] Timetable · Complete Evening Crossing [1]/[2] & serve shifts to spark Harbour Festival"
		if not bool(cs_sh.get("frontier_unlocked", false)):
			return "Harbour Festival Lit! · Open [J] Timetable -> [8]/[9] Certify Post-Festival Ambition to open the Frontier"
		if not LanternmouthController.is_discovered(save):
			return "Frontier Open! · Fly West (~2.6 km, [M] Chart) to discover & claim Lanternmouth Bay Headlands"
		return "[K] Sovereign Dawn · [H] Helm · [J] Timetable · [M] Fly West to expand Lanternmouth Bay (Stage %d/3)" % LanternmouthController.harbour_stage(save)
	if save.tier == "trading_port":
		if save.supply_routes.is_empty():
			return "Tier 3 Trading Port · [G] Fleet Hangar · Dispatch an AI supply pilot or commission a faster craft"
		if bay_builder.count_with_tag("market") == 0:
			if not boss_mode and ("market_hall" not in save.unlocked_blueprints):
				return "[N] Fly to Port Orlov (22 scrip) for Market Hall plans (+20% home trade payouts)"
			if not boss_mode:
				var mkt_g := KitCatalog.missing_materials_guide(KitCatalog.get_piece("market_hall"), save.resources)
				if not bool(mkt_g["ready"]):
					return "Market Hall needs %s · %s" % [str(mkt_g["missing_short"]), str(mkt_g["first_how"])]
			return "[%s] Build Mode -> ★ Market Hall ([Tab] Page 2 -> [8] Trading Market Hall)" % build_key
		if save.claimed_outposts.is_empty():
			return "Tier 4 Industrial Network · Claim an Outpost Beacon [F] (2 Pl, 2 Sc, 1 Br) & build Powered Industry [B -> Tab]"
		if not boss_mode and ("airship_mast" not in save.unlocked_blueprints):
			return "Next -> Tier 5 Sky Harbour · [N] Fly to Kiln Bay (24 scrip) for Volcanic Ore & Airship Sky Mast Charter"
		if not boss_mode:
			var mast_g := KitCatalog.missing_materials_guide(KitCatalog.get_piece("airship_mast"), save.resources)
			if not bool(mast_g["ready"]):
				return "Sky Mast needs %s · %s" % [str(mast_g["missing_short"]), str(mast_g["first_how"])]
		return "Next -> Tier 5 Sky Harbour · [%s] Build Mode -> ★ Sky Mast ([Tab] Page 3 -> [1] Airship Mooring Mast)" % build_key
	if save.tier == "seaplane_wharf":
		if (boss_mode or ("hangar_slip" in save.unlocked_blueprints)) and bay_builder.count_with_tag("hangar") == 0:
			if not boss_mode:
				var hg_c := KitCatalog.missing_materials_guide(KitCatalog.get_piece("hangar_slip"), save.resources)
				if not bool(hg_c["ready"]):
					return "Twin Hangar needs %s · %s" % [str(hg_c["missing_short"]), str(hg_c["first_how"])]
			if ("warehouse_depot" not in save.unlocked_blueprints) and ("market_hall" not in save.unlocked_blueprints) and not boss_mode:
				return "Ready -> [%s] Build ★ Twin Hangar now, then visit Barnacle Jack's (Warehouse 18 scrip) for Tier 3" % build_key
		if not boss_mode and ("warehouse_depot" not in save.unlocked_blueprints) and bay_builder.count_with_tag("warehouse") == 0 and bay_builder.count_with_tag("market") == 0:
			if int(save.resources.get("fittings", 0)) < 1 or int(save.resources.get("rope", 0)) < 1:
				var jack_steps: Array[String] = []
				if int(save.resources.get("fittings", 0)) < 1:
					jack_steps.append(KitCatalog.resource_source_hint("fittings", save.resources))
				if int(save.resources.get("rope", 0)) < 1:
					jack_steps.append(KitCatalog.resource_source_hint("rope", save.resources))
				return "Next -> Jack's Warehouse (18 scrip) · %s -> [L] Pack onto Skiff" % " · ".join(jack_steps)
			return "Tier 2 Seaplane Wharf · [L] Pack 1 Fitting + 1 Rope onto Skiff -> [N] Barnacle Jack’s Yard (Warehouse 18 scrip)"
		if not boss_mode and ("hangar_slip" not in save.unlocked_blueprints):
			return "Next -> Tier 3 Trading Port · [N] Fly to Wren’s Grotto for Twin Seaplane hangar plans (20 scrip) · Hangar + Warehouse unlock Tier 3"
		if not boss_mode and bay_builder.count_with_tag("warehouse") == 0 and bay_builder.count_with_tag("market") == 0:
			var wh_g := KitCatalog.missing_materials_guide(KitCatalog.get_piece("warehouse_depot"), save.resources)
			if not bool(wh_g["ready"]):
				return "Warehouse needs %s · %s" % [str(wh_g["missing_short"]), str(wh_g["first_how"])]
		return "Next -> Tier 3 Trading Port · [%s] Build Mode -> ★ Twin Hangar ([Tab] Page 2 -> [7]) + Warehouse/Market" % build_key
	if save.trade_income > 0:
		if not save.tier in ["derelict_cove", "fishing_slip"]:
			return ""
		if save.residents.is_empty() or (not boss_mode and not ("crew_bunkhouse" in save.unlocked_blueprints)):
			return "Tier 1 Fishing Slip · [T] Visitor Board · Sell planks to hire crew (20 scrip) & buy Tavern/Bunkhouse plans (15 scrip)"
		if logistics.links.is_empty():
			var interact := ControlSettings.key_label(control_settings.key_for("interact"))
			if save.cable_spools == 0:
				return "[%s] Workbench · Lay rope [2], then wind cable spools [4] for automated hauling" % interact
			return "[R] Anchor at a beach salvage bollard, then [R] at the workbench to haul crates"
		if not boss_mode:
			var bk_g := KitCatalog.missing_materials_guide(KitCatalog.get_piece("crew_bunkhouse"), save.resources)
			if not bool(bk_g["ready"]):
				return "Next -> Tier 2 · Bunkhouse needs %s · %s" % [str(bk_g["missing_short"]), str(bk_g["first_how"])]
		return "Next -> Tier 2 Seaplane Wharf · [%s] [Tab] Page 2 · Build [5] Crew Bunkhouse or [4] Lantern Tavern" % build_key
	if bay_builder.count_with_tag("workbench") == 0:
		var dw_now := int(save.resources.get("driftwood", 0))
		var sc_now := int(save.resources.get("scrap", 0))
		if dw_now < 7 or sc_now < 4:
			return "Beach salvage (Wood %d/7 · Scrap %d/4) · Driftwood off wharf · Rusted boiler inland" % [dw_now, sc_now]
		return "[%s] Build Kit · [8] Shipwright Workbench (5 Wood, 2 Scrap) · Place on beach or wharf" % build_key
	if bay_builder.count_with_tag("fuel") == 0:
		if int(save.resources.get("driftwood", 0)) < 2 or int(save.resources.get("scrap", 0)) < 2:
			return "Salvage 2 driftwood and 2 scrap (have %d Wood, %d Scrap) for the Fuel Dock" % [int(save.resources.get("driftwood", 0)), int(save.resources.get("scrap", 0))]
		return "[%s] Build Kit · [9] Fuel Dock (2 Wood, 2 Scrap) · A lit fuel dock reaches Tier 1 & draws Capt. Mara" % build_key
	if visitors.visitor_state == "docked":
		return "[T] Trade with %s · Mill timber into Planks [1] at Workbench to earn scrip" % visitors.current_captain_name().get_slice(" (", 0)
	return "The fuel beacon is lit · Mill Planks at Workbench while Capt. Mara approaches"

func _update_hud(dt: float) -> void:
	var want_footer := "build" if (mode == "foot" and build_mode) else mode
	if want_footer != _footer_mode:
		_footer_mode = want_footer
		cockpit_hud.control_hint.text = control_settings.footer_summary(mode == "foot", mode == "boat", mode == "foot" and build_mode)
	var fp := focus_pos()
	var mode_lbl := "On foot"
	if mode == "carrier":
		mode_lbl = "CSS Sovereign Dawn · Helm"
	elif mode == "craft":
		mode_lbl = str(BayFleet.CRAFT_SPECS.get(save.craft_id, BayFleet.CRAFT_SPECS["albatross"])["name"])
	elif mode == "boat":
		mode_lbl = SKIFF_NAME
	elif pilot_walk.surface_kind == "carrier":
		mode_lbl = "Sovereign Dawn Deck"
	var cargo_kg := 0.0
	if mode == "craft":
		cargo_kg = float(craft_slung_crates.size()) * 180.0
	elif mode == "boat" and skiff != null:
		cargo_kg = float(skiff.cargo_count) * 140.0
	var regional_cargo := NeighbourHubs.vehicle_manifest_label(save, _regional_vehicle()) if mode in ["boat", "craft"] else ""
	if not regional_cargo.is_empty():
		cargo_kg += REGIONAL_CARGO_KG
	var hdr_region := str(_current_biome.get("name", "Sunbreak Shoals"))
	var hdr_danger := str(_current_biome.get("danger", "SAFE HAVEN"))
	var hdr_safe := bool(_current_biome.get("safe", true))
	var lm_hdr := LanternmouthController.hud_region_header(fp, save)
	if bool(lm_hdr.get("active", false)):
		hdr_region = str(lm_hdr["title"])
		hdr_danger = str(lm_hdr["subtitle"])
		hdr_safe = bool(lm_hdr["safe"])
	cockpit_hud.update_header(mode_lbl, save.scrip, cargo_kg, sky_clock.report_at(clock), flash_time > 0.0, hdr_region, hdr_danger, hdr_safe)
	var heading: float = carrier.yaw if mode == "carrier" else (sim.yaw if mode == "craft" else (skiff.yaw if mode == "boat" and skiff != null else pilot_walk.yaw))
	var ct := _active_compass_target()
	var c_pos: Vector3 = ct["pos"]
	var c_name: String = str(ct["name"])
	var home := FirstLightBay.CENTER + Vector3(0.0, 0.0, 30.0)
	var home_range := Vector2(fp.x - home.x, fp.z - home.z).length()
	var c_range := Vector2(fp.x - c_pos.x, fp.z - c_pos.z).length()
	var bearing := wrapf(atan2(c_pos.x - fp.x, -(c_pos.z - fp.z)) - heading, -PI, PI)
	cockpit_hud.update_compass(heading, bearing, c_name, c_range, c_range > 45.0 or compass_pin_custom or (hubs != null and hubs.compass_idx > 0))
	var phase := "On foot"
	var spd := 0.0
	var alt_m := maxf(0.0, fp.y - Flight.WATERLINE)
	var vs_val := 0.0
	var thr_val := 0.0
	if mode == "carrier" and carrier != null:
		phase = "Carrier Helm"
		spd = absf(carrier.speed)
		alt_m = maxf(0.0, carrier.deck_world_y() - Flight.WATERLINE)
		vs_val = clampf((carrier.target_alt - carrier.pos.y) * 0.45, -8.0, 8.0)
		thr_val = carrier.throttle
	elif mode == "craft":
		phase = "On deck" if sim.on_deck else ("On the step" if sim.on_step else ("Afloat" if sim.wet else "Airborne"))
		spd = sim.speed
		vs_val = sim.vs
		thr_val = sim.throttle
	elif mode == "boat" and skiff != null:
		phase = "Underway" if absf(skiff.speed) > 0.5 else "Skiff Moored"
		spd = absf(skiff.speed)
		thr_val = clampf(absf(skiff.speed) / 14.0, 0.0, 1.0)
	elif mode == "foot":
		spd = pilot_walk.last_speed
		if build_mode:
			phase = "Town Author" if town_author else "Build Mode"
		elif pilot_walk.zip_active:
			phase = "Cliff Hoist" if pilot_walk.zip_kind == "lift" else "Zip-Line"
		elif pilot_walk.travel_state == "climb":
			phase = "Climbing"
		elif pilot_walk.travel_state == "swim":
			phase = "Swimming"
		elif pilot_walk.is_wading:
			phase = "Wading"
		elif pilot_walk.is_carrying():
			phase = "Carrying Crate"
		elif pilot_walk.sprinting:
			phase = "Sprinting"
		elif pilot_walk.surface_kind == "carrier":
			phase = "Carrier Deck"
	cockpit_hud.set_cable_gauge(save.cable_spools, maxi(4, save.cable_spools))
	var crew_warns: Array[String] = visitors.any_unreachable_warnings() if visitors != null else ([] as Array[String])
	if visitors != null:
		cockpit_hud.update_harbour_hud(BayVisitors.harbour_display_tier_label(save, bay_builder), save.residents.size(), visitors.max_berths(bay_builder), visitors.visitor_state, visitors.current_captain_name().get_slice(" (", 0), save.shift_index, save.tavern_meals, save.fish_baskets)
	cockpit_hud.update_logistics_hud(_logistics_summary, save.cable_spools, crew_warns, _power_summary, _industry_summary, _freight_summary, _skycar_summary, _growth_summary)
	if raids != null:
		cockpit_hud.update_raid_hud(raids.hud_summary(bay_builder, save))
	cockpit_hud.update_save_status(save_blocked, last_save_error)
	cockpit_hud.update_flight_instruments(phase, spd, alt_m, vs_val, thr_val, 1.0, false, (sim.on_step and mode == "craft"), mode == "carrier")
	var rsite_foot := BayEngineering.site_at_pos(pilot_walk.pos) if mode == "foot" else ""
	var satchel_pool: Dictionary = BayEngineering.rack_items(save, rsite_foot) if not rsite_foot.is_empty() else save.resources
	var satchel_lbl := ("%s Rack (%d/%d)" % [str(BayEngineering.site_by_id(rsite_foot).get("short", rsite_foot)), BayEngineering.rack_total_count(save, rsite_foot), BayEngineering.RACK_CAP]) if not rsite_foot.is_empty() else "First Light Stores"
	var hold_bits := ""
	if mode == "foot":
		var hold_parts: Array[String] = []
		var c_manifest := NeighbourHubs.vehicle_manifest_label(save, "craft")
		var s_manifest := NeighbourHubs.vehicle_manifest_label(save, "skiff")
		if not c_manifest.is_empty():
			hold_parts.append("Craft: " + c_manifest)
		if not s_manifest.is_empty():
			hold_parts.append("Skiff: " + s_manifest)
		if not hold_parts.is_empty():
			hold_bits = " · ".join(hold_parts)
		elif int(save.resources.get("caldera_silk", 0)) > 0 or int(save.resources.get("volcanic_ore", 0)) > 0 or int(save.resources.get("ingot_metal", 0)) > 0:
			hold_bits = "Silk %d · Ore %d · Ingot %d" % [int(save.resources.get("caldera_silk", 0)), int(save.resources.get("volcanic_ore", 0)), int(save.resources.get("ingot_metal", 0))]
	cockpit_hud.update_ashore_satchel(mode == "foot", satchel_pool, satchel_lbl, save.cable_spools, save.fuel_drums, hold_bits)
	cockpit_hud.update_belt(mode == "foot" and not build_mode, pilot_walk.tool_slot, [
		ControlSettings.key_label(control_settings.key_for("tool_1")),
		ControlSettings.key_label(control_settings.key_for("tool_2")),
		ControlSettings.key_label(control_settings.key_for("tool_3")),
	])
	var hud_build_ok := _build_ghost_valid or _build_ghost_can_stake
	var sock_tag := ("SNAP [%s] · " % _build_ghost_socket_type.to_upper()) if (_build_ghost_snapped and _build_ghost_socket_type != "structural") else ""
	var rsite_hud := BayEngineering.site_at_pos(_build_ghost_pos) if build_mode else ""
	var site_tag := ("[%s RACK] · " % str(BayEngineering.site_by_id(rsite_hud).get("short", rsite_hud))) if not rsite_hud.is_empty() else ""
	var hud_build_msg := (site_tag + sock_tag + (("AUTO-ALIGNED · " + _build_ghost_support) if _build_ghost_auto_rot else _build_ghost_support)) if _build_ghost_valid else (
		("%sSTAKEABLE ([%s]) · %s · %s" % [site_tag, ControlSettings.key_label(control_settings.key_for("stake_site")), _build_ghost_stake_support, _build_ghost_reason]) if _build_ghost_can_stake else (site_tag + _build_ghost_reason)
	)
	var hud_build_pool: Dictionary = BayEngineering.rack_items(save, rsite_hud) if not rsite_hud.is_empty() else save.resources
	var hud_pool_lbl := ("%s Staging Rack" % str(BayEngineering.site_by_id(rsite_hud).get("short", rsite_hud))) if not rsite_hud.is_empty() else "First Light Warehouse"
	cockpit_hud.update_build_hud(mode == "foot" and build_mode, build_idx, KitCatalog.all_pieces(), hud_build_pool, town_author, _build_ghost_snapped, hud_build_ok, hud_build_msg, roundi(rad_to_deg(_build_ghost_yaw)), save.unlocked_blueprints, hud_pool_lbl, _active_milestone_build_spec(), boss_mode)
	_refresh_company_ribbon()
	var primary := {}
	var secondary: Array = []
	var coach := ""
	if mode == "foot":
		if build_mode:
			var active_kp: Resource = _active_kit_piece()
			if active_kp != null and _build_ghost_valid:
				primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Place %s (%s)" % [str(active_kp.display_name), "Free" if (town_author or boss_mode) else active_kp.cost_text()]}
			if active_kp != null and not town_author and _build_ghost_can_stake:
				var stake_pill := {"key": KEY_V, "key_label": ControlSettings.key_label(control_settings.key_for("stake_site")), "verb": "Stake %s Site (deliver to pad)" % str(active_kp.display_name)}
				if primary.is_empty():
					primary = stake_pill
				else:
					secondary.append(stake_pill)
			var near_p: Dictionary = {}
			if bay_builder != null and _build_mouse_active:
				near_p = bay_builder.nearest_placed(_build_ghost_pos, 4.2)
			if near_p.is_empty() and bay_builder != null:
				near_p = bay_builder.nearest_placed(pilot_walk.pos + Vector3(sin(pilot_walk.yaw), 0.0, -cos(pilot_walk.yaw)) * 3.8, 5.5)
			if near_p.is_empty() and bay_builder != null:
				near_p = bay_builder.nearest_placed(pilot_walk.pos, 5.5)
			if not near_p.is_empty():
				var near_kp := KitCatalog.get_piece(str(near_p["kit_id"]))
				var near_lbl: String = str(near_kp.display_name) if near_kp != null else str(near_p["kit_id"])
				secondary.append({"key": KEY_X, "key_label": ControlSettings.key_label(control_settings.key_for("deconstruct")), "verb": "Refund %s" % near_lbl})
				if not town_author and BayEngineering.is_piece_commissioned(save, str(near_p["id"])):
					secondary.append({"key": KEY_P, "key_label": "P", "verb": "Save Proven Blueprint"})
			if not town_author and not save.proven_blueprints.is_empty():
				var cur_bp: Dictionary = save.proven_blueprints[clampi(_active_bp_idx, 0, save.proven_blueprints.size() - 1)] as Dictionary
				secondary.append({"key": KEY_U, "key_label": "U", "verb": "Stamp %s (%s)" % [str(cur_bp["name"]), BayEngineering.format_cost(cur_bp["total_cost"] as Dictionary)]})
				if save.proven_blueprints.size() > 1:
					secondary.append({"key": KEY_Y, "key_label": "Y", "verb": "Next Blueprint (%d/%d)" % [clampi(_active_bp_idx, 0, save.proven_blueprints.size() - 1) + 1, save.proven_blueprints.size()]})
			secondary.append({"key": KEY_B, "key_label": ControlSettings.key_label(control_settings.key_for("build_mode")), "verb": "Exit Build"})
		else:
			if pilot_walk.travel_state == "climb":
				primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Let go of %s" % str(pilot_walk.active_climbable.get("label", "Ladder"))}
			elif near_skiff() and (not near_craft() or pilot_walk.pos.distance_to(skiff.pos) < pilot_walk.pos.distance_to(sim.pos)):
				primary = {"key": KEY_E, "key_label": ControlSettings.key_label(control_settings.key_for("walk_deck")), "verb": "Board %s" % SKIFF_NAME}
			elif near_craft():
				primary = {"key": KEY_E, "key_label": ControlSettings.key_label(control_settings.key_for("walk_deck")), "verb": "Board %s" % active_craft_name()}
			if pilot_walk.is_carrying():
				var item := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Set down %s" % pilot_walk.carrying_label}
				if primary.is_empty():
					primary = item
				else:
					secondary.append(item)
			else:
				var wb := _near_workbench()
				var foot_lv := _loaded_foot_vehicle()
				if not foot_lv.is_empty() and wb.is_empty():
					var p_ul := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Unload %s from %s" % [NeighbourHubs.vehicle_manifest_label(save, foot_lv), SKIFF_NAME if foot_lv == "skiff" else active_craft_name()]}
					if primary.is_empty():
						primary = p_ul
					else:
						secondary.append(p_ul)
				var load_v := _loading_edge_vehicle()
				if not load_v.is_empty():
					var p_ld := {"key": KEY_L, "key_label": ControlSettings.key_label(control_settings.key_for("cargo_ledger")), "verb": "Load / Unload %s Parcel" % (SKIFF_NAME if load_v == "skiff" else active_craft_name())}
					secondary.append(p_ld)
				if not wb.is_empty() and not _hook_interacts_with_endpoint(wb):
					var p_wb := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Open Shipwright Workbench"}
					if primary.is_empty():
						primary = p_wb
					else:
						secondary.append(p_wb)
				elif pilot_walk.tool_slot == 0 and pilot_walk.travel_state == "ground" and raids != null and bay_builder != null:
					var near_dmg_h: Dictionary = bay_builder.nearest_placed(pilot_walk.pos, 5.2)
					var rep_verb_h := ""
					if not near_dmg_h.is_empty():
						var kp_dh := KitCatalog.get_piece(str(near_dmg_h["kit_id"]))
						if kp_dh != null and int(near_dmg_h.get("hp", kp_dh.max_hp)) < kp_dh.max_hp:
							var on_fr_r := Vector2(pilot_walk.pos.x, pilot_walk.pos.z).length() >= 4000.0
							rep_verb_h = "Repair %s%s (1 Driftwood, 1 Scrap%s)" % [str(kp_dh.display_name), " & Clear Blockade" if on_fr_r else "", " local" if on_fr_r else ""]
					if rep_verb_h.is_empty() and save != null and Vector2(pilot_walk.pos.x, pilot_walk.pos.z).length() >= 4000.0:
						BayEngineering.sync_frontier_sites(save)
						var fsid_h := BayEngineering.site_at_pos(pilot_walk.pos)
						if BayEngineering.is_frontier_site_id(fsid_h):
							var frec_h := FrontierContent.ensure_settlement(save, BayEngineering.chunk_id_from_site(fsid_h))
							if bool(frec_h.get("raid_blockaded", false)):
								rep_verb_h = "Clear Frontier Corsair Blockade (1 Driftwood, 1 Scrap local)"
					if not rep_verb_h.is_empty():
						var p_rep := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": rep_verb_h}
						if primary.is_empty():
							primary = p_rep
						else:
							secondary.append(p_rep)
				var salv := _nearest_salvage_node()
				if not salv.is_empty():
					var p_salv := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Salvage %s" % str(salv["label"])}
					if primary.is_empty():
						primary = p_salv
					else:
						secondary.append(p_salv)
				elif _near_tide_rack():
					var rack_v := "Gather Tide-Catch Rack (%d/%d)" % [save.tide_rack_stock.size(), FirstLightBay.TIDE_RACK_CAP] if not save.tide_rack_stock.is_empty() else "Tide-Catch Rack (empty — wait for tide)"
					var p_rack := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": rack_v}
					if primary.is_empty():
						primary = p_rack
					else:
						secondary.append(p_rack)
				elif visitors != null and visitors.near_fish_seller(pilot_walk.pos):
					var f_cost := "6 scrip" if int(save.scrip) >= BayVisitors.FISH_BASKET_SCRIP else ("2 Wood barter" if int(save.resources.get("driftwood", 0)) >= BayVisitors.FISH_BASKET_WOOD else "Need 6 scrip or 2 Wood")
					var p_fish := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Buy Fish Basket (%s · %d left)" % [f_cost, int(save.fish_seller_stock)]}
					if primary.is_empty():
						primary = p_fish
					else:
						secondary.append(p_fish)
				var near_site_h: Dictionary = bay_builder.nearest_staged_site(pilot_walk.pos, 5.2) if (bay_builder != null and pilot_walk.travel_state == "ground") else {}
				if not near_site_h.is_empty():
					var skp := KitCatalog.get_piece(str(near_site_h["kit_id"]))
					var snm: String = str(skp.display_name) if skp != null else str(near_site_h["kit_id"])
					var sp_buf: Array = logistics.node_buffers.get("site:" + str(near_site_h["id"]), []) if logistics != null else []
					var s_verb := ""
					if bay_builder.site_materials_ready(near_site_h):
						s_verb = "Assemble %s Site" % snm
					elif sp_buf.size() >= BayLogistics.PAD_BUFFER_CAP:
						s_verb = "Clear Full Pad on %s (free crane hook)" % snm
					else:
						var needs_h: Dictionary = bay_builder.site_needed_counts(near_site_h)
						var deliv_k_h := ""
						for nk_h in needs_h:
							if int(save.resources.get(nk_h, 0)) > 0:
								deliv_k_h = str(nk_h)
								break
						if not deliv_k_h.is_empty():
							s_verb = "Deliver 1 %s to %s Site" % [deliv_k_h.capitalize(), snm]
						elif not sp_buf.is_empty():
							s_verb = "Clear 1 Crate from %s Pad" % snm
						else:
							s_verb = "Needs %s at %s Site" % [bay_builder.site_needed_resource(near_site_h).capitalize(), snm]
					var p_site := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": s_verb}
					if primary.is_empty():
						primary = p_site
					else:
						secondary.append(p_site)
				elif logistics != null and pilot_walk.travel_state == "ground":
					var held_cr_h: Dictionary = logistics.nearest_held_crane(pilot_walk.pos, 5.2)
					if not held_cr_h.is_empty():
						var p_cr := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Retrieve %s from Crane Hook" % str(held_cr_h["load"]).capitalize()}
						if primary.is_empty():
							primary = p_cr
						else:
							secondary.append(p_cr)
				if (power_net != null or industry != null or freight != null or skycars != null) and pilot_walk.travel_state == "ground":
					var pw_h := power_net.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6) if power_net != null else {}
					var ind_h := industry.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6) if industry != null else {}
					var fr_h := freight.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, 5.6) if freight != null else {}
					var sc_h := skycars.nearest_interactable_prompt(pilot_walk.pos, save, bay_builder, power_net, 6.2) if skycars != null else {}
					var h_kind := ""
					var h_sc := 99999.0
					if not sc_h.is_empty() and float(sc_h.get("score", 99.0)) < h_sc:
						h_sc = float(sc_h["score"])
						h_kind = "sc"
					if not ind_h.is_empty() and float(ind_h.get("score", 99.0)) < h_sc:
						h_sc = float(ind_h["score"])
						h_kind = "ind"
					if not fr_h.is_empty() and float(fr_h.get("score", 99.0)) < h_sc:
						h_sc = float(fr_h["score"])
						h_kind = "fr"
					if not pw_h.is_empty() and float(pw_h.get("score", 99.0)) < h_sc:
						h_sc = float(pw_h["score"])
						h_kind = "pw"
					if h_kind == "sc":
						var p_sc := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": str(sc_h["verb"])}
						if primary.is_empty():
							primary = p_sc
						else:
							secondary.insert(0, p_sc)
						if bool(sc_h.get("has_operator", false)):
							var p_rel := {"key": UI_KEY_SKYCAR_RELIEVE, "key_label": "Shift+F", "verb": "Relieve Op (%s)" % str(sc_h.get("operator_name", ""))}
							secondary.insert(0 if primary == p_sc else 1, p_rel)
					elif h_kind == "ind":
						var p_ind := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": str(ind_h["verb"])}
						if primary.is_empty():
							primary = p_ind
						else:
							secondary.append(p_ind)
						var ind_rec := bay_builder.find_piece(str(ind_h["pid"]))
						if not ind_rec.is_empty() and (BayIndustry.STATION_RECIPES.get(str(ind_rec["kit_id"]), []) as Array).size() > 1:
							secondary.append({"key": KEY_C, "key_label": "C", "verb": "Next Recipe"})
					elif h_kind == "fr":
						var p_fr := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": str(fr_h["verb"])}
						if primary.is_empty():
							primary = p_fr
						else:
							secondary.append(p_fr)
					elif h_kind == "pw":
						var p_pw := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": str(pw_h["verb"])}
						if primary.is_empty():
							primary = p_pw
						else:
							secondary.append(p_pw)
				var crate := _nearest_crate()
				if not crate.is_empty():
					var p_crate := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Pick up %s" % str(crate["label"])}
					if primary.is_empty():
						primary = p_crate
					else:
						secondary.append(p_crate)
				if lanternmouth != null and pilot_walk.travel_state == "ground":
					var lm_pf := lanternmouth.nearest_interactable(pilot_walk.pos, "foot", save)
					if not lm_pf.is_empty():
						var p_lmf := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": str(lm_pf["verb"])}
						if primary.is_empty():
							primary = p_lmf
						else:
							secondary.insert(0, p_lmf)
				if logistics != null and pilot_walk.travel_state == "ground":
					var ep := logistics.nearest_endpoint(pilot_walk.pos)
					if not ep.is_empty():
						var r_verb := ""
						var ep_kid := str(ep.get("kit_id", ""))
						if rig_anchor_id.is_empty():
							if ep_kid == "skycar_drive_station":
								r_verb = "Anchor Skycar"
							else:
								r_verb = "Anchor Line (%d spools)" % save.cable_spools
						elif rig_anchor_id == str(ep["id"]):
							r_verb = "Cancel Anchor"
						else:
							var from_kid_h := str(logistics.endpoints.get(rig_anchor_id, {}).get("kit_id", ""))
							if ep_kid == "skycar_drive_station" and from_kid_h == "skycar_drive_station":
								r_verb = "Link Skycar (2 Rc, 1 Ft)"
							elif ep_kid == "funicular_station" and from_kid_h == "funicular_station":
								r_verb = "Lay Funicular Rail Incline (2 Pl, 2 Sc, 1 Spool)"
							else:
								r_verb = "Link Line (1 Spool)"
						var p_rig := {"key": KEY_R, "key_label": ControlSettings.key_label(control_settings.key_for("rig_cable")), "verb": r_verb}
						if _hook_interacts_with_endpoint(wb):
							p_rig["key"] = KEY_F
							p_rig["key_label"] = ControlSettings.key_label(control_settings.key_for("interact"))
							primary = p_rig
						elif primary.is_empty():
							primary = p_rig
						else:
							secondary.append(p_rig)
						if rig_anchor_id.is_empty():
							var ep_id_h := str(ep["id"])
							for l_chk in logistics.links:
								if (str(l_chk["from_id"]) == ep_id_h or str(l_chk["to_id"]) == ep_id_h) and not bool(l_chk.get("heavy", false)):
									secondary.append({"key": UI_KEY_HEAVY_UPGRADE, "key_label": "Shift+R", "verb": "Upgrade Cableway to Heavy Freight (1 Rc, 1 Ft)"})
									break
				if visitors != null and pilot_walk.travel_state == "ground" and visitors.near_visitor_or_desk(pilot_walk.pos, bay_builder):
					var p_vis := {"key": KEY_T, "key_label": ControlSettings.key_label(control_settings.key_for("visitor_board")), "verb": "Open Visitor Trade & Crew Board"}
					if primary.is_empty():
						primary = p_vis
					else:
						secondary.append(p_vis)
				if outposts != null and pilot_walk.travel_state == "ground":
					var near_out := outposts.nearest_unclaimed(pilot_walk.pos, 10.5)
					if not near_out.is_empty():
						var p_out := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Claim %s (2 Planks, 2 Scrap, 1 Brass)" % str(near_out["name"])}
						if primary.is_empty():
							primary = p_out
						else:
							secondary.append(p_out)
				if frontier_content != null and pilot_walk.travel_state == "ground":
					var near_fr := frontier_content.nearest_interactable(pilot_walk.pos, 24.0)
					if not near_fr.is_empty():
						var fr_v := "Salvage Rare Wreck" if str(near_fr["kind"]) == "wreck" else ("Claim Lanternmouth Bay (3 Pl, 2 Ft, 2 Br)" if str(near_fr["id"]) == LanternmouthTerrain.CHUNK_ID else "Claim Frontier Island (3 Pl, 2 Ft, 2 Br)")
						var p_frf := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": fr_v}
						if primary.is_empty():
							primary = p_frf
						else:
							secondary.insert(0, p_frf)
				if fleet != null and fleet.near_hangar(pilot_walk.pos, bay_builder):
					var p_han := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Fleet Hangar [G]"}
					if primary.is_empty():
						primary = p_han
					else:
						secondary.append(p_han)
				if sky_harbour != null and sky_harbour.near_ground_pad(pilot_walk.pos, bay_builder, 5.8, save) and BaySkyHarbour.pad_crate_count(save) > 0:
					var p_pad := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Collect Mast Pad Crate (%d/%d)" % [BaySkyHarbour.pad_crate_count(save), BaySkyHarbour.PAD_CAP]}
					if primary.is_empty():
						primary = p_pad
					else:
						secondary.append(p_pad)
				if sky_harbour != null and (sky_harbour.near_mast(pilot_walk.pos, bay_builder, 9.0, save) or (pilot_walk.surface_kind == "carrier" and (sky_harbour.dock_state == "docked" or carrier.near_deck_workshop(pilot_walk.pos, 9.5)))):
					var near_lm_desk_h := _near_lanternmouth_harbour_desk(pilot_walk.pos, 5.2)
					var k_lbl_sky := ControlSettings.key_label(control_settings.key_for("sky_harbour"))
					var sky_v := ("Onboard Sky-Workshop" if near_lm_desk_h else "Onboard Sky-Workshop [%s]" % k_lbl_sky) if pilot_walk.surface_kind == "carrier" else ("Sky Harbour Mast" if near_lm_desk_h else "Sky Harbour Mast [%s]" % k_lbl_sky)
					var p_sky := {"key": KEY_K if near_lm_desk_h else KEY_F, "key_label": k_lbl_sky if near_lm_desk_h else ControlSettings.key_label(control_settings.key_for("interact")), "verb": sky_v}
					if primary.is_empty() and not near_lm_desk_h:
						primary = p_sky
					else:
						secondary.append(p_sky)
				if civic != null and pilot_walk.travel_state == "ground":
					var cv_verb := civic.near_civic_board(pilot_walk.pos, save)
					if not cv_verb.is_empty():
						var p_civ := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": cv_verb}
						if primary.is_empty():
							primary = p_civ
						else:
							secondary.append(p_civ)
				if hubs != null and pilot_walk.travel_state == "ground":
					var has_f_pill := int(primary.get("key", 0)) == KEY_F
					if not has_f_pill:
						for sp_it in secondary:
							if int((sp_it as Dictionary).get("key", 0)) == KEY_F:
								has_f_pill = true
								break
					if WrensLayout.is_at_wrens_precinct(pilot_walk.pos):
						if not pilot_walk.zip_active and not WrensLayout.near_funicular(pilot_walk.pos, 2.8).is_empty():
							var w_fun_h := WrensLayout.near_funicular(pilot_walk.pos, 2.8)
							var p_wfun := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Ride Funicular (%s)" % str(w_fun_h["dir_label"])}
							if primary.is_empty():
								primary = p_wfun
							else:
								secondary.append(p_wfun)
						elif WrensLayout.near_sora_door(pilot_walk.pos, 7.2):
							var p_sora := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Enter Sora's High Loom (Trade, Hangar Plans & Silk)"}
							if primary.is_empty():
								primary = p_sora
							elif WrensLayout.near_sora_door(pilot_walk.pos, 3.8) or not has_f_pill:
								secondary.append(p_sora)
						elif WrensLayout.is_wrens_trade_zone(pilot_walk.pos) and not has_f_pill:
							var p_wpier := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Trade at Wren's Grotto (Twin Hangar Plans & Silk)"}
							if primary.is_empty():
								primary = p_wpier
							else:
								secondary.append(p_wpier)
							if coach.is_empty() and absf(pilot_walk.pos.y - WrensLayout.QUAY_Y) <= 3.0:
								coach = "[F] Trade at Wren's Pier · Walk east into cave for [F] Funicular up to Sora's High Loom"
					elif KilnLayout.is_at_kiln_precinct(pilot_walk.pos):
						if KilnLayout.near_ada_door(pilot_walk.pos, 6.2):
							var p_ada := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Enter Ada's Works (Ore, Feed Pump & Bitumen-Shale Retort)"}
							if primary.is_empty():
								primary = p_ada
							else:
								secondary.append(p_ada)
						elif not pilot_walk.zip_active and not KilnLayout.near_crown_lift(pilot_walk.pos, 4.2).is_empty():
							var k_lf_h := KilnLayout.near_crown_lift(pilot_walk.pos, 4.2)
							var p_klf := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Ride Kiln Crown Lift (%s)" % str(k_lf_h["dir_label"])}
							if primary.is_empty():
								primary = p_klf
							else:
								secondary.append(p_klf)
						elif KilnLayout.is_on_crown_strip(pilot_walk.pos, 6.0) and not has_f_pill:
							var p_kcrown := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Trade at Kiln Bay Furnace Slip"}
							if primary.is_empty():
								primary = p_kcrown
							else:
								secondary.append(p_kcrown)
					elif RaftLayout.is_at_raft_precinct(pilot_walk.pos):
						if RaftLayout.near_lantern_table(pilot_walk.pos, 9.5):
							var p_raft := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Lantern Table · Berth Vote, Kitchen & Trade"}
							if primary.is_empty():
								primary = p_raft
							else:
								secondary.append(p_raft)
					elif AtollReef.is_at_atoll(pilot_walk.pos):
						if AtollReef.near_fish_rack(pilot_walk.pos, 11.0):
							var at_f_verb := "Load Fresh Reef Fish Baskets onto Vessel"
							if _regional_vehicle() == "craft":
								var at_f_ud := BayArchipelagoGrowth.active_urgent_dispatch(save, clock)
								if not at_f_ud.is_empty() and bool(at_f_ud.get("active", false)) and str(at_f_ud.get("hub_id", "")) == "atoll":
									var at_f_ab: Dictionary = save.vehicle_items("craft")
									var at_f_ok := true
									for fuk in (at_f_ud.get("inputs", {}) as Dictionary):
										if int(at_f_ab.get(fuk, 0)) < int((at_f_ud["inputs"] as Dictionary)[fuk]):
											at_f_ok = false
											break
									if at_f_ok:
										at_f_verb = "Deliver Urgent Atoll Dispatch (+%d scrip · +3t Growth)" % int(at_f_ud["scrip"])
							var p_atoll := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": at_f_verb}
							if primary.is_empty():
								primary = p_atoll
							else:
								secondary.append(p_atoll)
					else:
						var nh_foot: Dictionary = hubs.nearest_hub(pilot_walk.pos)
						if not nh_foot.is_empty():
							var p_hub := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Trade at %s" % str(nh_foot["name"])}
							if primary.is_empty():
								primary = p_hub
							else:
								secondary.append(p_hub)
				if pilot_walk.travel_state != "climb":
					var climb := FirstLightBay.nearest_climbable(pilot_walk.pos)
					if not climb.is_empty():
						var p_climb := {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Climb %s" % str(climb["label"])}
						if primary.is_empty():
							primary = p_climb
						else:
							secondary.append(p_climb)
					elif pilot_walk.travel_state == "swim":
						var haul_h := _nearest_swim_haulout(pilot_walk.pos, 3.8)
						if not haul_h.is_empty():
							var p_haul := {"key": KEY_SPACE, "key_label": "Space/F", "verb": "Climb onto %s" % str(haul_h["name"])}
							if primary.is_empty():
								primary = p_haul
							else:
								secondary.append(p_haul)
				if pilot_walk.travel_state == "ground" and not pilot_walk.zip_active:
					var k_zip_lbl := ControlSettings.key_label(control_settings.key_for("ride_zip"))
					var zl_p := logistics.nearest_zipline_from(pilot_walk.pos, 7.2) if logistics != null else {}
					if not zl_p.is_empty():
						var p_zip := {"key": KEY_Z, "key_label": k_zip_lbl, "verb": "Ride Zip-Line -> %s" % str(zl_p["to_label"])}
						if primary.is_empty():
							primary = p_zip
						else:
							secondary.append(p_zip)
					else:
						var lf_p := _nearest_cliff_lift(5.2)
						if not lf_p.is_empty():
							var p_lf := {"key": KEY_Z, "key_label": k_zip_lbl, "verb": "Ride Cliff Hoist (%s)" % str(lf_p["dir_label"])}
							if primary.is_empty():
								primary = p_lf
							else:
								secondary.append(p_lf)
			if pilot_walk.surface_kind == "carrier":
				var p_hlm := {"key": KEY_H, "key_label": ControlSettings.key_label(control_settings.key_for("carrier_helm")), "verb": "Take CSS Sovereign Dawn Helm"}
				if primary.is_empty():
					primary = p_hlm
				else:
					secondary.append(p_hlm)
			if coach.is_empty() and not build_mode:
				coach = _first_harbour_hint()
	elif mode == "carrier":
		primary = {"key": KEY_SPACE, "key_label": "Space/Ctrl", "verb": "Fire 6-Gun Brass Broadside"}
		secondary.append({"key": KEY_E, "key_label": ControlSettings.key_label(control_settings.key_for("walk_deck")), "verb": "Launch %s from Deck" % active_craft_name()})
		secondary.append({"key": KEY_H, "key_label": ControlSettings.key_label(control_settings.key_for("carrier_helm")), "verb": "Step onto Carrier Deck"})
		coach = "W/S Carrier Throttle · A/D Rudder · ↑/↓ Alt (160–450 m) · Space/Ctrl 6-Gun Broadside"
	elif mode == "boat":
		var dock := hubs.nearest_hub(skiff.pos)
		if _kiln_casting_delivery_ready("skiff", skiff.pos, absf(skiff.speed)):
			primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Deliver Feed-Pump Casting to Ada's Quay"}
		elif _near_floating_kiln_casting(skiff.pos):
			primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Grapple Ada's Lost Feed-Pump Casting"}
		elif not regional_cargo.is_empty() and _regional_unload_ready():
			primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Unload %s at First Light" % regional_cargo}
		elif skiff.cargo_count > 0 and (not FirstLightBay.nearest_step_ashore(skiff.pos, 14.0).is_empty() or _jacks_step_point(skiff.pos).length() > 0.0):
			primary = {"key": KEY_F, "key_label": "F", "verb": "Unload %d Brass Wreck Crate" % skiff.cargo_count}
		elif skiff != null and outposts != null and not outposts.nearest_unclaimed(skiff.pos, 32.0).is_empty():
			var out_b := outposts.nearest_unclaimed(skiff.pos, 32.0)
			primary = {"key": KEY_F, "key_label": "F", "verb": "Claim %s (2 Planks, 2 Scrap, 1 Brass)" % str(out_b["name"])}
		elif AtollReef.is_atoll_dock(skiff.pos) and absf(skiff.speed) <= TRADE_DOCK_SPEED:
			var r_delay := bool((save.reef_circuit as Dictionary).get("missed_delivery", false))
			primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Load Relief Reef Fish Baskets (0 scrip · Restore Crossing)" if r_delay else "Buy Fresh Reef Fish Baskets (4 scrip/ea)"}
		elif not dock.is_empty() and absf(skiff.speed) <= TRADE_DOCK_SPEED:
			primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Trade at %s" % dock["name"]}
		elif frontier_content != null and skiff != null and not frontier_content.nearest_interactable(skiff.pos, 48.0).is_empty():
			var fb_poi := frontier_content.nearest_interactable(skiff.pos, 48.0)
			var fb_lbl := "Salvage Rare Wreck" if str(fb_poi["kind"]) == "wreck" else ("Claim Lanternmouth Bay (3 Pl, 2 Ft, 2 Br)" if str(fb_poi["id"]) == LanternmouthTerrain.CHUNK_ID else "Claim Frontier Island (3 Pl, 2 Ft, 2 Br)")
			primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": fb_lbl}
		elif lanternmouth != null and skiff != null and not lanternmouth.nearest_interactable(skiff.pos, "boat", save).is_empty():
			var lm_pb := lanternmouth.nearest_interactable(skiff.pos, "boat", save)
			primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": str(lm_pb["verb"])}
		elif wreck_field != null and skiff != null and skiff.cargo_count < 4 and not wreck_field.nearest_crate(skiff.pos, 16.0).is_empty():
			primary = {"key": KEY_F, "key_label": "F", "verb": "Haul Brass Wreck Crate onto Skiff"}
		elif boat_near_craft():
			primary = {"key": KEY_E, "key_label": ControlSettings.key_label(control_settings.key_for("walk_deck")), "verb": "Board %s" % active_craft_name()}
		else:
			var spot := FirstLightBay.nearest_step_ashore(skiff.pos, 11.0)
			var bspot_h := _built_step_ashore(skiff.pos, 14.0)
			if not bspot_h.is_empty() and (spot.is_empty() or float(bspot_h.get("distance", 999.0)) < float(spot.get("distance", 999.0))):
				spot = bspot_h
			if spot.is_empty():
				spot = WrensLayout.step_ashore_spot(skiff.pos, 28.0)
			if spot.is_empty():
				spot = KilnLayout.step_ashore_spot(skiff.pos, 36.0)
			if spot.is_empty():
				spot = RaftLayout.step_ashore_spot(skiff.pos, 36.0)
			if spot.is_empty():
				spot = AtollReef.step_ashore_spot(skiff.pos, 54.0)
			if spot.is_empty():
				spot = BayEngineering.step_ashore_spot(skiff.pos, 46.0)
			if spot.is_empty():
				spot = LanternmouthTerrain.step_ashore_spot(skiff.pos, 52.0)
			if spot.is_empty():
				spot = _other_hub_step_ashore(skiff.pos)
			if not spot.is_empty() or _jacks_step_point(skiff.pos).length() > 0.0:
				primary = {"key": KEY_E, "key_label": ControlSettings.key_label(control_settings.key_for("walk_deck")), "verb": "Step ashore at %s" % str(spot.get("name", "Barnacle Jack’s"))}
			elif not dock.is_empty():
				coach = "Ease throttle below %d km/h to trade at %s [F]" % [roundi(TRADE_DOCK_SPEED * 3.6), str(dock["name"])]
			else:
				coach = "[N] Select a port · Follow its bearing and ease off the motor before trading"
		if _near_first_light_berth(skiff.pos, 16.0):
			secondary.append({"key": KEY_L, "key_label": ControlSettings.key_label(control_settings.key_for("cargo_ledger")), "verb": "Load Skiff Parcel"})
		if _is_towing_kiln_casting("skiff"):
			secondary.append({"key": KEY_SHIFT, "key_label": "Shift", "verb": "Release Towed Casting"})
		if skiff != null and logistics != null:
			var ep_b := logistics.nearest_endpoint(skiff.pos, 26.0, 16.0)
			if not ep_b.is_empty():
				secondary.append({"key": KEY_R, "key_label": ControlSettings.key_label(control_settings.key_for("rig_cable")), "verb": ("Anchor Cable at %s" if rig_anchor_id.is_empty() else "Link Cableway to %s") % str(ep_b["label"])})
	elif _kiln_casting_delivery_ready("craft", sim.pos, sim.speed):
		primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Deliver Feed-Pump Casting to Ada's Quay"}
	elif sim.wet and _near_floating_kiln_casting(sim.pos):
		primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Grapple Ada's Lost Feed-Pump Casting [Shift/F]"}
	elif not regional_cargo.is_empty() and _regional_unload_ready():
		primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Unload %s at First Light" % regional_cargo}
	elif not craft_slung_crates.is_empty() and sim.pos.distance_to(FirstLightBay.CENTER) <= 85.0:
		primary = {"key": KEY_F, "key_label": "F", "verb": "Unload %d Wreck Pod%s at First Light" % [craft_slung_crates.size(), "s" if craft_slung_crates.size() > 1 else ""]}
	elif outposts != null and not outposts.nearest_unclaimed(sim.pos, 46.0).is_empty() and (sim.wet or sim.speed < 28.0 or sim.pos.y < 36.0):
		var out_c := outposts.nearest_unclaimed(sim.pos, 46.0)
		primary = {"key": KEY_F, "key_label": "F", "verb": "Claim %s (2 Planks, 2 Scrap, 1 Brass)" % str(out_c["name"])}
	elif wreck_field != null and craft_slung_crates.size() < active_craft_sling_cap() and sim.pos.y <= 32.0 and not wreck_field.nearest_crate(sim.pos, 46.0).is_empty():
		primary = {"key": KEY_F, "key_label": "F", "verb": "Grapple Brass Wreck Pod (%d/%d)" % [craft_slung_crates.size(), active_craft_sling_cap()]}
	elif hubs != null and sim.wet and sim.speed <= TRADE_DOCK_SPEED and AtollReef.is_atoll_dock(sim.pos):
		var at_ud := BayArchipelagoGrowth.active_urgent_dispatch(save, clock)
		var at_verb := "Load Fresh Reef Fish Baskets at Coral Atoll"
		if not at_ud.is_empty() and bool(at_ud.get("active", false)) and str(at_ud.get("hub_id", "")) == "atoll":
			var at_ab: Dictionary = save.vehicle_items("craft")
			var at_ok := true
			for auk in (at_ud.get("inputs", {}) as Dictionary):
				if int(at_ab.get(auk, 0)) < int((at_ud["inputs"] as Dictionary)[auk]):
					at_ok = false
					break
			if at_ok:
				at_verb = "Deliver Urgent Atoll Dispatch (+%d scrip · +3t Growth)" % int(at_ud["scrip"])
		primary = {"key": KEY_F, "key_label": "F", "verb": at_verb}
	elif hubs != null and ((sim.wet and sim.speed <= TRADE_DOCK_SPEED) or (sim.on_deck and sim.speed <= DECK_ASHORE_SPEED and (WrensLayout.is_on_crown_strip(sim.pos, 10.0) or KilnLayout.is_on_crown_strip(sim.pos, 10.0)))) and not hubs.nearest_hub(sim.pos).is_empty():
		var nh_p := hubs.nearest_hub(sim.pos)
		primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": "Trade / Load at %s" % str(nh_p["name"])}
	elif lanternmouth != null and (sim.wet or (sim.speed < 28.0 and sim.pos.y < 32.0)) and not lanternmouth.nearest_interactable(sim.pos, "craft", save).is_empty():
		var lm_pc := lanternmouth.nearest_interactable(sim.pos, "craft", save)
		primary = {"key": KEY_F, "key_label": ControlSettings.key_label(control_settings.key_for("interact")), "verb": str(lm_pc["verb"])}
	elif frontier_content != null and not frontier_content.nearest_interactable(sim.pos, 64.0).is_empty():
		var f_poi := frontier_content.nearest_interactable(sim.pos, 64.0)
		var f_lbl := "Salvage Rare Wreck" if str(f_poi["kind"]) == "wreck" else ("Claim Lanternmouth Bay (3 Pl, 2 Ft, 2 Br)" if str(f_poi["id"]) == LanternmouthTerrain.CHUNK_ID else "Claim Frontier Island (3 Pl, 2 Ft, 2 Br)")
		primary = {"key": KEY_F, "key_label": "F", "verb": f_lbl}
	elif frontier_content != null and not save.peaceful_harbour and not frontier_content.nearest_active_haven(sim.pos, 260.0).is_empty():
		primary = {"key": KEY_CTRL, "key_label": "Ctrl", "verb": "Engage Frontier Pirate Haven"}
	elif can_step_ashore():
		var ashore_verb := "Step ashore"
		if sim.on_deck and carrier.is_on_deck(sim.pos):
			ashore_verb = "Step onto Sovereign Dawn Deck"
		elif sim.on_deck and WrensLayout.is_on_crown_strip(sim.pos):
			ashore_verb = "Step onto Wren's Crown Strip"
		elif sim.on_deck and KilnLayout.is_on_crown_strip(sim.pos):
			ashore_verb = "Step onto Kiln Crown Airfield"
		elif not WrensLayout.step_ashore_spot(sim.pos, 28.0).is_empty():
			ashore_verb = "Step ashore at Wren's Sea-Cave Pier"
		elif not KilnLayout.step_ashore_spot(sim.pos, 36.0).is_empty():
			ashore_verb = "Step ashore at Kiln Engine Quay Dock"
		elif not RaftLayout.step_ashore_spot(sim.pos, 36.0).is_empty():
			ashore_verb = "Step ashore at Far Lantern Wide Berth"
		elif not AtollReef.step_ashore_spot(sim.pos, 54.0).is_empty():
			ashore_verb = "Step ashore at Coral Atoll Fish Pier"
		elif not LanternmouthTerrain.step_ashore_spot(sim.pos, 52.0).is_empty():
			ashore_verb = "Step ashore at %s" % str(LanternmouthTerrain.step_ashore_spot(sim.pos, 52.0)["name"])
		primary = {"key": KEY_E, "key_label": ControlSettings.key_label(control_settings.key_for("walk_deck")), "verb": ashore_verb}
	elif hubs != null and sim.wet and sim.speed > TRADE_DOCK_SPEED and not hubs.nearest_hub(sim.pos).is_empty():
		var nh_fast := hubs.nearest_hub(sim.pos)
		coach = "Ease throttle below %d km/h to trade at %s [F]" % [roundi(TRADE_DOCK_SPEED * 3.6), str(nh_fast["name"])]
	elif sim.wet and sim.speed < 9.0:
		coach = "Taxi alongside a dock or beach, then slow below %d km/h to step ashore" % roundi(STEP_ASHORE_SPEED * 3.6)
	if mode == "craft" and _is_towing_kiln_casting("craft"):
		secondary.append({"key": KEY_SHIFT, "key_label": "Shift", "verb": "Release Towed Casting"})
	if mode == "craft" and can_step_ashore() and int(primary.get("key", 0)) != KEY_E:
		var step_v := "Step onto Wren's Sea-Cave Pier" if not WrensLayout.step_ashore_spot(sim.pos, 28.0).is_empty() else ("Step onto Wren's Crown Strip" if (sim.on_deck and WrensLayout.is_on_crown_strip(sim.pos)) else ("Step onto Kiln Crown Airfield" if (sim.on_deck and KilnLayout.is_on_crown_strip(sim.pos)) else ("Step ashore at Kiln Quay" if not KilnLayout.step_ashore_spot(sim.pos, 36.0).is_empty() else ("Step ashore at Far Lantern" if not RaftLayout.step_ashore_spot(sim.pos, 36.0).is_empty() else ("Step ashore at Atoll Pier" if not AtollReef.step_ashore_spot(sim.pos, 54.0).is_empty() else "Step ashore")))))
		secondary.append({"key": KEY_E, "key_label": ControlSettings.key_label(control_settings.key_for("walk_deck")), "verb": step_v})
	if mode == "craft" and sim.wet and sim.speed <= TRADE_DOCK_SPEED and _near_first_light_berth(sim.pos, 22.0):
		secondary.append({"key": KEY_L, "key_label": ControlSettings.key_label(control_settings.key_for("cargo_ledger")), "verb": "Load %s Parcel" % active_craft_name()})
	if mode == "craft" and logistics != null:
		var ep_c := logistics.nearest_endpoint(sim.pos, 42.0, 34.0)
		if not ep_c.is_empty():
			secondary.append({"key": KEY_R, "key_label": ControlSettings.key_label(control_settings.key_for("rig_cable")), "verb": ("Anchor Cable at %s" if rig_anchor_id.is_empty() else "Link Cableway to %s") % str(ep_c["label"])})
	if mode == "craft":
		if nav_beacons != null:
			var ag: Dictionary = nav_beacons.approach_guidance(sim.pos, sim.yaw, sim.speed, sim.wet, sim.on_deck)
			cockpit_hud.update_landing_feedback(str(ag["text"]), bool(ag["heavy"]), bool(ag["active"]))
	else:
		cockpit_hud.update_landing_feedback("", false, false)
	if not regional_cargo.is_empty() and not _regional_unload_ready():
		var inb_h := save.vehicle_inbound_hub(_regional_vehicle())
		if inb_h.is_empty():
			coach = "Aboard · %s · [F] Deliver / Unload" % regional_cargo
		else:
			coach = "Aboard · %s · [F] Unload Home" % regional_cargo
	cockpit_hud.update_prompts(primary, secondary, coach, dt)
	var tier_cue := BayVisitors.harbour_display_tier_label(save, bay_builder).get_slice(" · ", 1).to_lower()
	cockpit_hud.set_cue_text(flash_text if flash_time > 0.0 else ("First Light Bay · %s" % tier_cue if home_range < 160.0 else "%s · %d m from home" % [str(_current_biome.get("name", "Open sea")), roundi(home_range)]))
	cockpit_hud.tick_radio(dt)

# ------------------------------------------------------------------------------------------------
func capture_state() -> void:
	save.clock = clock
	save.mode = "foot" if mode == "carrier" else mode
	save.tool_slot = pilot_walk.tool_slot
	if mode == "foot":
		save.foot_pos = pilot_walk.zip_to if pilot_walk.zip_active else pilot_walk.pos
		save.foot_yaw = pilot_walk.yaw
	elif mode == "carrier":
		save.foot_pos = carrier.local_to_world(Vector3(0.0, Leviathan.DECK_OFFSET_Y, 10.0))
		save.foot_yaw = carrier.yaw
	if skiff != null:
		save.skiff = skiff.snapshot()
	if bay_builder != null:
		bay_builder.sync_to_save(save)
	if logistics != null:
		logistics.sync_to_save()
	save.craft = sim.snapshot()
	save.slung_crates.clear()
	for sc_item in craft_slung_crates:
		if sc_item is Dictionary:
			save.slung_crates.append((sc_item as Dictionary).duplicate(true))

func _save_now() -> bool:
	autosave_timer = 0.0
	if no_save or save_blocked:
		return false
	capture_state()
	var err := save.save_file(save_path)
	if err != OK:
		last_save_error = "Disk write error (%d)" % err
		push_warning("Slipway bay save failed (%d) at %s" % [err, save_path])
		return false
	last_save_error = ""
	last_saved_msec = Time.get_ticks_msec()
	return true

func _tier_name_lookup() -> Dictionary:
	return {
		"derelict_cove": "Tier 0 · Derelict Cove",
		"fishing_slip": "Tier 1 · Fishing Slip",
		"seaplane_wharf": "Tier 2 · Seaplane Wharf",
		"trading_port": "Tier 3 · Trading Port",
		"sky_harbour": "Tier 5 · Sky Harbour",
	}

func _sync_pause_panel() -> void:
	if pause_panel == null:
		return
	var age_s := 99999 if last_saved_msec < 0 else maxi(0, int((Time.get_ticks_msec() - last_saved_msec) / 1000))
	pause_panel.sync_from(
		active_slot, save_blocked, no_save, age_s,
		BaySave.inspect_all_slots(), BaySave.list_backups(), _tier_name_lookup(), boss_mode
	)

func _set_pause_open(opened: bool) -> void:
	_reset_build_pointer_state()
	pause_open = opened
	if pause_panel != null:
		pause_panel.visible = pause_open
		if pause_open:
			_sync_pause_panel()
	_sync_modal_chrome()
	if audio_cues != null:
		if audio_cues.has_method("set_paused_audio"):
			audio_cues.set_paused_audio(pause_open)
		audio_cues.sound("radio_click")

## Performs a 100% isolated live `BayMain` hot-swap into `slot_idx` (or starts a fresh harbour after auto-backing up!).
func switch_to_slot(slot_idx: int, force_new_harbour := false) -> Node:
	if no_save:
		if pause_panel != null:
			pause_panel.set_status("Session launched with --no-save — disk writes and slot changes are disabled.", Palette.AMBER_GLOW)
		return self
	var s_num := clampi(slot_idx, 1, 3)
	var target_path := BaySave.slot_path(s_num)
	if not save_blocked:
		_save_now()
	if force_new_harbour and FileAccess.file_exists(target_path):
		var probe := BaySave.new()
		var st := probe.load_file(target_path)
		var pres: Dictionary = BaySave.create_backup_snapshot(target_path, "pre-newgame") if st == "ok" else BaySave.archive_corrupt_file(target_path)
		if not bool(pres.get("ok", false)):
			if pause_panel != null:
				pause_panel.set_status("Aborted New Harbour — could not back up existing logbook: %s" % str(pres.get("reason", "I/O error")), Color("#ff7566"))
			return self
		if FileAccess.file_exists(target_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target_path))
	if use_profile_slots:
		BaySave.write_active_slot(s_num)
	return _hot_swap_bay_main(target_path, s_num)

func restore_backup_snapshot(backup_path: String) -> Node:
	if no_save:
		if pause_panel != null:
			pause_panel.set_status("Session launched with --no-save — disk writes and snapshot restores are disabled.", Palette.AMBER_GLOW)
		return self
	var probe := BaySave.new()
	if probe.load_file(backup_path) != "ok":
		if pause_panel != null:
			pause_panel.set_status("Backup '%s' failed validation and was rejected." % backup_path.get_file(), Color("#ff7566"))
		return self
	if FileAccess.file_exists(save_path):
		if not save_blocked:
			_save_now()
		var pres: Dictionary = BaySave.create_backup_snapshot(save_path, "pre-restore") if not save_blocked else BaySave.archive_corrupt_file(save_path)
		if not bool(pres.get("ok", false)):
			if pause_panel != null:
				pause_panel.set_status("Aborted Restore — could not back up current logbook: %s" % str(pres.get("reason", "I/O error")), Color("#ff7566"))
			return self
	var raw := FileAccess.get_file_as_string(backup_path)
	var tmp := save_path + ".pending"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		if pause_panel != null:
			pause_panel.set_status("Could not write restored logbook to disk.", Color("#ff7566"))
		return self
	f.store_string(raw)
	f.close()
	var rerr := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path))
	if rerr != OK:
		if pause_panel != null:
			pause_panel.set_status("Could not finalize restored logbook (%d)." % rerr, Color("#ff7566"))
		return self
	return _hot_swap_bay_main(save_path, active_slot)

func archive_corrupt_and_enable_saving() -> Dictionary:
	if no_save:
		return {"ok": false, "reason": "Session launched with --no-save — disk writes disabled."}
	if not save_blocked:
		return {"ok": false, "reason": "Logbook is already healthy."}
	var ares := BaySave.archive_corrupt_file(save_path)
	if not bool(ares.get("ok", false)):
		return ares
	save_blocked = false
	load_status = "ok"
	var saved_ok := _save_now()
	if cockpit_hud != null:
		cockpit_hud.update_save_status(save_blocked, last_save_error)
	return {
		"ok": saved_ok,
		"archive_path": str(ares.get("archive_path", "")),
		"archive_name": str(ares.get("archive_name", "")),
		"reason": "" if saved_ok else "Archived corrupt file, but new save write failed.",
	}

func _hot_swap_bay_main(target_path: String, s_num: int) -> Node:
	var parent_n := get_parent()
	if parent_n == null:
		return self
	if audio_cues != null and audio_cues.has_method("set_paused_audio"):
		audio_cues.set_paused_audio(false)
	var packed := load("res://game/bay/bay_main.tscn") as PackedScene
	var fresh := packed.instantiate()
	fresh.save_path = target_path
	fresh.active_slot = s_num
	fresh.use_profile_slots = use_profile_slots
	fresh._slot_locked_by_caller = true
	fresh.no_save = no_save
	fresh.force_low_cli = force_low_cli
	fresh.process_mode = process_mode
	parent_n.remove_child(self)
	parent_n.add_child(fresh)
	queue_free()
	return fresh

func _on_pause_action(action_id: String) -> void:
	if action_id == "toggle_boss":
		set_boss_mode(not boss_mode)
		pause_panel.set_status("★ Boss Mode ENABLED [F8] — Free Build & All Blueprints active!" if boss_mode else "Boss Mode DISABLED — standard material costs & blueprints active.", Palette.LANTERN if boss_mode else Palette.VERDIGRIS)
		return
	if action_id == "boss_supply_crate":
		grant_boss_supplies()
		pause_panel.set_status("★ Boss Supply Crate delivered! +24 All Materials, +12 Spools, +8 Fuel, All Blueprints & +200 Scrip.", Palette.LANTERN)
		return
	if action_id == "save_now":
		if no_save:
			pause_panel.set_status("Session launched with --no-save — disk writes disabled.", Palette.AMBER_GLOW)
		elif save_blocked:
			pause_panel.set_status("Saving blocked to protect corrupt logbook — click 'Archive Corrupt Logbook' first.", Color("#ff7566"))
		elif _save_now():
			_sync_pause_panel()
			pause_panel.set_status("Saved Harbour Logbook cleanly to Slot %d (%s)." % [active_slot, save_path.get_file()], Palette.VERDIGRIS)
			audio_cues.sound("gate_chime")
		else:
			pause_panel.set_status("Save failed: %s" % last_save_error, Color("#ff7566"))
		return
	if action_id == "create_backup":
		if no_save:
			pause_panel.set_status("Session launched with --no-save — disk writes and snapshots disabled.", Palette.AMBER_GLOW)
			return
		if save_blocked:
			pause_panel.set_status("Snapshots blocked while logbook is corrupt — click 'Archive Corrupt Logbook' [R] first.", Color("#ff7566"))
			return
		_save_now()
		var bres := BaySave.create_backup_snapshot(save_path, "manual")
		_sync_pause_panel()
		if bool(bres.get("ok", false)):
			pause_panel.set_status("Created backup snapshot '%s'." % str(bres.get("name", "")), Palette.VERDIGRIS)
			audio_cues.sound("gate_chime")
		else:
			pause_panel.set_status(str(bres.get("reason", "Backup failed.")), Color("#ff7566"))
		return
	if action_id == "archive_corrupt":
		if no_save:
			pause_panel.set_status("Session launched with --no-save — disk writes disabled.", Palette.AMBER_GLOW)
			return
		var ares := archive_corrupt_and_enable_saving()
		_sync_pause_panel()
		if bool(ares.get("ok", false)):
			pause_panel.set_status("Archived corrupt logbook to '%s' — saving is now active!" % str(ares.get("archive_name", "")), Palette.VERDIGRIS)
			audio_cues.sound("gate_chime")
		else:
			pause_panel.set_status(str(ares.get("reason", "Archive failed.")), Color("#ff7566"))
		return
	if action_id.begins_with("load_slot:"):
		if no_save:
			pause_panel.set_status("Session launched with --no-save — disk writes and slot changes are disabled.", Palette.AMBER_GLOW)
			return
		var s_num := int(action_id.trim_prefix("load_slot:"))
		if s_num == active_slot:
			var cur_msg := "Slot %d is active but corrupt — press [R] to archive & recover." % s_num if save_blocked else "Slot %d is already your active harbour logbook." % s_num
			pause_panel.set_status(cur_msg, Color("#ff7566") if save_blocked else Palette.BRASS_BRIGHT)
			return
		if save_path in BaySave.SLOT_PATHS.values():
			use_profile_slots = true
		switch_to_slot(s_num, false)
		return
	if action_id.begins_with("new_slot:"):
		if no_save:
			pause_panel.set_status("Session launched with --no-save — disk writes and slot changes are disabled.", Palette.AMBER_GLOW)
			return
		var s_new := int(action_id.trim_prefix("new_slot:"))
		if save_path in BaySave.SLOT_PATHS.values():
			use_profile_slots = true
		switch_to_slot(s_new, true)
		return
	if action_id.begins_with("restore_backup:"):
		if no_save:
			pause_panel.set_status("Session launched with --no-save — disk writes and snapshot restores are disabled.", Palette.AMBER_GLOW)
			return
		var bp := action_id.trim_prefix("restore_backup:")
		restore_backup_snapshot(bp)
		return
	if action_id == "save_and_quit":
		_save_now()
		_stop_all_audio_recursive(self)
		clear_engine_exit_caches()
		get_tree().quit(0)
		return
	if action_id.begins_with("open:"):
		var target := action_id.trim_prefix("open:")
		match target:
			"map":
				_set_pause_open(false)
				_set_map_open(true)
			"visitors":
				var in_home_v := pilot_walk != null and Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length() <= 145.0
				if mode != "foot" or not in_home_v:
					pause_panel.set_status("Step ashore at First Light Wharf to open the home Visitors & Crew Board [T].", Palette.AMBER_GLOW)
				else:
					_set_pause_open(false)
					_set_visitor_open(true)
			"timetable":
				_set_pause_open(false)
				_set_timetable_open(true)
			"fleet":
				var at_fl_h := pilot_walk != null and Vector2(pilot_walk.pos.x - FirstLightBay.CENTER.x, pilot_walk.pos.z - FirstLightBay.CENTER.z).length() <= 145.0
				var has_h := bay_builder != null and bay_builder.count_with_tag("hangar") >= 1
				if mode != "foot" or not at_fl_h or not has_h:
					pause_panel.set_status("Build a Hangar Slip and stand ashore at First Light Bay to open Fleet Hangar [G].", Palette.AMBER_GLOW)
				else:
					_set_pause_open(false)
					_set_hangar_open(true)
			"sky":
				if not _can_open_sky_harbour():
					pause_panel.set_status("Approach an Airship Mooring Mast or step aboard CSS Sovereign Dawn to open Sky Harbour [K].", Palette.AMBER_GLOW)
				else:
					_set_pause_open(false)
					_set_sky_harbour_open(true)
			"cargo":
				_set_pause_open(false)
				_set_cargo_load_open(true, _loading_edge_vehicle())
			"build":
				if mode != "foot":
					pause_panel.set_status("Step ashore on foot to enter Build Kit Mode [B].", Palette.AMBER_GLOW)
				else:
					_set_pause_open(false)
					set_build_mode(true)
			"settings":
				_set_pause_open(false)
				_set_settings_open(true)
		if audio_cues != null and audio_cues.has_method("set_paused_audio"):
			audio_cues.set_paused_audio(_any_modal_open())

static func _stop_all_audio_recursive(n: Node) -> void:
	if n is AudioStreamPlayer:
		var p := n as AudioStreamPlayer
		p.stream_paused = false
		p.stop()
		p.stream = null
	elif n is AudioStreamPlayer3D:
		var p3 := n as AudioStreamPlayer3D
		p3.stream_paused = false
		p3.stop()
		p3.stream = null
	for c in n.get_children():
		_stop_all_audio_recursive(c)

func _attach_sky() -> void:
	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky_env.sky = sky

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_attach_sky):
		RenderingServer.frame_pre_draw.disconnect(_attach_sky)
	BayEngineering.set_live_vehicles_active(false)
	_stop_all_audio_recursive(self)
	if pilot_walk != null:
		pilot_walk.floor_query = Callable()
		pilot_walk.zip_on_finish = Callable()
	if frontier != null:
		frontier.set_poi_builder(Callable())
	if shore != null:
		shore.world = null

static func clear_engine_exit_caches() -> void:
	var ArchClass = preload("res://game/terrain/archipelago.gd")
	var UiCraftClass = preload("res://game/ui_craft.gd")
	ArchClass.clear_static_caches()
	LanternmouthTerrain.clear_static_caches()
	KitVisuals.clear_static_caches()
	KitCatalog.clear_static_caches()
	UiCraftClass.clear_static_caches()
	BayVisitors.clear_static_caches()
	BayFleet.clear_static_caches()
	BayEngineering.clear_dynamic_sites()
	FirstLightBay.extra_surfaces.clear()
	FirstLightBay.extra_sockets.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_now()
		_stop_all_audio_recursive(self)
		clear_engine_exit_caches()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_reset_build_pointer_state()
