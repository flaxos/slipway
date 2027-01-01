"""Build original MP-5 scenery: blender -b --python art/mega-polish/build_mp5_props.py."""

import math
from pathlib import Path
import random

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "game/assets/props"
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(51805)


def material(name, color, roughness=0.84, metal=0):
    value = bpy.data.materials.new(name)
    value.use_nodes = True
    bsdf = value.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    return value


oak = [
    material("Salt Oak", (0.32, 0.183, 0.088)),
    material("Honey Oak", (0.43, 0.252, 0.124)),
    material("Wet End Grain", (0.18, 0.095, 0.049)),
]
iron = material("Forged Iron", (0.09, 0.11, 0.12), 0.64, 0.42)
zinc = material("Cast Metal", (0.29, 0.36, 0.38), 0.55, 0.62)
brass = material("Weathered Brass", (0.52, 0.28, 0.082), 0.52, 0.55)
canvas = [
    material("Ivory Doped Linen", (0.68, 0.58, 0.41)),
    material("Warm Doped Linen", (0.61, 0.50, 0.34)),
    material("Oxblood Charter Stripe", (0.27, 0.053, 0.031)),
    material("Raised Hem", (0.41, 0.31, 0.19)),
]


def coords(point):
    x, y, z = point
    return (x, -z, y)


def mesh(name, vertices, faces, materials, indices=(), smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata([coords(p) for p in vertices], [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    for mat in materials:
        data.materials.append(mat)
    for index, polygon in enumerate(data.polygons):
        polygon.use_smooth = smooth
        if indices:
            polygon.material_index = indices[index]
    return obj


def box(name, center, size, mat, bevel=0.018, angle=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=coords(center))
    obj = bpy.context.object
    obj.name = name
    x, y, z = size
    obj.scale = (x, z, y)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = angle
    edge = obj.modifiers.new("Worn Edges", "BEVEL")
    edge.width = bevel
    edge.segments = 2
    bpy.ops.object.modifier_apply(modifier=edge.name)
    obj.data.materials.append(mat)
    return obj


def bolt(center, radius):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=radius, depth=radius * 0.45,
                                        location=coords(center))
    bpy.context.object.data.materials.append(iron)


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = next(iter(bpy.context.selected_objects))
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB")
    bpy.ops.object.delete(use_global=False)


def sleeper():
    for x in (-1.91, 1.91):
        box("Notched end bearer", (x, -0.034, 0), (0.57, 0.34, 1.24), oak[2], 0.047)
        box("Salt-dark tread edge", (x, 0.138, 0), (0.24, 0.052, 1.16), oak[0])
    for i in range(4):
        z = (i - 1.5) * 0.298
        box("Hand-sawn tread", (0, 0.096 + rng.uniform(-0.005, 0.005), z),
            (4.37 + rng.uniform(-0.04, 0.02), 0.126, 0.284), oak[i % 2], 0.026)
        for x in (-1.87, 1.87):
            bolt((x, 0.163, z), 0.027)
    box("Tidal riser", (0, -0.04, -0.49), (3.45, 0.29, 0.165), oak[2], 0.038)
    export("mp5_coastal_sleeper")


def painted_pine():
    # One vertex-painted surface keeps the grove to one instanced material.
    paint = material("Pine gouache", (1, 1, 1))
    bv = paint.node_tree.nodes.new("ShaderNodeVertexColor")
    bv.layer_name = "Gouache"
    paint.node_tree.links.new(bv.outputs["Color"], paint.node_tree.nodes["Principled BSDF"].inputs["Base Color"])

    def color_mesh(obj, colors):
        attr = obj.data.color_attributes.new(name="Gouache", type="FLOAT_COLOR", domain="POINT")
        for i, color in enumerate(colors):
            attr.data[i].color = (*color, 1.0)

    def branch(points, radii):
        vertices = []
        colors = []
        sides = 7
        for index, (center, radius) in enumerate(zip(points, radii)):
            axis = (Vector(points[min(index + 1, len(points) - 1)]) - Vector(points[max(0, index - 1)])).normalized()
            across = axis.cross(Vector((0, 0, 1))).normalized()
            other = axis.cross(across)
            for side in range(sides):
                angle = math.tau * side / sides
                vertices.append(Vector(center) + radius * (across * math.cos(angle) + other * math.sin(angle)))
                grain = rng.uniform(0.7, 1.28)
                colors.append(tuple(c * grain for c in (0.172, 0.088, 0.041)))
        faces = [(j * sides + i, j * sides + (i + 1) % sides,
                  (j + 1) * sides + (i + 1) % sides, (j + 1) * sides + i)
                 for j in range(len(points) - 1) for i in range(sides)]
        color_mesh(mesh("Salt-pruned branch", vertices, faces, [paint], smooth=True), colors)

    def spray(center, stretch, phase):
        # Irregular tapered lobes and hand-painted dark undersides.
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3)
        sphere = bpy.context.object
        vertices = []
        colors = []
        for vertex in sphere.data.vertices:
            x, z, y = vertex.co
            z = -z
            ripple = 1 + 0.11 * math.sin(9*x + 7*z + phase) + 0.08 * math.cos(13*z - 8*y)
            vertices.append((center[0] + x * stretch[0] * ripple,
                             center[1] + y * stretch[1] * ripple + x * 0.13,
                             center[2] + z * stretch[2] * ripple))
            light = max(0, min(1, 0.47 + y * 0.42 + x * 0.12 + rng.uniform(-0.075, 0.075)))
            deep = (0.038, 0.109, 0.069)
            tips = (0.23, 0.355, 0.113)
            colors.append(tuple(a + (b-a) * light for a, b in zip(deep, tips)))
        faces = [tuple(p.vertices) for p in sphere.data.polygons]
        bpy.data.objects.remove(sphere, do_unlink=True)
        color_mesh(mesh("Wind-combed pine spray", vertices, faces, [paint], smooth=True), colors)

    branch([(0, -1.6, 0), (-0.09, 0.5, 0), (0.18, 2.4, 0.10), (0.5, 4.18, 0.12)],
           [0.34, 0.25, 0.185, 0.063])
    for tip in [(-1.44, 3.05, 0.41), (1.48, 3.6, 0.23), (0.48, 3.28, -1.21),
                (0.10, 3.15, 1.25)]:
        branch([(0.15, 1.73, 0.04), (tip[0] * 0.53, tip[1] - 0.49, tip[2] * 0.43), tip],
               [0.126, 0.085, 0.036])
    for i, (x, y, z, width) in enumerate([
        (-1.47, 3.19, 0.54, 0.99), (-1.18, 3.62, -0.52, 1.19),
        (0.12, 3.86, -1.0, 1.39), (0.63, 4.32, -0.20, 1.30),
        (1.47, 3.74, 0.19, 1.09), (0.49, 3.55, 1.08, 1.17),
        (-0.61, 4.04, 0.37, 1.23), (1.56, 4.08, -0.54, 0.61),
        (-0.28, 3.30, 1.32, 0.78),
    ]):
        spray((x, y, z), (width, width * 0.45, width * 0.79), i)
    export("mp5_coastal_pine")


def envelope():
    ribs = 32
    sides = 48
    rings = 4 * (ribs + 1)
    vertices, faces, indices = [], [], []
    for ring in range(rings + 1):
        u = math.pi * ring / rings
        radius = max(0.002, math.sin(u) ** 0.86)
        hem = 0.38 if ring % 4 == 0 and ring not in (0, rings) else 0
        z = -155 * math.cos(u)
        for side in range(sides):
            angle = math.tau * side / sides
            ripple = 1 + 0.008 * math.cos(12 * angle)
            vertices.append(((22.8 * radius * ripple + hem) * math.cos(angle),
                             (22.1 * radius * ripple + hem) * math.sin(angle), z))
    for ring in range(rings):
        for side in range(sides):
            a = ring * sides + side
            b = ring * sides + (side + 1) % sides
            faces.append((a, b, b+sides, a+sides))
            if ring % 4 in (0, 3) and ring not in (0, rings-1):
                indices.append(3)
            elif side in (0, 1, 22, 23, 24, 25, 46, 47):
                indices.append(2)
            else:
                indices.append((side // 4) % 2)
    faces.extend([tuple(reversed(range(sides))), tuple(range(rings * sides, (rings + 1) * sides))])
    indices.extend([3, 3])
    mesh("Thirty-two frame silk envelope", vertices, faces, canvas, indices, smooth=True)
    export("mp5_sovereign_envelope")


def fins():
    # Lofted fabric profile around spars. The port assembly mirrors in-game.
    def fin(name, levels, horizontal=False):
        vertices, faces, indices = [], [], []
        section = [(0, 0), (0.14, 0.72), (0.39, 1), (0.75, 0.55), (1, 0),
                   (0.75, -0.55), (0.39, -1), (0.14, -0.72)]
        for height, leading, trailing, thickness in levels:
            for chord, camber in section:
                z = leading + (trailing - leading) * chord
                width = thickness * camber
                vertices.append((height, width, z) if horizontal else (width, height, z))
        count = len(section)
        for k in range(len(levels) - 1):
            for i in range(count):
                a, b = k * count + i, k * count + (i + 1) % count
                faces.append((a, b, b + count, a + count))
                indices.append(1 if i in (0, 3, 4, 7) else 0)
        faces.extend([tuple(reversed(range(count))), tuple(range(len(vertices)-count, len(vertices)))])
        indices.extend([1, 1])
        obj = mesh(name, vertices, faces, [canvas[2], canvas[3]], indices, smooth=True)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")

    fin("Swept dorsal stabilizer", [(9, 86, 142, 2.65), (20, 93, 147, 2.25),
                                    (30, 108, 145, 1.38), (35, 121, 141, 0.58),
                                    (36.1, 127, 137, 0.15)])
    fin("Swept outboard tailplane", [(10, 93, 142, 2.4), (18, 96, 146, 1.66),
                                     (25, 112, 146, 0.94), (28, 126, 142, 0.18)], True)
    export("mp5_sovereign_fins")


def cargo():
    for side in (-1, 1):
        for i in range(5):
            place = (i - 2) * 0.074
            box("Crate stave", (place, 0.155, side * 0.172), (0.071, 0.288, 0.025), oak[i % 2], 0.007)
            box("Crate stave", (side * 0.172, 0.155, place), (0.025, 0.288, 0.071), oak[(i+1) % 2], 0.007)
        for x in (-0.144, 0.144):
            box("End batten", (x, 0.16, side * 0.185), (0.047, 0.301, 0.026), oak[2], 0.008)
        for z in (-0.15, 0.15):
            box("Skid runner", (0, 0.03 if side < 0 else 0.299, z), (0.38, 0.044, 0.049), oak[2], 0.008)
    for i in range(5):
        box("Crate lid", ((i-2)*0.071, 0.282, 0), (0.068, 0.033, 0.346), oak[i % 2], 0.008)
    export("mp5_rack_crate")

    for j in range(3):
        for i in range(3):
            box("Stacked sawn board", ((i - 1) * 0.113, 0.031 + 0.044*j, 0),
                (0.105, 0.042, rng.uniform(0.33, 0.39)), oak[(i + j) % 2], 0.006, rng.uniform(-0.045, 0.045))
    for x in (-0.10, 0.10):
        box("Iron strapping", (x, 0.138, 0), (0.025, 0.012, 0.37), iron, 0.002)
    export("mp5_rack_planks")

    for name, mat in [("mp5_rack_ingots", zinc), ("mp5_rack_brass", brass)]:
        for x in (-0.104, 0.007, 0.118):
            box("Oak dunnage", (x, 0.022, 0), (0.069, 0.044, 0.34), oak[2], 0.007)
        for j, count in enumerate((3, 2)):
            for i in range(count):
                x = (i - 0.5 * (count-1)) * 0.108
                y = 0.041 + j * 0.079
                vertices = [(x + sx * width, y + height, sz * depth)
                            for height, width, depth in [(0, 0.047, 0.137), (0.076, 0.034, 0.119)]
                            for sx, sz in [(-1, -1), (1, -1), (1, 1), (-1, 1)]]
                mesh("Tapered cast bar", vertices, [(0,1,2,3), (7,6,5,4), (0,4,5,1), (1,5,6,2),
                                                   (2,6,7,3), (3,7,4,0)], [mat])
        export(name)


sleeper()
painted_pine()
envelope()
fins()
cargo()
