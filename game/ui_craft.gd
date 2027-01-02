extends RefCounted
## Milestone R7 · Forged Brass, Riveted Dark-Iron & Bevelled Glass UI Materiality Factory.
## Replaces flat solid-color "plastic card" panels with multi-layered 9-patch procedural
## brushed-metal textures, warm top-lit bevel gradients, corner machined brass rivets,
## recessed inner lips, and soft ambient drop shadows.

const Palette = preload("res://game/palette.gd")

static var _cache: Dictionary = {}

## Builds a rich 9-patch ImageTexture with subtle brushed-iron/walnut vertical gradient,
## specular top metallic highlight, recessed inner dark shadow bevel, corner brass rivets,
## and etched corner brass brackets so panels read like machined maritime hardware.
static func _build_panel_texture(cache_key: String, top_col: Color, bot_col: Color, frame_bright: Color, frame_dark: Color, accent_col: Color, rivets := true) -> ImageTexture:
	if _cache.has(cache_key):
		return _cache[cache_key] as ImageTexture
	const S := 104
	const SH := 4  # 4 px soft outer drop-shadow halo drawn via expand_margin!
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var ix := x - SH
			var iy := y - SH
			var inner_w := S - SH * 2
			if ix < 0 or iy < 0 or ix >= inner_w or iy >= inner_w:
				# Soft directional ambient drop shadow (stronger downward & right)
				var ox := float(maxi(0, maxi(-ix, ix - (inner_w - 1))))
				var oy := float(maxi(0, maxi(-iy, iy - (inner_w - 1))))
				var sd := Vector2(ox, oy).length()
				var bias := 1.0 if (iy >= inner_w or ix >= inner_w) else 0.55
				var sa := clampf((1.0 - sd / float(SH + 1)) * 0.58 * bias, 0.0, 0.58)
				img.set_pixel(x, y, Color(0.01, 0.02, 0.04, sa))
				continue
			var vy := float(iy) / float(inner_w - 1)
			var vx := float(ix) / float(inner_w - 1)
			var base := top_col.lerp(bot_col, vy)
			var grain := (sin(float(iy) * 1.9) * 0.5 + 0.5) * 0.022 - 0.011
			var dx := mini(ix, inner_w - 1 - ix)
			var dy := mini(iy, inner_w - 1 - iy)
			var edge := mini(dx, dy)
			var c: Color
			if edge == 0:
				c = Color(0.03, 0.04, 0.06, 0.98)
			elif edge == 1:
				var lit := (iy <= 1 or ix <= 1) and not (iy >= inner_w - 2 or ix >= inner_w - 2)
				c = frame_bright if lit else frame_dark
			elif edge == 2:
				c = frame_bright.lerp(frame_dark, 0.42 if iy < inner_w / 2 else 0.80)
			elif edge == 3:
				c = Color(0.04, 0.05, 0.07, 0.99)
			elif edge == 4 and iy == 4:
				c = frame_bright.lerp(Color.WHITE, 0.28)
				c.a = 0.62
			else:
				var center_d := Vector2(vx - 0.5, vy - 0.34).length()
				var sheen := maxf(0.0, 1.0 - center_d * 1.45) * 0.075
				var fine := (sin(float(ix) * 0.65 + float(iy) * 0.15) * 0.008) + grain
				c = Color(
					clampf(base.r + sheen + fine, 0.0, 1.0),
					clampf(base.g + sheen + fine, 0.0, 1.0),
					clampf(base.b + sheen + fine, 0.0, 1.0),
					base.a
				)
				if edge == 5:
					c = c.darkened(0.26)
				elif edge == 6:
					c = c.darkened(0.12)
				if iy >= 5 and iy <= 6 and ix >= 10 and ix <= inner_w - 11:
					c = c.lerp(accent_col, 0.42)
			img.set_pixel(x, y, c)

	# Etched corner brass L-brackets & machined 3D corner rivets with specular glints!
	if rivets:
		var inner_w := S - SH * 2
		var corners := [
			Vector2i(SH + 9, SH + 9), Vector2i(S - SH - 10, SH + 9),
			Vector2i(SH + 9, S - SH - 10), Vector2i(S - SH - 10, S - SH - 10),
		]
		for k in range(3, 18):
			img.set_pixel(SH + k, SH + 2, frame_bright)
			img.set_pixel(SH + 2, SH + k, frame_bright)
			img.set_pixel(SH + inner_w - 1 - k, SH + 2, frame_bright)
			img.set_pixel(SH + inner_w - 3, SH + k, frame_bright)
			img.set_pixel(SH + k, SH + inner_w - 3, frame_dark.lightened(0.18))
			img.set_pixel(SH + 2, SH + inner_w - 1 - k, frame_dark.lightened(0.18))
			img.set_pixel(SH + inner_w - 1 - k, SH + inner_w - 3, frame_dark.lightened(0.18))
			img.set_pixel(SH + inner_w - 3, SH + inner_w - 1 - k, frame_dark.lightened(0.18))
		for rc_v in corners:
			var rc: Vector2i = rc_v
			for ry in range(-3, 4):
				for rx in range(-3, 4):
					var d := Vector2(rx, ry).length()
					var px: int = rc.x + rx
					var py: int = rc.y + ry
					if d <= 3.1 and d > 2.2:
						img.set_pixel(px, py, Color(0.04, 0.05, 0.07, 0.95))
					elif d <= 2.2:
						var hl := clampf((-float(rx) - float(ry)) * 0.28 + 0.35, 0.0, 1.0)
						var rcol := frame_dark.lerp(frame_bright.lightened(0.25), hl)
						img.set_pixel(px, py, rcol)
			img.set_pixel(rc.x - 1, rc.y - 1, Color("#fff2cc"))

	var tex := ImageTexture.create_from_image(img)
	_cache[cache_key] = tex
	return tex

## Main machined cockpit / board panel style with 9-patch rivets, brushed depth & feathered drop shadow.
static func make_panel_style(variant := "iron", pad_x := 14, pad_y := 10, rivets := true) -> StyleBoxTexture:
	var key := "tex_%s_%d" % [variant, int(rivets)]
	var tex: ImageTexture
	match variant:
		"walnut":
			tex = _build_panel_texture(key, Color("#33261b", 0.96), Color("#1b140f", 0.97), Palette.BRASS_BRIGHT, Palette.BRASS_DIM, Palette.AMBER_GLOW, rivets)
		"brass_card":
			tex = _build_panel_texture(key, Color("#242a32", 0.95), Color("#12161c", 0.97), Palette.BRASS_BRIGHT, Palette.BRASS_DIM, Palette.BRASS, rivets)
		"footer":
			tex = _build_panel_texture(key, Color("#1b2027", 0.92), Color("#0e1116", 0.94), Palette.BRASS, Color("#4a3a22"), Palette.BRASS_DIM, false)
		_:
			tex = _build_panel_texture(key, Color("#1f252e", 0.94), Color("#10141a", 0.96), Palette.BRASS_BRIGHT, Palette.BRASS_DIM, Palette.BRASS, rivets)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 20.0
	sb.texture_margin_right = 20.0
	sb.texture_margin_top = 20.0
	sb.texture_margin_bottom = 20.0
	sb.expand_margin_left = 4.0
	sb.expand_margin_right = 4.0
	sb.expand_margin_top = 4.0
	sb.expand_margin_bottom = 4.0
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb

## Bevelled metallic button / plate with real directional border lighting & cast drop shadow.
static func make_plate_style(bg: Color, border: Color, pad_x := 12, pad_y := 6, accent_left := false, pressed := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg.darkened(0.12) if pressed else bg
	s.border_color = border
	s.border_blend = true
	s.border_width_top = 1 if pressed else 2
	s.border_width_bottom = 2 if pressed else 3
	s.border_width_left = 4 if accent_left else 2
	s.border_width_right = 2
	s.set_corner_radius_all(3)
	s.content_margin_left = float(pad_x)
	s.content_margin_right = float(pad_x)
	s.content_margin_top = float(pad_y + (1 if pressed else 0))
	s.content_margin_bottom = float(maxi(1, pad_y - (1 if pressed else 0)))
	s.shadow_color = Color(0.02, 0.03, 0.05, 0.52)
	s.shadow_size = 2 if pressed else 5
	s.shadow_offset = Vector2(0, 1 if pressed else 3)
	return s

## Recessed dark glass / recessed sub-section box for inset charts, rows, and dial wells.
static func make_recessed_style(pad_x := 10, pad_y := 7, border := Palette.BRASS_DIM) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#0c1015", 0.94)
	s.border_color = border
	s.border_blend = true
	s.border_width_top = 2
	s.border_width_left = 2
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.set_corner_radius_all(3)
	s.content_margin_left = float(pad_x)
	s.content_margin_right = float(pad_x)
	s.content_margin_top = float(pad_y)
	s.content_margin_bottom = float(pad_y)
	return s

## Stamped walnut-and-brass keycap badge (`[F]`, `[1]..[0]`, `[T]`, `[F8]`) matching Stitch DESIGN.md.
static func make_keycap_style(active := false, locked := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#14171c", 0.98) if active else (Color("#171a20", 0.88) if locked else Color("#2a2018", 0.98))
	s.border_color = Palette.AMBER_GLOW if active else (Palette.BRASS_DIM if locked else Palette.BRASS_BRIGHT)
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	s.content_margin_left = 5.0
	s.content_margin_right = 5.0
	s.content_margin_top = 1.0
	s.content_margin_bottom = 1.0
	return s

## Stitch status-coded hardware card plate (`selected`, `ready`, `missing`, `locked`, `hover`, `walnut`, `neutral`).
static func make_card_plate_style(state := "neutral", pad_x := 6, pad_y := 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(3)
	s.border_blend = false
	s.border_width_top = 2
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_bottom = 3
	match state:
		"selected":
			s.bg_color = Color("#2e2217", 0.98)
			s.border_color = Palette.AMBER_GLOW
			s.shadow_color = Color(1.0, 0.68, 0.29, 0.22)
			s.shadow_size = 5
			s.shadow_offset = Vector2(0, 1)
		"ready":
			s.bg_color = Color("#13211f", 0.96)
			s.border_color = Palette.VERDIGRIS
			s.shadow_color = Color(0.02, 0.03, 0.05, 0.50)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
		"missing":
			s.bg_color = Color("#211518", 0.95)
			s.border_color = Palette.CRIMSON
			s.shadow_color = Color(0.02, 0.03, 0.05, 0.50)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
		"locked":
			s.bg_color = Color("#14171c", 0.84)
			s.border_color = Color("#5e4b2c", 0.88)
			s.border_width_top = 1
			s.border_width_left = 1
			s.border_width_right = 1
			s.border_width_bottom = 2
		"hover":
			s.bg_color = Color("#2a313a", 0.98)
			s.border_color = Palette.BRASS_BRIGHT
			s.shadow_color = Color(0.02, 0.03, 0.05, 0.55)
			s.shadow_size = 4
			s.shadow_offset = Vector2(0, 2)
		"walnut":
			s.bg_color = Color("#2a2018", 0.97)
			s.border_color = Palette.BRASS
			s.shadow_color = Color(0.02, 0.03, 0.05, 0.50)
			s.shadow_size = 4
			s.shadow_offset = Vector2(0, 2)
		_:
			s.bg_color = Color("#1c2128", 0.95)
			s.border_color = Palette.BRASS_DIM
			s.shadow_color = Color(0.02, 0.03, 0.05, 0.48)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = float(pad_x)
	s.content_margin_right = float(pad_x)
	s.content_margin_top = float(pad_y)
	s.content_margin_bottom = float(pad_y)
	return s

## Warm walnut header / footer band with 2 px burnished brass divider rule for Stitch Ledger modals.
static func make_walnut_band_style(is_header := true, pad_x := 14, pad_y := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#2a2018", 0.98)
	s.border_color = Palette.BRASS
	if is_header:
		s.border_width_bottom = 2
		s.corner_radius_top_left = 3
		s.corner_radius_top_right = 3
	else:
		s.border_width_top = 2
		s.corner_radius_bottom_left = 3
		s.corner_radius_bottom_right = 3
	s.content_margin_left = float(pad_x)
	s.content_margin_right = float(pad_x)
	s.content_margin_top = float(pad_y)
	s.content_margin_bottom = float(pad_y)
	return s

## Compact recessed status / scrip / tier pill badge.
static func make_tag_badge_style(bg: Color, border: Color, pad_x := 8, pad_y := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = float(pad_x)
	s.content_margin_right = float(pad_x)
	s.content_margin_top = float(pad_y)
	s.content_margin_bottom = float(pad_y)
	return s

static func clear_static_caches() -> void:
	_cache.clear()
