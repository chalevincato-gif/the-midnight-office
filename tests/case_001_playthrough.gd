extends SceneTree

const SCENE := "res://scenes/game/DetectiveOffice.tscn"
const OUTPUT := "res://docs/screenshots/phase3"
const PHONE_OUTPUT := "res://docs/screenshots/telephone-pass-07"
const FLOW_OUTPUT := "res://docs/screenshots/investigation-flow-08"
const CaseHud = preload("res://ui/case_objective_hud.gd")
const APPROACHES := {
    "main_desk": Vector3(-1.93, 0.01, -1.78),
    "archive": Vector3(7.83, 0.01, 1.66),
    "cctv": Vector3(1.025, 0.01, -1.65),
    "telephone": Vector3(-2.03, 0.01, -0.85),
    "evidence_board": Vector3(-0.78, 0.01, -1.96),
}
const AIMS := {
    "main_desk": Vector3(-3.446, 0.87, -1.248),
    "archive": Vector3(8.554, 1.018, 1.983),
    "telephone": Vector3(-3.34, 1.00, -0.855),
    "evidence_board": Vector3(-0.78, 1.70, -3.15),
}

var office: DetectiveOffice
var failures: int = 0
var _capture: bool
var _capture_flow: bool


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var profile_path := ""
    for option: String in OS.get_cmdline_user_args():
        if option.begins_with("--profile="):
            profile_path = option.trim_prefix("--profile=")
    root.set_meta("casework_profile_path", profile_path)
    _capture = "--capture" in OS.get_cmdline_user_args()
    _capture_flow = "--flow-capture" in OS.get_cmdline_user_args()
    change_scene_to_file(SCENE)
    await scene_changed
    office = current_scene as DetectiveOffice
    await process_frame
    if "--phone-capture" in OS.get_cmdline_user_args():
        root.set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
        await _capture_phone()
        office.queue_free()
        await process_frame
        quit(int(failures != 0))
        return
    var session := office.investigation
    if "--verify-saved" in OS.get_cmdline_user_args():
        _check(session.evidence_ids().size() == 8 and session.deduction_ids().size() == 3,
            "Restart restores all CASE 001 clues and deductions")
        _check(session.latest_result.get("score") == 83 and session.archived_result.get("score") == 100,
            "Restart preserves the latest revision and the accepted report")
        _check(office.profile.xp(session, office.fieldwork.survey) == 185 and office._case_hud.stage == CaseHud.Stage.CLOSED,
            "Restart keeps CASE 001 closed and preserves its one-time XP")
        office.queue_free()
        await process_frame
        quit(int(failures != 0))
        return
    if _capture_flow:
        root.set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
    _check(office._motion._moving.has_all(["main_desk", "archive", "telephone"]) and office._live._glass.size() == 3,
        "Folder, drawer and receiver retain their moving meshes and all three CRTs are bound")
    await _shot("01-office")
    _stage(CaseHud.Stage.BRIEFING, "A new case points to the original briefing")
    await _flow_shot("01-initial-objective")

    await _open("archive")
    _press("Document_incident_report")
    _press("Collect_incident_report")
    _check(session.has_evidence("incident_report"), "Archive evidence can be filed before opening the desk folder")
    await _open("cctv")
    _press("Excerpt_14")
    _press("Bookmark")
    _check(session.has_evidence("display_damage") and office._case_hud._evidence.text.begins_with("2/8"),
        "A CCTV clue can be filed before the briefing and updates the HUD count")
    _stage(CaseHud.Stage.BRIEFING, "Early leads leave the unopened briefing as the current objective")

    await _open("telephone")
    _key(KEY_LEFT)
    _check(office._interview._question.disabled, "Confrontation remains locked with only one CCTV clue")
    _key(KEY_RIGHT)
    _key(KEY_E)
    _check(session.evidence_ids().size() == 2, "Vale's initial account is available early and leaves evidence unchanged")

    await _open("main_desk")
    _stage(CaseHud.Stage.RECORDS, "Opening the folder moves the objective to records")
    var focus := root.gui_get_focus_owner()
    _check(focus != null and focus.name == &"Document_latch_photo", "Station keyboard focus lands on the loose print")
    await _shot("02-case-file")
    _check(office._motion._moving["main_desk"].rotation.z > 0.7, "Opening the case raises the original folder cover")
    _press("Document_latch_photo")
    _check(not session.has_evidence("latch_photo") and _control("DocumentFrame") != null, "Inspect photograph before filing")
    var photo := _control("DocumentFrame")
    photo.change_zoom(0.35)
    photo.mark_detail()
    _check(photo.detail_visible and not session.has_evidence("latch_photo"), "Photo observation precedes filing")
    await _shot("03-photograph")
    await _check_station_rect("Lifted photograph")
    _press("Collect_latch_photo")
    await _open("archive")
    _stage(CaseHud.Stage.RECORDS, "Revisiting the archive keeps guidance on the missing repair request")
    _press("Document_repair_request")
    _press("Collect_repair_request")
    _press("CompareRecords")
    _check(_control("Collect_incident_report") != null and _control("Collect_repair_request") != null, "Archive comparison keeps both original records visible")
    await _shot("04-archive")
    _check(office._motion._moving["archive"].position.x < 8.45, "Records drawer slides out of the cabinet")
    _check(session.evidence_ids().size() == 4 and _progress().begins_with("4/8"), "Archive and desk share evidence progress")
    _stage(CaseHud.Stage.SURVEILLANCE, "Filing the last document advances to surveillance")

    await _open("cctv", "02-surveillance-objective")
    _check("CAM 01" in (_control("Timecode") as Label).text, "Aiming at the left monitor selects its feed")
    var slider := _control("CaseTimeline") as HSlider
    var screen := _control("CameraFrame") as TextureRect
    var neutral := screen.texture
    _press("Excerpt_2")
    _check(slider.value == 2 and screen.texture != neutral and "20:52" in (_control("Timecode") as Label).text,
        "Display event changes frame, timecode, and position")
    _check(not session.has_evidence("display_access"), "Viewing an excerpt leaves it unfiled")
    _press("Bookmark")
    await _shot("05-cctv")
    slider.value = 9
    _check(screen.texture == null and (_control("Bookmark") as Button).disabled, "Scrubbing into a gap clears the frame and bookmark")
    _press("Excerpt_14")
    _check((_control("Bookmark") as Button).disabled, "Returning to the early CCTV clue preserves its filed state")
    _press("Feed_corridor")
    _press("Excerpt_5")
    _press("Bookmark")
    _stage(CaseHud.Stage.SURVEILLANCE, "Partial surveillance keeps the current objective")
    _press("Feed_repair")
    _press("Excerpt_7")
    _press("Bookmark")
    _stage(CaseHud.Stage.INTERVIEW, "Filing the last CCTV observation points to Vale")
    _press("Playback")
    await create_timer(1.2).timeout
    _check(slider.value > 7 and session.evidence_ids().size() == 7, "Playback advances the case clock without filing clues")

    await _open("telephone", "03-interview-objective")
    _key(KEY_LEFT)
    _check(not office._interview._question.disabled, "Surveillance bookmarks unlock the follow-up")
    _key(KEY_E)
    _check(not session.has_evidence("witness_admission"), "Explicit testimony confirmation is required")
    _stage(CaseHud.Stage.INTERVIEW, "Asking Vale leaves the interview objective active until filing")
    await create_timer(1.55).timeout
    await _shot("06-telephone")
    _check(office._handset.is_holding() and office._audio._line.playing,
        "The receiver lifts and a connected call carries line noise")
    _finish_answer()
    _key(KEY_B)
    _stage(CaseHud.Stage.DEDUCTIONS, "Filing the admission points to the evidence wall")
    _check(session.deduction_ids().is_empty(), "Filing the last clue awards no deductions")
    _key(KEY_E)
    _finish_answer()
    _check(office._interview._file.disabled and _progress().begins_with("8/8"), "Replayed admission stays filed")

    await _open("evidence_board")
    _check(not office._audio._line.playing, "Leaving the telephone stops line noise")
    _press("EvidenceFile")
    _press("Filed_display_damage")
    _press("EvidenceFile")
    await process_frame
    await process_frame
    var card := _control("Clue_corridor_trolley") as Button
    _click(card.get_global_transform_with_canvas() * (card.size * 0.5))
    _check(card.button_pressed, "Pinned material can be selected directly with the mouse")
    _set_clues(["corridor_trolley", "repair_bench"])
    _select("RelationChoice", "contradicts")
    _press("TestDeduction")
    _check(session.deduction_ids().is_empty() and "Reconsider" in (_control("DeductionFeedback") as Label).text,
        "Wrong connection provides feedback and keeps the board usable")
    _select("RelationChoice", "sequence")
    _press("TestDeduction")
    _stage(CaseHud.Stage.DEDUCTIONS, "Partial deductions leave the evidence wall objective active")
    _set_clues(["incident_report", "latch_photo", "display_access"])
    _select("RelationChoice", "contradicts")
    _press("TestDeduction")
    _set_clues(["display_damage", "witness_admission"])
    _select("RelationChoice", "corroborates")
    _press("TestDeduction")
    _check(session.deduction_ids().size() == 3 and _progress().ends_with("3/3 deductions"), "Three authored deductions confirmed")
    _check(session.deduction_clues("forced_entry_unsupported").size() == 3, "Established thread retains its submitted clue IDs")
    _stage(CaseHud.Stage.REPORT, "All three deductions advance to the final report")
    await _shot("07-evidence-wall")

    await _open("main_desk", "04-report-objective")
    _stage(CaseHud.Stage.REPORT, "Reopening the case folder leaves the report objective active")
    _press("WriteReport")
    _fill_report("outsider")
    _select("Timeline_1", "access")
    _check((_control("SubmitReport") as Button).disabled, "Report rejects duplicate sequence entries")
    _select("Timeline_1", "trolley")
    _press("SubmitReport")
    _check(session.latest_result.score == 83 and not session.latest_result.questions[1].correct, "Incorrect suspect receives actionable result")
    _check(office._case_hud.stage == CaseHud.Stage.REPORT and "revise" in office._case_hud._objective.text,
        "A returned report points to revision")
    _press("ReviseReport")
    _select("Answer_person", "caretaker")
    _press("SubmitReport")
    _check(session.latest_result.score == 100, "Revised report solves the case")
    _check(office.profile.xp(session, office.fieldwork.survey) == 185, "Eight discoveries, three deductions and one closure award CASE 001 XP")
    _stage(CaseHud.Stage.CLOSED, "A solved report completes the investigation objective")
    await _shot("08-final-report")
    await _check_station_rect("Final report")
    await _open("main_desk")
    _press("LastResult")
    _check(session.latest_result.score == 100 and _control("ReviseReport") != null, "Desk can reopen latest result")
    await _open("archive")
    _press("EvidenceFile")
    _press("Filed_repair_request")
    _check(_progress().begins_with("8/8"), "Case remains reviewable after submission")
    _press("ExitStation")
    _check(office.player.controls_enabled and not office.station_panel.visible, "Exit button restores movement")
    _stage(CaseHud.Stage.CLOSED, "Returning to the archive after submission keeps the case complete")
    session.submit_report()
    session.report_answers["person"] = "outsider"
    session.submit_report()
    _check(session.latest_result.score == 83 and session.archived_result.score == 100
        and office.profile.xp(session, office.fieldwork.survey) == 185,
        "Further revisions preserve the accepted report and award no additional XP")
    await _open("archive")
    _press("LiftSurvey")
    var ledger := office.fieldwork.journal
    var closed_case := ledger.find_child("LedgerCase001", true, false) as Button
    _check(ledger.visible and closed_case != null and closed_case.text.ends_with("Closed"),
        "The ledger lists completed CASE 001")
    if closed_case:
        closed_case.pressed.emit()
        var filed_page := ledger._sheet.get_children().any(
            func(entry: Node) -> bool: return entry is Label and entry.text == "Filed report  /  100 of 100")
        _check(filed_page, "The ledger shows the accepted CASE 001 report after a weaker revision")
    office.fieldwork.close_log()
    _press("ExitStation")
    if "--benchmark" in OS.get_cmdline_user_args() and failures == 0:
        await _benchmark()
    print("CASE UI failures=%d" % failures)
    office.queue_free()
    await process_frame
    quit(int(failures > 0))


func _fill_report(suspect: String) -> void:
    _select("Answer_outcome", "relocated")
    _select("Answer_person", suspect)
    _select("Answer_method", "staged")
    var sequence := ["access", "trolley", "bench", "damage"]
    for slot: int in sequence.size():
        _select("Timeline_%d" % slot, sequence[slot])
    for id: String in ["corridor_trolley", "repair_bench", "display_damage", "witness_admission"]:
        (_control("Citation_" + id) as CheckBox).button_pressed = true


func _set_clues(ids: Array[String]) -> void:
    for id: String in office.investigation.evidence_ids():
        (_control("Clue_" + id) as Button).button_pressed = ids.has(id)


func _open(id: String, objective_capture: String = "") -> void:
    if office._handset.active:
        _key(KEY_ESCAPE)
        await office._handset.released
    if office.station_panel.visible:
        office._close_station()
    office.player.position = APPROACHES[id]
    await physics_frame
    await physics_frame
    var aim: Vector3 = office._live._glass[0].global_position if id == "cctv" else AIMS[id]
    office.camera.look_at(aim)
    if not objective_capture.is_empty():
        await _flow_shot(objective_capture)
    if id == "telephone" and "--phone-capture" in OS.get_cmdline_user_args():
        office.player.look_pitch = office.camera.global_rotation.x
        await create_timer(.70).timeout
    _key(KEY_E)
    await physics_frame
    await physics_frame
    await process_frame
    await process_frame
    _check(office.active_station == id, "%s opens with the world interaction ray (got '%s')" % [id, office.active_station])
    if office.active_station != id:
        quit(1)
        return
    if id == "telephone":
        await create_timer(.97).timeout
        _check(office._interview._connected and office._handset.is_holding() and not office.station_panel.visible,
            "The world receiver is held during the subtitle interview")
        return
    await _check_station_rect(id)
    await create_timer(0.28).timeout


func _check_station_rect(label: String) -> void:
    await process_frame
    await process_frame
    var card := _control("StationCard")
    _check(card != null, "Station card is present")
    if card:
        var rect := card.get_global_rect()
        var viewport := Rect2(Vector2.ZERO, root.get_visible_rect().size)
        _check(viewport.encloses(rect), "%s panel fits the viewport %s" % [label, rect])


func _key(code: Key) -> void:
    for pressed: bool in [true, false]:
        var input := InputEventKey.new()
        input.keycode = code
        input.pressed = pressed
        Input.parse_input_event(input)
        Input.flush_buffered_events()


func _finish_answer() -> void:
    for beat in 10:
        if not office._interview.speaking:
            break
        _key(KEY_SPACE)


func _capture_phone() -> void:
    var session := office.investigation
    var receiver: Node3D = office._motion._moving["telephone"]
    var cradle := receiver.transform
    var resting_parent := receiver.get_parent()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PHONE_OUTPUT))
    await _open("telephone")
    _check(office._interview._subtitle.text == "Workshop. Rowan Vale speaking." and office._audio._line.playing,
        "The connection introduces Vale and starts the line ambience")
    await _phone_shot("01-held-receiver")
    _key(KEY_RIGHT)
    _check(office._interview._question.disabled, "Deferred repair question needs the archive request")
    _key(KEY_RIGHT)
    _check(office._interview._question.disabled, "Trolley question needs both surveillance clues")
    _key(KEY_RIGHT)
    _check(office._interview._question.disabled, "Confrontation is locked before the CASE 001 clues are filed")
    _key(KEY_E)
    _check(not office._interview.speaking, "A locked question cannot be asked")
    session.collect_document("archive", "repair_request")
    session.bookmark("corridor", 5)
    session.bookmark("repair", 7)
    session.bookmark("display", 14)
    _key(KEY_LEFT)
    _check(not office._interview._question.disabled, "The existing CCTV evidence unlocks the trolley question")
    _key(KEY_LEFT)
    _check(not office._interview._question.disabled, "The filed request unlocks the repair question")
    _key(KEY_LEFT)
    _key(KEY_E)
    await create_timer(1.24).timeout
    _check(office._interview._subtitle.text == "I found the display empty.", "Vale's original answer appears as a timed subtitle")
    await _phone_shot("02-vale-interview")
    await create_timer(4.8).timeout
    _finish_answer()
    _key(KEY_LEFT)
    _check(not office._interview._question.disabled, "The original prerequisites unlock the confrontation")
    _key(KEY_E)
    _key(KEY_B)
    _check(not session.has_evidence("witness_admission"), "The admission cannot be filed before the player hears it")
    await create_timer(2.25).timeout
    _finish_answer()
    _check(office._interview._file.visible and not session.has_evidence("witness_admission"), "Listening makes the admission available to file")
    _key(KEY_B)
    _check(session.has_evidence("witness_admission") and session.deduction_ids().is_empty(), "B files the existing admission without awarding deductions")
    await create_timer(.9).timeout
    _key(KEY_ESCAPE)
    await office._handset.released
    _check(receiver.get_parent() == resting_parent and receiver.transform.is_equal_approx(cradle),
        "Escape returns the same receiver to the original cradle")
    _check(office.player.controls_enabled and not office._call_dock.visible and not office._audio._line.playing,
        "Hang-up releases movement, dismisses subtitles and stops the line")
    await create_timer(.8).timeout


func _phone_shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    _check(root.get_visible_rect().encloses(office._call_dock.get_global_rect()), "The telephone captions fit the 960 × 540 viewport")
    var image := root.get_texture().get_image()
    _check(image.save_png(PHONE_OUTPUT.path_join(label + ".png")) == OK, "Captured " + label)


func _stage(expected: CaseHud.Stage, description: String) -> void:
    _check(office._case_hud.stage == expected, description)


func _flow_shot(label: String) -> void:
    if not _capture_flow:
        return
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FLOW_OUTPUT))
    await create_timer(.29).timeout
    await RenderingServer.frame_post_draw
    _check(office.player.controls_enabled and office._case_hud.is_visible_in_tree()
        and root.get_visible_rect().encloses(office._case_hud._objective.get_global_rect()),
        "Objective fits the viewport during exploration")
    var image := root.get_texture().get_image()
    _check(image.save_png(FLOW_OUTPUT.path_join(label + ".png")) == OK, "Captured " + label)


func _control(key: String) -> Control:
    return office.station_panel.find_child(key, true, false) as Control


func _press(key: String) -> void:
    var target := _control(key) as Button
    if target == null or target.disabled:
        _check(false, "Button is actionable: " + key)
        return
    target.pressed.emit()


func _select(key: String, value: String) -> void:
    var choice := _control(key) as OptionButton
    if choice:
        for index: int in choice.item_count:
            if choice.get_item_metadata(index) == value:
                choice.select(index)
                choice.item_selected.emit(index)
                return
    _check(false, "Choice exists: " + key + " / " + value)


func _click(position: Vector2) -> void:
    var motion := InputEventMouseMotion.new()
    motion.position = position
    motion.global_position = position
    root.push_input(motion, true)
    for pressed: bool in [true, false]:
        var event := InputEventMouseButton.new()
        event.position = position
        event.global_position = position
        event.button_index = MOUSE_BUTTON_LEFT
        event.pressed = pressed
        root.push_input(event, true)


func _progress() -> String:
    return (_control("EvidenceProgress") as Label).text


func _shot(label: String) -> void:
    if not _capture:
        return
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
    await create_timer(0.44).timeout
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    _check(image.save_png(OUTPUT.path_join(label + ".png")) == OK, "Captured " + label)


func _benchmark() -> void:
    var samples: Array[float] = []
    var bins: Array[float] = []
    for station: String in ["main_desk", "archive", "cctv", "telephone", "evidence_board"]:
        await _open(station)
        if station == "main_desk":
            _press("WriteReport")
        if station == "cctv":
            _press("Playback")
        await create_timer(0.6).timeout
        var began := Time.get_ticks_usec()
        var last := began
        var bin := began
        var elapsed_frames := 0
        while last - began < 12000000:
            await process_frame
            var now := Time.get_ticks_usec()
            samples.append((now - last) / 1000.0)
            last = now
            elapsed_frames += 1
            if now - bin >= 1000000:
                bins.append(elapsed_frames * 1000000.0 / (now - bin))
                elapsed_frames = 0
                bin = now
    var total_ms := 0.0
    var late := 0
    for sample: float in samples:
        total_ms += sample
        late += int(sample > 1000.0 / 30.0)
    samples.sort()
    var fps := samples.size() * 1000.0 / total_ms
    print("PERF viewport=%s adapter=%s seconds=%.2f frames=%d average_fps=%.2f min_one_second_fps=%.2f p95_ms=%.2f p99_ms=%.2f late_frames=%d worst_ms=%.2f" % [
        root.get_texture().get_size(), RenderingServer.get_video_adapter_name(), total_ms / 1000.0,
        samples.size(), fps, bins.min(), samples[int((samples.size() - 1) * 0.95)],
        samples[int((samples.size() - 1) * 0.99)], late, samples.back()])
    _check(root.get_texture().get_size() == Vector2(960, 540) and float(bins.min()) >= 30, "960 x 540 sustained 30 FPS")


func _check(condition: bool, description: String) -> void:
    if condition:
        print("PASS ", description)
    else:
        failures += 1
        push_error("FAIL " + description)
