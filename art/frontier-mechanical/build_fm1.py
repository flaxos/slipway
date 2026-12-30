"""Frontier Mechanical Expansion · Sprint FM-1 Studio Ghibli bevelled Frontier Foundations & Biome Power GLBs
with normalized [0.02, 0.98] per-polygon UVs and true axle-pivoted rotating sub-meshes (Rotor_*):
  1. fm_frontier_survey_pylon.glb   (5.4 m riveted iron-and-oak Frontier Survey Beacon with mint lantern & Rotor_Anemometer)
  2. fm_geothermal_vent_flume.glb   (5.8 m Caldera basalt-and-copper geothermal hot-spring flume & Rotor_VentWheel)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/frontier-mechanical/build_fm1.py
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
STONE = make_mat("BasaltStone", (0.34, 0.36, 0.39), 0.88, 0.04)
STONE_LT = make_mat("MortarStone", (0.52, 0.50, 0.46), 0.86, 0.02)
IRON = make_mat("Iron", (0.23, 0.27, 0.31), 0.54, 0.48)
SOOT = make_mat("SootIron", (0.15, 0.17, 0.19), 0.62, 0.42)
BRASS = make_mat("Brass", (0.79, 0.56, 0.22), 0.32, 0.74)
COPPER = make_mat("Copper", (0.68, 0.35, 0.19), 0.44, 0.52)
MINT = make_mat("MintTrim", (0.28, 0.66, 0.58), 0.68, 0.06)
PEACH = make_mat("PeachCanvas", (0.91, 0.74, 0.56), 0.82, 0.0)
CORAL = make_mat("Coral", (0.34, 0.95, 0.84), 0.26, 0.0, 2.0)
WATER = make_mat("FlumeWater", (0.24, 0.82, 0.80), 0.16, 0.08, 0.42)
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
    print(f"EXPORTED {out_path.name:32s} | objs={len(objs)} | polys={tris:5d} | {out_path.stat().st_size // 1024:4d} KB")


def build_frontier_survey_pylon():
    """5.4 m riveted iron-and-oak Frontier Survey Beacon with mint signal lantern, surveyor desk & Rotor_Anemometer."""
    clear_scene()
    body = []
    # Stepped basalt & timber footing plinth (embedded -0.25 m to sit flush on coastal piers or ledges)
    add_box(body, "PlinthBase", (2.10, 0.45, 2.10), (0.0, 0.02, 0.0), STONE, bevel=0.04)
    add_box(body, "PlinthDeck", (1.82, 0.16, 1.82), (0.0, 0.30, 0.0), TIMBER, bevel=0.015)

    # Tapered 4-leg oak & iron lattice tower up to y=4.15 m
    corners_bot = [(-0.74, 0.34, -0.74), (0.74, 0.34, -0.74), (0.74, 0.34, 0.74), (-0.74, 0.34, 0.74)]
    corners_top = [(-0.36, 4.15, -0.36), (0.36, 4.15, -0.36), (0.36, 4.15, 0.36), (-0.36, 4.15, 0.36)]
    for ci in range(4):
        add_beam_between(body, f"Leg_{ci}", corners_bot[ci], corners_top[ci], 0.13, TIMBER_DK)
    # Two iron collar rings & cross-braces
    for ring_y, hw in ((1.65, 0.60), (2.95, 0.48), (4.12, 0.40)):
        add_box(body, f"CollarN_{ring_y:.1f}", (hw * 2.1, 0.11, 0.10), (0.0, ring_y, -hw), IRON, bevel=0.01)
        add_box(body, f"CollarS_{ring_y:.1f}", (hw * 2.1, 0.11, 0.10), (0.0, ring_y, hw), IRON, bevel=0.01)
        add_box(body, f"CollarW_{ring_y:.1f}", (0.10, 0.11, hw * 2.1), (-hw, ring_y, 0.0), IRON, bevel=0.01)
        add_box(body, f"CollarE_{ring_y:.1f}", (0.10, 0.11, hw * 2.1), (hw, ring_y, 0.0), IRON, bevel=0.01)
    # Diagonal iron tension struts on front & back faces
    for sz in (-0.60, 0.60):
        add_beam_between(body, f"DiagA_{sz:.1f}", (-0.66, 0.55, sz), (0.52, 2.85, sz * 0.8), 0.065, SOOT)
        add_beam_between(body, f"DiagB_{sz:.1f}", (0.66, 0.55, sz), (-0.52, 2.85, sz * 0.8), 0.065, SOOT)

    # Riveted brass-and-mint surveyor instrument chest mounted at chest height on front face
    add_box(body, "SurveyChest", (0.86, 0.64, 0.46), (0.0, 1.32, 0.72), MINT, bevel=0.018)
    add_box(body, "ChestLid", (0.92, 0.10, 0.52), (0.0, 1.66, 0.72), TIMBER, rot=(0.14, 0.0, 0.0), bevel=0.012)
    add_cyl(body, "BrassTheodolite", 0.14, 0.36, (0.0, 1.92, 0.72), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    add_box(body, "SurveySign", (1.05, 0.38, 0.08), (0.0, 2.55, 0.58), PEACH, bevel=0.012)
    add_box(body, "SignFrame", (1.12, 0.44, 0.05), (0.0, 2.55, 0.54), BRASS, bevel=0.008)

    # Top observation gallery + glowing mint Frontier Signal Lantern cage + copper hood
    add_box(body, "GalleryDeck", (1.12, 0.14, 1.12), (0.0, 4.18, 0.0), TIMBER, bevel=0.015)
    add_cyl(body, "SignalCore", 0.28, 0.58, (0.0, 4.56, 0.0), CORAL, verts=12)
    for ai in range(4):
        ang = ai * (math.pi * 0.5) + math.pi * 0.25
        add_box(body, f"CageBar_{ai}", (0.06, 0.64, 0.06), (math.cos(ang) * 0.33, 4.56, math.sin(ang) * 0.33), IRON, bevel=0.005)
    add_cyl(body, "LanternHood", 0.48, 0.20, (0.0, 4.94, 0.0), COPPER, verts=12)
    add_cyl(body, "AnemSpindle", 0.05, 0.48, (0.0, 5.16, 0.0), BRASS, verts=10)
    # Warm side amber pilot lamp & peach windsock yardarm
    add_beam_between(body, "Yardarm", (0.0, 3.65, 0.0), (1.28, 3.78, 0.0), 0.07, TIMBER_DK)
    add_cyl(body, "YardLamp", 0.12, 0.22, (1.18, 3.55, 0.0), GLOW, verts=10)
    add_box(body, "WindPennantA", (0.52, 0.26, 0.05), (0.68, 3.52, 0.0), PEACH, rot=(0.0, 0.0, -0.08), bevel=0.008)
    add_box(body, "WindPennantB", (0.36, 0.20, 0.05), (0.98, 3.46, 0.0), MINT, rot=(0.0, 0.0, -0.12), bevel=0.008)

    # Axle-pivoted 4-cup brass anemometer rotor spinning around Y at (0.0, 5.34, 0.0)
    rotor = []
    ry = 5.34
    add_cyl(rotor, "AnemHub", 0.11, 0.14, (0.0, ry, 0.0), BRASS, verts=12)
    for ci in range(4):
        ang = ci * (math.pi * 0.5)
        cx, cz = math.cos(ang) * 0.56, math.sin(ang) * 0.56
        add_beam_between(rotor, f"Arm_{ci}", (0.0, ry, 0.0), (cx, ry, cz), 0.04, IRON, bevel=0.004)
        add_cyl(rotor, f"Cup_{ci}", 0.14, 0.12, (cx, ry, cz), COPPER, rot=(math.pi * 0.5, ang, 0.0), verts=10)

    obj_body = join_group(body, "SurveyPylonBody", (0.0, 0.0, 0.0))
    obj_rotor = join_group(rotor, "Rotor_Anemometer", (0.0, ry, 0.0))
    export_glb("fm_frontier_survey_pylon.glb", [obj_body, obj_rotor])


def build_geothermal_vent_flume():
    """5.8 m Caldera volcanic basalt-and-copper geothermal hot-spring vent trough & Rotor_VentWheel."""
    clear_scene()
    body = []
    # Volcanic basalt caldera manifold & boiling intake stone masonry (-Z)
    add_box(body, "VentMasonry", (2.45, 2.35, 1.95), (0.0, 1.05, -2.05), STONE, bevel=0.06)
    add_box(body, "VentCapStone", (2.60, 0.24, 2.10), (0.0, 2.28, -2.05), STONE_LT, bevel=0.03)
    # Riveted copper geothermal steam chimney rising from intake manifold
    add_cyl(body, "SteamStack", 0.44, 2.35, (-0.58, 3.42, -2.20), COPPER, verts=14)
    add_cyl(body, "StackCollarA", 0.52, 0.14, (-0.58, 2.85, -2.20), BRASS, verts=14)
    add_cyl(body, "StackCollarB", 0.52, 0.14, (-0.58, 4.10, -2.20), BRASS, verts=14)
    add_cyl(body, "StackCrown", 0.56, 0.18, (-0.58, 4.62, -2.20), SOOT, verts=14)
    # Pressure relief manifold & brass gauge face on right side of intake
    add_cyl(body, "SteamDome", 0.42, 0.65, (0.64, 2.70, -2.00), IRON, verts=12)
    add_cyl(body, "PressureDial", 0.22, 0.08, (0.64, 2.88, -1.58), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    add_cyl(body, "BoilerLamp", 0.13, 0.24, (1.02, 2.65, -1.50), GLOW, verts=10)

    # Sloped copper-lined basalt flume channel carrying superheated turquoise water toward splash basin (+Z)
    add_box(body, "SplashBasin", (2.55, 0.52, 2.30), (0.0, 0.14, 1.95), STONE, bevel=0.04)
    add_box(body, "BasinWater", (2.15, 0.18, 1.90), (0.0, 0.36, 1.95), WATER, bevel=0.01)
    for bi, bz in enumerate((-0.70, 0.85)):
        ht = 2.60 - (bz + 0.70) * 0.14
        for sx in (-0.82, 0.82):
            add_beam_between(body, f"BentLeg_{bi}_{sx}", (sx * 1.12, -0.30, bz), (sx * 0.70, ht, bz), 0.15, TIMBER_DK)
        add_box(body, f"BentCap_{bi}", (1.88, 0.16, 0.20), (0.0, ht, bz), IRON, bevel=0.012)
    slope_rx = 0.13
    add_box(body, "FlumeBed", (1.32, 0.16, 3.85), (0.0, 2.52, 0.05), COPPER, rot=(slope_rx, 0.0, 0.0), bevel=0.015)
    for sx in (-0.66, 0.66):
        add_box(body, f"FlumeSide_{sx}", (0.14, 0.58, 3.85), (sx, 2.82, 0.05), IRON, rot=(slope_rx, 0.0, 0.0), bevel=0.014)
    add_box(body, "GeothermalStream", (1.06, 0.18, 3.80), (0.0, 2.70, 0.05), WATER, rot=(slope_rx, 0.0, 0.0), bevel=0.01)
    add_box(body, "GeothermalCascade", (0.98, 2.10, 0.24), (0.0, 1.48, 2.02), WATER, rot=(-0.18, 0.0, 0.0), bevel=0.02)

    # Axle-pivoted 8-blade copper geothermal impulse wheel spinning around X at (0.0, 1.42, 1.82)
    wheel = []
    wy, wz = 1.42, 1.82
    add_cyl(wheel, "VentAxle", 0.11, 1.72, (0.0, wy, wz), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    for sx in (-0.52, 0.52):
        add_cyl(wheel, f"WheelRim_{sx}", 0.94, 0.08, (sx, wy, wz), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
    for pi in range(8):
        ang = pi * (2.0 * math.pi / 8.0)
        py = wy + math.sin(ang) * 0.84
        pz = wz + math.cos(ang) * 0.84
        add_box(wheel, f"VentBlade_{pi}", (0.98, 0.07, 0.34), (0.0, py, pz), COPPER, rot=(-ang, 0.0, 0.0), bevel=0.008)
    for sp in range(4):
        a = sp * (math.pi / 4.0)
        add_box(wheel, f"VentSpoke_{sp}", (0.10, 1.78, 0.09), (0.0, wy, wz), SOOT, rot=(a, 0.0, 0.0), bevel=0.008)

    obj_body = join_group(body, "GeothermalFlumeBody", (0.0, 0.0, 0.0))
    obj_wheel = join_group(wheel, "Rotor_VentWheel", (0.0, wy, wz))
    export_glb("fm_geothermal_vent_flume.glb", [obj_body, obj_wheel])


if __name__ == "__main__":
    build_frontier_survey_pylon()
    build_geothermal_vent_flume()
