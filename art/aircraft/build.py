"""Original Slipway & Spire hero aircraft kit (Albatross & Moth).
Run headless with:
    blender --background --threads 2 --python-exit-code 1 --python art/aircraft/build.py
"""
import math
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
OUT = ROOT / "game/assets/aircraft"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = HERE / "aircraft_kit.blend"


def rgba(hex_code: str, alpha: float = 1.0):
    def lin(c: int) -> float:
        x = c / 255.0
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    return (lin(int(hex_code[0:2], 16)), lin(int(hex_code[2:4], 16)), lin(int(hex_code[4:6], 16)), alpha)


def make_mat(name: str, hex_code: str, roughness: float = 0.62, metal: float = 0.0, glow: float = 0.0, alpha: float = 1.0):
    mat = bpy.data.materials.new(name)
    col = rgba(hex_code, alpha)
    mat.diffuse_color = col
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    if glow > 0.0:
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = glow
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    return mat


def g2b(pt):
    """Godot (x, y, z) where -Z is forward, +Y is up -> Blender (x, -z, y)."""
    return Vector((pt[0], -pt[2], pt[1]))


def smooth_mesh(obj):
    for p in obj.data.polygons:
        p.use_smooth = True
    mod = obj.modifiers.new("CrispChines", "EDGE_SPLIT")
    mod.split_angle = math.radians(42.0)
    mod.use_edge_angle = True


def create_mesh_obj(name: str, bm: bmesh.types.BMesh, material, parent=None, location=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = g2b(location)
    if material is not None:
        obj.data.materials.append(material)
    if parent is not None:
        obj.parent = parent
    smooth_mesh(obj)
    return obj


def loft_rings(name: str, rings: list, material, parent=None, cap_front=True, cap_back=True):
    """Loft a list of closed 3D loops (in Godot coords), each with identical vertex count."""
    bm = bmesh.new()
    bm_rings = []
    for ring in rings:
        bm_rings.append([bm.verts.new(g2b(p)) for p in ring])
    n = len(bm_rings[0])
    for r in range(len(bm_rings) - 1):
        a = bm_rings[r]
        b = bm_rings[r + 1]
        for i in range(n):
            ni = (i + 1) % n
            bm.faces.new((a[i], a[ni], b[ni], b[i]))
    if cap_front:
        bm.faces.new(list(reversed(bm_rings[0])))
    if cap_back:
        bm.faces.new(bm_rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_obj(name, bm, material, parent)


def hull_ring(z: float, half_w: float, y_keel: float, y_chine: float, y_deck: float, crown: float, n_side: int = 7):
    """Boat-hull cross-section with V-keel, hard chine, curved topside, and rounded deck."""
    pts = []
    # Bottom keel
    pts.append((0.0, y_keel, z))
    # Starboard V-bottom to chine
    pts.append((half_w * 0.55, y_keel + (y_chine - y_keel) * 0.42, z))
    pts.append((half_w, y_chine, z))
    # Starboard tumblehome side up to deck shoulder
    pts.append((half_w * 0.96, y_chine + (y_deck - y_chine) * 0.55, z))
    pts.append((half_w * 0.72, y_deck, z))
    # Top deck crown
    pts.append((0.0, y_deck + crown, z))
    # Port mirror back down
    pts.append((-half_w * 0.72, y_deck, z))
    pts.append((-half_w * 0.96, y_chine + (y_deck - y_chine) * 0.55, z))
    pts.append((-half_w, y_chine, z))
    pts.append((-half_w * 0.55, y_keel + (y_chine - y_keel) * 0.42, z))
    return pts


def airfoil_ring(x: float, y_le: float, z_le: float, chord: float, thick: float, camber: float = 0.06, n: int = 12):
    """Closed cambered airfoil cross-section at spanwise station x (Godot coords)."""
    pts = []
    for i in range(n):
        ang = 2.0 * math.pi * i / n
        # Cosine spacing clustered toward leading/trailing edges
        u = 0.5 * (1.0 - math.cos(ang))  # 0 at LE -> 1 at TE -> 0 at LE
        upper = math.sin(ang) >= 0.0
        # NACA-like thickness envelope
        t = thick * (2.969 * math.sqrt(max(u, 1e-5)) - 1.26 * u - 3.516 * u * u + 2.843 * u**3 - 1.015 * u**4) / 0.5
        c = camber * chord * 4.0 * u * (1.0 - u)
        y = y_le + c + (t * 0.5 if upper else -t * 0.36)
        z = z_le + u * chord
        pts.append((x, y, z))
    return pts


def build_wing_half(name: str, stations: list, material, parent=None, mirror_x: float = 1.0):
    """stations: list of (abs_x, y_le, z_le, chord, thick)."""
    rings = []
    for ax, y_le, z_le, chord, thick in stations:
        ring = airfoil_ring(ax * mirror_x, y_le, z_le, chord, thick)
        if mirror_x < 0:
            ring = list(reversed(ring))
        rings.append(ring)
    return loft_rings(name, rings, material, parent, cap_front=True, cap_back=True)


def add_tube(name: str, a, b, r1: float, r2: float, material, parent=None, sides: int = 10):
    pa, pb = g2b(a), g2b(b)
    diff = pb - pa
    length = diff.length
    if length < 1e-4:
        return None
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides, radius1=r1, radius2=r2, depth=length)
    quat = diff.to_track_quat("Z", "Y")
    mat = Matrix.Translation((pa + pb) * 0.5) @ quat.to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=mat, verts=bm.verts)
    return create_mesh_obj(name, bm, material, parent)


def add_beveled_box(name: str, center, size, material, parent=None, rot=(0, 0, 0), bevel=0.04):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    # Scale in Blender axes (x, z_len, y_h)
    scale_m = Matrix.Diagonal((size[0], size[2], size[1], 1.0))
    bmesh.ops.transform(bm, matrix=scale_m, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
    obj = create_mesh_obj(name, bm, material, parent, location=center)
    obj.rotation_euler = (rot[0], -rot[2], rot[1])
    return obj


def add_ellipsoid(name: str, center, radii, material, parent=None, segs=14, rings=8):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    scale_m = Matrix.Diagonal((radii[0], radii[2], radii[1], 1.0))
    bmesh.ops.transform(bm, matrix=scale_m, verts=bm.verts)
    return create_mesh_obj(name, bm, material, parent, location=center)


def build_propeller(name: str, hub_godot, radius: float, blades: int, mats: dict, parent=None):
    """Creates a named parent Empty at the hub so Godot rotates .rotation.z cleanly."""
    hub = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(hub)
    hub.location = g2b(hub_godot)
    hub.parent = parent

    # Spinner cone pointing toward -Z (Blender +Y)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12, radius1=radius * 0.16, radius2=0.02, depth=radius * 0.36)
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(-math.pi * 0.5, 4, "X") @ Matrix.Translation((0, 0, radius * 0.12)), verts=bm.verts)
    create_mesh_obj(f"{name}_Spinner", bm, mats["brass"], hub)

    for b in range(blades):
        ang = 2.0 * math.pi * b / blades
        # Sculpted tapered propeller blade in Blender X-Z plane (which is Godot X-Y!)
        blade_bm = bmesh.new()
        bmesh.ops.create_cube(blade_bm, size=1.0)
        bmesh.ops.scale(blade_bm, vec=(radius * 0.14, 0.032, radius * 0.86), verts=blade_bm.verts)
        bmesh.ops.bevel(blade_bm, geom=blade_bm.edges[:], offset=0.014, segments=2, affect="EDGES", clamp_overlap=True)
        # Pitch twist + radial shift + spoke rotation around Blender Y (Godot Z)
        m = (
            Matrix.Rotation(ang, 4, "Y")
            @ Matrix.Translation((0, 0, radius * 0.48))
            @ Matrix.Rotation(0.32, 4, "Z")
        )
        bmesh.ops.transform(blade_bm, matrix=m, verts=blade_bm.verts)
        create_mesh_obj(f"{name}_Blade{b}", blade_bm, mats["prop"], hub)

        # Gold tip stripe
        tip_bm = bmesh.new()
        bmesh.ops.create_cube(tip_bm, size=1.0)
        bmesh.ops.scale(tip_bm, vec=(radius * 0.135, 0.036, radius * 0.15), verts=tip_bm.verts)
        tm = (
            Matrix.Rotation(ang, 4, "Y")
            @ Matrix.Translation((0, 0, radius * 0.86))
            @ Matrix.Rotation(0.32, 4, "Z")
        )
        bmesh.ops.transform(tip_bm, matrix=tm, verts=tip_bm.verts)
        create_mesh_obj(f"{name}_Tip{b}", tip_bm, mats["lantern"], hub)

    return hub


def build_radial_nacelle(prefix: str, center_godot, scale: float, livery_mat, mats: dict, parent=None):
    cx, cy, cz = center_godot
    # Streamlined cowling loft along Z (front at -1.15*scale, rear at +1.45*scale)
    stations = [
        (-1.12, 0.34), (-0.98, 0.49), (-0.65, 0.56), (0.0, 0.55), (0.75, 0.46), (1.35, 0.25), (1.62, 0.06)
    ]
    rings = []
    segs = 14
    for dz, rad in stations:
        ring = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            ring.append((cx + math.cos(a) * rad * scale, cy + math.sin(a) * rad * scale, cz + dz * scale))
        rings.append(ring)
    loft_rings(f"{prefix}_Cowling", rings, livery_mat, parent)

    # Brass collector ring on front cowl lip
    cowl_rings = []
    for dz, rad in [(-1.14, 0.32), (-1.03, 0.46), (-0.95, 0.49)]:
        ring = [(cx + math.cos(2 * math.pi * i / segs) * rad * scale, cy + math.sin(2 * math.pi * i / segs) * rad * scale, cz + dz * scale) for i in range(segs)]
        cowl_rings.append(ring)
    loft_rings(f"{prefix}_Collector", cowl_rings, mats["brass"], parent, cap_front=False, cap_back=False)

    # Dark engine face + 7 radial cylinder heads (CloseDetail)
    add_tube(f"{prefix}_EngineCore", (cx, cy, cz - 0.96 * scale), (cx, cy, cz - 1.09 * scale), 0.31 * scale, 0.28 * scale, mats["iron"], parent, 12)
    for k in range(7):
        ang = 2.0 * math.pi * k / 7.0
        p0 = (cx + math.cos(ang) * 0.14 * scale, cy + math.sin(ang) * 0.14 * scale, cz - 1.02 * scale)
        p1 = (cx + math.cos(ang) * 0.34 * scale, cy + math.sin(ang) * 0.34 * scale, cz - 1.02 * scale)
        add_tube(f"CloseDetail_{prefix}_Cyl{k}", p0, p1, 0.055 * scale, 0.050 * scale, mats["iron_light"], parent, 6)

    # Copper flash-steam auxiliary boiler jacket on top/rear of nacelle
    add_tube(f"{prefix}_SteamJacket", (cx, cy + 0.44 * scale, cz - 0.20 * scale), (cx, cy + 0.36 * scale, cz + 0.85 * scale), 0.15 * scale, 0.13 * scale, mats["copper"], parent, 10)
    # Exhaust pipe sweeping aft
    add_tube(f"CloseDetail_{prefix}_Exhaust", (cx, cy - 0.34 * scale, cz - 0.35 * scale), (cx, cy - 0.22 * scale, cz + 1.25 * scale), 0.065 * scale, 0.055 * scale, mats["iron"], parent, 8)


def build_pontoon(name: str, cx: float, cy: float, cz: float, scale: float, livery_mat, mats: dict, parent=None):
    # Boat-shaped wingtip float with chine and V-step
    specs = [
        (-1.55, 0.05, -0.05, 0.02, 0.14, 0.04),
        (-1.15, 0.34, -0.24, -0.05, 0.24, 0.09),
        (-0.35, 0.44, -0.32, -0.06, 0.28, 0.10),
        (0.10, 0.42, -0.30, -0.05, 0.27, 0.09),
        (0.18, 0.39, -0.18, -0.02, 0.26, 0.08),  # float step!
        (0.95, 0.24, -0.12, 0.04, 0.23, 0.06),
        (1.48, 0.04, 0.05, 0.11, 0.18, 0.02),
    ]
    rings = [hull_ring(cz + z * scale, w * scale, cy + yk * scale, cy + yc * scale, cy + yd * scale, cr * scale) for z, w, yk, yc, yd, cr in specs]
    rings = [[(p[0] + cx, p[1], p[2]) for p in r] for r in rings]
    loft_rings(name, rings, mats["cream"], parent)
    # Painted float bow cap
    add_ellipsoid(f"{name}_Bow", (cx, cy + 0.05 * scale, cz - 1.32 * scale), (0.24 * scale, 0.16 * scale, 0.26 * scale), livery_mat, parent, 10, 6)


def make_albatross(mats: dict):
    root = bpy.data.objects.new("AlbatrossRoot", None)
    bpy.context.scene.collection.objects.link(root)

    # 1. Sculpted twin-step flying-boat hull (nose at z = -4.2, stern at z = +4.15)
    hull_specs = [
        (-4.20, 0.06, 0.08, 0.16, 0.28, 0.06),   # upturned nautical bow
        (-3.60, 0.58, -0.42, -0.04, 0.46, 0.14),
        (-2.60, 0.96, -0.78, -0.22, 0.58, 0.18),
        (-1.35, 1.14, -0.90, -0.24, 0.72, 0.22), # cabin beam
        (-0.15, 1.15, -0.92, -0.24, 0.74, 0.22), # forward of step
        (0.05,  1.08, -0.68, -0.18, 0.72, 0.20), # crisp hydrodynamic V-step!
        (1.15,  0.86, -0.52, -0.06, 0.66, 0.16),
        (2.35,  0.54, -0.24, 0.12, 0.64, 0.14),
        (3.45,  0.26, 0.14,  0.34, 0.68, 0.10),
        (4.15,  0.07, 0.48,  0.58, 0.72, 0.06),  # stern tailpost
    ]
    rings = [hull_ring(z, w, yk, yc, yd, cr) for z, w, yk, yc, yd, cr in hull_specs]
    loft_rings("Albatross_Hull", rings, mats["cream"], root)

    # Vermilion chine/waterline cheat-line & bow trim
    for side in (-1.0, 1.0):
        add_tube(f"Hull_Trim_{side}", (side * 0.94, -0.18, -2.55), (side * 1.13, -0.18, -0.10), 0.065, 0.070, mats["vermilion"], root, 8)
        add_tube(f"Hull_TrimAft_{side}", (side * 1.06, -0.12, 0.05), (side * 0.44, 0.24, 2.80), 0.062, 0.045, mats["vermilion"], root, 8)
        add_tube(f"Hull_RubRail_{side}", (side * 0.56, 0.02, -3.55), (side * 0.96, -0.18, -2.55), 0.055, 0.065, mats["mahogany"], root, 8)

    # Bow mooring cleat & stern brass tow fairlead
    add_beveled_box("CloseDetail_BowCleat", (0.0, 0.44, -3.45), (0.36, 0.14, 0.18), mats["brass"], root, bevel=0.02)
    add_beveled_box("CloseDetail_TowWinch", (0.0, 0.76, 3.15), (0.42, 0.26, 0.48), mats["brass"], root, bevel=0.03)

    # 2. Framed greenhouse cockpit canopy + glowing warm cabin interior + pilot silhouette
    add_ellipsoid("Cockpit_Canopy", (0.0, 0.78, -1.42), (0.76, 0.50, 1.38), mats["glass"], root, 16, 10)
    # Canopy frames / roof fairing blending into the parasol wing pylon
    add_beveled_box("Cockpit_Pylon", (0.0, 0.96, -0.35), (0.98, 0.48, 1.65), mats["cream"], root, bevel=0.14)
    add_beveled_box("Cockpit_RoofBar", (0.0, 1.21, -1.35), (0.48, 0.10, 1.05), mats["vermilion"], root, bevel=0.03)
    for x in (-0.34, 0.34):
        add_tube(f"CloseDetail_WindscreenPost_{x}", (x, 0.78, -2.35), (x * 0.75, 1.18, -1.72), 0.032, 0.030, mats["iron"], root, 6)
    # Warm lantern glow on cabin dash & tiny pilot head/scarf
    add_beveled_box("CloseDetail_CabinDash", (0.0, 0.80, -2.02), (0.58, 0.14, 0.16), mats["lantern"], root, bevel=0.02)
    add_ellipsoid("CloseDetail_PilotHead", (0.0, 0.95, -1.48), (0.16, 0.17, 0.17), mats["mahogany"], root, 10, 6)

    # 3. High-mounted cambered airfoil wing (13.6 m span) with subtle dihedral & painted vermilion wingtips
    for side in (-1.0, 1.0):
        # Inner cream wing panel (0 -> 4.95 m)
        inner = [
            (0.0,  1.12, -1.25, 2.25, 0.30),
            (1.6,  1.15, -1.24, 2.22, 0.29),
            (3.4,  1.21, -1.19, 2.08, 0.27),
            (4.95, 1.26, -1.12, 1.92, 0.24),
        ]
        build_wing_half(f"Wing_Inner_{side}", inner, mats["cream"], root, side)
        # Outer vermilion wingtip panel (4.93 -> 6.80 m)
        outer = [
            (4.92, 1.26, -1.12, 1.92, 0.24),
            (5.95, 1.30, -1.04, 1.66, 0.20),
            (6.58, 1.32, -0.92, 1.24, 0.14),
            (6.82, 1.33, -0.76, 0.68, 0.07),
        ]
        build_wing_half(f"Wing_Tip_{side}", outer, mats["vermilion"], root, side)

        # Navigation lamp on wingtip (port red, starboard sage-green glow)
        nav_mat = mats["nav_red"] if side < 0 else mats["nav_green"]
        add_ellipsoid(f"CloseDetail_NavLamp_{side}", (side * 6.82, 1.33, -0.58), (0.09, 0.08, 0.13), nav_mat, root, 8, 6)

        # Diagonal wing-to-hull cabane/lift struts
        add_tube(f"Wing_StrutFwd_{side}", (side * 0.92, 0.14, -0.95), (side * 2.55, 1.15, -0.78), 0.062, 0.056, mats["iron"], root, 8)
        add_tube(f"Wing_StrutAft_{side}", (side * 0.88, 0.18, 0.22), (side * 2.55, 1.15, 0.35), 0.058, 0.054, mats["iron"], root, 8)

        # Twin overhead radial engine nacelles + 3-blade propellers
        build_radial_nacelle(f"Engine_{side}", (side * 3.05, 1.48, -0.82), 0.92, mats["vermilion"], mats, root)
        prop_name = "PropLeft" if side < 0 else "PropRight"
        build_propeller(prop_name, (side * 3.05, 1.48, -1.96), 1.14, 3, mats, root)

        # Outrigger pontoons + V-struts
        build_pontoon(f"Pontoon_{side}", side * 4.85, -0.46, -0.25, 0.96, mats["vermilion"], mats, root)
        add_tube(f"Pontoon_StrutFwd_{side}", (side * 4.85, -0.24, -0.68), (side * 4.68, 1.20, -0.74), 0.055, 0.052, mats["iron"], root, 8)
        add_tube(f"Pontoon_StrutAft_{side}", (side * 4.85, -0.24, 0.22), (side * 4.68, 1.20, 0.25), 0.055, 0.052, mats["iron"], root, 8)
        add_tube(f"Pontoon_Brace_{side}", (side * 4.85, -0.20, -0.22), (side * 3.65, 1.18, -0.20), 0.044, 0.042, mats["iron"], root, 6)

    # 4. Cruciform flying-boat empennage (tall swept fin + elevated tailplane)
    fin_specs = [
        (0.55, 2.35, 1.75, 0.20),
        (1.20, 2.65, 1.48, 0.16),
        (1.85, 2.98, 1.16, 0.12),
        (2.38, 3.25, 0.72, 0.07),
    ]
    fin_rings = []
    for y, z_le, chord, thick in fin_specs:
        # Vertical airfoil cross-section in X-Z plane
        ring = []
        n = 10
        for i in range(n):
            ang = 2.0 * math.pi * i / n
            u = 0.5 * (1.0 - math.cos(ang))
            half_t = thick * 0.5 * math.sin(max(0.0, min(math.pi, u * math.pi)))
            x = half_t if math.sin(ang) >= 0 else -half_t
            ring.append((x, y, z_le + u * chord))
        fin_rings.append(ring)
    loft_rings("Tail_Fin", fin_rings, mats["vermilion"], root)

    # Elevated horizontal tailplane with cream root + vermilion tips
    for side in (-1.0, 1.0):
        tail_st = [
            (0.0,  1.42, 2.78, 1.22, 0.14),
            (1.35, 1.44, 2.88, 1.05, 0.11),
            (2.35, 1.45, 3.04, 0.72, 0.07),
        ]
        build_wing_half(f"Tail_Stab_{side}", tail_st, mats["vermilion"], root, side)
        add_tube(f"Tail_Brace_{side}", (side * 0.30, 0.56, 3.18), (side * 1.38, 1.41, 3.28), 0.040, 0.036, mats["iron"], root, 6)

    return root


def make_moth(mats: dict):
    """Nimble courier flying boat: slender Savoia-inspired gull-wing with high dorsal pylon engine."""
    root = bpy.data.objects.new("MothRoot", None)
    bpy.context.scene.collection.objects.link(root)

    # 1. Sleeker tapered single-step racing/courier hull
    hull_specs = [
        (-3.55, 0.05, 0.06, 0.14, 0.24, 0.05),
        (-2.90, 0.44, -0.34, -0.02, 0.38, 0.12),
        (-1.85, 0.74, -0.66, -0.18, 0.48, 0.16),
        (-0.75, 0.84, -0.74, -0.20, 0.54, 0.18),
        (0.10,  0.80, -0.72, -0.18, 0.54, 0.16),
        (0.26,  0.74, -0.50, -0.12, 0.52, 0.15),  # sleek step
        (1.30,  0.56, -0.34, 0.02, 0.49, 0.12),
        (2.45,  0.32, -0.06, 0.20, 0.48, 0.09),
        (3.38,  0.07, 0.28,  0.40, 0.50, 0.05),
    ]
    rings = [hull_ring(z, w, yk, yc, yd, cr) for z, w, yk, yc, yd, cr in hull_specs]
    loft_rings("Moth_Hull", rings, mats["cream"], root)

    # Sage & lantern ochre courier stripes along hull
    for side in (-1.0, 1.0):
        add_tube(f"Moth_Stripe_{side}", (side * 0.70, -0.12, -2.05), (side * 0.78, -0.12, 0.20), 0.052, 0.052, mats["sage"], root, 8)
        add_tube(f"Moth_StripeAft_{side}", (side * 0.72, -0.08, 0.25), (side * 0.28, 0.22, 2.55), 0.048, 0.036, mats["lantern"], root, 8)

    # Compact wrap-around glass windscreen & aviator cockpit
    add_ellipsoid("Moth_Canopy", (0.0, 0.58, -1.18), (0.52, 0.36, 1.02), mats["glass"], root, 14, 8)
    add_beveled_box("CloseDetail_MothDash", (0.0, 0.62, -1.68), (0.40, 0.11, 0.12), mats["lantern"], root, bevel=0.02)
    add_ellipsoid("CloseDetail_MothPilot", (0.0, 0.74, -1.12), (0.14, 0.15, 0.15), mats["mahogany"], root, 10, 6)

    # 2. Expressive gull-wing (10.8 m span): rises cleanly from hull shoulder then levels out
    for side in (-1.0, 1.0):
        inner = [
            (0.0,  0.62, -0.95, 1.85, 0.24),
            (1.15, 0.96, -0.92, 1.76, 0.22),
            (2.85, 1.04, -0.84, 1.54, 0.19),
            (3.95, 1.06, -0.76, 1.38, 0.16),
        ]
        build_wing_half(f"Moth_WingInner_{side}", inner, mats["cream"], root, side)
        outer = [
            (3.92, 1.06, -0.76, 1.38, 0.16),
            (4.78, 1.07, -0.66, 1.10, 0.12),
            (5.38, 1.08, -0.50, 0.58, 0.06),
        ]
        build_wing_half(f"Moth_WingTip_{side}", outer, mats["sage"], root, side)
        nav_mat = mats["nav_red"] if side < 0 else mats["nav_green"]
        add_ellipsoid(f"CloseDetail_MothNav_{side}", (side * 5.38, 1.08, -0.34), (0.075, 0.07, 0.11), nav_mat, root, 8, 6)

        # Slender wingtip floats
        build_pontoon(f"Moth_Pontoon_{side}", side * 3.85, -0.34, -0.15, 0.74, mats["sage"], mats, root)
        add_tube(f"Moth_FloatStrutA_{side}", (side * 3.85, -0.16, -0.45), (side * 3.72, 1.00, -0.50), 0.042, 0.040, mats["iron"], root, 6)
        add_tube(f"Moth_FloatStrutB_{side}", (side * 3.85, -0.16, 0.18), (side * 3.72, 1.00, 0.20), 0.042, 0.040, mats["iron"], root, 6)

    # 3. Signature Savoia-style high dorsal engine pod on streamlined N-struts + 3-blade nose prop
    for side in (-1.0, 1.0):
        add_tube(f"Moth_PylonFwd_{side}", (side * 0.56, 0.76, -0.62), (side * 0.24, 1.56, -0.70), 0.055, 0.048, mats["iron"], root, 8)
        add_tube(f"Moth_PylonAft_{side}", (side * 0.56, 0.76, 0.35), (side * 0.24, 1.56, 0.25), 0.052, 0.046, mats["iron"], root, 8)
        add_tube(f"Moth_PylonDiag_{side}", (side * 0.52, 0.78, -0.58), (side * 0.22, 1.54, 0.22), 0.040, 0.038, mats["iron"], root, 6)
    build_radial_nacelle("Moth_Engine", (0.0, 1.66, -0.45), 0.86, mats["sage"], mats, root)
    build_propeller("PropCenter", (0.0, 1.66, -1.52), 1.08, 3, mats, root)

    # 4. Gold-trimmed swept fin & high tailplane
    fin_specs = [
        (0.38, 1.88, 1.48, 0.16),
        (1.00, 2.22, 1.22, 0.12),
        (1.62, 2.58, 0.90, 0.09),
        (2.04, 2.86, 0.52, 0.05),
    ]
    fin_rings = []
    for y, z_le, chord, thick in fin_specs:
        ring = []
        n = 10
        for i in range(n):
            ang = 2.0 * math.pi * i / n
            u = 0.5 * (1.0 - math.cos(ang))
            half_t = thick * 0.5 * math.sin(max(0.0, min(math.pi, u * math.pi)))
            ring.append((half_t if math.sin(ang) >= 0 else -half_t, y, z_le + u * chord))
        fin_rings.append(ring)
    loft_rings("Moth_Fin", fin_rings, mats["sage"], root)
    add_beveled_box("Moth_FinStripe", (0.0, 1.24, 2.95), (0.14, 0.34, 0.74), mats["lantern"], root, bevel=0.02)

    for side in (-1.0, 1.0):
        tail_st = [
            (0.0,  1.16, 2.34, 0.98, 0.11),
            (1.12, 1.18, 2.46, 0.82, 0.09),
            (1.94, 1.19, 2.62, 0.52, 0.05),
        ]
        build_wing_half(f"Moth_Stab_{side}", tail_st, mats["sage"], root, side)

    return root


def make_sovereign(mats: dict):
    """Sovereign-6 Heavy Sea Clipper: grand 4-engine twin-deck flying boat with stabilizing sea-wing sponsons."""
    root = bpy.data.objects.new("SovereignRoot", None)
    bpy.context.scene.collection.objects.link(root)

    # 1. Grand twin-deck V-step boat hull (nose z = -5.65, stern z = +5.55, beam 3.1 m)
    hull_specs = [
        (-5.65, 0.08,  0.14,  0.24, 0.42, 0.08),   # sweeping clipper prow
        (-4.85, 0.84, -0.52, -0.04, 0.72, 0.18),
        (-3.55, 1.38, -0.98, -0.26, 0.96, 0.24),
        (-1.85, 1.56, -1.12, -0.30, 1.18, 0.28),   # broad twin-deck saloon beam
        (-0.20, 1.56, -1.14, -0.30, 1.18, 0.28),   # forward of main step
        (0.08,  1.46, -0.82, -0.22, 1.14, 0.26),   # heavy hydrodynamic V-step
        (1.65,  1.16, -0.62, -0.06, 1.06, 0.22),
        (3.25,  0.74, -0.26,  0.16, 0.98, 0.18),
        (4.65,  0.34,  0.20,  0.44, 0.96, 0.12),
        (5.55,  0.10,  0.64,  0.76, 0.98, 0.08),   # stern post
    ]
    rings = [hull_ring(z, w, yk, yc, yd, cr) for z, w, yk, yc, yd, cr in hull_specs]
    loft_rings("Sovereign_Hull", rings, mats["cream"], root)

    # Bold livery chine stripe, mahogany rub-rail & warm illuminated saloon portholes down both flanks
    for side in (-1.0, 1.0):
        add_tube(f"Sov_TrimFwd_{side}", (side * 1.35, -0.20, -3.50), (side * 1.54, -0.22, -0.15), 0.085, 0.090, mats["vermilion"], root, 8)
        add_tube(f"Sov_TrimAft_{side}", (side * 1.44, -0.14, 0.08), (side * 0.56, 0.34, 3.85), 0.082, 0.058, mats["vermilion"], root, 8)
        add_tube(f"Sov_RubRail_{side}", (side * 0.80, 0.04, -4.80), (side * 1.38, -0.20, -3.50), 0.072, 0.085, mats["mahogany"], root, 8)
        for pz in (-2.75, -1.95, -1.15, -0.35, 0.55):
            add_ellipsoid(f"Sov_PortRing_{side}_{pz}", (side * 1.44, 0.44, pz), (0.09, 0.18, 0.18), mats["brass"], root, 8, 6)
            add_ellipsoid(f"Sov_Porthole_{side}_{pz}", (side * 1.47, 0.44, pz), (0.07, 0.13, 0.13), mats["lantern"], root, 8, 6)

    # Bow brass anchor bitt & dual heavy salvage winch gantry on stern deck
    add_beveled_box("CloseDetail_SovCleat", (0.0, 0.68, -4.65), (0.48, 0.18, 0.24), mats["brass"], root, bevel=0.03)
    for wx in (-0.42, 0.42):
        add_beveled_box(f"CloseDetail_SovWinch_{wx}", (wx, 1.04, 3.65), (0.34, 0.32, 0.56), mats["brass"], root, bevel=0.03)
    add_tube("CloseDetail_SovGantry", (-0.52, 1.42, 3.65), (0.52, 1.42, 3.65), 0.06, 0.06, mats["iron"], root, 8)

    # 2. Panoramic upper deckhouse bridge + dorsal wing pylon
    add_beveled_box("Sov_Deckhouse", (0.0, 1.42, -1.25), (1.42, 0.72, 3.25), mats["cream"], root, bevel=0.18)
    add_ellipsoid("Sov_BridgeGlass", (0.0, 1.48, -2.62), (0.88, 0.48, 1.15), mats["glass"], root, 14, 10)
    add_beveled_box("Sov_BridgeRoof", (0.0, 1.84, -1.75), (0.96, 0.12, 1.85), mats["vermilion"], root, bevel=0.04)
    add_beveled_box("CloseDetail_SovHelmGlow", (0.0, 1.42, -3.15), (0.76, 0.16, 0.18), mats["lantern"], root, bevel=0.02)

    # 3. Iconic Dornier-style stabilizing lower sea-wing sponsons (replacing narrow floats!)
    for side in (-1.0, 1.0):
        sponson_in = [
            (1.15, -0.30, -1.40, 2.35, 0.46),
            (2.55, -0.26, -1.30, 2.10, 0.38),
            (3.65, -0.22, -1.16, 1.75, 0.28),
        ]
        build_wing_half(f"Sov_SponsonIn_{side}", sponson_in, mats["cream"], root, side)
        sponson_tip = [
            (3.62, -0.22, -1.16, 1.75, 0.28),
            (4.35, -0.18, -0.95, 1.10, 0.16),
        ]
        build_wing_half(f"Sov_SponsonTip_{side}", sponson_tip, mats["vermilion"], root, side)

    # 4. Towering broad high wing (18.4 m wingspan) + FOUR overhead radial nacelles + 4 spinning props!
    for side in (-1.0, 1.0):
        inner = [
            (0.0,  1.78, -1.75, 2.95, 0.40),
            (2.5,  1.83, -1.72, 2.86, 0.38),
            (5.2,  1.90, -1.64, 2.62, 0.34),
            (6.95, 1.96, -1.55, 2.36, 0.29),
        ]
        build_wing_half(f"Sov_WingInner_{side}", inner, mats["cream"], root, side)
        outer = [
            (6.92, 1.96, -1.55, 2.36, 0.29),
            (8.15, 2.00, -1.42, 1.95, 0.22),
            (8.92, 2.02, -1.24, 1.38, 0.15),
            (9.25, 2.04, -1.04, 0.72, 0.08),
        ]
        build_wing_half(f"Sov_WingTip_{side}", outer, mats["vermilion"], root, side)
        nav_mat = mats["nav_red"] if side < 0 else mats["nav_green"]
        add_ellipsoid(f"CloseDetail_SovNav_{side}", (side * 9.25, 2.04, -0.80), (0.11, 0.09, 0.15), nav_mat, root, 8, 6)

        # Heavy twin wing-to-sponson lift struts
        add_tube(f"Sov_StrutFwd_{side}", (side * 3.15, -0.05, -1.05), (side * 4.65, 1.88, -1.20), 0.085, 0.078, mats["iron"], root, 8)
        add_tube(f"Sov_StrutAft_{side}", (side * 3.15, -0.05, 0.28), (side * 4.65, 1.88, 0.35), 0.082, 0.075, mats["iron"], root, 8)
        add_tube(f"Sov_StrutInner_{side}", (side * 1.48, 0.55, -0.55), (side * 3.15, 1.85, -0.45), 0.068, 0.064, mats["iron"], root, 6)

        # Twin engine nacelles per wing (4 radial diesels total!) + 4 three-blade props
        for slot, ex in [("Inner", 2.95), ("Outer", 5.80)]:
            ey = 2.18 if slot == "Inner" else 2.26
            ez = -1.25 if slot == "Inner" else -1.12
            build_radial_nacelle(f"Sov_Eng_{slot}_{side}", (side * ex, ey, ez), 0.96, mats["vermilion"], mats, root)
            pname = f"Prop{slot}{'Left' if side < 0 else 'Right'}"
            build_propeller(pname, (side * ex, ey, ez - 1.18), 1.18, 3, mats, root)

    # 5. Towering cruciform clipper empennage
    fin_specs = [
        (0.75, 3.10, 2.35, 0.26),
        (1.65, 3.50, 1.98, 0.21),
        (2.55, 3.92, 1.56, 0.16),
        (3.32, 4.30, 0.96, 0.09),
    ]
    fin_rings = []
    for y, z_le, chord, thick in fin_specs:
        ring = []
        n = 10
        for i in range(n):
            ang = 2.0 * math.pi * i / n
            u = 0.5 * (1.0 - math.cos(ang))
            half_t = thick * 0.5 * math.sin(max(0.0, min(math.pi, u * math.pi)))
            ring.append((half_t if math.sin(ang) >= 0 else -half_t, y, z_le + u * chord))
        fin_rings.append(ring)
    loft_rings("Sov_TailFin", fin_rings, mats["vermilion"], root)
    add_beveled_box("Sov_FinStripe", (0.0, 2.25, 4.60), (0.20, 0.42, 1.05), mats["brass"], root, bevel=0.03)

    for side in (-1.0, 1.0):
        tail_st = [
            (0.0,  1.95, 3.68, 1.55, 0.17),
            (1.85, 1.98, 3.85, 1.32, 0.14),
            (3.35, 2.00, 4.08, 0.85, 0.09),
        ]
        build_wing_half(f"Sov_Stab_{side}", tail_st, mats["cream"], root, side)
        tip_st = [
            (3.32, 2.00, 4.08, 0.85, 0.09),
            (3.95, 2.01, 4.22, 0.52, 0.05),
        ]
        build_wing_half(f"Sov_StabTip_{side}", tip_st, mats["vermilion"], root, side)

    return root


def make_gannet(mats: dict):
    """Gannet Mk.II Skimmer: sleek Porco Rosso / Schneider Trophy crimson-and-brass racing floatplane."""
    root = bpy.data.objects.new("GannetRoot", None)
    bpy.context.scene.collection.objects.link(root)

    # 1. Needle-nosed teardrop racing fuselage (nose z = -3.75, stern z = +3.35)
    hull_specs = [
        (-3.75, 0.05,  0.22,  0.30, 0.42, 0.05),   # gleaming brass spinner nose
        (-3.15, 0.44, -0.04,  0.14, 0.56, 0.14),
        (-2.15, 0.64, -0.18,  0.08, 0.68, 0.18),   # sculpted radial cowling chest
        (-0.90, 0.62, -0.16,  0.08, 0.68, 0.17),   # cockpit waist
        (0.45,  0.50, -0.06,  0.16, 0.62, 0.14),
        (1.75,  0.32,  0.10,  0.28, 0.54, 0.10),
        (2.85,  0.16,  0.26,  0.38, 0.50, 0.06),
        (3.35,  0.06,  0.36,  0.44, 0.48, 0.04),   # razor tailpost
    ]
    rings = [hull_ring(z, w, yk, yc, yd, cr) for z, w, yk, yc, yd, cr in hull_specs]
    loft_rings("Gannet_Fuselage", rings, mats["vermilion"], root)

    # Cream racing flash stripe down both fuselage sides + copper exhaust headers + brass nose cowling ring
    for side in (-1.0, 1.0):
        add_tube(f"Gan_Stripe_{side}", (side * 0.56, 0.24, -2.55), (side * 0.24, 0.34, 2.35), 0.065, 0.040, mats["cream"], root, 8)
        add_tube(f"Gan_Exhaust_{side}", (side * 0.50, 0.44, -2.50), (side * 0.48, 0.40, -0.85), 0.058, 0.048, mats["copper"], root, 8)
    add_ellipsoid("Gan_NoseRing", (0.0, 0.32, -3.28), (0.46, 0.34, 0.22), mats["brass"], root, 14, 8)
    add_ellipsoid("Gan_SpinnerCone", (0.0, 0.32, -3.65), (0.34, 0.30, 0.42), mats["brass"], root, 14, 8)

    # Open racer windscreen & streamlined headrest fairing + pilot goggles silhouette
    add_ellipsoid("Gan_Canopy", (0.0, 0.72, -0.58), (0.42, 0.30, 0.68), mats["glass"], root, 12, 8)
    add_beveled_box("Gan_Headrest", (0.0, 0.70, 0.42), (0.34, 0.26, 1.15), mats["cream"], root, bevel=0.10)
    add_ellipsoid("CloseDetail_GanPilot", (0.0, 0.80, -0.45), (0.14, 0.15, 0.15), mats["mahogany"], root, 8, 6)
    add_beveled_box("CloseDetail_GanDash", (0.0, 0.64, -1.02), (0.36, 0.10, 0.12), mats["lantern"], root, bevel=0.02)

    # 2. High-speed elliptical racing monoplane wing (10.2 m span) with cream tips & brass leading edge accents
    for side in (-1.0, 1.0):
        inner = [
            (0.0,  0.42, -1.55, 1.85, 0.22),
            (1.5,  0.46, -1.48, 1.72, 0.20),
            (3.2,  0.52, -1.34, 1.44, 0.16),
        ]
        build_wing_half(f"Gan_WingIn_{side}", inner, mats["vermilion"], root, side)
        outer = [
            (3.18, 0.52, -1.34, 1.44, 0.16),
            (4.25, 0.55, -1.16, 1.12, 0.12),
            (4.92, 0.57, -0.96, 0.72, 0.08),
            (5.15, 0.58, -0.82, 0.38, 0.04),
        ]
        build_wing_half(f"Gan_WingTip_{side}", outer, mats["cream"], root, side)
        nav_mat = mats["nav_red"] if side < 0 else mats["nav_green"]
        add_ellipsoid(f"CloseDetail_GanNav_{side}", (side * 5.15, 0.58, -0.68), (0.07, 0.06, 0.10), nav_mat, root, 8, 6)

        # Twin sleek Schneider Trophy racing catamaran floats + streamlined N-struts & cross-spreader bars
        build_pontoon(f"Gan_Float_{side}", side * 1.48, -0.78, -0.45, 1.48, mats["vermilion"], mats, root)
        add_tube(f"Gan_StrutFwd_{side}", (side * 1.48, -0.52, -1.35), (side * 0.58, 0.24, -1.25), 0.055, 0.052, mats["iron"], root, 8)
        add_tube(f"Gan_StrutAft_{side}", (side * 1.48, -0.52, 0.35), (side * 0.54, 0.24, 0.25), 0.052, 0.048, mats["iron"], root, 8)
        add_tube(f"Gan_StrutWing_{side}", (side * 1.48, -0.50, -0.55), (side * 2.15, 0.45, -0.65), 0.046, 0.044, mats["iron"], root, 6)
    add_tube("Gan_SpreaderFwd", (-1.45, -0.52, -1.30), (1.45, -0.52, -1.30), 0.044, 0.044, mats["brass"], root, 8)
    add_tube("Gan_SpreaderAft", (-1.45, -0.52, 0.32), (1.45, -0.52, 0.32), 0.042, 0.042, mats["brass"], root, 8)

    # 3. High-RPM 4-blade nose racing propeller!
    build_propeller("PropGannet", (0.0, 0.32, -3.96), 1.06, 4, mats, root)

    # 4. Swept racing tailfin & cream-tipped horizontal stabilizer
    fin_specs = [
        (0.42, 1.95, 1.38, 0.15),
        (0.95, 2.24, 1.12, 0.11),
        (1.48, 2.55, 0.80, 0.08),
        (1.88, 2.80, 0.46, 0.04),
    ]
    fin_rings = []
    for y, z_le, chord, thick in fin_specs:
        ring = []
        n = 10
        for i in range(n):
            ang = 2.0 * math.pi * i / n
            u = 0.5 * (1.0 - math.cos(ang))
            half_t = thick * 0.5 * math.sin(max(0.0, min(math.pi, u * math.pi)))
            ring.append((half_t if math.sin(ang) >= 0 else -half_t, y, z_le + u * chord))
        fin_rings.append(ring)
    loft_rings("Gan_TailFin", fin_rings, mats["vermilion"], root)
    add_beveled_box("Gan_FinFlash", (0.0, 1.12, 2.95), (0.14, 0.30, 0.62), mats["brass"], root, bevel=0.02)

    for side in (-1.0, 1.0):
        tail_st = [
            (0.0,  0.54, 2.26, 0.92, 0.10),
            (1.05, 0.56, 2.40, 0.72, 0.08),
            (1.78, 0.57, 2.58, 0.42, 0.04),
        ]
        build_wing_half(f"Gan_Stab_{side}", tail_st, mats["cream"], root, side)

    return root


def merge_static_by_material(root_obj):
    """Batch static mesh children by (close_detail, material) to cut draw calls while preserving prop hubs."""
    buckets = {}
    stack = list(root_obj.children)
    while stack:
        obj = stack.pop()
        if obj.name.startswith("Prop"):
            continue
        if obj.type == "MESH" and obj.data.materials:
            key = (obj.name.startswith("CloseDetail_"), obj.data.materials[0].name)
            buckets.setdefault(key, []).append(obj)
        stack.extend(obj.children)
    for (is_detail, mat_name), objs in buckets.items():
        if len(objs) <= 1:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.convert(target="MESH")
        bpy.ops.object.join()
        joined = bpy.context.view_layer.objects.active
        prefix = "CloseDetail_" if is_detail else "Part_"
        joined.name = f"{prefix}{root_obj.name}_{mat_name}"
        joined.parent = root_obj


def export_hierarchy(root_obj, filepath: Path):
    merge_static_by_material(root_obj)
    bpy.ops.object.select_all(action="DESELECT")
    stack = [root_obj]
    while stack:
        obj = stack.pop()
        obj.select_set(True)
        stack.extend(obj.children)
    bpy.ops.export_scene.gltf(
        filepath=str(filepath),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = {
        "cream": make_mat("SailclothCream", "F5E4BC", roughness=0.52),
        "vermilion": make_mat("HandPaintedVermilion", "B4533D", roughness=0.48),
        "sage": make_mat("CourierSage", "5E7F5E", roughness=0.50),
        "lantern": make_mat("LanternOchre", "F2B563", roughness=0.42, glow=0.45),
        "brass": make_mat("BurnishedBrass", "CFA04E", roughness=0.34, metal=0.72),
        "copper": make_mat("BoilerCopper", "B97349", roughness=0.38, metal=0.65),
        "iron": make_mat("SootIron", "2A383A", roughness=0.62, metal=0.45),
        "iron_light": make_mat("MachinedIron", "485A5C", roughness=0.48, metal=0.55),
        "mahogany": make_mat("WeatheredMahogany", "684534", roughness=0.56),
        "prop": make_mat("LaminatedTimber", "4B3529", roughness=0.46),
        "glass": make_mat("CanopyGlass", "295258", roughness=0.14, metal=0.15),
        "nav_red": make_mat("PortLamp", "E65345", roughness=0.25, glow=1.6),
        "nav_green": make_mat("StarboardLamp", "55D8A5", roughness=0.25, glow=1.6),
    }

    albatross = make_albatross(mats)
    export_hierarchy(albatross, OUT / "albatross.glb")

    # Move Moth & Sovereign aside in the .blend file so all three are inspectable side-by-side, export at origin
    moth = make_moth(mats)
    export_hierarchy(moth, OUT / "moth.glb")
    moth.location = (18.0, 0.0, 0.0)

    sovereign = make_sovereign(mats)
    export_hierarchy(sovereign, OUT / "sovereign.glb")
    sovereign.location = (-24.0, 0.0, 0.0)

    gannet = make_gannet(mats)
    export_hierarchy(gannet, OUT / "gannet.glb")
    gannet.location = (34.0, 0.0, 0.0)

    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))

    def count_tris(root_obj):
        total = 0
        stack = [root_obj]
        while stack:
            o = stack.pop()
            if o.type == "MESH":
                total += sum(max(1, len(p.vertices) - 2) for p in o.data.polygons)
            stack.extend(o.children)
        return total

    print(f"Exported albatross.glb ({count_tris(albatross)} tris), moth.glb ({count_tris(moth)} tris), sovereign.glb ({count_tris(sovereign)} tris), and gannet.glb ({count_tris(gannet)} tris)")


if __name__ == "__main__":
    main()
