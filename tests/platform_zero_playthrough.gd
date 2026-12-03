extends "res://tests/expedition_playthrough.gd"

const Station = preload("res://scripts/expedition/platform_zero.gd")
const SurveyCase = preload("res://scripts/expedition/survey_records.gd")
const PLATFORM_ID := "platform_0"

var station: Station


func _run() -> void:
    var profile_path := ""
    capture_path = "res://docs/screenshots/platform-zero-15"
    for option: String in OS.get_cmdline_user_args():
        if option.begins_with("--profile="):
            profile_path = option.trim_prefix("--profile=")
        if option.begins_with("--capture-path="):
            capture_path = option.trim_prefix("--capture-path=")
    root.set_meta("casework_profile_path", profile_path)
    rendered = DisplayServer.get_name() != "headless"
    Engine.max_fps = 60 if rendered else 0
    if rendered:
        root.set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
        root.size = Vector2i(960, 540)
        DirAccess.make_dir_recursive_absolute(capture_path)
    change_scene_to_file(OFFICE)
    await scene_changed
    await _wait(.35)
    office = current_scene as DetectiveOffice
    hero = office.player
    if "--verify-saved" in OS.get_cmdline_user_args():
        await _verify_restart()
    else:
        await _play_station()
    print("PLATFORM ZERO: %d passed, %d failed" % [checks - failures, failures])
    quit(int(failures > 0))


func _play_station() -> void:
    var flow := office.fieldwork
    var file := flow.station_case
    var survey := flow.survey
    _check(not flow._can_travel(PLATFORM_ID), "Platform 0 starts locked")
    flow._travel(PLATFORM_ID)
    _check(not flow.busy and flow.zone.is_empty(), "A direct request cannot bypass the CASE 002 gate")
    var old_survey := SurveyCase.new()
    old_survey.restore_profile({"observed": ["plate", "carbon", "desk", "relay"],
        "filed": ["plate", "carbon", "desk", "relay"], "deduction": true, "completed": true})
    _check(old_survey.completed and old_survey.deduction_confirmed and "matching drawer" not in old_survey.report_text(),
        "Legacy CASE 002 closure survives and its report reflects the original citations")
    for id: String in SurveyCase.YELLOW:
        survey.note(id)
    survey.file_return_notes()
    survey.note("relay")
    survey.file_return_notes()
    survey.compare("passage", ["plate", "carbon", "relay"])
    _check(not survey.deduction_confirmed and not survey.file_report(), "The missing drawer blocks deduction and report")
    survey.compare("passage", ["plate", "carbon", "desk", "relay"])
    _check(survey.deduction_confirmed and not flow._can_travel(PLATFORM_ID), "A complete deduction alone leaves the destination locked")
    survey.file_report()
    _check(flow._can_travel(PLATFORM_ID) and "matching drawer" in survey.report_text(),
        "Filing the four-citation report unlocks Platform 0")
    var lift := flow.hub_lift.trigger
    await _place(Vector3(.52, .02, 4.08))
    await _aim(lift.global_position)
    await _interact(lift)
    var platform_button := _button(flow._menu, "Destination_platform_0")
    _check(flow._menu.visible and platform_button and not platform_button.disabled, "The existing lift offers Platform 0")
    platform_button.grab_focus()
    _tap(KEY_ENTER)
    await _wait(1.12)
    station = flow.landing as Station
    _check(station != null and hero.is_on_floor() and office.profile.discovered.has(PLATFORM_ID),
        "The same detective arrives grounded in the ticket hall")
    if not station:
        return
    _check(file.evidence_ids().is_empty(), "Arrival collects no evidence")
    _check(not file.collect_field_evidence("yellow", "timetable") and not file.collect_field_evidence(PLATFORM_ID, "luggage_record"),
        "The session validates the actual destination and cabinet prerequisite")
    await _look_at_station(Vector3(-.6, 1.87, .5))
    await _shot("01-ticket-hall")
    await _benchmark("Platform 0 ticket hall")
    await _walk(Vector3(-4.09, 0, 3.58))
    await _record("station_map")
    await _walk(Vector3(-3.51, 0, 1.72))
    await _record("timetable", "04-evidence-inspection")
    await _walk(Vector3(0, 0, 1.73))
    await _walk(Vector3(0, 0, -1.66))
    await _record("stopped_clock")
    await _walk(Vector3(1.02, 0, -2.03))
    await _look_at_station(Vector3(8.25, 1.38, -4.40))
    await _shot("02-platform")
    await _benchmark("Platform 0 trackside")
    await _perspective(true)
    await _walk(Vector3(3.70, 0, -1.66))
    await _perspective(false)
    await _record("platform_ticket")
    await _walk(Vector3(3.70, 0, -4.1))
    await _look_at_station(Vector3(3.70, 1.65, -8))
    _key(KEY_W, true)
    await _wait(1.13)
    _key(KEY_W, false)
    _check(hero.is_on_floor() and station.to_local(hero.global_position).z > -4.98, "The platform lip blocks travel onto the rails")
    await _walk(Vector3(3.70, 0, -1.66))
    await _walk(Vector3(8.91, 0, -1.66))
    await _walk(Vector3(8.92, 0, 1.58))
    await _look_at_station(Vector3(11.3, 1.45, 3.53))
    await _shot("03-signal-room")
    await _benchmark("Platform 0 signal room")
    await _walk(Vector3(11.0, 0, 1.9))
    await _aim(station.targets.luggage_record.global_position)
    await _interact(station.targets.luggage_record)
    _check(not flow._inspection.visible and not file.has_evidence("luggage_record"), "The dispatch cabinet starts locked")
    await _walk(Vector3(9.38, 0, 2.10))
    await _record("signal_register")
    await _walk(Vector3(11.0, 0, 1.9))
    await _record("luggage_record")
    _check(file.evidence_ids().size() == 6 and station._cabinet_door.rotation.y < -1, "All six records are filed and the cabinet opened")
    await _aim(station.targets.luggage_record.global_position)
    await _interact(station.targets.luggage_record)
    _check(_button(flow._inspection, "FileStationEvidence").disabled, "A second cabinet inspection cannot award evidence XP again")
    _tap(KEY_ESCAPE)
    await _wait(.16)
    await _return_from_station()
    if not flow.zone.is_empty():
        return
    await _open_log()
    var journal := flow.journal
    if not journal.visible:
        return
    _button(journal, "LedgerCase003").pressed.emit()
    _check(root.get_visible_rect().encloses(journal.get_global_rect()) and not file.can_submit_report(),
        "The case ledger fits and requires deductions before a report")
    await _shot("05-case-ledger")
    _button(journal, "ComparePlatformRecords").pressed.emit()
    _choose_connection("conflicts", ["timetable", "signal_register"])
    _check(file.deduction_ids().is_empty() and not journal._feedback.text.is_empty(), "Missing corroboration is rejected with a hint")
    _choose_connection("matches", ["timetable", "stopped_clock", "signal_register"])
    _check(file.deduction_ids().is_empty(), "Valid records still require the correct relationship")
    _choose_connection("conflicts", ["timetable", "stopped_clock", "signal_register"])
    await _shot("06-deduction")
    _choose_connection("omits", ["station_map", "platform_ticket", "stopped_clock"])
    _choose_connection("matches", ["platform_ticket", "luggage_record"])
    _check(file.deduction_ids().size() == 3 and file.can_submit_report(), "The three accepted combinations enable the report")
    _button(journal, "FilePlatformReport").pressed.emit()
    _check(file.archived_result.get("score", 0) == 100 and file.report_citations.size() == 6
        and "passenger’s fate remains open" in file.archived_result.summary,
        "The archived report cites the accepted source sets and leaves the passenger’s fate open")
    var incomplete_archive := file.profile_state().duplicate(true)
    incomplete_archive.closed.citations = []
    incomplete_archive.latest.citations = []
    var reopened := InvestigationSession.new(file.definition)
    reopened.restore_profile(incomplete_archive)
    _check(reopened.archived_result.is_empty(), "Restoration rejects a report stripped of its accepted citations")
    _check(office.profile.xp(office.investigation, survey, file) == 340 and journal._career.text.contains("Senior Detective"),
        "CASE 003 awards discovery, deduction and completion XP and updates rank")
    file.submit_report()
    _check(office.profile.xp(office.investigation, survey, file) == 340, "Repeating the report adds no XP")
    await _shot("07-completed-report")
    _tap(KEY_ESCAPE)
    await _wait(.18)
    _tap(KEY_ESCAPE)
    await _wait(.44)
    await _revisit_station()


func _verify_restart() -> void:
    var flow := office.fieldwork
    var file := flow.station_case
    _check(hero.is_on_floor() and flow.zone.is_empty(), "Restart restores the office hub")
    _check(flow.survey.completed and "matching drawer" in flow.survey.report_text(), "Restart preserves the four-citation CASE 002 report")
    _check(file.evidence_ids().size() == 6 and file.deduction_ids().size() == 3 and file.archived_result.get("score", 0) == 100,
        "Restart restores CASE 003’s filed records, three deductions and accepted report")
    _check(office.profile.xp(office.investigation, flow.survey, file) == 340, "Restart preserves exact XP")
    await _revisit_station()


func _revisit_station() -> void:
    var flow := office.fieldwork
    flow._travel(PLATFORM_ID)
    await _wait(1.12)
    station = flow.landing as Station
    _check(station != null and station._cabinet_door.rotation.y < -1 and flow.station_case.evidence_ids().size() == 6,
        "Revisiting preserves the open cabinet and discovered evidence")
    _check(Destinations.status(PLATFORM_ID, office.profile.discovered, flow.survey.filed, flow._completed_cases())
        == Destinations.Status.COMPLETED, "The completed destination remains reachable")
    flow._travel(Destinations.HUB)
    await _wait(1.12)
    _check(flow.zone.is_empty() and hero.controls_enabled, "A return trip restores movement in the office")


func _return_from_station() -> void:
    for point: Vector3 in [Vector3(8.91,0,1.42), Vector3(8.91,0,-1.65), Vector3(4.5,0,-1.65),
            Vector3(0,0,-1.65), Vector3(0,0,1.73), Vector3(0,0,5.82)]:
        await _walk(point)
    await _aim(station.lift.trigger.global_position)
    await _interact(station.lift.trigger)
    await _wait(1.12)
    _check(office.fieldwork.zone.is_empty() and hero.is_on_floor(), "The station’s physical lift returns to the grounded office")
    await _aim(Vector3(0,1.75,.15))
    await _shot("08-office-return")


func _record(id: String, capture := "") -> void:
    var flow := office.fieldwork
    var target := station.targets[id]
    await _aim(target.global_position)
    await _interact(target)
    _check(flow._inspection.visible and not flow.station_case.has_evidence(id), "Physical inspection reveals %s before filing" % id)
    if not flow._inspection.visible:
        return
    if not capture.is_empty():
        await _shot(capture)
    _tap(KEY_ENTER)
    await _wait(.16)
    _check(flow.station_case.has_evidence(id) and not flow._inspection.visible, "Filing registers %s in CASE 003" % id)


func _choose_connection(relationship: String, sources: Array[String]) -> void:
    var journal := office.fieldwork.journal
    var relation := journal.find_child("PlatformRelation", true, false) as OptionButton
    for index in relation.item_count:
        if relation.get_item_metadata(index) == relationship:
            relation.select(index)
            relation.item_selected.emit(index)
    for id: String in office.fieldwork.station_case.evidence_ids():
        _button(journal, "CitePlatform_" + id).button_pressed = sources.has(id)
    _button(journal, "CheckPlatformDeduction").pressed.emit()


func _walk(point: Vector3) -> void:
    _check(await _drive(station.to_global(point), false), "Walks to station position %s" % point)


func _look_at_station(point: Vector3) -> void:
    await _aim(station.to_global(point))
