extends RefCounted
## Shared deterministic ocean swell sampler for gentle wave bobbing and slope.
## Sheltered harbour coves damp the swell automatically; gameplay collision
## continues to use the stable flat waterline datum.

const SHELTER_CENTERS := [
	Vector2(-320.0, 635.0),  # First Light Bay wharf & cove
	Vector2(0.0, 10.0),      # Barnacle Jack's
	Vector2(106.0, -343.0),  # Wren's Grotto
	Vector2(138.0, -310.0),  # Iona's slip
	Vector2(-132.0, -685.0), # Lampwick inlet
	Vector2(-325.0, -2340.0),# Bellwater quays
	Vector2(-1205.0, -582.0),# Far Lantern
	Vector2(1148.0, -261.0), # Kiln Bay caldera
]

static func shelter_factor(xz: Vector2) -> float:
	var factor := 1.0
	for port in SHELTER_CENTERS:
		var d := xz.distance_to(port)
		if d < 160.0:
			factor = minf(factor, lerpf(0.28, 1.0, smoothstep(26.0, 155.0, d)))
	# Match GPU water shaders' sheltered Lanternmouth Bay basin (-5320, 915)
	var d_lm := xz.distance_to(Vector2(-5320.0, 915.0))
	if d_lm < 440.0:
		factor = minf(factor, lerpf(0.22, 1.0, smoothstep(220.0, 440.0, d_lm)))
	return factor

static func sample(xz: Vector2, t: float, storm_scale := 1.0) -> Dictionary:
	var calm := shelter_factor(xz)
	var amp := calm * lerpf(1.0, storm_scale, smoothstep(0.30, 0.95, calm))
	# Four non-orthogonal wave components with irrational ratios to avoid grid repetition.
	var p1 := xz.x * 0.137 + xz.y * 0.089 - t * 1.18
	var p2 := xz.x * -0.071 + xz.y * 0.211 - t * 1.47
	var p3 := xz.x * 0.263 - xz.y * 0.173 + t * 1.83
	var p4 := xz.x * -0.191 - xz.y * 0.317 - t * 2.21
	var h := (sin(p1) * 0.095 + sin(p2) * 0.055 + sin(p3) * 0.028 + sin(p4) * 0.014) * amp
	var dhdx := (cos(p1) * 0.095 * 0.137 + cos(p2) * 0.055 * -0.071 + cos(p3) * 0.028 * 0.263 + cos(p4) * 0.014 * -0.191) * amp
	var dhdz := (cos(p1) * 0.095 * 0.089 + cos(p2) * 0.055 * 0.211 + cos(p3) * 0.028 * -0.173 + cos(p4) * 0.014 * -0.317) * amp
	return {"height": h, "slope": Vector2(dhdx, dhdz), "calm": calm}

static func height_at(xz: Vector2, t: float) -> float:
	return float(sample(xz, t)["height"])
