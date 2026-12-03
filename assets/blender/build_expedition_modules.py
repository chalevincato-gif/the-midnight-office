"""Produce the authored modular halls and utility kit for Godot."""
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_service_lift import box, empty, finish, material


CELL = 4.20


def textured(name, pixels, roughness=.94):
    size = pixels.shape[0]
    image = bpy.data.images.new(name + " print", width=size, height=size, alpha=False)
    rgba = np.concatenate((np.clip(pixels, 0, 1), np.ones((size, size, 1))), axis=2)
    image.pixels.foreach_set(rgba.astype(np.float32).ravel())
    image.pack()
    surface = material(name, (1, 1, 1), roughness)
    shader = surface.node_tree.nodes["Principled BSDF"]
    tile = surface.node_tree.nodes.new("ShaderNodeTexImage")
    tile.image = image
    surface.node_tree.links.new(tile.outputs["Color"], shader.inputs["Base Color"])
    return surface


def grain(size, seed):
    rng = np.random.default_rng(seed)
    return rng.normal(0, 1, (size, size))


def paint_surfaces(industrial):
    size = 512
    u, v = np.meshgrid(np.arange(size) / size, np.arange(size) / size)
    noise = grain(size, 80)
    patches = np.sin(13 * u + 21 * v + 1.25 * np.cos(19 * v)) * np.sin(17 * u - 8 * v)
    stain = np.clip((np.sin(77 * u + v * .7) * .44 + patches) * np.exp(-v * 6), 0, 1)
    motif = np.maximum(0, np.cos(u * 10 * np.pi) * np.cos(v * 14 * np.pi)) ** 12
    seams = (np.mod(u * 3, 1) < .012) * .029
    if industrial:
        wall_brightness = 1 + noise * .036 + patches * .08 - stain * .24 - seams
        wall_brightness -= (np.abs(v - .42 + .009 * np.sin(u * 21)) < .004) * .06
        floor_brightness = .92 + .06 * patches + .034 * noise
        bases = ((.49, .52, .50), (.36, .395, .39), (.47, .49, .47))
    else:
        wall_brightness = 1 + noise * .013 + patches * .035 - stain * .24 - motif * .076 - seams
        floor_brightness = .91 + .08 * patches + .08 * noise + .036 * np.sin(v * 520)
        floor_brightness -= (np.mod(u * 67 + v * 53, 1) < .25) * .05
        bases = ((.77, .702, .427), (.52, .443, .313), (.72, .708, .599))
    tile_grid = (np.mod(u * 4, 1) < .017) | (np.mod(v * 4, 1) < .017)
    panel = .97 - .27 * tile_grid + .024 * noise + .033 * patches
    return tuple(textured(name, light[:, :, None] * np.array(color)) for name, light, color in zip(
        ("Stained concrete" if industrial else "Aged trellis wallpaper",
         "Concrete service floor" if industrial else "Worn contract carpet",
         "Utility ceiling" if industrial else "Stained ceiling tiles"),
        (wall_brightness, floor_brightness, panel), bases))


def mapped_box(name, at, size, surface, root):
    model = box(name, at, size, surface, 0, root)
    mesh = model.data
    uv = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        axis = max(range(3), key=lambda a: abs(poly.normal[a]))
        horizontal, vertical = [(1, 2), (0, 2), (0, 1)][axis]
        extents = (size[0], size[2], size[1])
        for i in poly.loop_indices:
            vertex = mesh.vertices[mesh.loops[i].vertex_index].co
            uv[i].uv = (vertex[horizontal] / extents[horizontal] + .5,
                        vertex[vertical] / extents[vertical] + .5)
    return model


def pipe(name, at, length, radius, surface, root, horizontal=True):
    x, y, z = at
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=radius, depth=length,
        location=(x, -z, y), rotation=(0, np.pi / 2 if horizontal else 0, 0))
    mesh = bpy.context.object
    mesh.name = name
    mesh.parent = root
    mesh.data.materials.append(surface)


def build(industrial):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    wall, floor, ceiling = paint_surfaces(industrial)
    height = 2.63 if industrial else 2.78
    trim = material("Damp rubber skirting" if industrial else "Rubber wall base", (.18, .151, .111))
    steel = material("Oxidised steel", (.147, .164, .15), .62, .48)
    line = material("Enamel faceplate", (.53, .49, .37), .65, .15)
    dark = material("Recesses and vent slots", (.055, .055, .043))
    glow = material("Warm fluorescent glass" if not industrial else "Utility lamp diffuser",
                    (.87, .95, .77) if not industrial else (.93,.77,.49), .58, 0, .84)

    node = empty("Wall", (0, 0, 0))
    mapped_box("Wall panel", (0, height / 2, .052), (CELL + .14, height, .116), wall, node)
    box("Skirting", (0, .056, -.018), (CELL + .13, .112, .044), trim, .008, node)
    if industrial:
        box("Concrete joint", (0, 1.33, -.011), (CELL + .04, .019, .013), dark, 0, node)
    else:
        for x in (-1.38, .02, 1.42):
            box("Wallpaper seam", (x, 1.45, -.008), (.006, 2.65, .008), line, 0, node)

    node = empty("Floor", (0, 0, 0))
    mapped_box("Floor tile", (0, -.043, 0), (CELL, .084, CELL), floor, node)
    node = empty("Ceiling", (0, 0, 0))
    mapped_box("Suspended ceiling", (0, .05, 0), (CELL, .102, CELL), ceiling, node)

    node = empty("Lamp", (0, 0, 0))
    width = 1.16 if industrial else 1.25
    depth = .234 if industrial else .548
    box("Recessed lamp surround", (0, -.048, 0), (width + .09, .10, depth + .07), steel, .019, node)
    box("Cast bezel", (0, -.101, 0), (width, .026, depth), line, .011, node)
    box("Diffuser", (0, -.119, 0), (width - .07, .024, depth - .064), glow, .014, node)
    for i in range(4 if not industrial else 6):
        x = -width * .36 + i * width * (.24 if not industrial else .145)
        box("Diffuser rib", (x, -.131, 0), (.017, .009, depth - .045), line, .002, node)
    node = empty("Vent", (0, 0, 0))
    box("Vent casing", (0, 0, 0), (.65, .36, .064), steel, .015, node)
    for i in range(6):
        box("Air slot", (0, -.111 + .044 * i, -.035), (.52, .022, .009), dark, .003, node)
    node = empty("Plate", (0, 0, 0))
    box("Stamped plate", (0, 0, 0), (.59, .23, .037), line, .017, node)
    for sign in (-1, 1):
        box("Slotted screws", (sign * .263, 0, -.026), (.026, .026, .013), steel, .006, node)

    if industrial:
        pipe_color = material("Dirty valve blue", (.105, .207, .223), .67, .19)
        wire = material("Burnt orange conduit", (.33, .136, .059), .78, .16)
        node = empty("PipeRun", (0, 0, 0))
        pipe("Supply pipe", (0, 0, 0), CELL, .105, pipe_color, node)
        pipe("Drain conduit", (0, -.25, 0), CELL, .059, wire, node)
        for i in (-1.35, -.7, 1.56):
            pipe("Bolted coupling", (i, 0, 0), .105, .134, steel, node)
            box("Pipe hanger", (i, .18, .018), (.034, .392, .036), steel, .004, node)
        node = empty("LiftFeed", (0, 0, 0))
        pipe("Painted lift conduit", (0, 0, 0), CELL, .046, wire, node)
        for x in (-1.46, 1.46):
            pipe("Conduit collar", (x, 0, 0), .12, .061, steel, node)
            box("Ceiling clip", (x, .105, 0), (.13, .21, .075), steel, .01, node)
        node = empty("LiftFeedTurn", (0, 0, 0))
        pipe("Conduit to junction", (CELL / 4, 0, 0), CELL / 2, .046, wire, node)
        pipe("Conduit from junction", (0, 0, CELL / 4), CELL / 2, .046, wire, node)
        bpy.context.object.rotation_euler.z = np.pi / 2
        box("Cast junction box", (0, .018, 0), (.19, .15, .19), wire, .021, node)
        node = empty("LiftFeedRiser", (0, 0, 0))
        pipe("Downfeed", (0, -.41, 0), .82, .043, wire, node, False)
        box("Riser elbow", (0, .002, 0), (.11, .11, .11), wire, .014, node)
        node = empty("Relay", (0, 0, 0))
        box("Relay enclosure", (0, -.06, 0), (.54, .51, .158), steel, .031, node)
        box("Relay label", (0, .083, -.091), (.38, .102, .018), line, .005, node)
        box("Switch bed", (0, -.11, -.095), (.22, .173, .023), dark, .012, node)
        lever = empty("RelayLever", (0, -.091, -.129))
        lever.parent = node
        box("Relay throw", (0, -.063, -.036), (.059,.162,.062), wire, .011, lever)
        for sign in (-1, 1):
            pipe("Vertical feed", (sign * .15, .39, .035), .55, .025, wire, node, False)
    else:
        node = empty("Record", (0, 0, 0))
        paper = material("Aged carbon transfer", (.72, .63, .42), .98)
        box("Mounted carbon copy", (0, 0, -.058), (.34, .47, .045), dark, .01, node)
        box("Paper", (0, 0, -.085), (.312,.442,.01), paper, .006, node)
        for i in range(5):
            box("Carbon rule", (0, -.10 + .041 * i, -.092), (.211 - (i % 2)*.04, .006,.006), trim, .001, node)
        node = empty("DeskEcho", (0, 0, 0))
        ash = material("Faded oak veneer", (.27, .157, .079))
        box("Vanished office desktop", (0, .77, 0), (1.21, .072, .61), ash, .019, node)
        for x in (-.51,.51):
            for z in (-.23,.23):
                box("Desk leg", (x,.37,z), (.072,.737,.074), ash, .01, node)
        box("Single stuck drawer", (0,.648,.16), (.43,.16,.28), ash,.013,node)
        box("Desk pull", (0,.674,.315), (.132,.021,.023), steel,.005,node)
    finish("utility_kit" if industrial else "yellow_halls_kit")


if __name__ == "__main__":
    build("--utility" in sys.argv)
