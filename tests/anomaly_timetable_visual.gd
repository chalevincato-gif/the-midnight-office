extends "res://tests/midnight_travel_performance.gd"

const ID := "station_departures"
const PROP := "departure_board"
const EXTRA := "departure_copy"


func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()
    if not await _trip(Stops.PLATFORM):
        quit(1)
        return
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    office.desk.clear_feedback()

    var manager := office.anomalies
    manager.reset()
    var board := manager.props[PROP].node as Label3D
    var notice := manager.extras[EXTRA] as Node3D
    var original_text := board.text
    var original_pose := board.transform
    var at := flow.landing.to_global(Vector3(-2.90, .025, 2.57))
    for third: bool in [false, true]:
        var view_name := "third" if third else "first"
        office.shift = _fixture_shift()
        office.player.perspective.third_person = third
        await _aim(at, manager.point(PROP))
        await create_timer(.45).timeout
        _check((root.get_camera_3d() != office.player.camera) == third, "active camera " + view_name)
        _check(not notice.visible and board.text == original_text, "ordinary sheet " + view_name)
        await _shot(view_name + "-normal")

        var start := office.shift.elapsed + .15
        office.shift.schedule.append({"id": ID, "location": Stops.PLATFORM, "at": start})
        for stage: Array in [[.43, "release"], [.94, "unfolding"], [1.80, "yesterday"]]:
            var deadline := Time.get_ticks_msec() + 4000
            while office.shift.elapsed < start + float(stage[0]) and Time.get_ticks_msec() < deadline:
                await physics_frame
            _check(manager.active.has(PROP) and office.shift.elapsed >= start + float(stage[0]), "live event " + view_name)
            _check(board.visible and board.text == original_text and board.transform == original_pose, "original records preserved")
            await _shot(view_name + "-" + str(stage[1]))

        _check(manager.aimed_prop(office.player.camera) == PROP and not office.lift_target, "report target " + view_name)
        office._cooldown = 0.0
        _key(KEY_E)
        await _steps(4)
        _check(office.shift.reported.has(ID) and office.shift.detected == 1 and office.shift.score > 0
            and office.shift.mistakes == 0 and manager.active.is_empty(), "E reports " + view_name)
        await create_timer(.22).timeout
        await _shot(view_name + "-folding-away")
        await create_timer(.65).timeout
        _check(not notice.visible and board.visible and board.text == original_text and board.transform == original_pose,
            "ordinary sheet restored " + view_name)
        await _shot(view_name + "-restored")
        office.desk.clear_feedback()

    office.shift = _fixture_shift()
    _check(manager.activate(ID, office.shift.elapsed - 2.2), "rearm for shift end")
    manager.update(office.shift.elapsed)
    office.shift.outcome = Shift.Outcome.TIME
    office._finish()
    _check(manager.active.is_empty() and not notice.visible and board.text == original_text and flow.landing == null,
        "shift end clears the correction")
    await process_frame
    _check(not is_instance_valid(notice), "station unloads the correction")
    print("Marrow Fen timetable review: %d failures | %s" % [failures, RenderingServer.get_video_adapter_name()])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _fixture_shift() -> Shift:
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.append(Stops.PLATFORM)
    fixture._stops[ID] = Stops.PLATFORM
    return fixture
