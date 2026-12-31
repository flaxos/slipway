extends RefCounted
## Sprint P3 · Shipwright Workbench crafting recipes.
## Turns salvaged driftwood, scrap & brass into Planks, Rope, Brass Fittings, Cable Spools & Hull Repairs.

const RECIPES := [
	{
		"id": "craft_planks",
		"key": KEY_1,
		"name": "Mill Timber Planks (×4)",
		"summary": "Plane driftwood logs into seasoned marine planking for buildings & wharves",
		"inputs": {"driftwood": 2},
		"outputs": {"planks": 4},
	},
	{
		"id": "craft_rope",
		"key": KEY_2,
		"name": "Lay Hempen Rope (×3)",
		"summary": "Twist shredded drift fibre into waxed rigging cordage",
		"inputs": {"driftwood": 2},
		"outputs": {"rope": 3},
	},
	{
		"id": "craft_fittings",
		"key": KEY_3,
		"name": "Forge Brass Fittings (×2)",
		"summary": "Cast marine hinges, cleats & valves from wreck brass and scrap iron",
		"inputs": {"scrap": 2, "brass": 1},
		"outputs": {"fittings": 2},
	},
	{
		"id": "craft_spools",
		"key": KEY_4,
		"name": "Wind Haul Cable Spools (×2)",
		"summary": "Spool steel-core line for pulley cableways & crane hoists (P4)",
		"inputs": {"rope": 1, "scrap": 1},
		"outputs": {"cable_spools": 2},
	},
	{
		"id": "repair_bay",
		"key": KEY_5,
		"name": "Tier-1 Timber & Scrap Bay Repair",
		"summary": "Restore all raid-damaged harbour kit to 100% using basic Tier-1 Driftwood & Scrap.",
		"inputs": {"driftwood": 1, "scrap": 1},
		"outputs": {"repair_all": 1},
	},
	{
		"id": "smelt_ore",
		"key": KEY_6,
		"name": "Smelt Volcanic Ore (×2 Brass +3 Scrap)",
		"summary": "Refine Kiln Bay Volcanic Ore into forge-ready marine Brass & heavy Scrap",
		"inputs": {"volcanic_ore": 1},
		"outputs": {"brass": 2, "scrap": 3},
	},
]

static func can_craft(recipe_id: String, bay_save) -> Dictionary:
	if bay_save == null:
		return {"ok": false, "reason": "No save"}
	var rec := get_recipe(recipe_id)
	if rec.is_empty():
		return {"ok": false, "reason": "Unknown recipe"}
	var ins: Dictionary = rec["inputs"]
	for k in ins:
		if int(bay_save.resources.get(k, 0)) < int(ins[k]):
			return {"ok": false, "reason": "Need %d %s" % [int(ins[k]), str(k).capitalize()]}
	return {"ok": true, "reason": ""}

static func craft(recipe_id: String, bay_save, bay_builder = null) -> Dictionary:
	var chk := can_craft(recipe_id, bay_save)
	if not bool(chk["ok"]):
		return {"ok": false, "reason": str(chk["reason"])}
	var rec := get_recipe(recipe_id)
	var ins: Dictionary = rec["inputs"]
	for k in ins:
		bay_save.resources[k] = int(bay_save.resources[k]) - int(ins[k])
	var outs: Dictionary = rec["outputs"]
	for k in outs:
		if k == "cable_spools":
			bay_save.cable_spools = mini(999, int(bay_save.cable_spools) + int(outs[k]))
		elif k == "repair_all":
			if bay_builder != null:
				bay_builder.repair_all(bay_save)
		else:
			bay_save.resources[k] = int(bay_save.resources.get(k, 0)) + int(outs[k])
	return {"ok": true, "name": str(rec["name"]), "outputs": outs}

static func get_recipe(recipe_id: String) -> Dictionary:
	for r in RECIPES:
		if str(r["id"]) == recipe_id:
			return r
	return {}
