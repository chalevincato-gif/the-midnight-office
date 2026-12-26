extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")
const Detail = preload("res://scripts/world_detail.gd")
const RELEASE_AT := .76
const PRELOAD_TRAVEL := .068
const THROW_TRAVEL := 1.54
const CONTACT_TRAVEL := THROW_TRAVEL * .92
const ISOLATED_COLOR := Color("#bac7c4")
const LIVE_COLOR := Color("#ffc16b")
const LENS_OFF := Color("#765634")
const LENS_ON := Color("#ef9e42")

var _lever: Node3D
var _indicator: Label3D
var _lens: StandardMaterial3D
var _rest_pose: Transform3D
var _travel := 0.0
var _live := false
var _return_motion: Tween


func bind(lever: Node3D, indicator: Label3D) -> void:
    _lever = lever
    _indicator = indicator
    _rest_pose = lever.transform
    _indicator.position = Vector3(-.129, -.256, -.086)
    _indicator.pixel_size = .0021
    _indicator.modulate = ISOLATED_COLOR
    var mount := lever.get_parent() as Node3D
    var lens_point := Vector3(.143, -.256, -.092)
    var rim := Detail.cylinder(mount, lens_point, .032, .012, Detail.finish(Color("#312c25")))
    rim.rotation.x = PI * .5
    _lens = StandardMaterial3D.new()
    _lens.albedo_color = LENS_OFF
    _lens.emission = LENS_ON
    _lens.emission_enabled = true
    _lens.emission_energy_multiplier = 0.0
    var glass := Detail.cylinder(mount, lens_point + Vector3(0, 0, -.008), .024, .010, _lens)
    glass.rotation.x = PI * .5


func apply_age(age: float) -> void:
    _stop_return()
    if age < RELEASE_AT:
        var tension := PRELOAD_TRAVEL * smoothstep(.15, .55, age)
        var envelope := smoothstep(.10, .23, age) * (1.0 - smoothstep(.39, .57, age))
        var vibration := .058 * envelope * sin((age - .10) * TAU * 10.0)
        _move_lever(tension + vibration)
        return

    # The imported grip faces local -Z. Positive X travel swings it clear of the enclosure.
    var snap := age - RELEASE_AT
    var travel := lerpf(PRELOAD_TRAVEL, THROW_TRAVEL + .06, smoothstep(0.0, .15, snap))
    travel = lerpf(travel, THROW_TRAVEL - .022, smoothstep(.15, .24, snap))
    travel = lerpf(travel, THROW_TRAVEL, smoothstep(.24, .37, snap))
    _move_lever(travel)


func withdraw() -> void:
    _stop_return()
    _return_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    _return_motion.tween_interval(.055)
    _return_motion.tween_method(_move_lever, _travel, 0.0, .20) \
        .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    _return_motion.tween_callback(_restore_rest)


func reset_visual() -> void:
    _stop_return()
    _restore_rest()


func _move_lever(travel: float) -> void:
    if travel == _travel:
        return
    _travel = travel
    _lever.basis = _rest_pose.basis * Basis(Vector3.RIGHT, travel)
    _set_contact(travel >= CONTACT_TRAVEL)


func _set_contact(live: bool) -> void:
    if live == _live:
        return
    _live = live
    DisplayCopy.set_text(_indicator, "LIVE" if live else "ISOLATED")
    _indicator.modulate = LIVE_COLOR if live else ISOLATED_COLOR
    _lens.albedo_color = LENS_ON if live else LENS_OFF
    _lens.emission_energy_multiplier = .38 if live else 0.0


func _stop_return() -> void:
    if _return_motion:
        _return_motion.kill()
        _return_motion = null


func _restore_rest() -> void:
    _return_motion = null
    _travel = 0.0
    _lever.transform = _rest_pose
    _set_contact(false)
    hide()
