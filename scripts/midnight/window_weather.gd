extends Node

const Courtyard = preload("res://scripts/midnight/courtyard.gd")

var _rain: ShaderMaterial
var _city: Courtyard
var _bounce: OmniLight3D
var _bounce_energy: float
var _bounce_color: Color
var _rain_clock := 0.0
var _rain_state := Vector2(1.0, 0.0)
var _city_frame := Vector2.ZERO
var _withdrawal: Tween


func bind(rain: ShaderMaterial, city: Courtyard, bounce: OmniLight3D) -> void:
    _rain = rain
    _city = city
    _bounce = bounce
    _bounce_energy = bounce.light_energy
    _bounce_color = bounce.light_color


func _process(delta: float) -> void:
    _rain_clock += delta * _rain_state.x
    _rain.set_shader_parameter("rain_clock", _rain_clock)


func apply_rain_age(age: float) -> void:
    var fall := 1.0 - smoothstep(.12, .79, age)
    var lift := smoothstep(1.03, 2.45, age)
    _set_rain(Vector2(fall - .79 * lift, smoothstep(.56, 1.66, age)))


func apply_city_age(age: float) -> void:
    _set_city(Vector2(maxf(age, 0.0), 1.0))


func restore_rain(animate: bool) -> void:
    if not animate:
        _set_rain(Vector2(1.0, 0.0))
        return
    _withdrawal = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    _withdrawal.tween_method(_set_rain, _rain_state, Vector2(1.0, 0.0), .97) \
        .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func restore_city(animate: bool) -> void:
    if not animate:
        _set_city(Vector2.ZERO)
        return
    _withdrawal = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    _withdrawal.tween_method(_set_city, _city_frame, Vector2(_city_frame.x + .91, 0.0), .91) \
        .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _withdrawal.tween_callback(_set_city.bind(Vector2.ZERO))


func reset_visual() -> void:
    if _withdrawal:
        _withdrawal.kill()
        _withdrawal = null
    _set_rain(Vector2(1.0, 0.0))
    _set_city(Vector2.ZERO)


func _set_rain(state: Vector2) -> void:
    if _rain_state.y != state.y:
        _rain.set_shader_parameter("reverse_mix", state.y)
    _rain_state = state


func _set_city(frame: Vector2) -> void:
    if _city_frame == frame:
        return
    _city.set_formation(frame)
    _city_frame = frame
    var blackout := smoothstep(.12, .95, frame.x)
    var reconnect := smoothstep(1.02, 2.67, frame.x)
    var pulse := cos(maxf(0.0, frame.x - 2.65) * TAU / 7.0)
    _bounce.light_energy = _bounce_energy * (1.0 + frame.y * (-.31 * blackout + (.39 + .13 * pulse) * reconnect))
    _bounce.light_color = _bounce_color.lerp(Color("#81b7d7"), frame.y * reconnect * .55)
