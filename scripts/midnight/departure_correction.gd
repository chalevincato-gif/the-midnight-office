extends Node3D

const Detail = preload("res://scripts/world_detail.gd")
const DURATION := 1.55
const UPPER_HEIGHT := .157
const LOWER_HEIGHT := .168
const WIDTH := 2.34

var _upper: Node3D
var _lower: Node3D
var _progress := -1.0
var _withdrawal: Tween


func build(paper: Material) -> void:
    _upper = Node3D.new()
    add_child(_upper)
    _lower = Node3D.new()
    _upper.add_child(_lower)
    _lower.position.y = -UPPER_HEIGHT
    _leaf(_upper, UPPER_HEIGHT, paper, "ALL TRAINS ARRIVE", Color("#31261f"), .0039)
    _leaf(_lower, LOWER_HEIGHT, paper, "YESTERDAY", Color("#702b26"), .0049)
    reset_visual()


func apply_age(age: float) -> void:
    _stop_withdrawal()
    _set_progress(clampf(age / DURATION, 0.0, 1.0))


func withdraw() -> void:
    _stop_withdrawal()
    _withdrawal = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _withdrawal.tween_method(_set_progress, _progress, 0.0, .68)
    _withdrawal.tween_callback(_finish_withdrawal)


func reset_visual() -> void:
    _stop_withdrawal()
    _set_progress(0.0)
    hide()


func _leaf(hinge: Node3D, height: float, paper: Material, copy: String, ink: Color, pixel_size: float) -> void:
    var center := Vector3(0.0, -height * .5, 0.0)
    Detail.box(hinge, center, Vector3(WIDTH, height, .003), paper)
    var label := Detail.sign(hinge, center + Vector3(0.0, 0.0, .002), copy, ink, pixel_size)
    label.double_sided = false


func _set_progress(progress: float) -> void:
    if progress == _progress:
        return
    _progress = progress
    # The folded strip starts behind the header. Its second leaf releases last.
    position.z = lerpf(-.18, .018, smoothstep(.05, .46, progress))
    _upper.rotation.x = lerpf(-PI * .5, 0.0, smoothstep(.06, .63, progress))
    _lower.rotation.x = lerpf(-PI + .10, 0.0, smoothstep(.36, .90, progress))
    var settle := smoothstep(.85, .92, progress) * (1.0 - smoothstep(.92, 1.0, progress))
    _lower.rotation.x -= .065 * settle


func _stop_withdrawal() -> void:
    if _withdrawal:
        _withdrawal.kill()
        _withdrawal = null


func _finish_withdrawal() -> void:
    _withdrawal = null
    hide()
