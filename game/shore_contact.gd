extends RefCounted
## Query-only hull and wing sweeps for the custom aircraft update.
const LAYER := 1 << 4
const TERRAIN := 1 << 5
const AIRSHIP := 1 << 6
const SOLIDS := LAYER | TERRAIN
const AIRCRAFT_SOLIDS := SOLIDS | AIRSHIP
const HULL_HEIGHT := 0.38
const MARGIN := 0.04
var world: World3D
var airframe_scale := 1.0
var hull := CapsuleShape3D.new()
var wingtip := SphereShape3D.new()
var tender_hull := CapsuleShape3D.new()
var tender_tip := SphereShape3D.new()
var floatpod := SphereShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()

func _init(lagoon: World3D) -> void:
	world = lagoon
	hull.radius = 0.86
	hull.height = 5.95
	wingtip.radius = 0.71
	floatpod.radius = 0.67
	tender_hull.radius = 8.9
	tender_hull.height = 78.0
	tender_tip.radius = 3.3
	query.collision_mask = AIRCRAFT_SOLIDS
	query.margin = MARGIN

func set_airframe_scale(value: float) -> void:
	if value == airframe_scale:
		return
	airframe_scale = value
	hull.radius = 0.86 * value
	hull.height = 5.95 * value
	wingtip.radius = 0.71 * value

static func solid(parent: Node3D, shape: Shape3D, local_position: Vector3, layer := LAYER) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	body.position = local_position
	var proxy := CollisionShape3D.new()
	proxy.shape = shape
	body.add_child(proxy)
	parent.add_child(body, true)
	return body

static func mark_box(visual: MeshInstance3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = (visual.mesh as BoxMesh).size
	solid(visual, shape, Vector3.ZERO)

static func mark_rock(visual: MeshInstance3D, sides: int, top: float, bottom: float, height: float) -> void:
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for i in sides:
		var angle := TAU * float(i) / sides
		var radial := Vector3(cos(angle), 0, sin(angle))
		points.append(radial * top + Vector3.UP * height * 0.5)
		points.append(radial * bottom - Vector3.UP * height * 0.5)
	shape.points = points
	solid(visual, shape, Vector3.ZERO)

func aircraft_motion(from: Vector3, motion: Vector3, yaw: float, previous_yaw: float) -> Dictionary:
	var right := Vector3(cos(yaw), 0, sin(yaw))
	var previous_right := Vector3(cos(previous_yaw), 0, sin(previous_yaw))
	var fuselage := Basis(Vector3.UP, -previous_yaw) * Basis(Vector3.RIGHT, PI / 2.0)
	var contact := sweep(hull, Transform3D(fuselage, from + Vector3.UP * HULL_HEIGHT), motion)
	for sign_x in [-1.0, 1.0]:
		var span: float = 5.8 * sign_x * airframe_scale
		var wing := Transform3D(Basis.IDENTITY, from + previous_right * span + Vector3.UP * 0.72)
		var tip := sweep(wingtip, wing, motion + (right - previous_right) * span)
		if not tip.is_empty() and (contact.is_empty() or tip["fraction"] < contact["fraction"]):
			contact = tip
	return contact

func tender_motion(from: Vector3, motion: Vector3, yaw: float, previous_yaw: float) -> Dictionary:
	var direction := Vector3(sin(yaw), 0, -cos(yaw))
	var previous := Vector3(sin(previous_yaw), 0, -cos(previous_yaw))
	var fuselage := Basis(Vector3.UP, -previous_yaw) * Basis(Vector3.RIGHT, PI / 2.0)
	var contact := sweep(tender_hull, Transform3D(fuselage, from), motion, SOLIDS)
	for tip in [-40.0, 40.0]:
		var end := Transform3D(Basis.IDENTITY, from + previous * tip)
		var hit := sweep(tender_tip, end, motion + (direction - previous) * tip, SOLIDS)
		if not hit.is_empty() and (contact.is_empty() or hit["fraction"] < contact["fraction"]):
			contact = hit
	var gondola := Transform3D(fuselage, from + Vector3.DOWN * 11.2)
	var cabin_hit := sweep(tender_tip, gondola, motion, SOLIDS)
	if not cabin_hit.is_empty() and (contact.is_empty() or cabin_hit["fraction"] < contact["fraction"]):
		contact = cabin_hit
	return contact

func camera_clear(from: Vector3, to: Vector3) -> Vector3:
	var hit := trace(from, to)
	if hit.is_empty():
		return to
	var point: Vector3 = hit["position"]
	return point.move_toward(from, 0.65)

func trace(from: Vector3, to: Vector3, layer := SOLIDS) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, to, layer)
	ray.hit_back_faces = true
	return world.direct_space_state.intersect_ray(ray)

func tether_clear(plane_pos: Vector3, pod_pos: Vector3) -> bool:
	return trace(plane_pos + Vector3.UP * 0.36, pod_pos + Vector3.UP * 0.36).is_empty()

func under_terrain(pos: Vector3) -> bool:
	# Legacy poses can be wholly inside the closed side of a concave island.
	# The shoreline has one ground surface along vertical rays.
	return not trace(pos + Vector3.UP * 250.0, pos, TERRAIN).is_empty()

func pod_clear(from: Vector3, to: Vector3) -> bool:
	return sweep(floatpod, Transform3D(Basis.IDENTITY, from), to - from).is_empty()

func inside_shore(pos: Vector3, yaw: float) -> bool:
	var right := Vector3(cos(yaw), 0, sin(yaw))
	var fuselage := Basis(Vector3.UP, -yaw) * Basis(Vector3.RIGHT, PI / 2.0)
	if under_terrain(pos) or overlaps(hull, Transform3D(fuselage, pos + Vector3.UP * HULL_HEIGHT)):
		return true
	for sign_x in [-1.0, 1.0]:
		if overlaps(wingtip, Transform3D(Basis.IDENTITY, pos + right * (5.8 * sign_x * airframe_scale) + Vector3.UP * 0.72)):
			return true
	return false

func pod_inside_shore(pos: Vector3) -> bool:
	return under_terrain(pos) or overlaps(floatpod, Transform3D(Basis.IDENTITY, pos))

func overlaps(shape: Shape3D, pose: Transform3D) -> bool:
	query.shape = shape
	query.transform = pose
	query.motion = Vector3.ZERO
	query.collision_mask = AIRCRAFT_SOLIDS
	return not world.direct_space_state.intersect_shape(query, 1).is_empty()

func sweep(shape: Shape3D, pose: Transform3D, motion: Vector3, layer := AIRCRAFT_SOLIDS) -> Dictionary:
	var travel := motion.length()
	if travel < 0.0001:
		return {}
	query.shape = shape
	query.transform = pose
	query.collision_mask = layer
	query.motion = motion
	query.margin = MARGIN
	var space := world.direct_space_state
	var fractions := space.cast_motion(query)
	if fractions.size() != 2 or fractions[0] >= 1.0:
		return {}
	var direction := motion / travel
	query.motion = Vector3.ZERO
	query.margin = MARGIN + 0.10
	query.transform = Transform3D(pose.basis, pose.origin + motion * fractions[1] + direction * 0.08)
	var hit := space.get_rest_info(query)
	query.margin = MARGIN
	var normal: Vector3 = hit.get("normal", -direction)
	# Give glancing contact a small separation to prevent the next step
	# spending its whole sweep sitting on the same face.
	return {"fraction": maxf(0.0, fractions[0] - 0.018 / travel), "normal": normal}
