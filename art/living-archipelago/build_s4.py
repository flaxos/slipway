"""Sprint 04 Studio Ghibli bevelled hero props for Wren's Grotto & High Loom:
  - wrens_high_loom.glb         (Sora's cliffside High Loom House: plaster/timber bay,
                                 morning-sun clerestory windows, shared front doorway,
                                 interior timber loom frame, bolted brass tension wheel,
                                 and tall copper exhaust chimney visible over the saddle)
  - wrens_silk_drying_frame.glb (Cliff-brow timber silk drying frame with tension beams,
                                 cross-stays, dye vat barrel, and coiled silk bobbins)
  - wrens_funicular_station.glb (Funicular hoist headframe + copper condensate water tank
                                 housing and warm station lantern)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s4.py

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
ROPE = make_mat("Rope", (0.64, 0.54, 0.36), 0.90, 0.0)
IRON = make_mat("Iron", (0.24, 0.28, 0.32), 0.56, 0.45)
BRASS = make_mat("Brass", (0.76, 0.52, 0.20), 0.34, 0.72)
COPPER = make_mat("Copper", (0.68, 0.34, 0.19), 0.44, 0.52)
ROOF = make_mat("Roof", (0.70, 0.32, 0.24), 0.84, 0.0)
GLOW = make_mat("Glow", (1.0, 0.74, 0.30), 0.28, 0.0, 2.0)
SAIL = make_mat("Sail", (0.72, 0.20, 0.15), 0.86, 0.0)
CREAM_SAIL = make_mat("CreamSail", (0.95, 0.90, 0.78), 0.88, 0.0)
SILK_GOLD = make_mat("SilkGold", (0.92, 0.72, 0.28), 0.76, 0.0)
PLASTER = make_mat("Plaster", (0.88, 0.84, 0.74), 0.86, 0.0)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(name, pos, size, mat, rot_deg=(0.0, 0.0, 0.0), bevel=0.024):
    x, y, z = pos
    w, h, d = size
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -z, y))
    obj = bpy.context.object
    obj.name = name
    obj.scale = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    rx, ry, rz = [math.radians(a) for a in rot_deg]
    obj.rotation_euler = (rx, -rz, ry)
    obj.data.materials.append(mat)
    if bevel > 0.0 and min(w, h, d) > bevel * 2.4:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return obj


def add_cyl(name, pos, radius_top, radius_bot, height, mat, segs=12, rot_deg=(0.0, 0.0, 0.0), bevel=0.015):
    x, y, z = pos
    bpy.ops.mesh.primitive_cone_add(
        vertices=segs,
        radius1=radius_bot,
        radius2=radius_top,
        depth=height,
        location=(x, -z, y),
    )
    obj = bpy.context.object
    obj.name = name
    rx, ry, rz = [math.radians(a) for a in rot_deg]
    obj.rotation_euler = (rx, -rz, ry)
    obj.data.materials.append(mat)
    if bevel > 0.0 and min(radius_top, radius_bot, height) > bevel * 2.5:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 1
    return obj


def export_glb(filename):
    bpy.ops.object.select_all(action="SELECT")
    objs = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    if objs:
        for o in objs:
            bpy.context.view_layer.objects.active = o
            for mod in list(o.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / f"{filename}.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )
    clear_scene()


def build_wrens_high_loom():
    """Sora's cliffside High Loom House (origin at terrace floor, shared doorway faces +Z south)."""
    # Heavy stone & timber foundation plinth
    add_box("Plinth", (0.0, 0.35, 0.0), (8.6, 0.70, 6.2), TIMBER_DK, bevel=0.03)
    # Sun-washed plaster main loom hall (recessed doorway on +Z front face)
    add_box("MainBack", (0.0, 2.70, -0.55), (7.8, 4.10, 4.6), PLASTER, bevel=0.04)
    add_box("FrontLeftWall", (-2.55, 2.70, 2.05), (2.7, 4.10, 0.65), PLASTER, bevel=0.03)
    add_box("FrontRightWall", (2.55, 2.70, 2.05), (2.7, 4.10, 0.65), PLASTER, bevel=0.03)
    add_box("DoorHeader", (0.0, 4.05, 2.05), (2.5, 1.40, 0.68), PLASTER, bevel=0.03)
    # Half-timber framing posts & crossbeams
    for px in (-3.85, -1.25, 1.25, 3.85):
        add_box(f"PostF_{px:.1f}", (px, 2.70, 2.38), (0.28, 4.20, 0.28), TIMBER_DK)
        add_box(f"PostB_{px:.1f}", (px, 2.70, -2.82), (0.28, 4.20, 0.28), TIMBER_DK)
    add_box("Lintel", (0.0, 3.42, 2.42), (7.9, 0.26, 0.32), TIMBER)
    add_box("ThresholdStep", (0.0, 0.14, 2.85), (2.8, 0.28, 0.95), TIMBER)
    # Warm doorway overhang awning & crimson/gold woven cloth valance over Sora's shared door!
    add_box("PorchAwning", (0.0, 3.72, 3.15), (3.4, 0.14, 1.65), SAIL, rot_deg=(18.0, 0.0, 0.0), bevel=0.02)
    add_box("PorchValance", (0.0, 3.36, 3.92), (3.42, 0.34, 0.10), SILK_GOLD, bevel=0.015)
    for sx in (-1.52, 1.52):
        add_box(f"AwningBrace_{sx:.1f}", (sx, 3.05, 3.02), (0.14, 1.15, 0.14), TIMBER_DK, rot_deg=(-36.0, 0.0, 0.0))
    # Warm doorway lantern hanging above the shared door
    add_cyl("DoorLanternCap", (0.0, 3.36, 2.85), 0.18, 0.26, 0.18, BRASS, segs=8)
    add_box("DoorLanternGlow", (0.0, 3.06, 2.85), (0.34, 0.42, 0.34), GLOW, bevel=0.02)
    # Interior warm backlit glow & visible timber loom warp beam through open door
    add_box("DoorWarmInterior", (0.0, 2.02, 1.48), (2.25, 2.80, 0.18), GLOW, bevel=0.0)
    add_cyl("LoomWarpRoller", (0.0, 2.15, 1.95), 0.18, 0.18, 2.35, TIMBER, segs=10, rot_deg=(0.0, 0.0, 90.0))
    add_box("LoomSilkSheet", (0.0, 1.68, 2.04), (1.75, 0.96, 0.08), SILK_GOLD, bevel=0.01)
    # Morning-sun clerestory gable roof + glowing east/south loom clerestory windows
    add_box("RoofSouth", (0.0, 5.45, 1.38), (9.0, 0.24, 3.85), ROOF, rot_deg=(24.0, 0.0, 0.0), bevel=0.03)
    add_box("RoofNorth", (0.0, 5.45, -1.48), (9.0, 0.24, 3.85), ROOF, rot_deg=(-24.0, 0.0, 0.0), bevel=0.03)
    add_box("RidgeBeam", (0.0, 6.26, -0.05), (9.1, 0.32, 0.36), TIMBER_DK)
    # Clerestory glowing windows on +X (morning sun) & +Z (cove view)
    for wz in (-1.35, 0.45):
        add_box(f"EastWinFrame_{wz:.1f}", (3.94, 3.05, wz), (0.18, 1.45, 1.25), TIMBER_DK)
        add_box(f"EastWinGlow_{wz:.1f}", (3.98, 3.05, wz), (0.12, 1.15, 0.96), GLOW, bevel=0.01)
    for wx in (-2.65, 2.65):
        add_box(f"FrontWinFrame_{wx:.1f}", (wx, 2.45, 2.42), (1.35, 1.25, 0.18), TIMBER_DK)
        add_box(f"FrontWinGlow_{wx:.1f}", (wx, 2.45, 2.46), (1.06, 0.96, 0.12), GLOW, bevel=0.01)
    # Exterior brass silk-frame tension wheel on west/front pier (visible loom service point!)
    add_cyl("TensionAxle", (-3.98, 2.05, 1.25), 0.12, 0.12, 0.65, IRON, segs=8, rot_deg=(0.0, 0.0, 90.0))
    add_cyl("TensionWheel", (-4.22, 2.05, 1.25), 0.68, 0.68, 0.14, BRASS, segs=14, rot_deg=(0.0, 0.0, 90.0))
    # Tall riveted copper dye-boiler chimney rising +16 m above terrace (visible over the saddle from high flight!)
    add_box("BoilerBase", (-3.35, 1.65, -2.55), (1.85, 2.60, 1.85), IRON, bevel=0.03)
    add_cyl("ChimneyLower", (-3.35, 7.60, -2.55), 0.52, 0.68, 9.6, COPPER, segs=14)
    add_cyl("ChimneyUpper", (-3.35, 14.50, -2.55), 0.40, 0.52, 4.6, COPPER, segs=14)
    for band_y in (4.8, 8.2, 11.8, 15.8):
        add_cyl(f"ChimneyBand_{band_y:.1f}", (-3.35, band_y, -2.55), 0.58, 0.58, 0.24, BRASS, segs=14)
    add_cyl("ChimneyCrown", (-3.35, 16.95, -2.55), 0.62, 0.42, 0.42, IRON, segs=14)
    # Stacked Caldera Silk cloth bolts on porch shelf
    for i, (bx, col_m) in enumerate([(-2.35, SAIL), (-1.90, SILK_GOLD), (2.25, CREAM_SAIL)]):
        add_cyl(f"SilkBolt_{i}", (bx, 0.92, 2.72), 0.20, 0.20, 1.05, col_m, segs=10, rot_deg=(0.0, 0.0, 90.0))
    export_glb("wrens_high_loom")


def build_wrens_silk_drying_frame():
    """Cantilevered cliff-brow timber drying yard rack (8 m span) for fluttering silk flags."""
    add_box("BaseSill", (0.0, 0.14, 0.0), (8.6, 0.28, 1.15), TIMBER_DK)
    for px in (-3.95, 0.0, 3.95):
        add_box(f"Post_{px:.1f}", (px, 2.35, 0.0), (0.28, 4.45, 0.28), TIMBER_DK)
        add_box(f"FootBraceA_{px:.1f}", (px, 0.72, 0.48), (0.16, 1.10, 0.16), TIMBER, rot_deg=(-32.0, 0.0, 0.0))
        add_box(f"FootBraceB_{px:.1f}", (px, 0.72, -0.48), (0.16, 1.10, 0.16), TIMBER, rot_deg=(32.0, 0.0, 0.0))
        add_cyl(f"Finial_{px:.1f}", (px, 4.72, 0.0), 0.16, 0.18, 0.34, BRASS, segs=10)
    # Twin upper tension rails & diagonal crossbars
    add_box("TopBeam", (0.0, 4.42, 0.0), (8.8, 0.26, 0.30), TIMBER)
    add_cyl("UpperLine", (0.0, 4.10, 0.0), 0.04, 0.04, 8.2, ROPE, segs=8, rot_deg=(0.0, 0.0, 90.0))
    add_cyl("LowerLine", (0.0, 1.65, 0.0), 0.035, 0.035, 8.2, ROPE, segs=8, rot_deg=(0.0, 0.0, 90.0))
    # Copper dye vat & timber bench beside the left post
    add_cyl("DyeVat", (-2.65, 0.72, 0.88), 0.56, 0.48, 1.10, COPPER, segs=12)
    add_cyl("DyeBand", (-2.65, 0.92, 0.88), 0.58, 0.58, 0.12, IRON, segs=12)
    add_box("DyeStirPaddle", (-2.55, 1.38, 0.88), (0.10, 1.25, 0.18), TIMBER, rot_deg=(0.0, 0.0, 14.0))
    # Hanging drying yard lantern on center post
    add_box("RackLantern", (0.0, 3.85, 0.34), (0.28, 0.36, 0.28), GLOW)
    export_glb("wrens_silk_drying_frame")


def build_wrens_funicular_station():
    """Funicular hoist station + copper condensate water tank housing."""
    # Heavy riveted timber & iron gantry headframe
    for sx in (-1.85, 1.85):
        add_box(f"LegF_{sx:.1f}", (sx, 2.30, 1.15), (0.28, 4.60, 0.28), IRON)
        add_box(f"LegB_{sx:.1f}", (sx, 2.30, -1.15), (0.28, 4.60, 0.28), IRON)
        add_box(f"SideTie_{sx:.1f}", (sx, 4.45, 0.0), (0.24, 0.26, 2.55), TIMBER_DK)
    add_box("CrownBeam", (0.0, 4.55, 0.0), (4.20, 0.32, 0.42), IRON)
    # Overhead brass hoist sheave drum
    add_cyl("SheaveDrum", (0.0, 4.18, 0.0), 0.62, 0.62, 0.48, BRASS, segs=14, rot_deg=(0.0, 0.0, 90.0))
    add_cyl("SheaveAxle", (0.0, 4.18, 0.0), 0.14, 0.14, 4.05, IRON, segs=10, rot_deg=(0.0, 0.0, 90.0))
    # Slanted terracotta shelter roof over boarding gate
    add_box("StationRoof", (0.0, 4.95, 0.0), (4.65, 0.20, 3.15), ROOF, rot_deg=(10.0, 0.0, 0.0), bevel=0.03)
    # Side copper condensate cistern tank & brass sight pipe
    add_cyl("CondensateTank", (2.85, 1.95, -0.55), 0.88, 0.88, 2.65, COPPER, segs=14)
    add_cyl("TankCap", (2.85, 3.38, -0.55), 0.22, 0.92, 0.38, BRASS, segs=14)
    add_cyl("TankBandA", (2.85, 1.25, -0.55), 0.92, 0.92, 0.14, IRON, segs=14)
    add_cyl("TankBandB", (2.85, 2.55, -0.55), 0.92, 0.92, 0.14, IRON, segs=14)
    add_cyl("StandLegA", (2.45, 0.36, -0.55), 0.14, 0.16, 0.72, TIMBER_DK, segs=8)
    add_cyl("StandLegB", (3.25, 0.36, -0.55), 0.14, 0.16, 0.72, TIMBER_DK, segs=8)
    # Boarding bell & lantern on left post
    add_box("StationLantern", (-1.85, 3.45, 1.44), (0.30, 0.38, 0.30), GLOW)
    add_cyl("StationBell", (-1.85, 2.65, 1.38), 0.14, 0.22, 0.24, BRASS, segs=10)
    export_glb("wrens_funicular_station")


if __name__ == "__main__":
    clear_scene()
    build_wrens_high_loom()
    build_wrens_silk_drying_frame()
    build_wrens_funicular_station()
    print("Exported Sprint 04 GLBs to", OUT)
