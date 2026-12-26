extends "res://tests/expedition_playthrough.gd"

const HubOutput := "res://docs/screenshots/office-hub-16"
const OfficeProgress = preload("res://scripts/office_progress.gd")
const Profile = preload("res://scripts/casework/detective_profile.gd")


func _run() -> void:
    var profile_path := ""
    for option: String in OS.get_cmdline_user_args():
        if option.begins_with("--profile="):
            profile_path = option.trim_prefix("--profile=")
    root.set_meta("casework_profile_path", profile_path)
    rendered = DisplayServer.get_name() != "headless"
    Engine.max_fps = 60 if rendered else 0
    capture_path = HubOutput if rendered else ""
    if rendered:
        root.set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
        root.size = Vector2i(960, 540)
        DirAccess.make_dir_recursive_absolute(capture_path)
    change_scene_to_file(OFFICE)
    await scene_changed
    await _wait(.36)
    office = current_scene as DetectiveOffice
    hero = office.player
    if "--verify-saved" in OS.get_cmdline_user_args():
        _verify_hub_restore()
    else:
        await _play_hub()
        if not profile_path.is_empty():
            _verify_migration(profile_path)
    print("OFFICE HUB: %d passed, %d failed" % [checks - failures, failures])
    office.queue_free()
    await process_frame
    quit(int(failures > 0))


func _shot(name: String) -> void:
    if not rendered:
        return
    await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    _check(frame != null and frame.save_png(capture_path.path_join(name + ".png")) == OK, "Captured " + name)


func _play_hub() -> void:
    var flow := office.fieldwork
    var passage := office.profile.passage_file
    var dressing := office._office_progress
    var atlas_target := office.get_node("OfficeLayout/Stations/PassageAtlas") as Area3D
    _check(office.profile.discovered == ["office"] and not passage.is_open(), "Fresh profile shows only the office and locks the Passage File")
    _check(not dressing.get_node("FiledDeparture").visible and not dressing.get_node("DeskReferences").visible,
        "A fresh office keeps future case and rank props hidden")
    await _place(Vector3(.17, .012, -.48))
    await _aim(Vector3(-.94, 1.60, -3.145))
    await _shot("01-updated-office")

    await _use_atlas(atlas_target)
    var hub := office._casework
    _check(hub.visible and _button(hub, "Atlas_office") and not _button(hub, "Atlas_yellow")
        and _button(hub, "Hub_file").disabled, "A physical Atlas interaction opens a spoiler-free map")
    _tap(KEY_ESCAPE)
    await _wait(.25)
    _check(hero.controls_enabled, "Escape from the Atlas restores exploration")

    _solve_display()
    _check(dressing.get_node("ClosedDisplay").visible and dressing.get_node("DeskReferences").visible,
        "Filed CASE 001 and earned rank change the existing office")
    flow._travel("yellow")
    await _wait(1.05)
    flow._travel(Destinations.HUB)
    await _wait(1.05)
    await _use_atlas(atlas_target)
    _press_hub("Atlas_yellow")
    var routes := Destinations.atlas_routes(office.profile.discovered, flow.survey, flow._completed_cases())
    _check(routes.size() == 1 and not routes.front().confirmed and not _button(hub, "Atlas_utility"),
        "First arrival adds a dashed route and only the visited landing")
    await _shot("02-passage-atlas")
    _tap(KEY_ESCAPE)
    await _wait(.25)
    for id: String in flow.survey.YELLOW:
        flow.survey.note(id)
    flow.survey.file_return_notes()
    flow._travel("utility")
    await _wait(1.05)
    flow.survey.note("relay")
    flow._travel(Destinations.HUB)
    await _wait(1.05)
    flow.survey.file_return_notes()
    flow.survey.compare("passage", ["plate", "carbon", "desk", "relay"])
    flow.survey.file_report()
    _check(dressing.get_node("FiledSurvey").visible and not passage.is_open(), "Filed CASE 002 adds survey notes while the long-term file stays locked")
    flow._travel(Destinations.PLATFORM)
    await _wait(1.08)
    for id: String in ["timetable", "station_map", "stopped_clock", "platform_ticket", "signal_register", "luggage_record"]:
        flow.station_case.collect_field_evidence(Destinations.PLATFORM, id)
    var station := flow.station_case
    station.propose_deduction(["timetable", "stopped_clock", "signal_register"], "conflicts")
    station.propose_deduction(["station_map", "platform_ticket", "stopped_clock"], "omits")
    station.propose_deduction(["platform_ticket", "luggage_record"], "matches")
    station.submit_report()
    flow._travel(Destinations.HUB)
    await _wait(1.08)
    var total := office.profile.xp(office.investigation, flow.survey, station)
    _check(total == 525 and passage.is_open() and dressing.get_node("FiledDeparture").visible
        and dressing.get_node("FieldBinders").visible, "The three cases unlock the Passage File and the complete office at 525 XP")
    await _use_atlas(atlas_target)
    _press_hub("Atlas_platform_0")
    routes = Destinations.atlas_routes(office.profile.discovered, flow.survey, flow._completed_cases())
    _check(routes.size() == 3 and routes.all(func(route: Dictionary) -> bool: return route.confirmed),
        "The registry projects three independently confirmed routes")
    await _shot("03-discovered-network")
    if rendered:
        await _benchmark("Passage Atlas")
    _tap(KEY_ESCAPE)
    await _wait(.25)

    var board := office.get_node("OfficeLayout/Stations/EvidenceBoard") as Area3D
    await _place(Vector3(-.78, .016, -1.95))
    await _aim(Vector3(-.78, 1.70, -3.15))
    await _interact(board)
    var cross := _button(office.station_panel, "CrossCaseRecords")
    _check(cross != null and cross.visible, "The physical wall keeps the original board and opens cross-case review")
    if not cross or not cross.visible:
        return
    cross.grab_focus()
    cross.pressed.emit()
    _check(hub.visible and _button(hub, "Records003").visible and passage.confirmed_links().is_empty(),
        "All three case groups appear without automatic threads")
    await _wait(.23)
    await _shot("04-evidence-board")
    _press_hub("Pin_repair_request")
    _press_hub("Records002")
    _press_hub("Pin_plate")
    _mark("04")
    _check(passage.confirmed_links().is_empty(), "An unrelated pair is rejected")
    _press_hub("Pin_carbon")
    _mark("R-04")
    _check(passage.confirmed_links().is_empty(), "A valid pair still requires the matching identifier")
    _mark("bd–17")
    _check(passage.confirmed_links() == ["workshop_copy"], "The board validates the workshop copy’s shared marking")
    await _shot("05-cross-case-comparison")
    _press_hub("Pin_relay")
    _press_hub("Records001")
    _press_hub("Pin_repair_request")
    _press_hub("Records003")
    _press_hub("Pin_platform_ticket")
    _mark("R-04")
    _check(passage.confirmed_links() == ["workshop_copy", "return_docket"], "A second cross-case thread uses the station docket and relay")
    var repeated := passage.propose_link(["CASE 003/platform_ticket", "CASE 002/relay"], "R-04")
    _check(repeated.ok and not repeated.new and office.profile.xp(office.investigation, flow.survey, station) == total,
        "Repeat links grant no additional XP and do not create duplicates")
    _press_hub("ReviewDeductions")
    _check(hub._show_findings, "Established threads and case deductions remain browsable")
    _press_hub("Hub_file")
    await _shot("06-passage-file")
    _tap(KEY_ESCAPE)
    await _wait(.23)
    _check(office.station_panel.visible and root.gui_get_focus_owner() == cross, "Closing the cross-case board restores the original wall and suspension focus")
    _button(office.station_panel, "LiftSurvey").pressed.emit()
    _button(flow.journal, "CareerRecords").pressed.emit()
    _check(hub.visible and _button(hub, "Hub_career").button_pressed, "Case ledger opens detective progression")
    await _wait(.23)
    await _shot("07-detective-progression")
    _tap(KEY_ESCAPE)
    await _wait(.18)
    _check(flow.journal.visible, "Closing progression restores the case ledger")
    _tap(KEY_ESCAPE)
    _tap(KEY_ESCAPE)
    await _wait(.25)
    await _place(Vector3(.25, .012, -1.00))
    await _aim(Vector3(-.94, 1.63, -3.145))
    await _shot("08-office-after-case-003")
    if rendered:
        await _benchmark("Completed detective office")


func _solve_display() -> void:
    var session := office.investigation
    session.collect_document("archive", "incident_report")
    session.collect_document("archive", "repair_request")
    session.collect_document("main_desk", "latch_photo")
    session.bookmark("display", 2)
    session.bookmark("corridor", 5)
    session.bookmark("repair", 7)
    session.bookmark("display", 14)
    for id: String in session.definition.witness.questions:
        if session.question_available(id):
            session.ask(id)
            session.record_testimony(id)
    for entry: Dictionary in session.definition.deductions.values():
        var clues: Array[String] = []
        clues.assign(entry.recipes[0])
        session.propose_deduction(clues, entry.relation)
    for id: String in session.definition.solution.questions:
        session.report_answers[id] = session.definition.solution.questions[id].correct
    session.report_timeline.assign(session.definition.solution.timeline)
    session.report_citations = ["corridor_trolley", "repair_bench", "display_damage", "witness_admission"]
    session.submit_report()
    _check(session.archived_result.get("score", 0) == 100, "CASE 001 casework is filed through the existing session")


func _use_atlas(target: Area3D) -> void:
    await _place(Vector3(.63, .015, -1.85))
    await _aim(OfficeProgress.ATLAS_CENTER)
    await _interact(target)
    await _wait(.25)


func _press_hub(id: String) -> void:
    var control := _button(office._casework, id)
    _check(control != null and control.is_visible_in_tree(), "Hub control %s is reachable" % id)
    if control:
        control.pressed.emit()


func _mark(copy: String) -> void:
    var mark := office._casework.find_child("SharedMark", true, false) as LineEdit
    mark.text = copy
    _press_hub("TieThread")


func _verify_hub_restore() -> void:
    var flow := office.fieldwork
    var passage := office.profile.passage_file
    _check(office.profile.discovered.size() == 4 and flow._completed_cases().size() == 3,
        "Fresh process restores the exact discoveries and all three reports")
    _check(passage.is_open() and passage.confirmed_links() == ["workshop_copy", "return_docket"],
        "Fresh process restores the Passage File and both threads")
    _check(office._office_progress.get_node("FiledDeparture").visible and office._office_progress.get_node("FieldBinders").visible
        and office.profile.xp(office.investigation, flow.survey, flow.station_case) == 525,
        "Fresh process restores office props and rank without rewarding XP again")
    _check(office.profile.save_notice.is_empty(), "The loaded profile has no recovery or write notice")


func _verify_migration(path: String) -> void:
    var flow := office.fieldwork
    for version in [1, 2, 3, 4]:
        var legacy_path := path + ".version%d" % version
        var snapshot := {"version": version, "revision": 1,
            "case_one": office.investigation.profile_state(), "survey": flow.survey.profile_state(),
            "discovered": ["office", "yellow", "utility"]}
        if version >= 2:
            snapshot.case_three = flow.station_case.profile_state()
        if version >= 3:
            snapshot.passage_links = office.profile.passage_file.confirmed_links()
        if version == 4:
            snapshot.field_collection = {"files": ["cleaning_round"], "sleeves": ["cleaning_round"]}
            snapshot.language = "zh_CN"
        var saved := FileAccess.open(legacy_path, FileAccess.WRITE)
        saved.store_string(JSON.stringify(snapshot))
        saved.close()
        var migrated := Profile.new(legacy_path)
        var one := InvestigationSession.new(office.case_definition)
        var survey := flow.Survey.new()
        var three := InvestigationSession.new(flow.LAST_DEPARTURE)
        migrated.restore(one, survey, three)
        _check(migrated.discovered.size() == 3 and migrated.passage_file.confirmed_links().size() == (2 if version >= 3 else 0)
            and migrated.completed_cases(one, survey, three).size() == (2 if version == 1 else 3)
            and migrated.field_collection.is_sleeved("cleaning_round") == (version == 4)
            and migrated.language == ("zh_CN" if version == 4 else "en") and migrated.audio_levels.is_empty()
            and migrated.xp(one, survey, three) == (360 if version == 1 else 525),
            "Version %d profile migrates with its original progress and settings" % version)
