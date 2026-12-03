"""Export the office finish details and refine the existing 3D courtyard collection."""
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_desk_art as art
from generate_office_environment import (
    add_box, add_cylinder, batch_collection, godot_to_blender, line, material_color,
    material_from_image, quad,
)
from make_office_integration_prints import TILES
from build_cozy_office import surveillance_point

ROOT = art.ROOT
SOURCE = ROOT / ".godot/office_integration_sources"
WINDOW_SEED = random.Random(217)


def print_uv(tile, u, v):
    x, y, w, h = TILES[tile]
    return ((x + 2 + u * (w-4)) / 1024, 1 - (y + 2 + (1-v)*(h-4)) / 1024)


def print_face(name, tile, at, right, up, material):
    obj = quad(name, at, right, up, material)
    for point in obj.data.uv_layers.active.data:
        point.uv = print_uv(tile, *point.uv)
    return obj


def plaster_frame(name, tile, at, width, height, m, across_x=True, margin=.032):
    x,y,z = at
    dims = (width+margin,height+margin,.029) if across_x else (.029,height+margin,width+margin)
    moulding = add_box(name+" walnut frame",at,dims,m["wood"],.008)
    art.wood_grain(moulding,m["wood"])
    exposed = (x,y,z+.015) if across_x else (x-.015,y,z)
    right = (width,0,0) if across_x else (0,0,width)
    print_face(name,tile,exposed,right,(0,height,0),m["print"])


def clock(m):
    x,y,z = 9.414,2.155,.73
    frame = add_cylinder("Annex clock dark bronze bezel", (x,y,z), .187, .039,m["brass"],36)
    frame.rotation_euler.y = math.pi/2
    points = [godot_to_blender(0,0,0)]
    for minute in range(36):
        angle = minute*math.tau/36
        points.append(godot_to_blender(0,.170*math.cos(angle),.170*math.sin(angle)))
    faces = [(0,(minute+1)%36+1,minute+1) for minute in range(36)]
    data = bpy.data.meshes.new("Ivory clock dial")
    data.from_pydata(points, [], faces)
    data.update()
    data.materials.append(m["print"])
    layer = data.uv_layers.new()
    for face in data.polygons:
        for idx in face.loop_indices:
            p = points[data.loops[idx].vertex_index]
            layer.data[idx].uv = print_uv("clock",.5-p.y/.34,.5+p.z/.34)
    dial = bpy.data.objects.new(data.name,data)
    bpy.context.collection.objects.link(dial)
    dial.location=godot_to_blender(x-.021,y,z)


def furnishings(m):
    plaster_frame("Annex lintel plaque","transom",(4.072,2.716,.46),1.86,.192,m,False,.028)
    plaster_frame("East passage directory","directory",(9.419,1.735,.73),.706,.262,m,False)
    add_box("Stockroom return plaster",(5.255,1.46,-.58),(2.11,2.92,.13),m["wall"])
    add_box("Stockroom return walnut panel",(5.255,.482,-.502),(2.11,.964,.025),m["wood"],.006)
    add_box("Stockroom return cap rail",(5.255,.983,-.48),(2.11,.055,.059),m["wood"],.007)
    add_box("Stockroom return base rail",(5.255,.069,-.48),(2.11,.112,.052),m["wood"],.008)
    for x in (4.244,6.263):
        add_box("Stockroom wood trim",(x,1.435,-.493),(.084,2.87,.066),m["wood"],.007)
    add_box("Dark glazing behind supply screen",(7.831,1.614,-.645),(3.13,1.764,.036),m["glass"],.004)
    plaster_frame("District newspaper clipping","news",(4.63,1.75,-.493),.422,.565,m)
    plaster_frame("Winter courtyard print","street",(5.272,1.637,-.493),.545,.36,m)
    plaster_frame("Filed survey photograph","survey",(5.92,1.603,-.493),.390,.297,m)
    clock(m)
    for x in (4.994,5.563):
        line("Brass light bracket",[(x,2.289,-.51),(x,2.329,-.423),(x,2.311,-.366)],.009,m["brass"])
    add_box("Picture light rail",(5.279,2.306,-.359),(.861,.042,.081),m["brass"],.009)
    add_box("Picture light diffuser",(5.279,2.283,-.359),(.805,.008,.047),m["glow"],.001)
    add_box("Annex clock lamp",(9.391,2.429,.73),(.118,.118,.345),m["brass"],.014)
    add_box("Clock lamp frosted glass",(9.327,2.425,.73),(.041,.082,.310),m["glow"],.012)
    x,z=-2.582,1.644
    for item, y, width, depth, material, angle in [
        ("Unsorted correspondence",.489,.157,.196,m["paper"],-11),
        ("Manila filing folder",.496,.166,.208,m["card"],-7),
        ("Office receipt",.502,.104,.109,m["paper"],-7),
    ]:
        add_box(item,(x,y,z),(width,.005,depth),material,.0009,yaw=angle)
    heading = print_face("Folder cover slip","file",(x,.506,z),
                         (.087,0,0),(0,0,-.092),m["print"])
    heading.rotation_euler.z=math.radians(-7)
    quad("Worn wool passage runner",(2.77,.013,.67),(2.47,0,0),(0,0,-.87),m["rug"])
    for direction in (-1,1):
        for i in range(21):
            x=2.77+direction*(1.244 + .003*(i%3))
            z=.67+(i-10)*.039
            add_box("Runner end thread",(x,.009,z),(.051,.004,.022),m["thread"])


def reuse_meshes(source, prefix, collection, center, form):
    with bpy.data.libraries.load(str(ROOT/f"assets/blender/{source}.blend")) as (library, request):
        request.objects = [name for name in library.objects if name.startswith(prefix)]
    kept = request.objects
    if not kept:
        raise ValueError(f"{prefix} is missing from {source}")
    for obj in kept:
        collection.objects.link(obj)
    bpy.context.view_layer.update()
    matrices = {obj: form @ obj.matrix_world for obj in kept}
    points = [matrices[obj] @ Vector(point) for obj in kept for point in obj.bound_box]
    minimum = Vector(tuple(min(p[axis] for p in points) for axis in range(3)))
    maximum = Vector(tuple(max(p[axis] for p in points) for axis in range(3)))
    anchor = Vector(((minimum.x+maximum.x)/2, (minimum.y+maximum.y)/2, minimum.z))
    shift = Matrix.Translation(godot_to_blender(*center)-anchor)
    for obj in kept:
        obj.parent = None
        obj.matrix_world = shift @ matrices[obj]


def table_print(name, at, dimensions, material, angle=0, tile=None):
    width, depth = dimensions
    if tile:
        sheet = print_face(name,tile,at,(width,0,0),(0,0,-depth),material)
    else:
        sheet = quad(name,at,(width,0,0),(0,0,-depth),material)
    sheet.rotation_euler.z = math.radians(angle)


def casework_table(collection, m):
    top = .804
    reuse_meshes("archive_art_pass_03","wooden_table_02",collection,(.18,.002,.46),
                 art.turn(0,scale=(1.666,1.474,1)))
    reuse_meshes("cctv_art_pass_02","industrial_pipe_lamp",collection,(.87,top,.225),art.turn(118))
    reuse_meshes("desk_art_pass_01","binder_notebook",collection,(-.57,top,.179),
                 art.turn(-101,scale=(.78,.78,.78)))
    art.focus(collection)
    add_box("Deep green desk blotter",(.02,top+.003,.54),(1.09,.008,.66),m["blotter"],.008)
    add_box("Folded workshop plan underlay",(-.18,top+.011,.50),(.541,.005,.382),m["paper"],.0015,yaw=4)
    table_print("Workshop camera coverage map",(-.18,top+.014,.50),(.538,.374),m["plan"],4)
    x,z=.55,.70
    for i,(size,height,material) in enumerate([
        ((.347,.254),.004,m["folio"]),((.323,.227),.016,m["paper"]),
        ((.308,.213),.027,m["paper"]),((.353,.252),.036,m["folio"]),
    ]):
        add_box("Working evidence folio" if i==3 else "Filed notes",(x+i*.002,top+height,z),
                (size[0],.008,size[1]),material,.004,yaw=-8+i)
    table_print("Folio filing label",(.546,top+.043,.695),(.201,.116),m["print"],-5,"file")
    for i in range(3):
        add_box("Workshop source copies",(.25+.014*i,top+.006*(i+1),.183+.014*i),
                (.257,.005,.207),m["paper"],.0015,yaw=5+i)
    table_print("Photograph duplicate in envelope",(.263,top+.027,.196),(.213,.134),m["photo"],8)
    line("Used pencil",[(-.435,top+.023,.745),(-.265,top+.023,.817)],.0042,m["brass"])
    line("Map measuring edge",[(.045,top+.041,.354),(.365,top+.04,.403)],.008,m["wood"])


def floor_contacts(material):
    for place, at, size in [
        ("Settee",(-3.65,1.64),(.94,2.18)), ("Coffee table",(-2.32,1.48),(.66,1.12)),
        ("Detective desk",(-3.58,-1.64),(1.16,2.21)), ("Detective chair",(-2.69,-1.805),(.71,.68)),
        ("Case cabinet",(-1.81,-3.01),(.90,.50)), ("Control bench",(surveillance_point((7.03,0,0))[0],-2.84),(2.98,.90)),
        ("Surveillance chair",(1.67,-1.448),(.68,.68)), ("Equipment rack",(3.60,-2.91),(.64,.54)),
        ("Library wall",(7.29,5.03),(3.98,.67)), ("Reading table",(7.55,3.88),(1.37,.81)),
        ("Reading chair",(7.37,2.72),(.80,.78)), ("Workshop files",(9.005,2.42),(.81,1.40)),
        ("Glazed archive cabinet",(4.535,4.355),(.67,1.59)), ("Casework table",(.18,.46),(2.20,1.07)),
    ]:
        quad(place+" contact",(at[0],.018,at[1]),(size[0],0,0),(0,0,-size[1]),material)


def map_window_tiles(obj):
    mesh = obj.data
    uv = mesh.uv_layers.new(name="UVMap")
    seed = mesh.uv_layers.new(name="Window Identity")
    for face in mesh.polygons:
        points = [mesh.vertices[i].co for i in face.vertices]
        x0,x1 = min(p.x for p in points),max(p.x for p in points)
        y0,y1 = min(p.y for p in points),max(p.y for p in points)
        z0,z1 = min(p.z for p in points),max(p.z for p in points)
        varied = WINDOW_SEED.random()
        for index in face.loop_indices:
            point = mesh.vertices[mesh.loops[index].vertex_index].co
            u = (point.x-x0)/(x1-x0) if x1-x0>y1-y0 else (point.y-y0)/(y1-y0)
            uv.data[index].uv = (u,(point.z-z0)/(z1-z0))
            seed.data[index].uv = (varied, 0.5)


def skyline(city):
    art.focus(city)
    facades = [bpy.data.materials[f"Night facade {n}"] for n in range(5)]
    roof = bpy.data.materials["City parapet"]
    glows = [bpy.data.materials[f"City window {n}"] for n in range(6)]
    # New service floors and setbacks sit on the existing volumes.
    for x, z, width, depth, bottom, height, mat in [
        (3.23,12.20,1.33,1.54,3.21,.71,2),
        (9.44,8.94,1.23,1.35,2.44,1.16,1),
        (-1.16,19.32,1.36,2.10,8.59,2.17,4),
        (7.31,21.74,2.38,2.11,13.00,1.73,0),
        (3.31,38.65,1.59,2.82,21.10,2.98,3),
        (12.68,54.15,3.34,2.92,-7.20,34.17,1),
        (-7.92,59.84,3.75,4.53,-7.20,39.72,2),
        (-8.53,60.43,1.15,1.41,32.52,3.55,4),
    ]:
        top = bottom+height
        add_box("City roof setback",(x,bottom+height/2,z),(width,height,depth),facades[mat],.014)
        add_box("Thin roof edge",(x,top+.028,z),(width+.096,.071,depth+.081),roof,.006)
        if z<43:
            rows=max(1,int(height/.93))
            for row in range(rows):
                y=top-.34-row*.77
                for col in (-.26,.24):
                    pane=quad("City roof window",(x+width*col,y,z-depth/2-.01),(-.28,0,0),(0,.33,0),
                              glows[(mat+row)%len(glows)])
                    seed=pane.data.uv_layers.new(name="Window Identity")
                    window_id=WINDOW_SEED.random()
                    for point in seed.data:
                        point.uv=(window_id,.5)
        elif width>2:
            for row in range(7):
                y=top-1.1-row*1.84
                for col in (-.27,0,.27):
                    if WINDOW_SEED.random()<.43:
                        continue
                    pane=quad("Distant high-window",(x+width*col,y,z-depth/2-.013),(-.31,0,0),(0,.61,0),
                              glows[1+row%4])
                    seed=pane.data.uv_layers.new(name="Window Identity")
                    window_id=WINDOW_SEED.random()
                    for point in seed.data:
                        point.uv=(window_id,.5)
    for obj in city.objects:
        if obj.name.startswith("City window tiles"):
            map_window_tiles(obj)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(str(ROOT/"assets/blender/cozy_office.blend"),link=False) as (_, source):
        source.collections=["Beside the city"]
    city=source.collections[0]
    bpy.context.scene.collection.children.link(city)
    city.name="Rain city silhouettes"
    m = {
        "wood": material_from_image("Walnut frames",art.image(ROOT/"assets/models/cozy_office_Dark walnut.png"),.64),
        "brass": material_color("Old bronze clock rim",(.30,.21,.112),.51,.57),
        "glow": material_color("Frosted warm opal",(.70,.54,.34),.67,0, .94),
        "paper": material_color("Cream receipt paper",(.53,.45,.33),.90),
        "card": material_color("Manila transfer stock",(.37,.27,.14),.92),
        "wall": material_from_image("Stockroom olive plaster",art.image(ROOT/"assets/models/cozy_office_Olive plaster.png"),.95),
        "glass": material_color("Smoked supply glazing",(.047,.069,.056),.56,.12),
        "blotter": material_color("Dark olive worktable felt",(.064,.084,.070),.94),
        "folio": material_color("Bordeaux correspondence linen",(.19,.065,.057),.93),
        "plan": material_from_image("Workshop plan print",art.image(ROOT/"assets/textures/workshop_route_plan.png"),.92),
        "photo": material_from_image("Filed enclosure duplicate",art.image(ROOT/"assets/textures/broken_display/client_latch.png"),.91),
        "thread": material_color("Frayed runner fringe",(.255,.16,.109),.96),
        "print": material_from_image("Office paper and brass plate print",art.image(SOURCE/"office_ephemera.jpg"),.89),
        "rug": material_from_image("Faded wool runner",art.image(SOURCE/"annex_runner.jpg"),.97),
        "shadow": material_color("Contact soft shadow",(.04,.028,.02),1),
    }
    trim=art.group("Office details")
    furnishings(m)
    shadows=art.group("Office contacts")
    floor_contacts(m["shadow"])
    table=art.group("Shared investigation table")
    casework_table(table,m)
    skyline(city)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"assets/blender/office_integration.blend"))
    for collection in (trim,shadows,table,city):
        batch_collection(collection)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/"assets/models/office_integration.glb"),export_format="GLB",
                              export_animations=False)


if __name__=="__main__":
    main()
