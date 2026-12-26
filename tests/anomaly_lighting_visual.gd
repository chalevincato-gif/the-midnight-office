extends "res://tests/midnight_travel_performance.gd"

const ID := "hall_violet_light"
const PROP := "hall_light"


func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()
    if not await _trip(Stops.YELLOW):
        quit(1)
        return
    # Keep the framing steady while the rendered game runs through the timed event.
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    office.desk.clear_feedback()

    var manager := office.anomalies
    manager.reset()
    var light := manager.props[PROP].node as Light3D
    var diffuser := flow.landing.shift_props["hall_diffuser"] as MeshInstance3D
    var energy := light.light_energy
    var color := light.light_color
    var material := diffuser.material_override
    var at := flow.landing.to_global(Vector3(10.2, .025, .7))

    for third: bool in [false, true]:
        var view_name := "third" if third else "first"
        office.player.perspective.third_person = third
        office.shift = _fixture_shift()
        await _aim(at, manager.point(PROP))
        await create_timer(.45).timeout
        _check(root.get_camera_3d() == office.player.perspective.view()
            and (root.get_camera_3d() != office.player.camera) == third, "active camera " + view_name)
        await _shot(view_name + "-normal")

        var start := office.shift.elapsed + .15
        office.shift.schedule.append({"id": ID, "location": Stops.YELLOW, "at": start})
        for frame: Array in [[.75, "sag"], [1.65, "relight"], [3.25, "violet"], [5.0, "settled"]]:
            var deadline := Time.get_ticks_msec() + 4000
            while office.shift.elapsed < start + float(frame[0]) and Time.get_ticks_msec() < deadline:
                await physics_frame
            _check(manager.active.has(PROP) and office.shift.elapsed >= start + float(frame[0]), "live animation " + view_name)
            var viewport_point := root.get_camera_3d().unproject_position(diffuser.global_position)
            _check(root.get_visible_rect().grow(-70).has_point(viewport_point), "fixture framed " + view_name)
            await _shot(view_name + "-" + str(frame[1]))
            print("%s %s | energy %.3f | RGB %s" % [view_name, frame[1], light.light_energy, light.light_color])

        _check(manager.aimed_prop(office.player.camera) == PROP, "report target " + view_name)
        office._cooldown = 0.0
        _key(KEY_E)
        await _steps(4)
        _check(office.shift.reported.has(ID) and office.shift.detected == 1 and office.shift.mistakes == 0
            and manager.active.is_empty(), "E reports " + view_name)
        await create_timer(.6, true, true).timeout
        _check(light.light_energy == energy and light.light_color == color
            and diffuser.material_override == material, "exact restoration " + view_name)
        office.desk.clear_feedback()
        await _shot(view_name + "-restored")

    office.shift = _fixture_shift()
    _check(manager.activate(ID, office.shift.elapsed - 2.0), "rearm for shift end")
    manager.update(office.shift.elapsed)
    office.shift.outcome = Shift.Outcome.TIME
    office._finish()
    _check(manager.active.is_empty() and light.light_energy == energy and light.light_color == color
        and diffuser.material_override == material, "shift end restores fixture before unloading")
    await process_frame
    _check(not is_instance_valid(light) and flow.landing == null, "shift end unloads fixture")
    print("Yellow Halls lighting review: %d failures | %s" % [failures, RenderingServer.get_video_adapter_name()])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _fixture_shift() -> Shift:
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.append(Stops.YELLOW)
    fixture._stops[ID] = Stops.YELLOW
    return fixture
