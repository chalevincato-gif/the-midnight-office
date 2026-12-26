extends "res://tests/midnight_refinement_visual.gd"

const ORBIT_SAMPLE := ["chair_turn", "mug_float", "phone_hover", "board_memo", "crt_inverted",
    "hall_wrong_turn", "hall_violet_light", "maintenance_return_flow", "station_departures", "station_ticket_float"]
const SETTLED_AGES := {"lamp_breathe":3.15, "hall_violet_light":3.25, "rain_upward":3.0,
    "city_pattern":4.3, "clock_reverse":5.4, "crt_inverted":3.0, "maintenance_return_flow":4.0,
    "station_open_dispatch":3.25, "hall_second_lift":2.1}
const DETAILS := ["book_double", "board_memo", "crt_inverted", "hall_second_lift", "hall_violet_light",
    "maintenance_live_relay", "station_departures"]
var _output := "res://docs/screenshots/refinement-2.7/anomalies"
var _pair_count := 0


func _run() -> void:
    var floor_filter := ""
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--screens="):
            _output = argument.trim_prefix("--screens=")
        elif argument.begins_with("--floor="):
            floor_filter = argument.trim_prefix("--floor=")
    if DisplayServer.get_name() == "headless":
        push_error("Anomaly review needs a visible renderer.")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(_output)
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()

    var expected_pairs := 0
    for stop: String in [Stops.HUB, Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM]:
        if not floor_filter.is_empty() and floor_filter != stop:
            continue
        if stop != Stops.HUB and not await _trip(stop):
            quit(1)
            return
        var review_row := 0
        var pairs := _sheet(stop, false)
        var orbit_pairs := _sheet(stop, true)
        var orbit_row := 0
        for entry: Dictionary in catalogue:
            if entry.get("location", Stops.HUB) != stop:
                continue
            expected_pairs += 1
            await _review_pair(entry, stop, false, pairs, review_row)
            review_row += 1
            if entry.id in ORBIT_SAMPLE:
                expected_pairs += 1
                await _review_pair(entry, stop, true, orbit_pairs, orbit_row)
                orbit_row += 1
                office.player.perspective.third_person = false
                await create_timer(.36).timeout
        _save_capture(pairs, stop + "-first-person")
        _save_capture(orbit_pairs, stop + "-third-person")

    _check(expected_pairs > 0 and _pair_count == expected_pairs, "all requested anomaly capture pairs finished")
    print("Anomaly review: %d rendered pairs, %d failures | %s | %s" % [
        _pair_count, failures, str(root.size), RenderingServer.get_video_adapter_name()])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _sheet(stop: String, third: bool) -> Image:
    var count := 0
    for entry: Dictionary in catalogue:
        if entry.get("location", Stops.HUB) == stop and (not third or entry.id in ORBIT_SAMPLE):
            count += 1
    return Image.create_empty(960, 270 * count, false, Image.FORMAT_RGB8)


func _review_pair(entry: Dictionary, stop: String, third: bool, sheet: Image, row: int) -> void:
    var manager := office.anomalies
    var prop: String = entry.prop
    var at: Vector3 = OFFICE_VIEWS[prop] if stop == Stops.HUB else flow.landing.to_global(FIELD_VIEWS[prop])
    if prop == "screen":
        at = Vector3(.98, .025, -1.14)
    elif prop == "clock":
        at = Vector3(8.3, .025, .73)
    if third and prop == "platform_ticket":
        # From farther down the platform, the raised ticket clears the detective's shoulder.
        at = flow.landing.to_global(Vector3(4.45, .025, -3.04))
    var route := office.shift
    var fixture := Shift.new()
    fixture.multi_location = true
    fixture.assignment.append(stop)
    fixture.elapsed = route.elapsed
    fixture._stops[entry.id] = stop
    office.shift = fixture
    manager.reset()
    office.desk.clear_feedback()
    office.player.perspective.third_person = third
    var baseline: Transform3D = manager.props[prop].node.transform
    var baseline_visible: bool = manager.props[prop].node.visible
    var label: String = entry.id + ("-third" if third else "-first")

    await _aim(at, manager.point(prop))
    if third:
        await create_timer(.38).timeout
    _check((root.get_camera_3d() != office.player.camera) == third, "perspective " + label)
    _record(sheet, row, 0, label + "-normal", not third and entry.id in DETAILS)

    var since := fixture.elapsed - float(SETTLED_AGES.get(entry.id, 3.0 if entry.has("bob") else 1.45))
    fixture.released[entry.id] = since
    _check(manager.activate(entry.id, since), "activate " + label)
    manager.update(fixture.elapsed)
    await _aim(at, manager.point(prop))
    if third:
        await create_timer(.38).timeout
    _check((root.get_camera_3d() != office.player.camera) == third, "active perspective " + label)
    _record(sheet, row, 1, label + "-active", not third and entry.id in DETAILS)
    _pair_count += 1
    print("Rendered %s row %d | %s | target %s" % [stop, row + 1, label, office.target])

    if not third and entry.id in ["clock_reverse", "rain_upward", "maintenance_return_flow"]:
        await create_timer(.34).timeout
        _save_capture(_frame(), label + "-motion")
    if not third:
        await _aim(at, manager.point(prop))
    _check(office.target == prop and not office.lift_target, "reticle " + label + " (" + office.target + ")")
    if office.target == prop and not office.lift_target:
        office._cooldown = 0.0
        _key(KEY_E)
        await _steps(4)
        _check(fixture.detected == 1 and fixture.mistakes == 0 and manager.active.is_empty(), "E reports " + label)
    await create_timer(.85, true, true).timeout
    _check(manager.props[prop].node.transform == baseline and manager.props[prop].node.visible == baseline_visible,
        "restore " + label)
    if entry.has("extra"):
        _check(not manager.extras[entry.extra].visible, "restore overlay " + label)
    manager.reset()
    office.shift = route
    office.desk.clear_feedback()


func _record(sheet: Image, row: int, column: int, filename: String, full_size: bool) -> void:
    var frame := _frame()
    if full_size:
        _save_capture(frame, filename)
    frame.convert(Image.FORMAT_RGB8)
    frame.resize(480, 270, Image.INTERPOLATE_LANCZOS)
    sheet.blit_rect(frame, Rect2i(0, 0, 480, 270), Vector2i(column * 480, row * 270))


func _frame() -> Image:
    RenderingServer.force_draw(false)
    return root.get_texture().get_image()


func _save_capture(image: Image, filename: String) -> void:
    _check(image.save_png(_output.path_join(filename + ".png")) == OK, "save " + filename)
