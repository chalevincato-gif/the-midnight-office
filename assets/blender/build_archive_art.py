"""Assemble the CASEWORK archive from CC0 furniture and the project's banker lamp."""
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_desk_art as art
from generate_office_environment import (
    add_box, add_cylinder, batch_collection, godot_to_blender, line,
    material_color, material_from_image, quad, select_only,
)
from make_archive_prints import TILES

ROOT = art.ROOT
LIBRARY = ROOT / ".godot/archive_art_sources"
DESK_LIBRARY = ROOT / ".godot/desk_art_sources"
RNG = random.Random(418)
SHELVES = (5.99, 7.29, 8.59)
FLOORS = (0.11, 0.39, 0.67, 0.96, 1.28, 1.66)
TABLE_TOP = 0.805


def prop(name, collection, at, turn, source=LIBRARY, **kwargs):
    art.LIBRARY = source
    return art.import_prop(name, collection, at, turn, **kwargs)


def measure(obj, matrix=Matrix.Identity(4)):
    points = [matrix @ Vector(point) for point in obj.bound_box]
    low = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    high = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    return low, high


def diffuse_map(material, image):
    shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].links[0].from_node.image = image


def decal(name, tile, center, right, up, material):
    obj = quad(name, center, right, up, material)
    x, y, w, h = TILES[tile]
    for point in obj.data.uv_layers.active.data:
        u, v = point.uv
        point.uv = ((x + 2 + u * (w-4)) / 1024, 1.0 - (y + 2 + (1-v)*(h-4)) / 1024)
    return obj


def tabletop(name, tile, at, width, depth, material, angle=0.0):
    a = math.radians(angle)
    return decal(name, tile, at, (-width*math.cos(a), 0, width*math.sin(a)),
                 (depth*math.sin(a), 0, depth*math.cos(a)), material)


def casework(group, m):
    art.focus(group)
    for x in SHELVES:
        shelf, = prop("wooden_bookshelf_worn", group, (x,.003,5.003),
                      art.turn(180, scale=(.926,.823,1.26)))
        for material in shelf.data.materials:
            diffuse_map(material, m["shelf_grain"])
    for x in (5.33,6.64,7.94,9.26):
        stile = add_box("Built-in walnut stile",(x,1.38,4.751),(.054,2.72,.078),m["wood"],.007)
        art.wood_grain(stile,m["wood"],True)
    for y,w,h,z in [(2.606,3.98,.091,4.974),(2.75,4.00,.218,4.985),(2.879,4.04,.065,4.969)]:
        cap = add_box("Cornice and end caps",(7.29,y,z),(w,h,.552),m["wood"],.013)
        art.wood_grain(cap,m["wood"])
    add_box("Carved library sign frame",(7.29,2.732,4.696),(1.93,.189,.049),m["brass"],.009)
    decal("Library sign","frieze",(7.29,2.732,4.669),(-1.866,0,0),(0,.166,0),m["print"])
    add_box("Backing boards",(7.29,1.29,5.258),(3.884,2.58,.029),m["back"])
    for x in (6.03,8.47):
        line("Brass picture light bracket",[(x,2.683,4.677),(x,2.699,4.586),(x,2.673,4.536)],.009,m["brass"])
        add_box("Library light hood",(x,2.667,4.528),(.369,.058,.116),m["brass"],.024)
        add_box("Picture light diffuser",(x,2.635,4.532),(.294,.012,.058),m["bulb"],.003)


def box_file(x,y,z,w,h,d,m,title):
    add_box("Cloth archive box",(x,y+h/2,z),(w,h,d),m["boxes"][title in ("REFERENCE","PROPERTY")],.008)
    add_box("Box slip lid",(x,y+h-.009,z),(w+.012,.026,d+.012),m["edge"],.004)
    add_box("Box label frame",(x,y+h*.44,z-d/2-.003),(w*.69,.065,.012),m["brass"],.004)
    decal("Box paper label",title,(x,y+h*.44,z-d/2-.01),(-w*.65,0,0),(0,.055,0),m["print"])


def books_library(group):
    volumes = prop("book_encyclopedia_set_01", group, (0,0,0), Matrix.Identity(4))
    volumes.sort(key=lambda obj: obj.name)
    originals = volumes[::2]
    profiles = []
    for index,obj in enumerate(originals):
        select_only(obj)
        reducer = obj.modifiers.new("Shelf and reading distance", "DECIMATE")
        reducer.ratio = .23 if index < 3 else .14
        bpy.ops.object.modifier_apply(modifier=reducer.name)
        rectangle = measure(obj)
        profiles.append((obj.data, rectangle[0], rectangle[1]))
    for obj in volumes:
        bpy.data.objects.remove(obj, do_unlink=True)
    cover = next(material for material in profiles[0][0].materials if "cover" in material.name.lower())
    skins = [cover]
    for name in ("Claret","Loden","Midnight","Tan"):
        binding = cover.copy()
        binding.name = name + " leather and gilt"
        diffuse_map(binding, art.image(LIBRARY/f"binding_{name.lower()}.jpg"))
        skins.append(binding)
    return profiles, skins


def volume(name, profile, skin, at, w, h, d, group, yaw=180, lean=0, flat=False):
    mesh, low, high = profile
    dimensions = high-low
    scaling = Matrix.Diagonal((w/dimensions.x, d/dimensions.y, h/dimensions.z, 1.0))
    tilt = -math.pi/2 if flat else math.radians(lean)
    turn = art.turn(yaw) @ Matrix.Rotation(tilt,4,'Y') @ scaling
    corners = [turn @ Vector((x,y,z)) for x in (low.x,high.x) for y in (low.y,high.y) for z in (low.z,high.z)]
    anchor = Vector(((min(p.x for p in corners)+max(p.x for p in corners))/2,
                     (min(p.y for p in corners)+max(p.y for p in corners))/2,
                     min(p.z for p in corners)))
    book = bpy.data.objects.new(name, mesh)
    group.objects.link(book)
    book.matrix_world = Matrix.Translation(godot_to_blender(*at)-anchor) @ turn
    for slot in book.material_slots:
        if "cover" in slot.material.name.lower():
            slot.link = 'OBJECT'
            slot.material = skin
    return book


def packet(name, x,y,z,w,d,m,angle=0):
    for layer in range(4):
        add_box(name,(x+.003*layer,y+.005*layer,z+.005*layer),(w,.007,d),
                m["paper"] if layer%2 else m["manila"],.0015,yaw=angle+layer*.7)


def fill_shelves(group, m, profiles, skins):
    labels = ("CORRESPONDENCE", "PHOTOGRAPHS", "PROPERTY", "MAPS & PLANS", "REFERENCE", "OFFICE REGISTER")
    art.focus(group)
    for bay,x in enumerate(SHELVES):
        for shelf,level in enumerate(FLOORS):
            floor = level*1.26+.006
            left = x-.556
            right = x+.549
            if shelf in (0,5) or (bay+shelf) % 4 == 1:
                title = labels[(bay*2+shelf)%len(labels)]
                left += .015
                box_file(left+.128,floor,4.953,.25,.204 if shelf<5 else .223,.284,m,title)
                left += .298
            if bay == 0 and shelf == 3:
                # Reserve room for the two articulated scene instances.
                right = x-.26
            elif (bay+shelf)%3 == 0:
                packet("Pressed correspondence",right-.117,floor+.004,4.934,.20,.239,m,9)
                packet("Folded archive documents",right-.117,floor+.021,4.934,.19,.217,m,-3)
                right -= .248
            row_type = RNG.randrange(5)
            while right - left > .047:
                width = min(RNG.uniform(.037,.081),right-left)
                height = RNG.uniform(.191,.278 if shelf!=5 else .321)
                center = left + width/2
                volume("Worn leather reference book",RNG.choice(profiles),
                       skins[row_type if RNG.random()>.28 else RNG.randrange(5)],
                       (center,floor,4.941+RNG.uniform(-.026,.044)),
                       width,height,RNG.uniform(.15,.227),group,yaw=180+RNG.uniform(-2,2),
                       lean=RNG.uniform(-3,3) if right-left<.11 else 0)
                left += width + RNG.uniform(.002,.007)


def reading(group, m):
    table_x = 7.55
    prop("wooden_table_02",group,(table_x,.004,3.88),art.turn(0,scale=(1.12,.98,1)))
    prop("ArmChair_01",group,(7.37,.004,2.72),art.turn(0,scale=(.85,.86,.95)))
    with bpy.data.libraries.load(str(ROOT/"assets/blender/desk_art_pass_01.blend"),link=False) as (data, imported):
        imported.objects = [name for name in data.objects if name.startswith("Banker's ")]
    assembly = imported.objects
    for obj in assembly:
        group.objects.link(obj)
    bpy.context.view_layer.update()
    base = next(obj for obj in assembly if obj.name.startswith("Banker's lamp foot"))
    origin = base.matrix_world.translation.copy()
    origin.z = measure(base,base.matrix_world)[0].z
    art.focus(group)
    convert = Matrix.Translation(godot_to_blender(8.02,TABLE_TOP,4.018)) @ art.turn(90) @ Matrix.Translation(-origin)
    for obj in assembly:
        obj.matrix_world = convert @ obj.matrix_world
    packet("Claim correspondence",7.69,TABLE_TOP+.004,4.004,.26,.23,m,-7)
    tabletop("Ledger index notes","index",(7.712,TABLE_TOP+.025,4.014),.237,.226,m["print"],-11)
    packet("Folded correspondence",7.13,TABLE_TOP+.004,4.039,.212,.155,m,5)
    line("Handwritten pencil",[(7.63,.824,3.66),(7.72,.825,3.714),(7.748,.825,3.727)],.0052,m["brass"])
    line("Banker lamp twisted power lead",[(8.024,.814,4.067),(8.106,.813,4.143),
         (8.114,.803,4.207),(8.099,.50,4.211),(8.162,.025,4.248)],.005,m["back"])


def pivot(group, name, at, objects):
    joint = bpy.data.objects.new(name, None)
    group.objects.link(joint)
    joint.location = godot_to_blender(*at)
    bpy.context.view_layer.update()
    for obj in objects:
        original = obj.matrix_world.copy()
        art.place(obj,group)
        obj.parent = joint
        obj.matrix_world = original


def files(group, m):
    cabinet = prop("vintage_wooden_drawer_01",group,(9.005,.003,2.42),
                   art.turn(-90,scale=(.79,.73,1.23)),DESK_LIBRARY,close_drawers=True)
    for i, title in [(1,"WORKSHOP 001"),(2,"CLOSED RECORDS")]:
        bin_object = next(obj for obj in cabinet if obj.name.endswith(f"drawer{i:02}"))
        bpy.context.view_layer.update()
        lo,hi = measure(bin_object,bin_object.matrix_world)
        cx,cy,cz = lo.x,(lo.z+hi.z)*.5,-(lo.y+hi.y)*.5
        before = set(group.objects)
        decal("Drawer case slip",title,(cx-.003,cy+.116,cz),(0,0,.212),(0,.045,0),m["print"])
        for index in range(5):
            x = lo.x+.104+.061*index
            y = hi.z-.109+.014*(index%3)
            add_box("Standing manila jacket",(x,y-.115,cz),(.026,.232,.302),m["manila"],.003)
            add_box("Leaves inside jacket",(x+.002,y-.016,cz+.007),(.019,.047,.276),m["paper"],.001)
            add_box("File index tab",(x,y+.009,cz-.084+.041*(index%4)),(.025,.021,.071),m["paper"],.001)
        if i == 1:
            x = lo.x+.131
            packet("Workshop pulled copy",x,hi.z-.06,cz,.09,.239,m,0)
            tabletop("Workshop archive first sheet","memo",(x,hi.z-.039,cz),.082,.223,m["print"],90)
        pivot(group,"ArchiveDrawerPivot" if i==1 else "ArchiveHistoryPivot",(cx,cy,cz),
              [*set(group.objects).difference(before),bin_object])
    add_box("Filing cabinet leather desk blotter",(9.018,1.350,2.42),(.47,.019,1.22),m["back"],.003)
    packet("Envelope file awaiting return",8.863,1.363,2.94,.228,.26,m,-19)
    box_file(9.026,1.363,2.20,.37,.174,.25,m,"PHOTOGRAPHS")
    prop("vintage_cabinet_01",group,(4.535,.004,4.355),
         art.turn(90,scale=(.74,.82,1.03)))
    art.focus(group)
    decal("Glass cabinet register plate","OFFICE REGISTER",(4.845,1.006,4.351),
          (0,0,-.40),(0,.113,0),m["print"])
    frame = add_box("Framed archive register",(9.396,1.993,2.42),(.065,.638,.616),m["wood"],.012)
    art.wood_grain(frame,m["wood"],True)
    decal("Wall register print","index",(9.362,1.993,2.42),(0,0,.551),(0,.576,0),m["print"])
    # The ladder is parked at the west end of the brass library rail.
    for x in (5.414,5.712):
        line("Oak ladder side rail",[(x,.018,4.132),(x,2.42,4.626),(x,2.59,4.672)],.023,m["wood"])
        add_cylinder("Ladder wheel",(x,.055,4.137),.058,.035,m["back"],16).rotation_euler.y=math.pi/2
    for step in range(9):
        y=.23+.243*step
        add_box("Rounded ladder tread",(5.563,y,4.141+y*.207),(.318,.027,.065),m["wood"],.009)
    line("Sliding brass ladder track",[(5.37,2.494,4.651),(9.227,2.494,4.651)],.011,m["brass"])
    for x in (5.44,6.32,7.40,8.49,9.18):
        line("Track bracket",[(x,2.494,4.651),(x,2.494,4.735)],.011,m["brass"])


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shelves = art.group("Built in library")
    volumes = art.group("Library stock")
    furnishing = art.group("Reading nook")
    cabinet = art.group("Archive storage")
    m = {
        "wood": material_from_image("Old oiled walnut",art.image(DESK_LIBRARY/"desk_mahogany.jpg"),.56),
        "back": material_color("Dark tea stain",(.070,.044,.035),.81),
        "shelf_grain": art.image(LIBRARY/"stained_shelves.jpg"),
        "brass": material_color("Old library brass",(.36,.249,.105),.5,.57),
        "bulb": material_color("Amber picture light glass",(.68,.47,.19),.44,.04,.73),
        "paper": material_color("Aged archive leaf",(.57,.495,.35),.92),
        "manila": material_color("Manila and linen cover",(.39,.311,.196),.88),
        "edge": material_color("Box lid cloth",(.20,.156,.091),.88),
        "boxes": [material_color("Tobacco label cloth",(.167,.119,.075),.89),
                  material_color("Moss green box cloth",(.128,.149,.098),.88)],
        "print": material_from_image("Casework archive labels",art.image(LIBRARY/"archive_print_stock.jpg"),.90),
    }
    profiles,skins = books_library(volumes)
    casework(shelves,m)
    fill_shelves(volumes,m,profiles,skins)
    reading(furnishing,m)
    files(cabinet,m)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"assets/blender/archive_art_pass_03.blend"))
    for collection in (shelves,volumes,furnishing):
        for obj in collection.objects:
            if obj.type=="MESH" and obj.data.users>1:
                obj.data=obj.data.copy()
        batch_collection(collection)
    stationary = [obj for obj in cabinet.objects if obj.parent is None and obj.type!="EMPTY"]
    static = art.group("Cabinet cases and library ladder")
    for obj in stationary:
        art.place(obj, static)
    batch_collection(static)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/"assets/models/archive_art_pass_03.glb"),
                              export_format="GLB", export_animations=False)


if __name__=="__main__":
    main()
