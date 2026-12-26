extends Node3D

const OPEN_ANGLE := 1.23

var _door: Node3D
var _closed_pose: Transform3D
var _opening := 0.0
var _return_motion: Tween


func bind(door: Node3D) -> void:
    _door = door
    _closed_pose = door.transform


func apply_age(age: float) -> void:
    _stop_return()
    # The latch yields a few degrees, catches, then frees the heavy door.
    var opening := .082 * smoothstep(.16, .42, age) - .065 * smoothstep(.42, .68, age)
    opening += .102 * smoothstep(.81, 1.08, age)
    opening = lerpf(opening, OPEN_ANGLE + .077, smoothstep(1.13, 2.32, age))
    opening = lerpf(opening, OPEN_ANGLE - .024, smoothstep(2.32, 2.68, age))
    opening = lerpf(opening, OPEN_ANGLE, smoothstep(2.68, 2.99, age))
    _swing(opening)


func withdraw() -> void:
    _stop_return()
    _return_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    var catch := minf(_opening, .09)
    _return_motion.tween_method(_swing, _opening, catch, .70) \
        .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _return_motion.tween_method(_swing, catch, 0.0, .12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    _return_motion.tween_callback(_finish_return)


func reset_visual() -> void:
    _stop_return()
    _finish_return()


func _swing(opening: float) -> void:
    if opening == _opening:
        return
    _opening = opening
    _door.basis = _closed_pose.basis * Basis(Vector3.UP, -opening)


func _stop_return() -> void:
    if _return_motion:
        _return_motion.kill()
        _return_motion = null


func _finish_return() -> void:
    _return_motion = null
    _opening = 0.0
    _door.transform = _closed_pose
    hide()
