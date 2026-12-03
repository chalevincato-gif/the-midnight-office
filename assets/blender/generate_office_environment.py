"""Authored detective-office environment for DETECTIVE: CASEWORK.

Run with Blender 5.2 in the project root:
    blender --background --python assets/blender/generate_office_environment.py

Coordinates in this file are Godot metres (X right, Y up, Z toward the entrance).
The glTF exporter converts Blender Z-up into that frame.
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GLB_PATH = os.path.join(ROOT, "assets", "models", "office_environment.glb")
BLEND_PATH = os.path.join(ROOT, "assets", "blender", "office_environment.blend")
LAYOUT_PATH = os.path.join(ROOT, "scenes", "game", "OfficeLayout.tscn")
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(__file__))
import office_surface_art as art

# Interior walkable bounds. Walls extend outward by WALL.
IX = 4.20
IZ = 3.30
WALL_H = 2.95
WALL_T = 0.16

COLLIDERS = []
STATIONS = []


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def godot_to_blender(x: float, y: float, z: float) -> Vector:
    return Vector((x, -z, y))


def new_image(name: str, width: int, height: int, color: np.ndarray) -> bpy.types.Image:
    image = bpy.data.images.new(name, width=width, height=height, alpha=False)
    rgba = np.empty((height, width, 4), dtype=np.float32)
    rgba[:, :, 0:3] = np.clip(color, 0.0, 1.0)
    rgba[:, :, 3] = 1.0
    image.pixels.foreach_set(rgba.reshape(-1))
    image.pack()
    return image


def noise(xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
    xi = xs.astype(np.int32)
    yi = ys.astype(np.int32)
    n = (xi * np.int32(374761393) + yi * np.int32(668265263) + np.int32((seed * 1442695041) & 0x7FFFFFFF)) & np.int32(0x7FFFFFFF)
    n = (n ^ (n >> np.int32(13))) * np.int32(1274126177) & np.int32(0x7FFFFFFF)
    return (n & np.int32(1023)).astype(np.float32) / 1023.0


def paint_image(name: str, tint: tuple[float, float, float]) -> bpy.types.Image:
    size = 256
    ys, xs = np.mgrid[0:size, 0:size]
    blot = noise(xs // 6, ys // 6, 11)
    fine = noise(xs, ys, 19)
    value = 0.9 + 0.08 * blot + 0.04 * fine
    color = np.stack([value * tint[0], value * tint[1], value * tint[2]], axis=-1)
    return new_image(name, size, size, color)


def leather_image(name: str, tint: tuple[float, float, float]) -> bpy.types.Image:
    size = 256
    ys, xs = np.mgrid[0:size, 0:size]
    crease = 0.5 + 0.5 * np.sin(xs * 0.11 + ys * 0.04)
    blot = noise(xs // 5, ys // 5, 23)
    value = 0.78 + 0.16 * blot + 0.08 * crease
    color = np.stack([value * tint[0], value * tint[1], value * tint[2]], axis=-1)
    return new_image(name, size, size, color)


def cork_image() -> bpy.types.Image:
    size = 256
    ys, xs = np.mgrid[0:size, 0:size]
    speck = noise(xs, ys, 31)
    blot = noise(xs // 4, ys // 4, 37)
    value = 0.75 + 0.25 * speck * blot
    color = np.stack([value * 0.72, value * 0.52, value * 0.32], axis=-1)
    return new_image("cork", size, size, color)


def paper_image() -> bpy.types.Image:
    width, height = 256, 256
    ys, xs = np.mgrid[0:height, 0:width]
    lines = np.where(np.mod(ys, 14) < 1.0, 0.86, 1.0)
    fiber = 0.96 + 0.04 * noise(xs, ys, 41)
    value = lines * fiber
    color = np.stack([value * 0.86, value * 0.78, value * 0.62], axis=-1)
    return new_image("paper", width, height, color)


def set_socket(node: bpy.types.Node, names: tuple[str, ...], value) -> None:
    for name in names:
        socket = node.inputs.get(name)
        if socket is not None:
            socket.default_value = value
            return
    raise KeyError(names)


def material_from_image(name: str, image: bpy.types.Image, roughness: float, metallic: float = 0.0, emission: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    set_socket(bsdf, ("Roughness",), roughness)
    set_socket(bsdf, ("Metallic",), metallic)
    if emission > 0.0:
        emit = nodes.new("ShaderNodeTexImage")
        emit.image = image
        links.new(emit.outputs["Color"], bsdf.inputs["Emission Color"])
        set_socket(bsdf, ("Emission Strength",), emission)
    return mat


def material_color(name: str, color: tuple[float, float, float], roughness: float, metallic: float = 0.0, emission: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    set_socket(bsdf, ("Base Color",), (*color, 1.0))
    set_socket(bsdf, ("Roughness",), roughness)
    set_socket(bsdf, ("Metallic",), metallic)
    if emission > 0.0:
        set_socket(bsdf, ("Emission Color",), (*color, 1.0))
        set_socket(bsdf, ("Emission Strength",), emission)
    return mat


def select_only(obj: bpy.types.Object) -> None:
    for selected in bpy.context.selected_objects:
        selected.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def finish_mesh(obj: bpy.types.Object, material: bpy.types.Material, bevel: float, uv: tuple[float, float]) -> None:
    select_only(obj)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0.0:
        modifier = obj.modifiers.new("Bevel", "BEVEL")
        modifier.width = bevel
        modifier.segments = 1 if bevel < .005 else 2
        modifier.limit_method = "ANGLE"
        modifier.angle_limit = math.radians(35.0)
        bpy.ops.object.modifier_apply(modifier="Bevel")
        for face in obj.data.polygons:
            face.use_smooth = True
        normal = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        bpy.ops.object.modifier_apply(modifier=normal.name)
    if material is not None:
        obj.data.materials.append(material)
    uv_layer = obj.data.uv_layers.active
    if uv_layer is not None and uv != (1.0, 1.0):
        for loop in uv_layer.data:
            loop.uv.x *= uv[0]
            loop.uv.y *= uv[1]


def add_box(name: str, center: tuple[float, float, float], size: tuple[float, float, float], material: bpy.types.Material, bevel: float = 0.0, uv: tuple[float, float] = (1.0, 1.0), yaw: float = 0.0) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=godot_to_blender(*center))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[2], size[1])
    obj.rotation_euler[2] = math.radians(-yaw)
    layer = obj.data.uv_layers.active
    for polygon in obj.data.polygons:
        axes = [axis for axis in range(3) if abs(polygon.normal[axis]) < .5]
        for index in polygon.loop_indices:
            v = obj.data.vertices[obj.data.loops[index].vertex_index].co
            layer.data[index].uv = (v[axes[0]] + .5, v[axes[1]] + .5)
    finish_mesh(obj, material, bevel, uv)
    return obj


def add_cylinder(name: str, center: tuple[float, float, float], radius: float, height: float, material: bpy.types.Material, vertices: int = 12) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=1.0, depth=1.0, location=godot_to_blender(*center))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (radius, radius, height)
    finish_mesh(obj, material, 0.0, (1.0, 1.0))
    return obj


def add_collider(name: str, center: tuple[float, float, float], size: tuple[float, float, float]) -> None:
    COLLIDERS.append({
        "name": name,
        "position": [round(center[0], 3), round(center[1], 3), round(center[2], 3)],
        "size": [round(size[0], 3), round(size[1], 3), round(size[2], 3)],
    })


def add_station(name: str, station_id: str, display: str, center: tuple[float, float, float], size: tuple[float, float, float]) -> None:
    STATIONS.append({
        "name": name,
        "id": station_id,
        "display": display,
        "position": [round(v, 3) for v in center],
        "size": [round(v, 3) for v in size],
    })


def textured(name, pixels, roughness, emission=0.0):
    height, width, _ = pixels.shape
    return material_from_image(name, new_image(name, width, height, pixels), roughness, 0, emission)


def build_materials():
    return {
        "wood": textured("Walnut", art.wood(512, 256, (.415, .252, .168)), .45),
        "dark": textured("Dark walnut", art.wood(512, 256, (.33, .195, .128)), .53),
        "edge": textured("Oiled walnut", art.wood(512, 256, (.485, .290, .185)), .41),
        "floor": textured("Oak planks", art.wood(512, 256, (.495, .355, .248), True), .51),
        "wall": material_from_image("Olive plaster", paint_image("Olive plaster", (.305, .337, .29)), .91),
        "ceiling": material_from_image("Warm plaster", paint_image("Warm plaster", (.44, .395, .34)), .94),
        "leather": material_from_image("Oxblood leather", leather_image("Oxblood leather", (.48, .237, .192)), .55),
        "cork": material_from_image("Cork", cork_image(), .91),
        "paper": material_from_image("Office paper", paper_image(), .90),
        "street_print": textured("Downtown survey", art.framed_print(False), .85),
        "floor_plan": textured("Workshop plan", art.framed_print(True), .88),
        "memo": textured("Typed memo", art.memo(), .87),
        "rug": textured("Burgundy wool", art.rug(), .96),
        "city": textured("Rain through glass", art.city(), .58, 1.45),
        **{f"screen{i}": textured(f"Monitor {i}", art.archive_still(i, False), .4, 1.05) for i in range(4)},
        **{f"photo{i}": textured(f"Archive print {i}", art.archive_still(i + 4, True), .75) for i in range(4)},
        "brass": material_color("Aged brass", (.48, .29, .11), .41, .42),
        "metal": material_color("Olive enamel", (.108, .127, .100), .62, .14),
        "black": material_color("Bakelite", (.037, .047, .047), .48, .07),
        "shade": material_color("Amber parchment", (.87, .46, .21), .75, 0, 1.30),
        "bulb": material_color("Lamp diffuser", (1, .78, .49), .6, 0, 2.25),
        "green": material_color("Banker's glass", (.033, .245, .128), .31, .02, .45),
        "pin": material_color("Oxide red", (.48, .031, .022), .72),
        "red": material_color("Burgundy cloth", (.255, .072, .066), .91),
        "navy": material_color("Blue book cloth", (.082, .135, .190), .92),
        "linen": material_color("Faded ochre cloth", (.36, .260, .155), .94),
        "cream": material_color("Ivory ceramic", (.62, .53, .395), .56),
    }


def quad(name, center, right, up, mat, repeat=(1, 1)):
    """Build a face with explicit UV axes and no generated cube atlas."""
    h, v = Vector(right) * .5, Vector(up) * .5
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([godot_to_blender(*p) for p in (-h-v, h-v, h+v, -h+v)], [], [(0, 1, 2, 3)])
    mesh.update()
    for loop, pair in zip(mesh.uv_layers.new().data, ((0, 0), (repeat[0], 0), repeat, (0, repeat[1]))):
        loop.uv = pair
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = godot_to_blender(*center)
    obj.data.materials.append(mat)
    return obj


def lathe(name, center, profile, mat, segments=24):
    """Turn a radial profile about the vertical axis."""
    verts = [(r * math.cos(a * math.tau / segments), r * math.sin(a * math.tau / segments), y)
             for y, r in profile for a in range(segments)]
    faces = []
    for ring in range(len(profile) - 1):
        for a in range(segments):
            b = (a + 1) % segments
            i, j = ring * segments, (ring + 1) * segments
            faces.append((i + a, i + b, j + b, j + a))
    faces += [tuple(reversed(range(segments))), tuple(range(len(verts) - segments, len(verts)))]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = godot_to_blender(*center)
    obj.data.materials.append(mat)
    for face in mesh.polygons[:-2]:
        face.use_smooth = True


def line(name, points, radius, mat):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 0
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, pos in zip(spline.points, points):
        point.co = (*godot_to_blender(*pos), 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)


def frame(name, center, w, h, d, rail, mat):
    x, y, z = center
    for sign in (-1, 1):
        add_box(name + " rail", (x, y + sign * (h-rail)/2, z), (w, rail, d), mat, .004)
        add_box(name + " stile", (x + sign * (w-rail)/2, y, z), (rail, h-2*rail, d), mat, .004)


def build_shell(m):
    width, depth = 2*(IX+WALL_T), 2*(IZ+WALL_T)
    quad("Oak floor", (0, 0, 0), (width, 0, 0), (0, 0, -depth), m["floor"], (3, 5))
    add_collider("Floor", (0, -.04, 0), (width, .08, depth))
    quad("Plaster ceiling", (0, WALL_H, 0), (width, 0, 0), (0, 0, depth), m["ceiling"], (3, 3))
    add_collider("Ceiling", (0, WALL_H+.04, 0), (width, .08, depth))
    for name, center, size in [
        ("BackWall", (0, WALL_H/2, -IZ-WALL_T/2), (width, WALL_H, WALL_T)),
        ("EntranceWall", (0, WALL_H/2, IZ+WALL_T/2), (width, WALL_H, WALL_T)),
        ("RightWall", (IX+WALL_T/2, WALL_H/2, 0), (WALL_T, WALL_H, depth)),
    ]:
        add_box(name, center, size, m["wall"], uv=(3, 2))
        add_collider(name, center, size)
    for name, y0, y1, z0, z1 in [
        ("WindowApron", 0, 1.04, -depth/2, depth/2),
        ("WindowHeader", 2.53, WALL_H, -depth/2, depth/2),
        ("WindowJambBack", 1.04, 2.53, -depth/2, -2.81),
        ("WindowJambFront", 1.04, 2.53, -.43, depth/2),
    ]:
        center = (-IX-WALL_T/2, (y0+y1)/2, (z0+z1)/2)
        size = (WALL_T, y1-y0, z1-z0)
        add_box(name, center, size, m["wall"])
        add_collider(name, center, size)
    add_collider("Glazing", (-IX-.043, 1.785, -1.62), (.025, 1.502, 2.392))
    for side, length in enumerate((8.4, 8.4, 6.6, 6.6)):
        def piece(name, along, y, inset, w, h, d, mat, bevel=0):
            if side < 2:
                return add_box(name, (along, y, (-1 if side == 0 else 1)*(IZ-inset)), (w,h,d), mat, bevel)
            return add_box(name, ((-1 if side == 2 else 1)*(IX-inset), y, along), (d,h,w), mat, bevel)
        piece("Wainscot backing", 0, .478, .017, length-.02, .957, .032, m["dark"])
        for y,h,d in ((.048,.096,.058),(.106,.025,.063),(.936,.069,.064),(.979,.024,.072),
                      (2.892,.116,.078),(2.833,.029,.064)):
            piece("Profiled cornice or skirting", 0, y, d/2, length-.02, h, d, m["wood"], .005)
        count = 9 if side < 2 else 7
        pitch = length/count
        for i in range(count):
            a = -length/2+(i+.5)*pitch
            piece("Raised walnut field", a,.500,.029,pitch-.19,.675,.026,m["wood"],.011)
            for sign in (-1,1):
                piece("Panel stile", a+sign*(pitch-.116)/2,.500,.041,.022,.742,.018,m["edge"],.002)
                piece("Panel rail", a,.500+sign*.371,.041,pitch-.094,.023,.018,m["edge"],.002)
    for x in (-2.53,0,2.53):
        add_box("Ceiling beam", (x,2.89,0), (.15,.12,6.54), m["dark"], .009)
    for z in (-2.48,0,2.48):
        add_box("Cross beam", (0,2.907,z), (8.35,.086,.12), m["wood"], .006)
    quad("Woven burgundy rug", (.08,.006,-.01), (3.86,0,0), (0,0,-4.48), m["rug"])
    for z in (-2.269,2.249):
        for i in range(57):
            add_box("Rug fringe", (.08-1.86+.0664*i,.005,z), (.027,.005,.055), m["linen"])


def build_window(m):
    x,z = -IX,-1.62
    quad("Rain and city", (x-.031,1.785,z), (0,0,-2.38), (0,1.49,0), m["city"])
    for y in (1.049,2.525):
        add_box("Window casing rail", (x+.018,y,z), (.13,.104,2.53), m["dark"],.007)
    add_box("Heavy window sill", (x+.065,1.024,z), (.29,.061,2.61), m["edge"],.011)
    for offset in (-1.216,-.397,.397,1.216):
        add_box("Window stile", (x+.014,1.785,z+offset), (.115,1.49,.072), m["wood"],.006)
    add_box("Window meeting rail", (x+.017,1.735,z), (.095,.065,2.41), m["wood"],.004)
    for i in range(7):
        add_box("Venetian blind", (x+.087,2.464-i*.046,z), (.105,.022,2.36), m["dark"],.003)
    for offset in (-.96,.96):
        line("Blind cord", [(x+.137,2.49,z+offset),(x+.137,2.09,z+offset)], .003, m["linen"])
    door_x = -.99
    add_box("Closed panelled door", (door_x,1.155,IZ-.055), (1.06,2.31,.10), m["dark"],.012)
    add_collider("DoorLeaf", (door_x,1.155,IZ-.055), (1.06,2.31,.10))
    frame("Entrance architrave", (door_x,1.223,IZ-.095), 1.235,2.45,.09,.084,m["wood"])
    for y,h in ((.51,.70),(1.54,1.08)):
        add_box("Door raised field", (door_x,y,IZ-.112), (.77,h,.027), m["wood"],.012)
        frame("Door panel bead", (door_x,y,IZ-.134), .76,h,.024,.032,m["edge"])
    add_box("Brass nameplate", (door_x,1.82,IZ-.150), (.34,.11,.018),m["brass"],.006)
    add_box("Door escutcheon", (door_x+.42,1.03,IZ-.132), (.065,.166,.027),m["brass"],.007)
    add_box("Door lever", (door_x+.362,1.073,IZ-.177), (.144,.035,.054),m["brass"],.011)


def build_desk(m):
    x,z = -3.58,-1.64
    add_box("Desk top", (x,.762,z), (.87,.075,2.10),m["edge"],.019)
    add_box("Desk top moulding", (x,.715,z), (.831,.041,2.043),m["dark"],.012)
    add_box("Inset leather writing surface", (x+.052,.805,z), (.57,.010,1.05),m["leather"],.004)
    add_collider("DeskTop", (x,.761,z), (.87,.078,2.10))
    for sign in (-1,1):
        pz = z+sign*.755
        add_box("Desk pedestal", (x-.023,.35,pz), (.72,.70,.494),m["dark"],.016)
        add_box("Desk plinth", (x-.006,.055,pz), (.758,.101,.53),m["wood"],.012)
        add_collider(f"DeskPedestal{sign+1}", (x+.008,.35,pz), (.788,.70,.53))
        for y in (.205,.385,.565):
            add_box("Recessed desk drawer", (x+.353,y,pz), (.052,.154,.431),m["wood"],.009)
            add_box("Desk drawer bail", (x+.391,y,pz), (.044,.023,.132),m["brass"],.007)
    add_box("Desk modesty board", (x-.323,.431,z), (.037,.48,1.11),m["dark"],.007)
    add_collider("DeskModesty", (x-.323,.431,z), (.037,.48,1.11))
    for i in range(3):
        add_box("Case folder stack", (x+.134,.811+.012*i,z+.36+.016*i), (.313,.012,.272),
                m["paper" if i == 1 else "linen"],.002,yaw=8-i*7)
    lx,lz = x-.230,z-.815
    lathe("Banker's lamp foot", (lx,.80,lz), [(0,.117),(.022,.117),(.043,.083),(.058,.037)],m["brass"])
    line("Banker's lamp arm", [(lx,.845,lz),(lx,1.13,lz),(lx+.032,1.232,lz),
         (lx+.079,1.285,lz),(lx+.165,1.285,lz)],.016,m["brass"])
    add_box("Banker's green shade", (lx+.176,1.247,lz), (.194,.105,.386),m["green"],.041)
    add_box("Banker's diffuser", (lx+.176,1.198,lz), (.168,.018,.351),m["bulb"],.006)

    mx = x-.199
    add_box("Desk CRT cabinet", (mx,1.103,z-.267), (.260,.398,.547),m["black"],.034)
    add_box("Desk CRT bezel", (mx+.134,1.109,z-.267), (.039,.348,.500),m["metal"],.016)
    quad("Desk CRT glass", (mx+.156,1.119,z-.267), (0,0,-.436),(0,.267,0),m["screen0"])
    add_box("Desk CRT swivel base", (mx,.868,z-.267), (.222,.118,.332),m["black"],.021)
    add_box("Desk keyboard", (x+.199,.822,z-.274), (.138,.034,.373),m["black"],.008)
    for row in range(4):
        for col in range(16):
            add_box("Keyboard key cap", (x+.150+.028*row,.843,z-.439+col*.022),
                    (.018,.008,.016),m["metal"])
    add_box("Desk mouse", (x+.235,.827,z+.016), (.087,.039,.051),m["black"],.016)
    add_station("MainDesk","main_desk","MAIN DESK",(-3.17,1.115,z-.26),(.38,.60,.80))


def build_telephone(m):
    x, z = -3.425, -.855
    add_station("Telephone", "telephone", "TELEPHONE", (-3.18, .964, z), (.32, .318, .42))
    add_box("Bakelite telephone body", (x,.853,z), (.272,.108,.338),m["black"],.033)
    add_box("Rotary dial casing", (x+.046,.911,z), (.152,.018,.152),m["brass"],.03)
    add_cylinder("Rotary dial", (x+.046,.928,z),.068,.022,m["black"],24)
    add_cylinder("Rotary dial centre", (x+.046,.944,z),.024,.012,m["cream"],18)
    for i in range(10):
        angle = math.tau*i/10
        add_cylinder("Dial recess", (x+.046+.049*math.cos(angle),.941,z+.049*math.sin(angle)),.009,.004,m["cream"],10)
    line("Shaped handset", [(x-.101,.955,z-.147),(x-.112,.980,z-.078),(x-.115,.985,z),
         (x-.112,.980,z+.078),(x-.101,.955,z+.147)],.025,m["black"])
    for sign in (-1,1):
        add_box("Handset receiver cap", (x-.096,.943,z+sign*.142), (.066,.048,.065),m["black"],.017)
    cord = [(x-.130-k*.0041,.826+.014*math.cos(k*.87),z+.104+.014*math.sin(k*.87)) for k in range(37)]
    line("Telephone coil", cord,.0037,m["black"])


def build_chair(m):
    x,z = -2.78,-1.92
    add_box("Chair seat leather", (x,.469,z), (.501,.112,.554),m["leather"],.048)
    add_box("Chair seat rail", (x,.410,z), (.451,.048,.511),m["wood"],.01)
    add_box("Chair back leather", (x+.211,.755,z), (.122,.536,.527),m["leather"],.051)
    for a in (-.191,.191):
        line("Bentwood chair frame", [(x+.233,.031,z+a),(x+.149,.38,z+a),
             (x+.170,.63,z+a),(x+.231,.981,z+a)],.025,m["wood"])
        line("Chair front leg", [(x-.207,.031,z+a),(x-.172,.424,z+a)],.022,m["wood"])
    add_collider("ChairSeat", (x,.271,z),(.505,.542,.555))
    add_collider("ChairBack", (x+.215,.746,z),(.123,.55,.527))


def build_board(m):
    x,y,z = -.78,1.763,-IZ+.078
    add_box("Corkboard chassis", (x,y,z), (2.53,1.35,.081),m["dark"],.014)
    quad("Cork tile", (x,y,z+.047), (2.394,0,0),(0,1.21,0),m["cork"],(3,2))
    frame("Corkboard walnut frame", (x,y,z+.032),2.54,1.36,.071,.067,m["edge"])
    frame("Corkboard brass bead", (x,y,z+.065),2.421,1.243,.023,.019,m["brass"])
    placements = [(-.87,.29,.36,.275),(-.40,.34,.28,.35),(.18,.30,.36,.27),
                  (.79,.30,.36,.27),(-.71,-.24,.39,.28),(-.16,-.221,.27,.37),
                  (.37,-.23,.35,.26),(.89,-.30,.31,.33)]
    pins = []
    for i,(u,v,w,h) in enumerate(placements):
        twist = (-.09,.062,-.024,.071)[i%4]
        right = (w*math.cos(twist),w*math.sin(twist),0)
        up = (-h*math.sin(twist),h*math.cos(twist),0)
        mat = m[f"photo{i//2}"] if i%2 == 0 else m["memo"]
        quad("Pinned case print", (x+u,y+v,z+.056+i*.0006),right,up,mat)
        pin = (x+u+up[0]*.42,y+v+up[1]*.42,z+.082)
        pins.append(pin)
        add_box("Push pin",pin,(.017,.018,.025),m["pin"],.003)
    for u, v, tilt in ((-.57,-.48,-.11),(.57,.020,.09),(.00,.524,-.07)):
        quad("Corkboard annotation", (x+u,y+v,z+.068), (.24,.24*tilt,0),(-.13*tilt,.13,0),m["memo"])
        add_box("Annotation tack", (x+u,y+v+.048,z+.079),(.013,.014,.022),m["brass"],.003)
    for a,b in ((0,4),(0,2),(1,5),(4,6),(2,7),(3,6)):
        start,end = pins[a],pins[b]
        mid = ((start[0]+end[0])/2,(start[1]+end[1])/2-.020,z+.081)
        line("Red cotton thread",[start,mid,end],.0042,m["pin"])
    for loc in (-1.51,-.07):
        line("Picture light bracket", [(loc,2.57,-3.26),(loc,2.65,-3.16),(loc,2.641,-3.05)],.014,m["brass"])
        add_box("Picture light hood", (loc,2.625,-3.051),(.484,.069,.113),m["brass"],.019)
        add_box("Picture light diffuser", (loc,2.594,-3.043),(.412,.019,.080),m["bulb"],.005)
    add_station("EvidenceBoard","evidence_board","EVIDENCE BOARD",(x,y,z+.16),(2.39,1.26,.29))


def build_cctv(m):
    x,z = 2.46,-2.88
    add_box("Surveillance console top", (x,.764,z),(2.12,.067,.65),m["edge"],.018)
    add_collider("CCTVTop", (x,.764,z),(2.12,.067,.65))
    for side in (-1,1):
        px = x+side*.825
        add_box("Console pedestal", (px,.363,z),(.394,.725,.544),m["wood"],.013)
        add_collider(f"CCTVBase{side+1}", (px,.363,z+.013),(.394,.725,.573))
        for row in range(3):
            y = .182+row*.189
            add_box("Console drawer", (px,y,z+.275),(.333,.156,.027),m["dark"],.008)
            add_box("Console bail pull", (px,y,z+.295),(.105,.021,.033),m["brass"],.007)
    add_box("Console stretcher", (x,.322,z-.225),(1.48,.076,.068),m["dark"],.007)
    add_collider("ConsoleStretcher", (x,.322,z-.225),(1.48,.076,.068))
    add_box("CCTV control deck", (x,.824,z+.135),(.53,.051,.20),m["black"],.012)
    for row in range(2):
        for col in range(8):
            add_box("Transport key", (x-.196+col*.048,.855,z+.092+row*.047),
                    (.028,.014,.025),m["cream" if col>5 else "metal"],.003)
    add_cylinder("CCTV jog dial", (x+.204,.859,z+.117),.041,.024,m["brass"],18)
    for i,dx in enumerate((-.645,0,.645)):
        px=x+dx
        add_box("CCTV monitor plinth", (px,.818,z-.061),(.35,.058,.232),m["black"],.012)
        add_box("CCTV CRT housing", (px,1.073,z-.057),(.58,.395,.288),m["black"],.036)
        add_box("CCTV CRT mask", (px,1.073,z+.096),(.552,.357,.035),m["metal"],.015)
        quad("CCTV raster", (px,1.104,z+.117),(.477,0,0),(0,.271,0),m[f"screen{i+1}"])
        add_box("CCTV power indicator", (px+.225,.935,z+.119),(.019,.012,.008),m["green"],.002)
    add_station("CCTVStation","cctv","CCTV WORKSTATION",(x,1.135,z+.325),(1.88,.554,.29))


def build_bookcase(m):
    x,z=-3.92,1.64
    add_box("Shelving back", (x-.184,1.104,z),(.041,2.19,1.231),m["dark"])
    for sign in (-1,1):
        add_box("Shelving side stile", (x,1.104,z+sign*.603),(.443,2.19,.066),m["wood"],.012)
    add_box("Bookcase cornice", (x+.014,2.238,z),(.50,.116,1.34),m["edge"],.012)
    add_box("Bookcase plinth", (x+.008,.064,z),(.476,.118,1.28),m["dark"],.01)
    add_collider("Bookcase", (x+.014,1.148,z),(.50,2.296,1.34))
    for row,y in enumerate((.155,.560,.98,1.40,1.82,2.182)):
        add_box("Bookcase shelf", (x,y,z),(.428,.043,1.22),m["wood"],.005)
        if row == 5:
            continue
        rng=np.random.default_rng(370+row)
        cursor=z-.525
        for col in range(11 if row<4 else 8):
            w,h = float(rng.uniform(.053,.091)),float(rng.uniform(.194,.312))
            pos=(x+float(rng.uniform(-.026,.035)),y+.027+h/2,cursor+w/2)
            add_box("Bound book",pos,(.269,h,w),m[("red","navy","linen","metal")[int(rng.integers(4))]],.008)
            for hsign in (-.32,.29):
                add_box("Gilt spine rule",(pos[0]+.135,pos[1]+hsign*h,pos[2]),
                        (.007,.009,w*.68),m["brass"])
            cursor+=w+float(rng.uniform(.006,.018))


def build_archive(m):
    fx=3.838
    for i,fz in enumerate((-1.39,-.727)):
        add_box("Enamel case", (fx,.711,fz),(.637,1.422,.622),m["metal"],.017)
        add_box("File cabinet rolled top", (fx,1.424,fz),(.649,.041,.637),m["metal"],.008)
        add_collider(f"FilingCabinet{i}", (fx-.030,.722,fz),(.735,1.445,.637))
        for row in range(4):
            y=.237+row*.318
            add_box("Filing drawer face", (fx-.323,y,fz),(.045,.289,.561),m["metal"],.012)
            add_box("Filing label frame", (fx-.352,y+.066,fz),(.022,.067,.182),m["brass"],.006)
            add_box("Paper archive tab", (fx-.365,y+.065,fz),(.004,.042,.141),m["paper"],.001)
            line("Filing drawer handle", [(fx-.351,y-.03,fz-.087),(fx-.389,y-.046,fz-.078),
                 (fx-.389,y-.046,fz+.078),(fx-.351,y-.03,fz+.087)],.011,m["brass"])
    add_station("Archive","archive","ARCHIVE CABINET",(3.31,1.054,-1.058),(.34,.71,1.21))


def build_lounge(m):
    x,z=3.683,1.71
    add_box("Settee front apron", (x,.239,z),(.836,.255,1.97),m["leather"],.052)
    add_box("Settee back roll", (x+.326,.569,z),(.23,.756,1.957),m["leather"],.081)
    add_collider("SetteeBase", (x,.268,z),(.86,.536,2.04))
    add_collider("SetteeBack", (x+.265,.695,z),(.359,.505,2.00))
    for sign in (-1,1):
        cz=z+sign*.422
        add_box("Loose leather seat", (x-.077,.440,cz),(.661,.179,.820),m["leather"],.077)
        add_box("Leather back pillow", (x+.243,.688,cz),(.248,.447,.826),m["leather"],.105)
        arm_z=z+sign*.909
        add_box("Rolled settee arm", (x-.013,.517,arm_z),(.844,.395,.255),m["leather"],.10)
        add_collider(f"SetteeArm{sign+1}", (x-.013,.591,arm_z),(.844,.248,.254))
        line("Settee piping", [(x-.384,.433,cz-.34),(x-.403,.433,cz-.294),
             (x-.403,.433,cz+.294),(x-.384,.433,cz+.34)],.006,m["dark"])
        for dx in (-.304,.299):
            lathe("Turned settee foot", (x+dx,.009,z+sign*.782),
                  [(0,.037),(.019,.038),(.065,.044),(.118,.059),(.136,.059)],m["wood"],12)
        for offset in (-.202,0,.202):
            add_box("Tufted button", (x+.12,.7,cz+offset),(.017,.021,.021),m["dark"],.007)
    add_box("Linen lumbar cushion", (x+.071,.641,z+.568),(.224,.338,.418),m["metal"],.083,yaw=14)
    tx,tz=2.36,1.89
    add_box("Coffee table rounded top", (tx,.445,tz),(.606,.079,1.095),m["edge"],.037)
    add_box("Coffee table lower shelf", (tx,.153,tz),(.499,.049,.993),m["wood"],.020)
    for dx in (-.214,.214):
        for dz in (-.415,.415):
            lathe("Turned coffee table leg",(tx+dx,.010,tz+dz),[(0,.028),(.039,.032),(.089,.036),
                  (.205,.026),(.335,.038),(.399,.040)],m["wood"],12)
    add_collider("CoffeeTable", (tx,.243,tz),(.606,.486,1.095))
    for i in range(2):
        add_box("Lounge journal",(tx-.06+i*.028,.500+.027*i,tz+.115),(.27,.025,.326),
                m["linen" if i == 0 else "red"],.005,yaw=i*11-4)
    lathe("Ceramic cup",(tx+.105,.485,tz-.324),[(0,.029),(.010,.034),(.068,.045),
          (.072,.041),(.063,.039),(.021,.022)],m["cream"],18)
    lx,lz=3.914,2.97
    lathe("Lounge lamp foot",(lx,.007,lz),[(0,.13),(.023,.13),(.05,.092),(.077,.035)],m["brass"])
    add_cylinder("Lounge lamp stand",(lx,.764,lz),.017,1.394,m["brass"])
    lathe("Parchment lamp shade",(lx,1.46,lz),[(0,.213),(.025,.216),(.298,.123),
          (.302,.117),(.027,.206)],m["shade"],32)
    add_collider("LoungeLampBase",(lx,.73,lz),(.26,1.46,.26))


def build_fixtures(m):
    for x,z in ((-1.22,-.84),(1.18,1.57)):
        add_cylinder("Pendant canopy",(x,2.922,z),.089,.055,m["dark"],20)
        add_cylinder("Pendant drop rod",(x,2.765,z),.013,.28,m["brass"])
        lathe("Spun pendant shade",(x,2.57,z),[(0,.246),(.023,.253),(.054,.235),
              (.123,.152),(.164,.082),(.179,.057)],m["dark"],32)
        lathe("Pendant opal diffuser",(x,2.558,z),[(0,.181),(.019,.208),(.044,.205)],m["bulb"],32)
    x,y,z=2.37,2.159,-3.204
    add_box("Clock case",(x,y,z-.045),(.401,.401,.051),m["dark"],.04)
    quad("Clock ivory face",(x,y,z-.009),(.35,0,0),(0,.35,0),m["cream"])
    frame("Clock trim",(x,y,z),.411,.411,.031,.034,m["wood"])
    for hour in range(12):
        rad=hour*math.tau/12
        add_box("Clock index",(x+math.sin(rad)*.152,y+math.cos(rad)*.152,z),(.013,.013,.012),m["dark"],.002)
    line("Clock hour hand",[(x,y,z+.01),(x-.068,y+.048,z+.01)],.006,m["black"])
    line("Clock minute hand",[(x,y,z+.011),(x+.050,y+.119,z+.011)],.004,m["black"])


def build_wall_art(m):
    # Inward-facing right wall. A 2D print is sunk behind its walnut frame.
    for z, y, w, h, material in (
        (1.24, 1.99, .85, .64, "street_print"),
        (2.18, 2.06, .62, .53, "floor_plan"),
        (-1.06, 2.03, 1.08, .64, "floor_plan"),
    ):
        x = IX - .050
        add_box("Picture backboard", (x+.015, y, z), (.027,h,w), m["dark"], .005)
        quad("Mounted print", (x-.001, y, z), (0,0,w-.068), (0,h-.068,0), m[material])
        rail = .042
        for sign in (-1,1):
            add_box("Walnut frame rail", (x-.008,y+sign*(h-rail)/2,z), (.042,rail,w),m["wood"],.004)
            add_box("Walnut frame stile", (x-.008,y,z+sign*(w-rail)/2), (.042,h-2*rail,rail),m["wood"],.004)


def write_layout():
    lines = ["[gd_scene format=3]"]
    for entry in COLLIDERS + STATIONS:
        size = ", ".join(str(v) for v in entry["size"])
        lines.extend(["", f'[sub_resource type="BoxShape3D" id="{entry["name"]}Shape"]', f"size = Vector3({size})"])
    lines.extend(["", '[node name="OfficeLayout" type="Node3D"]', "",
                  '[node name="Collision" type="StaticBody3D" parent="."]'])
    for entry in COLLIDERS:
        name = entry["name"]
        pos = ", ".join(str(v) for v in entry["position"])
        lines.extend(["", f'[node name="{name}" type="CollisionShape3D" parent="Collision"]',
                      f"position = Vector3({pos})", f'shape = SubResource("{name}Shape")'])
    lines.extend(["", '[node name="Stations" type="Node3D" parent="."]'])
    for entry in STATIONS:
        name = entry["name"]
        pos = ", ".join(str(v) for v in entry["position"])
        lines.extend(["", f'[node name="{name}" type="Area3D" parent="Stations"]',
                      f"position = Vector3({pos})", "collision_layer = 2", "collision_mask = 0",
                      "monitoring = false", "monitorable = false", 'metadata/interactable = true',
                      f'metadata/station_id = "{entry["id"]}"', f'metadata/display_name = "{entry["display"]}"',
                      "", f'[node name="TargetShape" type="CollisionShape3D" parent="Stations/{name}"]',
                      f'shape = SubResource("{name}Shape")'])
    with open(LAYOUT_PATH, "w", encoding="utf-8", newline="\n") as file:
        file.write("\n".join(lines) + "\n")


def batch_collection(collection):
    # Keep furniture groups independent, with one surface per material in each group.
    for obj in list(collection.objects):
        if obj.type == "CURVE":
            select_only(obj)
            bpy.ops.object.convert(target="MESH")
    objects = list(collection.objects)
    select_only(objects[0])
    for obj in objects[1:]:
        obj.select_set(True)
    bpy.ops.object.join()
    bpy.context.object.name = collection.name
    bpy.context.object.data.name = collection.name


def main():
    reset_scene()
    materials = build_materials()
    scene = bpy.context.scene
    sections = [
        ("Room architecture", build_shell), ("Window and entrance", build_window),
        ("Main desk", build_desk), ("Telephone", build_telephone), ("Desk chair", build_chair),
        ("Evidence board", build_board), ("Surveillance console", build_cctv),
        ("Bookcase", build_bookcase), ("Filing cabinets", build_archive), ("Lounge", build_lounge), ("Light fixtures", build_fixtures),
        ("Framed office prints", build_wall_art),
    ]
    collections = []
    for name, builder in sections:
        collection = bpy.data.collections.new(name)
        scene.collection.children.link(collection)
        collections.append(collection)
        bpy.context.view_layer.active_layer_collection = bpy.context.view_layer.layer_collection.children[name]
        builder(materials)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    for collection in collections:
        batch_collection(collection)
    write_layout()
    bpy.ops.export_scene.gltf(filepath=GLB_PATH, export_format="GLB", export_yup=True)


if __name__ == "__main__":
    main()
