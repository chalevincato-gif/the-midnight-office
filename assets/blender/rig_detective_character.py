"""Build the editable rig and game GLB from the preserved HY-3D mesh."""

from math import atan2, cos, pi, sin, sqrt, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Quaternion, Vector


ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets/characters/detective"
SOURCE = ASSETS / "source"
AXIS_X = Vector((1, 0, 0))
AXIS_Y = Vector((0, 1, 0))
AXIS_Z = Vector((0, 0, 1))
FORWARD = -AXIS_Y
CENTER = .006
FPS = 30
WALK_SPEED = 1.22
POSES = {"Idle": 120, "Walk": 35, "Run": 21, "Inspect": 78, "Pickup": 63}


def smooth(start, end, value):
    t = max(0.0, min(1.0, (value - start) / (end - start)))
    return t * t * (3.0 - 2.0 * t)


def import_character():
    scene = bpy.data.scenes.new("Detective")
    bpy.context.window.scene = scene
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / "detective-hy3d-original.glb"))
    mesh = next(obj for obj in scene.objects if obj.type == "MESH")
    mesh.name = "Detective"
    mesh.parent = None
    mesh.data.transform(mesh.matrix_world.copy())
    mesh.matrix_world.identity()
    scale = 1.80 / max(vert.co.z for vert in mesh.data.vertices)
    for vert in mesh.data.vertices:
        vert.co *= scale
        vert.co.x -= CENTER
    for material in mesh.data.materials:
        for node in material.node_tree.nodes:
            if node.type == "BSDF_PRINCIPLED":
                node.inputs["Metallic"].default_value = 0.0
                node.inputs["Roughness"].default_value = .8
    scene.render.fps = FPS
    return scene, mesh


def make_rig(mesh):
    bones = bpy.data.armatures.new("Detective Skeleton")
    rig = bpy.data.objects.new("Detective Rig", bones)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.show_in_front = True
    bones.display_type = "OCTAHEDRAL"
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None, deform=True):
        item = bones.edit_bones.new(name)
        item.head, item.tail = head, tail
        item.use_deform = deform
        if parent:
            item.parent = bones.edit_bones[parent]

    bone("Root", (0, 0, 0), (0, 0, .16), deform=False)
    bone("Pelvis", (0, .065, .895), (0, .073, 1.055), "Root")
    bone("Spine", (0, .073, 1.055), (0, .075, 1.235), "Pelvis")
    bone("Chest", (0, .075, 1.235), (0, .084, 1.462), "Spine")
    bone("Neck", (0, .084, 1.462), (0, .047, 1.548), "Chest")
    bone("Head", (0, .047, 1.548), (0, .037, 1.794), "Neck")
    for side, sign in (("L", 1), ("R", -1)):
        shoulder = (.176 * sign, .091, 1.402)
        elbow = (.272 * sign, .101, 1.155)
        wrist = (.322 * sign, .035, .904)
        hip = (.110 * sign, .070, .891)
        knee = (.151 * sign, .036, .515)
        ankle = (.169 * sign, .075, .115)
        bone(f"Collar_{side}", (.047 * sign, .073, 1.421), shoulder, "Chest")
        bone(f"UpperArm_{side}", shoulder, elbow, f"Collar_{side}")
        bone(f"Forearm_{side}", elbow, wrist, f"UpperArm_{side}")
        bone(f"Hand_{side}", wrist, (.328 * sign, .015, .753), f"Forearm_{side}")
        bone(f"Thigh_{side}", hip, knee, "Pelvis")
        bone(f"Shin_{side}", knee, ankle, f"Thigh_{side}")
        bone(f"Foot_{side}", ankle, (.17 * sign, -.133, .053), f"Shin_{side}")
        bone(f"Coat_{side}", (.127 * sign, .074, .895), (.198 * sign, .079, .485), "Pelvis")
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh.parent = rig
    modifier = mesh.modifiers.new("Detective skin", "ARMATURE")
    modifier.object = rig
    return rig


def weights_for(point, color, arm_island, coat_island):
    x, y, z = point
    width = abs(x)
    side = "L" if x >= 0.0 else "R"
    weights = {}

    def add(name, value):
        if value > .0005:
            weights[name] = weights.get(name, 0.0) + value

    # The generator merged the clothes and hands into one surface. Restrict the
    # sleeve falloff by width and height so wrist motion stays off the coat.
    border = .244 - .109 * smooth(1.16, 1.48, z)
    spread = .008 + .019 * smooth(.89, 1.29, z)
    arm = smooth(border - spread, border + spread, width)
    arm *= smooth(.652, .705, z) * (1.0 - smooth(1.43, 1.52, z))
    sleeve_fade = smooth(1.088, 1.12, z)
    arm = arm * sleeve_fade + float(arm_island) * (1.0 - sleeve_fade)
    collar = smooth(1.354, 1.478, z)
    forearm = 1.0 - smooth(1.074, 1.231, z)
    hand = 1.0 - smooth(.864, .965, z)
    add(f"Hand_{side}", arm * hand)
    add(f"Forearm_{side}", arm * (1.0 - hand) * forearm)
    add(f"UpperArm_{side}", arm * (1.0 - forearm) * (1.0 - collar))
    add(f"Collar_{side}", arm * (1.0 - forearm) * collar)

    core = 1.0 - arm
    leg = 1.0 - smooth(.74, .935, z)
    shin = 1.0 - smooth(.453, .551, z)
    foot = 1.0 - smooth(.082, .161, z)
    hem = smooth(.435, .465, z) * (1.0 - smooth(.735, .88, z))
    navy = (color[2] - color[0]) / max(.12, color[0] + color[2])
    coat = hem * max(smooth(.055, .23, navy), .57 * smooth(.153, .231, width))
    fabric_fade = smooth(.625, .68, z)
    coat = coat * fabric_fade + float(coat_island) * (1.0 - fabric_fade)
    left = smooth(-.035, .035, x)
    left_coat = smooth(-.084, .084, x)
    for direction, portion, panel in (("L", left, left_coat), ("R", 1.0 - left, 1.0 - left_coat)):
        size = core * leg * portion
        add(f"Coat_{direction}", core * leg * coat * panel)
        add(f"Foot_{direction}", size * (1.0 - coat) * foot)
        add(f"Shin_{direction}", size * (1.0 - coat) * (1.0 - foot) * shin)
        add(f"Thigh_{direction}", size * (1.0 - coat) * (1.0 - shin))
    spine = smooth(.983, 1.158, z)
    chest = smooth(1.157, 1.343, z)
    neck = smooth(1.442, 1.524, z) * (1.0 - smooth(.079, .113, width))
    head = smooth(1.498, 1.580, z)
    trunk = core * (1.0 - leg)
    add("Pelvis", trunk * (1.0 - spine))
    add("Spine", trunk * spine * (1.0 - chest))
    add("Chest", trunk * chest * (1.0 - neck) * (1.0 - head))
    add("Neck", trunk * neck * (1.0 - head))
    add("Head", trunk * head)
    selected = sorted(weights.items(), key=lambda item: -item[1])[:4]
    total = sum(value for _, value in selected)
    return [(name, value / total) for name, value in selected]


def islands(points, edges, low, high, select):
    present = (points[:, 2] >= low) & (points[:, 2] < high)
    parents = list(range(len(points)))

    def root(index):
        while parents[index] != index:
            parents[index] = parents[parents[index]]
            index = parents[index]
        return index

    for left, right in edges[present[edges].all(axis=1)]:
        parents[root(left)] = root(right)
    components = {}
    for index in np.flatnonzero(present):
        components.setdefault(root(index), []).append(index)
    result = np.zeros(len(points), dtype=bool)
    for indices in components.values():
        if select(points[indices]):
            result[indices] = True
    return result


def bind_skin(mesh, rig):
    image = next(node.image for node in mesh.data.materials[0].node_tree.nodes
                 if node.type == "TEX_IMAGE" and node.image)
    sample = image.copy()
    sample.scale(512, 512)
    pixel_data = np.empty(512 * 512 * 4, dtype=np.float32)
    sample.pixels.foreach_get(pixel_data)
    pixels = pixel_data.reshape((512, 512, 4))
    colors = np.zeros((len(mesh.data.vertices), 3), dtype=np.float32)
    counts = np.zeros(len(mesh.data.vertices), dtype=np.int32)
    uvs = mesh.data.uv_layers.active.uv
    for loop in mesh.data.loops:
        u, v = uvs[loop.index].vector
        color = pixels[int(v * 512) % 512, int(u * 512) % 512, :3]
        colors[loop.vertex_index] += color
        counts[loop.vertex_index] += 1
    colors /= np.maximum(1, counts[:, None])
    bpy.data.images.remove(sample)
    # Weld virtually across UV seams. The real mesh keeps its original UVs,
    # while the skin can distinguish adjoining geometry in the bag and coat.
    vertices = np.asarray([tuple(v.co) for v in mesh.data.vertices])
    _, unique, mapping = np.unique(np.rint(vertices / .000025).astype(np.int32),
                                   axis=0, return_index=True, return_inverse=True)
    edges = mapping[np.asarray([tuple(e.vertices) for e in mesh.data.edges])]
    points = vertices[unique]
    sleeves = islands(points, edges, .63, 1.12, lambda p: np.min(np.abs(p[:, 0])) > .185)[mapping]
    coat = islands(points, edges, .433, .68, lambda p: np.ptp(p[:, 1]) > .29)[mapping]
    groups = {bone.name: mesh.vertex_groups.new(name=bone.name)
              for bone in rig.data.bones if bone.use_deform}
    for vertex in mesh.data.vertices:
        i = vertex.index
        for name, weight in weights_for(vertex.co, colors[i], sleeves[i], coat[i]):
            groups[name].add([vertex.index], weight, "REPLACE")


def pose_rotation(item, axis, angle):
    local = item.bone.matrix_local.to_quaternion().inverted() @ axis
    item.rotation_quaternion = Quaternion(local, angle)


def aim(item, direction):
    rest = item.bone.matrix_local.to_quaternion()
    parent_delta = item.parent.matrix.to_quaternion() @ item.parent.bone.matrix_local.to_quaternion().inverted()
    basis = parent_delta @ rest
    correction = (basis @ AXIS_Y).rotation_difference(direction.normalized())
    item.rotation_quaternion = basis.inverted() @ correction @ basis


def bend_chain(first, second, target, pole):
    origin = first.head.copy()
    offset = target - origin
    l1, l2 = first.bone.length, second.bone.length
    distance = min(l1 + l2 - .001, max(abs(l1 - l2) + .001, offset.length))
    axis = offset.normalized()
    across = (pole - axis * axis.dot(pole)).normalized()
    along = (distance * distance + l1 * l1 - l2 * l2) / (2.0 * distance)
    joint = origin + axis * along + across * sqrt(max(0.0, l1 * l1 - along * along))
    aim(first, joint - origin)
    bpy.context.view_layer.update()
    aim(second, origin + axis * distance - joint)
    bpy.context.view_layer.update()


def gait_target(phase, stride, stance, lift):
    half = stride * stance * .5
    if phase < stance:
        return -half + stride * phase, 0.0, 0.0
    swing = (phase - stance) / (1.0 - stance)
    travel = swing * swing * (3.0 - 2.0 * swing)
    return (half * (1.0 - 2.0 * travel), lift * sin(pi * swing),
            .20 * sin(pi * swing) - .055 * sin(tau * swing))


def set_pose(rig, name, t):
    bones = rig.pose.bones
    for item in bones:
        item.location = (0, 0, 0)
        item.rotation_mode = "QUATERNION"
        item.rotation_quaternion = (1, 0, 0, 0)
    step = name in {"Walk", "Run"}
    running = name == "Run"
    stride = 4.2 * 21 / FPS if running else WALK_SPEED * 35 / FPS
    stance = .34 if running else .54
    bob = abs(sin(tau * t)) if step else 0.0
    reach = smooth(.09, .40, t) * (1.0 - smooth(.64, .94, t)) if name in {"Inspect", "Pickup"} else 0.0
    drop = (-.142 + .092 * bob) if running else (-.091 + .033 * bob if step else -.005 - .009 * reach)
    if step:
        for delay in (0.0, .5):
            phase = (t + delay) % 1.0
            if phase < stance:
                back = gait_target(phase, stride, stance, .0)[0]
                planted_height = .115 + sqrt(.764 ** 2 - back ** 2 - .07 ** 2) - .891
                drop = min(drop, planted_height)
    sway = .018 * sin(tau * t) if step else .007 * sin(tau * t)
    pelvis = bones["Pelvis"]
    pelvis.location = pelvis.bone.matrix_local.to_3x3().inverted() @ Vector((sway, -.015 * reach, drop))
    pose_rotation(pelvis, AXIS_Z, (.11 if running else .07) * cos(tau * t) if step else -.08 * reach)
    pose_rotation(bones["Spine"], AXIS_X, (.18 if running else .044 if step else .012 * sin(tau * t)) + .30 * reach)
    pose_rotation(bones["Chest"], AXIS_Z, (-.18 if running else -.123) * cos(tau * t) if step else 0.0)
    pose_rotation(bones["Neck"], AXIS_X, .12 * reach - (.14 if running else 0.0))
    pose_rotation(bones["Head"], AXIS_X, .13 * reach + .025 * sin(tau * t))
    bpy.context.view_layer.update()

    for side, sign, delay in (("L", 1, 0), ("R", -1, .5)):
        phase = (t + delay) % 1.0
        back, lift, tip = gait_target(phase, stride, stance, .23 if running else .115) if step else (0.0, 0.0, 0.0)
        foot = bones[f"Foot_{side}"]
        ankle = foot.bone.head_local.copy() + Vector((-.017 * sign if step else 0.0, back, lift))
        thigh = bones[f"Thigh_{side}"]
        bend_chain(thigh, bones[f"Shin_{side}"], ankle, FORWARD)
        toe = Quaternion(AXIS_X, tip) @ (foot.bone.tail_local - foot.bone.head_local)
        aim(foot, toe)
        coat = bones[f"Coat_{side}"]
        leg = thigh.tail - thigh.head
        coat_swing = .81 * (atan2(leg.y, -leg.z) + .08) if step else .014 * reach
        pose_rotation(coat, AXIS_X, coat_swing)
        fore = bones[f"Forearm_{side}"]
        shoulder = bones[f"UpperArm_{side}"]
        if reach > 0.0 and side == "R":
            wrist = bones["Hand_R"].bone.head_local.copy()
            toward = Vector((-.118, -.49, .865 if name == "Pickup" else .935))
            wrist = wrist.lerp(toward, reach)
            bend_chain(shoulder, fore, wrist, Vector((-.73, .27, -.45)))
            palm = Vector((.10, -.93, -.29)).normalized()
            aim(bones["Hand_R"], (bones["Hand_R"].bone.tail_local - bones["Hand_R"].bone.head_local).lerp(palm, reach))
        else:
            swing = (.51 if running else .32) * cos(tau * phase) if step else .045 * sin(tau * t)
            pose_rotation(shoulder, AXIS_X, -swing - .16 * reach)
            pose_rotation(fore, AXIS_X, (-.92 if running else -.27 if step else -.055) - .26 * reach)
    bpy.context.view_layer.update()


def animate(scene, rig):
    rig.animation_data_create()
    actions = {}
    for name, frames in POSES.items():
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        for frame in range(1, frames + 2):
            set_pose(rig, name, (frame - 1) / frames)
            for item in rig.pose.bones:
                item.keyframe_insert("rotation_quaternion", frame=frame, group=item.name)
                if item.name == "Pelvis":
                    item.keyframe_insert("location", frame=frame, group=item.name)
        actions[name] = action
    rig.animation_data.action = actions["Idle"]
    scene.frame_start = 1
    scene.frame_end = POSES["Idle"] + 1
    scene.frame_set(1)
    return actions


def export_character(scene, mesh, rig):
    for other in list(bpy.data.scenes):
        if other != scene:
            bpy.data.scenes.remove(other)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "detective-rig.blend"))
    for material in mesh.data.materials:
        for node in material.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image and max(node.image.size) > 2048:
                node.image.scale(2048, 2048)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(ASSETS / "detective-rigged.glb"),
        export_format="GLB", use_selection=True, export_animations=True,
        export_animation_mode="ACTIONS", export_image_format="JPEG", export_image_quality=91)


def main():
    if Path(bpy.data.filepath).name == "detective-rig.blend":
        for name in ("Detective", "Detective Rig"):
            obj = bpy.data.objects.get(name)
            if obj:
                bpy.data.objects.remove(obj, do_unlink=True)
        for name in POSES:
            action = bpy.data.actions.get(name)
            if action:
                bpy.data.actions.remove(action)
    scene, mesh = import_character()
    rig = make_rig(mesh)
    bind_skin(mesh, rig)
    actions = animate(scene, rig)
    print(f"Rig: {len(rig.data.bones)} bones; {len(mesh.data.vertices)} vertices; {len(mesh.data.polygons)} faces.")
    print("Actions:", {name: tuple(action.frame_range) for name, action in actions.items()})
    unweighted = sum(not vert.groups for vert in mesh.data.vertices)
    print(f"Unweighted: {unweighted}")
    if unweighted:
        raise RuntimeError("The final skin must have a weight on each vertex.")
    export_character(scene, mesh, rig)


if __name__ == "__main__":
    main()
