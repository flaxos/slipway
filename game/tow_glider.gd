extends RefCounted
## Phase L4 · Multi-Body Glider-Barge Tows.
## Authoritative persisted state owned by Career ("tow_glider" v2 block).
## An unpowered 14 m twin-boom cargo glider lags behind the aircraft on a 46 m cable,
## swings wide on turns, builds real tension under hard yanks (snapping after 1.2 s at 98%),
## and flares autonomously onto hilltop/sky-hub runways once released [G]!

const Biomes = preload("res://game/biomes.gd")

const CABLE_LEN := 46.0
const BULLSEYE_RADIUS := 35.0
const SNAP_LIMIT := 0.98
const SNAP_HOLD_SEC := 1.2
const REHOOK_RADIUS := 42.0

const CONTRACTS := [
	{
		"id": "kiln_airfield_glider",
		"name": "Kiln Crown Glider Freight",
		"target": Vector3(1210.0, 112.3, -530.0),
		"half": Vector2(82.0, 28.0),
		"pay": 220,
		"bullseye_bonus": 45,
		"speaker": "ada",
		"accept_line": "Ada: Glider-Barge hitched! Swing wide on approach to Kiln Crown Airfield and pop [G] on final to flare her into the chalk zone.",
		"deliver_line": "Ada: Textbook release — skids kissed the chalk!",
	},
	{
		"id": "solstice_glider",
		"name": "Solstice Thermal Glider Delivery",
		"target": Biomes.SOLSTICE_HUB,
		"half": Vector2(65.0, 24.0),
		"pay": 260,
		"bullseye_bonus": 50,
		"speaker": "ada",
		"accept_line": "Ada: Cargo glider's on your tail! Climb past 295 m and release [G] onto Solstice Balloon Sky-Hub.",
		"deliver_line": "Ada: Smooth as silk on the Solstice deck!",
	},
	{
		"id": "highspire_glider",
		"name": "Highspire Cloud-Deck Glider",
		"target": Biomes.HIGHSPIRE_CITADEL,
		"half": Vector2(68.0, 24.0),
		"pay": 310,
		"bullseye_bonus": 60,
		"speaker": "wren",
		"accept_line": "Wren: Highspire's waiting above the clouds! Keep tension low on the climb and release [G] over the brass deck.",
		"deliver_line": "Wren: Bullseye above the cloud sea — Highspire salutes you!",
	},
]

const VALID_STAGES := ["idle", "towed", "gliding", "adrift"]

var active_id := ""
var stage := "idle"
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var roll := 0.0
var pitch := 0.0
var tension := 0.0
var _snap_timer := 0.0

var completed: Array[String] = []
var bullseyes: Array[String] = []
var total_earned := 0

static func contract_spec(cid: String) -> Dictionary:
	for c in CONTRACTS:
		if str(c["id"]) == cid:
			return c
	return {}

func next_contract() -> Dictionary:
	for c in CONTRACTS:
		if not (str(c["id"]) in completed):
			return c
	for c in CONTRACTS:
		if not (str(c["id"]) in bullseyes):
			return c
	return CONTRACTS[0]

func active_spec() -> Dictionary:
	return contract_spec(active_id)

func is_active() -> bool:
	return stage != "idle" and not active_id.is_empty()

func is_towing() -> bool:
	return stage == "towed"

func is_gliding() -> bool:
	return stage == "gliding"

func is_adrift() -> bool:
	return stage == "adrift"

func accept(cid: String, craft_pos: Vector3, craft_yaw: float) -> Dictionary:
	var spec := contract_spec(cid)
	if spec.is_empty():
		return {"ok": false, "message": "Unknown glider-barge contract."}
	var fwd := Vector3(sin(craft_yaw), 0.0, -cos(craft_yaw))
	active_id = cid
	stage = "towed"
	pos = craft_pos - fwd * 28.0
	if pos.y < 0.9:
		pos.y = 0.9
	vel = Vector3.ZERO
	yaw = craft_yaw
	roll = 0.0
	pitch = 0.0
	tension = 0.0
	_snap_timer = 0.0
	return {"ok": true, "spec": spec, "message": str(spec["accept_line"])}

func rehook(craft_pos: Vector3, craft_yaw: float) -> Dictionary:
	if stage != "adrift":
		return {"ok": false}
	var hd := Vector2(craft_pos.x - pos.x, craft_pos.z - pos.z).length()
	if hd > REHOOK_RADIUS:
		return {"ok": false, "message": "Fly closer to the adrift glider (%.0f m / %.0f m)." % [hd, REHOOK_RADIUS]}
	stage = "towed"
	yaw = craft_yaw
	tension = 0.0
	_snap_timer = 0.0
	return {"ok": true, "message": "Re-hooked the Glider-Barge! Resume climb gently to keep tension down."}

func release() -> Dictionary:
	if stage != "towed":
		return {"ok": false}
	tension = 0.0
	_snap_timer = 0.0
	if pos.y > 4.0:
		stage = "gliding"
		if vel.length() < 18.0:
			var fwd := Vector3(sin(yaw), 0.0, -cos(yaw))
			vel = fwd * 22.0 + Vector3(0.0, -1.6, 0.0)
		return {"ok": true, "gliding": true, "message": "Released Glider-Barge! Watching autonomous flare landing..."}
	stage = "adrift"
	pos.y = 0.9
	vel = Vector3.ZERO
	return {"ok": true, "gliding": false, "message": "Released Glider-Barge afloat — press [F] nearby to re-hook."}

func cancel() -> void:
	active_id = ""
	stage = "idle"
	vel = Vector3.ZERO
	tension = 0.0
	_snap_timer = 0.0

func tow_drag_force(craft_speed: float) -> float:
	if stage != "towed":
		return 0.0
	return craft_speed * (0.045 + 0.14 * tension)

func tick(dt: float, craft_pos: Vector3, craft_vel: Vector3, craft_yaw: float, craft_wet: bool, wind: Vector3) -> Dictionary:
	if not is_active():
		return {}
	var spec := active_spec()
	if spec.is_empty():
		cancel()
		return {}

	if stage == "towed":
		var to_craft := craft_pos - pos
		var dist := to_craft.length()
		var dir := to_craft / maxf(0.01, dist)
		if dist > CABLE_LEN:
			var stretch := dist - CABLE_LEN
			tension = clampf(stretch / 22.0, 0.0, 1.0)
			# Spring-damper pull along the cable plus light trailing follow
			var pull := dir * (stretch * 14.0)
			vel += (pull + wind * 0.45) * dt
			vel = vel.lerp(craft_vel * 0.98 + dir * minf(stretch * 0.9, 18.0), minf(1.0, dt * 2.8))
		else:
			tension = maxf(0.0, tension - dt * 1.4)
			# Loose line: glider lags behind, drifts lightly in crosswind
			vel = vel.lerp(craft_vel * 0.90 + wind * 0.65, minf(1.0, dt * 1.6))
		# Soft ceiling/floor alignment while towed
		if craft_wet and craft_vel.length() < 10.0:
			pos.y = lerpf(pos.y, 0.9, minf(1.0, dt * 4.0))
			vel.y = 0.0
		else:
			var target_y := maxf(0.9, craft_pos.y - 2.0)
			pos.y = lerpf(pos.y, target_y, minf(1.0, dt * 2.4))
		pos += vel * dt
		if pos.y < 0.9:
			pos.y = 0.9
		var horiz := Vector2(to_craft.x, to_craft.z)
		var target_yaw := atan2(horiz.x, -horiz.y) if horiz.length() > 1.0 else craft_yaw
		var yaw_diff := wrapf(target_yaw - yaw, -PI, PI)
		yaw = wrapf(yaw + yaw_diff * minf(1.0, dt * 3.8), -PI, PI)
		var swing_diff := wrapf(craft_yaw - yaw, -PI, PI)
		roll = lerpf(roll, clampf(-swing_diff * 1.15, -0.58, 0.58), minf(1.0, dt * 4.2))
		pitch = lerpf(pitch, clampf((craft_pos.y - pos.y) * 0.04, -0.22, 0.24), minf(1.0, dt * 3.5))

		if tension >= SNAP_LIMIT:
			_snap_timer += dt
			if _snap_timer >= SNAP_HOLD_SEC:
				_snap_timer = 0.0
				tension = 0.0
				stage = "gliding" if pos.y > 4.0 else "adrift"
				if stage == "adrift":
					pos.y = 0.9
					vel = Vector3.ZERO
				return {"snapped": true, "message": "SNAP! Tow cable parted under extreme tension — recover the Glider-Barge!"}
		else:
			_snap_timer = maxf(0.0, _snap_timer - dt * 1.5)
		return {}

	if stage == "gliding":
		var target: Vector3 = spec["target"]
		var half: Vector2 = spec["half"]
		var to_t := target - pos
		var hd := Vector2(to_t.x, to_t.z).length()
		var hdir := Vector2(to_t.x, to_t.z)
		if hdir.length() > 1.0:
			hdir = hdir.normalized()
			var wanted_spd := maxf(18.0, Vector2(vel.x, vel.z).length())
			# Gentle autonomous flare steering toward the chalk landing zone!
			var steer_v := Vector3(hdir.x * wanted_spd, -2.4, hdir.y * wanted_spd)
			if pos.y <= target.y + 8.0 and hd <= half.x + 25.0:
				steer_v.y = clampf((target.y - pos.y) * 0.9, -2.6, -0.4)
			vel = vel.lerp(steer_v, minf(1.0, dt * 2.2))
		pos += vel * dt
		if Vector2(vel.x, vel.z).length() > 0.5:
			yaw = atan2(vel.x, -vel.z)
		roll = lerpf(roll, 0.0, minf(1.0, dt * 4.0))
		pitch = lerpf(pitch, 0.14 if pos.y <= target.y + 6.0 else -0.05, minf(1.0, dt * 3.0))

		# Check touchdown inside the destination chalk runway / sky-hub deck!
		if absf(pos.x - target.x) <= half.x and absf(pos.z - target.z) <= half.y and pos.y <= target.y + 4.0 and pos.y >= target.y - 8.0:
			var is_bullseye := hd <= BULLSEYE_RADIUS
			var cid := str(spec["id"])
			var pay := 0
			if not (cid in completed):
				completed.append(cid)
				pay += int(spec["pay"])
			if is_bullseye and not (cid in bullseyes):
				bullseyes.append(cid)
				pay += int(spec["bullseye_bonus"])
			total_earned += pay
			var msg := "%s (+%d scrip%s)" % [
				str(spec["deliver_line"]),
				pay,
				" · BULLSEYE!" if is_bullseye else "",
			]
			if pay == 0:
				msg = "%s (repeat practice landing — full fare already paid)" % str(spec["deliver_line"])
			active_id = ""
			stage = "idle"
			vel = Vector3.ZERO
			tension = 0.0
			return {"delivered": true, "pay": pay, "bullseye": is_bullseye, "spec": spec, "message": msg}

		# Splashdown outside the target runway -> floats safely adrift for re-hook
		if pos.y <= 1.1:
			pos.y = 0.9
			vel = Vector3.ZERO
			stage = "adrift"
			return {"adrift": true, "message": "Glider-Barge splashed down short — land alongside and press [F] to re-hook!"}
		return {}

	# "adrift": gently bob afloat
	vel = Vector3.ZERO
	pos.y = 0.9
	tension = 0.0
	return {}

func record() -> Dictionary:
	return {
		"completed": completed.duplicate(),
		"bullseyes": bullseyes.duplicate(),
		"total_earned": total_earned,
	}

func restore(data: Dictionary) -> bool:
	cancel()
	completed.clear()
	bullseyes.clear()
	total_earned = 0
	if data.is_empty():
		return true
	var c_var: Variant = data.get("completed", [])
	var b_var: Variant = data.get("bullseyes", [])
	var te_var: Variant = data.get("total_earned", 0)
	if not (c_var is Array) or not (b_var is Array) or not (typeof(te_var) in [TYPE_INT, TYPE_FLOAT]):
		return false
	var te := int(te_var)
	if te < 0:
		return false
	var expected := 0
	var seen_c: Dictionary = {}
	for raw in c_var:
		var cid := str(raw)
		var spec := contract_spec(cid)
		if spec.is_empty() or seen_c.has(cid):
			return false
		seen_c[cid] = true
		expected += int(spec["pay"])
	var seen_b: Dictionary = {}
	for raw in b_var:
		var bid := str(raw)
		var spec := contract_spec(bid)
		if spec.is_empty() or seen_b.has(bid) or not seen_c.has(bid):
			return false
		seen_b[bid] = true
		expected += int(spec["bullseye_bonus"])
	if te != expected:
		return false
	for raw in c_var:
		completed.append(str(raw))
	for raw in b_var:
		bullseyes.append(str(raw))
	total_earned = te
	return true
