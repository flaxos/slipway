"""Mechanical Archipelago · Sprint MA-6 Studio Ghibli bevelled Regional Industrial Skyline & Settlement Growth GLBs
with normalized [0.02, 0.98] per-polygon UVs and true axle-pivoted rotating sub-meshes (Rotor_*):
  1. ma6_waterwheel_flume.glb   (6.4 m cedar-and-copper waterfall aqueduct flume, turquoise water & Rotor_FlumeWheel)
  2. ma6_terraced_stall.glb     (3.2 m mint/peach striped coastal market & engineering supply stall with crates & lantern)
  3. ma6_district_signboard.glb (3.2 m riveted iron-and-oak district engineering board with brass Rotor_Vane & progress lamps)
  4. ma6_skyline_chimney.glb    (6.2 m dieselpunk copper/soot industrial skyline chimney & spinning brass Rotor_Turbine)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/mechanical-archipelago/build_ma6.py
"""
import math
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/props"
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
MINT = make_mat("MintTrim", (0.28, 0.66, 0.58), 0.68, 0.06)
PEACH = make_mat("PeachCanvas", (0.91, 0.74, 0.56), 0.82, 0.0)
WATER = make_mat("FlumeWater", (0.24, 0.79, 0.78), 0.16, 0.08, 0.35)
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


def build_waterwheel_flume():
    """6.4 m elevated cedar-and-copper waterfall flume trough with rushing turquoise water & Rotor_FlumeWheel."""
    clear_scene()
    body = []
    # Stone intake weir & splash basin at base
    add_box(body, "SplashBasin", (2.6, 0.55, 2.4), (0.0, 0.12, 2.15), STONE, bevel=0.04)
    add_box(body, "BasinPool", (2.2, 0.16, 2.0), (0.0, 0.36, 2.15), WATER, bevel=0.01)
    # 3 stout timber A-frame trestle bents carrying the gently sloped flume trough (-Z high -> +Z spill)
    for bi, bz in enumerate((-2.35, -0.35, 1.55)):
        h_top = 3.65 - (bz + 2.35) * 0.12
        for sx in (-0.82, 0.82):
            add_beam_between(body, f"Leg_{bi}_{sx}", (sx * 1.15, -0.45, bz), (sx * 0.72, h_top, bz), 0.16, TIMBER_DK)
        add_box(body, f"Cap_{bi}", (1.95, 0.18, 0.22), (0.0, h_top, bz), TIMBER, bevel=0.015)
        add_beam_between(body, f"XBr1_{bi}", (-0.95, 0.4, bz), (0.75, h_top - 0.3, bz), 0.09, TIMBER)
        add_beam_between(body, f"XBr2_{bi}", (0.95, 0.4, bz), (-0.75, h_top - 0.3, bz), 0.09, TIMBER)
    # Sloped cedar aqueduct trough floor + side walls + riveted copper bands
    slope_rx = 0.115
    add_box(body, "TroughFloor", (1.28, 0.14, 5.2), (0.0, 3.55, -0.25), TIMBER, rot=(slope_rx, 0.0, 0.0), bevel=0.015)
    for sx in (-0.64, 0.64):
        add_box(body, f"TroughWall_{sx}", (0.14, 0.62, 5.2), (sx, 3.88, -0.25), TIMBER_DK, rot=(slope_rx, 0.0, 0.0), bevel=0.015)
    # Flowing turquoise stream ribbon inside trough & waterfall curtain spilling into wheel/basin
    add_box(body, "StreamSurface", (1.04, 0.18, 5.15), (0.0, 3.74, -0.25), WATER, rot=(slope_rx, 0.0, 0.0), bevel=0.01)
    add_box(body, "SpillCurtain", (0.96, 2.75, 0.22), (0.0, 1.92, 2.28), WATER, rot=(-0.18, 0.0, 0.0), bevel=0.02)
    # Brass sluice gate arch & wheel crank near spill end
    for sx in (-0.72, 0.72):
        add_box(body, f"SluicePost_{sx}", (0.14, 1.35, 0.14), (sx, 4.10, 1.50), IRON, bevel=0.01)
    add_box(body, "SluiceBar", (1.62, 0.16, 0.16), (0.0, 4.72, 1.50), COPPER, bevel=0.012)
    add_cyl(body, "SluiceValve", 0.26, 0.08, (0.0, 4.92, 1.50), BRASS, verts=12)
    # Warm ironwork safety lantern on sluice post
    add_cyl(body, "FlumeLamp", 0.13, 0.24, (0.78, 4.55, 1.50), GLOW, verts=10)
    add_cyl(body, "FlumeLampCap", 0.18, 0.08, (0.78, 4.70, 1.50), COPPER, verts=10)

    # Axle-pivoted overshot flume splash paddle wheel (Rotor_FlumeWheel at (0.0, 1.85, 2.05))
    wheel = []
    wy, wz = 1.85, 2.05
    add_cyl(wheel, "WheelAxle", 0.11, 1.75, (0.0, wy, wz), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    for sx in (-0.54, 0.54):
        add_cyl(wheel, f"Rim_{sx}", 1.08, 0.09, (sx, wy, wz), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
    for pi in range(10):
        ang = pi * (2.0 * math.pi / 10.0)
        py = wy + math.sin(ang) * 0.96
        pz = wz + math.cos(ang) * 0.96
        add_box(wheel, f"Paddle_{pi}", (1.02, 0.07, 0.34), (0.0, py, pz), TIMBER, rot=(-ang, 0.0, 0.0), bevel=0.008)
    for sp in range(5):
        a = sp * (math.pi / 5.0)
        add_box(wheel, f"Spoke_{sp}", (0.10, 2.05, 0.09), (0.0, wy, wz), TIMBER_DK, rot=(a, 0.0, 0.0), bevel=0.008)

    obj_body = join_group(body, "FlumeBody", (0.0, 0.0, 0.0))
    obj_wheel = join_group(wheel, "Rotor_FlumeWheel", (0.0, wy, wz))
    export_glb("ma6_waterwheel_flume.glb", [obj_body, obj_wheel])


def build_terraced_stall():
    """3.2 m mint/peach striped coastal market & engineering supply stall with crates, brass scale & lantern."""
    clear_scene()
    body = []
    # Stone/timber plinth & plank floor deck
    add_box(body, "DeckBase", (3.25, 0.34, 2.35), (0.0, 0.02, 0.0), STONE, bevel=0.025)
    add_box(body, "DeckPlanks", (3.15, 0.12, 2.25), (0.0, 0.24, 0.0), TIMBER, bevel=0.015)
    # 4 sturdy timber awning posts
    for sx in (-1.42, 1.42):
        for sz in (-0.96, 0.96):
            h = 2.68 if sz < 0 else 2.38
            add_box(body, f"Post_{sx}_{sz}", (0.14, h, 0.14), (sx, 0.28 + h * 0.5, sz), TIMBER_DK, bevel=0.012)
    # Front service counter + mint/brass fascia skirt
    add_box(body, "CounterBody", (2.82, 0.88, 0.72), (0.0, 0.74, 0.58), TIMBER, bevel=0.018)
    add_box(body, "CounterTop", (2.98, 0.10, 0.86), (0.0, 1.22, 0.58), TIMBER_DK, bevel=0.015)
    add_box(body, "CounterTrim", (2.86, 0.24, 0.08), (0.0, 0.92, 0.96), MINT, bevel=0.01)
    # Rear merchandise shelf & stacked goods crates + brass coils/gears
    add_box(body, "BackShelf", (2.75, 1.45, 0.42), (0.0, 1.02, -0.74), TIMBER_DK, bevel=0.015)
    add_box(body, "CrateA", (0.58, 0.48, 0.52), (-0.82, 0.54, -0.15), TIMBER, rot=(0.0, 0.18, 0.0), bevel=0.015)
    add_box(body, "CrateB", (0.52, 0.44, 0.48), (-0.78, 0.98, -0.16), PEACH, rot=(0.0, -0.12, 0.0), bevel=0.015)
    add_cyl(body, "BrassCoil", 0.26, 0.24, (0.68, 1.38, 0.55), BRASS, verts=12)
    add_cyl(body, "CopperKeg", 0.28, 0.56, (0.95, 0.58, -0.10), COPPER, verts=12)
    # Brass market balance scale on counter
    add_cyl(body, "ScalePost", 0.04, 0.42, (-0.15, 1.46, 0.62), BRASS, verts=8)
    add_box(body, "ScaleBeam", (0.48, 0.04, 0.04), (-0.15, 1.66, 0.62), BRASS, bevel=0.005)
    # Sloped alternating peach & mint canvas awning stripes (properly pitched downward toward front +Z!)
    for si in range(7):
        sx = -1.44 + si * 0.48
        mat_s = PEACH if (si % 2 == 0) else MINT
        add_box(body, f"Awning_{si}", (0.47, 0.09, 2.55), (sx, 2.74, 0.04), mat_s, rot=(0.18, 0.0, 0.0), bevel=0.012)
    # Hanging scalloped front valence & warm glowing stall lanterns
    add_box(body, "Valence", (3.32, 0.24, 0.08), (0.0, 2.40, 1.24), ROOF, bevel=0.01)
    for lx in (-1.15, 1.15):
        add_cyl(body, f"StallLamp_{lx}", 0.12, 0.24, (lx, 2.12, 1.02), GLOW, verts=10)
        add_cyl(body, f"StallCap_{lx}", 0.16, 0.07, (lx, 2.26, 1.02), COPPER, verts=10)

    obj_body = join_group(body, "StallBody", (0.0, 0.0, 0.0))
    export_glb("ma6_terraced_stall.glb", [obj_body])


def build_district_signboard():
    """3.2 m riveted iron-and-oak archipelago engineering signboard with spinning brass Rotor_Vane & progress lamps."""
    clear_scene()
    body = []
    # Stone plinth & twin riveted iron standards
    add_box(body, "Plinth", (2.55, 0.46, 0.92), (0.0, 0.06, 0.0), STONE, bevel=0.03)
    add_box(body, "PlinthCap", (2.35, 0.14, 0.78), (0.0, 0.36, 0.0), STONE_LT, bevel=0.02)
    for sx in (-1.02, 1.02):
        add_box(body, f"Pillar_{sx}", (0.16, 2.55, 0.16), (sx, 1.62, 0.0), SOOT, bevel=0.012)
        add_box(body, f"Shoe_{sx}", (0.28, 0.16, 0.28), (sx, 0.50, 0.0), IRON, bevel=0.01)
    # Framed oak & mint signboard cabinet
    add_box(body, "BoardFrame", (2.06, 1.38, 0.22), (0.0, 1.72, 0.0), TIMBER_DK, bevel=0.02)
    add_box(body, "BoardFace", (1.84, 1.16, 0.26), (0.0, 1.72, 0.0), MINT, bevel=0.012)
    add_box(body, "BrassPlate", (1.62, 0.22, 0.28), (0.0, 2.20, 0.0), BRASS, bevel=0.01)
    # Pitched copper weather hood over signboard
    add_box(body, "HoodF", (2.48, 0.10, 0.54), (0.0, 2.74, 0.22), COPPER, rot=(0.34, 0.0, 0.0), bevel=0.012)
    add_box(body, "HoodB", (2.48, 0.10, 0.54), (0.0, 2.74, -0.22), COPPER, rot=(-0.34, 0.0, 0.0), bevel=0.012)
    add_box(body, "HoodRidge", (2.54, 0.14, 0.14), (0.0, 2.86, 0.0), BRASS, bevel=0.01)
    # Twin brass marker lanterns
    for sx in (-1.16, 1.16):
        add_cyl(body, f"SignLamp_{sx}", 0.11, 0.22, (sx, 2.48, 0.0), GLOW, verts=10)
    # Vane mast
    add_cyl(body, "VaneMast", 0.045, 0.55, (0.0, 3.06, 0.0), IRON, verts=8)

    # Axle-pivoted spinning brass anemometer/wind-vane (Rotor_Vane at (0.0, 3.30, 0.0))
    vane = []
    vy = 3.30
    add_cyl(vane, "VaneHub", 0.08, 0.16, (0.0, vy, 0.0), BRASS, verts=10)
    for ai in range(3):
        ang = ai * (2.0 * math.pi / 3.0)
        ex = math.cos(ang) * 0.42
        ez = math.sin(ang) * 0.42
        add_beam_between(vane, f"Arm_{ai}", (0.0, vy, 0.0), (ex, vy, ez), 0.035, IRON, bevel=0.004)
        add_cyl(vane, f"Cup_{ai}", 0.10, 0.12, (ex, vy, ez), COPPER, rot=(math.pi * 0.5, ang, 0.0), verts=10)

    obj_body = join_group(body, "SignboardBody", (0.0, 0.0, 0.0))
    obj_vane = join_group(vane, "Rotor_Vane", (0.0, vy, 0.0))
    export_glb("ma6_district_signboard.glb", [obj_body, obj_vane])


def build_skyline_chimney():
    """6.2 m dieselpunk copper/soot industrial skyline chimney & spinning brass Rotor_Turbine."""
    clear_scene()
    body = []
    # Stone furnace plinth & warm glowing firebox arch
    add_box(body, "FurnaceBase", (2.4, 1.35, 2.4), (0.0, 0.52, 0.0), STONE, bevel=0.04)
    add_box(body, "BaseCap", (2.52, 0.22, 2.52), (0.0, 1.26, 0.0), STONE_LT, bevel=0.025)
    add_box(body, "FireboxGlow", (0.85, 0.62, 0.16), (0.0, 0.68, 1.18), GLOW, bevel=0.015)
    add_box(body, "FireboxFrame", (1.05, 0.80, 0.12), (0.0, 0.68, 1.16), SOOT, bevel=0.015)
    # Tapered riveted iron chimney stack with copper expansion rings
    add_cyl(body, "StackLow", 0.72, 2.25, (0.0, 2.42, 0.0), SOOT, verts=14)
    add_cyl(body, "StackHigh", 0.54, 2.15, (0.0, 4.45, 0.0), IRON, verts=14)
    for ry, rr in ((1.65, 0.78), (2.75, 0.75), (3.60, 0.62), (4.65, 0.58), (5.38, 0.66)):
        add_cyl(body, f"Ring_{ry}", rr, 0.14, (0.0, ry, 0.0), COPPER, verts=14)
    # Side brass pressure header pipe & pressure gauge dome
    add_cyl(body, "SidePipe", 0.16, 2.65, (0.88, 2.55, 0.0), BRASS, verts=10)
    add_box(body, "PipeJoin1", (0.55, 0.16, 0.16), (0.62, 1.85, 0.0), COPPER, bevel=0.01)
    add_box(body, "PipeJoin2", (0.55, 0.16, 0.16), (0.62, 3.45, 0.0), COPPER, bevel=0.01)
    # Mint trim collar & warm crown beacon lamps
    add_cyl(body, "MintCollar", 0.62, 0.24, (0.0, 5.12, 0.0), MINT, verts=14)
    for sx in (-0.72, 0.72):
        add_cyl(body, f"CrownLamp_{sx}", 0.11, 0.22, (sx, 5.15, 0.0), GLOW, verts=10)

    # Axle-pivoted spinning brass Sirocco chimney ventilator turbine (Rotor_Turbine at (0.0, 5.62, 0.0))
    turb = []
    ty = 5.62
    add_cyl(turb, "TurbCore", 0.42, 0.48, (0.0, ty, 0.0), BRASS, verts=12)
    add_cyl(turb, "TurbCap", 0.66, 0.14, (0.0, ty + 0.34, 0.0), COPPER, verts=14)
    add_cyl(turb, "TurbFinial", 0.12, 0.28, (0.0, ty + 0.52, 0.0), BRASS, verts=10)
    for bi in range(8):
        ang = bi * (2.0 * math.pi / 8.0)
        bx = math.cos(ang) * 0.50
        bz = math.sin(ang) * 0.50
        add_box(turb, f"Blade_{bi}", (0.06, 0.52, 0.28), (bx, ty, bz), BRASS, rot=(0.0, -ang + 0.42, 0.0), bevel=0.006)

    obj_body = join_group(body, "ChimneyBody", (0.0, 0.0, 0.0))
    obj_turb = join_group(turb, "Rotor_Turbine", (0.0, ty, 0.0))
    export_glb("ma6_skyline_chimney.glb", [obj_body, obj_turb])


if __name__ == "__main__":
    build_waterwheel_flume()
    build_terraced_stall()
    build_district_signboard()
    build_skyline_chimney()
    print("MA-6 REGIONAL & GROWTH BLENDER ASSETS COMPLETE")
