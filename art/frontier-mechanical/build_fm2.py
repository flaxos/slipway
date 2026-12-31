"""Frontier Mechanical Expansion · Sprint FM-2 Studio Ghibli bevelled Frontier Freight & Skycar Prop GLBs
with normalized [0.02, 0.98] per-polygon UVs and true axle-pivoted rotating sub-meshes (Rotor_*):
  1. fm_frontier_ore_hopper.glb   (4.6 m iron-and-oak Frontier Crown Ore Chute Hopper with ore mound & Rotor_HeadSheave)
  2. fm_frontier_sky_shelter.glb  (3.6 m timber-and-mint Frontier Skycar Passenger Waiting Shelter with bench, timetable & lantern)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/frontier-mechanical/build_fm2.py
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


def build_frontier_ore_hopper():
    """4.6 m iron-and-oak Frontier Crown Ore Chute Hopper feeding vertical funiculars, with Rotor_HeadSheave."""
    clear_scene()
    body = []
    # Basalt masonry anchor footings & timber crib plinth
    add_box(body, "FootBase", (2.80, 0.36, 2.50), (0.0, 0.02, 0.0), STONE, bevel=0.04)
    add_box(body, "CribDeck", (2.56, 0.14, 2.24), (0.0, 0.25, 0.0), TIMBER, bevel=0.015)

    # 4 heavy oak trestle legs & horizontal tie beams supporting elevated iron ore bin
    for sx in (-1.04, 1.04):
        for sz in (-0.88, 0.88):
            add_beam_between(body, f"Leg_{sx}_{sz}", (sx * 1.06, 0.26, sz * 1.04), (sx * 0.86, 2.65, sz * 0.86), 0.16, TIMBER_DK)
    for gy in (1.28, 2.58):
        for sz in (-0.86, 0.86):
            add_box(body, f"TieX_{gy:.1f}_{sz}", (2.06, 0.14, 0.14), (0.0, gy, sz), TIMBER, bevel=0.012)
        for sx in (-0.90, 0.90):
            add_box(body, f"TieZ_{gy:.1f}_{sx}", (0.14, 0.14, 1.80), (sx, gy, 0.0), TIMBER, bevel=0.012)

    # Tapered riveted iron hopper bin + brass corner straps + piled ore boulders inside mouth
    add_box(body, "BinLower", (1.64, 0.72, 1.48), (0.0, 2.12, 0.0), IRON, bevel=0.025)
    add_box(body, "BinUpper", (2.08, 0.88, 1.86), (0.0, 2.86, 0.0), IRON, bevel=0.025)
    add_box(body, "BinCollar", (2.18, 0.12, 1.96), (0.0, 3.28, 0.0), BRASS, bevel=0.012)
    # Heaped volcanic ore & copper glint chunks inside hopper top
    add_box(body, "OreChunkA", (0.82, 0.44, 0.74), (-0.34, 3.36, -0.18), STONE, rot=(0.15, 0.4, -0.1), bevel=0.05)
    add_box(body, "OreChunkB", (0.76, 0.48, 0.68), (0.36, 3.40, 0.22), COPPER, rot=(-0.18, -0.35, 0.12), bevel=0.05)
    add_box(body, "OreChunkC", (0.58, 0.36, 0.56), (0.02, 3.52, -0.04), BRASS, rot=(0.1, 0.7, 0.18), bevel=0.04)

    # Sloped steel discharge chute extending toward +Z funicular track + brass slide-gate lever
    add_box(body, "ChuteBed", (0.98, 0.12, 1.58), (0.0, 1.52, 1.18), SOOT, rot=(0.42, 0.0, 0.0), bevel=0.014)
    for sx in (-0.50, 0.50):
        add_box(body, f"ChuteWall_{sx}", (0.10, 0.36, 1.58), (sx, 1.70, 1.18), IRON, rot=(0.42, 0.0, 0.0), bevel=0.01)
    add_box(body, "GatePlate", (0.92, 0.52, 0.08), (0.0, 1.98, 0.88), COPPER, bevel=0.01)
    add_beam_between(body, "GateLever", (0.62, 1.85, 0.88), (1.18, 2.38, 1.05), 0.06, BRASS)
    add_cyl(body, "WorkLamp", 0.12, 0.22, (0.95, 2.95, 0.96), GLOW, verts=10)
    add_cyl(body, "WorkLampHood", 0.18, 0.08, (0.95, 3.10, 0.96), COPPER, verts=10)

    # Overhead iron headframe gantry carrying axle-pivoted Rotor_HeadSheave at (0.0, 4.18, 0.0)
    for sx in (-0.52, 0.52):
        add_beam_between(body, f"HeadPostA_{sx}", (sx, 3.25, -0.58), (sx, 4.24, 0.0), 0.10, SOOT)
        add_beam_between(body, f"HeadPostB_{sx}", (sx, 3.25, 0.58), (sx, 4.24, 0.0), 0.10, SOOT)
    add_box(body, "HeadCap", (1.28, 0.12, 0.22), (0.0, 4.30, 0.0), IRON, bevel=0.01)

    sheave = []
    sy = 4.14
    add_cyl(sheave, "SheaveAxle", 0.09, 1.18, (0.0, sy, 0.0), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(sheave, "SheaveRim", 0.56, 0.16, (0.0, sy, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
    add_cyl(sheave, "SheaveHub", 0.22, 0.24, (0.0, sy, 0.0), COPPER, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    for si in range(4):
        ang = si * (math.pi / 4.0)
        add_box(sheave, f"Spoke_{si}", (0.12, 1.02, 0.08), (0.0, sy, 0.0), SOOT, rot=(ang, 0.0, 0.0), bevel=0.006)

    obj_body = join_group(body, "OreHopperBody", (0.0, 0.0, 0.0))
    obj_sheave = join_group(sheave, "Rotor_HeadSheave", (0.0, sy, 0.0))
    export_glb("fm_frontier_ore_hopper.glb", [obj_body, obj_sheave])


def build_frontier_sky_shelter():
    """3.6 m timber-and-mint Frontier Skycar Passenger Waiting Shelter with bench, timetable & warm lantern."""
    clear_scene()
    body = []
    # Basalt paving slab & raised cedar deck
    add_box(body, "StonePlinth", (3.65, 0.30, 2.55), (0.0, 0.02, 0.0), STONE, bevel=0.03)
    add_box(body, "PlankDeck", (3.48, 0.12, 2.38), (0.0, 0.22, 0.0), TIMBER, bevel=0.015)

    # 4 corner timber shelter posts + windbreak rear/side tongue-and-groove wainscoting
    for sx in (-1.56, 1.56):
        for sz in (-1.04, 1.04):
            h = 2.86 if sz < 0 else 2.54
            add_box(body, f"Post_{sx}_{sz}", (0.15, h, 0.15), (sx, 0.26 + h * 0.5, sz), TIMBER_DK, bevel=0.012)
    add_box(body, "BackWallLow", (3.08, 1.24, 0.12), (0.0, 0.90, -1.04), MINT, bevel=0.015)
    add_box(body, "BackWallRail", (3.16, 0.12, 0.18), (0.0, 1.54, -1.04), TIMBER, bevel=0.01)
    for sx in (-1.56, 1.56):
        add_box(body, f"SideWall_{sx}", (0.12, 1.18, 1.96), (sx, 0.88, 0.0), TIMBER, bevel=0.014)
        add_box(body, f"SideTrim_{sx}", (0.15, 0.16, 2.02), (sx, 1.50, 0.0), MINT, bevel=0.01)

    # Sloped mint-and-peach Ghibli striped waiting shelter roof (pitched downward toward front +Z)
    roof_rx = 0.155
    for si in range(6):
        rx_pos = -1.55 + si * 0.62
        mat = MINT if (si % 2 == 0) else PEACH
        add_box(body, f"RoofStripe_{si}", (0.61, 0.12, 2.75), (rx_pos, 2.98, 0.04), mat, rot=(roof_rx, 0.0, 0.0), bevel=0.012)
    add_box(body, "FasciaFront", (3.82, 0.18, 0.10), (0.0, 2.74, 1.38), BRASS, bevel=0.01)
    add_box(body, "RidgeBeam", (3.82, 0.16, 0.18), (0.0, 3.22, -1.24), COPPER, bevel=0.014)

    # Oak passenger waiting bench + brass armrests + mounted Skycar Timetable board + warm hanging lantern
    add_box(body, "BenchSeat", (2.56, 0.10, 0.56), (-0.12, 0.72, -0.58), TIMBER, bevel=0.012)
    add_box(body, "BenchBack", (2.56, 0.48, 0.09), (-0.12, 1.08, -0.86), TIMBER_DK, rot=(-0.12, 0.0, 0.0), bevel=0.01)
    for bx in (-1.18, 0.0, 0.96):
        add_box(body, f"BenchLeg_{bx:.1f}", (0.12, 0.48, 0.48), (bx, 0.48, -0.58), IRON, bevel=0.01)
    add_box(body, "TimetableFrame", (0.78, 0.88, 0.08), (1.02, 2.02, -0.96), BRASS, bevel=0.01)
    add_box(body, "TimetableFace", (0.66, 0.74, 0.06), (1.02, 2.02, -0.92), PEACH, bevel=0.008)
    add_cyl(body, "LampChain", 0.03, 0.34, (0.0, 2.72, 0.36), IRON, verts=8)
    add_cyl(body, "ShelterLantern", 0.15, 0.28, (0.0, 2.46, 0.36), GLOW, verts=10)
    add_cyl(body, "LanternCap", 0.22, 0.09, (0.0, 2.62, 0.36), COPPER, verts=10)

    obj_body = join_group(body, "SkyShelterBody", (0.0, 0.0, 0.0))
    export_glb("fm_frontier_sky_shelter.glb", [obj_body])


if __name__ == "__main__":
    build_frontier_ore_hopper()
    build_frontier_sky_shelter()
