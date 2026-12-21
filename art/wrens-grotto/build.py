"""Original Wren's Grotto kit. Run with Blender 4.2 in background mode."""

import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = Path(__file__).resolve().parent / "wrens_grotto.blend"
GAME = ROOT / "game/assets/wrens-grotto"
RNG = random.Random(1383)


def rgba(hex_code):
    def linear(x):
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    return tuple(linear(int(hex_code[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1.0,)


def material(name, color, roughness=0.8, metal=0.0, glow=0.0):
    result = bpy.data.materials.new(name)
    result.diffuse_color = rgba(color)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = result.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = result.diffuse_color
    shader.inputs["Emission Strength"].default_value = glow
    return result


def coordinates(point):
    """Recipe coordinates match Godot world axes before glTF conversion."""
    x, y, z = point
    return Vector((x, -z, y))


def current_collection():
    return GROUPS[kit][int(detail)]


def finish(obj, name, surface):
    obj.name = name
    obj.data.materials.append(surface)
    for collection in list(obj.users_collection):
        collection.objects.unlink(obj)
    current_collection().objects.link(obj)
    return obj


def board(name, pos, size, surface, bevel=0.035):
    bpy.ops.mesh.primitive_cube_add(size=1, location=coordinates(pos))
    obj = bpy.context.object
    obj.dimensions = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        rounded = obj.modifiers.new("Worn edge", "BEVEL")
        rounded.width = bevel
        rounded.segments = 2
    return finish(obj, name, surface)


def timber(name, a, b, width, depth, surface, bevel=0.028):
    start, end = coordinates(a), coordinates(b)
    member = board(name, (0, 0, 0), (width, (end - start).length, depth), surface, bevel)
    member.rotation_euler = (end - start).to_track_quat("Z", "Y").to_euler()
    member.location = (start + end) * 0.5
    return member


def round_stock(name, a, b, radius, surface, sides=12, top=None):
    start, end = coordinates(a), coordinates(b)
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius,
                                  radius2=radius if top is None else top,
                                  depth=(end - start).length, location=(start + end) * 0.5)
    obj = bpy.context.object
    obj.rotation_euler = (end - start).to_track_quat("Z", "Y").to_euler()
    for polygon in obj.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4
    return finish(obj, name, surface)


def rivet(x, y, z, radius=0.085):
    round_stock("Peened rivet", (x, y, z), (x, y, z + 0.075), radius, iron_light, 8, radius * 0.64)


def planks(x, y, z, width, depth, count):
    spacing = depth / count
    for i in range(count):
        board("Weathered deck board", (x, y + RNG.uniform(-0.016, 0.015), z - depth / 2 + spacing * (i + 0.5)),
              (width - RNG.uniform(0, 0.12), 0.18, spacing - 0.043), woods[i % len(woods)], 0.026)


def lift_cage():
    global detail
    planks(0, -1.08, 0, 3.22, 2.12, 8)
    for x in (-1.58, 1.58):
        for z in (-1.01, 1.01):
            board("Riveted angle stanchion", (x, 0.04, z), (0.18, 2.34, 0.18), iron, 0.022)
        for y in (-0.83, 0.98):
            board("Side channel", (x, y, 0), (0.22, 0.20, 2.17), iron)
        timber("Timber sway brace", (x, -0.85, -1.03), (x, 0.98, 1.03), 0.16, 0.14, woods[1])
    for z in (-1.08, 1.08):
        for y in (-1.03, 1.1):
            board("Cross channel", (0, y, z), (3.42, 0.20, 0.21), iron, 0.032)
    timber("Rear crossed strap", (-1.46, -0.88, -1.06), (1.46, 0.96, -1.06), 0.15, 0.10, iron_light)
    timber("Rear crossed strap", (-1.46, 0.96, -1.07), (1.46, -0.88, -1.07), 0.15, 0.10, iron_light)
    for x in (-0.79, 0.79):
        board("Half-height gate leaf", (x, -0.59, 1.10), (1.40, 0.14, 0.16), oxblood)
        board("Gate latch stile", (x * 0.22, -0.76, 1.12), (0.12, 0.59, 0.11), iron)
    board("Maker's enamel plate", (0, 1.08, 1.22), (1.25, 0.27, 0.052), oxblood, 0.04)
    timber("Crown sling left", (-1.2, 1.2, 0), (0, 1.79, 0), 0.18, 0.16, iron_light)
    timber("Crown sling right", (1.2, 1.2, 0), (0, 1.79, 0), 0.18, 0.16, iron_light)
    round_stock("Guarded sheave", (0, 1.62, -0.15), (0, 1.62, 0.15), 0.27, iron, 24)
    round_stock("Sheave bronze axle", (0, 1.62, -0.23), (0, 1.62, 0.24), 0.095, brass, 16)
    detail = True
    for x in (-1.57, 1.57):
        for y in (-1.05, 0.98):
            board("Pressed corner gusset", (x, y, 1.14), (0.31, 0.29, 0.08), iron_light)
            for dx in (-0.095, 0.095):
                for dy in (-0.074, 0.074):
                    rivet(x + dx, y + dy, 1.18, 0.046)
    for i in range(10):
        board("Toe plate tread cleat", (-1.37 + i * 0.30, -0.958, 0.86), (0.064, 0.044, 0.31), brass, 0.018)
    for x in (-1.65, 1.65):
        for y in (-0.65, 0.64):
            round_stock("Guide shoe roller", (x - 0.10, y, -1.09), (x + 0.10, y, -1.09), 0.16, iron_light, 16)
    detail = False


def gantry():
    global detail
    for x in (9.04, 12.96):
        board("Guide T-web", (x, 17.4, -5.66), (0.16, 35.0, 0.30), iron)
        board("Polished guide face", (x, 17.4, -5.45), (0.33, 35.0, 0.10), iron_light, 0.018)
        for y in (1.6, 6.1, 10.6, 15.1, 19.6, 24.1, 28.6, 33.1):
            board("Stone tie plate", (x, y, -5.88), (0.55, 0.58, 0.18), iron)
            timber("Backstay to rock", (x, y, -5.95), (x + 10, y + 0.41, -17.8), 0.14, 0.18, iron)
    board("Riveted headstock", (11, 34.10, -5.55), (5.0, 0.58, 0.73), iron, 0.075)
    round_stock("Hoist drum", (10.3, 34.5, -5.05), (11.7, 34.5, -5.05), 0.45, iron_light, 24)
    for x in (10.27, 11.73):
        round_stock("Drum flange", (x - 0.08, 34.5, -5.05), (x + 0.08, 34.5, -5.05), 0.56, oxblood, 24)
    for y, x, width in ((0.42, 4.8, 17.4), (16.3, 13.0, 12.7), (26.12, 14.0, 8.8)):
        deck(y, x, width)
    detail = True
    for x in (9.04, 12.96):
        for y in (1.6, 6.1, 10.6, 15.1, 19.6, 24.1, 28.6, 33.1):
            for dx in (-0.17, 0.17):
                rivet(x + dx, y + 0.18, -5.75, 0.07)
                rivet(x + dx, y - 0.18, -5.75, 0.07)
    for i in range(13):
        round_stock("Wound hoist rope", (10.42 + i * 0.095, 34.5, -5.05),
                     (10.476 + i * 0.095, 34.5, -5.05), 0.465, woods[0], 20)
    detail = False


def deck(y, x, width):
    global detail
    z = -5.75 if y < 1 else -7.12
    depth = 3.15 if y < 1 else 2.87
    planks(x, y, z, width, depth, 10)
    for side in (-1, 1):
        board("Hewn deck stringer", (x, y - 0.31, z + side * 1.23), (width, 0.45, 0.30), woods[0])
    count = max(3, round(width / 2.3))
    for i in range(count):
        at = x - width * 0.44 + width * 0.88 * i / (count - 1)
        timber("Knee brace", (at, y - 0.31, z + 1.29), (at + 0.58, y - 3.1, z - 1.05), 0.24, 0.20, woods[0])
        if y < 1:
            for row in (-1.04, 1.04):
                round_stock("Tidal footing pile", (at, -2.5, z + row), (at, y - 0.10, z + row),
                            0.16, woods[0], 10, 0.13)
            if i % 2 == 0:
                timber("Tidal footing cross brace", (at, -1.15, z - 1.04), (at, y - 0.36, z + 1.04),
                       0.12, 0.12, iron)
        else:
            timber("Rock anchor", (at, y - 0.32, z - 1.12), (at + 7.3, y - 0.88, z - 11.1), 0.24, 0.25, iron)
            # Leave a gap in the seaward rail at the cage.
            if abs(at - 11) > 2.0:
                board("Walkway newel", (at, y + 0.53, z + 1.34), (0.16, 1.18, 0.16), woods[0])
    if y > 1:
        for start, end in ((x - width / 2, 8.85), (13.17, x + width / 2)):
            if start < end:
                for rise in (0.52, 1.0):
                    timber("Sea rail", (start, y + rise, z + 1.33), (end, y + rise, z + 1.33), 0.14, 0.14, woods[1])
    detail = True
    for i in range(count):
        at = x - width * 0.44 + width * 0.88 * i / (count - 1)
        for off in (-0.08, 0.08):
            rivet(at + off, y - 0.30, z + 1.405, 0.053)
    detail = False


def workshop():
    global detail
    x, z = 3.1, -8.0
    board("Tarred sill", (x, 0.29, z), (12.7, 0.47, 5.7), woods[0], 0.08)
    board("Workshop walls", (x, 2.20, z), (12.0, 3.88, 5.05), woods[2], 0.09)
    for i in range(27):
        at = x - 5.78 + i * 0.444
        board("Salt-worn facade board", (at, 2.21, -5.44), (0.425, 3.85 + RNG.uniform(-0.05, 0.05), 0.15),
              RNG.choice(woods), 0.028)
    for at in (-2.81, 8.93):
        for i in range(11):
            board("Side cladding", (at, 2.22, z - 2.36 + i * 0.47), (0.15, 3.85, 0.446),
                  woods[i % len(woods)], 0.025)
    roof_pitch = 0.31
    for side in (-1, 1):
        roof = board("Seamed oxide roof", (x, 4.65, z + 1.51 * side), (13.15, 0.20, 3.34), oxblood, 0.055)
        roof.rotation_euler.x = side * roof_pitch
        timber("Rolled eave", (x - 6.55, 4.21, z + 3.07 * side), (x + 6.55, 4.21, z + 3.07 * side),
               0.15, 0.16, iron)
    round_stock("Ridge cap", (x - 6.58, 5.19, z), (x + 6.58, 5.19, z), 0.16, oxblood, 10)
    round_stock("Stove flue", (-0.90, 4.72, -8.87), (-0.90, 6.7, -8.87), 0.23, iron, 16)
    round_stock("Flue rain cap", (-0.90, 6.64, -8.87), (-0.90, 6.82, -8.87), 0.39, iron, 16, 0.19)
    for at in (-0.8, 4.8, 7.2):
        window(at, 2.65, -5.30)
    board("Workshop double door", (1.87, 1.68, -5.28), (2.18, 2.77, 0.21), teal, 0.055)
    for at in (0.76, 1.87, 2.98):
        board("Door framing", (at, 1.70, -5.14), (0.12, 2.86, 0.17), woods[0])
    for y in (0.75, 2.54):
        board("Strap hinges", (1.87, y, -5.10), (2.1, 0.12, 0.08), iron)
    round_stock("Door handle", (2.09, 1.57, -5.09), (2.09, 1.57, -4.95), 0.10, brass, 12)
    board("Painted workshop sign", (1.87, 3.67, -5.20), (3.64, 0.48, 0.15), teal, 0.075)
    detail = True
    for i in range(22):
        at = x - 6.27 + i * 0.59
        for side in (-1, 1):
            timber("Standing seam", (at, 5.20, z), (at, 4.27, z + 3.05 * side), 0.055, 0.087, roof_seam, 0.012)
    for i in range(28):
        at = x - 5.82 + i * 0.433
        for y in (0.57, 4.01):
            rivet(at, y, -5.36, 0.031)
        if i % 3 == 0:
            board("Bleached board edge", (at, 1.52 + RNG.random() * 1.45, -5.354),
                  (0.025, 0.32 + RNG.random() * 0.65, 0.012), woods[3], 0.004)
    detail = False


def window(x, y, z):
    board("Recessed window liner", (x, y, z), (1.88, 1.61, 0.21), iron, 0.07)
    for ix in (-1, 1):
        for iy in (-1, 1):
            tone = honey if ix * iy > 0 else apricot
            board("Warm glass", (x + 0.386 * ix, y + 0.304 * iy, z + 0.12), (0.72, 0.55, 0.07), tone, 0.045)
    for dx in (-0.83, 0, 0.83):
        board("Wood glazing bar", (x + dx, y, z + 0.19), (0.11, 1.47, 0.125), woods[0], 0.022)
    for dy in (-0.71, 0, 0.71):
        board("Sawn lintel", (x, y + dy, z + 0.19), (1.84, 0.12, 0.14), woods[1], 0.025)
    board("Deep weather sill", (x, y - 0.80, z + 0.16), (2.07, 0.18, 0.51), woods[0], 0.045)


def export_game():
    GAME.mkdir(parents=True, exist_ok=True)
    for prefab, collections in GROUPS.items():
        copies = []
        for collection, name in zip(collections, ("Structure", "CloseDetail")):
            bpy.ops.object.select_all(action="DESELECT")
            selected = []
            for obj in collection.objects:
                new = obj.copy()
                new.data = obj.data.copy()
                bpy.context.scene.collection.objects.link(new)
                new.select_set(True)
                selected.append(new)
            if not selected:
                continue
            bpy.context.view_layer.objects.active = selected[0]
            bpy.ops.object.convert(target="MESH")
            bpy.ops.object.join()
            merged = bpy.context.object
            merged.name = name
            # Keep the placement origin at the authoring datum, including cage.
            bpy.context.scene.cursor.location = (0, 0, 0)
            bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
            copies.append(merged)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in copies:
            obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(GAME / f"{prefab}.glb"), export_format="GLB",
                                  use_selection=True, export_yup=True, export_materials="EXPORT")
        for obj in copies:
            bpy.data.objects.remove(obj, do_unlink=True)


if __name__ == "__main__":
    options = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    GROUPS = {}
    if "--export-only" in options:
        bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
        for kit in ("lift_cage", "lift_walkways", "workshop"):
            GROUPS[kit] = tuple(bpy.data.collections[f"{kit}_{name}"] for name in ("structure", "detail"))
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        woods = [material("Tarred cedar", "49382e"), material("Oiled larch", "976f4e"),
                 material("Silvered cedar", "786455"), material("Bleached grain", "b49775")]
        iron = material("Blue-grey painted steel", "334449", 0.55, 0.28)
        iron_light = material("Steel edges and rivets", "677879", 0.51, 0.42)
        oxblood = material("Oxide red", "985242", 0.70, 0.18)
        roof_seam = material("Oxide seam", "6f403b", 0.67, 0.18)
        brass = material("Muted brass", "b99759", 0.48, 0.25)
        teal = material("Sea-green joinery", "446761")
        honey = material("Honey glass", "ffbd6d", 0.48, 0, 1.35)
        apricot = material("Apricot glass", "ed9951", 0.52, 0, 0.92)
        for kit, build in (("lift_cage", lift_cage), ("lift_walkways", gantry), ("workshop", workshop)):
            collections = [bpy.data.collections.new(f"{kit}_{name}") for name in ("structure", "detail")]
            for collection in collections:
                bpy.context.scene.collection.children.link(collection)
            GROUPS[kit] = collections
            detail = False
            build()
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE), compress=True)
    export_game()
