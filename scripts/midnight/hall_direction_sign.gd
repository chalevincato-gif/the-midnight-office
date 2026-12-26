extends Node3D

const Detail = preload("res://scripts/world_detail.gd")
const AXLE_DEPTH := -.125

var _face: Node3D
var _angle := 0.0
var _return_motion: Tween


func build(original: Node3D) -> void:
    _face = original
    _face.reparent(self, false)
    _face.transform = Transform3D.IDENTITY
    _face.position.z = AXLE_DEPTH
    var steel := Detail.finish(Color("#5d5749"))
    var pin := Detail.finish(Color("#85765a"))
    var reverse_enamel := Detail.finish(Color("#6d4030"))
    Detail.box(_face, Vector3(0, 0, .019), Vector3(1.15, .195, .009), reverse_enamel)
    for side: float in [-1.0, 1.0]:
        var mount_x := side * .641
        Detail.box(self, Vector3(mount_x, 0, .008), Vector3(.075, .138, .035), steel)
        Detail.box(self, Vector3(mount_x, 0, -.059), Vector3(.043, .060, .166), steel)
        var axle := Detail.cylinder(self, Vector3(side * .617, 0, AXLE_DEPTH), .024, .073, pin)
        axle.rotation.z = PI / 2.0

    var reverse := Detail.sign(_face, Vector3(0, 0, .025), "B1   ↓   BELOW THIS FLOOR",
        Color("#f4d5a4"), .0025)
    reverse.rotation.z = PI


func apply_age(age: float) -> void:
    _stop_return()
    var angle := -.12 * smoothstep(.11, .45, age)
    angle = lerpf(angle, 1.27, smoothstep(.52, .97, age))
    angle = lerpf(angle, PI + .085, smoothstep(1.12, 1.67, age))
    angle = lerpf(angle, PI, smoothstep(1.67, 1.96, age))
    _turn(angle)


func withdraw() -> void:
    _stop_return()
    _return_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    _return_motion.tween_method(_turn, _angle, 0.0, .74) \
        .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _return_motion.tween_callback(_finish_return)


func reset_visual() -> void:
    _stop_return()
    _turn(0.0)


func _turn(angle: float) -> void:
    _angle = angle
    _face.basis = Basis(Vector3.RIGHT, angle)


func _stop_return() -> void:
    if _return_motion:
        _return_motion.kill()
        _return_motion = null


func _finish_return() -> void:
    _return_motion = null
