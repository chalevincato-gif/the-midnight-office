extends Node3D

const MODEL := preload("res://assets/models/detective_body.glb")
const Perspective = preload("res://scripts/character/office_perspective.gd")
const REST_HAND := Vector3(0.325, -0.355, -0.54)
const READY_HAND := Vector3(0.245, -0.205, -0.56)
const SIP_HAND := Vector3(0.06, -0.17, -0.31)
const CONSOLE_RIGHT := Vector3(0.244, -0.316, -0.981)
const CONSOLE_LEFT := Vector3(-0.26, -0.316, -0.976)
const CONSOLE_WRIST := Vector3(0.58, -0.17, 0.06)

var hand: Node3D
var body: Node3D
var holding_cup := false
var _arm_motion: Tween
var _thighs: Node3D
var _shins: Node3D
var _boots: Node3D
var _coat: Node3D
var _left: Node3D
var _left_rest: Transform3D
var _console := false
var _console_sleeves: Array[MeshInstance3D] = []
var _handset_sleeve: MeshInstance3D
var _standing: Array[Transform3D] = []


func build(eyes: Camera3D) -> void:
    body = MODEL.instantiate() as Node3D
    add_child(body)
    hand = body.find_child("Reach arm", true, false) as Node3D
    hand.reparent(eyes, false)
    var arm := hand as MeshInstance3D
    arm.layers = Perspective.HAND_LAYER
    for index in arm.mesh.get_surface_count():
        var fabric := arm.get_active_material(index) as StandardMaterial3D
        if fabric and fabric.resource_name == "Tobacco wool":
            var navy := fabric.duplicate() as StandardMaterial3D
            navy.resource_name = fabric.resource_name
            navy.albedo_color = Color("#263b5b")
            arm.set_surface_override_material(index, navy)
    hand.position = REST_HAND
    hand.rotation_degrees = Vector3(-12, -13, 4)
    hand.hide()
    _left = hand.duplicate() as Node3D
    eyes.add_child(_left)
    var wrist := Basis.from_euler(Vector3(-0.16, 0.21, -0.07))
    _left.transform = Transform3D(wrist.scaled_local(Vector3(-1, 1, 1)), Vector3(-0.32, -0.36, -0.47))
    _left_rest = _left.transform
    _build_console_sleeves(arm)
    _thighs = body.find_child("Upper trousers", true, false) as Node3D
    _shins = body.find_child("Lower trousers", true, false) as Node3D
    _boots = body.find_child("Boots", true, false) as Node3D
    _coat = body.find_child("Overcoat", true, false) as Node3D
    for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
        mesh.layers = Perspective.HAND_LAYER
    for part: Node3D in [_thighs, _shins, _boots]:
        _standing.append(part.transform)


func _build_console_sleeves(arm: MeshInstance3D) -> void:
    var sleeve := CylinderMesh.new()
    sleeve.top_radius = 0.064
    sleeve.bottom_radius = 0.053
    sleeve.height = 0.62
    sleeve.radial_segments = 10
    sleeve.rings = 0
    for index in arm.mesh.get_surface_count():
        var fabric := arm.get_active_material(index)
        if fabric.resource_name == "Tobacco wool":
            sleeve.material = fabric
            break
    for side: Node3D in [arm, _left]:
        var upper_arm := MeshInstance3D.new()
        upper_arm.mesh = sleeve
        upper_arm.layers = Perspective.HAND_LAYER
        upper_arm.position = Vector3(0.0, -0.003, 0.392)
        upper_arm.rotation.x = PI / 2.0
        upper_arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        upper_arm.hide()
        side.add_child(upper_arm)
        _console_sleeves.append(upper_arm)
    _handset_sleeve = MeshInstance3D.new()
    _handset_sleeve.mesh = sleeve
    _handset_sleeve.layers = Perspective.HAND_LAYER
    _handset_sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    arm.get_parent().add_child(_handset_sleeve)
    _handset_sleeve.hide()


func standing_pose() -> void:
    _set_console_hands(false)
    body.hide()
    _left.hide()


func seated_pose(eye: Vector3, yaw: float, pitch: float, console: Transform3D) -> void:
    _set_console_hands(console != Transform3D.IDENTITY and not holding_cup)
    if _console:
        hand.global_transform = console * Transform3D(Basis.from_euler(CONSOLE_WRIST), CONSOLE_RIGHT)
        var mirrored_wrist := Basis.from_euler(CONSOLE_WRIST * Vector3(1, -1, -1)).scaled_local(Vector3(-1, 1, 1))
        _left.global_transform = console * Transform3D(mirrored_wrist, CONSOLE_LEFT)
    var direction := Basis(Vector3.UP, yaw)
    var torso := eye + direction * Vector3(0, -1.33, -0.05)
    body.global_transform = Transform3D(direction, torso)
    body.visible = pitch < -0.22
    _coat.hide()
    _left.visible = _console or pitch < -0.41
    var knee_turn := Transform3D(Basis(Vector3.RIGHT, 1.15), Vector3(0, 0.884, 0.14))
    knee_turn.origin -= knee_turn.basis * Vector3(0, 0.884, 0.14)
    _thighs.transform = knee_turn * _standing[0]
    _shins.transform = _standing[1].translated(Vector3(0, 0.13, -0.35))
    _boots.transform = _standing[2].translated(Vector3(0, 0.10, -0.35))


func _set_console_hands(active: bool) -> void:
    if _console == active:
        return
    _console = active
    for sleeve in _console_sleeves:
        sleeve.visible = active
    if active:
        if _arm_motion and _arm_motion.is_valid():
            _arm_motion.kill()
        hand.show()
    else:
        _left.transform = _left_rest
        hand.rotation_degrees = Vector3(-12, -13, 4)
        if not holding_cup and (not _arm_motion or not _arm_motion.is_running()):
            hand.hide()


func reset_legs() -> void:
    _thighs.transform = _standing[0]
    _shins.transform = _standing[1]
    _boots.transform = _standing[2]


func reading_pose(pull: float) -> void:
    _set_console_hands(false)
    body.hide()
    if not holding_cup:
        if _arm_motion and _arm_motion.is_running():
            _arm_motion.kill()
        hand.position = Vector3(.157, -.36, -.296 + pull)
        hand.rotation = Vector3(.77, -.12, .13)
        hand.show()
    var grip := Basis.from_euler(Vector3(.77, .12, -.13)).scaled_local(Vector3(-1, 1, 1))
    _left.transform = Transform3D(grip, Vector3(-.157, -.36, -.296 + pull))
    _left.show()


func release_book() -> void:
    if not holding_cup:
        hand.hide()
        hand.position = REST_HAND
        hand.rotation_degrees = Vector3(-12, -13, 4)
    _left.transform = _left_rest
    _left.hide()


func hold_handset(wrist: Node3D) -> void:
    _set_console_hands(false)
    body.hide()
    _left.global_transform = wrist.global_transform.scaled_local(Vector3(-1, 1, 1))
    _left.show()
    var elbow := wrist.transform * Vector3(0.0, .002, .208)
    var shoulder := Vector3(-.35, -.47, .04)
    var upper_arm := shoulder - elbow
    var axis := upper_arm.normalized()
    var across := axis.cross(Vector3.BACK).normalized()
    _handset_sleeve.transform = Transform3D(
        Basis(across, axis * ((upper_arm.length() + .08) / .62), across.cross(axis)),
        elbow.lerp(shoulder, .5))
    _handset_sleeve.show()


func release_handset() -> void:
    _left.transform = _left_rest
    _left.hide()
    _handset_sleeve.hide()


func reach() -> void:
    if holding_cup:
        return
    _animate(Vector3(0.22, -0.225, -0.78), READY_HAND, 0.17, 0.19, true)


func grip_cup(held: bool) -> void:
    holding_cup = held
    if held:
        hand.position = Vector3(0.23, -0.33, -0.70)
        _animate(READY_HAND, READY_HAND, 0.26, 0.0, false)
    else:
        _animate(Vector3(0.26, -0.31, -0.69), REST_HAND, 0.16, 0.17, true)


func sip() -> void:
    if holding_cup:
        _animate(SIP_HAND, READY_HAND, 0.32, 0.31, false, 0.20)


func _animate(out: Vector3, back: Vector3, reach_time: float, return_time: float, put_away: bool, pause: float = 0.08) -> void:
    if _arm_motion and _arm_motion.is_valid():
        _arm_motion.kill()
    if not hand.visible:
        hand.position = REST_HAND
    hand.show()
    _arm_motion = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
    _arm_motion.tween_property(hand, "position", out, reach_time)
    _arm_motion.tween_interval(pause)
    if return_time > 0:
        _arm_motion.tween_property(hand, "position", back, return_time)
    if put_away:
        _arm_motion.tween_callback(hand.hide)
