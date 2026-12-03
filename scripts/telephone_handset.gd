extends Node3D
class_name TelephoneHandset

signal lifted
signal connected
signal replaced
signal released

const PARKED_WRIST := Vector3(-.29, -.35, -.31)
const HELD_WRIST := Vector3(-.31, -.22, -.32)
const CORD_ROOT := Vector3(-3.555, .891, -.749)
const CORD_TIP := Vector3(-.025, -.013, .143)

var wrist: Node3D
var active := false
var returning := false
var _eyes: Camera3D
var _receiver: Node3D
var _home: Node3D
var _home_pose: Transform3D
var _grip: Transform3D
var _hold: Transform3D
var _motion: Tween
var _cord: MeshInstance3D
var _cord_mesh: ImmediateMesh
var _tail := Vector3.INF


func build(eyes: Camera3D, receiver: Node3D) -> void:
    _eyes = eyes
    _receiver = receiver
    _home = receiver.get_parent_node_3d()
    _home_pose = receiver.transform
    wrist = Node3D.new()
    wrist.name = "HandsetGrip"
    eyes.add_child(wrist)
    var hand_basis := Basis.from_euler(Vector3(.65, .07, -.14))
    var receiver_basis := Basis.from_euler(Vector3(1.43, -.16, -.38))
    _hold = Transform3D(hand_basis, HELD_WRIST)
    _grip = Transform3D(hand_basis.inverse() * receiver_basis, Vector3(.046, .031, -.224))
    _cord_mesh = ImmediateMesh.new()
    _cord = MeshInstance3D.new()
    _cord.mesh = _cord_mesh
    var rubber := StandardMaterial3D.new()
    rubber.albedo_color = Color("#27221e")
    rubber.roughness = .81
    rubber.cull_mode = BaseMaterial3D.CULL_DISABLED
    _cord.material_override = rubber
    _cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_cord)
    _cord.hide()
    set_process(false)


func pick_up() -> void:
    active = true
    returning = false
    wrist.transform = Transform3D(_hold.basis, PARKED_WRIST)
    _motion = _new_motion()
    _motion.tween_property(wrist, "transform", _at_cradle(), .32)
    _motion.tween_callback(_lift)


func _lift() -> void:
    _receiver.reparent(wrist, false)
    _receiver.transform = _grip
    _cord.show()
    _tail = Vector3.INF
    set_process(true)
    lifted.emit()
    _motion = _new_motion()
    _motion.tween_property(wrist, "transform", _above_cradle(), .18)
    _motion.tween_property(wrist, "transform", _hold, .43)
    _motion.tween_callback(connected.emit)


func hang_up() -> void:
    if not active or returning:
        return
    returning = true
    _motion.kill()
    _motion = _new_motion()
    if _receiver.get_parent() == wrist:
        _motion.tween_property(wrist, "transform", _above_cradle(), .42)
        _motion.tween_property(wrist, "transform", _at_cradle(), .20)
        _motion.tween_callback(_replace)
    _motion.tween_property(wrist, "transform", Transform3D(_hold.basis, PARKED_WRIST), .21)
    _motion.tween_callback(func() -> void:
        active = false
        returning = false
        released.emit())


func _replace() -> void:
    _receiver.reparent(_home, false)
    _receiver.transform = _home_pose
    set_process(false)
    _cord.hide()
    replaced.emit()


func is_holding() -> bool:
    return _receiver.get_parent() == wrist


func _at_cradle() -> Transform3D:
    return _eyes.global_transform.affine_inverse() * _home.global_transform * _home_pose * _grip.affine_inverse()


func _above_cradle() -> Transform3D:
    var above := _at_cradle()
    above.origin += _eyes.global_basis.inverse() * Vector3(.08, .17, 0)
    return above


func _new_motion() -> Tween:
    return create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _process(_delta: float) -> void:
    var endpoint := _receiver.global_transform * CORD_TIP
    if endpoint.is_equal_approx(_tail):
        return
    _tail = endpoint
    _cord_mesh.clear_surfaces()
    _cord_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
    for segment in 26:
        var a := float(segment) / 26.0
        var b := float(segment + 1) / 26.0
        var start := _cord_point(a)
        var finish := _cord_point(b)
        var across := (finish - start).normalized().cross(Vector3.UP).normalized()
        var up := across.cross((finish - start).normalized())
        for side in 7:
            var angle := float(side) * TAU / 6.0
            var normal := across * cos(angle) + up * sin(angle)
            _cord_mesh.surface_set_normal(normal)
            _cord_mesh.surface_add_vertex(start + normal * .0045)
            _cord_mesh.surface_set_normal(normal)
            _cord_mesh.surface_add_vertex(finish + normal * .0045)
    _cord_mesh.surface_end()


func _cord_point(weight: float) -> Vector3:
    var slack := minf(.23, CORD_ROOT.distance_to(_tail) * .20)
    return CORD_ROOT.lerp(_tail, weight) + Vector3(0, -slack * sin(weight * PI), 0)
