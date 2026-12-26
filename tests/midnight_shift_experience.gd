extends SceneTree

const Office = preload("res://scripts/midnight/office.gd")
const Scene = preload("res://scenes/game/MidnightOffice.tscn")
const Shift = preload("res://scripts/midnight/shift.gd")
const Stops = preload("res://scripts/expedition/destinations.gd")
const Locale = preload("res://ui/game_locale.gd")

const ROUTE := [Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM, Stops.HUB]
const WAYPOINTS := {
    "hall_light": [Vector2(0, .40), Vector2(12.6, .90)],
    "hall_sign": [Vector2(0, .40), Vector2(-4.2, .25), Vector2(-4.2, -4.2)],
    "hall_wall": [Vector2(0, .40), Vector2(21, .80)],
    "lift_conduit": [Vector2(0, .43), Vector2(0, -3.0)],
    "return_relay": [Vector2(0, .43), Vector2(0, -16.8), Vector2(4.2, -16.8), Vector2(4.2, -20.55)],
    "stores_cart": [Vector2(0, .43), Vector2(0, -16.8), Vector2(4.2, -16.8), Vector2(4.2, -20.55), Vector2(5.45, -20.6)],
    "platform_ticket": [Vector2(0, 5.82), Vector2(0, -1.78), Vector2(3.69, -1.78)],
    "dispatch_door": [Vector2(0, 5.82), Vector2(0, -1.82), Vector2(8.92, -1.82), Vector2(8.92, 1.82), Vector2(10.83, 1.82)],
    "departure_board": [Vector2(0, 5.82), Vector2(0, 2.50), Vector2(-3.51, 2.50)],
}

var office: Office
var failures := 0
var screen_dir := ""
var store_dir := "res://.godot/shift-experience-%d" % Time.get_ticks_usec()
var rendered := DisplayServer.get_name() != "headless"


func _initialize() -> void:
    _run.call_deferred()


func _run() -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--screens="):
            screen_dir = argument.trim_prefix("--screens=")
    if rendered and not screen_dir.is_empty():
        DirAccess.make_dir_recursive_absolute(screen_dir)
    root.set_meta("midnight_save", store_dir)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    office._seed_override = 7
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    await create_timer(.35).timeout

    await _shot("00-title")
    await _button("Review shift briefing")
    var preview := office.briefing
    if not _check(office.mode == Office.Mode.TUTORIAL and preview != null, "menu opens briefing"):
        quit(1)
        return
    _check(preview.assignment == [Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM], "seed 7 previews all field stops")
    await _check_sheet("01-handover")
    _check(preview.elapsed == 0.0 and preview.next_index == 0, "briefing leaves clock and schedule idle")
    await _button("Start Shift")
    if not _check(office.shift == preview and office.mode == Office.Mode.SHIFT, "start uses the previewed schedule"):
        quit(1)
        return
    var session := office.shift
    var original_order := office._order()
    print("Seed %d | %s" % [office.seed_value, str(original_order)])
    await _sample("G")
    await _shot("02-office-hud")
    if not await _false_report_at_g():
        quit(1)
        return

    for stop: String in ROUTE:
        if not await _lift(stop):
            quit(1)
            return
        if stop != Stops.HUB and not await _inspect_stop(stop):
            quit(1)
            return

    _check(office.mode == Office.Mode.RESULTS and session.outcome == Shift.Outcome.COMPLETE, "physical return files shift")
    _check(root.get_camera_3d() == office.player.camera and office.player.perspective.third_person,
        "results use the desk close-up and preserve the chosen perspective")
    var score := session.score
    _check(session.detected == 5 and session.mistakes == 2 and session.best_streak == 4, "five reports, two strikes, four-report streak")
    _check(session.visited == [Stops.HUB, Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM], "distinct floors visited")
    _check(office.local.shifts == 1 and office.local.detected == 5 and office.local.completed == 1, "totals recorded once")
    office._finish()
    _check(office.local.shifts == 1, "repeated finalization cannot grant rewards twice")
    await _check_sheet("10-results")
    print("Filed at G | score %d | reports %d | strikes %d | streak %d | time %.2fs" % [score,
        session.detected, session.mistakes, session.best_streak, session.elapsed])

    office.set_language("zh_CN")
    await _check_sheet("11-results-zh")
    await _button("Start another shift")
    _check(office.mode == Office.Mode.TUTORIAL and office.briefing.elapsed == 0 and office.shift == session, "replay opens a fresh briefing")
    await _check_sheet("12-handover-zh")
    var replay_preview := office.briefing
    await _button("Try the practice report")
    await create_timer(1.10).timeout
    _check(office.mode == Office.Mode.PRACTICE and office.target == "mug", "practice aims at the mug after it rises")
    await _tap(KEY_E)
    await create_timer(.10).timeout
    _check(office.mode == Office.Mode.TUTORIAL and office.briefing == replay_preview, "practice returns to the same assignment")
    await _check_sheet("12b-practice-handover-zh")
    await _button("Start Shift")
    _check(office.shift != session and office._order() != original_order and office.shift.score == 0, "fresh route and counters")
    await create_timer(.18).timeout
    _check(root.get_camera_3d() != office.player.camera and office.player.perspective.third_person,
        "the chosen perspective resumes after the briefing")
    _check(office.desk._route.text.contains(Locale.display("Lift 04")) or office.desk._route.text.contains("本层还有"), "Chinese route guidance")
    await _shot("13-hud-zh")
    if await _walk(Vector3(.31, .02, 4.20)):
        var trigger := office.fieldwork.hub_lift.trigger
        await _look(trigger.global_position)
        await _tap(KEY_E)
        await create_timer(.25).timeout
        _check(office.fieldwork._menu.visible, "Chinese lift panel")
        for stop: String in Stops.SERVICE_LIFT_STOPS:
            if stop != Stops.HUB and not office.shift.assignment.has(stop):
                var button := office.fieldwork._menu.find_child("Destination_" + stop, true, false) as Button
                _check(not button.disabled and office.shift_stop_label(stop) == Locale.display("Off assignment"),
                    "off-assignment floor is labeled and still accessible")
        await _shot("14-lift-zh")
        await _tap(KEY_ESCAPE)
    office.to_menu()
    office.queue_free()
    await process_frame
    await process_frame
    office = Scene.instantiate()
    root.add_child(office)
    _check(office.local.shifts == 1 and office.local.best == score and office.local.language == "zh_CN", "offline totals and locale survive scene reload")
    await _check_strike_limit()
    office.queue_free()
    await process_frame
    print("Shift experience | %d failures | %s | %s" % [failures, RenderingServer.get_video_adapter_name(), str(root.size)])
    quit(1 if failures else 0)


func _check_strike_limit() -> void:
    office.set_language("en")
    await _button("Office Shift")
    _check(office.briefing.assignment == [Stops.HUB], "office-only briefing assigns G")
    await _button("Start Shift")
    if not await _walk(Vector3(-.62, .025, 2.75)) or not await _walk(Vector3(-1.18, .025, 1.60)):
        return
    await _look(office.anomalies.point("mug"))
    for strike in Shift.STRIKES:
        await _tap(KEY_E)
        await create_timer(.49).timeout
    _check(office.mode == Office.Mode.RESULTS and office.shift.outcome == Shift.Outcome.STRIKES
        and office.shift.mistakes == 3 and office.shift.score == -90, "third false report files the strike-limit result")
    await _check_sheet("15-strike-limit")
    await _button("Return to office")
    _check(office.mode == Office.Mode.MENU, "results return to the office menu")


func _false_report_at_g() -> bool:
    var hall := Vector3(-.62, .025, 2.75)
    if not await _walk(hall) or not await _walk(Vector3(-1.18, .025, 1.60)):
        return false
    await _look(office.anomalies.point("mug"))
    if not _check(office.target == "mug" and not office.anomalies.active.has("mug"), "aim at a normal prop"):
        return false
    await _tap(KEY_E)
    await create_timer(.38).timeout
    _check(office.shift.score == -30 and office.shift.mistakes == 1 and "behaving normally" in office.desk._receipt.text,
        "normal prop carries the existing penalty")
    await _shot("02b-false-report")
    return await _walk(hall) and await _walk(Vector3(.31, .02, 4.20))


func _inspect_stop(stop: String) -> bool:
    if stop == Stops.PLATFORM:
        await _tap(KEY_V)
        await create_timer(.38).timeout
        _check(office.player.perspective.third_person and root.get_camera_3d() != office.player.camera, "V activates the orbit camera")
        await _shot("07-marrow-fen-third-person")
    await _sample(Stops.ENTRIES[stop].floor)
    var session := office.shift
    var landing := office.fieldwork.landing
    var events := session.schedule.filter(func(event: Dictionary) -> bool: return event.location == stop)
    for event: Dictionary in events:
        var entry: Dictionary = office.anomalies._definitions[event.id]
        var path: Array = WAYPOINTS[entry.prop]
        for point: Vector2 in path:
            if not await _walk(landing.to_global(Vector3(point.x, .025, point.y))):
                return false
        while session.elapsed < float(event.at) + 3.0:
            await physics_frame
        await _look(office.anomalies.point(entry.prop))
        if not _check(office.target == entry.prop, "aim at " + str(event.id)):
            return false
        var before := session.detected
        await _tap(KEY_E)
        await create_timer(.38).timeout
        if not _check(session.detected == before + 1 and session.reported.has(event.id), "E files " + str(event.id)):
            return false
        print("Filed %s | %.2fs | %d points total" % [event.id, session.elapsed, session.score])
        if before == 0:
            _check(office.desk._hint.text == "Already filed", "cleared prop offers an already-filed hint")
            await _shot("05-report-filed")
            await create_timer(.19).timeout
            await _tap(KEY_E)
            await create_timer(.38).timeout
            _check(session.detected == 1 and session.mistakes == 2 and "already filed" in office.desk._receipt.text,
                "duplicate carries distinct feedback and the existing strike")
            await _shot("06-duplicate-report")
        if session.outcome == Shift.Outcome.RETURN_TO_OFFICE:
            _check("Return to G" in office.desk._route.text, "fifth report calls for the return trip")
            await _shot("08-return-to-g")
        var return_path := path.duplicate()
        return_path.reverse()
        for point: Vector2 in return_path:
            if not await _walk(landing.to_global(Vector3(point.x, .025, point.y))):
                return false
    _check(session.remaining_at(stop) == 0, "floor cleared " + stop)
    return true


func _lift(stop: String) -> bool:
    var flow := office.fieldwork
    var session := office.shift
    var start := office.current_stop()
    var trigger := flow.hub_lift.trigger if flow.landing == null else flow.landing.lift.trigger
    await _look(trigger.global_position)
    await _tap(KEY_E)
    await create_timer(.22).timeout
    if not _check(flow._menu.visible, "E opens physical lift on " + start):
        return false
    _check(root.get_visible_rect().encloses(flow._menu.get_global_rect()), "lift fits at " + start)
    var button := flow._menu.find_child("Destination_" + stop, true, false) as Button
    if not _check(button != null and not button.disabled, "destination is available"):
        return false
    var before := Vector4(session.elapsed, session.score, session.mistakes, session.detected)
    if start == Stops.HUB:
        await _shot("03-lift-destinations")
    else:
        _check(office.shift_stop_label(start) == "Cleared", "lift marks the departure floor cleared")
    if stop == Stops.HUB:
        _check(flow._menu.find_child("Destination_" + Stops.YELLOW, true, false).disabled, "filing trip disables other destinations")
        await _shot("09-lift-return")
    button.grab_focus()
    await _tap(KEY_ENTER)
    var cabin_seen := false
    var deadline := Time.get_ticks_msec() + 6500
    while flow.busy and Time.get_ticks_msec() < deadline:
        if flow._in_transit.visible and not cabin_seen:
            _check(root.get_camera_3d() == flow._cabin.camera, "physical cabin camera")
            if start == Stops.HUB:
                await create_timer(.20).timeout
                await _shot("04-lift-cabin")
            cabin_seen = true
        await process_frame
    _check(cabin_seen, "ride ran through cabin")
    _check(session == office.shift and absf(session.elapsed - before.x) < .25 and session.score == int(before.y)
        and session.mistakes == int(before.z) and session.detected == int(before.w), "lift preserves timer and counters")
    return _check(not flow.busy and office.current_stop() == stop, "arrive at " + stop)


func _button(copy: String) -> void:
    for button: Button in office.desk.find_children("*", "Button", true, false):
        if button.is_visible_in_tree() and button.text == Locale.display(copy):
            button.grab_focus()
            await _tap(KEY_ENTER)
            await create_timer(.25).timeout
            return
    _check(false, "visible action " + copy)


func _walk(at: Vector3) -> bool:
    await _look(Vector3(at.x, office.player.camera.global_position.y - .09, at.z), false)
    _event(KEY_W, true)
    _event(KEY_SHIFT, true)
    var deadline := Time.get_ticks_msec() + 12500
    while Time.get_ticks_msec() < deadline:
        var offset := at - office.player.global_position
        if Vector2(offset.x, offset.z).length() < .37:
            break
        _turn(atan2(-offset.x, -offset.z), -.07, .20)
        await physics_frame
    _event(KEY_W, false)
    _event(KEY_SHIFT, false)
    await create_timer(.13).timeout
    return _check(office.player.global_position.distance_to(at) < .62, "walk to " + str(at))


func _look(point: Vector3, follow_reticle := true) -> void:
    var player := office.player
    for frame in 18:
        var view := player.perspective.view() if follow_reticle else player.camera
        var forward := -view.global_basis.z
        var toward := view.global_position.direction_to(point)
        var yaw_error := angle_difference(atan2(-forward.x, -forward.z), atan2(-toward.x, -toward.z))
        var pitch_error := asin(toward.y) - asin(clampf(forward.y, -1.0, 1.0))
        _turn(player.rotation.y + yaw_error, player.look_pitch + pitch_error, .54)
        await physics_frame


func _turn(yaw: float, pitch: float, strength: float) -> void:
    var motion := InputEventMouseMotion.new()
    motion.screen_relative = Vector2(-angle_difference(office.player.rotation.y, yaw), office.player.look_pitch - pitch) * strength / office.player.mouse_sensitivity
    motion.relative = motion.screen_relative
    Input.parse_input_event(motion)
    Input.flush_buffered_events()


func _tap(key: Key) -> void:
    _event(key, true)
    await physics_frame
    _event(key, false)


func _event(key: Key, down: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = key
    event.physical_keycode = key
    event.pressed = down
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func _check_sheet(name: String) -> void:
    await create_timer(.28).timeout
    _check(root.get_visible_rect().encloses(office.desk._sheet.get_global_rect()), "sheet fits " + name)
    await _shot(name)


func _shot(name: String) -> void:
    if not rendered or screen_dir.is_empty():
        return
    await process_frame
    RenderingServer.force_draw(false)
    _check(root.get_texture().get_image().save_png(screen_dir.path_join(name + ".png")) == OK, "screenshot " + name)


func _sample(floor: String) -> void:
    if not rendered:
        return
    var start := Time.get_ticks_usec()
    var previous := start
    var frames: Array[float] = []
    while previous - start < 1_250_000:
        await process_frame
        var now := Time.get_ticks_usec()
        frames.append(float(now - previous) / 1000.0)
        previous = now
    frames.sort()
    print("%s | %.1f FPS | %.1f ms p95" % [floor, frames.size() * 1_000_000.0 / (previous - start), frames[int(frames.size() * .95)]])


func _check(ok: bool, message: String) -> bool:
    if not ok:
        failures += 1
        push_error(message)
    return ok
