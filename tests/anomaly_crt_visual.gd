extends "res://tests/midnight_travel_performance.gd"

const ID := "crt_inverted"
const AT := Vector3(.98, .025, -1.14)


func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    office._seed_override = 42
    office.start_office_shift()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    var manager := office.anomalies
    var screen := manager.props.screen.node as MeshInstance3D
    var raster := screen.material_override as ShaderMaterial
    var neighbors: Array[ShaderMaterial] = []
    for index: int in [1, 3]:
        var neighbor := office.get_node("CctvArt").find_child("FeedScreen%d" % index, true, false) as MeshInstance3D
        neighbors.append(neighbor.material_override as ShaderMaterial)
    var normal_signal: Variant = raster.get_shader_parameter("crt_signal")
    var normal_times := PackedFloat64Array()
    var settled_times := PackedFloat64Array()
    var restored_times := PackedFloat64Array()
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0

    for third: bool in [false, true]:
        var view_name := "third" if third else "first"
        office.player.perspective.third_person = third
        office.shift = _fixture_shift()
        await _aim(AT, manager.point("screen"))
        await create_timer(.45).timeout
        _check((root.get_camera_3d() != office.player.camera) == third, "active camera " + view_name)
        await _capture_screen(view_name + "-normal", manager.point("screen"))
        if not third:
            normal_times = await _frame_times()

        var start := office.shift.elapsed + .15
        office.shift.schedule.append({"id": ID, "location": Stops.HUB, "at": start})
        for frame: Array in [[.24, "tracking"], [.62, "sync-loss"], [2.0, "inverted"], [8.08, "dropout"]]:
            var deadline := Time.get_ticks_msec() + 9000
            while office.shift.elapsed < start + float(frame[0]) and Time.get_ticks_msec() < deadline:
                await physics_frame
            _check(manager.active.has("screen") and office.shift.elapsed >= start + float(frame[0]), "live effect " + view_name)
            _check(raster.get_shader_parameter("impossible_feed") == true, "Channel 02 signal enabled")
            for neighbor: ShaderMaterial in neighbors:
                _check(neighbor.get_shader_parameter("impossible_feed") != true, "other channels stay normal")
            await _capture_screen(view_name + "-" + str(frame[1]), manager.point("screen"))
            if not third and frame[1] == "inverted":
                settled_times = await _frame_times()

        _check(manager.aimed_prop(office.player.camera) == "screen", "report target " + view_name)
        office._cooldown = 0.0
        _key(KEY_E)
        await _steps(4)
        _check(office.shift.reported.has(ID) and office.shift.detected == 1 and office.shift.mistakes == 0
            and manager.active.is_empty(), "E reports " + view_name)
        _check(_restored(screen, raster, normal_signal), "signal restored " + view_name)
        await _capture_screen(view_name + "-restored", manager.point("screen"))
        if not third:
            restored_times = await _frame_times()
        office.desk.clear_feedback()

    office.shift = _fixture_shift()
    _check(manager.activate(ID, office.shift.elapsed - 2.0), "rearm for shift end")
    manager.update(office.shift.elapsed)
    office.shift.outcome = Shift.Outcome.TIME
    office._finish()
    _check(manager.active.is_empty() and _restored(screen, raster, normal_signal), "shift end restores Channel 02")
    print("CRT review: %d failures | %s | %s" % [failures, RenderingServer.get_video_adapter_name(), str(root.size)])
    print("First-person frame times (ms, median / p95): normal %s, inverted %s, restored %s" % [
        _percentiles(normal_times), _percentiles(settled_times), _percentiles(restored_times)])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _fixture_shift() -> Shift:
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.append(Stops.HUB)
    fixture._stops[ID] = Stops.HUB
    return fixture


func _capture_screen(filename: String, point: Vector3) -> void:
    var camera := root.get_camera_3d()
    _check(not camera.is_position_behind(point)
        and root.get_visible_rect().grow(-65).has_point(camera.unproject_position(point)), "monitor framed " + filename)
    await _shot(filename)


func _restored(screen: MeshInstance3D, raster: ShaderMaterial, normal_signal: Variant) -> bool:
    return screen.visible and screen.material_override == raster and raster.get_shader_parameter("impossible_feed") == false \
        and raster.get_shader_parameter("crt_signal") == normal_signal


func _frame_times() -> PackedFloat64Array:
    var samples := PackedFloat64Array()
    await process_frame
    var previous := Time.get_ticks_usec()
    var deadline := previous + 2_000_000
    while previous < deadline:
        await process_frame
        var now := Time.get_ticks_usec()
        samples.append((now - previous) / 1000.0)
        previous = now
    samples.sort()
    return samples


func _percentiles(samples: PackedFloat64Array) -> String:
    if samples.is_empty():
        return "no samples"
    var last := samples.size() - 1
    return "%.2f / %.2f (n=%d)" % [samples[roundi(last * .5)], samples[roundi(last * .95)], samples.size()]
