extends Node3D

const Character = preload("res://scripts/character/detective_character.gd")

@onready var _player: Character = $DetectiveCharacter
@onready var _exhibit: Node3D = $Workbench/Exhibit
@onready var _envelope: Node3D = $Workbench/Envelope
@onready var _prompt: Label = $HUD/Prompt

var evidence_recovered := false


func _ready() -> void:
    _player.interaction_requested.connect(_interact)
    _player.interaction_finished.connect(_finish_interaction)
    _player.pickup_contact.connect(_lift_envelope)
    _player.pause_changed.connect(func(value: bool) -> void: $HUD/Pause.visible = value)


func _process(_delta: float) -> void:
    if _player.paused:
        _prompt.text = ""
        return
    var target := _nearby_target()
    if _player._action_remaining > 0.0:
        _prompt.text = ""
    elif target == _envelope:
        _prompt.text = "E  ·  Pick up the evidence sleeve"
    elif target == _exhibit:
        _prompt.text = "E  ·  Inspect the photograph"
    else:
        _prompt.text = "Evidence sleeve recovered" if evidence_recovered else ""


func _nearby_target() -> Node3D:
    var closest: Node3D
    var best_distance := .86
    for target: Node3D in [_envelope, _exhibit]:
        if target == _envelope and evidence_recovered:
            continue
        var offset := target.global_position - _player.global_position
        if offset.z > .20:
            continue
        var distance := Vector2(offset.x, offset.z).length()
        if distance < best_distance:
            closest = target
            best_distance = distance
    return closest


func _interact() -> void:
    var target := _nearby_target()
    if target:
        _player.interact_with(target.global_position, target == _envelope)


func _finish_interaction(pickup: bool) -> void:
    if pickup:
        evidence_recovered = true
        _envelope.hide()


func _lift_envelope() -> void:
    _envelope.reparent(_player.pickup_socket, false)
    _envelope.transform = Transform3D(Basis.from_euler(Vector3(0, 0, -.24)), Vector3(.015, .119, .055))
