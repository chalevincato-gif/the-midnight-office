extends "res://tests/midnight_travel_performance.gd"

const ID := "clock_reverse"
const AT := Vector3(7.75, .025, .92)
const HAND_STEP := TAU / 60.0


func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    office._seed_override = 42
    office.start_office_shift()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    var manager := office.anomalies
    var dressing := office._dressing
    var face := dressing.clock_face
    var face_pose := face.transform
    var polished := "--polished" in OS.get_cmdline_user_args()
    for third: bool in [false, true]:
        var view_name := "third" if third else "first"
        office.shift = _fixture_shift()
        office.player.perspective.third_person = third
        await _aim(AT, manager.point("clock"))
        await create_timer(.45).timeout
        _check((root.get_camera_3d() != office.player.camera) == third, "active camera " + view_name)
        var camera := root.get_camera_3d()
        _check(not camera.is_position_behind(face.global_position)
            and root.get_visible_rect().grow(-65).has_point(camera.unproject_position(face.global_position)), "clock framed " + view_name)

        dressing._elapsed = 43120.0
        await _steps(3)
        var before := dressing._second.rotation.z
        await create_timer(1.08).timeout
        _check(_angle_delta(before, dressing._second.rotation.z) < -.09, "ordinary clockwise step " + view_name)
        await _shot(view_name + "-normal")
        var start := office.shift.elapsed + .15
        office.shift.schedule.append({"id": ID, "location": Stops.HUB, "at": start})

        var earlier := Vector3.ZERO
        var hold_at := 0.0
        for frame: Array in [[.45, "onset"], [1.42, "hesitation"], [2.86, "reverse-start"], [4.10, "reverse"], [6.10, "reverse-later"]]:
            var deadline := Time.get_ticks_msec() + 4000
            while office.shift.elapsed < start + float(frame[0]) and Time.get_ticks_msec() < deadline:
                await physics_frame
            _check(manager.active.has("clock") and office.shift.elapsed >= start + float(frame[0]), "live clock " + view_name)
            await _shot(view_name + "-" + str(frame[1]))
            var hands := Vector3(dressing._second.rotation.z, dressing._minute.rotation.z, dressing._hour.rotation.z)
            if frame[1] == "onset":
                hold_at = hands.x
            if polished and frame[1] == "hesitation":
                var advance := _angle_delta(hold_at, hands.x)
                _check(advance > -.15 and advance < .005, "hesitates before reversing " + view_name)
            if frame[1] == "reverse":
                earlier = hands
            if frame[1] == "reverse-later":
                var reverse := _angle_delta(earlier.x, hands.x)
                _check(reverse > .12, "counterclockwise motion " + view_name)
                if polished:
                    _check(reverse < .50, "restrained reverse speed " + view_name)
                    _check(absf(_angle_delta(earlier.y, hands.y) - reverse / 60.0) < .00003
                        and absf(_angle_delta(earlier.z, hands.z) - reverse / 720.0) < .00003, "linked hand rates " + view_name)
                print("%s seconds hand moves %.2f degrees counterclockwise in two seconds" % [view_name, rad_to_deg(reverse)])

        _check(manager.aimed_prop(office.player.camera) == "clock", "report target " + view_name)
        office._cooldown = 0.0
        _key(KEY_E)
        await _steps(4)
        _check(office.shift.reported.has(ID) and office.shift.detected == 1 and office.shift.score > 0
            and office.shift.mistakes == 0 and manager.active.is_empty(), "E reports " + view_name)
        _check(_normal_clock() and face.transform == face_pose, "face and time restore " + view_name)
        await _shot(view_name + "-restored")
        before = dressing._second.rotation.z
        await create_timer(1.10).timeout
        _check(_angle_delta(before, dressing._second.rotation.z) < -.09, "ordinary ticking resumes " + view_name)
        office.desk.clear_feedback()

    office.shift = _fixture_shift()
    _check(manager.activate(ID, office.shift.elapsed - 6.0), "rearm for shift end")
    manager.update(office.shift.elapsed)
    office.shift.outcome = Shift.Outcome.TIME
    office._finish()
    _check(manager.active.is_empty() and _normal_clock() and face.transform == face_pose, "shift end restores clock")
    print("Archive clock review: %d failures | %s" % [failures, RenderingServer.get_video_adapter_name()])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _fixture_shift() -> Shift:
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.append(Stops.HUB)
    fixture._stops[ID] = Stops.HUB
    return fixture


func _normal_clock() -> bool:
    var dressing := office._dressing
    var time := floorf(dressing._elapsed)
    return not dressing._reversing \
        and absf(_angle_delta(dressing._hour.rotation.z, -TAU * fposmod(time, 43200.0) / 43200.0)) < .00003 \
        and absf(_angle_delta(dressing._minute.rotation.z, -TAU * fposmod(time, 3600.0) / 3600.0)) < .00003 \
        and absf(_angle_delta(dressing._second.rotation.z, -HAND_STEP * fposmod(time, 60.0))) < .00003


func _angle_delta(from: float, to: float) -> float:
    return wrapf(to - from, -PI, PI)
