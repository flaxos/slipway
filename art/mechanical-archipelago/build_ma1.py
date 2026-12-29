"""Mechanical Archipelago · Sprint MA-1 Studio Ghibli bevelled mechanical & structural GLBs:
  1.  stone_foundation.glb         (Dressed basalt & mortar plinth with iron anchor bolts)
  2.  truss_beam.glb               (Riveted iron & timber lattice structural span beam)
  3.  cliff_bracket.glb            (Heavy cantilevered rock corbel bracket for cliff faces)
  4.  cable_anchor_block.glb       (Mortared basalt deadman block with twin brass turnbuckles)
  5.  steel_truss_pylon.glb        (7.6 m tapered iron lattice pylon with dual brass sheaves & beacon)
  6.  drive_axle.glb               (4.0 m horizontal turned-steel shaft on timber-iron trestles)
  7.  pillow_bearing.glb           (Cast-iron pedestal bearing with bronze oil-cup lubricator)
  8.  brass_gear_wheel.glb         (Timber-framed twin meshing 12-tooth brass gear wheel box)
  9.  overhead_pulley.glb          (5.2 m timber-iron gallows portal with grooved brass overhead sheave)
  10. rope_drum_winch.glb          (Flanged cast-iron hawser winding drum, pawl ratchet & drive wheel)
  11. drive_belt_span.glb          (4.0 m tensioned canvas/leather flat belt between flanged pulleys)
  12. stone_counterweight.glb      (4.8 m timber-iron guide tower with banded basalt counterweight block)
  13. modular_transfer_station.glb (5.2 m covered timber-iron transshipment hall with hoist beam & bays)
  14. remote_staging_rack.glb      (Grounded timber-brass remote material staging cradle & windsock)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/mechanical-archipelago/build_ma1.py

Exports single-mesh joined upright Godot Y-up GLBs into game/assets/kit/ using material slot names
matched by KitVisuals.build_hero_prop() / build_piece_node().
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


TIMBER = make_mat("Timber", (0.56, 0.41, 0.28), 0.78, 0.0)
TIMBER_DK = make_mat("TimberDark", (0.34, 0.24, 0.17), 0.86, 0.0)
STONE = make_mat("BasaltStone", (0.36, 0.38, 0.40), 0.88, 0.04)
STONE_LT = make_mat("MortarStone", (0.52, 0.51, 0.47), 0.86, 0.02)
IRON = make_mat("Iron", (0.23, 0.27, 0.31), 0.54, 0.48)
SOOT = make_mat("SootIron", (0.15, 0.17, 0.19), 0.62, 0.42)
BRASS = make_mat("Brass", (0.79, 0.56, 0.22), 0.32, 0.74)
COPPER = make_mat("Copper", (0.68, 0.35, 0.19), 0.44, 0.52)
ROOF = make_mat("Roof", (0.74, 0.31, 0.22), 0.82, 0.0)
ROPE = make_mat("RopeHemp", (0.64, 0.51, 0.32), 0.90, 0.0)
BELT = make_mat("LeatherBelt", (0.42, 0.24, 0.14), 0.76, 0.0)
MINT = make_mat("MintTrim", (0.28, 0.66, 0.58), 0.68, 0.06)
PEACH = make_mat("PeachCanvas", (0.91, 0.74, 0.56), 0.82, 0.0)
GLOW = make_mat("Glow", (1.0, 0.78, 0.32), 0.26, 0.0, 2.4)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(parts, name, size, loc, mat, rot=(0.0, 0.0, 0.0), bevel=0.024):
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


def add_beam_between(parts, name, p0, p1, thick, mat, bevel=0.014):
    dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 1e-4:
        return None
    mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
    # Build vertical box of height=length then align local +Z (Blender) to Godot direction (dx, -dz, dy)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(mid[0], -mid[2], mid[1]))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (thick, thick, length)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    from mathutils import Vector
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


def export_parts(parts, filename):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = Path(filename).stem
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for poly in obj.data.polygons:
        poly.use_smooth = False
    path = str(OUT / filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"Exported {filename}: {len(obj.data.polygons)} polys")


# 1. stone_foundation.glb — Stepped dressed basalt plinth seated firmly into rock/terrain (top deck at y=0.0, deep skirt y=-2.4..0.0)
def build_stone_foundation():
    clear_scene()
    p = []
    add_box(p, "BaseFoot", (4.2, 1.5, 4.2), (0.0, -1.55, 0.0), STONE, bevel=0.06)
    add_box(p, "MidTier", (3.95, 0.85, 3.95), (0.0, -0.45, 0.0), STONE_LT, bevel=0.05)
    add_box(p, "CapSlab", (4.0, 0.16, 4.0), (0.0, -0.04, 0.0), TIMBER, bevel=0.02)
    # Riveted corner iron tie-down straps & brass anchor bolts
    for sx in (-1.75, 1.75):
        for sz in (-1.75, 1.75):
            add_box(p, "TiePlate", (0.46, 0.08, 0.46), (sx, 0.04, sz), IRON, bevel=0.01)
            add_cyl(p, "AnchorBolt", 0.07, 0.14, (sx, 0.09, sz), BRASS, verts=8)
            add_box(p, "CornerStrap", (0.18, 1.4, 0.18), (sx * 1.08, -0.75, sz * 1.08), SOOT, bevel=0.01)
    # Recessed stone blocks along faces
    for side in (-1.98, 1.98):
        add_box(p, "QuoinX", (0.10, 0.34, 1.4), (side, -0.52, 0.0), STONE, bevel=0.02)
        add_box(p, "QuoinZ", (1.4, 0.34, 0.10), (0.0, -0.52, side), STONE, bevel=0.02)
    export_parts(p, "stone_foundation.glb")


# 2. truss_beam.glb — 4.0 m riveted iron & timber structural girder span along Z (top at y=0.0)
def build_truss_beam():
    clear_scene()
    p = []
    # Top plank walkway deck & twin iron chords
    add_box(p, "DeckPlank", (1.6, 0.14, 4.0), (0.0, -0.07, 0.0), TIMBER, bevel=0.02)
    for sx in (-0.72, 0.72):
        add_box(p, "TopChord", (0.14, 0.16, 4.0), (sx, -0.14, 0.0), IRON, bevel=0.015)
        add_box(p, "BotChord", (0.14, 0.16, 3.85), (sx, -0.92, 0.0), IRON, bevel=0.015)
        for z_post in (-1.85, -0.62, 0.62, 1.85):
            add_box(p, "VertPost", (0.12, 0.82, 0.12), (sx, -0.53, z_post), IRON, bevel=0.01)
            add_box(p, "Gusset", (0.16, 0.22, 0.22), (sx, -0.18, z_post), BRASS, bevel=0.01)
        # Diagonal Warren-truss struts
        add_beam_between(p, "Diag1", (sx, -0.90, -1.82), (sx, -0.16, -0.62), 0.09, SOOT)
        add_beam_between(p, "Diag2", (sx, -0.16, -0.62), (sx, -0.90, 0.62), 0.09, SOOT)
        add_beam_between(p, "Diag3", (sx, -0.90, 0.62), (sx, -0.16, 1.82), 0.09, SOOT)
    for z_tie in (-1.6, 0.0, 1.6):
        add_box(p, "CrossTie", (1.52, 0.10, 0.12), (0.0, -0.92, z_tie), SOOT, bevel=0.01)
    export_parts(p, "truss_beam.glb")


# 3. cliff_bracket.glb — Cantilevered rock-bolted cliff corbel bracket (rear rock wall +Z, cantilevered deck top at y=0.0)
def build_cliff_bracket():
    clear_scene()
    p = []
    add_box(p, "TopPad", (2.6, 0.18, 2.8), (0.0, -0.09, 0.0), TIMBER, bevel=0.025)
    add_box(p, "WallAnchorPlate", (2.5, 2.7, 0.28), (0.0, -1.35, 1.28), IRON, bevel=0.02)
    for sx in (-1.02, 1.02):
        add_box(p, "TopRail", (0.18, 0.22, 2.7), (sx, -0.24, 0.0), IRON, bevel=0.015)
        add_beam_between(p, "KneeStrut", (sx, -2.45, 1.22), (sx, -0.22, -1.18), 0.18, SOOT)
        add_beam_between(p, "MidBrace", (sx, -1.30, 1.22), (sx, -0.22, -0.10), 0.12, IRON)
        for by in (-0.45, -1.35, -2.25):
            add_cyl(p, "RockPin", 0.10, 0.55, (sx, by, 1.48), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=8)
    add_box(p, "FrontBumper", (2.6, 0.22, 0.18), (0.0, -0.20, -1.32), BRASS, bevel=0.015)
    export_parts(p, "cliff_bracket.glb")


# 4. cable_anchor_block.glb — Heavy basalt deadman anchor with iron tension straps & brass turnbuckle eyes
def build_cable_anchor_block():
    clear_scene()
    p = []
    add_box(p, "BlockBase", (2.5, 1.15, 2.5), (0.0, 0.57, 0.0), STONE, bevel=0.05)
    add_box(p, "BlockCap", (2.15, 0.55, 2.15), (0.0, 1.38, 0.0), STONE_LT, bevel=0.04)
    for sx in (-0.82, 0.82):
        add_box(p, "IronBand", (0.20, 1.72, 2.58), (sx, 0.84, 0.0), IRON, bevel=0.015)
    add_box(p, "AnchorSaddle", (1.85, 0.24, 0.86), (0.0, 1.75, 0.0), SOOT, bevel=0.02)
    # Twin forged brass cable clevis rings & turnbuckles
    for sx in (-0.48, 0.48):
        add_cyl(p, "ClevisPost", 0.14, 0.58, (sx, 2.02, 0.0), BRASS, verts=10)
        add_cyl(p, "CableDrumPin", 0.22, 0.18, (sx, 2.26, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_box(p, "MintPlaque", (0.86, 0.34, 0.08), (0.0, 0.92, -1.26), MINT, bevel=0.01)
    export_parts(p, "cable_anchor_block.glb")


# 5. steel_truss_pylon.glb — 7.6 m tall riveted lattice steel pylon with ladder, dual sheaves & amber beacon
def build_steel_truss_pylon():
    clear_scene()
    p = []
    add_box(p, "FootPlinth", (2.5, 0.38, 2.5), (0.0, 0.19, 0.0), STONE, bevel=0.04)
    # 4 tapered iron corner legs from ±1.05 at y=0.35 to ±0.42 at y=6.85
    bot_c = [(-1.05, 0.35, -1.05), (1.05, 0.35, -1.05), (1.05, 0.35, 1.05), (-1.05, 0.35, 1.05)]
    top_c = [(-0.42, 6.85, -0.42), (0.42, 6.85, -0.42), (0.42, 6.85, 0.42), (-0.42, 6.85, 0.42)]
    for i in range(4):
        add_beam_between(p, f"Leg{i}", bot_c[i], top_c[i], 0.14, IRON)
    # Horizontal & X-bracing tiers
    levels = [1.8, 3.5, 5.2, 6.8]
    for li, y in enumerate(levels):
        t = (y - 0.35) / (6.85 - 0.35)
        r = 1.05 * (1.0 - t) + 0.42 * t
        add_box(p, f"RingN{li}", (r * 2.05, 0.10, 0.10), (0.0, y, -r), SOOT, bevel=0.01)
        add_box(p, f"RingS{li}", (r * 2.05, 0.10, 0.10), (0.0, y, r), SOOT, bevel=0.01)
        add_box(p, f"RingW{li}", (0.10, 0.10, r * 2.05), (-r, y, 0.0), SOOT, bevel=0.01)
        add_box(p, f"RingE{li}", (0.10, 0.10, r * 2.05), (r, y, 0.0), SOOT, bevel=0.01)
    # Top crossarm with dual grooved brass sheaves & glowing amber beacon
    add_box(p, "TopDeck", (1.35, 0.18, 1.35), (0.0, 6.92, 0.0), TIMBER_DK, bevel=0.02)
    add_box(p, "CrossArm", (3.2, 0.24, 0.28), (0.0, 6.58, 0.0), IRON, bevel=0.02)
    for sx in (-1.28, 1.28):
        add_cyl(p, "Sheave", 0.36, 0.16, (sx, 6.58, 0.0), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=14)
        add_cyl(p, "SheaveAxle", 0.08, 0.34, (sx, 6.58, 0.0), SOOT, rot=(math.pi * 0.5, 0.0, 0.0), verts=8)
    add_cyl(p, "BeaconPost", 0.08, 0.65, (0.0, 7.25, 0.0), BRASS, verts=8)
    add_box(p, "BeaconLamp", (0.34, 0.34, 0.34), (0.0, 7.58, 0.0), GLOW, bevel=0.02)
    export_parts(p, "steel_truss_pylon.glb")


# 6. drive_axle.glb — 4.0 m horizontal transmission shaft along Z on braced trestle saddles
def build_drive_axle():
    clear_scene()
    p = []
    # Main steel drive shaft at y=0.95 along Z (-2.0..+2.0)
    add_cyl(p, "MainShaft", 0.11, 4.0, (0.0, 0.95, 0.0), IRON, rot=(math.pi * 0.5, 0.0, 0.0), verts=14)
    # Flanged brass couplings at both ends & center collar
    for sz in (-1.92, 0.0, 1.92):
        add_cyl(p, "Coupling", 0.22, 0.16, (0.0, 0.95, sz), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    # Twin timber-and-iron pedestal saddles
    for sz in (-1.25, 1.25):
        add_box(p, "SaddleBase", (1.10, 0.18, 0.42), (0.0, 0.09, sz), TIMBER_DK, bevel=0.02)
        add_box(p, "SaddlePost", (0.38, 0.78, 0.26), (0.0, 0.52, sz), IRON, bevel=0.015)
        add_box(p, "CapBrass", (0.44, 0.14, 0.30), (0.0, 1.12, sz), BRASS, bevel=0.01)
    export_parts(p, "drive_axle.glb")


# 7. pillow_bearing.glb — Cast-iron shaft pedestal bearing & corner mount with oil cup
def build_pillow_bearing():
    clear_scene()
    p = []
    add_box(p, "SolePlate", (1.35, 0.18, 1.35), (0.0, 0.09, 0.0), TIMBER_DK, bevel=0.02)
    add_box(p, "Pedestal", (0.84, 0.72, 0.64), (0.0, 0.52, 0.0), IRON, bevel=0.03)
    add_cyl(p, "BearingHub", 0.28, 0.78, (0.0, 0.95, 0.0), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=14)
    add_cyl(p, "CrossHub", 0.24, 0.78, (0.0, 0.95, 0.0), SOOT, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(p, "OilCup", 0.08, 0.26, (0.0, 1.34, 0.0), COPPER, verts=10)
    export_parts(p, "pillow_bearing.glb")


# 8. brass_gear_wheel.glb — Heavy timber-framed twin brass gear wheel housing
def build_brass_gear_wheel():
    clear_scene()
    p = []
    add_box(p, "BedFrame", (2.15, 0.24, 2.15), (0.0, 0.12, 0.0), TIMBER_DK, bevel=0.025)
    for sx in (-0.88, 0.88):
        add_box(p, "SideFrame", (0.20, 1.65, 1.75), (sx, 0.98, 0.0), TIMBER, bevel=0.02)
    add_box(p, "TopCross", (2.05, 0.20, 0.32), (0.0, 1.82, 0.0), IRON, bevel=0.015)
    # Primary big brass gear wheel (y=1.18) with 12 chunky readable teeth
    add_cyl(p, "BigWheel", 0.76, 0.24, (0.0, 1.18, -0.22), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
    for ti in range(12):
        ang = ti * (2.0 * math.pi / 12.0)
        ty = 1.18 + math.sin(ang) * 0.82
        tz = -0.22 + math.cos(ang) * 0.82
        add_box(p, f"ToothA{ti}", (0.24, 0.16, 0.16), (0.0, ty, tz), BRASS, rot=(ang, 0.0, 0.0), bevel=0.01)
    # Meshing smaller iron pinion gear at z=+0.66
    add_cyl(p, "PinionWheel", 0.42, 0.28, (0.0, 0.95, 0.66), COPPER, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    # Through-shafts protruding to N/S/E/W sockets at y=0.95
    add_cyl(p, "ShaftX", 0.11, 2.25, (0.0, 0.95, 0.66), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    add_cyl(p, "ShaftZ", 0.11, 2.25, (0.0, 0.95, 0.0), IRON, rot=(math.pi * 0.5, 0.0, 0.0), verts=10)
    export_parts(p, "brass_gear_wheel.glb")


# 9. overhead_pulley.glb — 5.2 m portal gallows with suspended brass haul sheave
def build_overhead_pulley():
    clear_scene()
    p = []
    add_box(p, "BaseSill", (2.2, 0.24, 2.0), (0.0, 0.12, 0.0), TIMBER_DK, bevel=0.025)
    for sx in (-0.88, 0.88):
        add_box(p, "Upright", (0.24, 4.75, 0.24), (sx, 2.55, 0.0), TIMBER, bevel=0.02)
        add_beam_between(p, "FootBrace", (sx, 0.22, 0.82), (sx, 1.75, 0.0), 0.14, TIMBER_DK)
        add_beam_between(p, "FootBraceN", (sx, 0.22, -0.82), (sx, 1.75, 0.0), 0.14, TIMBER_DK)
    add_box(p, "LintBeam", (2.35, 0.34, 0.36), (0.0, 4.92, 0.0), IRON, bevel=0.02)
    add_box(p, "SheaveClevis", (0.42, 0.58, 0.34), (0.0, 4.46, 0.0), SOOT, bevel=0.015)
    add_cyl(p, "OverheadSheave", 0.48, 0.18, (0.0, 4.18, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
    add_box(p, "CapRoof", (2.55, 0.16, 0.95), (0.0, 5.14, 0.0), ROOF, bevel=0.02)
    export_parts(p, "overhead_pulley.glb")


# 10. rope_drum_winch.glb — Flanged iron hawser drum, coiled hemp/steel rope & side drive wheel
def build_rope_drum_winch():
    clear_scene()
    p = []
    add_box(p, "WinchSkid", (3.1, 0.26, 3.0), (0.0, 0.13, 0.0), TIMBER_DK, bevel=0.03)
    for sx in (-1.05, 1.05):
        add_box(p, "SideCheek", (0.24, 1.75, 1.65), (sx, 1.08, 0.0), IRON, bevel=0.025)
    # Coiled rope drum + twin bronze end flanges
    add_cyl(p, "RopeCoil", 0.58, 1.80, (0.0, 1.18, 0.0), ROPE, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
    for sx in (-0.88, 0.88):
        add_cyl(p, "DrumFlange", 0.82, 0.12, (sx, 1.18, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
    # Side drive belt pulley & hand-brake lever + ratchet pawl
    add_cyl(p, "DriveWheel", 0.64, 0.18, (1.32, 1.18, 0.0), COPPER, rot=(0.0, 0.0, math.pi * 0.5), verts=16)
    add_cyl(p, "WinchAxle", 0.12, 3.05, (0.0, 1.18, 0.0), SOOT, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_beam_between(p, "BrakeLever", (-1.18, 0.85, 0.55), (-1.18, 2.25, 0.98), 0.09, BRASS)
    add_box(p, "FairleadArch", (2.35, 0.20, 0.24), (0.0, 2.38, -0.78), IRON, bevel=0.015)
    add_box(p, "StatusLamp", (0.26, 0.26, 0.26), (0.0, 2.58, -0.78), GLOW, bevel=0.015)
    export_parts(p, "rope_drum_winch.glb")


# 11. drive_belt_span.glb — 4.0 m leather flat belt stretched between flanged pulleys along Z
def build_drive_belt_span():
    clear_scene()
    p = []
    for sz in (-1.72, 1.72):
        add_box(p, "StandBase", (1.05, 0.18, 0.42), (0.0, 0.09, sz), TIMBER_DK, bevel=0.02)
        add_box(p, "StandPost", (0.22, 1.25, 0.22), (-0.32, 0.72, sz), IRON, bevel=0.015)
        add_box(p, "StandPostR", (0.22, 1.25, 0.22), (0.32, 0.72, sz), IRON, bevel=0.015)
        add_cyl(p, "BeltPulley", 0.34, 0.34, (0.0, 1.15, sz), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    # Upper & lower tensioned leather belt ribbons
    add_box(p, "BeltTop", (0.28, 0.06, 3.45), (0.0, 1.48, 0.0), BELT, bevel=0.008)
    add_box(p, "BeltBot", (0.28, 0.06, 3.45), (0.0, 0.82, 0.0), BELT, bevel=0.008)
    add_cyl(p, "TensionRoller", 0.14, 0.32, (0.0, 1.60, 0.0), COPPER, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    export_parts(p, "drive_belt_span.glb")


# 12. stone_counterweight.glb — 4.8 m braced guide tower with suspended iron-banded stone ballast
def build_stone_counterweight():
    clear_scene()
    p = []
    add_box(p, "TowerFoot", (2.4, 0.26, 2.4), (0.0, 0.13, 0.0), TIMBER_DK, bevel=0.03)
    for sx in (-0.98, 0.98):
        for sz in (-0.98, 0.98):
            add_box(p, "GuidePost", (0.20, 4.45, 0.20), (sx, 2.38, sz), TIMBER, bevel=0.018)
    add_box(p, "CrownFrame", (2.35, 0.28, 2.35), (0.0, 4.62, 0.0), IRON, bevel=0.02)
    # Suspended banded basalt counterweight block at mid-height
    add_box(p, "BallastStone", (1.35, 1.45, 1.35), (0.0, 2.15, 0.0), STONE, bevel=0.05)
    add_box(p, "BallastBandA", (1.44, 0.16, 1.44), (0.0, 2.55, 0.0), IRON, bevel=0.015)
    add_box(p, "BallastBandB", (1.44, 0.16, 1.44), (0.0, 1.75, 0.0), IRON, bevel=0.015)
    # Suspension ropes & crown brass sheaves
    for sx in (-0.38, 0.38):
        add_cyl(p, "DropRope", 0.05, 1.85, (sx, 3.72, 0.0), ROPE, verts=8)
        add_cyl(p, "CrownSheave", 0.34, 0.16, (sx, 4.68, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    export_parts(p, "stone_counterweight.glb")


# 13. modular_transfer_station.glb — 5.2 m open-sided covered mechanical transfer station with hoist I-beam & bays
def build_modular_transfer_station():
    clear_scene()
    p = []
    # Heavy timber loading deck (top at y=0.0, skirt y=-0.35..0.0)
    add_box(p, "StationDeck", (5.2, 0.32, 5.2), (0.0, -0.14, 0.0), TIMBER, bevel=0.03)
    add_box(p, "IronEdgeN", (5.25, 0.18, 0.18), (0.0, -0.05, -2.55), IRON, bevel=0.015)
    add_box(p, "IronEdgeS", (5.25, 0.18, 0.18), (0.0, -0.05, 2.55), IRON, bevel=0.015)
    # 4 corner structural columns + diagonal knee braces
    for sx in (-2.28, 2.28):
        for sz in (-2.28, 2.28):
            add_box(p, "Col", (0.28, 3.65, 0.28), (sx, 1.82, sz), TIMBER_DK, bevel=0.02)
            add_box(p, "ColFoot", (0.42, 0.26, 0.42), (sx, 0.13, sz), IRON, bevel=0.015)
    # Overhead steel transfer monorail I-beam & brass trolley block
    add_box(p, "HoistBeam", (0.34, 0.34, 5.55), (0.0, 3.35, 0.0), IRON, bevel=0.02)
    add_box(p, "HoistTrolley", (0.68, 0.44, 0.78), (0.0, 3.12, -0.65), BRASS, bevel=0.02)
    # Downward-pitched terracotta gable roof (rx<0 on north slope, rx>0 on south slope — crisp outward overhang!)
    add_box(p, "RoofSlopeW", (3.05, 0.16, 5.65), (-1.38, 4.02, 0.0), ROOF, rot=(0.0, 0.0, 0.28), bevel=0.02)
    add_box(p, "RoofSlopeE", (3.05, 0.16, 5.65), (1.38, 4.02, 0.0), ROOF, rot=(0.0, 0.0, -0.28), bevel=0.02)
    add_box(p, "RidgeCap", (0.42, 0.24, 5.72), (0.0, 4.46, 0.0), COPPER, bevel=0.02)
    # Painted mint cargo transfer bays & warm brass station lantern
    add_box(p, "BayRailW", (0.16, 0.85, 3.6), (-2.38, 0.45, 0.0), MINT, bevel=0.015)
    add_box(p, "BayRailE", (0.16, 0.85, 3.6), (2.38, 0.45, 0.0), MINT, bevel=0.015)
    add_box(p, "StationLantern", (0.38, 0.42, 0.38), (0.0, 3.68, -2.52), GLOW, bevel=0.02)
    export_parts(p, "modular_transfer_station.glb")


# 14. remote_staging_rack.glb — Grounded timber-and-brass material staging cradle for remote ledges
def build_remote_staging_rack():
    clear_scene()
    p = []
    add_box(p, "SkidFloor", (3.2, 0.24, 2.4), (0.0, 0.12, 0.0), TIMBER, bevel=0.025)
    for sx in (-1.45, 1.45):
        add_box(p, "SideFrame", (0.18, 1.25, 2.2), (sx, 0.72, 0.0), TIMBER_DK, bevel=0.02)
    add_box(p, "BackGuard", (3.1, 1.15, 0.16), (0.0, 0.68, 1.08), MINT, bevel=0.015)
    # Brass hoist beacon & peach windsock pole marking the landing/drop rack from the air!
    add_cyl(p, "BeaconPole", 0.07, 2.95, (-1.45, 1.55, -1.05), IRON, verts=8)
    add_box(p, "Windsock", (0.95, 0.34, 0.28), (-0.95, 2.72, -1.05), PEACH, bevel=0.02)
    add_box(p, "DropLamp", (0.30, 0.32, 0.30), (-1.45, 3.08, -1.05), GLOW, bevel=0.015)
    export_parts(p, "remote_staging_rack.glb")


if __name__ == "__main__":
    build_stone_foundation()
    build_truss_beam()
    build_cliff_bracket()
    build_cable_anchor_block()
    build_steel_truss_pylon()
    build_drive_axle()
    build_pillow_bearing()
    build_brass_gear_wheel()
    build_overhead_pulley()
    build_rope_drum_winch()
    build_drive_belt_span()
    build_stone_counterweight()
    build_modular_transfer_station()
    build_remote_staging_rack()
    print("ALL 14 MA-1 GLBs EXPORTED SUCCESSFULLY.")
