"""Build the stylized Studio Ghibli / Porco Rosso Aviator character asset
skinned onto the CC0 Quaternius Universal Animation Library rig.

Input : art/aviator/quaternius/AnimationLibrary_Godot_Standard.gltf (CC0)
Output: game/assets/aviator/aviator.glb
"""

import math
import os
import sys

import bmesh
import bpy
import mathutils

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
SRC_GLTF = os.path.join(HERE, "quaternius", "AnimationLibrary_Godot_Standard.gltf")
OUT_DIR = os.path.join(ROOT, "game", "assets", "aviator")
OUT_GLB = os.path.join(OUT_DIR, "aviator.glb")

KEEP_ACTIONS = {
    "Idle_Loop_Rig": "Idle",
    "Walk_Loop_Rig": "Walk",
    "Jog_Fwd_Loop_Rig": "Jog",
    "Sprint_Loop_Rig": "Sprint",
    "Jump_Start_Rig": "Jump_Start",
    "Jump_Loop_Rig": "Jump_Loop",
    "Jump_Land_Rig": "Jump_Land",
    "Swim_Idle_Loop_Rig": "Swim_Idle",
    "Swim_Fwd_Loop_Rig": "Swim_Fwd",
    "Idle_Torch_Loop_Rig": "Lantern_Idle",
    "Interact_Rig": "Interact",
    "Fixing_Kneeling_Rig": "Repair",
    "PickUp_Table_Rig": "PickUp",
    "Driving_Loop_Rig": "Drive",
    "Sitting_Idle_Loop_Rig": "Sit",
}


def make_mat(name: str, hex_col: str, rough: float = 0.78, metal: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = False
    c = hex_col.lstrip("#")
    r, g, b = (int(c[i : i + 2], 16) / 255.0 for i in (0, 2, 4))
    # Convert sRGB hex -> linear so Godot renders matching tones.
    def lin(v: float) -> float:
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    mat.diffuse_color = (lin(r), lin(g), lin(b), 1.0)
    mat.roughness = rough
    mat.metallic = metal
    return mat


def smooth_mesh(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def transfer_weights_and_parent(obj: bpy.types.Object, source_mesh: bpy.types.Object, arm: bpy.types.Object) -> None:
    smooth_mesh(obj)
    # Remove any uninitialized UV/color weirdness, add clean armature binding via Data Transfer.
    obj.parent = arm
    obj.matrix_parent_inverse = mathutils.Matrix.Identity(4)

    for vg in source_mesh.vertex_groups:
        if vg.name not in obj.vertex_groups:
            obj.vertex_groups.new(name=vg.name)

    dt = obj.modifiers.new(name="TransferWeights", type="DATA_TRANSFER")
    dt.object = source_mesh
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "NEAREST"

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=dt.name)
    obj.select_set(False)

    am = obj.modifiers.new(name="Armature", type="ARMATURE")
    am.object = arm


def assign_rigid_weight(obj: bpy.types.Object, arm: bpy.types.Object, bone_weights: dict) -> None:
    smooth_mesh(obj)
    obj.parent = arm
    obj.matrix_parent_inverse = mathutils.Matrix.Identity(4)
    vids = [v.index for v in obj.data.vertices]
    for bname, w in bone_weights.items():
        vg = obj.vertex_groups.get(bname) or obj.vertex_groups.new(name=bname)
        vg.add(vids, w, "REPLACE")
    am = obj.modifiers.new(name="Armature", type="ARMATURE")
    am.object = arm


def add_garment_object(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def partition_mannequin_materials(mannequin: bpy.types.Object, mats: dict) -> None:
    mesh = mannequin.data
    mesh.materials.clear()
    slot_names = [
        "jacket",
        "trouser",
        "boot",
        "glove",
        "skin",
        "cap",
    ]
    for key in slot_names:
        mesh.materials.append(mats[key])

    vg_names = {vg.index: vg.name for vg in mannequin.vertex_groups}

    def dominant_group(v: bpy.types.MeshVertex) -> str:
        best_n = ""
        best_w = -1.0
        for g in v.groups:
            if g.weight > best_w:
                best_w = g.weight
                best_n = vg_names.get(g.group, "")
        return best_n

    vert_groups = [dominant_group(v) for v in mesh.vertices]

    for poly in mesh.polygons:
        # Compute centroid and vote among face vertices' dominant bone groups.
        counts = {}
        cx = cy = cz = 0.0
        for vid in poly.vertices:
            v = mesh.vertices[vid]
            cx += v.co.x
            cy += v.co.y
            cz += v.co.z
            gname = vert_groups[vid]
            counts[gname] = counts.get(gname, 0) + 1
        n = max(1, len(poly.vertices))
        cx /= n
        cy /= n
        cz /= n
        gtop = max(counts.items(), key=lambda kv: kv[1])[0]

        if "hand" in gtop or "finger" in gtop or "thumb" in gtop:
            poly.material_index = 3  # glove
        elif "foot" in gtop or "toe" in gtop or ("shin" in gtop and cz < 0.34):
            poly.material_index = 2  # boot
        elif "thigh" in gtop or "shin" in gtop:
            poly.material_index = 1  # trouser
        elif "hips" in gtop and cz < 0.99:
            poly.material_index = 1  # trouser waist
        elif "head" in gtop:
            # Front/lower face stays warm skin; crown/ears become flying cap!
            if cz > 1.69 or cy > 0.025 or (abs(cx) > 0.072 and cz > 1.59):
                poly.material_index = 5  # cap
            else:
                poly.material_index = 4  # skin
        elif "neck" in gtop:
            poly.material_index = 4  # skin
        else:
            poly.material_index = 0  # jacket


def build_jacket_shell(mannequin: bpy.types.Object, arm: bpy.types.Object, mats: dict) -> bpy.types.Object:
    # Thickened tailored leather bomber shell over spine + hips so silhouette looks clothed, not tight bodysuit.
    mesh_copy = mannequin.data.copy()
    shell = bpy.data.objects.new("AviatorJacketShell", mesh_copy)
    bpy.context.collection.objects.link(shell)
    shell.parent = arm
    shell.matrix_parent_inverse = mathutils.Matrix.Identity(4)

    vg_names = {vg.index: vg.name for vg in mannequin.vertex_groups}
    torso_bones = ("DEF-spine", "DEF-hips", "DEF-shoulder", "DEF-upper_arm", "DEF-forearm")

    bm = bmesh.new()
    bm.from_mesh(mesh_copy)
    bm.verts.ensure_lookup_table()
    verts_to_keep = set()
    for v in mesh_copy.vertices:
        best_g = ""
        best_w = -1.0
        for g in v.groups:
            if g.weight > best_w:
                best_w = g.weight
                best_g = vg_names.get(g.group, "")
        if any(tb in best_g for tb in torso_bones) and 0.91 <= v.co.z <= 1.51:
            verts_to_keep.add(v.index)

    del_verts = [bv for bv in bm.verts if bv.index not in verts_to_keep]
    bmesh.ops.delete(bm, geom=del_verts, context="VERTS")
    # Extrude slightly outward along normals via transform push.
    bm.normal_update()
    for bv in bm.verts:
        push = 0.015 if bv.co.z < 1.05 else 0.012
        bv.co += bv.normal * push
    bm.to_mesh(mesh_copy)
    bm.free()

    shell.data.materials.clear()
    shell.data.materials.append(mats["jacket"])
    for poly in shell.data.polygons:
        poly.material_index = 0
        poly.use_smooth = True

    # Keep same vertex groups and armature modifier.
    for vg in mannequin.vertex_groups:
        shell.vertex_groups.new(name=vg.name)
    for v in shell.data.vertices:
        # Match nearest vertex on mannequin.
        pass
    transfer_weights_and_parent(shell, mannequin, arm)
    return shell


def build_accessories(mannequin: bpy.types.Object, arm: bpy.types.Object, mats: dict) -> None:
    # 1. Cream shearling wool collar hugging neck/shoulders (weighted smoothly to spine.003 + neck).
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=10, radius=1.0)
    for v in bm.verts:
        # Flatten into plush collar ring tilting slightly forward down chest.
        ang = math.atan2(v.co.y, v.co.x)
        ring_r = 0.128
        tube = 0.042
        nx = math.cos(ang) * (ring_r + tube * v.co.x * 0.45)
        # Parameterize cleanly using bmesh torus loop below instead.
        pass
    bm.free()

    def build_torus_obj(name, major_r, minor_r, seg_u, seg_v, loc, scale, rot_deg, mat, weights):
        b = bmesh.new()
        verts_grid = []
        for i in range(seg_u):
            u = 2.0 * math.pi * i / seg_u
            cu, su = math.cos(u), math.sin(u)
            ring = []
            for j in range(seg_v):
                v = 2.0 * math.pi * j / seg_v
                cv, sv = math.cos(v), math.sin(v)
                r = major_r + minor_r * cv
                x = r * cu * scale[0]
                y = r * su * scale[1]
                z = minor_r * sv * scale[2]
                ring.append(b.verts.new((x, y, z)))
            verts_grid.append(ring)
        for i in range(seg_u):
            ni = (i + 1) % seg_u
            for j in range(seg_v):
                nj = (j + 1) % seg_v
                b.faces.new((verts_grid[i][j], verts_grid[ni][j], verts_grid[ni][nj], verts_grid[i][nj]))
        mrot = mathutils.Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(b, matrix=mathutils.Matrix.Translation(loc) @ mrot, verts=b.verts)
        obj = add_garment_object(name, b, mat)
        assign_rigid_weight(obj, arm, weights)
        return obj

    # Shearling fleece bomber collar.
    build_torus_obj(
        "AviatorShearlingCollar",
        0.115, 0.036, 22, 10,
        (0.0, 0.004, 1.495), (1.16, 1.04, 1.08), (-10.0, 0.0, 0.0),
        mats["fleece"], {"DEF-spine.003": 0.72, "DEF-neck": 0.28},
    )

    # Vermilion aviator silk scarf neck wrap + chest knot + trailing tail over left shoulder/back!
    build_torus_obj(
        "AviatorScarfWrap",
        0.092, 0.024, 20, 8,
        (0.0, -0.005, 1.522), (1.02, 1.05, 0.92), (-6.0, 0.0, 0.0),
        mats["scarf"], {"DEF-neck": 0.65, "DEF-spine.003": 0.35},
    )

    # Trailing scarf ribbon sculpted across upper back/left shoulder so it moves cleanly in idle/run.
    b_tail = bmesh.new()
    segs = 8
    rows = []
    for i in range(segs + 1):
        t = i / segs
        w = 0.044 + 0.028 * t
        thick = 0.009
        x = -0.035 + 0.14 * t + 0.025 * math.sin(t * 2.5)
        y = 0.115 + 0.095 * t
        z = 1.505 - 0.34 * t
        v0 = b_tail.verts.new((x - w * 0.5, y, z))
        v1 = b_tail.verts.new((x + w * 0.5, y, z))
        v2 = b_tail.verts.new((x + w * 0.5, y + thick, z - 0.004))
        v3 = b_tail.verts.new((x - w * 0.5, y + thick, z - 0.004))
        rows.append((v0, v1, v2, v3))
    for i in range(segs):
        a, b = rows[i], rows[i + 1]
        for k in range(4):
            nk = (k + 1) % 4
            b_tail.faces.new((a[k], a[nk], b[nk], b[k]))
    b_tail.faces.new(rows[0][::-1])
    b_tail.faces.new(rows[-1])
    scarf_tail = add_garment_object("AviatorScarfTail", b_tail, mats["scarf"])
    transfer_weights_and_parent(scarf_tail, mannequin, arm)

    # Utility leather tool belt + brass buckle + twin leather hip pouches on DEF-hips.
    build_torus_obj(
        "AviatorBelt",
        0.165, 0.022, 24, 8,
        (0.0, 0.015, 0.968), (1.14, 0.88, 1.35), (0.0, 0.0, 0.0),
        mats["boot"], {"DEF-hips": 1.0},
    )
    b_buck = bmesh.new()
    bmesh.ops.create_cube(b_buck, size=1.0)
    bmesh.ops.scale(b_buck, vec=(0.068, 0.026, 0.056), verts=b_buck.verts)
    bmesh.ops.translate(b_buck, vec=(0.0, -0.145, 0.968), verts=b_buck.verts)
    buckle = add_garment_object("AviatorBeltBuckle", b_buck, mats["brass"])
    assign_rigid_weight(buckle, arm, {"DEF-hips": 1.0})

    for side in (-1.0, 1.0):
        bp = bmesh.new()
        bmesh.ops.create_cube(bp, size=1.0)
        bmesh.ops.bevel(bp, geom=bp.edges[:], offset=0.14, segments=2, affect="EDGES")
        bmesh.ops.scale(bp, vec=(0.055, 0.085, 0.095), verts=bp.verts)
        bmesh.ops.translate(bp, vec=(side * 0.195, 0.01, 0.935), verts=bp.verts)
        pouch = add_garment_object(f"AviatorPouch_{'L' if side > 0 else 'R'}", bp, mats["boot"])
        assign_rigid_weight(pouch, arm, {"DEF-hips": 1.0})

    # Rear brass tool loop under the waist belt for visible holstered silhouette.
    build_torus_obj(
        "AviatorToolLoop",
        0.032, 0.007, 14, 6,
        (-0.14, 0.125, 0.935), (1.0, 0.8, 1.2), (18.0, 0.0, -35.0),
        mats["brass"], {"DEF-hips": 1.0},
    )

    # Cuffed sea-boot tops on shins so boot rim has tactile 3D relief.
    for side_tag, sx in (("L", 0.089), ("R", -0.089)):
        build_torus_obj(
            f"AviatorBootCuff_{side_tag}",
            0.068, 0.016, 16, 6,
            (sx, 0.015, 0.345), (1.05, 1.08, 1.3), (0.0, 0.0, 0.0),
            mats["boot"], {f"DEF-shin.{side_tag}": 1.0},
        )

    # Aviator Flying Cap rim, ear flaps, chin strap + Pushed-Up Brass Flight Goggles on DEF-head!
    b_helm = bmesh.new()
    bmesh.ops.create_uvsphere(b_helm, u_segments=22, v_segments=12, radius=0.118)
    # Trim lower front opening for face.
    keep_v = []
    for v in b_helm.verts:
        if v.co.y < -0.028 and v.co.z < 0.022:
            keep_v.append(v)
    if keep_v:
        bmesh.ops.delete(b_helm, geom=keep_v, context="VERTS")
    bmesh.ops.scale(b_helm, vec=(1.01, 1.08, 1.08), verts=b_helm.verts)
    bmesh.ops.translate(b_helm, vec=(0.0, 0.002, 1.715), verts=b_helm.verts)
    helm = add_garment_object("AviatorCapDome", b_helm, mats["cap"])
    assign_rigid_weight(helm, arm, {"DEF-head": 1.0})

    # Goggles resting over the cap brow: twin brass cups + cyan-tint glass lenses + leather strap!
    build_torus_obj(
        "AviatorGoggleStrap",
        0.114, 0.013, 20, 6,
        (0.0, 0.006, 1.745), (1.03, 1.12, 1.15), (-14.0, 0.0, 0.0),
        mats["boot"], {"DEF-head": 1.0},
    )
    for side_tag, gx in (("L", 0.044), ("R", -0.044)):
        build_torus_obj(
            f"AviatorGoggleRim_{side_tag}",
            0.032, 0.0085, 16, 6,
            (gx, -0.112, 1.762), (1.0, 1.0, 1.0), (68.0, 0.0, side_tag == "L" and -12.0 or 12.0),
            mats["brass"], {"DEF-head": 1.0},
        )
        bg = bmesh.new()
        bmesh.ops.create_uvsphere(bg, u_segments=14, v_segments=8, radius=0.028)
        bmesh.ops.scale(bg, vec=(1.0, 0.45, 0.92), verts=bg.verts)
        bmesh.ops.rotate(bg, cent=(0, 0, 0), matrix=mathutils.Euler((math.radians(-22.0), 0.0, math.radians(-12.0 if side_tag == "L" else 12.0))).to_matrix(), verts=bg.verts)
        bmesh.ops.translate(bg, vec=(gx, -0.118, 1.762), verts=bg.verts)
        lens = add_garment_object(f"AviatorGoggleLens_{side_tag}", bg, mats["goggle_lens"])
        assign_rigid_weight(lens, arm, {"DEF-head": 1.0})

    # Character face details: warm nose bridge, expressive eyes & signature sea-pilot mustache!
    bn = bmesh.new()
    bmesh.ops.create_uvsphere(bn, u_segments=10, v_segments=6, radius=0.017)
    bmesh.ops.scale(bn, vec=(0.85, 1.25, 1.15), verts=bn.verts)
    bmesh.ops.translate(bn, vec=(0.0, -0.116, 1.662), verts=bn.verts)
    nose = add_garment_object("AviatorNose", bn, mats["skin"])
    assign_rigid_weight(nose, arm, {"DEF-head": 1.0})

    # Twin handlebar/sea-pilot mustache wings + dark eyes.
    for side in (-1.0, 1.0):
        bm_w = bmesh.new()
        bmesh.ops.create_uvsphere(bm_w, u_segments=12, v_segments=6, radius=0.018)
        bmesh.ops.scale(bm_w, vec=(1.85, 0.72, 0.65), verts=bm_w.verts)
        bmesh.ops.rotate(bm_w, cent=(0, 0, 0), matrix=mathutils.Euler((0.0, math.radians(side * 16.0), math.radians(-side * 10.0))).to_matrix(), verts=bm_w.verts)
        bmesh.ops.translate(bm_w, vec=(side * 0.022, -0.109, 1.635), verts=bm_w.verts)
        stache = add_garment_object(f"AviatorMustache_{'L' if side > 0 else 'R'}", bm_w, mats["hair"])
        assign_rigid_weight(stache, arm, {"DEF-head": 1.0})

        be = bmesh.new()
        bmesh.ops.create_uvsphere(be, u_segments=10, v_segments=6, radius=0.011)
        bmesh.ops.scale(be, vec=(1.1, 0.55, 0.9), verts=be.verts)
        bmesh.ops.translate(be, vec=(side * 0.033, -0.102, 1.685), verts=be.verts)
        eye = add_garment_object(f"AviatorEye_{'L' if side > 0 else 'R'}", be, mats["hair"])
        assign_rigid_weight(eye, arm, {"DEF-head": 1.0})


def _aim_bone_world(arm: bpy.types.Object, bname: str, target_dir_world: mathutils.Vector) -> mathutils.Quaternion:
    """Compute pose bone rotation_quaternion so `bname`'s +Y bone axis points along `target_dir_world`."""
    bpy.context.view_layer.update()
    pb = arm.pose.bones[bname]
    cur_dir = (pb.matrix.to_3x3() @ mathutils.Vector((0.0, 1.0, 0.0))).normalized()
    tgt = target_dir_world.normalized()
    delta_world = cur_dir.rotation_difference(tgt)
    new_world_mat = delta_world.to_matrix() @ pb.matrix.to_3x3()
    if pb.parent is not None:
        parent_rest_rel = pb.parent.bone.matrix_local.to_3x3().inverted() @ pb.bone.matrix_local.to_3x3()
        parent_pose = pb.parent.matrix.to_3x3()
        local_rot = (parent_pose @ parent_rest_rel).inverted() @ new_world_mat
    else:
        local_rot = pb.bone.matrix_local.to_3x3().inverted() @ new_world_mat
    return local_rot.to_quaternion()


def keyframe_pose_action(
    arm: bpy.types.Object,
    name: str,
    frame_len: int,
    keyframes: dict,
    base_action: bpy.types.Action = None,
    override_bones: set = None,
) -> bpy.types.Action:
    """Create a clean bone-space quaternion action; if `base_action` is given, clone it and override only `override_bones`."""
    if base_action is not None:
        act = base_action.copy()
        act.name = name
        if override_bones:
            to_remove = [
                fc
                for fc in act.fcurves
                if any(f'pose.bones["{bn}"].' in fc.data_path for bn in override_bones)
            ]
            for fc in to_remove:
                act.fcurves.remove(fc)
    else:
        act = bpy.data.actions.new(name=name)

    arm.animation_data.action = act
    bpy.context.scene.frame_start = 0
    bpy.context.scene.frame_end = frame_len

    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"

    # Sort parent -> child before applying world-aimed pose targets cleanly!
    bone_order = [b.name for b in arm.data.bones]

    for f, pose_dict in sorted(keyframes.items()):
        bpy.context.scene.frame_set(f)
        for bname in bone_order:
            if bname not in pose_dict:
                continue
            spec = pose_dict[bname]
            pb = arm.pose.bones.get(bname)
            if pb is None:
                continue
            if "loc_world" in spec:
                # Set DEF-hips displacement cleanly in Blender world space (converted via rest bone axes!)
                wdisp = mathutils.Vector(spec["loc_world"])
                pb.location = pb.bone.matrix_local.to_3x3().inverted() @ wdisp
                pb.keyframe_insert(data_path="location", frame=f)
            elif "loc" in spec:
                pb.location = mathutils.Vector(spec["loc"])
                pb.keyframe_insert(data_path="location", frame=f)
            if "aim" in spec:
                pb.rotation_quaternion = _aim_bone_world(arm, bname, mathutils.Vector(spec["aim"]))
                pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
            elif "euler_deg" in spec:
                ex, ey, ez = (math.radians(a) for a in spec["euler_deg"])
                pb.rotation_quaternion = mathutils.Euler((ex, ey, ez), "XYZ").to_quaternion()
                pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
            elif "quat" in spec:
                pb.rotation_quaternion = mathutils.Quaternion(spec["quat"])
                pb.keyframe_insert(data_path="rotation_quaternion", frame=f)

    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"
    act.use_fake_user = True
    return act


def build_custom_actions(arm: bpy.types.Object) -> None:
    walk_act = bpy.data.actions.get("Walk")

    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)

    # Note: In Blender rest pose, Aviator faces -Y (forward), +Z (up), +X (left).
    # 1. Climb_Idle & Climb_Loop: hands high overhead gripping ladder/rope-net rungs (-Y & +Z), alternating knees!
    climb_a = {
        "DEF-hips": {"loc_world": (0.0, 0.03, -0.04)},
        "DEF-spine.001": {"euler_deg": (8.0, 0.0, -4.0)},
        "DEF-spine.003": {"euler_deg": (4.0, 0.0, -4.0)},
        "DEF-head": {"euler_deg": (-22.0, 0.0, 0.0)},
        "DEF-upper_arm.L": {"aim": (0.15, -0.45, 0.92)},   # L reaches HIGH overhead toward rungs
        "DEF-forearm.L": {"aim": (0.02, -0.25, 0.96)},
        "DEF-upper_arm.R": {"aim": (-0.18, -0.68, 0.15)},  # R pulls chest-level rung down
        "DEF-forearm.R": {"aim": (0.0, -0.35, 0.94)},
        "DEF-thigh.L": {"aim": (0.05, -0.25, -0.95)},      # L leg standing pushed straighter
        "DEF-shin.L": {"aim": (0.04, 0.15, -0.98)},
        "DEF-thigh.R": {"aim": (-0.08, -0.82, -0.52)},     # R knee raised high on rung!
        "DEF-shin.R": {"aim": (-0.04, 0.35, -0.92)},
    }
    climb_b = {
        "DEF-hips": {"loc_world": (0.0, 0.03, -0.04)},
        "DEF-spine.001": {"euler_deg": (8.0, 0.0, 4.0)},
        "DEF-spine.003": {"euler_deg": (4.0, 0.0, 4.0)},
        "DEF-head": {"euler_deg": (-22.0, 0.0, 0.0)},
        "DEF-upper_arm.L": {"aim": (0.18, -0.68, 0.15)},   # L pulls down
        "DEF-forearm.L": {"aim": (0.0, -0.35, 0.94)},
        "DEF-upper_arm.R": {"aim": (-0.15, -0.45, 0.92)},  # R reaches HIGH overhead
        "DEF-forearm.R": {"aim": (-0.02, -0.25, 0.96)},
        "DEF-thigh.L": {"aim": (0.08, -0.82, -0.52)},      # L knee lifts high
        "DEF-shin.L": {"aim": (0.04, 0.35, -0.92)},
        "DEF-thigh.R": {"aim": (-0.05, -0.25, -0.95)},
        "DEF-shin.R": {"aim": (-0.04, 0.15, -0.98)},
    }
    climb_idle = {
        "DEF-hips": {"loc_world": (0.0, 0.03, -0.05)},
        "DEF-spine.001": {"euler_deg": (8.0, 0.0, 0.0)},
        "DEF-spine.003": {"euler_deg": (4.0, 0.0, 0.0)},
        "DEF-head": {"euler_deg": (-20.0, 0.0, 0.0)},
        "DEF-upper_arm.L": {"aim": (0.18, -0.55, 0.72)},
        "DEF-forearm.L": {"aim": (0.0, -0.28, 0.96)},
        "DEF-upper_arm.R": {"aim": (-0.18, -0.55, 0.72)},
        "DEF-forearm.R": {"aim": (0.0, -0.28, 0.96)},
        "DEF-thigh.L": {"aim": (0.06, -0.45, -0.88)},
        "DEF-shin.L": {"aim": (0.02, 0.25, -0.96)},
        "DEF-thigh.R": {"aim": (-0.06, -0.30, -0.94)},
        "DEF-shin.R": {"aim": (-0.02, 0.18, -0.98)},
    }
    keyframe_pose_action(arm, "Climb_Idle", 16, {0: climb_idle, 8: climb_idle, 16: climb_idle})
    keyframe_pose_action(arm, "Climb_Loop", 24, {0: climb_a, 12: climb_b, 24: climb_a})

    # 2. Carry_Idle & Carry_Walk: upper arms down-forward along torso, forearms jutting straight forward (-Y) cradling crate!
    carry_a = {
        "DEF-shoulder.L": {"quat": (1.0, 0.0, 0.0, 0.0)},
        "DEF-upper_arm.L": {"aim": (0.15, -0.52, -0.82)},
        "DEF-forearm.L": {"aim": (-0.18, -0.92, 0.34)},
        "DEF-shoulder.R": {"quat": (1.0, 0.0, 0.0, 0.0)},
        "DEF-upper_arm.R": {"aim": (-0.15, -0.52, -0.82)},
        "DEF-forearm.R": {"aim": (0.18, -0.92, 0.34)},
        "DEF-spine.003": {"euler_deg": (-5.0, 0.0, 0.0)},
    }
    carry_b = {
        "DEF-shoulder.L": {"quat": (1.0, 0.0, 0.0, 0.0)},
        "DEF-upper_arm.L": {"aim": (0.15, -0.54, -0.80)},
        "DEF-forearm.L": {"aim": (-0.18, -0.90, 0.38)},
        "DEF-shoulder.R": {"quat": (1.0, 0.0, 0.0, 0.0)},
        "DEF-upper_arm.R": {"aim": (-0.15, -0.54, -0.80)},
        "DEF-forearm.R": {"aim": (0.18, -0.90, 0.38)},
        "DEF-spine.003": {"euler_deg": (-4.0, 0.0, 0.0)},
    }
    carry_idle_p = dict(carry_a)
    carry_idle_p["DEF-hips"] = {"loc_world": (0.0, 0.0, 0.0)}
    keyframe_pose_action(arm, "Carry_Idle", 20, {0: carry_idle_p, 10: carry_b, 20: carry_idle_p})
    if walk_act is not None:
        keyframe_pose_action(
            arm, "Carry_Walk", 32, {0: carry_a, 16: carry_b, 32: carry_a},
            base_action=walk_act,
            override_bones={
                "DEF-shoulder.L", "DEF-upper_arm.L", "DEF-forearm.L",
                "DEF-shoulder.R", "DEF-upper_arm.R", "DEF-forearm.R",
                "DEF-spine.003",
            },
        )

    # 3. Row_Loop: genuinely SEATED on Harbour Skiff thwart (hips dropped -0.35m down in world Z!), thighs horizontal forward (-Y), shins vertical down, leaning & pulling oars!
    row_fwd = {
        "DEF-hips": {"loc_world": (0.0, 0.05, -0.38)},
        "DEF-spine.001": {"euler_deg": (16.0, 0.0, 0.0)},
        "DEF-spine.003": {"euler_deg": (12.0, 0.0, 0.0)},
        "DEF-head": {"euler_deg": (-22.0, 0.0, 0.0)},
        "DEF-thigh.L": {"aim": (0.12, -0.95, -0.25)},
        "DEF-shin.L": {"aim": (0.0, 0.08, -0.99)},
        "DEF-thigh.R": {"aim": (-0.12, -0.95, -0.25)},
        "DEF-shin.R": {"aim": (0.0, 0.08, -0.99)},
        "DEF-upper_arm.L": {"aim": (0.14, -0.78, -0.58)},
        "DEF-forearm.L": {"aim": (0.05, -0.95, 0.20)},
        "DEF-upper_arm.R": {"aim": (-0.14, -0.78, -0.58)},
        "DEF-forearm.R": {"aim": (-0.05, -0.95, 0.20)},
    }
    row_back = {
        "DEF-hips": {"loc_world": (0.0, 0.05, -0.38)},
        "DEF-spine.001": {"euler_deg": (-10.0, 0.0, 0.0)},
        "DEF-spine.003": {"euler_deg": (-8.0, 0.0, 0.0)},
        "DEF-head": {"euler_deg": (14.0, 0.0, 0.0)},
        "DEF-thigh.L": {"aim": (0.12, -0.95, -0.25)},
        "DEF-shin.L": {"aim": (0.0, 0.08, -0.99)},
        "DEF-thigh.R": {"aim": (-0.12, -0.95, -0.25)},
        "DEF-shin.R": {"aim": (0.0, 0.08, -0.99)},
        "DEF-upper_arm.L": {"aim": (0.28, -0.35, -0.88)},
        "DEF-forearm.L": {"aim": (-0.08, -0.65, 0.75)},
        "DEF-upper_arm.R": {"aim": (-0.28, -0.35, -0.88)},
        "DEF-forearm.R": {"aim": (0.08, -0.65, 0.75)},
    }
    keyframe_pose_action(arm, "Row_Loop", 28, {0: row_fwd, 14: row_back, 28: row_fwd})

    # 4. Swing_Tool: right arm cocks overhead & swings briskly down in front.
    swing_cock = {
        "DEF-spine.001": {"euler_deg": (-4.0, -8.0, 0.0)},
        "DEF-spine.003": {"euler_deg": (-6.0, -14.0, 0.0)},
        "DEF-upper_arm.R": {"aim": (-0.28, -0.25, 0.90)},
        "DEF-forearm.R": {"aim": (-0.05, 0.25, 0.95)},
        "DEF-upper_arm.L": {"aim": (0.22, -0.15, -0.95)},
        "DEF-forearm.L": {"aim": (-0.05, -0.65, -0.75)},
    }
    swing_hit = {
        "DEF-spine.001": {"euler_deg": (10.0, 10.0, 0.0)},
        "DEF-spine.003": {"euler_deg": (12.0, 14.0, 0.0)},
        "DEF-upper_arm.R": {"aim": (-0.12, -0.85, -0.45)},
        "DEF-forearm.R": {"aim": (0.04, -0.92, -0.35)},
        "DEF-upper_arm.L": {"aim": (0.26, 0.15, -0.95)},
        "DEF-forearm.L": {"aim": (0.0, -0.55, -0.82)},
    }
    keyframe_pose_action(arm, "Swing_Tool", 16, {0: swing_cock, 7: swing_hit, 16: swing_cock})


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC_GLTF)

    ico = bpy.data.objects.get("Icosphere")
    if ico is not None:
        bpy.data.objects.remove(ico, do_unlink=True)

    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    mannequin = bpy.data.objects["Mannequin"]
    mannequin.name = "AviatorBody"
    smooth_mesh(mannequin)

    # Prune combat-only / unrelated actions and rename kept ones cleanly.
    for act in list(bpy.data.actions):
        if act.name in KEEP_ACTIONS:
            act.name = KEEP_ACTIONS[act.name]
            act.use_fake_user = True
        else:
            bpy.data.actions.remove(act)

    mats = {
        "jacket": make_mat("AviatorJacket", "#7a4124", rough=0.58, metal=0.06),
        "trouser": make_mat("AviatorTrouser", "#c4ab82", rough=0.86, metal=0.0),
        "boot": make_mat("AviatorBoot", "#322017", rough=0.62, metal=0.06),
        "glove": make_mat("AviatorGlove", "#3e261a", rough=0.66, metal=0.02),
        "skin": make_mat("AviatorSkin", "#ebb994", rough=0.84, metal=0.0),
        "cap": make_mat("AviatorCap", "#52301f", rough=0.68, metal=0.04),
        "fleece": make_mat("AviatorFleece", "#f0e3c6", rough=0.92, metal=0.0),
        "scarf": make_mat("AviatorScarf", "#cf422f", rough=0.78, metal=0.0),
        "brass": make_mat("AviatorBrass", "#daa448", rough=0.32, metal=0.76),
        "goggle_lens": make_mat("AviatorGoggleLens", "#77cad8", rough=0.18, metal=0.12),
        "hair": make_mat("AviatorHair", "#341e13", rough=0.76, metal=0.0),
    }

    partition_mannequin_materials(mannequin, mats)
    build_jacket_shell(mannequin, arm, mats)
    build_accessories(mannequin, arm, mats)
    build_custom_actions(arm)

    # Restore default Idle action cleanly.
    idle_act = bpy.data.actions.get("Idle")
    if idle_act is not None:
        arm.animation_data.action = idle_act

    # Ensure every bone has a clean neutral pose before exporting.
    bpy.context.scene.frame_set(0)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=False,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_nla_strips=False,
        export_apply=False,
        export_lights=False,
        export_cameras=False,
        export_def_bones=True,
    )
    print(f"Exported aviator.glb ({os.path.getsize(OUT_GLB) // 1024} KiB) with {len(bpy.data.actions)} actions: {[a.name for a in sorted(bpy.data.actions, key=lambda x: x.name)]}")


if __name__ == "__main__":
    main()
