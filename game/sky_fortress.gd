extends RefCounted
## Milestone R6 · Colossal 195 m Pirate Sky-Dreadnought Boss Siege ("The Ironhook"),
## 310 m Carrier Flagship Broadside Salvos, Hangar Deck Refit Upgrades & Sky-Admiral Commission.
## Authoritative persisted state owned by Career ("fortress" v2 block).

const Biomes = preload("res://game/biomes.gd")

const BOSS_BOUNTY := 360
const ADMIRAL_BONUS := 250
const BROADSIDE_UPGRADE_COST := 220
const HANGAR_CRANE_COST := 240
const RESPAWN_SECONDS := 240.0

const ORBIT_CENTER := Vector3(-3180.0, 268.0, -780.0)
const ORBIT_RADIUS := 480.0

# 3 Destructible/Harpooneable Subsystems + Armored Belly Vault Core in Dreadnought local space
const SUBSYSTEM_DEFS := {
	"port_balloon": {"name": "Port Lift-Balloon", "local": Vector3(-34.0, 22.0, 0.0), "max_hp": 120.0, "radius": 28.0},
	"stbd_balloon": {"name": "Starboard Lift-Balloon", "local": Vector3(34.0, 22.0, 0.0), "max_hp": 120.0, "radius": 28.0},
	"dorsal_flak": {"name": "Dorsal Brass Flak Battery", "local": Vector3(0.0, 17.0, -24.0), "max_hp": 110.0, "radius": 18.0},
}
const VAULT_LOCAL := Vector3(0.0, -14.0, 8.0)
const VAULT_MAX_HP := 180.0

# Live volatile boss state
var boss_alive := true
var boss_pos := Vector3(-2700.0, 268.0, -780.0)
var boss_yaw := 0.0
var boss_angle := 0.0
var boss_roll := 0.0
var boss_respawn := 0.0
var boss_fire_cd := 1.8
var vault_hp := VAULT_MAX_HP
var sub_hp: Dictionary = {"port_balloon": 120.0, "stbd_balloon": 120.0, "dorsal_flak": 110.0}
var broadside_cd := 0.0
var last_broadside_flash := 0.0

# Persisted progression & Carrier Flagship Refit upgrades
var upgrade_broadsides := false
var upgrade_hangar_crane := false
var admiral_commissioned := false
var dreadnoughts_sunk := 0
var subsystems_broken := 0
var broadsides_fired := 0
var spent_fortress := 0
var total_earned := 0

func _init() -> void:
	reset_boss()

func reset_boss() -> void:
	boss_alive = true
	boss_respawn = 0.0
	boss_roll = 0.0
	boss_fire_cd = 1.6
	vault_hp = VAULT_MAX_HP
	sub_hp = {"port_balloon": 120.0, "stbd_balloon": 120.0, "dorsal_flak": 110.0}
	boss_pos = ORBIT_CENTER + Vector3(cos(boss_angle) * ORBIT_RADIUS, 0.0, sin(boss_angle) * ORBIT_RADIUS)
	boss_yaw = wrapf(boss_angle + PI * 0.5, -PI, PI)

func launch_dreadnought_hunt() -> Dictionary:
	if boss_alive:
		return {
			"ok": true,
			"pos": boss_pos,
			"message": "Bram: The Ironhook (195 m Sky-Dreadnought) is already prowling Red-Arch Pirate Reef! Compass locked on her hull.",
		}
	reset_boss()
	return {
		"ok": true,
		"pos": boss_pos,
		"message": "Bram: RED ALERT! The 195 m pirate sky-dreadnought THE IRONHOOK has re-entered Red-Arch Pirate Reef! Sever her lift balloons [Shift] or hit her with Carrier Broadsides!",
	}

func carrier_crate_cap() -> int:
	return 10 if upgrade_hangar_crane else 6

func bounty_multiplier() -> float:
	return 1.15 if upgrade_hangar_crane else 1.0

func broken_subsystems_count() -> int:
	var c := 0
	for k in sub_hp:
		if float(sub_hp[k]) <= 0.0:
			c += 1
	return c

func boss_hp_fraction() -> float:
	var cur := maxf(0.0, vault_hp)
	var tot := VAULT_MAX_HP
	for k in SUBSYSTEM_DEFS:
		cur += maxf(0.0, float(sub_hp.get(k, 0.0)))
		tot += float(SUBSYSTEM_DEFS[k]["max_hp"])
	return clampf(cur / maxf(1.0, tot), 0.0, 1.0)

func local_to_world(lp: Vector3) -> Vector3:
	var b := Basis(Vector3.UP, -boss_yaw) * Basis(Vector3.FORWARD, boss_roll)
	return boss_pos + b * lp

func subsystem_world_pos(sid: String) -> Vector3:
	if not SUBSYSTEM_DEFS.has(sid):
		return boss_pos
	return local_to_world(SUBSYSTEM_DEFS[sid]["local"])

func vault_world_pos() -> Vector3:
	return local_to_world(VAULT_LOCAL)

func buy_broadside_upgrade(available_scrip: int) -> Dictionary:
	if upgrade_broadsides:
		return {"ok": false, "message": "Brass Broadside Capacitors are already installed on CSS Sovereign Dawn."}
	if available_scrip < BROADSIDE_UPGRADE_COST:
		return {"ok": false, "message": "Brass Broadside Capacitors cost %d scrip (%d available)." % [BROADSIDE_UPGRADE_COST, available_scrip]}
	upgrade_broadsides = true
	spent_fortress += BROADSIDE_UPGRADE_COST
	return {
		"ok": true,
		"cost": BROADSIDE_UPGRADE_COST,
		"message": "Installed Brass Broadside Capacitors (-%d scrip)! Carrier salvos reload 40%% faster & hit for 65 dmg/shell!" % BROADSIDE_UPGRADE_COST,
	}

func buy_hangar_crane(available_scrip: int) -> Dictionary:
	if upgrade_hangar_crane:
		return {"ok": false, "message": "Hangar Gantry Crane & Salvage Winch is already installed on CSS Sovereign Dawn."}
	if available_scrip < HANGAR_CRANE_COST:
		return {"ok": false, "message": "Hangar Gantry Crane costs %d scrip (%d available)." % [HANGAR_CRANE_COST, available_scrip]}
	upgrade_hangar_crane = true
	spent_fortress += HANGAR_CRANE_COST
	return {
		"ok": true,
		"cost": HANGAR_CRANE_COST,
		"message": "Installed Port Hangar Crane & Salvage Winch (-%d scrip)! Carrier Bulk Hold expanded to 10 crates & +15%% siege bounty!" % HANGAR_CRANE_COST,
	}

func check_admiral_commission(rigging, economy) -> Dictionary:
	if admiral_commissioned:
		return {}
	if dreadnoughts_sunk >= 1 and rigging.nodes.size() >= 1 and economy.trades_completed >= 1:
		admiral_commissioned = true
		total_earned += ADMIRAL_BONUS
		return {
			"awarded": true,
			"pay": ADMIRAL_BONUS,
			"message": "Wren: GRAND SKY-ADMIRAL COMMISSION! You’ve rigged the hot springs, mastered cross-biome trade, and felled The Ironhook — +%d scrip Charter Honors!" % ADMIRAL_BONUS,
		}
	return {}

func fire_carrier_broadside(carrier, combat) -> Dictionary:
	if combat.in_safe_haven(carrier.pos):
		return {"ok": false, "truce": true, "message": "SLIPWAY TRUCE: Carrier broadside batteries locked inside safe Sunbreak Shoals!"}
	if broadside_cd > 0.0:
		return {"ok": false, "message": "Broadside capacitors recharging (%.1fs)..." % broadside_cd}
	broadside_cd = 1.3 if upgrade_broadsides else 2.2
	last_broadside_flash = 0.35
	var shell_dmg := 65.0 if upgrade_broadsides else 48.0
	# Pick priority target: The Ironhook within 720 m first, otherwise nearest combat hostile within 650 m
	var target_pos := Vector3.ZERO
	var target_name := "Open Sky"
	if boss_alive and carrier.pos.distance_to(boss_pos) <= 720.0:
		target_pos = _priority_aim_point()
		target_name = "The Ironhook (195 m)"
	else:
		var nh: Dictionary = combat.nearest_hostile(carrier.pos, 650.0)
		if not nh.is_empty():
			target_pos = nh["pos"]
			target_name = str(nh["name"])
	var right_v: Vector3 = carrier.right()
	var fired := 0
	for idx in 6:
		var side := -1.0 if idx < 3 else 1.0
		var z_off := -55.0 + float(idx % 3) * 55.0
		var muzzle: Vector3 = carrier.local_to_world(Vector3(side * 22.0, 19.5, z_off))
		var dir: Vector3
		if target_pos != Vector3.ZERO:
			var spread := Vector3((float(idx % 3) - 1.0) * 6.0, (float(idx % 2) - 0.5) * 4.0, 0.0)
			dir = (target_pos + spread - muzzle).normalized()
		else:
			dir = (right_v * side + Vector3.UP * 0.08).normalized()
		combat.projectiles.append({
			"kind": "player_shell",
			"pos": muzzle + dir * 6.5,
			"vel": dir * 285.0,
			"dmg": shell_dmg,
			"ttl": 2.6,
			"broadside": true,
		})
		combat.effects.append({"kind": "flak", "pos": muzzle + dir * 8.0, "ttl": 0.22})
		fired += 1
	broadsides_fired += 1
	return {
		"ok": true,
		"fired": fired,
		"message": "Bram: 6-GUN BRASS BROADSIDE SALVO AWAY at %s! (%.0f dmg × 6)" % [target_name, shell_dmg],
	}

func _priority_aim_point() -> Vector3:
	for sid in ["port_balloon", "stbd_balloon", "dorsal_flak"]:
		if float(sub_hp.get(sid, 0.0)) > 0.0:
			return subsystem_world_pos(sid)
	return vault_world_pos()

func try_harpoon_strike(origin: Vector3, forward: Vector3) -> Dictionary:
	if not boss_alive or origin.distance_to(boss_pos) > 240.0:
		return {}
	# First check destructible lift-balloons & dorsal flak battery
	var best_sid := ""
	var best_d := 230.0
	for sid in SUBSYSTEM_DEFS:
		if float(sub_hp.get(sid, 0.0)) <= 0.0:
			continue
		var wp := subsystem_world_pos(sid)
		var to_w := wp - origin
		var d := to_w.length()
		if d < best_d and to_w.normalized().dot(forward) > 0.52:
			best_d = d
			best_sid = sid
	if not best_sid.is_empty():
		var res := _damage_subsystem(best_sid, 85.0)
		res["handled"] = true
		res["pos"] = subsystem_world_pos(best_sid)
		return res
	# Otherwise check Belly Treasure Vault Core for a daring harpoon strongbox snatch!
	var vp := vault_world_pos()
	var to_v := vp - origin
	if to_v.length() <= 220.0 and to_v.normalized().dot(forward) > 0.45:
		var vdmg := 90.0 if broken_subsystems_count() >= 1 else 45.0
		var vres := _damage_vault(vdmg)
		vres["handled"] = true
		vres["pos"] = vp
		return vres
	return {}

func _damage_subsystem(sid: String, dmg: float) -> Dictionary:
	var prev := float(sub_hp.get(sid, 0.0))
	if prev <= 0.0:
		return {}
	var nxt := maxf(0.0, prev - dmg)
	sub_hp[sid] = nxt
	var label := str(SUBSYSTEM_DEFS[sid]["name"])
	if nxt <= 0.0:
		subsystems_broken += 1
		return {
			"broken": true,
			"sid": sid,
			"message": "Bram: DIRECT HIT! The Ironhook’s %s is SHATTERED! (%d/3 subsystems down — belly vault exposed!)" % [label, broken_subsystems_count()],
		}
	return {
		"hit": true,
		"sid": sid,
		"message": "Harpoon/Shell struck The Ironhook’s %s (%.0f HP remaining)!" % [label, nxt],
	}

func _damage_vault(dmg: float) -> Dictionary:
	if not boss_alive:
		return {}
	var scale := 1.0 if broken_subsystems_count() >= 1 else 0.5
	vault_hp = maxf(0.0, vault_hp - dmg * scale)
	if vault_hp <= 0.0:
		boss_alive = false
		boss_respawn = RESPAWN_SECONDS
		dreadnoughts_sunk += 1
		var payout := int(round(float(BOSS_BOUNTY) * bounty_multiplier()))
		total_earned += payout
		return {
			"defeated": true,
			"pay": payout,
			"message": "Bram: THE IRONHOOK IS GOING DOWN!! Corsair Admiral’s Strongbox recovered — +%d scrip Siege Bounty!" % payout,
		}
	return {"hit": true, "message": "Ironhook Belly Vault damaged (%.0f HP left)!" % vault_hp}

func tick(dt: float, combat, player_pos: Vector3, player_safe: bool, carrier_pos: Vector3) -> Dictionary:
	var events: Array[String] = []
	broadside_cd = maxf(0.0, broadside_cd - dt)
	last_broadside_flash = maxf(0.0, last_broadside_flash - dt)

	if not boss_alive:
		boss_respawn -= dt
		if boss_respawn <= 0.0:
			reset_boss()
		return {"events": events}

	# Speed & roll reflect severed lift balloons!
	var port_ok := float(sub_hp.get("port_balloon", 0.0)) > 0.0
	var stbd_ok := float(sub_hp.get("stbd_balloon", 0.0)) > 0.0
	var speed_scale := 1.0
	if not port_ok and not stbd_ok:
		speed_scale = 0.45
	elif not port_ok or not stbd_ok:
		speed_scale = 0.72
	var target_roll := (-0.20 if not port_ok else 0.0) + (0.20 if not stbd_ok else 0.0)
	boss_roll = lerpf(boss_roll, target_roll, minf(1.0, dt * 2.5))
	var target_alt := ORBIT_CENTER.y - (36.0 if (not port_ok and not stbd_ok) else (14.0 if (not port_ok or not stbd_ok) else 0.0))

	boss_angle = wrapf(boss_angle + (18.0 * speed_scale / ORBIT_RADIUS) * dt, -PI, PI)
	boss_pos = Vector3(
		ORBIT_CENTER.x + cos(boss_angle) * ORBIT_RADIUS,
		lerpf(boss_pos.y, target_alt, minf(1.0, dt * 1.4)),
		ORBIT_CENTER.z + sin(boss_angle) * ORBIT_RADIUS
	)
	boss_yaw = wrapf(boss_angle + PI * 0.5, -PI, PI)

	# Dorsal brass flak battery fires crimson shells at player/carrier in Red-Arch if still intact!
	if float(sub_hp.get("dorsal_flak", 0.0)) > 0.0 and not player_safe:
		boss_fire_cd -= dt
		var d_pl := boss_pos.distance_to(player_pos)
		var d_ca := boss_pos.distance_to(carrier_pos)
		if boss_fire_cd <= 0.0 and minf(d_pl, d_ca) <= 460.0:
			boss_fire_cd = 1.9
			var aim_target := player_pos if d_pl <= d_ca else carrier_pos
			var gun_w := subsystem_world_pos("dorsal_flak")
			var dir := (aim_target - gun_w).normalized()
			combat.projectiles.append({
				"kind": "enemy_shell",
				"pos": gun_w + dir * 10.0,
				"vel": dir * 175.0,
				"dmg": 7.5,
				"ttl": 2.4,
			})
			combat.effects.append({"kind": "flak", "pos": gun_w + dir * 11.0, "ttl": 0.22})

	# Check player / gunner / broadside projectiles impacting The Ironhook subsystems or Belly Vault!
	var kept: Array[Dictionary] = []
	for p in combat.projectiles:
		var pk := str(p.get("kind", ""))
		if pk == "enemy_shell" or not boss_alive:
			kept.append(p)
			continue
		var ppos: Vector3 = p["pos"]
		var hit_boss := false
		if ppos.distance_to(boss_pos) <= 115.0:
			# Check live subsystems first
			for sid in SUBSYSTEM_DEFS:
				if float(sub_hp.get(sid, 0.0)) <= 0.0:
					continue
				var wp := subsystem_world_pos(sid)
				if ppos.distance_to(wp) <= float(SUBSYSTEM_DEFS[sid]["radius"]):
					var sres := _damage_subsystem(sid, float(p["dmg"]))
					combat.effects.append({"kind": "explosion" if bool(sres.get("broken", false)) else "spark", "pos": wp, "ttl": 0.55 if bool(sres.get("broken", false)) else 0.22})
					if bool(sres.get("broken", false)):
						events.append(str(sres["message"]))
					hit_boss = true
					break
			# Otherwise check central hull / Belly Treasure Vault core
			if not hit_boss and ppos.distance_to(vault_world_pos()) <= 38.0:
				var vres := _damage_vault(float(p["dmg"]))
				combat.effects.append({"kind": "explosion" if bool(vres.get("defeated", false)) else "spark", "pos": vault_world_pos(), "ttl": 0.9 if bool(vres.get("defeated", false)) else 0.24})
				if bool(vres.get("defeated", false)):
					events.append(str(vres["message"]))
				hit_boss = true
		if not hit_boss:
			kept.append(p)
	combat.projectiles = kept
	return {"events": events}

func record() -> Dictionary:
	return {
		"upgrade_broadsides": upgrade_broadsides,
		"upgrade_hangar_crane": upgrade_hangar_crane,
		"admiral_commissioned": admiral_commissioned,
		"dreadnoughts_sunk": dreadnoughts_sunk,
		"subsystems_broken": subsystems_broken,
		"broadsides_fired": broadsides_fired,
		"spent_fortress": spent_fortress,
		"total_earned": total_earned,
	}

func restore(data: Dictionary) -> bool:
	upgrade_broadsides = false
	upgrade_hangar_crane = false
	admiral_commissioned = false
	dreadnoughts_sunk = 0
	subsystems_broken = 0
	broadsides_fired = 0
	spent_fortress = 0
	total_earned = 0
	reset_boss()
	if data.is_empty():
		return true
	upgrade_broadsides = bool(data.get("upgrade_broadsides", false))
	upgrade_hangar_crane = bool(data.get("upgrade_hangar_crane", false))
	admiral_commissioned = bool(data.get("admiral_commissioned", false))
	dreadnoughts_sunk = int(data.get("dreadnoughts_sunk", 0))
	subsystems_broken = int(data.get("subsystems_broken", 0))
	broadsides_fired = int(data.get("broadsides_fired", 0))
	spent_fortress = int(data.get("spent_fortress", 0))
	total_earned = int(data.get("total_earned", 0))
	var expected_spent := (BROADSIDE_UPGRADE_COST if upgrade_broadsides else 0) + (HANGAR_CRANE_COST if upgrade_hangar_crane else 0)
	if spent_fortress != expected_spent:
		return false
	if dreadnoughts_sunk < 0 or subsystems_broken < 0 or broadsides_fired < 0 or total_earned < 0:
		return false
	if admiral_commissioned and dreadnoughts_sunk <= 0:
		return false
	return true
