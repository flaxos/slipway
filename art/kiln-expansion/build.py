"""Original Kiln Bay fittings. Run Blender in background with --python."""
import math
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/kiln-expansion"
OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

def paint(name, rgb):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    return mat

iron = paint("Soot iron", (.12, .19, .19))
brass = paint("Brass", (.56, .33, .11))
wood = paint("Weathered timber", (.30, .18, .13))
green = paint("Mint oil paint", (.29, .45, .40))
red = paint("Red oxide", (.39, .16, .12))

def block(name, pos, size, material, bevel=.04):
    # Inputs are Godot x, y, z. Blender glTF exports x, z, -y.
    x, y, z = pos
    w, h, length = size
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -z, y))
    obj = bpy.context.object
    obj.name = name
    obj.scale = (w, length, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    mod = obj.modifiers.new("Soft machined edges", "BEVEL")
    mod.width = bevel
    mod.segments = 2

def export(name):
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / f"{name}.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )
    for obj in bpy.context.selected_objects[:]:
        obj.select_set(False)

def select_group():
    for obj in bpy.data.objects:
        if not obj.get("exported"):
            obj.select_set(True)
            obj["exported"] = True

for x in [-0.82, 0.82]:
    block("Cheek plate", (x, 0, 0), (.17, 1.6, 1.05), iron)
    for y in [-.53, .56]:
        for z in [-.36, .36]:
            block("CloseDetail_Rivet", (x * 1.13, y, z), (.11, .12, .12), brass, .024)
for y in [-.54, .52]:
    block("Cross brace", (0, y, 0), (1.78, .15, .28), red)
for i in range(11):
    block("Drum collar", (0, 0, (i - 5) * .066), (1.15, .52, .055), brass, .022)
select_group()
export("crane-block")

for z in [-2.15, 2.15]:
    block("Cradle runner", (0, .12, z), (5.5, .24, .29), iron)
for i in range(13):
    block("Weathered plank", (0, .36, (i - 6) * .34), (5.1, .16, .322), wood, .03)
for x in [-2.45, 2.45]:
    for z in [-2, 2]:
        block("Bollard", (x, .70, z), (.27, .82, .27), brass, .09)
select_group()
export("rail-cradle")

for x in [-1.6, 1.6]:
    block("Rail upright", (x, .49, 0), (.21, 1, .22), iron)
for y in [.19, .8]:
    block("Pipe rail", (0, y, 0), (3.42, .15, .15), green, .05)
for i in range(10):
    block("CloseDetail_Tread", ((i - 4.5) * .34, .09, 0), (.326, .13, 1.1), wood, .028)
select_group()
export("barge-gangway")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name("kiln_fittings.blend")))
