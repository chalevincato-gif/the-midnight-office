extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")

const Lift = preload("res://scripts/expedition/service_lift.gd")
const Landing = preload("res://scripts/expedition/expedition_landing.gd")
const Level = preload("res://scripts/expedition/expedition_level.gd")
const Platform = preload("res://scripts/expedition/platform_zero.gd")
const LAST_DEPARTURE = preload("res://resources/cases/last_departure.tres")
const Survey = preload("res://scripts/expedition/survey_records.gd")
const Destinations = preload("res://scripts/expedition/destinations.gd")
const Widgets = preload("res://ui/investigation_widgets.gd")
const Journal = preload("res://ui/passage_ledger.gd")
const FieldCollection = preload("res://scripts/casework/field_collection.gd")
const Staff = preload("res://scripts/amenity_staff.gd")
const FIELD_ORIGIN := Vector3(240, 0, 0)
const RETURN_POSITION := Vector3(.32, .015, 4.22)

var office: Node3D
var zone := ""
var busy := false
var landing: Landing
var hub_lift: Lift
var survey := Survey.new()
var station_case := InvestigationSession.new(LAST_DEPARTURE)
var _player: DetectivePlayer
var _hub_environment: Environment
var _hub_far := 0.0
var _spawn: Vector3
var _menu: PanelContainer
var _lift_body: VBoxContainer
var _lift_rows: VBoxContainer
var _step_away: Button
var _lift_indicator: Label
var _shift_lift := false
var _veil: ColorRect
var _in_transit: Label
var _field_notes: VBoxContainer
var _field_title: Label
var _field_objective: Label
var _notice: Label
var _notice_tween: Tween
var journal: Journal
var _journal_source: Control
var _journal_focus: Control
var _inspection: PanelContainer
var _inspection_body: VBoxContainer
var _inspected_id := ""


func build(hub: Node3D, traveler: DetectivePlayer, shift_lift := false) -> void:
    office = hub
    _shift_lift = shift_lift
    _player = traveler
    _hub_environment = office.get_node("WorldEnvironment").environment
    _hub_far = traveler.camera.far
    _spawn = traveler.spawn_position
    hub_lift = Lift.new()
    hub_lift.name = "ServiceLift"
    office.add_child(hub_lift)
    hub_lift.position = Vector3(1.224, .003, 4.10)
    hub_lift.rotation.y = PI / 2
    hub_lift.build("SERVICE LIFT   /   04", "service_lift")
    if _shift_lift:
        hub_lift.set_floor(Destinations.ENTRIES[Destinations.HUB].floor)
    _build_ui()


func owns(station: String) -> bool:
    return station in ["service_lift", "expedition_return", "field_observation", "utility_relay", "passage", "field_collection"]


func action(target: Area3D) -> String:
    match target.get_meta("station_id"):
        "service_lift":
            return "Call the service lift"
        "expedition_return":
            var destination := _return_destination()
            return "Return to " + Destinations.ENTRIES[destination].name if _can_travel(destination) else "Check lift power"
        "passage":
            var destination: String = target.get_meta("destination", "")
            return "Enter " + Destinations.ENTRIES[destination].name if _can_travel(destination) else "Passage locked"
        _:
            return target.get_meta("caption", "")


func use(target: Area3D) -> void:
    if busy:
        return
    match target.get_meta("station_id"):
        "service_lift":
            _show_lift()
        "expedition_return":
            if _can_travel(_return_destination()):
                _travel(_return_destination())
            else:
                _notify("The return lift has no power. Follow the conduit to relay R–04.")
        "field_observation":
            if zone == Destinations.PLATFORM:
                _inspect_station_record(target.get_meta("observation"))
            else:
                _observe(target.get_meta("observation"))
        "utility_relay":
            _restore_relay()
        "field_collection":
            _inspect_collection(target.get_meta("observation", ""))
        "passage":
            _travel(target.get_meta("destination", ""), false)


func escape() -> bool:
    if busy:
        return true
    if _menu.visible:
        _dismiss()
        return true
    if _shift_lift:
        return false
    if journal.visible:
        close_log()
        return true
    if _inspection.visible:
        _close_inspection()
        return true
    return false


func _build_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 5
    add_child(layer)
    _build_lift_ui(layer)
    if _shift_lift:
        return
    _field_notes = VBoxContainer.new()
    _field_notes.position = Vector2(22, 18)
    _field_notes.add_theme_constant_override("separation", 4)
    _field_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(_field_notes)
    _field_title = Widgets.text(_field_notes, "", 17, Color("#f1deaf"))
    Widgets.typeface(_field_title, true)
    _field_objective = Widgets.text(_field_notes, "", 14)
    for label: Label in [_field_title, _field_objective]:
        label.autowrap_mode = TextServer.AUTOWRAP_OFF
        label.add_theme_color_override("font_outline_color", Color("#161410"))
        label.add_theme_constant_override("outline_size", 5)
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _field_notes.hide()
    _notice = Widgets.text(layer, "", 17)
    _notice.custom_minimum_size.x = 590.0
    _notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    _notice.offset_left = -295.0
    _notice.offset_right = 295.0
    _notice.offset_top = -109.0
    _notice.offset_bottom = -40.0
    _notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _notice.add_theme_color_override("font_outline_color", Color("#17140f"))
    _notice.add_theme_constant_override("outline_size", 6)
    _notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _notice.hide()
    journal = Journal.new()
    layer.add_child(journal)
    journal.build(office.investigation, survey, station_case, office.profile, office.detective_xp_thresholds,
        office._case_hud.objective_text)
    journal.file_notes.connect(_file_observations)
    journal.compare_findings.connect(_compare_findings)
    journal.file_report.connect(_file_report)
    journal.connect_station_evidence.connect(_connect_station_evidence)
    journal.file_station_report.connect(_file_station_report)
    journal.dismissed.connect(close_log)
    _inspection = Widgets.mount(layer, "#e4cfaa", "#99805a", 23)
    _inspection.theme = Widgets.theme_for_panel()
    _inspection.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _inspection.offset_left = -290
    _inspection.offset_right = 290
    _inspection.offset_top = -195
    _inspection.offset_bottom = 195
    _inspection_body = Widgets.column(_inspection, 10)
    _inspection.hide()

func _build_lift_ui(layer: CanvasLayer) -> void:
    _menu = Widgets.mount(layer, "#28231ef5", "#82684d", 15)
    _menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _menu.offset_left = -239
    _menu.offset_right = 239
    _menu.offset_top = -205 if not _shift_lift else -159
    _menu.offset_bottom = 205 if not _shift_lift else 159
    _menu.theme = Widgets.theme_for_panel()
    _lift_body = Widgets.column(_menu, 9)
    _lift_indicator = Widgets.text(_lift_body, "CAR 04     /     FLOOR G", 13, Widgets.AMBER)
    Widgets.typeface(_lift_indicator, true)
    var heading := Widgets.text(_lift_body, "Lift 04" if _shift_lift else "Service lift", 27, Color("#f1d8ae"))
    Widgets.typeface(heading)
    Widgets.rule(_lift_body, Color("#82684d"))
    _lift_rows = Widgets.column(_lift_body, 7) if _shift_lift else Widgets.scroll_column(_lift_body, 8)
    _step_away = Widgets.button(_lift_body, "Step away · Esc", _dismiss)
    _menu.hide()
    var overlay := CanvasLayer.new()
    overlay.layer = 20
    add_child(overlay)
    _veil = ColorRect.new()
    _veil.color = Color("#0b0b09")
    _veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.add_child(_veil)
    _veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _veil.hide()
    if _shift_lift:
        _in_transit = Widgets.text(overlay, "", 18, Widgets.AMBER)
        _in_transit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _in_transit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _in_transit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        _in_transit.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _in_transit.hide()


func _show_lift() -> void:
    office._hold_for_travel()
    for child: Node in _lift_rows.get_children():
        _lift_rows.remove_child(child)
        child.queue_free()
    var focus := _step_away
    var assigned_focus: Button
    for id: String in Destinations.SERVICE_LIFT_STOPS:
        var entry: Dictionary = Destinations.ENTRIES[id]
        if _shift_lift:
            var current := id == current_stop()
            var label := "Here" if current else str(office.shift_stop_label(id))
            var button := Widgets.button(_lift_rows, "%s   %s   ·   %s" % [
                entry.floor, DisplayCopy.display(Destinations.shift_name(id)), DisplayCopy.display(label)],
                _travel.bind(id), "Destination_" + id)
            button.disabled = not _can_travel(id)
            if focus == _step_away and not button.disabled:
                focus = button
            if assigned_focus == null and not button.disabled and label == "Assigned":
                assigned_focus = button
            continue
        var status := Destinations.status(id, office.profile.discovered, survey.filed, _completed_cases())
        var current := id == Destinations.HUB
        var label: String = "Here" if current else Destinations.STATUS_LABELS[status]
        var button := Widgets.button(_lift_rows, "%s   %s   ·   %s" % [entry.floor, entry.name, label],
            _travel.bind(id), "Destination_" + id)
        button.disabled = current or not _can_travel(id)
        var detail: String = entry.get("locked_description", entry.description) if status == Destinations.Status.LOCKED else entry.description
        Widgets.text(_lift_rows, detail, 14, Widgets.MUTED)
        if focus == _step_away and not button.disabled:
            focus = button
    if _shift_lift:
        DisplayCopy.set_text(_lift_indicator, "%s  %s" % [DisplayCopy.display("Floor"), Destinations.ENTRIES[current_stop()].floor])
    _menu.show()
    (assigned_focus if assigned_focus else focus).grab_focus()


func _dismiss() -> void:
    _menu.hide()
    office._resume_exploration()


func _return_destination() -> String:
    return Destinations.ENTRIES[zone if not zone.is_empty() else Destinations.HUB].return


func _can_travel(destination: String) -> bool:
    if _shift_lift:
        return (Destinations.SERVICE_LIFT_STOPS.has(destination) and destination != current_stop()
            and office.shift_allows_travel(destination))
    var origin := zone if not zone.is_empty() else Destinations.HUB
    return Destinations.can_travel(origin, destination, office.profile.discovered, survey.filed,
        survey.observed, _completed_cases())


func _completed_cases() -> Array[String]:
    return office.profile.completed_cases(office.investigation, survey, station_case)


func _travel(destination: String, use_lift := true) -> void:
    if busy or not _can_travel(destination):
        return
    if use_lift and not Destinations.SERVICE_LIFT_STOPS.has(destination):
        return
    var home := destination == Destinations.HUB
    var next_landing: Landing
    var source: PackedScene
    if not home:
        source = load(Destinations.ENTRIES[destination].scene) as PackedScene
        if not source:
            _unavailable()
            return
        var instance := source.instantiate()
        if not instance is Landing:
            instance.free()
            _unavailable()
            return
        next_landing = instance
    busy = true
    _menu.hide()
    office._hold_for_travel()
    var doors: Lift = hub_lift if zone.is_empty() else landing.lift
    if _shift_lift:
        var departure: String = Destinations.ENTRIES[current_stop()].floor
        var arrival: String = Destinations.ENTRIES[destination].floor
        DisplayCopy.set_text(_in_transit, "%s  ·  %s → %s\n%s" % [DisplayCopy.display("Lift 04"), departure, arrival,
            DisplayCopy.display(Destinations.shift_name(destination))])
        office._audio.play_cue("drawer", .76)
        # Finish the visible movement before covering the scene swap.
        await doors.slide(true).finished
        doors.slide(false)
        office._audio.play_cue("connect", .81)
    else:
        office._audio.play_cue("drawer")
    if use_lift and not _shift_lift:
        doors.slide(true)
    _veil.modulate.a = 0.0
    _veil.show()
    var cover := create_tween().set_trans(Tween.TRANS_SINE)
    cover.tween_property(_veil, "modulate:a", 1.0, .46 if _shift_lift else .37)
    await cover.finished
    if use_lift and not _shift_lift:
        doors.slide(false)
    if _shift_lift:
        _in_transit.show()
        await get_tree().create_timer(.33).timeout
        office._landing_will_change()
    if is_instance_valid(landing):
        if _shift_lift:
            remove_child(landing)
        landing.queue_free()
        landing = null
    zone = "" if home else destination
    office._audio.set_expedition(zone, _shift_lift)
    office._set_expedition_visibility(zone.is_empty())
    var environment := office.get_node("WorldEnvironment") as WorldEnvironment
    if home:
        environment.environment = _hub_environment
        _player.arrive(RETURN_POSITION, _spawn, _hub_far)
    else:
        landing = next_landing
        landing.position = FIELD_ORIGIN
        add_child(landing)
        if not _shift_lift and zone == "utility" and survey.observed.has("relay"):
            var utility := landing as Level
            utility.set_relay(true)
            var porter := Staff.new()
            utility.add_child(porter)
            var workbench := utility.center(Vector2i(6, 1)) + Vector3(.05, 0, -.97)
            porter.build(utility, workbench, workbench + Vector3(.54, 0, 0), "Talk to the maintenance porter", true)
        if not _shift_lift and zone == Destinations.PLATFORM and station_case.has_evidence("luggage_record"):
            (landing as Platform).open_cabinet()
        environment.environment = landing.atmosphere
        _player.arrive(landing.starting_point(), landing.starting_point(), 55.0)
        if not _shift_lift and not office.profile.discovered.has(destination):
            office.profile.discovered.append(destination)
            office._save_profile()
            office._audio.play_cue("file")
    if _shift_lift:
        var arrival_lift := hub_lift if home else landing.lift
        arrival_lift.set_floor(Destinations.ENTRIES[destination].floor)
        if landing is Level:
            (landing as Level).mark_shift_landing()
        office._landing_did_change(landing, current_stop())
    await get_tree().process_frame
    if _shift_lift:
        _in_transit.hide()
        office._audio.play_cue("pin", 1.12)
    var reveal := create_tween().set_trans(Tween.TRANS_SINE)
    reveal.tween_property(_veil, "modulate:a", 0.0, .39)
    await reveal.finished
    _veil.hide()
    busy = false
    office._resume_exploration()


func current_stop() -> String:
    return Destinations.HUB if zone.is_empty() else zone


func lift_in_reach(camera: Camera3D) -> bool:
    var trigger := hub_lift.trigger if zone.is_empty() else landing.lift.trigger
    var eye := camera.global_position
    if eye.distance_squared_to(trigger.global_position) > 7.0:
        return false
    var query := PhysicsRayQueryParameters3D.create(eye, eye - camera.global_basis.z * 2.55, 1 | 2, [_player.get_rid()])
    query.collide_with_areas = true
    # Survey targets share the lift layer. They do not participate in shift travel.
    var exclusions: Array[RID] = [_player.get_rid()]
    if landing:
        for area: Area3D in landing.targets.values():
            if area != trigger:
                exclusions.append(area.get_rid())
    else:
        for area: Node in office.get_node("OfficeLayout/Stations").get_children():
            if area is Area3D:
                exclusions.append(area.get_rid())
    query.exclude = exclusions
    return camera.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == trigger


func reset_shift_location() -> void:
    _menu.hide()
    if zone.is_empty():
        return
    office._landing_will_change()
    remove_child(landing)
    landing.queue_free()
    landing = null
    zone = ""
    office._audio.set_expedition(zone, _shift_lift)
    office._set_expedition_visibility(true)
    (office.get_node("WorldEnvironment") as WorldEnvironment).environment = _hub_environment
    _player.arrive(RETURN_POSITION, _spawn, _hub_far)


func _unavailable() -> void:
    if _shift_lift:
        _dismiss()
        office._feedback("This passage is unavailable.", true)
    else:
        _notify("This passage is unavailable.")


func hub_hint() -> String:
    if survey.completed:
        if not station_case.archived_result.is_empty():
            return "CASE 003 filed · The Passage File is open at the Atlas."
        if station_case.evidence_ids().size() == station_case.definition.evidence.size():
            return "CASE 003 · Compare the station records in the case ledger"
        return "CASE 003 · Platform 0 is now listed in Lift 04"
    if survey.has_unfiled_notes():
        return "CASE 002 · File your field notes at the desk"
    if survey.filed.has("relay"):
        return "CASE 002 · Compare findings and file the report at the desk"
    if survey.utility_available():
        return "CASE 002 · Take lift 04 to Maintenance"
    if not survey.filed.is_empty():
        return "CASE 002 · Return to Yellow Halls for the remaining observations"
    return "CASE 002 · Read the lift survey in the case ledger"


func hide_field_notes() -> void:
    _field_notes.hide()
    _notice.hide()


func update_field_notes() -> void:
    _field_notes.visible = not zone.is_empty() and not busy
    if zone == "yellow":
        var count := survey.yellow_count(survey.observed)
        DisplayCopy.set_text(_field_title, "01  /  YELLOW HALLS")
        DisplayCopy.set_text(_field_objective, DisplayCopy.display("%d / 3 observations   ·   %s") % [count,
            DisplayCopy.display("Follow the return markings to lift 04." if count == 3 else "Look for traces of the office and workshop.")])
    elif zone == "utility":
        DisplayCopy.set_text(_field_title, "02  /  MAINTENANCE")
        DisplayCopy.set_text(_field_objective, "Power restored   ·   Return to lift 04." if survey.observed.has("relay") \
            else "Follow the conduit to return relay R–04.")
    elif zone == Destinations.PLATFORM:
        DisplayCopy.set_text(_field_title, "P0  /  MARROW FEN")
        var count := station_case.evidence_ids().size()
        DisplayCopy.set_text(_field_objective, DisplayCopy.display("%d / %d records filed   ·   %s") % [count, station_case.definition.evidence.size(),
            DisplayCopy.display("Return via Lift 04." if count == station_case.definition.evidence.size() else "Trace the 02:17 departure.")])


func _restore_relay() -> void:
    if zone != "utility" or not is_instance_valid(landing):
        return
    if not survey.observed.has("relay"):
        var utility := landing as Level
        utility.set_relay(true, true)
        office._audio.play_cue("connect")
        utility.announce_relay(office._audio.get_level("Master") * office._audio.get_level("Effects"))
    _observe("relay")


func _observe(id: String) -> void:
    if not Destinations.ENTRIES.get(zone, {}).get("findings", []).has(id):
        return
    var is_new := survey.note(id)
    if is_new:
        office._audio.play_cue("file")
    _notify(Survey.RECORDS[id][0] + "\n" + Survey.RECORDS[id][1])
    update_field_notes()


func _inspect_station_record(id: String) -> void:
    var evidence: Dictionary = station_case.definition.evidence.get(id, {})
    if evidence.is_empty() or not survey.completed or _inspection.visible:
        return
    if id == "luggage_record":
        if not station_case.has_evidence("signal_register"):
            _notify("The dispatch cabinet is locked. Check the signal register for the key.")
            return
        (landing as Platform).open_cabinet()
    _begin_inspection()
    _inspected_id = id
    Widgets.typeface(Widgets.text(_inspection_body, evidence.location.to_upper(), 13, Color("#6e5138")), true)
    Widgets.typeface(Widgets.text(_inspection_body, station_case.definition.evidence_name(id), 27, Widgets.INK))
    Widgets.rule(_inspection_body, Color("#aa8d64"))
    var page := Widgets.scroll_column(_inspection_body, 12)
    Widgets.typeface(Widgets.text(page, station_case.definition.evidence_text(id, "record"), 16, Widgets.INK), true)
    Widgets.text(page, station_case.definition.evidence_text(id, "description"), 16, Widgets.INK)
    if id == "signal_register":
        Widgets.text(page, "A small key marked DISPATCH sits in the register’s spine.", 15, Widgets.INK)
    var controls := Widgets.row(_inspection_body)
    var file := Widgets.button(controls, "File evidence", _file_station_evidence, "FileStationEvidence")
    file.disabled = station_case.has_evidence(id)
    var close := Widgets.button(controls, "Put away · Esc", _close_inspection)
    _inspection.show()
    (close if file.disabled else file).grab_focus()


func _inspect_collection(id: String) -> void:
    var source: Array = FieldCollection.RECORDS.get(id, [])
    if source.is_empty() or source[0] != zone or _inspection.visible:
        return
    _begin_inspection()
    Widgets.typeface(Widgets.text(_inspection_body, Widgets.Locale.message("COLLECTION_FIELD", "FIELD COLLECTION"), 13, Color("#6e5138")), true)
    Widgets.typeface(Widgets.text(_inspection_body, source[1], 27, Widgets.INK))
    Widgets.rule(_inspection_body, Color("#aa8d64"))
    var page := Widgets.scroll_column(_inspection_body)
    Widgets.text(page, source[2], 17, Widgets.INK)
    var row := Widgets.row(_inspection_body)
    var file := Widgets.button(row, Widgets.Locale.message("COLLECTION_KEEP", "Keep a copy"), _keep_copy.bind(id), "KeepFieldCopy")
    file.disabled = office.active_collection().has_record(id)
    var close := Widgets.button(row, "Put away · Esc", _close_inspection)
    _inspection.show()
    (close if file.disabled else file).grab_focus()


func _keep_copy(id: String) -> void:
    if office.keep_field_copy(id, zone):
        office._audio.play_cue("file")
        _close_inspection()


func _begin_inspection() -> void:
    office._hold_for_travel()
    office._audio.play_cue("paper")
    for child: Node in _inspection_body.get_children():
        _inspection_body.remove_child(child)
        child.queue_free()


func _file_station_evidence() -> void:
    if zone == Destinations.PLATFORM and _inspection.visible and station_case.collect_field_evidence(zone, _inspected_id):
        office._audio.play_cue("file")
        _close_inspection()


func _close_inspection() -> void:
    _inspected_id = ""
    _inspection.hide()
    office._resume_exploration()


func _connect_station_evidence(clues: Array[String], relation: String) -> void:
    if _can_file() and survey.completed:
        var result := station_case.propose_deduction(clues, relation)
        if result.ok:
            office._audio.play_cue("deduction")
        journal.show_station_connection(result)


func _file_station_report() -> void:
    if _can_file() and survey.completed and station_case.archived_result.is_empty() \
            and not station_case.submit_report().is_empty():
        office._audio.play_cue("file")
        office._update_status()
        journal.refresh()


func _notify(copy: String) -> void:
    if _notice_tween and _notice_tween.is_valid():
        _notice_tween.kill()
    DisplayCopy.set_text(_notice, copy)
    _notice.modulate.a = 1.0
    _notice.show()
    _notice_tween = create_tween()
    _notice_tween.tween_interval(4.3)
    _notice_tween.tween_property(_notice, "modulate:a", 0.0, .5)
    _notice_tween.tween_callback(_notice.hide)


func show_log(source: Control = null) -> void:
    var presenter: Control = source if source else office.station_panel
    if busy or not zone.is_empty() or not presenter.visible:
        return
    _journal_source = presenter
    _journal_focus = get_viewport().gui_get_focus_owner()
    presenter.hide()
    office._audio.set_ledger_open(true)
    journal.open()


func _file_observations() -> void:
    if _can_file() and survey.file_return_notes():
        office._audio.play_cue("file")
        office._update_status()
        journal.refresh()


func _compare_findings(theory: String, citations: Array[String]) -> void:
    if _can_file() and not survey.deduction_confirmed:
        var feedback := survey.compare(theory, citations)
        if survey.deduction_confirmed:
            office._audio.play_cue("deduction")
            journal.refresh()
        else:
            journal.show_feedback(feedback)


func _file_report() -> void:
    if _can_file() and survey.file_report():
        office._audio.play_cue("file")
        office._update_status()
        journal.refresh()


func _can_file() -> bool:
    return not busy and zone.is_empty() and journal.visible


func close_log() -> void:
    office._audio.set_ledger_open(false)
    journal.hide()
    if is_instance_valid(_journal_source):
        _journal_source.show()
    if is_instance_valid(_journal_focus):
        _journal_focus.grab_focus()
    _journal_source = null
    _journal_focus = null
