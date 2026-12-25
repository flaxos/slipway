"""Studio Ghibli bevelled hero kit landmarks for Slipway & Spire (11 Hero GLBs).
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


def add_box(name, pos, size, mat, rot_deg=(0.0, 0.0, 0.0), bevel=0.032):
    # Godot coords: (x, y_up, z_back) -> Blender coords: (x, -z, y_up)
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


def add_cyl(name, pos, radius_top, radius_bot, height, mat, segs=10, rot_deg=(0.0, 0.0, 0.0), bevel=0.022):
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
# 1. tavern_hall: Two-Story Open-Rafter Aviator Tavern (Concept Art Beat 3!)
# ---------------------------------------------------------------------------
clear_scene()
for cx in (-2.6, 0.0, 2.6):
    for cz in (-2.4, 2.4):
        add_cyl("Piling", (cx, -1.7, cz), 0.17, 0.22, 3.5, TIMBER_DK, 8)
for cx in (-2.55, 2.55):
    for cz in (-2.35, 2.35):
        add_cyl("CornerPost", (cx, 2.55, cz), 0.13, 0.15, 5.2, TIMBER, 8)
add_box("GroundDeck", (0.0, -0.11, 0.0), (5.8, 0.24, 5.4), TIMBER, bevel=0.05)
add_box("DeckFascia", (0.0, -0.10, -2.68), (5.86, 0.28, 0.14), TIMBER_DK, bevel=0.02)
# Ground floor saloon room + wide waterfront bar counter & copper barrels
add_box("GroundSaloon", (-0.15, 1.32, 0.65), (4.2, 2.55, 3.4), TIMBER_DK, bevel=0.05)
add_box("BarCounter", (-0.15, 0.52, -1.85), (2.9, 0.94, 0.72), TIMBER, bevel=0.04)
add_box("BarBrassTop", (-0.15, 1.02, -1.85), (3.08, 0.10, 0.86), BRASS, bevel=0.02)
for kx in (-1.75, 1.45):
    add_cyl("Keg", (kx, 0.40, -1.95), 0.34, 0.40, 0.76, COPPER, 10, bevel=0.03)
for gx in (-1.25, 0.95):
    add_box("GroundWin", (gx, 1.50, -1.08), (1.02, 1.12, 0.14), GLOW, bevel=0.02)
    add_box("GroundSill", (gx, 0.90, -1.10), (1.16, 0.12, 0.24), TIMBER, bevel=0.02)
# Second-story open-air timber veranda gallery + railings + upper saloon room
add_box("BalconyDeck", (0.0, 2.66, 0.0), (5.7, 0.22, 5.2), TIMBER, bevel=0.04)
add_box("UpperSaloon", (-0.15, 3.72, 0.65), (3.85, 2.05, 3.1), TIMBER, bevel=0.05)
for gx in (-1.05, 0.80):
    add_box("UpperWin", (gx, 3.76, -0.92), (0.94, 0.96, 0.14), GLOW, bevel=0.02)
# Balcony front & side carved balustrade rails + knee braces
add_box("BalcTopRailF", (-0.45, 3.55, -2.42), (4.5, 0.12, 0.14), TIMBER_DK, bevel=0.02)
add_box("BalcMidRailF", (-0.45, 3.12, -2.42), (4.5, 0.10, 0.10), TIMBER, bevel=0.02)
for bx in (-2.4, -1.5, -0.6, 0.3, 1.2):
    add_box("Baluster", (bx, 3.12, -2.42), (0.10, 0.88, 0.10), TIMBER_DK, bevel=0.015)
# Exterior starboard wooden staircase ascending to 2nd-story veranda
add_box("StairStringer", (2.38, 1.38, -0.45), (0.85, 0.16, 3.75), TIMBER_DK, (42.0, 0.0, 0.0), bevel=0.02)
for si in range(7):
    t = si / 6.0
    add_box("StairTread", (2.38, 0.35 + t * 2.25, -1.75 + t * 2.45), (0.92, 0.10, 0.36), TIMBER, bevel=0.015)
# Overhanging double-pitch terracotta roof + timber rafters + cupola lookout turret
for side in (-1.0, 1.0):
    add_box("RoofWing", (side * 1.56, 5.15, 0.0), (3.55, 0.18, 6.05), ROOF, (0.0, 0.0, -side * 24.0), bevel=0.04)
add_box("RidgeBeam", (0.0, 5.76, 0.0), (0.34, 0.34, 6.25), COPPER, bevel=0.05)
# Octagonal harbour lookout lantern cupola + copper stove chimney
add_cyl("CupolaBase", (1.25, 5.75, 1.35), 0.72, 0.78, 1.15, TIMBER_DK, 8)
add_cyl("CupolaGlass", (1.25, 6.55, 1.35), 0.56, 0.56, 0.65, GLOW, 8)
add_cyl("CupolaCap", (1.25, 7.12, 1.35), 0.10, 0.84, 0.62, COPPER, 8)
add_cyl("Chimney", (-1.55, 5.85, 1.40), 0.22, 0.28, 2.2, COPPER, 8)
add_cyl("ChimneyCap", (-1.55, 7.02, 1.40), 0.12, 0.38, 0.24, IRON, 8)
# Warm hanging veranda lanterns (ground & 2nd floor eaves)
for lx in (-2.05, -0.7, 0.65, 1.95):
    add_box("EaveLantern", (lx, 4.45, -2.55), (0.24, 0.32, 0.24), GLOW, bevel=0.03)
    add_box("LowerLantern", (lx, 2.38, -2.42), (0.20, 0.28, 0.20), GLOW, bevel=0.02)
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
# 3. warehouse_depot: Bevelled stone/timber cargo storehouse with hoist beam & crates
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

# ---------------------------------------------------------------------------
# 6. crane_davit: Lattice-truss iron harbour crane with diagonal X-bracing & pulley hook (Beat 1/2!)
# ---------------------------------------------------------------------------
clear_scene()
add_box("BaseDeck", (0.0, -0.11, 0.0), (2.75, 0.24, 2.75), TIMBER_DK, bevel=0.04)
add_cyl("SlewGear", (0.0, 0.18, 0.0), 0.96, 1.06, 0.36, IRON, 12, bevel=0.03)
add_cyl("BrassRing", (0.0, 0.40, 0.0), 0.88, 0.92, 0.12, BRASS, 12, bevel=0.02)
for cx in (-0.56, 0.56):
    for cz in (-0.56, 0.56):
        add_box("MastPost", (cx, 2.65, cz), (0.16, 4.65, 0.16), IRON, bevel=0.02)
for ly in (1.2, 2.5, 3.8):
    add_box("BraceFront", (0.0, ly, -0.56), (1.22, 0.09, 0.09), IRON, (0.0, 0.0, 34.0), bevel=0.01)
    add_box("BraceBack", (0.0, ly, 0.56), (1.22, 0.09, 0.09), IRON, (0.0, 0.0, -34.0), bevel=0.01)
    add_box("BraceL", (-0.56, ly, 0.0), (0.09, 0.09, 1.22), IRON, (34.0, 0.0, 0.0), bevel=0.01)
    add_box("BraceR", (0.56, ly, 0.0), (0.09, 0.09, 1.22), IRON, (-34.0, 0.0, 0.0), bevel=0.01)
add_box("CabFloor", (0.0, 4.78, 0.0), (1.68, 0.22, 1.68), TIMBER, bevel=0.03)
add_box("Counterweight", (0.0, 4.88, 0.88), (1.15, 0.86, 0.72), COPPER, bevel=0.05)
add_cyl("HoistDrum", (0.0, 5.15, 0.05), 0.34, 0.34, 0.95, BRASS, 10, (0.0, 0.0, 90.0))
# Twin-spar angled lattice jib arm reaching out over the water
for sx in (-0.28, 0.28):
    add_box("JibSpar", (sx, 5.55, -2.05), (0.13, 0.16, 5.45), IRON, (20.0, 0.0, 0.0), bevel=0.02)
add_box("JibTip", (0.0, 6.45, -4.45), (0.72, 0.24, 0.34), BRASS, bevel=0.03)
add_cyl("TipSheave", (0.0, 6.32, -4.45), 0.34, 0.34, 0.14, BRASS, 12, (0.0, 0.0, 90.0))
add_cyl("HoistCable", (0.0, 4.65, -4.45), 0.032, 0.032, 3.25, ROPE, 6)
add_box("HookBlock", (0.0, 3.00, -4.45), (0.42, 0.52, 0.30), BRASS, bevel=0.04)
add_box("MastLamp", (0.72, 5.55, -0.58), (0.26, 0.32, 0.26), GLOW, bevel=0.03)
export_glb("crane_davit")

# ---------------------------------------------------------------------------
# 7. fuel_pump_dock: Riveted horizontal copper reservoir + auxiliary steam boiler + fuel drums
# ---------------------------------------------------------------------------
clear_scene()
add_box("DockApron", (0.0, -0.10, 0.0), (4.06, 0.22, 4.06), TIMBER, bevel=0.04)
# Main horizontal copper fuel reservoir on chamfered timber cradle with iron bands
add_cyl("FuelTank", (-0.65, 1.15, -0.75), 0.72, 0.72, 2.35, COPPER, 14, (0.0, 0.0, 90.0), bevel=0.06)
for bx in (-1.35, -0.65, 0.05):
    add_cyl("TankStrap", (bx, 1.15, -0.75), 0.76, 0.76, 0.12, IRON, 14, (0.0, 0.0, 90.0))
for cx in (-1.35, 0.05):
    add_box("CradleBlock", (cx, 0.34, -0.75), (0.26, 0.68, 1.42), TIMBER_DK, bevel=0.03)
add_cyl("TankDome", (-0.65, 1.92, -0.75), 0.24, 0.30, 0.32, BRASS, 10)
add_cyl("BoilerStack", (-0.65, 2.55, -0.75), 0.11, 0.13, 1.25, IRON, 8)
# Brass & iron fuel dispenser stand + sight glass
add_box("PumpBody", (1.18, 0.80, -0.62), (0.62, 1.60, 0.62), IRON, bevel=0.05)
add_cyl("SightGlass", (1.18, 1.82, -0.62), 0.22, 0.22, 0.44, GLOW, 10)
add_cyl("PumpCap", (1.18, 2.12, -0.62), 0.16, 0.28, 0.20, BRASS, 10)
# Rolling ribbed fuel drums + harbour lamp post
add_cyl("DrumA", (-1.15, 0.36, 1.18), 0.34, 0.34, 0.90, ROOF, 12, (90.0, 22.0, 0.0), bevel=0.03)
add_cyl("DrumB", (-0.15, 0.36, 1.38), 0.34, 0.34, 0.90, COPPER, 12, (0.0, 0.0, 90.0), bevel=0.03)
add_cyl("DrumC", (0.75, 0.46, 1.18), 0.34, 0.34, 0.92, IRON, 12, bevel=0.03)
add_cyl("LampPost", (1.65, 1.48, 1.55), 0.08, 0.11, 2.96, IRON, 8)
add_box("DockLantern", (1.65, 3.05, 1.55), (0.34, 0.42, 0.34), GLOW, bevel=0.03)
export_glb("fuel_pump_dock")

# ---------------------------------------------------------------------------
# 8. workbench_shed: Open-beam boatbuilder's drydock shop with copper boiler & anvil (Beat 2!)
# ---------------------------------------------------------------------------
clear_scene()
add_box("ShopFloor", (0.0, -0.10, 0.0), (4.06, 0.22, 4.06), TIMBER, bevel=0.04)
for cx in (-1.72, 1.72):
    for cz in (-1.72, 1.72):
        add_cyl("ShopPost", (cx, 1.45, cz), 0.12, 0.14, 2.95, TIMBER_DK, 8)
add_box("BackToolWall", (0.0, 1.35, 1.65), (3.55, 2.45, 0.18), TIMBER_DK, bevel=0.03)
add_box("ShedRoof", (0.0, 3.02, 0.0), (4.48, 0.18, 4.48), ROOF, (10.0, 0.0, 0.0), bevel=0.04)
add_box("RoofBeamF", (0.0, 2.68, -1.72), (3.85, 0.20, 0.18), TIMBER, bevel=0.02)
# Heavy oak boatbuilder workbench + iron anvil + coiled rope
add_box("BenchLegs", (0.0, 0.46, -0.92), (2.45, 0.92, 1.02), TIMBER_DK, bevel=0.03)
add_box("BenchTop", (0.0, 0.98, -0.92), (2.68, 0.14, 1.24), TIMBER, bevel=0.03)
add_box("Anvil", (-0.68, 1.20, -0.92), (0.52, 0.34, 0.28), IRON, bevel=0.04)
add_cyl("RopeCoil", (-1.38, 0.16, 0.95), 0.46, 0.50, 0.24, ROPE, 12, bevel=0.03)
# Riveted vertical copper steam boiler on starboard corner (vents live G7 GPU steam plume!)
add_cyl("BoilerBody", (1.25, 0.78, -0.90), 0.46, 0.50, 1.50, COPPER, 12, bevel=0.05)
add_cyl("BoilerCollar", (1.25, 1.56, -0.90), 0.36, 0.46, 0.24, BRASS, 12)
add_cyl("BoilerFlue", (1.25, 2.30, -0.90), 0.12, 0.15, 1.45, IRON, 8)
add_box("ShopLamp", (1.45, 2.48, -1.55), (0.28, 0.36, 0.28), GLOW, bevel=0.03)
add_box("ShopLamp2", (-1.45, 2.48, -1.55), (0.26, 0.32, 0.26), GLOW, bevel=0.03)
export_glb("workbench_shed")

# ---------------------------------------------------------------------------
# 9. market_hall: Open-sided coastal bazaar pavilion with stalls, crates & warm lamps
# ---------------------------------------------------------------------------
clear_scene()
add_box("MarketDeck", (0.0, -0.10, 0.0), (5.8, 0.22, 5.2), TIMBER, bevel=0.05)
for cx in (-2.6, 0.0, 2.6):
    for cz in (-2.25, 2.25):
        add_cyl("PavilionPost", (cx, 1.65, cz), 0.12, 0.15, 3.3, TIMBER_DK, 8)
for sx in (-1.45, 1.45):
    add_box("VendorCounter", (sx, 0.48, -0.75), (2.2, 0.95, 1.25), TIMBER_DK, bevel=0.04)
    add_box("CounterTop", (sx, 0.98, -0.75), (2.32, 0.10, 1.38), TIMBER, bevel=0.02)
    add_box("ProduceCrate", (sx - 0.55, 1.26, -0.75), (0.72, 0.46, 0.68), ROOF, (0.0, 10.0, 0.0), bevel=0.03)
    add_cyl("SpiceUrn", (sx + 0.58, 1.32, -0.72), 0.24, 0.32, 0.58, COPPER, 10, bevel=0.03)
for side in (-1.0, 1.0):
    add_box("PavilionRoof", (side * 1.55, 3.68, 0.0), (3.45, 0.18, 5.65), ROOF, (0.0, 0.0, -side * 18.0), bevel=0.04)
add_box("PavilionRidge", (0.0, 4.18, 0.0), (0.30, 0.26, 5.75), BRASS, bevel=0.04)
for lx in (-1.85, 0.0, 1.85):
    add_box("MarketLamp", (lx, 2.95, -2.35), (0.28, 0.34, 0.28), GLOW, bevel=0.03)
export_glb("market_hall")

# ---------------------------------------------------------------------------
# 10. watch_lantern_shack: Two-tier harbourmaster watchhouse with cupola beacon
# ---------------------------------------------------------------------------
clear_scene()
add_box("ShackDeck", (0.0, -0.10, 0.0), (4.06, 0.22, 4.06), TIMBER_DK, bevel=0.04)
add_box("ShackBody", (0.0, 1.24, 0.18), (3.25, 2.48, 3.05), TIMBER, bevel=0.05)
add_box("DoorFrame", (0.0, 0.92, -1.36), (0.96, 1.82, 0.16), TIMBER_DK, bevel=0.03)
for wx in (-0.98, 0.98):
    add_box("ShackWin", (wx, 1.38, -1.36), (0.92, 0.86, 0.14), GLOW, bevel=0.02)
    add_box("WinSill", (wx, 0.92, -1.40), (1.06, 0.10, 0.20), TIMBER_DK, bevel=0.02)
for side in (-1.0, 1.0):
    add_box("ShackRoof", (side * 0.96, 2.86, 0.15), (2.35, 0.18, 3.85), ROOF, (0.0, 0.0, -side * 25.0), bevel=0.04)
add_cyl("WatchCupola", (0.0, 3.65, 0.15), 0.52, 0.56, 0.72, GLOW, 8)
add_cyl("WatchCap", (0.0, 4.18, 0.15), 0.08, 0.74, 0.45, COPPER, 8)
add_box("PorchLamp", (1.32, 2.15, -1.58), (0.30, 0.38, 0.30), GLOW, bevel=0.03)
export_glb("watch_lantern_shack")

# ---------------------------------------------------------------------------
# 11. brass_slip_winch: Riveted copper steam boiler + brass geared cable drum on iron skids
# ---------------------------------------------------------------------------
clear_scene()
add_box("WinchDeck", (0.0, -0.10, 0.0), (4.06, 0.22, 4.06), TIMBER_DK, bevel=0.04)
for rz in (-0.72, 0.72):
    add_box("SkidRail", (0.0, 0.12, rz), (3.55, 0.24, 0.28), IRON, bevel=0.03)
add_cyl("WinchBoiler", (-0.82, 1.02, 0.0), 0.62, 0.66, 1.65, COPPER, 14, bevel=0.06)
add_cyl("BoilerDome", (-0.82, 1.92, 0.0), 0.42, 0.56, 0.30, BRASS, 12)
add_cyl("WinchFlue", (-0.82, 2.65, 0.0), 0.13, 0.16, 1.25, IRON, 8)
for az in (-0.68, 0.68):
    add_box("CheekPlate", (0.62, 0.78, az), (0.96, 1.25, 0.16), IRON, bevel=0.03)
add_cyl("DrumFlangeL", (0.62, 0.78, -0.52), 0.58, 0.58, 0.12, BRASS, 14, (90.0, 0.0, 0.0))
add_cyl("DrumFlangeR", (0.62, 0.78, 0.52), 0.58, 0.58, 0.12, BRASS, 14, (90.0, 0.0, 0.0))
add_cyl("CableSpool", (0.62, 0.78, 0.0), 0.48, 0.48, 0.96, ROPE, 12, (90.0, 0.0, 0.0))
add_cyl("Flywheel", (0.62, 0.78, -0.84), 0.66, 0.66, 0.10, BRASS, 14, (90.0, 0.0, 0.0))
add_box("WinchLamp", (-1.58, 1.85, -1.58), (0.30, 0.36, 0.30), GLOW, bevel=0.03)
export_glb("brass_slip_winch")

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name("kit_buildings.blend")))
print("Exported 11 bevelled hero kit landmarks cleanly into", OUT)
