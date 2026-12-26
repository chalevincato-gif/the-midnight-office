extends "res://tests/midnight_multilocation.gd"

var _trip_frames: Array[float] = []
var _previous_frame := 0


func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    var started := Time.get_ticks_usec()
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    var attached := Time.get_ticks_usec()
    await RenderingServer.frame_post_draw
    print("Cold office | %.1f ms instantiate and attach | %.1f ms through first draw" % [
        (attached - started) / 1000.0, (Time.get_ticks_usec() - started) / 1000.0])
    office._seed_override = _three_fields_seed()
    office.start_shift()
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    await _sample("G", "01-office")
    started = Time.get_ticks_usec()
    await _aim(Flow.RETURN_POSITION, flow.hub_lift.trigger.global_position)
    RenderingServer.force_draw(false)
    print("Office first reposition | %.1f ms including aim and rendered frame" %
        ((Time.get_ticks_usec() - started) / 1000.0))
    _key(KEY_E)
    await _steps(4)
    _check(flow._menu.visible, "lift opens before visual inspection")
    _check(root.get_visible_rect().encloses(flow._menu.get_global_rect()), "lift panel fits the viewport")
    await _shot("02-lift-controls")
    _key(KEY_ESCAPE)
    await _steps(4)
    _check(not flow._menu.visible and office.player.controls_enabled, "Esc closes the lift instead of pausing the shift")

    for stop: String in [Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM, Stops.HUB]:
        if not await _trip(stop):
            quit(1)
            return
        match stop:
            Stops.YELLOW:
                await _walk(flow.landing.to_global(Vector3(5.0,.025,.28)))
                await _aim(flow.landing.to_global(Vector3(17.9,.025,.65)), office.anomalies.point("hall_wall"))
                office.anomalies.reset()
                office.anomalies.activate("hall_second_lift", office.shift.elapsed - 1)
                await _sample("01", "03-yellow-halls")
            Stops.UTILITY:
                await _walk(flow.landing.to_global(Vector3(0,.025,-4.0)))
                await _aim_prop("lift_conduit")
                office.anomalies.reset()
                office.anomalies.activate("maintenance_return_flow", office.shift.elapsed - 1)
                await _sample("02", "04-maintenance")
            Stops.PLATFORM:
                await _walk(flow.landing.to_global(Vector3(0,.025,2.5)))
                office.set_language("zh_CN")
                await _aim(flow.landing.to_global(Vector3(-1.7,.025,2.26)), office.anomalies.point("departure_board"))
                office.anomalies.reset()
                office.anomalies.activate("station_departures", office.shift.elapsed - 1)
                await _sample("P0", "05-marrow-fen")
    print("Rendered lift and walking: %d failures | %s | %s" % [
        failures, str(root.size), RenderingServer.get_video_adapter_name()])
    quit(1 if failures else 0)


func _trip(stop: String) -> bool:
    _trip_frames.clear()
    _previous_frame = Time.get_ticks_usec()
    process_frame.connect(_sample_trip_frame)
    var result := await super._trip(stop)
    process_frame.disconnect(_sample_trip_frame)
    if not _trip_frames.is_empty():
        _trip_frames.sort()
        var slow := 0
        for frame: float in _trip_frames:
            if frame > 33.33:
                slow += 1
        print("Ride into %s | %.1f ms p95 | %.1f ms max | %d frames above 33 ms" % [
            stop, _trip_frames[int(_trip_frames.size() * .95)], _trip_frames.back(), slow])
    return result


func _sample_trip_frame() -> void:
    var now := Time.get_ticks_usec()
    _trip_frames.append(float(now - _previous_frame) / 1000.0)
    _previous_frame = now


func _walk(destination: Vector3) -> void:
    var key := InputEventKey.new()
    key.keycode = KEY_W
    key.physical_keycode = KEY_W
    key.pressed = true
    Input.parse_input_event(key)
    Input.flush_buffered_events()
    var deadline := Time.get_ticks_msec() + 6000
    while Time.get_ticks_msec() < deadline:
        var offset := destination - office.player.global_position
        if Vector2(offset.x, offset.z).length() < .34:
            break
        office.player.rotation.y = atan2(-offset.x, -offset.z)
        await physics_frame
    key = key.duplicate()
    key.pressed = false
    Input.parse_input_event(key)
    Input.flush_buffered_events()
    _check(office.player.global_position.distance_to(destination) < .65, "WASD reaches the landing corridor")


func _sample(label: String, filename: String) -> void:
    await create_timer(1.2).timeout
    _check(root.get_visible_rect().encloses(office.desk._route.get_global_rect()), "route strip fits on " + label)
    await _shot(filename)
    var timings: Array[float] = []
    var started := Time.get_ticks_usec()
    var previous := started
    while Time.get_ticks_usec() - started < 3_000_000:
        await process_frame
        var now := Time.get_ticks_usec()
        timings.append(float(now - previous) / 1000.0)
        previous = now
        office.player.rotation.y += .0011
    timings.sort()
    var fps := float(timings.size()) * 1_000_000.0 / (previous - started)
    print("%s  |  %.1f mean FPS  |  %.1f ms p95" % [label, fps, timings[int(timings.size() * .95)]])
    _check(fps >= 30.0, "30 FPS target for " + label)


func _shot(filename: String) -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--screens="):
            var folder := argument.trim_prefix("--screens=")
            DirAccess.make_dir_recursive_absolute(folder)
            RenderingServer.force_draw(false)
            var frame := root.get_texture().get_image()
            _check(frame.save_png(folder.path_join(filename + ".png")) == OK, "capture " + filename)
            return
