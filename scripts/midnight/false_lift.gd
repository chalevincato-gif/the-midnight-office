extends Node3D

const Lift = preload("res://scripts/expedition/service_lift.gd")
const Detail = preload("res://scripts/world_detail.gd")
const CONCEALED_DEPTH := .39
const INSTALLED_DEPTH := .075

var _wayfinding: Label3D
var _sign_position: Vector3
var _into_wall: Vector3
var _number: Label3D
var _call_button: Node3D
var _call_indicator: Node3D
var _emergence := 0.0
var _withdrawal: Tween


func build(wayfinding: Label3D, into_wall: Vector3) -> void:
    _wayfinding = wayfinding
    _sign_position = wayfinding.position
    _into_wall = into_wall
    position.z = CONCEALED_DEPTH
    var art := Lift.ART.instantiate() as Node3D
    add_child(art)
    _number = Detail.sign(art, Vector3(0, 2.26, -.082), "04", Color("#d3b57b"), .003, PI)
    _call_button = art.find_child("Call button", true, false) as Node3D
    _call_indicator = art.find_child("Call indicator", true, false) as Node3D
    _show_details(0.0)


func apply_age(age: float) -> void:
    _stop_withdrawal()
    var rise := smoothstep(.14, 1.62, age)
    var settle := .045 * smoothstep(1.47, 1.66, age) * (1.0 - smoothstep(1.66, 1.98, age))
    _set_emergence(rise + settle)


func withdraw() -> void:
    _stop_withdrawal()
    _withdrawal = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _withdrawal.tween_method(_set_emergence, _emergence, 0.0, .72)
    _withdrawal.tween_callback(_finish_withdrawal)


func reset_visual() -> void:
    _stop_withdrawal()
    _set_emergence(0.0)
    hide()


func _set_emergence(amount: float) -> void:
    if _emergence == amount:
        return
    _emergence = amount
    position.z = lerpf(CONCEALED_DEPTH, INSTALLED_DEPTH, amount)
    # The sill leads while the head of the frame is still inside the wall.
    rotation.x = .071 * sin(PI * amount)
    _wayfinding.position = _sign_position + _into_wall * (.20 * smoothstep(.46, .75, amount))
    _show_details(amount)


func _show_details(amount: float) -> void:
    # Keep the fittings behind the wall until their mounting plates have cleared it.
    _number.visible = amount >= .88
    _call_button.visible = amount >= .74
    _call_indicator.visible = _call_button.visible


func _stop_withdrawal() -> void:
    if _withdrawal:
        _withdrawal.kill()
        _withdrawal = null


func _finish_withdrawal() -> void:
    _withdrawal = null
    hide()
