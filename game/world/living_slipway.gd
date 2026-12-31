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

const SUNBREAK_BEACH_CENTER := Vector2(-78.0, 21.0)
const SUNBREAK_BEACH_RX := 21.5
const SUNBREAK_BEACH_RZ := 20.5

## Single mathematical source of truth for Sunbreak West Sandbar beach west of Barnacle Jack's pontoons.
## Shared identically by GrandRegions' procedural ArrayMesh, ConcavePolygonShape3D collider, and PilotWalk.
static func sunbreak_west_beach_height(wx: float, wz: float) -> float:
	var dx := (wx - SUNBREAK_BEACH_CENTER.x) / SUNBREAK_BEACH_RX
	var dz := (wz - SUNBREAK_BEACH_CENTER.y) / SUNBREAK_BEACH_RZ
	var r := sqrt(dx * dx + dz * dz)
	var ang := atan2(wz - SUNBREAK_BEACH_CENTER.y, wx - SUNBREAK_BEACH_CENTER.x)
	var wobble := (sin(ang * 3.0 - 0.5) * 0.032 + cos(ang * 5.0 + 0.8) * 0.018) * smoothstep(0.65, 1.05, r)
	var re := maxf(0.0, r + wobble)
	if re <= 0.72:
		var t_c := re / 0.72
		return lerpf(3.45, 2.55, t_c * t_c)
	if re <= 1.18:
		var t_d := (re - 0.72) / 0.46
		return lerpf(2.55, 0.0, smoothstep(0.0, 1.0, t_d))
	if re <= 1.38:
		var t_w := (re - 1.18) / 0.20
		return lerpf(0.0, -0.72, t_w)
	if re <= 1.62:
		var t_s := (re - 1.38) / 0.24
		return lerpf(-0.72, -2.40, smoothstep(0.0, 1.0, t_s))
	return -2.40

static func sunbreak_beach_walk_floor(p: Vector3, include_wade := false) -> float:
	if absf(p.x - SUNBREAK_BEACH_CENTER.x) > 42.0 or absf(p.z - SUNBREAK_BEACH_CENTER.y) > 40.0:
		return -1000.0
	var h := sunbreak_west_beach_height(p.x, p.z)
	var min_h := -0.58 if include_wade else 0.02
	if h < min_h:
		return -1000.0
	return h

static func _on_bridge_span(p: Vector3, a: Vector3, b: Vector3, hw := 1.45) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var len_sq := ab.length_squared()
	if len_sq < 0.01:
		return -1000.0
	var t := Vector2(p.x - a.x, p.z - a.z).dot(ab) / len_sq
	if t < -0.14 or t > 1.14:
		return -1000.0
	var tc := clampf(t, 0.0, 1.0)
	var proj := Vector2(a.x, a.z) + ab * tc
	if Vector2(p.x - proj.x, p.z - proj.y).length() > hw:
		return -1000.0
	return lerpf(a.y, b.y, tc)

## Legacy-compatible floor query using `p.y` as the player's current elevation and returning `default_y` when off-surface.
static func walkable_floor_y(p: Vector3, default_y := -1000.0, include_wade := false) -> float:
	var h := walkable_floor_near(p, p.y, include_wade)
	return h if h > -100.0 else default_y

## Walkable floor height across Barnacle Jack's dock, Living Drydock, The Bent Prop (ground, stairs &
## 2nd-storey balcony), and the Sunbreak pontoon village + west sandy beach. Respects `current_y` so
## ground walkers under the Bent Prop balcony never snap up to 4.65 m.
static func walkable_floor_near(p: Vector3, current_y: float, include_wade := false) -> float:
	if p.x < -125.0 or p.x > 12.0 or p.z < -30.0 or p.z > 65.0:
		return -1000.0
	var candidates: Array[float] = []

	# 1. Barnacle Jack's main dock planks (x in [-12.5, -5.5], z in [-3.8, 15.6])
	if p.x >= -12.5 and p.x <= -5.5 and p.z >= -3.8 and p.z <= 15.6:
		candidates.append(0.98)

	# 2. Barnacle Jack's shed deck & porch apron (x in [-21.2, -12.3], z in [6.8, 17.2], excluding solid shed walls)
	if p.x >= -21.2 and p.x <= -12.3 and p.z >= 6.8 and p.z <= 17.2:
		var in_shed := p.x >= -19.95 and p.x <= -14.05 and p.z >= 8.35 and p.z <= 15.65
		if not in_shed:
			candidates.append(1.22)

	# 3. Living Floating Drydock pontoon deck (x in [-23.2, -5.8], z in [12.7, 33.3], excluding boiler & cradle boat)
	if p.x >= -23.2 and p.x <= -5.8 and p.z >= 12.7 and p.z <= 33.3:
		var in_boiler := Vector2(p.x - (-11.7), p.z - 18.4).length() <= 1.45
		var in_cradle := p.x >= -17.8 and p.x <= -12.6 and p.z >= 23.4 and p.z <= 30.8
		if not in_boiler and not in_cradle:
			candidates.append(1.15)

	# 4. The Bent Prop ground pontoon raft & gangway (excluding solid watchtower cabin & exterior staircase footprint)
	var on_stair_foot := p.x >= -19.2 and p.x <= -16.1 and p.z >= 0.7 and p.z <= 6.5
	if p.x >= -29.3 and p.x <= -14.7 and p.z >= -12.4 and p.z <= 3.4:
		var in_cabin := p.x >= -22.1 and p.x <= -16.3 and p.z >= -11.4 and p.z <= -4.4
		if not in_cabin and not on_stair_foot:
			candidates.append(1.16)
	if p.x >= -18.8 and p.x <= -14.4 and p.z >= 2.2 and p.z <= 13.0 and not on_stair_foot:
		candidates.append(1.16)

	# 5. The Bent Prop exterior staircase (z: 6.5 -> 0.8 climbs 1.16 -> 4.65) and 2nd-storey balcony (4.65 m)
	if on_stair_foot:
		candidates.append(lerpf(1.16, 4.65, clampf((6.5 - p.z) / 5.7, 0.0, 1.0)))
	if p.x >= -27.2 and p.x <= -16.6 and p.z >= -10.4 and p.z <= 1.0:
		var in_upper_tower := p.x >= -21.9 and p.x <= -16.6 and p.z >= -10.4 and p.z <= -4.75
		if not in_upper_tower:
			candidates.append(4.65)

	# 6. Sunbreak Pontoon Homes (4 floating timber decks, excluding central cabins) & connecting rope bridges
	for pc in [Vector3(-34.0, 1.22, 16.0), Vector3(-47.0, 1.22, 6.0), Vector3(-44.0, 1.22, 31.0), Vector3(-32.0, 1.22, -17.0)]:
		var lp_x := absf(p.x - pc.x)
		var lp_z := absf(p.z - pc.z)
		if lp_x <= 5.8 and lp_z <= 5.3:
			if not (lp_x <= 3.1 and lp_z <= 2.8):
				candidates.append(pc.y)
	for sp in [
		[Vector3(-21.0, 1.22, 13.0), Vector3(-28.5, 1.22, 15.5)],
		[Vector3(-38.0, 1.22, 12.0), Vector3(-43.0, 1.22, 9.0)],
		[Vector3(-36.0, 1.22, 21.0), Vector3(-41.5, 1.22, 27.0)],
		[Vector3(-48.0, 1.22, 11.0), Vector3(-56.5, 1.55, 16.5)],
	]:
		var by := _on_bridge_span(p, sp[0], sp[1], 1.55)
		if by > -100.0:
			candidates.append(by)

	# 7. Sunbreak West Sandbar sandy beach & shallow wading shelf
	var sb_h := sunbreak_beach_walk_floor(p, include_wade)
	if sb_h > -100.0:
		candidates.append(sb_h)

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
		if diff <= 2.35 and diff < best_diff:
			best_diff = diff
			best_y = cy
	return best_y

static func surface_name(p: Vector3) -> String:
	if p.x < -125.0 or p.x > 12.0 or p.z < -30.0 or p.z > 65.0:
		return ""
	if p.x >= -27.2 and p.x <= -16.6 and p.z >= -10.4 and p.z <= 1.0 and p.y >= 3.2:
		return "The Bent Prop · Upper Balcony"
	if p.x >= -29.3 and p.x <= -14.5 and p.z >= -12.4 and p.z <= 7.0:
		return "The Bent Prop · Tavern Deck"
	if p.x >= -23.2 and p.x <= -5.8 and p.z >= 15.6 and p.z <= 33.3:
		return "Living Floating Drydock"
	if p.x >= -21.2 and p.x <= -5.5 and p.z >= -3.8 and p.z <= 17.2:
		return "Barnacle Jack's Yard"
	if sunbreak_beach_walk_floor(p, true) > -100.0:
		return "Sunbreak Shoals Shallows" if p.y < 0.12 else "Sunbreak West Beach"
	if walkable_floor_y(p, p.y, true) > -100.0:
		return "Sunbreak Pontoon Village"
	return ""
