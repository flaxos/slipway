"""Sprint 02 Studio Ghibli bevelled hero props for Slipway & Spire:
  - tide_catch_rack.glb          (First Light lee-shore Public Tide-Catch Rack & tide gauge)
  - switchback_cottage_shell.glb (Inhabited switchback terrace shelter & rainwater cistern)
  - site_scaffold_frame.glb      (Staged construction plot timber stakes, sawhorse & frame ribs)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s2.py

Exports single-mesh joined GLBs into game/assets/kit/ using material slot names matched by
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
CREAM_SAIL = make_mat("CreamSail", (0.95, 0.90, 0.78), 0.88, 0.0)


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


def add_cyl(name, pos, radius_top, radius_bot, height, mat, segs=10, rot_deg=(0.0, 0.0, 0.0), bevel=0.016):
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


def build_tide_catch_rack():
    """Public Tide-Catch Rack on First Light lee shore: slatted driftwood crib,
    painted cream/vermilion tide gauge mast, rope crossbar, and brass tide bell.
    """
    # Timber ground skids & crib deck
    for sz in (-0.95, 0.95):
        add_box(f"Skid_{sz}", (0.0, 0.12, sz), (3.4, 0.22, 0.26), TIMBER_DK)
    for i in range(6):
        add_box(f"DeckPlank_{i}", (-1.35 + i * 0.54, 0.28, 0.0), (0.44, 0.10, 2.25), TIMBER if i % 2 == 0 else TIMBER_DK)
    # Slatted catch rails on back & sides
    for sx in (-1.62, 1.62):
        for sz in (-1.0, 1.0):
            add_cyl(f"Post_{sx}_{sz}", (sx, 0.92, sz), 0.09, 0.11, 1.65, TIMBER_DK, segs=8)
        add_box(f"SideRail_{sx}", (sx, 1.25, 0.0), (0.12, 0.14, 2.15), TIMBER)
    add_box("BackRailLo", (0.0, 0.88, 1.0), (3.35, 0.14, 0.12), TIMBER)
    add_box("BackRailHi", (0.0, 1.48, 1.0), (3.35, 0.14, 0.12), TIMBER)
    # Tide-gauge painted mast & brass bell on east end
    add_cyl("TideMast", (1.85, 1.75, -0.85), 0.09, 0.12, 3.5, TIMBER_DK, segs=8)
    for band in range(4):
        mat = CREAM_SAIL if band % 2 == 0 else ROOF
        add_box(f"GaugeMark_{band}", (1.85, 0.65 + band * 0.42, -0.72), (0.24, 0.34, 0.06), mat, bevel=0.008)
    add_box("BellArm", (1.52, 3.22, -0.85), (0.78, 0.12, 0.12), IRON)
    add_cyl("TideBell", (1.25, 2.94, -0.85), 0.10, 0.22, 0.32, BRASS, segs=12)
    add_box("LampCap", (1.85, 3.56, -0.85), (0.30, 0.34, 0.30), GLOW)
    add_cyl("RopeCoil", (-1.85, 0.42, -0.85), 0.26, 0.28, 0.24, ROPE, segs=10)
    export_glb("tide_catch_rack")


def build_switchback_cottage_shell():
    """Terrace cottage shell with copper rainwater barrel & gable shutter awning
    for the inhabited switchback overlooking First Light Bay.
    """
    # Raised stone-and-timber sill platform
    add_box("Plinth", (0.0, 0.24, 0.0), (5.4, 0.48, 4.4), IRON)
    add_box("PorchDeck", (0.0, 0.54, -1.85), (5.2, 0.14, 1.35), TIMBER)
    # Cottage walls
    add_box("Body", (0.0, 1.85, 0.35), (4.6, 2.65, 3.3), CREAM_SAIL)
    for sx in (-2.34, 2.34):
        for sz in (-1.28, 1.98):
            add_box(f"CornerPost_{sx}_{sz}", (sx, 1.85, sz), (0.22, 2.75, 0.22), TIMBER_DK)
    # Terracotta gable roof & timber eaves
    for side in (-1.0, 1.0):
        add_box(f"Roof_{side}", (side * 1.38, 3.68, 0.25), (3.15, 0.20, 4.35), ROOF, rot_deg=(0.0, 0.0, -side * 28.0))
    add_box("RidgeBeam", (0.0, 4.34, 0.25), (0.26, 0.26, 4.45), TIMBER_DK)
    # Front warm window, shuttered door & porch posts
    add_box("Door", (-0.85, 1.55, -1.32), (1.05, 1.95, 0.10), TIMBER_DK)
    add_box("Window", (1.05, 1.88, -1.32), (1.18, 0.92, 0.10), GLOW)
    add_box("Awning", (1.05, 2.50, -1.62), (1.42, 0.09, 0.72), ROOF, rot_deg=(24.0, 0.0, 0.0))
    for sx in (-2.25, 2.25):
        add_cyl(f"PorchPost_{sx}", (sx, 1.65, -2.35), 0.09, 0.10, 2.20, TIMBER_DK, segs=8)
    # Copper rainwater gutter, downspout & cistern barrel!
    add_cyl("GutterPipe", (2.62, 2.92, 0.25), 0.07, 0.07, 4.2, COPPER, segs=8, rot_deg=(90.0, 0.0, 0.0))
    add_cyl("Downspout", (2.68, 1.85, -1.65), 0.06, 0.06, 2.1, COPPER, segs=8)
    add_cyl("RainCistern", (2.72, 0.92, -1.65), 0.46, 0.48, 1.15, TIMBER, segs=12)
    add_cyl("CisternBandA", (2.72, 0.65, -1.65), 0.50, 0.50, 0.08, BRASS, segs=12)
    add_cyl("CisternBandB", (2.72, 1.20, -1.65), 0.50, 0.50, 0.08, BRASS, segs=12)
    export_glb("switchback_cottage_shell")


def build_site_scaffold_frame():
    """Staged construction plot frame: 4 corner layout stakes, vermilion pad border,
    timber framing posts, sawhorse, and hoist pulley crossbeam.
    """
    # Timber pad perimeter framing (4.0 x 4.0 m)
    for sz in (-1.95, 1.95):
        add_box(f"PadBorderZ_{sz}", (0.0, 0.10, sz), (4.1, 0.14, 0.18), ROOF)
    for sx in (-1.95, 1.95):
        add_box(f"PadBorderX_{sx}", (sx, 0.10, 0.0), (0.18, 0.14, 3.8), ROOF)
    # Corner scaffold uprights & diagonal bracing
    for sx in (-1.85, 1.85):
        for sz in (-1.85, 1.85):
            add_cyl(f"Stake_{sx}_{sz}", (sx, 1.55, sz), 0.09, 0.11, 3.1, TIMBER, segs=8)
        add_box(f"SideTie_{sx}", (sx, 2.75, 0.0), (0.14, 0.16, 3.85), TIMBER_DK)
    add_box("FrontBeam", (0.0, 2.95, -1.85), (3.95, 0.18, 0.16), TIMBER)
    add_box("BackBeam", (0.0, 2.95, 1.85), (3.95, 0.18, 0.16), TIMBER)
    add_box("HoistBeam", (0.0, 3.05, 0.0), (0.20, 0.22, 3.95), TIMBER_DK)
    add_cyl("ScaffoldPulley", (0.0, 2.72, 0.0), 0.22, 0.22, 0.12, BRASS, segs=10, rot_deg=(0.0, 0.0, 90.0))
    # Carpenter sawhorse & chalk plan board
    add_box("SawhorseTop", (-0.85, 0.72, -0.55), (1.25, 0.12, 0.18), TIMBER)
    for lx in (-1.35, -0.35):
        add_box(f"SawLegA_{lx}", (lx, 0.36, -0.70), (0.10, 0.72, 0.10), TIMBER_DK, rot_deg=(16.0, 0.0, 0.0))
        add_box(f"SawLegB_{lx}", (lx, 0.36, -0.40), (0.10, 0.72, 0.10), TIMBER_DK, rot_deg=(-16.0, 0.0, 0.0))
    add_box("PlanBoard", (1.65, 1.25, -1.75), (0.78, 0.56, 0.08), CREAM_SAIL, rot_deg=(-15.0, -25.0, 0.0))
    export_glb("site_scaffold_frame")


if __name__ == "__main__":
    clear_scene()
    build_tide_catch_rack()
    build_switchback_cottage_shell()
    build_site_scaffold_frame()
    print("Exported Sprint 02 hero props ->", OUT)
