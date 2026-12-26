extends "res://tests/midnight_travel_performance.gd"

const DETAILS := {
    Stops.HUB: [
        ["G-handover-desk", Vector3(1.82, .025, 1.58), Vector3(.68, 1.01, .42)],
        ["G-archive", Vector3(6.35, .025, 1.82), Vector3(6.4, 1.22, .15)],
        ["G-kettle", Vector3(-1.21, .025, 1.55), Vector3(-2.45, .60, 1.18)],
    ],
    Stops.YELLOW: [
        ["01-cleaning-notice", Vector3(4.0, .025, .55), Vector3(4.2, 1.36, -1.90)],
        ["01-service-corridor", Vector3(6.8, .025, .17), Vector3(8.4, 1.75, -4.2)],
    ],
    Stops.UTILITY: [
        ["02-stores-cart", Vector3(4.80, .025, -20.80), Vector3(5.30, 1.08, -22.60)],
        ["02-work-bay", Vector3(5.73, .025, -19.18), Vector3(4.34, 1.34, -22.8)],
    ],
    Stops.PLATFORM: [
        ["P0-night-timetable", Vector3(1.14, .025, -2.12), Vector3(2.08, 1.54, -.2)],
        ["P0-platform", Vector3(-3.06, .025, -2.9), Vector3(.4, 1.15, -6.4)],
    ],
}


func _run() -> void:
    if DisplayServer.get_name() == "headless":
        push_error("World details need a rendered viewport")
        quit(1)
        return
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = 7
    office.set_language("zh_CN")
    await create_timer(.30).timeout
    await _shot("G-title-zh")
    office.set_language("en")
    await create_timer(.30).timeout
    await _shot("G-title-en")
    office.start_shift()
    await _aim(Vector3(1.38, .025, 1.73), Vector3(.89, .872, .65))
    _check(office.amenity_target == "desk_lamp", "task lamp switch is reachable")
    await _shot("G-task-lamp-on")
    _key(KEY_F)
    await _steps(6)
    _check(not office._dressing.amenities.desk_lamp_on(), "F switches the task lamp off")
    await _shot("G-task-lamp-off")
    _key(KEY_F)
    await _steps(6)
    _check(office._dressing.amenities.desk_lamp_on(), "F restores the task lamp")
    office.desk.clear_feedback()
    for stop: String in [Stops.HUB, Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM]:
        if stop != Stops.HUB and not await _trip(stop):
            quit(1)
            return
        for view: Array in DETAILS[stop]:
            var at: Vector3 = view[1]
            var point: Vector3 = view[2]
            if flow.landing:
                at = flow.landing.to_global(at)
                point = flow.landing.to_global(point)
            await _aim(at, point)
            await create_timer(.25).timeout
            await _shot(view[0])
            if view[0] == "G-kettle":
                _check(office.amenity_target == "kettle", "the kettle is reachable")
                _key(KEY_F)
                await create_timer(3.0).timeout
                _check(office._dressing.amenities.tea_ready, "the kettle finishes warming")
                await _shot("G-tea-ready")
                _key(KEY_F)
                await _steps(6)
                _check(not office._dressing.amenities.tea_ready, "F takes the cup")
    print("Four-floor details route | %d failures | %s" % [failures, RenderingServer.get_video_adapter_name()])
    quit(1 if failures else 0)
