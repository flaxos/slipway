extends RefCounted
## Sprint 06 · Far Lantern Collective Raft Spatial Single Source of Truth.
## Metre-accurate walkable barge streets across all 4 lashed collective barges
## (East Workshop & Wide-Berth Barge, West Repair Tender Barge, South Chart & Common Kitchen
## Courtyard Barge, North Public Ferry Barge), 5 hinged brows forming TWO closed walkable loops
## around the common kitchen water court, optional expandable Second Pontoon Berth, symmetric
## step-ashore/re-boarding for Albatross and Skiff, and strict site validation rejecting
## unsupported / firebreak-blocking pontoons.

const Region = preload("res://game/region.gd")

# Flush top deck surface matching make_barge() (berth.y 0.9 + plank top 1.84 = 2.74 m)
const DECK_Y := 2.74
const BERTH_ORIGIN := Vector3(-1161.0, 0.9, -571.0)  # Region.RAFT_DESK + (0, 0, -8)

# Key water mooring, step-ashore, Lantern Table & barge-street waypoints
const RAFT_WATER_MOOR := Vector3(-1161.0, 0.9, -568.0)
const STEP_ASHORE_POS := Vector3(-1161.0, DECK_Y, -591.5)
const EAST_PROM_MID := Vector3(-1178.0, DECK_Y, -591.5)
const EAST_SW_CORNER := Vector3(-1193.0, DECK_Y, -591.5)
const SE_BROW_MID := Vector3(-1193.0, DECK_Y, -578.0)
const SE_COURTYARD_ENTRY := Vector3(-1195.5, DECK_Y, -567.0)
const LANTERN_TABLE_POS := Vector3(-1201.5, DECK_Y, -556.0)
const SW_COURTYARD_CORNER := Vector3(-1221.0, DECK_Y, -556.0)
const SW_BROW_SOUTH := Vector3(-1219.5, DECK_Y, -569.5)
const SW_BROW_MID := Vector3(-1219.5, DECK_Y, -580.0)
const SW_BROW_NORTH := Vector3(-1219.5, DECK_Y, -591.5)
const WEST_PROM_POS := Vector3(-1212.0, DECK_Y, -591.5)
const WEST_MID_ENTRY := Vector3(-1206.0, DECK_Y, -598.0)
const MID_BROW_POS := Vector3(-1200.0, DECK_Y, -598.0)
const EAST_MID_ENTRY := Vector3(-1193.0, DECK_Y, -598.0)

# Second loop waypoints (East Workshop breezeway -> North Public Ferry -> NW Houseboat Court -> West Tender)
const EAST_CENTER_SOUTH := Vector3(-1170.0, DECK_Y, -591.5)
const EAST_NORTH_ENTRY := Vector3(-1170.0, DECK_Y, -607.5)
const EAST_END_SOUTH := Vector3(-1151.0, DECK_Y, -591.5)
const EAST_END_NORTH := Vector3(-1151.0, DECK_Y, -603.0)
const NE_BROW_MID := Vector3(-1169.0, DECK_Y, -619.0)
const NORTH_FERRY_PROM := Vector3(-1169.0, DECK_Y, -631.0)
const NORTH_WEST_CORNER := Vector3(-1188.5, DECK_Y, -631.0)
const NW_BROW_CORNER := Vector3(-1205.2, DECK_Y, -631.0)
const NW_BROW_MID := Vector3(-1205.2, DECK_Y, -618.0)
const WEST_NORTH_CORNER := Vector3(-1205.2, DECK_Y, -605.5)

# Optional Second Pontoon Berth (5.1 m open water channel east of East Barge -1143.2, spanned by 6.0 m Hinged Brow!)
const SECOND_PONTOON_CENTER := Vector3(-1129.0, 0.9, -603.0)
const SECOND_PONTOON_WALK_POS := Vector3(-1129.0, DECK_Y, -603.0)
const SECOND_PONTOON_BROW_POS := Vector3(-1140.6, DECK_Y, -603.0)

# Wide Berth & Second Pontoon Vessel Anchors (ferry & repair tender)
const WIDE_BERTH_VESSEL_POS := Vector3(-1156.0, 0.9, -581.5)
const SECOND_BERTH_VESSEL_POS := Vector3(-1125.0, 0.9, -591.5)
const QUEUE_HOLD_FERRY_POS := Vector3(-1110.0, 0.9, -632.0)
const QUEUE_HOLD_TENDER_POS := Vector3(-1118.0, 0.9, -584.0)

# Unusable/invalid pontoon test zones (firebreak runway lane & rocky west shallows)
const FIREBREAK_LANE_MIN := Vector2(-1150.0, -578.0)
const FIREBREAK_LANE_MAX := Vector2(-975.0, -534.0)

static func is_at_raft_precinct(pos: Vector3) -> bool:
	return pos.x >= -1252.0 and pos.x <= -1110.0 and pos.z >= -655.0 and pos.z <= -545.0

static func is_raft_berth(pos: Vector3) -> bool:
	var d := Vector2(pos.x - RAFT_WATER_MOOR.x, pos.z - RAFT_WATER_MOOR.z).length()
	var d2 := Vector2(pos.x - SECOND_PONTOON_CENTER.x, pos.z - SECOND_PONTOON_CENTER.z).length()
	return (d <= 68.0 or d2 <= 42.0) and pos.y <= 14.0

static func step_ashore_spot(vessel_pos: Vector3, reach := 36.0) -> Dictionary:
	if vessel_pos.y > 6.5:
		return {}
	var d := Vector2(vessel_pos.x - RAFT_WATER_MOOR.x, vessel_pos.z - RAFT_WATER_MOOR.z).length()
	if d <= reach:
		return {
			"pos": STEP_ASHORE_POS,
			"name": "Far Lantern Wide Berth",
			"distance": d,
		}
	var d_s := Vector2(vessel_pos.x - LANTERN_TABLE_POS.x, vessel_pos.z - (LANTERN_TABLE_POS.z + 10.0)).length()
	if d_s <= 26.0:
		return {
			"pos": LANTERN_TABLE_POS,
			"name": "Far Lantern Kitchen Courtyard",
			"distance": d_s,
		}
	return {}

static func on_raft_lower_edge(foot_pos: Vector3, vessel_pos := Vector3(99999.0, 0.0, 99999.0)) -> bool:
	if not is_at_raft_precinct(foot_pos) or absf(foot_pos.y - DECK_Y) > 1.8:
		return false
	if vessel_pos.x < 50000.0:
		var spot := step_ashore_spot(vessel_pos, 36.0)
		if spot.is_empty():
			return false
		var sp: Vector3 = spot["pos"]
		return Vector2(foot_pos.x - sp.x, foot_pos.z - sp.z).length() <= 14.0
	return Vector2(foot_pos.x - STEP_ASHORE_POS.x, foot_pos.z - STEP_ASHORE_POS.z).length() <= 14.0

static func near_lantern_table(foot_pos: Vector3, reach := 8.5) -> bool:
	if absf(foot_pos.y - DECK_Y) > 2.2:
		return false
	return Vector2(foot_pos.x - (-1199.0), foot_pos.z - (-560.0)).length() <= reach

static func validate_pontoon_site(site_pos: Vector3, existing_second_pontoon := false) -> Dictionary:
	## Strict engineering & harbour-safety validation for a new collective raft pontoon.
	## Rejects firebreak/runway obstruction, rock-shelf/shallow overlap, unsupported open-sea
	## detachment (>14m from East Barge mooring wall), or duplicate build!
	if existing_second_pontoon:
		return {"ok": false, "reason": "Far Lantern's Second Pontoon Berth is already built and moored."}
	# 1. Reject firebreak / Far Lantern landing lane obstruction!
	if site_pos.x >= FIREBREAK_LANE_MIN.x and site_pos.x <= FIREBREAK_LANE_MAX.x \
		and site_pos.z >= FIREBREAK_LANE_MIN.y and site_pos.z <= FIREBREAK_LANE_MAX.y:
		return {"ok": false, "reason": "Blocked: pontoon encroaches on Far Lantern's approach firebreak & landing lane."}
	# 2. Reject rocky west/north basalt reef shelf (shallows / cliffs)
	if site_pos.x < -1238.0 or site_pos.z < -650.0 or site_pos.z > -548.0:
		return {"ok": false, "reason": "Unsupported foundation: too close to basalt reef shelf or exposed outer swell."}
	# 3. Require engineered mooring attachment within 14 m of the approved East Workshop mooring dolphin
	var d_ok := Vector2(site_pos.x - SECOND_PONTOON_CENTER.x, site_pos.z - SECOND_PONTOON_CENTER.z).length()
	if d_ok > 14.0:
		return {"ok": false, "reason": "Unsupported pontoon: no deep-water mooring chain dolphins or brow tie-in at that spot."}
	return {"ok": true, "reason": "Surveyed deep-water berth clear of firebreak & backed by mooring dolphins."}

static func _inside_solid_cabin(pos: Vector3) -> bool:
	## Exact XZ footprint exclusions matching make_barge() solid cabins, crane mast & table prop.
	# East Workshop Barge cabins (E0 & E1) + crane mast (-1190, -599)
	if pos.x >= -1183.7 and pos.x <= -1171.3 and pos.z >= -604.9 and pos.z <= -595.5:
		return true
	if pos.x >= -1168.7 and pos.x <= -1156.3 and pos.z >= -604.9 and pos.z <= -595.5:
		return true
	if pos.x >= -1191.0 and pos.x <= -1189.0 and pos.z >= -600.0 and pos.z <= -598.0:
		return true
	# West Repair Tender Barge cabin
	if pos.x >= -1229.2 and pos.x <= -1216.8 and pos.z >= -603.9 and pos.z <= -594.5:
		return true
	# South Courtyard Barge cabin (common kitchen house)
	if pos.x >= -1218.2 and pos.x <= -1205.8 and pos.z >= -567.9 and pos.z <= -558.5:
		return true
	# North Ferry Barge cabins (N0 & N1)
	if pos.x >= -1181.7 and pos.x <= -1169.3 and pos.z >= -643.9 and pos.z <= -634.5:
		return true
	if pos.x >= -1166.7 and pos.x <= -1154.3 and pos.z >= -643.9 and pos.z <= -634.5:
		return true
	return false

static func walkable_floor_y(pos: Vector3, current_y: float, second_pontoon_built := false) -> float:
	## Continuous flush walkable deck across all 4 lashed collective barges + 5 hinged brows
	## (two closed loops around the common kitchen water court) + optional Second Pontoon Berth!
	if not is_at_raft_precinct(pos):
		return -1000.0
	if _inside_solid_cabin(pos):
		return -1000.0
	var ok := false
	# 1. East Workshop & Wide-Berth Barge
	if pos.x >= -1196.3 and pos.x <= -1143.7 and pos.z >= -610.3 and pos.z <= -587.7:
		ok = true
	# 2. West Repair Tender Barge
	elif pos.x >= -1242.3 and pos.x <= -1203.7 and pos.z >= -607.3 and pos.z <= -588.7:
		ok = true
	# 3. South Chart & Common Kitchen Courtyard Barge
	elif pos.x >= -1230.8 and pos.x <= -1193.2 and pos.z >= -571.3 and pos.z <= -552.7:
		ok = true
	# 4. North Public Ferry & Freight Barge
	elif pos.x >= -1189.3 and pos.x <= -1146.7 and pos.z >= -647.8 and pos.z <= -628.2:
		ok = true
	# 5. Mid-West Hinged Brow (West Tender <-> East Workshop)
	elif pos.x >= -1204.2 and pos.x <= -1195.8 and pos.z >= -600.2 and pos.z <= -589.2:
		ok = true
	# 6. SW Hinged Brow (West Tender <-> South Courtyard)
	elif pos.x >= -1222.0 and pos.x <= -1216.8 and pos.z >= -589.2 and pos.z <= -570.8:
		ok = true
	# 7. NE Hinged Brow (East Workshop <-> North Ferry)
	elif pos.x >= -1171.2 and pos.x <= -1166.8 and pos.z >= -628.7 and pos.z <= -609.8:
		ok = true
	# 8. SE Courtyard Hinged Brow (East Workshop SW edge <-> South Courtyard east edge — Loop 1!)
	elif pos.x >= -1195.6 and pos.x <= -1190.4 and pos.z >= -588.2 and pos.z <= -565.0:
		ok = true
	# 9. NW Houseboat-Court Hinged Brow (West Tender NE edge <-> North Ferry west edge — Loop 2!)
	elif (pos.x >= -1207.5 and pos.x <= -1202.8 and pos.z >= -633.5 and pos.z <= -606.8) \
		or (pos.x >= -1207.5 and pos.x <= -1188.8 and pos.z >= -633.5 and pos.z <= -628.5):
		ok = true
	# 10. Optional Second Pontoon Berth & East Hinged Brow across 5.1 m water gap (when built!)
	elif second_pontoon_built:
		if (pos.x >= -1144.2 and pos.x <= -1137.4 and pos.z >= -605.4 and pos.z <= -600.6) \
			or (pos.x >= -1138.1 and pos.x <= -1119.9 and pos.z >= -609.6 and pos.z <= -596.4):
			ok = true

	if not ok:
		return -1000.0
	if current_y > -500.0 and absf(DECK_Y - current_y) > 2.0:
		return -1000.0
	return DECK_Y

static func surface_name(pos: Vector3, second_pontoon_built := false) -> String:
	if walkable_floor_y(pos, -1000.0, second_pontoon_built) <= -100.0:
		return ""
	if second_pontoon_built and pos.x > -1143.5:
		return "Far Lantern · Second Pontoon Berth"
	if pos.z > -573.0:
		return "Far Lantern · Common Kitchen & Lantern Table"
	if pos.z < -626.0:
		return "Far Lantern · Public Ferry Barge"
	if pos.x < -1202.0:
		return "Far Lantern · Repair Tender Barge"
	return "Far Lantern · Workshop & Wide Berth"
