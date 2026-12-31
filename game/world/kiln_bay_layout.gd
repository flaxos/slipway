extends RefCounted
## Sprint 05 · Kiln Bay Caldera, Ada's Works, Uphill Service Town & Tow Spatial Single Source of Truth.
## Shares metre-accurate exterior walkable geometry across Lower Timber Dock (2.10 m) ->
## Sloped Ramp -> Stone Engine Quay & Ada's Porch Apron (4.30 m) -> Exterior East Quay Stone Stairs ->
## Upwind Shift Housing, Bathhouse & Tea Street Promenade (10.00 m), symmetric step-ashore/re-boarding,
## Ada's Lost Feed-Pump Casting roadstead recovery, Fuel Hulk berth, and diagonal ore incline.
## Every walkable polygon strictly excludes solid building footprints and overhangs zero metres past stone edges.

const Region = preload("res://game/region.gd")

# Elevations (world Y in metres — exact flush top surfaces of make_quays() timber dock, stone quay, shift terrace & Kiln Crown Airfield!)
const DOCK_Y := 2.10
const QUAY_Y := 4.30
const TOWN_Y := 10.00
const CROWN_Y := 112.60

# Kiln Crown Hilltop Airfield & Walkable Last-Mile Lift (Sprint 07 strip-to-strip aircraft service!)
# Surveyed on ShoreContact.SOLIDS: x=1232.0, top_z=-440.0 (cantilevered 4 m south of mesa brow where cliff rock
# drops to y=88.1 m) -> bot_z=-304.5 (East Lift Apron 5+ m clear east of Tea Street Awning): 0 rock hits!
const CROWN_STRIP_CENTER := Vector3(1242.0, CROWN_Y, -530.0)
const CROWN_STRIP_HALF := Vector2(48.0, 9.5)  ## x in [1194, 1290], z in [-539.5, -520.5] (96 x 19 m)
const CROWN_LIFT_TOP := Vector3(1232.0, CROWN_Y, -440.0)
const CROWN_LIFT_BOT := Vector3(1232.0, TOWN_Y, -304.5)

# Key interaction, walking & tow anchors (world coordinates, anchored directly to KILN_SLIP = (1149, 0.9, -261))
const SLIP_WATER_ANCHOR := Vector3(1149.0, 0.9, -261.0)
const DOCK_STEP_POS := Vector3(1156.0, DOCK_Y, -280.0)
const DOCK_RAMP_FOOT := Vector3(1168.5, DOCK_Y, -280.0)
const DOCK_RAMP_TOP := Vector3(1168.5, QUAY_Y, -289.2)
const ADA_DOOR_POS := Vector3(1186.0, QUAY_Y, -289.1)
const ORE_BINS_POS := Vector3(1158.0, QUAY_Y, -293.5)
const EAST_QUAY_CORNER := Vector3(1200.5, QUAY_Y, -289.2)
const STAIR_FOOT_POS := Vector3(1200.5, QUAY_Y, -297.2)
const STAIR_TOP_LANDING := Vector3(1213.2, TOWN_Y, -297.2)
const STAIR_TOP_POS := Vector3(1213.2, TOWN_Y, -301.8)
const TEA_STREET_POS := Vector3(1221.0, TOWN_Y, -304.5)
const BATHHOUSE_POS := Vector3(1205.0, TOWN_Y, -315.0)
const BATHHOUSE_STEAM_POS := Vector3(1205.0, TOWN_Y + 6.4, -312.5)
const FUEL_HULK_POS := Vector3(1092.0, 0.9, -291.0)

# Lost feed-pump casting start in Kiln's inner roadstead (clear of kiln_water lane & ferry path!)
const CASTING_START_POS := Vector3(1037.0, 0.9, -257.0)
const CASTING_GRAPPLE_RANGE := 34.0
const CASTING_DELIVERY_RANGE := 46.0
const TOW_ROPE_LEN := 13.5

# Diagonal ore incline track: high quarry bench -> Ada's crusher north chute (100% clear of Shift Houses!)
const ORE_INCLINE_TOP := Vector3(1248.0, 74.0, -364.0)
const ORE_INCLINE_BOT := Vector3(1186.0, 12.2, -305.8)

static func is_at_kiln_precinct(pos: Vector3) -> bool:
	return pos.x >= 1070.0 and pos.x <= 1296.0 and pos.z >= -545.0 and pos.z <= -230.0

static func runway_height_at(pos: Vector3) -> float:
	# Flat meadow overrun apron (+16 m east/west, +4 m lateral) keeps short touchdowns and
	# east liftoff rolls smoothly supported by Kiln North Crown Mesa's flat grass meadow!
	if absf(pos.x - CROWN_STRIP_CENTER.x) <= CROWN_STRIP_HALF.x + 16.0 \
			and absf(pos.z - CROWN_STRIP_CENTER.z) <= CROWN_STRIP_HALF.y + 4.0 \
			and pos.y >= CROWN_Y - 4.0:
		return CROWN_Y
	return -1000.0

static func is_on_crown_strip(pos: Vector3, margin := 4.5) -> bool:
	return absf(pos.x - CROWN_STRIP_CENTER.x) <= CROWN_STRIP_HALF.x + margin \
		and absf(pos.z - CROWN_STRIP_CENTER.z) <= CROWN_STRIP_HALF.y + margin \
		and absf(pos.y - CROWN_Y) <= 6.0

static func is_kiln_berth(pos: Vector3) -> bool:
	if is_on_crown_strip(pos, 10.0):
		return true
	var d_slip := Vector2(pos.x - SLIP_WATER_ANCHOR.x, pos.z - SLIP_WATER_ANCHOR.z).length()
	var d_cov := Vector2(pos.x - Region.KILN_COVERED.x, pos.z - Region.KILN_COVERED.z).length()
	var d_hulk := Vector2(pos.x - FUEL_HULK_POS.x, pos.z - FUEL_HULK_POS.z).length()
	return (d_slip <= 68.0 or d_cov <= 42.0 or d_hulk <= 42.0) and pos.y <= 14.0

static func near_crown_lift(foot_pos: Vector3, reach := 4.2) -> Dictionary:
	## Symmetric walkable last-mile cliff lift connecting Kiln Crown Airfield (112.6 m) <-> Shift Town & Ada's Quay (10.0 m)!
	var d_top := Vector2(foot_pos.x - CROWN_LIFT_TOP.x, foot_pos.z - CROWN_LIFT_TOP.z).length()
	if d_top <= reach and absf(foot_pos.y - CROWN_Y) <= 3.0:
		return {
			"id": "kiln_crown_lift_down",
			"direction": "down",
			"from_pos": CROWN_LIFT_TOP,
			"to_pos": CROWN_LIFT_BOT,
			"dir_label": "Down to Kiln Shift Town & Ada's Quay",
			"dest_name": "Kiln Shift Town · Tea Street & Baths",
		}
	var d_bot := Vector2(foot_pos.x - CROWN_LIFT_BOT.x, foot_pos.z - CROWN_LIFT_BOT.z).length()
	if d_bot <= reach and absf(foot_pos.y - TOWN_Y) <= 3.0:
		return {
			"id": "kiln_crown_lift_up",
			"direction": "up",
			"from_pos": CROWN_LIFT_BOT,
			"to_pos": CROWN_LIFT_TOP,
			"dir_label": "Up to Kiln Crown Airfield (112 m)",
			"dest_name": "Kiln Crown Airfield Lift Headhouse",
		}
	return {}

static func step_ashore_spot(vessel_pos: Vector3, reach := 36.0) -> Dictionary:
	if vessel_pos.y > 6.5:
		return {}
	var d_slip := Vector2(vessel_pos.x - SLIP_WATER_ANCHOR.x, vessel_pos.z - SLIP_WATER_ANCHOR.z).length()
	if d_slip <= reach:
		return {
			"pos": DOCK_STEP_POS,
			"name": "Kiln Engine Quay Dock",
			"distance": d_slip,
		}
	var d_cov := Vector2(vessel_pos.x - Region.KILN_COVERED.x, vessel_pos.z - Region.KILN_COVERED.z).length()
	if d_cov <= 28.0:
		return {
			"pos": Vector3(1210.0, QUAY_Y, -289.2),
			"name": "Ada's Covered Slip Quay",
			"distance": d_cov,
		}
	return {}

static func on_kiln_lower_pier(foot_pos: Vector3) -> bool:
	return (absf(foot_pos.y - DOCK_Y) <= 2.4 or absf(foot_pos.y - QUAY_Y) <= 2.4) \
		and foot_pos.x >= 1118.0 and foot_pos.x <= 1222.0 and foot_pos.z >= -298.0 and foot_pos.z <= -276.0

static func near_ada_door(foot_pos: Vector3, reach := 5.5) -> bool:
	if absf(foot_pos.y - QUAY_Y) > 2.8:
		return false
	return Vector2(foot_pos.x - ADA_DOOR_POS.x, foot_pos.z - ADA_DOOR_POS.z).length() <= reach

static func _inside_solid_building(pos: Vector3) -> bool:
	## Exact XZ footprint exclusions matching make_quays() solid buildings & ore bins (zero wall clipping!).
	# Ada's Brick Engine Works: X [1173.5, 1198.5], Z [-305.65, -290.35] (+0.15m margin)
	if pos.x >= 1173.3 and pos.x <= 1198.7 and pos.z >= -305.8 and pos.z <= -290.2:
		return true
	# 4 West Quay Houses (all north of Z = -296.8)
	if pos.x >= 1117.5 and pos.x <= 1173.4 and pos.z <= -296.8:
		return true
	# Marked Ore Bins pad: center (1158.0, -293.5), half (5.8, 2.1) -> X [1152.0, 1164.0], Z [-295.7, -291.3]
	if pos.x >= 1152.0 and pos.x <= 1164.0 and pos.z >= -295.7 and pos.z <= -291.3:
		return true
	# 2 Upper Shift Houses on Town Terrace: i=0 X [1198.8, 1211.2], i=1 X [1214.8, 1227.2], both Z [-319.7, -310.3]
	if pos.x >= 1198.8 and pos.x <= 1227.5 and pos.z >= -320.0 and pos.z <= -310.2:
		return true
	return false

static func walkable_floor_y(pos: Vector3, current_y: float) -> float:
	## Disjoint multi-tier exterior walkable floors across Kiln Bay Lower Timber Dock (2.10m),
	## Sloped Ramp, Main Stone Engine Quay (4.30m), Exterior East Stone Stairs, and
	## Upwind Shift Housing / Bathhouse / Tea Street Promenade (10.00m).
	if not is_at_kiln_precinct(pos):
		return -1000.0
	if _inside_solid_building(pos):
		return -1000.0
	var candidates: Array[float] = []

	# 1. Lower Timber Dock Apron (y = 2.10 m) — stops at x <= 1165.5 north of z = -281.5 so players cannot
	#    side-step through the ramp timber railing; connects smoothly at the flat ramp foot (z in [-281.5, -277.0])!
	var on_dock_west := pos.x >= 1141.5 and pos.x <= 1165.5 and pos.z >= -288.0 and pos.z <= -277.0
	var on_dock_foot := pos.x >= 1165.0 and pos.x <= 1172.0 and pos.z >= -281.5 and pos.z <= -277.0
	if on_dock_west or on_dock_foot:
		candidates.append(DOCK_Y)

	# 2. Sloped Dock-to-Quay Ramp (x in [1165.9, 1171.1], z: -280.0 (2.10m) -> -288.0 (4.30m))
	if pos.x >= 1165.9 and pos.x <= 1171.1 and pos.z >= -288.2 and pos.z <= -279.8:
		var t_r := clampf((-280.0 - pos.z) / 8.0, 0.0, 1.0)
		candidates.append(lerpf(DOCK_Y, QUAY_Y, t_r))

	# 3. Main Stone Engine Quay & Ada's Open Porch Apron (y = 4.30 m, strictly z <= -288.0 flush with quay edge!)
	#    Carve out solid stone stair substructure (x in [1200.8, 1215.6], z in [-299.2, -295.3]) so climbing east
	#    steps cleanly up the exterior risers instead of walking underneath at y = 4.30 m!
	var under_stairs := pos.x >= 1200.8 and pos.x <= 1215.6 and pos.z >= -299.2 and pos.z <= -295.3
	var on_quay_front := pos.x >= 1120.0 and pos.x <= 1222.0 and pos.z >= -290.15 and pos.z <= -288.0
	var on_quay_west := pos.x >= 1120.0 and pos.x <= 1173.2 and pos.z >= -296.7 and pos.z <= -288.0
	var on_quay_east := pos.x >= 1198.8 and pos.x <= 1222.0 and pos.z >= -299.2 and pos.z <= -288.0 and not under_stairs
	if on_quay_front or on_quay_west or on_quay_east:
		candidates.append(QUAY_Y)

	# 4. Exterior Uphill Stone Staircase on Open East Quay Apron (x: 1200.8 (4.30m) -> 1211.6 (10.00m), z in [-299.1, -295.3])
	if pos.x >= 1200.4 and pos.x <= 1211.8 and pos.z >= -299.1 and pos.z <= -295.3:
		var t_s := clampf((pos.x - 1200.8) / 10.8, 0.0, 1.0)
		candidates.append(lerpf(QUAY_Y, TOWN_Y, t_s))

	# 5. Exterior Stair Top Landing & Upwind Shift Housing / Bathhouse / Tea Street + East Lift Apron (y = 10.00 m!)
	var on_stair_landing := pos.x >= 1211.4 and pos.x <= 1215.6 and pos.z >= -300.2 and pos.z <= -295.3
	var on_town_promenade := pos.x >= 1199.3 and pos.x <= 1236.5 and pos.z >= -310.1 and pos.z <= -299.7
	if on_stair_landing or on_town_promenade:
		candidates.append(TOWN_Y)

	# 6. Kiln Crown Hilltop Airfield Deck, Connecting Rim Promenade & Cantilevered Crown Lift Headhouse (y = 112.60 m, Sprint 07!)
	var on_crown_strip := pos.x >= CROWN_STRIP_CENTER.x - CROWN_STRIP_HALF.x - 1.0 and pos.x <= CROWN_STRIP_CENTER.x + CROWN_STRIP_HALF.x + 1.0 \
		and pos.z >= CROWN_STRIP_CENTER.z - CROWN_STRIP_HALF.y - 1.0 and pos.z <= CROWN_STRIP_CENTER.z + CROWN_STRIP_HALF.y + 1.0
	var on_crown_walk := pos.x >= 1222.0 and pos.x <= 1242.0 and pos.z >= -521.5 and pos.z <= -444.0
	var on_crown_headhouse := pos.x >= 1227.5 and pos.x <= 1236.5 and pos.z >= -444.5 and pos.z <= -436.0
	if on_crown_strip or on_crown_walk or on_crown_headhouse:
		candidates.append(CROWN_Y)

	if candidates.is_empty():
		return -1000.0
	if current_y < -500.0:
		var hi := -1000.0
		for cy in candidates:
			hi = maxf(hi, cy)
		return hi
	var best_y := -1000.0
	var best_diff := 9999.0
	for cy in candidates:
		var diff := absf(cy - current_y)
		if diff <= 1.85 and diff < best_diff:
			best_diff = diff
			best_y = cy
	return best_y

static func surface_name(pos: Vector3) -> String:
	if not is_at_kiln_precinct(pos):
		return ""
	if pos.y >= CROWN_Y - 3.5:
		if pos.z <= -518.0:
			return "Kiln Crown Airfield"
		if pos.z >= -456.0:
			return "Kiln Crown Lift Headhouse"
		return "Kiln Crown Rim Walk"
	if pos.y >= TOWN_Y - 1.5:
		return "Kiln Shift Town · Tea Street & Baths"
	if pos.y >= QUAY_Y + 1.2:
		return "Kiln Exterior Uphill Stairs"
	if pos.y >= QUAY_Y - 0.8:
		return "Ada's Engine Quay"
	return "Kiln Engine Quay Dock"
