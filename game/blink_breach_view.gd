extends Node3D
## Dynamic 3D visual for ephemeral Blink-Island seismic breaches.
## Purely visual (no physics colliders) so existing flight lanes remain unobstructed.

const Palette = preload("res://game/palette.gd")
const Breach = preload("res://game/blink_breach.gd")

var world
var island_root := Node3D.new()
var vault_pod := Node3D.new()
var steam_plume: Array[Sprite3D] = []
var crater_light := OmniLight3D.new()
var breach_sign: Label3D

func _ready() -> void:
	world = get_parent()
	add_child(island_root)

	# Sculpted volcanic basalt & tarnished Pre-Surge bronze shoal ring rising from the sea
	var basalt_dark := Color("#29383b")
	var basalt_mid := Color("#3d4f50")
	var basalt_cap := Color("#5b6b64")
	var brass := Color("#d4a44d")
	var copper := Color("#9b6240")
	var ring_r := 18.8
	for i in 12:
		var ang := TAU * float(i) / 12.0
		# Leave a wide clear splashdown entrance gap on the south-east side
		if i in [1, 2]:
			continue
		var jitter_r := ring_r + sin(float(i) * 2.3) * 2.2
		var h := 4.4 + float((i * 5 + 3) % 6) * 1.85
		var rad := 3.6 + float((i * 3) % 3) * 1.35
		var p := Vector3(cos(ang) * jitter_r, h * 0.30 - 1.4, sin(ang) * jitter_r)
		# Main tilted jagged sea-stack spire
		var spire: MeshInstance3D = world.barrel(island_root, rad * 0.18, rad * 1.05, h, p, basalt_dark.lerp(basalt_mid, 0.35 * float(i % 3)), 6)
		spire.rotation = Vector3(sin(ang) * 0.14, ang * 0.7, -cos(ang) * 0.16)
		# Secondary rocky shoulder & wet reef skirt
		var sh_pos := p + Vector3(cos(ang + 0.35) * (rad * 0.72), -h * 0.28, sin(ang + 0.35) * (rad * 0.72))
		var shoulder: MeshInstance3D = world.barrel(island_root, rad * 0.32, rad * 0.92, h * 0.56, sh_pos, basalt_mid.lerp(basalt_cap, 0.25), 5)
		shoulder.rotation = Vector3(-cos(ang) * 0.22, ang * 1.3, sin(ang) * 0.18)
		if i % 2 == 0:
			# Barnacle-encrusted Pre-Surge curved bronze structural ribs jutting out of the volcanic caldera
			var rib: MeshInstance3D = world.box(island_root, Vector3(0.58, h * 0.95, 1.45), p + Vector3(-cos(ang) * 1.2, h * 0.24, -sin(ang) * 1.2), copper)
			rib.rotation.y = -ang
			rib.rotation.z = 0.34
			# Small glowing geothermal seam near waterline
			world.box(island_root, Vector3(0.7, 0.28, 1.15), p + Vector3(-cos(ang) * (rad * 0.75), -h * 0.26 + 0.9, -sin(ang) * (rad * 0.75)), Palette.LANTERN, true)
	# 4 pulsing vermilion/amber perimeter hazard buoys
	for i in 4:
		var ang := TAU * float(i) / 4.0 + 0.42
		var bp := Vector3(cos(ang) * 25.0, 0.0, sin(ang) * 25.0)
		world.barrel(island_root, 0.55, 0.85, 1.15, bp, Palette.VERMILION, 8)
		world.barrel(island_root, 0.12, 0.16, 2.9, bp + Vector3(0, 1.65, 0), Palette.INK, 8)
		world.box(island_root, Vector3(0.72, 0.74, 0.72), bp + Vector3(0, 3.35, 0), Palette.LANTERN, true)

	# Glowing Pre-Surge Vault Capsule bobbing in the crater center
	island_root.add_child(vault_pod)
	var caps := CapsuleMesh.new()
	caps.height = 3.2
	caps.radius = 0.82
	var core: MeshInstance3D = world.mesh(vault_pod, caps, Vector3.ZERO, brass)
	core.rotation.z = PI * 0.5
	for x in [-0.78, 0.0, 0.78]:
		var band: MeshInstance3D = world.barrel(vault_pod, 0.88, 0.88, 0.22, Vector3(x, 0, 0), copper, 12)
		band.rotation.z = PI * 0.5
	world.box(vault_pod, Vector3(0.86, 0.34, 0.48), Vector3(0, 0.86, 0), Palette.LANTERN, true)

	crater_light.light_color = Palette.LANTERN
	crater_light.light_energy = 2.6
	crater_light.omni_range = 34.0
	crater_light.position = Vector3(0, 5.5, 0)
	island_root.add_child(crater_light)

	# Towering sunlit white steam column visible from across the archipelago
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(1.0, 0.98, 0.94, 0.52))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(1.0, 0.98, 0.94, 0.0))
	grad.add_point(0.55, Color(1.0, 0.98, 0.94, 0.28))
	var tex := GradientTexture2D.new()
	tex.width = 48
	tex.height = 48
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	for i in 9:
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.pixel_size = 0.78
		sp.modulate = Color("#f6efe2")
		add_child(sp)
		steam_plume.append(sp)

	breach_sign = world.place_sign(Vector3.ZERO, "BLINK-ISLAND · VAULT")
	breach_sign.pixel_size = 0.032
	hide()

func sync(breach: Breach, clock: float, unlocked: bool) -> void:
	if not unlocked or not breach.island_emerged(clock):
		visible = false
		vault_pod.visible = false
		breach_sign.visible = false
		return
	var site := breach.current_site(clock)
	var origin: Vector3 = site["pos"]
	var rise := breach.rise_factor(clock)
	var active_unclaimed := breach.is_active(clock)
	visible = true
	position = Vector3(origin.x, 0.0, origin.z)
	island_root.position.y = lerpf(-9.0, 0.0, rise)
	vault_pod.visible = breach.vault_exposed(clock)
	vault_pod.position.y = 0.65 + sin(clock * 2.8) * 0.16
	vault_pod.rotation.y = clock * 0.45
	crater_light.light_energy = ((2.2 + 0.8 * sin(clock * 4.2)) if active_unclaimed else 0.45) * rise
	for i in steam_plume.size():
		var ph := fposmod(clock * 0.34 + float(i), float(steam_plume.size()))
		var sp := steam_plume[i]
		sp.visible = true
		sp.position = Vector3(sin(ph * 0.9 + float(i)) * (2.5 + ph * 1.3), 2.5 + ph * 14.5, cos(ph * 0.7) * (2.0 + ph * 1.1))
		sp.scale = Vector3.ONE * (0.75 + ph * 0.34) * lerpf(0.4, 1.0, rise)
		sp.modulate.a = (1.0 - ph / float(steam_plume.size())) * (0.68 if active_unclaimed else 0.34) * rise
	breach_sign.visible = not world.postcard and rise > 0.3 and active_unclaimed
	breach_sign.position = Vector3(origin.x, 12.5, origin.z)
	breach_sign.text = "%s · %ds" % [str(site["name"]).to_upper(), ceili(breach.active_remaining(clock))]
