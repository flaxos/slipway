extends Node3D
## Milestone R3 · Hybrid On-Foot Pilot Walk Controller & 3D Stylized Aviator Avatar.
## Lets the player hop out of their cockpit (E) onto Barnacle Jack's wooden pontoon village,
## hot-spring balloon sky-hubs, Crown plateaus, or the moving 310 m flight deck of CSS Sovereign Dawn!

const Palette = preload("res://game/palette.gd")
const LivingHarbour = preload("res://game/living_harbour.gd")
const SmugglerRun = preload("res://game/smuggler_run.gd")

var active := false
var pos := Vector3.ZERO
var yaw := 0.0
var vy := 0.0
var grounded := true
var walk_phase := 0.0
var surface_kind := ""     # "pontoon", "carrier", "sky_hub", "plateau"
var surface_name := ""
var bounds_center := Vector3.ZERO
var bounds_half := Vector2(60.0, 60.0)
var floor_y := 1.05
var craft_ref_pos := Vector3.ZERO
var zip_active := false
var zip_from := Vector3.ZERO
var zip_to := Vector3.ZERO
var zip_t := 0.0
var zip_speed := 18.0
var zip_span := 1.0
var zip_dest_label := ""
var zip_dest_kind := "pontoon"
var zip_dest_center := Vector3.ZERO
var zip_dest_half := Vector2(36.0, 36.0)
var zip_dest_floor_y := 1.05

var _avatar: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _scarf: Node3D
var _trolley: Node3D

func _ready() -> void:
	_build_avatar()
	visible = false

func _mat(col: Color, rough := 0.82, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _box(parent: Node3D, sz: Vector3, p: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = p
	parent.add_child(mi)
	return mi

func _build_avatar() -> void:
	_avatar = Node3D.new()
	add_child(_avatar)
	var jacket := _mat(Color("#6e4429"), 0.82)
	var pants := _mat(Color("#2d3942"), 0.86)
	var boots := _mat(Color("#2a1e16"), 0.85)
	var skin := _mat(Color("#e6bc96"), 0.78)
	var scarf_m := _mat(Palette.PARCHMENT, 0.88)
	var cap := _mat(Color("#473021"), 0.84)
	var brass := _mat(Palette.BRASS_BRIGHT, 0.35, 0.65)

	# Torso & flight jacket
	_box(_avatar, Vector3(0.56, 0.72, 0.32), Vector3(0, 1.12, 0), jacket)
	# Head, leather aviator helmet & brass goggles
	_box(_avatar, Vector3(0.36, 0.38, 0.36), Vector3(0, 1.68, 0), skin)
	_box(_avatar, Vector3(0.40, 0.24, 0.40), Vector3(0, 1.80, 0.02), cap)
	_box(_avatar, Vector3(0.38, 0.11, 0.08), Vector3(0, 1.72, -0.19), brass)
	# Trailing cream aviator scarf
	_scarf = Node3D.new()
	_scarf.position = Vector3(0.14, 1.46, 0.16)
	_avatar.add_child(_scarf)
	_box(_scarf, Vector3(0.16, 0.10, 0.78), Vector3(0, -0.06, 0.36), scarf_m)
	# Articulated limbs
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.15, 0.76, 0)
	_avatar.add_child(_leg_l)
	_box(_leg_l, Vector3(0.20, 0.56, 0.22), Vector3(0, -0.28, 0), pants)
	_box(_leg_l, Vector3(0.22, 0.24, 0.30), Vector3(0, -0.64, -0.04), boots)

	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.15, 0.76, 0)
	_avatar.add_child(_leg_r)
	_box(_leg_r, Vector3(0.20, 0.56, 0.22), Vector3(0, -0.28, 0), pants)
	_box(_leg_r, Vector3(0.22, 0.24, 0.30), Vector3(0, -0.64, -0.04), boots)

	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.37, 1.40, 0)
	_avatar.add_child(_arm_l)
	_box(_arm_l, Vector3(0.18, 0.62, 0.20), Vector3(0, -0.28, 0), jacket)

	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.37, 1.40, 0)
	_avatar.add_child(_arm_r)
	_box(_arm_r, Vector3(0.18, 0.62, 0.20), Vector3(0, -0.28, 0), jacket)

	# Overhead brass zip-line pulley trolley (shown only while riding a rigged cable)
	_trolley = Node3D.new()
	_trolley.position = Vector3(0, 2.05, 0)
	_trolley.visible = false
	_avatar.add_child(_trolley)
	_box(_trolley, Vector3(0.18, 0.55, 0.18), Vector3(0, -0.1, 0), brass)
	_box(_trolley, Vector3(0.95, 0.14, 0.14), Vector3(0, -0.35, 0), brass)
	_box(_trolley, Vector3(0.36, 0.36, 0.52), Vector3(0, 0.22, 0), _mat(Color("#2a2f36"), 0.55, 0.6))

func enter(spawn_pos: Vector3, start_yaw: float, kind: String, sname: String, center: Vector3, half: Vector2, deck_y: float, craft_pos: Vector3) -> void:
	active = true
	pos = Vector3(spawn_pos.x, deck_y, spawn_pos.z)
	yaw = start_yaw
	vy = 0.0
	grounded = true
	walk_phase = 0.0
	surface_kind = kind
	surface_name = sname
	bounds_center = center
	bounds_half = half
	floor_y = deck_y
	craft_ref_pos = craft_pos
	visible = true
	position = pos
	rotation.y = -yaw

func exit() -> void:
	active = false
	zip_active = false
	if _trolley != null:
		_trolley.visible = false
	visible = false

func start_zip(from_p: Vector3, to_p: Vector3, dest_label: String, dest_kind: String, dest_center: Vector3, dest_half: Vector2, dest_floor_y: float) -> void:
	zip_active = true
	zip_from = from_p
	zip_to = to_p
	zip_t = 0.0
	zip_span = maxf(4.0, from_p.distance_to(to_p))
	var drop := from_p.y - to_p.y
	zip_speed = clampf(18.0 + drop * 0.14, 15.0, 32.0) if drop > 2.0 else 16.5
	zip_dest_label = dest_label
	zip_dest_kind = dest_kind
	zip_dest_center = dest_center
	zip_dest_half = dest_half
	zip_dest_floor_y = dest_floor_y
	var d := to_p - from_p
	if Vector2(d.x, d.z).length() > 0.2:
		yaw = atan2(d.x, -d.z)
	if _trolley != null:
		_trolley.visible = true

func finish_zip() -> void:
	zip_active = false
	if _trolley != null:
		_trolley.visible = false
	surface_kind = zip_dest_kind
	surface_name = zip_dest_label
	bounds_center = zip_dest_center
	bounds_half = zip_dest_half
	floor_y = zip_dest_floor_y
	pos = Vector3(zip_dest_center.x, zip_dest_floor_y, zip_dest_center.z)
	vy = 0.0
	grounded = true
	position = pos
	rotation.y = -yaw

func near_craft() -> bool:
	return pos.distance_to(craft_ref_pos) <= 18.0

func tick(dt: float, move_fwd: float, move_turn: float, jump: bool, clock: float, carrier = null) -> void:
	if not active:
		return
	if zip_active:
		zip_t = minf(1.0, zip_t + (zip_speed / zip_span) * dt)
		var sag := minf(zip_span * 0.06, 8.0)
		var cable_pt := zip_from.lerp(zip_to, zip_t) - Vector3.UP * (4.0 * sag * zip_t * (1.0 - zip_t))
		pos = cable_pt - Vector3.UP * 2.15
		position = pos
		rotation.y = -yaw
		_arm_l.rotation.x = -2.55
		_arm_r.rotation.x = -2.55
		_leg_l.rotation.x = 0.35 + sin(clock * 8.0) * 0.12
		_leg_r.rotation.x = 0.55 - sin(clock * 8.0) * 0.12
		_scarf.rotation.x = 0.65 + sin(clock * 14.0) * 0.18
		_scarf.rotation.y = sin(clock * 11.0) * 0.25
		if zip_t >= 1.0:
			finish_zip()
		return
	# Follow moving 310 m carrier deck seamlessly!
	if surface_kind == "carrier" and carrier != null:
		pos = carrier.carry_point(pos)
		craft_ref_pos = carrier.carry_point(craft_ref_pos)
		yaw = wrapf(yaw + float(carrier.last_yaw_delta), -PI, PI)
		floor_y = carrier.deck_world_y()
	yaw = wrapf(yaw + move_turn * dt * 2.1, -PI, PI)
	var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
	var walk_speed := 7.8
	var moving := absf(move_fwd) > 0.05
	pos += fwd * move_fwd * walk_speed * dt

	# Keep aviator safely within walkable pontoon/platform/carrier deck bounds
	if surface_kind == "carrier" and carrier != null:
		var lp: Vector3 = carrier.world_to_local(pos)
		lp.x = clampf(lp.x, -15.5, 19.0)
		lp.z = clampf(lp.z, -84.0, 84.0)
		pos = carrier.local_to_world(Vector3(lp.x, lp.y, lp.z))
	else:
		pos.x = clampf(pos.x, bounds_center.x - bounds_half.x, bounds_center.x + bounds_half.x)
		pos.z = clampf(pos.z, bounds_center.z - bounds_half.y, bounds_center.z + bounds_half.y)

	if jump and grounded:
		vy = 6.2
		grounded = false
	var target_floor := floor_y
	if surface_name == "Sunbreak Wooden Pontoon Village":
		target_floor = LivingHarbour.walkable_floor_y(pos, floor_y)
	elif surface_name == "Blackwater Subterranean Cave Airbase":
		var cf := SmugglerRun.walkable_cave_floor_y(pos, floor_y)
		if cf > 0.0:
			target_floor = cf
	vy -= 18.0 * dt
	pos.y += vy * dt
	if grounded and target_floor > pos.y and (target_floor - pos.y) <= 1.25:
		# Smoothly climb exterior timber stairs up to The Bent Prop's 2nd-story lantern deck!
		pos.y = target_floor
		vy = 0.0
	elif pos.y <= target_floor:
		pos.y = target_floor
		vy = 0.0
		grounded = true

	# Animate walking stride & wind-blown aviator scarf
	if moving and grounded:
		walk_phase += dt * 10.5
	else:
		walk_phase = move_toward(walk_phase, 0.0, dt * 8.0)
	var swing := sin(walk_phase) * (0.58 if moving else 0.0)
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	_arm_l.rotation.x = -swing * 0.75
	_arm_r.rotation.x = swing * 0.75
	_scarf.rotation.x = 0.18 + sin(clock * 7.0) * 0.16 + (0.28 if moving else 0.0)
	_scarf.rotation.y = sin(clock * 5.2) * 0.22

	position = pos
	rotation.y = -yaw
