extends RefCounted
## Live Spatial 4-Biome Engine for the Grand Archipelago Reboot (R1).
## Smoothly blends sky, sun warmth, clouds, fog, ocean palette, terrain mood, and danger tier
## across Sunbreak Shoals, Caldera Hot Springs, Red-Arch Pirate Reef, and Cloud-Deck Citadel.

const SUNBREAK := "sunbreak"
const CALDERA := "caldera"
const PIRATE_REEF := "pirate_reef"
const CITADEL := "citadel"

const CLOUD_DECK_Y := 275.0

## Grand outer landmarks across the 10 km archipelago (all clear of existing starter/inner corridors).
const SOLSTICE_HUB := Vector3(2950.0, 290.0, -520.0)       # Colossal tethered hot-spring balloon sky-platform
const SOLSTICE_SPRING := Vector3(2950.0, 0.9, -520.0)      # Steaming turquoise hot-spring cauldron below Solstice
const SULFUR_SPRING := Vector3(2250.0, 0.9, -1100.0)       # Open geothermal hot-spring anchor (R2 buildable)
const AMBER_SPRING := Vector3(3520.0, 0.9, -180.0)         # Open geothermal hot-spring anchor (R2 buildable)
const SUNBREAK_SANDBAR := Vector3(420.0, 0.9, 520.0)       # Yellow-sand coral atoll & wooden pontoon hamlet
const BLACKWATER_CAVE := Vector3(-780.0, 0.9, 2390.0)      # Misty basalt canyon arch & subterranean smuggler cave airbase
const DEADMANS_ARCH := Vector3(-3100.0, 0.9, -680.0)       # Colossal terracotta sandstone sea-arch & pirate cove
const HIGHSPIRE_CITADEL := Vector3(220.0, 420.0, -4550.0)  # 550 m brass fortress spire piercing the cloud sea

const GRAND_LANDMARKS := [
	{
		"id": "sunbreak_sandbar",
		"name": "Sunbreak Sandbar",
		"region": SUNBREAK,
		"pos": SUNBREAK_SANDBAR,
		"kind": "atoll",
		"label_off": Vector2(10, 4),
	},
	{
		"id": "solstice_hub",
		"name": "Solstice Balloon Hub",
		"region": CALDERA,
		"pos": SOLSTICE_HUB,
		"kind": "balloon_hub",
		"label_off": Vector2(-64, 24),
	},
	{
		"id": "deadmans_arch",
		"name": "Deadman’s Arch",
		"region": PIRATE_REEF,
		"pos": DEADMANS_ARCH,
		"kind": "pirate_reef",
		"label_off": Vector2(10, 14),
	},
	{
		"id": "highspire_citadel",
		"name": "Highspire Citadel",
		"region": CITADEL,
		"pos": HIGHSPIRE_CITADEL,
		"kind": "high_citadel",
		"label_off": Vector2(12, 4),
	},
	{
		"id": "blackwater_cave",
		"name": "Blackwater Cave Base",
		"region": SUNBREAK,
		"pos": BLACKWATER_CAVE,
		"kind": "atoll",
		"label_off": Vector2(10, 8),
	},
]

const PROFILES := {
	SUNBREAK: {
		"id": SUNBREAK,
		"name": "Sunbreak Shoals",
		"danger": "SAFE HAVEN · SLIPWAY TRUCE",
		"safe": true,
		"sky_upper": Color("#1d7bd6"),
		"sky_lower": Color("#a9e3ff"),
		"sun_tint": Color("#fff0c6"),
		"fog_color": Color("#8ecce0"),
		"fog_density": 0.00024,
		"ambient_color": Color("#cde3ea"),
		"ambient_energy": 0.50,
		"sun_color": Color("#fff0cc"),
		"sun_energy": 1.05,
		"cloud_lit": Color("#fffaf0"),
		"cloud_shadow": Color("#6e97b8"),
		"water_shallows": Color("#1eb898"),
		"water_deep": Color("#0d5c78"),
	},
	CALDERA: {
		"id": CALDERA,
		"name": "Caldera Hot Springs",
		"danger": "THERMAL SKIES · BALLOON HUBS",
		"safe": true,
		"sky_upper": Color("#2667a8"),
		"sky_lower": Color("#f5c47c"),
		"sun_tint": Color("#ffd992"),
		"fog_color": Color("#d6ae7c"),
		"fog_density": 0.00027,
		"ambient_color": Color("#e0cbb0"),
		"ambient_energy": 0.48,
		"sun_color": Color("#ffdba1"),
		"sun_energy": 1.08,
		"cloud_lit": Color("#ffedd0"),
		"cloud_shadow": Color("#756c7e"),
		"water_shallows": Color("#38e8d4"),
		"water_deep": Color("#125166"),
	},
	PIRATE_REEF: {
		"id": PIRATE_REEF,
		"name": "Red-Arch Pirate Reef",
		"danger": "CONTESTED · CORSAIR LANES",
		"safe": false,
		"sky_upper": Color("#1759a8"),
		"sky_lower": Color("#f0a66c"),
		"sun_tint": Color("#ffd494"),
		"fog_color": Color("#cf9b78"),
		"fog_density": 0.00025,
		"ambient_color": Color("#dec2ab"),
		"ambient_energy": 0.47,
		"sun_color": Color("#ffd399"),
		"sun_energy": 1.06,
		"cloud_lit": Color("#ffe7c7"),
		"cloud_shadow": Color("#5d6a8c"),
		"water_shallows": Color("#2a8cb0"),
		"water_deep": Color("#0d3676"),
	},
	CITADEL: {
		"id": CITADEL,
		"name": "Cloud-Deck Citadel",
		"danger": "HIGH CROWN · CHARTER PATROLS",
		"safe": false,
		"sky_upper": Color("#0f3f8c"),
		"sky_lower": Color("#c0e2fa"),
		"sun_tint": Color("#fff5db"),
		"fog_color": Color("#8aa9c9"),
		"fog_density": 0.00020,
		"ambient_color": Color("#bdd4eb"),
		"ambient_energy": 0.52,
		"sun_color": Color("#fff4d8"),
		"sun_energy": 1.12,
		"cloud_lit": Color("#f7fbff"),
		"cloud_shadow": Color("#4a6488"),
		"water_shallows": Color("#255f82"),
		"water_deep": Color("#0b224a"),
	},
}

static func landmark_spec(id: String) -> Dictionary:
	for lm in GRAND_LANDMARKS:
		if str(lm["id"]) == id:
			return lm
	return {}

## Spatial blend weights across the 4 grand regions (matches GPU water & rock shaders!).
static func weights(pos: Vector3) -> Dictionary:
	var w_caldera := smoothstep(820.0, 1260.0, pos.x)
	var w_pirate := smoothstep(980.0, 2150.0, -pos.x)
	var w_citadel := smoothstep(1900.0, 3300.0, -pos.z)
	# Citadel dominates far north even if east/west offset; east/west compete in mid latitudes.
	w_caldera *= (1.0 - w_citadel * 0.72)
	w_pirate *= (1.0 - w_citadel * 0.72)
	var outer := clampf(w_caldera + w_pirate + w_citadel, 0.0, 1.0)
	var w_sunbreak := 1.0 - outer
	# Lanternmouth Bay coastal microclimate pocket (-5400, 900): crisp coastal blue/peach sky without affecting chunk_-6_0 (900m north)!
	var lm_pocket := 1.0 - smoothstep(460.0, 760.0, Vector2(pos.x - (-5400.0), pos.z - 900.0).length())
	if lm_pocket > 0.001:
		w_sunbreak = lerpf(w_sunbreak, 0.92, lm_pocket)
		w_pirate *= (1.0 - lm_pocket * 0.92)
		w_caldera *= (1.0 - lm_pocket * 0.92)
		w_citadel *= (1.0 - lm_pocket * 0.92)
	var total := w_sunbreak + w_caldera + w_pirate + w_citadel
	if total <= 0.0001:
		return {SUNBREAK: 1.0, CALDERA: 0.0, PIRATE_REEF: 0.0, CITADEL: 0.0}
	return {
		SUNBREAK: w_sunbreak / total,
		CALDERA: w_caldera / total,
		PIRATE_REEF: w_pirate / total,
		CITADEL: w_citadel / total,
	}

static func dominant_id(pos: Vector3) -> String:
	var w := weights(pos)
	var best_id := SUNBREAK
	var best_w := -1.0
	for k in [SUNBREAK, CALDERA, PIRATE_REEF, CITADEL]:
		if float(w[k]) > best_w:
			best_w = float(w[k])
			best_id = k
	return best_id

static func sample(pos: Vector3) -> Dictionary:
	var w := weights(pos)
	var dom := dominant_id(pos)
	var dom_spec: Dictionary = PROFILES[dom]
	var sky_upper := Color(0, 0, 0, 1)
	var sky_lower := Color(0, 0, 0, 1)
	var sun_tint := Color(0, 0, 0, 1)
	var fog_color := Color(0, 0, 0, 1)
	var ambient_color := Color(0, 0, 0, 1)
	var sun_color := Color(0, 0, 0, 1)
	var cloud_lit := Color(0, 0, 0, 1)
	var cloud_shadow := Color(0, 0, 0, 1)
	var fog_density := 0.0
	var ambient_energy := 0.0
	var sun_energy := 0.0
	for k in [SUNBREAK, CALDERA, PIRATE_REEF, CITADEL]:
		var wt := float(w[k])
		var p: Dictionary = PROFILES[k]
		sky_upper += (p["sky_upper"] as Color) * wt
		sky_lower += (p["sky_lower"] as Color) * wt
		sun_tint += (p["sun_tint"] as Color) * wt
		fog_color += (p["fog_color"] as Color) * wt
		ambient_color += (p["ambient_color"] as Color) * wt
		sun_color += (p["sun_color"] as Color) * wt
		cloud_lit += (p["cloud_lit"] as Color) * wt
		cloud_shadow += (p["cloud_shadow"] as Color) * wt
		fog_density += float(p["fog_density"]) * wt
		ambient_energy += float(p["ambient_energy"]) * wt
		sun_energy += float(p["sun_energy"]) * wt
	# Breaking above the high cloud deck clears fog and deepens the alpine sapphire sky!
	var high_alt := smoothstep(230.0, 340.0, pos.y)
	sky_upper = sky_upper.lerp(Color("#0c3885"), high_alt * 0.45)
	sky_lower = sky_lower.lerp(Color("#d9f0ff"), high_alt * 0.35)
	fog_density *= lerpf(1.0, 0.58, high_alt)
	sun_energy *= lerpf(1.0, 1.12, high_alt)
	return {
		"id": dom,
		"name": str(dom_spec["name"]),
		"danger": str(dom_spec["danger"]),
		"safe": bool(dom_spec["safe"]),
		"above_cloud_deck": pos.y >= CLOUD_DECK_Y,
		"weights": w,
		"sky_upper": sky_upper,
		"sky_lower": sky_lower,
		"sun_tint": sun_tint,
		"fog_color": fog_color,
		"fog_density": fog_density,
		"ambient_color": ambient_color,
		"ambient_energy": ambient_energy,
		"sun_color": sun_color,
		"sun_energy": sun_energy,
		"cloud_lit": cloud_lit,
		"cloud_shadow": cloud_shadow,
	}
