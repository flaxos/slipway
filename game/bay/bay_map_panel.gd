extends PanelContainer
## Sprint R11 · Interactive Bay & Claims Map (Archipelago Chart Table, `M`).
## Plots First Light Bay (tier, structures, rigging cableways), all 5 Neighbour Hubs,
## all 4 Claimable Outpost Sites (unclaimed / claimed / rigged), 310 m CSS Sovereign Dawn,
## active AI Supply Pilots, Corsair Scout / Raid threats, the Storm Wall (2,650 m), and
## discovered Frontier POIs — with direct map click-to-pin & 1-9 compass targeting.

signal pin_chosen(label: String, world_pos: Vector3)
signal close_requested()

const Palette = preload("res://game/palette.gd")
const UiCraft = preload("res://game/ui_craft.gd")
const FirstLightBay = preload("res://game/bay/first_light_bay.gd")
const NeighbourHubs = preload("res://game/bay/neighbour_hubs.gd")
const AtollReef = preload("res://game/world/atoll_reef.gd")
const BayOutposts = preload("res://game/bay/bay_outposts.gd")
const BayVisitors = preload("res://game/bay/bay_visitors.gd")
const BayEngineering = preload("res://game/bay/bay_engineering.gd")
const FrontierContent = preload("res://game/frontier/frontier_content.gd")
const LanternmouthTerrain = preload("res://game/lanternmouth/lanternmouth_terrain.gd")
const LanternmouthController = preload("res://game/lanternmouth/lanternmouth_controller.gd")

const WORLD_SPAN := 6000.0  ## Full Frontier half-extent (-6000..+6000 m, matching 4,480 m Storm Wall)
const INNER_SPAN := 2200.0  ## Inner Archipelago zoom half-extent (-2200..+2200 m, crisp 7-hub view)
const MIN_ZOOM_SPAN := 1200.0
const MAX_ZOOM_SPAN := 6500.0
const STORM_WALL_M := 4480.0


class _ChartCanvas extends Control:
	signal marker_clicked(label: String, world_pos: Vector3)
	signal zoom_changed(new_span: float)

	var data: Dictionary = {}
	var view_span := WORLD_SPAN
	var _hit_points: Array[Dictionary] = []
	var _label_rects: Array[Rect2] = []
	var _icon_rects: Array[Rect2] = []

	func _world_to_px(wp: Vector3) -> Vector2:
		var sz := size
		var c := sz * 0.5
		var scale := minf(sz.x, sz.y) * 0.45 / maxf(MIN_ZOOM_SPAN, view_span)
		return c + Vector2(wp.x * scale, wp.z * scale)

	func _radius_px(meters: float) -> float:
		var sz := size
		return meters * minf(sz.x, sz.y) * 0.45 / maxf(MIN_ZOOM_SPAN, view_span)

	func _draw_clean_label(font: Font, base_pos: Vector2, txt: String, fsize: int, col: Color, force_draw := true, anchor_px := Vector2(-9999.0, -9999.0)) -> void:
		if font == null or txt.is_empty():
			return
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var th := float(fsize + 3)
		var left_dx := -(tw + 22.0)
		var candidates: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(12.0, 0.0)]
		for step_i in range(1, 9):
			var dy := float(step_i) * 13.0
			candidates.append(Vector2(0.0, -dy))
			candidates.append(Vector2(0.0, dy))
			candidates.append(Vector2(12.0, -dy))
			candidates.append(Vector2(12.0, dy))
			candidates.append(Vector2(left_dx, 0.0 if step_i == 1 else -dy))
			if step_i == 1:
				candidates.append(Vector2(left_dx, -dy))
			candidates.append(Vector2(left_dx, dy))
		var chosen := base_pos
		var placed_ok := false
		for off_v in candidates:
			var cand := Vector2(
				clampf(base_pos.x + (off_v as Vector2).x, 6.0, maxf(8.0, size.x - tw - 6.0)),
				clampf(base_pos.y + (off_v as Vector2).y, 16.0, maxf(20.0, size.y - 8.0))
			)
			var r := Rect2(cand.x - 2.0, cand.y - th + 2.0, tw + 4.0, th)
			var hit := false
			for er in _label_rects:
				if er.intersects(r):
					hit = true
					break
			if not hit:
				for ir in _icon_rects:
					if ir.intersects(r):
						hit = true
						break
			if not hit:
				chosen = cand
				_label_rects.append(r)
				placed_ok = true
				break
		if placed_ok or force_draw:
			if not placed_ok:
				var fallback := Vector2(clampf(base_pos.x, 6.0, maxf(8.0, size.x - tw - 6.0)), clampf(base_pos.y, 16.0, maxf(20.0, size.y - 8.0)))
				chosen = fallback
				_label_rects.append(Rect2(chosen.x - 2.0, chosen.y - th + 2.0, tw + 4.0, th))
			if anchor_px.x > -9000.0 and chosen.distance_to(base_pos) > 10.0:
				var line_end := Vector2(chosen.x + tw + 2.0, chosen.y - 3.0) if chosen.x < anchor_px.x - 4.0 else Vector2(chosen.x - 3.0, chosen.y - 3.0)
				draw_line(anchor_px, line_end, Color(col, 0.36), 1.0)
			draw_string(font, chosen, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				view_span = clampf(view_span * 0.82, MIN_ZOOM_SPAN, MAX_ZOOM_SPAN)
				queue_redraw()
				zoom_changed.emit(view_span)
				accept_event()
				return
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				view_span = clampf(view_span * 1.22, MIN_ZOOM_SPAN, MAX_ZOOM_SPAN)
				queue_redraw()
				zoom_changed.emit(view_span)
				accept_event()
				return
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var best_d := 28.0
				var best: Dictionary = {}
				for hp in _hit_points:
					var d := (hp["px"] as Vector2).distance_to(mb.position)
					if d < best_d:
						best_d = d
						best = hp
				if not best.is_empty():
					marker_clicked.emit(str(best["label"]), best["pos"] as Vector3)

	func _draw() -> void:
		_hit_points.clear()
		_label_rects.clear()
		_icon_rects.clear()
		var rect := Rect2(Vector2.ZERO, size)
		var font := ThemeDB.fallback_font
		# Deep chart sea glass backing
		draw_rect(rect, Color("#13202a"), true)
		draw_rect(rect, Palette.BRASS_DIM, false, 2.0)

		var c := size * 0.5
		# Soft 4-Biome quadrant washes
		var half_w := size.x * 0.5
		var half_h := size.y * 0.5
		draw_rect(Rect2(Vector2(2, 2), Vector2(half_w - 2, half_h - 2)), Color("#243f66", 0.24), true)      # NW Cloud-Deck / Orlov
		draw_rect(Rect2(Vector2(half_w, 2), Vector2(half_w - 2, half_h - 2)), Color("#6b4f2b", 0.24), true) # NE Caldera Hot Springs
		draw_rect(Rect2(Vector2(2, half_h), Vector2(half_w - 2, half_h - 2)), Color("#6e3929", 0.22), true) # SW Red-Arch / Blackwater
		draw_rect(Rect2(Vector2(half_w, half_h), Vector2(half_w - 2, half_h - 2)), Color("#1e5b54", 0.24), true) # SE Sunbreak Shoals

		# Subtle nautical graticule grid
		var step_px := size.x / 8.0
		for gi in range(1, 8):
			var gx := step_px * float(gi)
			draw_line(Vector2(gx, 2), Vector2(gx, size.y - 2), Color(Palette.BRASS_DIM, 0.14), 1.0)
		var step_y := size.y / 6.0
		for gj in range(1, 6):
			var gy := step_y * float(gj)
			draw_line(Vector2(2, gy), Vector2(size.x - 2, gy), Color(Palette.BRASS_DIM, 0.14), 1.0)

		# Storm Wall perimeter dashed ring (2,650 m)
		var storm_r := _radius_px(STORM_WALL_M)
		var segs := 64
		for si in segs:
			if si % 2 == 0:
				var a0 := TAU * float(si) / float(segs)
				var a1 := TAU * float(si + 1) / float(segs)
				draw_line(c + Vector2(cos(a0), sin(a0)) * storm_r, c + Vector2(cos(a1), sin(a1)) * storm_r, Color("#7ec4cf", 0.55), 1.6)
		if font != null:
			draw_string(font, Vector2(12, 18), "CLOUD-DECK CITADEL (NW)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#8cb8dc", 0.78))
			draw_string(font, Vector2(size.x - 168, 18), "CALDERA SPRINGS (NE)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e4be7a", 0.78))
			draw_string(font, Vector2(12, size.y - 8), "RED-ARCH REEF (SW)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#df9376", 0.78))
			draw_string(font, Vector2(size.x - 156, size.y - 8), "SUNBREAK SHOALS (SE)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#7ed4c0", 0.78))
			_icon_rects.append(Rect2(10.0, 6.0, 162.0, 15.0))
			_icon_rects.append(Rect2(size.x - 170.0, 6.0, 162.0, 15.0))
			_icon_rects.append(Rect2(10.0, size.y - 20.0, 152.0, 15.0))
			_icon_rects.append(Rect2(size.x - 158.0, size.y - 20.0, 150.0, 15.0))
			if storm_r < minf(size.x, size.y) * 0.49:
				var sw_pos := c + Vector2(-46, -storm_r + 13)
				draw_string(font, sw_pos, "STORM WALL · 4.48 km", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#96d4dc", 0.85))
				_icon_rects.append(Rect2(sw_pos.x - 2.0, sw_pos.y - 10.0, 118.0, 13.0))

		var home_pos: Vector3 = FirstLightBay.CENTER + Vector3(0.0, 0.0, 30.0)
		var home_px := _world_to_px(home_pos)

		# Active rigging links (drawn from First Light Bay to rigged outposts)
		var rigged_outposts: Dictionary = data.get("rigged_outposts", {})
		var claimed_outposts: Array = data.get("claimed_outposts", [])
		for s in BayOutposts.SITES:
			var sid := str(s["id"])
			var sp: Vector3 = s["pos"]
			var opx := _world_to_px(sp)
			if rigged_outposts.has(sid):
				draw_line(home_px, opx, Color("#54f0c8", 0.90), 2.2)
			elif sid in claimed_outposts:
				draw_line(home_px, opx, Color("#e8b04c", 0.55), 1.4)

		var lm_px := _world_to_px(LanternmouthTerrain.WORLD_CENTER)
		if not rect.grow(-18.0).has_point(lm_px):
			lm_px = Vector2(clampf(lm_px.x, 28.0, size.x - 28.0), clampf(lm_px.y, 32.0, size.y - 26.0))
		var lm_disc := bool(data.get("lm_discovered", false))
		var high_demand_map: Dictionary = data.get("high_demand_hubs", {})

		# Pre-populate ALL visible marker & reticle bounding boxes into `_icon_rects` BEFORE any `_draw_clean_label` call!
		_icon_rects.append(Rect2(home_px - Vector2(12.0, 12.0), Vector2(24.0, 24.0)))
		_icon_rects.append(Rect2(lm_px - Vector2(16.0, 16.0), Vector2(33.0, 32.0)))
		for h_ic in NeighbourHubs.HUBS:
			var hid_ic := str(h_ic["id"])
			var hipx := _world_to_px(h_ic["pos"] as Vector3)
			if not rect.grow(-10.0).has_point(hipx):
				hipx = Vector2(clampf(hipx.x, 14.0, size.x - 14.0), clampf(hipx.y, 24.0, size.y - 20.0))
			var hr := 11.0 if int(high_demand_map.get(hid_ic, 0)) > 0 else 7.5
			_icon_rects.append(Rect2(hipx - Vector2(hr, hr), Vector2(hr * 2.0, hr * 2.0)))
		var atoll_ic_px := _world_to_px(AtollReef.ATOLL_CENTER)
		if rect.grow(-6.0).has_point(atoll_ic_px):
			_icon_rects.append(Rect2(atoll_ic_px - Vector2(9.0, 9.0), Vector2(18.0, 18.0)))
		for s_ic in BayOutposts.SITES:
			var opx_ic := _world_to_px(s_ic["pos"] as Vector3)
			if rect.has_point(opx_ic):
				_icon_rects.append(Rect2(opx_ic - Vector2(5.5, 5.5), Vector2(11.0, 11.0)))
		for fp_ic in data.get("frontier_pois", []):
			if str(fp_ic.get("id", "")) == LanternmouthTerrain.CHUNK_ID:
				continue
			var fpos_ic: Vector3 = fp_ic["pos"]
			var fpx_ic := _world_to_px(fpos_ic)
			var is_hold_ic := bool(fp_ic.get("claimed_hold", false))
			if view_span < 3200.0 and not is_hold_ic and not rect.grow(-6.0).has_point(fpx_ic):
				continue
			if not rect.grow(-8.0).has_point(fpx_ic):
				fpx_ic = Vector2(clampf(fpx_ic.x, 14.0, size.x - 14.0), clampf(fpx_ic.y, 24.0, size.y - 20.0))
			var fr := 11.0 if is_hold_ic else 7.0
			_icon_rects.append(Rect2(fpx_ic - Vector2(fr, fr), Vector2(fr * 2.0, fr * 2.0)))
		if data.has("carrier_pos"):
			var cipx := _world_to_px(data["carrier_pos"] as Vector3)
			if not rect.grow(-12.0).has_point(cipx):
				cipx = Vector2(clampf(cipx.x, 16.0, size.x - 16.0), clampf(cipx.y, 26.0, size.y - 22.0))
			_icon_rects.append(Rect2(cipx - Vector2(10.0, 10.0), Vector2(20.0, 20.0)))
		for ap_ic in data.get("ai_pilots", []):
			var apx_ic := _world_to_px((ap_ic["pos"] as Vector3) if ap_ic is Dictionary else (ap_ic as Vector3))
			if rect.has_point(apx_ic):
				_icon_rects.append(Rect2(apx_ic - Vector2(6.5, 6.5), Vector2(13.0, 13.0)))
		for rp_ic in data.get("raiders", []):
			var rpx_ic := _world_to_px(rp_ic as Vector3)
			if not rect.grow(-10.0).has_point(rpx_ic):
				rpx_ic = Vector2(clampf(rpx_ic.x, 14.0, size.x - 14.0), clampf(rpx_ic.y, 24.0, size.y - 20.0))
			_icon_rects.append(Rect2(rpx_ic - Vector2(10.0, 10.0), Vector2(20.0, 20.0)))
		if data.has("ironhook_pos"):
			var iipx := _world_to_px(data["ironhook_pos"] as Vector3)
			if rect.grow(14.0).has_point(iipx):
				_icon_rects.append(Rect2(iipx - Vector2(14.0, 14.0), Vector2(28.0, 28.0)))
		if data.has("pin_pos"):
			var pin_ic_px := _world_to_px(data["pin_pos"] as Vector3)
			if rect.grow(18.0).has_point(pin_ic_px):
				_icon_rects.append(Rect2(pin_ic_px - Vector2(18.5, 18.5), Vector2(37.0, 37.0)))
		if data.has("player_pos"):
			var pl_ic_px := _world_to_px(data["player_pos"] as Vector3)
			if rect.has_point(pl_ic_px):
				_icon_rects.append(Rect2(pl_ic_px - Vector2(8.5, 8.5), Vector2(17.0, 17.0)))

		# Frontier POIs & Claimed Frontier Holds (drawn BEFORE Lanternmouth Bay so handcrafted emblem sits cleanly on top)
		for fp in data.get("frontier_pois", []):
			if str(fp.get("id", "")) == LanternmouthTerrain.CHUNK_ID:
				continue
			var fpos: Vector3 = fp["pos"]
			var fpx := _world_to_px(fpos)
			var is_hold := bool(fp.get("claimed_hold", false))
			if view_span < 3200.0 and not is_hold and not rect.grow(-6.0).has_point(fpx):
				continue
			if not rect.grow(-8.0).has_point(fpx):
				fpx = Vector2(clampf(fpx.x, 14.0, size.x - 14.0), clampf(fpx.y, 24.0, size.y - 20.0))
			var kind := str(fp.get("kind", "wreck"))
			var is_block := bool(fp.get("raid_blockaded", false))
			var is_raid := bool(fp.get("under_raid", false))
			var has_mast_b := bool(fp.get("mast_built", false))
			var fcol := Color("#54f0c8") if kind == "wreck" else (Color("#e05844") if kind == "haven" else Color("#d8c274"))
			if is_hold:
				fcol = Color("#ff5b47") if (is_raid or is_block) else (Color("#ffe27a") if has_mast_b else Color("#5ce8c8"))
				draw_rect(Rect2(fpx - Vector2(5, 5), Vector2(10, 10)), fcol, true)
				draw_rect(Rect2(fpx - Vector2(5, 5), Vector2(10, 10)), Palette.INK, false, 1.2)
				if is_raid or is_block:
					draw_arc(fpx, 11.0, 0.0, TAU, 16, Color("#ff624c", 0.92), 1.8)
				elif has_mast_b:
					draw_arc(fpx, 9.5, 0.0, TAU, 16, Color("#ffe394", 0.90), 1.6)
			else:
				draw_circle(fpx, 4.5, fcol)
				draw_arc(fpx, 6.5, 0.0, TAU, 14, Color(fcol, 0.7), 1.2)
			var flbl := str(fp.get("label", kind.capitalize()))
			_hit_points.append({"px": fpx, "label": flbl, "pos": fpos})
			var near_lm := fpx.distance_to(lm_px) < 42.0
			if font != null and (is_hold or not near_lm) and view_span >= 3200.0:
				var lx := fpx.x + 12.0 if fpx.x < size.x * 0.62 else fpx.x - float(flbl.length()) * 5.2 - 12.0
				_draw_clean_label(font, Vector2(lx, fpx.y + 3.0), flbl, 9, fcol, is_hold, fpx)

		# Lanternmouth Bay (Western Frontier Harbour, chunk_-6_1): Fog-of-Discovery -> Charted Harbour Emblem!
		var lm_pin_pos := LanternmouthTerrain.local_to_world(LanternmouthTerrain.NARROWS_HARBOUR_LOCAL)
		if not lm_disc:
			# Dashed fog-of-discovery cloud west of the Storm Wall (clickable to pin western expedition!)
			var fog_segs := 16
			for fsi in fog_segs:
				if fsi % 2 == 0:
					var fa0 := TAU * float(fsi) / float(fog_segs)
					var fa1 := TAU * float(fsi + 1) / float(fog_segs)
					draw_line(lm_px + Vector2(cos(fa0), sin(fa0)) * 16.0, lm_px + Vector2(cos(fa1), sin(fa1)) * 16.0, Color("#88a8b4", 0.55), 1.4)
			draw_circle(lm_px, 14.0, Color("#1f3442", 0.45))
			_hit_points.append({"px": lm_px, "label": "Uncharted Headlands", "pos": lm_pin_pos})
			if font != null:
				draw_string(font, lm_px + Vector2(-4, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#9bc4d0", 0.85))
				_draw_clean_label(font, lm_px + Vector2(22, 3), "UNCHARTED HEADLANDS", 9, Color("#8cb4c2", 0.78), true, lm_px)
		else:
			var lm_lit := bool(data.get("lm_beacon_lit", false))
			var lm_claimed := bool(data.get("lm_claimed", false))
			var lm_beaches: Array = data.get("lm_beaches", [])
			var lm_col := Color("#ffe27a") if lm_claimed else Color("#5ce8c8")
			# Mini horseshoe sandstone headland silhouette opening east toward First Light Bay
			var head_pts := PackedVector2Array([
				lm_px + Vector2(9, -7), lm_px + Vector2(-3, -11), lm_px + Vector2(-12, -5),
				lm_px + Vector2(-12, 6), lm_px + Vector2(-3, 11), lm_px + Vector2(9, 7),
				lm_px + Vector2(4, 4), lm_px + Vector2(-4, 5), lm_px + Vector2(-6, 0),
				lm_px + Vector2(-4, -5), lm_px + Vector2(4, -4),
			])
			draw_colored_polygon(head_pts, Color("#b87d48", 0.92))
			draw_polyline(PackedVector2Array([head_pts[0], head_pts[1], head_pts[2], head_pts[3], head_pts[4], head_pts[5]]), lm_col, 1.6)
			draw_circle(lm_px + Vector2(1, 0), 3.6, Color("#2cb89c"))
			# Watchfire Head beacon star (amber glow when relit!)
			var wf_px := lm_px + Vector2(8.5, -6.5)
			draw_circle(wf_px, 3.0 if lm_lit else 2.2, Palette.AMBER_GLOW if lm_lit else Color("#7a8c94"))
			if lm_lit:
				draw_arc(wf_px, 6.2, 0.0, TAU, 12, Color("#ffd166", 0.88), 1.4)
			# Mini beach chart pips (North, West, South)
			var b_offs := {
				"galewatch_strand": Vector2(-3.0, -10.5),
				"saltcreek_strand": Vector2(-11.5, -2.0),
				"cedarstrand_cove": Vector2(-3.0, 10.5),
			}
			for bk in b_offs:
				var b_done := str(bk) in lm_beaches
				draw_circle(lm_px + (b_offs[bk] as Vector2), 2.1, Palette.AMBER_GLOW if b_done else Color("#5e808a"))
			var lm_sub := "★ CLAIMED HARBOUR" if lm_claimed else ("[BEACON LIT]" if lm_lit else "[BEACON DARK]")
			_hit_points.append({"px": lm_px, "label": "Lanternmouth Bay", "pos": lm_pin_pos})
			if font != null:
				_draw_clean_label(font, lm_px + Vector2(22, -2), "LANTERNMOUTH BAY", 10, lm_col, true, lm_px)
				_draw_clean_label(font, lm_px + Vector2(22, 11), lm_sub, 9, Palette.AMBER_GLOW if (lm_claimed or lm_lit) else Color("#8ab0bc"), true, lm_px)

		# Reserve First Light Bay home label slot first so surrounding hub/atoll labels de-collide around it!
		if font != null:
			_draw_clean_label(font, home_px + Vector2(15, 4), "FIRST LIGHT BAY", 11, Color("#ffe394"), true, home_px)

		# 7 Commercial Neighbour Hubs (retired 180s Port Boom -> live stock-curve HIGH DEMAND signals!)
		for h in NeighbourHubs.HUBS:
			var hid := str(h["id"])
			var hd_quote: int = int(high_demand_map.get(hid, 0))
			var is_hd := hd_quote > 0
			var hpos: Vector3 = h["pos"]
			var hpx := _world_to_px(hpos)
			if not rect.grow(-10.0).has_point(hpx):
				hpx = Vector2(clampf(hpx.x, 14.0, size.x - 14.0), clampf(hpx.y, 24.0, size.y - 20.0))
			if is_hd:
				draw_arc(hpx, 10.5, 0.0, TAU, 20, Color("#ffd166", 0.86), 1.8)
			var pts := PackedVector2Array([hpx + Vector2(0, -6), hpx + Vector2(6, 0), hpx + Vector2(0, 6), hpx + Vector2(-6, 0)])
			draw_colored_polygon(pts, Color("#ffe57f") if is_hd else Palette.BRASS_BRIGHT)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Palette.INK, 1.2)
			var hname := str(h["name"])
			_hit_points.append({"px": hpx, "label": hname, "pos": hpos})
			if font != null:
				var lbl_off := Vector2(13, 3) if is_hd else Vector2(10, 3)
				if hid == "wrens":
					lbl_off = Vector2(12, -10)
				elif hid == "jacks":
					lbl_off = Vector2(12, 14)
				var tag := "%s (%d scrip)" % [hname, hd_quote] if is_hd else hname
				_draw_clean_label(font, hpx + lbl_off, tag, 10, Color("#ffe57f") if is_hd else Palette.PARCHMENT, true, hpx)

		# Low Coral Atoll Reef & Safe Deep Bypass marker (Sprint 06)
		var atoll_px := _world_to_px(AtollReef.ATOLL_CENTER)
		if rect.grow(-6.0).has_point(atoll_px):
			draw_arc(atoll_px, 8.0, 0.0, TAU, 18, Color("#54f0c8", 0.90), 1.8)
			draw_circle(atoll_px, 3.2, Color("#ebd8a7", 0.95))
			_hit_points.append({"px": atoll_px, "label": "Coral Atoll Reef", "pos": AtollReef.LAGOON_ANCHOR})
			if font != null:
				var rc_delay := bool(data.get("reef_missed_delivery", false))
				var at_lbl := "Coral Atoll [WIND DELAY]" if rc_delay else "Coral Atoll Reef"
				_draw_clean_label(font, atoll_px + Vector2(12, 3), at_lbl, 9, Color("#ff9868") if rc_delay else Color("#8cf5e6"), false, atoll_px)

		# 4 Claimable Outpost Sites
		for s in BayOutposts.SITES:
			var sid := str(s["id"])
			var sp: Vector3 = s["pos"]
			var opx := _world_to_px(sp)
			var is_rigged := rigged_outposts.has(sid)
			var is_claimed := sid in claimed_outposts
			var ocol := Color("#54f0c8") if is_rigged else (Color("#f0b848") if is_claimed else Color("#8fa0ad"))
			draw_rect(Rect2(opx - Vector2(4, 4), Vector2(8, 8)), ocol, true)
			draw_rect(Rect2(opx - Vector2(4, 4), Vector2(8, 8)), Palette.INK, false, 1.0)
			_hit_points.append({"px": opx, "label": str(s["name"]), "pos": sp})

		# First Light Bay Home Cove Star
		draw_circle(home_px, 7.5, Color("#ffd166"))
		draw_arc(home_px, 11.5, 0.0, TAU, 20, Color("#54f0c8", 0.9), 1.8)
		_hit_points.append({"px": home_px, "label": "First Light Bay", "pos": home_pos})

		# 310 m CSS Sovereign Dawn Carrier
		if data.has("carrier_pos"):
			var cpos: Vector3 = data["carrier_pos"]
			var cpx := _world_to_px(cpos)
			if not rect.grow(-12.0).has_point(cpx):
				cpx = Vector2(clampf(cpx.x, 16.0, size.x - 16.0), clampf(cpx.y, 26.0, size.y - 22.0))
			var cyaw := float(data.get("carrier_yaw", 0.0))
			var dir := Vector2(sin(cyaw), -cos(cyaw))
			var side := Vector2(-dir.y, dir.x)
			var hull := PackedVector2Array([
				cpx + dir * 10.0,
				cpx + side * 4.5,
				cpx - dir * 10.0,
				cpx - side * 4.5,
			])
			draw_colored_polygon(hull, Color("#dce6f0"))
			draw_polyline(PackedVector2Array([hull[0], hull[1], hull[2], hull[3], hull[0]]), Palette.BRASS_BRIGHT, 1.3)
			var clbl := "CSS Sovereign Dawn (%s)" % ("DOCKED" if str(data.get("dock_state", "patrol")) == "docked" else "AIRBORNE")
			_hit_points.append({"px": cpx, "label": "CSS Sovereign Dawn", "pos": cpos})
			if font != null:
				var clx := cpx.x + 13.0 if cpx.x < size.x * 0.62 else cpx.x - 155.0
				_draw_clean_label(font, Vector2(clx, cpx.y - 4.0), clbl, 10, Color("#dce6f0"), false, cpx)

		# AI Supply Pilots (Sprint 07: wake line + callsign + live stage!)
		for ap_raw in data.get("ai_pilots", []):
			if ap_raw is Dictionary:
				var apd: Dictionary = ap_raw
				var apx := _world_to_px(apd["pos"] as Vector3)
				var dpx := _world_to_px(apd["dest"] as Vector3)
				draw_line(apx, dpx, Color("#f2d074", 0.35), 1.2)
				draw_circle(apx, 4.2, Color("#f2d074"))
				draw_arc(apx, 6.2, 0.0, TAU, 12, Palette.INK, 1.0)
				if font != null:
					_draw_clean_label(font, apx + Vector2(10, -3), str(apd.get("label", "AI")), 9, Color("#ffe394"), false, apx)
			else:
				var apx := _world_to_px(ap_raw as Vector3)
				draw_circle(apx, 3.5, Color("#f2d074"))

		# Corsair Scout / Raid threat pulse
		for rp in data.get("raiders", []):
			var rpx := _world_to_px(rp as Vector3)
			if not rect.grow(-10.0).has_point(rpx):
				rpx = Vector2(clampf(rpx.x, 14.0, size.x - 14.0), clampf(rpx.y, 24.0, size.y - 20.0))
			var tri := PackedVector2Array([rpx + Vector2(0, -6), rpx + Vector2(5.5, 4.5), rpx + Vector2(-5.5, 4.5)])
			draw_colored_polygon(tri, Color("#ef4b3a"))
			draw_arc(rpx, 9.5, 0.0, TAU, 16, Color("#ff6e54", 0.85), 1.4)

		# Sprint D5: Live 195 m Sky-Dreadnought "The Ironhook" marker in Red-Arch Pirate Reef!
		if data.has("ironhook_pos"):
			var ipos: Vector3 = data["ironhook_pos"]
			var ipx := _world_to_px(ipos)
			var ihp := roundi(float(data.get("ironhook_hp", 1.0)) * 100.0)
			var diamond := PackedVector2Array([ipx + Vector2(0, -9), ipx + Vector2(9, 0), ipx + Vector2(0, 9), ipx + Vector2(-9, 0)])
			draw_colored_polygon(diamond, Color("#c93028"))
			draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color("#ffd26a"), 1.6)
			draw_arc(ipx, 14.0, 0.0, TAU, 20, Color("#ff5a44", 0.90), 1.6)
			var ilbl := "THE IRONHOOK (%d%%)" % ihp
			_hit_points.append({"px": ipx, "label": "The Ironhook (195m)", "pos": ipos})
			if font != null:
				_draw_clean_label(font, ipx + Vector2(17, 4), ilbl, 10, Color("#ff8870"), false, ipx)

		# Active Compass Pin Reticle
		if data.has("pin_pos"):
			var ppx := _world_to_px(data["pin_pos"] as Vector3)
			draw_arc(ppx, 14.5, 0.0, TAU, 24, Palette.AMBER_GLOW, 2.0)
			draw_line(ppx + Vector2(-18, 0), ppx + Vector2(-11, 0), Palette.AMBER_GLOW, 1.6)
			draw_line(ppx + Vector2(11, 0), ppx + Vector2(18, 0), Palette.AMBER_GLOW, 1.6)
			draw_line(ppx + Vector2(0, -18), ppx + Vector2(0, -11), Palette.AMBER_GLOW, 1.6)
			draw_line(ppx + Vector2(0, 11), ppx + Vector2(0, 18), Palette.AMBER_GLOW, 1.6)

		# Live Player Chevron
		if data.has("player_pos"):
			var ppos: Vector3 = data["player_pos"]
			var ppx := _world_to_px(ppos)
			var pyaw := float(data.get("player_yaw", 0.0))
			var fwd := Vector2(sin(pyaw), -cos(pyaw))
			var rt := Vector2(-fwd.y, fwd.x)
			var arrow := PackedVector2Array([
				ppx + fwd * 8.5,
				ppx - fwd * 5.0 + rt * 5.2,
				ppx - fwd * 2.5,
				ppx - fwd * 5.0 - rt * 5.2,
			])
			draw_colored_polygon(arrow, Color("#54f0c8"))
			draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Palette.INK, 1.2)


var _canvas: _ChartCanvas
var _bay_summary_lbl: Label
var _outpost_summary_lbl: Label
var _pin_status_lbl: Label
var _zoom_inner_btn: Button
var _zoom_full_btn: Button
var _extra_hub_btns: Array[Button] = []
var _pin_buttons: Array[Button] = []
var _pin_entries: Array[Dictionary] = []
var _plate_ok: StyleBoxFlat
var _plate_off: StyleBoxFlat
var _plate_hover: StyleBoxFlat

func _ready() -> void:
	name = "BayMapPanel"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -520
	offset_right = 520
	offset_top = -292
	offset_bottom = 292
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiCraft.make_panel_style("iron", 14, 12, true))

	_plate_ok = UiCraft.make_plate_style(Color("#25453d", 0.96), Palette.VERDIGRIS, 8, 5, true, false)
	_plate_off = UiCraft.make_plate_style(Color(Palette.IRON_PANEL, 0.94), Palette.BRASS_DIM, 8, 5, false, false)
	_plate_hover = UiCraft.make_plate_style(Color(Palette.WALNUT, 0.99), Palette.BRASS_BRIGHT, 8, 5, false, false)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	add_child(root_v)

	# Header bar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	root_v.add_child(head)
	var title := Label.new()
	title.text = "ARCHIPELAGO CHART  ·  CLICK, WHEEL-ZOOM OR PRESS [1–9] TO PIN"
	title.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	title.add_theme_font_size_override("font_size", 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	_zoom_inner_btn = Button.new()
	_zoom_inner_btn.text = "[Z] Inner 2.2 km"
	_zoom_inner_btn.focus_mode = Control.FOCUS_NONE
	_zoom_inner_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_zoom_inner_btn.add_theme_font_size_override("font_size", 11)
	_zoom_inner_btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	_zoom_inner_btn.add_theme_stylebox_override("normal", _plate_off)
	_zoom_inner_btn.add_theme_stylebox_override("hover", _plate_hover)
	_zoom_inner_btn.pressed.connect(func() -> void: set_zoom_span(INNER_SPAN))
	head.add_child(_zoom_inner_btn)

	_zoom_full_btn = Button.new()
	_zoom_full_btn.text = "Full Frontier 6.0 km"
	_zoom_full_btn.focus_mode = Control.FOCUS_NONE
	_zoom_full_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_zoom_full_btn.add_theme_font_size_override("font_size", 11)
	_zoom_full_btn.add_theme_color_override("font_color", Palette.PARCHMENT)
	_zoom_full_btn.add_theme_stylebox_override("normal", _plate_ok)
	_zoom_full_btn.add_theme_stylebox_override("hover", _plate_hover)
	_zoom_full_btn.pressed.connect(func() -> void: set_zoom_span(WORLD_SPAN))
	head.add_child(_zoom_full_btn)

	var close_b := Button.new()
	close_b.text = "M / Esc · Close"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.add_theme_color_override("font_color", Palette.PARCHMENT)
	close_b.add_theme_stylebox_override("normal", _plate_off)
	close_b.add_theme_stylebox_override("hover", _plate_hover)
	close_b.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close_b)

	# Main split: Chart Canvas (left) + Bay Ledger & Pin Selector (right)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(body)

	_canvas = _ChartCanvas.new()
	_canvas.clip_contents = true
	_canvas.custom_minimum_size = Vector2(620, 448)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.marker_clicked.connect(func(lbl: String, wp: Vector3) -> void: pin_chosen.emit(lbl, wp))
	_canvas.zoom_changed.connect(func(_sp: float) -> void: _sync_zoom_buttons())
	body.add_child(_canvas)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(362, 0)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 5)
	body.add_child(side)

	_bay_summary_lbl = Label.new()
	_bay_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bay_summary_lbl.add_theme_color_override("font_color", Color("#cdeee0"))
	_bay_summary_lbl.add_theme_font_size_override("font_size", 11)
	side.add_child(_bay_summary_lbl)

	_outpost_summary_lbl = Label.new()
	_outpost_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outpost_summary_lbl.add_theme_color_override("font_color", Palette.PARCHMENT_DIM)
	_outpost_summary_lbl.add_theme_font_size_override("font_size", 10)
	side.add_child(_outpost_summary_lbl)

	var sec_lbl := Label.new()
	sec_lbl.text = "COMPASS WAYPOINTS [1–9]"
	sec_lbl.add_theme_color_override("font_color", Palette.BRASS_BRIGHT)
	sec_lbl.add_theme_font_size_override("font_size", 11)
	side.add_child(sec_lbl)

	var pins_scroll := ScrollContainer.new()
	pins_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pins_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pins_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(pins_scroll)
	var pins_box := VBoxContainer.new()
	pins_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pins_box.add_theme_constant_override("separation", 4)
	pins_scroll.add_child(pins_box)

	for i in 9:
		var idx := i
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", Palette.PARCHMENT)
		btn.add_theme_color_override("font_hover_color", Palette.BRASS_BRIGHT)
		btn.add_theme_stylebox_override("normal", _plate_off)
		btn.add_theme_stylebox_override("hover", _plate_hover)
		btn.pressed.connect(func() -> void: trigger_pin_slot(idx))
		pins_box.add_child(btn)
		_pin_buttons.append(btn)

	if NeighbourHubs.HUBS.size() > 5:
		var extra_row := HBoxContainer.new()
		extra_row.add_theme_constant_override("separation", 4)
		pins_box.add_child(extra_row)
		for hi in range(5, NeighbourHubs.HUBS.size()):
			var h_ex: Dictionary = NeighbourHubs.HUBS[hi]
			var eb := Button.new()
			eb.text = str(h_ex["name"]).get_slice(" ", 0) + " " + str(h_ex["name"]).get_slice(" ", 1)
			eb.focus_mode = Control.FOCUS_NONE
			eb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eb.clip_text = true
			eb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			eb.add_theme_font_size_override("font_size", 10)
			eb.add_theme_color_override("font_color", Palette.PARCHMENT)
			eb.add_theme_stylebox_override("normal", _plate_off)
			eb.add_theme_stylebox_override("hover", _plate_hover)
			var h_lbl := str(h_ex["name"])
			var h_pos: Vector3 = h_ex["pos"] as Vector3
			eb.pressed.connect(func() -> void: pin_chosen.emit(h_lbl, h_pos))
			extra_row.add_child(eb)
			_extra_hub_btns.append(eb)

	_pin_status_lbl = Label.new()
	_pin_status_lbl.add_theme_color_override("font_color", Palette.AMBER_GLOW)
	_pin_status_lbl.add_theme_font_size_override("font_size", 11)
	root_v.add_child(_pin_status_lbl)
	hide()

func set_zoom_span(span_m: float) -> void:
	if _canvas == null:
		return
	_canvas.view_span = clampf(span_m, MIN_ZOOM_SPAN, MAX_ZOOM_SPAN)
	_canvas.queue_redraw()
	_sync_zoom_buttons()

func toggle_zoom_preset() -> float:
	if _canvas == null:
		return WORLD_SPAN
	var next_sp := WORLD_SPAN if _canvas.view_span <= 3400.0 else INNER_SPAN
	set_zoom_span(next_sp)
	return next_sp

func get_zoom_span() -> float:
	return _canvas.view_span if _canvas != null else WORLD_SPAN

func _sync_zoom_buttons() -> void:
	if _canvas == null or _zoom_inner_btn == null or _zoom_full_btn == null:
		return
	var is_inner := _canvas.view_span <= 3400.0
	_zoom_inner_btn.add_theme_stylebox_override("normal", _plate_ok if is_inner else _plate_off)
	_zoom_full_btn.add_theme_stylebox_override("normal", _plate_ok if not is_inner else _plate_off)

func trigger_pin_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= _pin_entries.size():
		return false
	var e: Dictionary = _pin_entries[slot_idx]
	pin_chosen.emit(str(e["label"]), e["pos"] as Vector3)
	return true

func sync_from(save, bay_builder, logistics, visitors, outposts, carrier, sky_harbour, fleet, raids, frontier_content, player_pos: Vector3, player_yaw: float, pin_name: String, pin_pos: Vector3, fortress = null, clock := 0.0) -> void:
	if save == null:
		return
	var rigged_map := {}
	if logistics != null:
		for l in logistics.links:
			for k in ["from_id", "to_id"]:
				var eid := str(l.get(k, ""))
				if eid.begins_with("outpost:"):
					rigged_map[eid.trim_prefix("outpost:")] = true
				elif eid.begins_with("outpost_"):
					rigged_map[eid] = true

	var fpois: Array[Dictionary] = []
	var seen_fids: Dictionary = {}
	var raid_fcid: String = str(raids.target_frontier_cid) if (raids != null and str(raids.state) in ["warning", "raid"]) else ""
	var frontier_hold_lines: Array[String] = []
	var priority_hold := {}
	if save.frontier_claims is Array:
		var fsets: Dictionary = (save.frontier_state as Dictionary).get("settlements", {}) if save.frontier_state is Dictionary else {}
		for raw_fcid in save.frontier_claims:
			var fcid := str(raw_fcid)
			var fspec := BayEngineering.build_frontier_site_spec(fcid)
			if fspec.is_empty():
				continue
			var rec_f: Dictionary = fsets.get(fcid, {}) as Dictionary
			var lvl_f := clampi(int(rec_f.get("level", 0)), 0, 3)
			var mast_f := bool(rec_f.get("mast_built", false))
			var block_f := bool(rec_f.get("raid_blockaded", false))
			var under_r := (raid_fcid == fcid)
			var badges := ""
			if mast_f:
				badges += " [MAST]"
			if under_r:
				badges += " [RAID!]"
			elif block_f:
				badges += " [BLOCKADED]"
			var is_lm_hold := (fcid == LanternmouthTerrain.CHUNK_ID)
			var hold_short := "Lanternmouth Bay" if is_lm_hold else str(fspec.get("short", fcid))
			var hold_lbl := "%s Lv%d%s" % [hold_short, lvl_f, badges]
			var entry := {
				"id": fcid,
				"kind": "outpost",
				"claimed_hold": true,
				"level": lvl_f,
				"mast_built": mast_f,
				"raid_blockaded": block_f,
				"under_raid": under_r,
				"label": hold_lbl,
				"pos": fspec["dock_pos"] as Vector3,
			}
			fpois.append(entry)
			seen_fids[fcid] = true
			frontier_hold_lines.append(hold_lbl)
			if priority_hold.is_empty() or under_r or (block_f and not bool(priority_hold.get("under_raid", false))):
				priority_hold = entry
	var lm_st := LanternmouthController.ensure_state(save)
	var lm_disc := bool(lm_st.get("discovered", false))
	var lm_claimed: bool = LanternmouthTerrain.CHUNK_ID in save.frontier_claims
	if frontier_content != null and frontier_content.get("_pois") is Dictionary:
		for cid in frontier_content._pois:
			if seen_fids.has(str(cid)) or str(cid) == LanternmouthTerrain.CHUNK_ID:
				continue
			var p: Dictionary = frontier_content._pois[cid]
			if p.has("pos"):
				var kind := str(p.get("kind", "wreck"))
				fpois.append({
					"id": str(cid),
					"kind": kind,
					"label": "Frontier %s" % kind.capitalize(),
					"pos": p["pos"] as Vector3,
				})

	var ai_pos: Array = []
	if fleet != null:
		for ap in fleet.ai_pilots:
			var rt_ap: Dictionary = ap.get("save_ref", {})
			var n: Node3D = ap.get("node")
			var p3: Vector3 = n.position if (n != null and is_instance_valid(n)) else fleet._sample_route_pos(rt_ap)
			var cid_ap := str(ap.get("craft_id", "albatross"))
			var sp_ap: Dictionary = fleet.spec_for(cid_ap)
			var st_ap := str(rt_ap.get("stage", "outbound"))
			var p_nm: String = str(fleet.resident_name_for(save, str(rt_ap.get("pilot_id", ""))))
			var target_pt: Vector3 = FirstLightBay.CENTER if st_ap == "returning" else (ap.get("dest", p3) as Vector3)
			ai_pos.append({
				"pos": p3,
				"dest": target_pt,
				"label": "%s (%s) · %s" % [str(sp_ap.get("name", cid_ap)), p_nm, st_ap.to_upper()],
			})

	var raider_pos: Array[Vector3] = []
	if raids != null:
		if raids.state == "warning" and raids._scout_node != null and raids._scout_node.visible:
			raider_pos.append(raids._scout_node.position)
		for r in raids.raiders:
			if r.has("pos"):
				raider_pos.append(r["pos"] as Vector3)

	var high_demand_hubs: Dictionary = {}
	for h in NeighbourHubs.HUBS:
		var hid := str(h["id"])
		var hs: Dictionary = NeighbourHubs.ensure_hub_state(save, hid, -1.0)
		var pos := int(hs.get("stock_pos", NeighbourHubs._hub_init_stock_pos(hid))) + int(hs.get("inbound_committed", 0))
		var tgt := NeighbourHubs._hub_target_stock(hid)
		if pos < tgt and int(hs.get("open_orders", 0)) > 0:
			var base_p := int((h["trade"] as Dictionary)["scrip"])
			high_demand_hubs[hid] = NeighbourHubs.stock_curve_price(base_p, tgt, pos)
	_canvas.data = {
		"player_pos": player_pos,
		"player_yaw": player_yaw,
		"pin_pos": pin_pos,
		"boom_hub_id": "",
		"high_demand_hubs": high_demand_hubs,
		"reef_missed_delivery": bool((save.reef_circuit as Dictionary).get("missed_delivery", false)),
		"claimed_outposts": save.claimed_outposts,
		"rigged_outposts": rigged_map,
		"carrier_pos": carrier.pos if carrier != null else Vector3(0, 260, -1400),
		"carrier_yaw": carrier.yaw if carrier != null else 0.0,
		"dock_state": sky_harbour.dock_state if sky_harbour != null else "patrol",
		"ai_pilots": ai_pos,
		"raiders": raider_pos,
		"frontier_pois": fpois,
		"lm_discovered": lm_disc,
		"lm_beacon_lit": bool(lm_st.get("beacon_lit", false)),
		"lm_beaches": (lm_st.get("beaches_charted", []) as Array).duplicate(),
		"lm_claimed": lm_claimed,
	}
	if fortress != null and bool(fortress.boss_alive) and not save.peaceful_harbour:
		_canvas.data["ironhook_pos"] = fortress.boss_pos
		_canvas.data["ironhook_hp"] = fortress.boss_hp_fraction()
	_canvas.queue_redraw()

	var placed_n: int = bay_builder.placed.size() if bay_builder != null else 0
	var log_sum: Dictionary = logistics.hud_summary() if logistics != null else {"total": 0, "active": 0, "idle": 0}
	var links_n: int = logistics.links.size() if logistics != null else int(log_sum.get("total", 0))
	var berths: int = visitors.max_berths(bay_builder) if visitors != null else 0
	var raid_lbl := "PEACEFUL" if save.peaceful_harbour else (str(raids.state).to_upper() if raids != null else "CALM")
	_bay_summary_lbl.text = "%s  ·  Scrip %d (Trade %d)\nStructures: %d  ·  Lines: %d (%d live)  ·  Crew: %d/%d  ·  %s\nStock: Dw %d · Pl %d · Sc %d · Rp %d · Br %d · Ft %d · Silk %d · Ore %d" % [
		BayVisitors.harbour_display_tier_label(save, bay_builder), save.scrip, save.trade_income,
		placed_n, links_n, int(log_sum.get("active", 0)),
		save.residents.size(), berths, raid_lbl,
		int(save.resources.get("driftwood", 0)), int(save.resources.get("planks", 0)),
		int(save.resources.get("scrap", 0)), int(save.resources.get("rope", 0)),
		int(save.resources.get("brass", 0)), int(save.resources.get("fittings", 0)),
		int(save.resources.get("caldera_silk", 0)), int(save.resources.get("volcanic_ore", 0)),
	]

	var op_lines: Array[String] = []
	var target_outpost: Dictionary = BayOutposts.SITES[0]
	for s in BayOutposts.SITES:
		var sid := str(s["id"])
		var st := "RIGGED" if rigged_map.has(sid) else ("CLAIMED" if sid in save.claimed_outposts else "OPEN")
		if st == "OPEN" and target_outpost == BayOutposts.SITES[0] and str(BayOutposts.SITES[0]["id"]) in save.claimed_outposts:
			target_outpost = s
		op_lines.append("%s [%s]" % [str(s["name"]).get_slice(" ", 0) + " " + str(s["name"]).get_slice(" ", 1), st])
	var fr_hold_note := ("\nFrontier Holds (%d): %s" % [frontier_hold_lines.size(), " · ".join(frontier_hold_lines)]) if not frontier_hold_lines.is_empty() else ""
	var lm_line := "\n" + LanternmouthController.map_summary_line(save)
	_outpost_summary_lbl.text = "Outposts (%d/4): %s%s%s" % [save.claimed_outposts.size(), " · ".join(op_lines), fr_hold_note, lm_line]

	var fr_open: bool = (save.civic_state is Dictionary) and bool((save.civic_state as Dictionary).get("frontier_unlocked", false))
	var frontier_pin_lbl := "Storm Wall Frontier (OPEN ✓)" if fr_open else "Storm Wall Frontier (LOCKED · [J] Ambition)"
	var frontier_pin_pos := Vector3(0.0, 24.0, -4850.0)
	if not priority_hold.is_empty():
		frontier_pin_lbl = str(priority_hold["label"])
		frontier_pin_pos = priority_hold["pos"] as Vector3
	elif lm_disc:
		frontier_pin_lbl = "Lanternmouth Bay"
		frontier_pin_pos = LanternmouthTerrain.local_to_world(LanternmouthTerrain.NARROWS_HARBOUR_LOCAL)
	elif not fpois.is_empty():
		frontier_pin_lbl = str(fpois[0]["label"]) + ("" if fr_open else " [LOCKED]")
		frontier_pin_pos = fpois[0]["pos"] as Vector3

	_pin_entries = [
		{"label": "First Light Bay", "pos": FirstLightBay.CENTER + Vector3(0.0, 0.0, 30.0)},
		{"label": str(NeighbourHubs.HUBS[0]["name"]), "pos": NeighbourHubs.HUBS[0]["pos"] as Vector3},
		{"label": str(NeighbourHubs.HUBS[1]["name"]), "pos": NeighbourHubs.HUBS[1]["pos"] as Vector3},
		{"label": str(NeighbourHubs.HUBS[2]["name"]), "pos": NeighbourHubs.HUBS[2]["pos"] as Vector3},
		{"label": str(NeighbourHubs.HUBS[3]["name"]), "pos": NeighbourHubs.HUBS[3]["pos"] as Vector3},
		{"label": str(NeighbourHubs.HUBS[4]["name"]), "pos": NeighbourHubs.HUBS[4]["pos"] as Vector3},
		{"label": str(target_outpost["name"]), "pos": target_outpost["pos"] as Vector3},
		{"label": "CSS Sovereign Dawn", "pos": carrier.pos if carrier != null else Vector3(0, 260, -1400)},
		{"label": frontier_pin_lbl, "pos": frontier_pin_pos},
	]
	for i in _pin_buttons.size():
		var e: Dictionary = _pin_entries[i]
		var lbl := str(e["label"])
		var d_m := roundi(Vector2((e["pos"] as Vector3).x - player_pos.x, (e["pos"] as Vector3).z - player_pos.z).length())
		var is_sel := (lbl == pin_name)
		var b_mark := ""
		if i >= 1 and i <= 5:
			var hid_btn := str(NeighbourHubs.HUBS[i - 1]["id"])
			if high_demand_hubs.has(hid_btn):
				b_mark = "  [HIGH %d scrip]" % int(high_demand_hubs[hid_btn])
		_pin_buttons[i].text = "[%d] %s (%d m)%s%s" % [i + 1, lbl, d_m, b_mark, "  ★" if is_sel else ""]
		_pin_buttons[i].add_theme_stylebox_override("normal", _plate_ok if is_sel else _plate_off)
	for ei in _extra_hub_btns.size():
		var h_ex2: Dictionary = NeighbourHubs.HUBS[5 + ei]
		var elbl := str(h_ex2["name"])
		var ed_m := roundi(Vector2((h_ex2["pos"] as Vector3).x - player_pos.x, (h_ex2["pos"] as Vector3).z - player_pos.z).length())
		var esel := (elbl == pin_name)
		_extra_hub_btns[ei].text = "%s (%d m)%s" % [elbl.get_slice(" ", 0) + " " + elbl.get_slice(" ", 1), ed_m, " ★" if esel else ""]
		_extra_hub_btns[ei].add_theme_stylebox_override("normal", _plate_ok if esel else _plate_off)
	_sync_zoom_buttons()

	var pin_dist := roundi(Vector2(pin_pos.x - player_pos.x, pin_pos.z - player_pos.z).length())
	var hd_names: Array[String] = []
	for h in NeighbourHubs.HUBS:
		if high_demand_hubs.has(str(h["id"])):
			hd_names.append("%s %d scrip" % [str(h["name"]).get_slice(" ", 0), int(high_demand_hubs[str(h["id"])])])
	var market_status := ("High Demand: " + ", ".join(hd_names)) if not hd_names.is_empty() else "Stock-Curve Market: Balanced"
	var reef_note := "  ·  Reef Crossing: WIND DELAY (Skiff relief!)" if bool((save.reef_circuit as Dictionary).get("missed_delivery", false)) else ""
	_pin_status_lbl.text = "Pinned: %s (%d m)  ·  %s%s" % [
		pin_name, pin_dist, market_status, reef_note,
	]
