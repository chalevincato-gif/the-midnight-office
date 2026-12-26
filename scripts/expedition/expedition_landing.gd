extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")

const Lift = preload("res://scripts/expedition/service_lift.gd")

@export var atmosphere: Environment

var lift: Lift
var targets: Dictionary[String, Area3D] = {}
var shift_props: Dictionary[String, Node3D] = {}
var _shell: StaticBody3D


func _ready() -> void:
    prepare_layout()


func prepare_layout() -> void:
    pass


func starting_point() -> Vector3:
    return to_global(Vector3(0, .015, .43))


func _build_return_lift(point: Vector3) -> void:
    lift = Lift.new()
    lift.name = "ReturnLift"
    add_child(lift)
    lift.position = point
    lift.build("SERVICE LIFT   /   04", "expedition_return")
    targets["return"] = lift.trigger


func _target(id: String, caption: String, station: String, point: Vector3, extent: Vector3,
        orientation := Basis.IDENTITY) -> Area3D:
    var area := Area3D.new()
    area.transform = Transform3D(orientation, point)
    area.collision_layer = 2
    area.collision_mask = 0
    area.monitoring = false
    area.monitorable = false
    area.set_meta("interactable", true)
    area.set_meta("station_id", station)
    area.set_meta("observation", id)
    area.set_meta("caption", caption)
    _box_shape(area, Vector3.ZERO, extent)
    add_child(area)
    targets[id] = area
    return area


func _collider(point: Vector3, extent: Vector3, orientation := Basis.IDENTITY) -> void:
    _box_shape(_shell, point, extent, orientation)


func _box_shape(parent: CollisionObject3D, point: Vector3, extent: Vector3, orientation := Basis.IDENTITY) -> void:
    var shape := BoxShape3D.new()
    shape.size = extent
    var box := CollisionShape3D.new()
    box.shape = shape
    box.transform = Transform3D(orientation, point)
    parent.add_child(box)


func _light(point: Vector3, tint: Color, energy: float, reach: float) -> OmniLight3D:
    var lamp := OmniLight3D.new()
    lamp.position = point
    lamp.light_color = tint
    lamp.light_energy = energy
    lamp.omni_range = reach
    lamp.omni_attenuation = 1.5
    lamp.shadow_enabled = false
    add_child(lamp)
    return lamp


func _sign(parent: Node3D, copy: String, point: Vector3, yaw: float, tint: Color, size: float) -> Label3D:
    var label := Label3D.new()
    DisplayCopy.set_text(label, copy)
    label.position = point
    label.rotation.y = yaw
    label.modulate = tint
    label.outline_size = 0
    label.font_size = 28
    label.pixel_size = size
    parent.add_child(label)
    return label
