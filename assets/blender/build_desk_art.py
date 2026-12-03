"""Build the local desk-set GLB from the cozy-office source and licensed 1K assets."""
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_office_environment import (
    add_box, add_cylinder, batch_collection, godot_to_blender, lathe, line,
    material_color, material_from_image, quad, select_only,
)

ROOT = Path(__file__).resolve().parents[2]
LIBRARY = ROOT / ".godot/desk_art_sources"
UP = Vector((0, 0, 1))
DESK_LIFT = 0.053
TOP = 0.853
BOARD_SHIFT = -0.55
BOARD_Z = -3.151
PIVOTS = {
    "CaseFolderPivot": (-3.604, 0.882, -1.248),
    "SupplyDrawerPivot": (-3.22, 0.565, -0.885),
    "ReceiverPivot": (-3.53, 1.003, -0.855),
}
ATLAS = {
    "file": (0, 0, 496, 302), "board": (512, 0, 496, 302),
    "left": (0, 320, 240, 334), "right": (256, 320, 240, 334),
    "client": (512, 320, 237, 160), "archive": (764, 320, 237, 160),
    "witness": (512, 495, 237, 160), "clock": (764, 495, 237, 160),
    "photo": (0, 688, 492, 304), "detail": (512, 688, 492, 304),
}


def focus(collection):
    bpy.context.view_layer.active_layer_collection = bpy.context.view_layer.layer_collection.children[collection.name]


def group(name):
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    focus(collection)
    return collection


def move(obj, x=0.0, y=0.0, z=0.0):
    obj.location += godot_to_blender(x, y, z)


def place(obj, collection):
    if collection not in obj.users_collection:
        collection.objects.link(obj)
    for old in list(obj.users_collection):
        if old != collection:
            old.objects.unlink(obj)


def shade(obj, material):
    obj.data.materials.clear()
    obj.data.materials.append(material)


def image(path, noncolor=False):
    item = bpy.data.images.load(str(path), check_existing=True)
    if noncolor:
        item.colorspace_settings.name = "Non-Color"
    item.pack()
    return item


def mahogany():
    maps = LIBRARY / "dark_wood"
    diffuse = image(LIBRARY / "desk_mahogany.jpg")
    mat = material_from_image("Satin mahogany", diffuse, 0.45)
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image(next(maps.glob("dark_wood_rough.*")), True)
    links.new(texture.outputs["Color"], shader.inputs["Roughness"])
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image(next(maps.glob("dark_wood_nor_gl.*")), True)
    normal = nodes.new("ShaderNodeNormalMap")
    normal.inputs["Strength"].default_value = 0.33
    links.new(texture.outputs["Color"], normal.inputs["Color"])
    links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    return mat


def wood_grain(obj, material, vertical=False):
    shade(obj, material)
    layer = obj.data.uv_layers.active or obj.data.uv_layers.new()
    for face in obj.data.polygons:
        dominant = max(range(3), key=lambda i: abs(face.normal[i]))
        for loop in face.loop_indices:
            x, y, z = obj.data.vertices[obj.data.loops[loop].vertex_index].co
            if dominant == 2:
                u, v = y / 1.7, x / 0.9
            elif vertical:
                u, v = z / 0.8, (y if dominant == 0 else x) / 0.56
            else:
                u, v = (y if dominant == 0 else x) / 0.92, z / 0.47
            layer.data[loop].uv = (u + 0.5, v + 0.5)


def print_piece(name, tile, center, right, up, material):
    obj = quad(name, center, right, up, material)
    x, y, w, h = ATLAS[tile]
    for vertex in obj.data.uv_layers.active.data:
        u, v = vertex.uv
        vertex.uv = ((x + 2 + u * (w-4)) / 1024, 1.0 - (y + 2 + (1-v)*(h-4)) / 1024)
    return obj


def desk_print(name, tile, x, y, z, w, d, angle, material):
    a = math.radians(angle)
    return print_piece(name, tile, (x, y, z), (-w*math.sin(a), 0, -w*math.cos(a)),
                       (-d*math.cos(a), 0, d*math.sin(a)), material)


def import_prop(name, collection, center, modifier, include=lambda _name: True, close_drawers=False):
    prior = set(bpy.data.objects)
    focus(collection)
    bpy.ops.import_scene.gltf(filepath=str(LIBRARY/name/(name+".gltf")))
    imports = set(bpy.data.objects) - prior
    kept = [obj for obj in imports if obj.type == "MESH" and include(obj.name)]
    matrices = {}
    for obj in kept:
        at = obj.matrix_world.copy()
        if close_drawers and "_drawer" in obj.name.rsplit("_01", 1)[-1]:
            at.translation.y = 0.0
        matrices[obj] = modifier @ at
    points = [matrix @ Vector(point) for obj,matrix in matrices.items() for point in obj.bound_box]
    minima = Vector(tuple(min(point[axis] for point in points) for axis in range(3)))
    maxima = Vector(tuple(max(point[axis] for point in points) for axis in range(3)))
    anchor = Vector(((minima.x+maxima.x)*.5, (minima.y+maxima.y)*.5, minima.z))
    delta = Matrix.Translation(godot_to_blender(*center) - anchor)
    for obj in kept:
        obj.parent = None
        obj.matrix_world = delta @ matrices[obj]
        place(obj, collection)
        if len(obj.data.polygons) > 14000:
            select_only(obj)
            mod = obj.modifiers.new("Viewport mesh", 'DECIMATE')
            mod.ratio = 0.62
            bpy.ops.object.modifier_apply(modifier=mod.name)
    for obj in imports - set(kept):
        bpy.data.objects.remove(obj, do_unlink=True)
    return kept


def turn(degrees=0.0, tilt=0.0, scale=(1, 1, 1)):
    return (Matrix.Rotation(math.radians(degrees), 4, 'Z') @ Matrix.Rotation(math.radians(tilt), 4, 'X')
            @ Matrix.Diagonal((*scale, 1.0)))


def brass_pull(z, height, mat):
    for offset in (-.057, .057):
        add_box("Recessed brass mounting plate", (-3.187, height, z+offset), (.013,.036,.035), mat, .005)
    line("Arched brass bail", [(-3.183,height+.008,z-.054), (-3.153,height-.006,z-.052),
         (-3.147,height-.017,z), (-3.153,height-.006,z+.052), (-3.183,height+.008,z+.054)], .0062, mat)


def desk_shell(desk, drawer, m):
    focus(desk)
    for obj in list(desk.objects):
        n = obj.name
        if n.startswith(("Case folder stack", "Desk drawer bail")):
            bpy.data.objects.remove(obj, do_unlink=True)
        elif n.startswith(("Desk CRT", "Desk keyboard", "Keyboard key cap", "Desk mouse", "Banker")):
            monitor = n.startswith(("Desk CRT", "Desk keyboard", "Keyboard key cap"))
            move(obj, y=DESK_LIFT, z=-.128 if monitor else 0)
            if n.startswith(("Desk CRT cabinet","Desk CRT bezel", "Desk CRT swivel base","Desk keyboard")):
                shade(obj, m["crt"])
            elif n.startswith("Keyboard key cap"):
                shade(obj, m["key"])
            elif n.startswith("Desk mouse"):
                move(obj, x=.052, z=-.736)
                shade(obj, m["crt"])
            elif n.startswith("Banker's green shade"):
                shade(obj, m["glass"])
            elif n.startswith("Banker's diffuser"):
                shade(obj, m["bulb"])
            elif n.startswith("Banker"):
                shade(obj, m["brass"])
        elif n.startswith("Inset leather"):
            move(obj, y=DESK_LIFT)
        else:
            wood_grain(obj, m["wood"], n.startswith(("Desk pedestal", "Desk modesty")))
            if n.startswith(("Desk top", "Desk top moulding")):
                move(obj, y=DESK_LIFT)
            if n == "Desk top":
                obj.scale.x *= 1.085
            if n.startswith("Recessed desk drawer") and abs(obj.location.y-.885) < .04 and abs(obj.location.z-.565) < .04:
                place(obj, drawer)
    focus(desk)
    for z in (-.885, -2.395):
        for height in (.205, .385, .565):
            if z == -.885 and height == .565:
                continue
            brass_pull(z, height, m["brass"])
        for front in (-.219, .219):
            wood_grain(add_box("Raised stile", (-3.206,.36,z+front), (.037,.64,.038), m["wood"], .008), m["wood"], True)
        for base in (-.172, .172):
            lathe("Turned desk foot", (-3.286,0,z+base), [(0,.039),(.014,.048),(.035,.051),(.048,.039),(.063,.056)],
                  m["edge"], 12)
    line("Hardwood bead", [(-3.191,.756,-2.665),(-3.135,.756,-2.59),(-3.135,.756,-.69),(-3.191,.756,-.615)],
          .011,m["edge"])
    line("Lamp pull chain", [(-3.672,1.257,-2.565),(-3.664,1.161,-2.565),(-3.654,1.108,-2.565)], .0027,m["brass"])
    lathe("Lamp pull finial",(-3.654,1.095,-2.565),[(0,.006),(.005,.010),(.017,.010),(.023,.005)],m["brass"],12)
    focus(drawer)
    brass_pull(-.885, .565, m["brass"])
    for position, dims in [
        ((-3.421,.502,-.885),(.36,.022,.414)),
        ((-3.421,.543,-1.075),(.36,.079,.023)),
        ((-3.421,.543,-.695),(.36,.079,.023)),
        ((-3.592,.543,-.885),(.023,.079,.395)),
    ]:
        wood_grain(add_box("Visible drawer joinery",position,dims,m["wood"],.004),m["wood"])
    add_box("Drawer liner",(-3.421,.517,-.885),(.326,.007,.368),m["paper"],.004)
    focus(desk)
    pedestal = min((obj for obj in desk.objects if obj.name.startswith("Desk pedestal")),
                   key=lambda obj: abs(obj.location.y - .885))
    cutter = add_box("Temporary drawer recess",(-3.434,.563,-.885),(.54,.158,.443),None)
    select_only(pedestal)
    modifier = pedestal.modifiers.new("Drawer opening","BOOLEAN")
    modifier.object = cutter
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.data.objects.remove(cutter, do_unlink=True)

def files(folder, desk, m):
    focus(desk)
    for x,y,z,w,d,yaw in [(-3.445,.856,-1.249,.338,.300,-5),(-3.428,.867,-1.244,.337,.299,5)]:
        add_box("Folded manila stock",(x,y,z),(d,.009,w),m["manila"],.003,yaw=yaw)
    add_box("Case paper edges",(-3.444,.872,-1.248),(.274,.005,.313),m["paper"],.001)
    desk_print("Loose client photograph","photo",-3.703,.856,-1.191,.160,.103,11,m["print"])
    desk_print("Contact print","detail",-3.702,.858,-1.371,.141,.089,-9,m["print"])
    desk_print("Notes beside the receiver","witness",-3.286,.857,-1.052,.120,.089,12,m["print"])
    focus(folder)
    add_box("Creased manila front",(-3.441,.882,-1.248),(.321,.008,.345),m["manila"],.002)
    add_box("Folder tab",(-3.568,.883,-1.432),(.066,.007,.045),m["manila"],.002)
    desk_print("Typed case label","file",-3.428,.887,-1.247,.258,.163,0,m["print"])


def upgrade_phone(phone, receiver, m):
    for obj in list(phone.objects):
        move(obj, y=DESK_LIFT)
        if obj.name.startswith(("Shaped handset","Handset receiver")):
            place(obj, receiver)
            shade(obj, m["bakelite"])
        elif obj.name.startswith(("Bakelite telephone","Rotary dial.")) or obj.name=="Rotary dial":
            shade(obj, m["bakelite"])
        elif obj.name.startswith("Rotary dial casing"):
            shade(obj,m["brass"])
    focus(phone)
    add_box("Rubber switchhook seat",(-3.531,.970,-.855),(.063,.020,.085),m["bakelite"],.006)
    line("Telephone braided lead",[(-3.547, .875,-.732),(-3.68,.856,-.691),(-3.87,.856,-.738),
          (-3.989,.853,-.896)],.004,m["bakelite"])


def evidence_board(board,m):
    for obj in list(board.objects):
        if obj.name.startswith(("Pinned case print","Push pin","Corkboard annotation","Annotation tack","Red cotton thread")):
            bpy.data.objects.remove(obj,do_unlink=True)
        else:
            move(obj,x=BOARD_SHIFT)
    focus(board)
    items = [
        ("Dossier heading","board",-2.09,2.151,.665,.405, 2),
        ("Client contact sheet","photo",-2.04,1.63,.480,.299,-5),
        ("Hardware detail","detail",-1.445,1.60,.420,.260,4),
        ("Client notes","client",-1.363,2.11,.370,.250,-4),
        ("Records request","archive",-.822,2.14,.414,.280,2),
        ("Telephone notes","witness",-.411,1.73,.408,.278,-3),
        ("Clock reminder","clock",-.928,1.47,.396,.267,2),
    ]
    pins = {}
    for name, tile,x,y,w,h,tilt in items:
        a=math.radians(tilt)
        print_piece(name,tile,(x,y,BOARD_Z), (w*math.cos(a),w*math.sin(a),0),
                    (-h*math.sin(a),h*math.cos(a),0),m["print"])
        pin=(x-h*.37*math.sin(a),y+h*.37*math.cos(a),BOARD_Z+.013)
        pins[tile]=pin
        add_box("Cork tack",pin,(.019,.018,.022),m["pin"],.004)
    for a,b in [("photo","client"),("archive","clock")]:
        start,end=pins[a],pins[b]
        mid=((start[0]+end[0])*.50,(start[1]+end[1])*.5-.025,BOARD_Z+.020)
        line("Loose cotton thread",[start,mid,end],.0024,m["pin"])


def dressing(desk, chair, cabinet, lounge, m):
    import_prop("dining_chair_02",chair,(-2.743,.002,-1.805),turn(-90,scale=(1.21,1.03,1.055)))
    import_prop("vintage_wooden_drawer_01",cabinet,(-1.81,.003,-3.012),turn(0,scale=(.49,.41,.746)),
                close_drawers=True)
    import_prop("binder_notebook",desk,(-3.445,TOP,-1.679),turn(90,scale=(1.015,1.015,1)),
                include=lambda name: "closed" not in name)
    focus(desk)
    desk_print("Handwritten binder left","left",-3.447,.874,-1.607,.122,.169,0,m["print"])
    desk_print("Handwritten binder right","right",-3.447,.874,-1.745,.120,.169,0,m["print"])
    magnifier = import_prop("magnifying_glass_01",desk,(-3.216,TOP+.001,-1.548),turn(1,90,scale=(.82,.82,.82)))
    lens = material_color("Cool optical glass",(.24,.36,.38),.11)
    lens.surface_render_method = "BLENDED"
    lens.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = .27
    for obj in magnifier:
        for slot in obj.material_slots:
            if "lense" in slot.material.name:
                slot.material = lens
    clock = import_prop("alarm_clock_01",desk,(-3.863,TOP,-1.458),turn(74,scale=(.91,.91,.91)))
    for obj in clock:
        for slot in obj.material_slots:
            if slot.material.name.startswith("alarm_clock_01_Glass"):
                slot.material = lens
    for item,location,angle in [
        ("pencilcup",(-3.850,TOP,-1.733),0), ("pen_fancy",(-3.548,.874,-1.711),77),
        ("pencil_used",(-3.237,TOP,-1.950),-71), ("pen_red",(-3.195,TOP,-1.275),20),
        ("eraser",(-3.846,TOP,-1.662),70),
    ]:
        import_prop("stationery_supplies",desk,location,turn(angle),include=lambda name: item in name)
    focus(desk)
    for x,y,z in [(-3.508,.891,-1.260),(-3.597,.859,-1.181)]:
        line("Bent wire clip",[(x,y,z),(x+.009,y,z-.018),(x+.015,y,z-.019),(x+.018,y,z-.013),
             (x+.006,y,z+.007),(x,y,z+.008),(x-.003,y,z+.003),(x+.007,y,z-.011)],.00115,m["clip"])
    cup = next(obj for obj in lounge.objects if obj.name.startswith("Ceramic cup"))
    copy = cup.copy()
    copy.data = cup.data.copy()
    desk.objects.link(copy)
    copy.location = godot_to_blender(-3.504,TOP+.012,-2.433)
    shade(copy,m["ceramic"])
    lathe("Porcelain saucer",(-3.504,TOP,-2.433),
          [(0,.040),(.003,.057),(.011,.064),(.017,.063),(.011,.050),(.008,.042)],m["ceramic"],32)
    add_cylinder("Coffee over the rim",(-3.504,TOP+.074,-2.433),.0378,.0018,m["coffee"],28)
    line("Porcelain cup handle",[(-3.468,.921,-2.433),(-3.437,.919,-2.433),(-3.433,.905,-2.433),
         (-3.446,.884,-2.433),(-3.474,.885,-2.433)],.0068,m["ceramic"])
    focus(cabinet)
    add_box("Packet of workshop forms",(-1.757,.829,-2.992),(.275,.017,.335),m["manila"],.004,yaw=7)
    desk_print("Packet label","archive",-1.757,.840,-2.992,.246,.165,7,m["print"])


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(str(ROOT/"assets/blender/cozy_office.blend"), link=False) as (_, library):
        library.collections = ["Main desk","Telephone","Evidence board","Lounge"]
    for collection in library.collections:
        bpy.context.scene.collection.children.link(collection)
    desk, phone, board, lounge = library.collections
    desk.name = "Refinished desk"
    phone.name = "Rotary telephone"
    board.name = "Case board art"
    drawer = group("Supply drawer geometry")
    receiver = group("Receiver geometry")
    folder = group("Working file geometry")
    chair = group("Tufted chair")
    cabinet = group("Vintage desk-side cabinet")
    m = {
        "wood": mahogany(),
        "edge": material_color("End grain and brass shadow",(.113,.049,.028),.44),
        "brass": material_color("Aged brushed brass",(.45,.286,.12),.43,.73),
        "glass": material_color("Banker emerald glass",(.018,.15,.083),.235,.03,.095),
        "bulb": material_color("Warm opal diffuser",(.70,.56,.38),.57,0,1.52),
        "crt": material_color("Warm grey ABS case",(.219,.190,.153),.53),
        "key": material_color("Ivory keycaps",(.347,.320,.263),.67),
        "bakelite": material_color("Polished black phenolic",(.029,.027,.021),.31,.14),
        "manila": material_color("Manila card stock",(.514,.399,.227),.93),
        "paper": material_color("Unbleached folder paper",(.695,.588,.411),.91),
        "print": material_from_image("Casework print atlas",image(LIBRARY/"casework_desk_prints.jpg"),.93),
        "clip": material_color("Pencil tin and clips",(.24,.25,.23),.41,.62),
        "pin": material_color("Oxblood lacquer pins",(.310,.051,.043),.71),
        "ceramic": material_color("Warm ivory stoneware",(.577,.514,.397),.34),
        "coffee": material_color("Fresh coffee",(.115,.052,.023),.27),
    }
    bpy.context.view_layer.update()
    desk_shell(desk,drawer,m)
    files(folder,desk,m)
    upgrade_phone(phone,receiver,m)
    evidence_board(board,m)
    dressing(desk,chair,cabinet,lounge,m)
    for obj in list(lounge.objects):
        bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.collections.remove(lounge)
    bpy.context.preferences.filepaths.save_version = 0
    empty_for = {folder:"CaseFolderPivot",drawer:"SupplyDrawerPivot",receiver:"ReceiverPivot"}
    pivots = group("Desk animation pivots")
    for collection,name in empty_for.items():
        anchor=bpy.data.objects.new(name,None)
        pivots.objects.link(anchor)
        anchor.location=godot_to_blender(*PIVOTS[name])
        bpy.context.view_layer.update()
        for obj in list(collection.objects):
            at=obj.matrix_world.copy()
            obj.parent=anchor
            obj.matrix_world=at
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"assets/blender/desk_art_pass_01.blend"))
    for collection in list(bpy.context.scene.collection.children):
        if collection != pivots:
            batch_collection(collection)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/"assets/models/desk_art_pass_01.glb"),
                            export_format="GLB", export_animations=False)


if __name__=="__main__":
    main()
