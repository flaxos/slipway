"""Sprint 06 Studio Ghibli bevelled hero props for Far Lantern Raft & Low Atoll Reef ("The shared crossing"):
  - far_lantern_kitchen_table.glb  (Communal wooden lantern table, pitched timber canopy,
                                    brass hanging lanterns, crockery bowls & berth-vote slate)
  - far_lantern_hinged_brow.glb    (Hinged timber-and-iron barge gangway brow with brass
                                    knuckle-pins, rope safety stanchions & counterweight posts)
  - atoll_reef_canoe_rack.glb      (Outrigger coral-reef market canoe moored beside a timber
                                    fish-drying rack, woven fish baskets & copper weather vane)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s6.py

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
    # Convert Godot Y-up (x, y, z) & (w, h, d) -> Blender Z-up (x, -z, y) & (w, d, h) so export_yup=True lands upright!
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
    # Convert Godot Y-up (x, y, z) -> Blender Z-up (x, -z, y); default cylinder stands vertically along Godot +Y (Blender +Z)!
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


def build_lantern_kitchen_table():
    clear_scene()
    parts = []
    # Deck apron plinth
    add_box(parts, "Plinth", (5.8, 0.18, 3.6), (0.0, 0.09, 0.0), TIMBER_DK, bevel=0.02)
    # Long communal lantern table + twin benches
    add_box(parts, "TableTop", (4.0, 0.14, 1.35), (0.0, 0.92, 0.0), TIMBER, bevel=0.02)
    for sx in (-1.65, 1.65):
        add_box(parts, f"TableLeg_{sx}", (0.18, 0.78, 1.10), (sx, 0.48, 0.0), TIMBER_DK)
    for sz in (-1.05, 1.05):
        add_box(parts, f"Bench_{sz}", (3.8, 0.10, 0.42), (0.0, 0.52, sz), TIMBER)
        for bx in (-1.45, 0.0, 1.45):
            add_box(parts, f"BenchLeg_{sz}_{bx}", (0.12, 0.40, 0.32), (bx, 0.28, sz), TIMBER_DK)
    # Four corner timber canopy posts + pitched warm terracotta/ochre shelter awning
    for px in (-2.55, 2.55):
        for pz in (-1.52, 1.52):
            add_cyl(parts, f"Post_{px}_{pz}", 0.09, 3.15, (px, 1.65, pz), TIMBER_DK, verts=8)
    add_box(parts, "RoofNorth", (5.65, 0.16, 2.05), (0.0, 3.42, -0.82), ROOF, rot=(0.26, 0.0, 0.0))
    add_box(parts, "RoofSouth", (5.65, 0.16, 2.05), (0.0, 3.42, 0.82), ROOF, rot=(-0.26, 0.0, 0.0))
    add_box(parts, "RidgeBeam", (5.85, 0.18, 0.18), (0.0, 3.74, 0.0), TIMBER_DK)
    # Hanging brass lanterns over the table + copper tea kettle & warm bowls
    for lx in (-1.35, 0.0, 1.35):
        add_cyl(parts, f"LampRod_{lx}", 0.025, 0.85, (lx, 3.18, 0.0), IRON, verts=6)
        add_cyl(parts, f"LampCap_{lx}", 0.24, 0.08, (lx, 2.75, 0.0), BRASS, verts=10)
        add_cyl(parts, f"LampGlass_{lx}", 0.16, 0.28, (lx, 2.56, 0.0), GLOW, verts=10)
    add_cyl(parts, "CopperKettle", 0.22, 0.30, (0.0, 1.14, 0.0), COPPER, verts=12)
    for bx in (-1.1, -0.55, 0.65, 1.2):
        add_cyl(parts, f"Bowl_{bx}", 0.14, 0.10, (bx, 1.04, 0.28 if bx > 0 else -0.24), PLASTER, verts=10)
    # Standing brass-framed berth-vote slate at west end of table
    add_box(parts, "VoteBoard", (0.14, 1.15, 1.45), (-2.42, 1.68, 0.0), IRON)
    add_box(parts, "VoteSlate", (0.17, 0.92, 1.22), (-2.40, 1.68, 0.0), TEAL)
    export_joined(parts, "far_lantern_kitchen_table.glb")


def build_hinged_brow():
    clear_scene()
    parts = []
    # Main timber plank deck (6.0m long along X, 3.2m wide along Z, flush top at y=0.0!)
    add_box(parts, "BrowDeck", (6.0, 0.26, 3.10), (0.0, -0.13, 0.0), TIMBER, bevel=0.02)
    # Cross tread battens
    for xi in range(-5, 6):
        add_box(parts, f"Tread_{xi}", (0.14, 0.05, 2.95), (xi * 0.52, 0.02, 0.0), TIMBER_DK, bevel=0.01)
    # Side iron truss cheeks + hinged brass knuckle-pins at both ends
    for sz in (-1.52, 1.52):
        add_box(parts, f"SideCheek_{sz}", (6.12, 0.36, 0.14), (0.0, -0.05, sz), IRON)
        for ex in (-2.95, 2.95):
            add_cyl(parts, f"HingePin_{sz}_{ex}", 0.16, 0.34, (ex, -0.05, sz), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=10)
        # Rope & iron stanchions
        for px in (-2.6, -0.9, 0.9, 2.6):
            add_cyl(parts, f"Post_{sz}_{px}", 0.055, 1.05, (px, 0.52, sz), IRON, verts=8)
        add_box(parts, f"TopRail_{sz}", (5.4, 0.08, 0.09), (0.0, 1.02, sz), TIMBER)
        add_box(parts, f"MidRope_{sz}", (5.4, 0.05, 0.05), (0.0, 0.56, sz), SILK)
    # Counterweighted brass lift gate posts + warm brow lantern at center
    for sz in (-1.62, 1.62):
        add_cyl(parts, f"GatePost_{sz}", 0.11, 2.65, (0.0, 1.32, sz), TIMBER_DK, verts=8)
    add_box(parts, "OverheadBar", (0.18, 0.18, 3.45), (0.0, 2.62, 0.0), IRON)
    add_box(parts, "BrowLantern", (0.28, 0.34, 0.28), (0.0, 2.34, 0.0), GLOW)
    export_joined(parts, "far_lantern_hinged_brow.glb")


def build_atoll_canoe_rack():
    clear_scene()
    parts = []
    # Timber drying-rack frame + crossbars + hanging coral-reef dried fish & woven baskets
    for rx in (-2.1, 2.1):
        add_cyl(parts, f"RackPost_{rx}", 0.09, 2.55, (rx, 1.28, -1.1), TIMBER_DK, verts=8)
    add_box(parts, "RackTopBar", (4.5, 0.12, 0.12), (0.0, 2.48, -1.1), TIMBER)
    add_box(parts, "RackMidBar", (4.4, 0.09, 0.09), (0.0, 1.72, -1.1), TIMBER)
    for fi in range(-3, 4):
        add_box(parts, f"FishHang_{fi}", (0.20, 0.52, 0.08), (fi * 0.55, 2.12, -1.1), PLASTER if fi % 2 == 0 else TEAL)
    # 3 Woven fish baskets resting under the rack
    for bi, bx in enumerate((-1.25, 0.0, 1.25)):
        add_cyl(parts, f"Basket_{bi}", 0.38, 0.48, (bx, 0.26, -0.55), SILK, verts=10)
        add_cyl(parts, f"BasketRim_{bi}", 0.42, 0.08, (bx, 0.50, -0.55), TIMBER_DK, verts=10)
    # Copper Atoll Weather Vane mast rising above the east rack post
    add_cyl(parts, "VaneMast", 0.06, 2.30, (2.1, 3.45, -1.1), COPPER, verts=8)
    add_box(parts, "VaneArrow", (1.35, 0.10, 0.08), (2.1, 4.48, -1.1), BRASS)
    add_box(parts, "VaneFin", (0.38, 0.36, 0.04), (1.58, 4.48, -1.1), ROOF)
    add_cyl(parts, "VaneBeacon", 0.16, 0.24, (2.1, 4.10, -1.1), GLOW, verts=8)
    # Outrigger Reef Market Canoe moored alongside (z = +1.45)
    add_box(parts, "CanoeHull", (4.8, 0.56, 1.05), (0.0, 0.32, 1.45), TEAL, bevel=0.08)
    add_box(parts, "CanoeBow", (0.95, 0.48, 0.55), (2.65, 0.42, 1.45), COPPER, rot=(0.0, 0.0, 0.28))
    add_box(parts, "CanoeStern", (0.95, 0.48, 0.55), (-2.65, 0.42, 1.45), COPPER, rot=(0.0, 0.0, -0.28))
    for ox in (-1.1, 1.1):
        add_box(parts, f"OutriggerArm_{ox}", (0.10, 0.09, 1.65), (ox, 0.56, 2.25), TIMBER)
    add_cyl(parts, "OutriggerFloat", 0.14, 3.8, (0.0, 0.18, 3.05), TIMBER_DK, rot=(0.0, 0.0, math.pi * 0.5), verts=8)
    add_cyl(parts, "CanoeBasket", 0.34, 0.42, (0.45, 0.72, 1.45), SILK, verts=10)
    export_joined(parts, "atoll_reef_canoe_rack.glb")


if __name__ == "__main__":
    build_lantern_kitchen_table()
    build_hinged_brow()
    build_atoll_canoe_rack()
