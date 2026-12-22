extends "res://game/terrain/archipelago.gd"

func _ready() -> void:
	# Monumental terraced earth-and-basalt mesas enclosing Bellwater Basin with flat green Crown
	# plateaus, a coastal sea-cave nook on the eastern bluff, and Claimable Mesa Base #3 on the
	# western headland overlooking the shipping channel. Navigable lanes stay completely clear.
	var rock_mat := shared_rock_material()
	const MASSES := [
		[Vector3(-520, -12, -1540), Vector2(288, 120), 248, 3.3],
		[Vector3(-652, -13, -1710), Vector2(265, 195), 320, 4.1],
		[Vector3(-797, -14, -1990), Vector2(268, 220), 395, 1.7],
		[Vector3(-825, -16, -2300), Vector2(218, 260), 355, 2.3],
		[Vector3(-807, -15, -2620), Vector2(288, 224), 420, 3.3],
		[Vector3(-574, -18, -2895), Vector2(286, 226), 440, 0.6],
		[Vector3(-292, -18, -3060), Vector2(240, 188), 495, 4.0],
		[Vector3(13, -18, -3115), Vector2(248, 236), 442, 5.3],
		[Vector3(317, -18, -3110), Vector2(246, 238), 510, 2.6],
		[Vector3(535, -13, -2850), Vector2(245, 232), 385, 3.8],
		[Vector3(775, -12, -2605), Vector2(266, 214), 320, 2.1],
		[Vector3(813, -12, -2260), Vector2(238, 230), 372, 0.9],
		[Vector3(743, -12, -1980), Vector2(252, 212), 252, 5.2],
		[Vector3(601, -12, -1650), Vector2(274, 148), 282, 0.8],
		[Vector3(463, -10, -1525), Vector2(235, 92), 186, 3.1],
	]
	for i in MASSES.size():
		var spec: Array = MASSES[i]
		mesa_landform("Basin Mass %02d" % i, spec[0], spec[1], spec[2], spec[3], 44, 20, 0.68, 0.36).material_override = rock_mat

	# Stepped coastal headlands & bluffs fronting the grand basin walls:
	# - (-447, -5, -1885) forms the flat green plateau at y = 127.0 m for Claimable Mesa Base #3!
	# - (292, -4, -1835) carves an east-bank cove nook cradling Bellwater Sea-Cave Grotto!
	for spec in [
		[Vector3(-314, -5, -1630), Vector2(58, 50), 92.0, 2.0, 0.66, -999.0, 0.0],
		[Vector3(-447, -5, -1885), Vector2(72, 56), 132.0, 1.6, 0.78, -999.0, 0.0],
		[Vector3(-480, -6, -2764), Vector2(114, 70), 68.0, 4.4, 0.70, -999.0, 0.0],
		[Vector3(-83, -7, -2850), Vector2(112, 76), 160.0, 5.1, 0.72, -999.0, 0.0],
		[Vector3(161, -6, -2842), Vector2(82, 76), 114.0, 2.2, 0.68, -999.0, 0.0],
		[Vector3(540, -5, -2365), Vector2(66, 58), 44.0, 2.3, 0.64, -999.0, 0.0],
		[Vector3(397, -5, -2200), Vector2(56, 68), 68.0, 1.8, 0.66, -999.0, 0.0],
		[Vector3(294, -4, -1835), Vector2(50, 58), 76.0, 2.5, 0.64, PI, 0.22],
		[Vector3(439, -5, -1320), Vector2(68, 54), 84.0, 3.7, 0.66, -999.0, 0.0],
		[Vector3(-213, -5, -1210), Vector2(46, 36), 72.0, 2.7, 0.64, -999.0, 0.0],
		[Vector3(-282, -5, -1240), Vector2(38, 32), 39.0, 0.9, 0.60, -999.0, 0.0],
	]:
		mesa_landform("Basin Spur", spec[0], spec[1], spec[2], spec[3], 32, 16, spec[4], 0.36, spec[5], spec[6]).material_override = rock_mat
