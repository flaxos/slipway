"""Lanternmouth Bay · Handcrafted Coastal & Harbour Prop GLBs (Sprints LB-1..LB-4)
Bevelled Ghibli-styled sandstone, weathered timber, verdigris copper, soot iron, and brass props
with normalized [0.02, 0.98] per-polygon UVs and true axle-pivoted rotating sub-meshes (Rotor_*):
  1. lb_watchfire_beacon.glb       (9.6 m octagonal sandstone entrance lighthouse ruin + Rotor_BeaconLens)
  2. lb_derelict_jetty_cairn.glb   (weathered broken pilings, mooring ring & salt-bleached stone survey cairn)
  3. lb_coastal_gum_cluster.glb    (gnarled wind-bent coastal eucalyptus grove & ochre sandstone talus)
  4. lb_sandstone_quarry_derrick.glb (timber & iron quarry gantry derrick + cut sandstone blocks + Rotor_BoomSheave)
  5. lb_harbour_shipyard_slip.glb  (timber drydock slipway cradle rails, gantry & Rotor_SlipWinch)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/lanternmouth/build_lanternmouth_props.py
"""
import math
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/props"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgb, rough=0.82, metal=0.0, emit=0.0):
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


SANDSTONE = make_mat("OchreSandstone", (0.64, 0.48, 0.32), 0.88, 0.02)
SANDSTONE_DK = make_mat("IronstoneBand", (0.44, 0.30, 0.22), 0.90, 0.04)
SANDSTONE_LT = make_mat("BleachedStone", (0.70, 0.59, 0.44), 0.88, 0.0)
TIMBER = make_mat("WeatheredTimber", (0.50, 0.38, 0.27), 0.82, 0.0)
TIMBER_SALT = make_mat("SaltDriftwood", (0.61, 0.54, 0.45), 0.86, 0.0)
TIMBER_DK = make_mat("TarredPiling", (0.29, 0.22, 0.17), 0.88, 0.0)
IRON = make_mat("WroughtIron", (0.22, 0.26, 0.30), 0.56, 0.48)
BRASS = make_mat("TarnishedBrass", (0.78, 0.56, 0.22), 0.34, 0.72)
VERDIGRIS = make_mat("VerdigrisCopper", (0.29, 0.62, 0.54), 0.62, 0.22)
CANVAS = make_mat("PeachCanvas", (0.90, 0.73, 0.54), 0.84, 0.0)
BARK = make_mat("GumBark", (0.64, 0.58, 0.48), 0.88, 0.0)
LEAF_A = make_mat("GumCanopyDeep", (0.20, 0.43, 0.30), 0.84, 0.0)
LEAF_B = make_mat("GumCanopySun", (0.35, 0.55, 0.34), 0.82, 0.0)
GLASS_LENS = make_mat("FresnelGlass", (0.28, 0.38, 0.40), 0.22, 0.14, 0.0)
ROPE = make_mat("HempRope", (0.72, 0.60, 0.40), 0.90, 0.0)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def add_box(parts, name, size, loc, mat, rot=(0.0, 0.0, 0.0), bevel=0.020):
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


def add_cone(parts, name, r1, r2, h, loc, mat, rot=(0.0, 0.0, 0.0), verts=10):
    x, y, z = loc
    rx, ry, rz = rot
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = (rx, -rz, ry)
    obj.data.materials.append(mat)
    parts.append(obj)
    return obj


def add_ico(parts, name, radius, scale_xyz, loc, mat, subdiv=2):
    x, y, z = loc
    sx, sy, sz = scale_xyz
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (sx, sz, sy)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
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
    bl_piv = Vector((px, -pz, py))
    for v in obj.data.vertices:
        v.co -= bl_piv
    obj.location = bl_piv
    obj.data.update()
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax = 0 if (abs(n.x) >= abs(n.y) and abs(n.x) >= abs(n.z)) else (1 if abs(n.y) >= abs(n.z) else 2)
        raw = []
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            u, v = (co.y, co.z) if ax == 0 else ((co.x, co.z) if ax == 1 else (co.x, co.y))
            raw.append((li, u, v))
        us = [r[1] for r in raw]
        vs = [r[2] for r in raw]
        umin, umax = min(us), max(us)
        vmin, vmax = min(vs), max(vs)
        du = max(1e-4, umax - umin)
        dv = max(1e-4, vmax - vmin)
        for li, u, v in raw:
            uv_layer[li].uv = (0.02 + 0.96 * ((u - umin) / du), 0.02 + 0.96 * ((v - vmin) / dv))
    for poly in mesh.polygons:
        poly.use_smooth = False
    return obj


def export_glb(filename, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    out_path = OUT / filename
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_apply=False,
    )
    tris = sum(len(o.data.polygons) for o in objs)
    print(f"EXPORTED {out_path.name:34s} | objs={len(objs)} | polys={tris:5d} | {out_path.stat().st_size // 1024:4d} KB")


def build_watchfire_beacon():
    """9.6 m octagonal sandstone entrance lighthouse ruin with iron gallery, cupola & Rotor_BeaconLens."""
    clear_scene()
    body = []
    # Rooted sandstone plinth (extends -1.8 m below pivot so slopes never leave floating corners!)
    add_cone(body, "PlinthDeep", 3.15, 2.75, 2.40, (0.0, -0.60, 0.0), SANDSTONE_DK, verts=8)
    add_cone(body, "PlinthStep", 2.75, 2.50, 0.70, (0.0, 0.90, 0.0), SANDSTONE_LT, verts=8)
    # Tapered ashlar sandstone shaft with alternating ironstone & bleached courses
    add_cone(body, "ShaftLower", 2.38, 2.02, 2.60, (0.0, 2.50, 0.0), SANDSTONE, verts=8)
    add_cone(body, "BeltBand1", 2.12, 2.06, 0.34, (0.0, 3.85, 0.0), SANDSTONE_DK, verts=8)
    add_cone(body, "ShaftUpper", 1.98, 1.62, 2.70, (0.0, 5.30, 0.0), SANDSTONE_LT, verts=8)
    add_cone(body, "CorbelRing", 1.66, 2.12, 0.56, (0.0, 6.86, 0.0), SANDSTONE_DK, verts=8)
    # Iron gallery deck & weathered railing posts
    add_cyl(body, "GalleryDeck", 2.22, 0.18, (0.0, 7.22, 0.0), IRON, verts=8)
    for i in range(8):
        ang = i * (math.pi / 4.0)
        gx = math.cos(ang) * 2.08
        gz = math.sin(ang) * 2.08
        add_box(body, f"RailPost_{i}", (0.10, 0.96, 0.10), (gx, 7.78, gz), IRON, bevel=0.01)
        nx = math.cos(ang + math.pi / 4.0) * 2.08
        nz = math.sin(ang + math.pi / 4.0) * 2.08
        add_beam_between(body, f"TopRail_{i}", (gx, 8.20, gz), (nx, 8.20, nz), 0.06, BRASS, bevel=0.008)
    # Lantern room mullions & verdigris copper dome cupola
    for i in range(8):
        ang = i * (math.pi / 4.0) + math.pi / 8.0
        add_box(body, f"LanternMullion_{i}", (0.11, 1.56, 0.11), (math.cos(ang) * 1.24, 8.06, math.sin(ang) * 1.24), IRON, bevel=0.01)
    add_cyl(body, "LanternBase", 1.32, 0.28, (0.0, 7.42, 0.0), SANDSTONE_DK, verts=8)
    add_cyl(body, "LanternEave", 1.52, 0.16, (0.0, 8.90, 0.0), BRASS, verts=8)
    add_cone(body, "CupolaLower", 1.46, 0.90, 0.66, (0.0, 9.30, 0.0), VERDIGRIS, verts=8)
    add_cone(body, "CupolaTip", 0.90, 0.16, 0.64, (0.0, 9.94, 0.0), VERDIGRIS, verts=8)
    add_cyl(body, "FinialMast", 0.06, 0.95, (0.0, 10.65, 0.0), BRASS, verts=8)
    # Arched timber entrance door + side oil-drum lean-to niche
    add_box(body, "DoorFrame", (1.28, 2.15, 0.62), (0.0, 2.08, 2.12), SANDSTONE_DK, bevel=0.025)
    add_box(body, "DoorTimber", (0.94, 1.92, 0.24), (0.0, 2.02, 2.34), TIMBER_DK, bevel=0.015)
    add_box(body, "DoorLintel", (1.46, 0.26, 0.72), (0.0, 3.22, 2.14), SANDSTONE_LT, bevel=0.02)
    add_box(body, "OilStoreShed", (1.45, 2.95, 1.25), (2.42, 0.88, 0.25), TIMBER, rot=(0.0, 0.22, 0.0), bevel=0.02)
    add_box(body, "OilStoreRoof", (1.72, 0.14, 1.52), (2.48, 2.42, 0.25), VERDIGRIS, rot=(0.0, 0.22, -0.22), bevel=0.015)
    # Rooted sandstone ruins nestled solidly onto the plinth apron (extends -0.85 m so never floats on slopes)
    add_box(body, "RuinedBlockA", (0.76, 1.15, 0.58), (-2.15, -0.08, 1.05), SANDSTONE, rot=(0.06, 0.65, 0.04), bevel=0.025)
    add_box(body, "RuinedBlockB", (0.64, 1.05, 0.52), (-1.75, -0.12, 1.65), SANDSTONE_LT, rot=(-0.05, 1.15, 0.06), bevel=0.02)
    body_obj = join_group(body, "WatchfireBeaconBody", (0.0, 0.0, 0.0))

    # True Y-pivoted Fresnel brass optics cage at y = 8.08 m
    rotor = []
    ry = 8.08
    add_cyl(rotor, "OpticPedestal", 0.62, 0.22, (0.0, ry - 0.54, 0.0), BRASS, verts=12)
    add_cyl(rotor, "FresnelCore", 0.52, 0.96, (0.0, ry, 0.0), GLASS_LENS, verts=12)
    for sx in [-1.0, 1.0]:
        add_cyl(rotor, f"LensHood_{sx}", 0.34, 0.42, (0.0, ry, sx * 0.58), BRASS, rot=(math.pi * 0.5, 0.0, 0.0), verts=10)
        add_cyl(rotor, f"LensBullseye_{sx}", 0.26, 0.14, (0.0, ry, sx * 0.78), GLASS_LENS, rot=(math.pi * 0.5, 0.0, 0.0), verts=10)
    add_cyl(rotor, "OpticCap", 0.58, 0.14, (0.0, ry + 0.54, 0.0), BRASS, verts=12)
    rotor_obj = join_group(rotor, "Rotor_BeaconLens", (0.0, ry, 0.0))
    export_glb("lb_watchfire_beacon.glb", [body_obj, rotor_obj])


def build_derelict_jetty_cairn():
    """Weathered broken jetty pilings, mooring ring & salt-bleached stone survey cairn."""
    clear_scene()
    parts = []
    # Stacked salt-bleached sandstone survey cairn (deep-rooted -1.35 m below ground)
    add_cyl(parts, "CairnBase", 1.18, 1.85, (0.0, -0.48, 0.0), SANDSTONE_DK, verts=7)
    add_box(parts, "CairnTier1", (1.42, 0.56, 1.32), (0.0, 0.64, 0.0), SANDSTONE, rot=(0.0, 0.25, 0.0), bevel=0.03)
    add_box(parts, "CairnTier2", (1.04, 0.48, 0.98), (0.04, 1.14, -0.02), SANDSTONE_LT, rot=(0.0, -0.32, 0.0), bevel=0.028)
    add_box(parts, "CairnCap", (0.68, 0.34, 0.66), (-0.02, 1.54, 0.03), SANDSTONE, rot=(0.0, 0.18, 0.0), bevel=0.024)
    # Iron survey post & crooked lantern bracket + brass plaque
    add_cyl(parts, "SurveyMast", 0.065, 2.15, (0.0, 2.55, 0.0), IRON, verts=8)
    add_beam_between(parts, "LanternArm", (0.0, 3.25, 0.0), (0.58, 3.42, 0.0), 0.055, IRON, bevel=0.008)
    add_box(parts, "BrassPlaque", (0.48, 0.30, 0.06), (0.0, 1.12, 0.52), BRASS, bevel=0.01)
    add_cyl(parts, "LanternCage", 0.14, 0.28, (0.54, 3.12, 0.0), VERDIGRIS, verts=6)
    # 4 deep-rooted broken timber pilings & collapsed plank stringer hinting at old landing
    piling_specs = [
        (-1.65, -0.10, 1.05, 2.85, 0.05, -0.04),
        (-2.25, -0.22, 0.32, 2.55, -0.07, 0.05),
        (-1.42, -0.25, -0.78, 2.45, 0.04, 0.06),
        (1.48, -0.15, 0.85, 2.65, -0.05, -0.04),
    ]
    for idx, (px, py, pz, ph, rx, rz) in enumerate(piling_specs):
        add_cyl(parts, f"Piling_{idx}", 0.18, ph, (px, py, pz), TIMBER_DK if idx % 2 == 0 else TIMBER, rot=(rx, 0.0, rz), verts=8)
    add_beam_between(parts, "BrokenStringer", (-1.65, 0.82, 1.05), (-2.25, 0.58, 0.32), 0.14, TIMBER_SALT, bevel=0.015)
    add_box(parts, "WeatheredPlank1", (1.28, 0.42, 0.30), (-1.85, -0.06, 0.72), TIMBER_SALT, rot=(0.04, 0.42, -0.06), bevel=0.012)
    add_box(parts, "WeatheredPlank2", (1.08, 0.38, 0.28), (-1.65, -0.08, 0.38), TIMBER, rot=(-0.03, 0.78, 0.05), bevel=0.012)
    # Coiled mooring rope seated on stone plinth & rusted brass bollard cap
    add_cyl(parts, "RopeCoil", 0.30, 0.38, (0.98, 0.02, 0.62), ROPE, verts=12)
    add_cyl(parts, "MooringCap", 0.22, 0.09, (1.48, 1.18, 0.85), BRASS, verts=10)
    obj = join_group(parts, "DerelictJettyCairn", (0.0, 0.0, 0.0))
    export_glb("lb_derelict_jetty_cairn.glb", [obj])


def build_coastal_gum_cluster():
    """Gnarled wind-bent coastal eucalyptus grove & ochre sandstone talus cluster."""
    clear_scene()
    parts = []
    # 3 deep-rooted coastal sandstone talus boulders grounding the cluster on slopes
    add_ico(parts, "BoulderA", 0.95, (1.30, 1.05, 1.08), (-1.05, -0.18, 0.50), SANDSTONE, subdiv=2)
    add_ico(parts, "BoulderB", 0.74, (1.15, 1.02, 0.96), (1.15, -0.22, -0.58), SANDSTONE_DK, subdiv=2)
    add_ico(parts, "BoulderC", 0.66, (1.18, 0.98, 0.92), (0.32, -0.22, 1.08), SANDSTONE_LT, subdiv=1)

    # 3 wind-sculpted leaning coastal gum trunks (deep-rooted to -1.25 m!) + layered painterly canopy crowns
    trees = [
        ((0.0, -1.25, 0.0), (-0.42, 4.15, 0.22), 0.24, 2.35, LEAF_A),
        ((-1.35, -1.25, -0.60), (-1.98, 3.05, -0.42), 0.18, 1.85, LEAF_B),
        ((1.05, -1.25, 0.52), (0.68, 2.55, 0.82), 0.16, 1.62, LEAF_A),
    ]
    for ti, (p0, p1, thick, cr, lmat) in enumerate(trees):
        mid = ((p0[0] + p1[0]) * 0.5 - 0.18, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5 + 0.10)
        add_beam_between(parts, f"TrunkLow_{ti}", p0, mid, thick * 1.15, BARK, bevel=0.02)
        add_beam_between(parts, f"TrunkHi_{ti}", mid, p1, thick * 0.82, BARK, bevel=0.018)
        # Main broad asymmetric wind-swept foliage puffs
        add_ico(parts, f"CrownMain_{ti}", cr, (1.18, 0.62, 0.96), (p1[0] - 0.25, p1[1] + 0.35, p1[2]), lmat, subdiv=2)
        add_ico(parts, f"CrownSide_{ti}", cr * 0.74, (1.10, 0.56, 0.92), (p1[0] - cr * 0.58, p1[1] - 0.05, p1[2] + cr * 0.28), LEAF_B if lmat == LEAF_A else LEAF_A, subdiv=1)
        add_ico(parts, f"CrownTop_{ti}", cr * 0.64, (1.05, 0.52, 0.88), (p1[0] + cr * 0.32, p1[1] + 0.62, p1[2] - cr * 0.18), LEAF_B, subdiv=1)

    obj = join_group(parts, "CoastalGumCluster", (0.0, 0.0, 0.0))
    export_glb("lb_coastal_gum_cluster.glb", [obj])


def build_sandstone_quarry_derrick():
    """6.8 m ochre sandstone quarry gantry derrick, cut ashlar blocks & pivoted Rotor_BoomSheave."""
    clear_scene()
    body = []
    # Stone-weighted crib foundation (rooted -1.2 m for clifftop slope seating)
    add_box(body, "CribBase", (3.60, 1.80, 3.60), (0.0, -0.30, 0.0), SANDSTONE_DK, bevel=0.03)
    add_box(body, "TimberDeck", (3.40, 0.26, 3.40), (0.0, 0.73, 0.0), TIMBER, bevel=0.018)
    # Heavy A-frame mast & angled guy-legs
    add_box(body, "MainMast", (0.38, 6.10, 0.38), (0.0, 3.85, -0.65), TIMBER_DK, bevel=0.02)
    add_beam_between(body, "StiffLegL", (-1.45, 0.85, -1.45), (0.0, 6.45, -0.65), 0.22, TIMBER, bevel=0.015)
    add_beam_between(body, "StiffLegR", (1.45, 0.85, -1.45), (0.0, 6.45, -0.65), 0.22, TIMBER, bevel=0.015)
    add_beam_between(body, "JibBoom", (0.0, 1.35, -0.45), (0.0, 5.45, 3.25), 0.24, TIMBER, bevel=0.016)
    add_beam_between(body, "TopTieCable", (0.0, 6.55, -0.65), (0.0, 5.48, 3.22), 0.06, IRON, bevel=0.006)
    add_box(body, "MastCapIron", (0.54, 0.42, 0.54), (0.0, 6.65, -0.65), IRON, bevel=0.018)
    # Counterweight stone crib & quarry cut ashlar blocks ready to haul
    add_box(body, "BallastBox", (1.65, 1.15, 0.92), (0.0, 1.42, -1.35), TIMBER_DK, bevel=0.02)
    add_box(body, "CutBlock1", (1.05, 0.72, 0.78), (-1.15, 1.22, 0.88), SANDSTONE_LT, rot=(0.0, 0.14, 0.0), bevel=0.022)
    add_box(body, "CutBlock2", (0.98, 0.68, 0.76), (1.12, 1.20, 0.95), SANDSTONE, rot=(0.0, -0.22, 0.0), bevel=0.022)
    add_box(body, "SlingBlock", (0.88, 0.64, 0.72), (0.0, 2.35, 3.22), SANDSTONE_LT, bevel=0.02)
    add_beam_between(body, "HoistLine", (0.0, 5.20, 3.22), (0.0, 2.68, 3.22), 0.055, ROPE, bevel=0.005)
    add_cyl(body, "WinchDrum", 0.34, 0.92, (0.0, 1.42, 0.15), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(body, "WinchGear", 0.46, 0.12, (0.52, 1.42, 0.15), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    body_obj = join_group(body, "QuarryDerrickBody", (0.0, 0.0, 0.0))

    # True X-axle pivoted brass boom sheave wheel at boom tip (0.0, 5.42, 3.22)
    rotor = []
    sy, sz = 5.42, 3.22
    add_cyl(rotor, "SheaveRim", 0.42, 0.14, (0.0, sy, sz), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    add_cyl(rotor, "SheaveHub", 0.14, 0.24, (0.0, sy, sz), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=10)
    for k in range(4):
        ang = k * (math.pi / 4.0)
        add_box(rotor, f"Spoke_{k}", (0.08, 0.72, 0.07), (0.0, sy, sz), IRON, rot=(ang, 0.0, 0.0), bevel=0.008)
    rotor_obj = join_group(rotor, "Rotor_BoomSheave", (0.0, sy, sz))
    export_glb("lb_sandstone_quarry_derrick.glb", [body_obj, rotor_obj])


def build_harbour_shipyard_slip():
    """Weathered timber drydock slipway rails, keel cradle, gantry arch & Rotor_SlipWinch."""
    clear_scene()
    body = []
    # Seabed-rooted slipway pile bents & inclined timber rails
    for zi in range(-2, 3):
        pz = zi * 2.15
        top_y = 0.75 - zi * 0.22
        for sx in [-2.05, 2.05]:
            add_cyl(body, f"BentPile_{zi}_{sx}", 0.18, 2.8, (sx, top_y - 1.35, pz), TIMBER_DK, verts=8)
        add_box(body, f"CrossTie_{zi}", (4.55, 0.22, 0.26), (0.0, top_y, pz), TIMBER, bevel=0.015)
    for sx in [-1.55, 1.55]:
        add_beam_between(body, f"SlipRail_{sx}", (sx, 1.24, -4.45), (sx, 0.36, 4.45), 0.18, IRON, bevel=0.012)
    # Keel carriage cradle resting on slipway rails
    add_box(body, "CradleBeamL", (0.28, 0.34, 4.20), (-1.45, 1.05, 0.0), TIMBER_DK, rot=(0.10, 0.0, 0.0), bevel=0.016)
    add_box(body, "CradleBeamR", (0.28, 0.34, 4.20), (1.45, 1.05, 0.0), TIMBER_DK, rot=(0.10, 0.0, 0.0), bevel=0.016)
    for kz in [-1.4, 0.0, 1.4]:
        add_box(body, f"KeelBlock_{kz}", (3.20, 0.26, 0.32), (0.0, 1.24 - kz * 0.10, kz), TIMBER, bevel=0.015)
        add_box(body, f"ChockL_{kz}", (0.36, 0.62, 0.26), (-1.15, 1.56 - kz * 0.10, kz), TIMBER_SALT, rot=(0.0, 0.0, -0.32), bevel=0.014)
        add_box(body, f"ChockR_{kz}", (0.36, 0.62, 0.26), (1.15, 1.56 - kz * 0.10, kz), TIMBER_SALT, rot=(0.0, 0.0, 0.32), bevel=0.014)
    # Overhead drydock gantry arch & verdigris canvas repair awning
    for sx in [-2.35, 2.35]:
        add_box(body, f"GantryPost_{sx}", (0.30, 5.20, 0.30), (sx, 3.25, -2.65), TIMBER_DK, bevel=0.018)
        add_beam_between(body, f"GantryBrace_{sx}", (sx, 1.25, -4.15), (sx, 5.45, -2.65), 0.18, TIMBER, bevel=0.012)
    add_box(body, "GantryHeader", (5.40, 0.40, 0.40), (0.0, 5.75, -2.65), IRON, bevel=0.02)
    add_box(body, "AwningRoof", (5.65, 0.12, 2.65), (0.0, 6.08, -2.65), VERDIGRIS, rot=(0.14, 0.0, 0.0), bevel=0.015)
    add_box(body, "ToolBench", (1.65, 0.92, 0.68), (-2.65, 1.35, -3.55), TIMBER, bevel=0.016)
    add_box(body, "CanvasRoll", (1.20, 0.32, 0.32), (2.45, 1.22, -3.65), CANVAS, rot=(0.0, 0.3, 0.0), bevel=0.02)
    body_obj = join_group(body, "ShipyardSlipBody", (0.0, 0.0, 0.0))

    # True X-axle pivoted brass slipway haulage winch drum at head of slip (0.0, 1.82, -4.25)
    rotor = []
    wy, wz = 1.82, -4.25
    add_cyl(rotor, "HaulDrum", 0.36, 1.32, (0.0, wy, wz), BRASS, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    add_cyl(rotor, "HaulFlangeL", 0.52, 0.10, (-0.68, wy, wz), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(rotor, "HaulFlangeR", 0.52, 0.10, (0.68, wy, wz), IRON, rot=(0.0, 0.0, math.pi * 0.5), verts=12)
    add_cyl(rotor, "RopeWrap", 0.39, 0.96, (0.0, wy, wz), ROPE, rot=(0.0, 0.0, math.pi * 0.5), verts=14)
    rotor_obj = join_group(rotor, "Rotor_SlipWinch", (0.0, wy, wz))
    export_glb("lb_harbour_shipyard_slip.glb", [body_obj, rotor_obj])


def main():
    build_watchfire_beacon()
    build_derelict_jetty_cairn()
    build_coastal_gum_cluster()
    build_sandstone_quarry_derrick()
    build_harbour_shipyard_slip()
    print("Lanternmouth Bay handcrafted prop export complete!")


if __name__ == "__main__":
    main()
