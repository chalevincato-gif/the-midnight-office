"""Author the modular service lift, with doors that slide as separate objects."""
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "assets/expedition"
EDITABLE = ROOT / "assets/blender/expedition_sources"


def material(name, color, roughness=.7, metallic=0.0, emission=0.0):
    value = bpy.data.materials.new(name)
    value.diffuse_color = (*color, 1.0)
    value.use_nodes = True
    shader = value.node_tree.nodes["Principled BSDF"]
    for key, data in {"Base Color": (*color, 1), "Roughness": roughness, "Metallic": metallic,
                      "Emission Color": (*color, 1), "Emission Strength": emission}.items():
        shader.inputs[key].default_value = data
    return value


def box(name, point, size, surface, radius=.009, parent=None):
    x, y, z = point
    w, h, d = size
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -z, y))
    mesh = bpy.context.object
    mesh.name = name
    mesh.scale = (w, d, h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mesh.data.materials.append(surface)
    if radius:
        bevel = mesh.modifiers.new("Soft machining edges", "BEVEL")
        bevel.width = radius
        bevel.segments = 2
    if parent:
        mesh.parent = parent
    return mesh


def empty(name, point):
    x, y, z = point
    node = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(node)
    node.location = (x, -z, y)
    return node


def finish(name):
    OUTPUT.mkdir(exist_ok=True)
    EDITABLE.mkdir(exist_ok=True)
    (EDITABLE / ".gdignore").touch()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(EDITABLE / f"{name}.blend"))
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / f"{name}.glb"), export_format="GLB", export_apply=True)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    walnut = material("Ebonised walnut", (.068, .039, .023))
    enamel = material("Aged grey-green enamel", (.104, .135, .127), .72, .2)
    frame = material("Brushed gunmetal", (.14, .155, .149), .61, .68)
    brass = material("Tarnished brass", (.38, .235, .102), .59, .66)
    recess = material("Dark lift shaft", (.022, .023, .021), .94)
    amber = material("Lift indicator amber glass", (.94, .32, .078), .45, 0, .72)
    box("Car backing", (0, 1.18, .095), (1.24, 2.34, .08), recess)
    for side in (-1, 1):
        box("Walnut jamb", (side * .605, 1.162, .018), (.105, 2.324, .112), walnut, .016)
        box("Door guide", (side * .535, 1.097, -.047), (.042, 2.194, .035), frame)
        door = empty("LeftDoor" if side < 0 else "RightDoor", (side * .255, 0, 0))
        box("Panel", (0, 1.087, -.008), (.505, 2.154, .052), enamel, .014, door)
        box("Door seam", (-side * .237, 1.09, -.038), (.016, 2.113, .018), frame, .006, door)
        box("Kick plate", (0, .182, -.041), (.458, .23, .017), frame, .008, door)
        for index in range(4):
            box("Door louvers", (0, 1.824 + .045 * index, -.041), (.31, .014, .013), recess, .003, door)
    box("Walnut transom", (0, 2.242, .012), (1.315, .164, .114), walnut, .021)
    box("Service plate", (0, 2.262, -.058), (.63, .085, .023), brass, .012)
    box("Threshold", (0, .033, -.04), (1.14, .05, .214), frame, .007)
    box("Call station plate", (.755, 1.22, .003), (.134, .29, .029), brass, .014)
    box("Call button", (.755, 1.196, -.026), (.063, .063, .027), frame, .014)
    box("Call indicator", (.755, 1.307, -.026), (.038, .026, .014), amber, .007)
    finish("service_lift")


if __name__ == "__main__":
    build()
