extends SceneTree

const SCENE := "res://scenes/game/DetectiveOffice.tscn"
const CAPTURES := "res://.godot/phase1"

var office: DetectiveOffice
var player: DetectivePlayer
var failures: int = 0

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    root.set_meta("casework_profile_path", "")
    change_scene_to_file(SCENE)
    await scene_changed
    office = current_scene as DetectiveOffice
    player = office.player
    await _physics_ticks(30)
    if "--render" in OS.get_cmdline_user_args():
        await _render_run()
    else:
        await _verify_office()
    print("OFFICE CHECK failures=%d" % failures)
    quit(0 if failures == 0 else 1)

func _verify_office() -> void:
    _check(player.is_on_floor(), "Spawn rests on floor")
    _check(is_equal_approx(office.camera.global_position.y - player.position.y, 1.65), "Camera is 1.65 m above feet")
    var start := player.position
    _key(KEY_W, true)
    await _physics_ticks(30)
    _key(KEY_W, false)
    _check(player.position.distance_to(start) > 1.6, "Normal WASD moves the player")

    var aim := InputEventMouseMotion.new()
    aim.relative = Vector2(24, -10)
    var old_yaw := player.rotation.y
    var old_pitch := player.look_pitch
    Input.parse_input_event(aim)
    Input.flush_buffered_events()
    _check(player.rotation.y < old_yaw and player.look_pitch > old_pitch, "Mouse look updates yaw and pitch")

    var route := [
        [Vector3(-2.03, 0, -.85), "telephone", Vector3(-3.34, 1.00, -.855)],
        [Vector3(-1.93, 0, -1.78), "main_desk", Vector3(-3.446, 0.87, -1.248)],
        [Vector3(-.78, 0, -1.96), "evidence_board", Vector3(-.78, 1.70, -3.15)],
        [Vector3(5.63, 0, .34), "", Vector3.ZERO],
        [Vector3(5.67, 0, -1.75), "", Vector3.ZERO],
        [Vector3(6.40, 0, -1.76), "cctv", Vector3(6.415, 1.14, -2.77)],
        [Vector3(5.65, 0, -1.72), "", Vector3.ZERO],
        [Vector3(5.63, 0, 1.48), "", Vector3.ZERO],
        [Vector3(7.55, 0, 2.09), "archive", Vector3(8.63, 1.19, 2.09)],
        [Vector3(5.81, 0, .62), "", Vector3.ZERO],
        [Vector3(.15, 0, .26), "", Vector3.ZERO],
        [Vector3(-1.93, 0, -1.78), "main_desk", Vector3(-3.446, 0.87, -1.248)],
    ]
    for step: Array in route:
        await _walk_to(step[0])
        var station: String = step[1]
        if station.is_empty():
            continue
        _look_at(step[2])
        await _physics_ticks(3)
        var focused: String = ""
        if office.current_target:
            focused = office.current_target.get_meta("station_id")
        _check(focused == station and office.prompt.visible,
            "Aimed ray focuses %s from walkable approach (got '%s')" % [station, focused])
        _tap(KEY_E)
        await _physics_ticks(2)
        _check(office.station_panel.visible and office.active_station == station and not player.controls_enabled,
            "E opens %s and locks movement" % station)
        _tap(KEY_ESCAPE)
        await _physics_ticks(2)
        _check(not office.station_panel.visible and player.controls_enabled, "Escape resumes exploration")
    _check(office.investigation.evidence_ids().is_empty() and office.investigation.deduction_ids().is_empty(),
        "Station visits alone leave the investigation unchanged")
    await _verify_interaction_ray()

    _look_at(Vector3(0, 1.65, 15))
    await _walk_to(Vector3(-.93, 0, 4.72))
    _look_at(Vector3(player.position.x, 1.65, 8.0))
    _key(KEY_W, true)
    await _physics_ticks(150)
    _key(KEY_W, false)
    _check(player.position.z < 5.11 and player.position.z > 4.7 and player.is_on_floor(),
        "Holding forward against the closed entrance cannot leave the floor or room")
    _check(_perimeter_is_closed(), "Exterior, floor and ceiling physics rays hit the extended room")
    _tap(KEY_ESCAPE)
    _check(not player.controls_enabled, "Escape releases look outside a station")
    var click := InputEventMouseButton.new()
    click.button_index = MOUSE_BUTTON_LEFT
    click.pressed = true
    Input.parse_input_event(click)
    Input.flush_buffered_events()
    _check(player.controls_enabled, "Left click recaptures exploration controls")


func _verify_interaction_ray() -> void:
    var before := player.position
    var aim := Vector3(-0.78, 1.76, -3.06)
    player.position = Vector3(-0.78, 0.01, 0)
    await _physics_ticks(2)
    _look_at(aim)
    await _physics_ticks(2)
    _tap(KEY_E)
    await _physics_ticks(2)
    _check(office.current_target == null and not office.station_panel.visible, "Board is unavailable outside interaction reach")

    player.position = Vector3(-0.78, 0.01, -1.92)
    await _physics_ticks(2)
    _look_at(aim)
    await _physics_ticks(2)
    _check(office.current_target != null, "An in-range unobstructed board gives a target")
    _tap(KEY_E)
    _look_at(Vector3(-0.78, 1.76, 0))
    await _physics_ticks(2)
    _check(not office.station_panel.visible, "Interaction rechecks the ray if the player turns before the physics tick")

    player.position = Vector3(-0.78, 0.01, -4.25)
    await _physics_ticks(2)
    _look_at(aim)
    await _physics_ticks(2)
    _tap(KEY_E)
    await _physics_ticks(2)
    _check(office.current_target == null and not office.station_panel.visible, "An in-range board cannot be used through the wall")
    player.position = before
    await _physics_ticks(2)

func _perimeter_is_closed() -> bool:
    var world := player.get_world_3d().direct_space_state
    var origins: Array[Vector3] = []
    var ends: Array[Vector3] = []
    var boundary := [
        Vector2(-4.2, -3.3), Vector2(9.45, -3.3), Vector2(9.45, 5.3), Vector2(4.2, 5.3),
        Vector2(4.2, 3.3), Vector2(1.35, 3.3), Vector2(1.35, 5.45), Vector2(-2.18, 5.45),
        Vector2(-2.18, 3.3), Vector2(-4.2, 3.3),
    ]
    for i in boundary.size():
        var start: Vector2 = boundary[i]
        var finish: Vector2 = boundary[(i + 1) % boundary.size()]
        var count := ceili(start.distance_to(finish) / 0.25)
        var inward := (finish - start).normalized().orthogonal() * -1.0
        for point in count:
            var edge := start.lerp(finish, (point + 0.5) / count)
            for h: float in [.06, .43, .88, 1.12, 1.66, 2.15, 2.48, 2.68, 2.86]:
                origins.append(Vector3(edge.x + inward.x * 0.22, h, edge.y + inward.y * 0.22))
                ends.append(Vector3(edge.x - inward.x * 0.30, h, edge.y - inward.y * 0.30))
    for zone: Rect2 in [Rect2(-4.2, -3.3, 8.4, 6.6), Rect2(4.2, -3.3, 5.25, 8.6), Rect2(-2.18, 3.3, 3.53, 2.15)]:
        for i in 16:
            var x := zone.position.x + (i % 4 + 0.5) * zone.size.x / 4.0
            var z := zone.position.y + (floori(i / 4.0) + 0.5) * zone.size.y / 4.0
            origins.append(Vector3(x, .015, z))
            ends.append(Vector3(x, -.30, z))
            origins.append(Vector3(x, 2.80, z))
            ends.append(Vector3(x, 3.15, z))
    for i in origins.size():
        var query := PhysicsRayQueryParameters3D.create(origins[i], ends[i], 1, [player.get_rid()])
        query.hit_from_inside = true
        if world.intersect_ray(query).is_empty():
            push_error("Room gap from %s to %s" % [origins[i], ends[i]])
            return false
    print("ROOM ENVELOPE rays=%d" % origins.size())
    return true

func _walk_to(destination: Vector3) -> void:
    var facing := destination
    facing.y = office.camera.global_position.y
    _look_at(facing)
    _key(KEY_W, true)
    for frame in 132:
        await physics_frame
        if Vector2(player.position.x - destination.x, player.position.z - destination.z).length() < .10:
            break
        if frame % 3 == 0:
            _look_at(facing)
    _key(KEY_W, false)
    await _physics_ticks(2)
    _check(Vector2(player.position.x - destination.x, player.position.z - destination.z).length() < .13,
        "Walked continuously to %s (position %s)" % [destination, player.position])

func _look_at(target: Vector3) -> void:
    var direction := target - office.camera.global_position
    player.rotation.y = atan2(-direction.x, -direction.z)
    player.look_pitch = atan2(direction.y, Vector2(direction.x, direction.z).length())
    office.camera.rotation.x = player.look_pitch

func _key(keycode: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = keycode
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()

func _tap(keycode: Key) -> void:
    _key(keycode, true)
    _key(keycode, false)

func _physics_ticks(count: int) -> void:
    for tick in count:
        await physics_frame

func _check(condition: bool, description: String) -> void:
    if condition:
        print("PASS ", description)
    else:
        failures += 1
        push_error("FAIL " + description)


func _render_run() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURES))
    print("RENDER viewport=%s adapter=%s cpu=%s cores=%d refresh=%.1f vsync=%d"
        % [root.get_texture().get_size(), RenderingServer.get_video_adapter_name(),
        OS.get_processor_name(), OS.get_processor_count(), DisplayServer.screen_get_refresh_rate(),
        DisplayServer.window_get_vsync_mode()])
    var views := [
        ["entrance", Vector3(-.62, .025, 4.70), Vector3(-2.21, 1.36, -2.47)],
        ["overview", Vector3(0.20, .01, 3.88), Vector3(.66, 1.35, -1.95)],
        ["desk", Vector3(-1.72, .01, -.09), Vector3(-3.64, 1.13, -1.68)],
        ["board", Vector3(-.58, .01, -1.28), Vector3(-.78, 1.75, -3.17)],
        ["surveillance", Vector3(5.83, .01, -1.19), Vector3(7.19, 1.22, -2.88)],
        ["archive", Vector3(5.4, .01, 2.05), Vector3(8.06, 1.13, 4.19)],
        ["lounge", Vector3(-.60, .01, 1.10), Vector3(-3.6, .94, 1.85)],
        ["return", Vector3(-1.20, .01, -2.68), Vector3(-.91, 1.29, 4.70)],
    ]
    var capture_only := "--capture-only" in OS.get_cmdline_user_args()
    var total_samples: Array[float] = []
    var bins: Array[float] = []
    for view: Array in views:
        player.position = view[1]
        _look_at(view[2])
        await create_timer(.65).timeout
        await RenderingServer.frame_post_draw
        var shot := root.get_texture().get_image()
        _check(shot.save_png(CAPTURES.path_join(view[0] + ".png")) == OK, "Captured %s" % view[0])
        if capture_only:
            continue
        if view[0] == "surveillance":
            office._open_station("cctv")
        var result := await _measure_view(view[0], 8.0, view[0] != "surveillance")
        total_samples.append_array(result[0])
        bins.append_array(result[1])
        if office.station_panel.visible:
            office._close_station()
    if not capture_only:
        _print_summary("combined", total_samples, bins)
        _check(root.get_texture().get_size() == Vector2(960, 540), "Benchmark used 960 x 540")


func _measure_view(label: String, seconds: float, pan: bool) -> Array:
    var samples: Array[float] = []
    var bins: Array[float] = []
    var yaw := player.rotation.y
    var began := Time.get_ticks_usec()
    var prior := began
    var bin_start := began
    var bin_frames := 0
    while prior - began < seconds * 1000000.0:
        await process_frame
        var now := Time.get_ticks_usec()
        samples.append((now - prior) / 1000.0)
        prior = now
        bin_frames += 1
        if now - bin_start >= 1000000:
            bins.append(bin_frames * 1000000.0 / (now - bin_start))
            bin_frames = 0
            bin_start = now
        if pan:
            player.rotation.y = yaw + .23 * sin((now - began) / 680000.0)
    _print_summary(label, samples, bins)
    return [samples, bins]


func _print_summary(label: String, samples: Array[float], bins: Array[float]) -> void:
    var duration := 0.0
    var late := 0
    for ms in samples:
        duration += ms
        late += int(ms > 1000.0 / 30.0)
    samples.sort()
    var last := samples.size() - 1
    print("PERF %s seconds=%.2f frames=%d avg_fps=%.2f min_1s_fps=%.2f p95_ms=%.2f p99_ms=%.2f >33.33ms=%d worst_ms=%.2f"
        % [label, duration / 1000, samples.size(), samples.size() * 1000 / duration, bins.min(),
        samples[int(last * .95)], samples[int(last * .99)], late, samples[last]])
