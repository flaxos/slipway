extends Node3D
## Rigged CC0 Quaternius Aviator on-foot / boat-helm controller (Sprint P1).
## Drives Skeleton3D + AnimationPlayer across idle, walk, sprint, jump, ladder/rope-net climbing,
## bay swimming, two-handed crate carrying, Harbour Skiff rowing, and tool belt gear.

const Palette = preload("res://game/palette.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")

const WALK_SPEED := 6.8
const SPRINT_SPEED := 11.4
const CARRY_FACTOR := 0.62
const CLIMB_SPEED := 4.4
const SWIM_SPEED := 4.8
const SWIM_SPRINT := 6.6
const TURN_SPEED := 2.85
const GRAVITY := 24.0
const JUMP_SPEED := 8.8
const SWIM_SURFACE_Y := -0.35
const WADE_ENTER_Y := 0.12
const WADE_TO_SWIM_Y := -0.58
const SWIM_TO_WADE_Y := -0.50

var active := false
var pos := Vector3.ZERO
var yaw := 0.0
var vy := 0.0
var grounded := true
var surface_kind := "pontoon"
var surface_name := "Old Wharf"
var bounds_center := Vector3.ZERO
var bounds_half := Vector2(18.0, 12.0)
var floor_y := 0.0
var craft_ref_pos := Vector3.ZERO
var floor_query: Callable

# P1 traversal state: "ground", "climb", "swim"
var travel_state := "ground"
var is_wading := false
var sprinting := false
var carrying_id := ""
var carrying_label := ""
var active_climbable: Dictionary = {}
var tool_slot := 0 # 0 = Hammer, 1 = Hook, 2 = Lantern
var tool_swing_timer := 0.0
var last_speed := 0.0

# Zipline & Cliff-Lift transit across aerial cables and vertical hoists
var zip_active := false
var zip_kind := "zipline"  ## "zipline" | "lift"
var zip_from := Vector3.ZERO
var zip_to := Vector3.ZERO
var zip_t := 0.0
var zip_duration := 1.0
var zip_arc := 2.2
var zip_on_finish := Callable()
var _zip_trolley: Node3D

var _rig_pivot: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _hand_attach: BoneAttachment3D
var _lantern_attach: BoneAttachment3D
var _tool_meshes: Array[Node3D] = []
var _lantern_light: OmniLight3D
var lantern_high_beam := false
var _held_crate_prop: Node3D
var _procedural_fallback: Node3D
var _wade_ripple: MeshInstance3D

var _current_anim := ""
var _walk_factor := 0.0
var _step_phase := 0.0
var _swim_phase := 0.0
var _jump_air_timer := 0.0
var _swing_visual := 0.0
var _rig_offset_y := 0.0

const TOOL_NAMES := ["Hammer", "Hook", "Lantern"]
const LOOPING_CLIPS := [
	"Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Jump_Loop",
	"Swim_Idle_Loop", "Swim_Fwd_Loop", "Idle_Torch_Loop",
	"Climb_Idle", "Climb_Loop", "Carry_Idle", "Carry_Walk",
	"Row_Loop", "Driving_Loop", "Sitting_Idle_Loop", "Fixing_Kneeling",
]

func _ready() -> void:
	_build_aviator()
	set_tool_slot(tool_slot)
	visible = active

func _mat(col: Color, rough := 0.78, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, sz: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, rt: float, rb: float, h: float, p: Vector3, m: Material, sides := 8, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_aviator() -> void:
	_rig_pivot = Node3D.new()
	_rig_pivot.name = "AviatorModelPivot"
	# Quaternius rig faces +Z in Godot; rotating PI points aviator nose/toes along -Z forward.
	_rig_pivot.rotation.y = PI
	add_child(_rig_pivot)

	var loaded := false
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file("res://game/assets/aviator/aviator.glb", st) == OK:
		var inst := doc.generate_scene(st) as Node3D
		if inst != null:
			inst.name = "AviatorGLTF"
			_rig_pivot.add_child(inst)
			_skeleton = _find_skeleton(inst)
			_anim_player = _find_anim_player(inst)
			if _anim_player != null:
				_configure_animations(_anim_player)
			if _skeleton != null:
				_attach_hand_tools(_skeleton)
				loaded = true

	if not loaded:
		_build_fallback_pilot()

	# Physical timber supply crate shown between both hands when carrying (aligned to Carry_Idle/Walk palms).
	_held_crate_prop = Node3D.new()
	_held_crate_prop.name = "HeldCarryCrate"
	_held_crate_prop.position = Vector3(0.0, 1.32, -0.38)
	_held_crate_prop.visible = false
	add_child(_held_crate_prop)
	var wood := _mat(Color("#8c6239"), 0.80)
	var iron := _mat(Color("#4e3628"), 0.65, 0.35)
	_box(_held_crate_prop, Vector3(0.56, 0.44, 0.56), Vector3.ZERO, wood)
	_box(_held_crate_prop, Vector3(0.60, 0.06, 0.60), Vector3(0, 0.19, 0), iron)
	_box(_held_crate_prop, Vector3(0.60, 0.06, 0.60), Vector3(0, -0.19, 0), iron)

	# Overhead brass pulley trolley shown while riding an aerial cableway zip-line!
	_zip_trolley = Node3D.new()
	_zip_trolley.name = "ZiplinePulleyTrolley"
	_zip_trolley.position = Vector3(0.0, 2.02, 0.0)
	_zip_trolley.visible = false
	add_child(_zip_trolley)
	var z_brass := _mat(Palette.BRASS_BRIGHT, 0.30, 0.78)
	var z_iron := _mat(Color("#363e48"), 0.50, 0.60)
	_cyl(_zip_trolley, 0.14, 0.14, 0.09, Vector3(0.0, 0.24, -0.18), z_brass, 10, Vector3(0, 0, PI * 0.5))
	_cyl(_zip_trolley, 0.14, 0.14, 0.09, Vector3(0.0, 0.24, 0.18), z_brass, 10, Vector3(0, 0, PI * 0.5))
	_box(_zip_trolley, Vector3(0.14, 0.16, 0.58), Vector3(0.0, 0.22, 0.0), z_iron)
	_box(_zip_trolley, Vector3(0.08, 0.32, 0.08), Vector3(0.0, 0.04, 0.0), z_iron)
	_cyl(_zip_trolley, 0.032, 0.032, 0.72, Vector3(0.0, -0.12, 0.0), wood, 8, Vector3(0, 0, PI * 0.5))

	# Subtle translucent water-surface foam ring visible while wading in shallows or swimming
	var rip_t := TorusMesh.new()
	rip_t.inner_radius = 0.38
	rip_t.outer_radius = 0.58
	rip_t.rings = 16
	rip_t.ring_segments = 6
	var rip_m := StandardMaterial3D.new()
	rip_m.albedo_color = Color(0.92, 0.99, 0.98, 0.48)
	rip_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rip_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wade_ripple = MeshInstance3D.new()
	_wade_ripple.name = "WaterRippleRing"
	_wade_ripple.mesh = rip_t
	_wade_ripple.material_override = rip_m
	_wade_ripple.scale = Vector3(1.0, 0.12, 1.0)
	_wade_ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wade_ripple.visible = false
	add_child(_wade_ripple)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null

func _configure_animations(ap: AnimationPlayer) -> void:
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for anim_name in LOOPING_CLIPS:
		if ap.has_animation(anim_name):
			var anim := ap.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR

func _attach_hand_tools(skel: Skeleton3D) -> void:
	_hand_attach = BoneAttachment3D.new()
	_hand_attach.name = "RightHandToolSocket"
	_hand_attach.bone_name = "DEF-hand.R"
	skel.add_child(_hand_attach)

	_lantern_attach = BoneAttachment3D.new()
	_lantern_attach.name = "LeftHandLanternSocket"
	_lantern_attach.bone_name = "DEF-hand.L"
	skel.add_child(_lantern_attach)

	var handle_mat := _mat(Color("#6f4729"), 0.78)
	var iron_mat := _mat(Color("#434b54"), 0.45, 0.65)
	var brass_mat := _mat(Palette.BRASS, 0.32, 0.76)
	var glass_glow := _mat(Palette.AMBER_GLOW, 0.25, 0.0, 2.2)

	# 0: Shipwright's Hammer
	var hammer := Node3D.new()
	hammer.name = "ToolHammer"
	hammer.position = Vector3(-0.04, 0.02, -0.02)
	hammer.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	_cyl(hammer, 0.022, 0.026, 0.46, Vector3(0, 0.16, 0), handle_mat, 8)
	_box(hammer, Vector3(0.22, 0.075, 0.075), Vector3(0.02, 0.39, 0), iron_mat)
	_box(hammer, Vector3(0.06, 0.082, 0.082), Vector3(-0.08, 0.39, 0), brass_mat)
	_hand_attach.add_child(hammer)
	_tool_meshes.append(hammer)

	# 1: Forged Salvage Hook
	var hook := Node3D.new()
	hook.name = "ToolHook"
	hook.position = Vector3(-0.04, 0.02, -0.02)
	hook.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	_cyl(hook, 0.020, 0.024, 0.68, Vector3(0, 0.26, 0), handle_mat, 8)
	_cyl(hook, 0.028, 0.026, 0.12, Vector3(0, 0.58, 0), brass_mat, 8)
	_box(hook, Vector3(0.04, 0.16, 0.04), Vector3(0.03, 0.68, 0), iron_mat, Vector3(0, 0, -0.25))
	_box(hook, Vector3(0.14, 0.04, 0.04), Vector3(0.09, 0.72, 0), iron_mat, Vector3(0, 0, 0.55))
	_hand_attach.add_child(hook)
	_tool_meshes.append(hook)

	# 2: Warm Brass Oil Lantern in left hand (matches Idle_Torch_Loop!)
	var lantern := Node3D.new()
	lantern.name = "ToolLantern"
	lantern.position = Vector3(0.05, 0.0, 0.04)
	lantern.rotation = Vector3(-0.12, 0.0, PI * 0.48)
	_cyl(lantern, 0.095, 0.11, 0.05, Vector3(0, -0.18, 0), brass_mat, 10)
	_cyl(lantern, 0.068, 0.072, 0.17, Vector3(0, -0.08, 0), glass_glow, 10)
	_cyl(lantern, 0.105, 0.05, 0.06, Vector3(0, 0.03, 0), brass_mat, 10)
	for sx in [-0.08, 0.08]:
		_cyl(lantern, 0.008, 0.008, 0.22, Vector3(sx, -0.08, 0), iron_mat, 6)
	_lantern_light = OmniLight3D.new()
	_lantern_light.light_color = Palette.AMBER_GLOW
	_lantern_light.light_energy = 2.6
	_lantern_light.omni_range = 16.5
	_lantern_light.distance_fade_enabled = true
	_lantern_light.distance_fade_begin = 65.0
	_lantern_light.distance_fade_length = 25.0
	_lantern_light.set_meta("_no_dist_fade", true)
	_lantern_light.position = Vector3(0.0, -0.08, 0.0)
	lantern.add_child(_lantern_light)
	_lantern_attach.add_child(lantern)
	_tool_meshes.append(lantern)

func _build_fallback_pilot() -> void:
	_procedural_fallback = Node3D.new()
	_procedural_fallback.rotation.y = PI
	_rig_pivot.add_child(_procedural_fallback)
	var jacket := _mat(Color("#7a4124"), 0.65)
	var trousers := _mat(Color("#c4ab82"), 0.85)
	var skin := _mat(Color("#ebb994"), 0.82)
	var scarf := _mat(Color("#cf422f"), 0.78)
	var boot := _mat(Color("#322017"), 0.65)
	_cyl(_procedural_fallback, 0.24, 0.20, 0.66, Vector3(0, 1.18, 0), jacket, 10)
	_cyl(_procedural_fallback, 0.16, 0.16, 0.30, Vector3(0, 1.62, 0), skin, 10)
	_box(_procedural_fallback, Vector3(0.28, 0.10, 0.28), Vector3(0, 1.48, 0.0), scarf)
	for sx in [-0.11, 0.11]:
		_cyl(_procedural_fallback, 0.08, 0.07, 0.75, Vector3(sx, 0.42, 0), trousers if sx > 0 else boot, 8)

func has_skeleton_and_animations() -> bool:
	return _skeleton != null and _anim_player != null and _anim_player.get_animation_list().size() >= 15

func has_animation(clip: String) -> bool:
	return _anim_player != null and _anim_player.has_animation(clip)

func active_tool_name() -> String:
	return TOOL_NAMES[clampi(tool_slot, 0, TOOL_NAMES.size() - 1)]

func set_tool_slot(slot: int) -> void:
	tool_slot = clampi(slot, 0, 2)
	var show_tools := not is_carrying() and travel_state == "ground"
	for i in _tool_meshes.size():
		_tool_meshes[i].visible = show_tools and (i == tool_slot)
	if _lantern_light != null:
		_lantern_light.visible = (tool_slot == 2) and active and visible

func toggle_lantern_beam() -> bool:
	lantern_high_beam = not lantern_high_beam
	if _lantern_light != null:
		_lantern_light.light_energy = 3.8 if lantern_high_beam else 2.6
		_lantern_light.omni_range = 24.0 if lantern_high_beam else 16.5
	return lantern_high_beam

func cycle_tool(step := 1) -> int:
	set_tool_slot((tool_slot + step + 3) % 3)
	return tool_slot

func swing_tool() -> void:
	if is_carrying() or travel_state != "ground":
		return
	tool_swing_timer = 0.48
	_play_anim("Swing_Tool", 1.15, true)

func is_carrying() -> bool:
	return not carrying_id.is_empty()

func start_carry(id: String, label: String) -> void:
	carrying_id = id
	carrying_label = label
	if _held_crate_prop != null:
		_held_crate_prop.visible = true
	set_tool_slot(tool_slot)

func drop_carry() -> Dictionary:
	var out := {"id": carrying_id, "label": carrying_label}
	carrying_id = ""
	carrying_label = ""
	if _held_crate_prop != null:
		_held_crate_prop.visible = false
	set_tool_slot(tool_slot)
	return out

func enter(world_pos: Vector3, heading_yaw: float, kind: String, s_name: String, center: Vector3, half: Vector2, ground_y: float, craft_pos: Vector3) -> void:
	active = true
	visible = true
	travel_state = "ground"
	is_wading = (ground_y <= WADE_ENTER_Y and ground_y >= WADE_TO_SWIM_Y - 0.08)
	active_climbable = {}
	pos = Vector3(world_pos.x, ground_y, world_pos.z)
	yaw = wrapf(heading_yaw, -PI, PI)
	vy = 0.0
	grounded = true
	zip_active = false
	surface_kind = kind
	surface_name = s_name
	bounds_center = center
	bounds_half = half
	floor_y = ground_y
	craft_ref_pos = craft_pos
	_walk_factor = 0.0
	_jump_air_timer = 0.0
	_rig_offset_y = 0.0
	_rig_pivot.position = Vector3.ZERO
	_rig_pivot.rotation = Vector3(0.0, PI, 0.0)
	position = pos
	rotation = Vector3(0.0, -yaw, 0.0)
	_sync_water_ripple(0.0)
	set_tool_slot(tool_slot)
	_play_anim("Idle_Loop", 1.0, true)
	if _anim_player != null:
		_anim_player.advance(0.04)

func exit() -> void:
	active = false
	visible = false
	zip_active = false
	is_wading = false
	active_climbable = {}
	if _wade_ripple != null:
		_wade_ripple.visible = false
	if _lantern_light != null:
		_lantern_light.visible = false

func start_climb(climb_spec: Dictionary) -> void:
	if is_carrying() or climb_spec.is_empty():
		return
	active_climbable = climb_spec.duplicate(true)
	travel_state = "climb"
	is_wading = false
	grounded = false
	if _wade_ripple != null:
		_wade_ripple.visible = false
	vy = 0.0
	sprinting = false
	var cpos: Vector3 = active_climbable["pos"]
	var cyaw := float(active_climbable["facing_yaw"])
	var back := Vector3(-sin(cyaw), 0.0, cos(cyaw))
	pos.x = cpos.x + back.x * 0.44
	pos.z = cpos.z + back.z * 0.44
	pos.y = clampf(pos.y, float(active_climbable["bottom_y"]) + 0.05, float(active_climbable["top_y"]) - 0.12)
	yaw = wrapf(cyaw, -PI, PI)
	position = pos
	rotation = Vector3(0.0, -yaw, 0.0)
	set_tool_slot(tool_slot)
	_play_anim("Climb_Idle", 1.0, true)

func enter_swim(water_pos: Vector3) -> void:
	travel_state = "swim"
	is_wading = false
	active_climbable = {}
	grounded = false
	vy = 0.0
	if is_carrying():
		drop_carry()
	pos = Vector3(water_pos.x, SWIM_SURFACE_Y, water_pos.z)
	floor_y = SWIM_SURFACE_Y
	surface_kind = "water"
	surface_name = "Cove Water"
	_rig_offset_y = clampf(_rig_offset_y, -0.78, -0.36)
	position = pos
	rotation = Vector3(0.0, -yaw, 0.0)
	_rig_pivot.position = Vector3(0.0, _rig_offset_y, 0.0)
	_sync_water_ripple(0.0)
	set_tool_slot(tool_slot)
	_play_anim("Swim_Idle_Loop", 1.0, true)

func release_climb(prefer_top: bool) -> void:
	if travel_state != "climb" or active_climbable.is_empty():
		return
	var dest: Vector3 = active_climbable["top_exit"] if prefer_top else active_climbable["bottom_exit"]
	var by := float(active_climbable["bottom_y"])
	if not prefer_top and by < 0.0:
		enter_swim(dest)
		return
	travel_state = "ground"
	active_climbable = {}
	pos = dest
	floor_y = dest.y
	grounded = true
	vy = 0.0
	surface_kind = "pontoon"
	set_tool_slot(tool_slot)
	_play_anim("Idle_Loop", 1.0, true)
	if _anim_player != null:
		_anim_player.advance(0.04)

func start_zip(from_pos: Vector3, to_pos: Vector3, duration: float, on_finish: Callable, arc_height := 2.2, kind := "zipline") -> void:
	zip_active = true
	zip_kind = kind
	zip_from = from_pos
	zip_to = to_pos
	zip_t = 0.0
	zip_duration = maxf(0.4, duration)
	zip_arc = arc_height
	zip_on_finish = on_finish
	grounded = false
	vy = 0.0
	if _zip_trolley != null:
		_zip_trolley.visible = (kind == "zipline")

func finish_zip() -> void:
	zip_active = false
	if _zip_trolley != null:
		_zip_trolley.visible = false
	pos = zip_to
	floor_y = zip_to.y
	grounded = true
	vy = 0.0
	position = pos
	_play_anim("Idle_Loop", 1.0, true)
	if zip_on_finish.is_valid():
		zip_on_finish.call()
		zip_on_finish = Callable()

func near_craft(range_m := 9.0) -> bool:
	return active and pos.distance_to(craft_ref_pos) <= range_m

func tick(dt: float, walk: float, turn: float, jump: bool, clock: float, sprint := false) -> void:
	if not active:
		return
	if tool_swing_timer > 0.0:
		tool_swing_timer = maxf(0.0, tool_swing_timer - dt)

	if zip_active:
		zip_t = minf(1.0, zip_t + dt / zip_duration)
		var eased := smoothstep(0.0, 1.0, zip_t)
		pos = zip_from.lerp(zip_to, eased)
		pos.y += sin(eased * PI) * zip_arc
		var dir := zip_to - zip_from
		if Vector2(dir.x, dir.z).length() > 0.05:
			yaw = atan2(dir.x, -dir.z)
		position = pos
		rotation = Vector3(0.0, -yaw, 0.0)
		_play_anim("Idle_Loop" if zip_kind == "lift" else "Jump_Loop", 1.0)
		_advance_anim(dt)
		if zip_t >= 1.0:
			finish_zip()
		return

	if travel_state == "climb":
		_tick_climb(dt, walk, jump, clock)
		_advance_anim(dt)
		return

	if travel_state == "swim":
		_tick_swim(dt, walk, turn, sprint, clock)
		_advance_anim(dt)
		return

	# Standard Ground Traversal ("ground"): walk, wade, sprint, jump, carry
	yaw = wrapf(yaw + turn * TURN_SPEED * dt, -PI, PI)
	is_wading = grounded and floor_y <= WADE_ENTER_Y and floor_y >= WADE_TO_SWIM_Y - 0.08
	sprinting = sprint and not is_carrying() and absf(walk) > 0.1 and grounded
	var base_spd := SPRINT_SPEED if sprinting else WALK_SPEED
	if is_wading:
		var depth_t := clampf((WADE_ENTER_Y - floor_y) / maxf(0.1, WADE_ENTER_Y - WADE_TO_SWIM_Y), 0.0, 1.0)
		base_spd *= lerpf(1.0, 0.72, depth_t)
	if is_carrying():
		base_spd *= CARRY_FACTOR
	last_speed = absf(walk) * base_spd if absf(walk) > 0.05 else 0.0
	var forward := Vector3(sin(yaw), 0.0, -cos(yaw))
	var cand := pos + forward * clampf(walk, -1.0, 1.0) * base_spd * dt

	var query_y: float = floor_query.call(cand, pos.y) if floor_query.is_valid() else floor_y
	if query_y > -100.0:
		floor_y = query_y
	else:
		floor_y = lerpf(floor_y, bounds_center.y, minf(1.0, dt * 8.0)) if surface_kind != "pontoon" else floor_y
	var rel := cand - bounds_center
	pos.x = bounds_center.x + clampf(rel.x, -bounds_half.x, bounds_half.x)
	pos.z = bounds_center.z + clampf(rel.z, -bounds_half.y, bounds_half.y)

	if jump and grounded:
		vy = JUMP_SPEED
		grounded = false
		is_wading = false
		_jump_air_timer = 0.0
		_play_anim("Jump_Start", 1.15, true)
	if not grounded:
		_jump_air_timer += dt
		vy -= GRAVITY * dt
		pos.y += vy * dt
		if query_y > -100.0 and pos.y <= query_y:
			pos.y = query_y
			vy = 0.0
			grounded = true
			if _jump_air_timer > 0.18:
				_play_anim("Jump_Land", 1.1, true)
	else:
		pos.y = lerpf(pos.y, floor_y, minf(1.0, dt * 18.0))

	is_wading = grounded and floor_y <= WADE_ENTER_Y and floor_y >= WADE_TO_SWIM_Y - 0.08
	_walk_factor = lerpf(_walk_factor, absf(walk), minf(1.0, dt * 10.0))
	if grounded and _walk_factor > 0.05:
		_step_phase += dt * (11.5 if sprinting else 8.2) * _walk_factor

	position = pos
	rotation = Vector3(0.0, -yaw, 0.0)
	_rig_offset_y = lerpf(_rig_offset_y, 0.0, minf(1.0, dt * 12.0))
	_rig_pivot.position = Vector3(0.0, _rig_offset_y + (absf(sin(_step_phase)) * 0.025 if grounded else 0.0), 0.0)
	_rig_pivot.rotation = Vector3(0.0, PI, 0.0)
	_sync_water_ripple(clock)
	_sync_ground_anim(walk)
	_advance_anim(dt)

func _tick_climb(dt: float, walk: float, jump: bool, _clock: float) -> void:
	if active_climbable.is_empty():
		travel_state = "ground"
		grounded = true
		return
	if jump:
		var mid_y := (float(active_climbable["bottom_y"]) + float(active_climbable["top_y"])) * 0.5
		release_climb(pos.y >= mid_y)
		return
	var climb_dir := clampf(walk, -1.0, 1.0)
	last_speed = absf(climb_dir) * CLIMB_SPEED if absf(climb_dir) > 0.05 else 0.0
	pos.y += climb_dir * CLIMB_SPEED * dt
	var by := float(active_climbable["bottom_y"])
	var ty := float(active_climbable["top_y"])
	if pos.y >= ty - 0.10 and climb_dir > 0.05:
		release_climb(true)
		return
	if pos.y <= by + 0.08 and climb_dir < -0.05:
		release_climb(false)
		return
	pos.y = clampf(pos.y, by, ty)
	position = pos
	rotation = Vector3(0.0, -yaw, 0.0)
	_rig_pivot.position = Vector3.ZERO
	_rig_pivot.rotation = Vector3(0.0, PI, 0.0)
	if absf(climb_dir) > 0.1:
		_play_anim("Climb_Loop", 1.15 if climb_dir > 0.0 else -1.15)
	else:
		_play_anim("Climb_Idle", 1.0)

func _tick_swim(dt: float, walk: float, turn: float, sprint: bool, clock: float) -> void:
	yaw = wrapf(yaw + turn * TURN_SPEED * 0.85 * dt, -PI, PI)
	sprinting = sprint and absf(walk) > 0.1
	var spd := SWIM_SPRINT if sprinting else SWIM_SPEED
	last_speed = absf(walk) * spd if absf(walk) > 0.05 else 0.0
	var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
	pos += fwd * clampf(walk, -1.0, 1.0) * spd * dt
	var sw: Dictionary = OceanSwell.sample(Vector2(pos.x, pos.z), clock)
	pos.y = SWIM_SURFACE_Y + float(sw["height"]) * 0.45
	floor_y = pos.y
	position = pos
	rotation = Vector3(0.0, -yaw, 0.0)

	var moving := absf(walk) > 0.1
	var target_rig_y := -0.50 if moving else -0.78
	_rig_offset_y = lerpf(_rig_offset_y, target_rig_y, minf(1.0, dt * 10.0))
	if moving:
		_swim_phase += dt * (6.8 if sprinting else 4.8)
		# Horizontal Swim_Fwd_Loop has torso/head around y_local = +0.97: position pivot so cap/goggles/scarf crest waterline!
		_rig_pivot.position = Vector3(0.0, _rig_offset_y, 0.0)
		_rig_pivot.rotation = Vector3(0.0, PI, sin(_swim_phase) * 0.06)
		_play_anim("Swim_Fwd_Loop", 1.25 if sprinting else 0.95)
	else:
		_rig_pivot.position = Vector3(0.0, _rig_offset_y, 0.0)
		_rig_pivot.rotation = Vector3(0.0, PI, 0.0)
		_play_anim("Swim_Idle_Loop", 1.0)
	_sync_water_ripple(clock)

func _sync_water_ripple(clock: float) -> void:
	if _wade_ripple == null:
		return
	var show_r := active and (travel_state == "swim" or is_wading)
	_wade_ripple.visible = show_r
	if show_r:
		_wade_ripple.position = Vector3(0.0, 0.04 - pos.y, 0.0)
		var pulse := 1.0 + sin(clock * 4.2) * 0.08 + clampf(last_speed / 8.0, 0.0, 0.35)
		_wade_ripple.scale = Vector3(pulse, 0.12, pulse)

func sync_seated_boat(seat_transform: Transform3D, boat_speed: float, dt: float) -> void:
	active = false
	visible = true
	is_wading = false
	if _wade_ripple != null:
		_wade_ripple.visible = false
	last_speed = absf(boat_speed)
	global_transform = seat_transform
	_rig_pivot.position = Vector3(0.0, -0.44, 0.0)
	_rig_pivot.rotation = Vector3(0.0, PI, 0.0)
	if _held_crate_prop != null:
		_held_crate_prop.visible = is_carrying()
	if _lantern_light != null:
		_lantern_light.visible = (tool_slot == 2)
	for i in _tool_meshes.size():
		_tool_meshes[i].visible = false
	if absf(boat_speed) > 0.45:
		_play_anim("Row_Loop", clampf(0.85 + absf(boat_speed) * 0.08, 0.85, 1.45))
	else:
		_play_anim("Row_Loop", 0.35)
	_advance_anim(dt)

func _advance_anim(dt: float) -> void:
	if _anim_player != null and dt > 0.0:
		_anim_player.advance(dt)

func _sync_ground_anim(walk: float) -> void:
	if tool_swing_timer > 0.0:
		_play_anim("Swing_Tool", 1.2)
		return
	if not grounded:
		if vy > 2.2 and _jump_air_timer < 0.22:
			_play_anim("Jump_Start", 1.1)
		else:
			_play_anim("Jump_Loop", 1.0)
		return
	var moving := absf(walk) > 0.1
	if is_carrying():
		_play_anim("Carry_Walk" if moving else "Carry_Idle", 1.05 if walk >= -0.05 else -0.95)
	elif moving:
		if sprinting and walk > 0.1:
			_play_anim("Sprint_Loop", 1.15)
		else:
			_play_anim("Walk_Loop", 1.1 if walk >= 0.0 else -1.0)
	else:
		if tool_slot == 2:
			_play_anim("Idle_Torch_Loop", 1.0)
		else:
			_play_anim("Idle_Loop", 1.0)

func _play_anim(clip: String, speed_scale := 1.0, force_restart := false) -> void:
	if _anim_player == null or not _anim_player.has_animation(clip):
		return
	if _current_anim == clip and not force_restart:
		if _anim_player.speed_scale != speed_scale:
			_anim_player.speed_scale = speed_scale
		return
	_current_anim = clip
	_anim_player.play(clip, 0.12, speed_scale)
