extends RefCounted
## Authored layout of the Blackwater canyon, Emerald Lagoon and subterranean cave airbase.
## Ported from the archived V2 `smuggler_run.gd` (tag `v-pilot-adventure-final`) with the run timer,
## bonus payouts and contraband removed. Only scenery geometry and ambient motion remain.

const CORRIDOR_X := -780.0
const DREADNOUGHT_HOME := Vector3(-780.0, 224.0, 1175.0)
const SPEED_GATES := [
	Vector3(-772.0, 148.0, 1380.0),
	Vector3(-788.0, 104.0, 1580.0),
	Vector3(-780.0, 62.0, 1780.0),
]
const ARCH_CENTER := Vector3(-780.0, 28.0, 1950.0)
const EMERALD_TOUCHDOWN := Vector3(-780.0, 0.9, 2110.0)
const BLAST_DOOR_POS := Vector3(-780.0, 0.9, 2270.0)
const CAVE_SLIP_POS := Vector3(-780.0, 0.9, 2390.0)
const BRUNO_DOCK_POS := Vector3(-761.2, 1.18, 2388.0)

static func dreadnought_pos(clock: float) -> Vector3:
	return DREADNOUGHT_HOME + Vector3(sin(clock * 0.14) * 14.0, sin(clock * 0.32) * 2.4, cos(clock * 0.11) * 9.0)

static func dreadnought_yaw(clock: float) -> float:
	return 1.32 + sin(clock * 0.10) * 0.08

## Smooth 0.18..1.0 opening ratio for the 26 m timber blast-doors as a craft approaches.
static func blast_door_open_ratio(plane_pos: Vector3) -> float:
	var hd := Vector2(plane_pos.x - BLAST_DOOR_POS.x, plane_pos.z - BLAST_DOOR_POS.z).length()
	if plane_pos.z > BLAST_DOOR_POS.z - 85.0 and plane_pos.z < 2495.0 and absf(plane_pos.x - CORRIDOR_X) < 62.0:
		return 1.0
	return clampf(0.18 + 0.82 * (1.0 - smoothstep(75.0, 290.0, hd)), 0.18, 1.0)

static func is_inside_cave(pos: Vector3) -> bool:
	return absf(pos.x - CORRIDOR_X) < 31.0 and pos.z >= 2270.0 and pos.z <= 2485.0 and pos.y <= 34.0

static func is_in_canyon_or_cove(pos: Vector3) -> bool:
	return absf(pos.x - CORRIDOR_X) < 135.0 and pos.z >= 1240.0 and pos.z <= 2490.0

## Walkable timber docks flanking the cave's central canal (returns -1000 when off the docks).
static func walkable_cave_floor_y(p: Vector3, current_y: float) -> float:
	if p.z >= 2274.0 and p.z <= 2474.0:
		if (p.x >= -808.0 and p.x <= -796.5) or (p.x >= -763.5 and p.x <= -752.0) or (p.z >= 2444.0 and p.x >= -808.0 and p.x <= -752.0):
			if current_y <= 4.5:
				return 1.18
	return -1000.0
