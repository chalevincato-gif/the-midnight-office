extends SceneTree

const OFFICE := "res://scenes/game/DetectiveOffice.tscn"
const OUTPUT := "res://docs/screenshots/passage-ledger-14"
const Level = preload("res://scripts/expedition/expedition_level.gd")
const Destinations = preload("res://scripts/expedition/destinations.gd")

var office: DetectiveOffice
var hero: DetectivePlayer
var failures := 0
var checks := 0
var rendered := false
var capture_path := OUTPUT


func _initialize() -> void:
    _run.call_deferred()


func _run() -> void:
    var profile_path := ""
    var verify_saved := false
    for option: String in OS.get_cmdline_user_args():
        if option.begins_with("--profile="):
            profile_path = option.trim_prefix("--profile=")
        if option.begins_with("--capture-path="):
            capture_path = option.trim_prefix("--capture-path=")
        if option == "--verify-saved":
            verify_saved = true
    root.set_meta("casework_profile_path", profile_path)
    rendered = DisplayServer.get_name() != "headless"
    Engine.max_fps = 60 if rendered else 0
    if rendered:
        root.set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
        root.size = Vector2i(960, 540)
        DirAccess.make_dir_recursive_absolute(capture_path)
    change_scene_to_file(OFFICE)
    await scene_changed
    await _wait(.34)
    office = current_scene as DetectiveOffice
    hero = office.player
    if verify_saved:
        await _verify_saved_profile()
        _finish()
        return
    var flow = office.fieldwork
    var session := office.investigation
    var original_start := hero.global_position
    _check(hero.camera.current and hero.is_on_floor(), "Office spawns grounded in first person")
    await _shot("01-office-hub")
    await _benchmark("Office")
    await _drive(original_start + Vector3(0, 0, -.62), false)
    _check(hero.global_position.z < original_start.z - .31, "W moves the existing first-person player in the office")
    await _perspective(true)
    await _drive(original_start + Vector3(0, 0, -1.12), false)
    _check(hero.global_position.z < original_start.z - .9 and hero.perspective.shows_avatar(), "Same character walks in the third-person office view")
    await _perspective(false)
    var foyer_position := hero.global_position
    await _open_log()
    _check(flow.journal.find_child("FileReturnNotes", true, false) == null and flow.survey.observed.is_empty(),
        "The desk survey brief is available before the first expedition")
    await _shot("02-case-brief")
    _tap(KEY_ESCAPE)
    await _wait(.15)
    _tap(KEY_ESCAPE)
    await _wait(.45)
    await _place(foyer_position)
    var already_filed := session.collect_document("main_desk", "latch_photo")
    _check(already_filed, "CASE 001 has a latch photograph filed before expedition travel")
    var lift_target: Area3D = flow.hub_lift.trigger
    await _aim(lift_target.global_position)
    await _shot("03-office-service-lift")
    await _interact(lift_target)
    _check(flow._menu.visible and _button(flow._menu, "Destination_utility").disabled, "E opens the lift and Maintenance is initially locked")
    await _shot("04-lift-destinations")
    flow._travel("utility")
    flow._travel("unknown_landing")
    _check(not flow.busy and flow.zone.is_empty(), "Direct requests cannot access locked or unknown destinations")
    if not flow._menu.visible:
        quit(1)
        return
    _tap(KEY_ENTER)
    await _wait(1.12)
    _check(flow.zone == "yellow" and flow.landing and hero.is_on_floor(), "Focused lift destination opens Yellow Halls and lands on its floor")
    if flow.zone != "yellow":
        quit(1)
        return
    var level: Level = flow.landing
    if rendered:
        _check(office._audio._ballast.playing and not office._audio._rain.playing,
            "Yellow Halls switches the office rain to its fluorescent sound bed")
    _check(office.profile.discovered.has("yellow"), "First arrival registers Yellow Halls in the profile")
    await _shot("05-yellow-halls")
    await _benchmark("Yellow Halls")
    await _perspective(true)
    await _walk_level(level, Vector2i(3, 9))
    _check(hero.perspective.shows_avatar(), "V switches views and the avatar is visible on the Yellow Halls floor")
    await _shot("06-yellow-halls-third-person")
    await _perspective(false)

    var before_wall := hero.global_position
    await _aim(before_wall + Vector3(5, 1.65, 0))
    _key(KEY_W, true)
    await _wait(1.90)
    _key(KEY_W, false)
    await _wait(.18)
    var wall_x := level.to_global(level.center(Vector2i(3, 9))).x + Level.CELL / 2.0
    _check(hero.is_on_floor() and hero.global_position.x < wall_x and hero.global_position.x > wall_x - .65,
        "Yellow Hall walls block the moving player capsule")

    await _find(level, Vector2i(8, 5), "plate")
    _check(flow.survey.observed.has("plate"), "Duplicate lift plate made a field note")
    await _shot("07-yellow-duplicate-plate")
    await _find(level, Vector2i(10, 1), "desk")
    _check(flow.survey.observed.has("desk"), "Familiar desk made a field note")
    await _find(level, Vector2i(3, 1), "carbon")
    _check(flow.survey.yellow_count(flow.survey.observed) == 3 and not flow.survey.utility_available(),
        "All three discoveries are recorded in the field and require filing")
    await _interact(level.targets["carbon"])
    _check(flow.survey.observed.size() == 3, "Re-examining the carbon copy leaves one note")
    _check(office.profile.xp(session, flow.survey) == 40, "Re-examining evidence leaves XP unchanged")
    await _find(level, level.start_cell, "return")
    await _wait(1.12)
    _check(flow.zone.is_empty() and office.player == hero and office.investigation == session
        and session.has_evidence("latch_photo"), "Return lift restored the office and kept the same detective and CASE 001 evidence")
    if not flow.zone.is_empty():
        quit(1)
        return
    if rendered:
        _check(office._audio._rain.playing and office._audio._room.playing and not office._audio._ballast.playing,
            "Returning from Yellow Halls restores the hub rain and room tone")

    await _open_log()
    await _shot("08-field-notes")
    if not flow.journal.visible:
        quit(1)
        return
    _tap(KEY_ENTER)
    await _wait(.12)
    _check(flow.survey.utility_available(), "Filing at the desk unlocks Maintenance")
    _check(office.profile.level(office.profile.xp(session, flow.survey), office.detective_xp_thresholds) == 2,
        "Three filed findings promote the detective to Junior Investigator")
    _tap(KEY_ESCAPE)
    await _wait(.18)
    _check(office.station_panel.visible, "Closing the survey restores the original case folder")
    _tap(KEY_ESCAPE)
    await _wait(.46)
    await _place(Vector3(.52, .02, 4.08))
    await _aim(lift_target.global_position)
    await _interact(lift_target)
    var utility := _button(flow._menu, "Destination_utility")
    _check(flow._menu.visible and not utility.disabled, "The physical lift now offers Maintenance")
    utility.grab_focus()
    _tap(KEY_ENTER)
    await _wait(1.12)
    _check(flow.zone == "utility" and hero.is_on_floor(), "Maintenance loads with the same grounded player")
    if flow.zone != "utility":
        quit(1)
        return

    level = flow.landing
    if rendered:
        _check(office._audio._ducts.playing and not office._audio._rain.playing,
            "Maintenance starts its industrial ambience")
    await _aim(level.lift.trigger.global_position)
    await _interact(level.lift.trigger)
    _check(flow.zone == "utility" and not flow.busy and not flow.survey.observed.has("relay"),
        "Utility return lift stays inactive before relay power")
    flow._travel(Destinations.HUB)
    _check(not flow.busy and flow.zone == "utility", "Direct return requests must also satisfy relay power")
    await _perspective(true)
    await _walk_level(level, Vector2i(3, 3))
    _check(hero.perspective.shows_avatar(), "Utility can be traversed in third person")
    await _shot("09-maintenance")
    await _benchmark("Maintenance")
    await _find(level, Vector2i(4, 1), "relay")
    _check(flow.survey.observed.has("relay") and level._relay_card.text == "ENERGIZED",
        "The physical relay works from third person and creates a field note")
    if rendered:
        _check(level._pa.playing, "The relay triggers the spatial TokenHub PA recording")
    await _perspective(false)
    await _aim(level.targets["relay"].global_position)
    await _shot("10-maintenance-relay")
    await _find(level, level.start_cell, "return")
    await _wait(1.12)
    _check(flow.zone.is_empty() and hero.controls_enabled and office._case_hud.visible,
        "Powered Maintenance lift restores office movement and CASE 001 HUD")
    await _open_log()
    if flow.journal.visible:
        _tap(KEY_ENTER)
        await _wait(.14)
        _check(flow.survey.filed.has("relay") and flow.survey.filed.size() == 4 and session.evidence_ids().size() == 1,
            "Four expedition findings file without contributing to CASE 001 scoring")
        _check(not flow.survey.completed and root.get_visible_rect().encloses(flow.journal.get_global_rect()),
            "The deduction is still required after filing and the ledger fits at 960x540")
        flow._file_report()
        _check(not flow.survey.completed, "Submitting before a supported deduction is rejected")
        _button(flow.journal, "CompareFindings").pressed.emit()
        var theory := flow.journal.find_child("SurveyTheory", true, false) as OptionButton
        var check := _button(flow.journal, "CheckSurveyDeduction")
        if rendered:
            theory.show_popup()
            await process_frame
            _tap(KEY_ESCAPE)
            await process_frame
            _check(flow.journal.visible and not theory.get_popup().visible, "Escape closes the comparison menu before the ledger")
        theory.select(1)
        check.pressed.emit()
        _check(not flow.survey.deduction_confirmed and not flow.journal._feedback.text.is_empty(),
            "An unsupported theory provides feedback and can be revised")
        theory.select(3)
        check.pressed.emit()
        _check(not flow.survey.deduction_confirmed, "The correct theory still needs citations")
        for id: String in ["plate", "carbon", "relay"]:
            _button(flow.journal, "CiteSurvey_" + id).button_pressed = true
        check.pressed.emit()
        _check(not flow.survey.deduction_confirmed and flow.survey.report_text().is_empty(),
            "The three former citations cannot support the claim about the matching office drawer")
        _button(flow.journal, "CiteSurvey_desk").button_pressed = true
        await process_frame
        _check(root.get_visible_rect().encloses(flow.journal.get_global_rect()),
            "The selected conclusion and citations fit in the ledger")
        await _shot("11-deduction")
        check.pressed.emit()
        _check(flow.survey.deduction_confirmed and not flow.survey.completed,
            "The plate, carbon, drawer and relay support the passage deduction")
        _button(flow.journal, "FileSurveyReport").pressed.emit()
        _check(flow.survey.completed and office.profile.xp(session, flow.survey) == 185,
            "The filed report closes CASE 002 and awards its completion XP")
        _check(flow.survey.report_text().contains("matching drawer"), "The filed report describes the cited drawer")
        flow._file_report()
        flow._file_observations()
        _check(office.profile.xp(session, flow.survey) == 185 and office.profile.save_notice.is_empty(),
            "Refiling the report or findings cannot add XP")
        await _shot("12-filed-report")
        _tap(KEY_ESCAPE)
        await _wait(.16)
        if rendered:
            _check(not office._audio._ledger_music.playing, "Closing the ledger stops the generated underscore")
        _tap(KEY_ESCAPE)
        await _wait(.42)
        await _revisit_maintenance()
        await _review_closed_records()
    _finish()


func _verify_saved_profile() -> void:
    var flow := office.fieldwork
    _check(flow.zone.is_empty() and hero.is_on_floor(), "Restart loads the same grounded office entry point")
    _check(flow.survey.completed and flow.survey.deduction_confirmed and flow.survey.filed.size() == 4,
        "Restart restores filed findings, deduction and CASE 002 completion")
    _check(office.investigation.has_evidence("latch_photo") and office.profile.xp(office.investigation, flow.survey) == 185,
        "Restart preserves CASE 001 evidence and exact detective XP")
    _check(office.profile.discovered.has("yellow") and office.profile.discovered.has("utility"),
        "Restart preserves both discovered landings")
    await _revisit_maintenance()


func _revisit_maintenance() -> void:
    var flow := office.fieldwork
    flow._travel("utility")
    await _wait(1.12)
    _check(flow.zone == "utility" and flow.landing._relay_card.text == "ENERGIZED",
        "Re-entering Maintenance preserves the live return circuit")
    flow._travel(Destinations.HUB)
    await _wait(1.12)
    _check(flow.zone.is_empty() and flow.survey.filed.size() == 4, "Revisiting preserves all filed observations")


func _review_closed_records() -> void:
    await _place(Vector3(8.02, .01, 1.98))
    await _aim(Vector3(8.551, 1.017, 2.42))
    await _interact(office.get_node("OfficeLayout/Stations/ClosedRecords"))
    var reader := office._reader
    var ledger_button := _button(reader, "ClosedRecordsLedger")
    if not reader.visible or ledger_button == null:
        _check(false, "The closed-records drawer offers the case ledger")
        return
    ledger_button.grab_focus()
    _tap(KEY_ENTER)
    await _wait(.12)
    _check(office.fieldwork.journal.visible and not reader.visible, "The closed-records drawer reopens the completed ledger")
    _tap(KEY_ESCAPE)
    await _wait(.12)
    _check(reader.visible and root.gui_get_focus_owner() == ledger_button, "Closing the ledger restores the drawer page and focus")


func _button(parent: Node, id: String) -> Button:
    return parent.find_child(id, true, false) as Button


func _finish() -> void:
    print("EXPEDITION: %d passed, %d failed" % [checks - failures, failures])
    quit(0 if failures == 0 else 1)


func _open_log() -> void:
    await _place(Vector3(-1.93, .02, -1.78))
    await _aim(Vector3(-3.446, .87, -1.248))
    await _interact(office.get_node("OfficeLayout/Stations/MainDesk"))
    await _wait(.43)
    _check(office.station_panel.visible, "Existing physical case folder still opens back in the hub")
    if office.station_panel.visible:
        var log := office.station_panel.find_child("LiftSurvey", true, false) as Button
        log.grab_focus()
        _tap(KEY_ENTER)
        await _wait(.15)
    _check(office.fieldwork.journal.visible, "Case 002 is accessible from the case folder")
    if rendered:
        _check(office._audio._ledger_music.playing, "The case ledger plays its generated underscore")


func _find(level: Level, cell: Vector2i, id: String) -> void:
    await _walk_level(level, cell)
    var target: Area3D = level.targets[id]
    var ahead := target.global_position - hero.global_position
    ahead.y = 0.0
    if ahead.length() > 1.48:
        await _drive(hero.global_position + ahead.normalized() * (ahead.length() - 1.40), false)
    await _aim(target.global_position)
    await _interact(target)


func _walk_level(level: Level, destination: Vector2i) -> void:
    var local := level.to_local(hero.global_position)
    var start := level.start_cell + Vector2i(roundi(local.x / Level.CELL), roundi(local.z / Level.CELL))
    var queue: Array[Vector2i] = [start]
    var previous := {start: start}
    var index := 0
    while index < queue.size() and not previous.has(destination):
        var cell := queue[index]
        index += 1
        for direction: Vector2i in Level.CARDINAL:
            var next := cell + direction
            if level.cells.has(next) and not previous.has(next):
                previous[next] = cell
                queue.append(next)
    if not previous.has(destination):
        _check(false, "A route exists from %s to %s" % [start, destination])
        return
    var path: Array[Vector2i] = [destination]
    while path.back() != start:
        path.append(previous[path.back()])
    path.reverse()
    for step: Vector2i in path:
        var reached := await _drive(level.to_global(level.center(step)), true)
        if not reached:
            _check(false, "Walk reaches grid cell %s (player at %s, center %s)"
                % [step, level.to_local(hero.global_position), level.center(step)])
            return


func _drive(point: Vector3, sprint: bool) -> bool:
    point.y = hero.global_position.y
    if hero.global_position.distance_to(point) < .22:
        return true
    await _aim(point + Vector3.UP * hero.eye_height)
    var running := sprint
    _key(KEY_SHIFT, running)
    _key(KEY_W, true)
    for tick in 230:
        await physics_frame
        # Desktop focus changes can clear synthetic keys while the test is still driving.
        if not Input.is_physical_key_pressed(KEY_W) and not Input.is_key_pressed(KEY_W):
            _key(KEY_W, true)
            _key(KEY_SHIFT, running)
        var ahead := (point - hero.global_position) * Vector3(1, 0, 1)
        var distance := ahead.length()
        if distance <= .17:
            break
        if running and distance < .95:
            running = false
            _key(KEY_SHIFT, false)
        var facing := hero.avatar.global_basis
        hero.rotation.y = atan2(-ahead.x, -ahead.z)
        hero.avatar.global_basis = facing
    var held_forward := Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_W)
    _key(KEY_W, false)
    _key(KEY_SHIFT, false)
    await _wait(.23)
    var reached := ((hero.global_position - point) * Vector3(1, 0, 1)).length() <= .43
    if not reached:
        print("Walk input at timeout: ", held_forward, ", grounded: ", hero.is_on_floor())
    return reached


func _place(point: Vector3) -> void:
    hero.global_position = point
    hero.velocity = Vector3.ZERO
    hero.reset_physics_interpolation()
    await _wait(.20)


func _aim(point: Vector3) -> void:
    var gaze := (point - hero.camera.global_position).normalized()
    var facing := hero.avatar.global_basis
    hero.rotation.y = atan2(-gaze.x, -gaze.z)
    hero.avatar.global_basis = facing
    hero.look_pitch = clampf(asin(gaze.y), -1.35, 1.35)
    hero.camera.rotation.x = hero.look_pitch
    await _wait(.065)


func _perspective(third: bool) -> void:
    if hero.perspective.third_person != third:
        _tap(KEY_V)
        await _wait(.44)
    _check(hero.perspective.third_person == third, "V selects %s person" % ("third" if third else "first"))


func _interact(target: Area3D) -> void:
    _check(office.current_target == target, "Ray targets %s" % str(target.get_meta("caption", target.get_meta("station_id"))))
    if office.current_target == target:
        _tap(KEY_E)
        await _wait(.13)


func _key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = code
    event.keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)


func _tap(code: Key) -> void:
    _key(code, true)
    _key(code, false)


func _wait(seconds: float) -> void:
    await create_timer(seconds).timeout


func _shot(name: String) -> void:
    if not rendered:
        return
    await process_frame
    RenderingServer.force_draw(false)
    var image := root.get_texture().get_image()
    _check(image != null and image.save_png(capture_path.path_join(name + ".png")) == OK, "Captured %s" % name)


func _benchmark(zone_name: String) -> void:
    if not rendered:
        return
    const FRAMES := 240
    var view_yaw := hero.rotation.y
    var facing := hero.avatar.global_basis
    var fps_limit := Engine.max_fps
    var vsync := DisplayServer.window_get_vsync_mode()
    Engine.max_fps = 0
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    await _wait(.25)
    var last := Time.get_ticks_usec()
    var start := last
    var times: Array[float] = []
    for index in FRAMES:
        hero.rotation.y = view_yaw + .43 * sin(TAU * float(index) / FRAMES)
        hero.avatar.global_basis = facing
        await process_frame
        var now := Time.get_ticks_usec()
        times.append((now - last) / 1000.0)
        last = now
    hero.rotation.y = view_yaw
    hero.avatar.global_basis = facing
    DisplayServer.window_set_vsync_mode(vsync)
    Engine.max_fps = fps_limit
    times.sort()
    print("BENCHMARK %s | %s | %sx%s | %.2f FPS | p95 %.2f ms | %d frames" % [
        zone_name, RenderingServer.get_video_adapter_name(), root.get_visible_rect().size.x, root.get_visible_rect().size.y,
        FRAMES * 1000000.0 / (last - start), times[int(FRAMES * .95)], FRAMES])


func _check(ok: bool, description: String) -> void:
    checks += 1
    if ok:
        print("PASS  ", description)
    else:
        failures += 1
        push_error("FAIL  " + description)
