"""Mechanical Archipelago · Sprint MA-5 Studio Ghibli bevelled Passenger Skycar GLBs
with normalized [0.02, 0.98] per-polygon UVs and true axle-pivoted rotating sub-meshes (Rotor_*):
  1. skycar_anchor_tower.glb      (8.4 m tapered iron/brass lattice tower, stone plinth & Rotor_Sheave)
  2. skycar_drive_station.glb     (5.4 m bullwheel skycar terminal, ticket arch, boarding apron & Rotor_Bullwheel)
  3. skycar_boarding_platform.glb (5.0 m timber waiting deck, peach/mint awning, benches & warm lanterns)
  4. skycar_passenger_cabin.glb   (Glazed mint/brass 4-seat aerial gondola cabin, interior lantern & Rotor_Pulley)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/mechanical-archipelago/build_ma5.py
"""
import math
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/kit"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgb, rough=0.80, metal=0.0, emit=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if emit > 0.0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emit
    return mat


TIMBER = make_mat("Timber", (0.56, 0.41, 0.28), 0.78, 0.0)
TIMBER_DK = make_mat("TimberDark", (0.34, 0.24, 0.17), 0.86, 0.0)
STONE = make_mat("BasaltStone", (0.36, 0.38, 0.40), 0.88, 0.04)
STONE_LT = make_mat("MortarStone", (0.52, 0.51, 0.47), 0.86, 0.02)
IRON = make_mat("Iron", (0.23, 0.27, 0.31), 0.54, 0.48)
SOOT = make_mat("SootIron", (0.15, 0.17, 0.19), 0.62, 0.42)
BRASS = make_mat("Brass", (0.79, 0.56, 0.22), 0.32, 0.74)
COPPER = make_mat("Copper", (0.68, 0.35, 0.19), 0.44, 0.52)
ROOF = make_mat("Roof", (0.74, 0.31, 0.22), 0.82, 0.0)
ROPE = make_mat("RopeHemp", (0.64, 0.51, 0.32), 0.90, 0.0)
MINT = make_mat("MintTrim", (0.28, 0.66, 0.58), 0.68, 0.06)
PEACH = make_mat("PeachCanvas", (0.91, 0.74, 0.56), 0.82, 0.0)
GLASS = make_mat("CabinGlass", (0.66, 0.86, 0.88), 0.18, 0.12)
GLOW = make_mat("Glow", (1.0, 0.78, 0.32), 0.26, 0.0, 2.4)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(parts, name, size, loc, mat, rot=(0.0, 0.0, 0.0), bevel=0.020):
    x, y, z = loc
    w, h, d = size
    rx, ry, rz = rot
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler = (rx, -rz, ry)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel, min(size) * 0.18)
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier="Bevel")
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def add_cyl(parts, name, r, h, loc, mat, rot=(0.0, 0.0, 0.0), verts=14):
    x, y, z = loc
    rx, ry, rz = rot
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = (rx, -rz, ry)
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def add_beam_between(parts, name, p0, p1, thick, mat, bevel=0.012):
    dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 1e-4:
        return None
    mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(mid[0], -mid[2], mid[1]))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (thick, thick, length)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bdir = Vector((dx, -dz, dy)).normalized()
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0.0, 0.0, 1.0)).rotation_difference(bdir)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel, thick * 0.18)
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier="Bevel")
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def join_group(parts, group_name, pivot_godot=(0.0, 0.0, 0.0)):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = group_name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    px, py, pz = pivot_godot
    bl_piv = Vector((px, -pz, py))
    for v in obj.data.vertices:
        v.co -= bl_piv
    obj.location = bl_piv
    obj.data.update()
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax = 0 if (abs(n.x) >= abs(n.y) and abs(n.x) >= abs(n.z)) else (1 if abs(n.y) >= abs(n.z) else 2)
        raw = []
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            u, v = (co.y, co.z) if ax == 0 else ((co.x, co.z) if ax == 1 else (co.x, co.y))
            raw.append((li, u, v))
        us = [r[1] for r in raw]
        vs = [r[2] for r in raw]
        umin, umax = min(us), max(us)
        vmin, vmax = min(vs), max(vs)
        du = max(1e-4, umax - umin)
        dv = max(1e-4, vmax - vmin)
        for li, u, v in raw:
            uv_layer[li].uv = (0.02 + 0.96 * ((u - umin) / du), 0.02 + 0.96 * ((v - vmin) / dv))
    for poly in mesh.polygons:
        poly.use_smooth = False
    return obj


def export_glb(filename, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    out_path = OUT / filename
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_apply=False,
    )
    tris = sum(len(o.data.polygons) for o in objs)
    print(f"EXPORTED {out_path.name:30s} | objs={len(objs)} | polys={tris:5d} | {out_path.stat().st_size // 1024:4d} KB")


def build_skycar_anchor_tower():
    """8.4 m tapered iron/brass lattice aerial cableway tower with stone plinth & overhead Rotor_Sheave."""
    clear_scene()
    body = []
    # Stone plinth with deep seating skirt
    add_box(body, "Plinth", (2.6, 0.95, 2.6), (0.0, 0.28, 0.0), STONE, bevel=0.04)
    add_box(body, "CapStone", (2.3, 0.24, 2.3), (0.0, 0.86, 0.0), STONE_LT, bevel=0.03)
    # 4 tapered iron corner legs from y=0.92 up to y=7.65
    bot_r, top_r = 0.92, 0.42
    for sx in (-1, 1):
        for sz in (-1, 1):
            p0 = (sx * bot_r, 0.90, sz * bot_r)
            p1 = (sx * top_r, 7.65, sz * top_r)
            add_beam_between(body, f"Leg_{sx}_{sz}", p0, p1, 0.14, SOOT)
            add_box(body, f"Foot_{sx}_{sz}", (0.34, 0.18, 0.34), (sx * bot_r, 1.02, sz * bot_r), IRON)
    # Horizontal & X-bracing bays
    levels = [1.0, 2.7, 4.4, 6.1, 7.55]
    for bi in range(len(levels) - 1):
        y0, y1 = levels[bi], levels[bi + 1]
        t0 = (y0 - 0.90) / (7.65 - 0.90)
        t1 = (y1 - 0.90) / (7.65 - 0.90)
        r0 = bot_r + (top_r - bot_r) * t0
        r1 = bot_r + (top_r - bot_r) * t1
        for sz in (-1, 1):
            add_beam_between(body, f"HBarZ_{bi}_{sz}", (-r1, y1, sz * r1), (r1, y1, sz * r1), 0.08, IRON)
            add_beam_between(body, f"XBrZ1_{bi}_{sz}", (-r0, y0, sz * r0), (r1, y1, sz * r1), 0.06, IRON)
            add_beam_between(body, f"XBrZ2_{bi}_{sz}", (r0, y0, sz * r0), (-r1, y1, sz * r1), 0.06, IRON)
        for sx in (-1, 1):
            add_beam_between(body, f"HBarX_{bi}_{sx}", (sx * r1, y1, -r1), (sx * r1, y1, r1), 0.08, IRON)
            add_beam_between(body, f"XBrX1_{bi}_{sx}", (sx * r0, y0, -r0), (sx * r1, y1, r1), 0.06, IRON)
    # Wide twin-track overhead cross-arm beam & maintenance catwalk at y=7.65
    add_box(body, "CrossArm", (3.8, 0.28, 0.72), (0.0, 7.65, 0.0), SOOT, bevel=0.02)
    add_box(body, "MintBand", (3.6, 0.14, 0.76), (0.0, 7.82, 0.0), MINT, bevel=0.015)
    for sx in (-1.45, 1.45):
        add_beam_between(body, f"Knee_{sx}", (sx * 0.45, 6.2, 0.0), (sx * 1.42, 7.55, 0.0), 0.09, IRON)
        add_box(body, f"Saddle_{sx}", (0.36, 0.22, 0.92), (sx, 7.98, 0.0), BRASS, bevel=0.02)
        # Warm safety marker lantern on each cross-arm tip
        add_cyl(body, f"LampBody_{sx}", 0.13, 0.24, (sx * 1.22, 7.36, 0.0), GLOW, verts=10)
        add_cyl(body, f"LampCap_{sx}", 0.18, 0.07, (sx * 1.22, 7.50, 0.0), COPPER, verts=10)
    # Brass inspection pinnacle & lightning rod
    add_cyl(body, "Spire", 0.06, 0.95, (0.0, 8.28, 0.0), BRASS, verts=10)
    add_cyl(body, "Finial", 0.14, 0.18, (0.0, 8.75, 0.0), COPPER, verts=12)

    # Axle-pivoted twin carrier sheave wheels (Rotor_Sheave at y=7.45)
    sheave = []
    add_cyl(sheave, "SheaveAxle", 0.07, 3.25, (0.0, 7.45, 0.0), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    for sx in (-1.45, 1.45):
        add_cyl(sheave, f"WheelRim_{sx}", 0.36, 0.14, (sx, 7.45, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
        add_cyl(sheave, f"WheelHub_{sx}", 0.14, 0.22, (sx, 7.45, 0.0), COPPER, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
        for sp in range(4):
            a = sp * math.pi * 0.25
            add_box(sheave, f"Spoke_{sx}_{sp}", (0.08, 0.64, 0.06), (sx, 7.45, 0.0), SOOT, rot=(a, 0.0, 0.0), bevel=0.006)

    obj_body = join_group(body, "TowerBody", (0.0, 0.0, 0.0))
    obj_sheave = join_group(sheave, "Rotor_Sheave", (0.0, 7.45, 0.0))
    export_glb("skycar_anchor_tower.glb", [obj_body, obj_sheave])


def build_skycar_drive_station():
    """5.4 m bullwheel passenger skycar terminal with boarding deck, peach roof, ticket booth & Rotor_Bullwheel."""
    clear_scene()
    body = []
    # Solid stone plinth + timber passenger boarding deck (walkable_top_y = 0.42)
    add_box(body, "StoneBase", (5.2, 0.58, 4.6), (0.0, 0.08, 0.0), STONE, bevel=0.03)
    add_box(body, "TimberDeck", (4.9, 0.16, 4.3), (0.0, 0.36, 0.0), TIMBER, bevel=0.02)
    add_box(body, "SafetyCurb", (4.95, 0.08, 0.24), (0.0, 0.46, 2.04), MINT, bevel=0.01)
    # 6 stout corner/mid structural columns carrying the overhead bullwheel truss
    for sx in (-2.15, 0.0, 2.15):
        for sz in (-1.85, 1.85):
            if sx == 0.0 and sz > 0:
                continue  # keep front passenger entrance wide open!
            add_box(body, f"Col_{sx}_{sz}", (0.26, 3.85, 0.26), (sx, 2.34, sz), TIMBER_DK, bevel=0.018)
            add_box(body, f"ColShoe_{sx}_{sz}", (0.36, 0.22, 0.36), (sx, 0.52, sz), IRON)
    # Ticket & Operator Booth at rear-left corner (-1.35, -0.95)
    add_box(body, "BoothWall", (1.85, 2.25, 1.65), (-1.25, 1.55, -0.95), TIMBER, bevel=0.02)
    add_box(body, "BoothTrim", (1.92, 0.22, 1.72), (-1.25, 2.66, -0.95), MINT, bevel=0.015)
    add_box(body, "TicketWin", (0.92, 0.72, 0.14), (-1.25, 1.78, -0.10), GLOW, bevel=0.01)
    add_box(body, "TicketCounter", (1.15, 0.10, 0.36), (-1.25, 1.38, -0.02), BRASS, bevel=0.01)
    # Drive gearbox & vertical bevel housing on west shaft side (-2.05, 0.95)
    add_box(body, "DriveGearbox", (0.92, 1.15, 1.12), (-1.85, 0.98, 0.55), SOOT, bevel=0.025)
    add_cyl(body, "ShaftHubW", 0.22, 0.55, (-2.38, 0.95, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(body, "BeltHubN", 0.24, 0.32, (0.0, 1.15, -2.02), COPPER, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    add_cyl(body, "DriveShaftVert", 0.12, 3.35, (0.0, 2.55, -0.55), IRON, verts=12)
    # Overhead steel gantry frame & gabled peach/terracotta awning roof
    add_box(body, "EaveBeamF", (4.8, 0.26, 0.28), (0.0, 4.18, 1.85), SOOT, bevel=0.018)
    add_box(body, "EaveBeamB", (4.8, 0.26, 0.28), (0.0, 4.18, -1.85), SOOT, bevel=0.018)
    for sx in (-2.15, 2.15):
        add_box(body, f"SideBeam_{sx}", (0.28, 0.26, 4.0), (sx, 4.18, 0.0), SOOT, bevel=0.018)
    add_box(body, "RoofSlopeL", (5.55, 0.16, 2.55), (0.0, 4.78, -1.05), ROOF, rot=(-0.30, 0.0, 0.0), bevel=0.02)
    add_box(body, "RoofSlopeR", (5.55, 0.16, 2.55), (0.0, 4.78, 1.05), PEACH, rot=(0.30, 0.0, 0.0), bevel=0.02)
    add_box(body, "RoofRidge", (5.65, 0.24, 0.32), (0.0, 5.18, 0.0), COPPER, bevel=0.02)
    # Warm brass station entrance lanterns
    for sx in (-1.95, 1.95):
        add_cyl(body, f"Lantern_{sx}", 0.15, 0.32, (sx, 3.65, 1.92), GLOW, verts=10)
        add_cyl(body, f"LanternTop_{sx}", 0.22, 0.08, (sx, 3.84, 1.92), BRASS, verts=10)
    # Brass turnstile arch at south pedestrian entry
    add_box(body, "ArchL", (0.14, 1.15, 0.14), (-0.75, 0.98, 1.92), BRASS)
    add_box(body, "ArchR", (0.14, 1.15, 0.14), (0.75, 0.98, 1.92), BRASS)
    add_box(body, "TurnstileBar", (1.42, 0.08, 0.08), (0.0, 1.02, 1.92), COPPER)

    # Horizontal spinning brass Bullwheel (Rotor_Bullwheel pivoting around Y at (0.0, 4.25, -0.55))
    wheel = []
    cy, cz = 4.25, -0.55
    add_cyl(wheel, "BullHub", 0.34, 0.32, (0.0, cy, cz), COPPER, verts=16)
    # Outer spoked ring approximated with 16 bevelled rim segments + 8 spokes (radius 1.45 m matches tower sheave gauge!)
    r_bul = 1.45
    for si in range(16):
        a0 = si * (2.0 * math.pi / 16.0)
        a1 = (si + 1) * (2.0 * math.pi / 16.0)
        p0 = (math.cos(a0) * r_bul, cy, cz + math.sin(a0) * r_bul)
        p1 = (math.cos(a1) * r_bul, cy, cz + math.sin(a1) * r_bul)
        add_beam_between(wheel, f"Rim_{si}", p0, p1, 0.15, BRASS, bevel=0.01)
    for sp in range(8):
        a = sp * (math.pi * 0.25)
        add_beam_between(wheel, f"Spk_{sp}", (0.0, cy, cz), (math.cos(a) * r_bul, cy, cz + math.sin(a) * r_bul), 0.10, IRON, bevel=0.008)

    obj_body = join_group(body, "DriveStationBody", (0.0, 0.0, 0.0))
    obj_wheel = join_group(wheel, "Rotor_Bullwheel", (0.0, cy, cz))
    export_glb("skycar_drive_station.glb", [obj_body, obj_wheel])


def build_skycar_boarding_platform():
    """5.0 m timber-and-mint passenger waiting deck with peach striped awning, benches, handrails & lanterns."""
    clear_scene()
    body = []
    # Stone/timber foundation pilings + walkable passenger waiting deck (top y = 0.42)
    add_box(body, "StoneFoot", (4.8, 0.56, 4.1), (0.0, 0.08, 0.0), STONE, bevel=0.03)
    add_box(body, "DeckPlanks", (4.65, 0.16, 3.95), (0.0, 0.36, 0.0), TIMBER, bevel=0.02)
    add_box(body, "MintEdgeN", (4.65, 0.08, 0.18), (0.0, 0.45, -1.90), MINT, bevel=0.01)
    add_box(body, "MintEdgeS", (4.65, 0.08, 0.18), (0.0, 0.45, 1.90), MINT, bevel=0.01)
    # 4 canopy posts + decorative brackets
    for sx in (-1.95, 1.95):
        for sz in (-1.55, 1.55):
            add_box(body, f"Post_{sx}_{sz}", (0.18, 2.85, 0.18), (sx, 1.84, sz), TIMBER_DK, bevel=0.015)
            add_box(body, f"PostCap_{sx}_{sz}", (0.24, 0.12, 0.24), (sx, 3.22, sz), BRASS)
    # Striped peach & mint passenger shelter canopy
    for si in range(5):
        cx = -1.92 + si * 0.96
        mat_s = PEACH if si % 2 == 0 else MINT
        add_box(body, f"Awning_{si}", (0.94, 0.12, 3.75), (cx, 3.38, 0.0), mat_s, rot=(0.12, 0.0, 0.0), bevel=0.014)
    add_box(body, "FasciaF", (4.82, 0.24, 0.12), (0.0, 3.16, 1.84), COPPER, bevel=0.01)
    add_box(body, "FasciaB", (4.82, 0.24, 0.12), (0.0, 3.56, -1.84), COPPER, bevel=0.01)
    # Side brass handrails (leaving north & south boarding flows completely open!)
    for sx in (-2.18, 2.18):
        add_box(body, f"RailTop_{sx}", (0.08, 0.08, 3.45), (sx, 1.32, 0.0), BRASS)
        add_box(body, f"RailMid_{sx}", (0.06, 0.06, 3.45), (sx, 0.92, 0.0), IRON)
        for rz in (-1.2, 0.0, 1.2):
            add_box(body, f"Bal_{sx}_{rz}", (0.08, 0.88, 0.08), (sx, 0.88, rz), IRON)
    # Two carved timber waiting benches + timetable notice board
    for sx in (-1.35, 1.35):
        add_box(body, f"BenchSeat_{sx}", (0.58, 0.10, 1.65), (sx, 0.86, 0.0), TIMBER, bevel=0.012)
        add_box(body, f"BenchBack_{sx}", (0.08, 0.45, 1.65), (sx * 1.18, 1.14, 0.0), TIMBER_DK, bevel=0.01)
        for lz in (-0.65, 0.65):
            add_box(body, f"BenchLeg_{sx}_{lz}", (0.48, 0.42, 0.10), (sx, 0.64, lz), SOOT)
    # Warm hanging boarding lanterns & brass station bell
    for sx in (-1.05, 1.05):
        add_cyl(body, f"PlatLamp_{sx}", 0.14, 0.28, (sx, 2.86, 1.35), GLOW, verts=10)
        add_cyl(body, f"PlatCap_{sx}", 0.20, 0.07, (sx, 3.04, 1.35), BRASS, verts=10)
    add_cyl(body, "StationBell", 0.16, 0.22, (1.72, 2.35, 1.55), BRASS, verts=12)

    obj_body = join_group(body, "BoardingPlatformBody", (0.0, 0.0, 0.0))
    export_glb("skycar_boarding_platform.glb", [obj_body])


def build_skycar_passenger_cabin():
    """Glazed Studio Ghibli mint/peach/brass 4-seat aerial gondola cabin with warm lantern & Rotor_Pulley.
    Origin (0, 0, 0) sits at cabin floor center; overhead carrier pulley sits at y = 2.65."""
    clear_scene()
    body = []
    # Lower riveted hull tub (mint & brass waist, timber floor)
    add_box(body, "CabinFloor", (1.95, 0.16, 2.75), (0.0, 0.08, 0.0), TIMBER, bevel=0.02)
    add_box(body, "LowerSkirt", (2.06, 0.72, 2.88), (0.0, 0.48, 0.0), MINT, bevel=0.03)
    add_box(body, "BrassWaist", (2.14, 0.12, 2.94), (0.0, 0.86, 0.0), BRASS, bevel=0.015)
    add_box(body, "BumperN", (1.72, 0.16, 0.16), (0.0, 0.28, -1.48), SOOT, bevel=0.015)
    add_box(body, "BumperS", (1.72, 0.16, 0.16), (0.0, 0.28, 1.48), SOOT, bevel=0.015)
    # 4 corner brass window mullions + panoramic glass panes
    for sx in (-0.96, 0.96):
        for sz in (-1.36, 1.36):
            add_box(body, f"Mullion_{sx}_{sz}", (0.14, 1.08, 0.14), (sx, 1.42, sz), BRASS, bevel=0.012)
        add_box(body, f"MidMullion_{sx}", (0.10, 1.04, 0.10), (sx, 1.42, 0.0), BRASS, bevel=0.01)
    # Slightly recessed translucent-look glass sheets
    add_box(body, "GlassSideL", (0.05, 0.88, 2.48), (-0.94, 1.42, 0.0), GLASS, bevel=0.005)
    add_box(body, "GlassSideR", (0.05, 0.88, 2.48), (0.94, 1.42, 0.0), GLASS, bevel=0.005)
    add_box(body, "GlassEndN", (1.68, 0.88, 0.05), (0.0, 1.42, -1.34), GLASS, bevel=0.005)
    add_box(body, "GlassEndS", (1.68, 0.88, 0.05), (0.0, 1.42, 1.34), GLASS, bevel=0.005)
    # 4 warm interior wooden benches (visible through panoramic glass!)
    for sz in (-0.78, 0.78):
        add_box(body, f"Seat_{sz}", (1.58, 0.10, 0.46), (0.0, 0.56, sz), TIMBER_DK, bevel=0.01)
    # Domed peach-and-copper gondola roof + warm glowing interior ceiling lantern
    add_box(body, "RoofEave", (2.22, 0.16, 3.04), (0.0, 1.98, 0.0), COPPER, bevel=0.025)
    add_box(body, "RoofCrown", (1.88, 0.22, 2.66), (0.0, 2.12, 0.0), PEACH, bevel=0.035)
    add_cyl(body, "InteriorLamp", 0.18, 0.24, (0.0, 1.76, 0.0), GLOW, verts=12)
    add_cyl(body, "HeadLampN", 0.12, 0.10, (0.0, 1.98, -1.54), GLOW, rot=(math.pi * 0.5, 0.0, 0.0), verts=10)
    add_cyl(body, "HeadLampS", 0.12, 0.10, (0.0, 1.98, 1.54), GLOW, rot=(math.pi * 0.5, 0.0, 0.0), verts=10)
    # Forged swan-neck steel hanger arm rising from roof to overhead carriage beam at y=2.65
    add_beam_between(body, "HangerA", (0.0, 2.18, -0.42), (0.0, 2.62, -0.42), 0.12, SOOT)
    add_beam_between(body, "HangerB", (0.0, 2.18, 0.42), (0.0, 2.62, 0.42), 0.12, SOOT)
    add_box(body, "CarriageBar", (0.24, 0.16, 1.38), (0.0, 2.65, 0.0), IRON, bevel=0.015)

    # Separately axle-pivoted front & rear carrier rollers (spin cleanly on their own local X axles!)
    pulley_f = []
    add_cyl(pulley_f, "CarryWheel_F", 0.22, 0.10, (0.0, 2.68, -0.46), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    add_cyl(pulley_f, "CarryHub_F", 0.08, 0.16, (0.0, 2.68, -0.46), COPPER, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    for sp in range(3):
        a = sp * math.pi / 3.0
        add_box(pulley_f, f"WheelSpokeF_{sp}", (0.12, 0.34, 0.045), (0.0, 2.68, -0.46), SOOT, rot=(a, 0.0, 0.0), bevel=0.005)
    pulley_r = []
    add_cyl(pulley_r, "CarryWheel_R", 0.22, 0.10, (0.0, 2.68, 0.46), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    add_cyl(pulley_r, "CarryHub_R", 0.08, 0.16, (0.0, 2.68, 0.46), COPPER, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    for sp in range(3):
        a = sp * math.pi / 3.0
        add_box(pulley_r, f"WheelSpokeR_{sp}", (0.12, 0.34, 0.045), (0.0, 2.68, 0.46), SOOT, rot=(a, 0.0, 0.0), bevel=0.005)

    obj_body = join_group(body, "CabinBody", (0.0, 0.0, 0.0))
    obj_pulley_f = join_group(pulley_f, "Rotor_Pulley_F", (0.0, 2.68, -0.46))
    obj_pulley_r = join_group(pulley_r, "Rotor_Pulley_R", (0.0, 2.68, 0.46))
    export_glb("skycar_passenger_cabin.glb", [obj_body, obj_pulley_f, obj_pulley_r])


if __name__ == "__main__":
    build_skycar_anchor_tower()
    build_skycar_drive_station()
    build_skycar_boarding_platform()
    build_skycar_passenger_cabin()
    print("DONE: All 4 MA-5 Passenger Skycar GLBs exported cleanly.")
