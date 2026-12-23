extends RefCounted
## Authored layout and ambient animation state for the Living Slipway harbour beside Barnacle Jack's.
## Ported from the archived V1 `living_harbour.gd` (tag `v-pilot-adventure-final`) with every payout,
## wager and mission field removed. It now only drives scenery: the drydock welder's ambient arc bursts,
## the reef fumarole cycle, the passing LZ-4 Argent Spire zeppelin and the tavern's walkable floors.

const REEF_DERRICK_POS := Vector3(16.0, 0.9, 44.0)
const REEF_VENT_CENTER := Vector3(25.5, 0.0, 49.5)
const DRYDOCK_CRADLE_POS := Vector3(-15.2, 0.9, 26.8)
const BOILER_POS := Vector3(-17.8, 1.35, 13.8)
const TAVERN_ORIGIN := Vector3(-22.0, 0.0, -4.5)
const TAVERN_BALCONY_POS := Vector3(-21.5, 4.65, -4.5)

# Ambient scenery state read by living_harbour_view.gd (never saved).
var relic_state := "submerged"
var relic_progress := 0.0
var cradle_timer := 0.0
var vent_cycle := 0.0

func tick(dt: float) -> void:
	vent_cycle = fposmod(vent_cycle + dt, 6.0)

## Deterministic volcanic reef fumarole cycle: calm → warning → erupting every 6 s.
func vent_phase() -> String:
	var c := fposmod(vent_cycle, 6.0)
	if c >= 4.60:
		return "erupting"
	if c >= 3.45:
		return "warning"
	return "calm"

func cradle_lift_height() -> float:
	return 0.0

## Ambient shipwright welding bursts on the drydock cradle every few seconds.
func weld_arc_intensity(clock: float) -> float:
	var cyc := fposmod(clock, 7.5)
	if not ((cyc >= 0.6 and cyc <= 2.9) or (cyc >= 4.1 and cyc <= 5.8)):
		return 0.0
	return clampf(0.55 + 0.45 * absf(sin(clock * 37.0) * cos(clock * 23.0)), 0.0, 1.6)

## Deterministic low harbour pass for the 186 m silver rigid zeppelin LZ-4 Argent Spire.
static func zeppelin_pos(clock: float) -> Vector3:
	var ang := clock * 0.016 - 2.09
	var x := -38.0 + cos(ang) * 115.0
	var z := -46.0 + sin(ang - 1.55) * 95.0
	var y := 55.0 + sin(clock * 0.35) * 1.8
	return Vector3(x, y, z)

static func zeppelin_yaw(clock: float) -> float:
	var d := zeppelin_pos(clock + 0.25) - zeppelin_pos(clock)
	return atan2(d.x, -d.z)

static func zeppelin_mooring_rings(clock: float) -> Array[Vector3]:
	var zp := zeppelin_pos(clock)
	var zyaw := zeppelin_yaw(clock)
	var fwd := Vector3(sin(zyaw), 0.0, -cos(zyaw))
	var right := Vector3(cos(zyaw), 0.0, sin(zyaw))
	var sway := sin(clock * 1.35) * 1.5
	return [
		zp + fwd * 28.0 - Vector3.UP * 20.5 + right * sway,
		zp - fwd * 4.0 - Vector3.UP * 22.0 - right * (sway * 0.8),
		zp - fwd * 36.0 - Vector3.UP * 20.0 + right * (sway * 1.1),
	]

## Walkable floor height on The Bent Prop's 2nd-storey balcony and exterior staircase.
static func walkable_floor_y(p: Vector3, default_y: float) -> float:
	if p.x >= -27.2 and p.x <= -16.6 and p.z >= -10.4 and p.z <= 0.9:
		return 4.65
	if p.x >= -20.2 and p.x <= -15.2 and p.z >= 0.8 and p.z <= 6.8:
		return lerpf(1.15, 4.65, clampf((6.6 - p.z) / 5.7, 0.0, 1.0))
	return default_y
