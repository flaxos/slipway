"""Studio Ghibli bevelled hero kit landmarks & world props for Slipway & Spire (21 Kit GLBs + 4 Hero Props).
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
FLOAT = make_mat("Float", (0.23, 0.40, 0.50), 0.54, 0.34)
CORAL = make_mat("Coral", (0.29, 0.90, 0.78), 0.28, 0.0, 1.85)
CORAL_CRUST = make_mat("CoralCrust", (0.20, 0.48, 0.46), 0.84, 0.05)
SAIL = make_mat("Sail", (0.72, 0.20, 0.16), 0.86, 0.0)
CREAM_SAIL = make_mat("CreamSail", (0.95, 0.90, 0.78), 0.88, 0.0)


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

# ---------------------------------------------------------------------------
# 12. piling_post: Chamfered timber piling cluster with diagonal bracing & hemp lashings
# ---------------------------------------------------------------------------
clear_scene()
for sx in (-0.78, 0.78):
    for sz in (-0.78, 0.78):
        add_cyl("Piling", (sx, -1.78, sz), 0.16, 0.21, 3.85, TIMBER_DK, 10, bevel=0.02)
        add_cyl("Lashing", (sx, -0.02, sz), 0.21, 0.21, 0.24, ROPE, 10, bevel=0.02)
        add_cyl("CapBolt", (sx, 0.12, sz), 0.08, 0.09, 0.08, IRON, 8)
add_box("CapDeck", (0.0, -0.09, 0.0), (2.28, 0.18, 2.28), TIMBER, bevel=0.04)
add_box("CapRimF", (0.0, -0.10, -1.16), (2.34, 0.22, 0.10), TIMBER_DK, bevel=0.02)
add_box("CapRimB", (0.0, -0.10, 1.16), (2.34, 0.22, 0.10), TIMBER_DK, bevel=0.02)
add_box("BraceF", (0.0, -1.05, 0.78), (2.05, 0.15, 0.15), TIMBER_DK, (0.0, 0.0, 36.0), bevel=0.02)
add_box("BraceB", (0.0, -1.05, -0.78), (2.05, 0.15, 0.15), TIMBER_DK, (0.0, 0.0, -36.0), bevel=0.02)
add_box("BraceL", (-0.78, -1.05, 0.0), (0.15, 0.15, 2.05), TIMBER_DK, (36.0, 0.0, 0.0), bevel=0.02)
add_box("BraceR", (0.78, -1.05, 0.0), (0.15, 0.15, 2.05), TIMBER_DK, (-36.0, 0.0, 0.0), bevel=0.02)
export_glb("piling_post")

# ---------------------------------------------------------------------------
# 13. wharf_deck: Weathered timber pontoon deck with steel float drums, bollards & rope coil
# ---------------------------------------------------------------------------
clear_scene()
for cx in (-1.74, 1.74):
    for cz in (-1.74, 1.74):
        add_cyl("WharfPiling", (cx, -1.82, cz), 0.15, 0.20, 3.68, TIMBER_DK, 8)
        add_cyl("PilingWrap", (cx, -0.25, cz), 0.19, 0.19, 0.20, ROPE, 8)
for sx in (-1.52, 0.0, 1.52):
    add_box("Stringer", (sx, -0.23, 0.0), (0.22, 0.24, 3.96), TIMBER_DK, bevel=0.02)
for pi in range(6):
    pz = -1.66 + pi * 0.664
    mat_p = TIMBER if pi % 2 == 0 else TIMBER_DK
    add_box(f"Plank{pi}", (0.0, -0.07 + (0.008 if pi % 3 == 0 else 0.0), pz), (3.96, 0.14, 0.60), mat_p, bevel=0.025)
add_box("EdgeCurbL", (-1.94, 0.04, 0.0), (0.14, 0.12, 3.96), TIMBER_DK, bevel=0.02)
add_box("EdgeCurbR", (1.94, 0.04, 0.0), (0.14, 0.12, 3.96), TIMBER_DK, bevel=0.02)
# Mooring bollard with collar & coiled hawser rope
add_cyl("Bollard", (1.68, 0.30, -1.68), 0.14, 0.18, 0.64, IRON, 10, bevel=0.02)
add_cyl("BollardCap", (1.68, 0.64, -1.68), 0.19, 0.16, 0.10, BRASS, 10, bevel=0.02)
add_cyl("BollardRope", (1.68, 0.24, -1.68), 0.20, 0.20, 0.18, ROPE, 10)
add_cyl("DeckCoil", (-1.28, 0.07, 1.28), 0.36, 0.40, 0.14, ROPE, 12, bevel=0.02)
# Twin painted pontoon float drums strapped under joists
for fx in (-1.36, 1.36):
    add_cyl("FloatDrum", (fx, -0.48, 0.0), 0.30, 0.30, 1.35, FLOAT, 12, (90.0, 0.0, 0.0), bevel=0.03)
    for fz in (-0.42, 0.42):
        add_cyl("DrumStrap", (fx, -0.48, fz), 0.32, 0.32, 0.09, IRON, 12, (90.0, 0.0, 0.0))
export_glb("wharf_deck")

# ---------------------------------------------------------------------------
# 14. walkway_ramp: Timber pier walkway with bevelled planks, stanchions & sagging rope rails
# ---------------------------------------------------------------------------
clear_scene()
for cz in (-1.72, 1.72):
    for sx in (-1.28, 1.28):
        add_cyl("RampPiling", (sx, -1.72, cz), 0.13, 0.17, 3.48, TIMBER_DK, 8)
        add_cyl("RailPost", (sx, 0.56, cz), 0.085, 0.10, 1.15, TIMBER, 8, bevel=0.015)
        add_cyl("PostCap", (sx, 1.14, cz), 0.10, 0.10, 0.08, BRASS, 8)
for sx in (-1.04, 1.04):
    add_box("WalkStringer", (sx, -0.20, 0.0), (0.18, 0.20, 3.96), TIMBER_DK, bevel=0.02)
for pi in range(6):
    add_box(f"WalkPlank{pi}", (0.0, -0.06, -1.65 + pi * 0.66), (2.96, 0.12, 0.57), TIMBER if pi % 2 == 0 else TIMBER_DK, bevel=0.02)
# Sagging segmented hemp handrails on both sides
for sx in (-1.28, 1.28):
    for seg in range(4):
        z0 = -1.72 + seg * (3.44 / 4.0)
        z1 = z0 + (3.44 / 4.0)
        zm = 0.5 * (z0 + z1)
        t0 = abs((z0) / 1.72)
        t1 = abs((z1) / 1.72)
        y0 = 1.00 - 0.12 * (1.0 - t0 * t0)
        y1 = 1.00 - 0.12 * (1.0 - t1 * t1)
        ym = 0.5 * (y0 + y1)
        pitch = math.degrees(math.atan2(y1 - y0, z1 - z0))
        add_cyl("RopeRail", (sx, ym, zm), 0.036, 0.036, 0.92, ROPE, 6, (90.0 - pitch, 0.0, 0.0), bevel=0.0)
        add_cyl("RopeMid", (sx, ym - 0.42, zm), 0.028, 0.028, 0.92, ROPE, 6, (90.0 - pitch, 0.0, 0.0), bevel=0.0)
export_glb("walkway_ramp")

# ---------------------------------------------------------------------------
# 15. rope_bridge: Coastal catenary suspension footbridge with timber portal frames & hemp nets
# ---------------------------------------------------------------------------
clear_scene()
for cz in (-2.80, 2.80):
    for sx in (-1.08, 1.08):
        add_cyl("BridgePiling", (sx, -1.45, cz), 0.13, 0.16, 3.85, TIMBER_DK, 8)
        add_cyl("PortalPost", (sx, 0.78, cz), 0.10, 0.12, 1.60, TIMBER, 8, bevel=0.015)
        add_cyl("PortalKnot", (sx, 1.40, cz), 0.14, 0.14, 0.16, ROPE, 8)
    add_box("PortalSill", (0.0, -0.06, cz), (2.38, 0.18, 0.24), TIMBER_DK, bevel=0.02)
for pi in range(11):
    t = (pi / 10.0) - 0.5
    sag = -0.22 * (1.0 - 4.0 * t * t)
    add_box(f"BridgeSlat{pi}", (0.0, sag - 0.05, t * 5.25), (2.22, 0.11, 0.44), TIMBER if pi % 2 == 0 else TIMBER_DK, bevel=0.02)
for sx in (-1.08, 1.08):
    for seg in range(6):
        t0 = (seg / 6.0) - 0.5
        t1 = ((seg + 1) / 6.0) - 0.5
        tm = 0.5 * (t0 + t1)
        z0, z1 = t0 * 5.6, t1 * 5.6
        sag0 = -0.22 * (1.0 - 4.0 * t0 * t0)
        sag1 = -0.22 * (1.0 - 4.0 * t1 * t1)
        sagm = 0.5 * (sag0 + sag1)
        ang = math.degrees(math.atan2(sag1 - sag0, z1 - z0))
        add_cyl("TopCable", (sx, 1.32 + sagm * 1.45, tm * 5.6), 0.042, 0.042, 0.98, ROPE, 6, (90.0 - ang, 0.0, 0.0), bevel=0.0)
        add_cyl("DeckCable", (sx, 0.04 + sagm, tm * 5.6), 0.036, 0.036, 0.98, ROPE, 6, (90.0 - ang, 0.0, 0.0), bevel=0.0)
        if seg > 0:
            add_cyl("Dropper", (sx, 0.68 + sag0 * 1.15, z0), 0.020, 0.020, 1.24, ROPE, 6, bevel=0.0)
export_glb("rope_bridge")

# ---------------------------------------------------------------------------
# 16. stairs_flight: Heavy timber coastal flight rising 2.4 m over 4.0 m with brass landing lamp
# ---------------------------------------------------------------------------
clear_scene()
for sx in (-1.16, 1.16):
    add_box("StairStringer", (sx, 1.16, 0.0), (0.20, 0.30, 4.72), TIMBER_DK, (31.0, 0.0, 0.0), bevel=0.025)
    add_cyl("LowNewel", (sx, 0.58, 1.88), 0.09, 0.10, 1.18, TIMBER, 8, bevel=0.015)
    add_cyl("HighNewel", (sx, 2.96, -1.88), 0.09, 0.10, 1.18, TIMBER, 8, bevel=0.015)
    add_box("Handrail", (sx, 2.26, 0.0), (0.09, 0.09, 4.65), ROPE, (31.0, 0.0, 0.0), bevel=0.015)
    add_box("MidRail", (sx, 1.82, 0.0), (0.06, 0.06, 4.65), TIMBER, (31.0, 0.0, 0.0), bevel=0.01)
for si in range(8):
    frac = (si + 0.5) / 8.0
    add_box(f"Tread{si}", (0.0, frac * 2.40 - 0.05, 2.0 - frac * 4.0), (2.34, 0.14, 0.54), TIMBER if si % 2 == 0 else TIMBER_DK, bevel=0.02)
add_box("TopLandingLamp", (1.16, 3.68, -1.88), (0.24, 0.30, 0.24), GLOW, bevel=0.03)
export_glb("stairs_flight")

# ---------------------------------------------------------------------------
# 17. pylon_post: Timber A-frame cableway rigging pylon with iron yoke, brass sheave & beacon
# ---------------------------------------------------------------------------
clear_scene()
add_box("PylonPlinth", (0.0, 0.09, 0.0), (1.72, 0.18, 1.72), TIMBER, bevel=0.04)
add_box("IronFootL", (-0.64, 0.24, 0.0), (0.34, 0.18, 0.38), IRON, bevel=0.02)
add_box("IronFootR", (0.64, 0.24, 0.0), (0.34, 0.18, 0.38), IRON, bevel=0.02)
for sx in (-0.62, 0.62):
    add_cyl("AFrameLeg", (sx, 2.12, 0.0), 0.11, 0.16, 4.25, TIMBER_DK, 8, (0.0, 0.0, -math.copysign(10.5, sx)), bevel=0.02)
add_box("MidCrossTie", (0.0, 1.95, 0.0), (1.16, 0.16, 0.16), TIMBER, bevel=0.02)
add_box("TopYoke", (0.0, 3.62, 0.0), (1.42, 0.22, 0.28), IRON, bevel=0.03)
add_cyl("BrassSheave", (0.0, 3.86, 0.20), 0.36, 0.36, 0.16, BRASS, 14, (90.0, 0.0, 0.0), bevel=0.02)
add_cyl("SheaveAxle", (0.0, 3.86, 0.16), 0.10, 0.10, 0.38, IRON, 8, (90.0, 0.0, 0.0))
add_box("PylonLantern", (0.0, 4.28, 0.0), (0.28, 0.34, 0.28), GLOW, bevel=0.03)
add_cyl("LanternHood", (0.0, 4.54, 0.0), 0.06, 0.28, 0.18, COPPER, 8)
export_glb("pylon_post")

# ---------------------------------------------------------------------------
# 18. covered_pier: Sheltered waterfront pavilion pier with knee braces, tiled roof & lantern
# ---------------------------------------------------------------------------
clear_scene()
for cx in (-1.74, 1.74):
    for cz in (-1.74, 1.74):
        add_cyl("PierPiling", (cx, -1.80, cz), 0.14, 0.19, 3.65, TIMBER_DK, 8)
        add_cyl("RoofColumn", (cx, 1.44, cz), 0.11, 0.13, 2.90, TIMBER, 8, bevel=0.015)
        add_box("KneeBrace", (cx, 2.52, cz * 0.80), (0.12, 0.12, 0.62), TIMBER_DK, (-math.copysign(42.0, cz), 0.0, 0.0), bevel=0.015)
add_box("PierDeck", (0.0, -0.09, 0.0), (4.02, 0.18, 4.02), TIMBER, bevel=0.04)
for sx in (-1.74, 1.74):
    add_box("EaveBeam", (sx, 2.86, 0.0), (0.18, 0.20, 4.05), TIMBER_DK, bevel=0.02)
for side in (-1.0, 1.0):
    add_box("PierRoof", (side * 1.04, 3.16, 0.0), (2.48, 0.18, 4.35), ROOF, (0.0, 0.0, -side * 21.0), bevel=0.04)
add_box("PierRidge", (0.0, 3.60, 0.0), (0.26, 0.24, 4.42), COPPER, bevel=0.03)
add_cyl("PierRopeCoil", (1.28, 0.08, 1.25), 0.34, 0.38, 0.16, ROPE, 10)
add_box("PierLantern", (0.0, 2.66, -1.72), (0.34, 0.42, 0.34), GLOW, bevel=0.03)
export_glb("covered_pier")

# ---------------------------------------------------------------------------
# 19. cliff_cargo_lift: Vertical timber & brass hoist tower with pulley cage & copper steam winch
# ---------------------------------------------------------------------------
clear_scene()
for cx in (-1.56, 1.56):
    for cz in (-1.56, 1.56):
        add_cyl("LiftPiling", (cx, -1.80, cz), 0.15, 0.19, 3.65, TIMBER_DK, 8)
        add_box("TowerCol", (cx, 2.56, cz), (0.26, 5.15, 0.26), TIMBER, bevel=0.03)
add_box("LiftBase", (0.0, -0.10, 0.0), (3.64, 0.20, 3.64), TIMBER_DK, bevel=0.04)
for ly in (1.45, 3.45):
    add_box("LiftBraceL", (-1.56, ly, 0.0), (0.12, 0.12, 3.25), TIMBER_DK, (28.0, 0.0, 0.0), bevel=0.015)
    add_box("LiftBraceR", (1.56, ly, 0.0), (0.12, 0.12, 3.25), TIMBER_DK, (-28.0, 0.0, 0.0), bevel=0.015)
add_box("GantryBrass", (0.0, 4.88, 0.0), (3.58, 0.28, 0.42), BRASS, bevel=0.04)
add_box("GantryIron", (0.0, 4.88, 0.0), (0.42, 0.28, 3.58), IRON, bevel=0.04)
add_cyl("HeadSheave", (0.0, 4.96, 0.0), 0.56, 0.56, 0.32, BRASS, 14, (90.0, 0.0, 0.0), bevel=0.03)
# Suspended timber cargo cage + dual hoist ropes
add_box("CageFloor", (0.0, 1.35, 0.0), (1.92, 0.16, 1.92), TIMBER, bevel=0.03)
for rz in (-0.90, 0.90):
    add_box("CageWall", (0.0, 1.76, rz), (1.92, 0.76, 0.10), TIMBER_DK, bevel=0.02)
for sx in (-0.74, 0.74):
    add_cyl("HoistRope", (sx, 3.16, 0.0), 0.048, 0.048, 3.45, ROPE, 6, bevel=0.0)
# Side copper hoist winch + warm lift beacon
add_cyl("LiftWinch", (-1.36, 2.20, 1.36), 0.38, 0.40, 0.88, COPPER, 12, bevel=0.03)
add_box("LiftLamp", (1.44, 4.48, -1.44), (0.32, 0.38, 0.32), GLOW, bevel=0.03)
export_glb("cliff_cargo_lift")

# ---------------------------------------------------------------------------
# 20. crew_bunkhouse: Cozy pitched-roof harbour sailors' bunkhouse with glowing windows & chimney
# ---------------------------------------------------------------------------
clear_scene()
for cx in (-1.94, 1.94):
    for cz in (-1.94, 1.94):
        add_cyl("BunkPiling", (cx, -1.72, cz), 0.15, 0.19, 3.48, TIMBER_DK, 8)
add_box("BunkDeck", (0.0, -0.10, 0.0), (4.42, 0.22, 4.42), TIMBER, bevel=0.04)
add_box("BunkCabin", (0.0, 1.18, 0.18), (3.56, 2.36, 3.42), TIMBER, bevel=0.05)
for cx in (-1.74, 1.74):
    for cz in (-1.50, 1.86):
        add_box("CabinTrim", (cx, 1.18, cz), (0.22, 2.40, 0.22), TIMBER_DK, bevel=0.02)
add_box("BunkDoor", (0.0, 0.86, -1.56), (0.86, 1.72, 0.14), TIMBER_DK, bevel=0.03)
for gx in (-1.05, 1.05):
    add_box("BunkWindow", (gx, 1.38, -1.56), (0.76, 0.86, 0.14), GLOW, bevel=0.02)
    add_box("BunkSill", (gx, 0.92, -1.60), (0.90, 0.10, 0.20), TIMBER_DK, bevel=0.02)
for side in (-1.0, 1.0):
    add_box("BunkRoof", (side * 1.16, 2.86, 0.12), (2.66, 0.18, 4.46), ROOF, (0.0, 0.0, -side * 23.0), bevel=0.04)
add_box("BunkRidge", (0.0, 3.38, 0.12), (0.26, 0.24, 4.54), COPPER, bevel=0.03)
add_cyl("StovePipe", (-1.10, 3.55, 0.95), 0.15, 0.18, 1.55, COPPER, 8)
add_box("PorchBeacon", (0.0, 2.18, -1.96), (0.30, 0.36, 0.30), GLOW, bevel=0.03)
export_glb("crew_bunkhouse")

# ---------------------------------------------------------------------------
# 21. outpost_beacon: Tapered iron lattice harbour lighthouse & relay beacon with Fresnel glass
# ---------------------------------------------------------------------------
clear_scene()
add_box("BeaconDeck", (0.0, -0.11, 0.0), (2.82, 0.24, 2.82), TIMBER_DK, bevel=0.04)
add_box("BeaconPlinth", (0.0, 0.14, 0.0), (2.15, 0.26, 2.15), IRON, bevel=0.03)
for cx in (-0.82, 0.82):
    for cz in (-0.82, 0.82):
        add_box("BeaconLeg", (cx * 0.80, 2.66, cz * 0.80), (0.20, 5.25, 0.20), IRON, (math.copysign(3.6, cz), 0.0, -math.copysign(3.6, cx)), bevel=0.02)
for ly in (1.45, 2.95, 4.35):
    w = 1.58 - ly * 0.10
    add_box("RingF", (0.0, ly, -w * 0.45), (w, 0.10, 0.10), IRON, (0.0, 0.0, 28.0), bevel=0.01)
    add_box("RingB", (0.0, ly, w * 0.45), (w, 0.10, 0.10), IRON, (0.0, 0.0, -28.0), bevel=0.01)
add_box("GalleryDeck", (0.0, 5.28, 0.0), (1.76, 0.24, 1.76), BRASS, bevel=0.04)
add_cyl("VaneCollar", (0.0, 5.62, 0.0), 0.56, 0.62, 0.36, COPPER, 12, bevel=0.02)
add_cyl("FresnelLamp", (0.0, 6.08, 0.0), 0.42, 0.42, 0.66, GLOW, 10)
add_cyl("BeaconCap", (0.0, 6.62, 0.0), 0.08, 0.64, 0.46, COPPER, 10)
export_glb("outpost_beacon")

# ---------------------------------------------------------------------------
# 22. wreck_relic_engine: Beat-1 Coral-Crusted Pre-Surge Brass Radial Engine Salvage Relic!
# ---------------------------------------------------------------------------
clear_scene()
# Heavy riveted bronze-brass radial turbine crankcase canted slightly like a fished relic
add_cyl("CrankCase", (0.0, 0.82, 0.0), 0.72, 0.76, 0.92, BRASS, 14, (90.0, 0.0, 0.0), bevel=0.05)
add_cyl("FrontCollar", (0.0, 0.82, -0.52), 0.56, 0.66, 0.26, COPPER, 14, (90.0, 0.0, 0.0), bevel=0.03)
add_cyl("RearNozzle", (0.0, 0.82, 0.56), 0.44, 0.58, 0.34, IRON, 12, (90.0, 0.0, 0.0), bevel=0.03)
# Glowing turquoise sea-crystal relic core shining inside intake & core chambers!
add_cyl("RelicCore", (0.0, 0.82, -0.58), 0.38, 0.40, 0.32, CORAL, 12, (90.0, 0.0, 0.0))
add_cyl("CoreHeart", (0.0, 0.82, 0.0), 0.42, 0.42, 1.04, CORAL, 10, (90.0, 0.0, 0.0))
# 7 radiating finned radial engine cylinders around crankcase perimeter
for ci in range(7):
    ang = (ci / 7.0) * math.tau
    cx = math.sin(ang) * 0.88
    cy = 0.82 + math.cos(ang) * 0.88
    add_cyl(f"RadCyl{ci}", (cx, cy, 0.0), 0.17, 0.20, 0.58, IRON if ci % 2 == 0 else COPPER, 10, (0.0, 0.0, -math.degrees(ang)), bevel=0.02)
    add_cyl(f"CylCap{ci}", (math.sin(ang) * 1.18, 0.82 + math.cos(ang) * 1.18, 0.0), 0.20, 0.18, 0.14, BRASS, 10, (0.0, 0.0, -math.degrees(ang)))
# Asymmetric coral-encrusted clusters & copper exhaust ring clinging to the bronze hull
for bi, (bx, by, bz, bw, bh, bd, rot) in enumerate([
    (-0.62, 0.42, -0.34, 0.48, 0.42, 0.46, (18.0, 24.0, -14.0)),
    (0.58, 0.38, 0.28, 0.54, 0.38, 0.48, (-12.0, -32.0, 16.0)),
    (-0.22, 1.48, 0.26, 0.42, 0.34, 0.40, (24.0, 15.0, -22.0)),
    (0.42, 1.25, -0.38, 0.32, 0.36, 0.34, (-16.0, 38.0, 12.0)),
]):
    add_box(f"CoralCrust{bi}", (bx, by, bz), (bw, bh, bd), CORAL_CRUST, rot, bevel=0.06)
add_box("CrystalShardA", (-0.54, 0.66, -0.46), (0.16, 0.42, 0.16), CORAL, (14.0, 10.0, 26.0), bevel=0.02)
add_box("CrystalShardB", (0.48, 0.58, -0.44), (0.14, 0.36, 0.14), CORAL, (-18.0, -12.0, -24.0), bevel=0.02)
# Top iron hoist shackle & glowing amber recovery beacon pin
add_box("HoistBailL", (-0.20, 1.82, 0.0), (0.10, 0.42, 0.12), IRON, bevel=0.02)
add_box("HoistBailR", (0.20, 1.82, 0.0), (0.10, 0.42, 0.12), IRON, bevel=0.02)
add_box("HoistPin", (0.0, 2.02, 0.0), (0.52, 0.12, 0.12), BRASS, bevel=0.02)
add_box("BeaconSpark", (0.0, 2.22, 0.0), (0.22, 0.26, 0.22), GLOW, bevel=0.03)
export_glb("wreck_relic_engine")

# ---------------------------------------------------------------------------
# 23. corsair_gunboat: Riveted ironclad Corsair gun-skiff with crimson lugsail & bow swivel gun
# ---------------------------------------------------------------------------
clear_scene()
# Armoured iron hull tapering forward (-Z) with brass ramming prow & timber deck
add_box("HullMain", (0.0, 0.58, 0.45), (2.75, 1.18, 5.20), IRON, bevel=0.14)
add_box("HullBow", (0.0, 0.64, -2.55), (1.72, 1.12, 2.35), IRON, bevel=0.18)
add_box("BowProw", (0.0, 0.72, -3.72), (0.68, 0.92, 1.15), BRASS, bevel=0.10)
add_box("DeckPlanks", (0.0, 1.18, 0.35), (2.52, 0.14, 5.30), TIMBER_DK, bevel=0.03)
for sx in (-1.38, 1.38):
    add_box("Gunwale", (sx, 1.24, 0.25), (0.16, 0.24, 5.45), BRASS, bevel=0.03)
# Stern timber-and-iron wheelhouse with glowing crimson-amber bridge windows & twin copper exhaust stacks
add_box("Wheelhouse", (0.0, 1.85, 1.78), (2.10, 1.38, 2.05), TIMBER_DK, bevel=0.06)
add_box("WheelRoof", (0.0, 2.60, 1.78), (2.32, 0.16, 2.28), IRON, bevel=0.04)
add_box("BridgeSlitF", (0.0, 2.06, 0.74), (1.42, 0.34, 0.14), WARN, bevel=0.02)
for sx in (-0.65, 0.65):
    add_cyl("Funnel", (sx, 2.88, 2.42), 0.22, 0.26, 1.75, COPPER, 10, bevel=0.02)
    add_cyl("FunnelCap", (sx, 3.78, 2.42), 0.26, 0.24, 0.18, IRON, 10)
# Foredeck riveted turret mount + twin brass swivel cannons pointing forward (-Z)
add_cyl("GunMount", (0.0, 1.52, -2.15), 0.56, 0.68, 0.64, IRON, 10, bevel=0.03)
add_box("GunShield", (0.0, 1.98, -2.56), (1.28, 0.78, 0.16), IRON, (-16.0, 0.0, 0.0), bevel=0.03)
for bx in (-0.20, 0.20):
    add_cyl("BowCannon", (bx, 1.92, -3.12), 0.08, 0.11, 1.75, BRASS, 8, (82.0, 0.0, 0.0))
# Mainmast, angled gaff yard & bold crimson Corsair lugsail + battle lantern
add_cyl("Mast", (0.0, 3.32, -0.35), 0.10, 0.15, 4.45, TIMBER, 8)
add_cyl("Yardarm", (0.0, 5.10, -0.15), 0.07, 0.07, 3.35, TIMBER, 8, (76.0, 0.0, 0.0))
add_cyl("Boom", (0.0, 2.45, 0.05), 0.07, 0.07, 3.25, TIMBER, 8, (90.0, 0.0, 0.0))
add_box("CorsairSail", (0.0, 3.78, -0.02), (0.14, 2.55, 2.95), SAIL, (4.0, 0.0, 0.0), bevel=0.03)
add_box("SailStripe", (0.0, 3.78, -0.02), (0.18, 0.42, 2.98), IRON, (4.0, 0.0, 0.0), bevel=0.02)
add_box("Pennant", (0.0, 5.45, 0.65), (0.08, 0.42, 1.65), SAIL, bevel=0.02)
add_box("SternLamp", (0.0, 2.86, 2.86), (0.30, 0.36, 0.30), WARN, bevel=0.03)
export_glb("corsair_gunboat")

# ---------------------------------------------------------------------------
# 24. fishing_skiff: Sculpted Mediterranean Ghibli wooden sailboat with lateen sail & bow lantern
# ---------------------------------------------------------------------------
clear_scene()
# Tapered multi-section clinker wooden hull + painted terracotta gunwale rub-rail
add_box("SkiffMidHull", (0.0, 0.38, 0.25), (2.15, 0.82, 3.85), TIMBER, bevel=0.14)
add_box("SkiffBow", (0.0, 0.44, -2.05), (1.28, 0.76, 1.85), TIMBER, bevel=0.18)
add_box("SkiffProw", (0.0, 0.56, -3.00), (0.42, 0.68, 0.75), TIMBER_DK, bevel=0.08)
add_box("SkiffKeel", (0.0, -0.05, -0.15), (0.28, 0.22, 5.40), TIMBER_DK, bevel=0.03)
for sx in (-1.06, 1.06):
    add_box("GunwaleTrim", (sx, 0.82, 0.15), (0.14, 0.18, 4.10), ROOF, bevel=0.03)
add_box("TransomTrim", (0.0, 0.82, 2.16), (2.18, 0.18, 0.16), ROOF, bevel=0.03)
# Interior floorboards, 3 seated rowing thwarts, rope coil & stern tiller
for tz in (-0.95, 0.25, 1.45):
    add_box("Thwart", (0.0, 0.66, tz), (1.88, 0.10, 0.36), TIMBER_DK, bevel=0.02)
add_cyl("BowRopeCoil", (0.0, 0.74, -1.75), 0.32, 0.36, 0.14, ROPE, 10, bevel=0.02)
add_cyl("Tiller", (0.0, 0.94, 1.88), 0.04, 0.05, 1.05, TIMBER, 6, (78.0, 0.0, 0.0))
# Tapered timber mast, angled Mediterranean lateen yard & billowing cream canvas sail
add_cyl("SkiffMast", (0.0, 2.85, -0.45), 0.08, 0.12, 4.75, TIMBER_DK, 8)
add_cyl("LateenYard", (0.0, 4.15, 0.10), 0.055, 0.065, 4.85, TIMBER, 8, (64.0, 0.0, 0.0))
add_cyl("SkiffBoom", (0.0, 1.68, 0.65), 0.055, 0.065, 3.15, TIMBER, 8, (90.0, 0.0, 0.0))
add_box("LateenSail", (0.12, 3.05, 0.58), (0.12, 2.65, 2.85), CREAM_SAIL, (10.0, 6.0, 0.0), bevel=0.04)
add_box("SailBand", (0.13, 3.25, 0.58), (0.15, 0.32, 2.88), ROOF, (10.0, 6.0, 0.0), bevel=0.02)
# Brass bow lantern post + glowing warm amber sea-lamp
add_cyl("BowLanternPost", (0.0, 1.18, -2.75), 0.04, 0.05, 0.85, BRASS, 6)
add_box("BowLantern", (0.0, 1.66, -2.75), (0.26, 0.32, 0.26), GLOW, bevel=0.03)
export_glb("fishing_skiff")

# ---------------------------------------------------------------------------
# 25. cable_trolley: Aerial cableway brass twin-sheave carriage & hanging banded cargo cradle
# ---------------------------------------------------------------------------
clear_scene()
# Twin grooved brass cable wheels straddling the cable at y = 0 + iron carriage beam
for wz in (-0.36, 0.36):
    add_cyl("TrolleyWheel", (0.0, 0.06, wz), 0.22, 0.22, 0.12, BRASS, 12, (0.0, 0.0, 90.0), bevel=0.02)
    add_cyl("WheelAxle", (0.0, 0.06, wz), 0.07, 0.07, 0.26, IRON, 8, (0.0, 0.0, 90.0))
add_box("CarriageBar", (0.0, -0.14, 0.0), (0.22, 0.14, 0.96), IRON, bevel=0.02)
add_box("HangerStem", (0.0, -0.36, 0.0), (0.14, 0.36, 0.16), IRON, bevel=0.02)
# Dual hemp sling straps cradling an iron-banded wooden cargo crate
for sz in (-0.34, 0.34):
    add_cyl("SlingRope", (0.0, -0.62, sz), 0.035, 0.035, 0.58, ROPE, 6)
add_box("CargoCrate", (0.0, -0.88, 0.0), (0.86, 0.66, 0.88), TIMBER, bevel=0.04)
add_box("CrateBandTop", (0.0, -0.62, 0.0), (0.92, 0.10, 0.94), IRON, bevel=0.02)
add_box("CrateBandBot", (0.0, -1.14, 0.0), (0.92, 0.10, 0.94), IRON, bevel=0.02)
add_box("CratePlankX", (0.0, -0.88, 0.0), (0.90, 0.14, 0.92), TIMBER_DK, bevel=0.02)
# Warm amber hanging transit beacon lantern on carriage nose
add_box("TrolleyLamp", (0.0, -0.26, -0.52), (0.20, 0.26, 0.20), GLOW, bevel=0.02)
export_glb("cable_trolley")

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name("kit_buildings.blend")))
print("Exported 21 bevelled hero kit landmarks + 4 hero world props cleanly into", OUT)
