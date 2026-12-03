extends Node3D

const FIGURE := preload("res://assets/characters/detective/detective-rigged.glb")
const Detail = preload("res://scripts/world_detail.gd")

var actor: Node3D
var trigger: Area3D
var _animation: AnimationPlayer
var _west: Vector3
var _east: Vector3
var _time := 0.0
var _phase := -1
var _paused := false


func build(parent: Node3D, west: Vector3, east: Vector3, caption: String, porter: bool) -> void:
    _west = west
    _east = east
    position = west
    add_to_group("office_staff")
    actor = FIGURE.instantiate() as Node3D
    actor.scale = Vector3.ONE * (.985 if porter else .91)
    add_child(actor)
    var tint := Color("#a6afb0") if porter else Color("#bba291")
    for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
        var original := part.get_active_material(0) as StandardMaterial3D
        if original:
            var uniform := original.duplicate() as StandardMaterial3D
            uniform.albedo_color *= tint
            part.material_override = uniform
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _dress(porter)
    if not porter:
        Detail.box(actor, Vector3(-.084, 1.30, .172), Vector3(.074, .028, .008), Detail.finish(Color("#ad8b54")))
    _animation = actor.find_child("AnimationPlayer", true, false)
    trigger = Detail.target(parent, "staff", west + Vector3(0, 1.29, .26), Vector3(.58, .68, .36))
    trigger.set_meta("caption", caption)
    trigger.set_meta("staff_role", "porter" if porter else "attendant")
    _advance()


func _dress(porter: bool) -> void:
    var rigs := actor.find_children("*", "Skeleton3D", true, false)
    if rigs.is_empty():
        return
    var skeleton := rigs.front() as Skeleton3D
    var head := skeleton.find_bone("Head")
    if head < 0:
        return
    var attached := BoneAttachment3D.new()
    attached.bone_idx = head
    skeleton.add_child(attached)
    var rest := Node3D.new()
    rest.transform = skeleton.get_bone_global_pose(head).affine_inverse() * skeleton.global_transform.affine_inverse() * actor.global_transform
    attached.add_child(rest)
    if porter:
        var hat := Detail.cylinder(rest, Vector3(0, 1.796, .014), .115, .059, Detail.finish(Color("#686a55")))
        Detail.cylinder(hat, Vector3(0, -.029, .034), .123, .014, Detail.finish(Color("#464e41")))
        return
    var frames := Detail.finish(Color("#866a4a"))
    for x: float in [-.044, .044]:
        for y: float in [1.674, 1.710]:
            Detail.box(rest, Vector3(x, y, .107), Vector3(.071, .005, .005), frames)
        for dx: float in [-.034, .034]:
            Detail.box(rest, Vector3(x + dx, 1.692, .107), Vector3(.005, .037, .005), frames)
        Detail.box(rest, Vector3(x * 1.79, 1.704, .057), Vector3(.006, .006, .10), frames)
    Detail.box(rest, Vector3(0, 1.704, .107), Vector3(.024, .006, .006), frames)


func pause(value: bool) -> void:
    _paused = value
    _animation.speed_scale = 0.0 if value else 1.0


func _process(delta: float) -> void:
    if _paused or not is_visible_in_tree():
        return
    _time = fmod(_time + delta, 20.0)
    _advance()


func _advance() -> void:
    var phase := 0
    if _time >= 18.5:
        phase = 3
        position = _east.lerp(_west, (_time - 18.5) / 1.5)
    elif _time >= 11.5:
        phase = 2
        position = _east
    elif _time >= 10.0:
        phase = 1
        position = _west.lerp(_east, (_time - 10.0) / 1.5)
    else:
        position = _west
    trigger.position = position + Vector3(0, 1.29, .26)
    if phase != _phase or not _animation.is_playing():
        _phase = phase
        actor.rotation.y = PI / 2 if phase == 1 else (-PI / 2 if phase == 3 else 0.0)
        _animation.play("Walk" if phase in [1, 3] else ("Inspect" if phase == 2 else "Idle"), .22, .8 if phase == 2 else 1.0)
