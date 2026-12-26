extends "res://tests/midnight_travel_performance.gd"

const OFFICE_VIEWS = preload("res://tests/midnight_playthrough.gd").VANTAGE


func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    await _sample("G", "fps-G")
    for stop: String in [Stops.HUB, Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM]:
        if stop == Stops.YELLOW:
            _capture_departure.call_deferred()
        if stop != Stops.HUB and not await _trip(stop):
            quit(1)
            return
        for entry: Dictionary in catalogue:
            if entry.get("location", Stops.HUB) == stop:
                await _review(entry, stop)
        if stop != Stops.HUB:
            await _sample(str(Stops.ENTRIES[stop].floor), "fps-" + stop)
    await _review_ui()
    print("Rendered anomaly and layout review: %d anomalies, %d failures | %s | %s" % [
        catalogue.size(), failures, str(root.size), RenderingServer.get_video_adapter_name()])
    quit(1 if failures else 0)


func _capture_departure() -> void:
    var deadline := Time.get_ticks_msec() + 5000
    while not flow.busy and Time.get_ticks_msec() < deadline:
        await process_frame
    _check(flow.busy, "departure started")
    await create_timer(.31).timeout
    await _shot("lift-opening")
    while flow.busy and Time.get_ticks_msec() < deadline:
        if flow._in_transit.visible:
            await _shot("lift-in-transit")
            break
        await process_frame
    var last := Time.get_ticks_usec()
    var peak := 0.0
    while flow.busy and Time.get_ticks_msec() < deadline:
        await process_frame
        var now := Time.get_ticks_usec()
        peak = maxf(peak, float(now - last) / 1000.0)
        last = now
    print("Lift 04 first arrival | %.1f ms peak frame" % peak)


func _review(entry: Dictionary, stop: String) -> void:
    var manager := office.anomalies
    var prop: String = entry.prop
    var position: Vector3 = OFFICE_VIEWS[prop] if stop == Stops.HUB else flow.landing.to_global(FIELD_VIEWS[prop])
    var route := office.shift
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.append(stop)
    fixture.elapsed = route.elapsed
    fixture._stops[entry.id] = stop
    office.shift = fixture
    manager.reset()
    var baseline: Transform3D = manager.props[prop].node.transform
    await _aim(position, manager.point(prop))
    await _shot(entry.id + "-normal")
    var released_at := fixture.elapsed - (3.0 if entry.has("bob") else .96)
    fixture.released[entry.id] = released_at
    _check(manager.activate(entry.id, released_at), "visual activation " + entry.id)
    manager.update(fixture.elapsed)
    await _aim(position, manager.point(prop))
    await _shot(entry.id + "-active")
    _check(manager.aimed_prop(office.player.camera) == prop, "rendered report target " + entry.id)
    if entry.id in ["clock_reverse", "rain_upward", "maintenance_return_flow"]:
        await create_timer(.32).timeout
        await _shot(entry.id + "-motion")
    await _aim(position, manager.point(prop))
    office._cooldown = 0.0
    _key(KEY_E)
    await _steps(4)
    _check(fixture.detected == 1 and fixture.score >= 100 and fixture.mistakes == 0
        and manager.active.is_empty(), "E files " + entry.id)
    if manager._returns.has(prop) or entry.id in ["hall_wrong_turn", "maintenance_live_relay", "station_open_dispatch"]:
        # Restoration tweens advance on the physics clock.
        await create_timer(.9, true, true).timeout
    _check(manager.props[prop].node.transform == baseline, "report restores " + entry.id)
    if entry.id == "hall_violet_light":
        var surface: Dictionary = manager.props[prop].surface
        _check(surface.node.material_override == surface.original, "diffuser restores its material")
    manager.reset()
    office.shift = route
    office.desk.clear_feedback()


func _review_ui() -> void:
    office.shift.outcome = Shift.Outcome.COMPLETE
    office.shift.detected = Shift.QUOTA
    office.desk.practice_passed = true
    for language: String in ["en", "zh_CN"]:
        office.set_language(language)
        for mode in [Office.Mode.MENU, Office.Mode.TUTORIAL, Office.Mode.PAUSED, Office.Mode.SETTINGS, Office.Mode.STATS, Office.Mode.RESULTS]:
            office.show_mode(mode)
            await create_timer(.25).timeout
            _check(root.get_visible_rect().encloses(office.desk._sheet.get_global_rect()),
                "sheet fits at 960 × 540: %s %s" % [language, Office.Mode.keys()[mode]])
            await _shot("%s-%s" % [language, Office.Mode.keys()[mode]])
