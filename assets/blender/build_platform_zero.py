"""Build the editable Marrow Fen station and the batched runtime GLB."""
from collections import defaultdict
from math import cos, pi, sin
from pathlib import Path
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_service_lift import EDITABLE, OUTPUT, ROOT, box, empty, material

INPUTS = EDITABLE / "platform_0_inputs"
surfaces = {}
section = "TicketHall"


def finish_material(key, color, roughness=.7, metallic=0, emission=0, image=None):
    finish = material(key, color, roughness, metallic, emission)
    if image:
        nodes = finish.node_tree.nodes
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(str(ROOT / "assets" / image), check_existing=True)
        finish.node_tree.links.new(texture.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    surfaces[key] = finish


def place(name, point, dimensions, finish, bevel=.008, angle=0):
    result = box(name, point, dimensions, surfaces[finish], bevel)
    result.rotation_euler.z = angle
    result["station_section"] = section
    if finish == "brick":
        uv = result.data.uv_layers.active.data
        for face in result.data.polygons:
            across = 1 if abs(face.normal.x) > .5 else 0
            for loop in face.loop_indices:
                vertex = result.data.vertices[result.data.loops[loop].vertex_index].co
                uv[loop].uv = (vertex[across] / 2.16, vertex.z / .80)
    return result


def cylinder(name, point, radius, depth, finish, wall=False, vertices=20):
    x, y, z = point
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=(x,-z,y))
    result = bpy.context.object
    result.name = name
    if wall:
        result.rotation_euler.x = pi / 2
    result.data.materials.append(surfaces[finish])
    result["station_section"] = section
    return result


def ceiling_lamp(x, y, z):
    cylinder("Pendant suspension", (x,y+.31,z), .022, .55, "iron")
    cylinder("Enamel shade", (x,y,z), .29, .095, "green")
    cylinder("Opal centre", (x,y-.065,z), .207, .065, "opal")


def bench(x, z, facing=1):
    for index, y in enumerate((.54,.66,.78,.9)):
        place("Bench back slat", (x,y,z-.21*facing), (1.82,.085,.049), "walnut")
    for index in range(4):
        place("Bench seat slat", (x,.47,z+(.08*index-.115)), (1.82,.056,.069), "walnut")
    for direction in (-1, 1):
        at = x + direction * .72
        place("Cast iron bench support", (at,.25,z), (.08,.5,.37), "iron")
        place("Bench arm", (at,.682,z), (.055,.048,.42), "iron")


def valise(x, z, y=.0, angle=0):
    place("Leather valise", (x,y+.19,z), (.55,.38,.24), "leather", .035, angle)
    for offset in (-.168,.168):
        place("Luggage seam", (x+offset,y+.19,z), (.026,.385,.248), "dark", .006, angle)
    place("Raised handle", (x,y+.408,z), (.19,.044,.05), "dark")
    place("Brass latch", (x,y+.248,z-.125), (.065,.058,.014), "brass")


def record_board(name, x, y, z, width, height):
    place(name+" frame", (x,y,z), (width,height,.11), "dark", .021)
    place(name+" face", (x,y,z+.066), (width-.105,height-.106,.014), "enamel")


def clock(x, y, z, side, stopped=True):
    cylinder("Clock mounting", (x,y,z), .38, .12, "dark", True, 40)
    cylinder("Brass clock bezel", (x,y,z+.064*side), .36, .032, "brass", True, 40)
    cylinder("Ivory clock face", (x,y,z+.085*side), .327, .014, "paper", True, 40)
    for i in range(12):
        angle = i*pi/6
        tick = place("Clock increment", (x+.275*sin(angle)*side,y+.275*cos(angle),z+.097*side),
                     (.018,.044,.013), "iron", .001)
        tick.rotation_euler.y = angle*side
    for angle, length in ((17*pi/30,.245), ((2+17/60)*pi/6,.17)):
        if not stopped:
            angle += .24
        hand = place("Clock hand", (x+.078*sin(angle)*side,y+.078*cos(angle),z+.112*side),
                     (.024,length,.014), "iron", .001)
        hand.rotation_euler.y = angle*side
    cylinder("Clock axis", (x,y,z+.121*side), .024,.023,"brass",True,16)


def hall_wall(name, x, z, length, along_x=True, height=3.32):
    def sizes(depth, vertical):
        return (length,vertical,depth) if along_x else (depth,vertical,length)
    place(name, (x,height/2,z), sizes(.22,height), "plaster", .012)
    for y, height, depth, tint in ((.47,.94,.255,"walnut"),(.12,.14,.291,"dark"),
                                   (.97,.09,.31,"dark"),(3.12,.18,.278,"dark")):
        place("Station panelling", (x,y,z), sizes(depth,height), tint)


def poster(x, y, z, width, height, facing=1):
    place("Oak poster frame", (x,y,z), (width,height,.048), "dark",.009)
    place("Letterpress poster stock", (x,y,z+.031*facing), (width-.062,height-.063,.012), "paper",.003)
    place("Letterpress upper band", (x,y+height*.26,z+.039*facing), (width-.13,height*.19,.005), "claret",0)
    for row in range(4):
        place("Timetabled lines", (x,y-height*.01-row*.056,z+.041*facing), (width-.15,.008,.003), "old_ink",0)


def build_hall():
    global section
    section = "TicketHall"
    place("Hall substrate", (0,-.125,3.75), (11.2,.25,7.5), "dark", 0)
    rng = random.Random(217)
    for i in range(22):
        for j in range(15):
            tone = "tile_cream" if (i+j)%2 else "tile_olive"
            place("Stone flags", ((i-10.5)*.50,.008,(j+.5)*.5), (.489,.019,.489), tone, 0)
    place("Track to platform mat", (0,.026,3.22), (1.68,.025,2.14), "runner", .008)
    for x in (-5.6,5.6):
        hall_wall("Ticket hall side wall",x,3.75,7.5,False)
    hall_wall("Lift wall",0,7.5,11.2)
    for x in (-3.525,3.525):
        hall_wall("Platform dividing wall",x,0,4.15)
    place("Oak platform transom", (0,2.97,0), (3.14,.69,.29), "dark")
    for x in (-1.49,1.49):
        place("Platform portal upright", (x,1.37,0), (.16,2.74,.43), "walnut", .019)
    place("Bead-board hall ceiling", (0,3.35,3.75), (11.2,.24,7.5), "plaster")
    for z in (.44,2.72,5.15,7.04):
        place("Hall tie beam", (0,3.18,z), (11.2,.22,.23), "dark")
    for x,z in ((-2.8,2.42),(2.84,2.42),(0,5.6)):
        ceiling_lamp(x,2.93,z)
    bench(-3.48,6.45,-1)
    valise(-4.51,6.49,angle=.14)
    valise(-4.1,6.55,.34,angle=-.09)
    bench(-3.58,1.05,1)
    x,z = 3.53,1.47
    place("Ticket counter", (x,.54,z), (3.18,1.08,.83), "walnut",.028)
    place("Counter oak worktop", (x,1.093,z), (3.31,.115,1.01), "dark",.027)
    for d in (-1.05,0,1.05):
        place("Counter inset panel", (x+d,.55,z+.427), (.85,.69,.053), "dark")
        place("Counter raised moulding", (x+d,.55,z+.462), (.744,.58,.049), "walnut",.014)
    for d in (-1.43,-.5,.53,1.43):
        place("Booking grille upright", (x+d,1.636,z-.325), (.088,1.026,.095), "dark")
    for d in (-1.28,-1.13,-.98,-.83,-.68,.7,.86,1.02,1.18,1.32):
        cylinder("Booking grille bar", (x+d,1.62,z-.31), .018,.94,"brass",vertices=8)
    place("Booking office fascia", (x,2.18,z-.325), (3.18,.27,.12), "green", .022)
    place("Ticket rack", (x+.91,1.29,z-.17), (.64,.312,.26), "dark")
    for index in range(6):
        place("Ticket rack pigeonhole", (x+.67+index*.091,1.31,z-.015), (.052,.194,.015), "paper",.004)
    place("Counter service bell", (x-.45,1.17,z+.27), (.18,.083,.18), "brass", .035)
    record_board("Departures", -3.51,2.015,.205,2.94,1.25)
    for i in range(3):
        place("Departure sheet border", (-3.51,1.72+i*.251,.281), (2.68,.012,.011), "brass",0)
    place("Framed station plan", (-5.448,1.78,3.58), (1.55,.99,.09), "dark",.016,-pi/2)
    place("Station plan mount", (-5.394,1.78,3.58), (1.42,.858,.021), "paper",.003,-pi/2)
    for d in (-.37,.09,.28):
        place("Official map rail line", (-5.369,1.72+d*.4,3.57), (.007,.019,1.16), "green",.001)
    place("Notice case", (5.445,1.69,5.25), (.074,1.14,1.67), "dark")
    for i in range(5):
        place("Pinned station circular", (5.402,1.45+rng.random()*.49,4.65+i*.264),
              (.019,.31,.20), "paper", .002)
    clock(3.83,2.79,.145,1,False)
    place("Portal fingerboard", (0,2.84,.172), (2.29,.262,.045), "green")
    poster(-4.93,1.45,.164,.50,.61)
    poster(-2.10,1.45,.164,.43,.55)
    for x in (-4.9,-3.8,-2.68,-1.67,1.67,2.7,3.82,4.94):
        place("Moulded wainscot stile", (x,.56,.15), (.048,.62,.039), "dark",.004)


def remap_model(file, name, at, dimensions):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(INPUTS/file))
    parts = [obj for obj in bpy.context.selected_objects if obj.type == 'MESH']
    world = [obj.matrix_world @ vertex.co for obj in parts for vertex in obj.data.vertices]
    lo = Vector(tuple(min(v[i] for v in world) for i in range(3)))
    hi = Vector(tuple(max(v[i] for v in world) for i in range(3)))
    length, height, width = dimensions
    x, y, z = at
    for part in parts:
        part.name = name
        part["station_section"] = section
        original = part.matrix_world.copy()
        part.parent = None
        part.matrix_world = Matrix.Identity(4)
        part.data = part.data.copy()
        for v in part.data.vertices:
            p = original @ v.co
            v.co = (x+(p.y-(lo.y+hi.y)/2)*length/(hi.y-lo.y),
                    -z+(p.x-(lo.x+hi.x)/2)*width/(hi.x-lo.x),
                    y+(p.z-lo.z)*height/(hi.z-lo.z))
        part.data.materials.clear()
        if "Carriage" in name:
            choices = ["iron","claret","carriage_cream","roof"]
            for face in part.data.polygons:
                elevation = sum(part.data.vertices[i].co.z for i in face.vertices)/len(face.vertices)-y
                face.material_index = 0 if elevation < .8 else (1 if elevation < 1.64 else (2 if elevation < 2.55 else 3))
        else:
            choices = ["sleepers","steel"]
            for face in part.data.polygons:
                elevation = sum(part.data.vertices[i].co.z for i in face.vertices)/len(face.vertices)-y
                face.material_index = int(elevation > .13)
        indices = [face.material_index for face in part.data.polygons]
        for tint in choices:
            part.data.materials.append(surfaces[tint])
        for face, index in zip(part.data.polygons, indices):
            face.material_index = index


def build_platform():
    global section
    section = "Platform"
    place("Platform slab", (4.3,-.29,-2.47), (19.8,.58,4.94), "concrete")
    place("Weathered coping", (4.3,.011,-4.79), (19.8,.09,.315), "edge", .011)
    place("Ochre platform line", (4.3,.018,-4.49), (19.8,.026,.083), "ochre", .001)
    for index in range(20):
        place("Coping joint", (-5.3+index,.058,-4.79), (.017,.006,.305), "iron", 0)
    place("Brick station frontage", (6.4,1.54,.12), (1.51,3.08,.28), "brick")
    for x in (-5.6,14.2):
        place("Platform end masonry", (x,.61,-2.45), (.28,1.22,4.94), "brick", .02)
        place("End wall coping", (x,1.24,-2.45), (.4,.12,4.99), "edge")
    place("Canopy roof", (4.3,3.29,-1.84), (19.8,.18,3.85), "roof")
    place("Canopy valance", (4.3,3.16,-3.71), (19.8,.24,.1), "green",.01)
    for index in range(49):
        x=-5.3+.4*index
        place("Scalloped valance", (x,3.025,-3.719), (.36,.109,.083), "carriage_cream", .041)
    for x in (-4.8,-1.7,1.75,5.35,8.45,11.87,13.6):
        place("Canopy joist", (x,3.175,-1.83), (.135,.148,3.74), "dark")
    for x in (-4.8,-1.7,1.75,5.35,8.45,11.87,13.6):
        cylinder("Canopy cast-iron column", (x,1.49,-3.46), .063,2.98,"green")
        cylinder("Column foot", (x,.12,-3.46), .114,.24,"iron")
        cylinder("Column capital", (x,2.95,-3.46), .129,.24,"green")
    for x in (-3.42,.0,3.81,7.41,11.36):
        ceiling_lamp(x,2.94,-2.03)
    bench(3.7,-.46,-1)
    bench(-3.85,-.47,-1)
    valise(4.84,-.69,angle=-.13)
    valise(5.13,-.67,.36,angle=.15)
    place("Stamped passenger ticket", (3.69,.512,-.463), (.185,.007,.091), "ticket", .003,.09)
    clock(-.53,2.76,-.273,-1)
    place("Clock isolation tag", (-.34,2.384,-.404), (.095,.137,.014), "paper", .006,.1)
    place("Platform fascia plaque", (1.06,2.811,-.193), (1.5,.366,.062), "claret")
    place("Hanging platform sign", (5.35,2.67,-2.61), (1.17,.29,.055), "green",.014,pi/2)
    for z in (-2.97,-2.27):
        cylinder("Platform sign drop", (5.35,2.985,z), .012,.37,"iron",vertices=10)
    place("Signal room fingerboard", (10.84,2.62,-.19), (1.69,.26,.07), "green")
    # Track and retained carriage are both seen from the passenger side.
    section = "Track"
    place("Dark ballast bed", (4.3,-.69,-7.31), (32,.32,4.75), "ballast", .021)
    for index in range(7):
        remap_model("railroad-straight.glb","Track rail and sleepers",(-8+4*index,-.54,-6.46),(4,.21,2.0))
    for x in (-8,-3,2,7,12,17):
        place("Brick retaining wall", (x,1.11,-9.3), (4.99,3.31,.38), "brick", .01)
        place("Retaining wall pier", (x-2.48,1.13,-9.05), (.41,3.35,.29), "brick")
    place("Retaining wall coping", (4.5,2.82,-9.25), (30.2,.18,.58), "edge")
    for x, height in ((-9,4.2),(-5,3.66),(2.5,3.79),(8.7,4.17),(14,3.60),(17.6,4.02)):
        place("Beyond the retaining wall", (x,height/2-0.8,-11.35), (4.1,height,1.65), "night_brick",.02)
    remap_model("train-locomotive-passenger-b.glb","Carriage from Kenney passenger coach",
                (6.2,-.31,-6.49),(12.47,3.05,2.66))
    place("Enamel coach lower body", (6.14,.822,-5.08), (11.73,.69,.106), "claret",.024)
    place("Cream coach window band", (6.14,1.61,-5.083), (11.73,.92,.106), "carriage_cream",.024)
    place("Coach rain gutter", (6.14,2.085,-5.078), (11.77,.058,.129), "roof",.014)
    place("Coach side beading", (6.14,1.144,-5.010), (11.75,.029,.046), "brass",.005)
    for index in range(8):
        x = 1.58+1.32*index
        place("Coach window brass sash", (x,1.555,-5.014), (.915,.658,.035), "dark", .031)
        place("Coach window reflected amber", (x,1.555,-4.989), (.798,.533,.018), "smoked_glass", .021)
        place("Coach window reflection", (x+.18,1.657,-4.977), (.028,.23,.006), "window_glint",.002)
        place("Coach sash meeting rail", (x,1.558,-4.967), (.808,.029,.012), "brass", .002)
    for x in (.376,11.98):
        place("Coach vestibule door", (x,1.11,-5.096), (.71,1.71,.063), "claret", .026)
        place("Coach door glass", (x,1.582,-5.052), (.394,.572,.022), "smoked_glass",.024)
        place("Coach door grab iron", (x+.41,1.05,-5.052), (.044,.36,.054), "brass")


def archive_table():
    source = ROOT / "assets/blender/archive_art_pass_03.blend"
    with bpy.data.libraries.load(str(source), link=False) as (available, loaded):
        loaded.objects = ["wooden_table_02"]
    table = loaded.objects[0]
    bpy.context.collection.objects.link(table)
    table.name = "Signal writing desk from office casework table"
    table.parent = None
    table.rotation_euler = (0,0,0)
    table.scale = (1,1,1)
    coords = [corner for corner in table.bound_box]
    lows = [min(v[i] for v in coords) for i in range(3)]
    highs = [max(v[i] for v in coords) for i in range(3)]
    scales = [length/(hi-lo) for length,lo,hi in zip((2.45,.78,.84),lows,highs)]
    table.scale = scales
    table.location = (9.37-(lows[0]+highs[0])*scales[0]/2,
                      -3.49-(lows[1]+highs[1])*scales[1]/2,-lows[2]*scales[2])
    table["station_section"] = section


def build_signal():
    global section
    section = "SignalRoom"
    place("Signal floor", (10.4,-.14,2.2), (6.4,.28,4.4), "walnut")
    for i in range(24):
        place("Signal floorboard seam", (7.26+i*.269,.009,2.2), (.01,.011,4.35), "dark",0)
    hall_wall("Signal west wall",7.2,2.2,4.4,False,3.02)
    hall_wall("Signal end wall",13.6,2.2,4.4,False,3.02)
    hall_wall("Signal rear wall",10.4,4.4,6.4,True,3.02)
    hall_wall("Door left jamb wall",7.67,0,.94,True,3.02)
    hall_wall("Window sill wall",11.65,0,3.9,True,1.08)
    place("Signal room roof", (10.4,3.06,2.2), (6.4,.2,4.4), "dark")
    for x in (8.13,9.76,10.91,12.13,13.57):
        place("Window and door stiles", (x,1.88,0), (.105,1.68,.24), "dark",.012)
    for y in (1.085,1.91,2.61):
        place("Signal sash rail", (11.68,y,0), (3.87,.112,.23), "dark")
    place("Signal head wall", (10.86,2.817,0), (5.51,.431,.24), "brick")
    place("Signal door transom", (8.945,2.31,0), (1.69,.204,.255), "dark")
    ceiling_lamp(10.3,2.65,2.2)
    archive_table()
    place("Open register leather binding", (9.39,.859,3.22), (.585,.038,.384), "leather",.009,.07)
    for x in (9.255,9.535):
        place("Open block register page", (x,.883,3.22), (.264,.027,.345), "paper", .003,.07)
        for i in range(7):
            place("Register ruled ink", (x,.898,3.093+i*.028), (.218,.002,.006), "claret", 0,.07)
    place("Dispatch key", (9.042,.887,3.3), (.155,.028,.032), "brass", .008,.13)
    cylinder("Desk lamp base", (10.26,.88,3.61), .123,.065,"brass")
    cylinder("Desk lamp stem", (10.26,1.087,3.61), .023,.38,"brass")
    cylinder("Desk lamp shade", (10.26,1.285,3.61), .159,.089,"green")
    cylinder("Desk lamp glow", (10.26,1.238,3.61), .125,.023,"opal")
    place("Lever frame foundation", (11.83,.16,3.87), (2.33,.32,.76), "dark")
    for i in range(7):
        x=10.93+i*.30
        place("Signal lever slot", (x,.36,3.84), (.229,.11,.61), "iron")
        lever=place("Mechanical steel lever", (x,.685,3.84), (.037,.65,.061), "steel")
        lever.rotation_euler.x = .18 if i != 3 else -.22
        cylinder("Painted lever grip", (x,.986,3.9 if i != 3 else 3.768), .042,.134,"claret",vertices=14)
        place("Lever number plate", (x,.432,3.548), (.117,.031,.11), "brass")
    place("Interlocking panel frame", (11.91,1.75,4.213), (2.6,1.039,.13), "dark",.023)
    place("Signal panel grey face", (11.91,1.75,4.134), (2.432,.917,.035), "green")
    for y in (1.60,1.89):
        place("Signal panel track diagram", (11.91,y,4.108), (2.12,.034,.014), "carriage_cream")
    for x,y,tint in ((10.97,1.6,"danger"),(11.64,1.89,"amber"),(12.69,1.6,"danger")):
        cylinder("Signal panel indicator", (x,y,4.075), .066,.038,tint,True)
    # Exterior on the east wall, controlled door remains an independent node.
    place("Dispatch cabinet", (13.05,.907,2.26), (.74,1.8,1.29), "walnut", .022)
    door = empty("CabinetDoor", (12.66,.058,1.63))
    closed = [
        place("Cabinet hinged face", (12.621,.908,2.24), (.084,1.67,1.225), "dark",.022),
        place("Cabinet raised panel", (12.566,.905,2.24), (.032,1.397,1.017), "walnut",.012),
        place("Dispatch lock escutcheon", (12.532,1.045,2.746), (.032,.138,.078), "brass",.013),
    ]
    for panel in closed:
        matrix = panel.matrix_world.copy()
        panel.parent = door
        panel.matrix_world = matrix
    place("Ledger display shelf", (12.61,1.16,2.24), (.195,.072,1.155), "dark")
    place("Dispatch ledger", (12.61,1.205,2.38), (.24,.046,.38), "claret",.017)
    poster(8.12,1.78,4.227,.64,.83,-1)
    for i in range(4):
        place("Folded signal notices", (8.58,.835+.016*i,3.63), (.28,.017,.245), "paper",.001,.05*i)
    place("Lever frame cable", (11.6,2.84,4.27), (3.1,.032,.038), "iron",.005)


def brick_finish():
    finish_material("brick", (.15,.14,.13), .93)
    size = 512
    y, x = np.indices((size, size))
    row = y // 64
    shifted_x = x + (row % 2) * 32
    mortar = (y % 64 < 4) | (shifted_x % 64 < 4)
    rng = np.random.default_rng(217)
    luminance = rng.uniform(.79,1.19,(8,9))[row,shifted_x//64] + rng.normal(0,.026,(size,size))
    brick = np.array([.37,.292,.249])
    grout = np.array([.205,.201,.195])
    rgba = np.ones((size,size,4),dtype=np.float32)
    rgba[:,:,:3] = np.where(mortar[:,:,None],grout,brick) * luminance[:,:,None]
    image = bpy.data.images.new("Marrow Fen soot brick",width=size,height=size)
    image.pixels.foreach_set(rgba.flatten())
    image.pack()
    finish = surfaces["brick"]
    texture = finish.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image = image
    finish.node_tree.links.new(texture.outputs["Color"],finish.node_tree.nodes["Principled BSDF"].inputs["Base Color"])


def combine_runtime_meshes():
    groups = defaultdict(list)
    for obj in list(bpy.context.scene.objects):
        if obj.type != 'MESH':
            continue
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        if obj.modifiers:
            bpy.ops.object.convert(target='MESH')
        if obj.parent is None:
            material_key = obj.data.materials[0].name if len(obj.data.materials) == 1 else obj.name
            groups[obj.get("station_section","Station"),material_key].append(obj)
    for (group, name), objects in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        if len(objects) > 1:
            bpy.ops.object.join()
        bpy.context.object.name = f"{group}_{name}"
    for obj in list(bpy.context.scene.objects):
        if obj.type == 'EMPTY' and not obj.children:
            bpy.data.objects.remove(obj, do_unlink=True)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    finish_material("walnut", (.18,.084,.04), image="models/cozy_office_Walnut.png")
    finish_material("dark", (.079,.035,.02), image="models/cozy_office_Dark walnut.png")
    finish_material("plaster", (.41,.31,.19), image="models/cozy_office_Warm plaster.png")
    finish_material("concrete", (.22,.23,.24), .66, image="expedition/utility_kit_Concrete service floor print.png")
    brick_finish()
    finish_material("leather", (.16,.08,.039), image="models/cozy_office_Oxblood leather.png")
    finish_material("paper", (.61,.48,.285), image="models/cozy_office_paper.png")
    for key, color, roughness, metallic, emission in [
        ("iron",(.042,.049,.045),.69,.30,0),("steel",(.29,.30,.32),.43,.52,0),
        ("brass",(.40,.233,.071),.47,.50,0),("green",(.05,.103,.079),.59,.24,0),
        ("enamel",(.035,.064,.052),.66,.13,0),("opal",(1,.63,.26),.38,0,1.45),
        ("danger",(.69,.047,.017),.53,0,.85),("amber",(.71,.274,.048),.51,0,.76),
        ("tile_cream",(.35,.268,.188),.63,0,0),("tile_olive",(.157,.175,.136),.66,0,0),
        ("runner",(.106,.044,.035),.97,0,0),("edge",(.284,.282,.259),.79,0,0),
        ("ochre",(.42,.304,.116),.69,0,0),("roof",(.080,.097,.107),.76,.07,0),
        ("claret",(.192,.046,.048),.56,.15,0),("carriage_cream",(.43,.341,.218),.69,.08,0),
        ("smoked_glass",(.098,.073,.05),.30,.15,.40),("ticket",(.20,.32,.169),.96,0,0),
        ("window_glint",(.25,.17,.084),.23,.2,.39),("old_ink",(.13,.09,.08),.88,0,0),
        ("night_brick",(.048,.049,.058),.96,0,0),
        ("sleepers",(.099,.071,.059),.86,0,0),("ballast",(.049,.056,.065),.92,0,0),
    ]:
        finish_material(key,color,roughness,metallic,emission)
    build_hall()
    build_platform()
    build_signal()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(EDITABLE/"platform_zero.blend"))
    combine_runtime_meshes()
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT/"platform_zero.glb"), export_format="GLB",
                              export_apply=True, export_extras=False)


if __name__ == "__main__":
    build()
