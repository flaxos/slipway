"""Sprint 09 Studio Ghibli bevelled hero props for The Last Ferry Before the Mist (Phase IV):
  - festival_lantern_arch.glb   (Harbour Festival timber-and-brass ceremonial entrance arch strung with
                                 warm amber & vermilion glowing paper lanterns, silk pennants & brass finials,
                                 boldly readable from ordinary airborne approach)
  - lee_interchange_pier.glb    (Sheltered lee-side wooden pontoon interchange pavilion with roofed
                                 passenger gallery, timber transfer davit, brass timetable bell & market stalls)
  - civic_market_pavilion.glb   (Consent-checked neighbourhood civic terrace cottage & market pavilion with
                                 warm plaster walls, terracotta gable roof, glowing evening windows & awning)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s9.py

Exports single-mesh joined upright Godot Y-up GLBs into game/assets/kit/ using material slot names
matched by KitVisuals.build_hero_prop().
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
IRON = make_mat("Iron", (0.24, 0.28, 0.32), 0.56, 0.45)
BRASS = make_mat("Brass", (0.78, 0.54, 0.21), 0.34, 0.72)
COPPER = make_mat("Copper", (0.68, 0.35, 0.19), 0.44, 0.52)
ROOF = make_mat("Roof", (0.74, 0.31, 0.22), 0.82, 0.0)
TEAL = make_mat("TealHull", (0.20, 0.48, 0.46), 0.72, 0.0)
PLASTER = make_mat("Plaster", (0.93, 0.87, 0.75), 0.86, 0.0)
SILK = make_mat("SilkGold", (0.94, 0.75, 0.36), 0.74, 0.0)
VERMILION = make_mat("BannerRed", (0.82, 0.24, 0.18), 0.76, 0.0)
GLOW = make_mat("Glow", (1.0, 0.76, 0.30), 0.26, 0.0, 2.5)
GLOW_RED = make_mat("GlowVermilion", (1.0, 0.42, 0.22), 0.30, 0.0, 2.2)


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
    joined.name = Path(filename).stem
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    # Place local origin cleanly at X/Z center, Y=0 base (Blender Z=0)
    out_path = str(OUT / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"Exported {out_path} ({len(joined.data.polygons)} polys)")


def build_festival_lantern_arch():
    """Tall 6.8 m harbour festival entrance arch spanning 3.84 m center-to-center (plinths sit squarely on Old Wharf planks!)."""
    clear_scene()
    parts = []
    # Twin sturdy timber piers at x = -1.92, +1.92 (outer plinth ±2.18 fits Old Wharf ±2.2 deck; 3.4 m clear walkway!)
    for sx in (-1.92, 1.92):
        add_box(parts, f"BasePlinth_{sx}", (0.52, 0.50, 0.72), (sx, 0.25, 0.0), TIMBER_DK, bevel=0.03)
        add_cyl(parts, f"MainPost_{sx}", 0.20, 5.8, (sx, 3.1, 0.0), TIMBER, verts=10)
        # Riveted iron base collar & brass cap ring
        add_cyl(parts, f"IronCollar_{sx}", 0.24, 0.42, (sx, 0.68, 0.0), IRON, verts=10)
        add_cyl(parts, f"BrassRing_{sx}", 0.24, 0.24, (sx, 5.6, 0.0), BRASS, verts=12)
        # Diagonal knee braces inward toward crown beam
        sign = -1.0 if sx > 0 else 1.0
        add_box(parts, f"Brace_{sx}", (1.10, 0.18, 0.18), (sx + sign * 0.45, 4.78, 0.0), TIMBER_DK, (0.0, 0.0, sign * 0.65), bevel=0.02)
        # Tall vertical festival pennant mast crowning each side pillar
        add_cyl(parts, f"FlagMast_{sx}", 0.075, 2.5, (sx, 7.0, 0.0), BRASS, verts=8)
        add_box(parts, f"Pennant_{sx}", (1.35, 0.56, 0.06), (sx + sign * 0.65, 7.70, 0.0), VERMILION, (0.0, 0.14 * sign, 0.0), bevel=0.01)
        add_box(parts, f"PennantGold_{sx}", (1.02, 0.40, 0.06), (sx + sign * 0.52, 7.02, 0.0), SILK, (0.0, -0.10 * sign, 0.0), bevel=0.01)
        # Brass pier side lantern
        add_box(parts, f"SideLantern_{sx}", (0.34, 0.44, 0.34), (sx + sign * 0.36, 3.55, 0.0), GLOW, bevel=0.025)
        add_box(parts, f"SideCap_{sx}", (0.44, 0.09, 0.44), (sx + sign * 0.36, 3.82, 0.0), COPPER, bevel=0.02)

    # Double crossbeams + properly downward-pitched terracotta gable canopy overhead (rx < 0 slopes North down, rx > 0 slopes South down!)
    add_box(parts, "LowerBeam", (4.9, 0.30, 0.40), (0.0, 5.45, 0.0), TIMBER_DK, bevel=0.03)
    add_box(parts, "UpperBeam", (5.4, 0.26, 0.52), (0.0, 6.08, 0.0), TIMBER, bevel=0.03)
    add_box(parts, "RoofSlopeN", (5.7, 0.16, 0.96), (0.0, 6.46, -0.40), ROOF, (-0.34, 0.0, 0.0), bevel=0.02)
    add_box(parts, "RoofSlopeS", (5.7, 0.16, 0.96), (0.0, 6.46, 0.40), ROOF, (0.34, 0.0, 0.0), bevel=0.02)
    add_box(parts, "RidgeBrass", (5.76, 0.16, 0.18), (0.0, 6.66, 0.0), BRASS, bevel=0.02)
    # Central brass festival crest plaque
    add_box(parts, "CrestPlaque", (2.2, 0.58, 0.18), (0.0, 5.78, 0.0), BRASS, bevel=0.03)

    # Row of 5 glowing paper festival lanterns draped beneath the lower beam (alternating amber & vermilion!)
    for i in range(5):
        lx = -1.36 + i * 0.68
        drop = 0.22 * math.sin((i / 4.0) * math.pi)
        ly = 4.92 - drop
        lmat = GLOW if i % 2 == 0 else GLOW_RED
        add_cyl(parts, f"LanternCord_{i}", 0.025, 0.34 + drop, (lx, ly + 0.29, 0.0), IRON, verts=6)
        add_cyl(parts, f"LanternBody_{i}", 0.22, 0.44, (lx, ly, 0.0), lmat, verts=10)
        add_cyl(parts, f"LanternCapT_{i}", 0.19, 0.07, (lx, ly + 0.24, 0.0), TIMBER_DK, verts=10)
        add_cyl(parts, f"LanternCapB_{i}", 0.15, 0.06, (lx, ly - 0.24, 0.0), BRASS, verts=10)

    export_joined(parts, "festival_lantern_arch.glb")


def build_lee_interchange_pier():
    """Sheltered Lee-Side Barge & Lift Interchange Pavilion (9.6 m x 6.4 m pontoon stage, north-facing open market, hoist & bell)."""
    clear_scene()
    parts = []
    # Heavy floating timber deck + pontoon floats underneath (y = 0 at deck top -> floats extend down to -1.15)
    add_box(parts, "MainDeck", (9.6, 0.32, 6.4), (0.0, -0.16, 0.0), TIMBER, bevel=0.03)
    for px in (-3.6, 0.0, 3.6):
        add_box(parts, f"Pontoon_{px}", (1.55, 0.85, 6.1), (px, -0.72, 0.0), TIMBER_DK, bevel=0.05)
    # 4 corner fender pilings with brass caps
    for fx in (-4.6, 4.6):
        for fz in (-3.0, 3.0):
            add_cyl(parts, f"Fender_{fx}_{fz}", 0.22, 3.2, (fx, 0.2, fz), TIMBER_DK, verts=8)
            add_cyl(parts, f"FenderCap_{fx}_{fz}", 0.24, 0.14, (fx, 1.82, fz), BRASS, verts=8)

    # Sheltered crossing market pavilion along SOUTH half (z = +1.35) opening NORTH toward the moored barge & open water view!
    for px in (-3.4, -0.4, 2.6):
        for pz in (0.25, 2.45):
            add_cyl(parts, f"Col_{px}_{pz}", 0.13, 3.1, (px, 1.55, pz), TIMBER_DK, verts=8)
    # Properly downward-pitched terracotta gable pavilion roof (rx < 0 slopes North down, rx > 0 slopes South down!)
    add_box(parts, "RoofNorth", (6.9, 0.18, 1.95), (-0.4, 3.42, 0.55), ROOF, (-0.32, 0.0, 0.0), bevel=0.02)
    add_box(parts, "RoofSouth", (6.9, 0.18, 1.95), (-0.4, 3.42, 2.15), ROOF, (0.32, 0.0, 0.0), bevel=0.02)
    add_box(parts, "RoofRidge", (7.0, 0.18, 0.22), (-0.4, 3.78, 1.35), COPPER, bevel=0.02)
    # Warm plastered south back wall + open north-facing market stall counter, glowing windows & downward-sloping awning!
    add_box(parts, "MarketBackWall", (5.2, 2.15, 0.18), (-0.6, 1.08, 2.38), PLASTER, bevel=0.02)
    add_box(parts, "WindowGlowL", (1.2, 0.78, 0.10), (-1.8, 1.55, 2.28), GLOW, bevel=0.02)
    add_box(parts, "WindowGlowR", (1.2, 0.78, 0.10), (0.6, 1.55, 2.28), GLOW, bevel=0.02)
    add_box(parts, "MarketCounter", (4.8, 0.98, 0.85), (-0.6, 0.49, 1.45), TIMBER, bevel=0.02)
    add_box(parts, "SilkAwning", (5.4, 0.12, 1.25), (-0.6, 2.44, 0.42), SILK, (-0.32, 0.0, 0.0), bevel=0.01)
    for ci, (cx, cz, cmat) in enumerate([(-2.3, 0.85, TEAL), (-1.5, 0.75, SILK), (1.1, 0.85, TIMBER_DK), (1.8, 0.75, VERMILION)]):
        add_box(parts, f"StallCrate_{ci}", (0.58, 0.48, 0.56), (cx, 0.24, cz), cmat, (0.0, 0.18 * ci, 0.0), bevel=0.02)
    # Brass timetable bell post + glowing lanterns on open north waterfront promenade
    add_cyl(parts, "BellPost", 0.09, 2.8, (-3.6, 1.4, -1.9), IRON, verts=8)
    add_cyl(parts, "TimetableBell", 0.22, 0.30, (-3.35, 2.42, -1.9), BRASS, verts=12)
    add_box(parts, "PromLantern1", (0.32, 0.40, 0.32), (-3.6, 2.95, -1.9), GLOW, bevel=0.02)
    add_box(parts, "PromLantern2", (0.32, 0.40, 0.32), (2.6, 2.95, 0.25), GLOW, bevel=0.02)

    # Compact Barge Cargo Lift Davit on east apron (x = +3.6) reaching north toward moored commuter barge!
    add_cyl(parts, "LiftMast", 0.16, 4.4, (3.65, 2.2, 0.2), IRON, verts=10)
    add_box(parts, "LiftBoom", (0.20, 0.22, 3.4), (3.65, 4.1, -1.1), IRON, (0.26, 0.0, 0.0), bevel=0.02)
    add_cyl(parts, "WinchDrum", 0.32, 0.65, (3.65, 1.05, 0.65), BRASS, (0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(parts, "HoistCable", 0.035, 2.1, (3.65, 3.25, -2.55), TIMBER_DK, verts=6)
    add_box(parts, "HoistCrate", (0.78, 0.62, 0.78), (3.65, 1.95, -2.55), TIMBER, bevel=0.02)

    export_joined(parts, "lee_interchange_pier.glb")


def build_civic_market_pavilion():
    """Consent-checked Neighbourhood Growth Cottage & Civic Market Stall (6.0 m x 5.2 m footprint, warm lit evening facade)."""
    clear_scene()
    parts = []
    # Stone-and-timber raised porch plinth
    add_box(parts, "Plinth", (6.0, 0.42, 5.2), (0.0, 0.21, 0.0), TIMBER_DK, bevel=0.03)
    add_box(parts, "PorchDeck", (5.8, 0.14, 1.55), (0.0, 0.46, -1.85), TIMBER, bevel=0.02)
    # Main warm Mediterranean plaster cottage body + gable triangles (sealed under downward-pitched roof!)
    add_box(parts, "MainWalls", (5.4, 3.25, 3.45), (0.0, 2.05, 0.65), PLASTER, bevel=0.04)
    add_box(parts, "GableUpper", (5.32, 0.85, 2.15), (0.0, 4.02, 0.65), PLASTER, bevel=0.02)
    # Corner timber half-timber framing
    for cx in (-2.68, 0.0, 2.68):
        add_box(parts, f"FrameF_{cx}", (0.18, 3.28, 0.16), (cx, 2.05, -1.08), TIMBER_DK, bevel=0.015)
        add_box(parts, f"FrameB_{cx}", (0.18, 3.28, 0.16), (cx, 2.05, 2.38), TIMBER_DK, bevel=0.015)
    add_box(parts, "MidBelt", (5.56, 0.18, 3.58), (0.0, 2.10, 0.65), TIMBER_DK, bevel=0.02)
    # Steep Studio Ghibli downward-pitched terracotta gable roof (rx < 0 slopes North down, rx > 0 slopes South down!)
    add_box(parts, "RoofN", (6.3, 0.20, 2.80), (0.0, 4.24, -0.45), ROOF, (-0.48, 0.0, 0.0), bevel=0.02)
    add_box(parts, "RoofS", (6.3, 0.20, 2.80), (0.0, 4.24, 1.75), ROOF, (0.48, 0.0, 0.0), bevel=0.02)
    add_box(parts, "RoofRidge", (6.38, 0.22, 0.26), (0.0, 4.90, 0.65), BRASS, bevel=0.02)
    add_cyl(parts, "StoveChimney", 0.22, 1.85, (1.85, 5.15, 1.35), COPPER, verts=10)
    add_cyl(parts, "ChimneyCap", 0.30, 0.14, (1.85, 6.12, 1.35), IRON, verts=10)

    # Glowing mullioned upper & ground windows (visible from air and pier!)
    for wx in (-1.45, 1.45):
        add_box(parts, f"WinGlowUp_{wx}", (1.05, 0.85, 0.12), (wx, 2.85, -1.09), GLOW, bevel=0.02)
        add_box(parts, f"WinFrameUp_{wx}", (1.18, 0.12, 0.20), (wx, 2.40, -1.14), TIMBER, bevel=0.015)
        add_box(parts, f"WinShutL_{wx}", (0.28, 0.88, 0.08), (wx - 0.68, 2.85, -1.12), TEAL, bevel=0.01)
        add_box(parts, f"WinShutR_{wx}", (0.28, 0.88, 0.08), (wx + 0.68, 2.85, -1.12), TEAL, bevel=0.01)
    # Front timber doorway + civic market stall awning over the porch
    add_box(parts, "FrontDoor", (1.05, 1.85, 0.14), (-1.45, 1.38, -1.08), TIMBER, bevel=0.02)
    add_box(parts, "MarketWindow", (1.85, 1.02, 0.12), (1.15, 1.55, -1.09), GLOW, bevel=0.02)
    add_box(parts, "MarketCounter", (2.15, 0.86, 0.65), (1.15, 0.90, -1.45), TIMBER, bevel=0.02)
    add_box(parts, "PorchAwning", (5.6, 0.12, 1.65), (0.0, 2.38, -1.78), VERMILION, (-0.34, 0.0, 0.0), bevel=0.015)
    add_box(parts, "AwningTrim", (5.64, 0.18, 0.10), (0.0, 2.08, -2.55), SILK, bevel=0.01)
    for px in (-2.55, 2.55):
        add_cyl(parts, f"PorchPost_{px}", 0.10, 1.85, (px, 1.38, -2.42), TIMBER_DK, verts=8)
        add_box(parts, f"PorchLantern_{px}", (0.26, 0.34, 0.26), (px, 1.82, -2.56), GLOW, bevel=0.02)

    export_joined(parts, "civic_market_pavilion.glb")


if __name__ == "__main__":
    build_festival_lantern_arch()
    build_lee_interchange_pier()
    build_civic_market_pavilion()
    print("Sprint 09 Blender hero props complete!")
