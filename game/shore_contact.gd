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
var midwing := SphereShape3D.new()
var tender_hull := CapsuleShape3D.new()
var tender_tip := SphereShape3D.new()
var floatpod := SphereShape3D.new()
var keel_probe := SphereShape3D.new()
var boat_sphere := SphereShape3D.new()
var swim_sphere := SphereShape3D.new()
var foot_capsule := CapsuleShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()

func _init(lagoon: World3D) -> void:
	world = lagoon
	hull.radius = 0.86
	hull.height = 5.95
	wingtip.radius = 0.71
	midwing.radius = 0.48
	floatpod.radius = 0.67
	keel_probe.radius = 0.52
	tender_hull.radius = 8.9
	tender_hull.height = 78.0
	tender_tip.radius = 3.3
	boat_sphere.radius = 1.12
	swim_sphere.radius = 0.52
	foot_capsule.radius = 0.38
	foot_capsule.height = 1.32
	query.collision_mask = AIRCRAFT_SOLIDS
	query.margin = MARGIN

func set_airframe_scale(value: float) -> void:
	if value == airframe_scale:
		return
	airframe_scale = value
	hull.radius = 0.86 * value
	hull.height = 5.95 * value
	wingtip.radius = 0.71 * value
	midwing.radius = 0.48 * value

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
		if from.y <= 35.0:
			var mid_span: float = 2.9 * sign_x * airframe_scale
			var mid_pose := Transform3D(Basis.IDENTITY, from + previous_right * mid_span + Vector3.UP * 0.68)
			var mid_hit := sweep(midwing, mid_pose, motion + (right - previous_right) * mid_span)
			if not mid_hit.is_empty() and (contact.is_empty() or mid_hit["fraction"] < contact["fraction"]):
				contact = mid_hit
	# When afloat on water, check submerged bow hull keel against beaches, reefs, and low dock fenders
	if from.y <= 1.55:
		var fwd := Vector3(sin(previous_yaw), 0.0, -cos(previous_yaw))
		keel_probe.radius = 0.56
		var k_pose := Transform3D(Basis.IDENTITY, from + fwd * 2.3 + Vector3(0.0, -0.52, 0.0))
		var k_hit := sweep(keel_probe, k_pose, motion, SOLIDS)
		if not k_hit.is_empty() and (contact.is_empty() or k_hit["fraction"] < contact["fraction"]):
			contact = k_hit
	return contact

func _rest_depenetration(shape: Shape3D, pose: Transform3D, layer := SOLIDS) -> Vector3:
	if world == null:
		return Vector3.ZERO
	query.shape = shape
	query.transform = pose
	query.motion = Vector3.ZERO
	query.collision_mask = layer
	query.margin = MARGIN
	var info := world.direct_space_state.get_rest_info(query)
	if info.is_empty():
		return Vector3.ZERO
	var n: Vector3 = info.get("normal", Vector3.ZERO)
	n.y = 0.0
	if n.length_squared() < 0.0001:
		return Vector3.ZERO
	return n.normalized()

## Horizontal multi-sphere sweep + depenetration + tangent slide for the Harbour Skiff hull.
## Returns {"hit": bool, "pos": Vector3, "normal": Vector3, "fraction": float}.
func boat_motion(from: Vector3, motion: Vector3, yaw := 0.0, radius := 0.86, half_len := 1.32, hull_y := 0.45) -> Dictionary:
	if world == null:
		return {"hit": false, "pos": from + motion, "normal": Vector3.ZERO, "fraction": 1.0}
	boat_sphere.radius = radius
	var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
	var offsets := [Vector3.ZERO, fwd * half_len, -fwd * half_len]
	var cur := Vector3(from.x, 0.0, from.z)
	var rem := Vector3(motion.x, 0.0, motion.z)
	var depen_hit := false
	var depen_n := Vector3.ZERO
	# Fast path: sweep 3 hull spheres first; only pay get_rest_info depenetration when stationary or initially overlapping!
	var best_frac := 1.0
	var best_n := Vector3.ZERO
	var sweep_hit := false
	if rem.length() >= 0.0005:
		for off in offsets:
			var h := sweep(boat_sphere, Transform3D(Basis.IDENTITY, Vector3(cur.x + off.x, hull_y, cur.z + off.z)), rem, SOLIDS)
			if not h.is_empty() and float(h["fraction"]) < best_frac:
				best_frac = float(h["fraction"])
				best_n = h["normal"] as Vector3
				sweep_hit = true
		if not sweep_hit:
			return {"hit": false, "pos": Vector3(cur.x + rem.x, from.y, cur.z + rem.z), "normal": Vector3.ZERO, "fraction": 1.0}
	# Gentle depenetration only if stationary or starting overlapped (fraction <= 0.002)
	if rem.length() < 0.0005 or best_frac <= 0.002:
		for _pass in 2:
			var push_sum := Vector3.ZERO
			for off in offsets:
				var p_n := _rest_depenetration(boat_sphere, Transform3D(Basis.IDENTITY, Vector3(cur.x + off.x, hull_y, cur.z + off.z)), SOLIDS)
				if p_n != Vector3.ZERO:
					push_sum += p_n
			if push_sum.length_squared() < 0.0001:
				break
			depen_hit = true
			depen_n = push_sum.normalized()
			cur += depen_n * 0.14
		if rem.length() < 0.0005:
			return {"hit": depen_hit, "pos": Vector3(cur.x, from.y, cur.z), "normal": depen_n, "fraction": 0.0 if depen_hit else 1.0}
		if depen_hit:
			best_frac = 1.0
			best_n = depen_n
			sweep_hit = false
			for off in offsets:
				var h2 := sweep(boat_sphere, Transform3D(Basis.IDENTITY, Vector3(cur.x + off.x, hull_y, cur.z + off.z)), rem, SOLIDS)
				if not h2.is_empty() and float(h2["fraction"]) < best_frac:
					best_frac = float(h2["fraction"])
					best_n = h2["normal"] as Vector3
					sweep_hit = true
			if not sweep_hit:
				return {"hit": true, "pos": Vector3(cur.x + rem.x, from.y, cur.z + rem.z), "normal": depen_n, "fraction": 1.0}
	var hn := Vector3(best_n.x, 0.0, best_n.z)
	if hn.length_squared() > 0.0001:
		hn = hn.normalized()
	else:
		hn = -rem.normalized()
	cur += rem * best_frac + hn * 0.03
	# Slide remaining tangential travel cleanly along curved shorelines & dock edges
	var leftover := rem * maxf(0.0, 1.0 - best_frac)
	var slide := leftover - hn * leftover.dot(hn)
	if slide.length() > 0.001:
		var s_frac := 1.0
		for off in offsets:
			var sh := sweep(boat_sphere, Transform3D(Basis.IDENTITY, Vector3(cur.x + off.x, hull_y, cur.z + off.z)), slide, SOLIDS)
			if not sh.is_empty():
				s_frac = minf(s_frac, float(sh["fraction"]))
		cur += slide * s_frac
	return {"hit": true, "pos": Vector3(cur.x, from.y, cur.z), "normal": hn, "fraction": best_frac}

## Horizontal dual-depth sweep + depenetration + slide for a swimming aviator.
## Blocks steep walls (wharves, pilings, docks, barges, cliffs: |n.y| < 0.58) while letting swimmers
## glide smoothly up gentle sloping sandy beaches into shallow wading!
func swim_motion(from: Vector3, motion: Vector3, radius := 0.46) -> Dictionary:
	if world == null:
		return {"hit": false, "pos": from + motion, "normal": Vector3.ZERO, "fraction": 1.0}
	swim_sphere.radius = radius
	var cur := Vector3(from.x, 0.0, from.z)
	var heights := [0.42, -0.04]
	var rem := Vector3(motion.x, 0.0, motion.z)
	var depen_hit := false
	var depen_n := Vector3.ZERO
	var best_frac := 1.0
	var best_n := Vector3.ZERO
	var sweep_hit := false
	if rem.length() >= 0.0005:
		for hy in heights:
			var h := sweep(swim_sphere, Transform3D(Basis.IDENTITY, Vector3(cur.x, float(hy), cur.z)), rem, SOLIDS)
			if not h.is_empty() and absf((h["normal"] as Vector3).y) < 0.58 and float(h["fraction"]) < best_frac:
				best_frac = float(h["fraction"])
				best_n = h["normal"] as Vector3
				sweep_hit = true
		if not sweep_hit:
			return {"hit": false, "pos": Vector3(cur.x + rem.x, from.y, cur.z + rem.z), "normal": Vector3.ZERO, "fraction": 1.0}
	if rem.length() < 0.0005 or best_frac <= 0.002:
		for _pass in 2:
			var push_sum := Vector3.ZERO
			for hy in heights:
				query.shape = swim_sphere
				query.transform = Transform3D(Basis.IDENTITY, Vector3(cur.x, float(hy), cur.z))
				query.motion = Vector3.ZERO
				query.collision_mask = SOLIDS
				query.margin = MARGIN
				var rinfo := world.direct_space_state.get_rest_info(query)
				if not rinfo.is_empty():
					var rn: Vector3 = rinfo.get("normal", Vector3.ZERO)
					if absf(rn.y) < 0.58:
						rn.y = 0.0
						if rn.length_squared() > 0.0001:
							push_sum += rn.normalized()
			if push_sum.length_squared() < 0.0001:
				break
			depen_hit = true
			depen_n = push_sum.normalized()
			cur += depen_n * 0.12
		if rem.length() < 0.0005:
			return {"hit": depen_hit, "pos": Vector3(cur.x, from.y, cur.z), "normal": depen_n, "fraction": 0.0 if depen_hit else 1.0}
		if depen_hit:
			best_frac = 1.0
			best_n = depen_n
			sweep_hit = false
			for hy in heights:
				var h2 := sweep(swim_sphere, Transform3D(Basis.IDENTITY, Vector3(cur.x, float(hy), cur.z)), rem, SOLIDS)
				if not h2.is_empty() and absf((h2["normal"] as Vector3).y) < 0.58 and float(h2["fraction"]) < best_frac:
					best_frac = float(h2["fraction"])
					best_n = h2["normal"] as Vector3
					sweep_hit = true
			if not sweep_hit:
				return {"hit": true, "pos": Vector3(cur.x + rem.x, from.y, cur.z + rem.z), "normal": depen_n, "fraction": 1.0}
	var hn := Vector3(best_n.x, 0.0, best_n.z)
	if hn.length_squared() > 0.0001:
		hn = hn.normalized()
	else:
		hn = -rem.normalized()
	cur += rem * best_frac + hn * 0.025
	var leftover := rem * maxf(0.0, 1.0 - best_frac)
	var slide := leftover - hn * leftover.dot(hn)
	if slide.length() > 0.001:
		var s_frac := 1.0
		for hy in heights:
			var sh := sweep(swim_sphere, Transform3D(Basis.IDENTITY, Vector3(cur.x, float(hy), cur.z)), slide, SOLIDS)
			if not sh.is_empty() and absf((sh["normal"] as Vector3).y) < 0.58:
				s_frac = minf(s_frac, float(sh["fraction"]))
		cur += slide * s_frac
	return {"hit": true, "pos": Vector3(cur.x, from.y, cur.z), "normal": hn, "fraction": best_frac}

## Smooth horizontal obstacle wall-sliding for on-foot walking.
## Sweeps torso capsule (bottom at floor_y + 0.42 m so sub-deck colliders, slopes & stairs never snag)
## against ALL solids (terrain + buildings/piers/pylons/ruins) and only blocks steep walls (|n.y| < 0.50).
func foot_obstacle_slide(from: Vector3, to: Vector3, floor_y: float, radius := 0.36) -> Vector3:
	if world == null:
		return to
	var delta := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if delta.length() < 0.0005:
		return to
	foot_capsule.radius = radius
	var body_y := floor_y + 1.08
	var h := sweep(foot_capsule, Transform3D(Basis.IDENTITY, Vector3(from.x, body_y, from.z)), delta, SOLIDS)
	if h.is_empty():
		return to
	var n: Vector3 = h["normal"]
	if absf(n.y) >= 0.50:
		return to
	var hn := Vector3(n.x, 0.0, n.z)
	if hn.length_squared() < 0.0001:
		return Vector3(from.x, to.y, from.z)
	hn = hn.normalized()
	var frac := float(h["fraction"])
	var pos_xz := Vector3(from.x, 0.0, from.z) + delta * frac + hn * 0.02
	var leftover := delta * maxf(0.0, 1.0 - frac)
	var slide := leftover - hn * leftover.dot(hn)
	if slide.length() > 0.001:
		var sh := sweep(foot_capsule, Transform3D(Basis.IDENTITY, Vector3(pos_xz.x, body_y, pos_xz.z)), slide, SOLIDS)
		if sh.is_empty() or absf((sh["normal"] as Vector3).y) >= 0.50:
			pos_xz += slide
		else:
			pos_xz += slide * float(sh["fraction"])
	return Vector3(pos_xz.x, to.y, pos_xz.z)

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
