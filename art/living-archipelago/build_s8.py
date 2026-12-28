"""Sprint 08 Studio Ghibli bevelled hero props for A Workshop Over the Bay (Sky Harbour):
  - mast_ground_transfer_pad.glb  (Grounded timber-and-iron Airship Mast Receiving Apron with
                                   4 marked crate slots, hoist bumper rails & cableway gallows)
  - airship_deck_workshop.glb     (Riveted brass-and-oak onboard Sky-Workshop cabin for CSS Sovereign
                                   Dawn's starboard flight deck edge, copper forge & loading davit)
  - bulk_buyer_barge.glb          (Archipelago Bulk Buyer Freight Barge with timber cargo hold,
                                   aft brass wheelhouse, copper stack, loading booms & riding lamps)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/living-archipelago/build_s8.py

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


TIMBER = make_mat("Timber", (0.56, 0.42, 0.29), 0.78, 0.0)
TIMBER_DK = make_mat("TimberDark", (0.35, 0.25, 0.18), 0.86, 0.0)
IRON = make_mat("Iron", (0.24, 0.28, 0.32), 0.56, 0.45)
BRASS = make_mat("Brass", (0.76, 0.52, 0.20), 0.34, 0.72)
COPPER = make_mat("Copper", (0.68, 0.34, 0.19), 0.44, 0.52)
ROOF = make_mat("Roof", (0.70, 0.32, 0.24), 0.84, 0.0)
TEAL = make_mat("TealHull", (0.22, 0.46, 0.46), 0.72, 0.0)
PLASTER = make_mat("Plaster", (0.91, 0.85, 0.74), 0.86, 0.0)
SILK = make_mat("SilkGold", (0.90, 0.72, 0.36), 0.76, 0.0)
GLOW = make_mat("Glow", (1.0, 0.74, 0.30), 0.28, 0.0, 2.2)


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
    # Convert Godot Y-up (x, y, z) -> Blender Z-up (x, -z, y); default cylinder stands vertically along Godot +Y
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
    joined.name = filename.replace(".glb", "")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bb = [joined.matrix_world @ bpy.mathutils.Vector(c) for c in joined.bound_box] if hasattr(bpy, "mathutils") else []
    out_path = str(OUT / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    xs = [v.co.x for v in joined.data.vertices]
    ys = [v.co.y for v in joined.data.vertices]
    zs = [v.co.z for v in joined.data.vertices]
    # Note: Blender Z -> Godot Y, Blender Y -> Godot -Z
    print(
        f"Exported {out_path} ({len(joined.data.polygons)} polys) "
        f"Godot dims: W={max(xs)-min(xs):.2f}m H={max(zs)-min(zs):.2f}m D={max(ys)-min(ys):.2f}m minY={min(zs):.2f}m"
    )


def build_mast_ground_transfer_pad():
    clear_scene()
    parts = []
    # Heavy grounded timber-and-iron receiving apron (5.4 x 0.24 x 4.4 m)
    add_box(parts, "ApronFrame", (5.4, 0.22, 4.4), (0.0, 0.11, 0.0), IRON, bevel=0.025)
    for i in range(6):
        pz = -1.75 + i * 0.70
        add_box(parts, f"DeckPlank_{i}", (5.0, 0.10, 0.62), (0.0, 0.27, pz), TIMBER, bevel=0.018)
    # 4 painted brass-bordered crate transfer slots (PAD_CAP = 4)
    for sx in (-1.25, 1.25):
        for sz in (-0.95, 0.95):
            add_box(parts, f"SlotPad_{sx}_{sz}", (1.35, 0.04, 1.15), (sx, 0.34, sz), TIMBER_DK, bevel=0.01)
            add_box(parts, f"SlotTrimN_{sx}_{sz}", (1.42, 0.06, 0.08), (sx, 0.35, sz - 0.58), BRASS, bevel=0.01)
            add_box(parts, f"SlotTrimS_{sx}_{sz}", (1.42, 0.06, 0.08), (sx, 0.35, sz + 0.58), BRASS, bevel=0.01)
    # Riveted iron hoist bumper posts & overhead cableway gallows bar
    for sx in (-2.45, 2.45):
        add_box(parts, f"PostRear_{sx}", (0.22, 3.35, 0.22), (sx, 1.80, -1.95), IRON, bevel=0.02)
        add_box(parts, f"BumperFront_{sx}", (0.20, 1.05, 0.20), (sx, 0.72, 1.95), IRON, bevel=0.02)
        add_box(parts, f"RailSide_{sx}", (0.12, 0.12, 3.90), (sx, 1.10, 0.0), TIMBER_DK, bevel=0.015)
        add_cyl(parts, f"Sheave_{sx}", 0.34, 0.14, (sx * 0.65, 3.25, -1.95), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    add_box(parts, "TopGallowsBeam", (5.30, 0.24, 0.28), (0.0, 3.42, -1.95), IRON, bevel=0.025)
    add_box(parts, "RoofCanopy", (5.45, 0.14, 1.45), (0.0, 3.72, -1.65), ROOF, rot=(0.14, 0.0, 0.0), bevel=0.02)
    # Brass cableway anchor bollard & glowing amber dispatch lantern
    add_cyl(parts, "CableAnchorPost", 0.18, 2.35, (2.35, 1.38, 1.45), IRON, verts=10)
    add_cyl(parts, "CableAnchorCollar", 0.28, 0.20, (2.35, 2.35, 1.45), BRASS, verts=12)
    add_box(parts, "SignalLampCap", (0.48, 0.12, 0.48), (-2.45, 3.78, -1.95), COPPER, bevel=0.015)
    add_box(parts, "SignalLampGlow", (0.34, 0.36, 0.34), (-2.45, 3.55, -1.95), GLOW, bevel=0.01)
    export_joined(parts, "mast_ground_transfer_pad.glb")


def build_airship_deck_workshop():
    clear_scene()
    parts = []
    # Riveted iron deck skid & warm oak workshop deck facing -X (toward carrier flight deck centerline!)
    add_box(parts, "SkidBase", (5.8, 0.28, 9.2), (0.0, 0.14, 0.0), IRON, bevel=0.03)
    add_box(parts, "TimberFloor", (5.4, 0.12, 8.8), (0.0, 0.34, 0.0), TIMBER, bevel=0.02)
    # Rear starboard wall (+X), end walls (-Z/+Z), and open-bay timber columns along deck side (-X)
    add_box(parts, "WallStarboard", (0.28, 3.2, 8.6), (2.55, 1.95, 0.0), TIMBER_DK, bevel=0.025)
    add_box(parts, "WallBow", (5.2, 3.2, 0.28), (0.0, 1.95, -4.25), TIMBER_DK, bevel=0.025)
    add_box(parts, "WallStern", (5.2, 3.2, 0.28), (0.0, 1.95, 4.25), TIMBER_DK, bevel=0.025)
    # Glowing amber multi-pane porthole windows on bow/stern/port framing
    for wz in (-2.4, 0.0, 2.4):
        add_box(parts, f"ColumnPort_{wz}", (0.26, 3.2, 0.26), (-2.55, 1.95, wz), IRON, bevel=0.02)
        add_box(parts, f"WindowStar_{wz}", (0.14, 1.15, 1.35), (2.70, 2.15, wz), GLOW, bevel=0.015)
    add_box(parts, "PortLowWallBow", (0.24, 1.15, 2.2), (-2.55, 0.95, -3.1), TIMBER, bevel=0.02)
    add_box(parts, "PortLowWallStern", (0.24, 1.15, 2.2), (-2.55, 0.95, 3.1), TIMBER, bevel=0.02)
    # Pitched riveted terracotta & brass-ridged roof
    add_box(parts, "RoofSlopeW", (3.35, 0.18, 9.4), (-1.45, 3.88, 0.0), ROOF, rot=(0.0, 0.0, 0.24), bevel=0.025)
    add_box(parts, "RoofSlopeE", (3.35, 0.18, 9.4), (1.45, 3.88, 0.0), ROOF, rot=(0.0, 0.0, -0.24), bevel=0.025)
    add_box(parts, "RoofRidgeBrass", (0.32, 0.24, 9.5), (0.0, 4.32, 0.0), BRASS, bevel=0.02)
    # Copper cupola forge furnace & twin bronze steam exhaust stacks
    add_cyl(parts, "ForgeBody", 0.95, 2.10, (1.10, 1.45, -1.65), COPPER, verts=14)
    add_box(parts, "ForgeHearthGlow", (0.72, 0.56, 0.45), (0.18, 1.15, -1.65), GLOW, bevel=0.015)
    add_cyl(parts, "StackA", 0.30, 2.85, (1.10, 4.15, -1.65), IRON, verts=12)
    add_cyl(parts, "StackACap", 0.40, 0.22, (1.10, 5.55, -1.65), BRASS, verts=12)
    add_cyl(parts, "StackB", 0.24, 2.35, (1.35, 3.90, 0.45), COPPER, verts=12)
    # Interior oak workbench, brass lathe/anvil & swinging loading davit projecting toward flight deck (-X)
    add_box(parts, "BenchTop", (1.25, 0.16, 3.4), (1.35, 1.25, 1.85), TIMBER, bevel=0.02)
    add_box(parts, "Anvil", (0.45, 0.48, 0.85), (-0.45, 0.65, 0.25), IRON, bevel=0.02)
    add_cyl(parts, "DavitMast", 0.16, 3.1, (-2.65, 1.90, -0.35), IRON, verts=10)
    add_box(parts, "DavitBoom", (2.10, 0.18, 0.20), (-3.55, 3.35, -0.35), BRASS, rot=(0.0, 0.0, 0.18), bevel=0.015)
    add_box(parts, "EntryLantern", (0.42, 0.48, 0.42), (-2.95, 3.25, 1.25), GLOW, bevel=0.01)
    export_joined(parts, "airship_deck_workshop.glb")


def build_bulk_buyer_barge():
    clear_scene()
    parts = []
    # Heavy oak & riveted teal-iron cargo barge hull (6.2 x 2.0 x 14.0 m)
    add_box(parts, "HullMain", (5.8, 1.55, 11.4), (0.0, 0.78, 0.0), TEAL, bevel=0.14)
    add_box(parts, "HullBow", (4.4, 1.45, 2.6), (0.0, 0.86, -6.2), TEAL, bevel=0.18)
    add_box(parts, "HullStern", (5.0, 1.48, 2.2), (0.0, 0.84, 6.0), TEAL, bevel=0.14)
    add_box(parts, "GunwalePort", (0.28, 0.52, 12.6), (-2.88, 1.68, -0.2), TIMBER_DK, bevel=0.03)
    add_box(parts, "GunwaleStbd", (0.28, 0.52, 12.6), (2.88, 1.68, -0.2), TIMBER_DK, bevel=0.03)
    add_box(parts, "MainDeck", (5.3, 0.14, 11.8), (0.0, 1.56, -0.2), TIMBER, bevel=0.02)
    # Recessed timber cargo hold coaming & brass tie-down rails (forward & midships)
    add_box(parts, "HoldCoaming", (4.2, 0.65, 6.2), (0.0, 1.92, -1.8), TIMBER_DK, bevel=0.04)
    add_box(parts, "HoldFloor", (3.7, 0.12, 5.7), (0.0, 1.70, -1.8), TIMBER, bevel=0.02)
    # Guild tarped bulk cargo stacks inside the hold
    for cx, cz, ch, cm in [(-0.85, -3.1, 0.95, SILK), (0.85, -3.1, 0.88, TIMBER), (-0.85, -0.6, 0.92, TIMBER), (0.85, -0.6, 1.02, SILK)]:
        add_box(parts, f"HoldLot_{cx}_{cz}", (1.35, ch, 1.85), (cx, 1.76 + ch * 0.5, cz), cm, bevel=0.04)
    # Aft brass-trimmed wheelhouse & copper boiler funnel
    add_box(parts, "Wheelhouse", (3.8, 2.15, 3.1), (0.0, 2.68, 3.85), PLASTER, bevel=0.04)
    add_box(parts, "WheelhouseTrim", (4.0, 0.22, 3.3), (0.0, 3.78, 3.85), BRASS, bevel=0.02)
    add_box(parts, "WheelhouseRoof", (4.2, 0.22, 3.5), (0.0, 3.96, 3.85), ROOF, bevel=0.03)
    add_box(parts, "WheelhouseGlassF", (2.8, 0.72, 0.16), (0.0, 3.05, 2.26), GLOW, bevel=0.015)
    for sx in (-1.94, 1.94):
        add_box(parts, f"WheelhouseGlassS_{sx}", (0.16, 0.72, 1.65), (sx, 3.05, 3.85), GLOW, bevel=0.015)
    add_cyl(parts, "BoilerStack", 0.34, 2.35, (0.0, 4.45, 5.15), COPPER, verts=12)
    add_cyl(parts, "BoilerStackBand", 0.39, 0.22, (0.0, 5.25, 5.15), BRASS, verts=12)
    # Midships twin loading derrick mast & cross-boom + amber riding lamps
    add_cyl(parts, "DerrickMast", 0.18, 4.4, (0.0, 3.70, 1.65), IRON, verts=10)
    add_box(parts, "DerrickBoom", (0.18, 0.18, 4.2), (0.0, 4.85, -0.25), TIMBER, rot=(-0.22, 0.0, 0.0), bevel=0.02)
    add_box(parts, "BowLantern", (0.42, 0.48, 0.42), (0.0, 2.25, -6.95), GLOW, bevel=0.01)
    add_box(parts, "MastLantern", (0.40, 0.44, 0.40), (0.0, 5.95, 1.65), GLOW, bevel=0.01)
    export_joined(parts, "bulk_buyer_barge.glb")


if __name__ == "__main__":
    build_mast_ground_transfer_pad()
    build_airship_deck_workshop()
    build_bulk_buyer_barge()
