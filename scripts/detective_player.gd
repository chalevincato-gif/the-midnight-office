extends CharacterBody3D
class_name DetectivePlayer

signal footstep

const AnimationRig = preload("res://scripts/character/detective_animation.gd")
const Reach = preload("res://scripts/character/detective_reach.gd")
const Perspective = preload("res://scripts/character/office_perspective.gd")
const STAND_PITCH := Vector2(-1.35, 1.35)
const WALK_ACCELERATION := 20.0
const RUN_ACCELERATION := 18.0
const BRAKE_ACCELERATION := 30.0
const RUN_STEPS := 2.86

@export var mouse_sensitivity := .0025
@export var eye_height := 1.65
@export var spawn_position := Vector3(-.62, .025, 4.70)

var look_pitch := 0.0
var controls_enabled := true
var seated := false
var changing_posture := false
var seat_yaw := 0.0
var seat_yaw_limit := 1.18
var seat_pitch_range := STAND_PITCH
var right_hand: BoneAttachment3D
var hand_reach: Reach
var walking_speed := 0.0

var _avatar_meshes: Array[MeshInstance3D] = []
var _eye_body: MeshInstance3D
var _eye_body_source: MeshInstance3D
var _showing_avatar := true
var _face := 0.0
var _gesture := ""
var _gesture_elapsed := 0.0
var _gesture_hold := 0.0
var _animation: AnimationPlayer
var _capture_frames := 0
var _step_phase := .55
var _locomotion_speed := 0.0
var _interaction_ray := PhysicsRayQueryParameters3D.new()

@onready var camera: Camera3D = $Camera3D
@onready var perspective: Perspective = $Perspective
@onready var avatar: Node3D = $Avatar
@onready var animation_tree: AnimationTree = $AnimationTree


func _ready() -> void:
	position = spawn_position
	camera.position.y = eye_height
	_face = avatar.global_rotation.y
	_animation = avatar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	AnimationRig.build(animation_tree, _animation, true)
	right_hand = AnimationRig.hand_socket(avatar)
	hand_reach = Reach.new()
	hand_reach.name = "CupReach"
	hand_reach.active = false
	hand_reach.influence = 0.0
	right_hand.get_parent().add_child(hand_reach)
	for mesh: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		_avatar_meshes.append(mesh)
	_build_eye_body(_avatar_meshes.front())
	perspective.build(self, camera)
	_interaction_ray.collide_with_areas = true
	_interaction_ray.hit_from_inside = true
	_interaction_ray.exclude = [get_rid()]
	_update_avatar(0.0)
	_capture_mouse()


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if enabled:
		_capture_mouse()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func arrive(at: Vector3, fallback: Vector3, clip_distance: float, keep_camera := false) -> void:
	global_position = at
	spawn_position = fallback
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	walking_speed = 0.0
	_locomotion_speed = 0.0
	_step_phase = .55
	look_pitch = 0.0
	camera.transform = Transform3D(Basis.IDENTITY, Vector3(0, eye_height, 0))
	camera.far = clip_distance
	_face = PI
	avatar.global_rotation.y = _face
	perspective.reset_follow(not keep_camera)


func _capture_mouse() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	_capture_frames = 1
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	_capture_frames = maxi(0, _capture_frames - 1)


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion == null or not controls_enabled or changing_posture:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or _capture_frames > 0:
		return
	var turn := -motion.screen_relative.x * mouse_sensitivity
	if seated:
		camera.rotation.y = clampf(camera.rotation.y + turn, seat_yaw - seat_yaw_limit, seat_yaw + seat_yaw_limit)
	elif not is_zero_approx(turn):
		var facing := avatar.global_basis
		rotate_y(turn)
		avatar.global_basis = facing
	var pitch_range := seat_pitch_range if seated else STAND_PITCH
	look_pitch = clampf(look_pitch - motion.screen_relative.y * mouse_sensitivity, pitch_range.x, pitch_range.y)
	camera.rotation.x = look_pitch
	perspective.follow_look()


func _physics_process(delta: float) -> void:
	if not _gesture.is_empty():
		_gesture_elapsed += delta
		_gesture_hold = maxf(0.0, _gesture_hold - delta)
		var clip := "Pickup" if _gesture == "PutDown" else _gesture
		if _gesture_elapsed >= _animation.get_animation(clip).length:
			_gesture = ""
	if global_position.y < -2.0:
		global_position = spawn_position
		velocity = Vector3.ZERO
	if not controls_enabled or seated or changing_posture:
		velocity = Vector3.ZERO
		move_and_slide()
		walking_speed = 0.0
	else:
		_move(delta)
	perspective.update(delta)
	_update_avatar(delta)


func _move(delta: float) -> void:
	var stick := Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_D))
		- float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_S))
		- float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_W)))
	if _gesture_hold > 0.0:
		stick = Vector2.ZERO
	var direction := (global_basis * Vector3(stick.x, 0.0, stick.y)).normalized()
	var running := Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SHIFT)
	var speed := AnimationRig.RUN_SPEED if running else AnimationRig.WALK_SPEED
	var horizontal := Vector2(velocity.x, velocity.z)
	var goal := Vector2(direction.x, direction.z) * speed
	var accel := RUN_ACCELERATION if running else WALK_ACCELERATION
	if stick == Vector2.ZERO or horizontal.dot(goal) < 0.0:
		accel = BRAKE_ACCELERATION
	horizontal = horizontal.move_toward(goal, accel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	velocity.y = -.2 if is_on_floor() else velocity.y - 12.0 * delta
	move_and_slide()
	var traveled := get_real_velocity()
	walking_speed = Vector2(traveled.x, traveled.z).length()
	if direction != Vector3.ZERO and walking_speed > .26:
		if not _gesture.is_empty() and _gesture_elapsed >= .16:
			animation_tree.set("parameters/%sShot/request" % _gesture, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			_gesture = ""
		if _gesture.is_empty():
			_face = atan2(traveled.x, traveled.z)
	if is_on_floor() and walking_speed > .35:
		var cadence := AnimationRig.WALK_STEPS * minf(walking_speed / AnimationRig.WALK_SPEED, 1.0)
		var stride := clampf(inverse_lerp(AnimationRig.WALK_SPEED, AnimationRig.RUN_SPEED, walking_speed), 0.0, 1.0)
		_step_phase += delta * lerpf(cadence, RUN_STEPS, stride)
		if _step_phase >= 1.0:
			_step_phase -= 1.0
			footstep.emit()
	elif walking_speed < .06 or not is_on_floor():
		_step_phase = .55


func gesture(clip: String, target: Vector3, hold: float = 0.0) -> void:
	if seated:
		return
	var offset := target - global_position
	if Vector2(offset.x, offset.z).length_squared() > .02:
		_face = atan2(offset.x, offset.z)
	if _gesture == clip and _gesture_elapsed < .28 and hold == 0.0:
		return
	if not _gesture.is_empty() and _gesture != clip:
		animation_tree.set("parameters/%sShot/request" % _gesture, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_gesture = clip
	_gesture_elapsed = 0.0
	_gesture_hold = hold
	animation_tree.set("parameters/%sShot/request" % clip, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _update_avatar(delta: float) -> void:
	avatar.global_rotation.y = lerp_angle(avatar.global_rotation.y, _face, 1.0 - exp(-16.0 * delta))
	avatar.visible = not seated
	var blend := minf(walking_speed, AnimationRig.RUN_SPEED) if walking_speed > .045 else 0.0
	_locomotion_speed = move_toward(_locomotion_speed, blend, 23.0 * delta)
	animation_tree.set("parameters/Locomotion/blend_position", _locomotion_speed)
	var show_model := perspective.shows_avatar()
	_eye_body.visible = not seated and not show_model and camera.current and not perspective.close_up and look_pitch < -.30
	if _eye_body.visible:
		var down_edge := maxf(0.0, -look_pitch + deg_to_rad(camera.fov * .5) - PI * .5)
		var behind := Vector3(global_basis.z.x, 0, global_basis.z.z).normalized()
		# Keep the cropped top of the coat below the lens, even at full downward pitch.
		_eye_body.global_transform = _eye_body_source.global_transform.translated(behind * (.32 + .64 * tan(down_edge)))
	if _showing_avatar == show_model:
		return
	_showing_avatar = show_model
	for mesh in _avatar_meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if show_model else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func aimed_area(mask: int, distance: float) -> Area3D:
	var view := perspective.view()
	var origin := view.global_position
	var eye := camera.global_position
	_interaction_ray.collision_mask = 1 | mask
	_interaction_ray.from = origin
	_interaction_ray.to = origin - view.global_basis.z * (distance + origin.distance_to(eye))
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(_interaction_ray)
	var area := hit.get("collider") as Area3D
	if not area or view == camera:
		return area
	var contact: Vector3 = hit.position
	if eye.distance_squared_to(contact) > distance * distance:
		return null
	# The camera can see around a corner before the detective can reach around it.
	_interaction_ray.collision_mask = 1
	_interaction_ray.from = eye
	_interaction_ray.to = contact
	return area if space.intersect_ray(_interaction_ray).is_empty() else null


func _build_eye_body(source: MeshInstance3D) -> void:
	# The single imported skin also drives the lower body seen when looking down.
	# Selecting the triangles in bind pose keeps the face and shoulders out of the eye view.
	var lower_body := ArrayMesh.new()
	var arms := _arm_bindings(source)
	for surface in source.mesh.get_surface_count():
		var arrays := source.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var keep := PackedByteArray()
		keep.resize(vertices.size())
		for i in vertices.size():
			if vertices[i].y >= 1.02:
				continue
			var arm_weight := 0.0
			for influence in 4:
				var weight_index := i * 4 + influence
				if arms[bones[weight_index]]:
					arm_weight += weights[weight_index]
			keep[i] = int(arm_weight < .4)
		var lower_indices := PackedInt32Array()
		for index in range(0, indices.size(), 3):
			if keep[indices[index]] and keep[indices[index + 1]] and keep[indices[index + 2]]:
				lower_indices.append(indices[index])
				lower_indices.append(indices[index + 1])
				lower_indices.append(indices[index + 2])
		if lower_indices.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = lower_indices
		lower_body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		lower_body.surface_set_material(lower_body.get_surface_count() - 1, source.get_active_material(surface))
	_eye_body = MeshInstance3D.new()
	_eye_body_source = source
	_eye_body.name = "EyeViewLowerBody"
	_eye_body.mesh = lower_body
	_eye_body.skin = source.skin
	_eye_body.skeleton = source.skeleton
	_eye_body.layers = Perspective.HAND_LAYER
	_eye_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eye_body.transform = source.transform
	_eye_body.hide()
	source.get_parent().add_child(_eye_body)


func _arm_bindings(source: MeshInstance3D) -> PackedByteArray:
	var skeleton := source.get_node(source.skeleton) as Skeleton3D
	var arms := PackedByteArray()
	arms.resize(source.skin.get_bind_count())
	for i in arms.size():
		var bone := String(source.skin.get_bind_name(i))
		if bone.is_empty():
			bone = skeleton.get_bone_name(source.skin.get_bind_bone(i))
		arms[i] = int(bone.begins_with("UpperArm_") or bone.begins_with("Forearm_") or bone.begins_with("Hand_"))
	return arms
