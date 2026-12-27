"""Sprint 05 Studio Ghibli bevelled hero props for Kiln Bay ("The caldera breathes"):
  - kiln_ore_incline_skip.glb   (Riveted iron & timber inclined volcanic ore skip car,
                                 flanged wheel trucks, glowing amber headlamp & ore heap)
  - kiln_feed_pump_casting.glb  (Heavy cast-brass & iron feed-pump turbine casing lashed on
                                 a buoyant copper-pontoon recovery cradle with tow eye & lamp)
  - kiln_fuel_hulk_still.glb    (Copper fractionating fuel still column, brass pressure dome,
                                 condenser pipes & vermilion/brass sealed fuel drum rack)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s5.py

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
GLOW = make_mat("Glow", (1.0, 0.74, 0.30), 0.28, 0.0, 2.2)
SAIL = make_mat("Sail", (0.72, 0.20, 0.15), 0.86, 0.0)
ROPE = make_mat("Rope", (0.64, 0.54, 0.36), 0.90, 0.0)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(name, pos, size, mat, rot_deg=(0.0, 0.0, 0.0), bevel=0.024):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=pos)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    return obj


def add_cyl(name, pos, radius, depth, mat, rot_deg=(0.0, 0.0, 0.0), verts=14, bevel=0.014):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=pos)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    return obj


def export_joined(objs, filename):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = filename.replace(".glb", "")
    bpy.ops.object.shade_flat()
    out_path = str(OUT / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_materials="EXPORT",
        export_apply=True,
    )
    print(f"Exported {out_path} ({len(joined.data.polygons)} tris/polys)")


def build_kiln_ore_incline_skip():
    """Diagonal ore incline skip car (~2.8 x 2.0 x 3.6 m) with flanged wheels, ore heap & brass headlamp."""
    clear_scene()
    objs = []
    # Heavy chassis frame
    objs.append(add_box("Chassis", (0.0, 0.42, 0.0), (2.2, 0.24, 3.2), IRON, bevel=0.025))
    for sx in (-0.98, 0.98):
        for sy in (-1.05, 1.05):
            objs.append(add_cyl(f"Wheel_{sx}_{sy}", (sx, 0.32, sy), 0.34, 0.18, IRON, (0, 90, 0), verts=12, bevel=0.01))
            objs.append(add_cyl(f"Hub_{sx}_{sy}", (sx * 1.05, 0.32, sy), 0.14, 0.24, BRASS, (0, 90, 0), verts=10, bevel=0.008))
    # Riveted iron skip hopper body + timber bumper rails
    objs.append(add_box("HopperBase", (0.0, 1.02, 0.0), (2.1, 1.05, 2.75), IRON, bevel=0.03))
    objs.append(add_box("HopperRim", (0.0, 1.58, 0.0), (2.34, 0.18, 3.02), COPPER, bevel=0.022))
    for sy in (-1.52, 1.52):
        objs.append(add_box(f"Bumper_{sy}", (0.0, 0.50, sy), (2.35, 0.22, 0.22), TIMBER_DK, bevel=0.02))
    # Diagonal volcanic ore mound inside hopper
    objs.append(add_box("OreHeapA", (0.0, 1.72, 0.15), (1.72, 0.56, 2.15), TIMBER_DK, (4, 0, 8), bevel=0.08))
    objs.append(add_box("OreHeapB", (0.28, 1.88, -0.35), (1.05, 0.42, 1.15), COPPER, (-6, 12, -10), bevel=0.06))
    # Tow yoke + glowing warm amber shift headlamp on uphill nose
    objs.append(add_box("YokeBar", (0.0, 1.25, -1.55), (0.95, 0.14, 0.16), BRASS, bevel=0.012))
    objs.append(add_cyl("LampCowl", (0.0, 1.38, -1.60), 0.26, 0.32, COPPER, (90, 0, 0), verts=12, bevel=0.012))
    objs.append(add_cyl("LampLens", (0.0, 1.38, -1.78), 0.21, 0.10, GLOW, (90, 0, 0), verts=12, bevel=0.006))
    export_joined(objs, "kiln_ore_incline_skip.glb")


def build_kiln_feed_pump_casting():
    """Buoyant cast-brass & iron feed-pump turbine casing on twin copper pontoons (~4.4 x 2.6 x 3.2 m)."""
    clear_scene()
    objs = []
    # Twin copper salvage pontoons + timber cross-deck cradle
    for sy in (-1.22, 1.22):
        objs.append(add_cyl(f"Pontoon_{sy}", (0.0, 0.18, sy), 0.46, 4.2, COPPER, (0, 90, 0), verts=14, bevel=0.03))
        for bx in (-1.35, 0.0, 1.35):
            objs.append(add_cyl(f"Band_{sy}_{bx}", (bx, 0.18, sy), 0.49, 0.14, IRON, (0, 90, 0), verts=14, bevel=0.01))
    objs.append(add_box("CradleDeck", (0.0, 0.58, 0.0), (3.65, 0.22, 2.85), TIMBER, bevel=0.025))
    objs.append(add_box("CradleSkidsL", (0.0, 0.72, -0.78), (3.1, 0.22, 0.24), TIMBER_DK, bevel=0.018))
    objs.append(add_box("CradleSkidsR", (0.0, 0.72, 0.78), (3.1, 0.22, 0.24), TIMBER_DK, bevel=0.018))
    # Heavy cast-iron & burnished brass volcanic feed-pump turbine volute + manifold flanges
    objs.append(add_box("PumpBed", (0.0, 1.02, 0.0), (2.75, 0.46, 1.85), IRON, bevel=0.03))
    objs.append(add_cyl("PumpVolute", (-0.18, 1.62, 0.0), 0.88, 1.18, BRASS, (90, 0, 0), verts=16, bevel=0.03))
    objs.append(add_cyl("PumpAxle", (-0.18, 1.62, 0.0), 0.34, 1.68, IRON, (90, 0, 0), verts=12, bevel=0.015))
    for rx in (-0.85, 0.55):
        objs.append(add_cyl(f"Cylinder_{rx}", (rx, 1.52, 0.0), 0.42, 0.96, COPPER, (0, 0, 0), verts=14, bevel=0.02))
        objs.append(add_cyl(f"Flange_{rx}", (rx, 2.02, 0.0), 0.50, 0.14, BRASS, (0, 0, 0), verts=14, bevel=0.012))
    # Lashing ropes + forward brass tow eye + glowing amber salvage beacon
    for lx in (-0.95, 0.95):
        objs.append(add_box(f"Lashing_{lx}", (lx, 1.22, 0.0), (0.12, 1.25, 2.30), ROPE, bevel=0.01))
    objs.append(add_box("TowCleat", (1.92, 0.82, 0.0), (0.52, 0.22, 0.46), BRASS, bevel=0.015))
    objs.append(add_cyl("BeaconPost", (1.52, 1.55, 0.0), 0.09, 1.75, IRON, verts=8, bevel=0.006))
    objs.append(add_box("BeaconLamp", (1.52, 2.48, 0.0), (0.48, 0.54, 0.48), GLOW, bevel=0.02))
    export_joined(objs, "kiln_feed_pump_casting.glb")


def build_kiln_fuel_hulk_still():
    """Copper ore-to-fuel fractionating still + condenser tank & vermilion drum rack (~6.4 x 5.4 x 4.2 m)."""
    clear_scene()
    objs = []
    # Timber & iron machinery skid deck
    objs.append(add_box("SkidDeck", (0.0, 0.26, 0.0), (6.4, 0.52, 4.2), TIMBER_DK, bevel=0.03))
    # Copper fractionating column + firebox base + brass pressure dome
    objs.append(add_box("Firebox", (-1.8, 1.25, -0.35), (2.1, 1.65, 2.1), IRON, bevel=0.03))
    objs.append(add_box("FireboxGlow", (-1.8, 1.05, 0.72), (0.95, 0.65, 0.12), GLOW, bevel=0.012))
    objs.append(add_cyl("StillColumn", (-1.8, 3.25, -0.35), 0.84, 2.85, COPPER, verts=16, bevel=0.028))
    for hz in (2.35, 3.25, 4.15):
        objs.append(add_cyl(f"StillRing_{hz}", (-1.8, hz, -0.35), 0.90, 0.14, BRASS, verts=16, bevel=0.01))
    objs.append(add_cyl("PressureDome", (-1.8, 4.82, -0.35), 0.58, 0.68, BRASS, verts=14, bevel=0.03))
    # Overhead copper condenser arch pipe -> settling tank
    objs.append(add_cyl("CondPipeUp", (-0.55, 4.65, -0.35), 0.20, 2.45, COPPER, (0, 90, 0), verts=10, bevel=0.01))
    objs.append(add_cyl("CondPipeDn", (0.65, 3.35, -0.35), 0.20, 2.65, COPPER, verts=10, bevel=0.01))
    objs.append(add_cyl("CondTank", (0.65, 1.62, -0.35), 0.92, 2.25, IRON, verts=14, bevel=0.025))
    objs.append(add_cyl("CondCap", (0.65, 2.78, -0.35), 0.96, 0.16, BRASS, verts=14, bevel=0.01))
    # Sealed Fuel Drum Rack on starboard deck (4 upright vermilion/brass drums)
    objs.append(add_box("DrumRack", (2.15, 0.62, 0.15), (1.75, 0.18, 2.75), TIMBER, bevel=0.018))
    for dx in (-0.42, 0.42):
        for dz in (-0.65, 0.65):
            objs.append(add_cyl(f"Drum_{dx}_{dz}", (2.15 + dx, 1.28, 0.15 + dz), 0.34, 1.08, SAIL, verts=12, bevel=0.015))
            objs.append(add_cyl(f"DrumBand_{dx}_{dz}", (2.15 + dx, 1.28, 0.15 + dz), 0.36, 0.16, BRASS, verts=12, bevel=0.008))
    # Overhead corrugated slate sun-canopy & work lantern
    for px in (-2.9, 2.9):
        for pz in (-1.85, 1.85):
            objs.append(add_box(f"Post_{px}_{pz}", (px, 2.35, pz), (0.18, 4.1, 0.18), IRON, bevel=0.012))
    objs.append(add_box("StillRoof", (0.35, 4.45, 0.25), (5.9, 0.20, 4.25), ROOF, (5, 0, 0), bevel=0.02))
    objs.append(add_box("StillLamp", (1.65, 3.85, 1.72), (0.36, 0.42, 0.36), GLOW, bevel=0.015))
    export_joined(objs, "kiln_fuel_hulk_still.glb")


if __name__ == "__main__":
    build_kiln_ore_incline_skip()
    build_kiln_feed_pump_casting()
    build_kiln_fuel_hulk_still()
    print("Sprint 05 Blender kit complete!")
