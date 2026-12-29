"""Mechanical Archipelago · Sprint MA-3 Studio Ghibli bevelled industrial station GLBs
with true axle-pivoted rotating sub-meshes (Rotor_*) & integrated 6-slot output rack bays:
  1. sawmill_station.glb    (Timber-frame circular sawmill, charcoal retort hood & Rotor_Saw)
  2. foundry_furnace.glb    (Basalt & iron blast cupola, glowing crucible & Rotor_Blower)
  3. ropeworks_loft.glb     (Twin-gantry hemp ropewalk & cable braider with Rotor_Spindle)
  4. machine_workshop.glb   (Covered brass-gear lathe & shaft mill with Rotor_Lathe)
  5. biofuel_still.glb      (Copper fish-oil screw press, condenser coil & Rotor_Press)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/mechanical-archipelago/build_ma3.py
"""
import math
from pathlib import Path
import bpy
from mathutils import Vector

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
MINT = make_mat("MintTrim", (0.28, 0.66, 0.58), 0.68, 0.06)
PEACH = make_mat("PeachCanvas", (0.91, 0.74, 0.56), 0.82, 0.0)
GLOW = make_mat("Glow", (1.0, 0.78, 0.32), 0.26, 0.0, 2.4)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(parts, name, size, loc, mat, rot=(0.0, 0.0, 0.0), bevel=0.022):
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


def add_cone(parts, name, r1, r2, h, loc, mat, rot=(0.0, 0.0, 0.0), verts=12):
    x, y, z = loc
    rx, ry, rz = rot
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = (rx, -rz, ry)
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def add_beam_between(parts, name, p0, p1, thick, mat, bevel=0.012):
    dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 1e-4:
        return None
    mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(mid[0], -mid[2], mid[1]))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (thick, thick, length)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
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


def add_output_rack_frame(parts, ox=1.25, oz=0.85, y_base=0.16):
    """Grounded timber-and-iron 6-slot output rack deck built cleanly into every station footprint."""
    add_box(parts, "OutRackBase", (1.65, 0.16, 1.20), (ox, y_base + 0.08, oz), TIMBER_DK)
    add_box(parts, "OutRackLip", (1.70, 0.08, 0.08), (ox, y_base + 0.18, oz + 0.58), MINT)
    for sx in (ox - 0.74, ox + 0.74):
        add_box(parts, f"OutPost_{sx:.2f}", (0.10, 0.72, 0.10), (sx, y_base + 0.40, oz - 0.52), IRON)


def join_group(parts, group_name, pivot_godot=(0.0, 0.0, 0.0)):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = group_name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    px, py, pz = pivot_godot
    bpy.context.scene.cursor.location = (px, -pz, py)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        raw_uvs = []
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                raw_uvs.append((v.x * 0.32, v.y * 0.32))
            elif ax >= ay:
                raw_uvs.append((v.y * 0.32, v.z * 0.32))
            else:
                raw_uvs.append((v.x * 0.32, v.z * 0.32))
        # Normalize per-polygon UVs strictly inside [0.02, 0.98] so Compatibility --low StandardMaterial3D
        # NEVER wraps across 2x2 painted atlas quadrants (eliminates terracotta bleed onto wood/copper!).
        min_u = min(u for u, _ in raw_uvs)
        max_u = max(u for u, _ in raw_uvs)
        min_v = min(v for _, v in raw_uvs)
        max_v = max(v for _, v in raw_uvs)
        span_u = max(1e-5, max_u - min_u)
        span_v = max(1e-5, max_v - min_v)
        scale_u = min(1.0, 0.92 / span_u)
        scale_v = min(1.0, 0.92 / span_v)
        for li, (u, v) in zip(poly.loop_indices, raw_uvs):
            nu = 0.04 + (u - min_u) * scale_u
            nv = 0.04 + (v - min_v) * scale_v
            uv_layer[li].uv = (max(0.02, min(0.98, nu)), max(0.02, min(0.98, nv)))
    return obj


def export_multi(filename, base_parts, rotor_defs):
    exported = [join_group(base_parts, "BaseMesh", (0.0, 0.0, 0.0))]
    for rname, rparts, rpivot in rotor_defs:
        exported.append(join_group(rparts, rname, rpivot))
    bpy.ops.object.select_all(action="DESELECT")
    total_polys = 0
    for o in exported:
        o.select_set(True)
        total_polys += len(o.data.polygons)
    bpy.context.view_layer.objects.active = exported[0]
    out_path = OUT / f"{filename}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"Exported {out_path.name:28s}  polys={total_polys:5d}  nodes={len(exported)}  size={out_path.stat().st_size // 1024:3d} KB")


# 1. sawmill_station.glb — Powered timber circular sawmill & charcoal kiln hood
def build_sawmill_station():
    clear_scene()
    base, rotor = [], []
    add_box(base, "DeckPlinth", (4.40, 0.24, 3.60), (0.0, 0.12, 0.0), TIMBER_DK)
    # 4 corner shelter posts + sloped terracotta shed roof over saw table
    for sx in (-1.95, 1.95):
        for sz in (-1.55, 1.55):
            add_box(base, f"Post_{sx}_{sz}", (0.20, 3.05, 0.20), (sx, 1.62, sz), TIMBER_DK)
    add_box(base, "RoofSlope", (4.65, 0.14, 3.85), (0.0, 3.22, 0.0), ROOF, rot=(0.14, 0.0, 0.0))
    add_box(base, "FasciaMint", (4.65, 0.18, 0.10), (0.0, 2.94, 1.88), MINT)
    # Timber sawbench carriage on left/center
    add_box(base, "SawBench", (2.30, 0.72, 1.25), (-0.65, 0.60, -0.35), TIMBER)
    add_box(base, "GuideRail", (2.35, 0.12, 0.12), (-0.65, 1.02, -0.82), IRON)
    add_cyl(base, "FeedLog", 0.22, 1.65, (-1.15, 1.18, -0.35), TIMBER_DK, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    # Rear iron charcoal retort kiln drum & short vent stack
    add_cyl(base, "CharcoalKiln", 0.58, 1.35, (1.15, 0.92, -0.95), SOOT, verts=12)
    add_cyl(base, "KilnFlue", 0.14, 1.95, (1.15, 2.45, -0.95), SOOT, verts=10)
    add_box(base, "KilnEmber", (0.34, 0.24, 0.08), (1.15, 0.58, -0.36), GLOW, bevel=0.008)
    # Shaft & belt drive hubs
    add_cyl(base, "DriveHubW", 0.16, 0.40, (-2.12, 0.95, 0.0), BRASS, rot=(0.0, 0.0, math.pi * 0.5))
    add_output_rack_frame(base, 1.10, 0.85)

    # Rotor_Saw pivoting at (-0.35, 1.10, -0.35) spinning around Z (bright brass/steel circular buzzsaw!)
    rx, ry, rz = -0.35, 1.10, -0.35
    add_cyl(rotor, "BladeDisc", 0.54, 0.05, (rx, ry, rz), IRON, rot=(math.pi * 0.5, 0.0, 0.0), verts=16)
    add_cyl(rotor, "BladeHub", 0.15, 0.14, (rx, ry, rz), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    for ti in range(12):
        ang = ti * (math.tau / 12.0)
        add_box(rotor, f"SawTooth_{ti}", (0.12, 0.08, 0.05), (rx + math.cos(ang) * 0.56, ry + math.sin(ang) * 0.56, rz), BRASS, rot=(0.0, 0.0, ang + 0.35), bevel=0.005)
    export_multi("sawmill_station", base, [("Rotor_Saw", rotor, (rx, ry, rz))])


# 2. foundry_furnace.glb — Powered volcanic ore & scrap blast cupola with glowing hearth
def build_foundry_furnace():
    clear_scene()
    base, rotor = [], []
    add_box(base, "StonePad", (4.20, 0.34, 3.60), (0.0, 0.17, 0.0), STONE)
    # Tapered basalt-and-soot-iron blast cupola on left
    add_cone(base, "CupolaLower", 1.15, 0.92, 1.85, (-0.75, 1.24, -0.25), STONE, verts=10)
    add_cyl(base, "CupolaBand1", 1.06, 0.12, (-0.75, 1.10, -0.25), IRON, verts=12)
    add_cyl(base, "CupolaBand2", 0.94, 0.12, (-0.75, 2.02, -0.25), BRASS, verts=12)
    add_cone(base, "CupolaStack", 0.84, 0.42, 2.15, (-0.75, 3.18, -0.25), SOOT, verts=12)
    add_cone(base, "StackRim", 0.42, 0.54, 0.26, (-0.75, 4.35, -0.25), COPPER, verts=12)
    # Glowing molten crucible tapping spout
    add_box(base, "HearthArch", (0.86, 0.78, 0.42), (-0.75, 0.76, 0.82), SOOT)
    add_box(base, "MoltenGlow", (0.52, 0.42, 0.12), (-0.75, 0.74, 1.02), GLOW, bevel=0.008)
    add_box(base, "IngotTrough", (0.56, 0.20, 0.95), (-0.75, 0.46, 1.32), IRON)
    # Blower duct feeding blast air into cupola
    add_box(base, "BlastDuct", (0.95, 0.34, 0.34), (0.38, 1.05, -0.65), COPPER)
    add_cyl(base, "BlowerHousing", 0.56, 0.34, (0.92, 1.05, -0.65), IRON, rot=(math.pi * 0.5, 0.0, 0.0), verts=14)
    add_output_rack_frame(base, 1.05, 0.82, y_base=0.34)

    # Rotor_Blower pivoting at (0.92, 1.05, -0.34) spinning around Z (external iron blast-fan flywheel!)
    bx, by, bz = 0.92, 1.05, -0.34
    add_cyl(rotor, "FanHub", 0.16, 0.18, (bx, by, bz), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)
    for bi in range(6):
        ang = bi * (math.tau / 6.0)
        add_box(rotor, f"Blade_{bi}", (0.46, 0.12, 0.07), (bx + math.cos(ang) * 0.26, by + math.sin(ang) * 0.26, bz), BRASS, rot=(0.0, 0.0, ang), bevel=0.008)
    export_multi("foundry_furnace", base, [("Rotor_Blower", rotor, (bx, by, bz))])


# 3. ropeworks_loft.glb — Powered hemp ropewalk & steel-core cable braider
def build_ropeworks_loft():
    clear_scene()
    base, rotor = [], []
    add_box(base, "WalkDeck", (4.40, 0.22, 3.40), (0.0, 0.11, 0.0), TIMBER)
    # Open twin-gantry ropewalk loft with peach canvas awning
    for sx in (-1.92, 1.92):
        for sz in (-1.45, 1.45):
            add_box(base, f"LoftPost_{sx}_{sz}", (0.18, 2.75, 0.18), (sx, 1.48, sz), TIMBER_DK)
    add_box(base, "AwningRoof", (4.55, 0.12, 3.55), (0.0, 2.95, 0.0), PEACH, rot=(-0.10, 0.0, 0.0))
    add_box(base, "MintEdge", (4.55, 0.16, 0.10), (0.0, 2.76, -1.74), MINT)
    # Braiding tension bench & hemp/cable bobbins
    add_box(base, "TensionBed", (2.80, 0.56, 0.92), (-0.45, 0.50, -0.55), TIMBER_DK)
    for bx in (-1.45, -0.65, 0.15):
        add_cyl(base, f"Bobbin_{bx:.1f}", 0.24, 0.52, (bx, 1.04, -0.55), ROPE, verts=12)
        add_cyl(base, f"BobCap_{bx:.1f}", 0.28, 0.06, (bx, 1.32, -0.55), BRASS, verts=12)
    # Guide line stretching to spindle wheel
    add_cyl(base, "CordStrand", 0.055, 2.35, (-0.35, 1.32, -0.55), ROPE, rot=(0.0, 0.0, math.pi * 0.5), verts=8)
    add_output_rack_frame(base, 1.05, 0.78)

    # Rotor_Spindle pivoting at (0.95, 1.32, -0.55) spinning around X (brass twisting wheel!)
    sx, sy, sz = 0.95, 1.32, -0.55
    add_cyl(rotor, "SpinAxle", 0.10, 0.42, (sx, sy, sz), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    for si in range(10):
        a0 = si * (math.tau / 10.0)
        a1 = (si + 1) * (math.tau / 10.0)
        p0 = (sx, sy + math.sin(a0) * 0.62, sz + math.cos(a0) * 0.62)
        p1 = (sx, sy + math.sin(a1) * 0.62, sz + math.cos(a1) * 0.62)
        add_beam_between(rotor, f"SpRim_{si}", p0, p1, 0.09, BRASS)
    for ki in range(4):
        ang = ki * (math.pi * 0.5)
        add_beam_between(rotor, f"SpSpoke_{ki}", (sx, sy, sz), (sx, sy + math.sin(ang) * 0.60, sz + math.cos(ang) * 0.60), 0.07, IRON)
    export_multi("ropeworks_loft", base, [("Rotor_Spindle", rotor, (sx, sy, sz))])


# 4. machine_workshop.glb — Powered precision brass-gear lathe & shaft-turning shop
def build_machine_workshop():
    clear_scene()
    base, rotor = [], []
    add_box(base, "ShopBase", (4.50, 0.28, 3.80), (0.0, 0.14, 0.0), STONE)
    # Workshop timber frame + steep terracotta gable roof + glowing warm inspection lamp
    for sx in (-2.00, 2.00):
        for sz in (-1.65, 1.65):
            add_box(base, f"ShopPost_{sx}_{sz}", (0.20, 3.10, 0.20), (sx, 1.72, sz), TIMBER_DK)
    add_box(base, "RoofL", (2.65, 0.14, 4.10), (-1.15, 3.55, 0.0), ROOF, rot=(0.0, 0.0, 0.34))
    add_box(base, "RoofR", (2.65, 0.14, 4.10), (1.15, 3.55, 0.0), ROOF, rot=(0.0, 0.0, -0.34))
    add_box(base, "RidgeCap", (0.26, 0.18, 4.15), (0.0, 4.02, 0.0), COPPER)
    add_box(base, "ShopLamp", (0.34, 0.30, 0.34), (-0.75, 2.85, -0.35), GLOW, bevel=0.01)
    # Heavy cast-iron precision metal lathe bed & brass headstock
    add_box(base, "LatheBase", (2.40, 0.85, 0.92), (-0.65, 0.70, -0.55), SOOT)
    add_box(base, "Headstock", (0.58, 0.62, 0.78), (-1.52, 1.38, -0.55), IRON)
    add_box(base, "Tailstock", (0.42, 0.50, 0.68), (0.32, 1.32, -0.55), IRON)
    add_box(base, "ToolPost", (0.38, 0.42, 0.54), (-0.58, 1.28, -0.25), MINT)
    add_output_rack_frame(base, 1.05, 0.92)

    # Rotor_Lathe pivoting at (-0.60, 1.42, -0.55) spinning around X (turned brass chuck & gear blank!)
    lx, ly, lz = -0.60, 1.42, -0.55
    add_cyl(rotor, "LatheSpindle", 0.10, 1.75, (lx, ly, lz), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(rotor, "ChuckWheel", 0.34, 0.22, (lx - 0.52, ly, lz), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(rotor, "GearWork", 0.26, 0.18, (lx + 0.18, ly, lz), COPPER, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    for ti in range(8):
        ang = ti * (math.tau / 8.0)
        add_box(rotor, f"Jaw_{ti}", (0.14, 0.08, 0.08), (lx - 0.52, ly + math.sin(ang) * 0.34, lz + math.cos(ang) * 0.34), SOOT, rot=(ang, 0.0, 0.0), bevel=0.006)
    export_multi("machine_workshop", base, [("Rotor_Lathe", rotor, (lx, ly, lz))])


# 5. biofuel_still.glb — Copper fish-oil press & biofuel condenser still
def build_biofuel_still():
    clear_scene()
    base, rotor = [], []
    add_box(base, "StillBase", (4.00, 0.28, 3.40), (0.0, 0.14, 0.0), TIMBER_DK)
    # Copper alembic kettle + arched vapour pipe + condenser vat
    add_cyl(base, "CopperKettle", 0.72, 1.45, (-0.95, 1.00, -0.45), COPPER, verts=14)
    add_cone(base, "KettleDome", 0.72, 0.26, 0.58, (-0.95, 2.00, -0.45), BRASS, verts=14)
    add_box(base, "FireGlow", (0.44, 0.28, 0.10), (-0.95, 0.45, 0.24), GLOW, bevel=0.008)
    add_beam_between(base, "VapourPipe", (-0.95, 2.26, -0.45), (0.45, 2.10, -0.45), 0.12, COPPER)
    add_cyl(base, "CondenserVat", 0.58, 1.55, (0.45, 1.05, -0.45), MINT, verts=14)
    add_cyl(base, "PressCage", 0.42, 0.88, (-0.95, 0.72, 0.82), IRON, verts=12)
    add_cyl(base, "PressScrew", 0.09, 1.32, (-0.95, 1.48, 0.82), BRASS, verts=10)
    add_output_rack_frame(base, 0.95, 0.82)

    # Rotor_Press pivoting at (-0.95, 2.08, 0.82) spinning around Y (horizontal brass press flywheel!)
    px, py, pz = -0.95, 2.08, 0.82
    add_cyl(rotor, "PressHub", 0.15, 0.18, (px, py, pz), BRASS, verts=12)
    for si in range(10):
        a0 = si * (math.tau / 10.0)
        a1 = (si + 1) * (math.tau / 10.0)
        p0 = (px + math.cos(a0) * 0.58, py, pz + math.sin(a0) * 0.58)
        p1 = (px + math.cos(a1) * 0.58, py, pz + math.sin(a1) * 0.58)
        add_beam_between(rotor, f"PRim_{si}", p0, p1, 0.08, COPPER)
    for ki in range(4):
        ang = ki * (math.pi * 0.5)
        add_beam_between(rotor, f"PArm_{ki}", (px, py, pz), (px + math.cos(ang) * 0.56, py, pz + math.sin(ang) * 0.56), 0.07, BRASS)
    export_multi("biofuel_still", base, [("Rotor_Press", rotor, (px, py, pz))])


if __name__ == "__main__":
    build_sawmill_station()
    build_foundry_furnace()
    build_ropeworks_loft()
    build_machine_workshop()
    build_biofuel_still()
