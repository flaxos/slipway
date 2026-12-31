"""Sprint 07 Studio Ghibli bevelled hero props for Two Wakes (Fleet, Hangar Maintenance & Kiln Crown Lift):
  - hangar_maint_trestle.glb      (Riveted iron-and-oak aircraft maintenance gantry trestle,
                                   chain hoist block, mechanics workbench, oil drip pan & work lamp)
  - kiln_crown_lift_headhouse.glb (Riveted basalt-iron & copper cliff-rim cargo lift headhouse with
                                   twin winding sheaves, timber boarding deck & arrival lantern)
  - fleet_dispatch_chart_board.glb (Burnished brass-and-walnut Fleet Dispatch Chart Stand with pinned
                                   archipelago lanes, weather signal pennants & brass shift clock)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s7.py

Exports single-mesh joined GLBs into game/assets/kit/ using material slot names matched by
KitVisuals.build_hero_prop().
"""
import math
from pathlib import Path
import bpy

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


TIMBER = make_mat("Timber", (0.56, 0.42, 0.29), 0.78, 0.0)
TIMBER_DK = make_mat("TimberDark", (0.35, 0.25, 0.18), 0.86, 0.0)
IRON = make_mat("Iron", (0.24, 0.28, 0.32), 0.56, 0.45)
BRASS = make_mat("Brass", (0.76, 0.52, 0.20), 0.34, 0.72)
COPPER = make_mat("Copper", (0.68, 0.34, 0.19), 0.44, 0.52)
ROOF = make_mat("Roof", (0.70, 0.32, 0.24), 0.84, 0.0)
TEAL = make_mat("TealHull", (0.26, 0.50, 0.48), 0.72, 0.0)
PLASTER = make_mat("Plaster", (0.91, 0.85, 0.74), 0.86, 0.0)
SILK = make_mat("SilkGold", (0.90, 0.72, 0.36), 0.76, 0.0)
GLOW = make_mat("Glow", (1.0, 0.74, 0.30), 0.28, 0.0, 2.2)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(parts, name, size, loc, mat, rot=(0.0, 0.0, 0.0), bevel=0.025):
    # Convert Godot Y-up (x, y, z) & (w, h, d) -> Blender Z-up (x, -z, y) & (w, d, h)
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


def add_cyl(parts, name, r, h, loc, mat, rot=(0.0, 0.0, 0.0), verts=12):
    # Convert Godot Y-up (x, y, z) -> Blender Z-up (x, -z, y); default cylinder stands vertically along Godot +Y
    x, y, z = loc
    rx, ry, rz = rot
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = (rx, -rz, ry)
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def export_joined(parts, filename):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = filename.replace(".glb", "")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out_path = str(OUT / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {out_path} ({len(joined.data.polygons)} tris/polys)")


def build_hangar_maint_trestle():
    clear_scene()
    parts = []
    # Grounded timber skid & iron oil-drip pan
    add_box(parts, "BaseDeck", (4.6, 0.16, 2.8), (0.0, 0.08, 0.0), TIMBER_DK, bevel=0.02)
    add_box(parts, "DripPan", (2.0, 0.08, 1.4), (0.0, 0.19, 0.0), IRON, bevel=0.015)
    # Twin A-frame riveted iron gantry legs spanning 4.2 m
    for sx in (-1.95, 1.95):
        for sz in (-0.95, 0.95):
            tilt = 0.20 if sz < 0.0 else -0.20
            add_box(parts, f"Leg_{sx}_{sz}", (0.18, 3.65, 0.18), (sx, 1.85, sz * 0.62), IRON, rot=(tilt, 0.0, 0.0))
        add_box(parts, f"Tie_{sx}", (0.20, 0.16, 1.95), (sx, 0.30, 0.0), IRON)
        add_box(parts, f"MidBrace_{sx}", (0.16, 0.14, 1.35), (sx, 1.65, 0.0), BRASS)
    # Overhead I-beam trolley gantry & brass chain-hoist block
    add_box(parts, "TopBeam", (4.65, 0.28, 0.26), (0.0, 3.62, 0.0), IRON)
    add_box(parts, "TopFlange", (4.70, 0.08, 0.42), (0.0, 3.76, 0.0), COPPER)
    add_box(parts, "HoistCarriage", (0.72, 0.34, 0.56), (0.0, 3.38, 0.0), BRASS)
    add_cyl(parts, "HoistSheave", 0.24, 0.18, (0.0, 3.06, 0.0), COPPER, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    add_cyl(parts, "HoistChain", 0.04, 1.15, (0.0, 2.42, 0.0), IRON, verts=8)
    add_box(parts, "HoistHook", (0.26, 0.28, 0.14), (0.0, 1.82, 0.0), BRASS)
    # Side mechanics tool bench, spare propeller hub & warm amber inspection lamp
    add_box(parts, "ToolBench", (1.35, 0.14, 0.72), (-1.45, 0.96, 0.95), TIMBER)
    for lx in (-2.02, -0.88):
        add_box(parts, f"BenchLeg_{lx}", (0.10, 0.82, 0.60), (lx, 0.52, 0.95), TIMBER_DK)
    add_box(parts, "ToolChest", (0.58, 0.34, 0.34), (-1.58, 1.20, 0.95), ROOF)
    add_cyl(parts, "OilDrum", 0.28, 0.78, (1.42, 0.55, 0.88), TEAL, verts=12)
    add_cyl(parts, "LampPost", 0.05, 1.65, (1.88, 2.75, -0.85), IRON, verts=8)
    add_cyl(parts, "LampShade", 0.26, 0.10, (1.88, 3.60, -0.85), BRASS, verts=10)
    add_cyl(parts, "LampBulb", 0.15, 0.24, (1.88, 3.44, -0.85), GLOW, verts=10)
    export_joined(parts, "hangar_maint_trestle.glb")


def build_kiln_crown_lift_headhouse():
    clear_scene()
    parts = []
    # Heavy dressed timber-and-iron cliff rim boarding platform (5.6 x 5.2 m, flush top at y=0.0!)
    add_box(parts, "RimDeck", (5.6, 0.36, 5.2), (0.0, -0.18, 0.0), TIMBER, bevel=0.025)
    add_box(parts, "RimFrame", (5.8, 0.42, 0.34), (0.0, -0.22, 2.48), IRON)
    add_box(parts, "RimBack", (5.8, 0.42, 0.34), (0.0, -0.22, -2.48), IRON)
    # Four riveted iron corner columns + pitched copper & terracotta headhouse roof
    for sx in (-2.45, 2.45):
        for sz in (-2.15, 2.15):
            add_box(parts, f"Col_{sx}_{sz}", (0.28, 4.6, 0.28), (sx, 2.30, sz), IRON)
    add_box(parts, "RoofWest", (3.25, 0.18, 5.45), (-1.40, 4.95, 0.0), COPPER, rot=(0.0, 0.0, 0.26))
    add_box(parts, "RoofEast", (3.25, 0.18, 5.45), (1.40, 4.95, 0.0), COPPER, rot=(0.0, 0.0, -0.26))
    add_box(parts, "RidgeCap", (0.28, 0.26, 5.65), (0.0, 5.36, 0.0), BRASS)
    # Twin giant brass winding sheaves & steel hoist drum at the south cliff edge (z = +2.1)
    add_cyl(parts, "MainAxle", 0.14, 4.85, (0.0, 3.95, 1.85), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    for sx in (-1.25, 1.25):
        add_cyl(parts, f"Sheave_{sx}", 0.88, 0.26, (sx, 3.95, 1.85), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
        add_cyl(parts, f"SheaveHub_{sx}", 0.32, 0.34, (sx, 3.95, 1.85), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    # Winding motor housing tucked neatly along east flank so the central north-to-south walk-in path is 100% open!
    add_box(parts, "WinchHouse", (1.05, 1.55, 2.30), (1.88, 0.80, -0.25), ROOF)
    add_cyl(parts, "SteamPipe", 0.14, 2.5, (2.10, 1.95, -0.85), COPPER, verts=10)
    # Side guardrails & warm cliff-rim arrival lanterns
    for sx in (-2.52, 2.52):
        add_box(parts, f"RailTop_{sx}", (0.12, 0.10, 4.30), (sx, 1.12, 0.0), TIMBER_DK)
        add_box(parts, f"RailMid_{sx}", (0.10, 0.08, 4.30), (sx, 0.62, 0.0), TIMBER_DK)
        add_cyl(parts, f"LanternCap_{sx}", 0.24, 0.10, (sx, 3.85, 2.35), BRASS, verts=10)
        add_cyl(parts, f"LanternGlow_{sx}", 0.17, 0.34, (sx, 3.60, 2.35), GLOW, verts=10)
    export_joined(parts, "kiln_crown_lift_headhouse.glb")


def build_fleet_dispatch_chart_board():
    clear_scene()
    parts = []
    # Timber plinth & twin carved walnut/iron A-frame legs
    add_box(parts, "StandBase", (2.6, 0.16, 1.25), (0.0, 0.08, 0.0), TIMBER_DK, bevel=0.02)
    for sx in (-1.05, 1.05):
        add_box(parts, f"Post_{sx}", (0.14, 2.35, 0.16), (sx, 1.25, 0.0), TIMBER_DK)
        add_box(parts, f"FootBrace_{sx}", (0.12, 0.14, 1.05), (sx, 0.22, 0.0), IRON)
    # Slanted archipelago route chart table + upright timetable slate
    add_box(parts, "ChartDesk", (2.35, 0.14, 0.92), (0.0, 1.05, 0.28), TIMBER, rot=(0.24, 0.0, 0.0))
    add_box(parts, "ChartMap", (2.05, 0.04, 0.72), (0.0, 1.13, 0.29), PLASTER, rot=(0.24, 0.0, 0.0), bevel=0.005)
    add_box(parts, "BoardFrame", (2.38, 1.22, 0.16), (0.0, 1.98, -0.10), IRON)
    add_box(parts, "BoardSlate", (2.14, 0.98, 0.19), (0.0, 1.98, -0.10), TEAL, bevel=0.01)
    # Brass timetable pins & shift clock crown
    for px in (-0.75, -0.25, 0.25, 0.75):
        add_cyl(parts, f"Pin_{px}", 0.055, 0.08, (px, 2.15, 0.01), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=8)
        add_box(parts, f"RouteBar_{px}", (0.36, 0.08, 0.04), (px, 1.80, 0.01), SILK, bevel=0.005)
    add_box(parts, "Canopy", (2.75, 0.14, 0.96), (0.0, 2.74, 0.05), ROOF, rot=(0.18, 0.0, 0.0))
    add_cyl(parts, "ClockRim", 0.26, 0.12, (0.0, 2.78, 0.42), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=14)
    add_cyl(parts, "ClockFace", 0.21, 0.13, (0.0, 2.78, 0.43), PLASTER, rot=(math.pi * 0.5, 0.0, 0.0), verts=14)
    for lx in (-0.95, 0.95):
        add_cyl(parts, f"BoardLamp_{lx}", 0.11, 0.22, (lx, 2.52, 0.34), GLOW, verts=10)
    export_joined(parts, "fleet_dispatch_chart_board.glb")


if __name__ == "__main__":
    build_hangar_maint_trestle()
    build_kiln_crown_lift_headhouse()
    build_fleet_dispatch_chart_board()
