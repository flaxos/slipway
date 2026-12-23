extends RefCounted
## Milestone R4 · Sky-Piracy, Manual Nose Autocannons, AI/Manual Dorsal & Deck Gunners,
## Multi-Purpose Physical Harpoon Launcher (Combat Tether, Mid-Air Cargo Snatch, Rigging Cut &
## R2 Cliff Anchor Bolt), Roaming Outer-Region Raiders/Convoys & Slipway Truce Flak Protection.

const Biomes = preload("res://game/biomes.gd")

const GUNNER_COST := 120
const SKIFF_BOUNTY := 85
const GUNBOAT_BOUNTY := 165
const CARGO_PRIZE := 140
const CANNON_COOLDOWN := 0.14
const GUNNER_COOLDOWN := 0.34
const HARPOON_COOLDOWN := 1.4
const CANNON_RANGE := 420.0
const HARPOON_RANGE := 260.0

enum GunnerMode { AI_AUTO, MANUAL, HOLD }

var gunner_hired := false
var gunner_mode := GunnerMode.AI_AUTO
var spent_combat := 0
var total_earned := 0
var pirates_defeated := 0
var prizes_snatched := 0
var cables_severed := 0
var anchors_bolted := 0

# Runtime live world actors & projectiles
var actors: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var harpoon_target_id := ""
var harpoon_timer := 0.0
var cannon_cd := 0.0
var gunner_cd := 0.0
var harpoon_cd := 0.0

func _init() -> void:
	_spawn_default_patrols()

func _spawn_default_patrols() -> void:
	actors.clear()
	# 3 Agile Red-Pennant Corsair Skiffs prowling Red-Arch Pirate Reef (never enter Sunbreak Shoals!)
	for i in 3:
		var ang := float(i) * (TAU / 3.0)
		actors.append({
			"id": "corsair_skiff_%d" % (i + 1),
			"name": "Red-Pennant Skiff #%d" % (i + 1),
			"kind": "skiff",
			"faction": "pirate",
			"center": Biomes.DEADMANS_ARCH + Vector3(0.0, 96.0 + float(i) * 14.0, 0.0),
			"orbit_r": 210.0 + float(i) * 55.0,
			"angle": ang,
			"pos": Biomes.DEADMANS_ARCH + Vector3(cos(ang) * 210.0, 96.0 + float(i) * 14.0, sin(ang) * 210.0),
			"yaw": ang + PI * 0.5,
			"speed": 36.0,
			"hp": 100.0,
			"max_hp": 100.0,
			"alive": true,
			"respawn": 0.0,
			"cargo_intact": false,
			"rigging_cut": false,
			"fire_cd": 1.2 + float(i) * 0.5,
		})
	# 1 Heavily Armed 78 m Pirate Gunboat Airship (The Red Brigand) over Red-Arch Pirate Reef
	actors.append({
		"id": "pirate_gunboat",
		"name": "The Red Brigand (Pirate Gunboat)",
		"kind": "gunboat",
		"faction": "pirate",
		"center": Biomes.DEADMANS_ARCH + Vector3(-240.0, 148.0, 160.0),
		"orbit_r": 180.0,
		"angle": 0.4,
		"pos": Biomes.DEADMANS_ARCH + Vector3(-80.0, 148.0, 230.0),
		"yaw": 1.2,
		"speed": 18.0,
		"hp": 220.0,
		"max_hp": 220.0,
		"alive": true,
		"respawn": 0.0,
		"cargo_intact": true,
		"rigging_cut": false,
		"fire_cd": 1.8,
	})
	# 1 Escorted 92 m Brass Charter Convoy Dirigible (CSS Gilded Tariff) over Cloud-Deck Citadel!
	actors.append({
		"id": "charter_convoy",
		"name": "CSS Gilded Tariff (Charter Convoy)",
		"kind": "convoy",
		"faction": "charter",
		"center": Biomes.HIGHSPIRE_CITADEL + Vector3(160.0, -55.0, 260.0),
		"orbit_r": 290.0,
		"angle": 1.1,
		"pos": Biomes.HIGHSPIRE_CITADEL + Vector3(290.0, -55.0, 510.0),
		"yaw": -0.8,
		"speed": 15.0,
		"hp": 260.0,
		"max_hp": 260.0,
		"alive": true,
		"respawn": 0.0,
		"cargo_intact": true,
		"rigging_cut": false,
		"fire_cd": 2.4,
	})

func actor_by_id(aid: String) -> Dictionary:
	for a in actors:
		if str(a["id"]) == aid:
			return a
	return {}

func gunner_mode_label() -> String:
	if not gunner_hired:
		return "UNSTAFFED"
	match gunner_mode:
		GunnerMode.AI_AUTO: return "AI AUTO"
		GunnerMode.MANUAL: return "MANUAL"
		GunnerMode.HOLD: return "HOLD FIRE"
	return "AI AUTO"

func hire_gunner(available_scrip: int) -> Dictionary:
	if gunner_hired:
		return {"ok": false, "message": "Bram is already staffing your dorsal & carrier deck turrets."}
	if available_scrip < GUNNER_COST:
		return {"ok": false, "message": "Hiring Gunner Bram needs %d scrip (%d available)." % [GUNNER_COST, available_scrip]}
	gunner_hired = true
	gunner_mode = GunnerMode.AI_AUTO
	spent_combat += GUNNER_COST
	return {
		"ok": true,
		"cost": GUNNER_COST,
		"message": "Bram: Dorsal & deck turrets oiled and loaded (-%d scrip)! Press [,] to cycle AI Auto / Manual / Hold Fire." % GUNNER_COST,
	}

func cycle_gunner_mode() -> String:
	if not gunner_hired:
		return "Hire Gunner Bram in Workshop [Tab] (120 scrip) to staff dorsal & deck turrets."
	gunner_mode = (gunner_mode + 1) % 3
	return "Bram: Turret orders switched to %s." % gunner_mode_label()

func in_safe_haven(pos: Vector3) -> bool:
	# Neutral Sunbreak Shoals & all inner Slipway Truce harbours suppress weapons!
	return Biomes.dominant_id(pos) == Biomes.SUNBREAK

func nearest_hostile(pos: Vector3, max_dist := 560.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for a in actors:
		if not bool(a["alive"]):
			continue
		var d := pos.distance_to(a["pos"])
		if d < best_d:
			best_d = d
			best = a
	return best

func _aim_cone_target(origin: Vector3, fwd: Vector3, max_range: float, min_dot := 0.86) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -1.0
	for a in actors:
		if not bool(a["alive"]):
			continue
		var to_a: Vector3 = (a["pos"] as Vector3) - origin
		var d := to_a.length()
		if d < 6.0 or d > max_range:
			continue
		var dot := fwd.dot(to_a / d)
		if dot >= min_dot and dot > best_score:
			best_score = dot
			best = a
	return best

## Manual Nose Autocannons (Ctrl / Left Click)
func fire_nose_guns(origin: Vector3, fwd: Vector3) -> Dictionary:
	if in_safe_haven(origin):
		effects.append({"kind": "flak", "pos": origin + fwd * 42.0, "ttl": 0.45})
		return {"ok": false, "truce": true, "message": "SLIPWAY TRUCE: Weapons locked inside safe Sunbreak Shoals! Fly to Red-Arch Pirate Reef or Cloud-Deck Citadel."}
	if cannon_cd > 0.0:
		return {"ok": false}
	cannon_cd = CANNON_COOLDOWN
	var dir := fwd.normalized()
	var assisted := _aim_cone_target(origin, dir, CANNON_RANGE, 0.90)
	if not assisted.is_empty():
		dir = ((assisted["pos"] as Vector3) - origin).normalized()
	var right := dir.cross(Vector3.UP)
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	for side in [-1.0, 1.0]:
		projectiles.append({
			"kind": "player_shell",
			"pos": origin + right * (side * 1.4) + dir * 4.0,
			"vel": dir * 240.0,
			"dmg": 18.0,
			"ttl": 1.85,
		})
	return {"ok": true, "fired": true}

## Multi-Purpose Physical Harpoon Launcher (Shift / Right Click):
## 1) Pirate Skiff -> Tether & Yank (cripples speed + 30 dmg)
## 2) Pirate Gunboat / Charter Convoy -> Snatches slung Cargo Crate (+140 scrip) & Severs Rigging Cable!
## 3) Open Cliff / Terrain / Hot Spring (no hostile ahead) -> Fires a Brass Cliff Anchor Bolt straight into R2 Rigging!
func fire_harpoon(origin: Vector3, fwd: Vector3, rigging = null, bolt_target: Variant = null) -> Dictionary:
	if harpoon_cd > 0.0:
		return {"ok": false}
	harpoon_cd = HARPOON_COOLDOWN
	var dir := fwd.normalized()
	var target := _aim_cone_target(origin, dir, HARPOON_RANGE, 0.80)
	if not target.is_empty():
		if in_safe_haven(origin):
			return {"ok": false, "truce": true, "message": "SLIPWAY TRUCE: Harpoon combat lock active inside neutral Sunbreak Shoals."}
		var tid := str(target["id"])
		var kind := str(target["kind"])
		harpoon_target_id = tid
		harpoon_timer = 5.5
		effects.append({"kind": "spark", "pos": target["pos"], "ttl": 0.55})
		if kind in ["gunboat", "convoy"]:
			var msg_parts: Array[String] = []
			if bool(target["cargo_intact"]):
				target["cargo_intact"] = false
				prizes_snatched += 1
				total_earned += CARGO_PRIZE
				msg_parts.append("Snatched slung cargo pod (+%d scrip prize!)" % CARGO_PRIZE)
			if not bool(target["rigging_cut"]):
				target["rigging_cut"] = true
				cables_severed += 1
				target["speed"] = float(target["speed"]) * 0.45
				target["hp"] = maxf(10.0, float(target["hp"]) - 55.0)
				msg_parts.append("severed main rigging cable (-55% speed!)")
			if msg_parts.is_empty():
				target["hp"] = maxf(0.0, float(target["hp"]) - 35.0)
				msg_parts.append("ripped hull plating (-35 dmg)")
			return {
				"ok": true,
				"mode": "snatch_cut",
				"target_id": tid,
				"message": "Harpoon bullseye on %s: %s!" % [str(target["name"]), " & ".join(msg_parts)],
			}
		else:
			# Pirate skiff: tether & yank off course + structural impact!
			target["hp"] = maxf(0.0, float(target["hp"]) - 34.0)
			target["speed"] = float(target["speed"]) * 0.40
			if float(target["hp"]) <= 0.0:
				return _handle_actor_defeat(target, "Harpoon yank wrecked")
			return {
				"ok": true,
				"mode": "tether",
				"target_id": tid,
				"message": "Harpoon tethered %s! Dragging speed down — finish with guns [Ctrl]!" % str(target["name"]),
			}
	# No hostile target in front -> the harpoon is a Cliff Anchor Bolt, but only if it bites real rock.
	if rigging != null:
		if not (bolt_target is Vector3):
			return {"ok": false, "message": "Harpoon flew clear — no rock within 120 m to bolt into. Aim at a cliff face."}
		var bolt_pos: Vector3 = bolt_target
		var res: Dictionary = rigging.place_module("pylon", bolt_pos, 0, true)
		if bool(res.get("ok", false)):
			anchors_bolted += 1
			effects.append({"kind": "spark", "pos": bolt_pos, "ttl": 0.5})
			return {
				"ok": true,
				"mode": "anchor_bolt",
				"node_id": str(res["id"]),
				"message": "Harpoon Anchor Bolt planted %s! Hook a live pulley cable with [N] or open [I] Rigging." % str(res["node"]["label"]),
			}
	return {"ok": false, "message": "Harpoon fired clear — aim at a pirate, convoy airship, or open cliff/sky space."}

func _handle_actor_defeat(a: Dictionary, prefix := "Downed") -> Dictionary:
	a["alive"] = false
	a["hp"] = 0.0
	a["respawn"] = 90.0
	if harpoon_target_id == str(a["id"]):
		harpoon_target_id = ""
		harpoon_timer = 0.0
	effects.append({"kind": "explosion", "pos": a["pos"], "ttl": 0.9})
	var pay := GUNBOAT_BOUNTY if str(a["kind"]) in ["gunboat", "convoy"] else SKIFF_BOUNTY
	pirates_defeated += 1
	total_earned += pay
	return {
		"ok": true,
		"defeated": true,
		"pay": pay,
		"message": "Bram: %s %s! Salvage bounty +%d scrip credited." % [prefix, str(a["name"]), pay],
	}

func tick(dt: float, player_pos: Vector3, player_safe: bool, carrier_pos := Vector3.ZERO, carrier_helm := false, stealth := false) -> Dictionary:
	cannon_cd = maxf(0.0, cannon_cd - dt)
	gunner_cd = maxf(0.0, gunner_cd - dt)
	harpoon_cd = maxf(0.0, harpoon_cd - dt)
	if harpoon_timer > 0.0:
		harpoon_timer = maxf(0.0, harpoon_timer - dt)
		if harpoon_timer <= 0.0:
			harpoon_target_id = ""

	var events: Array[String] = []
	var player_hits := 0
	var gunner_fired := false

	# 1) Update roaming outer-region Pirate Skiffs, Gunboat & Charter Convoy
	for a in actors:
		if not bool(a["alive"]):
			a["respawn"] = maxf(0.0, float(a["respawn"]) - dt)
			if float(a["respawn"]) <= 0.0:
				a["alive"] = true
				a["hp"] = float(a["max_hp"])
				a["cargo_intact"] = str(a["kind"]) in ["gunboat", "convoy"]
				a["rigging_cut"] = false
				a["speed"] = 36.0 if str(a["kind"]) == "skiff" else (18.0 if str(a["kind"]) == "gunboat" else 15.0)
			continue
		var spd := float(a["speed"])
		var rad := float(a["orbit_r"])
		var ang := float(a["angle"]) + (spd / maxf(40.0, rad)) * dt
		a["angle"] = ang
		var center: Vector3 = a["center"]
		var next_pos := center + Vector3(cos(ang) * rad, sin(ang * 2.0) * 8.0, sin(ang) * rad)
		# Pull tethered pirate skiff gently toward player!
		if harpoon_target_id == str(a["id"]) and str(a["kind"]) == "skiff":
			next_pos = (a["pos"] as Vector3).lerp(player_pos + Vector3(0, 6, 0), minf(1.0, dt * 0.65))
		var step := next_pos - (a["pos"] as Vector3)
		if step.length_squared() > 0.01:
			a["yaw"] = atan2(step.x, -step.z)
		a["pos"] = next_pos
		# Hostile return fire ONLY when player is in contested skies & within 340 m!
		if str(a["faction"]) == "pirate" and not player_safe:
			var dist := (a["pos"] as Vector3).distance_to(player_pos)
			var detect_r := 170.0 if stealth else 340.0
			if dist < detect_r:
				a["fire_cd"] = float(a["fire_cd"]) - dt
				if float(a["fire_cd"]) <= 0.0:
					a["fire_cd"] = 2.1 if str(a["kind"]) == "skiff" else 1.5
					var aim := (player_pos - (a["pos"] as Vector3)).normalized()
					projectiles.append({
						"kind": "enemy_shell",
						"pos": (a["pos"] as Vector3) + aim * 8.0,
						"vel": aim * 165.0,
						"dmg": 0.03,
						"ttl": 2.1,
					})

	# 2) Hired AI Dorsal & Carrier Deck Gunner (Bram) auto-tracks nearby hostiles in contested skies!
	if gunner_hired and gunner_mode == GunnerMode.AI_AUTO and not player_safe and gunner_cd <= 0.0:
		var gun_origin := carrier_pos + Vector3.UP * 28.0 if carrier_helm else (player_pos + Vector3.UP * 2.5)
		var near := nearest_hostile(gun_origin, 340.0)
		if not near.is_empty():
			gunner_cd = GUNNER_COOLDOWN
			gunner_fired = true
			var dir := ((near["pos"] as Vector3) - gun_origin).normalized()
			projectiles.append({
				"kind": "gunner_shell",
				"pos": gun_origin + dir * 5.0,
				"vel": dir * 235.0,
				"dmg": 15.0,
				"ttl": 1.75,
			})

	# 3) Advance projectiles & evaluate impacts
	var keep_proj: Array[Dictionary] = []
	for pr in projectiles:
		pr["ttl"] = float(pr["ttl"]) - dt
		if float(pr["ttl"]) <= 0.0:
			continue
		var ppos: Vector3 = (pr["pos"] as Vector3) + (pr["vel"] as Vector3) * dt
		pr["pos"] = ppos
		var hit := false
		var pkind := str(pr["kind"])
		if pkind in ["player_shell", "gunner_shell"]:
			for a in actors:
				if not bool(a["alive"]):
					continue
				var hit_r := 28.0 if str(a["kind"]) in ["gunboat", "convoy"] else 15.0
				if ppos.distance_to(a["pos"]) <= hit_r:
					hit = true
					a["hp"] = maxf(0.0, float(a["hp"]) - float(pr["dmg"]))
					effects.append({"kind": "spark", "pos": ppos, "ttl": 0.25})
					if float(a["hp"]) <= 0.0:
						var dres := _handle_actor_defeat(a, "Gunner Bram downed" if pkind == "gunner_shell" else "Shot down")
						events.append(str(dres["message"]))
					break
		elif pkind == "enemy_shell":
			if ppos.distance_to(player_pos) <= 9.5:
				hit = true
				player_hits += 1
				effects.append({"kind": "spark", "pos": ppos, "ttl": 0.30})
		if not hit:
			keep_proj.append(pr)
	projectiles = keep_proj

	# 4) Decay transient sparks/explosions/flak bursts
	var keep_fx: Array[Dictionary] = []
	for fx in effects:
		fx["ttl"] = float(fx["ttl"]) - dt
		if float(fx["ttl"]) > 0.0:
			keep_fx.append(fx)
	effects = keep_fx

	return {
		"events": events,
		"player_hits": player_hits,
		"gunner_fired": gunner_fired,
	}

func record() -> Dictionary:
	return {
		"gunner_hired": gunner_hired,
		"gunner_mode": gunner_mode,
		"spent_combat": spent_combat,
		"total_earned": total_earned,
		"pirates_defeated": pirates_defeated,
		"prizes_snatched": prizes_snatched,
		"cables_severed": cables_severed,
		"anchors_bolted": anchors_bolted,
	}

func restore(data: Dictionary) -> bool:
	gunner_hired = false
	gunner_mode = GunnerMode.AI_AUTO
	spent_combat = 0
	total_earned = 0
	pirates_defeated = 0
	prizes_snatched = 0
	cables_severed = 0
	anchors_bolted = 0
	harpoon_target_id = ""
	harpoon_timer = 0.0
	projectiles.clear()
	effects.clear()
	_spawn_default_patrols()
	if data.is_empty():
		return true
	gunner_hired = bool(data.get("gunner_hired", false))
	var gm := int(data.get("gunner_mode", GunnerMode.AI_AUTO))
	if gm < 0 or gm > 2:
		return false
	gunner_mode = gm
	spent_combat = int(data.get("spent_combat", 0))
	total_earned = int(data.get("total_earned", 0))
	pirates_defeated = int(data.get("pirates_defeated", 0))
	prizes_snatched = int(data.get("prizes_snatched", 0))
	cables_severed = int(data.get("cables_severed", 0))
	anchors_bolted = int(data.get("anchors_bolted", 0))
	if spent_combat < 0 or total_earned < 0 or pirates_defeated < 0 or prizes_snatched < 0 or cables_severed < 0 or anchors_bolted < 0:
		return false
	if spent_combat != (GUNNER_COST if gunner_hired else 0):
		return false
	return true
