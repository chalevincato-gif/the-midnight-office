extends Node3D

const Detail = preload("res://scripts/world_detail.gd")
const DOOR_FRAME := preload("res://assets/expedition/service_lift.glb")
const WALNUT := preload("res://assets/models/archive_art_pass_03_wooden_table_02_diff_1k.jpg")
const EYE := Vector3(.10, 1.55, 1.79)
const FLOOR_LIT := Color("#ffdc9f")
const FLOOR_MOVING := Color("#b9916f")

var camera: Camera3D
var floor_indicator: Label3D
var _shaft_light: OmniLight3D


func _ready() -> void:
    var surround := Detail.finish(Color("#272521"))
    var brass := Detail.finish(Color("#947044"))
    var dark_brass := Detail.finish(Color("#4c3927"))
    var walnut := Detail.finish(Color("#73503a")).duplicate() as StandardMaterial3D
    walnut.albedo_texture = WALNUT
    var diffuser := Detail.finish(Color("#ffddb1")).duplicate() as StandardMaterial3D
    diffuser.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    var frame := DOOR_FRAME.instantiate() as Node3D
    frame.rotation.y = PI
    add_child(frame)
    Detail.box(self, Vector3(0, 1.25, -.17), Vector3(1.86, 2.5, .08), surround)
    for side: float in [-1.0, 1.0]:
        Detail.box(self, Vector3(side * .76, 1.23, .09), Vector3(.23, 2.46, .19), walnut)
        Detail.box(self, Vector3(side * .89, 1.24, .95), Vector3(.10, 2.48, 2.0), walnut)
        Detail.box(self, Vector3(side * .82, 1.03, 1.03), Vector3(.055, .065, 1.72), brass)
        for joint: float in [.47, 1.25]:
            Detail.box(self, Vector3(side * .837, 1.27, joint), Vector3(.016, 2.20, .025), dark_brass)
    Detail.box(self, Vector3(0, .02, .96), Vector3(1.86, .04, 2.0), surround)
    Detail.box(self, Vector3(0, 2.45, .96), Vector3(1.86, .08, 2.0), surround)
    Detail.box(self, Vector3(0, 2.40, .22), Vector3(.94, .075, .23), dark_brass)
    Detail.box(self, Vector3(0, 2.357, .22), Vector3(.79, .017, .15), diffuser)

    Detail.box(self, Vector3(0, 2.27, .112), Vector3(.65, .138, .08), dark_brass)
    Detail.box(self, Vector3(0, 2.27, .158), Vector3(.61, .114, .018), surround)
    var car_number := Detail.sign(self, Vector3(-.22, 2.27, .173), "04", Color("#bfa482"), .0013)
    car_number.shaded = false
    Detail.box(self, Vector3(-.14, 2.27, .173), Vector3(.006, .062, .007), dark_brass)
    floor_indicator = Detail.sign(self, Vector3(.065, 2.27, .174), "", FLOOR_LIT, .0022)
    floor_indicator.shaded = false

    Detail.box(self, Vector3(.75, 1.43, .204), Vector3(.125, .33, .041), dark_brass)
    for height: float in [1.32, 1.39, 1.46, 1.53]:
        var button := Detail.cylinder(self, Vector3(.75, height, .23), .020, .014, brass)
        button.rotation.x = PI / 2

    var lamp := OmniLight3D.new()
    lamp.position = Vector3(0, 2.20, .59)
    lamp.light_color = Color("#ffe0b5")
    lamp.light_energy = 2.25
    lamp.omni_range = 3.2
    add_child(lamp)
    _shaft_light = OmniLight3D.new()
    _shaft_light.light_color = Color("#acbac9")
    _shaft_light.light_energy = .8
    _shaft_light.omni_range = 1.2
    add_child(_shaft_light)

    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#15120f")
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#c3b4a6")
    environment.ambient_light_energy = .62
    camera = Camera3D.new()
    camera.environment = environment
    camera.far = 4.0
    camera.fov = 58.0
    camera.position = EYE
    camera.rotation.y = .055
    add_child(camera)


func board(floor_code: String) -> void:
    floor_indicator.text = floor_code
    floor_indicator.modulate = FLOOR_LIT
    camera.position = EYE
    _shaft_light.position = Vector3(0, .30, .36)
    show()
    camera.make_current()


func ride(floor_code: String, duration: float, on_arrival: Callable) -> Tween:
    var motion := create_tween().set_parallel()
    motion.tween_property(_shaft_light, "position:y", 2.30, duration)
    motion.tween_property(camera, "position:y", EYE.y - .024, duration * .65).set_trans(Tween.TRANS_SINE)
    motion.tween_property(floor_indicator, "modulate", FLOOR_MOVING, .12)
    motion.chain().tween_callback(func() -> void:
        floor_indicator.text = floor_code
        on_arrival.call())
    motion.parallel().tween_property(camera, "position:y", EYE.y, .13).set_trans(Tween.TRANS_SINE)
    motion.parallel().tween_property(floor_indicator, "modulate", FLOOR_LIT, .13)
    return motion
