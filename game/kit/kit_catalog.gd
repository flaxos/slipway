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

const MA1_ENGINEERING_IDS := [
	"stone_foundation",
	"truss_beam",
	"cliff_bracket",
	"cable_anchor_block",
	"steel_truss_pylon",
	"drive_axle",
	"pillow_bearing",
	"brass_gear_wheel",
	"overhead_pulley",
	"rope_drum_winch",
	"drive_belt_span",
	"stone_counterweight",
	"modular_transfer_station",
]

## Mechanical Archipelago · Sprint MA-2 Power Network pieces (appended at indices 34..39, zero hotkey shifts!)
const MA2_POWER_IDS := [
	"hand_crank_stand",
	"waterwheel_mill",
	"sail_windmill",
	"steam_boiler_engine",
	"diesel_generator_engine",
	"flywheel_governor",
]

## Mechanical Archipelago · Sprint MA-3 Powered Processing Stations (appended at indices 40..44, zero hotkey shifts!)
const MA3_INDUSTRY_IDS := [
	"sawmill_station",
	"foundry_furnace",
	"ropeworks_loft",
	"machine_workshop",
	"biofuel_still",
]

## Mechanical Archipelago · Sprint MA-4 Freight Infrastructure pieces (appended at indices 45..47, zero hotkey shifts!)
const MA4_FREIGHT_IDS := [
	"rail_track_segment",
	"funicular_station",
	"heavy_gantry_crane",
]

## Mechanical Archipelago · Sprint MA-5 Earned Passenger Skycar pieces (appended at indices 48..50, zero hotkey shifts!)
const MA5_SKYCAR_IDS := [
	"skycar_anchor_tower",
	"skycar_drive_station",
	"skycar_boarding_platform",
]

static var _cache: Dictionary = {}
static var _ordered_pieces: Array = []

static func _cardinal_sockets(half_x: float, half_z: float, y: float, accepts: Array, socket_type := "structural") -> Array:
	return [
		{"id": "n", "offset": Vector3(0.0, y, -half_z), "dir": Vector3(0.0, 0.0, -1.0), "accepts": accepts, "socket_type": socket_type},
		{"id": "s", "offset": Vector3(0.0, y, half_z), "dir": Vector3(0.0, 0.0, 1.0), "accepts": accepts, "socket_type": socket_type},
		{"id": "e", "offset": Vector3(half_x, y, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": accepts, "socket_type": socket_type},
		{"id": "w", "offset": Vector3(-half_x, y, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": accepts, "socket_type": socket_type},
	]

static func _specs() -> Array[Dictionary]:
	var deck_links := ["dock", "walkway", "bridge", "rig_mount", "building", "fuel", "turret", "piling", "foundation", "truss_beam", "cliff_bracket", "mechanical", "transfer_station", "skycar_drive", "skycar_platform"]
	var upper_links := ["dock", "walkway", "bridge", "building", "rig_mount", "turret", "truss_beam", "mechanical", "transfer_station", "skycar_drive", "skycar_platform"]
	var top_mount_links := ["rig_mount", "crane", "workbench", "fuel", "building", "turret", "tavern", "market", "warehouse", "mast", "mechanical", "anchor_block", "truss_pylon", "rope_drum", "pulley", "counterweight", "transfer_station", "power_source", "flywheel", "industry_station", "rail_track", "funicular", "gantry_crane", "skycar_tower", "skycar_drive", "skycar_platform"]
	var shaft_links := ["axle", "bearing", "gearbox", "rope_drum", "transfer_station", "power_source", "flywheel", "industry_station", "funicular", "gantry_crane", "skycar_drive"]
	var belt_links := ["belt", "gearbox", "rope_drum", "transfer_station", "power_source", "flywheel", "industry_station", "funicular", "gantry_crane", "skycar_drive"]
	var cable_links := ["anchor_block", "truss_pylon", "pulley", "rope_drum", "counterweight", "transfer_station", "rig_node", "funicular", "gantry_crane", "skycar_tower", "skycar_drive"]
	var rail_links := ["rail_track", "funicular"]
	var pedestrian_links := ["dock", "walkway", "bridge", "stairs", "foundation", "truss_beam", "cliff_bracket", "skycar_drive", "skycar_platform"]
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
				{"id": "top", "offset": Vector3(0.0, 0.0, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": top_mount_links, "socket_type": "structural"},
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
		# ------------------------------------------------------------------
		# Mechanical Archipelago · Sprint MA-1 Engineering & Mechanical Kit
		# Appended cleanly after index 20 so all starter/Phase I-IV hotkeys stay intact!
		# ------------------------------------------------------------------
		{
			"id": "stone_foundation",
			"display_name": "Basalt Stone Foundation",
			"category": "mechanical",
			"summary": "Heavy mortared basalt plinth with iron tie-downs; anchors remote cliffs, piers & heavy machinery at 0 hops.",
			"cost": {"driftwood": 1, "scrap": 2},
			"footprint": Vector3(4.0, 2.4, 4.0),
			"walkable_half": Vector2(2.0, 2.0),
			"walkable_top_y": 0.0,
			"allows_cliff_mount": true,
			"max_hp": 220,
			"function_tags": ["foundation", "piling", "dock", "dock_support"],
			"sockets": _cardinal_sockets(2.0, 2.0, 0.0, deck_links, "structural") + [
				{"id": "top", "offset": Vector3(0.0, 0.0, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": top_mount_links, "socket_type": "structural"},
			],
		},
		{
			"id": "truss_beam",
			"display_name": "Riveted Truss Span",
			"category": "mechanical",
			"summary": "4 m iron-and-timber structural girder extending elevated cantilevers (+1 hop) for shafts, cables & decks.",
			"cost": {"planks": 1, "scrap": 2},
			"footprint": Vector3(1.6, 1.1, 4.0),
			"walkable_half": Vector2(0.85, 2.0),
			"walkable_top_y": 0.0,
			"max_hp": 165,
			"function_tags": ["truss_beam", "walkway", "dock"],
			"sockets": [
				{"id": "n", "offset": Vector3(0.0, 0.0, -2.0), "dir": Vector3(0.0, 0.0, -1.0), "accepts": deck_links, "socket_type": "structural"},
				{"id": "s", "offset": Vector3(0.0, 0.0, 2.0), "dir": Vector3(0.0, 0.0, 1.0), "accepts": deck_links, "socket_type": "structural"},
				{"id": "top", "offset": Vector3(0.0, 0.0, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": top_mount_links, "socket_type": "structural"},
			],
		},
		{
			"id": "cliff_bracket",
			"display_name": "Cliff Rock Bracket",
			"category": "mechanical",
			"summary": "Rock-bolted cantilevered iron corbel anchoring platforms, pylons & winches onto steep cliff ledges.",
			"cost": {"planks": 1, "scrap": 2},
			"footprint": Vector3(2.6, 2.8, 2.8),
			"walkable_half": Vector2(1.3, 1.4),
			"walkable_top_y": 0.0,
			"allows_cliff_mount": true,
			"max_hp": 195,
			"function_tags": ["cliff_bracket", "foundation", "piling", "dock"],
			"sockets": [
				{"id": "n", "offset": Vector3(0.0, 0.0, -1.4), "dir": Vector3(0.0, 0.0, -1.0), "accepts": deck_links, "socket_type": "structural"},
				{"id": "e", "offset": Vector3(1.3, 0.0, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": deck_links, "socket_type": "structural"},
				{"id": "w", "offset": Vector3(-1.3, 0.0, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": deck_links, "socket_type": "structural"},
				{"id": "top", "offset": Vector3(0.0, 0.0, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": top_mount_links, "socket_type": "structural"},
			],
		},
		{
			"id": "cable_anchor_block",
			"display_name": "Cable Anchor Block",
			"category": "mechanical",
			"summary": "Iron-banded basalt deadman block with twin brass turnbuckles terminating high-tension cableways.",
			"cost": {"driftwood": 1, "scrap": 2},
			"footprint": Vector3(2.5, 2.2, 2.5),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 210,
			"function_tags": ["anchor_block", "rig_node", "rig_mount", "mechanical"],
			"sockets": _cardinal_sockets(1.25, 1.25, 0.0, deck_links, "structural") + [
				{"id": "cable_top", "offset": Vector3(0.0, 2.26, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "steel_truss_pylon",
			"display_name": "Steel Truss Pylon",
			"category": "mechanical",
			"summary": "7.6 m tapered iron lattice cableway tower lifting long-span lines cleanly over cliffs & docks.",
			"cost": {"planks": 1, "scrap": 2, "fittings": 1},
			"footprint": Vector3(2.5, 7.6, 2.5),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 200,
			"function_tags": ["truss_pylon", "rig_node", "rig_mount", "mechanical"],
			"sockets": _cardinal_sockets(1.25, 1.25, 0.0, deck_links, "structural") + [
				{"id": "cable_top", "offset": Vector3(0.0, 6.58, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "drive_axle",
			"display_name": "Drive Axle Span",
			"category": "mechanical",
			"summary": "4 m turned-steel power shaft on braced saddles; snaps shaft-to-shaft between prime movers, gears & winches.",
			"cost": {"driftwood": 1, "scrap": 1},
			"footprint": Vector3(1.2, 1.3, 4.0),
			"walkable_half": Vector2.ZERO,
			"max_hp": 120,
			"function_tags": ["axle", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_n", "offset": Vector3(0.0, 0.95, -2.0), "dir": Vector3(0.0, 0.0, -1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "shaft_s", "offset": Vector3(0.0, 0.95, 2.0), "dir": Vector3(0.0, 0.0, 1.0), "accepts": shaft_links, "socket_type": "shaft"},
			],
		},
		{
			"id": "pillow_bearing",
			"display_name": "Pillow Block Bearing",
			"category": "mechanical",
			"summary": "Cast-iron corner shaft pedestal with oil-cup lubricator linking 4-way axles across foundations.",
			"cost": {"scrap": 1, "brass": 1},
			"footprint": Vector3(1.4, 1.4, 1.4),
			"walkable_half": Vector2.ZERO,
			"max_hp": 135,
			"function_tags": ["bearing", "mechanical", "rig_mount"],
			"sockets": _cardinal_sockets(0.70, 0.70, 0.95, shaft_links, "shaft"),
		},
		{
			"id": "brass_gear_wheel",
			"display_name": "Brass Gear Wheel Box",
			"category": "mechanical",
			"summary": "Meshing 12-tooth brass spur gearbox stepping torque & speed between axles and belt drives.",
			"cost": {"planks": 1, "brass": 1, "fittings": 1},
			"footprint": Vector3(2.2, 2.2, 2.2),
			"walkable_half": Vector2.ZERO,
			"max_hp": 155,
			"function_tags": ["gearbox", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_n", "offset": Vector3(0.0, 0.95, -1.1), "dir": Vector3(0.0, 0.0, -1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "shaft_s", "offset": Vector3(0.0, 0.95, 1.1), "dir": Vector3(0.0, 0.0, 1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_e", "offset": Vector3(1.1, 1.15, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "belt_w", "offset": Vector3(-1.1, 1.15, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
			],
		},
		{
			"id": "overhead_pulley",
			"display_name": "Overhead Haul Pulley",
			"category": "mechanical",
			"summary": "5.2 m portal gallows with grooved brass overhead sheave guiding high-clearance cableways.",
			"cost": {"planks": 1, "rope": 1, "scrap": 1},
			"footprint": Vector3(2.2, 5.2, 2.0),
			"walkable_half": Vector2(1.0, 0.9),
			"walkable_top_y": 0.0,
			"max_hp": 145,
			"function_tags": ["pulley", "rig_node", "rig_mount", "mechanical"],
			"sockets": _cardinal_sockets(1.1, 1.0, 0.0, deck_links, "structural") + [
				{"id": "cable_top", "offset": Vector3(0.0, 4.18, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "rope_drum_winch",
			"display_name": "Rope Drum Winch",
			"category": "mechanical",
			"summary": "Flanged hawser winding drum with bronze ratchet & belt/shaft drive hub; drives heavy freight & cliff lines.",
			"cost": {"planks": 2, "rope": 1, "fittings": 1},
			"footprint": Vector3(3.1, 2.6, 3.0),
			"walkable_half": Vector2(1.4, 1.4),
			"walkable_top_y": 0.0,
			"max_hp": 175,
			"function_tags": ["rope_drum", "winch", "rig_node", "rig_mount", "mechanical"],
			"sockets": [
				{"id": "shaft_w", "offset": Vector3(-1.55, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_e", "offset": Vector3(1.55, 1.15, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "cable_n", "offset": Vector3(0.0, 2.38, -1.5), "dir": Vector3(0.0, 0.0, -1.0), "accepts": cable_links, "socket_type": "cable"},
				{"id": "struct_s", "offset": Vector3(0.0, 0.0, 1.5), "dir": Vector3(0.0, 0.0, 1.0), "accepts": deck_links, "socket_type": "structural"},
			],
		},
		{
			"id": "drive_belt_span",
			"display_name": "Flat Drive Belt Span",
			"category": "mechanical",
			"summary": "4 m tensioned canvas-and-leather belt linking gearboxes, winches & power wheels across open frames.",
			"cost": {"rope": 2, "scrap": 1},
			"footprint": Vector3(1.1, 1.7, 4.0),
			"walkable_half": Vector2.ZERO,
			"max_hp": 100,
			"function_tags": ["belt", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -2.0), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "belt_s", "offset": Vector3(0.0, 1.15, 2.0), "dir": Vector3(0.0, 0.0, 1.0), "accepts": belt_links, "socket_type": "belt"},
			],
		},
		{
			"id": "stone_counterweight",
			"display_name": "Stone Counterweight Tower",
			"category": "mechanical",
			"summary": "4.8 m guided basalt ballast tower balancing steep cableways & heavy inclined hoists.",
			"cost": {"planks": 2, "rope": 1, "scrap": 2},
			"footprint": Vector3(2.4, 4.8, 2.4),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 190,
			"function_tags": ["counterweight", "rig_node", "rig_mount", "mechanical"],
			"sockets": _cardinal_sockets(1.2, 1.2, 0.0, deck_links, "structural") + [
				{"id": "cable_top", "offset": Vector3(0.0, 4.68, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "modular_transfer_station",
			"display_name": "Modular Transfer Station",
			"category": "mechanical",
			"summary": "5.2 m covered transshipment hall bridging cableways, drive shafts, remote staging & depot stocks.",
			"cost": {"planks": 3, "scrap": 2, "fittings": 1},
			"footprint": Vector3(5.2, 4.6, 5.2),
			"walkable_half": Vector2(2.6, 2.6),
			"walkable_top_y": 0.0,
			"allows_cliff_mount": true,
			"max_hp": 225,
			"function_tags": ["transfer_station", "warehouse", "rig_node", "rig_mount", "dock", "building", "mechanical"],
			"sockets": [
				{"id": "n", "offset": Vector3(0.0, 0.0, -2.6), "dir": Vector3(0.0, 0.0, -1.0), "accepts": deck_links, "socket_type": "structural"},
				{"id": "s", "offset": Vector3(0.0, 0.0, 2.6), "dir": Vector3(0.0, 0.0, 1.0), "accepts": deck_links, "socket_type": "structural"},
				{"id": "shaft_w", "offset": Vector3(-2.6, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_e", "offset": Vector3(2.6, 1.15, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "cable_top", "offset": Vector3(0.0, 3.35, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		# --- Mechanical Archipelago · Sprint MA-2 Power Network Pieces (appended after MA-1!) ---
		{
			"id": "hand_crank_stand",
			"display_name": "Hand Crank Stand",
			"category": "mechanical",
			"summary": "Manual geared crank pedestal (25 Tq · light). Zero fuel required — always-ready starter & jam recovery backup.",
			"cost": {"planks": 1, "scrap": 1},
			"footprint": Vector3(1.8, 1.6, 1.8),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 130,
			"function_tags": ["power_source", "hand_crank", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_n", "offset": Vector3(0.0, 0.95, -0.9), "dir": Vector3(0.0, 0.0, -1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "shaft_s", "offset": Vector3(0.0, 0.95, 0.9), "dir": Vector3(0.0, 0.0, 1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_e", "offset": Vector3(0.9, 1.15, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
			],
		},
		{
			"id": "waterwheel_mill",
			"display_name": "Overshot Waterwheel",
			"category": "mechanical",
			"summary": "3.4 m timber & copper flume waterwheel (72 Tq · medium). Requires shoreline water or waterfall stream access.",
			"cost": {"planks": 2, "scrap": 2, "rope": 1},
			"footprint": Vector3(3.2, 3.9, 3.4),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 185,
			"function_tags": ["power_source", "waterwheel", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_e", "offset": Vector3(1.6, 0.95, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "shaft_w", "offset": Vector3(-1.6, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -1.7), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "water_s", "offset": Vector3(0.0, 0.6, 1.7), "dir": Vector3(0.0, 0.0, 1.0), "accepts": ["waterwheel", "steam_boiler", "power_source"], "socket_type": "water_intake"},
			],
		},
		{
			"id": "sail_windmill",
			"display_name": "Coastal Sail Windmill",
			"category": "mechanical",
			"summary": "7.8 m jib-sail tower (up to 92 Tq · medium). Driven by live weather & cliff ridge breeze; furls safely in severe squalls.",
			"cost": {"planks": 3, "rope": 2, "scrap": 1},
			"footprint": Vector3(3.6, 8.2, 3.6),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 175,
			"function_tags": ["power_source", "windmill", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_s", "offset": Vector3(0.0, 0.95, 1.8), "dir": Vector3(0.0, 0.0, 1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_e", "offset": Vector3(1.8, 1.15, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
			],
		},
		{
			"id": "steam_boiler_engine",
			"display_name": "Steam Boiler Engine",
			"category": "mechanical",
			"summary": "Riveted copper-iron steam plant (135 Tq · heavy). Requires BOTH water and solid timber/coal fuel [F].",
			"cost": {"planks": 2, "scrap": 4},
			"footprint": Vector3(3.0, 4.5, 3.4),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 220,
			"function_tags": ["power_source", "steam_boiler", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_n", "offset": Vector3(0.0, 0.95, -1.7), "dir": Vector3(0.0, 0.0, -1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "shaft_s", "offset": Vector3(0.0, 0.95, 1.7), "dir": Vector3(0.0, 0.0, 1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_e", "offset": Vector3(1.5, 1.15, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "steam_w", "offset": Vector3(-1.5, 1.4, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": ["steam_boiler", "power_source", "mechanical"], "socket_type": "steam_pipe"},
			],
		},
		{
			"id": "diesel_generator_engine",
			"display_name": "Marine Diesel Engine",
			"category": "mechanical",
			"summary": "Twin-cylinder heavy-oil diesel (185 Tq · heavy). Consumes finite Fuel Drums [F] for high-torque industrial drives.",
			"cost": {"scrap": 3, "fittings": 1, "brass": 1},
			"footprint": Vector3(2.6, 3.3, 3.2),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 230,
			"function_tags": ["power_source", "diesel_engine", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_n", "offset": Vector3(0.0, 0.95, -1.6), "dir": Vector3(0.0, 0.0, -1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "shaft_s", "offset": Vector3(0.0, 0.95, 1.6), "dir": Vector3(0.0, 0.0, 1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_e", "offset": Vector3(1.3, 1.15, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
			],
		},
		{
			"id": "flywheel_governor",
			"display_name": "Inertial Flywheel",
			"category": "mechanical",
			"summary": "2.6 m heavy cast-iron flywheel & brass governor. Stores surplus torque & buffers 60 Tq through wind lulls or fuel swaps.",
			"cost": {"planks": 2, "scrap": 3},
			"footprint": Vector3(2.6, 2.8, 2.4),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 210,
			"function_tags": ["flywheel", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_n", "offset": Vector3(0.0, 0.95, -1.2), "dir": Vector3(0.0, 0.0, -1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "shaft_s", "offset": Vector3(0.0, 0.95, 1.2), "dir": Vector3(0.0, 0.0, 1.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_e", "offset": Vector3(1.3, 1.15, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "belt_w", "offset": Vector3(-1.3, 1.15, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": belt_links, "socket_type": "belt"},
			],
		},
		# --- Mechanical Archipelago · Sprint MA-3 Powered Processing Stations (appended after MA-2!) ---
		{
			"id": "sawmill_station",
			"display_name": "Powered Sawmill",
			"category": "mechanical",
			"summary": "Circular saw & charcoal retort (35 Tq). Mills Driftwood -> Planks + Coal Coke, or strips Hemp Fibre.",
			"cost": {"planks": 3, "scrap": 2},
			"footprint": Vector3(4.4, 3.4, 3.6),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 195,
			"function_tags": ["industry_station", "sawmill", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_w", "offset": Vector3(-2.2, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -1.8), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "cable_top", "offset": Vector3(0.0, 3.3, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "foundry_furnace",
			"display_name": "Foundry Furnace",
			"category": "mechanical",
			"summary": "Blast cupola smelter (50 Tq). Smelts Volcanic Ore or Scrap with Coal Coke -> Ingot Metal & Brass.",
			"cost": {"planks": 2, "scrap": 4, "fittings": 1},
			"footprint": Vector3(4.2, 4.4, 3.6),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 235,
			"function_tags": ["industry_station", "foundry", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_w", "offset": Vector3(-2.1, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -1.8), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "cable_top", "offset": Vector3(0.0, 3.5, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "ropeworks_loft",
			"display_name": "Ropeworks Loft",
			"category": "mechanical",
			"summary": "Powered ropewalk & cable braider (30 Tq). Spins Hemp -> Rope and braids Rope + Ingots -> Reinforced Cable.",
			"cost": {"planks": 3, "rope": 2, "scrap": 1},
			"footprint": Vector3(4.4, 3.1, 3.4),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 180,
			"function_tags": ["industry_station", "ropeworks", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_w", "offset": Vector3(-2.2, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -1.7), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "cable_top", "offset": Vector3(0.0, 3.0, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "machine_workshop",
			"display_name": "Machine Workshop",
			"category": "mechanical",
			"summary": "Precision brass-gear lathe & shaft shop (55 Tq). Turns Ingots & Brass -> Gears, Shafts & batch Fittings.",
			"cost": {"planks": 3, "scrap": 3, "fittings": 1, "brass": 1},
			"footprint": Vector3(4.5, 4.1, 3.8),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 225,
			"function_tags": ["industry_station", "machine_workshop", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_w", "offset": Vector3(-2.25, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -1.9), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "cable_top", "offset": Vector3(0.0, 3.6, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "biofuel_still",
			"display_name": "Fish-Oil Biofuel Still",
			"category": "mechanical",
			"summary": "Copper biofuel press & condenser (30 Tq). Presses surplus coastal Fish Baskets -> sealed Fuel Drums.",
			"cost": {"planks": 2, "scrap": 3, "fittings": 1},
			"footprint": Vector3(4.0, 2.7, 3.4),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 185,
			"function_tags": ["industry_station", "biofuel_still", "mechanical", "rig_mount"],
			"sockets": [
				{"id": "shaft_w", "offset": Vector3(-2.0, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -1.7), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "cable_top", "offset": Vector3(0.0, 2.6, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		# ------------------------------------------------------------------
		# Mechanical Archipelago · Sprint MA-4 Freight Infrastructure Kit
		# Appended cleanly at indices 45..47 (preserving 0..44 hotkeys!)
		# ------------------------------------------------------------------
		{
			"id": "rail_track_segment",
			"display_name": "Inclined Rail Bed",
			"category": "mechanical",
			"summary": "4 m bolted timber sleepers, twin iron rails & brass cable roller; boosts incline speed & cuts rail wear.",
			"cost": {"planks": 1, "scrap": 2},
			"footprint": Vector3(1.95, 0.65, 4.0),
			"walkable_half": Vector2(0.95, 2.0),
			"walkable_top_y": 0.42,
			"allows_cliff_mount": true,
			"max_hp": 190,
			"function_tags": ["rail_track", "mechanical", "walkway"],
			"sockets": [
				{"id": "rail_n", "offset": Vector3(0.0, 0.35, -2.0), "dir": Vector3(0.0, 0.0, -1.0), "accepts": rail_links, "socket_type": "rail"},
				{"id": "rail_s", "offset": Vector3(0.0, 0.35, 2.0), "dir": Vector3(0.0, 0.0, 1.0), "accepts": rail_links, "socket_type": "rail"},
			],
		},
		{
			"id": "funicular_station",
			"display_name": "Funicular Terminal",
			"category": "mechanical",
			"summary": "Powered incline rail hoist (28+ Tq). Link two terminals with [R] for ore carts; upgrade [F] w/ Fittings+Gears+Cable.",
			"cost": {"planks": 3, "scrap": 2, "rope": 1},
			"footprint": Vector3(4.3, 4.2, 4.1),
			"walkable_half": Vector2(2.0, 1.9),
			"walkable_top_y": 0.42,
			"allows_cliff_mount": true,
			"max_hp": 235,
			"function_tags": ["funicular", "rig_node", "rig_mount", "winch", "mechanical", "transfer_station"],
			"sockets": [
				{"id": "rail_s", "offset": Vector3(0.0, 0.40, 2.05), "dir": Vector3(0.0, 0.0, 1.0), "accepts": rail_links, "socket_type": "rail"},
				{"id": "shaft_w", "offset": Vector3(-2.15, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -2.05), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "cable_top", "offset": Vector3(0.0, 3.85, 0.92), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "heavy_gantry_crane",
			"display_name": "Heavy Gantry Crane",
			"category": "mechanical",
			"summary": "Straddling portal transfer crane (30 Tq, 22 m reach, 1.45x speed). Bridges funiculars, cableways, quays & depots.",
			"cost": {"planks": 3, "scrap": 3, "fittings": 1, "gears": 1},
			"footprint": Vector3(5.2, 6.4, 3.4),
			"walkable_half": Vector2(1.4, 1.4),
			"walkable_top_y": 0.0,
			"allows_cliff_mount": true,
			"max_hp": 260,
			"function_tags": ["gantry_crane", "crane", "rig_node", "rig_mount", "mechanical", "transfer_station"],
			"sockets": [
				{"id": "shaft_w", "offset": Vector3(-2.5, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "cable_top", "offset": Vector3(0.35, 5.56, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		# ------------------------------------------------------------------
		# Mechanical Archipelago · Sprint MA-5 Earned Passenger Skycar Kit
		# Appended cleanly at indices 48..50 (preserving 0..47 hotkeys!)
		# ------------------------------------------------------------------
		{
			"id": "skycar_anchor_tower",
			"display_name": "Skycar Anchor Tower",
			"category": "mechanical",
			"summary": "8.6 m riveted iron-and-brass twin-sheave aerial cableway tower required for Passenger Skycar spans over 75 m.",
			"cost": {"planks": 2, "ingot_metal": 2, "fittings": 1},
			"footprint": Vector3(3.4, 8.6, 3.4),
			"walkable_half": Vector2.ZERO,
			"allows_cliff_mount": true,
			"max_hp": 260,
			"function_tags": ["skycar_tower", "mechanical", "rig_mount"],
			"sockets": _cardinal_sockets(1.65, 1.65, 0.0, deck_links, "structural") + [
				{"id": "cable_top", "offset": Vector3(0.0, 7.45, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "skycar_drive_station",
			"display_name": "Skycar Drive Station",
			"category": "mechanical",
			"summary": "Powered aerial bullwheel terminal (42 Tq). Link two stations [R] with Boarding Platforms & footpaths, test-run & staff [F].",
			"cost": {"planks": 4, "ingot_metal": 2, "gears": 2, "fittings": 2},
			"footprint": Vector3(5.2, 5.4, 5.2),
			"walkable_half": Vector2(2.4, 2.4),
			"walkable_top_y": 0.42,
			"allows_cliff_mount": true,
			"max_hp": 290,
			"function_tags": ["skycar_drive", "rig_node", "rig_mount", "mechanical", "building"],
			"sockets": [
				{"id": "shaft_w", "offset": Vector3(-2.6, 0.95, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "accepts": shaft_links, "socket_type": "shaft"},
				{"id": "belt_n", "offset": Vector3(0.0, 1.15, -2.6), "dir": Vector3(0.0, 0.0, -1.0), "accepts": belt_links, "socket_type": "belt"},
				{"id": "ped_s", "offset": Vector3(0.0, 0.0, 2.6), "dir": Vector3(0.0, 0.0, 1.0), "accepts": pedestrian_links, "socket_type": "pedestrian"},
				{"id": "ped_e", "offset": Vector3(2.6, 0.0, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "accepts": pedestrian_links, "socket_type": "pedestrian"},
				{"id": "cable_top", "offset": Vector3(0.0, 4.25, -0.55), "dir": Vector3(0.0, 1.0, 0.0), "accepts": cable_links, "socket_type": "cable"},
			],
		},
		{
			"id": "skycar_boarding_platform",
			"display_name": "Skycar Boarding Platform",
			"category": "mechanical",
			"summary": "Canopied lantern boarding deck with brass safety rails & benches. Connect to footpaths beside each Skycar Drive Station.",
			"cost": {"planks": 3, "brass": 1, "fittings": 1},
			"footprint": Vector3(5.0, 3.6, 4.2),
			"walkable_half": Vector2(2.4, 2.0),
			"walkable_top_y": 0.36,
			"allows_cliff_mount": true,
			"max_hp": 210,
			"function_tags": ["skycar_platform", "dock", "walkway", "building"],
			"sockets": _cardinal_sockets(2.45, 2.05, 0.0, pedestrian_links, "pedestrian"),
		},
	]

static func all_pieces() -> Array:
	if not _ordered_pieces.is_empty():
		return _ordered_pieces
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
	_ordered_pieces = out
	return _ordered_pieces

static func get_piece(kit_id: String) -> Resource:
	if _cache.is_empty():
		all_pieces()
	return _cache.get(kit_id, null)

static func index_of(kit_id: String) -> int:
	var pieces := all_pieces()
	for i in pieces.size():
		if str(pieces[i].id) == kit_id:
			return i
	return -1

static func blueprint_vendor_hub_id(kit_id: String) -> String:
	match kit_id:
		"warehouse_depot":
			return "jacks"
		"hangar_slip":
			return "wrens"
		"market_hall":
			return "orlov"
		"outpost_beacon":
			return "blackwater"
		"airship_mast":
			return "kiln"
		"covered_pier":
			return "far_lantern"
		_:
			return ""

static func register_extra_specs(extra: Array[Dictionary]) -> void:
	if _cache.is_empty():
		all_pieces()
	for sp in extra:
		var kp: Resource = KitPiece.create(sp)
		_cache[kp.id] = kp
	_ordered_pieces.clear()

static func clear_static_caches() -> void:
	_cache.clear()
	_ordered_pieces.clear()

static func blueprint_source_label(kit_id: String) -> String:
	match kit_id:
		"tavern_hall", "crew_bunkhouse":
			return "Visiting Seaplane [T] at First Light (15 scrip)"
		"warehouse_depot":
			return "Barnacle Jack's Yard (18 scrip)"
		"hangar_slip":
			return "Wren's Grotto (20 scrip) or Port Orlov (22 scrip)"
		"market_hall":
			return "Port Orlov Citadel (22 scrip)"
		"outpost_beacon":
			return "Blackwater Smuggler Cave (20 scrip)"
		"airship_mast":
			return "Kiln Bay Furnace Slip (24 scrip)"
		_:
			return "Visiting Seaplane [T]"

static func resource_display_name(res_id: String) -> String:
	var names := {
		"driftwood": "Driftwood",
		"scrap": "Scrap",
		"brass": "Brass",
		"planks": "Planks",
		"rope": "Rope",
		"fittings": "Fittings",
		"caldera_silk": "Caldera Silk",
		"volcanic_ore": "Volcanic Ore",
		"hemp_fibre": "Hemp Fibre",
		"ingot_metal": "Ingot Metal",
		"gears": "Gears",
		"shafts": "Shafts",
		"reinforced_cable": "Reinforced Cable",
		"coal_coke": "Coal Coke",
	}
	return str(names.get(res_id, res_id.replace("_", " ").capitalize()))

static func resource_source_hint(res_id: String, pool: Dictionary = {}, is_remote_rack := false) -> String:
	if is_remote_rack and not (res_id in ["driftwood", "scrap", "volcanic_ore"]):
		return "Pack %s onto Seaplane/Skiff [L] at First Light & unload into local Rack [F]" % resource_display_name(res_id)
	var dw := int(pool.get("driftwood", 0))
	var sc := int(pool.get("scrap", 0))
	var br := int(pool.get("brass", 0))
	var ore := int(pool.get("volcanic_ore", 0))
	match res_id:
		"driftwood":
			return "Salvage beach Driftwood piles / Tide Rack [F], or barter 1 Rope -> +4 Wood at Barnacle Jack's"
		"scrap":
			if ore >= 1:
				return "Smelt Volcanic Ore at Workbench [F -> 6] (+3 Scrap +2 Brass ready!)"
			return "Salvage Rusted Boilers inland [F], gather Tide Rack, or grapple offshore Brass Wreck Pods [F]"
		"planks":
			if dw >= 2:
				return "Mill Planks at Workbench [F -> 1] (2 Wood -> 4 Planks; you have %d Wood)" % dw
			return "Gather 2 Driftwood on beach / Tide Rack [F], then mill 4 Planks at Workbench [F -> 1]"
		"rope":
			if dw >= 2:
				return "Lay Rope at Workbench [F -> 2] (2 Wood -> 3 Rope; you have %d Wood)" % dw
			return "Gather 2 Driftwood on beach / Tide Rack [F], then lay 3 Rope at Workbench [F -> 2]"
		"brass":
			if ore >= 1:
				return "Smelt Volcanic Ore at Workbench [F -> 6] (+2 Brass +3 Scrap ready!)"
			return "Grapple offshore Brass Wreck Pods in Skiff/Plane [F], deposit Copper Beach/Lookout Crates at Workbench [F], or smelt Kiln Ore [6]"
		"fittings":
			if br >= 1 and sc >= 2:
				return "Forge Fittings at Workbench [F -> 3] (1 Brass + 2 Scrap -> 2 Fittings ready!)"
			if ore >= 1:
				return "Smelt Volcanic Ore at Workbench [F -> 6] (+2 Brass +3 Scrap), then forge Fittings [3]"
			if br < 1 and sc >= 2:
				return "Need 1 Brass for Fittings [Workbench -> 3]: grapple offshore Brass Wreck Pods in Skiff/Plane [F] or deposit Copper Beach Crate"
			if br >= 1 and sc < 2:
				return "Need %d Scrap for Fittings [Workbench -> 3]: salvage Rusted Boilers inland [F]" % (2 - sc)
			return "Forge Fittings at Workbench [F -> 3] (needs 1 Brass + 2 Scrap: Rusted Boilers + offshore Brass Wreck Pods [F])"
		"caldera_silk":
			return "Load Caldera Silk at Wren's Grotto [F -> 1] (free sample or trade 2 Planks) & unload home [F]"
		"volcanic_ore":
			return "Buy Volcanic Ore at Kiln Bay Furnace Slip [F -> 1] (12 scrip for 2 Ore) & unload home [F]"
		"ingot_metal":
			return "Smelt Volcanic Ore + Coal Coke in a powered Foundry Furnace [B -> Industry]"
		"coal_coke":
			return "Mill timber in a powered Sawmill Station (yields Planks + Fibre + Coal Coke)"
		"hemp_fibre":
			return "Mill timber in a powered Sawmill Station (+4 Hemp Fibre)"
		"gears", "shafts":
			return "Machine Ingot Metal + Brass in a powered Machine Workshop [B -> Industry]"
		"reinforced_cable":
			return "Spin Rope/Fibre + Scrap/Ingot in a powered Ropeworks Loft [B -> Industry]"
		_:
			return "Gather or craft %s at First Light Workbench / regional ports" % resource_display_name(res_id)

static func missing_materials_guide(kp: Resource, pool: Dictionary = {}, is_remote_rack := false) -> Dictionary:
	if kp == null:
		return {"ready": true, "missing_short": "", "first_key": "", "first_how": "", "all_how": ""}
	var miss_parts: Array[String] = []
	var how_parts: Array[String] = []
	var first_k := ""
	var first_h := ""
	for raw_k in kp.cost:
		var rk := str(raw_k)
		var need_n := int(kp.cost[raw_k])
		var have_n := int(pool.get(rk, 0))
		if have_n < need_n:
			var def_n := need_n - have_n
			miss_parts.append("%d %s" % [def_n, resource_display_name(rk)])
			var h := resource_source_hint(rk, pool, is_remote_rack)
			if first_k.is_empty():
				first_k = rk
				first_h = h
			if how_parts.size() < 2 and not (h in how_parts):
				how_parts.append(h)
	if miss_parts.is_empty():
		return {"ready": true, "missing_short": "", "first_key": "", "first_how": "", "all_how": ""}
	return {
		"ready": false,
		"missing_short": ", ".join(miss_parts),
		"first_key": first_k,
		"first_how": first_h,
		"all_how": " · ".join(how_parts),
	}
