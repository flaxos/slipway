extends Node3D
## Sprint P9 · Claimable Remote Outposts on Cliff Plateaus, Outer Sea Stacks & Thermal Vents.
## Each claimed Outpost constructs an anchored extractor rig & brass telemetry mast that feeds
## long-span inter-island aerial cableways directly into First Light Bay's Warehouse / Workbench.

const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const TerrainStamp = preload("res://game/terrain/terrain_stamp.gd")
const Palette = preload("res://game/palette.gd")

const CLAIM_COST := {"planks": 2, "scrap": 2, "brass": 1}

const SITES := [
	{
		"id": "outpost_west_cliff",
		"kind": "cliff",
		"name": "West Overlook Outpost",
		"pos": FirstLightBay.CENTER + Vector3(-62.0, 24.0, 82.0),
		"yield": {"driftwood": 2, "scrap": 1},
		"stamp": false,  # sits right on W1 West Overlook Plateau!
	},
	{
		"id": "outpost_east_bluff",
		"kind": "cliff",
		"name": "East Bluff Quarry Post",
		"pos": FirstLightBay.CENTER + Vector3(64.0, 24.0, 76.0),
		"yield": {"scrap": 2, "brass": 1},
		"stamp": false,  # sits right on W1 East Bluff Plateau!
	},
	{
		"id": "outpost_reef_stack",
		"kind": "stack",
		"name": "North Sea-Stack Silk Extractor",
		"pos": FirstLightBay.CENTER + Vector3(-114.0, 12.0, -76.0),
		"yield": {"caldera_silk": 1, "brass": 1},
		"stamp": true,
	},
	{
		"id": "outpost_thermal_vent",
		"kind": "vent",
		"name": "Thermal Vent Ore Derrick",
		"pos": FirstLightBay.CENTER + Vector3(132.0, 11.0, -148.0),
		"yield": {"volcanic_ore": 2},
		"stamp": true,
	},
]

var _site_nodes: Dictionary = {}
var _npr = null
var _save = null

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_build_sites()

func _std(col: Color, rough := 0.78, metal := 0.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _emissive(col: Color, energy := 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _build_sites() -> void:
	for c in get_children():
		c.queue_free()
	_site_nodes.clear()

	var brass_m := _std(Palette.BRASS_BRIGHT, 0.35, 0.65)
	var iron_m := _std(Color("#363d44"), 0.58, 0.45)
	var timb_m := _std(Color("#694a34"), 0.85)
	var beacon_off := _emissive(Color("#5ce8d4"), 1.3)
	var beacon_on := _emissive(Palette.AMBER_GLOW, 2.2)

	for s in SITES:
		var sid := str(s["id"])
		var sp: Vector3 = s["pos"]
		var root := Node3D.new()
		root.name = "Outpost_" + sid
		add_child(root)

		if bool(s["stamp"]):
			var base_p := Vector3(sp.x, 0.0, sp.z)
			TerrainStamp.build_plateau(root, Vector3.ZERO, str(s["name"]), base_p, Vector2(8.0, 8.0), sp.y, null, Color("#8a7454") if str(s["kind"]) == "vent" else Palette.SAGE, false)

		var pad := Node3D.new()
		pad.position = sp
		root.add_child(pad)

		# Timber platform & prospect stake
		var plat := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(5.6, 0.25, 5.6)
		plat.mesh = pm
		plat.material_override = timb_m
		plat.position = Vector3(0, 0.12, 0)
		pad.add_child(plat)

		# Unclaimed beacon marker vs Claimed extractor tower + crane arm + pulley mast
		var stake := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.12
		sm.bottom_radius = 0.16
		sm.height = 3.2
		sm.radial_segments = 6
		stake.mesh = sm
		stake.material_override = iron_m
		stake.position = Vector3(0, 1.6, 0)
		pad.add_child(stake)

		var marker := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.45, 0.55, 0.45)
		marker.mesh = mm
		marker.material_override = beacon_off
		marker.position = Vector3(0, 3.45, 0)
		pad.add_child(marker)

		var rig_built := Node3D.new()
		rig_built.name = "ClaimedExtractorRig"
		rig_built.visible = false
		pad.add_child(rig_built)
		for lx in [-1.4, 1.4]:
			for lz in [-1.4, 1.4]:
				var leg := MeshInstance3D.new()
				var lm := BoxMesh.new()
				lm.size = Vector3(0.24, 5.8, 0.24)
				leg.mesh = lm
				leg.material_override = iron_m
				leg.position = Vector3(lx * 0.85, 2.9, lz * 0.85)
				rig_built.add_child(leg)
		var crown := MeshInstance3D.new()
		var crm := BoxMesh.new()
		crm.size = Vector3(2.4, 0.36, 2.4)
		crown.mesh = crm
		crown.material_override = brass_m
		crown.position = Vector3(0, 5.75, 0)
		rig_built.add_child(crown)
		var boiler := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.55
		bm.bottom_radius = 0.62
		bm.height = 1.65
		bm.radial_segments = 10
		boiler.mesh = bm
		boiler.material_override = _std(Color("#a85432"), 0.5, 0.55)
		boiler.position = Vector3(1.1, 0.95, 0.6)
		rig_built.add_child(boiler)
		var lamp := MeshInstance3D.new()
		var lam := BoxMesh.new()
		lam.size = Vector3(0.45, 0.45, 0.45)
		lamp.mesh = lam
		lamp.material_override = beacon_on
		lamp.position = Vector3(0, 6.25, 0)
		rig_built.add_child(lamp)

		_site_nodes[sid] = {"spec": s, "pad": pad, "rig": rig_built, "marker": marker}

	if _npr != null:
		_npr.convert_subtree(self)

func sync_from_save(save) -> void:
	_save = save
	for sid in _site_nodes:
		var claimed: bool = save != null and (save.claimed_outposts.has(str(sid)))
		var entry: Dictionary = _site_nodes[sid]
		(entry["rig"] as Node3D).visible = claimed
		(entry["marker"] as Node3D).visible = not claimed

func nearest_unclaimed(pos: Vector3, reach := 36.0) -> Dictionary:
	var best := {}
	var best_d := reach
	for s in SITES:
		var sid := str(s["id"])
		if _save != null and (sid in _save.claimed_outposts):
			continue
		var p: Vector3 = s["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = s
	return best

func claim_site(site_id: String, save, free_author := false) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	for s in SITES:
		if str(s["id"]) != site_id:
			continue
		if site_id in save.claimed_outposts:
			return {"ok": false, "reason": "%s already claimed" % str(s["name"])}
		if not free_author:
			for k in CLAIM_COST:
				if int(save.resources.get(k, 0)) < int(CLAIM_COST[k]):
					return {"ok": false, "reason": "Need 2 Planks, 2 Scrap & 1 Brass to claim Outpost"}
			for k in CLAIM_COST:
				save.resources[k] = int(save.resources[k]) - int(CLAIM_COST[k])
		save.claimed_outposts.append(site_id)
		sync_from_save(save)
		return {"ok": true, "msg": "Claimed %s! Ready for long-span aerial cableway [R]!" % str(s["name"])}
	return {"ok": false, "reason": "Unknown outpost site"}

func claimed_endpoints(save) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if save == null:
		return out
	for s in SITES:
		var sid := str(s["id"])
		if not (sid in save.claimed_outposts):
			continue
		var p: Vector3 = s["pos"]
		out.append({
			"id": "outpost:" + sid,
			"role": "source",
			"kit_id": "outpost_site",
			"label": str(s["name"]),
			"pos": p,
			"anchor": p + Vector3(0.0, 5.75, 0.0),
			"yield": (s["yield"] as Dictionary).duplicate(),
		})
	return out
