"""Low-poly first-person detective model. Godot poses the separate garment joints."""
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_office_environment import add_box, batch_collection, godot_to_blender, material_color

ROOT = Path(__file__).resolve().parents[2]


def group(name):
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    bpy.context.view_layer.active_layer_collection = bpy.context.view_layer.layer_collection.children[name]
    return collection


def loft(name, sections, material):
    vertices = []
    octagon = [(-.72,-1),(.72,-1),(1,-.60),(1,.60),(.72,1),(-.72,1),(-1,.60),(-1,-.60)]
    faces = [tuple(reversed(range(8)))]
    for i,(x,y,z,w,d) in enumerate(sections):
        vertices.extend(godot_to_blender(x+a*w/2,y,z+b*d/2) for a,b in octagon)
        if i:
            row = i*8
            for j in range(8):
                k = (j+1)%8
                faces.append((row-8+j,row+j,row+k,row-8+k))
    faces.append(tuple(range(len(vertices)-8,len(vertices))))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    mesh.validate()
    mesh.update()
    mesh.materials.append(material)
    part=bpy.data.objects.new(name,mesh)
    bpy.context.view_layer.active_layer_collection.collection.objects.link(part)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    coat=material_color("Tobacco wool",(.135,.075,.04),.92)
    fold=material_color("Piped seam",(.057,.033,.024),.89)
    pants=material_color("Charcoal tweed",(.048,.055,.052),.93)
    shoes=material_color("Oiled brown leather",(.085,.048,.028),.38)
    soles=material_color("Stacked heel",(.024,.020,.017),.68)
    shirt=material_color("Cotton cuff",(.58,.52,.43),.95)
    skin=material_color("Warm skin",(.47,.28,.19),.66)

    group("Overcoat")
    loft("Coat shell",[(0,.75,.155,.40,.30),(0,.85,.127,.47,.32),
        (0,1.05,.134,.39,.30),(0,1.31,.177,.44,.28),(0,1.44,.192,.42,.24)],coat)
    for y in (.88,1.03,1.18):
        add_box("Horn coat button",(.026,y,-.037),(.035,.034,.020),fold,.007)
    for side in (-1,1):
        detail=add_box("Coat welt",(side*.141,.965,-.030),(.12,.023,.013),fold,.004)
        detail.rotation_euler.y=side*.12

    group("Upper trousers")
    for side in (-1,1):
        x=side*.111
        loft("Trouser thigh",[(x,.47,.138,.145,.15),(x,.60,.157,.169,.177),
            (x,.79,.17,.193,.21),(x,.91,.17,.204,.21)],pants)

    group("Lower trousers")
    for side in (-1,1):
        x=side*.117
        loft("Trouser leg",[(x,.095,.17,.142,.141),(x,.16,.183,.126,.144),
            (x,.35,.186,.136,.151),(x,.54,.144,.159,.169)],pants)

    group("Boots")
    for side in (-1,1):
        x=side*.119
        add_box("Boot sole",(x,.033,.101),(.142,.034,.266),soles,.013,yaw=side*-6)
        add_box("Rounded boot vamp",(x,.076,.082),(.135,.080,.231),shoes,.036,yaw=side*-6)
        add_box("Boot throat",(x,.117,.157),(.117,.101,.126),shoes,.030)

    group("Reach arm")
    add_box("Tapered sleeve",(.0,0.002,.10),(.109,.109,.30),coat,.045)
    add_box("Worn elbow seam",(0,.0,.205),(.110,.105,.017),fold,.020)
    add_box("Cotton cuff",(0,.0,-.054),(.085,.083,.071),shirt,.019)
    add_box("Palm",(0.004,-.003,-.112),(.081,.045,.105),skin,.021)
    for index in range(4):
        x=-.029+index*.018
        l=[.050,.072,.061,.046][index]
        add_box("Curled finger",(x,-.013,-.149-l*.27),(.017,.028,l),skin,.007)
        add_box("Folded fingertip",(x,-.033,-.151-l*.47),(.017,.033,.024),skin,.007)
    thumb=add_box("Thumb",(.050,-.008,-.104),(.027,.026,.064),skin,.009)
    thumb.rotation_euler.z=.31

    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"assets/blender/detective_body.blend"))
    for collection in bpy.context.scene.collection.children:
        batch_collection(collection)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/"assets/models/detective_body.glb"),export_format="GLB")


if __name__=="__main__":
    main()
