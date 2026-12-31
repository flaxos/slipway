"""Frontier Mechanical Expansion · Sprint FM-3 Studio Ghibli bevelled Frontier Settlement & Defense Prop GLBs
with normalized [0.02, 0.98] per-polygon UVs and true axle-pivoted rotating sub-meshes (Rotor_*):
  1. fm_frontier_flak_bastion.glb  (3.6 m octagonal basalt & soot-iron Frontier Sky-Port Bastion with Rotor_Searchlight)
  2. fm_frontier_trade_kiosk.glb   (3.3 m timber-and-verdigris Frontier Working Landing Trade Kiosk with awning, scales & lantern)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/frontier-mechanical/build_fm3.py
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
STONE = make_mat("BasaltStone", (0.35, 0.37, 0.40), 0.88, 0.04)
STONE_LT = make_mat("MortarStone", (0.52, 0.50, 0.46), 0.86, 0.02)
IRON = make_mat("Iron", (0.24, 0.28, 0.32), 0.54, 0.48)
SOOT = make_mat("SootIron", (0.15, 0.17, 0.19), 0.62, 0.42)
BRASS = make_mat("Brass", (0.79, 0.56, 0.22), 0.32, 0.74)
COPPER = make_mat("Copper", (0.68, 0.35, 0.19), 0.44, 0.52)
ROOF = make_mat("Roof", (0.74, 0.31, 0.22), 0.82, 0.0)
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


def build_frontier_flak_bastion():
    """3.6 m octagonal basalt & riveted soot-iron Frontier Sky-Port Bastion with sweeping Rotor_Searchlight."""
    clear_scene()
    body = []
    # Stepped octagonal basalt foundation plinth & riveted iron gun deck
    add_cyl(body, "BasaltBase", 1.92, 0.70, (0.0, 0.35, 0.0), STONE, verts=8)
    add_cyl(body, "MortarRing", 1.72, 0.24, (0.0, 0.82, 0.0), STONE_LT, verts=8)
    add_cyl(body, "IronDeck", 1.62, 0.22, (0.0, 1.04, 0.0), IRON, verts=8)
    add_cyl(body, "BrassDeckTrim", 1.66, 0.08, (0.0, 1.16, 0.0), BRASS, verts=8)

    # 8 riveted parapet shields & angled timber/iron bracing around the bastion rim
    for i in range(8):
        ang = i * (math.pi / 4.0)
        px = math.cos(ang) * 1.44
        pz = math.sin(ang) * 1.44
        add_box(body, f"Parapet_{i}", (1.02, 0.78, 0.16), (px, 1.54, pz), SOOT if i % 2 == 0 else IRON, rot=(0.0, -ang + math.pi * 0.5, 0.0), bevel=0.018)
        add_box(body, f"Sandbag_{i}", (0.86, 0.22, 0.26), (math.cos(ang) * 1.24, 1.28, math.sin(ang) * 1.24), PEACH, rot=(0.0, -ang + math.pi * 0.5, 0.0), bevel=0.03)
        if i % 2 == 0:
            add_box(body, f"CornerPost_{i}", (0.18, 0.94, 0.18), (math.cos(ang + 0.39) * 1.52, 1.58, math.sin(ang + 0.39) * 1.52), MINT, rot=(0.0, -ang, 0.0), bevel=0.014)

    # Ammo lockers, brass rangefinder dial & central pedestal column supporting the searchlight turret
    add_box(body, "AmmoLockerL", (0.76, 0.54, 0.44), (-0.84, 1.42, -0.54), TIMBER_DK, rot=(0.0, 0.35, 0.0), bevel=0.015)
    add_box(body, "AmmoLockerR", (0.76, 0.54, 0.44), (0.84, 1.42, -0.54), TIMBER_DK, rot=(0.0, -0.35, 0.0), bevel=0.015)
    add_cyl(body, "PedestalBase", 0.56, 0.95, (0.0, 1.62, 0.0), SOOT, verts=12)
    add_cyl(body, "PedestalCollar", 0.64, 0.16, (0.0, 2.12, 0.0), BRASS, verts=12)
    add_cyl(body, "PedestalBearing", 0.42, 0.26, (0.0, 2.28, 0.0), COPPER, verts=12)

    # Sweeping brass searchlight & rangefinder turret head pivoted cleanly on Y axis at (0.0, 2.42, 0.0)
    rotor = []
    ry = 2.42
    add_cyl(rotor, "TurretRing", 0.48, 0.14, (0.0, ry + 0.06, 0.0), IRON, verts=12)
    for sx in (-0.36, 0.36):
        add_box(rotor, f"YokeArm_{sx}", (0.10, 0.72, 0.22), (sx, ry + 0.46, 0.0), BRASS, bevel=0.012)
    # Searchlight drum tilted slightly upward to sweep sky corridors (+Z forward)
    add_cyl(rotor, "LampDrum", 0.36, 0.64, (0.0, ry + 0.80, 0.06), COPPER, rot=(math.pi * 0.5 - 0.28, 0.0, 0.0), verts=14)
    add_cyl(rotor, "LampBezel", 0.41, 0.12, (0.0, ry + 0.90, 0.38), BRASS, rot=(math.pi * 0.5 - 0.28, 0.0, 0.0), verts=14)
    add_cyl(rotor, "LampLensGlow", 0.33, 0.06, (0.0, ry + 0.91, 0.42), GLOW, rot=(math.pi * 0.5 - 0.28, 0.0, 0.0), verts=14)
    add_cyl(rotor, "LampRearCap", 0.28, 0.18, (0.0, ry + 0.70, -0.26), SOOT, rot=(math.pi * 0.5 - 0.28, 0.0, 0.0), verts=12)
    # Coaxial twin spotter/flak indicator barrels flanking the searchlight cradle
    for sx in (-0.50, 0.50):
        add_cyl(rotor, f"Barrel_{sx}", 0.055, 0.92, (sx, ry + 0.68, 0.32), SOOT, rot=(math.pi * 0.5 - 0.28, 0.0, 0.0), verts=10)
        add_cyl(rotor, f"MuzzleRing_{sx}", 0.075, 0.10, (sx, ry + 0.80, 0.74), BRASS, rot=(math.pi * 0.5 - 0.28, 0.0, 0.0), verts=10)

    obj_body = join_group(body, "FlakBastionBody", (0.0, 0.0, 0.0))
    obj_rotor = join_group(rotor, "Rotor_Searchlight", (0.0, ry, 0.0))
    export_glb("fm_frontier_flak_bastion.glb", [obj_body, obj_rotor])


def build_frontier_trade_kiosk():
    """3.3 m timber-and-verdigris Frontier Working Landing Trade Kiosk with striped awning, scales, goods & lantern."""
    clear_scene()
    body = []
    # Basalt kerb foundation & planked market deck
    add_box(body, "StonePlinth", (3.60, 0.28, 2.40), (0.0, 0.14, 0.0), STONE, bevel=0.03)
    add_box(body, "TimberDeck", (3.42, 0.12, 2.22), (0.0, 0.34, 0.0), TIMBER, bevel=0.014)

    # Front counter apron with verdigris painted panels + oak countertop
    add_box(body, "CounterBody", (3.12, 0.94, 0.64), (0.0, 0.86, 0.66), MINT, bevel=0.018)
    add_box(body, "CounterTop", (3.32, 0.10, 0.84), (0.0, 1.38, 0.66), TIMBER, bevel=0.014)
    add_box(body, "CounterTrim", (3.18, 0.10, 0.08), (0.0, 0.44, 0.98), TIMBER_DK, bevel=0.01)

    # Back timber wall & goods shelving rack
    add_box(body, "BackWall", (3.12, 2.38, 0.14), (0.0, 1.58, -0.96), TIMBER_DK, bevel=0.016)
    for sy in (1.18, 1.82):
        add_box(body, f"Shelf_{sy:.1f}", (2.88, 0.08, 0.44), (0.0, sy, -0.68), TIMBER, bevel=0.01)

    # 4 corner chamfered timber posts supporting pitched striped awning roof
    for sx in (-1.52, 1.52):
        for sz in (-0.94, 0.94):
            h = 2.84 if sz < 0 else 2.46
            add_box(body, f"Post_{sx}_{sz}", (0.14, h, 0.14), (sx, 0.38 + h * 0.5, sz), TIMBER_DK, bevel=0.012)
        add_beam_between(body, f"KneeBrace_{sx}", (sx, 2.18, 0.94), (sx, 2.68, 0.32), 0.09, TIMBER)

    # 6 alternating mint-and-peach Ghibli market awning slats + brass fascia + copper ridge
    roof_rx = 0.175
    for si in range(6):
        rx_pos = -1.50 + si * 0.60
        mat = MINT if (si % 2 == 0) else PEACH
        add_box(body, f"AwningStripe_{si}", (0.59, 0.12, 2.68), (rx_pos, 2.94, 0.08), mat, rot=(roof_rx, 0.0, 0.0), bevel=0.012)
    add_box(body, "AwningFascia", (3.74, 0.20, 0.10), (0.0, 2.68, 1.38), ROOF, bevel=0.012)
    add_box(body, "RidgeCap", (3.74, 0.16, 0.18), (0.0, 3.18, -1.16), COPPER, bevel=0.012)

    # Counter brass merchant scale, rolled Caldera silk bolts & Frontier volcanic ore crates
    add_cyl(body, "ScaleBase", 0.14, 0.08, (-0.72, 1.46, 0.66), BRASS, verts=10)
    add_cyl(body, "ScalePost", 0.03, 0.42, (-0.72, 1.68, 0.66), BRASS, verts=8)
    add_box(body, "ScaleBeam", (0.46, 0.04, 0.04), (-0.72, 1.88, 0.66), BRASS, bevel=0.005)
    for ox in (-0.94, -0.50):
        add_cyl(body, f"ScalePan_{ox:.1f}", 0.10, 0.03, (ox, 1.62, 0.66), COPPER, verts=10)
    for bi, bmat in enumerate([ROOF, PEACH, MINT]):
        add_cyl(body, f"SilkBolt_{bi}", 0.14, 0.72, (0.45 + bi * 0.34, 1.56, 0.62), bmat, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    for ci in range(3):
        add_box(body, f"ShelfCrate_{ci}", (0.58, 0.44, 0.40), (-0.92 + ci * 0.92, 1.44, -0.68), TIMBER if ci != 1 else IRON, bevel=0.014)
    add_box(body, "OreBin", (0.64, 0.42, 0.42), (-0.82, 2.08, -0.68), SOOT, bevel=0.014)
    add_box(body, "BrassPartsBox", (0.64, 0.36, 0.40), (0.78, 2.05, -0.68), BRASS, bevel=0.014)

    # Hanging amber merchant lantern under the front awning eaves
    add_cyl(body, "LanternHook", 0.03, 0.28, (0.0, 2.52, 1.18), IRON, verts=8)
    add_cyl(body, "LanternGlow", 0.16, 0.30, (0.0, 2.26, 1.18), GLOW, verts=10)
    add_cyl(body, "LanternCap", 0.24, 0.09, (0.0, 2.43, 1.18), COPPER, verts=10)
    add_cyl(body, "LanternBase", 0.18, 0.06, (0.0, 2.08, 1.18), BRASS, verts=10)

    obj_body = join_group(body, "TradeKioskBody", (0.0, 0.0, 0.0))
    export_glb("fm_frontier_trade_kiosk.glb", [obj_body])


if __name__ == "__main__":
    build_frontier_flak_bastion()
    build_frontier_trade_kiosk()
