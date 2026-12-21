extends Node3D
## Models use Grotto-local coordinates. The flight model keeps its current
## arcade approach rules. These coarse shapes describe the structures to Godot.
const Contact = preload("res://game/shore_contact.gd")
const ASSETS := "res://game/assets/wrens-grotto/"
const CAGE_AT := Vector3(11, 2.1, -4.5)
const HOIST := Vector3(11, 34.5, -4.5)
const Palette = preload("res://game/palette.gd")

var cage := AnimatableBody3D.new()
var cable := MeshInstance3D.new()
var repair_lens := StandardMaterial3D.new()
var repair_light := OmniLight3D.new()

func _ready() -> void:
	add_model("workshop", self)
	add_model("lift_walkways", self)
	cage.name = "LiftCage"
	cage.sync_to_physics = false
	cage.collision_layer = Contact.LAYER
	cage.collision_mask = 0
	cage.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	cage.position = CAGE_AT
	add_child(cage)
	add_model("lift_cage", cage)
	proxy(cage, Vector3(0, -1.08, 0), Vector3(3.25, 0.20, 2.17))
	for x in [-1.58, 1.58]:
		proxy(cage, Vector3(x, 0.04, 0), Vector3(0.18, 2.3, 2.10))

	var fixed := StaticBody3D.new()
	fixed.name = "HarbourStructure"
	fixed.collision_layer = Contact.LAYER
	fixed.collision_mask = 0
	fixed.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	add_child(fixed)
	proxy(fixed, Vector3(3.1, 2.2, -8), Vector3(12, 3.88, 5.05))
	proxy(fixed, Vector3(4.8, 0.42, -5.75), Vector3(17.4, 0.20, 3.15))
	proxy(fixed, Vector3(13, 16.3, -7.12), Vector3(12.7, 0.20, 2.87))
	proxy(fixed, Vector3(14, 26.12, -7.12), Vector3(8.8, 0.20, 2.87))

	var rope := CylinderMesh.new()
	rope.top_radius = 0.058
	rope.bottom_radius = 0.058
	rope.height = 1.0
	rope.radial_segments = 8
	rope.rings = 0
	var rope_material := StandardMaterial3D.new()
	rope_material.albedo_color = Palette.TIMBER.darkened(0.30)
	cable.material_override = rope_material
	cable.mesh = rope
	add_child(cable)

	var signal_box := MeshInstance3D.new()
	var lens := BoxMesh.new()
	lens.size = Vector3(0.35, 0.45, 0.22)
	signal_box.mesh = lens
	signal_box.material_override = repair_lens
	repair_lens.emission_enabled = true
	add_child(signal_box)
	signal_box.position = Vector3(13.52, 2.45, -5.2)
	add_child(repair_light)
	repair_light.position = signal_box.position + Vector3(0.0, 0.0, 0.23)
	repair_light.omni_range = 3.6
	repair_light.light_energy = 0.55
	for x in [-0.8, 4.8, 7.2]:
		var window_light := OmniLight3D.new()
		window_light.light_color = Palette.LANTERN
		window_light.light_energy = 0.85
		window_light.omni_range = 6.5
		add_child(window_light)
		window_light.position = Vector3(x, 2.66, -4.55)
	set_lift_state(0.0, false)

func add_model(id: String, parent: Node3D) -> void:
	var path := ASSETS + id + ".glb"
	var model: Node
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := load(path) as PackedScene
		if packed != null:
			model = packed.instantiate()
	else:
		# play.sh also starts clean source checkouts before the editor has
		# generated an import cache. Blender output has no external resources.
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file(path, state) == OK:
			model = document.generate_scene(state)
	if model == null:
		push_error("Unable to load Grotto model " + path)
		return
	model.name = id
	parent.add_child(model)
	for child in model.find_children("CloseDetail*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		mesh.visibility_range_end = 115.0
		mesh.visibility_range_end_margin = 12.0

func proxy(parent: CollisionObject3D, center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = center
	parent.add_child(collider)

func set_lift_state(clock: float, working: bool) -> void:
	var rise := (1.0 - absf(fposmod(clock, 34.0) / 17.0 - 1.0)) * 25.0 if working else 0.0
	cage.position.y = CAGE_AT.y + rise
	var hook_y := cage.position.y + 1.79
	cable.position = Vector3(HOIST.x, (HOIST.y + hook_y) * 0.5, HOIST.z)
	cable.scale.y = HOIST.y - hook_y
	var signal_color := Palette.LANTERN if working else Palette.VERMILION
	repair_lens.albedo_color = signal_color
	repair_lens.emission = signal_color
	repair_light.light_color = signal_color
