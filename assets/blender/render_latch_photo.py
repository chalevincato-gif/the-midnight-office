"""Render the CASE 001 client enclosure in Blender 5.2.4.

Usage: blender -b -t 4 --python assets/blender/render_latch_photo.py
"""
from mathutils import Vector
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def metal(name, color, roughness, metallic, grit=0.16):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if grit:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 214
        noise.inputs["Detail"].default_value = 3
        coords = nodes.new("ShaderNodeTexCoord")
        mat.node_tree.links.new(coords.outputs["Object"], noise.inputs["Vector"])
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = grit
        bump.inputs["Distance"].default_value = 0.004
        mat.node_tree.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        mat.node_tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return mat


def block(name, center, dimensions, bevel, material):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    mod = obj.modifiers.new("Machined edges", "BEVEL")
    mod.width = bevel
    mod.segments = 4
    normal = obj.modifiers.new("Stable flat faces", "WEIGHTED_NORMAL")
    normal.keep_sharp = True
    return obj


def aim(obj, point):
    obj.rotation_euler = (Vector(point) - obj.location).to_track_quat("-Z", "Y").to_euler()


door = metal("Workshop enamel", (0.16, 0.177, 0.149), 0.55, 0.22, 0.3)
plate = metal("Oiled steel", (0.19, 0.19, 0.135), 0.40, 0.69)
bolt = metal("Latch steel", (0.31, 0.299, 0.197), 0.43, 0.71)
dark = metal("Door seam", (0.032, 0.034, 0.027), 0.69, 0.23)
paint = metal("Pale inspection paint", (0.70, 0.54, 0.30), 0.77, 0, 0.09)
block("Dark cabinet behind split", (0, 0, -0.09), (9, 5, 0.10), 0.005, dark)
for side in (-1, 1):
    block("Enamel panel", (side * 1.509, 0, 0), (3.0, 3, 0.095), 0.009, door)
    block("Latch plate", (side * 0.41, 0, 0.067), (0.76, 0.51, 0.055), 0.036, plate)
    for y in (-0.151, 0.151):
        pos = (side * 0.664, y, 0.096)
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.037, depth=0.024, location=pos)
        bpy.context.object.name = "Slotted screw"
        bpy.context.object.data.materials.append(bolt)
        screw_slot = block("Screw slot", (pos[0], y, 0.109), (0.048, 0.006, 0.002), 0.001, dark)
        screw_slot.rotation_euler.z = 0.4 * side + y
block("Slide", (-0.02, 0, 0.109), (0.902, 0.193, 0.076), 0.024, bolt)
block("Keeper", (0.33, 0, 0.125), (0.15, 0.268, 0.105), 0.020, plate)
for x, z, width in [(-0.543, 0.098, 0.20), (-0.097, 0.149, 0.705), (0.326, 0.178, 0.146), (0.53, 0.098, 0.258)]:
    mark = block("Inspection stripe", (x, -0.012, z), (width, 0.018, 0.002), 0.001, paint)
    mark.rotation_euler.z = 0.015
block("Cabinet reinforcement", (0, 0.795, 0.028), (4.3, 0.11, 0.055), 0.016, plate)

bpy.ops.object.camera_add(location=(0.17, -0.34, 3.9))
camera = bpy.context.object
aim(camera, (0.01, 0.045, 0.07))
camera.rotation_euler.rotate_axis("Z", -0.065)
camera.data.lens = 40
scene.camera = camera
for name, position, size, power, color in [
    ("Client's off-camera flash", (-2.0, 0.9, 2.92), 1.25, 235, (1, 0.88, 0.70)),
    ("Hall bounce", (1.25, -0.7, 1.4), 2.0, 72, (0.78, 0.84, 1)),
]:
    bpy.ops.object.light_add(type="AREA", location=position)
    light = bpy.context.object
    light.name = name
    light.data.shape = "DISK"
    light.data.size = size
    light.data.energy = power
    light.data.color = color
    aim(light, (0, 0, 0))
scene.world = bpy.data.worlds.new("Workshop ambient")
scene.world.use_nodes = True
scene.world.node_tree.nodes.get("Background").inputs[0].default_value = (0.15, 0.16, 0.15, 1)
scene.world.node_tree.nodes.get("Background").inputs[1].default_value = 0.25
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 18
scene.cycles.use_denoising = True
scene.render.resolution_x = 760
scene.render.resolution_y = 410
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = str(Path(__file__).resolve().parents[1] / "textures" / "broken_display" / "client_latch.png")
bpy.ops.render.render(write_still=True)
