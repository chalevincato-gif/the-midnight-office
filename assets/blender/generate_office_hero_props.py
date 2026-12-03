import bpy
import os
from mathutils import Vector

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)

materials = {}
def mat(name, color, roughness=0.5, metallic=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1.0)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (*color, 1.0)
    bsdf.inputs['Roughness'].default_value = roughness
    bsdf.inputs['Metallic'].default_value = metallic
    materials[name] = m
    return m

walnut = mat('Walnut', (0.16, 0.055, 0.025), 0.32)
walnut_light = mat('Walnut Edge', (0.30, 0.11, 0.045), 0.38)
leather = mat('Worn Leather', (0.16, 0.045, 0.035), 0.72)
fabric = mat('Charcoal Fabric', (0.12, 0.11, 0.11), 0.92)
brass = mat('Aged Brass', (0.42, 0.22, 0.065), 0.28, 0.55)
metal = mat('Brushed Metal', (0.22, 0.24, 0.25), 0.4, 0.5)
paper = mat('Aged Paper', (0.66, 0.53, 0.34), 0.82)
blue = mat('Monitor Glass', (0.035, 0.13, 0.19), 0.18, 0.1)


def cube(name, loc, scale, material, bevel=0.06):
    bpy.ops.mesh.primitive_cube_add(location=(loc[0], loc[2], loc[1]))
    o = bpy.context.object
    o.name = name
    o.scale = (scale[0]/2, scale[1]/2, scale[2]/2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if material:
        o.data.materials.append(material)
    if bevel:
        mod = o.modifiers.new('Soft edges', 'BEVEL')
        mod.width = bevel
        mod.segments = 3
    return o


def cyl(name, loc, radius, depth, material):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=radius, depth=depth, location=(loc[0], loc[2], loc[1]))
    o = bpy.context.object
    o.name = name
    if material:
        o.data.materials.append(material)
    bevel = o.modifiers.new('Soft edges', 'BEVEL')
    bevel.width = 0.025
    bevel.segments = 2
    return o

# Desk and chair, centered at origin. The Godot scene places the pack at (-3.8, 0, -2.9).
cube('hero_desk_top', (0, 1.05, 0), (3.8, 0.22, 1.55), walnut_light, 0.12)
cube('hero_desk_front', (0, 0.68, -0.67), (3.5, 0.62, 0.15), walnut, 0.04)
for x in (-1.35, 0, 1.35):
    cube('hero_desk_drawer', (x, 0.9, -0.78), (0.72, 0.3, 0.08), walnut_light, 0.025)
    cyl('hero_drawer_pull', (x, 0.9, -0.84), 0.035, 0.22, brass).rotation_euler[0] = 1.5708
for x in (-1.55, 1.55):
    cube('hero_desk_pedestal', (x, 0.5, 0), (0.45, 0.9, 1.2), walnut, 0.08)
cube('hero_desk_blotter', (0, 1.18, 0.05), (2.2, 0.025, 0.72), leather, 0.025)
# Chair
cube('hero_chair_seat', (0, 0.72, 1.25), (1.2, 0.18, 1.0), leather, 0.1)
cube('hero_chair_back', (0, 1.42, 1.65), (1.15, 1.28, 0.18), leather, 0.1)
cyl('hero_chair_post', (0, 0.38, 1.25), 0.09, 0.65, metal)
for x in (-0.35, 0.35):
    for z in (0.95, 1.55):
        cyl('hero_chair_leg', (x, 0.12, z), 0.045, 0.8, metal).rotation_euler[1] = 1.5708

# Sofa and coffee table, centered at origin. Godot places at (3.7, 0, 3.1).
cube('hero_sofa_base', (0, 0.58, 0), (4.0, 0.8, 1.35), leather, 0.18)
cube('hero_sofa_back', (0, 1.28, -0.52), (3.8, 1.0, 0.25), leather, 0.13)
for x in (-1.85, 1.85):
    cube('hero_sofa_arm', (x, 0.95, 0), (0.25, 1.0, 1.35), leather, 0.12)
for x in (-0.95, 0.0, 0.95):
    cube('hero_sofa_cushion', (x, 0.92, 0.05), (0.95, 0.18, 1.0), fabric, 0.12)
# Table centered at origin, Godot places at (3.7, 0, 1.7).
cube('hero_coffee_top', (0, 0.75, 0), (2.2, 0.16, 1.15), walnut_light, 0.09)
for x in (-0.8, 0.8):
    for z in (-0.38, 0.38):
        cube('hero_coffee_leg', (x, 0.38, z), (0.12, 0.65, 0.12), brass, 0.03)
cube('hero_coffee_book', (-0.3, 0.87, 0), (0.55, 0.04, 0.35), paper, 0.025)

# Bookcase, centered at origin, Godot places at (-5.7, 0, 1.7).
cube('hero_bookcase_back', (0, 2.0, 0), (0.85, 3.7, 0.18), walnut, 0.05)
for y in (0.2, 1.15, 2.1, 3.05):
    cube('hero_bookcase_shelf', (0, y, 0), (1.0, 0.1, 0.75), walnut_light, 0.03)
for row, y in enumerate((0.65, 1.6, 2.55)):
    for i in range(7):
        colors = [materials['Leather'] if 'Leather' in materials else leather, paper, blue, brass]
        book = cube('hero_book', (0, y, -0.25 + i * 0.08), (0.62, 0.5, 0.06), colors[i % 4], 0.02)

# Filing cabinet, centered at origin, Godot places at (4.4, 0, -0.7).
cube('hero_filing_body', (0, 1.0, 0), (1.3, 2.0, 0.9), walnut, 0.09)
for y in (0.45, 1.05, 1.65):
    cube('hero_filing_drawer', (0, y, -0.48), (1.05, 0.42, 0.06), metal, 0.04)
    cube('hero_filing_handle', (0, y, -0.54), (0.42, 0.05, 0.05), brass, 0.02)

# Select every mesh and export as one reusable GLB pack.
bpy.ops.object.select_all(action='SELECT')
for o in bpy.context.selected_objects:
    o.select_set(True)
path = os.path.abspath('assets/models/office_hero_props.glb')
bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True)
