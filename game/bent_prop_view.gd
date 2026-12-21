extends Node3D
## The Bent Prop floating tavern beside Barnacle Jack's Slipway, plus Wren's
## Deep Lagoon Buoy visibly mooring Sovereign-6 (or the displaced small boat).

const Palette = preload("res://game/palette.gd")
const Region = preload("res://game/region.gd")
const Service = preload("res://game/grotto_service.gd")
const Clipper = preload("res://game/clipper_fleet.gd")
const OceanSwell = preload("res://game/ocean_swell.gd")

var world
var tavern_prop := Node3D.new()
var buoy_root := Node3D.new()
var buoy_lantern: MeshInstance3D
var buoy_models := {}
var buoy_sign: Label3D

func _ready() -> void:
	world = get_parent()
	_build_bent_prop_tavern()
	_build_deep_lagoon_buoy()

func _build_bent_prop_tavern() -> void:
	# Floating pontoon tavern moored safely west of Barnacle Jack's runway (-19.5, 0.9, -4.5)
	var origin := Vector3(-19.5, 0.0, -4.5)
	var tav := Node3D.new()
	tav.name = "TheBentProp"
	tav.position = origin
	add_child(tav)

	# Heavy timber pontoon barge & floating deck pilings
	world.box(tav, Vector3(11.5, 1.15, 13.5), Vector3(0, 0.48, 0), Color("#634b3c"))
	world.box(tav, Vector3(10.8, 0.25, 12.8), Vector3(0, 1.12, 0), Color("#856651"))
	for x in [-5.3, 5.3]:
		for z in [-6.0, 0.0, 6.0]:
			world.barrel(tav, 0.24, 0.28, 3.2, Vector3(x, 0.6, z), Color("#4f3e34"), 6)
	# Gangway connecting tavern deck to Jack's main slipway
	world.box(tav, Vector3(6.2, 0.28, 2.4), Vector3(8.0, 0.95, 2.5), Color("#7d624e"))

	# Cozy cream-plaster & terracotta-roof tavern hall
	world.box(tav, Vector3(7.4, 4.1, 9.2), Vector3(-0.6, 3.2, -0.4), Palette.SAIL.darkened(0.06))
	for side in [-1.0, 1.0]:
		var roof: MeshInstance3D = world.box(tav, Vector3(4.9, 0.34, 10.2), Vector3(-0.6 + side * 2.05, 5.75, -0.4), Color("#9d4c3b"))
		roof.rotation.z = -side * 0.38
	# Warm amber mullioned tavern windows & doorway glow
	world.box(tav, Vector3(0.14, 1.55, 2.3), Vector3(3.14, 3.2, -2.2), Palette.LANTERN, true)
	world.box(tav, Vector3(0.14, 1.55, 2.3), Vector3(3.14, 3.2, 1.6), Palette.LANTERN, true)
	world.box(tav, Vector3(2.2, 1.35, 0.14), Vector3(-0.6, 3.2, 4.24), Palette.LANTERN, true)
	# Lantern-strung front awning porch
	world.box(tav, Vector3(2.4, 0.18, 9.0), Vector3(4.1, 3.9, -0.4), Color("#8c4335"))
	for lz in [-3.8, -1.2, 1.4, 3.8]:
		world.box(tav, Vector3(0.42, 0.46, 0.42), Vector3(5.05, 3.45, lz), Palette.LANTERN, true)
	var tav_light := OmniLight3D.new()
	tav_light.light_color = Palette.LANTERN
	tav_light.light_energy = 2.2
	tav_light.omni_range = 28.0
	tav_light.position = Vector3(5.2, 4.0, 0.0)
	tav.add_child(tav_light)

	# Signature spinning giant brass bent-propeller gable crest!
	tavern_prop.position = Vector3(3.4, 6.45, -0.4)
	tav.add_child(tavern_prop)
	world.barrel(tavern_prop, 0.32, 0.32, 0.45, Vector3.ZERO, Color("#cfa04e"), 10)
	var b1: MeshInstance3D = world.box(tavern_prop, Vector3(0.12, 2.4, 0.42), Vector3(0, 1.15, 0), Color("#6b4430"))
	b1.rotation.z = 0.22
	var b2: MeshInstance3D = world.box(tavern_prop, Vector3(0.12, 2.3, 0.42), Vector3(0, -1.10, 0), Color("#6b4430"))
	b2.rotation.z = -0.35

	var sign: Label3D = world.place_sign(origin + Vector3(0.0, 8.2, -0.4), "THE BENT PROP · TAVERN")
	sign.pixel_size = 0.018

func _build_deep_lagoon_buoy() -> void:
	buoy_root.name = "DeepLagoonBuoy"
	buoy_root.position = Vector3(Region.LAGOON_BUOY.x, 0.0, Region.LAGOON_BUOY.z)
	add_child(buoy_root)

	# Heavy ochre-and-vermilion deep-water clipper mooring buoy + fender ring
	world.barrel(buoy_root, 1.45, 1.85, 1.35, Vector3(0, 0.42, -9.5), Palette.VERMILION, 10)
	world.barrel(buoy_root, 1.55, 1.55, 0.35, Vector3(0, 0.95, -9.5), Color("#d4a04a"), 10)
	world.barrel(buoy_root, 0.16, 0.20, 3.6, Vector3(0, 2.7, -9.5), Palette.INK, 6)
	buoy_lantern = world.box(buoy_root, Vector3(0.85, 0.90, 0.85), Vector3(0, 4.7, -9.5), Palette.LANTERN, true)
	var buoy_light := OmniLight3D.new()
	buoy_light.light_color = Palette.LANTERN
	buoy_light.light_energy = 2.0
	buoy_light.omni_range = 34.0
	buoy_light.position = Vector3(0, 5.2, -9.5)
	buoy_root.add_child(buoy_light)

	# Moored aircraft slots (strictly zero duplication: only 1 visible at a time, or none when away!)
	for id in [Clipper.SOVEREIGN_ID, Service.ALBATROSS, Service.MOTH]:
		var holder := Node3D.new()
		holder.visible = false
		holder.position = Vector3(0.0, 0.9, 0.0)
		holder.rotation.y = 0.55
		buoy_root.add_child(holder)
		if id == Clipper.SOVEREIGN_ID:
			world.make_sovereign_airframe(holder, false)
		else:
			world.make_airframe(holder, id == Service.MOTH, false)
		buoy_models[id] = holder

	buoy_sign = world.place_sign(Region.LAGOON_BUOY + Vector3(0.0, 8.8, 0.0), "SOVEREIGN-6 · BUOY")
	buoy_sign.pixel_size = 0.022
	buoy_sign.hide()
	buoy_root.hide()

func moored_craft_id(career) -> String:
	var clip = career.clipper
	if not clip.sovereign_owned:
		return ""
	if not clip.sovereign_active:
		if clip.tomas_active() and clip.tomas_craft == Clipper.SOVEREIGN_ID:
			return ""
		return Clipper.SOVEREIGN_ID
	# Player is piloting Sovereign-6 -> `career.service.active` sits moored at the buoy unless Tomas is flying it!
	var displaced: String = career.service.active
	if clip.tomas_active() and clip.tomas_craft == displaced:
		return ""
	return displaced

func sync(career, dt: float) -> void:
	tavern_prop.rotation.x += dt * 0.85
	var clip = career.clipper
	buoy_root.visible = clip.sovereign_owned
	if not clip.sovereign_owned:
		buoy_sign.visible = false
		return
	var moored := moored_craft_id(career)
	var swell := OceanSwell.sample(Vector2(Region.LAGOON_BUOY.x, Region.LAGOON_BUOY.z), career.clock)
	var bob: float = float(swell["height"]) * 0.75
	for id in buoy_models:
		var m: Node3D = buoy_models[id]
		m.visible = (id == moored)
		if m.visible:
			m.position.y = 0.9 + bob
			m.rotation.z = float((swell["slope"] as Vector2).x) * 0.45
	if buoy_lantern != null:
		buoy_lantern.scale = Vector3.ONE * (0.92 + 0.14 * sin(career.clock * 3.4))
	buoy_sign.visible = not world.postcard and not moored.is_empty()
	if buoy_sign.visible:
		buoy_sign.text = "%s · DEEP BUOY [F]" % clip.craft_display_name(moored).to_upper()
