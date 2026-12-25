"""Studio Ghibli bevelled hero kit landmarks for Slipway & Spire.
Run headless via Blender 4.x:
  /home/flax/bin/blender --background --python art/kit-buildings/build.py
Exports GLB prefabs into game/assets/kit/ using material slot names matched by
KitVisuals._hydrate_hero_materials().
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
GLOW = make_mat("Glow", (1.0, 0.74, 0.30), 0.28, 0.0, 1.9)
WARN = make_mat("Warn", (1.0, 0.32, 0.22), 0.40, 0.0, 1.5)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(name, pos, size, mat, rot_deg=(0.0, 0.0, 0.0), bevel=0.035):
    # Godot coords: (x, y_up, z_back) -> Blender coords: (x, -z, y_up)
    x, y, z = pos
    w, h, d = size
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -z, y))
    obj = bpy.context.object
    obj.name = name
    obj.scale = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    # Apply Godot Euler Z, X, Y into Blender
    rx, ry, rz = [math.radians(a) for a in rot_deg]
    obj.rotation_euler = (rx, -rz, ry)
    obj.data.materials.append(mat)
    if bevel > 0.0 and min(w, h, d) > bevel * 2.4:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return obj


def add_cyl(name, pos, radius_top, radius_bot, height, mat, segs=10, rot_deg=(0.0, 0.0, 0.0), bevel=0.025):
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
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / f"{filename}.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )
    clear_scene()


# ---------------------------------------------------------------------------
# 1. tavern_hall: Two-story open-air lakeside tavern with veranda, hipped eaves, dormer & copper flue
# ---------------------------------------------------------------------------
clear_scene()
for cx in (-2.5, 2.5):
    for cz in (-2.3, 2.3):
        add_cyl("Piling", (cx, -1.7, cz), 0.17, 0.22, 3.5, TIMBER_DK, 8)
        add_cyl("VerandaPost", (cx, 1.55, cz), 0.12, 0.14, 3.2, TIMBER, 8)
add_box("Deck", (0.0, -0.11, 0.0), (5.7, 0.24, 5.3), TIMBER, bevel=0.05)
# Stepped perimeter deck fascia
add_box("FasciaF", (0.0, -0.08, -2.62), (5.75, 0.28, 0.14), TIMBER_DK, bevel=0.02)
add_box("MainHall", (0.0, 1.35, 0.45), (4.4, 2.65, 3.7), TIMBER_DK, bevel=0.06)
add_box("UpperLoft", (0.0, 2.45, 0.55), (3.8, 1.25, 2.9), TIMBER, bevel=0.05)
# Veranda awning + warm bar counter & copper kegs
add_box("BarCounter", (0.0, 0.48, -1.95), (2.9, 0.92, 0.72), TIMBER, bevel=0.04)
add_box("BarTop", (0.0, 0.96, -1.95), (3.06, 0.10, 0.86), BRASS, bevel=0.02)
for kx in (-1.55, 1.55):
    add_cyl("Barrel", (kx, 0.38, -2.05), 0.36, 0.42, 0.76, COPPER, 10, bevel=0.04)
for gx in (-1.2, 1.2):
    add_box("Window", (gx, 1.55, -1.42), (0.98, 1.08, 0.14), GLOW, bevel=0.02)
    add_box("Sill", (gx, 0.98, -1.44), (1.12, 0.12, 0.22), TIMBER, bevel=0.02)
# Steep terracotta double-pitch roof + wide overhanging veranda eaves + ridge cap
for side in (-1.0, 1.0):
    add_box("RoofWing", (side * 1.48, 3.45, 0.0), (3.35, 0.18, 5.75), ROOF, (0.0, 0.0, -side * 23.0), bevel=0.04)
add_box("RidgeBeam", (0.0, 4.02, 0.0), (0.34, 0.34, 5.95), COPPER, bevel=0.05)
add_cyl("Chimney", (-1.45, 4.25, 1.25), 0.20, 0.26, 2.0, COPPER, 8)
add_cyl("ChimneyCap", (-1.45, 5.32, 1.25), 0.12, 0.34, 0.22, IRON, 8)
for lx in (-2.05, -0.7, 0.7, 2.05):
    add_box("Lantern", (lx, 2.72, -2.42), (0.24, 0.32, 0.24), GLOW, bevel=0.03)
export_glb("tavern_hall")

# ---------------------------------------------------------------------------
# 2. hangar_slip: Arched steel-truss seaplane repair bay with timber gantry & amber beacon
# ---------------------------------------------------------------------------
clear_scene()
add_box("SlipApron", (0.0, -0.12, 0.0), (6.5, 0.26, 6.5), TIMBER_DK, bevel=0.05)
for sx in (-2.85, 2.85):
    add_box("SideWall", (sx, 2.05, 0.0), (0.38, 4.1, 5.9), TIMBER, bevel=0.05)
    add_box("RoofSlope", (sx * 0.54, 4.68, 0.0), (3.65, 0.22, 6.4), IRON, (0.0, 0.0, -math.copysign(19.5, sx)), bevel=0.04)
    for rz in (-2.75, -0.9, 0.9, 2.75):
        add_box("RibCol", (sx * 0.96, 2.1, rz), (0.32, 4.2, 0.28), IRON, bevel=0.03)
add_box("BackBulkhead", (0.0, 1.95, 2.88), (5.8, 3.9, 0.32), TIMBER_DK, bevel=0.04)
add_box("HeaderBeam", (0.0, 4.02, -2.85), (5.9, 0.38, 0.42), BRASS, bevel=0.05)
add_box("GantryRail", (0.0, 3.65, -0.6), (5.5, 0.26, 0.36), COPPER, bevel=0.03)
add_cyl("WinchDrum", (0.0, 3.45, -1.6), 0.32, 0.32, 1.1, BRASS, 10, (0.0, 0.0, 90.0))
add_box("ArchBeacon", (0.0, 5.38, -2.85), (0.44, 0.46, 0.44), GLOW, bevel=0.04)
add_cyl("SideLamp", (-2.6, 2.85, -3.02), 0.16, 0.20, 0.26, GLOW, 8)
add_cyl("SideLampR", (2.6, 2.85, -3.02), 0.16, 0.20, 0.26, GLOW, 8)
export_glb("hangar_slip")

# ---------------------------------------------------------------------------
# 3. warehouse_depot: Bevelled stone/timber cargo storehouse with hoisted hoist beam & crates
# ---------------------------------------------------------------------------
clear_scene()
add_box("Platform", (0.0, -0.11, 0.0), (5.5, 0.24, 5.3), TIMBER_DK, bevel=0.05)
add_box("Body", (0.0, 1.72, 0.12), (4.85, 3.42, 4.55), TIMBER, bevel=0.06)
for cx in (-2.38, 2.38):
    for cz in (-2.12, 2.32):
        add_box("CornerButtress", (cx, 1.72, cz), (0.36, 3.52, 0.36), TIMBER_DK, bevel=0.04)
for side in (-1.0, 1.0):
    add_box("Roof", (side * 1.4, 3.98, 0.1), (3.25, 0.20, 5.4), ROOF, (0.0, 0.0, -side * 20.0), bevel=0.04)
add_box("RoofRidge", (0.0, 4.50, 0.1), (0.32, 0.28, 5.48), IRON, bevel=0.04)
add_box("HoistBeam", (0.0, 3.55, -2.65), (0.34, 0.34, 1.65), IRON, bevel=0.04)
add_cyl("HoistPulley", (0.0, 3.25, -3.15), 0.28, 0.28, 0.18, BRASS, 10, (0.0, 0.0, 90.0))
add_box("SlidingDoor", (0.0, 1.24, -2.20), (2.25, 2.46, 0.20), BRASS, bevel=0.04)
add_box("CrateA", (-1.78, 0.42, -2.45), (0.94, 0.80, 0.94), TIMBER_DK, (0.0, 12.0, 0.0), bevel=0.04)
add_box("CrateB", (-1.62, 1.05, -2.42), (0.56, 0.48, 0.56), COPPER, (0.0, -18.0, 0.0), bevel=0.03)
add_box("DoorLamp", (1.55, 2.88, -2.30), (0.34, 0.38, 0.34), GLOW, bevel=0.04)
export_glb("warehouse_depot")

# ---------------------------------------------------------------------------
# 4. flak_turret_dock: Riveted brass & iron twin AA gun emplacement on chamfered quay cradle
# ---------------------------------------------------------------------------
clear_scene()
for cx in (-1.45, 1.45):
    for cz in (-1.45, 1.45):
        add_cyl("Piling", (cx, -1.7, cz), 0.15, 0.19, 3.5, TIMBER_DK, 8)
add_box("QuayDeck", (0.0, -0.11, 0.0), (3.52, 0.24, 3.52), TIMBER_DK, bevel=0.05)
add_cyl("TurretBase", (0.0, 0.52, 0.0), 0.98, 1.18, 1.02, IRON, 12, bevel=0.05)
add_cyl("BrassCollar", (0.0, 1.05, 0.0), 0.92, 0.98, 0.16, BRASS, 12, bevel=0.02)
add_box("BreechHouse", (0.0, 1.50, 0.05), (1.52, 0.96, 1.42), BRASS, bevel=0.06)
add_box("ArmourShield", (0.0, 1.62, -0.78), (1.84, 1.18, 0.18), IRON, (-14.0, 0.0, 0.0), bevel=0.03)
for bx in (-0.30, 0.30):
    add_cyl("BarrelSleeve", (bx, 1.66, -1.05), 0.13, 0.15, 0.72, COPPER, 10, (72.0, 0.0, 0.0))
    add_cyl("BarrelTube", (bx, 1.88, -1.72), 0.075, 0.095, 2.05, IRON, 10, (72.0, 0.0, 0.0))
add_cyl("AmmoDrumL", (-0.84, 1.75, 0.25), 0.28, 0.28, 0.24, COPPER, 10, (0.0, 0.0, 90.0))
add_box("SightBeacon", (0.76, 2.15, 0.62), (0.30, 0.34, 0.30), WARN, bevel=0.03)
export_glb("flak_turret_dock")

# ---------------------------------------------------------------------------
# 5. airship_mast: Monumental 48 m riveted steel dirigible docking pylon, elevator & crow's nest
# ---------------------------------------------------------------------------
clear_scene()
add_box("BaseWharf", (0.0, -0.13, 0.0), (5.8, 0.28, 5.8), TIMBER_DK, bevel=0.06)
add_box("AnchorPlinth", (0.0, 0.24, 0.0), (4.2, 0.48, 4.2), IRON, bevel=0.06)
for sx in (-1.0, 1.0):
    for sz in (-1.0, 1.0):
        add_box("CornerLeg", (sx * 1.44, 24.5, sz * 1.44), (0.38, 49.0, 0.38), IRON, (sz * 1.25, 0.0, -sx * 1.25), bevel=0.04)
for cy in (8.0, 16.0, 24.0, 32.0, 40.0, 47.0):
    s = max(1.6, 3.6 - cy * 0.032)
    add_box("RingCollar", (0.0, cy, 0.0), (s, 0.36, s), IRON, bevel=0.04)
    if int(cy) % 16 == 8:
        add_box("StageLight", (s * 0.54, cy + 0.35, 0.0), (0.26, 0.30, 0.26), GLOW, bevel=0.02)
add_box("LiftCage", (2.05, 1.38, 0.0), (1.55, 2.55, 1.55), COPPER, bevel=0.05)
add_box("LiftRail", (2.0, 24.0, 0.8), (0.32, 48.0, 0.32), BRASS, bevel=0.03)
add_box("CrowDeck", (0.0, 48.05, 0.0), (5.2, 0.38, 5.2), TIMBER, bevel=0.05)
add_box("CrowRing", (0.0, 47.76, 0.0), (5.5, 0.22, 5.5), BRASS, bevel=0.04)
add_box("BoardingBoom", (0.0, 48.24, -5.2), (1.45, 0.34, 7.2), BRASS, bevel=0.05)
add_box("WinchCap", (0.0, 50.6, 0.0), (0.80, 1.55, 0.80), BRASS, bevel=0.05)
add_box("MastBeacon", (0.0, 51.75, 0.0), (0.68, 0.78, 0.68), GLOW, bevel=0.05)
add_box("WindsockBanner", (0.0, 50.2, 1.65), (0.16, 0.90, 2.5), ROOF, bevel=0.02)
export_glb("airship_mast")

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name("kit_buildings.blend")))
print("Exported 5 bevelled hero kit landmarks cleanly into", OUT)
