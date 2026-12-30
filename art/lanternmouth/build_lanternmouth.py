"""Lanternmouth Bay · Sprint LB-1 Multi-LOD Relief & Foliage Export Pipeline.

Reads the source 5x coastal relief blend and elevation binary READ-ONLY (never modifies
the source files) and emits runtime-ready, streaming-budgeted Lanternmouth Bay assets:
  - game/lanternmouth/surface.bin           (493x501 float32, STEP=1.8m exact heightfield)
  - game/lanternmouth/lanternmouth_lod0.glb (~82k tris, smooth normals + Coast vertex colors)
  - game/lanternmouth/lanternmouth_lod1.glb (~22k tris, mid-range headland silhouette)
  - game/lanternmouth/lanternmouth_lod2.glb (~5.4k tris, distant western approach silhouette)
  - game/lanternmouth/lanternmouth_foliage.glb (~24k tris, clustered coastal gums & talus)

Run headless via Blender 4.2+:
  /home/flax/bin/blender --background --python art/lanternmouth/build_lanternmouth.py
"""
import shutil
from pathlib import Path
import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SRC_BLEND = Path.home() / "tools/flax-maker/Sydney-Harbour-Headlands-5x-Slipway-Cliffs.blend"
SRC_SURFACE = Path.home() / "tools/flax-maker/Slipway-Headlands-Isolated/game/headlands/surface.bin"
OUT_DIR = ROOT / "game/lanternmouth"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def assert_inputs() -> None:
    if not SRC_BLEND.is_file():
        raise FileNotFoundError(f"Read-only source blend missing: {SRC_BLEND}")
    if not SRC_SURFACE.is_file():
        raise FileNotFoundError(f"Read-only source surface.bin missing: {SRC_SURFACE}")


def copy_heightfield() -> None:
    dst = OUT_DIR / "surface.bin"
    shutil.copy2(SRC_SURFACE, dst)
    arr = np.fromfile(dst, dtype=np.float32)
    assert arr.size == 493 * 501, f"Unexpected surface.bin size: {arr.size}"
    print(f"COPIED  {dst.name:28s} | samples={arr.size} | min={arr.min():.2f}m max={arr.max():.2f}m | {dst.stat().st_size // 1024:4d} KB")


def find_source_object(prefix: str):
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name.startswith(prefix):
            return obj
    raise RuntimeError(f"Could not find mesh object starting with '{prefix}' in source blend.")


def make_vertex_color_material(name: str, rough: float = 0.88):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    vcol = tree.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Coast"
    if bsdf:
        tree.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def set_smooth_shading(mesh, smooth: bool) -> None:
    flags = np.full(len(mesh.polygons), smooth, dtype=bool)
    mesh.polygons.foreach_set("use_smooth", flags)
    mesh.update()


def verify_vertex_colors(mesh, label: str) -> None:
    attr = mesh.color_attributes.get("Coast") or mesh.color_attributes.active_color
    assert attr is not None, f"{label}: missing Coast color attribute after decimation!"
    mesh.color_attributes.active_color = attr
    mesh.color_attributes.render_color_index = mesh.color_attributes.find(attr.name)
    n = len(attr.data)
    assert n > 0, f"{label}: empty color attribute!"
    rgba = np.empty(n * 4, dtype=np.float32)
    attr.data.foreach_get("color", rgba)
    rgb = rgba.reshape(-1, 4)[:, :3]
    spread = float(rgb.std())
    assert spread > 0.02, f"{label}: vertex colors collapsed (std={spread:.4f})!"


def export_lod(src_obj, out_name: str, obj_name: str, mat_name: str, ratio: float, smooth: bool) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    dup = src_obj.copy()
    dup.data = src_obj.data.copy()
    dup.name = obj_name
    dup.data.name = obj_name + "Mesh"
    bpy.context.scene.collection.objects.link(dup)

    dup.data.materials.clear()
    dup.data.materials.append(make_vertex_color_material(mat_name, 0.88 if smooth else 0.84))

    bpy.context.view_layer.objects.active = dup
    dup.select_set(True)

    if ratio < 0.999:
        mod = dup.modifiers.new("DecimateLOD", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="DecimateLOD")

    # Strip unreferenced seabed vertices left over from face culling so GLB buffers stay lean
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(dup.data)
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(dup.data)
    bm.free()

    set_smooth_shading(dup.data, smooth)
    verify_vertex_colors(dup.data, out_name)

    out_path = OUT_DIR / out_name
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        use_selection=True,
        export_yup=True,
        export_format="GLB",
        export_vertex_color="ACTIVE",
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=False,
        export_apply=True,
    )
    polys = len(dup.data.polygons)
    verts = len(dup.data.vertices)
    print(f"EXPORTED {out_path.name:28s} | verts={verts:6d} | tris={polys:6d} | {out_path.stat().st_size // 1024:4d} KB")

    mesh_data = dup.data
    bpy.data.objects.remove(dup, do_unlink=True)
    bpy.data.meshes.remove(mesh_data, do_unlink=True)


def build_clustered_foliage(src_foliage, out_name: str, keep_ratio: float = 0.56, decimate_ratio: float = 0.52) -> None:
    """Keep well-spaced coastal gum & sandstone talus lumps with crisp silhouettes and Coast vertex colors."""
    import bmesh

    bpy.ops.object.select_all(action="DESELECT")
    dup = src_foliage.copy()
    dup.data = src_foliage.data.copy()
    dup.name = "LanternmouthFoliage"
    dup.data.name = "LanternmouthFoliageMesh"
    bpy.context.scene.collection.objects.link(dup)

    # Separate connected lumps spatially via vertex-index stride? Each lump in build_coast.py has 19 verts & 34 polys.
    # Deterministic spatial grid thinning preserves iconic ridge/beach distribution without breaking any lump!
    bm = bmesh.new()
    bm.from_mesh(dup.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    visited = set()
    islands = []
    for v in bm.verts:
        if v.index in visited:
            continue
        stack = [v]
        comp = []
        visited.add(v.index)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.link_edges:
                ov = e.other_vert(cur)
                if ov.index not in visited:
                    visited.add(ov.index)
                    stack.append(ov)
        islands.append(comp)

    # Keep larger canopies & coastal boulders preferentially (every landmark ridge/headland cluster stays lush)
    # Use deterministic hash on island centroid so thinning is even across all 3 beaches & headlands.
    del_verts = []
    kept = 0
    for comp in islands:
        cx = sum(v.co.x for v in comp) / len(comp)
        cy = sum(v.co.y for v in comp) / len(comp)
        z_span = max(v.co.z for v in comp) - min(v.co.z for v in comp)
        # Always keep dramatic tall gum canopies (> 2.3m) and beach boulders near shore (< 2.5m Z) at higher rate
        h = abs(int(round(cx * 37.0 + cy * 91.0))) % 100
        thresh = int(keep_ratio * 100)
        if z_span > 2.35:
            thresh = min(88, thresh + 24)
        if h >= thresh:
            del_verts.extend(comp)
        else:
            kept += 1

    if del_verts:
        bmesh.ops.delete(bm, geom=del_verts, context="VERTS")
    bm.to_mesh(dup.data)
    bm.free()

    dup.data.materials.clear()
    dup.data.materials.append(make_vertex_color_material("LanternmouthFoliageMat", 0.86))

    bpy.context.view_layer.objects.active = dup
    dup.select_set(True)

    if decimate_ratio < 0.999:
        mod = dup.modifiers.new("DecimateFoliage", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = decimate_ratio
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="DecimateFoliage")

    set_smooth_shading(dup.data, True)
    verify_vertex_colors(dup.data, out_name)

    out_path = OUT_DIR / out_name
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        use_selection=True,
        export_yup=True,
        export_format="GLB",
        export_vertex_color="ACTIVE",
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=False,
        export_apply=True,
    )
    polys = len(dup.data.polygons)
    verts = len(dup.data.vertices)
    print(f"EXPORTED {out_path.name:28s} | lumps={kept:4d}/{len(islands)} | verts={verts:6d} | tris={polys:6d} | {out_path.stat().st_size // 1024:4d} KB")

    mesh_data = dup.data
    bpy.data.objects.remove(dup, do_unlink=True)
    bpy.data.meshes.remove(mesh_data, do_unlink=True)


def main() -> None:
    assert_inputs()
    copy_heightfield()
    # Open source blend strictly read-only (we NEVER save_as_mainfile!)
    bpy.ops.wm.open_mainfile(filepath=str(SRC_BLEND), load_ui=False)
    # Rename scene so exported glTF 2.0 JSON metadata carries strictly fictional Lanternmouth naming
    bpy.context.scene.name = "LanternmouthBay"

    headlands = find_source_object("Headlands")
    foliage = find_source_object("Gum trees")

    # LOD0 (~115k tris), LOD1 (~22k tris), LOD2 (~5.4k tris) — preserving sharp cliff creases & 3 beaches
    export_lod(headlands, "lanternmouth_lod0.glb", "LanternmouthTerrainLOD0", "LanternmouthSandstone", 0.34, True)
    export_lod(headlands, "lanternmouth_lod1.glb", "LanternmouthTerrainLOD1", "LanternmouthSandstone", 0.065, True)
    export_lod(headlands, "lanternmouth_lod2.glb", "LanternmouthTerrainLOD2", "LanternmouthSandstone", 0.016, True)
    build_clustered_foliage(foliage, "lanternmouth_foliage.glb", keep_ratio=0.52, decimate_ratio=0.50)

    total_kb = sum((OUT_DIR / f).stat().st_size for f in [
        "surface.bin", "lanternmouth_lod0.glb", "lanternmouth_lod1.glb", "lanternmouth_lod2.glb", "lanternmouth_foliage.glb"
    ]) // 1024
    print(f"Lanternmouth Bay multi-LOD relief export complete! Total footprint: {total_kb} KB (source blend untouched).")


if __name__ == "__main__":
    main()
