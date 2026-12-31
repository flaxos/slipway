"""Mechanical Archipelago · Sprint MA-4 Studio Ghibli bevelled freight infrastructure GLBs
with normalized [0.02, 0.98] per-polygon UVs and true axle-pivoted rotating sub-meshes (Rotor_*):
  1. rail_track_segment.glb   (Bolted timber sleeper bed, twin iron rails & Rotor_Roller)
  2. funicular_station.glb    (Hoist headhouse, rail apron, Rotor_Drum & overhead Rotor_Sheave)
  3. funicular_ore_cart.glb   (Side-tipping riveted ore/freight cart with Rotor_WheelsF & Rotor_WheelsR)
  4. heavy_gantry_crane.glb   (Straddling steel portal transfer crane, cab & overhead Rotor_Winch)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/mechanical-archipelago/build_ma4.py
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
    bpy.context.scene.cursor.location = (px, -pz, py)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        raw_uvs = []
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                raw_uvs.append((v.x * 0.32, v.y * 0.32))
            elif ax >= ay:
                raw_uvs.append((v.y * 0.32, v.z * 0.32))
            else:
                raw_uvs.append((v.x * 0.32, v.z * 0.32))
        min_u = min(u for u, _ in raw_uvs)
        max_u = max(u for u, _ in raw_uvs)
        min_v = min(v for _, v in raw_uvs)
        max_v = max(v for _, v in raw_uvs)
        span_u = max(1e-5, max_u - min_u)
        span_v = max(1e-5, max_v - min_v)
        scale_u = min(1.0, 0.92 / span_u)
        scale_v = min(1.0, 0.92 / span_v)
        for li, (u, v) in zip(poly.loop_indices, raw_uvs):
            nu = 0.04 + (u - min_u) * scale_u
            nv = 0.04 + (v - min_v) * scale_v
            uv_layer[li].uv = (max(0.02, min(0.98, nu)), max(0.02, min(0.98, nv)))
    return obj


def export_multi(filename, base_parts, rotor_defs):
    exported = [join_group(base_parts, "BaseMesh", (0.0, 0.0, 0.0))]
    for rname, rparts, rpivot in rotor_defs:
        exported.append(join_group(rparts, rname, rpivot))
    bpy.ops.object.select_all(action="DESELECT")
    total_polys = 0
    for o in exported:
        o.select_set(True)
        total_polys += len(o.data.polygons)
    bpy.context.view_layer.objects.active = exported[0]
    out_path = OUT / f"{filename}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"Exported {out_path.name}: {total_polys} polys, {len(exported)} nodes, {out_path.stat().st_size // 1024} KB")


def build_rail_track_segment():
    """4.0 m inclined twin-rail bed with grounded basalt ballast, timber sleepers, fishplates & central guide roller."""
    clear_scene()
    base = []
    # Crushed basalt ballast bed (extends slightly below 0 for slope grounding)
    add_box(base, "BallastBed", (1.92, 0.56, 4.00), (0.0, -0.18, 0.0), STONE)
    add_box(base, "BallastCurbL", (0.14, 0.14, 3.96), (-0.92, 0.14, 0.0), STONE_LT)
    add_box(base, "BallastCurbR", (0.14, 0.14, 3.96), (0.92, 0.14, 0.0), STONE_LT)
    # 7 heavy bolted timber cross-sleepers
    for i in range(7):
        sz = -1.68 + i * 0.56
        add_box(base, f"Sleeper_{i}", (1.68, 0.14, 0.24), (0.0, 0.16, sz), TIMBER_DK)
        for sx in (-0.55, 0.55):
            add_box(base, f"Chair_{i}_{sx:.1f}", (0.16, 0.06, 0.16), (sx, 0.25, sz), IRON)
    # Twin flanged iron running rails (gauge 1.10 m)
    for sx in (-0.55, 0.55):
        add_box(base, f"RailWeb_{sx:.1f}", (0.07, 0.14, 4.00), (sx, 0.34, 0.0), SOOT, bevel=0.008)
        add_box(base, f"RailHead_{sx:.1f}", (0.11, 0.06, 4.00), (sx, 0.42, 0.0), IRON, bevel=0.010)
        for fz in (-1.86, 1.86):
            add_box(base, f"Fishplate_{sx:.1f}_{fz:.1f}", (0.14, 0.09, 0.24), (sx, 0.34, fz), BRASS, bevel=0.006)
    # Mint rail-side safety bollards at segment ends
    for sx in (-0.86, 0.86):
        for sz in (-1.65, 1.65):
            add_box(base, f"Marker_{sx:.1f}_{sz:.1f}", (0.08, 0.36, 0.08), (sx, 0.34, sz), MINT)
    # Central cable-guide cradle brackets
    for sx in (-0.22, 0.22):
        add_box(base, f"RollerBrkt_{sx:.1f}", (0.06, 0.22, 0.26), (sx, 0.28, 0.0), IRON)

    # Spinning central haul-cable guide roller (pivoted around X axis at y=0.33)
    roller = []
    add_cyl(roller, "GuideAxle", 0.04, 0.48, (0.0, 0.33, 0.0), SOOT, rot=(0.0, 0.0, math.pi / 2), verts=10)
    add_cyl(roller, "GuideDrum", 0.10, 0.32, (0.0, 0.33, 0.0), BRASS, rot=(0.0, 0.0, math.pi / 2), verts=14)
    for rx in (-0.15, 0.15):
        add_cyl(roller, f"GuideFlange_{rx:.2f}", 0.14, 0.03, (rx, 0.33, 0.0), IRON, rot=(0.0, 0.0, math.pi / 2), verts=14)
    export_multi("rail_track_segment", base, [("Rotor_Roller", roller, (0.0, 0.33, 0.0))])


def build_funicular_station():
    """Powered incline rail hoist terminal with stone/timber base, twin-rail entry apron,
    terracotta hoist roof, riveted headframe, spinning Rotor_Drum and overhead Rotor_Sheave."""
    clear_scene()
    base = []
    # Grounded mortared basalt foundation plinth (reaches -0.60 m for slope seating)
    add_box(base, "StonePlinth", (4.30, 0.88, 4.10), (0.0, -0.16, 0.0), STONE)
    add_box(base, "DeckFloor", (4.16, 0.14, 3.96), (0.0, 0.34, 0.0), TIMBER)
    # Twin entry rails along Z on the station apron + timber/brass rail buffer stop
    for sx in (-0.55, 0.55):
        add_box(base, f"StRail_{sx:.1f}", (0.10, 0.12, 3.60), (sx, 0.46, 0.25), IRON, bevel=0.008)
    add_box(base, "RailBufferBeam", (1.65, 0.32, 0.26), (0.0, 0.62, -1.48), TIMBER_DK)
    add_box(base, "RailBufferCap", (1.70, 0.10, 0.30), (0.0, 0.78, -1.48), MINT)
    for sx in (-0.55, 0.55):
        add_cyl(base, f"SpringBuf_{sx:.1f}", 0.12, 0.22, (sx, 0.62, -1.28), BRASS, rot=(math.pi / 2, 0.0, 0.0), verts=12)

    # Side freight buffer transfer deck on +X
    add_box(base, "TransferApron", (1.28, 0.14, 2.20), (1.42, 0.44, 0.20), TIMBER_DK)
    add_box(base, "TransferLip", (1.32, 0.07, 0.08), (1.42, 0.52, 1.28), MINT)

    # Shaft drive gearbox collar on -X (matches KitCatalog shaft_w at (-2.2, 0.95, 0))
    add_box(base, "DriveGearHousing", (0.72, 0.92, 0.88), (-1.75, 0.88, -0.35), IRON)
    add_cyl(base, "ShaftCollarW", 0.16, 0.50, (-2.05, 0.95, 0.0), BRASS, rot=(0.0, 0.0, math.pi / 2), verts=12)
    add_box(base, "BeltPostN", (0.36, 0.90, 0.36), (-0.85, 0.86, -1.78), IRON)
    add_cyl(base, "BeltPulleyN", 0.26, 0.18, (0.0, 1.15, -1.85), BRASS, rot=(math.pi / 2, 0.0, 0.0), verts=14)

    # Timber hoist house corner posts & pitched terracotta gable roof
    for sx in (-1.78, 1.78):
        for sz in (-1.68, 0.42):
            add_box(base, f"Post_{sx:.1f}_{sz:.1f}", (0.18, 2.55, 0.18), (sx, 1.66, sz), TIMBER_DK)
    add_box(base, "EaveBeamL", (0.18, 0.18, 2.40), (-1.78, 2.90, -0.63), TIMBER)
    add_box(base, "EaveBeamR", (0.18, 0.18, 2.40), (1.78, 2.90, -0.63), TIMBER)
    add_box(base, "RoofSlopeL", (2.25, 0.12, 2.68), (-1.00, 3.28, -0.63), ROOF, rot=(0.0, 0.0, 0.34))
    add_box(base, "RoofSlopeR", (2.25, 0.12, 2.68), (1.00, 3.28, -0.63), ROOF, rot=(0.0, 0.0, -0.34))
    add_box(base, "RoofRidge", (0.22, 0.20, 2.74), (0.0, 3.66, -0.63), MINT)
    # Warm signal lantern on front right fascia
    add_box(base, "LanternBracket", (0.10, 0.10, 0.42), (1.68, 2.62, 0.65), IRON)
    add_box(base, "LanternLamp", (0.24, 0.30, 0.24), (1.68, 2.44, 0.80), GLOW)

    # Riveted steel headframe A-truss supporting overhead sheave at (0.0, 3.85, 0.92)
    for sx in (-1.15, 1.15):
        add_beam_between(base, f"HeadLegF_{sx:.1f}", (sx, 0.40, 1.55), (sx * 0.42, 3.88, 0.92), 0.14, SOOT)
        add_beam_between(base, f"HeadLegB_{sx:.1f}", (sx, 0.40, -0.35), (sx * 0.42, 3.88, 0.92), 0.14, IRON)
        add_box(base, f"DrumStand_{sx:.1f}", (0.18, 0.95, 0.64), (sx * 0.95, 0.88, -0.58), IRON)
    add_box(base, "SheaveTopBeam", (1.24, 0.20, 0.26), (0.0, 3.92, 0.92), IRON)
    add_box(base, "SheaveCapBrass", (0.36, 0.14, 0.34), (0.0, 4.06, 0.92), BRASS)

    # Spinning winding drum (pivoted around X at (0.0, 1.16, -0.58))
    drum = []
    add_cyl(drum, "WinchAxle", 0.08, 2.25, (0.0, 1.16, -0.58), SOOT, rot=(0.0, 0.0, math.pi / 2), verts=12)
    add_cyl(drum, "WinchCore", 0.38, 1.55, (0.0, 1.16, -0.58), ROPE, rot=(0.0, 0.0, math.pi / 2), verts=18)
    for dx in (-0.80, 0.80):
        add_cyl(drum, f"WinchFlange_{dx:.1f}", 0.56, 0.08, (dx, 1.16, -0.58), BRASS, rot=(0.0, 0.0, math.pi / 2), verts=18)
    for i in range(6):
        ang = i * math.pi / 3.0
        add_box(drum, f"DrumRib_{i}", (1.50, 0.06, 0.06), (0.0, 1.16 + math.cos(ang) * 0.40, -0.58 + math.sin(ang) * 0.40), IRON)

    # Spinning overhead brass haulage sheave (pivoted around X at (0.0, 3.62, 0.92))
    sheave = []
    add_cyl(sheave, "SheaveAxle", 0.07, 1.08, (0.0, 3.62, 0.92), SOOT, rot=(0.0, 0.0, math.pi / 2), verts=12)
    add_cyl(sheave, "SheaveHub", 0.18, 0.24, (0.0, 3.62, 0.92), BRASS, rot=(0.0, 0.0, math.pi / 2), verts=14)
    for sx in (-0.09, 0.09):
        add_cyl(sheave, f"SheaveRim_{sx:.2f}", 0.56, 0.05, (sx, 3.62, 0.92), BRASS, rot=(0.0, 0.0, math.pi / 2), verts=20)
    add_cyl(sheave, "SheaveGroove", 0.46, 0.14, (0.0, 3.62, 0.92), SOOT, rot=(0.0, 0.0, math.pi / 2), verts=18)
    for i in range(4):
        ang = i * math.pi / 4.0
        add_box(sheave, f"SheaveSpoke_{i}", (0.08, 0.96, 0.08), (0.0, 3.62, 0.92), IRON, rot=(ang, 0.0, 0.0))

    export_multi(
        "funicular_station",
        base,
        [
            ("Rotor_Drum", drum, (0.0, 1.16, -0.58)),
            ("Rotor_Sheave", sheave, (0.0, 3.62, 0.92)),
        ],
    )


def build_funicular_ore_cart():
    """Side-tipping riveted iron & timber freight/ore cart with spinning front & rear flanged rail wheelsets."""
    clear_scene()
    base = []
    # Steel undercarriage chassis frame
    add_box(base, "ChassisMain", (1.24, 0.14, 1.84), (0.0, 0.46, 0.0), SOOT)
    for sx in (-0.58, 0.58):
        add_box(base, f"SideFrame_{sx:.2f}", (0.10, 0.20, 1.76), (sx, 0.36, 0.0), IRON)
    # Front brass haulage tow-clamp & coupling pin (+Z front)
    add_box(base, "TowPlateF", (0.48, 0.18, 0.24), (0.0, 0.48, 0.98), BRASS)
    add_cyl(base, "TowPinF", 0.05, 0.28, (0.0, 0.54, 1.06), COPPER, verts=10)
    # Rear bumper & warm amber tail lantern (-Z rear)
    add_box(base, "BumperR", (1.16, 0.16, 0.14), (0.0, 0.46, -0.96), IRON)
    add_box(base, "TailLantern", (0.18, 0.22, 0.16), (0.0, 0.72, -0.96), GLOW)
    # Trapezoid side-tipping ore hopper walls (open top so live tinted cargo crate sits clearly visible!)
    add_box(base, "HopperFloor", (1.18, 0.10, 1.62), (0.0, 0.58, 0.0), TIMBER_DK)
    add_box(base, "HopperWallL", (0.10, 0.66, 1.64), (-0.60, 0.92, 0.0), TIMBER, rot=(0.0, 0.0, 0.16))
    add_box(base, "HopperWallR", (0.10, 0.66, 1.64), (0.60, 0.92, 0.0), TIMBER, rot=(0.0, 0.0, -0.16))
    add_box(base, "HopperWallF", (1.28, 0.66, 0.10), (0.0, 0.92, 0.80), IRON)
    add_box(base, "HopperWallB", (1.28, 0.66, 0.10), (0.0, 0.92, -0.80), IRON)
    # Mint trim top rim & brass corner angle straps
    for sx in (-0.65, 0.65):
        add_box(base, f"RimSide_{sx:.2f}", (0.10, 0.08, 1.70), (sx, 1.24, 0.0), MINT)
        for sz in (-0.78, 0.78):
            add_box(base, f"CornerStrap_{sx:.2f}_{sz:.2f}", (0.12, 0.68, 0.12), (sx * 0.96, 0.92, sz), BRASS)

    def make_wheelset(z_pos, tag):
        wp = []
        add_cyl(wp, f"Axle_{tag}", 0.055, 1.26, (0.0, 0.24, z_pos), SOOT, rot=(0.0, 0.0, math.pi / 2), verts=10)
        for sx in (-0.54, 0.54):
            add_cyl(wp, f"WheelTread_{tag}_{sx:.2f}", 0.22, 0.10, (sx, 0.24, z_pos), IRON, rot=(0.0, 0.0, math.pi / 2), verts=16)
            add_cyl(wp, f"WheelFlange_{tag}_{sx:.2f}", 0.27, 0.035, (sx * 0.88, 0.24, z_pos), BRASS, rot=(0.0, 0.0, math.pi / 2), verts=16)
            add_box(wp, f"WheelHubBar_{tag}_{sx:.2f}", (0.13, 0.34, 0.06), (sx, 0.24, z_pos), SOOT)
        return wp

    wf = make_wheelset(0.56, "F")
    wr = make_wheelset(-0.56, "R")
    export_multi(
        "funicular_ore_cart",
        base,
        [
            ("Rotor_WheelsF", wf, (0.0, 0.24, 0.56)),
            ("Rotor_WheelsR", wr, (0.0, 0.24, -0.56)),
        ],
    )


def build_heavy_gantry_crane():
    """Wide straddling maritime portal transfer crane (5.2 m wide x 6.4 m tall) with stone piers,
    riveted steel cross-braced portal legs, elevated timber cab, mint bridge girders & Rotor_Winch."""
    clear_scene()
    base = []
    # 4 grounded mortared basalt pier footings (extend -0.55 m for wharf/slope grounding)
    for sx in (-2.20, 2.20):
        for sz in (-1.35, 1.35):
            add_box(base, f"Foot_{sx:.1f}_{sz:.1f}", (0.76, 1.05, 0.76), (sx, -0.02, sz), STONE)
            add_box(base, f"FootCap_{sx:.1f}_{sz:.1f}", (0.82, 0.14, 0.82), (sx, 0.54, sz), STONE_LT)
            # Tapered portal leg rising from pier up to bridge girder at y=4.95
            add_beam_between(base, f"Leg_{sx:.1f}_{sz:.1f}", (sx, 0.55, sz), (sx * 0.86, 4.95, sz * 0.86), 0.24, SOOT)
        # Side diagonal X-bracing between front/back legs
        add_beam_between(base, f"BraceA_{sx:.1f}", (sx, 0.85, -1.28), (sx * 0.90, 4.45, 1.18), 0.12, IRON)
        add_beam_between(base, f"BraceB_{sx:.1f}", (sx, 0.85, 1.28), (sx * 0.90, 4.45, -1.18), 0.12, IRON)
        add_box(base, f"SideGirder_{sx:.1f}", (0.28, 0.34, 2.95), (sx * 0.86, 4.88, 0.0), IRON)

    # Overhead twin bridge girders spanning X (-2.85..+2.85) with mint fascia stripes & brass end-stops
    for sz in (-1.05, 1.05):
        add_box(base, f"BridgeGirder_{sz:.1f}", (5.80, 0.52, 0.26), (0.0, 5.18, sz), IRON)
        add_box(base, f"BridgeTrim_{sz:.1f}", (5.84, 0.12, 0.30), (0.0, 5.46, sz), MINT)
    # Overhead catwalk deck & brass safety rails
    add_box(base, "CatwalkDeck", (5.50, 0.12, 1.85), (0.0, 5.52, 0.0), TIMBER)
    for sz in (-0.98, 0.98):
        add_box(base, f"Handrail_{sz:.1f}", (5.40, 0.07, 0.07), (0.0, 6.26, sz), BRASS)
        for rx in (-2.5, -1.25, 0.0, 1.25, 2.5):
            add_box(base, f"RailPost_{sz:.1f}_{rx:.1f}", (0.07, 0.72, 0.07), (rx, 5.90, sz), SOOT)

    # Elevated timber & terracotta operator cab perched on -X side of bridge
    add_box(base, "CabBody", (1.35, 1.45, 1.55), (-1.75, 4.22, 0.0), TIMBER)
    add_box(base, "CabWindowF", (0.14, 0.62, 0.96), (-1.06, 4.38, 0.0), GLOW)
    add_box(base, "CabWindowS", (0.82, 0.62, 0.14), (-1.75, 4.38, 0.78), GLOW)
    add_box(base, "CabRoof", (1.62, 0.14, 1.82), (-1.75, 5.02, 0.0), ROOF)
    # Ground-level power shaft coupling column on -X pier (matches KitCatalog shaft_w at (-2.5, 0.95, 0))
    add_box(base, "DriveCol", (0.48, 4.35, 0.48), (-2.18, 2.65, 0.0), IRON)
    add_cyl(base, "DriveCollarW", 0.18, 0.56, (-2.44, 0.95, 0.0), BRASS, rot=(0.0, 0.0, math.pi / 2), verts=12)

    # Overhead travelling trolley carriage frame
    add_box(base, "TrolleyFrame", (1.28, 0.28, 2.15), (0.35, 5.05, 0.0), SOOT)
    for sx in (-0.15, 0.85):
        add_box(base, f"WinchCheek_{sx:.2f}", (0.14, 0.76, 0.82), (sx, 5.42, 0.0), IRON)

    # Spinning overhead brass hoist winch drum (pivoted around X at (0.35, 5.56, 0.0))
    winch = []
    add_cyl(winch, "HoistAxle", 0.08, 1.18, (0.35, 5.56, 0.0), SOOT, rot=(0.0, 0.0, math.pi / 2), verts=12)
    add_cyl(winch, "HoistDrum", 0.34, 0.78, (0.35, 5.56, 0.0), ROPE, rot=(0.0, 0.0, math.pi / 2), verts=18)
    for wx in (-0.06, 0.76):
        add_cyl(winch, f"HoistFlange_{wx:.2f}", 0.48, 0.07, (wx, 5.56, 0.0), BRASS, rot=(0.0, 0.0, math.pi / 2), verts=18)
    for i in range(4):
        ang = i * math.pi / 2.0
        add_box(winch, f"HoistSpoke_{i}", (0.06, 0.84, 0.07), (0.82, 5.56, 0.0), COPPER, rot=(ang, 0.0, 0.0))

    export_multi("heavy_gantry_crane", base, [("Rotor_Winch", winch, (0.35, 5.56, 0.0))])


if __name__ == "__main__":
    build_rail_track_segment()
    build_funicular_station()
    build_funicular_ore_cart()
    build_heavy_gantry_crane()
    print("MA-4 Blender freight infrastructure export complete.")
