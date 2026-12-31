"""Sprint 03 Studio Ghibli bevelled hero props for Slipway & Spire:
  - dry_passenger_shelter.glb   (Covered dry waiting stop at Maren's old wharf post)
  - fish_seller_skiff.glb       (Reef fish-seller dory with canopy & woven cedar fish baskets)
  - commuter_awning_window.glb  (Lit residential window box & striped cloth awning for settled households)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s3.py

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
GLOW = make_mat("Glow", (1.0, 0.74, 0.30), 0.28, 0.0, 2.0)
CREAM_SAIL = make_mat("CreamSail", (0.95, 0.90, 0.78), 0.88, 0.0)
TEAL_HULL = make_mat("TealHull", (0.22, 0.46, 0.44), 0.68, 0.0)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(name, pos, size, mat, rot_deg=(0.0, 0.0, 0.0), bevel=0.022):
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


def add_cyl(name, pos, radius_top, radius_bot, height, mat, segs=10, rot_deg=(0.0, 0.0, 0.0), bevel=0.014):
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


def build_dry_passenger_shelter():
    """Covered wharf waiting stop built at Maren's old post after commissioning 'The dry hook':
    cantilevered timber deck bracket, slatted rain windbreak, bench, pitched terracotta canopy,
    copper rain gutter, brass hanging lamp, and painted ferry timetable board.
    """
    # Cantilever deck plinth + pilings descending cleanly into water below wharf
    add_box("DeckPlinth", (0.0, 0.08, 0.0), (2.2, 0.22, 3.8), TIMBER_DK)
    for sz in (-1.55, 1.55):
        add_cyl(f"Piling_{sz}", (0.85, -1.25, sz), 0.14, 0.17, 2.75, TIMBER_DK, segs=8)
        add_cyl(f"PostRear_{sz}", (0.82, 1.38, sz), 0.10, 0.11, 2.55, TIMBER_DK, segs=8)
        add_cyl(f"PostFront_{sz}", (-0.82, 1.50, sz), 0.09, 0.10, 2.80, TIMBER_DK, segs=8)
    # Rear rain-screen planking & timber waiting bench
    for i in range(5):
        add_box(f"WallPlank_{i}", (0.86, 0.52 + i * 0.42, 0.0), (0.12, 0.34, 3.35), TIMBER if i % 2 == 0 else TIMBER_DK)
    add_box("BenchSeat", (0.38, 0.56, 0.0), (0.62, 0.10, 2.85), TIMBER)
    for sz in (-1.05, 0.0, 1.05):
        add_box(f"BenchLeg_{sz}", (0.38, 0.30, sz), (0.50, 0.44, 0.12), TIMBER_DK)
    # Pitched terracotta rain roof + copper rain gutter + eaves trim
    add_box("RainRoof", (0.04, 2.74, 0.0), (2.55, 0.16, 4.25), ROOF, rot_deg=(0.0, 0.0, -14.0))
    add_box("RoofBeam", (-0.82, 2.86, 0.0), (0.18, 0.18, 3.95), TIMBER_DK)
    add_cyl("CopperGutter", (1.24, 2.40, 0.0), 0.06, 0.06, 4.20, COPPER, segs=8, rot_deg=(90.0, 0.0, 0.0))
    add_cyl("RainDownspout", (1.24, 1.25, 1.92), 0.05, 0.05, 2.25, COPPER, segs=8)
    # Warm hanging brass passenger lantern + painted route signboard
    add_cyl("LampChain", (-0.62, 2.60, 0.0), 0.025, 0.025, 0.46, IRON, segs=6)
    add_box("LampCap", (-0.62, 2.38, 0.0), (0.28, 0.08, 0.28), BRASS)
    add_box("LampGlow", (-0.62, 2.16, 0.0), (0.24, 0.34, 0.24), GLOW)
    add_box("SignFrame", (0.74, 1.56, -0.85), (0.10, 0.72, 1.08), TIMBER_DK)
    add_box("SignFace", (0.68, 1.56, -0.85), (0.04, 0.56, 0.92), CREAM_SAIL, bevel=0.008)
    # Sheltered hand-luggage parcel crate beside bench
    add_box("DryCrate", (0.32, 0.42, 1.48), (0.58, 0.48, 0.52), TIMBER)
    add_box("DryCrateBand", (0.32, 0.42, 1.48), (0.60, 0.10, 0.54), BRASS, bevel=0.006)
    export_glb("dry_passenger_shelter")


def build_fish_seller_skiff():
    """Visiting reef fish-seller dory: teal-and-timber clinker hull, awning frame,
    brass bow lantern, oar, and four woven cedar fish baskets on the thwarts.
    """
    # Clinker boat hull (tapered bow & stern)
    add_box("HullMid", (0.0, 0.34, 0.0), (2.05, 0.68, 3.6), TEAL_HULL, bevel=0.08)
    add_box("HullBow", (0.0, 0.42, -2.18), (1.35, 0.72, 1.35), TEAL_HULL, rot_deg=(0.0, 45.0, 0.0), bevel=0.06)
    add_box("HullStern", (0.0, 0.38, 2.02), (1.72, 0.64, 0.92), TEAL_HULL, bevel=0.05)
    # Gunwale trim, floor grating & cross thwarts
    add_box("DeckFloor", (0.0, 0.48, 0.0), (1.68, 0.12, 3.4), TIMBER_DK)
    for sx in (-0.96, 0.96):
        add_box(f"Gunwale_{sx}", (sx, 0.72, 0.0), (0.14, 0.14, 3.85), TIMBER)
    for sz in (-1.0, 0.2, 1.35):
        add_box(f"Thwart_{sz}", (0.0, 0.64, sz), (1.78, 0.10, 0.36), TIMBER)
    # Striped canvas sun-and-rain canopy over stern half
    for sx in (-0.86, 0.86):
        for sz in (-0.25, 1.65):
            add_cyl(f"CanopyPost_{sx}_{sz}", (sx, 1.42, sz), 0.04, 0.045, 1.48, TIMBER_DK, segs=6)
    for i in range(5):
        mat = CREAM_SAIL if i % 2 == 0 else ROOF
        add_box(f"CanopyStripe_{i}", (-0.76 + i * 0.38, 2.16, 0.70), (0.37, 0.08, 2.15), mat, bevel=0.008)
    # Bow brass lantern post & coiled mooring line
    add_cyl("BowPost", (0.0, 1.18, -2.55), 0.045, 0.055, 1.05, TIMBER_DK, segs=6)
    add_box("BowLamp", (0.0, 1.72, -2.55), (0.24, 0.30, 0.24), GLOW)
    add_cyl("MooringCoil", (0.38, 0.60, -1.65), 0.24, 0.26, 0.16, ROPE, segs=10)
    # Four woven cedar fish baskets filled with reef catch!
    for bi, (bx, bz) in enumerate([(-0.42, -0.45), (0.42, -0.45), (-0.40, 0.62), (0.40, 0.62)]):
        add_cyl(f"FishBasket_{bi}", (bx, 0.76, bz), 0.32, 0.25, 0.42, ROPE, segs=10)
        add_cyl(f"BasketRim_{bi}", (bx, 0.96, bz), 0.34, 0.34, 0.06, TIMBER, segs=10)
        add_cyl(f"CatchIce_{bi}", (bx, 0.92, bz), 0.26, 0.24, 0.08, CREAM_SAIL, segs=8)
    # Sweeping wooden rudder tiller at stern
    add_box("Tiller", (0.0, 0.88, 2.18), (0.10, 0.10, 1.15), TIMBER_DK, rot_deg=(10.0, 0.0, 0.0))
    export_glb("fish_seller_skiff")


def build_commuter_awning_window():
    """Warm illuminated window box, striped cloth awning & brass porch sconce
    mounted onto a Bunkhouse or Terrace Cottage when a commuter household settles.
    """
    # Timber window frame & glowing amber glass pane
    add_box("Frame", (0.0, 0.0, 0.0), (1.58, 1.18, 0.18), TIMBER_DK)
    add_box("GlassGlow", (0.0, 0.0, -0.04), (1.32, 0.92, 0.12), GLOW, bevel=0.008)
    add_box("MullionV", (0.0, 0.0, -0.09), (0.08, 0.94, 0.06), TIMBER_DK, bevel=0.006)
    add_box("MullionH", (0.0, 0.0, -0.09), (1.34, 0.08, 0.06), TIMBER_DK, bevel=0.006)
    # Striped cloth window awning
    for i in range(5):
        mat = ROOF if i % 2 == 0 else CREAM_SAIL
        add_box(f"AwningStripe_{i}", (-0.64 + i * 0.32, 0.74, -0.44), (0.31, 0.07, 0.96), mat, rot_deg=(24.0, 0.0, 0.0), bevel=0.008)
    for sx in (-0.82, 0.82):
        add_cyl(f"AwningBrace_{sx}", (sx, 0.45, -0.35), 0.025, 0.025, 0.78, IRON, segs=6, rot_deg=(58.0, 0.0, 0.0))
    # Window flower sill box & warm brass porch sconce
    add_box("FlowerBox", (0.0, -0.68, -0.22), (1.44, 0.24, 0.32), TIMBER)
    add_box("FoliageRow", (0.0, -0.50, -0.22), (1.32, 0.18, 0.24), TEAL_HULL, bevel=0.02)
    add_box("SconceBracket", (0.96, 0.16, -0.18), (0.14, 0.10, 0.28), BRASS, bevel=0.006)
    add_box("SconceGlow", (0.96, 0.02, -0.28), (0.20, 0.26, 0.20), GLOW, bevel=0.008)
    export_glb("commuter_awning_window")


if __name__ == "__main__":
    clear_scene()
    build_dry_passenger_shelter()
    build_fish_seller_skiff()
    build_commuter_awning_window()
    print("Exported Sprint 03 hero props ->", OUT)
