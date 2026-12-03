"""Assemble the surveillance bay from the cozy-office source and CC0 props."""
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_desk_art as art
from generate_office_environment import (
    add_box, add_cylinder, batch_collection, godot_to_blender, lathe, line,
    material_color, material_from_image, quad,
)

ROOT = Path(__file__).resolve().parents[2]
LIBRARY = ROOT / ".godot/cctv_art_sources"
art.LIBRARY = LIBRARY
TOP = .812
ATLAS = {
    "title": (0,0,1008,148), "register": (0,168,480,398), "map": (496,168,512,398),
    "patch": (0,584,320,127), "copy": (340,584,320,127), "service": (680,584,328,127),
    "review": (0,729,320,123), "tape": (340,729,320,123), "mix": (680,729,328,123),
    "keys": (0,872,1008,128),
}
SCREENS = {
    "Television_01": ((-.25715,.12634),(.11414,.40424),(.16821,.19237)),
    "television_02": ((-.16011,.15645),(.14020,.37742),(.09007,.12191)),
}


def put_print(name,tile,center,right,up,m):
    item=quad(name,center,right,up,m["prints"])
    x,y,w,h=ATLAS[tile]
    for loop in item.data.uv_layers.active.data:
        u,v=loop.uv
        loop.uv=((x+2+u*(w-4))/1024,1-(y+2+(1-v)*(h-4))/1024)
    return item


def on_paper(name,tile,x,y,z,w,d,m):
    return put_print(name,tile,(x,y,z),(w,0,0),(0,0,-d),m)


def screen_mesh(body, collection, index, bounds, material):
    mesh=body.data
    # The scan surfaces are disconnected parts inside each vendor mesh.
    def on_glass(v):
        point=(v.co.x,v.co.z,-v.co.y)
        return all(low-.0003 <= value <= high+.0003 for value,(low,high) in zip(point,bounds))

    polys=[p for p in mesh.polygons if all(on_glass(mesh.vertices[i]) for i in p.vertices)]
    if len(polys)<80:
        raise ValueError(f"Unable to isolate CRT {index}: {len(polys)} faces")
    old_ids=sorted({i for p in polys for i in p.vertices})
    remap={i:j for j,i in enumerate(old_ids)}
    cx=sum(bounds[0])*.5
    cy=sum(bounds[1])*.5
    cz=bounds[2][1]
    pivot=godot_to_blender(cx,cy,cz)
    positions=[mesh.vertices[i].co-pivot for i in old_ids]
    pixels=bpy.data.meshes.new(f"Curved raster {index:02}")
    pixels.from_pydata(positions,[],[tuple(remap[i] for i in p.vertices) for p in polys])
    pixels.materials.append(material)
    layer=pixels.uv_layers.new(name="Raster UV")
    width=bounds[0][1]-bounds[0][0]
    height=bounds[1][1]-bounds[1][0]
    for face in pixels.polygons:
        face.use_smooth=True
        for loop in face.loop_indices:
            point=positions[pixels.loops[loop].vertex_index]
            layer.data[loop].uv=(.5+point.x/width,.5+point.z/height)
    display=bpy.data.objects.new(f"FeedScreen{index}",pixels)
    collection.objects.link(display)
    display.matrix_world=body.matrix_world @ Matrix.Translation(pivot)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[p.index] for p in polys], context='FACES_ONLY')
    bm.to_mesh(mesh)
    bm.free()


def monitor(name,index,at,scale,yaw,skins,glass,m):
    body=art.import_prop(name,skins,at,art.turn(yaw,scale=(scale,scale,scale)))[0]
    bpy.context.view_layer.update()
    screen_mesh(body,glass,index,SCREENS[name],m["screen"])
    x,y,z=at
    art.focus(skins)
    add_box("Monitor isolation pads",(x,y-.009,z),(.34,.018,.26),m["rubber"],.008,yaw=yaw)
    if y>TOP+.03:
        add_box("CRT equipment riser",(x,(TOP+y)/2-.006,z),(.46,y-TOP-.012,.34),m["steel"],.012,yaw=yaw)
        for side in (-1,1):
            add_box("Riser front screw",(x+side*.176,TOP+.024,z+.169),(.018,.012,.008),m["brass"],.002)


def resize_console(desk,m):
    for obj in list(desk.objects):
        n=obj.name
        if n.startswith(("CCTV monitor plinth","CCTV CRT","CCTV raster","CCTV power indicator")):
            bpy.data.objects.remove(obj,do_unlink=True)
            continue
        if n.startswith("Surveillance console top"):
            obj.scale.x *= 1.34
            obj.scale.y *= 1.18
            art.move(obj,x=-.035,y=.014,z=.047)
            art.wood_grain(obj,m["wood"])
        elif n.startswith(("Console pedestal","Console drawer","Console bail pull")):
            art.move(obj,x=-.29 if obj.location.x<7.06 else .43)
            if n.startswith("Console bail"):
                art.shade(obj,m["brass"])
            else:
                art.wood_grain(obj,m["wood"],n.startswith("Console pedestal"))
        elif n.startswith("Console stretcher"):
            obj.scale.x *= 1.30
            art.wood_grain(obj,m["wood"])
        else:
            art.move(obj,x=.41,y=.014,z=.12)
            art.shade(obj,m["steel"] if n.startswith("CCTV control deck") else m["key"])
    art.focus(desk)
    add_box("Walnut console front molding",(7.03,.747,-2.459),(2.80,.078,.057),m["trim"],.012)
    add_box("Recessed equipment bay",(7.03,.551,-3.109),(1.77,.548,.066),m["steel"],.013)
    for x in (5.90,8.35):
        add_box("Brushed foot",(x,.051,-2.79),(.358,.075,.52),m["steel"],.013)


def copy_keyset(source,desk,m):
    basis=Matrix.Translation(godot_to_blender(6.79,TOP-.801,-2.494))
    basis= basis @ Matrix.Rotation(math.pi*.5,4,'Z') @ Matrix.Translation(-godot_to_blender(-3.38,0,-1.914))
    for original in list(source.objects):
        if original.name.startswith(("Desk keyboard","Keyboard key cap")):
            clone=original.copy()
            clone.data=original.data.copy()
            desk.objects.link(clone)
            clone.matrix_world=basis @ original.matrix_world
            art.shade(clone,m["key"] if clone.name.startswith("Keyboard key cap") else m["housing"])
    original=next(obj for obj in source.objects if obj.name.startswith("Desk mouse"))
    clone=original.copy()
    clone.data=original.data.copy()
    desk.objects.link(clone)
    clone.location=godot_to_blender(7.116,TOP+.023,-2.472)
    clone.rotation_euler.z=math.pi*.5
    art.shade(clone,m["housing"])
    line("Mouse lead",[(7.116,TOP+.022,-2.519),(7.102,TOP+.012,-2.568),
         (7.099,TOP+.014,-2.66),(7.007,TOP+.012,-2.79)],.0025,m["rubber"])


def overhead(storage,m):
    art.focus(storage)
    for index in range(6):
        x=5.87+index*.48
        add_box("Pressed wall liner",(x,1.72,-3.245),(.468,1.062,.066),m["panel_a" if index%2==0 else "panel_b"],.011)
    rail=add_box("Equipment ledge",(7.045,1.984,-3.048),(2.92,.058,.430),m["wood"],.012)
    art.wood_grain(rail,m["wood"])
    for x in (5.80,7.06,8.35):
        add_box("Wall bracket",(x,1.877,-3.209),(.034,.204,.048),m["steel"],.005)
        line("Equipment shelf bracket",[(x,1.79,-3.194),(x,1.951,-2.911)],.017,m["steel"])
    add_box("Inset shelf light",(6.38,1.944,-3.105),(.62,.022,.052),m["lamp"],.007)
    add_box("North cable tray",(7.035,1.603,-3.181),(2.76,.055,.059),m["rubber"],.008)
    for x in (5.89,6.34,6.76,7.17,7.60,8.02,8.39):
        add_box("Coax clip",(x,1.603,-3.147),(.018,.056,.023),m["steel"],.003)
    for x,height in [(6.24,1.175),(6.94,1.196),(7.68,1.306)]:
        line("Bundled coax",[(x,1.602,-3.161),(x-.039,1.544,-3.156),(x-.054,height+.08,-3.121),
              (x-.021,height+.005,-3.069),(x+.037,height,-3.043)],.006,m["rubber"])
    sign=add_box("Office identification enamel",(7.065,1.748,-3.185),(.99,.174,.037),m["steel"],.012)
    put_print("Surveillance designation","title",(7.065,1.747,-3.165),(.968,0,0),(0,.142,0),m)
    for x,y in [(6.607,1.748),(7.523,1.748)]:
        add_box("Sign rivet",(x,y,-3.159),(.014,.014,.008),m["brass"],.004)
    put_print("Live camera assignment","map",(5.908,1.457,-3.201),(.300,0,0),(0,.237,0),m)
    for x,y in [(5.79,1.552),(6.025,1.552)]:
        add_box("Map push pin",(x,y,-3.198),(.012,.012,.009),m["brass"],.003)


def tape_case(center,dims,label,m):
    x,y,z=center
    w,h,d=dims
    add_box("Ribbed tape case",(x,y,z),dims,m["housing"],.010)
    add_box("Tape case hinge",(x,y-h*.27,z+d*.5),(.84*w,.012,.009),m["steel"],.004)
    put_print("Tape spine",label,(x,y+h*.08,z+d*.5+.005),(.83*w,0,0),(0,.64*h,0),m)


def rack_finish(storage,m):
    art.focus(storage)
    for x,y,z,label in [
        (5.98,2.064,-3.022,"copy"),(6.03,2.121,-3.061,"tape"),(6.57,2.064,-3.04,"review"),
        (7.53,2.091,-3.028,"patch"),(8.091,2.064,-3.035,"mix"),
    ]:
        tape_case((x,y,z),(.34,.087,.19),label,m)
    tape_case((8.985,.59,-2.85),(.436,.16,.356),"service",m)
    tape_case((9.00,1.02,-2.85),(.436,.133,.352),"copy",m)
    tape_case((8.981,1.532,-2.852),(.45,.161,.362),"review",m)
    tape_case((8.981,1.699,-2.879),(.411,.085,.279),"tape",m)
    for z,y in [(-2.77,.171),(-2.77,.24)]:
        points=[(9.00+.124*math.cos(i*math.tau/20),y+.017*i/20,z+.064*math.sin(i*math.tau/20)) for i in range(25)]
        line("Coiled spare coax",points,.009,m["rubber"])

def desktop(desk,source,m):
    art.focus(desk)
    copy_keyset(source, desk, m)
    add_box("Rubber mouse mat",(7.116,TOP+.002,-2.47),(.146,.008,.145),m["rubber"],.009)
    put_print("Transport engraving","keys",(7.481,.853,-2.554),(.514,0,0),(0,0,-.061),m)
    for i in range(3):
        x=7.244+.084*i
        add_cylinder("Analog input indicator",(x,.865,-2.566),.0074,.008,m["lamp"] if i==1 else m["green"],16)
    add_box("Clothbound review notebook",(6.007,TOP+.015,-2.539),(.213,.029,.173),m["cloth"],.007,yaw=-4)
    add_box("Cut paper edges",(6.007,TOP+.031,-2.539),(.197,.007,.151),m["paper"],.003,yaw=-4)
    on_paper("Annotated surveillance notes","register",6.011,TOP+.036,-2.535,.188,.151,m)
    on_paper("Secondary clipped copy","map",6.22,TOP+.004,-2.495,.174,.137,m)
    line("Pencil clip",[(6.166,.818,-2.475),(6.158,.818,-2.544),(6.161,.818,-2.624)],.0041,m["brass"])
    add_box("Coded small file folder",(8.121,TOP+.009,-2.543),(.200,.016,.146),m["paper"],.003,yaw=-12)
    on_paper("Folder file tab","copy",8.125,TOP+.019,-2.530,.159,.061,m)
    for x,z in [(5.92,-2.627),(6.018,-2.601),(8.030,-2.541)]:
        line("Wire clip",[(x,.838,z),(x+.015,.838,z-.003),(x+.017,.838,z+.005),(x+.002,.838,z+.011),
             (x,.838,z+.006),(x+.011,.838,z+.003)],.0012,m["brass"])


def headset(storage,m):
    art.focus(storage)
    x,y,z=8.697,1.307,-2.612
    band=[(x+.081*math.cos(i*math.pi/24),y+.107*math.sin(i*math.pi/24),z) for i in range(25)]
    line("Spring steel headset band",band,.0075,m["steel"])
    line("Headband leather lining",[(u,v-.009,w+.001) for u,v,w in band[3:-3]],.010,m["rubber"])
    for side in (-1,1):
        cup_x=x+side*.079
        line("Headphone adjustable fork",[(cup_x,y+.024,z),(cup_x,y-.049,z+.013)],.0053,m["brass"])
        add_box("Oval headphone shell",(cup_x,y-.055,z+.017),(.027,.088,.078),m["steel"],.012,yaw=side*10)
        add_box("Padded ear cushion",(cup_x-side*.012,y-.054,z+.021),(.026,.077,.067),m["rubber"],.011,yaw=side*10)
        for delta in (-.018,0,.018):
            add_box("Headset shell vent",(cup_x+side*.012,y-.050+delta,z+.024),(.006,.004,.031),m["rubber"],.001)
    line("Headphone lead",[(x+.074,y-.089,z+.018),(x+.071,1.079,z-.016),(x+.046,1.029,z-.087),
                            (x-.037,1.089,-2.754),(x-.188,1.07,-2.765)],.0035,m["rubber"])
    line("Headset hang hook",[(x-.015,y+.088,-2.763),(x-.015,y+.087,z),(x-.015,y+.108,z+.012)],.007,m["steel"])


def seated_chair(chair):
    source=next(obj for obj in chair.objects if obj.type=="MESH")
    transform=Matrix.Translation(godot_to_blender(7.06,.002,-1.448))
    transform=transform @ Matrix.Rotation(-math.pi/2,4,'Z') @ Matrix.Translation(-godot_to_blender(-2.743,.002,-1.805))
    source.matrix_world=transform @ source.matrix_world


def load_collections(file,names):
    with bpy.data.libraries.load(str(file),link=False) as (_,dst):
        dst.collections=names
    for item in dst.collections:
        bpy.context.scene.collection.children.link(item)
    return dst.collections


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    desk,source=load_collections(ROOT/"assets/blender/cozy_office.blend",["Surveillance console","Main desk"])
    chair,=load_collections(ROOT/"assets/blender/desk_art_pass_01.blend",["Tufted chair"])
    desk.name="Surveillance desk and equipment"
    chair.name="Review operator chair"
    screens=art.group("Curved monitor glass")
    skins=art.group("Textured CRT cabinets")
    storage=art.group("Surveillance storage")
    m={
        "wood":material_from_image("Dark walnut surveillance bench",art.image(ROOT/".godot/desk_art_sources/desk_mahogany.jpg"),.49),
        "trim":material_color("Oiled end grain",(.14,.071,.041),.5),
        "steel":material_color("Slate powder-coated steel",(.072,.087,.091),.46,.23),
        "housing":material_color("Bakelite and phenolic composite",(.13,.115,.087),.61,.09),
        "brass":material_color("Aged fasteners",(.24,.151,.074),.44,.72),
        "panel_a":material_color("Charcoal acoustic panel",(.073,.084,.081),.93),
        "panel_b":material_color("Slate acoustic panel",(.087,.102,.095),.94),
        "rubber":material_color("Black rubber and coax",(.029,.035,.033),.83),
        "key":material_color("Aged ivory controls",(.36,.342,.284),.68),
        "lamp":material_color("Warm lens and amber indicators",(.74,.45,.20),.50,.06,1.27),
        "green":material_color("Green indicators",(.13,.39,.245),.39,.04,.57),
        "screen":material_color("Standby CRT phosphor",(.044,.095,.081),.36,.02,.35),
        "cloth":material_color("Olive book cloth",(.15,.177,.131),.91),
        "paper":material_color("Manila packet stock",(.57,.493,.325),.90),
        "prints":material_from_image("CCTV documents and decals",art.image(LIBRARY/"cctv_bay_prints.jpg"),.87),
    }
    bpy.context.view_layer.update()
    resize_console(desk,m)
    desktop(desk,source,m)
    for obj in list(source.objects):
        bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.collections.remove(source)
    seated_chair(chair)
    monitor("television_02",1,(6.357,.882,-2.883),1.22,12,skins,screens,m)
    monitor("Television_01",2,(7.139,.875,-2.894),1.17,0,skins,screens,m)
    monitor("television_02",3,(7.865,1.009,-2.891),.98,-13,skins,screens,m)
    art.import_prop("vintage_radio_transceiver",desk,(8.301,TOP,-2.813),art.turn(-15,scale=(.72,.72,.72)))
    lamp=art.import_prop("industrial_pipe_lamp",desk,(5.892,TOP,-2.839),art.turn(18,scale=(.90,.90,.90)))
    for obj in lamp:
        if "_bulb" in obj.name:
            art.shade(obj,m["lamp"])
    art.import_prop("steel_frame_shelves_02",storage,(8.994,.004,-2.909),art.turn())
    overhead(storage,m)
    rack_finish(storage,m)
    headset(storage,m)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"assets/blender/cctv_art_pass_02.blend"))
    for collection in list(bpy.context.scene.collection.children):
        if collection != screens and len(collection.objects)>1:
            batch_collection(collection)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/"assets/models/cctv_art_pass_02.glb"),
                            export_format="GLB",export_animations=False)


if __name__=="__main__":
    main()
