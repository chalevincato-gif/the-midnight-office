extends "res://tests/midnight_travel_performance.gd"

const ID := "hall_second_lift"
const PROP := "hall_wall"
const EXTRA := "hall_false_lift"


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
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    office.desk.clear_feedback()

    var manager := office.anomalies
    manager.reset()
    var door := manager.extras[EXTRA] as Node3D
    var sign := flow.landing.shift_props.get("hall_return_sign") as Label3D
    var sign_home := sign.position if sign else Vector3.ZERO
    var at := flow.landing.to_global(Vector3(22.10, .025, .63))
    for third: bool in [false, true]:
        var view_name := "third" if third else "first"
        office.shift = _fixture_shift()
        office.player.perspective.third_person = third
        await _aim(at, manager.point(PROP))
        await create_timer(.45).timeout
        _check((root.get_camera_3d() != office.player.camera) == third, "active camera " + view_name)
        _check(not door.visible, "wall starts plain " + view_name)
        var wall := _wall_hit(manager.point(PROP))
        _check(not wall.is_empty(), "wall blocks the corridor " + view_name)
        await _shot(view_name + "-normal")

        var start := office.shift.elapsed + .15
        office.shift.schedule.append({"id": ID, "location": Stops.YELLOW, "at": start})
        for stage: Array in [[.65, "seam"], [1.10, "emerging"], [2.30, "settled"]]:
            var deadline := Time.get_ticks_msec() + 4000
            while office.shift.elapsed < start + float(stage[0]) and Time.get_ticks_msec() < deadline:
                await physics_frame
            _check(manager.active.has(PROP) and office.shift.elapsed >= start + float(stage[0]), "live event " + view_name)
            await _shot(view_name + "-" + str(stage[1]))

        var active_wall := _wall_hit(manager.point(PROP))
        _check(not active_wall.is_empty() and active_wall.get("rid") == wall.get("rid")
            and active_wall.get("position") == wall.get("position"), "same solid wall behind the doors " + view_name)
        _check(manager.aimed_prop(office.player.camera) == PROP and not office.lift_target, "report target " + view_name)
        office._cooldown = 0.0
        _key(KEY_E)
        await _steps(4)
        _check(office.shift.reported.has(ID) and office.shift.detected == 1 and office.shift.score > 0
            and office.shift.mistakes == 0 and manager.active.is_empty(), "E reports " + view_name)
        await create_timer(.26).timeout
        await _shot(view_name + "-retracting")
        await create_timer(.65).timeout
        _check(not door.visible and (not sign or sign.position == sign_home), "wall restored " + view_name)
        await _shot(view_name + "-restored")
        office.desk.clear_feedback()

    office.shift = _fixture_shift()
    _check(manager.activate(ID, office.shift.elapsed - 2.5), "rearm for shift end")
    manager.update(office.shift.elapsed)
    office.shift.outcome = Shift.Outcome.TIME
    office._finish()
    _check(manager.active.is_empty() and not door.visible and flow.landing == null
        and (not sign or sign.position == sign_home), "shift end resets the wall")
    await process_frame
    _check(not is_instance_valid(door), "landing releases the false lift")
    print("False Lift 04 review: %d failures | %s" % [failures, RenderingServer.get_video_adapter_name()])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _fixture_shift() -> Shift:
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.append(Stops.YELLOW)
    fixture._stops[ID] = Stops.YELLOW
    return fixture


func _wall_hit(point: Vector3) -> Dictionary:
    var eye := office.player.camera.global_position
    var ray := PhysicsRayQueryParameters3D.create(eye, point + (point - eye).normalized(), 1, [office.player.get_rid()])
    return office.get_world_3d().direct_space_state.intersect_ray(ray)
