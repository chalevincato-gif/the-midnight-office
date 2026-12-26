extends Node

signal changed

const HAND_LAYER := 1 << 19
const SWITCH_TIME := .32
const ORBIT_DISTANCE := 2.56
const BODY_CLEARANCE := .76
const AIM_DISTANCE := 2.55

var third_person := false
var close_up := false
var aim_distance := AIM_DISTANCE
var clearance := 0.0
var _eye: Camera3D
var _view: Camera3D
var _probe := PhysicsShapeQueryParameters3D.new()
var _blend := 0.0
var _follow := Vector3.ZERO


func build(body: CharacterBody3D, eye: Camera3D) -> void:
    _eye = eye
    _follow = eye.global_position
    _view = Camera3D.new()
    _view.name = "OrbitCamera"
    _view.top_level = true
    _view.cull_mask = eye.cull_mask & ~HAND_LAYER
    _view.near = .075
    _view.far = eye.far
    body.add_child(_view)
    var sphere := SphereShape3D.new()
    sphere.radius = .16
    _probe.shape = sphere
    _probe.collision_mask = 1
    _probe.exclude = [body.get_rid()]


func toggle() -> void:
    third_person = not third_person
    changed.emit()


func view() -> Camera3D:
    return _view if _blend > 0.0 else _eye


func shows_avatar() -> bool:
    return _blend > 0.0 and clearance > BODY_CLEARANCE


func follow_look() -> void:
    if not _view.current:
        return
    var aim := _eye.global_position - _eye.global_basis.z * aim_distance
    if _view.global_position.distance_squared_to(aim) > .04:
        _view.look_at(aim)


func reset_follow(make_current := true) -> void:
    _follow = _eye.global_position
    _view.far = _eye.far
    _blend = 0.0
    clearance = 0.0
    if make_current:
        _eye.make_current()


func restore_arrival_view() -> void:
    reset_follow()
    update(0.0, true)


func update(delta: float, snap := false) -> void:
    var current_camera := _eye.get_viewport().get_camera_3d()
    if current_camera and current_camera != _eye and current_camera != _view:
        return
    var target := 1.0 if third_person and not close_up else 0.0
    _blend = target if snap else move_toward(_blend, target, delta / SWITCH_TIME)
    var eyes := _eye.global_position
    if _blend == 0.0:
        clearance = 0.0
        _follow = eyes
        if not _eye.current:
            _eye.make_current()
        return

    _follow = _follow.lerp(eyes, 1.0 - exp(-18.0 * delta))
    var lag := (_follow - eyes).limit_length(.24)
    var look := _eye.global_basis.orthonormalized()
    var behind := Vector3(look.z.x, 0, look.z.z).normalized()
    var right := Vector3.UP.cross(behind)
    var pitch := clampf(look.get_euler().x, -.68, .37)
    var orbit := behind * (ORBIT_DISTANCE * cos(pitch)) + right * .49
    orbit.y = .32 - 1.47 * sin(pitch)
    var weight := smoothstep(0.0, 1.0, _blend)
    var arm := (orbit + lag) * weight
    _probe.transform = Transform3D(Basis.IDENTITY, eyes)
    _probe.motion = arm
    var sweep := _eye.get_world_3d().direct_space_state.cast_motion(_probe)
    var allowed := maxf(0.0, arm.length() * sweep[0] - (.035 if sweep[0] < 1.0 else 0.0))
    clearance = allowed if snap else minf(allowed, move_toward(clearance, allowed, delta * 15.0))
    var position := eyes + arm.normalized() * clearance
    var aim := eyes - look.z * aim_distance
    _view.global_transform = Transform3D(look, position).looking_at(aim)
    _view.fov = lerpf(_eye.fov, _eye.fov - 5.0, weight)
    if not _view.current:
        _view.make_current()
