extends "res://tests/midnight_refinement_visual.gd"

const FAMILY := ["mug_float", "folder_float", "phone_hover", "maintenance_cart_float", "station_ticket_float"]
var _view_name := "first"

func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()
    for stop: String in [Stops.HUB, Stops.UTILITY, Stops.PLATFORM]:
        if stop != Stops.HUB and not await _trip(stop):
            quit(1)
            return
        for entry: Dictionary in catalogue:
            if entry.id not in FAMILY or entry.get("location", Stops.HUB) != stop:
                continue
            if "--ticket-view" in OS.get_cmdline_user_args() and entry.id != "station_ticket_float":
                continue
            for third: bool in [false, true]:
                _view_name = "third" if third else "first"
                office.player.perspective.third_person = third
                await _review_float(entry, stop)
    print("Levitating family: 5 anomalies, both views, detection/report/restore: %d failures | %s" % [failures, RenderingServer.get_video_adapter_name()])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)

func _shot(filename: String) -> void:
    # Let the actual orbit camera settle; reporting still uses the player's eye ray.
    await create_timer(.4).timeout
    await super._shot(_view_name + "-" + filename)

func _review_float(entry: Dictionary, stop: String) -> void:
    var manager := office.anomalies
    var prop: String = entry.prop
    var at: Vector3 = OFFICE_VIEWS[prop] if stop == Stops.HUB else flow.landing.to_global(FIELD_VIEWS[prop])
    if _view_name == "third" and prop == "platform_ticket":
        at.x += .8 # View the palm-sized ticket obliquely, clear of the avatar.
    var route := office.shift
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.append(stop)
    fixture.elapsed = route.elapsed
    fixture._stops[entry.id] = stop
    office.shift = fixture
    manager.reset()
    var baseline: Transform3D = manager.props[prop].node.transform
    await _aim(at, manager.point(prop))
    await _shot(entry.id + "-normal")
    var since := fixture.elapsed - 3.0
    fixture.released[entry.id] = since
    _check(manager.activate(entry.id, since), "activate " + entry.id)
    manager.update(fixture.elapsed)
    await _aim(at, manager.point(prop))
    await _shot(entry.id + "-active")
    if entry.id == "mug_float" and _view_name == "first" and "--stages" in OS.get_cmdline_user_args():
        office.set_physics_process(false)
        for age: float in [.10, .60, 1.45, 4.0]:
            manager.update(since + age)
            await _aim(at, manager.point(prop))
            _check(manager.aimed_prop(office.player.camera) == prop, "target during rise %.2f" % age)
            await super._shot("mug-motion-%.2f" % age)
        manager.update(fixture.elapsed)
        office.set_physics_process(true)
    await _aim(at, manager.point(prop))
    _check(manager.aimed_prop(office.player.camera) == prop, "eye target " + entry.id + " " + _view_name)
    office._cooldown = 0.0
    _key(KEY_E)
    await _steps(4)
    _check(fixture.detected == 1 and fixture.mistakes == 0 and manager.active.is_empty(), "E reports " + entry.id + " " + _view_name)
    await create_timer(.6, true, true).timeout
    _check(manager.props[prop].node.transform == baseline, "restore " + entry.id)
    manager.reset()
    office.shift = route
    office.desk.clear_feedback()
