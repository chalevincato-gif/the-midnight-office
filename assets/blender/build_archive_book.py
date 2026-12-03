"""Prepare the articulated archive book pieces with the library's scanned leather."""
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_desk_art as art
from generate_office_environment import add_box, material_color, material_from_image

ROOT = art.ROOT


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    leather = material_color("Stained leather binding", (.105,.046,.034), .65)
    nodes = leather.node_tree.nodes
    source = nodes.new("ShaderNodeTexImage")
    scanned = next((ROOT/"assets/models").glob("archive_art_pass_03*cover_nor_gl*jpg"))
    source.image = art.image(scanned, True)
    normal = nodes.new("ShaderNodeNormalMap")
    normal.inputs["Strength"].default_value = 0.18
    leather.node_tree.links.new(source.outputs["Color"], normal.inputs["Color"])
    leather.node_tree.links.new(normal.outputs["Normal"], nodes["Principled BSDF"].inputs["Normal"])
    paper = material_from_image("Cut edges of aged paper",art.image(ROOT/"assets/textures/archive_books/page_edges.jpg"),.92)
    cloth = material_color("Woven claret bookmark",(.36,.074,.055),.94)
    add_box("FrontBoard",(.125,0,0),(.268,.352,.010),leather,.0044)
    add_box("RearBoard",(.125,0,-.016),(.268,.352,.010),leather,.0044)
    add_box("Spine",(-.005,0,.003),(.027,.352,.044),leather,.010)
    for y in (-.129,-.081,.081,.129):
        add_box("Raised stitching rib",(-.009,y,.003),(.024,.010,.044),leather,.004)
    block = add_box("PaperBlock",(.129,0,0),(.233,.327,.030),paper,.0022)
    for polygon in block.data.polygons:
        for index in polygon.loop_indices:
            point = block.data.vertices[block.data.loops[index].vertex_index].co
            thickness = -point.y
            block.data.uv_layers.active.data[index].uv = (
                .5 + (point.x if abs(polygon.normal.x)<.6 else point.z),
                .5 + thickness/.031,
            )
    add_box("ClothMarker",(.056,-.173,.012),(.016,.079,.0024),cloth,.001)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"assets/blender/physical_archive_book.blend"))
    bpy.ops.export_scene.gltf(filepath=str(ROOT/"assets/models/physical_archive_book.glb"),export_format="GLB")


if __name__ == "__main__":
    main()
