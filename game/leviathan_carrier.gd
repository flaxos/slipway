extends RefCounted
## Milestone R3 · Colossal 310 m Landable Moving Carrier Airship (CSS Sovereign Dawn).
## Cruises a grand circuit across all 4 regions with a real flat 176 x 32 m dorsal flight deck
## supporting moving-deck ON RUNWAY landings, arrestor braking, carrier helm piloting, and on-foot walks.

const DECK_OFFSET_Y := 24.0
const DECK_HALF_LEN := 88.0   # 176 m runway length along carrier local -Z/+Z
const DECK_HALF_WID := 16.5   # 33 m flight deck width along carrier local -X/+X
const WORKSHOP_LOCAL := Vector3(12.2, DECK_OFFSET_Y, 22.0)  # Starboard deck Sky-Workshop (runway x in [-16, +8.3] 100% clear!)
const CRUISE_SPEED := 14.0    # ~50 km/h stately sky-carrier cruise (easy to match & land on!)
const QUALIFICATION_PAY := 180

const ROUTE_WAYPOINTS := [
	Vector3(520.0, 265.0, -780.0),      # Over Sunbreak Shoals / north of Wren's
	Vector3(2450.0, 275.0, -760.0),     # Passing Caldera Hot Springs & Solstice Balloon Hub
	Vector3(480.0, 310.0, -3750.0),     # High above Cloud-Deck Citadel sea of clouds!
	Vector3(-2350.0, 265.0, -1120.0),   # Skirting Red-Arch Pirate Reef
]

var pos := Vector3(520.0, 265.0, -780.0)
var yaw := 1.48   # heading east toward Caldera Hot Springs
var speed := CRUISE_SPEED
var throttle := 0.55
var target_alt := 265.0
var route_index := 1
var helm_active := false
var plane_parked := false
var parked_local := Vector3(0.0, DECK_OFFSET_Y + 1.05, 18.0)
var parked_local_yaw := 0.0
var qualified := false
var landings_count := 0
var total_earned := 0

var last_move_delta := Vector3.ZERO
var last_yaw_delta := 0.0
var external_control := false

func forward() -> Vector3:
	return Vector3(sin(yaw), 0.0, -cos(yaw))

func right() -> Vector3:
	return Vector3(cos(yaw), 0.0, sin(yaw))

func world_to_local(world_pos: Vector3) -> Vector3:
	var rel := world_pos - pos
	var r := right()
	var f := forward()
	# Local X = starboard (+right), Local Y = up, Local Z = aft (-forward, so bow is -Z)
	return Vector3(rel.dot(r), rel.y, -rel.dot(f))

func local_to_world(local_pos: Vector3) -> Vector3:
	return pos + right() * local_pos.x + Vector3.UP * local_pos.y - forward() * local_pos.z

func velocity() -> Vector3:
	return forward() * speed

func deck_world_y() -> float:
	return pos.y + DECK_OFFSET_Y

## Checks whether a world position is over the carrier's 176 x 32 m moving flight deck.
func deck_height_at(world_pos: Vector3) -> float:
	var lp := world_to_local(world_pos)
	if absf(lp.x) <= DECK_HALF_WID and absf(lp.z) <= DECK_HALF_LEN and lp.y >= DECK_OFFSET_Y - 4.0 and lp.y <= DECK_OFFSET_Y + 26.0:
		return deck_world_y()
	return -1000.0

func is_on_deck(world_pos: Vector3) -> bool:
	var lp := world_to_local(world_pos)
	return absf(lp.x) <= DECK_HALF_WID + 2.0 and absf(lp.z) <= DECK_HALF_LEN + 2.0 and absf(lp.y - DECK_OFFSET_Y) <= 5.5

func walkable_on_deck(world_pos: Vector3) -> bool:
	if not is_on_deck(world_pos):
		return false
	var lp := world_to_local(world_pos)
	# Exclude the solid starboard Sky-Workshop cabin interior (open deck bay stays walkable up to x = +9.4!)
	if lp.x > 9.5 and absf(lp.z - WORKSHOP_LOCAL.z) < 4.5:
		return false
	return true

func workshop_world_pos() -> Vector3:
	return local_to_world(WORKSHOP_LOCAL)

func near_deck_workshop(world_pos: Vector3, reach := 9.5) -> bool:
	if not is_on_deck(world_pos):
		return false
	var lp := world_to_local(world_pos)
	return Vector2(lp.x - WORKSHOP_LOCAL.x, lp.z - WORKSHOP_LOCAL.z).length() <= reach

func record_touchdown() -> Dictionary:
	landings_count += 1
	if not qualified:
		qualified = true
		total_earned += QUALIFICATION_PAY
		return {
			"first": true,
			"pay": QUALIFICATION_PAY,
			"message": "Mara: Arrestor hooks caught! First moving-deck landing aboard 310 m carrier CSS Sovereign Dawn (+%d scrip)! Press [E] to walk the deck or [H] to take the carrier helm." % QUALIFICATION_PAY,
		}
	return {
		"first": false,
		"pay": 0,
		"message": "Deck Crew: Secured aboard CSS Sovereign Dawn (%d m alt). Press [E] to step out on foot or [H] to take the helm." % roundi(deck_world_y()),
	}

func tick(dt: float, helm_power := 0.0, helm_alt := 0.0, helm_turn := 0.0) -> void:
	var prev_pos := pos
	var prev_yaw := yaw
	if helm_active:
		throttle = clampf(throttle + helm_power * dt * 0.55, -0.35, 1.0)
		speed = move_toward(speed, throttle * 26.0, dt * 6.5)
		yaw = wrapf(yaw + helm_turn * dt * 0.28, -PI, PI)
		target_alt = clampf(target_alt + helm_alt * dt * 28.0, 160.0, 450.0)
		pos += forward() * speed * dt
		pos.y = move_toward(pos.y, target_alt, dt * 14.0)
	elif external_control:
		speed = 0.0
	else:
		# Smooth autopilot circuit across all 4 grand regions!
		var wp: Vector3 = ROUTE_WAYPOINTS[route_index % ROUTE_WAYPOINTS.size()]
		var to_wp := wp - pos
		var flat := Vector2(to_wp.x, to_wp.z)
		if flat.length() < 260.0:
			route_index = (route_index + 1) % ROUTE_WAYPOINTS.size()
			wp = ROUTE_WAYPOINTS[route_index]
			to_wp = wp - pos
		var desired_yaw := atan2(to_wp.x, -to_wp.z)
		var diff := wrapf(desired_yaw - yaw, -PI, PI)
		yaw = wrapf(yaw + clampf(diff, -0.14 * dt, 0.14 * dt), -PI, PI)
		speed = move_toward(speed, CRUISE_SPEED, dt * 4.0)
		target_alt = wp.y
		pos += forward() * speed * dt
		pos.y = move_toward(pos.y, target_alt, dt * 8.0)
	last_move_delta = pos - prev_pos
	last_yaw_delta = wrapf(yaw - prev_yaw, -PI, PI)

## Transforms a parked/riding world point cleanly along with the moving, turning 310 m carrier deck!
func carry_point(world_pos: Vector3) -> Vector3:
	if absf(last_yaw_delta) < 0.00001:
		return world_pos + last_move_delta
	var prev_pos := pos - last_move_delta
	var rel := world_pos - prev_pos
	var c := cos(-last_yaw_delta)
	var s := sin(-last_yaw_delta)
	var rotated := Vector3(rel.x * c - rel.z * s, rel.y, rel.x * s + rel.z * c)
	return pos + rotated

func record() -> Dictionary:
	return {
		"pos": [pos.x, pos.y, pos.z],
		"yaw": yaw,
		"speed": speed,
		"route_index": route_index,
		"qualified": qualified,
		"landings_count": landings_count,
		"total_earned": total_earned,
	}

func restore(data: Dictionary) -> bool:
	pos = Vector3(520.0, 265.0, -780.0)
	yaw = 1.48
	speed = CRUISE_SPEED
	throttle = 0.55
	target_alt = 265.0
	route_index = 1
	helm_active = false
	plane_parked = false
	qualified = false
	landings_count = 0
	total_earned = 0
	if data.is_empty():
		return true
	var p = data.get("pos")
	if not (p is Array) or p.size() != 3:
		return false
	pos = Vector3(float(p[0]), clampf(float(p[1]), 2.0, 500.0), float(p[2]))
	yaw = wrapf(float(data.get("yaw", 1.48)), -PI, PI)
	speed = clampf(float(data.get("speed", CRUISE_SPEED)), -10.0, 30.0)
	target_alt = pos.y
	route_index = posmod(int(data.get("route_index", 1)), ROUTE_WAYPOINTS.size())
	qualified = bool(data.get("qualified", false))
	landings_count = int(data.get("landings_count", 0))
	total_earned = int(data.get("total_earned", 0))
	if landings_count < 0 or total_earned < 0:
		return false
	if total_earned != (QUALIFICATION_PAY if qualified else 0):
		return false
	return true
