"""Mechanical Archipelago · Sprint MA-2 Studio Ghibli bevelled mechanical power GLBs
with true axle-pivoted rotating sub-meshes (Rotor_*) for live RPM-driven animation:
  1. hand_crank_stand.glb        (Manual iron crank stand with bevel gear & Rotor_Crank)
  2. waterwheel_mill.glb         (3.4 m overshot paddle wheel, copper flume & Rotor_Wheel)
  3. sail_windmill.glb           (7.8 m coastal jib-sail timber tower & Rotor_Sails)
  4. steam_boiler_engine.glb     (Riveted copper-iron steam boiler, smokestack & Rotor_Flywheel)
  5. diesel_generator_engine.glb (Twin-cylinder heavy-oil marine diesel & Rotor_Flywheel)
  6. flywheel_governor.glb       (2.6 m heavy-rimmed inertial flywheel & brass Rotor_Governor)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/mechanical-archipelago/build_ma2.py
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


def add_box(parts, name, size, loc, mat, rot=(0.0, 0.0, 0.0), bevel=0.022):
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


def add_cone(parts, name, r1, r2, h, loc, mat, rot=(0.0, 0.0, 0.0), verts=12):
    x, y, z = loc
    rx, ry, rz = rot
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = (rx, -rz, ry)
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def add_sphere(parts, name, r, loc, mat, segs=10, rings=8):
    x, y, z = loc
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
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
    # Apply transforms then place true object origin at pivot_godot (px, -pz, py in Blender)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    px, py, pz = pivot_godot
    bpy.context.scene.cursor.location = (px, -pz, py)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    # Apply box projection UVs cleanly
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv_layer[li].uv = (v.x * 0.45, v.y * 0.45)
            elif ax >= ay:
                uv_layer[li].uv = (v.y * 0.45, v.z * 0.45)
            else:
                uv_layer[li].uv = (v.x * 0.45, v.z * 0.45)
    return obj


def export_multi(filename, base_parts, rotor_defs):
    """Exports BaseMesh + each (rotor_name, parts_list, pivot_godot) into one GLB."""
    exported = []
    base_obj = join_group(base_parts, "BaseMesh", (0.0, 0.0, 0.0))
    exported.append(base_obj)
    for rname, rparts, rpivot in rotor_defs:
        robj = join_group(rparts, rname, rpivot)
        exported.append(robj)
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
        export_apply=False,
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"Exported {out_path.name:28s}  polys={total_polys:5d}  nodes={len(exported)}  size={out_path.stat().st_size // 1024:3d} KB")


# 1. hand_crank_stand.glb — Manual cast-iron crank stand with brass bevel gear & Rotor_Crank
def build_hand_crank_stand():
    clear_scene()
    base, rotor = [], []
    # Grounded timber skid & bolted iron plate
    add_box(base, "Plinth", (1.60, 0.22, 1.50), (0.0, 0.11, 0.0), TIMBER_DK)
    add_box(base, "IronPad", (1.35, 0.08, 1.25), (0.0, 0.24, 0.0), SOOT)
    # Twin A-frame iron standards
    for sz in (-0.42, 0.42):
        add_beam_between(base, f"LegL_{sz}", (-0.48, 0.24, sz), (-0.16, 1.05, sz), 0.12, IRON)
        add_beam_between(base, f"LegR_{sz}", (0.48, 0.24, sz), (0.16, 1.05, sz), 0.12, IRON)
        add_box(base, f"Cap_{sz}", (0.46, 0.18, 0.16), (0.0, 1.02, sz), IRON)
        add_cyl(base, f"BrassCap_{sz}", 0.13, 0.18, (0.0, 0.95, sz), BRASS, rot=(math.pi * 0.5, 0.0, 0.0))
    # Cross tie (low so gear teeth spin cleanly clear!) & mint-painted tool box
    add_box(base, "CrossTie", (0.72, 0.10, 0.72), (0.0, 0.34, 0.0), TIMBER)
    add_box(base, "OilBox", (0.42, 0.22, 0.30), (-0.45, 0.36, 0.0), MINT)
    # Output belt pulley stub on +X side
    add_cyl(base, "BeltHub", 0.26, 0.22, (0.72, 1.15, 0.0), IRON, rot=(0.0, 0.0, math.pi * 0.5))

    # Rotor_Crank pivoting cleanly at (0.0, 0.95, 0.0) spinning around Z
    add_cyl(rotor, "MainShaft", 0.09, 1.56, (0.0, 0.95, 0.0), BRASS, rot=(math.pi * 0.5, 0.0, 0.0))
    add_cyl(rotor, "GearDisc", 0.38, 0.12, (0.0, 0.95, 0.0), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=16)
    for ti in range(10):
        ang = ti * (math.tau / 10.0)
        add_box(rotor, f"Tooth_{ti}", (0.09, 0.10, 0.12), (math.cos(ang) * 0.41, 0.95 + math.sin(ang) * 0.41, 0.0), BRASS, rot=(0.0, 0.0, ang), bevel=0.006)
    # Twin opposing crank arms + hardwood handles on +Z and -Z faces
    for sgn, oz in ((1.0, 0.78), (-1.0, -0.78)):
        add_box(rotor, f"Arm_{sgn}", (0.10, 0.52, 0.08), (0.0, 0.95 + sgn * 0.24, oz), IRON)
        add_cyl(rotor, f"Grip_{sgn}", 0.055, 0.34, (0.0, 0.95 + sgn * 0.48, oz + sgn * 0.16), TIMBER, rot=(math.pi * 0.5, 0.0, 0.0))
    export_multi("hand_crank_stand", base, [("Rotor_Crank", rotor, (0.0, 0.95, 0.0))])


# 2. waterwheel_mill.glb — 3.4 m overshot paddle wheel, basalt sluice & copper flume
def build_waterwheel_mill():
    clear_scene()
    base, rotor = [], []
    # Stone sluice channel piers extending solidly -2.2 m down into cove seabed / shoreline foundation!
    for sx in (-1.05, 1.05):
        add_box(base, f"StonePier_{sx}", (0.72, 3.75, 3.20), (sx, -0.325, 0.0), STONE)
        add_box(base, f"CapStone_{sx}", (0.78, 0.16, 3.28), (sx, 1.58, 0.0), STONE_LT)
        add_box(base, f"BearingBlk_{sx}", (0.36, 0.26, 0.36), (sx, 1.78, 0.0), IRON)
        add_cyl(base, f"BearingBrass_{sx}", 0.16, 0.30, (sx, 1.78, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5))
    # Rear masonry base & seabed plinth + overhead timber flume trestle + copper water trough feeding top of wheel
    add_box(base, "RearBase", (2.82, 2.54, 3.40), (0.0, -0.93, 0.0), STONE)
    for sx in (-0.82, 0.82):
        add_box(base, f"FlumePost_{sx}", (0.20, 3.45, 0.20), (sx, 1.725, 1.35), TIMBER_DK)
    add_box(base, "FlumeCross", (1.96, 0.18, 0.24), (0.0, 3.38, 1.35), TIMBER)
    add_box(base, "FlumeBed", (1.28, 0.12, 2.25), (0.0, 3.50, 0.72), COPPER)
    for sx in (-0.60, 0.60):
        add_box(base, f"FlumeWall_{sx}", (0.09, 0.36, 2.25), (sx, 3.68, 0.72), COPPER)
    add_box(base, "FlumeMintTrim", (1.36, 0.10, 0.18), (0.0, 3.74, -0.35), MINT)
    # Output shaft coupling collars extending E/W at y=0.95 via vertical bevel gear housing on +X pier
    add_box(base, "GearDropBox", (0.58, 1.05, 0.62), (1.42, 1.30, 0.0), IRON)
    add_cyl(base, "OutShaftE", 0.11, 0.80, (1.58, 0.95, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5))
    add_cyl(base, "OutShaftW", 0.11, 0.70, (-1.58, 0.95, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5))

    # Rotor_Wheel pivoting at (0.0, 1.78, 0.0) spinning around X
    wy = 1.78
    add_cyl(rotor, "MainAxle", 0.14, 2.55, (0.0, wy, 0.0), IRON, rot=(0.0, 0.0, math.pi * 0.5))
    for sx in (-0.54, 0.54):
        # Octagonal double rim + iron bands built from 12 bevelled chord segments
        for si in range(12):
            a0 = si * (math.tau / 12.0)
            a1 = (si + 1) * (math.tau / 12.0)
            p0 = (sx, wy + math.sin(a0) * 1.48, math.cos(a0) * 1.48)
            p1 = (sx, wy + math.sin(a1) * 1.48, math.cos(a1) * 1.48)
            add_beam_between(rotor, f"Rim_{sx}_{si}", p0, p1, 0.14, TIMBER)
        # 6 heavy spokes per side
        for ki in range(6):
            ang = ki * (math.tau / 6.0)
            add_beam_between(rotor, f"Spoke_{sx}_{ki}", (sx, wy, 0.0), (sx, wy + math.sin(ang) * 1.48, math.cos(ang) * 1.48), 0.11, TIMBER_DK)
        add_cyl(rotor, f"HubFlange_{sx}", 0.34, 0.12, (sx, wy, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5))
    # 12 wooden bucket paddles spanning between rims
    for pi in range(12):
        ang = pi * (math.tau / 12.0)
        py_p = wy + math.sin(ang) * 1.46
        pz_p = math.cos(ang) * 1.46
        add_box(rotor, f"Paddle_{pi}", (1.06, 0.30, 0.07), (0.0, py_p, pz_p), TIMBER if pi % 2 == 0 else BRASS, rot=(ang + 0.35, 0.0, 0.0), bevel=0.010)
    export_multi("waterwheel_mill", base, [("Rotor_Wheel", rotor, (0.0, wy, 0.0))])


# 3. sail_windmill.glb — 7.8 m coastal jib-sail timber tower with peach-canvas sails
def build_sail_windmill():
    clear_scene()
    base, rotor = [], []
    # Dressed octagonal stone plinth & tapered timber tower
    add_cone(base, "StonePlinth", 1.88, 1.66, 1.45, (0.0, 0.725, 0.0), STONE, verts=8)
    add_cone(base, "TowerBody", 1.56, 1.08, 4.45, (0.0, 3.62, 0.0), TIMBER, verts=8)
    # Corner vertical timber battens & mint gallery ring
    for bi in range(8):
        ang = bi * (math.tau / 8.0) + math.pi / 8.0
        add_beam_between(base, f"Rib_{bi}", (math.cos(ang) * 1.52, 1.45, math.sin(ang) * 1.52), (math.cos(ang) * 1.06, 5.85, math.sin(ang) * 1.06), 0.12, TIMBER_DK)
    add_cyl(base, "GalleryDeck", 1.48, 0.16, (0.0, 4.80, 0.0), MINT, verts=8)
    add_cyl(base, "CapHouse", 1.18, 1.25, (0.0, 6.42, 0.0), IRON, verts=8)
    add_cone(base, "CapRoof", 1.38, 0.16, 1.05, (0.0, 7.55, 0.0), ROOF, verts=8)
    # Warm lantern window & rear tail vane
    add_box(base, "TowerLantern", (0.38, 0.46, 0.18), (0.0, 3.25, 1.42), GLOW, bevel=0.01)
    add_beam_between(base, "TailBoom", (0.0, 6.40, 0.90), (0.0, 6.62, 2.35), 0.12, TIMBER_DK)
    add_box(base, "TailVane", (0.08, 1.05, 0.85), (0.0, 6.68, 2.45), PEACH)
    # Ground-level power takeoff shaft & belt drum
    add_box(base, "PTOBox", (0.88, 0.72, 1.20), (0.0, 0.95, 1.35), IRON)
    add_cyl(base, "PTOShaft", 0.11, 0.90, (0.0, 0.95, 1.75), BRASS, rot=(math.pi * 0.5, 0.0, 0.0))
    add_cyl(base, "PTOBelt", 0.28, 0.22, (1.42, 1.15, 0.0), IRON, rot=(0.0, 0.0, math.pi * 0.5))

    # Rotor_Sails pivoting cleanly at (0.0, 6.45, -1.35) spinning around Z
    sy, sz = 6.45, -1.35
    add_cyl(rotor, "RotorNose", 0.30, 0.82, (0.0, sy, sz + 0.22), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    add_cone(rotor, "NoseCone", 0.26, 0.04, 0.36, (0.0, sy, sz - 0.32), COPPER, rot=(-math.pi * 0.5, 0.0, 0.0), verts=10)
    for si in range(4):
        ang = si * (math.pi * 0.5)
        dx, dy = math.cos(ang), math.sin(ang)
        # Main lattice spar (3.1 m arm)
        add_beam_between(rotor, f"Spar_{si}", (dx * 0.22, sy + dy * 0.22, sz), (dx * 3.15, sy + dy * 3.15, sz), 0.10, TIMBER_DK)
        # Angled peach-canvas sail blade + mint leading trim
        nx, ny = -dy, dx
        mx = dx * 1.82 + nx * 0.34
        my = sy + dy * 1.82 + ny * 0.34
        add_box(rotor, f"Sail_{si}", (2.45, 0.62, 0.05), (mx, my, sz - 0.05), PEACH, rot=(0.18, 0.0, ang), bevel=0.008)
        add_box(rotor, f"SailTrim_{si}", (2.45, 0.10, 0.07), (dx * 1.82 + nx * 0.64, sy + dy * 1.82 + ny * 0.64, sz - 0.05), MINT, rot=(0.18, 0.0, ang), bevel=0.005)
    export_multi("sail_windmill", base, [("Rotor_Sails", rotor, (0.0, sy, sz))])


# 4. steam_boiler_engine.glb — Riveted copper-iron pressure boiler, tall smokestack & flywheel
def build_steam_boiler_engine():
    clear_scene()
    base, rotor = [], []
    # Basalt masonry cradle & firebox hearth
    add_box(base, "HearthBase", (2.60, 0.42, 3.20), (0.0, 0.21, 0.0), STONE)
    add_box(base, "CradleFront", (1.65, 0.72, 0.42), (-0.15, 0.68, -0.92), STONE_LT)
    add_box(base, "CradleBack", (1.65, 0.72, 0.42), (-0.15, 0.68, 0.88), STONE_LT)
    # Horizontal riveted copper-and-soot-iron boiler drum
    add_cyl(base, "BoilerDrum", 0.76, 2.55, (-0.15, 1.38, 0.0), COPPER, rot=(math.pi * 0.5, 0.0, 0.0), verts=16)
    for bz in (-1.02, -0.34, 0.34, 1.02):
        add_cyl(base, f"Band_{bz}", 0.79, 0.10, (-0.15, 1.38, bz), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=16)
    # Glowing coal firebox door on south face
    add_box(base, "FireboxFrame", (0.78, 0.68, 0.22), (-0.15, 1.05, 1.34), SOOT)
    add_box(base, "FireboxGlow", (0.50, 0.38, 0.08), (-0.15, 1.02, 1.44), GLOW, bevel=0.008)
    # Brass steam dome + safety whistle + curved feed pipe
    add_cyl(base, "SteamDome", 0.34, 0.68, (-0.15, 2.34, 0.20), BRASS, verts=12)
    add_sphere(base, "DomeCap", 0.34, (-0.15, 2.68, 0.20), BRASS)
    add_cyl(base, "Whistle", 0.06, 0.42, (0.28, 2.48, 0.20), BRASS, verts=8)
    # Tall flared smokestack on north smokebox
    add_cyl(base, "Smokebox", 0.77, 0.52, (-0.15, 1.38, -1.28), SOOT, rot=(math.pi * 0.5, 0.0, 0.0), verts=16)
    add_cyl(base, "Stack", 0.24, 2.45, (-0.15, 3.18, -1.18), SOOT, verts=12)
    add_cone(base, "StackCrown", 0.24, 0.34, 0.28, (-0.15, 4.46, -1.18), BRASS, verts=12)
    # Horizontal steam cylinder + water feed pump + output shaft stub reaching clear of engine bed
    add_box(base, "EngineBed", (0.72, 0.66, 2.40), (0.88, 0.62, 0.0), IRON)
    add_cyl(base, "SteamCyl", 0.24, 0.92, (0.88, 1.02, 0.62), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    add_cyl(base, "FlyAxleStub", 0.11, 0.42, (1.20, 1.08, -0.35), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    add_box(base, "WaterPump", (0.44, 0.52, 0.52), (-1.12, 0.66, -0.45), MINT)

    # Rotor_Flywheel pivoting cleanly at (1.38, 1.08, -0.35) outside EngineBed spinning around X
    fx, fy, fz = 1.38, 1.08, -0.35
    add_cyl(rotor, "FlyHub", 0.20, 0.34, (fx, fy, fz), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    for si in range(12):
        a0 = si * (math.tau / 12.0)
        a1 = (si + 1) * (math.tau / 12.0)
        p0 = (fx, fy + math.sin(a0) * 0.78, fz + math.cos(a0) * 0.78)
        p1 = (fx, fy + math.sin(a1) * 0.78, fz + math.cos(a1) * 0.78)
        add_beam_between(rotor, f"FRim_{si}", p0, p1, 0.13, SOOT)
    for ki in range(6):
        ang = ki * (math.tau / 6.0)
        add_beam_between(rotor, f"FSpoke_{ki}", (fx, fy, fz), (fx, fy + math.sin(ang) * 0.76, fz + math.cos(ang) * 0.76), 0.09, IRON)
    export_multi("steam_boiler_engine", base, [("Rotor_Flywheel", rotor, (fx, fy, fz))])


# 5. diesel_generator_engine.glb — Twin-cylinder heavy-oil marine diesel engine & fuel tank
def build_diesel_generator_engine():
    clear_scene()
    base, rotor = [], []
    # Oiled timber skids + cast-iron crankcase
    for sx in (-0.82, 0.82):
        add_box(base, f"Skid_{sx}", (0.34, 0.24, 3.05), (sx, 0.12, 0.0), TIMBER_DK)
    add_box(base, "Bedplate", (1.92, 0.18, 2.75), (0.0, 0.30, 0.0), SOOT)
    add_box(base, "Crankcase", (1.18, 0.82, 1.85), (0.0, 0.78, 0.15), IRON)
    # Twin tall vertical marine diesel cylinders with brass valve heads & copper coolant pipes
    for cz in (-0.28, 0.56):
        add_cyl(base, f"Cyl_{cz}", 0.36, 0.96, (0.0, 1.56, cz), SOOT, verts=14)
        add_cyl(base, f"Head_{cz}", 0.40, 0.20, (0.0, 2.08, cz), BRASS, verts=14)
        add_cyl(base, f"CoolPipe_{cz}", 0.06, 0.95, (0.46, 1.52, cz), COPPER, verts=8)
    # Exhaust manifold + vertical spark-arrestor muffler stack
    add_cyl(base, "Manifold", 0.11, 1.25, (-0.50, 1.82, 0.14), SOOT, rot=(math.pi * 0.5, 0.0, 0.0), verts=10)
    add_cyl(base, "ExhaustStack", 0.13, 1.68, (-0.58, 2.66, 0.56), SOOT, verts=10)
    add_cyl(base, "Muffler", 0.22, 0.56, (-0.58, 2.90, 0.56), COPPER, verts=12)
    # Elevated riveted diesel fuel day-tank with mint band & brass filler cap
    for sz in (0.98, 1.38):
        add_box(base, f"TankLeg_{sz}", (0.10, 1.48, 0.10), (0.68, 1.02, sz), IRON)
    add_cyl(base, "FuelTank", 0.34, 1.05, (0.68, 1.98, 1.18), MINT, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    add_cyl(base, "FuelCap", 0.09, 0.16, (0.68, 2.36, 1.18), BRASS, verts=10)
    # Output belt pulley housing on +X side
    add_cyl(base, "BeltTakeoff", 0.30, 0.24, (1.18, 1.15, 0.0), IRON, rot=(0.0, 0.0, math.pi * 0.5))

    # Rotor_Flywheel pivoting cleanly at (0.0, 1.02, -1.48) forward of Bedplate (z=-1.375) spinning around Z
    fy, fz = 1.02, -1.48
    add_cyl(base, "CrankOutStub", 0.12, 0.55, (0.0, fy, -1.20), IRON, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    add_cyl(rotor, "DFlyHub", 0.22, 0.32, (0.0, fy, fz), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    for si in range(12):
        a0 = si * (math.tau / 12.0)
        a1 = (si + 1) * (math.tau / 12.0)
        p0 = (math.cos(a0) * 0.68, fy + math.sin(a0) * 0.68, fz)
        p1 = (math.cos(a1) * 0.68, fy + math.sin(a1) * 0.68, fz)
        add_beam_between(rotor, f"DRim_{si}", p0, p1, 0.14, SOOT)
    for ki in range(6):
        ang = ki * (math.tau / 6.0)
        add_beam_between(rotor, f"DSpoke_{ki}", (0.0, fy, fz), (math.cos(ang) * 0.66, fy + math.sin(ang) * 0.66, fz), 0.09, BRASS)
    export_multi("diesel_generator_engine", base, [("Rotor_Flywheel", rotor, (0.0, fy, fz))])


# 6. flywheel_governor.glb — Massive 2.6 m inertial flywheel + brass centrifugal flyball governor
def build_flywheel_governor():
    clear_scene()
    base, rotor_fw, rotor_gov = [], [], []
    # Dressed basalt plinth & twin heavy cast-iron bearing A-standards
    add_box(base, "BasaltBase", (2.60, 0.34, 2.40), (0.0, 0.17, 0.0), STONE)
    add_box(base, "IronSole", (2.35, 0.12, 2.15), (0.0, 0.38, 0.0), SOOT)
    for sz in (-0.64, 0.64):
        add_beam_between(base, f"StdL_{sz}", (-0.72, 0.42, sz), (-0.20, 1.44, sz), 0.16, IRON)
        add_beam_between(base, f"StdR_{sz}", (0.72, 0.42, sz), (0.20, 1.44, sz), 0.16, IRON)
        add_box(base, f"Cap_{sz}", (0.56, 0.24, 0.24), (0.0, 1.42, sz), IRON)
        add_cyl(base, f"CapBrass_{sz}", 0.15, 0.28, (0.0, 1.42, sz), BRASS, rot=(math.pi * 0.5, 0.0, 0.0))
    # Governor pedestal column mounted cleanly forward-right at (1.06, y, 0.72) completely clear of z=0 flywheel rim!
    add_cyl(base, "GovPedestal", 0.15, 1.12, (1.06, 0.96, 0.72), IRON, verts=10)
    add_cyl(base, "GovCollar", 0.21, 0.14, (1.06, 1.54, 0.72), MINT, verts=12)

    # Rotor_Flywheel pivoting cleanly at (0.0, 1.42, 0.0) spinning around Z
    wy = 1.42
    add_cyl(rotor_fw, "MainShaft", 0.12, 2.35, (0.0, wy, 0.0), IRON, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    add_cyl(rotor_fw, "BigHub", 0.32, 0.36, (0.0, wy, 0.0), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=14)
    for si in range(16):
        a0 = si * (math.tau / 16.0)
        a1 = (si + 1) * (math.tau / 16.0)
        p0 = (math.cos(a0) * 1.12, wy + math.sin(a0) * 1.12, 0.0)
        p1 = (math.cos(a1) * 1.12, wy + math.sin(a1) * 1.12, 0.0)
        add_beam_between(rotor_fw, f"HeavyRim_{si}", p0, p1, 0.22, SOOT if si % 2 == 0 else IRON)
    for ki in range(6):
        ang = ki * (math.tau / 6.0)
        add_beam_between(rotor_fw, f"HeavySpoke_{ki}", (0.0, wy, 0.0), (math.cos(ang) * 1.08, wy + math.sin(ang) * 1.08, 0.0), 0.12, IRON)
        add_box(rotor_fw, f"RimWeight_{ki}", (0.14, 0.14, 0.28), (math.cos(ang) * 1.14, wy + math.sin(ang) * 1.14, 0.0), BRASS, rot=(0.0, 0.0, ang), bevel=0.01)

    # Rotor_Governor pivoting cleanly at (1.06, 1.85, 0.72) spinning around Y (zero intersection with flywheel!)
    gx, gy, gz = 1.06, 1.85, 0.72
    add_cyl(rotor_gov, "GovSpindle", 0.055, 0.95, (gx, gy + 0.18, gz), BRASS, verts=10)
    add_cyl(rotor_gov, "GovSleeve", 0.11, 0.18, (gx, gy - 0.10, gz), COPPER, verts=10)
    for sgn in (-1.0, 1.0):
        add_beam_between(rotor_gov, f"GovArm_{sgn}", (gx, gy + 0.56, gz), (gx + sgn * 0.32, gy + 0.10, gz), 0.04, BRASS)
        add_beam_between(rotor_gov, f"GovLink_{sgn}", (gx + sgn * 0.32, gy + 0.10, gz), (gx + sgn * 0.10, gy - 0.10, gz), 0.035, IRON)
        add_sphere(rotor_gov, f"Flyball_{sgn}", 0.12, (gx + sgn * 0.34, gy + 0.08, gz), BRASS)

    export_multi(
        "flywheel_governor",
        base,
        [
            ("Rotor_Flywheel", rotor_fw, (0.0, wy, 0.0)),
            ("Rotor_Governor", rotor_gov, (gx, gy, gz)),
        ],
    )


if __name__ == "__main__":
    build_hand_crank_stand()
    build_waterwheel_mill()
    build_sail_windmill()
    build_steam_boiler_engine()
    build_diesel_generator_engine()
    build_flywheel_governor()
