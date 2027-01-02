extends RefCounted
## Sprint 04 · Wren's Grotto & High Loom Spatial Single Source of Truth.
## One metre-accurate geometry contract shared by on-foot walking, sea-level & Crown
## airstrip landings, the funicular lift passing the mid-cliff condensate tank,
## the drying yard, Sora's shared High Loom Door, and flight clearance checks.

const WRENS_ORIGIN := Vector3(106.0, 0.9, -343.0)

# Elevations (world Y in metres)
const QUAY_Y := 1.42
const MID_TANK_Y := 17.30
const LOOM_Y := 27.12
const SWITCHBACK_MID_Y := 32.56
const CROWN_Y := 38.00

# Key interaction & traversal anchors (world coordinates)
const SEA_COVE_ANCHOR := Vector3(106.5, 0.9, -334.0)
const SEA_STEP_POS := Vector3(106.5, QUAY_Y, -344.2)
const CAVE_GALLERY_MID := Vector3(122.0, QUAY_Y, -352.5)
const FUNICULAR_BOTTOM := Vector3(117.0, QUAY_Y, -348.2)
const FUNICULAR_MID := Vector3(119.0, MID_TANK_Y, -350.12)
const FUNICULAR_TOP := Vector3(117.0, LOOM_Y, -349.5)

# Sora's shared High Loom Door — reached by BOTH sea-level funicular riders AND Crown airstrip pilots!
const LOOM_HOUSE_POS := Vector3(122.0, LOOM_Y, -356.2)
const SORA_DOOR_POS := Vector3(122.0, LOOM_Y, -353.0)
const DRYING_RACK_POS := Vector3(114.5, LOOM_Y, -356.8)
const REFURB_RACK_POS := Vector3(127.4, LOOM_Y, -351.8)
const CHIMNEY_TOP_POS := Vector3(118.65, LOOM_Y + 17.1, -358.75)

# Switchback & Crown Wind Court / Airstrip (north-west of Wren Headland, clear of z=-310 water lane!)
const CROWN_VIEWPOINT_POS := Vector3(101.0, CROWN_Y, -368.0)
const SWITCHBACK_MID_POS := Vector3(101.2, SWITCHBACK_MID_Y, -353.2)
const CROWN_STRIP_CENTER := Vector3(44.0, CROWN_Y, -366.0)
const CROWN_STRIP_HALF := Vector2(54.0, 10.5)  ## x in [-10, 98], z in [-376.5, -355.5] (108 x 21 m)

static func runway_height_at(pos: Vector3) -> float:
	if absf(pos.x - CROWN_STRIP_CENTER.x) <= CROWN_STRIP_HALF.x \
			and absf(pos.z - CROWN_STRIP_CENTER.z) <= CROWN_STRIP_HALF.y \
			and pos.y >= CROWN_Y - 3.2:
		return CROWN_Y
	return -1000.0

static func is_on_crown_strip(pos: Vector3, margin := 4.0) -> bool:
	return absf(pos.x - CROWN_STRIP_CENTER.x) <= CROWN_STRIP_HALF.x + margin \
		and absf(pos.z - CROWN_STRIP_CENTER.z) <= CROWN_STRIP_HALF.y + margin \
		and absf(pos.y - CROWN_Y) <= 5.5

static func is_wrens_berth(pos: Vector3) -> bool:
	## True when a vessel is moored in Wren's cove/eastern lantern lane below OR parked on Wren's Crown Airstrip above.
	if is_on_crown_strip(pos, 10.0):
		return true
	if pos.x >= 82.0 and pos.x <= 215.0 and pos.z >= -348.0 and pos.z <= -282.0 and pos.y <= 14.0:
		return true
	var d_cove := Vector2(pos.x - 98.0, pos.z - (-324.0)).length()
	return d_cove <= 58.0 and pos.y <= 12.0

static func is_wrens_trade_zone(pos: Vector3) -> bool:
	## Walkable Wren's Grotto trade surfaces (Sea-Cave Pier/Gallery, High Loom Terrace,
	## and Crown Airstrip/Viewpoint), strictly excluding remote MA-1 site_wrens_west_shelf (34, 24, -338).
	if absf(pos.y - QUAY_Y) <= 2.5 and pos.x >= 100.5 and pos.x <= 125.5 and pos.z >= -356.8 and pos.z <= -342.0:
		return true
	if absf(pos.y - LOOM_Y) <= 2.8 and pos.x >= 111.8 and pos.x <= 130.5 and pos.z >= -358.8 and pos.z <= -347.8:
		return true
	if is_on_crown_strip(pos, 6.0):
		return true
	if absf(pos.y - CROWN_Y) <= 2.8 and pos.x >= 97.2 and pos.x <= 104.5 and pos.z >= -376.5 and pos.z <= -365.2:
		return true
	return false

static func is_at_wrens_precinct(pos: Vector3) -> bool:
	return pos.x >= -14.0 and pos.x <= 136.0 and pos.z >= -382.0 and pos.z <= -300.0

static func step_ashore_spot(vessel_pos: Vector3, reach := 28.0) -> Dictionary:
	## Sea-level cove mooring step-ashore onto Wren's Sea-Cave Pier.
	if vessel_pos.y > 6.0:
		return {}
	var d := Vector2(vessel_pos.x - SEA_COVE_ANCHOR.x, vessel_pos.z - SEA_COVE_ANCHOR.z).length()
	if d <= reach:
		return {
			"pos": SEA_STEP_POS,
			"name": "Wren's Sea-Cave Pier",
			"distance": d,
		}
	return {}

static func near_funicular(foot_pos: Vector3, reach := 2.8) -> Dictionary:
	## Returns funicular ride spec when standing near either the sea-cave bottom or upper loom station.
	var d_bot := Vector2(foot_pos.x - FUNICULAR_BOTTOM.x, foot_pos.z - FUNICULAR_BOTTOM.z).length()
	if d_bot <= reach and absf(foot_pos.y - QUAY_Y) <= 2.6:
		return {
			"id": "wrens_funicular_up",
			"direction": "up",
			"from_pos": FUNICULAR_BOTTOM,
			"to_pos": FUNICULAR_TOP,
			"dir_label": "Up to Sora's High Loom (past Tank)",
			"dest_name": "Wren's High Loom Terrace",
		}
	var d_top := Vector2(foot_pos.x - FUNICULAR_TOP.x, foot_pos.z - FUNICULAR_TOP.z).length()
	if d_top <= reach and absf(foot_pos.y - LOOM_Y) <= 2.6:
		return {
			"id": "wrens_funicular_down",
			"direction": "down",
			"from_pos": FUNICULAR_TOP,
			"to_pos": FUNICULAR_BOTTOM,
			"dir_label": "Down to Sea-Cave Pier",
			"dest_name": "Wren's Sea-Cave Pier",
		}
	return {}

static func near_sora_door(foot_pos: Vector3, reach := 3.2) -> bool:
	if absf(foot_pos.y - LOOM_Y) > 2.8:
		return false
	return Vector2(foot_pos.x - SORA_DOOR_POS.x, foot_pos.z - SORA_DOOR_POS.z).length() <= reach

static func walkable_floor_y(pos: Vector3, current_y: float) -> float:
	## Returns the nearest valid walkable floor elevation inside Wren's Grotto precinct,
	## respecting current_y so lower sea-cave walkers never snap up to the 27 m Loom terrace.
	if not is_at_wrens_precinct(pos):
		return -1000.0
	var candidates: Array[float] = []

	# 1. Sea-Level Pier Apron + Winding Sea-Cave Gallery (y = 1.42 m)
	var on_pier := pos.x >= 100.5 and pos.x <= 120.0 and pos.z >= -351.0 and pos.z <= -342.0
	var on_cave_a := pos.x >= 115.0 and pos.x <= 125.0 and pos.z >= -351.0 and pos.z <= -344.8
	var on_cave_b := pos.x >= 116.5 and pos.x <= 125.2 and pos.z >= -356.8 and pos.z <= -349.5
	if on_pier or on_cave_a or on_cave_b:
		candidates.append(QUAY_Y)

	# 2. Upper High Loom Terrace, Drying Yard & Wind Court (y = 27.12 m, disjoint from Flight 1!)
	if pos.x >= 111.8 and pos.x <= 130.5 and pos.z >= -358.8 and pos.z <= -347.8:
		candidates.append(LOOM_Y)

	# 3. Crown Switchback Flight 1: x = 112.5 (y = 27.12) -> x = 103.5 (y = 32.56), z in [-355.8, -350.8]
	if pos.x >= 103.2 and pos.x <= 112.6 and pos.z >= -355.8 and pos.z <= -350.8:
		var t1 := clampf((112.5 - pos.x) / 9.0, 0.0, 1.0)
		candidates.append(lerpf(LOOM_Y, SWITCHBACK_MID_Y, t1))

	# 4. Switchback Mid Overlook Landing (y = 32.56 m, disjoint from Flight 2 & Crown Strip!)
	if pos.x >= 98.4 and pos.x <= 104.2 and pos.z >= -355.8 and pos.z <= -350.8:
		candidates.append(SWITCHBACK_MID_Y)

	# 5. Crown Switchback Flight 2: z = -355.5 (y = 32.56) -> z = -365.5 (y = 38.00), x in [98.4, 103.8]
	if pos.x >= 98.4 and pos.x <= 103.8 and pos.z >= -365.8 and pos.z <= -355.2:
		var t2 := clampf((-355.5 - pos.z) / 10.0, 0.0, 1.0)
		candidates.append(lerpf(SWITCHBACK_MID_Y, CROWN_Y, t2))

	# 6. Crown Viewpoint & Wind Court Overlook (y = 38.00 m, connects Strip x=98 <-> Flight 2 z=-365.5!)
	if pos.x >= 97.2 and pos.x <= 104.5 and pos.z >= -376.5 and pos.z <= -365.2:
		candidates.append(CROWN_Y)

	# 7. Wren's Crown Airstrip Deck (y = 38.00 m, strictly x <= 98.1 so zero overlap with Flight 2!)
	if pos.x >= CROWN_STRIP_CENTER.x - CROWN_STRIP_HALF.x - 0.5 and pos.x <= CROWN_STRIP_CENTER.x + CROWN_STRIP_HALF.x + 0.1 \
			and absf(pos.z - CROWN_STRIP_CENTER.z) <= CROWN_STRIP_HALF.y + 0.5:
		candidates.append(CROWN_Y)

	if candidates.is_empty():
		return -1000.0
	if current_y < -500.0:
		var top_y := -1000.0
		for cy in candidates:
			top_y = maxf(top_y, cy)
		return top_y
	var best_y := -1000.0
	var best_diff := 9999.0
	for cy in candidates:
		var diff := absf(cy - current_y)
		if diff <= 3.2 and diff < best_diff:
			best_diff = diff
			best_y = cy
	return best_y

static func surface_name(pos: Vector3) -> String:
	if not is_at_wrens_precinct(pos):
		return ""
	if absf(pos.y - CROWN_Y) <= 2.6:
		if pos.x >= 89.0:
			return "Wren's Crown Viewpoint"
		return "Wren's Crown Airstrip"
	if pos.y > LOOM_Y + 1.8 and pos.y < CROWN_Y - 1.5:
		return "Wren's Crown Switchback"
	if absf(pos.y - LOOM_Y) <= 2.8:
		if pos.x <= 115.5:
			return "Wren's Silk Drying Yard"
		return "Sora's High Loom Terrace"
	if absf(pos.y - QUAY_Y) <= 2.5:
		if pos.x >= 118.5:
			return "Wren's Sea-Cave Gallery"
		return "Wren's Sea-Cave Pier"
	return "Wren's Grotto"
