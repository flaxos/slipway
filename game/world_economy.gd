extends RefCounted
## Milestone R5 · Dynamic 4-Region Trade Manifest (Aircraft + 310 m Carrier Bulk Hold)
## & Dynamic Pirate Raids on Player Rigging Networks.

const Biomes = preload("res://game/biomes.gd")

const RAID_BOUNTY := 210
const PLANE_CRATE_CAP := 2
const CARRIER_CRATE_CAP := 6

const GOODS := [
	{
		"id": "timber_hemp",
		"name": "Sun-Cured Timber & Hemp Rigging",
		"origin": Biomes.SUNBREAK,
		"boom": Biomes.CALDERA,
		"buy": 60,
		"sell_boom": 135,
		"sell_std": 95,
		"mass": 90.0,
	},
	{
		"id": "mineral_cells",
		"name": "Pressurized Mineral Steam Cells",
		"origin": Biomes.CALDERA,
		"boom": Biomes.CITADEL,
		"buy": 75,
		"sell_boom": 165,
		"sell_std": 115,
		"mass": 100.0,
	},
	{
		"id": "red_spice",
		"name": "Red-Spice & Salvaged Brass Relics",
		"origin": Biomes.PIRATE_REEF,
		"boom": Biomes.CITADEL,
		"buy": 90,
		"sell_boom": 205,
		"sell_std": 140,
		"mass": 85.0,
	},
	{
		"id": "gyro_optics",
		"name": "Charter Precision Gyro-Instruments",
		"origin": Biomes.CITADEL,
		"boom": Biomes.SUNBREAK,
		"buy": 85,
		"sell_boom": 190,
		"sell_std": 130,
		"mass": 80.0,
	},
]

const VALID_GOODS := ["timber_hemp", "mineral_cells", "red_spice", "gyro_optics"]

var hold: Dictionary = {}  # good_id -> crate_count
var spent_trade := 0
var total_earned := 0
var trades_completed := 0
var raids_repelled := 0
var active_raid_node_id := ""
var active_raid_pos := Vector3.ZERO
var raid_active := false

static func good_spec(gid: String) -> Dictionary:
	for g in GOODS:
		if str(g["id"]) == gid:
			return g
	return {}

static func regional_good(region_id: String) -> Dictionary:
	for g in GOODS:
		if str(g["origin"]) == region_id:
			return g
	return GOODS[0]

func total_crates() -> int:
	var c := 0
	for k in hold:
		c += int(hold[k])
	return c

func cargo_mass() -> float:
	var m := 0.0
	for k in hold:
		var spec := good_spec(str(k))
		if not spec.is_empty():
			m += float(int(hold[k])) * float(spec["mass"])
	return m

func sell_price(gid: String, current_region: String) -> int:
	var spec := good_spec(gid)
	if spec.is_empty():
		return 0
	if str(spec["origin"]) == current_region:
		return int(spec["buy"])  # refund/local value at origin
	if str(spec["boom"]) == current_region:
		return int(spec["sell_boom"])
	return int(spec["sell_std"])

func buy_local_crate(region_id: String, available_scrip: int, on_carrier := false, carrier_cap_override := 0) -> Dictionary:
	var c_cap := carrier_cap_override if carrier_cap_override > 0 else CARRIER_CRATE_CAP
	var cap := c_cap if on_carrier else PLANE_CRATE_CAP
	if total_crates() >= cap:
		return {"ok": false, "message": "Trade hold full (%d/%d crates%s). Deliver to another region for 2.2× boom profit!" % [total_crates(), cap, " · 310 m Carrier" if on_carrier else ""]}
	var spec := regional_good(region_id)
	var gid := str(spec["id"])
	var cost := int(spec["buy"])
	if available_scrip < cost:
		return {"ok": false, "message": "%s costs %d scrip (%d available)." % [str(spec["name"]), cost, available_scrip]}
	hold[gid] = int(hold.get(gid, 0)) + 1
	spent_trade += cost
	var boom_name := str(Biomes.PROFILES[str(spec["boom"])]["name"])
	return {
		"ok": true,
		"good_id": gid,
		"cost": cost,
		"message": "Loaded 1 crate of %s (-%d scrip · %d/%d hold) — sells for +%d scrip BOOM in %s!" % [
			str(spec["name"]), cost, total_crates(), cap, int(spec["sell_boom"]), boom_name
		],
	}

func sell_foreign_crates(region_id: String) -> Dictionary:
	var sold := 0
	var payout := 0
	var boom_hits := 0
	var remaining: Dictionary = {}
	for k in hold:
		var gid := str(k)
		var qty := int(hold[gid])
		if qty <= 0:
			continue
		var spec := good_spec(gid)
		if spec.is_empty() or str(spec["origin"]) == region_id:
			remaining[gid] = qty
			continue
		var unit := sell_price(gid, region_id)
		sold += qty
		payout += qty * unit
		if str(spec["boom"]) == region_id:
			boom_hits += qty
	if sold <= 0:
		return {"ok": false, "message": "No foreign regional commodities aboard to sell here — buy local cargo and haul to a distant biome!"}
	hold = remaining
	total_earned += payout
	trades_completed += sold
	var boom_txt := " (2.2× REGIONAL BOOM!)" if boom_hits > 0 else ""
	return {
		"ok": true,
		"sold": sold,
		"pay": payout,
		"message": "Sold %d regional trade crate(s) in %s for +%d scrip%s!" % [
			sold, str(Biomes.PROFILES[region_id]["name"]), payout, boom_txt
		],
	}

func start_rig_raid(rigging, combat) -> Dictionary:
	if raid_active:
		return {"ok": false, "message": "A Red-Pennant Rigging Raid is already underway!"}
	if rigging.nodes.is_empty():
		return {"ok": false, "message": "Build at least one Aerial Rigging anchor [I] before raiders target your network."}
	var target_node: Dictionary = rigging.nodes[rigging.nodes.size() - 1]
	active_raid_node_id = str(target_node["id"])
	active_raid_pos = rigging.node_world_pos(target_node)
	raid_active = true
	# Spawn 2 aggressive raid skiffs orbiting the targeted player rigging anchor!
	for i in 2:
		var rid := "raid_skiff_%d" % (i + 1)
		var existing: Dictionary = combat.actor_by_id(rid)
		var ang := float(i) * PI
		var rpos := active_raid_pos + Vector3(cos(ang) * 145.0, 28.0 + float(i) * 12.0, sin(ang) * 145.0)
		if existing.is_empty():
			combat.actors.append({
				"id": rid,
				"name": "Raid Corsair #%d" % (i + 1),
				"kind": "skiff",
				"faction": "pirate",
				"raid": true,
				"center": active_raid_pos + Vector3(0.0, 32.0, 0.0),
				"orbit_r": 140.0 + float(i) * 28.0,
				"angle": ang,
				"pos": rpos,
				"yaw": ang + PI * 0.5,
				"speed": 34.0,
				"hp": 75.0,
				"max_hp": 75.0,
				"alive": true,
				"respawn": 99999.0,
				"cargo_intact": false,
				"rigging_cut": false,
				"fire_cd": 1.6,
			})
		else:
			existing["center"] = active_raid_pos + Vector3(0.0, 32.0, 0.0)
			existing["pos"] = rpos
			existing["hp"] = 75.0
			existing["alive"] = true
			existing["respawn"] = 99999.0
	return {
		"ok": true,
		"pos": active_raid_pos,
		"message": "Bram: RED ALERT! Two Red-Pennant raiders are hitting %s! Flak turrets opening fire — defend the rig for +%d scrip!" % [
			str(target_node["label"]), RAID_BOUNTY
		],
	}

func check_raid_status(combat) -> Dictionary:
	if not raid_active:
		return {}
	var alive := 0
	for a in combat.actors:
		if bool(a.get("raid", false)) and bool(a.get("alive", false)):
			alive += 1
	if alive == 0:
		raid_active = false
		active_raid_node_id = ""
		raids_repelled += 1
		total_earned += RAID_BOUNTY
		return {
			"repelled": true,
			"pay": RAID_BOUNTY,
			"message": "Wren: Pirate raid repelled! Your rigging network is safe — Guild Defense Bounty +%d scrip credited!" % RAID_BOUNTY,
		}
	return {}

func record() -> Dictionary:
	var h_out: Dictionary = {}
	for k in hold:
		var qty := int(hold[k])
		if qty > 0:
			h_out[str(k)] = qty
	return {
		"hold": h_out,
		"spent_trade": spent_trade,
		"total_earned": total_earned,
		"trades_completed": trades_completed,
		"raids_repelled": raids_repelled,
	}

func restore(data: Dictionary, max_crates := CARRIER_CRATE_CAP) -> bool:
	hold.clear()
	spent_trade = 0
	total_earned = 0
	trades_completed = 0
	raids_repelled = 0
	raid_active = false
	active_raid_node_id = ""
	if data.is_empty():
		return true
	var h = data.get("hold", {})
	if not (h is Dictionary):
		return false
	var count := 0
	for k in h:
		var gid := str(k)
		var qty := int(h[k])
		if not (gid in VALID_GOODS) or qty < 0 or qty > max_crates:
			return false
		if qty > 0:
			hold[gid] = qty
			count += qty
	if count > max_crates:
		return false
	spent_trade = int(data.get("spent_trade", 0))
	total_earned = int(data.get("total_earned", 0))
	trades_completed = int(data.get("trades_completed", 0))
	raids_repelled = int(data.get("raids_repelled", 0))
	if spent_trade < 0 or total_earned < 0 or trades_completed < 0 or raids_repelled < 0:
		return false
	return true
