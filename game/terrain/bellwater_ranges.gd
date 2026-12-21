extends "res://game/terrain/archipelago.gd"

const BasinStone = preload("res://game/terrain/bellwater_stone.gdshader")

func _ready() -> void:
	# The entry bends between two headlands. The stepped western city shelf
	# faces an industrial shore and the tall ridges close the far horizon.
	const MASSES := [
		[Vector3(-520, -12, -1540), Vector2(318, 130), 263, 3.3],
		[Vector3(-652, -13, -1710), Vector2(289, 212), 340, 4.1],
		[Vector3(-797, -14, -1990), Vector2(286, 238), 424, 1.7],
		[Vector3(-825, -16, -2300), Vector2(232, 286), 375, 2.3],
		[Vector3(-807, -15, -2620), Vector2(310, 244), 447, 3.3],
		[Vector3(-574, -18, -2895), Vector2(309, 246), 466, 0.6],
		[Vector3(-292, -18, -3060), Vector2(258, 202), 523, 4.0],
		[Vector3(13, -18, -3115), Vector2(267, 255), 465, 5.3],
		[Vector3(317, -18, -3110), Vector2(265, 256), 542, 2.6],
		[Vector3(535, -13, -2850), Vector2(264, 252), 406, 3.8],
		[Vector3(775, -12, -2605), Vector2(287, 232), 337, 2.1],
		[Vector3(813, -12, -2260), Vector2(256, 249), 392, 0.9],
		[Vector3(743, -12, -1980), Vector2(272, 230), 265, 5.2],
		[Vector3(601, -12, -1650), Vector2(296, 160), 297, 0.8],
		[Vector3(463, -10, -1525), Vector2(253, 99), 197, 3.1],
	]
	for i in MASSES.size():
		var spec: Array = MASSES[i]
		landform("Basin Mass %02d" % i, spec[0], spec[1], spec[2], spec[3], 48, 24)
	# Offset spurs give lighter near profiles in front of much higher ridges.
	for spec in [
		[Vector3(-314,-5,-1630), Vector2(66,57), 93.0, 2.0],
		[Vector3(-447,-5,-1885), Vector2(72,55), 132.0, 1.6],
		[Vector3(-480,-6,-2764), Vector2(125,76), 68.0, 4.4],
		[Vector3(-83,-7,-2850), Vector2(124,84), 164.0, 5.1],
		[Vector3(161,-6,-2842), Vector2(91,85), 116.0, 2.2],
		[Vector3(540,-5,-2365), Vector2(72,63), 44.0, 2.3],
		[Vector3(397,-5,-2200), Vector2(62,76), 69.0, 1.8],
		[Vector3(275,-4,-1835), Vector2(48,64), 74.0, 2.5],
		[Vector3(439,-5,-1320), Vector2(76,59), 84.0, 3.7],
		[Vector3(-213,-5,-1210), Vector2(51,40), 72.0, 2.7],
		[Vector3(-282,-5,-1240), Vector2(41,36), 39.0, 0.9],
	]:
		landform("Basin Spur", spec[0], spec[1], spec[2], spec[3], 32, 16)

	var stone := ShaderMaterial.new()
	stone.shader = BasinStone
	for mesh in get_children():
		mesh.material_override = stone
