extends "res://tests/office_hub_playthrough.gd"

const I18n = preload("res://ui/game_locale.gd")
const RELEASE_GALLERY := "res://docs/screenshots/final-release-18"


func _run() -> void:
    var path := ""
    for option: String in OS.get_cmdline_user_args():
        if option.begins_with("--profile="):
            path = option.trim_prefix("--profile=")
    root.set_meta("casework_profile_path", path)
    rendered = DisplayServer.get_name() != "headless"
    Engine.max_fps = 60 if rendered else 0
    capture_path = RELEASE_GALLERY
    if rendered:
        root.size = Vector2i(960, 540)
        DirAccess.make_dir_recursive_absolute(capture_path)
    var start := Time.get_ticks_msec()
    change_scene_to_file(OFFICE)
    await scene_changed
    office = current_scene as DetectiveOffice
    hero = office.player
    print("OFFICE LOAD | ms=", Time.get_ticks_msec() - start, " | bytes=", OS.get_static_memory_usage())
    await _wait(.24)
    if "--verify-saved" in OS.get_cmdline_user_args():
        _check(TranslationServer.get_locale() == "zh_CN" and office.profile.language == "zh_CN", "Fresh process restores Chinese")
        _check(is_equal_approx(office._audio.get_level("Master"), .37) and is_equal_approx(office._audio.get_level("Music"), .26),
            "Fresh process restores audio preferences")
        _check(office.profile.completed_cases(office.investigation, office.fieldwork.survey, office.fieldwork.station_case).size() == 3,
            "Fresh process restores accepted reports")
        _check(office.profile.passage_file.confirmed_links().size() == 2, "Fresh process restores both cross-case threads")
        _check(office.profile.field_collection.is_sleeved("cleaning_round"), "Fresh process restores the sleeved collection")
        _check(office.profile.xp(office.investigation, office.fieldwork.survey, office.fieldwork.station_case) == 525,
            "Fresh process restores exact case XP")
    else:
        await _localization()
        await _survey_release()
    I18n.select("en")
    await _wait(.15)
    office.queue_free()
    await process_frame
    await process_frame
    print("RELEASE: %d passed, %d failed" % [checks - failures, failures])
    quit(int(failures > 0))


func _localization() -> void:
    _check(TranslationServer.get_locale() == "en", "A fresh profile defaults to English")
    office._pause_exploration()
    var selector := office._settings.find_children("*", "OptionButton", true, false).front() as OptionButton
    var master := office._settings.find_child("VolumeMaster", true, false) as HSlider
    var music := office._settings.find_child("VolumeMusic", true, false) as HSlider
    master.value = .37
    music.value = .26
    await _wait(.32)
    selector.select(1)
    selector.item_selected.emit(1)
    await _wait(.17)
    _check(TranslationServer.get_locale() == "zh_CN" and I18n.CHINESE_FONT.resource_path.ends_with("NotoSansSC.ttf"),
        "Chinese uses the shipped font")
    _check(I18n.chinese_font().has_char("侦".unicode_at(0)) and I18n.chinese_font().has_char("簿".unicode_at(0)),
        "The shipped font contains investigator and register glyphs")
    _check("当前目标" in office._case_hud.objective_text() and "阅读" in office._case_hud.objective_text(),
        "The live objective and its instruction update into Chinese")
    _check(office._amenities._rank.text.begins_with("侦探履历\n"), "The physical service record uses Chinese")
    _check(I18n.has_han(office.case_definition.evidence_text("repair_request", "description")),
        "CASE 001 evidence uses the keyed Chinese record")
    _check("MF-217" in office.fieldwork.station_case.definition.evidence_text("luggage_record", "record"),
        "The Chinese station record preserves the counterfoil")
    _fit(office._settings, "Chinese settings")
    await _shot("01-zh-settings")
    _button(office._settings, "ControlsCredits").pressed.emit()
    _fit(office._reader, "Chinese controls and credits")
    office._close_reader()
    office._open_station("main_desk")
    await _wait(.26)
    _fit(office.station_panel._surface, "Chinese CASE 001 folder")
    await _shot("02-zh-case-folder")
    office._close_station()
    office._open_station("archive")
    await _wait(.22)
    _fit(office.station_panel._surface, "Chinese workshop archive")
    office._close_station()
    office._open_station("cctv")
    await _wait(.22)
    _fit(office.station_panel._surface, "Chinese surveillance illustrations")
    office._close_station()
    for book: ArchiveBook in office._archive_books.values():
        var foil := book._front_print.material_override as StandardMaterial3D
        _check("/zh_CN/" in foil.albedo_texture.resource_path, "Chinese binding is loaded for " + book.edition)
    office._pause_exploration()
    selector.select(0)
    selector.item_selected.emit(0)
    _check(TranslationServer.get_locale() == "en" and office._case_hud.objective_text().begins_with("Current objective: "),
        "English objective restores within the same running game")
    _check(is_equal_approx(office._audio.get_level("Master"), .37), "Language switching retains audio preferences")
    office._resume_exploration()
    _solve_display()
    office._open_station("main_desk")
    await _wait(.23)
    _fit(office.station_panel._surface, "English CASE 001 folder")
    await _shot("03-en-case-folder")
    office._close_station()
    office._set_language(1)
    office._open_station("main_desk")
    office.station_panel._show_result()
    await _wait(.24)
    _check(I18n.has_han(office.station_panel._title.text), "The returned report heading uses Chinese")
    _fit(office.station_panel._surface, "Chinese returned report")
    await _shot("22-zh-filed-report")
    office._close_station()


func _survey_release() -> void:
    var flow := office.fieldwork
    await _photo("04-office", Vector3(.18,.02,2.21), Vector3(-1.92,1.31,-2.9), true)
    await _photo("05-private-archive", Vector3(6.37,.02,1.66), Vector3(7.25,1.5,5.0), true)
    await _photo("06-archive-passage", Vector3(3.35,.02,.81), Vector3(6.54,1.38,3.05))
    await _photo("07-foyer-lift", Vector3(-.88,.02,3.76), Vector3(1.22,1.35,4.34), true)
    await _perspective(true)
    await _photo("08-office-third-person", Vector3(-.49,.02,2.1), Vector3(-2.7,1.18,-1.74))
    await _perspective(false)
    await _arrival("yellow")
    var level := flow.landing as Level
    var cell := level.center(Vector2i(3,9))
    await _photo("09-yellow-halls", level.to_global(cell + Vector3(.9,.02,.7)), level.to_global(cell + Vector3(-1.7,1.3,-2.2)), true)
    var landing_cell := level.center(level.start_cell)
    await _photo("10-yellow-return", level.to_global(landing_cell + Vector3(-.3,.02,-.2)), level.lift.trigger.global_position)
    _check("黄厅" in flow._field_title.text and I18n.has_han(flow._field_objective.text), "Yellow Halls HUD is Chinese")
    office.profile.field_collection.file_record("cleaning_round", "yellow")
    for id: String in flow.survey.YELLOW:
        flow.survey.note(id)
    flow.survey.file_return_notes()
    await _arrival("office")
    await _arrival("utility")
    level = flow.landing as Level
    cell = level.center(Vector2i(4,1))
    await _photo("11-maintenance-relay", level.to_global(cell + Vector3(-1.15,.02,1.45)), level.to_global(cell + Vector3(.2,1.4,-1.9)), true)
    cell = level.center(Vector2i(3,5))
    await _photo("12-maintenance-conduit", level.to_global(cell), level.to_global(cell + Vector3(.10,1.64,-2.4)))
    flow.survey.note("relay")
    flow.survey.file_return_notes()
    flow.survey.compare("passage", ["plate", "carbon", "desk", "relay"])
    flow.survey.file_report()
    _check("返程电路" in flow.survey.report_text(), "CASE 002 reports are authored in Chinese")
    await _arrival("office")
    await _arrival("platform_0")
    var station := flow.landing
    await _photo("13-marrow-fen-ticket-hall", station.to_global(Vector3(-.4,.02,5.37)), station.to_global(Vector3(-2.85,1.77,.28)), true)
    await _photo("14-platform-threshold", station.to_global(Vector3(0,.02,1.72)), station.to_global(Vector3(.01,1.5,-2.4)))
    await _photo("15-platform-zero", station.to_global(Vector3(-1.65,.02,-1.96)), station.to_global(Vector3(8.25,1.32,-2.45)), true)
    await _photo("16-signal-room", station.to_global(Vector3(8.96,.02,1.53)), station.to_global(Vector3(11.3,1.45,3.53)), true)
    flow._inspect_station_record("timetable")
    await _wait(.20)
    _fit(flow._inspection, "Chinese station record")
    await _shot("17-zh-station-record")
    flow._file_station_evidence()
    for evidence_id: String in ["station_map", "stopped_clock", "platform_ticket", "signal_register", "luggage_record"]:
        flow.station_case.collect_field_evidence("platform_0", evidence_id)
    flow.station_case.propose_deduction(["timetable", "stopped_clock", "signal_register"], "conflicts")
    flow.station_case.propose_deduction(["station_map", "platform_ticket", "stopped_clock"], "omits")
    flow.station_case.propose_deduction(["platform_ticket", "luggage_record"], "matches")
    flow.station_case.submit_report()
    await _arrival("office")
    var collection := office.profile.field_collection
    collection.sleeve("cleaning_round")
    var passage := office.profile.passage_file
    _check(passage.propose_link(["CASE 001/repair_request", "CASE 002/carbon"], "BD-17").new,
        "Chinese play keeps the original BD-17 cross-case identifier")
    _check(passage.propose_link(["CASE 002/relay", "CASE 003/platform_ticket"], "R-04").new,
        "Chinese play keeps the original R-04 cross-case identifier")
    _check(office.profile.xp(office.investigation, flow.survey, flow.station_case) == 525,
        "All three accepted reports keep the existing XP total")
    office._save_profile()
    office._open_casework("atlas")
    await _wait(.22)
    _fit(office._casework._book, "Chinese Passage Atlas")
    await _shot("18-zh-atlas")
    var hub := office._casework
    hub._open_pair(["CASE 001/repair_request", "CASE 002/carbon"])
    await _wait(.10)
    _fit(hub._book, "Chinese cross-case comparison")
    await _shot("19-zh-evidence-wall")
    hub._page("file")
    await _wait(.10)
    _fit(hub._book, "Chinese Passage File")
    await _shot("20-zh-passage-file")
    hub._page("career")
    await _wait(.10)
    _fit(hub._book, "Chinese detective progression")
    await _shot("21-zh-progression")
    office._close_casework()
    print("WARM OFFICE | bytes=", OS.get_static_memory_usage())
    await _arrival("platform_0")
    await _arrival("office")
    print("AFTER REVISIT | bytes=", OS.get_static_memory_usage())


func _arrival(id: String) -> void:
    var before := Time.get_ticks_msec()
    office.fieldwork._travel(id)
    await _wait(1.07)
    _check(office.fieldwork.zone == ("" if id == "office" else id), "Travel reaches " + id)
    print("TRAVEL ", id, " | elapsed ms=", Time.get_ticks_msec() - before, " | bytes=", OS.get_static_memory_usage())


func _photo(id: String, at: Vector3, toward: Vector3, benchmark := false) -> void:
    if not rendered:
        return
    await _place(at)
    await _aim(toward)
    await _shot(id)
    if benchmark:
        await _benchmark(id)


func _fit(control: Control, description: String) -> void:
    _check(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()),
        description + " fits the viewport")


func _shot(name: String) -> void:
    if not rendered:
        return
    await process_frame
    await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    _check(frame != null and frame.save_png(capture_path.path_join(name + ".png")) == OK, "Captured " + name)
