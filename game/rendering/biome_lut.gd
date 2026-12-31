extends RefCounted
## Sprint G1 · Per-Biome Procedural 16×16×16 Colour-Grade 3D LUT Builder & Blender.
## Produces four contrasting regional colour grades for WorldEnvironment.adjustment_color_correction
## (Sunbreak Shoals, Caldera Hot Springs, Red-Arch Pirate Reef, Cloud-Deck Citadel) and blends them
## smoothly when travelling across biome borders.

const Biomes = preload("res://game/biomes.gd")

const LUT_SIZE := 16

static var _profiles := {
	Biomes.SUNBREAK: {
		"shadow": Vector3(0.004, 0.012, 0.032),    # Cool Adriatic teal-indigo shadow shift
		"mid": Vector3(0.99, 1.01, 1.01),          # Clean sea-glass cyan & sunlit sand separation
		"hi": Vector3(0.014, 0.008, -0.012),       # Gentle warm cream sunlit shoulder
		"sat": 1.05,
	},
	Biomes.CALDERA: {
		"shadow": Vector3(0.022, 0.005, 0.026),    # Mineral plum-indigo shadow contrast
		"mid": Vector3(1.04, 0.99, 0.91),          # Golden geothermal ochre warmth
		"hi": Vector3(0.022, 0.010, -0.018),
		"sat": 1.06,
	},
	Biomes.PIRATE_REEF: {
		"shadow": Vector3(0.002, 0.008, 0.040),    # Crisp cobalt shadow bias
		"mid": Vector3(1.06, 0.95, 0.90),          # Terracotta sandstone contrast
		"hi": Vector3(0.018, 0.004, -0.016),
		"sat": 1.07,
	},
	Biomes.CITADEL: {
		"shadow": Vector3(0.005, 0.012, 0.044),    # Crisp alpine sapphire shadows
		"mid": Vector3(0.97, 1.00, 1.04),          # Cool slate clarity + brass contrast
		"hi": Vector3(0.008, 0.010, 0.014),
		"sat": 1.03,
	},
}

static func _grade_color(c: Vector3, prof: Dictionary) -> Vector3:
	var luma_w := Vector3(0.2126, 0.7152, 0.0722)
	var lum := clampf(c.dot(luma_w), 0.0, 1.0)
	var shadow_w := pow(1.0 - lum, 1.8)
	var hi_w := pow(lum, 1.8)
	var mid_col := Vector3(
		pow(c.x, 1.0 / maxf(0.5, float((prof["mid"] as Vector3).x))),
		pow(c.y, 1.0 / maxf(0.5, float((prof["mid"] as Vector3).y))),
		pow(c.z, 1.0 / maxf(0.5, float((prof["mid"] as Vector3).z)))
	)
	var graded := mid_col + (prof["shadow"] as Vector3) * shadow_w + (prof["hi"] as Vector3) * hi_w
	var g_lum: float = graded.dot(luma_w)
	graded = Vector3(g_lum, g_lum, g_lum).lerp(graded, float(prof["sat"]))
	return Vector3(clampf(graded.x, 0.0, 1.0), clampf(graded.y, 0.0, 1.0), clampf(graded.z, 0.0, 1.0))

static func blend_profile(weights: Dictionary) -> Dictionary:
	var sh := Vector3.ZERO
	var mid := Vector3.ZERO
	var hi := Vector3.ZERO
	var sat := 0.0
	for k in [Biomes.SUNBREAK, Biomes.CALDERA, Biomes.PIRATE_REEF, Biomes.CITADEL]:
		var wt := float(weights.get(k, 0.0))
		var p: Dictionary = _profiles[k]
		sh += (p["shadow"] as Vector3) * wt
		mid += (p["mid"] as Vector3) * wt
		hi += (p["hi"] as Vector3) * wt
		sat += float(p["sat"]) * wt
	return {"shadow": sh, "mid": mid, "hi": hi, "sat": sat}

static func build_lut_data(prof: Dictionary) -> Array[Image]:
	var slices: Array[Image] = []
	var denom := float(LUT_SIZE - 1)
	for b_i in LUT_SIZE:
		var img := Image.create(LUT_SIZE, LUT_SIZE, false, Image.FORMAT_RGB8)
		var b := float(b_i) / denom
		for g_i in LUT_SIZE:
			var g := float(g_i) / denom
			for r_i in LUT_SIZE:
				var r := float(r_i) / denom
				var col := _grade_color(Vector3(r, g, b), prof)
				img.set_pixel(r_i, g_i, Color(col.x, col.y, col.z, 1.0))
		slices.append(img)
	return slices

static func sample_biome_mid(biome_id: String) -> Color:
	var prof: Dictionary = _profiles.get(biome_id, _profiles[Biomes.SUNBREAK])
	var col := _grade_color(Vector3(0.5, 0.5, 0.5), prof)
	return Color(col.x, col.y, col.z, 1.0)

static func sample_blended_mid(weights: Dictionary) -> Color:
	var col := _grade_color(Vector3(0.5, 0.5, 0.5), blend_profile(weights))
	return Color(col.x, col.y, col.z, 1.0)
static func create_for_biome(biome_id: String) -> ImageTexture3D:
	var prof: Dictionary = _profiles.get(biome_id, _profiles[Biomes.SUNBREAK])
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, LUT_SIZE, LUT_SIZE, LUT_SIZE, false, build_lut_data(prof))
	return tex

static func create_blended(weights: Dictionary) -> ImageTexture3D:
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, LUT_SIZE, LUT_SIZE, LUT_SIZE, false, build_lut_data(blend_profile(weights)))
	return tex

static func update_blended(tex: ImageTexture3D, weights: Dictionary) -> void:
	if tex == null:
		return
	tex.update(build_lut_data(blend_profile(weights)))
