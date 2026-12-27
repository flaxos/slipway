"""Sprint 01 Studio Ghibli bevelled hero props for Slipway & Spire:
  - timber_washer.glb       (Barnacle Jack's timber sluice washer & copper drum)
  - timber_carriage.glb     (Barnacle Jack's overhead wheeled timber carriage + strapped log bundle)
  - sealed_parcel_crate.glb (First Light / Jack's stencilled export crate with brass bands & tag)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s1.py

Exports GLBs into game/assets/kit/ using material slot names matched by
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
CREAM_SAIL = make_mat("CreamSail", (0.95, 0.90, 0.78), 0.88, 0.0)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(name, pos, size, mat, rot_deg=(0.0, 0.0, 0.0), bevel=0.028):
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


def add_cyl(name, pos, radius_top, radius_bot, height, mat, segs=12, rot_deg=(0.0, 0.0, 0.0), bevel=0.018):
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
        bpy.context.view_layer.objects.active = objs[0]
        # Apply bevel modifiers before joining so all sub-parts bake into 1 low-draw-call mesh!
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


def build_timber_washer():
    """Barnacle Jack's timber sluice washer: heavy timber frame, slatted trough,
    copper feed pipe, riveted iron housing, and brass bearing pillows.
    Origin sits at base center (y=0 on pier deck).
    """
    # Base timber sleepers & 4 trestle legs
    for sx in (-1.35, 1.35):
        add_box(f"Sleeper_{sx}", (sx, 0.14, 0.0), (0.34, 0.28, 3.4), TIMBER_DK)
        for sz in (-1.25, 1.25):
            add_box(f"Leg_{sx}_{sz}", (sx * 0.92, 1.05, sz), (0.24, 1.85, 0.24), TIMBER)
        add_box(f"TopBeam_{sx}", (sx * 0.92, 1.98, 0.0), (0.26, 0.24, 3.0), TIMBER_DK)
    # Cross braces
    for sz in (-1.25, 0.0, 1.25):
        add_box(f"Cross_{sz}", (0.0, 0.85, sz), (2.55, 0.18, 0.18), TIMBER_DK)
    # Timber wash sluice trough along Z
    add_box("TroughFloor", (0.0, 1.15, 0.0), (1.75, 0.16, 3.25), TIMBER)
    for sx in (-0.86, 0.86):
        add_box(f"TroughWall_{sx}", (sx, 1.56, 0.0), (0.14, 0.78, 3.25), TIMBER)
        add_box(f"TroughStrap_{sx}", (sx * 1.04, 1.56, -0.95), (0.08, 0.82, 0.14), IRON)
        add_box(f"TroughStrapB_{sx}", (sx * 1.04, 1.56, 0.95), (0.08, 0.82, 0.14), IRON)
    # Riveted copper boiler tank & overhead water feed pipe
    add_cyl("BoilerTank", (-1.12, 1.48, -0.92), 0.46, 0.48, 1.65, COPPER, segs=14)
    add_cyl("BoilerBandA", (-1.12, 1.05, -0.92), 0.50, 0.50, 0.12, BRASS, segs=14)
    add_cyl("BoilerBandB", (-1.12, 1.92, -0.92), 0.50, 0.50, 0.12, BRASS, segs=14)
    add_cyl("BoilerChimney", (-1.12, 2.75, -0.92), 0.14, 0.17, 1.20, IRON, segs=10)
    add_cyl("FeedPipeVert", (-1.12, 2.55, 0.10), 0.10, 0.10, 1.10, COPPER, segs=10)
    add_cyl("FeedPipeHoriz", (-0.52, 2.98, 0.10), 0.09, 0.09, 1.30, COPPER, segs=10, rot_deg=(0.0, 0.0, 90.0))
    add_cyl("SprayNozzle", (0.0, 2.78, 0.10), 0.18, 0.08, 0.32, BRASS, segs=10)
    # Bearing pillow blocks flanking the drum shaft (separate rotating drum animated in Godot)
    for sx in (-1.02, 1.02):
        add_box(f"BearingBlock_{sx}", (sx, 2.18, 0.20), (0.28, 0.34, 0.42), IRON)
        add_cyl(f"BearingCollar_{sx}", (sx, 2.26, 0.20), 0.16, 0.16, 0.32, BRASS, segs=12, rot_deg=(0.0, 0.0, 90.0))
    # Drain chute at +Z end
    add_box("DrainChute", (0.0, 1.02, 1.92), (1.30, 0.12, 0.90), TIMBER_DK, rot_deg=(-18.0, 0.0, 0.0))
    export_glb("timber_washer")


def build_timber_carriage():
    """Barnacle Jack's overhead wheeled timber carriage carrying a lashed log lot.
    Origin at the top rail wheel contact (y=0), slung logs hanging beneath (-y).
    """
    # Overhead iron trolley chassis & flanged brass wheels
    add_box("TrolleyBeam", (0.0, -0.18, 0.0), (1.15, 0.22, 1.95), IRON)
    for sx in (-0.58, 0.58):
        add_box(f"SidePlate_{sx}", (sx, -0.28, 0.0), (0.10, 0.48, 1.75), IRON)
        for sz in (-0.65, 0.65):
            add_cyl(f"Sheave_{sx}_{sz}", (sx * 0.72, 0.06, sz), 0.22, 0.22, 0.14, BRASS, segs=12, rot_deg=(0.0, 0.0, 90.0))
    # Brass hoist block & twin sling chains/ropes
    add_box("HoistHeader", (0.0, -0.56, 0.0), (0.85, 0.24, 1.20), BRASS)
    for sx in (-0.42, 0.42):
        for sz in (-0.52, 0.52):
            add_cyl(f"SlingRope_{sx}_{sz}", (sx, -1.28, sz), 0.045, 0.045, 1.38, ROPE, segs=8)
    # Timber spreader cradle
    for sz in (-0.55, 0.55):
        add_box(f"CradleBar_{sz}", (0.0, -1.94, sz), (1.16, 0.14, 0.16), IRON)
    # 4 freshly washed driftwood timber logs bundled with ochre/cream yard mark bands
    log_offsets = [(-0.26, -1.62), (0.26, -1.62), (-0.18, -1.32), (0.22, -1.30)]
    for i, (lx, ly) in enumerate(log_offsets):
        mat = TIMBER if i % 2 == 0 else TIMBER_DK
        add_cyl(f"Log_{i}", (lx, ly, 0.0), 0.18, 0.20, 2.35, mat, segs=9, rot_deg=(90.0, 0.0, 0.0))
    # Painted cream/vermilion lot bands strapping the timber bundle
    for sz in (-0.55, 0.55):
        add_box(f"LotBand_{sz}", (0.0, -1.48, sz), (0.98, 0.62, 0.10), ROOF)
    add_box("YardStencilTag", (0.50, -1.48, 0.0), (0.06, 0.34, 0.62), CREAM_SAIL)
    export_glb("timber_carriage")


def build_sealed_parcel_crate():
    """Stencilled harbour export parcel crate: framed timber box, diagonal battens,
    brass corner cleats, coiled lash straps, and vermilion dispatch tag.
    Origin at bottom center (y=0), size ~0.82 x 0.62 x 0.82 m.
    """
    add_box("CrateCore", (0.0, 0.30, 0.0), (0.76, 0.54, 0.76), TIMBER)
    # Perimeter framing rails
    for sy in (0.06, 0.54):
        add_box(f"RailN_{sy}", (0.0, sy, -0.39), (0.82, 0.09, 0.06), TIMBER_DK, bevel=0.015)
        add_box(f"RailS_{sy}", (0.0, sy, 0.39), (0.82, 0.09, 0.06), TIMBER_DK, bevel=0.015)
        add_box(f"RailW_{sy}", (-0.39, sy, 0.0), (0.06, 0.09, 0.82), TIMBER_DK, bevel=0.015)
        add_box(f"RailE_{sy}", (0.39, sy, 0.0), (0.06, 0.09, 0.82), TIMBER_DK, bevel=0.015)
    # Brass corner cleats & central locking band
    for sx in (-0.39, 0.39):
        for sz in (-0.39, 0.39):
            add_box(f"Corner_{sx}_{sz}", (sx, 0.30, sz), (0.08, 0.58, 0.08), BRASS, bevel=0.012)
    add_box("LockStrapX", (0.0, 0.31, 0.0), (0.84, 0.60, 0.10), ROPE, bevel=0.012)
    add_box("LockStrapZ", (0.0, 0.31, 0.0), (0.10, 0.60, 0.84), ROPE, bevel=0.012)
    # Stencilled cream manifest card + vermilion wax/export seal on lid & side
    add_box("TopManifest", (0.0, 0.59, 0.0), (0.44, 0.04, 0.30), CREAM_SAIL, bevel=0.006)
    add_box("WaxSeal", (0.14, 0.61, 0.08), (0.14, 0.04, 0.14), ROOF, bevel=0.008)
    add_box("SideStencil", (0.40, 0.32, 0.0), (0.04, 0.24, 0.42), CREAM_SAIL, bevel=0.006)
    add_box("SideStripe", (-0.40, 0.32, 0.0), (0.04, 0.16, 0.52), ROOF, bevel=0.006)
    export_glb("sealed_parcel_crate")


if __name__ == "__main__":
    clear_scene()
    build_timber_washer()
    build_timber_carriage()
    build_sealed_parcel_crate()
    print("Exported Sprint 01 hero props ->", OUT)
