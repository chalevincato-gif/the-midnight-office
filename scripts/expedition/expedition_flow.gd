extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")

const Lift = preload("res://scripts/expedition/service_lift.gd")
const LiftCabin = preload("res://scripts/expedition/lift_cabin.gd")
const Landing = preload("res://scripts/expedition/expedition_landing.gd")
const Level = preload("res://scripts/expedition/expedition_level.gd")
const Platform = preload("res://scripts/expedition/platform_zero.gd")
const LAST_DEPARTURE = preload("res://resources/cases/last_departure.tres")
const Survey = preload("res://scripts/expedition/survey_records.gd")
const Destinations = preload("res://scripts/expedition/destinations.gd")
const Widgets = preload("res://ui/investigation_widgets.gd")
const DeskStyle = preload("res://ui/midnight_style.gd")
const Journal = preload("res://ui/passage_ledger.gd")
const FieldCollection = preload("res://scripts/casework/field_collection.gd")
const Staff = preload("res://scripts/amenity_staff.gd")
const FIELD_ORIGIN := Vector3(240, 0, 0)
const RETURN_POSITION := Vector3(.32, .015, 4.22)
const LIFT_REACH := 2.7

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
var _lift_instruction: Label
var _lift_buttons: Dictionary[String, Button]
var _lift_reveal: Tween
var _shift_lift := false
var _profile_landings := "--profile-landings" in OS.get_cmdline_user_args()
var _travel_phase := "exploration"
var _veil: ColorRect
var _in_transit: Label
var _cabin: LiftCabin
var _utility_batches: Array[MultiMesh] = []
var _staged_landing: Landing
var _prepared_path := ""
var _prepared_scene: PackedScene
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


func _exit_tree() -> void:
    if is_instance_valid(_staged_landing) and not _staged_landing.is_inside_tree():
        _staged_landing.free()
    if not _prepared_path.is_empty() and not _prepared_scene:
        ResourceLoader.load_threaded_get(_prepared_path)


func prepare_first_stop(assignment: Array[String]) -> void:
    if not _shift_lift:
        return
    for stop: String in assignment:
        if stop == Destinations.HUB:
            continue
        _prepare_cabin()
        if not _prepared_path.is_empty() or DisplayServer.get_name() == "headless":
            return
        var path: String = Destinations.ENTRIES[stop].scene
        if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
            _prepared_path = path
            _collect_prepared_stop(path)
        return


func _prepare_cabin() -> void:
    if is_instance_valid(_cabin):
        return
    _cabin = LiftCabin.new()
    _cabin.name = "LiftCabin"
    # The ride camera stays in a separate set below the playable landings.
    _cabin.position = Vector3(0, -24, 0)
    _cabin.hide()
    add_child(_cabin)


func _collect_prepared_stop(path: String) -> void:
    await get_tree().process_frame
    while _prepared_path == path:
        var status := ResourceLoader.load_threaded_get_status(path)
        if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
                _prepared_scene = ResourceLoader.load_threaded_get(path) as PackedScene
            if not _prepared_scene:
                _prepared_path = ""
            return
        await get_tree().process_frame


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
    if _shift_lift:
        _menu.add_theme_stylebox_override("panel", DeskStyle.field_panel(18, DeskStyle.BRASS))
    _menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _menu.offset_left = -239
    _menu.offset_right = 239
    _menu.offset_top = -205 if not _shift_lift else -180
    _menu.offset_bottom = 205 if not _shift_lift else 180
    _menu.theme = Widgets.theme_for_panel()
    _lift_body = Widgets.column(_menu, 9)
    if _shift_lift:
        var header := Widgets.row(_lift_body)
        Widgets.typeface(Widgets.text(header, "Lift 04", 28, DeskStyle.CREAM))
        _lift_indicator = Widgets.text(header, "", 13, DeskStyle.BRASS)
        _lift_indicator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        _lift_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        _lift_indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        Widgets.typeface(_lift_indicator, true)
    else:
        _lift_indicator = Widgets.text(_lift_body, "CAR 04     /     FLOOR G", 13, Widgets.AMBER)
        Widgets.typeface(_lift_indicator, true)
        Widgets.typeface(Widgets.text(_lift_body, "Service lift", 27, Color("#f1d8ae")))
    Widgets.rule(_lift_body, Color("#82684d"))
    _lift_rows = Widgets.column(_lift_body, 7) if _shift_lift else Widgets.scroll_column(_lift_body, 8)
    if _shift_lift:
        for id: String in Destinations.SERVICE_LIFT_STOPS:
            _lift_buttons[id] = _shift_destination(id, Destinations.ENTRIES[id].floor)
        _lift_instruction = Widgets.text(_lift_body, "", 14, Widgets.MUTED)
    _step_away = Widgets.button(_lift_body, "Step away · Esc", _dismiss)
    if _shift_lift:
        DeskStyle.style_button(_step_away, false)
    _menu.hide()
    var overlay := CanvasLayer.new()
    overlay.layer = 20
    add_child(overlay)
    if _shift_lift:
        _in_transit = Widgets.text(overlay, "", 18, Widgets.CREAM)
        _in_transit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        _in_transit.offset_top = -56
        _in_transit.offset_bottom = -20
        _in_transit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _in_transit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        _in_transit.add_theme_color_override("font_outline_color", Color("#18110c"))
        _in_transit.add_theme_constant_override("outline_size", 7)
        _in_transit.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _in_transit.hide()
    _veil = ColorRect.new()
    _veil.color = Color("#0b0b09")
    _veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.add_child(_veil)
    _veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _veil.hide()


func _show_lift() -> void:
    office._hold_for_travel()
    if _shift_lift:
        _show_shift_lift()
        return
    for child: Node in _lift_rows.get_children():
        _lift_rows.remove_child(child)
        child.queue_free()
    var focus := _step_away
    for id: String in Destinations.SERVICE_LIFT_STOPS:
        var entry: Dictionary = Destinations.ENTRIES[id]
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
    _menu.show()
    focus.grab_focus()


func _show_shift_lift() -> void:
    var here := current_stop()
    var returning: bool = office.shift.outcome == office.shift.Outcome.RETURN_TO_OFFICE
    _lift_indicator.text = "%s %s  /  %s" % [DisplayCopy.display("Floor"), Destinations.ENTRIES[here].floor,
        DisplayCopy.display(Destinations.shift_name(here))]
    DisplayCopy.set_text(_lift_instruction, "Select G to file the shift." if returning
        else "Choose a destination. The shift clock is paused.")
    var selectable: Array[Button] = []
    var assigned_focus: Button
    for id: String in Destinations.SERVICE_LIFT_STOPS:
        var button := _lift_buttons[id]
        button.disabled = not _can_travel(id)
        var has_work: bool = office.shift.remaining_at(id) > 0 or (id == Destinations.HUB and returning)
        var primary := has_work and not button.disabled
        if button.get_meta("primary", not primary) != primary:
            DeskStyle.style_button(button, primary)
            button.set_meta("primary", primary)
        var copy: String = office.shift_stop_label(id)
        if id == here:
            copy = DisplayCopy.display("Here") + "  ·  " + copy
        var status := button.get_node("Columns/ReportStatus") as Label
        DisplayCopy.set_text(status, copy)
        status.add_theme_color_override("font_color", DeskStyle.TEAL if has_work else Widgets.MUTED)
        var caption := DisplayCopy.display(Destinations.shift_name(id))
        button.accessibility_name = "%s %s, %s" % [Destinations.ENTRIES[id].floor, caption, copy]
        if not button.disabled:
            selectable.append(button)
            if assigned_focus == null and has_work:
                assigned_focus = button
    selectable.append(_step_away)
    for index in selectable.size():
        var current := selectable[index]
        var previous := selectable[posmod(index - 1, selectable.size())]
        var following := selectable[(index + 1) % selectable.size()]
        current.focus_neighbor_top = current.get_path_to(previous)
        current.focus_neighbor_bottom = current.get_path_to(following)
        current.focus_previous = current.focus_neighbor_top
        current.focus_next = current.focus_neighbor_bottom
    if _lift_reveal:
        _lift_reveal.kill()
    _menu.modulate.a = 1.0
    _menu.show()
    if not office.reduced_motion():
        _menu.modulate.a = .68
        _lift_reveal = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
        _lift_reveal.tween_property(_menu, "modulate:a", 1.0, .14)
    (assigned_focus if assigned_focus else selectable.front()).grab_focus()


func _shift_destination(id: String, floor: String) -> Button:
    var button := Widgets.button(_lift_rows, "", _travel.bind(id), "Destination_" + id)
    DeskStyle.style_button(button, false)
    button.set_meta("primary", false)
    button.custom_minimum_size.y = 38
    var row := Widgets.row(button, 10)
    row.name = "Columns"
    row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    row.offset_left = 11
    row.offset_right = -11
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var badge := Widgets.text(row, floor, 16, DeskStyle.BRASS)
    Widgets.typeface(badge, true)
    badge.custom_minimum_size.x = 28.0
    badge.size_flags_horizontal = Control.SIZE_FILL
    var destination := Widgets.text(row, Destinations.shift_name(id), 16, DeskStyle.CREAM)
    destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var status := Widgets.text(row, "", 13, Widgets.MUTED)
    status.name = "ReportStatus"
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    status.size_flags_horizontal = Control.SIZE_FILL
    for label: Label in [badge, destination, status]:
        label.autowrap_mode = TextServer.AUTOWRAP_OFF
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return button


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
    var phase_start := Time.get_ticks_usec()
    var background_path: String = Destinations.ENTRIES[destination].scene if _shift_lift and not home else ""
    if not background_path.is_empty():
        if background_path == _prepared_path:
            # Take ownership of the pending request or its completed resource.
            source = _prepared_scene
            _prepared_path = ""
            _prepared_scene = null
        elif ResourceLoader.load_threaded_request(background_path, "PackedScene") != OK:
            _unavailable()
            return
        _landing_timing(destination, "queue load", phase_start)
    elif not home:
        source = load(Destinations.ENTRIES[destination].scene) as PackedScene
        _landing_timing(destination, "load", phase_start)
        if not source:
            _unavailable()
            return
        phase_start = Time.get_ticks_usec()
        var instance := source.instantiate()
        _landing_timing(destination, "instantiate", phase_start)
        if not instance is Landing:
            instance.free()
            _unavailable()
            return
        next_landing = instance
    busy = true
    _travel_phase = "landing doors"
    _menu.hide()
    office._hold_for_travel()
    var doors: Lift = hub_lift if zone.is_empty() else landing.lift
    if _shift_lift:
        var door_sound := doors.global_position + Vector3.UP * 1.25
        office._audio.lift_sound("door", door_sound)
        # Finish the visible movement before covering the scene swap.
        await doors.slide(true).finished
        doors.slide(false)
        office._audio.lift_sound("door_close", door_sound)
        office._audio.lift_sound("depart", door_sound)
    else:
        office._audio.play_cue("drawer")
    if use_lift and not _shift_lift:
        doors.slide(true)
    _veil.modulate.a = 0.0
    _veil.show()
    await _fade_veil(1.0, .36 if _shift_lift else .37).finished
    if use_lift and not _shift_lift:
        doors.slide(false)
    if _shift_lift:
        _travel_phase = "cabin"
        await _ride_cabin(destination)
        if not background_path.is_empty():
            _travel_phase = "collect destination"
            phase_start = Time.get_ticks_usec()
            if not source:
                var status := ResourceLoader.load_threaded_get_status(background_path)
                while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
                    await get_tree().process_frame
                    status = ResourceLoader.load_threaded_get_status(background_path)
                if status == ResourceLoader.THREAD_LOAD_LOADED:
                    source = ResourceLoader.load_threaded_get(background_path) as PackedScene
                elif status == ResourceLoader.THREAD_LOAD_FAILED:
                    ResourceLoader.load_threaded_get(background_path)
            _landing_timing(destination, "collect scene", phase_start)
            if source:
                phase_start = Time.get_ticks_usec()
                var instance := source.instantiate()
                next_landing = instance as Landing
                if next_landing == null:
                    instance.free()
                _landing_timing(destination, "instantiate", phase_start)
            if next_landing == null:
                await _restore_failed_ride()
                return
            phase_start = Time.get_ticks_usec()
            if destination == Destinations.UTILITY:
                var utility := next_landing as Level
                utility.render_batches = _utility_batches
            # Construct the floor before registering its nodes with physics and rendering.
            _travel_phase = "build destination"
            next_landing.prepare_layout()
            _staged_landing = next_landing
            _landing_timing(destination, "build off tree", phase_start)
            await get_tree().process_frame
        office._landing_will_change()
    _travel_phase = "attach destination"
    phase_start = Time.get_ticks_usec()
    if is_instance_valid(landing):
        if _shift_lift:
            remove_child(landing)
        landing.queue_free()
        landing = null
    _landing_timing(destination, "detach outgoing scene", phase_start)
    zone = "" if home else destination
    office._audio.set_expedition(zone, _shift_lift)
    office._set_expedition_visibility(zone.is_empty())
    var environment := office.get_node("WorldEnvironment") as WorldEnvironment
    if home:
        environment.environment = _hub_environment
        _player.arrive(RETURN_POSITION, _spawn, _hub_far, _shift_lift)
    else:
        landing = next_landing
        landing.position = FIELD_ORIGIN
        phase_start = Time.get_ticks_usec()
        add_child(landing)
        _staged_landing = null
        _landing_timing(destination, "enter tree", phase_start)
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
        _player.arrive(landing.starting_point(), landing.starting_point(), 55.0, _shift_lift)
        if not _shift_lift and not office.profile.discovered.has(destination):
            office.profile.discovered.append(destination)
            office._save_profile()
            office._audio.play_cue("file")
    if _shift_lift:
        if not home:
            # Give the geometry and collision their own frame under the cabin cover.
            phase_start = Time.get_ticks_usec()
            await get_tree().process_frame
            _landing_timing(destination, "frame after scene attachment", phase_start)
        var arrival_lift := hub_lift if home else landing.lift
        _travel_phase = "prepare shift"
        phase_start = Time.get_ticks_usec()
        arrival_lift.set_floor(Destinations.ENTRIES[destination].floor)
        if landing is Level:
            (landing as Level).mark_shift_landing()
        office._landing_did_change(landing, current_stop())
        _landing_timing(destination, "shift setup", phase_start)
        if destination == Destinations.UTILITY:
            # Let Maintenance's live props settle while the cabin camera is still active.
            phase_start = Time.get_ticks_usec()
            await get_tree().process_frame
            _landing_timing(destination, "frame after shift setup", phase_start)
        _travel_phase = "first destination draw"
        _player.perspective.restore_arrival_view()
    phase_start = Time.get_ticks_usec()
    await get_tree().process_frame
    _landing_timing(destination, "first frame after scene setup", phase_start)
    if _shift_lift:
        _cabin.hide()
        var arrival_lift := hub_lift if home else landing.lift
        office._audio.lift_sound("exit", arrival_lift.global_position + Vector3.UP * 1.7)
        _in_transit.hide()
        office.desk.show()
    _travel_phase = "reveal destination"
    await _fade_veil(0.0, .39).finished
    _veil.hide()
    busy = false
    _travel_phase = "exploration"
    if _shift_lift:
        office._arrived_by_lift()
    else:
        office._resume_exploration()


func _landing_timing(destination: String, phase: String, started: int) -> void:
    if _profile_landings:
        print("Landing %s | %s | %.2f ms" % [destination, phase, (Time.get_ticks_usec() - started) / 1000.0])


func _restore_failed_ride() -> void:
    _player.perspective.restore_arrival_view()
    _cabin.hide()
    _in_transit.hide()
    office.desk.show()
    var current_lift := hub_lift if zone.is_empty() else landing.lift
    office._audio.lift_sound("exit", current_lift.global_position + Vector3.UP * 1.7)
    await _fade_veil(0.0, .39).finished
    _veil.hide()
    busy = false
    _travel_phase = "exploration"
    office._arrived_by_lift(false)
    office._feedback("This passage is unavailable.", true)


func reveal_first_patrol() -> void:
    # Cover the first change from the title camera while the renderer draws the desk.
    if DisplayServer.get_name() == "headless" or busy:
        return
    _veil.modulate.a = 1.0
    _veil.show()
    await RenderingServer.frame_post_draw
    if not busy:
        _fade_veil(0.0, .24).finished.connect(func() -> void:
            if not busy:
                _veil.hide())


func _ride_cabin(destination: String) -> void:
    _prepare_cabin()
    var from: String = Destinations.ENTRIES[current_stop()].floor
    var to: String = Destinations.ENTRIES[destination].floor
    _cabin.board(from)
    office.desk.hide()
    _in_transit.text = "%s  →  %s   ·   %s" % [from, to, DisplayCopy.display(Destinations.shift_name(destination))]
    _in_transit.add_theme_font_override("font", DisplayCopy.chinese_font())
    _in_transit.show()
    await _fade_veil(0.0, .15).finished
    office._audio.lift_sound("travel", _cabin.floor_indicator.global_position)
    await _cabin.ride(to, .34, func() -> void:
        office._audio.lift_sound("arrive", _cabin.floor_indicator.global_position)).finished
    await _fade_veil(1.0, .15).finished


func _fade_veil(opacity: float, duration: float) -> Tween:
    var fade := create_tween().set_trans(Tween.TRANS_SINE)
    fade.tween_property(_veil, "modulate:a", opacity, duration)
    return fade


func current_stop() -> String:
    return Destinations.HUB if zone.is_empty() else zone


func lift_in_reach() -> bool:
    var trigger := hub_lift.trigger if zone.is_empty() else landing.lift.trigger
    # Include the trigger face in the broad-phase rejection, then check the ray hit at actual reach.
    if _player.camera.global_position.distance_squared_to(trigger.global_position) > (LIFT_REACH + .7) ** 2:
        return false
    return _player.aimed_area(Lift.SHIFT_TRIGGER_LAYER, LIFT_REACH) == trigger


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
