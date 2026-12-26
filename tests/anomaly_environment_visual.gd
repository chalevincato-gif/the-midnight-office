extends "res://tests/midnight_travel_performance.gd"

const REVIEWS := [
    ["rain_upward", "window", Stops.HUB, .94, 3.0],
    ["city_pattern", "window", Stops.HUB, 1.45, 4.30],
    ["hall_wrong_turn", "hall_sign", Stops.YELLOW, .91, 2.75],
    ["station_open_dispatch", "dispatch_door", Stops.PLATFORM, 1.03, 3.25],
]
var finished_reviews := 0

func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0

    for review: Array in REVIEWS:
        var stop: String = review[2]
        if office.current_stop() != stop:
            office.player.perspective.third_person = false
            if not await _trip(stop):
                quit(1)
                return
        for third: bool in [false, true]:
            await _review(review, third)
    _check(finished_reviews == REVIEWS.size() * 2, "all camera reviews finished")
    await _verify_timeout()
    print("Environmental review | %d failures | %s | %s | %s" % [
        failures, str(root.size), RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _review(review: Array, third: bool) -> void:
    var id: String = review[0]
    var prop: String = review[1]
    var stop: String = review[2]
    var view_name := "third" if third else "first"
    var label := id + "-" + view_name
    var manager := office.anomalies
    if not _check(manager.props.has(prop), "bound prop " + label):
        return
    office.shift = _fixture_shift()
    manager.reset()
    office.desk.clear_feedback()
    var report_point := manager.point(prop)
    var at: Vector3
    if stop == Stops.HUB:
        at = Vector3(3.03, .025, 2.29) if third else Vector3(2.79, .025, 2.36)
    else:
        var local_at: Vector3 = FIELD_VIEWS[prop]
        if prop == "dispatch_door":
            local_at = Vector3(11.10,.025,2.26) if third else Vector3(10.83,.025,2.39)
        at = flow.landing.to_global(local_at)
    office.player.perspective.third_person = third
    await _aim(at, report_point)
    await create_timer(.45).timeout
    _check((root.get_camera_3d() != office.player.camera) == third, "game camera " + label)
    var baseline: Transform3D = manager.props[prop].node.transform
    if not third:
        await _shot(label + "-normal")
        await _sample_review(label + "-normal")
    var start := office.shift.elapsed + .16
    office.shift.schedule.append({"id": id, "location": stop, "at": start})
    for stage: Array in [[review[3], "transition"], [review[4], "active"]]:
        var deadline := Time.get_ticks_msec() + 8000
        while office.shift.elapsed < start + float(stage[0]) and Time.get_ticks_msec() < deadline:
            await physics_frame
        _check(manager.active.has(prop) and office.shift.elapsed >= start + float(stage[0]), "scheduled " + label)
        _verify_stage(id, prop, stage[1] == "active")
        if not third or stage[1] == "active":
            await _shot(label + "-" + str(stage[1]))
    if prop == "window":
        var other := "city_pattern" if id == "rain_upward" else "rain_upward"
        _check(not manager.activate(other, office.shift.elapsed), "window anomaly target stays exclusive")
        var weather := manager._window_weather
        var before := weather._rain_clock
        await create_timer(.36).timeout
        if id == "rain_upward":
            _check(weather._rain_clock < before - .15, "rain phase travels upward")
        if not third:
            await _shot(label + "-motion")
    if not third:
        await _sample_review(label + "-active")
    _check(office.target == prop and not office.lift_target, "report aim " + label + " " + office.target)
    _check(Locale.display("E  File report") in office.desk._hint.text, "E prompt " + label)
    office._cooldown = 0.0
    _key(KEY_E)
    await _steps(4)
    _check(office.shift.reported.has(id) and office.shift.score > 0 and office.shift.detected == 1
        and office.shift.mistakes == 0 and manager.active.is_empty(), "E scores " + label)
    _check(office.desk._receipt.text.begins_with("+%d" % office.shift.score), "score receipt " + label)
    await create_timer(1.12).timeout
    _check(manager.props[prop].node.transform == baseline, "rest pose " + label)
    _verify_normal(id, prop)
    if third:
        await _shot(label + "-restored")
        _check(manager.activate(id, office.shift.elapsed - 4.0), "rearm for reset " + id)
        manager.update(office.shift.elapsed)
        manager.restore(prop)
        await _steps(4)
        manager.reset()
        _check(manager.props[prop].node.transform == baseline, "reset interrupts restoration " + id)
        _verify_normal(id, prop)
    finished_reviews += 1


func _fixture_shift() -> Shift:
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.assign(Stops.SERVICE_LIFT_STOPS)
    for review: Array in REVIEWS:
        fixture._stops[review[0]] = review[2]
    return fixture


func _verify_stage(id: String, prop: String, active_phase: bool) -> void:
    var manager := office.anomalies
    var weather := manager._window_weather
    match id:
        "rain_upward":
            var speed := weather._rain_state.x
            _check(speed < -.70 if active_phase else absf(speed) < .02, "rain stalls then rises")
        "city_pattern":
            var frame := weather._city_frame
            _check(frame.y == 1.0 and frame.x >= (4.25 if active_phase else 1.40), "formation follows event age")
            _check(weather._bounce.light_energy > weather._bounce_energy if active_phase
                else weather._bounce.light_energy < weather._bounce_energy, "city and window bounce change together")
            for facade: ShaderMaterial in manager._city._facades:
                _check(facade.get_shader_parameter("formation") == frame, "façade shares the formation phase")
        "hall_wrong_turn":
            var sign := manager.props[prop].node as Field.HallDirectionSign
            _check(is_equal_approx(sign._angle, PI) if active_phase else sign._angle > .4 and sign._angle < 2.7,
                "mounted panel turns before settling")
            _check(is_equal_approx(sign._face.position.z, sign.AXLE_DEPTH), "panel stays on its axle")
        "station_open_dispatch":
            var dispatch := manager.extras.dispatch_motion as Field.DispatchCabinet
            _check(is_equal_approx(dispatch._opening, dispatch.OPEN_ANGLE) if active_phase else dispatch._opening < .15,
                "cabinet catches before opening")
            _check(dispatch._door.position == dispatch._closed_pose.origin, "hinge position stays fixed")


func _verify_normal(id: String, prop: String) -> void:
    var manager := office.anomalies
    var weather := manager._window_weather
    match id:
        "rain_upward":
            _check(weather._rain_state == Vector2(1,0) and not manager._rain.get_shader_parameter("upward"),
                "downward rain restored")
        "city_pattern":
            _check(weather._city_frame == Vector2.ZERO, "normal occupancy phase restored")
            _check(is_equal_approx(weather._bounce.light_energy, weather._bounce_energy)
                and weather._bounce.light_color == weather._bounce_color, "window bounce restored")
            for facade: ShaderMaterial in manager._city._facades:
                _check(not facade.get_shader_parameter("synchronized_lights"), "facade synchronization released")
        "hall_wrong_turn":
            var sign := manager.props[prop].node as Field.HallDirectionSign
            _check(sign._angle == 0.0 and sign._face.basis == Basis.IDENTITY, "original sign face seated")
        "station_open_dispatch":
            var dispatch := manager.extras.dispatch_motion as Field.DispatchCabinet
            _check(dispatch._opening == 0.0 and not dispatch.visible, "cabinet latched shut")


func _verify_timeout() -> void:
    var manager := office.anomalies
    office.shift = _fixture_shift()
    office.shift.elapsed = Shift.DURATION - .025
    _check(manager.activate("station_open_dispatch", office.shift.elapsed - 4.0), "rearm for timeout")
    manager.update(office.shift.elapsed)
    await _steps(5)
    _check(office.mode == Office.Mode.RESULTS and manager.active.is_empty()
        and flow.landing == null, "shift end clears station anomaly")


func _sample_review(label: String) -> void:
    var frames: Array[float] = []
    var start := Time.get_ticks_usec()
    var previous := start
    while Time.get_ticks_usec() - start < 800_000:
        await process_frame
        var now := Time.get_ticks_usec()
        frames.append(float(now - previous) / 1000.0)
        previous = now
    frames.sort()
    print("%s | %.0f FPS | %.1f ms p95 | %d draws" % [label,
        frames.size() * 1_000_000.0 / (previous - start), frames[int(frames.size() * .95)],
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
