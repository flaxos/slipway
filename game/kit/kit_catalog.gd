extends RefCounted
## Central catalog of snap-fit KitPiece harbor modules.
## Starts with the 10 Sprint P2 pieces and scales cleanly through P3-P10 and W2.

const KitPiece = preload("res://game/kit/kit_piece.gd")

const STARTER_IDS := [
	"piling_post",
	"wharf_deck",
	"walkway_ramp",
	"rope_bridge",
	"stairs_flight",
	"pylon_post",
	"crane_davit",
	"workbench_shed",
	"fuel_pump_dock",
	"watch_lantern_shack",
]

static var _cache: Dictionary = {}

static func _cardinal_sockets(half_x: float, half_z: float, y: float, accepts: Array) -> Array:
	return [
		{"id": "n", "offset": Vector3(0.0, y, -half_z), "dir": Vector3(0.0, 0.0, -1.0), "accepts": accepts},
		{"id": "s", "offset": Vector3(0.0, y, half_z), "dir": Vector3(0.0, 0.0, 1.0), "accepts": accepts},
		{"id": "e", "offset": Vector3(half_x, y, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": accepts},
		{"id": "w", "offset": Vector3(-half_x, y, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": accepts},
	]

static func _specs() -> Array[Dictionary]:
	var deck_links := ["dock", "walkway", "bridge", "rig_mount", "building", "fuel", "turret", "piling"]
	var upper_links := ["dock", "walkway", "bridge", "building", "rig_mount", "turret"]
	return [
		{
			"id": "piling_post",
			"display_name": "Timber Piling Bent",
			"category": "dock",
			"summary": "Heavy brine-cured log bent driven into cove silt; braces outer wharf extensions.",
			"cost": {"driftwood": 1},
			"footprint": Vector3(2.4, 4.2, 2.4),
			"walkable_half": Vector2(1.1, 1.1),
			"walkable_top_y": 0.0,
			"max_hp": 120,
			"function_tags": ["piling", "dock_support"],
			"sockets": _cardinal_sockets(1.1, 1.1, 0.0, ["dock", "walkway"]),
		},
		{
			"id": "wharf_deck",
			"display_name": "Wharf Deck Bay",
			"category": "dock",
			"summary": "4x4 m snapped timber harbour bay with heavy stringers and N/S/E/W wharf sockets.",
			"cost": {"driftwood": 2},
			"footprint": Vector3(4.0, 1.6, 4.0),
			"walkable_half": Vector2(2.0, 2.0),
			"walkable_top_y": 0.0,
			"max_hp": 110,
			"function_tags": ["dock"],
			"sockets": _cardinal_sockets(2.0, 2.0, 0.0, deck_links) + [
				{"id": "top", "offset": Vector3(0.0, 0.0, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": ["rig_mount", "crane", "workbench", "fuel", "building", "turret", "tavern", "market", "warehouse", "mast"]},
			],
		},
		{
			"id": "walkway_ramp",
			"display_name": "Rope-Rail Walkway",
			"category": "dock",
			"summary": "3x4 m narrow timber boardwalk strung with hempen hand-lines.",
			"cost": {"driftwood": 2},
			"footprint": Vector3(3.0, 1.6, 4.0),
			"walkable_half": Vector2(1.5, 2.0),
			"walkable_top_y": 0.0,
			"max_hp": 90,
			"function_tags": ["walkway", "dock"],
			"sockets": [
				{"id": "n", "offset": Vector3(0.0, 0.0, -2.0), "dir": Vector3(0.0, 0.0, -1.0), "accepts": deck_links},
				{"id": "s", "offset": Vector3(0.0, 0.0, 2.0), "dir": Vector3(0.0, 0.0, 1.0), "accepts": deck_links},
			],
		},
		{
			"id": "rope_bridge",
			"display_name": "Suspension Rope Bridge",
			"category": "dock",
			"summary": "6 m sagging plank span on catenary hemp hawsers bridging piers and rocks.",
			"cost": {"driftwood": 2, "rope": 1},
			"footprint": Vector3(2.4, 2.2, 6.0),
			"walkable_half": Vector2(1.2, 3.0),
			"walkable_top_y": 0.0,
			"max_hp": 85,
			"function_tags": ["bridge", "walkway"],
			"sockets": [
				{"id": "n", "offset": Vector3(0.0, 0.0, -3.0), "dir": Vector3(0.0, 0.0, -1.0), "accepts": deck_links},
				{"id": "s", "offset": Vector3(0.0, 0.0, 3.0), "dir": Vector3(0.0, 0.0, 1.0), "accepts": deck_links},
			],
		},
		{
			"id": "stairs_flight",
			"display_name": "Timber Boarding Stairs",
			"category": "dock",
			"summary": "Stepped 2.4 m vertical stair run with bottom and upper-tier landing sockets.",
			"cost": {"driftwood": 2},
			"footprint": Vector3(2.6, 2.6, 4.0),
			"walkable_half": Vector2(1.3, 2.0),
			"walkable_top_y": 0.0,
			"ramp_slope_z": true,
			"ramp_rise_y": 2.4,
			"max_hp": 95,
			"function_tags": ["stairs", "walkway"],
			"sockets": [
				{"id": "bot", "offset": Vector3(0.0, 0.0, 2.0), "dir": Vector3(0.0, 0.0, 1.0), "accepts": deck_links},
				{"id": "top", "offset": Vector3(0.0, 2.4, -2.0), "dir": Vector3(0.0, 0.0, -1.0), "accepts": upper_links},
			],
		},
		{
			"id": "pylon_post",
			"display_name": "Rigging Winch Pylon",
			"category": "rigging",
			"summary": "Braced timber A-frame pylon with brass pulley sheave for hauling lines.",
			"cost": {"driftwood": 1, "scrap": 1},
			"footprint": Vector3(1.8, 4.2, 1.8),
			"walkable_half": Vector2.ZERO,
			"max_hp": 120,
			"function_tags": ["rig_mount", "rig_node"],
			"sockets": _cardinal_sockets(0.9, 0.9, 0.0, ["dock", "walkway"]),
		},
		{
			"id": "crane_davit",
			"display_name": "Wharf Slewing Crane",
			"category": "rigging",
			"summary": "Riveted iron-and-oak derrick crane that hoists heavy salvage crates onto docks.",
			"cost": {"driftwood": 2, "scrap": 2},
			"footprint": Vector3(2.8, 5.8, 2.8),
			"walkable_half": Vector2(1.2, 1.2),
			"walkable_top_y": 0.0,
			"max_hp": 140,
			"function_tags": ["crane", "rig_node", "dock"],
			"sockets": _cardinal_sockets(1.4, 1.4, 0.0, ["dock", "walkway"]),
		},
		{
			"id": "workbench_shed",
			"display_name": "Shipwright Workbench",
			"category": "industry",
			"summary": "Covered saw-horse & anvil bench crafting planks, rope, copper fittings, and hull kits.",
			"cost": {"driftwood": 3, "scrap": 2},
			"footprint": Vector3(4.0, 3.2, 4.0),
			"walkable_half": Vector2(2.0, 2.0),
			"walkable_top_y": 0.0,
			"max_hp": 150,
			"function_tags": ["workbench", "building"],
			"sockets": _cardinal_sockets(2.0, 2.0, 0.0, deck_links),
		},
		{
			"id": "fuel_pump_dock",
			"display_name": "Fuel Dock & Brazier Pump",
			"category": "industry",
			"summary": "Copper fuel drum rack, hand-pump & glowing dock beacon that calls in visiting seaplanes.",
			"cost": {"driftwood": 2, "scrap": 2},
			"footprint": Vector3(4.0, 3.4, 4.0),
			"walkable_half": Vector2(2.0, 2.0),
			"walkable_top_y": 0.0,
			"max_hp": 135,
			"function_tags": ["fuel", "dock", "building"],
			"sockets": _cardinal_sockets(2.0, 2.0, 0.0, deck_links),
		},
		{
			"id": "watch_lantern_shack",
			"display_name": "Harbour Watch Shack",
			"category": "shelter",
			"summary": "Gabled timber deckhouse with terracotta shingles, lantern porch, and crew bunk.",
			"cost": {"driftwood": 4, "scrap": 2},
			"footprint": Vector3(4.0, 3.8, 4.0),
			"walkable_half": Vector2(2.0, 2.0),
			"walkable_top_y": 0.0,
			"max_hp": 160,
			"function_tags": ["shelter", "lookout", "building"],
			"sockets": _cardinal_sockets(2.0, 2.0, 0.0, deck_links),
		},
		{
			"id": "brass_slip_winch",
			"display_name": "Brass Slipway Winch",
			"category": "industry",
			"summary": "Workbench-crafted bronze steam winch & hauling rail for heavy boats and salvage.",
			"cost": {"planks": 2, "brass": 1, "fittings": 1},
			"footprint": Vector3(4.0, 2.8, 4.0),
			"walkable_half": Vector2(2.0, 2.0),
			"walkable_top_y": 0.0,
			"max_hp": 165,
			"function_tags": ["winch", "dock", "rig_mount", "building"],
			"sockets": _cardinal_sockets(2.0, 2.0, 0.0, deck_links),
		},
		{
			"id": "covered_pier",
			"display_name": "Covered Timber Pier",
			"category": "dock",
			"summary": "Milled-plank pier topped with striped terracotta-and-sailcloth cargo shelter.",
			"cost": {"planks": 3, "rope": 1, "fittings": 1},
			"footprint": Vector3(4.0, 3.6, 4.0),
			"walkable_half": Vector2(2.0, 2.0),
			"walkable_top_y": 0.0,
			"max_hp": 175,
			"function_tags": ["dock", "market_stall", "building"],
			"sockets": _cardinal_sockets(2.0, 2.0, 0.0, deck_links),
		},
		{
			"id": "cliff_cargo_lift",
			"display_name": "Timber Cliff Hoist",
			"category": "rigging",
			"summary": "Counterweighted dock-and-cliff hoist relay for aerial rigging lines & cargo lifts.",
			"cost": {"planks": 2, "rope": 1, "fittings": 1},
			"footprint": Vector3(3.6, 5.4, 3.6),
			"walkable_half": Vector2(1.8, 1.8),
			"walkable_top_y": 0.0,
			"max_hp": 155,
			"function_tags": ["lift", "rig_node", "rig_mount", "building"],
			"sockets": _cardinal_sockets(1.8, 1.8, 0.0, deck_links),
		},
		{
			"id": "tavern_hall",
			"display_name": "Slipway Lantern Tavern",
			"category": "shelter",
			"summary": "Open-air harbor tavern with veranda lanterns & visitor jetty (Tier 2 requirement).",
			"cost": {"planks": 4, "fittings": 1, "rope": 1},
			"footprint": Vector3(5.6, 4.4, 5.2),
			"walkable_half": Vector2(2.8, 2.6),
			"walkable_top_y": 0.0,
			"requires_blueprint": true,
			"max_hp": 190,
			"function_tags": ["tavern", "shelter", "building"],
			"sockets": _cardinal_sockets(2.8, 2.6, 0.0, deck_links),
		},
		{
			"id": "crew_bunkhouse",
			"display_name": "Harbour Crew Bunkhouse",
			"category": "shelter",
			"summary": "Weathered timber bunkhouse adding +2 hired resident berths for dock & rig crew.",
			"cost": {"planks": 3, "driftwood": 2, "rope": 1},
			"footprint": Vector3(4.4, 3.8, 4.4),
			"walkable_half": Vector2(2.2, 2.2),
			"walkable_top_y": 0.0,
			"requires_blueprint": true,
			"max_hp": 170,
			"function_tags": ["bunkhouse", "housing", "shelter", "building"],
			"sockets": _cardinal_sockets(2.2, 2.2, 0.0, deck_links),
		},
		{
			"id": "flak_turret_dock",
			"display_name": "Flak Watch Turret",
			"category": "defence",
			"summary": "Twin-barrel brass & iron AA/anti-skiff turret defending the bay automatically.",
			"cost": {"planks": 2, "scrap": 2, "fittings": 1},
			"footprint": Vector3(3.4, 3.6, 3.4),
			"walkable_half": Vector2(1.7, 1.7),
			"walkable_top_y": 0.0,
			"max_hp": 180,
			"function_tags": ["turret", "defence", "building"],
			"sockets": _cardinal_sockets(1.7, 1.7, 0.0, deck_links),
		},
		{
			"id": "hangar_slip",
			"display_name": "Twin Seaplane Hangar",
			"category": "industry",
			"summary": "Arched corrugated-iron slip hangar unlocking Moth, Gannet, Sovereign fleet & AI supply dispatch.",
			"cost": {"planks": 4, "fittings": 2, "brass": 1},
			"footprint": Vector3(6.4, 5.2, 6.4),
			"walkable_half": Vector2(3.2, 3.2),
			"walkable_top_y": 0.0,
			"requires_blueprint": true,
			"max_hp": 220,
			"function_tags": ["hangar", "building", "dock"],
			"sockets": _cardinal_sockets(3.2, 3.2, 0.0, deck_links),
		},
		{
			"id": "market_hall",
			"display_name": "Trading Market Hall",
			"category": "shelter",
			"summary": "Striped timber bazaar hall stocked with Caldera Silk & trade balances (Trading Port anchor).",
			"cost": {"planks": 4, "fittings": 2, "caldera_silk": 1},
			"footprint": Vector3(5.8, 4.4, 5.2),
			"walkable_half": Vector2(2.9, 2.6),
			"walkable_top_y": 0.0,
			"requires_blueprint": true,
			"max_hp": 200,
			"function_tags": ["market", "market_stall", "building"],
			"sockets": _cardinal_sockets(2.9, 2.6, 0.0, deck_links),
		},
		{
			"id": "warehouse_depot",
			"display_name": "Harbour Supply Warehouse",
			"category": "industry",
			"summary": "Broad timber cargo storehouse receiving regional AI pilot flights & long cable hauls.",
			"cost": {"planks": 3, "driftwood": 4, "scrap": 2},
			"footprint": Vector3(5.4, 4.6, 5.2),
			"walkable_half": Vector2(2.7, 2.6),
			"walkable_top_y": 0.0,
			"requires_blueprint": true,
			"max_hp": 210,
			"function_tags": ["warehouse", "rig_node", "building"],
			"sockets": _cardinal_sockets(2.7, 2.6, 0.0, deck_links),
		},
		{
			"id": "outpost_beacon",
			"display_name": "Outpost Signal Mast",
			"category": "rigging",
			"summary": "Riveted brass telemetry & cable-relay tower anchored on cliffs, vents & sea stacks.",
			"cost": {"planks": 2, "fittings": 1, "brass": 1},
			"footprint": Vector3(2.8, 6.2, 2.8),
			"walkable_half": Vector2(1.4, 1.4),
			"walkable_top_y": 0.0,
			"requires_blueprint": true,
			"max_hp": 180,
			"function_tags": ["outpost", "rig_node", "rig_mount", "beacon", "building"],
			"sockets": _cardinal_sockets(1.4, 1.4, 0.0, deck_links),
		},
		{
			"id": "airship_mast",
			"display_name": "Airship Mooring Mast",
			"category": "industry",
			"summary": "Monumental 26 m riveted steel mooring pylon docking 310 m CSS Sovereign Dawn as Tier-5 Sky Harbour & mobile workshop.",
			"cost": {"planks": 4, "fittings": 3, "brass": 3, "caldera_silk": 1},
			"footprint": Vector3(5.6, 26.0, 5.6),
			"walkable_half": Vector2(2.8, 2.8),
			"walkable_top_y": 0.0,
			"requires_blueprint": true,
			"max_hp": 280,
			"function_tags": ["airship_mast", "rig_node", "warehouse", "building"],
			"sockets": _cardinal_sockets(2.8, 2.8, 0.0, deck_links),
		},
	]

static func all_pieces() -> Array:
	if _cache.is_empty():
		for sp in _specs():
			var kp: Resource = KitPiece.create(sp)
			_cache[kp.id] = kp
	var out: Array = []
	for kid in STARTER_IDS:
		if _cache.has(kid):
			out.append(_cache[kid])
	for kid in _cache:
		if not kid in STARTER_IDS:
			out.append(_cache[kid])
	return out

static func get_piece(kit_id: String) -> Resource:
	if _cache.is_empty():
		all_pieces()
	return _cache.get(kit_id, null)

static func register_extra_specs(extra: Array[Dictionary]) -> void:
	if _cache.is_empty():
		all_pieces()
	for sp in extra:
		var kp: Resource = KitPiece.create(sp)
		_cache[kp.id] = kp
