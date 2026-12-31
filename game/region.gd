extends RefCounted
## Starter-region anchors, in metres. Career and Charter retain mission authority.
const NEEDLEHAVEN_ID := "needlehaven"
const NEEDLEHAVEN := Vector3(-35, 0.9, -483)
const NEEDLE_CHANNEL := Vector3(-20, 0.9, -455)
const CROWN_LANDING := Vector3(33, 0.9, -583)
const KETTLE_JETTY := Vector3(-158, 0.9, -401)
const LAMPWICK_QUAYS := Vector3(-179, 0.9, -714)

# Each channel pair brackets navigable water; lamps sit outside the lane.
const CHANNELS := {
	"grotto": [Vector3(51, 0, -328), Vector3(58, 0, -305)],
	"wrens_east": [Vector3(225, 0, -336), Vector3(225, 0, -284)],
	"needlehaven": [Vector3(-12, 0, -468), Vector3(-27, 0, -448)],
	"crown": [Vector3(11, 0, -544), Vector3(31, 0, -536)],
	"kettle_reef": [Vector3(-158, 0, -329), Vector3(-174, 0, -340)],
	"lampwick": [Vector3(-131, 0, -663), Vector3(-158, 0, -655)],
}

const BELLWATER_ID := "bellwater"
const BELLWATER := Vector3(-341, 0.9, -2348)
const BASIN_GATE := Vector3(28, 0.9, -1490)
const BASIN_PREVIEW := Vector3(64, 105, -1720)

static func basin_waypoint(pos: Vector3, returning: bool, lampwick: Vector3) -> Vector3:
	if returning:
		return BASIN_GATE if pos.z < BASIN_GATE.z - 145.0 else lampwick
	return BASIN_GATE if pos.z > BASIN_GATE.z + 22.0 else BELLWATER

# The Collective sits well west of the Kettle, at the end of two charted lanes.
const RAFT_ID := "far_lantern"
const OUTER_HOME_MARK := Vector3(58, 0.9, -249)
const OUTER_GATE := Vector3(-380, 0.9, -240)
const RAFT_REACH := Vector3(-740, 0.9, -423)
const RAFT_LEE := Vector3(-745, 0.9, -562)
const RAFT_ENTRY := Vector3(-1040, 0.9, -549)
const RAFT_DESK := Vector3(-1161, 0.9, -563)
const RAFT_FLOAT := Vector3(-1102, 0.9, -529)

# Kiln Bay lies across the east reach. The mouth and its lights face west.
const KILN_ID := "kiln_bay"
const KILN_GATE := Vector3(473, 0.9, -239)
const KILN_MOUTH := Vector3(865, 0.9, -252)
const KILN_WRECK := Vector3(1037, 0.9, -257)
const KILN_SLIP := Vector3(1149, 0.9, -261)
const KILN_TENDER := Vector3(1181, 0.9, -282)
const KILN_VENT := Vector3(956, 0.0, -368)

const KILN_GUEST_BERTH := Vector3(1200, 0.9, -247)

static func kiln_approach(pos: Vector3, destination: Vector3) -> Vector3:
	if pos.x < KILN_GATE.x - 45.0:
		return KILN_GATE
	if pos.x < KILN_MOUTH.x - 35.0:
		return KILN_MOUTH
	return destination


const WRENS_EAST_APPROACH := Vector3(225, 0.9, -310)

static func kiln_departure(pos: Vector3, destination: Vector3) -> Vector3:
	if pos.x > KILN_MOUTH.x + 32.0:
		return KILN_MOUTH
	if pos.x > KILN_GATE.x + 28.0:
		return KILN_GATE
	if pos.x > WRENS_EAST_APPROACH.x + 22.0:
		return WRENS_EAST_APPROACH
	return destination

# Surveyed approach anchors. Frames and lights sit outside the flying envelope.
const KILN_SOUTH_LEAD := Vector3(950, 150, 28)
const KILN_SOUTH_SLOT := Vector3(980, 150, -119)
const KILN_SOUTH_EXIT := Vector3(1016, 114, -217)
const KILN_ROLLOUT := Vector3(1050, 0.9, -240)
const KILN_MAST := Vector3(1120, 120, -246)
const KILN_COVERED := Vector3(1226, 0.9, -268)
const KILN_COVERED_ID := "kiln_covered_slip"
const KILN_GAUGE := Vector3(1071, 0.9, -304)

# Port Orlov crowns a sheer basalt crescent on the open NW rim, well clear of Bellwater Ranges and Far Lantern.
const ORLOV_ID := "port_orlov"
const ORLOV_SLIP := Vector3(-1180.0, 0.9, -1380.0)
const ORLOV_APPROACH := Vector3(-1045.0, 0.9, -1245.0)
const ORLOV_MAST := Vector3(-1192.0, 118.0, -1434.0)

# Dedicated deep-water buoy outside Wren's cove for mooring Sovereign-6 (or the displaced small boat).
const LAGOON_BUOY := Vector3(36.0, 0.9, -296.0)

# Dedicated racing pontoon slip north of The Bent Prop Tavern for Gannet Mk.II Skimmer (clear of Jack's runway).
const GANNET_SLIP := Vector3(-11.5, 0.9, -15.5)

# Dynamic tow/recovery mooring ID tracking the player's anchored Wayfarer Mobile Outpost Barge.
const WAYFARER_ID := "wayfarer"
