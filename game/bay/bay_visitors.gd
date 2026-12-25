extends Node3D
## Sprint P5 · Visiting Seaplanes, Tier 1-2 Harbour Upgrades, Trade-Only Scrip & Resident Crew.
## Guarantees: ZERO scrip is awarded outside explicit visitor trade contracts.

const Palette = preload("res://game/palette.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")

const AVIATOR_GLB_PATH := "res://game/assets/aviator/aviator.glb"
static var _aviator_tmpl: PackedScene = null
static var _aviator_checked := false

const VISITOR_DOCK_POS := FirstLightBay.CENTER + Vector3(-16.5, 0.85, -4.0)
const VISITOR_BOARD_REACH_M := 8.5

const TRADES := [
	{"id": "sell_planks", "key": KEY_1, "label": "Sell 2 Milled Planks", "inputs": {"planks": 2}, "scrip": 22},
	{"id": "sell_rope_brass", "key": KEY_2, "label": "Sell 1 Rope + 1 Brass Fitting", "inputs": {"rope": 1, "fittings": 1}, "scrip": 28},
	{"id": "sell_wreck_brass", "key": KEY_3, "label": "Sell 2 Salvaged Scrap + 1 Brass", "inputs": {"scrap": 2, "brass": 1}, "scrip": 24},
]

const BLUEPRINTS := [
	{
		"id": "bp_tier2_social",
		"key": KEY_4,
		"label": "Blueprint Pack: Lantern Tavern & Crew Bunkhouse",
		"cost_scrip": 15,
		"unlocks": ["tavern_hall", "crew_bunkhouse"],
	},
]

const RECRUIT_POOL := [
	{"id": "crew_maren", "name": "Maren", "role": "Rigging & Crane Hand", "job": "rigging", "cost_scrip": 20, "bonus": "+35% cable haul speed"},
	{"id": "crew_tomas", "name": "Tomas", "role": "Harbour Shipwright", "job": "mechanic", "cost_scrip": 20, "bonus": "Tends Wharf & repairs gear"},
	{"id": "crew_kip", "name": "Kip", "role": "Lookout Watcher", "job": "gunner", "cost_scrip": 20, "bonus": "Early pirate scout warning & turret fire"},
]

const CREW_JOBS := ["rigging", "salvage", "mechanic", "gunner"]
const CREW_JOB_LABELS := {
	"rigging": "Rigging & Crane (+35% haul)",
	"salvage": "Beach Salvage (+1 mat / 22s)",
	"mechanic": "Shipwright (+8 HP repair / 10s)",
	"gunner": "Turret & Lookout (+35% DPS, +12s bell)",
}

const VISITORS := [
	{"name": "Capt. Mara", "origin": "Kiln Bay Ferry Co.", "hull_color": Color("#d96a3b"), "demand_id": "sell_wreck_brass", "demand_bonus": 6},
	{"name": "Nils", "origin": "Bellwater Timber Guild", "hull_color": Color("#4a8278"), "demand_id": "sell_planks", "demand_bonus": 6},
	{"name": "Sora", "origin": "Wren's Grotto Salvage", "hull_color": Color("#c89646"), "demand_id": "sell_rope_brass", "demand_bonus": 6},
]

const VISITOR_HOLD_TRADES := 4  ## Trades a visiting captain buys before hold is full & they cast off

var visitor_state := "idle"   ## "idle" | "approaching" | "docked" | "departing"
var visitor_idx := 0
var visitor_progress := 0.0
var visitor_timer := 0.0
var visitor_trades_done := 0
var visitor_dock_target := VISITOR_DOCK_POS
var visitor_pos := VISITOR_DOCK_POS
var visitor_yaw := 0.0

var tier_just_promoted := ""
var last_job_msg := ""
var _salvage_timer := 0.0
var _repair_timer := 0.0
var _salvage_toggle := 0

var _plane_root: Node3D
var _plane_props: Array[Node3D] = []
var _hull_mat: StandardMaterial3D
var _livery_slots: Array[Dictionary] = []
var _crew_root: Node3D
var _crew_nodes: Array[Dictionary] = []
var _npr = null
var _status_msg := ""

func setup(npr_pipeline) -> void:
	_npr = npr_pipeline
	_build_visitor_plane()
	_crew_root = Node3D.new()
	_crew_root.name = "HarbourResidents"
	add_child(_crew_root)

func _std(col: Color, rough := 0.72, metal := 0.08) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _build_visitor_plane() -> void:
	_plane_root = Node3D.new()
	_plane_root.name = "VisitingTraderPlane"
	_plane_root.visible = false
	add_child(_plane_root)
	_plane_props.clear()
	_livery_slots.clear()
	_hull_mat = _std(Color("#d96a3b"), 0.50)

	var loaded := BayFleet.load_craft_model("moth", _plane_props)
	if loaded != null and loaded.get_child_count() > 0:
		loaded.name = "VisitorMothGLB"
		_plane_root.add_child(loaded)
		_bind_livery_slots(loaded, "CourierSage", _hull_mat)
		if _npr != null:
			_npr.convert_subtree(_plane_root)
		for slot in _livery_slots:
			var mi: MeshInstance3D = slot["mi"]
			var si: int = int(slot["surface"])
			var cur := mi.get_surface_override_material(si)
			if cur != null:
				mi.set_surface_override_material(si, cur.duplicate())
		return

	# Procedural fallback if moth.glb is absent
	var wing_mat := _std(Palette.SAIL, 0.65)
	var float_mat := _std(Color("#6b4932"), 0.8)
	var brass_mat := _std(Palette.BRASS_BRIGHT, 0.3, 0.7)
	var glass_mat := _std(Color("#366078"), 0.25)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 1.35, 6.4)
	body.mesh = bm
	body.material_override = _hull_mat
	body.position = Vector3(0, 1.0, 0)
	_plane_root.add_child(body)
	_livery_slots.append({"mi": body, "surface": -1})

	var wing := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(9.4, 0.22, 1.75)
	wing.mesh = wm
	wing.material_override = wing_mat
	wing.position = Vector3(0, 1.78, -0.5)
	_plane_root.add_child(wing)

	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(3.1, 0.16, 0.95)
	tail.mesh = tm
	tail.material_override = _hull_mat
	tail.position = Vector3(0, 1.38, 2.85)
	_plane_root.add_child(tail)
	_livery_slots.append({"mi": tail, "surface": -1})

	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.18, 1.25, 1.1)
	fin.mesh = fm
	fin.material_override = _hull_mat
	fin.position = Vector3(0, 1.95, 2.8)
	_plane_root.add_child(fin)
	_livery_slots.append({"mi": fin, "surface": -1})

	var canopy := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.15, 0.65, 1.45)
	canopy.mesh = cm
	canopy.material_override = glass_mat
	canopy.position = Vector3(0, 1.72, -1.0)
	_plane_root.add_child(canopy)

	for sx in [-1.25, 1.25]:
		var flt := MeshInstance3D.new()
		var flm := BoxMesh.new()
		flm.size = Vector3(0.55, 0.45, 4.3)
		flt.mesh = flm
		flt.material_override = float_mat
		flt.position = Vector3(sx, -0.18, -0.2)
		_plane_root.add_child(flt)
		var strut := MeshInstance3D.new()
		var stm := CylinderMesh.new()
		stm.top_radius = 0.05
		stm.bottom_radius = 0.05
		stm.height = 1.25
		strut.mesh = stm
		strut.material_override = brass_mat
		strut.position = Vector3(sx * 0.72, 0.42, -0.2)
		_plane_root.add_child(strut)

	var spinner := Node3D.new()
	spinner.position = Vector3(0, 1.05, -3.32)
	_plane_root.add_child(spinner)
	for bi in 2:
		var blade := MeshInstance3D.new()
		var blm := BoxMesh.new()
		blm.size = Vector3(2.15, 0.16, 0.05) if bi == 0 else Vector3(0.16, 2.15, 0.05)
		blade.mesh = blm
		blade.material_override = brass_mat
		spinner.add_child(blade)
	_plane_props = [spinner]
	if _npr != null:
		_npr.convert_subtree(_plane_root)

func _bind_livery_slots(node: Node, target_mat_name: String, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null and sm.resource_name == target_mat_name:
					mi.set_surface_override_material(si, mat)
					_livery_slots.append({"mi": mi, "surface": si})
	for c in node.get_children():
		_bind_livery_slots(c, target_mat_name, mat)

func _apply_visitor_livery(col: Color) -> void:
	if _hull_mat != null:
		_hull_mat.albedo_color = col
	for slot in _livery_slots:
		var mi: MeshInstance3D = slot["mi"]
		if mi == null or not is_instance_valid(mi):
			continue
		var si: int = int(slot["surface"])
		var m: Material = mi.material_override if si < 0 else mi.get_surface_override_material(si)
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("albedo_color", col)
		elif m is StandardMaterial3D:
			(m as StandardMaterial3D).albedo_color = col

func max_berths(bay_builder) -> int:
	if bay_builder == null:
		return 0
	var bunks: int = bay_builder.count_with_tag("bunkhouse")
	var shacks: int = bay_builder.count_with_tag("lookout") + bay_builder.count_with_tag("tavern") + bay_builder.count_with_tag("fuel")
	return bunks * 2 + maxi(0, shacks)

static func tier_label(tier: String) -> String:
	match tier:
		"fishing_slip": return "Tier 1 · Fishing Slip"
		"seaplane_wharf": return "Tier 2 · Seaplane Wharf"
		"trading_port": return "Tier 3 · Trading Port"
		"sky_harbour": return "Tier 5 · Sky Harbour"
		_: return "Tier 0 · Derelict Cove"

static func _tier_rank(t: String) -> int:
	var idx := BaySave.TIERS.find(t)
	return maxi(0, idx)

func evaluate_tier(save, bay_builder, bay_node) -> String:
	if save == null or bay_builder == null:
		return "derelict_cove"
	var want := "derelict_cove"
	var has_infra: bool = (bay_builder.count_with_tag("workbench") + bay_builder.count_with_tag("fuel") + bay_builder.count_with_tag("dock") + bay_builder.count_with_tag("winch")) >= 1
	if bay_builder.placed.size() >= 2 and has_infra:
		want = "fishing_slip"
	if want == "fishing_slip" and bay_builder.count_with_tag("fuel") >= 1 and (bay_builder.count_with_tag("tavern") >= 1 or (bay_builder.count_with_tag("bunkhouse") >= 1 and save.trade_income > 0)):
		if save.trade_income > 0 or save.residents.size() >= 1:
			want = "seaplane_wharf"
	if want == "seaplane_wharf" and bay_builder.count_with_tag("hangar") >= 1 and (bay_builder.count_with_tag("market") >= 1 or bay_builder.count_with_tag("warehouse") >= 1):
		want = "trading_port"
	if want == "trading_port" and bay_builder.count_with_tag("airship_mast") >= 1:
		want = "sky_harbour"
	if _tier_rank(save.tier) > _tier_rank(want):
		want = save.tier
	if want != save.tier:
		save.tier = want
		tier_just_promoted = want
	if bay_node != null and bay_node.has_method("set_tier_state"):
		bay_node.set_tier_state(save.tier)
	return save.tier

static func default_job_for(res_id: String) -> String:
	if res_id in ["crew_tomas", "crew_bran"]:
		return "mechanic"
	if res_id in ["crew_kip", "crew_ivo", "crew_nadia"]:
		return "gunner"
	if res_id == "crew_lin":
		return "salvage"
	return "rigging"

static func resident_job(r: Dictionary) -> String:
	var j := str(r.get("job", ""))
	if j in CREW_JOBS:
		return j
	return default_job_for(str(r.get("id", "")))

static func count_job(save, job: String) -> int:
	if save == null:
		return 0
	var c := 0
	for r in save.residents:
		if resident_job(r) == job:
			c += 1
	return c

func cycle_resident_job(res_idx: int, save, bay_builder) -> Dictionary:
	if save == null or res_idx < 0 or res_idx >= save.residents.size():
		return {"ok": false, "reason": "No resident in slot %d" % (res_idx + 1)}
	var r: Dictionary = save.residents[res_idx]
	var cur := resident_job(r)
	var next_idx := (CREW_JOBS.find(cur) + 1) % CREW_JOBS.size()
	var nxt := str(CREW_JOBS[next_idx])
	r["job"] = nxt
	sync_residents(save, bay_builder)
	return {"ok": true, "job": nxt, "msg": "Assigned %s -> %s" % [str(r["name"]), str(CREW_JOB_LABELS.get(nxt, nxt))]}

func haul_speed_multiplier(save) -> float:
	if save == null:
		return 1.0
	var rig_hands := count_job(save, "rigging")
	return 1.0 + float(rig_hands) * 0.35 + float(maxi(0, save.residents.size() - rig_hands)) * 0.12

static func _set_owner_recursive(node: Node, owner: Node) -> void:
	for c in node.get_children():
		c.owner = owner
		_set_owner_recursive(c, owner)

static func _get_aviator_template() -> PackedScene:
	if _aviator_checked:
		return _aviator_tmpl
	_aviator_checked = true
	var abs_p := ProjectSettings.globalize_path(AVIATOR_GLB_PATH)
	if FileAccess.file_exists(abs_p):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(AVIATOR_GLB_PATH, st) == OK:
			var gen := doc.generate_scene(st)
			if gen is Node3D:
				_set_owner_recursive(gen, gen)
				var ps := PackedScene.new()
				if ps.pack(gen) == OK:
					_aviator_tmpl = ps
				gen.free()
	return _aviator_tmpl

static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim_player(c)
		if f != null:
			return f
	return null

func _tint_resident_garments(node: Node, coat_mat: Material, scarf_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm != null:
					if sm.resource_name == "AviatorJacket":
						mi.set_surface_override_material(si, coat_mat)
					elif sm.resource_name == "AviatorScarf":
						mi.set_surface_override_material(si, scarf_mat)
	for c in node.get_children():
		_tint_resident_garments(c, coat_mat, scarf_mat)

func sync_residents(save, bay_builder) -> void:
	if _crew_root == null:
		return
	for c in _crew_root.get_children():
		c.queue_free()
	_crew_nodes.clear()
	if save == null:
		return
	var av_tmpl := _get_aviator_template()
	for i in save.residents.size():
		var r: Dictionary = save.residents[i]
		var job := resident_job(r)
		var rig := Node3D.new()
		rig.name = "Resident_" + str(r["id"])
		_crew_root.add_child(rig)
		var coat_col := Color("#3b6482") if job == "rigging" else (Color("#8a4f38") if job == "mechanic" else (Color("#8f3430") if job == "gunner" else Color("#3e6d56")))
		var scarf_col := Color("#e6a64c") if i % 3 == 0 else (Color("#48a69e") if i % 3 == 1 else Color("#d95a42"))
		var anim_player: AnimationPlayer = null
		var want_clip := "Fixing_Kneeling" if job == "mechanic" else ("Idle_Loop" if job == "gunner" else "Walk_Loop")
		if av_tmpl != null:
			var inst := av_tmpl.instantiate() as Node3D
			if inst != null:
				inst.name = "ResidentAviatorGLB"
				rig.add_child(inst)
				_tint_resident_garments(inst, _std(coat_col, 0.62, 0.05), _std(scarf_col, 0.78, 0.0))
				anim_player = _find_anim_player(inst)
				if anim_player != null:
					anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
					for clip in ["Walk_Loop", "Idle_Loop", "Fixing_Kneeling"]:
						if anim_player.has_animation(clip):
							var a := anim_player.get_animation(clip)
							if a != null:
								a.loop_mode = Animation.LOOP_LINEAR
					var play_c := want_clip if anim_player.has_animation(want_clip) else "Walk_Loop"
					if anim_player.has_animation(play_c):
						anim_player.play(play_c)
						anim_player.advance(float(i) * 0.65)
		if anim_player == null and rig.get_child_count() == 0:
			var torso := MeshInstance3D.new()
			var tm := CapsuleMesh.new()
			tm.radius = 0.24
			tm.height = 0.85
			torso.mesh = tm
			torso.material_override = _std(coat_col, 0.78)
			torso.position = Vector3(0, 1.05, 0)
			rig.add_child(torso)
			var head := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.19
			head.mesh = hm
			head.material_override = _std(Color("#e8be96"), 0.72)
			head.position = Vector3(0, 1.62, 0)
			rig.add_child(head)
			var cap := MeshInstance3D.new()
			var cmm := CylinderMesh.new()
			cmm.top_radius = 0.21
			cmm.bottom_radius = 0.24
			cmm.height = 0.16
			cap.mesh = cmm
			cap.material_override = _std(Palette.BRASS, 0.5)
			cap.position = Vector3(0, 1.78, 0)
			rig.add_child(cap)
			for lx in [-0.11, 0.11]:
				var leg := MeshInstance3D.new()
				var lm := CylinderMesh.new()
				lm.top_radius = 0.08
				lm.bottom_radius = 0.08
				lm.height = 0.75
				leg.mesh = lm
				leg.material_override = _std(Color("#2d3238"), 0.86)
				leg.position = Vector3(lx, 0.38, 0)
				rig.add_child(leg)
		var wp_a := FirstLightBay.CENTER + Vector3(-0.7 + float(i % 2) * 1.4, FirstLightBay.DECK_Y, 10.0 + float(i % 2) * 3.0)
		var wp_b := FirstLightBay.CENTER + Vector3(-0.7 + float(i % 2) * 1.4, FirstLightBay.DECK_Y, 42.0)
		var station_tags: Array[String] = []
		if job == "rigging":
			station_tags = ["crane", "winch", "rig_mount"]
		elif job == "mechanic":
			station_tags = ["workbench", "hangar"]
		elif job == "gunner":
			station_tags = ["turret", "lookout"]
		var stationed := false
		if job == "salvage":
			wp_a = FirstLightBay.CENTER + Vector3(-12.0 + float(i) * 2.5, FirstLightBay.BEACH_Y, 56.0)
			wp_b = FirstLightBay.CENTER + Vector3(12.0 - float(i) * 2.0, FirstLightBay.BEACH_Y, 58.0)
			stationed = true
		elif bay_builder != null:
			for st_tag in station_tags:
				var matches: Array = bay_builder.pieces_with_tag(st_tag)
				if not matches.is_empty():
					var bp: Vector3 = matches[i % matches.size()]["pos"]
					if job == "mechanic" or job == "gunner":
						wp_a = bp + Vector3(1.15, 0.0, 0.75)
						wp_b = wp_a
					else:
						wp_a = bp + Vector3(-1.35, 0.0, -0.6)
						wp_b = bp + Vector3(1.35, 0.0, 0.6)
					stationed = true
					break
		if not stationed and bay_builder != null and not bay_builder.placed.is_empty():
			var idx: int = i % bay_builder.placed.size()
			var bp: Vector3 = bay_builder.placed[idx]["pos"]
			# Patrol along the placed deck/shoreline footprint so crew never walk across open water gaps!
			wp_a = bp + Vector3(-1.35, 0.0, -0.6)
			wp_b = bp + Vector3(1.35, 0.0, 0.6)
		_crew_nodes.append({"node": rig, "anim": anim_player, "a": wp_a, "b": wp_b, "phase": float(i) * 1.7, "job": job})
	if _npr != null:
		_npr.convert_subtree(_crew_root)

## Computes the dynamic open-water mooring berth alongside the player's actual built Fuel Dock / Tavern!
func active_dock_pos(bay_builder) -> Vector3:
	if bay_builder != null:
		for tag in ["fuel", "tavern", "market"]:
			var pcs: Array = bay_builder.pieces_with_tag(tag)
			if not pcs.is_empty():
				var rec: Dictionary = pcs[0]
				var p: Vector3 = rec["pos"]
				# Offset cleanly into open cove water (-Z seaward from First Light shore, or radial outward from wharf center)
				var side_x := -10.5 if p.x <= FirstLightBay.CENTER.x else 10.5
				return Vector3(p.x + side_x, 0.85, p.z - 9.0)
	return VISITOR_DOCK_POS

## Returns the visiting captain's live trade manifest with rotating home-port demand & Market Hall bonuses!
func active_trades(bay_builder = null) -> Array[Dictionary]:
	var cap: Dictionary = VISITORS[visitor_idx % VISITORS.size()]
	var demand_id := str(cap.get("demand_id", ""))
	var demand_bonus := int(cap.get("demand_bonus", 0))
	var has_market: bool = bay_builder != null and bay_builder.count_with_tag("market") >= 1
	var has_wh: bool = bay_builder != null and bay_builder.count_with_tag("warehouse") >= 1
	var out: Array[Dictionary] = []
	for t in TRADES:
		var tid := str(t["id"])
		var base_p := int(t["scrip"])
		var bonus := demand_bonus if tid == demand_id else 0
		var mkt_mult := 1.0 + (0.20 if has_market else 0.0) + (0.10 if has_wh else 0.0)
		var final_p := roundi(float(base_p + bonus) * mkt_mult)
		var lbl := str(t["label"])
		if bonus > 0:
			lbl += " [HIGH DEMAND]"
		out.append({
			"id": tid,
			"key": int(t["key"]),
			"label": lbl,
			"inputs": (t["inputs"] as Dictionary).duplicate(),
			"scrip": final_p,
			"high_demand": bonus > 0,
		})
	return out

func _visitor_called(bay_builder) -> bool:
	if bay_builder == null:
		return false
	return bay_builder.count_with_tag("fuel") >= 1 or bay_builder.count_with_tag("tavern") >= 1

func step(dt: float, clock: float, save, bay_builder, bay_node, raids = null) -> void:
	last_job_msg = ""
	evaluate_tier(save, bay_builder, bay_node)
	if save != null and _crew_nodes.size() != save.residents.size():
		sync_residents(save, bay_builder)
	# Passive Resident Crew Job Work (zero scrip awarded — only real materials & repairs!)
	if save != null and not save.residents.is_empty():
		var salvagers := count_job(save, "salvage")
		if salvagers > 0:
			_salvage_timer += dt * float(salvagers)
			if _salvage_timer >= 22.0:
				_salvage_timer = fmod(_salvage_timer, 22.0)
				var mat_k := "driftwood" if (_salvage_toggle % 2 == 0) else "scrap"
				_salvage_toggle += 1
				save.resources[mat_k] = mini(99999, int(save.resources.get(mat_k, 0)) + 1)
				last_job_msg = "Resident Beach Salvager brought in +1 %s." % mat_k.capitalize()
		var mechanics := count_job(save, "mechanic")
		if mechanics > 0 and bay_builder != null:
			_repair_timer += dt * float(mechanics)
			if _repair_timer >= 10.0:
				_repair_timer = fmod(_repair_timer, 10.0)
				for p in bay_builder.placed:
					var cur_hp := int(p.get("hp", 100))
					var max_hp := 120
					var kc: GDScript = load("res://game/kit/kit_catalog.gd") as GDScript
					var kp: Resource = kc.call("get_piece", str(p["kit_id"])) if kc != null else null
					if kp != null:
						max_hp = int(kp.max_hp)
					if cur_hp < max_hp:
						p["hp"] = mini(max_hp, cur_hp + 8)
						bay_builder.sync_to_save(save)
						if raids != null and raids.has_method("sync_damage_visuals"):
							raids.sync_damage_visuals(bay_builder)
						last_job_msg = "Resident Shipwright mended %s (%d/%d HP)." % [str(p["kit_id"]).replace("_", " ").capitalize(), int(p["hp"]), max_hp]
						break

	var attract := _visitor_called(bay_builder)
	var live_berth := active_dock_pos(bay_builder)
	if visitor_state == "idle":
		if attract:
			visitor_state = "approaching"
			visitor_progress = 0.0
			visitor_trades_done = 0
			visitor_dock_target = live_berth
			var cap: Dictionary = VISITORS[visitor_idx % VISITORS.size()]
			_apply_visitor_livery(cap["hull_color"] as Color)
			if _plane_root != null:
				_plane_root.visible = true
	elif visitor_state == "approaching":
		visitor_dock_target = live_berth
		visitor_progress = minf(1.0, visitor_progress + dt * 0.14)  # ~7s scenic approach & splashdown!
		var p_start := visitor_dock_target + Vector3(68.0, 26.0, -155.0)
		var p_mid := visitor_dock_target + Vector3(14.0, 1.2, -55.0)
		if visitor_progress < 0.55:
			var t := visitor_progress / 0.55
			visitor_pos = p_start.lerp(p_mid, t)
		else:
			var t := (visitor_progress - 0.55) / 0.45
			visitor_pos = p_mid.lerp(visitor_dock_target, t)
		visitor_yaw = atan2(-(visitor_dock_target.x - visitor_pos.x), visitor_dock_target.z - visitor_pos.z) + PI
		if visitor_progress >= 1.0:
			visitor_state = "docked"
			visitor_timer = 0.0
	elif visitor_state == "docked":
		visitor_dock_target = live_berth
		visitor_timer += dt
		visitor_pos = visitor_dock_target + Vector3(0.0, sin(clock * 1.9) * 0.09, 0.0)
		visitor_yaw = 0.32
	elif visitor_state == "departing":
		visitor_progress = minf(1.0, visitor_progress + dt * 0.22)
		visitor_pos = visitor_dock_target.lerp(visitor_dock_target + Vector3(-95.0, 32.0, -180.0), visitor_progress)
		visitor_yaw = 0.48
		if visitor_progress >= 1.0:
			visitor_state = "idle"
			visitor_trades_done = 0
			visitor_idx = (visitor_idx + 1) % VISITORS.size()
			if _plane_root != null:
				_plane_root.visible = false

	if _plane_root != null and _plane_root.visible:
		_plane_root.position = visitor_pos
		_plane_root.rotation = Vector3(0.0, -visitor_yaw, sin(clock * 1.4) * 0.03)
		var spin := 1.4 if visitor_state == "docked" else 28.0
		for p in _plane_props:
			p.rotation.z += dt * spin

	for cn in _crew_nodes:
		var rig: Node3D = cn["node"]
		var a: Vector3 = cn["a"]
		var b: Vector3 = cn["b"]
		var s := 0.5 + 0.5 * sin(clock * 0.38 + float(cn["phase"]))
		var pos := a.lerp(b, s)
		rig.position = pos
		var dir := (b - a) * (1.0 if cos(clock * 0.38 + float(cn["phase"])) >= 0.0 else -1.0)
		if dir.length_squared() > 0.01:
			rig.rotation.y = atan2(dir.x, dir.z)
		var ap: AnimationPlayer = cn.get("anim", null) as AnimationPlayer
		if ap != null and is_instance_valid(ap):
			ap.advance(dt * 0.95)

func execute_trade(trade_id: String, save, bay_builder = null) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	if visitor_state != "docked":
		return {"ok": false, "reason": "Wait for Visiting Seaplane to dock"}
	for t in active_trades(bay_builder):
		if str(t["id"]) == trade_id:
			var ins: Dictionary = t["inputs"]
			for k in ins:
				if int(save.resources.get(k, 0)) < int(ins[k]):
					return {"ok": false, "reason": "Need %d %s" % [int(ins[k]), str(k).capitalize()]}
			for k in ins:
				save.resources[k] = int(save.resources[k]) - int(ins[k])
			var earn := int(t["scrip"])
			save.scrip += earn
			save.trade_income += earn
			visitor_trades_done += 1
			var cap_nm := current_captain_name()
			var extra := ""
			if visitor_trades_done >= VISITOR_HOLD_TRADES:
				visitor_state = "departing"
				visitor_progress = 0.0
				extra = " Hold full — casting off for next captain!"
			return {"ok": true, "scrip": earn, "msg": "Traded with %s: +%d scrip (%d/%d hold).%s" % [cap_nm, earn, visitor_trades_done, VISITOR_HOLD_TRADES, extra]}
	return {"ok": false, "reason": "Unknown trade"}

func buy_blueprint(bp_id: String, save) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	for b in BLUEPRINTS:
		if str(b["id"]) != bp_id:
			continue
		var unlocks: Array = b["unlocks"]
		var all_owned := true
		for uid in unlocks:
			if not str(uid) in save.unlocked_blueprints:
				all_owned = false
		if all_owned:
			return {"ok": false, "reason": "Already unlocked"}
		var cost := int(b["cost_scrip"])
		if int(save.scrip) < cost:
			return {"ok": false, "reason": "Need %d scrip (trade goods [1-3] first)" % cost}
		save.scrip -= cost
		for uid in unlocks:
			if not str(uid) in save.unlocked_blueprints:
				save.unlocked_blueprints.append(str(uid))
		return {"ok": true, "msg": "Unlocked %s!" % str(b["label"])}
	return {"ok": false, "reason": "Unknown blueprint"}

func next_available_recruit(save) -> Dictionary:
	if save == null:
		return RECRUIT_POOL[0]
	for cand in RECRUIT_POOL:
		var taken := false
		for owned in save.residents:
			if str(owned["id"]) == str(cand["id"]):
				taken = true
		if not taken:
			return cand
	return {}

func hire_next_resident(save, bay_builder) -> Dictionary:
	if save == null:
		return {"ok": false, "reason": "No save"}
	var cap := max_berths(bay_builder)
	if save.residents.size() >= cap:
		return {"ok": false, "reason": "Full berths (%d/%d) — build Crew Bunkhouse!" % [save.residents.size(), cap]}
	var cand := next_available_recruit(save)
	if cand.is_empty():
		return {"ok": false, "reason": "All harbour specialists hired!"}
	var cost := int(cand["cost_scrip"])
	if int(save.scrip) < cost:
		return {"ok": false, "reason": "Need %d scrip to hire %s" % [cost, str(cand["name"])]}
	save.scrip -= cost
	save.residents.append({"id": str(cand["id"]), "name": str(cand["name"]), "role": str(cand["role"]), "job": str(cand.get("job", default_job_for(str(cand["id"]))))})
	sync_residents(save, bay_builder)
	return {"ok": true, "msg": "Hired %s (%s)!" % [str(cand["name"]), str(cand["bonus"])]}

func current_captain_name() -> String:
	var c: Dictionary = VISITORS[visitor_idx % VISITORS.size()]
	return "%s (%s)" % [str(c["name"]), str(c["origin"])]

func near_visitor_or_desk(foot_pos: Vector3, bay_builder) -> bool:
	if visitor_state == "docked":
		if Vector2(foot_pos.x - visitor_dock_target.x, foot_pos.z - visitor_dock_target.z).length() <= 18.0:
			return true
		if Vector2(foot_pos.x - (FirstLightBay.CENTER.x - 1.5), foot_pos.z - (FirstLightBay.CENTER.z + 9.5)).length() <= 14.0:
			return true
	if bay_builder != null:
		for tag in ["fuel", "tavern", "market"]:
			for rec in bay_builder.pieces_with_tag(tag):
				var p: Vector3 = rec["pos"]
				if absf(p.y - foot_pos.y) <= 2.6 and Vector2(p.x - foot_pos.x, p.z - foot_pos.z).length() <= 5.2:
					return true
	return false
