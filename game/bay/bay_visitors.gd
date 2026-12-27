extends Node3D
## Sprint P5 · Visiting Seaplanes, Tier 1-2 Harbour Upgrades, Trade-Only Scrip & Resident Crew.
## Guarantees: ZERO scrip is awarded outside explicit visitor trade contracts.

const Palette = preload("res://game/palette.gd")
const BaySave = preload("res://game/bay/bay_save.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const PilotWalk = preload("res://game/pilot_walk.gd")
const BayFleet = preload("res://game/bay/bay_fleet.gd")
const BayNavGraph = preload("res://game/bay/bay_nav_graph.gd")
const KitCatalog = preload("res://game/kit/kit_catalog.gd")

const AVIATOR_GLB_PATH := "res://game/assets/aviator/aviator.glb"
static var _aviator_tmpl: PackedScene = null
static var _aviator_checked := false

const VISITOR_DOCK_POS := FirstLightBay.CENTER + Vector3(-16.5, 0.85, -4.0)
const WHARF_HOME_ANCHOR := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 20.0)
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
	{"id": "crew_maren", "name": "Maren", "role": "Rigging & Crane Hand", "job": "rigging", "cost_scrip": 20, "bonus": "+45% stationed haul & crane speed"},
	{"id": "crew_tomas", "name": "Tomas", "role": "Harbour Shipwright", "job": "mechanic", "cost_scrip": 20, "bonus": "Tends Wharf, assembles sites & repairs gear"},
	{"id": "crew_kip", "name": "Kip", "role": "Lookout Watcher", "job": "gunner", "cost_scrip": 20, "bonus": "Early pirate scout warning & turret fire"},
]

const CREW_JOBS := ["rigging", "salvage", "mechanic", "gunner"]
const CREW_JOB_LABELS := {
	"rigging": "Rigging & Crane (+45% at station)",
	"salvage": "Beach Salvage (finite piles / Tide Rack)",
	"mechanic": "Shipwright (+8 HP repair / assemble)",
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
var site_just_assembled := false
var nav_graph: RefCounted = null
var _salvage_toggle := 0
var _last_nav_sig := ""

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
	nav_graph = BayNavGraph.new()
	_build_visitor_plane()
	_crew_root = Node3D.new()
	_crew_root.name = "HarbourResidents"
	add_child(_crew_root)

func _nav_signature(bay_builder) -> String:
	var n_extra := FirstLightBay.extra_surfaces.size()
	if bay_builder == null:
		return "0:%d" % n_extra
	var parts: PackedStringArray = [str(bay_builder.placed.size()), str(n_extra)]
	for p in bay_builder.placed:
		parts.append("%s:%s" % [str(p.get("id", "")), str(p.get("state", "complete"))])
	return ",".join(parts)

func rebuild_nav_graph(bay_node, bay_builder) -> void:
	if nav_graph == null:
		nav_graph = BayNavGraph.new()
	nav_graph.rebuild(bay_node, bay_builder)
	_last_nav_sig = _nav_signature(bay_builder)
	for cn in _crew_nodes:
		cn["path"] = []
		cn["path_idx"] = 0
		# Immediately drop station status if the stationed piece was cut off from the wharf!
		var spid := str(cn.get("station_piece_id", ""))
		if not spid.is_empty() and bay_builder != null:
			var rec: Dictionary = bay_builder.find_piece(spid)
			if rec.is_empty() or not nav_graph.is_reachable(WHARF_HOME_ANCHOR, rec["pos"] as Vector3):
				cn["stationed"] = false
				cn["station_piece_id"] = ""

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
	if bay_builder.completed_count() >= 2 and has_infra:
		want = "fishing_slip"
	if want == "fishing_slip" and bay_builder.count_with_tag("fuel") >= 1 and (bay_builder.count_with_tag("tavern") >= 1 or (bay_builder.count_with_tag("bunkhouse") >= 1 and save.trade_income > 0)):
		if not save.residents.is_empty():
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
	var active_rig := 0
	for i in save.residents.size():
		var job := resident_job(save.residents[i])
		if job == "rigging" and i < _crew_nodes.size():
			var cn: Dictionary = _crew_nodes[i]
			if bool(cn.get("stationed", false)) and str(cn.get("unreachable_msg", "")).is_empty():
				active_rig += 1
	return 1.0 + float(active_rig) * 0.20

## Per-station rigging boost map: {"piece:<pid>": 0.45} ONLY for stations where a worker is visibly stationed & connected!
func stationed_endpoints(save) -> Dictionary:
	var out: Dictionary = {}
	if save == null:
		return out
	for i in mini(save.residents.size(), _crew_nodes.size()):
		if resident_job(save.residents[i]) != "rigging":
			continue
		var cn: Dictionary = _crew_nodes[i]
		if not bool(cn.get("stationed", false)) or not str(cn.get("unreachable_msg", "")).is_empty():
			continue
		var spid := str(cn.get("station_piece_id", ""))
		if not spid.is_empty():
			out["piece:" + spid] = 0.45
	return out

func crew_status_summary(res_idx: int) -> Dictionary:
	if res_idx < 0 or res_idx >= _crew_nodes.size():
		return {"state": "IDLE", "task": "", "unreachable_msg": "", "stationed": false, "station_piece_id": ""}
	var cn: Dictionary = _crew_nodes[res_idx]
	return {
		"state": str(cn.get("state", "IDLE")),
		"task": str(cn.get("task", "")),
		"unreachable_msg": str(cn.get("unreachable_msg", "")),
		"stationed": bool(cn.get("stationed", false)),
		"station_piece_id": str(cn.get("station_piece_id", "")),
		"deliveries": int(cn.get("deliveries", 0)),
		"repairs": int(cn.get("repairs", 0)),
		"lift_rides": int(cn.get("lift_rides", 0)),
	}

func any_unreachable_warnings() -> Array[String]:
	var out: Array[String] = []
	for cn in _crew_nodes:
		var msg := str(cn.get("unreachable_msg", ""))
		if not msg.is_empty():
			out.append(msg)
	return out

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
					for clip in ["Walk_Loop", "Sprint_Loop", "Carry_Walk", "Carry_Idle", "Idle_Loop", "Fixing_Kneeling"]:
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
		# Physical carried crate & mechanic repair spark indicator
		var crate_m := MeshInstance3D.new()
		crate_m.name = "CarryCrateMesh"
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.44, 0.34, 0.44)
		crate_m.mesh = cbm
		crate_m.material_override = _std(Color("#b68652"), 0.85)
		crate_m.position = Vector3(0.0, 1.05, 0.38)
		crate_m.visible = false
		rig.add_child(crate_m)

		var spark_m := MeshInstance3D.new()
		spark_m.name = "RepairSparkMesh"
		var ssm := SphereMesh.new()
		ssm.radius = 0.14
		spark_m.mesh = ssm
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color("#7cf2ff")
		smat.emission_enabled = true
		smat.emission = Color("#5ce8ff")
		smat.emission_energy_multiplier = 2.4
		spark_m.material_override = smat
		spark_m.position = Vector3(0.0, 0.75, 0.48)
		spark_m.visible = false
		rig.add_child(spark_m)

		# Spawn on solid base Wharf / Beach connected lattice so A* navigation always starts grounded
		var spawn_pos := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.BEACH_Y, 57.5) if job == "salvage" else (
			FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 20.0 + float(i % 3) * 6.0)
		)
		var saved_carry := str(r.get("carry_res", ""))
		crate_m.visible = not saved_carry.is_empty()
		rig.position = spawn_pos
		_crew_nodes.append({
			"id": str(r["id"]),
			"name": str(r.get("name", "Crew")),
			"node": rig,
			"anim": anim_player,
			"crate_mesh": crate_m,
			"spark_mesh": spark_m,
			"pos": spawn_pos,
			"yaw": 0.0,
			"job": job,
			"state": "BLOCKED_CARRY" if not saved_carry.is_empty() else "IDLE",
			"task": ("Carrying %s" % saved_carry.capitalize()) if not saved_carry.is_empty() else "Ready",
			"path": [],
			"path_idx": 0,
			"work_timer": 0.0,
			"target_pos": spawn_pos,
			"target_piece_id": "",
			"station_piece_id": "",
			"source_eid": "",
			"target_label": "",
			"carry_res": saved_carry,
			"unreachable_msg": "",
			"stationed": false,
			"deliveries": 0,
			"repairs": 0,
			"lift_rides": 0,
			"patrol_idx": i,
		})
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

func step(dt: float, clock: float, save, bay_builder, bay_node, raids = null, logistics = null) -> void:
	last_job_msg = ""
	evaluate_tier(save, bay_builder, bay_node)
	if save != null and _crew_nodes.size() != save.residents.size():
		sync_residents(save, bay_builder)
	var cur_sig := _nav_signature(bay_builder)
	if nav_graph == null or nav_graph.nodes.is_empty() or cur_sig != _last_nav_sig:
		rebuild_nav_graph(bay_node, bay_builder)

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

	for ci in _crew_nodes.size():
		_step_resident_ai(_crew_nodes[ci], ci, dt, clock, save, bay_builder, bay_node, raids, logistics)

func _set_resident_clip(cn: Dictionary, clip_name: String, dt: float) -> void:
	var ap: AnimationPlayer = cn.get("anim", null) as AnimationPlayer
	if ap == null or not is_instance_valid(ap):
		return
	var target := clip_name if ap.has_animation(clip_name) else ("Walk_Loop" if ap.has_animation("Walk_Loop") else "Idle_Loop")
	if ap.has_animation(target) and ap.current_animation != target:
		ap.play(target)
	ap.advance(dt * (1.25 if target == "Sprint_Loop" else 1.0))

func _assign_path(cn: Dictionary, goal_pos: Vector3) -> bool:
	if nav_graph == null:
		return false
	var p: Array[Dictionary] = nav_graph.find_path(cn["pos"] as Vector3, goal_pos)
	if p.is_empty():
		return false
	cn["path"] = p
	cn["path_idx"] = 0
	cn["target_pos"] = goal_pos
	return true

func _follow_path(cn: Dictionary, dt: float, speed: float) -> bool:
	var path: Array = cn["path"]
	var idx: int = int(cn["path_idx"])
	if path.is_empty() or idx >= path.size():
		return true
	var wp: Dictionary = path[idx]
	var target: Vector3 = wp["pos"]
	var ekind := str(wp.get("edge_kind", "walk"))
	var pos: Vector3 = cn["pos"]
	var delta := target - pos
	var dist := delta.length()
	var move_spd := 5.4 if ekind == "lift" else (2.8 if ekind == "climb" else speed)
	if ekind == "lift":
		cn["state"] = "RIDING_LIFT"
	if dist <= move_spd * dt + 0.14:
		cn["pos"] = target
		if ekind == "lift":
			cn["lift_rides"] = int(cn.get("lift_rides", 0)) + 1
		cn["path_idx"] = idx + 1
		return int(cn["path_idx"]) >= path.size()
	var step_v := delta / dist * (move_spd * dt)
	cn["pos"] = pos + step_v
	if Vector2(delta.x, delta.z).length() > 0.05:
		cn["yaw"] = atan2(delta.x, delta.z)
	return false

func _nearest_reachable_piece(from_pos: Vector3, bay_builder, tags: Array[String]) -> Dictionary:
	if bay_builder == null or nav_graph == null:
		return {}
	var best_rec := {}
	var best_path: Array[Dictionary] = []
	var best_len := 99999.0
	var first_any := {}
	for t in tags:
		for rec in bay_builder.pieces_with_tag(t):
			if first_any.is_empty():
				first_any = rec
			var p: Array[Dictionary] = nav_graph.find_path(from_pos, rec["pos"] as Vector3)
			if not p.is_empty():
				var d := float(p.size())
				if d < best_len:
					best_len = d
					best_rec = rec
					best_path = p
	return {"rec": best_rec, "path": best_path, "any": first_any}

func _piece_display_name(rec: Dictionary) -> String:
	var kp: Resource = KitCatalog.get_piece(str(rec.get("kit_id", "")))
	if kp != null:
		return str(kp.display_name)
	return str(rec.get("kit_id", "Structure")).replace("_", " ").capitalize()

func _step_resident_ai(cn: Dictionary, idx: int, dt: float, clock: float, save, bay_builder, bay_node, raids, logistics) -> void:
	var job := str(cn["job"])
	var pos: Vector3 = cn["pos"]
	var crate_m: MeshInstance3D = cn.get("crate_mesh") as MeshInstance3D
	var spark_m: MeshInstance3D = cn.get("spark_mesh") as MeshInstance3D
	var clip := "Idle_Loop"
	if spark_m != null:
		spark_m.visible = false

	# 1) BEACH SALVAGER: A* walk -> finite pile or Public Tide-Catch Rack -> extract 1 real unit (ZERO dup) -> carry to Depot!
	if job == "salvage":
		var st := str(cn["state"])
		if st == "IDLE":
			cn["unreachable_msg"] = ""
			var pile_pos := FirstLightBay.TIDE_RACK_POS
			var pick_sid := ""
			var found_pile := false
			var best_d := 99999.0
			if bay_node != null and bay_node.get("salvage_nodes") is Array:
				for sn in bay_node.salvage_nodes:
					var sid := "node:" + str(sn["id"])
					var rem_u := int(logistics.source_remaining_units(sid, save)) if (logistics != null and logistics.has_method("source_remaining_units")) else int(sn.get("charges", 0))
					if rem_u <= 0:
						continue
					var sp: Vector3 = sn["world_pos"]
					if nav_graph.is_reachable(pos, sp):
						var d := pos.distance_to(sp)
						if d < best_d:
							best_d = d
							pile_pos = sp
							pick_sid = sid
							found_pile = true
			if not found_pile and save != null and not save.tide_rack_stock.is_empty() and nav_graph.is_reachable(pos, FirstLightBay.TIDE_RACK_POS):
				pile_pos = FirstLightBay.TIDE_RACK_POS
				pick_sid = "node:" + FirstLightBay.TIDE_RACK_ID
				found_pile = true
			if found_pile and _assign_path(cn, pile_pos):
				cn["source_eid"] = pick_sid
				cn["state"] = "WALKING"
				cn["task"] = "Heading to Tide Rack" if pick_sid == "node:" + FirstLightBay.TIDE_RACK_ID else "Heading to Beach Salvage"
			elif save != null and save.tide_rack_stock.is_empty():
				cn["task"] = "Waiting for tide wash-up"
			else:
				cn["unreachable_msg"] = "No walkway to Beach Salvage"
				cn["task"] = "Blocked"
		elif st == "WALKING" or st == "RIDING_LIFT":
			clip = "Idle_Loop" if st == "RIDING_LIFT" else "Walk_Loop"
			if (cn["path"] as Array).is_empty():
				cn["state"] = "IDLE"
			elif _follow_path(cn, dt, 4.4):
				cn["state"] = "WORKING"
				cn["work_timer"] = 0.0
				cn["task"] = "Gathering Salvage"
		elif st == "WORKING":
			clip = "Fixing_Kneeling"
			cn["work_timer"] = float(cn["work_timer"]) + dt
			if float(cn["work_timer"]) >= 2.4:
				var sid := str(cn.get("source_eid", ""))
				var mat_k := ""
				if logistics != null and logistics.has_method("consume_one_source_unit") and not sid.is_empty():
					mat_k = str(logistics.consume_one_source_unit(sid, save))
				if mat_k.is_empty():
					cn["state"] = "IDLE"
					cn["task"] = "Pile spent — searching"
				else:
					cn["carry_res"] = mat_k
					if save != null and idx < save.residents.size():
						save.residents[idx]["carry_res"] = mat_k
					var dep_q := _nearest_reachable_piece(cn["pos"] as Vector3, bay_builder, ["workbench", "warehouse"])
					var goal_p := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0)
					var goal_lbl := "First Light Wharf"
					if not (dep_q["rec"] as Dictionary).is_empty():
						goal_p = dep_q["rec"]["pos"]
						goal_lbl = _piece_display_name(dep_q["rec"])
					cn["target_label"] = goal_lbl
					if _assign_path(cn, goal_p):
						cn["unreachable_msg"] = ""
						cn["state"] = "CARRYING"
						cn["task"] = "Carrying %s -> %s" % [mat_k.capitalize(), goal_lbl]
					else:
						# NEVER teleport-deposit when walkway is broken — hold crate in hands until route is restored!
						cn["unreachable_msg"] = "No walkway to %s (holding %s)" % [goal_lbl, mat_k.capitalize()]
						cn["state"] = "BLOCKED_CARRY"
						cn["task"] = "Blocked holding %s" % mat_k.capitalize()
		elif st == "BLOCKED_CARRY":
			clip = "Carry_Idle"
			var held_k := str(cn.get("carry_res", ""))
			if held_k.is_empty():
				cn["state"] = "IDLE"
			else:
				var dep_q2 := _nearest_reachable_piece(cn["pos"] as Vector3, bay_builder, ["workbench", "warehouse"])
				var goal_p2 := FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 16.0)
				var goal_lbl2 := "First Light Wharf"
				if not (dep_q2["rec"] as Dictionary).is_empty():
					goal_p2 = dep_q2["rec"]["pos"]
					goal_lbl2 = _piece_display_name(dep_q2["rec"])
				cn["target_label"] = goal_lbl2
				if _assign_path(cn, goal_p2):
					cn["unreachable_msg"] = ""
					cn["state"] = "CARRYING"
					cn["task"] = "Carrying %s -> %s" % [held_k.capitalize(), goal_lbl2]
				else:
					cn["unreachable_msg"] = "No walkway to %s (holding %s)" % [goal_lbl2, held_k.capitalize()]
					cn["task"] = "Blocked holding %s" % held_k.capitalize()
		elif st == "CARRYING":
			clip = "Carry_Walk"
			if (cn["path"] as Array).is_empty():
				# Nav graph rebuilt mid-carry: re-validate route cleanly instead of teleport-depositing!
				cn["state"] = "BLOCKED_CARRY"
			elif _follow_path(cn, dt, 3.8):
				cn["state"] = "DELIVERING"
		elif st == "DELIVERING":
			clip = "Carry_Idle"
			var mat_k := str(cn.get("carry_res", "driftwood"))
			if save != null:
				save.resources[mat_k] = mini(99999, int(save.resources.get(mat_k, 0)) + 1)
				if idx < save.residents.size():
					save.residents[idx].erase("carry_res")
				if logistics != null and logistics.has_method("sync_stockpiles"):
					logistics.sync_stockpiles(save)
			cn["deliveries"] = int(cn.get("deliveries", 0)) + 1
			last_job_msg = "%s carried +1 %s to %s." % [str(cn["name"]), mat_k.capitalize(), str(cn.get("target_label", "Depot"))]
			cn["carry_res"] = ""
			cn["state"] = "IDLE"
			cn["task"] = "Delivered %s" % mat_k.capitalize()

	# 2) SHIPWRIGHT MECHANIC: A* walk to damaged piece OR ready staged site -> kneel & mend/assemble!
	elif job == "mechanic":
		var dmg_rec := {}
		var dmg_max := 120
		var ready_site := {}
		if bay_builder != null:
			for p in bay_builder.placed:
				if str(p.get("state", "complete")) == "staged":
					if ready_site.is_empty() and bay_builder.site_materials_ready(p):
						ready_site = p
					continue
				var kp: Resource = KitCatalog.get_piece(str(p["kit_id"]))
				var mhp: int = int(kp.max_hp) if kp != null else 120
				if int(p.get("hp", mhp)) < mhp:
					dmg_rec = p
					dmg_max = mhp
					break
		if not dmg_rec.is_empty():
			var dpid := str(dmg_rec["id"])
			var dname := _piece_display_name(dmg_rec)
			var dpos: Vector3 = dmg_rec["pos"]
			var need_dmg_path := (str(cn.get("target_piece_id", "")) != dpid) or (pos.distance_to(dpos) > 2.6 and (str(cn["state"]) == "IDLE" or (cn["path"] as Array).is_empty()))
			if need_dmg_path:
				if _assign_path(cn, dpos):
					cn["target_piece_id"] = dpid
					cn["target_label"] = dname
					cn["unreachable_msg"] = ""
					cn["state"] = "WALKING"
					cn["task"] = "Heading to mend %s" % dname
				else:
					cn["unreachable_msg"] = "No walkway to %s" % dname
					cn["task"] = "Blocked"
					cn["state"] = "IDLE"
			if str(cn["state"]) in ["WALKING", "RIDING_LIFT"]:
				clip = "Idle_Loop" if str(cn["state"]) == "RIDING_LIFT" else "Walk_Loop"
				if not (cn["path"] as Array).is_empty() and _follow_path(cn, dt, 4.8):
					cn["state"] = "WORKING"
					cn["work_timer"] = 0.0
					cn["task"] = "Mending %s" % dname
			elif str(cn["state"]) == "WORKING":
				clip = "Fixing_Kneeling"
				if spark_m != null:
					spark_m.visible = (int(clock * 8.0) % 2 == 0)
				cn["work_timer"] = float(cn["work_timer"]) + dt
				if float(cn["work_timer"]) >= 2.5:
					cn["work_timer"] = 0.0
					dmg_rec["hp"] = mini(dmg_max, int(dmg_rec.get("hp", 50)) + 10)
					if save != null:
						bay_builder.sync_to_save(save)
					if raids != null and raids.has_method("sync_damage_visuals"):
						raids.sync_damage_visuals(bay_builder)
					cn["repairs"] = int(cn.get("repairs", 0)) + 1
					last_job_msg = "%s mended %s (%d/%d HP)." % [str(cn["name"]), dname, int(dmg_rec["hp"]), dmg_max]
					if int(dmg_rec["hp"]) >= dmg_max:
						cn["target_piece_id"] = ""
						cn["state"] = "IDLE"
		elif not ready_site.is_empty():
			var spid := str(ready_site["id"])
			var sname := _piece_display_name(ready_site)
			var spos: Vector3 = ready_site["pos"]
			var need_site_path := (str(cn.get("target_piece_id", "")) != spid) or (pos.distance_to(spos) > 2.6 and (str(cn["state"]) == "IDLE" or (cn["path"] as Array).is_empty()))
			if need_site_path:
				if _assign_path(cn, spos):
					cn["target_piece_id"] = spid
					cn["target_label"] = sname
					cn["unreachable_msg"] = ""
					cn["state"] = "WALKING"
					cn["task"] = "Heading to assemble %s" % sname
				else:
					cn["unreachable_msg"] = "No walkway to %s site" % sname
					cn["task"] = "Blocked"
					cn["state"] = "IDLE"
			if str(cn["state"]) in ["WALKING", "RIDING_LIFT"]:
				clip = "Idle_Loop" if str(cn["state"]) == "RIDING_LIFT" else "Walk_Loop"
				if not (cn["path"] as Array).is_empty() and _follow_path(cn, dt, 4.6):
					cn["state"] = "WORKING"
					cn["work_timer"] = 0.0
					cn["task"] = "Assembling %s" % sname
			elif str(cn["state"]) == "WORKING":
				clip = "Fixing_Kneeling"
				if spark_m != null:
					spark_m.visible = (int(clock * 8.0) % 2 == 0)
				cn["work_timer"] = float(cn["work_timer"]) + dt
				if float(cn["work_timer"]) >= 2.2:
					cn["work_timer"] = 0.0
					if logistics != null and float(ready_site.get("assembly_progress", 0.0)) + 0.5 >= 1.0:
						logistics.reclaim_piece_cargo(spid, save)
						logistics.remove_links_for_piece(spid, save, false)
					var a_res: Dictionary = bay_builder.assemble_site(spid, save, 0.5)
					if bool(a_res.get("completed", false)):
						if _npr != null and a_res.get("node") != null:
							_npr.convert_subtree(a_res.get("node"))
						if logistics != null:
							logistics.refresh_endpoints(bay_node, bay_builder, null, save)
						site_just_assembled = true
						last_job_msg = "%s finished assembling %s!" % [str(cn["name"]), sname]
						cn["target_piece_id"] = ""
						cn["state"] = "IDLE"
		else:
			cn["target_piece_id"] = ""
			var wb_q := _nearest_reachable_piece(pos, bay_builder, ["workbench", "hangar"])
			if not (wb_q["rec"] as Dictionary).is_empty():
				cn["unreachable_msg"] = ""
				var wp: Vector3 = wb_q["rec"]["pos"]
				if pos.distance_to(wp) > 2.4:
					if (cn["path"] as Array).is_empty():
						_assign_path(cn, wp)
					cn["state"] = "WALKING"
					cn["task"] = "Returning to %s" % _piece_display_name(wb_q["rec"])
					clip = "Walk_Loop"
					if _follow_path(cn, dt, 4.0):
						cn["state"] = "WORKING"
				else:
					cn["state"] = "WORKING"
					cn["task"] = "Tending %s" % _piece_display_name(wb_q["rec"])
					clip = "Fixing_Kneeling"
			elif not (wb_q["any"] as Dictionary).is_empty():
				cn["unreachable_msg"] = "No walkway to %s" % _piece_display_name(wb_q["any"])
				cn["task"] = "Blocked"
				cn["state"] = "IDLE"
			else:
				cn["unreachable_msg"] = ""
				cn["task"] = "On Wharf Standby"
				clip = "Idle_Loop"

	# 3) RIGGING & CRANE HAND (e.g. Maren): Must have a live walkable path from the Wharf!
	# Breaking the walkway drops her station boost immediately & logs person_memory so she remembers the repair!
	elif job == "rigging":
		var rq := _nearest_reachable_piece(pos, bay_builder, ["crane", "winch", "lift", "rig_node"])
		var rec_r: Dictionary = rq.get("rec", {})
		var wharf_connected := false
		if not rec_r.is_empty() and nav_graph != null:
			wharf_connected = nav_graph.is_reachable(WHARF_HOME_ANCHOR, rec_r["pos"] as Vector3)
		var cid := str(cn["id"])
		if not rec_r.is_empty() and wharf_connected:
			var rpos: Vector3 = rec_r["pos"]
			var rpid := str(rec_r["id"])
			var rlbl := _piece_display_name(rec_r)
			cn["unreachable_msg"] = ""
			if pos.distance_to(rpos) > 2.5:
				if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(rpos) > 1.5:
					_assign_path(cn, rpos)
				cn["state"] = "WALKING"
				cn["stationed"] = false
				cn["station_piece_id"] = ""
				cn["task"] = "Walking to %s" % rlbl
				clip = "Walk_Loop"
				if _follow_path(cn, dt, 4.4):
					cn["state"] = "WORKING"
					cn["stationed"] = true
					cn["station_piece_id"] = rpid
			else:
				cn["state"] = "WORKING"
				cn["stationed"] = true
				cn["station_piece_id"] = rpid
				cn["task"] = "Manning %s (+45%%)" % rlbl
				clip = "Idle_Loop"
			if bool(cn["stationed"]) and save != null:
				var mem: Dictionary = save.person_memory.get(cid, {})
				if bool(mem.get("walkway_broken", false)):
					mem["walkway_broken"] = false
					mem["walkway_repaired"] = true
					mem["repaired_station"] = rlbl
					save.person_memory[cid] = mem
					last_job_msg = "%s: \"Solid planks under my boots again — %s back at full speed.\"" % [str(cn["name"]), rlbl]
		elif not (rq.get("any", {}) as Dictionary).is_empty():
			var any_lbl := _piece_display_name(rq["any"] as Dictionary)
			cn["unreachable_msg"] = "Walkway to %s broken — rebuild path to restore %s" % [any_lbl, str(cn["name"])]
			cn["stationed"] = false
			cn["station_piece_id"] = ""
			cn["task"] = "Blocked (walkway broken)"
			cn["state"] = "IDLE"
			clip = "Idle_Loop"
			# If stranded on the isolated outer dock when its walkway broke, pull back onto the main Wharf apron
			# so she waits safely on land and physically walks back across once the walkway is repaired!
			if nav_graph != null and not nav_graph.is_reachable(WHARF_HOME_ANCHOR, pos):
				cn["pos"] = WHARF_HOME_ANCHOR
				cn["path"] = []
				cn["path_idx"] = 0
			if save != null:
				var mem2: Dictionary = save.person_memory.get(cid, {})
				if not bool(mem2.get("walkway_broken", false)):
					mem2["walkway_broken"] = true
					mem2["broken_station"] = any_lbl
					save.person_memory[cid] = mem2
					last_job_msg = "%s: \"Can't reach %s — the walkway's out!\"" % [str(cn["name"]), any_lbl]
		else:
			cn["unreachable_msg"] = ""
			cn["stationed"] = false
			cn["station_piece_id"] = ""
			cn["task"] = "Wharf Rigging Patrol"
			_patrol_wharf(cn, idx, dt, 3.2)
			clip = "Walk_Loop"

	# 4) TURRET & LOOKOUT GUNNER: Sprints along A* to Flak Turret on Corsair raid alarm; warns if turret disconnected!
	elif job == "gunner":
		var alarm: bool = (raids != null and str(raids.state) in ["warning", "raid"])
		var tq := _nearest_reachable_piece(pos, bay_builder, ["turret", "lookout"])
		var has_turret: bool = bay_builder != null and not bay_builder.pieces_with_tag("turret").is_empty()
		var tur_only := _nearest_reachable_piece(pos, bay_builder, ["turret"]) if has_turret else {}
		if has_turret and (tur_only["rec"] as Dictionary).is_empty():
			cn["unreachable_msg"] = "No walkway to %s" % _piece_display_name(tur_only["any"])
			cn["stationed"] = false
			cn["task"] = "Blocked"
			cn["state"] = "IDLE"
			clip = "Idle_Loop"
		else:
			cn["unreachable_msg"] = ""
			var use_q := tur_only if (has_turret and not (tur_only["rec"] as Dictionary).is_empty()) else tq
			if alarm and not (use_q["rec"] as Dictionary).is_empty():
				var tpos: Vector3 = use_q["rec"]["pos"]
				var tlbl := _piece_display_name(use_q["rec"])
				if pos.distance_to(tpos) > 2.4:
					if (cn["path"] as Array).is_empty() or (cn["target_pos"] as Vector3).distance_to(tpos) > 1.5:
						_assign_path(cn, tpos)
					cn["state"] = "WALKING"
					cn["stationed"] = false
					cn["task"] = "Sprinting to %s!" % tlbl
					clip = "Sprint_Loop"
					if _follow_path(cn, dt, 6.6):
						cn["state"] = "WORKING"
						cn["stationed"] = true
						cn["task"] = "Manning %s" % tlbl
				else:
					cn["state"] = "WORKING"
					cn["stationed"] = true
					cn["task"] = "Manning %s" % tlbl
					clip = "Idle_Loop"
			else:
				cn["stationed"] = false
				cn["task"] = "Lookout Patrol"
				_patrol_wharf(cn, idx, dt, 3.0)
				clip = "Walk_Loop"

	if crate_m != null:
		crate_m.visible = (str(cn["state"]) in ["CARRYING", "DELIVERING", "BLOCKED_CARRY"])
	var rig: Node3D = cn["node"]
	if rig != null and is_instance_valid(rig):
		rig.position = cn["pos"]
		rig.rotation.y = float(cn["yaw"])
	_set_resident_clip(cn, clip, dt)

func _patrol_wharf(cn: Dictionary, idx: int, dt: float, spd: float) -> void:
	var pts := [
		FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 12.0),
		FirstLightBay.CENTER + Vector3(0.0, FirstLightBay.DECK_Y, 44.0),
		FirstLightBay.CENTER + Vector3(-4.0, FirstLightBay.DECK_Y, 10.0),
	]
	if (cn["path"] as Array).is_empty() or int(cn["path_idx"]) >= (cn["path"] as Array).size():
		var next_i := (int(cn.get("patrol_idx", idx)) + 1) % pts.size()
		cn["patrol_idx"] = next_i
		_assign_path(cn, pts[next_i])
	_follow_path(cn, dt, spd)

func execute_trade(trade_id: String, save, bay_builder = null, live_clock := -1.0) -> Dictionary:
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
			var rcpt_clock := live_clock if live_clock >= 0.0 else float(save.clock)
			save.record_receipt("first_light", current_captain_name(), ins, earn, rcpt_clock)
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
