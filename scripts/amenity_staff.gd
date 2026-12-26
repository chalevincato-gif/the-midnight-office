extends Node3D

const FIGURE := preload("res://assets/characters/detective/detective-rigged.glb")
const Detail = preload("res://scripts/world_detail.gd")
const Pose = preload("res://scripts/character/staff_pose.gd")
const Locale = preload("res://ui/game_locale.gd")
const WALK_SPEED := .95
const AUTHORED_WALK_SPEED := 1.22
const THINK_INTERVAL := .25
const TALK_DISTANCE := 2.65
const IDLE_GESTURES := [
    [Vector3(.07, -.12, .02), Vector3(-.08, .08, .025), Vector3(.04, .18, -.02)],
    [Vector3(.11, .10, -.035), Vector3(-.10, -.07, .02), Vector3(.04, .20, .03)],
    [Vector3(-.045, .20, .06), Vector3(.08, -.08, .015), Vector3(.02, .13, -.045)],
]

signal activity_started(activity: String)
signal foot_planted

enum Role { ATTENDANT, PORTER, PASSENGER }
var actor: Node3D
var trigger: Area3D
var role: Role
var activity := ""
var _animation: AnimationPlayer
var _player: Node3D
var _stations: Array[Dictionary]
var _timer: Timer
var _motion: Tween
var _turn: Tween
var _pose: Pose
var _look: Tween
var _look_target := Vector3.ZERO
var _sight_ray: PhysicsRayQueryParameters3D
var _gesture: Tween
var _idle_wait := 4.0
var _stride_mark := 0.0
var _step_dist := 0.0
var _walk_cycle := 0.0
var _walk_distance := 0.0
var _gait_origin := 0.0
var _walk_phase := 0.0
var _talking := false
var _index := 0
var _remaining := 0.0
var _attention := 0.0
var _near := false
var _response := 0
var _last_line := ""
var _last_context := ""
var _paused := false
var _yielding := false
var _idle_variation := 0


func build(parent: Node3D, west: Vector3, east: Vector3, caption: String, porter: bool) -> void:
    var first := "checklist" if porter else "sorting"
    var second := "equipment" if porter else "ledger"
    configure(Role.PORTER if porter else Role.ATTENDANT, [
        station(west, 0.0, first, 12.0),
        station(east, 0.0, second, 9.0, "Inspect"),
    ], null, 2)
    # The investigation scene looks up staff targets in its station container.
    trigger.reparent(parent)
    trigger.set_meta("caption", caption)
    set_notify_local_transform(true)


static func station(at: Vector3, yaw: float, task: String, seconds: float, clip := "Idle") -> Dictionary:
    return {"at": at, "yaw": yaw, "activity": task, "seconds": seconds, "clip": clip}


func configure(job: Role, stations: Array[Dictionary], player: Node3D, use_layer: int) -> void:
    role = job
    _stations = stations
    _player = player
    if player is DetectivePlayer:
        _sight_ray = PhysicsRayQueryParameters3D.create(
            Vector3.ZERO, Vector3.ZERO, 1, [(player as DetectivePlayer).get_rid()])
    position = stations[0].at
    name = ["ArchiveAttendant", "MaintenancePorter", "WaitingPassenger"][role]
    add_to_group("office_staff")
    actor = FIGURE.instantiate() as Node3D
    actor.scale = [Vector3(.89, .91, .91), Vector3(1.08, .985, 1.025), Vector3(.86, .955, .92)][role]
    add_child(actor)
    var tint: Color = [Color("#bba291"), Color("#a6afb0"), Color("#c2ac78")][role]
    for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
        var original := part.get_active_material(0) as StandardMaterial3D
        if original:
            var uniform := original.duplicate() as StandardMaterial3D
            uniform.albedo_color *= tint
            part.material_override = uniform
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _dress()
    if player:
        var skeleton := actor.find_child("Skeleton3D", true, false) as Skeleton3D
        if skeleton:
            _pose = Pose.new()
            _pose.active = false
            skeleton.add_child(_pose)
            _pose.configure(actor)
    if role == Role.ATTENDANT:
        Detail.box(actor, Vector3(-.084, 1.30, .172), Vector3(.074, .028, .008), Detail.finish(Color("#ad8b54")))
    _animation = actor.find_child("AnimationPlayer", true, false)
    for clip: String in ["Idle", "Walk"]:
        _animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
    _walk_cycle = _animation.get_animation("Walk").length
    _step_dist = _walk_cycle * AUTHORED_WALK_SPEED * actor.scale.x * .5
    _animation.animation_finished.connect(_gesture_finished)
    trigger = Detail.target(self, "staff", Vector3(0, 1.26, .18 if player == null else 0.0), Vector3(.65, .81, .63))
    trigger.collision_layer = use_layer
    trigger.set_meta("staff_role", ["attendant", "porter", "passenger"][role])
    actor.rotation.y = stations[0].yaw
    _timer = Timer.new()
    _timer.wait_time = THINK_INTERVAL
    _timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
    add_child(_timer)
    _timer.timeout.connect(_think)
    _settle()
    _timer.start()


func _dress() -> void:
    var rigs := actor.find_children("*", "Skeleton3D", true, false)
    if rigs.is_empty():
        return
    var skeleton := rigs.front() as Skeleton3D
    var head := skeleton.find_bone("Head")
    if head < 0:
        return
    var attached := BoneAttachment3D.new()
    attached.bone_idx = head
    skeleton.add_child(attached)
    var rest := Node3D.new()
    rest.transform = skeleton.get_bone_global_pose(head).affine_inverse() * skeleton.global_transform.affine_inverse() * actor.global_transform
    attached.add_child(rest)
    if role == Role.PORTER:
        var hat := Detail.cylinder(rest, Vector3(0, 1.796, .014), .115, .059, Detail.finish(Color("#686a55")))
        Detail.cylinder(hat, Vector3(0, -.029, .034), .123, .014, Detail.finish(Color("#464e41")))
        Detail.box(hat, Vector3(0, -.008, .116), Vector3(.046, .018, .005), Detail.finish(Color("#a38b61")))
        return
    if role == Role.PASSENGER:
        var wool := Detail.finish(Color("#434e59"))
        var crown := Detail.cylinder(rest, Vector3(0, 1.781, .014), .115, .065, wool)
        crown.scale.z = 1.20
        var visor := Detail.cylinder(rest, Vector3(0, 1.758, .088), .106, .016, wool)
        visor.scale.z = .64
        Detail.box(rest, Vector3(-.09, 1.779, .084), Vector3(.032, .018, .008),
            Detail.finish(Color("#786759"))).rotation.y = -.56
        return
    var frames := Detail.finish(Color("#866a4a"))
    for x: float in [-.044, .044]:
        for y: float in [1.674, 1.710]:
            Detail.box(rest, Vector3(x, y, .107), Vector3(.071, .005, .005), frames)
        for dx: float in [-.034, .034]:
            Detail.box(rest, Vector3(x + dx, 1.692, .107), Vector3(.005, .037, .005), frames)
        Detail.box(rest, Vector3(x * 1.79, 1.704, .057), Vector3(.006, .006, .10), frames)
    Detail.box(rest, Vector3(0, 1.704, .107), Vector3(.024, .006, .006), frames)


func pause(value: bool) -> void:
    _paused = value
    _timer.paused = value
    _update_motion_pause()
    if _turn and _turn.is_running() and value:
        _turn.pause()
    elif _turn and _turn.is_valid() and not value:
        _turn.play()


func _think() -> void:
    if not is_visible_in_tree():
        return
    var close := is_instance_valid(_player) and global_position.distance_squared_to(_player.global_position) < (8.4 if _near else 5.3)
    var sees_player := close and not _talking and (not _near or _attention > THINK_INTERVAL) and _can_see_player()
    if sees_player and not _near:
        _near = true
        _acknowledge(1.45, false)
    elif not close:
        _near = false
    if _attention > 0.0 and not close and not _talking:
        end_attention()
    if _motion and _motion.is_valid():
        _update_motion_pause()
    if _attention > 0.0:
        _attention -= THINK_INTERVAL
        if _attention <= 0.0:
            end_attention()
        elif _talking or sees_player:
            _track_player()
        if _talking or activity != "walking":
            return
    if _motion and _motion.is_valid():
        return
    _idle_wait -= THINK_INTERVAL
    if _pose and _idle_wait <= 0.0 and _animation.current_animation == "Idle":
        var gestures: Array = IDLE_GESTURES[role]
        _accent(gestures[_idle_variation % gestures.size()], .46, .56)
        _idle_variation += 1
        _idle_wait = [7.75, 9.0, 6.25][role] + float(_idle_variation % 3) * 1.35
    _remaining -= THINK_INTERVAL
    if _remaining <= 0.0 and role != Role.PASSENGER:
        _go((_index + 1) % _stations.size())


func react_to_train(present: bool) -> void:
    var next := 1 if present else 0
    if _index != next:
        if present and not _talking:
            _accent(Vector3(-.055, -.24, .035), .28, .28)
        _go(next)
    elif present and not _talking and activity != "walking":
        _accent(Vector3(.035, -.15, .02), .32, .45)


func _go(index: int, phase := 0.0, next_foot := -1.0) -> void:
    if _motion:
        _motion.kill()
    _index = index
    var destination: Vector3 = _stations[index].at
    var offset := destination - position
    if offset.length_squared() < .001:
        _settle()
        return
    activity = "walking"
    if not _talking:
        _face(atan2(offset.x, offset.z), .32)
    var travel_time := offset.length() / WALK_SPEED + .14
    var from := position
    _stride_mark = next_foot if next_foot >= 0.0 else _step_dist * .94
    _yielding = false
    _walk_distance = 0.0
    _gait_origin = phase
    _walk_phase = phase
    _motion = create_tween().bind_node(self)
    _motion.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    _motion.tween_interval(.13 if _player else .02)
    _motion.tween_callback(func() -> void:
        _animation.play("Walk", .18)
        if _gait_origin > 0.0:
            _animation.seek(_gait_origin))
    _motion.tween_method(_walk_pose.bind(from, destination, travel_time), 0.0, 1.0, travel_time)
    _motion.tween_callback(_settle)
    _update_motion_pause()


func _walk_pose(progress: float, from: Vector3, destination: Vector3, seconds: float) -> void:
    var ramp := minf(.23, .14 / seconds)
    var normalized := progress - ramp * .5
    var velocity := 1.0
    if progress < ramp:
        velocity = progress / ramp
        normalized = progress * velocity * .5
    elif progress > 1.0 - ramp:
        velocity = (1.0 - progress) / ramp
        normalized = 1.0 - ramp - (1.0 - progress) * velocity * .5
    var length := from.distance_to(destination)
    var covered := length * normalized / (1.0 - ramp)
    position = from.lerp(destination, normalized / (1.0 - ramp))
    _walk_distance = covered
    _walk_phase = fposmod(_gait_origin + covered * _walk_cycle / (_step_dist * 2.0), _walk_cycle)
    _animation.speed_scale = clampf(velocity * length / (seconds * (1.0 - ramp) * AUTHORED_WALK_SPEED * actor.scale.x), .08, 1.2)
    if covered >= _stride_mark:
        _stride_mark += _step_dist
        if _player and global_position.distance_squared_to(_player.global_position) < 36.0:
            foot_planted.emit()


func _update_motion_pause() -> void:
    if not _motion or not _motion.is_valid():
        _animation.speed_scale = 0.0 if _paused else 1.0
        return
    if is_instance_valid(_player):
        var toward_player := _player.global_position - global_position
        var toward_station: Vector3 = _stations[_index].at - position
        toward_player.y = 0.0
        toward_station.y = 0.0
        # Yield when the player is ahead. Keep walking when they step behind us.
        var gap := 1.13 if _yielding else .91
        _yielding = toward_player.length_squared() < gap * gap and toward_player.dot(toward_station) > 0.0
    if _paused or _yielding or _talking:
        _motion.pause()
        if _paused:
            _animation.speed_scale = 0.0
        elif _animation.current_animation != "Idle":
            _animation.speed_scale = 1.0
            _animation.play("Idle", .20)
    else:
        if not _motion.is_running():
            _face_station()
            _animation.play("Walk", .22)
            _animation.seek(_walk_phase)
            _motion.play()


func _settle() -> void:
    var task := _stations[_index]
    _remaining = task.seconds
    activity = task.activity
    _animation.speed_scale = 1.0
    _idle_wait = [5.0, 6.0, 4.1][role]
    if not _talking:
        _face(task.yaw)
        _animation.play(task.clip, .27, .82 if task.clip != "Idle" else 1.0)
    activity_started.emit(activity)


func _gesture_finished(_clip: StringName) -> void:
    _animation.play("Idle", .32)


func _face_station() -> void:
    if activity == "walking":
        var offset: Vector3 = _stations[_index].at - position
        if offset.length_squared() > .001:
            _face(atan2(offset.x, offset.z))
    else:
        _face(_stations[_index].yaw)


func _face(yaw: float, seconds := .42) -> void:
    if _turn:
        _turn.kill()
    _turn = create_tween().set_trans(Tween.TRANS_SINE)
    _turn.tween_property(actor, "rotation:y", actor.rotation.y + angle_difference(actor.rotation.y, yaw), seconds)


func _notification(what: int) -> void:
    if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and is_instance_valid(trigger) and trigger.get_parent() != self:
        trigger.position = position + Vector3(0, 1.26, .18)


func _can_see_player() -> bool:
    var traveler := _player as DetectivePlayer
    if not traveler or not traveler.controls_enabled:
        return false
    _sight_ray.from = global_position + Vector3.UP * 1.53
    _sight_ray.to = traveler.camera.global_position
    return get_world_3d().direct_space_state.intersect_ray(_sight_ray).is_empty()


func _acknowledge(seconds: float, conversation: bool) -> void:
    _attention = seconds
    _talking = conversation
    _track_player()
    if conversation:
        var toward := _player.global_position - global_position
        _face(atan2(toward.x, toward.z), .44)
        _animation.speed_scale = 1.0
        _animation.play("Idle", .23)
        _accent([Vector3(.13, 0, -.018), Vector3(.19, .025, .02), Vector3(.09, -.035, .052)][role], .26, .22)
        _update_motion_pause()
    else:
        var greet := Vector3(.065, 0, 0)
        match role:
            Role.ATTENDANT:
                # A glance up from the archive alternates with a short nod.
                if _idle_variation % 2 == 0:
                    greet = Vector3(-.075, .015, .028)
            Role.PORTER:
                greet = Vector3(.10, .015, 0)
            Role.PASSENGER:
                greet = Vector3(.06, 0, .024)
        _accent(greet, .28, .12)


func _track_player() -> void:
    if not _pose:
        return
    var eye := (_player as DetectivePlayer).camera.global_position
    var toward := actor.global_basis.orthonormalized().inverse() * (eye - (global_position + Vector3.UP * 1.57))
    var yaw := clampf(atan2(toward.x, toward.z), -.58, .58)
    var pitch := clampf(-atan2(toward.y, Vector2(toward.x, toward.z).length()), -.24, .23)
    if _talking and absf(yaw) > .48 and (not _turn or not _turn.is_running()):
        var direction := eye - global_position
        _face(atan2(direction.x, direction.z), .52)
    _aim_pose(Vector3(pitch, yaw, 0), .24)


func _aim_pose(value: Vector3, duration: float) -> void:
    if not _pose or value.distance_squared_to(_look_target) < .0001:
        return
    _look_target = value
    if _look:
        _look.kill()
    _pose.active = true
    _look = create_tween().set_trans(Tween.TRANS_SINE)
    _look.tween_property(_pose, "focus", value, duration)
    _look.tween_callback(_rest_pose)


func _accent(value: Vector3, attack: float, hold: float) -> void:
    if not _pose:
        return
    if _gesture:
        _gesture.kill()
    _pose.active = true
    _gesture = create_tween().set_trans(Tween.TRANS_SINE)
    _gesture.tween_property(_pose, "accent", value, attack)
    _gesture.tween_interval(hold)
    _gesture.tween_property(_pose, "accent", Vector3.ZERO, .50)
    _gesture.tween_callback(_rest_pose)


func _rest_pose() -> void:
    if _pose.focus.is_zero_approx() and _pose.accent.is_zero_approx():
        _pose.active = false


func end_attention() -> void:
    var was_talking := _talking
    _talking = false
    _attention = 0.0
    _aim_pose(Vector3.ZERO, .34)
    if was_talking:
        _face_station()
        if activity != "walking" and _remaining > 3.0 and _stations[_index].clip != "Idle":
            _animation.play(_stations[_index].clip, .30, .80)
        _update_motion_pause()


func activity_state() -> Dictionary:
    return {"position": position, "yaw": actor.rotation.y, "index": _index,
        "walking": activity == "walking", "remaining": _remaining, "response": _response,
        "line": _last_line, "context": _last_context, "walk_phase": _walk_phase,
        "idle_wait": _idle_wait, "idle_variation": _idle_variation,
        "next_foot": maxf(0.0, _stride_mark - _walk_distance)}


func restore_activity(state: Dictionary) -> void:
    position = state.position
    actor.rotation.y = state.yaw
    _index = clampi(int(state.index), 0, _stations.size() - 1)
    _response = state.response
    _last_line = state.line
    _last_context = state.context
    _idle_variation = state.get("idle_variation", 0)
    if state.walking:
        _go(_index, state.get("walk_phase", 0.0), state.get("next_foot", -1.0))
    else:
        _settle()
        _remaining = state.remaining
        _idle_wait = state.get("idle_wait", _idle_wait)


func dialogue(progress: int, context: String) -> String:
    if _talking:
        return ""
    var lines: Array
    match role:
        Role.ATTENDANT:
            lines = ["Leave your reports with me. I'll see that they're filed.",
                "The kettle should still be full. You've earned a cup.",
                "Put the latest sheets on top. I'll sort them by floor."] if progress >= 4 else [
                "Back on rounds? I'll keep the desk lamp on.",
                "Last shift filed everything under M. I'm still sorting it out.",
                "I put the old ledgers by the shelves. They go back further than I do.",
                "Rain again. At least it's quiet enough to hear the pages turn."]
        Role.PORTER:
            lines = ["I check the contacts before I touch the cabinet.",
                "I keep a spare pencil in the stores. The checklist always outlasts the first one.",
                "Lift 04 has a separate feed. I'll finish my checks here."]
            if context == "extractor running":
                lines.push_front("That's the extractor winding up. It settles in a moment.")
        Role.PASSENGER:
            lines = [
                "I'm waiting for the stopping service. It takes its time this late.",
                "I used to wait inside. Out here you can hear the trains coming.",
                "I'll stay here a while. The booking hall's warmer, if you need it.",
                "After midnight, I tell the time by which train I can hear."]
            if context == "train departing":
                lines = ["You can feel it through the paving as it pulls away.",
                    "That one's gone. Mine's still due."]
            elif context == "train present":
                lines = ["That's the through service. Mine stops here a little later.",
                    "I thought that was mine for a moment. I can wait."]
    if context != _last_context:
        _response = 0
        _last_context = context
    var line: String = lines[_response % lines.size()]
    _response += 1
    if line == _last_line:
        line = lines[_response % lines.size()]
        _response += 1
    _last_line = line
    _acknowledge(Locale.reading_time(Locale.display(line)) + .12, true)
    return line


func hold_spoken_attention(seconds: float) -> void:
    _attention = maxf(_attention, seconds)
