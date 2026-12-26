extends Node3D

const Detail = preload("res://scripts/world_detail.gd")
const STATIONS := 3
const NORMAL_COLOR := Color("#79cbb7")
const REVERSE_COLOR := Color("#e8ab62")
const UNPOWERED_COLOR := Color("#253333")
const REVERSE_AT := .90
const RAMP_TIME := 1.25
const SWEEP_TIME := 2.75

var _arrows: Array[Node3D] = []
var _lenses: Array[StandardMaterial3D] = []
var _elapsed := 0.0
var _withdrawal: Tween


func build(mount: MeshInstance3D) -> void:
    for index in STATIONS:
        var station := Node3D.new()
        station.position.z = (index - 1) * .86
        add_child(station)

        var housing := MeshInstance3D.new()
        housing.mesh = mount.mesh
        housing.material_override = mount.get_active_material(0)
        housing.position.y = -.027
        housing.rotation.x = PI / 2.0
        housing.scale = Vector3(1.36, 1.45, 2.2)
        housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        station.add_child(housing)

        var arrow := Node3D.new()
        arrow.position.y = -.057
        station.add_child(arrow)
        var lens := StandardMaterial3D.new()
        lens.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        for side: float in [-1.0, 1.0]:
            var arm := Detail.box(arrow, Vector3(side * .052, 0, 0), Vector3(.035, .012, .189), lens)
            arm.rotation.y = side * .61
        _arrows.append(arrow)
        _lenses.append(lens)
    show_normal(0.0)


func show_normal(elapsed: float) -> void:
    _elapsed = elapsed
    if not _withdrawal:
        _show_forward(elapsed, 1.0)


func _show_forward(elapsed: float, power: float) -> void:
    # From the relay end of the hall toward Lift 04.
    for index in STATIONS:
        _set_indicator(index, false, NORMAL_COLOR, power * _pulse(elapsed / SWEEP_TIME, index))


func apply_age(age: float, elapsed: float) -> void:
    _stop_withdrawal()
    _elapsed = elapsed
    if age < REVERSE_AT:
        _show_forward(elapsed, 1.0 - smoothstep(.16, .64, age))
        return

    var reverse_age := age - REVERSE_AT
    var ramp := minf(reverse_age / RAMP_TIME, 1.0)
    # Integrate the speed ramp so the reverse sweep starts at rest.
    var travel := RAMP_TIME * ramp * ramp * ramp * (1.0 - .5 * ramp)
    travel += maxf(0.0, reverse_age - RAMP_TIME)
    for index in STATIONS:
        var from_lift := STATIONS - 1 - index
        var since_change := reverse_age - float(from_lift) * .22
        var power := smoothstep(0.0, .46, since_change)
        var brightness := lerpf(.72, _pulse(travel / SWEEP_TIME, from_lift), ramp)
        _set_indicator(index, since_change >= 0.0, REVERSE_COLOR, power * brightness)


func withdraw() -> void:
    var colors: Array[Color] = []
    var reversed: Array[bool] = []
    for index in STATIONS:
        colors.append(_lenses[index].albedo_color)
        reversed.append(is_zero_approx(_arrows[index].rotation.y))
    _withdrawal = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    _withdrawal.tween_method(_restore_flow.bind(colors, reversed), 0.0, 1.0, .64)
    _withdrawal.tween_callback(func() -> void:
        _withdrawal = null
        _show_forward(_elapsed, 1.0))


func reset_visual() -> void:
    _stop_withdrawal()
    _show_forward(_elapsed, 1.0)


func _restore_flow(progress: float, colors: Array[Color], reversed: Array[bool]) -> void:
    for index in STATIONS:
        var turn := .34 + .10 * index
        if progress < turn:
            _set_indicator(index, reversed[index], colors[index], 1.0 - smoothstep(0.0, turn, progress))
        else:
            var power := smoothstep(turn, minf(1.0, turn + .39), progress)
            _set_indicator(index, false, NORMAL_COLOR, power * _pulse(_elapsed / SWEEP_TIME, index))


func _stop_withdrawal() -> void:
    if _withdrawal:
        _withdrawal.kill()
        _withdrawal = null


func _pulse(phase: float, station: int) -> float:
    var distance := absf(fposmod(phase - station * .19 + .5, 1.0) - .5)
    return lerpf(.64, 1.0, 1.0 - smoothstep(0.0, .26, distance))


func _set_indicator(index: int, reversed: bool, color: Color, power: float) -> void:
    var yaw := 0.0 if reversed else PI
    if not is_equal_approx(_arrows[index].rotation.y, yaw):
        _arrows[index].rotation.y = yaw
    var tint := UNPOWERED_COLOR.lerp(color, power)
    if _lenses[index].albedo_color != tint:
        _lenses[index].albedo_color = tint
