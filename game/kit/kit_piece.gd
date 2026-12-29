extends Resource
## Reusable KitPiece definition driving Player Build Mode, Dev Town Author Mode, and Procgen Towns.

@export var id := ""
@export var display_name := ""
@export var category := "dock"        # "dock", "rigging", "industry", "shelter", "defence"
@export var summary := ""
@export var cost: Dictionary = {}     # {"driftwood": 2, "scrap": 1, ...}
@export var footprint := Vector3(4.0, 2.0, 4.0)
@export var walkable_half := Vector2.ZERO   # Vector2(hx, hz) if walkable deck surface
@export var walkable_top_y := 0.0           # Local Y height of walkable deck top
@export var ramp_slope_z := false           # True for stairs / ramps rising along -Z (+y_rise at -Z end)
@export var ramp_rise_y := 0.0
@export var requires_water := false
@export var requires_land := false
@export var allows_cliff_mount := false
@export var min_tier := 0
@export var requires_blueprint := false
@export var max_hp := 100
@export var function_tags: Array[String] = []
## Array of {"id": String, "offset": Vector3, "dir": Vector3, "accepts": Array[String], "socket_type": String}
## Supported socket_type values: "structural" (default), "shaft", "belt", "cable", "rail", "pedestrian", "water_intake", "steam_pipe"
@export var sockets: Array[Dictionary] = []

static func create(spec: Dictionary) -> Resource:
	var kp = load("res://game/kit/kit_piece.gd").new()
	kp.id = str(spec.get("id", ""))
	kp.display_name = str(spec.get("display_name", kp.id))
	kp.category = str(spec.get("category", "dock"))
	kp.summary = str(spec.get("summary", ""))
	kp.cost = (spec.get("cost", {}) as Dictionary).duplicate()
	kp.footprint = spec.get("footprint", Vector3(4.0, 2.0, 4.0))
	kp.walkable_half = spec.get("walkable_half", Vector2.ZERO)
	kp.walkable_top_y = float(spec.get("walkable_top_y", 0.0))
	kp.ramp_slope_z = bool(spec.get("ramp_slope_z", false))
	kp.ramp_rise_y = float(spec.get("ramp_rise_y", 0.0))
	kp.requires_water = bool(spec.get("requires_water", false))
	kp.requires_land = bool(spec.get("requires_land", false))
	kp.allows_cliff_mount = bool(spec.get("allows_cliff_mount", false))
	kp.min_tier = int(spec.get("min_tier", 0))
	kp.requires_blueprint = bool(spec.get("requires_blueprint", false))
	kp.max_hp = int(spec.get("max_hp", 100))
	var tags: Array[String] = []
	for t in spec.get("function_tags", []):
		tags.append(str(t))
	kp.function_tags = tags
	var socks: Array[Dictionary] = []
	for s in spec.get("sockets", []):
		var sd := (s as Dictionary).duplicate(true)
		if not sd.has("socket_type"):
			sd["socket_type"] = "structural"
		socks.append(sd)
	kp.sockets = socks
	return kp

func has_tag(tag: String) -> bool:
	return tag in function_tags

func has_socket_type(stype: String) -> bool:
	for s in sockets:
		if str(s.get("socket_type", "structural")) == stype:
			return true
	return false

func primary_socket_type() -> String:
	for s in sockets:
		var st := str(s.get("socket_type", "structural"))
		if st != "structural":
			return st
	return "structural"

func cost_text() -> String:
	var parts: Array[String] = []
	for k in cost:
		parts.append("%d %s" % [int(cost[k]), str(k).capitalize()])
	return ", ".join(parts) if not parts.is_empty() else "Free"
