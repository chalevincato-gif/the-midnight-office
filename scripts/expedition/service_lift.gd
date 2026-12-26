extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")
const Detail = preload("res://scripts/world_detail.gd")

const ART := preload("res://assets/expedition/service_lift.glb")
const SHIFT_TRIGGER_LAYER := 1 << 7

var trigger: Area3D
var _left: Node3D
var _right: Node3D
var _left_home: Vector3
var _right_home: Vector3
var _doors: Tween
var _floor_lamp: Label3D


func build(plate: String, station: String) -> void:
    var frame := ART.instantiate() as Node3D
    add_child(frame)
    _left = frame.find_child("LeftDoor", true, false)
    _right = frame.find_child("RightDoor", true, false)
    _left_home = _left.position
    _right_home = _right.position
    var title := Label3D.new()
    DisplayCopy.set_text(title, plate)
    title.font_size = 24
    title.pixel_size = .0017
    title.outline_size = 0
    title.modulate = Color("#312316")
    title.position = Vector3(0, 2.261, -.073)
    title.rotation.y = PI
    add_child(title)

    trigger = Area3D.new()
    trigger.position = Vector3(.06, 1.22, -.106)
    trigger.collision_layer = 2
    trigger.collision_mask = 0
    trigger.monitoring = false
    trigger.monitorable = false
    trigger.set_meta("interactable", true)
    trigger.set_meta("station_id", station)
    add_child(trigger)
    var box := BoxShape3D.new()
    box.size = Vector3(1.48, 2.01, .17)
    var shape := CollisionShape3D.new()
    shape.shape = box
    trigger.add_child(shape)


func set_floor(floor_code: String) -> void:
    trigger.collision_layer = SHIFT_TRIGGER_LAYER
    if not _floor_lamp:
        var liner := StandardMaterial3D.new()
        liner.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        liner.albedo_color = Color("#171713")
        Detail.box(self, Vector3(0, 1.09, .065), Vector3(1.10, 2.16, .012), liner)
        var strip := liner.duplicate() as StandardMaterial3D
        strip.albedo_color = Color("#ad8051")
        Detail.box(self, Vector3(0, 2.05, .054), Vector3(.52, .025, .009), strip)
        _floor_lamp = Label3D.new()
        _floor_lamp.position = Vector3(.61, 2.08, -.101)
        _floor_lamp.rotation.y = PI
        _floor_lamp.font_size = 28
        _floor_lamp.pixel_size = .0023
        _floor_lamp.outline_size = 5
        _floor_lamp.outline_modulate = Color("#22180f")
        add_child(_floor_lamp)
    _floor_lamp.text = floor_code
    _floor_lamp.modulate = Color("#ffd68d")


func slide(open: bool) -> Tween:
    if _doors and _doors.is_valid():
        _doors.kill()
    var offset := .43 if open else 0.0
    _doors = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _doors.tween_property(_left, "position", _left_home - Vector3(offset, 0, 0), .44)
    _doors.tween_property(_right, "position", _right_home + Vector3(offset, 0, 0), .44)
    return _doors
