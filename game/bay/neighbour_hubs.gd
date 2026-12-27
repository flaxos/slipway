extends Node3D
## Sprint P7 + Living Archipelago Sprint 01 · Authored Archipelago Neighbour Hubs
## (Barnacle Jack's, Wren's Grotto, Kiln Bay, Port Orlov & Blackwater Cove).
## Physical parcel custody: outbound sales and barters consume cargo physically loaded aboard
## the docked skiff or seaplane, never remotely from First Light's home warehouse.
## Barnacle Jack's Yard tracks persistent washer repair, finite washed timber lots, bounded
## stock-curve fitting quotes, locked bids, idempotent receipts, and a live moving timber carriage.

const Region = preload("res://game/region.gd")
const Blackwater = preload("res://game/world/blackwater_layout.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const WrensLayout = preload("res://game/world/wrens_grotto_layout.gd")
const SkyClock = preload("res://game/sky_clock.gd")
const Palette = preload("res://game/palette.gd")
const KitVisuals = preload("res://game/kit/kit_visuals.gd")
const LivingWorld = preload("res://game/living_world.gd")

const HUB_DOCK_RADIUS := 68.0
const BOOM_PERIOD_S := 180.0
const BOOM_BONUS_MULT := 1.35
const SHIFT_SECONDS := 360.0
const VEHICLE_CARGO_CAP := 8
const OPEN_WHARF_STORAGE_CAP := 120
const WAREHOUSE_BONUS_CAP := 180
const JACKS_TARGET_STOCK := 4
const JACKS_BASE_FITTING_PRICE := 32
const JACKS_SHIFT_BUDGET := 160
const WRENS_TARGET_STOCK := 4
const WRENS_BASE_PLANK_PRICE := 26
const WRENS_SHIFT_BUDGET := 160
const WRENS_REPAIR_PAYOUT := 20
const QUOTE_LOCK_WINDOW_S := 180.0
const WEATHER_EXTEND_S := 60.0
const VALID_RESOURCES := ["driftwood", "scrap", "brass", "planks", "rope", "fittings", "caldera_silk", "volcanic_ore"]

const HUBS := [
	{
		"id": "jacks",
		"short": "JACK'S",
		"name": "Barnacle Jack's Yard",
		"subtitle": "Sunbreak Timber & Hardware Slip",
		"pos": Vector3(0.0, 0.9, 10.0),
		"specialty": {"label": "Barter Timber Lot (+4 Driftwood · 1 Rope aboard)", "give": {"driftwood": 4}, "cost": {"rope": 1}},
		"trade": {"label": "Deliver 1 Brass Fitting aboard (+32 base scrip)", "inputs": {"fittings": 1}, "scrip": 32},
		"blueprint": {"id": "bp_warehouse_depot", "label": "Blueprint: Timber Warehouse Depot", "cost_scrip": 18, "unlocks": ["warehouse_depot"]},
		"recruit": {"id": "crew_ivo", "name": "Bosun Ivo", "role": "Flak & Yard Boss (+25% Turret fire)", "cost_scrip": 22},
	},
	{
		"id": "wrens",
		"short": "WREN",
		"name": "Wren's Grotto",
		"subtitle": "Solstice Silk & Windcraft Cove",
		"pos": Vector3(82.0, 0.9, -310.0),
		"specialty": {"label": "Load Caldera Silk (+2 Silk · Free Sample / Trade)", "give": {"caldera_silk": 2}, "cost": {}},
		"trade": {"label": "Sell 2 Milled Planks aboard (+26 scrip)", "inputs": {"planks": 2}, "scrip": 26},
		"blueprint": {"id": "bp_hangar_slip", "label": "Blueprint: Twin-Door Seaplane Hangar", "cost_scrip": 20, "unlocks": ["hangar_slip"]},
		"recruit": {"id": "crew_lin", "name": "Sora's Lin", "role": "Grotto Salvager (+25% Scrap yield)", "cost_scrip": 22},
	},
	{
		"id": "kiln",
		"short": "KILN",
		"name": "Kiln Bay Furnace Slip",
		"subtitle": "Volcanic Caldera Ore & Boiler Works",
		"pos": Vector3(1149.0, 0.9, -261.0),
		"specialty": {"label": "Load Volcanic Ore (+2 Volcanic Ore · Free Dock Load)", "give": {"volcanic_ore": 2}, "cost": {}},
		"trade": {"label": "Sell 2 Scrap + 1 Fitting aboard (+38 scrip)", "inputs": {"scrap": 2, "fittings": 1}, "scrip": 38},
		"blueprint": {"id": "bp_foundry_smelter", "label": "Blueprint: Airship Sky Mast Charter", "cost_scrip": 24, "unlocks": ["airship_mast"]},
		"recruit": {"id": "crew_bran", "name": "Stoker Bran", "role": "Boiler Engineer (+15% Haul & Steam)", "cost_scrip": 24},
	},
	{
		"id": "orlov",
		"short": "ORLOV",
		"name": "Port Orlov Citadel",
		"subtitle": "Emerald Basin Commerce & Admiralty Wharf",
		"pos": Vector3(-1180.0, 0.9, -1380.0),
		"specialty": {"label": "Import High-Loom Caldera Silk (+2 Silk · 1 Brass aboard)", "give": {"caldera_silk": 2}, "cost": {"brass": 1}},
		"trade": {"label": "Export 2 Caldera Silk aboard -> Orlov Market (+48 scrip)", "inputs": {"caldera_silk": 2}, "scrip": 48},
		"blueprint": {"id": "bp_trading_port_pack", "label": "Blueprint: Trading Port Market Hall", "cost_scrip": 22, "unlocks": ["market_hall", "hangar_slip"]},
		"recruit": {"id": "crew_nadia", "name": "Nadia", "role": "Orlov Gunnery Officer", "cost_scrip": 25},
	},
	{
		"id": "blackwater",
		"short": "BLKWTR",
		"name": "Blackwater Smuggler Cave",
		"subtitle": "Subterranean Cavern & Relic Contraband Pier",
		"pos": Vector3(-780.0, 0.9, 2390.0),
		"specialty": {"label": "Salvage Cave Relics (+2 Brass +1 Volcanic Ore · Free)", "give": {"brass": 2, "volcanic_ore": 1}, "cost": {}},
		"trade": {"label": "Fence 2 Volcanic Ore aboard -> Blackwater (+44 scrip)", "inputs": {"volcanic_ore": 2}, "scrip": 44},
		"blueprint": {"id": "bp_smuggler_mast", "label": "Blueprint: Outpost Signal Mast", "cost_scrip": 20, "unlocks": ["outpost_beacon"]},
		"recruit": {"id": "crew_bruno", "name": "Bruno", "role": "Cavern Rig Master", "cost_scrip": 24},
	},
]

var compass_idx := 0  ## 0 = First Light Bay, 1..5 = HUBS[0..4]
var _markers: Node3D
var _beacon_labels: Dictionary = {}
var _beacon_lamps: Dictionary = {}
var _npr = null

# Barnacle Jack's Yard live visual machinery (Sprint 01)
var jacks_yard_root: Node3D
var jacks_washer_drum: Node3D
var jacks_repair_collar: MeshInstance3D
var jacks_washer_lamp: MeshInstance3D
var jacks_washer_omni: OmniLight3D
var jacks_washer_sign: Label3D
var jacks_carriage: Node3D
var jacks_lot_stacks: Array[Node3D] = []
var jacks_steam_puffs: Array[MeshInstance3D] = []
var _jacks_carriage_phase := 0.0
var _jacks_drum_spin := 0.0
var last_expiry_msg := ""
var last_expired_hub := ""

static func boom_hub_id(clock: float) -> String:
	var idx: int = int(floor(maxf(0.0, clock) / BOOM_PERIOD_S)) % HUBS.size()
	return str(HUBS[idx]["id"])

static func boom_time_left(clock: float) -> float:
	return BOOM_PERIOD_S - fmod(maxf(0.0, clock), BOOM_PERIOD_S)

static func boom_hub(clock: float) -> Dictionary:
	var bid := boom_hub_id(clock)
	for h in HUBS:
		if str(h["id"]) == bid:
			return h
	return HUBS[0]

static func legacy_specialty_items(hub_id: String) -> Dictionary:
	match hub_id:
		"jacks": return {"driftwood": 4}
		"wrens": return {"caldera_silk": 2}
		"kiln": return {"volcanic_ore": 2}
		"orlov": return {"caldera_silk": 2}
		"blackwater": return {"brass": 2, "volcanic_ore": 1}
	return {}

static func hub_short_mark(hub_id: String) -> String:
	if hub_id == "first_light":
		return "FL"
	var h := _by_id(hub_id)
	return str(h.get("short", hub_id.to_upper())) if not h.is_empty() else hub_id.to_upper()

static func home_storage_cap(bay_builder) -> int:
	if bay_builder == null:
		return 99999
	return OPEN_WHARF_STORAGE_CAP + bay_builder.count_with_tag("warehouse") * WAREHOUSE_BONUS_CAP

static func stock_curve_price(base: int, target: int, position: int) -> int:
	if target <= 0:
		return base
	var mult := clampf(1.0 + 0.5 * float(target - position) / float(target), 0.70, 1.35)
	return roundi(float(base) * mult)

static func _resource_label(rid: String, qty: int) -> String:
	if qty == 1:
		match rid:
			"fittings": return "Fitting"
			"planks": return "Plank"
	return rid.replace("_", " ").capitalize()

static func format_items(items: Dictionary) -> String:
	var parts: Array[String] = []
	for k in VALID_RESOURCES:
		var q := int(items.get(k, 0))
		if q > 0:
			parts.append("%d %s" % [q, _resource_label(str(k), q)])
	return " + ".join(parts)

static func vehicle_label(vehicle: String, craft_name := "Seaplane") -> String:
	return "Harbour Skiff" if vehicle == "skiff" else craft_name

static func vehicle_cargo_count(save, vehicle: String) -> int:
	if save == null or not save.vehicle_cargo.has(vehicle):
		return 0
	var items: Dictionary = (save.vehicle_cargo[vehicle] as Dictionary).get("items", {})
	var total := 0
	for k in items:
		total += int(items[k])
	return total

static func vehicle_manifest_label(save, vehicle: String) -> String:
	if save == null or not save.vehicle_cargo.has(vehicle):
		return ""
	var items: Dictionary = (save.vehicle_cargo[vehicle] as Dictionary).get("items", {})
	return format_items(items)

static func vehicle_mark(save, vehicle: String) -> String:
	if save == null or not save.vehicle_cargo.has(vehicle):
		return ""
	return str((save.vehicle_cargo[vehicle] as Dictionary).get("mark", ""))

static func ensure_hub_state(save, hub_id: String, clock := -1.0) -> Dictionary:
	if save == null or _by_id(hub_id).is_empty():
		return {}
	if not save.hub_states.has(hub_id):
		var start_clock := maxf(0.0, clock) if clock >= 0.0 else maxf(0.0, float(save.clock))
		var base_hs := {
			"washer_repaired": false,
			"timber_lots": 1 if hub_id == "jacks" else 2,
			"stock_pos": 2,
			"inbound_committed": 0,
			"open_orders": 2,
			"budget": WRENS_SHIFT_BUDGET if hub_id == "wrens" else JACKS_SHIFT_BUDGET,
			"last_review_clock": start_clock,
			"deliveries": 0,
			"visits": 0,
			"locked_quote": {},
		}
		if hub_id == "wrens":
			var lin_hired := false
			for res_r in save.residents:
				if str(res_r.get("id", "")) == "crew_lin":
					lin_hired = true
					break
			base_hs["sample_claimed"] = false
			base_hs["silk_lots"] = 2
			base_hs["weavers_active"] = 1 if lin_hired else 2
			base_hs["frame_broken"] = false
			base_hs["shifts_since_repair"] = 0
			base_hs["reserved_silk"] = 0
			base_hs["refurbished"] = false
		save.hub_states[hub_id] = base_hs
	elif hub_id == "wrens":
		var whs: Dictionary = save.hub_states["wrens"]
		var lin_hired2 := false
		for res_r in save.residents:
			if str(res_r.get("id", "")) == "crew_lin":
				lin_hired2 = true
				break
		if not whs.has("sample_claimed"): whs["sample_claimed"] = false
		if not whs.has("silk_lots"): whs["silk_lots"] = 2
		if not whs.has("weavers_active"): whs["weavers_active"] = 1 if lin_hired2 else 2
		elif lin_hired2 and int(whs["weavers_active"]) > 1: whs["weavers_active"] = 1
		if not whs.has("frame_broken"): whs["frame_broken"] = false
		if not whs.has("shifts_since_repair"): whs["shifts_since_repair"] = 0
		if not whs.has("reserved_silk"): whs["reserved_silk"] = 0
		if not whs.has("refurbished"): whs["refurbished"] = false
	if clock >= 0.0:
		advance_hub_reviews(save, clock)
	return save.hub_states[hub_id]

static func advance_hub_reviews(save, clock: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if save == null or clock < 0.0:
		return events
	for hid in save.hub_states:
		var hs: Dictionary = save.hub_states[hid]
		# Expire overdue locked quote (strict > so on-time arrival on expiry tick wins!).
		var lq: Variant = hs.get("locked_quote", {})
		if lq is Dictionary and not (lq as Dictionary).is_empty():
			var lqd := lq as Dictionary
			if clock > float(lqd.get("expires_at", 0.0)):
				var h := _by_id(str(hid))
				if str(hid) == "wrens" and not bool(lqd.get("weather_extended", false)) and SkyClock.rain_level(clock) > 0.25:
					lqd["expires_at"] = float(lqd["expires_at"]) + WEATHER_EXTEND_S
					lqd["weather_extended"] = true
					events.append({
						"hub_id": str(hid),
						"msg": "Rain squall at %s — locked order granted +%ds weather extension!" % [str(h.get("name", hid)), roundi(WEATHER_EXTEND_S)],
					})
				if clock > float(lqd.get("expires_at", 0.0)):
					var exp_price := int(lqd.get("price", 0))
					hs["inbound_committed"] = maxi(0, int(hs.get("inbound_committed", 0)) - int(lqd.get("qty", 1)))
					if hs.has("reserved_silk"):
						hs["reserved_silk"] = 0
					hs["locked_quote"] = {}
					var extra := " & silk reservation" if str(hid) == "wrens" else ""
					events.append({
						"hub_id": str(hid),
						"msg": "Locked %d-scrip quote at %s expired — bid%s released; re-quote, divert, or return." % [exp_price, str(h.get("name", hid)), extra],
					})
		var last_c := float(hs.get("last_review_clock", 0.0))
		if clock - last_c >= SHIFT_SECONDS:
			var shifts := int(floor((clock - last_c) / SHIFT_SECONDS))
			hs["last_review_clock"] = last_c + float(shifts) * SHIFT_SECONDS
			if str(hid) == "jacks":
				var rep := bool(hs.get("washer_repaired", false))
				var per_shift := 2 if rep else 1
				var cap := 4 if rep else 2
				hs["timber_lots"] = mini(cap, int(hs.get("timber_lots", 0)) + per_shift * shifts)
				hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 2)) - shifts)
				hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + shifts)
				hs["budget"] = mini(260, int(hs.get("budget", 0)) + 80 * shifts)
			elif str(hid) == "wrens":
				for _si in shifts:
					hs["shifts_since_repair"] = int(hs.get("shifts_since_repair", 0)) + 1
					if int(hs["shifts_since_repair"]) >= 3:
						hs["frame_broken"] = true
					var weavers := int(hs.get("weavers_active", 2))
					var broken := bool(hs.get("frame_broken", false))
					var per_shift := 2 if (weavers >= 2 and not broken) else (1 if weavers >= 1 else 0)
					hs["silk_lots"] = mini(4, int(hs.get("silk_lots", 0)) + per_shift)
					hs["stock_pos"] = maxi(1, int(hs.get("stock_pos", 2)) - 1)
					hs["open_orders"] = mini(3, int(hs.get("open_orders", 0)) + 1)
					hs["budget"] = mini(260, int(hs.get("budget", 0)) + 80)
	return events

func step(save, clock: float) -> void:
	last_expiry_msg = ""
	last_expired_hub = ""
	if save == null:
		return
	ensure_hub_state(save, "jacks", -1.0)
	ensure_hub_state(save, "wrens", -1.0)
	var events := advance_hub_reviews(save, clock)
	if not events.is_empty():
		last_expiry_msg = str(events[0]["msg"])
		last_expired_hub = str(events[0]["hub_id"])

static func next_review_seconds(save, hub_id: String, clock: float) -> float:
	if save == null or not save.hub_states.has(hub_id):
		return SHIFT_SECONDS
	var last_c := float((save.hub_states[hub_id] as Dictionary).get("last_review_clock", 0.0))
	return maxf(0.0, SHIFT_SECONDS - (maxf(0.0, clock) - last_c))

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_markers = Node3D.new()
	_markers.name = "NeighbourHubBeacons"
	add_child(_markers)
	var post_m := _std(Color("#523a28"), 0.85)
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Palette.AMBER_GLOW
	lamp_m.emission_enabled = true
	lamp_m.emission = Palette.AMBER_GLOW
	lamp_m.emission_energy_multiplier = 1.9
	for h in HUBS:
		var marker := Node3D.new()
		marker.position = (h["pos"] as Vector3) + Vector3(0, 0, -4.0)
		_markers.add_child(marker)
		var buoy := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.55
		cm.height = 3.2
		cm.radial_segments = 8
		buoy.mesh = cm
		buoy.material_override = post_m
		buoy.position = Vector3(0, 1.4, 0)
		marker.add_child(buoy)
		var lantern := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.65, 0.72, 0.65)
		lantern.mesh = bm
		lantern.material_override = lamp_m.duplicate()
		lantern.position = Vector3(0, 3.3, 0)
		marker.add_child(lantern)
		_beacon_lamps[str(h["id"])] = lantern
		var lbl := Label3D.new()
		lbl.text = str(h["name"])
		lbl.font_size = 72
		lbl.pixel_size = 0.012
		lbl.modulate = Palette.BRASS_BRIGHT
		lbl.position = Vector3(0, 4.6, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.add_child(lbl)
		_beacon_labels[str(h["id"])] = lbl
	_build_jacks_living_yard()
	if _npr != null:
		_npr.convert_subtree(_markers)
		if jacks_yard_root != null:
			_npr.convert_subtree(jacks_yard_root)

func _box(parent: Node3D, sz: Vector3, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, rt: float, rb: float, h: float, p: Vector3, m: Material, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _build_jacks_living_yard() -> void:
	## Dresses Barnacle Jack's timber pier with a painted loading edge, repair pad,
	## timber sluice washer (broken -> repaired with brass collar), live timber lot stacks,
	## and overhead timber trestle with an animated moving timber carriage spanning the yard.
	jacks_yard_root = Node3D.new()
	jacks_yard_root.name = "JacksTimberWorks"
	add_child(jacks_yard_root)

	var timber: Material = LivingWorld.make_timber_material(Color("#6b4f39"), 0.78)
	var timber_dk: Material = LivingWorld.make_timber_material(Color("#473222"), 0.86)
	var vermilion := _std(Color("#c44a32"), 0.68)
	var cream := _std(Color("#e8dec5"), 0.82)
	var iron := _std(Color("#2b3138"), 0.54, 0.45)
	var brass := _std(Palette.BRASS_BRIGHT, 0.30, 0.75)
	var copper := _std(Color("#b65e32"), 0.42, 0.55)
	var rope := _std(Color("#947c54"), 0.90)

	# 1. Painted Loading Edge & Repair Pad along Jack's east deck (clear of lamp at (-6.0, 11.0))
	_box(jacks_yard_root, Vector3(0.42, 0.06, 7.6), Vector3(-5.80, 0.98, 6.0), vermilion)
	_box(jacks_yard_root, Vector3(0.16, 0.07, 7.2), Vector3(-6.16, 0.98, 6.0), cream)
	_box(jacks_yard_root, Vector3(2.5, 0.14, 2.6), Vector3(-8.0, 1.02, 10.6), timber_dk)
	_box(jacks_yard_root, Vector3(2.6, 0.05, 0.16), Vector3(-8.0, 1.10, 9.35), vermilion)
	_box(jacks_yard_root, Vector3(2.6, 0.05, 0.16), Vector3(-8.0, 1.10, 11.85), vermilion)

	# 2. Live Timber Lot Stacks (up to 4 strapped log bundles synced to hs["timber_lots"], north of repair pad)
	jacks_lot_stacks.clear()
	for i in 4:
		var lot := Node3D.new()
		lot.name = "JacksTimberLot_%d" % i
		var lx := -7.2 - float(i / 2) * 1.45
		var lz := 4.8 + float(i % 2) * 2.10
		lot.position = Vector3(lx, 1.00, lz)
		jacks_yard_root.add_child(lot)
		for row in 2:
			for col in 2:
				_cyl(lot, 0.15, 0.16, 1.65, Vector3(-0.18 + float(col) * 0.36, 0.16 + float(row) * 0.28, 0.0), timber if (row + col) % 2 == 0 else timber_dk, 8, Vector3(PI * 0.5, 0.0, 0.0))
		_box(lot, Vector3(0.82, 0.56, 0.08), Vector3(0.0, 0.30, -0.45), vermilion)
		_box(lot, Vector3(0.82, 0.56, 0.08), Vector3(0.0, 0.30, 0.45), vermilion)
		_box(lot, Vector3(0.10, 0.26, 0.48), Vector3(0.42, 0.32, 0.0), cream)
		jacks_lot_stacks.append(lot)

	# 3. Barnacle Jack's Timber Washer assembly (solidly on deck x in [-11.8, -8.8], clear of pier edge & trestle!)
	var washer_base := Node3D.new()
	washer_base.name = "JacksTimberWasher"
	washer_base.position = Vector3(-10.2, 0.95, 0.2)
	jacks_yard_root.add_child(washer_base)
	var washer_glb := KitVisuals.build_hero_prop("timber_washer")
	if washer_glb != null:
		washer_base.add_child(washer_glb)
	else:
		_box(washer_base, Vector3(2.4, 1.8, 3.0), Vector3(0.0, 0.9, 0.0), timber_dk)
	# Animated copper wash drum mounted in the bearing blocks (tilted when broken, spinning when repaired!)
	jacks_washer_drum = Node3D.new()
	jacks_washer_drum.name = "WasherCopperDrum"
	jacks_washer_drum.position = Vector3(0.0, 2.26, 0.20)
	washer_base.add_child(jacks_washer_drum)
	_cyl(jacks_washer_drum, 0.58, 0.58, 1.68, Vector3.ZERO, copper, 12, Vector3(0.0, 0.0, PI * 0.5))
	for paddle in 4:
		var pa := float(paddle) * PI * 0.5
		_box(jacks_washer_drum, Vector3(1.74, 0.14, 0.22), Vector3(0.0, sin(pa) * 0.58, cos(pa) * 0.58), iron, Vector3(-pa, 0.0, 0.0))
	_cyl(jacks_washer_drum, 0.12, 0.12, 2.35, Vector3.ZERO, iron, 8, Vector3(0.0, 0.0, PI * 0.5))
	# Gleaming Brass Fitting Repair Collar (appears on the bearing block once player delivers 1 Fitting!)
	jacks_repair_collar = _cyl(washer_base, 0.26, 0.26, 0.44, Vector3(1.02, 2.26, 0.20), brass, 12, Vector3(0.0, 0.0, PI * 0.5))
	jacks_repair_collar.visible = false
	# Status lantern & sign above washer
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Color("#ff5b36")
	lamp_m.emission_enabled = true
	lamp_m.emission = Color("#ff5b36")
	lamp_m.emission_energy_multiplier = 2.0
	jacks_washer_lamp = _box(washer_base, Vector3(0.36, 0.44, 0.36), Vector3(1.18, 3.10, 1.20), lamp_m)
	jacks_washer_omni = OmniLight3D.new()
	jacks_washer_omni.light_color = Color("#ff5b36")
	jacks_washer_omni.light_energy = 1.4
	jacks_washer_omni.omni_range = 8.0
	jacks_washer_omni.position = Vector3(1.18, 3.15, 1.20)
	washer_base.add_child(jacks_washer_omni)
	jacks_washer_sign = Label3D.new()
	jacks_washer_sign.text = "WASHER BROKEN · 1/SHIFT"
	jacks_washer_sign.font_size = 36
	jacks_washer_sign.pixel_size = 0.0082
	jacks_washer_sign.modulate = Color("#ffb380")
	jacks_washer_sign.position = Vector3(-0.6, 3.75, -1.2)
	jacks_washer_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	washer_base.add_child(jacks_washer_sign)

	# Soft drifting steam wisps from washer boiler chimney (active once repaired!)
	jacks_steam_puffs.clear()
	var sp := QuadMesh.new()
	sp.size = Vector2(0.72, 0.72)
	for pi in 4:
		var puff_m := StandardMaterial3D.new()
		puff_m.albedo_color = Color(0.96, 0.94, 0.90, 0.42)
		puff_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var pm := MeshInstance3D.new()
		pm.mesh = sp
		pm.material_override = puff_m
		pm.position = Vector3(-1.12, 3.45 + float(pi) * 0.65, -0.92)
		pm.visible = false
		washer_base.add_child(pm)
		jacks_steam_puffs.append(pm)

	# 4. Overhead Timber Trestle & Moving Timber Carriage spanning Jack's yard (z = 2.6 -> 10.6 at x = -8.0, clear of washer & lamp!)
	for tz in [2.6, 6.6, 10.6]:
		for side in [-0.95, 0.95]:
			_box(jacks_yard_root, Vector3(0.22, 3.9, 0.22), Vector3(-8.0 + side, 2.75, tz), timber_dk, Vector3(0.0, 0.0, -side * 0.08))
		_box(jacks_yard_root, Vector3(2.1, 0.26, 0.26), Vector3(-8.0, 4.68, tz), timber)
	# Twin steel guide rails + haul rope along trestle
	for rx in [-0.48, 0.48]:
		_box(jacks_yard_root, Vector3(0.14, 0.18, 8.6), Vector3(-8.0 + rx, 4.55, 6.6), iron)
	_cyl(jacks_yard_root, 0.04, 0.04, 8.4, Vector3(-8.0, 4.82, 6.6), rope, 6, Vector3(PI * 0.5, 0.0, 0.0))

	jacks_carriage = Node3D.new()
	jacks_carriage.name = "JacksMovingTimberCarriage"
	jacks_carriage.position = Vector3(-8.0, 4.52, 2.8)
	jacks_yard_root.add_child(jacks_carriage)
	var car_glb := KitVisuals.build_hero_prop("timber_carriage")
	if car_glb != null:
		jacks_carriage.add_child(car_glb)
	else:
		_box(jacks_carriage, Vector3(1.1, 0.35, 1.8), Vector3(0.0, -0.2, 0.0), iron)
		_box(jacks_carriage, Vector3(0.9, 0.55, 2.2), Vector3(0.0, -1.45, 0.0), timber)

func sync_hub_visuals(save, clock: float, dt: float) -> void:
	## Pure read-only visual consumer of committed save.hub_states (never mutates simulation state).
	if jacks_yard_root == null:
		return
	var repaired := false
	var lots := 1
	if save != null and save.hub_states.has("jacks"):
		var hs: Dictionary = save.hub_states["jacks"]
		repaired = bool(hs.get("washer_repaired", false))
		lots = int(hs.get("timber_lots", 1))
	for i in jacks_lot_stacks.size():
		jacks_lot_stacks[i].visible = (i < lots)
	if jacks_repair_collar != null:
		jacks_repair_collar.visible = repaired
	if jacks_washer_lamp != null and jacks_washer_lamp.material_override is StandardMaterial3D:
		var lm := jacks_washer_lamp.material_override as StandardMaterial3D
		var col := Palette.AMBER_GLOW if repaired else Color("#ff5232")
		lm.albedo_color = col
		lm.emission = col
		lm.emission_energy_multiplier = 2.1 if repaired else (1.0 + 0.9 * absf(sin(clock * 4.5)))
	if jacks_washer_omni != null:
		jacks_washer_omni.light_color = Palette.AMBER_GLOW if repaired else Color("#ff5232")
		jacks_washer_omni.light_energy = 1.6 if repaired else 0.9
	if jacks_washer_sign != null:
		if repaired:
			jacks_washer_sign.text = "WASHER LIVE · %d LOT%s" % [lots, "" if lots == 1 else "S"]
			jacks_washer_sign.modulate = Color("#b8f5c8")
		else:
			jacks_washer_sign.text = "WASHER DOWN · NEED 1 FITTING"
			jacks_washer_sign.modulate = Color("#ffb380")
	if repaired:
		_jacks_drum_spin += dt * 2.8
		_jacks_carriage_phase += dt * 0.55
		if jacks_washer_drum != null:
			jacks_washer_drum.rotation = Vector3(_jacks_drum_spin, 0.0, 0.0)
		if jacks_carriage != null:
			var t := 0.5 - 0.5 * cos(_jacks_carriage_phase)
			jacks_carriage.position = Vector3(-8.0, 4.52, lerpf(2.8, 10.2, t))
			jacks_carriage.rotation = Vector3(sin(_jacks_carriage_phase) * 0.05, 0.0, 0.0)
		for pi in jacks_steam_puffs.size():
			var pm := jacks_steam_puffs[pi]
			pm.visible = true
			var cyc := fmod(clock * 0.55 + float(pi) * 0.25, 1.0)
			pm.position = Vector3(-1.12 + cyc * 1.15 + sin(clock + float(pi)) * 0.14, 3.45 + cyc * 2.4, -0.92 + cyc * 0.75)
			pm.scale = Vector3.ONE * (0.55 + cyc * 1.45)
			if pm.material_override is StandardMaterial3D:
				(pm.material_override as StandardMaterial3D).albedo_color.a = (1.0 - cyc) * 0.42
	else:
		if jacks_washer_drum != null:
			jacks_washer_drum.rotation = Vector3(0.22, 0.0, 0.16)
		if jacks_carriage != null:
			jacks_carriage.position = Vector3(-8.0, 4.52, 2.8)
			jacks_carriage.rotation = Vector3(0.0, 0.0, 0.08)
		for pm in jacks_steam_puffs:
			pm.visible = false

func sync_boom_beacons(clock: float) -> void:
	var bid := boom_hub_id(clock)
	var pulse := 0.5 + 0.5 * sin(clock * 4.2)
	for h in HUBS:
		var hid := str(h["id"])
		var is_boom := (hid == bid and hid != "jacks" and hid != "wrens")
		var lbl: Label3D = _beacon_labels.get(hid)
		if lbl != null and is_instance_valid(lbl):
			lbl.text = "%s\n★ PORT BOOM +35%%" % str(h["name"]) if is_boom else str(h["name"])
			lbl.modulate = Color("#ffe57f") if is_boom else Palette.BRASS_BRIGHT
		var lamp: MeshInstance3D = _beacon_lamps.get(hid)
		if lamp != null and is_instance_valid(lamp):
			lamp.scale = Vector3.ONE * (1.28 + 0.16 * pulse if is_boom else 1.0)

func _std(col: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func cycle_compass_target() -> Dictionary:
	compass_idx = (compass_idx + 1) % (HUBS.size() + 1)
	return active_compass_target()

func active_compass_target() -> Dictionary:
	if compass_idx <= 0:
		return {"name": "First Light Bay", "pos": FirstLightBay.CENTER + Vector3(0, 0, 30)}
	var h: Dictionary = HUBS[compass_idx - 1]
	return {"name": str(h["name"]), "pos": h["pos"]}

func nearest_hub(world_pos: Vector3, reach := HUB_DOCK_RADIUS) -> Dictionary:
	if WrensLayout.is_at_wrens_precinct(world_pos) and world_pos.y <= 46.0:
		return _by_id("wrens")
	var best := {}
	var best_d := reach
	for h in HUBS:
		var p: Vector3 = h["pos"]
		var d := Vector2(world_pos.x - p.x, world_pos.z - p.z).length()
		if d < best_d and world_pos.y <= 34.0:
			best_d = d
			best = h
	return best

## Physically pack goods from First Light's home stock into a moored vehicle's cargo parcel.
func load_from_home(save, vehicle: String, items: Dictionary, dest_hint := "", op_id := "") -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Moored vessel required at First Light Loading Edge."}
	var existing_inb: String = save.vehicle_inbound_hub(vehicle)
	if not existing_inb.is_empty():
		var eh := _by_id(existing_inb)
		return {"ok": false, "reason": "Unload inbound cargo from %s [0 / F] before packing a new outbound parcel." % str(eh.get("name", existing_inb))}
	if items.is_empty():
		return {"ok": false, "reason": "Select goods to load."}
	var add_units := 0
	for k in items:
		if not str(k) in VALID_RESOURCES:
			return {"ok": false, "reason": "Unknown cargo: %s" % str(k)}
		var q := int(items[k])
		if q <= 0:
			return {"ok": false, "reason": "Quantity must be positive."}
		if int(save.resources.get(k, 0)) < q:
			return {"ok": false, "reason": "Need %d %s in First Light stock (have %d)." % [q, str(k).replace("_", " ").capitalize(), int(save.resources.get(k, 0))]}
		add_units += q
	var cur_units := vehicle_cargo_count(save, vehicle)
	if cur_units + add_units > VEHICLE_CARGO_CAP:
		return {"ok": false, "reason": "%s locker full (%d/%d units)." % [vehicle_label(vehicle), cur_units, VEHICLE_CARGO_CAP]}
	# Atomic transfer: home stockpile -> vehicle physical parcel
	var entry: Dictionary = save.vehicle_cargo.get(vehicle, {})
	var cur_items: Dictionary = {}
	var lot_id := ""
	var inbound_hub := ""
	var origin := "first_light"
	if not entry.is_empty():
		cur_items = (entry.get("items", {}) as Dictionary).duplicate()
		lot_id = str(entry.get("lot_id", ""))
		inbound_hub = str(entry.get("inbound_hub", ""))
		origin = str(entry.get("origin", "first_light"))
	if lot_id.is_empty():
		lot_id = save.alloc_lot_id()
	for k in items:
		var q := int(items[k])
		save.resources[k] = int(save.resources[k]) - q
		cur_items[str(k)] = int(cur_items.get(str(k), 0)) + q
	var mark := "FL -> %s" % hub_short_mark(dest_hint) if not dest_hint.is_empty() else ("FL EXPORT" if inbound_hub.is_empty() else "%s + FL" % hub_short_mark(inbound_hub))
	save.vehicle_cargo[vehicle] = {
		"lot_id": lot_id,
		"origin": origin,
		"inbound_hub": inbound_hub,
		"inbound_items": {},
		"mark": mark,
		"items": cur_items,
	}
	save.sync_regional_mirror()
	var res := {
		"ok": true,
		"lot_id": lot_id,
		"msg": "Loaded %s aboard %s (%s). Removed from home building stock." % [format_items(items), vehicle_label(vehicle), mark],
	}
	save.record_completed_op(op_id, res)
	return res

## Physically return 1 unit of a specific resource from a vehicle back to First Light home stock.
func unpack_one_to_home(save, vehicle: String, res_id: String, max_cap := 99999, op_id := "") -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if not save.has_vehicle_cargo(vehicle):
		return {"ok": false, "reason": "No cargo aboard."}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var goods: Dictionary = (entry["items"] as Dictionary).duplicate()
	if int(goods.get(res_id, 0)) <= 0:
		return {"ok": false, "reason": "No %s aboard." % _resource_label(res_id, 1)}
	var cap := mini(99999, maxi(1, max_cap))
	if int(save.resources.get(res_id, 0)) + 1 > cap:
		return {"ok": false, "reason": "Stockpile full (%d/%d %s)." % [int(save.resources.get(res_id, 0)), cap, _resource_label(res_id, 2)]}
	save.resources[res_id] = int(save.resources.get(res_id, 0)) + 1
	var rem := int(goods[res_id]) - 1
	if rem <= 0:
		goods.erase(res_id)
	else:
		goods[res_id] = rem
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	if inb_items.has(res_id):
		var irem := int(inb_items[res_id]) - 1
		if irem <= 0:
			inb_items.erase(res_id)
		else:
			inb_items[res_id] = irem
	if goods.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = goods
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	var res := {"ok": true, "msg": "Unpacked 1 %s back to First Light Wharf." % _resource_label(res_id, 1)}
	save.record_completed_op(op_id, res)
	return res

## Physically unload all cargo aboard a vehicle back into First Light's home stockpile.
## Atomic capacity check: if ANY commodity overflows max_cap, the entire consignment remains aboard.
func unload_to_home(save, vehicle: String, max_cap := 99999, op_id := "") -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if not save.has_vehicle_cargo(vehicle):
		# Fallback if a caller directly populated legacy regional_loads without vehicle_cargo
		var leg_hub := str(save.regional_loads.get(vehicle, ""))
		if leg_hub.is_empty():
			return {"ok": false, "reason": "No regional cargo aboard."}
		var leg_items := legacy_specialty_items(leg_hub)
		if leg_items.is_empty():
			return {"ok": false, "reason": "No regional cargo aboard."}
		save.vehicle_cargo[vehicle] = {
			"lot_id": save.alloc_lot_id(),
			"origin": leg_hub,
			"inbound_hub": leg_hub,
			"mark": "%s -> FL" % hub_short_mark(leg_hub),
			"items": leg_items,
		}
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var goods: Dictionary = entry["items"]
	var cap := mini(99999, maxi(1, max_cap))
	for k in goods:
		var cur := int(save.resources.get(k, 0))
		var add := int(goods[k])
		if cur + add > cap:
			var rname := str(k).replace("_", " ").capitalize()
			return {
				"ok": false,
				"reason": "Stockpile full (%d/%d %s). Mill goods or build a Warehouse to make room for %s." % [cur, cap, rname, format_items(goods)],
			}
	for k in goods:
		save.resources[k] = int(save.resources.get(k, 0)) + int(goods[k])
	var inbound_hub := str(entry.get("inbound_hub", ""))
	var label := format_items(goods)
	save.vehicle_cargo.erase(vehicle)
	save.sync_regional_mirror()
	var msg := ""
	if not inbound_hub.is_empty():
		var h := _by_id(inbound_hub)
		msg = "First Light stockpile received %s from %s." % [label, str(h.get("name", inbound_hub))]
	else:
		msg = "Returned %s to First Light Wharf stockpile." % label
	var res := {"ok": true, "msg": msg, "unloaded": goods.duplicate()}
	save.record_completed_op(op_id, res)
	return res

func unload_specialty(save, vehicle: String, max_cap := 99999, op_id := "") -> Dictionary:
	return unload_to_home(save, vehicle, max_cap, op_id)

func lock_quote(hub_id: String, save, clock: float, window_s := QUOTE_LOCK_WINDOW_S, op_id := "") -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	if hub_id not in ["jacks", "wrens"]:
		return {"ok": false, "reason": "Quote locking is currently offered at Barnacle Jack's Yard and Wren's Grotto."}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	var hs := ensure_hub_state(save, hub_id, clock)
	var cur_lq: Dictionary = hs.get("locked_quote", {})
	if not cur_lq.is_empty():
		return {"ok": false, "reason": "Quote already locked at %d scrip (%ds left)." % [int(cur_lq["price"]), ceili(maxf(0.0, float(cur_lq["expires_at"]) - clock))]}
	var open_ord := int(hs.get("open_orders", 0))
	if open_ord <= 0:
		return {"ok": false, "reason": "No open purchase order at %s right now." % str(h["name"])}
	var base_earn := int((h["trade"] as Dictionary)["scrip"])
	var eff_pos := int(hs.get("stock_pos", 2)) + int(hs.get("inbound_committed", 0))
	var tgt := WRENS_TARGET_STOCK if hub_id == "wrens" else JACKS_TARGET_STOCK
	var price := stock_curve_price(base_earn, tgt, eff_pos)
	if int(hs.get("budget", 0)) < price:
		return {"ok": false, "reason": "%s purchasing budget is spent until next shift." % str(h["name"])}
	var lid := op_id if not op_id.is_empty() else "quote_%s_%d" % [hub_id, save.next_lot_id]
	save.next_lot_id += 1
	hs["inbound_committed"] = int(hs.get("inbound_committed", 0)) + 1
	var lq_rec := {
		"op_id": lid,
		"price": price,
		"expires_at": clock + window_s,
		"qty": 1,
	}
	var res_silk := 0
	if hub_id == "wrens":
		res_silk = 1 if int(hs.get("silk_lots", 0)) > 0 else 0
		hs["reserved_silk"] = res_silk
		lq_rec["reserved_silk"] = res_silk
		lq_rec["weather_extended"] = false
	hs["locked_quote"] = lq_rec
	var extra_msg := (" & reserved 1 silk lot" if res_silk > 0 else " (0 silk lots to reserve)") if hub_id == "wrens" else ""
	var res := {
		"ok": true,
		"price": price,
		"reserved_silk": res_silk,
		"expires_at": clock + window_s,
		"msg": "Locked %s quote at %d scrip%s for %ds." % [str(h["name"]), price, extra_msg, roundi(window_s)],
	}
	save.record_completed_op(op_id, res)
	return res

func do_specialty(hub_id: String, save, vehicle: String, clock := -1.0, op_id := "") -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or a landed seaplane alongside to load cargo."}
	if not save.vehicle_inbound_hub(vehicle).is_empty():
		return {"ok": false, "reason": "Cargo locker full. Unload at First Light Wharf before taking another load."}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, hub_id, eff_clock)
	if hub_id == "jacks" and int(hs.get("timber_lots", 0)) <= 0:
		return {"ok": false, "reason": "Jack's timber rack is empty (0 lots left). Repair the washer or return next shift."}
	if hub_id == "wrens" and int(hs.get("silk_lots", 0)) <= 0:
		return {"ok": false, "reason": "Wren's drying racks are empty (0 silk lots left). Wait for next shift or service the loom frame [6]."}
	var sp: Dictionary = h["specialty"]
	var cost: Dictionary = (sp["cost"] as Dictionary).duplicate()
	var give: Dictionary = sp["give"]
	var used_free_sample := false
	if hub_id == "wrens":
		if not bool(hs.get("sample_claimed", false)):
			cost = {}
			used_free_sample = true
		else:
			cost = {"planks": 2}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	for k in cost:
		var need := int(cost[k])
		var have_aboard := int(aboard.get(k, 0))
		if have_aboard < need:
			var rname := str(k).replace("_", " ").capitalize()
			var at_home := int(save.resources.get(k, 0))
			if at_home >= need:
				return {"ok": false, "reason": "No %s aboard %s — you have %d at First Light Wharf. Load it at the pier first [L]." % [rname, vehicle_label(vehicle), at_home]}
			return {"ok": false, "reason": "Need %d %s aboard %s." % [need, rname, vehicle_label(vehicle)]}
	var net_delta := 0
	for k in give:
		net_delta += int(give[k])
	for k in cost:
		net_delta -= int(cost[k])
	if vehicle_cargo_count(save, vehicle) + net_delta > VEHICLE_CARGO_CAP:
		return {"ok": false, "reason": "Cargo locker full. Make room before loading %s." % format_items(give)}
	# Atomically consume barter inputs from vehicle locker and load specialty goods aboard.
	var new_items: Dictionary = aboard.duplicate()
	for k in cost:
		var rem := int(new_items.get(k, 0)) - int(cost[k])
		if rem <= 0:
			new_items.erase(k)
		else:
			new_items[str(k)] = rem
	for k in give:
		new_items[str(k)] = int(new_items.get(str(k), 0)) + int(give[k])
	var lot_id := str((save.vehicle_cargo.get(vehicle, {}) as Dictionary).get("lot_id", ""))
	if lot_id.is_empty():
		lot_id = save.alloc_lot_id()
	save.vehicle_cargo[vehicle] = {
		"lot_id": lot_id,
		"origin": hub_id,
		"inbound_hub": hub_id,
		"inbound_items": give.duplicate(),
		"mark": "%s -> FL" % hub_short_mark(hub_id),
		"items": new_items,
	}
	save.sync_regional_mirror()
	if hub_id == "jacks":
		hs["timber_lots"] = maxi(0, int(hs.get("timber_lots", 1)) - 1)
		hs["visits"] = int(hs.get("visits", 0)) + 1
	elif hub_id == "wrens":
		hs["silk_lots"] = maxi(0, int(hs.get("silk_lots", 1)) - 1)
		hs["sample_claimed"] = true
		hs["visits"] = int(hs.get("visits", 0)) + 1
		if int(hs.get("reserved_silk", 0)) > 0:
			hs["reserved_silk"] = 0
			var lq_w: Dictionary = hs.get("locked_quote", {})
			if not lq_w.is_empty():
				lq_w["reserved_silk"] = 0
		if not used_free_sample:
			hs["refurbished"] = true
			hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
			on_wrens_work(save, "plank_delivery", eff_clock)
	var sample_note := " (Finite first sample claimed — future lots cost 2 Planks aboard.)" if used_free_sample else ""
	var res := {
		"ok": true,
		"lot_id": lot_id,
		"sample_claimed": used_free_sample,
		"msg": "Loaded %s aboard %s.%s Return to First Light Wharf to unload." % [format_items(give), vehicle_label(vehicle), sample_note],
	}
	save.record_completed_op(op_id, res)
	return res

func repair_wrens_frame(save, vehicle: String, clock := -1.0, op_id := "") -> Dictionary:
	## Sprint 04 · Service Sora's High Loom frame using 1 Brass Fitting physically aboard.
	## Restores full 2 silk lots/shift capacity, hangs refurbished cliff flags, and pays bounded civic fee.
	if save == null:
		return {"ok": false, "reason": "No save"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed aircraft alongside with 1 Fitting aboard."}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var hs := ensure_hub_state(save, "wrens", eff_clock)
	var broken := bool(hs.get("frame_broken", false))
	var needs_service := broken or int(hs.get("shifts_since_repair", 0)) > 0 or not bool(hs.get("refurbished", false))
	if not needs_service:
		return {"ok": false, "reason": "Sora's loom frame is freshly tuned and already weaving 2 silk lots/shift."}
	var aboard: Dictionary = save.vehicle_items(vehicle)
	if int(aboard.get("fittings", 0)) < 1:
		var at_home := int(save.resources.get("fittings", 0))
		if at_home >= 1:
			return {"ok": false, "reason": "No Fitting aboard %s — you have %d at First Light Wharf. Load it at the pier first [L]." % [vehicle_label(vehicle), at_home]}
		return {"ok": false, "reason": "Need 1 Brass Fitting aboard %s to service the loom frame." % vehicle_label(vehicle)}
	# Atomically deduct 1 Fitting from vessel locker
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	var rem := int(new_items["fittings"]) - 1
	if rem <= 0:
		new_items.erase("fittings")
	else:
		new_items["fittings"] = rem
	if inb_items.has("fittings"):
		var irem := int(inb_items["fittings"]) - 1
		if irem <= 0:
			inb_items.erase("fittings")
		else:
			inb_items["fittings"] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	hs["frame_broken"] = false
	hs["shifts_since_repair"] = 0
	hs["refurbished"] = true
	hs["silk_lots"] = mini(4, int(hs.get("silk_lots", 0)) + 1)
	hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
	hs["visits"] = int(hs.get("visits", 0)) + 1
	var pay := mini(WRENS_REPAIR_PAYOUT, int(hs.get("budget", 0)))
	var receipt_id := ""
	if pay > 0:
		hs["budget"] = maxi(0, int(hs.get("budget", 0)) - pay)
		save.scrip += pay
		save.trade_income += pay
		receipt_id = str(save.record_receipt("wrens", "Wren's Grotto", {"fittings": 1}, pay, eff_clock, op_id))
	on_wrens_work(save, "frame_repair", eff_clock)
	var pay_txt := " (+%d scrip parts fee)" % pay if pay > 0 else " (parts credited)"
	var res := {
		"ok": true,
		"payout": pay,
		"receipt_id": receipt_id,
		"silk_lots": int(hs["silk_lots"]),
		"msg": "Serviced Sora's High Loom frame! Full 2 silk lots/shift restored & refurbished silk flags raised%s." % pay_txt,
	}
	save.record_completed_op(op_id, res)
	return res

static func on_wrens_visit(save, has_hangar: bool, clock: float) -> Dictionary:
	## Sora's chapter 'The cloth over the door': observe facts; start at acknowledgement if Hangar already built!
	if save == null:
		return {}
	var ch: Dictionary = save.chapters.get("cloth_over_door", {})
	var st := str(ch.get("state", "unseen"))
	if st == "complete":
		return {}
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	if has_hangar:
		var meth := str(hf.get("wrens_method", "plank_delivery"))
		save.chapters["cloth_over_door"] = {
			"state": "complete",
			"method": meth,
			"commissioned_clock": maxf(0.0, clock),
		}
		var hs := ensure_hub_state(save, "wrens", clock)
		hs["refurbished"] = true
		return {
			"speaker": "sora",
			"title": "THE CLOTH OVER THE DOOR · ACKNOWLEDGED",
			"body": "Sora: Already framed your Twin Seaplane Hangar at First Light! We've hung the long Caldera Silk runs over the bluff in honour of your slip — bring planks or a frame fitting whenever you need cloth.",
		}
	if st == "unseen":
		save.chapters["cloth_over_door"] = {
			"state": "active",
			"method": str(hf.get("wrens_method", "")),
			"commissioned_clock": 0.0,
		}
		return {
			"speaker": "sora",
			"title": "THE CLOTH OVER THE DOOR · WREN'S HIGH LOOM",
			"body": "Sora: Welcome to the High Loom! Take your first Caldera Silk sample [1], sell 2 milled planks [2] or bolt a brass fitting into our tension wheel [6], and pick up the 20-scrip Seaplane Hangar plans [3].",
		}
	return {}

static func on_wrens_work(save, method: String, _clock: float) -> void:
	if save == null or method not in ["plank_delivery", "frame_repair"]:
		return
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	hf["wrens_method"] = method
	save.person_memory["harbour_facts"] = hf
	var ch: Dictionary = save.chapters.get("cloth_over_door", {})
	if str(ch.get("state", "unseen")) != "complete":
		save.chapters["cloth_over_door"] = {
			"state": "active",
			"method": method,
			"commissioned_clock": 0.0,
		}

static func on_hangar_built(save, clock: float) -> Dictionary:
	if save == null:
		return {}
	var ch: Dictionary = save.chapters.get("cloth_over_door", {})
	if str(ch.get("state", "unseen")) == "complete":
		return {}
	var hf: Dictionary = save.person_memory.get("harbour_facts", {})
	var meth := str(hf.get("wrens_method", ""))
	if meth.is_empty():
		return {}
	save.chapters["cloth_over_door"] = {
		"state": "complete",
		"method": meth,
		"commissioned_clock": maxf(0.0, clock),
	}
	var hs := ensure_hub_state(save, "wrens", clock)
	hs["refurbished"] = true
	var detail := "those milled planks kept the drying yard booming" if meth == "plank_delivery" else "that brass tension fitting saved our third-shift loom frame"
	return {
		"speaker": "sora",
		"title": "THE CLOTH OVER THE DOOR · COMPLETE",
		"body": "Sora: Word reached the cliff — First Light's Twin Seaplane Hangar is standing and %s! Look for our new long silk runs next time you bank past Wren's Headland." % detail,
	}

static func cargo_label(hub_id: String) -> String:
	var h := _by_id(hub_id)
	if h.is_empty():
		return ""
	return format_items(h["specialty"]["give"])

func trade_payout(hub_id: String, clock := -1.0, save = null, use_fixed_base := false) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty():
		return {"base": 0, "payout": 0, "is_boom": false}
	var tr: Dictionary = h["trade"]
	var base_earn: int = int(tr["scrip"])
	if hub_id == "jacks" and save != null:
		var hs := ensure_hub_state(save, "jacks", clock)
		var pos := int(hs.get("stock_pos", 2))
		var inb := int(hs.get("inbound_committed", 0))
		var lq: Dictionary = hs.get("locked_quote", {})
		var locked := (not lq.is_empty()) and (not use_fixed_base)
		var earn := base_earn if use_fixed_base else (int(lq["price"]) if locked else stock_curve_price(base_earn, JACKS_TARGET_STOCK, pos + inb))
		var rep := bool(hs.get("washer_repaired", false))
		return {
			"base": base_earn,
			"payout": earn,
			"is_boom": false,
			"stock_pos": pos,
			"inbound_committed": inb,
			"target": JACKS_TARGET_STOCK,
			"open_orders": int(hs.get("open_orders", 0)),
			"budget": int(hs.get("budget", 0)),
			"locked": locked,
			"expires_in": maxf(0.0, float(lq.get("expires_at", 0.0)) - maxf(0.0, clock)) if locked else 0.0,
			"washer_repaired": rep,
			"timber_lots": int(hs.get("timber_lots", 0)),
			"timber_cap": 4 if rep else 2,
		}
	if hub_id == "wrens" and save != null:
		var hs := ensure_hub_state(save, "wrens", clock)
		var pos := int(hs.get("stock_pos", 2))
		var inb := int(hs.get("inbound_committed", 0))
		var lq: Dictionary = hs.get("locked_quote", {})
		var locked := (not lq.is_empty()) and (not use_fixed_base)
		var earn := base_earn if use_fixed_base else (int(lq["price"]) if locked else stock_curve_price(base_earn, WRENS_TARGET_STOCK, pos + inb))
		var broken := bool(hs.get("frame_broken", false))
		var weavers := int(hs.get("weavers_active", 2))
		return {
			"base": base_earn,
			"payout": earn,
			"is_boom": false,
			"stock_pos": pos,
			"inbound_committed": inb,
			"target": WRENS_TARGET_STOCK,
			"open_orders": int(hs.get("open_orders", 0)),
			"budget": int(hs.get("budget", 0)),
			"locked": locked,
			"expires_in": maxf(0.0, float(lq.get("expires_at", 0.0)) - maxf(0.0, clock)) if locked else 0.0,
			"reserved_silk": int(hs.get("reserved_silk", 0)),
			"sample_claimed": bool(hs.get("sample_claimed", false)),
			"silk_lots": int(hs.get("silk_lots", 2)),
			"silk_cap": 4,
			"weavers_active": weavers,
			"frame_broken": broken,
			"shifts_since_repair": int(hs.get("shifts_since_repair", 0)),
			"refurbished": bool(hs.get("refurbished", false)),
		}
	var is_boom: bool = (clock >= 0.0 and hub_id == boom_hub_id(clock) and hub_id != "jacks" and hub_id != "wrens")
	var earn: int = roundi(float(base_earn) * BOOM_BONUS_MULT) if is_boom else base_earn
	return {"base": base_earn, "payout": earn, "is_boom": is_boom}

func do_trade(hub_id: String, save, clock := -1.0, vehicle := "", op_id := "", use_fixed_base := false) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	if not op_id.is_empty() and save.completed_ops.has(op_id):
		var prev: Dictionary = (save.completed_ops[op_id] as Dictionary).duplicate(true)
		prev["duplicate"] = true
		return prev
	if vehicle not in ["skiff", "craft"]:
		return {"ok": false, "reason": "Bring your skiff or landed seaplane alongside with cargo aboard to sell."}
	var tr: Dictionary = h["trade"]
	var ins: Dictionary = tr["inputs"]
	var aboard: Dictionary = save.vehicle_items(vehicle)
	for k in ins:
		var need := int(ins[k])
		var have_aboard := int(aboard.get(k, 0))
		if have_aboard < need:
			var rname := str(k).replace("_", " ").capitalize()
			var at_home := int(save.resources.get(k, 0))
			if at_home >= need:
				return {"ok": false, "reason": "No %s aboard %s — you have %d at First Light Wharf. Load it at the pier first [L]." % [rname, vehicle_label(vehicle), at_home]}
			return {"ok": false, "reason": "Need %d %s aboard %s." % [need, rname, vehicle_label(vehicle)]}
	var eff_clock := clock if clock >= 0.0 else float(save.clock)
	var pay_info: Dictionary = trade_payout(hub_id, eff_clock, save, use_fixed_base)
	var earn: int = int(pay_info["payout"])
	var is_boom: bool = bool(pay_info["is_boom"])
	var hs: Dictionary = {}
	if hub_id in ["jacks", "wrens"]:
		hs = ensure_hub_state(save, hub_id, eff_clock)
		if int(hs.get("open_orders", 0)) <= 0:
			return {"ok": false, "reason": "No open purchase order at %s — return next shift." % str(h["name"])}
		if int(hs.get("budget", 0)) < earn:
			return {"ok": false, "reason": "%s purchasing budget (%d scrip) cannot cover %d scrip until next shift." % [str(h["name"]), int(hs.get("budget", 0)), earn]}
	# Atomically deduct physical cargo from the vessel locker & keep inbound_items/inbound_hub accurate.
	var entry: Dictionary = save.vehicle_cargo[vehicle]
	var new_items: Dictionary = aboard.duplicate()
	var inb_items: Dictionary = (entry.get("inbound_items", {}) as Dictionary).duplicate()
	for k in ins:
		var rem := int(new_items.get(k, 0)) - int(ins[k])
		if rem <= 0:
			new_items.erase(k)
		else:
			new_items[str(k)] = rem
		if inb_items.has(k):
			var irem := int(inb_items[k]) - int(ins[k])
			if irem <= 0:
				inb_items.erase(k)
			else:
				inb_items[str(k)] = irem
	if new_items.is_empty():
		save.vehicle_cargo.erase(vehicle)
	else:
		entry["items"] = new_items
		entry["inbound_items"] = inb_items
		if inb_items.is_empty():
			entry["inbound_hub"] = ""
			if str(entry.get("origin", "")) != "first_light":
				entry["origin"] = "first_light"
		save.vehicle_cargo[vehicle] = entry
	save.sync_regional_mirror()
	save.scrip += earn
	save.trade_income += earn
	var repaired_now := false
	if hub_id == "jacks":
		if not use_fixed_base:
			var lq: Dictionary = hs.get("locked_quote", {})
			if not lq.is_empty():
				hs["inbound_committed"] = maxi(0, int(hs.get("inbound_committed", 0)) - int(lq.get("qty", 1)))
				hs["locked_quote"] = {}
		hs["stock_pos"] = int(hs.get("stock_pos", 2)) + 1
		hs["open_orders"] = maxi(0, int(hs.get("open_orders", 1)) - 1)
		hs["budget"] = maxi(0, int(hs.get("budget", 0)) - earn)
		hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
		hs["visits"] = int(hs.get("visits", 0)) + 1
		if not bool(hs.get("washer_repaired", false)):
			hs["washer_repaired"] = true
			hs["timber_lots"] = mini(4, int(hs.get("timber_lots", 0)) + 1)
			repaired_now = true
	elif hub_id == "wrens":
		if not use_fixed_base:
			var lq: Dictionary = hs.get("locked_quote", {})
			if not lq.is_empty():
				hs["inbound_committed"] = maxi(0, int(hs.get("inbound_committed", 0)) - int(lq.get("qty", 1)))
				hs["reserved_silk"] = 0
				hs["locked_quote"] = {}
		hs["stock_pos"] = int(hs.get("stock_pos", 2)) + 1
		hs["open_orders"] = maxi(0, int(hs.get("open_orders", 1)) - 1)
		hs["budget"] = maxi(0, int(hs.get("budget", 0)) - earn)
		hs["deliveries"] = int(hs.get("deliveries", 0)) + 1
		hs["visits"] = int(hs.get("visits", 0)) + 1
		hs["refurbished"] = true
		on_wrens_work(save, "plank_delivery", eff_clock)
	var receipt_id: String = str(save.record_receipt(hub_id, str(h["name"]), ins, earn, eff_clock, op_id))
	var suffix := " [PORT BOOM +35%!]" if is_boom else ""
	if repaired_now:
		suffix += " · Jack's timber washer repaired! Moving carriage online (2 timber lots/shift)."
	var res := {
		"ok": true,
		"payout": earn,
		"is_boom": is_boom,
		"repaired_washer": repaired_now,
		"receipt_id": receipt_id,
		"msg": "Delivered to %s: +%d scrip%s" % [str(h["name"]), earn, suffix],
	}
	save.record_completed_op(op_id, res)
	return res

func do_blueprint(hub_id: String, save) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	var bp: Dictionary = h["blueprint"]
	var unlocks: Array = bp["unlocks"]
	var all_owned := true
	for uid in unlocks:
		if not str(uid) in save.unlocked_blueprints:
			all_owned = false
	if all_owned:
		return {"ok": false, "reason": "Blueprint already unlocked"}
	var cost := int(bp["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip (deliver goods [2] first)" % cost}
	save.scrip -= cost
	for uid in unlocks:
		if not str(uid) in save.unlocked_blueprints:
			save.unlocked_blueprints.append(str(uid))
	return {"ok": true, "msg": "Unlocked %s!" % str(bp["label"])}

func do_recruit(hub_id: String, save, max_berths: int) -> Dictionary:
	var h := _by_id(hub_id)
	if h.is_empty() or save == null:
		return {"ok": false, "reason": "No hub"}
	var rec: Dictionary = h["recruit"]
	for r in save.residents:
		if str(r.get("id", "")) == str(rec["id"]):
			return {"ok": false, "reason": "%s already serves at First Light Bay!" % str(rec["name"])}
	if save.residents.size() >= max_berths:
		return {"ok": false, "reason": "Full berths (%d/%d) — build Bunkhouse!" % [save.residents.size(), max_berths]}
	var cost := int(rec["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip to hire %s" % [cost, str(rec["name"])]}
	save.scrip -= cost
	save.residents.append({"id": str(rec["id"]), "name": str(rec["name"]), "role": str(rec["role"])})
	if str(rec["id"]) == "crew_lin":
		var whs_r := ensure_hub_state(save, "wrens", -1.0)
		whs_r["weavers_active"] = 1
		return {"ok": true, "msg": "Recruited %s from %s! Sora's High Loom now runs on 1 weaver (1 silk lot/shift)." % [str(rec["name"]), str(h["name"])]}
	return {"ok": true, "msg": "Recruited %s from %s!" % [str(rec["name"]), str(h["name"])]}

static func _by_id(hub_id: String) -> Dictionary:
	for h in HUBS:
		if str(h["id"]) == hub_id:
			return h
	return {}
