extends CharacterBody3D

signal interaction_requested
signal interaction_finished(pickup: bool)
signal pickup_contact
signal pause_changed(paused: bool)

const DetectiveAnimation = preload("res://scripts/character/detective_animation.gd")
const WALK_SPEED := DetectiveAnimation.WALK_SPEED
const RUN_SPEED := DetectiveAnimation.RUN_SPEED
const ORBIT_HEIGHT := Vector3(0.0, 1.27, 0.0)

@onready var _model: Node3D = $Model
@onready var _orbit: Node3D = $Orbit
@onready var _arm: SpringArm3D = $Orbit/SpringArm3D
@onready var _animation: AnimationPlayer = $Model.find_child("AnimationPlayer", true, false)
@onready var _tree: AnimationTree = $AnimationTree
@onready var _footsteps: AudioStreamPlayer3D = $Footsteps

var paused := false
var walking_speed := 0.0
var pickup_socket: BoneAttachment3D
var _yaw := 0.0
var _pitch := -.21
var _capture_frames := 0
var _step_phase := 0.0
var _action_remaining := 0.0
var _action_duration := 0.0
var _action_yaw := 0.0
var _picking_up := false
var _has_gripped := false


func _ready() -> void:
	_orbit.global_position = global_position + ORBIT_HEIGHT
	_orbit.rotation = Vector3(_pitch, _yaw, 0)
	_arm.add_excluded_object(get_rid())
	DetectiveAnimation.build(_tree, _animation)
	pickup_socket = DetectiveAnimation.hand_socket(_model)
	_capture_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		set_paused(not paused)
		get_viewport().set_input_as_handled()
	elif not paused and event is InputEventMouseMotion and _capture_frames == 0:
		_yaw = wrapf(_yaw - event.screen_relative.x * .003, -PI, PI)
		_pitch = clampf(_pitch - event.screen_relative.y * .0025, -1.05, .35)
	elif not paused and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		interaction_requested.emit()


func _process(delta: float) -> void:
	_capture_frames = maxi(0, _capture_frames - 1)
	if paused:
		return
	var weight := 1.0 - exp(-12.0 * delta)
	_orbit.global_position = _orbit.global_position.lerp(global_position + ORBIT_HEIGHT, weight)
	_orbit.rotation.y = lerp_angle(_orbit.rotation.y, _yaw, weight)
	_orbit.rotation.x = lerpf(_orbit.rotation.x, _pitch, weight)


func _physics_process(delta: float) -> void:
	if paused:
		return
	if _action_remaining > 0.0:
		_model.rotation.y = lerp_angle(_model.rotation.y, _action_yaw, 1.0 - exp(-16.0 * delta))
		_action_remaining = maxf(0.0, _action_remaining - delta)
		if _picking_up and not _has_gripped and _action_remaining < _action_duration * .57:
			_has_gripped = true
			pickup_contact.emit()
		if _action_remaining == 0.0:
			interaction_finished.emit(_picking_up)
	var input := Vector2.ZERO
	if _action_remaining == 0.0:
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var direction := Vector3(input.x, 0.0, input.y).normalized().rotated(Vector3.UP, _orbit.rotation.y)
	var speed := RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	var lateral := Vector2(velocity.x, velocity.z)
	lateral = lateral.move_toward(Vector2(direction.x, direction.z) * speed, (13.0 if input == Vector2.ZERO else 9.0) * delta)
	velocity.x = lateral.x
	velocity.z = lateral.y
	velocity.y = -.3 if is_on_floor() else velocity.y - 19.0 * delta
	move_and_slide()
	if direction != Vector3.ZERO:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-14.0 * delta))
	var ground_velocity := get_real_velocity()
	walking_speed = Vector2(ground_velocity.x, ground_velocity.z).length()
	_tree.set("parameters/Locomotion/blend_position", walking_speed)
	if is_on_floor() and walking_speed > .32:
		var running := clampf(inverse_lerp(WALK_SPEED, RUN_SPEED, walking_speed), 0.0, 1.0)
		_step_phase += delta * lerpf(walking_speed / WALK_SPEED * DetectiveAnimation.WALK_STEPS, 2.86, running)
		if _step_phase >= 1.0:
			_step_phase -= 1.0
			_footsteps.pitch_scale = randf_range(.91, 1.08)
			_footsteps.play()
	else:
		_step_phase = .55


func interact_with(target: Vector3, pickup: bool) -> bool:
	if _action_remaining > 0.0 or not is_on_floor() or walking_speed > .4:
		return false
	var facing := target - global_position
	_action_yaw = atan2(facing.x, facing.z)
	velocity = Vector3.ZERO
	_picking_up = pickup
	_has_gripped = false
	var clip := "Pickup" if pickup else "Inspect"
	_action_duration = _animation.get_animation(clip).length
	_action_remaining = _action_duration
	_tree.set("parameters/%sShot/request" % clip, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	return true


func set_paused(value: bool) -> void:
	paused = value
	_tree.active = not value
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_capture_mouse()
	pause_changed.emit(value)


func _capture_mouse() -> void:
	_capture_frames = 4
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
