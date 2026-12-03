extends Control
class_name InvestigationPanel

const DisplayCopy = preload("res://ui/game_locale.gd")

signal dismissed
signal cue(kind: String)
signal document_gesture(clip: String)
signal monitor_selected(index: int)
signal lift_log_requested
signal cross_case_requested

const Widgets = preload("res://ui/investigation_widgets.gd")
const Papers = preload("res://ui/case_papers.gd")
const Board = preload("res://ui/thread_board.gd")
const TITLES := {
    "main_desk": "Case folder",
    "archive": "Workshop archive",
    "cctv": "Surveillance case illustrations",
    "evidence_board": "Evidence wall",
}

enum Page { STATION, JOURNAL, REPORT, RESULT }

var session: InvestigationSession
var station_id: String
var _surface: PanelContainer
var _veil: ColorRect
var _body: VBoxContainer
var _title: Label
var _progress: Label
var _file: Button
var _briefing: Button
var _lift_log: Button
var _cross_case: Button
var _exit: Button
var _page := Page.STATION
var _fade: Tween
var _before_journal := Page.STATION
var _initial_feed := 0
var _cork_texture: Texture2D
var _parked_station: Control
var _station_focus: WeakRef
var _media: Array[Texture2D] = []
var _surveillance: SurveillanceReview


func build(investigation: InvestigationSession, cork_texture: Texture2D) -> void:
    session = investigation
    _cork_texture = cork_texture
    _load_case_media()
    hide()
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    theme = Widgets.theme_for_panel()
    _veil = ColorRect.new()
    add_child(_veil)
    _veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _surface = PanelContainer.new()
    _surface.name = "StationCard"
    add_child(_surface)
    _surface.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var shell := Widgets.column(_surface, 8)
    var header := Widgets.row(shell, 15)
    _title = Widgets.text(header, "", 23)
    Widgets.typeface(_title)
    _progress = Widgets.text(header, "", 13, Widgets.MUTED)
    _progress.name = "EvidenceProgress"
    _progress.size_flags_horizontal = SIZE_FILL
    _progress.autowrap_mode = TextServer.AUTOWRAP_OFF
    _progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _body = Widgets.column(shell)
    _body.size_flags_vertical = SIZE_EXPAND_FILL
    var footer := Widgets.row(shell, 8)
    _file = Widgets.button(footer, "Case notes", _toggle_journal, "EvidenceFile")
    _briefing = Widgets.button(footer, "Case folder", _show_station, "BackToBriefing")
    _lift_log = Widgets.button(footer, "Case ledger", lift_log_requested.emit, "LiftSurvey")
    Widgets.Locale.bind(_lift_log, "text", "UI_LEDGER", "Case ledger")
    _cross_case = Widgets.button(footer, "Compare case records  ›", cross_case_requested.emit, "CrossCaseRecords")
    Widgets.keycap(_cross_case, "#f6dfb9", "#513a28")
    var spacer := Control.new()
    spacer.size_flags_horizontal = SIZE_EXPAND_FILL
    footer.add_child(spacer)
    _exit = Widgets.button(footer, "Return to office  ·  Esc", dismissed.emit, "ExitStation")
    session.progress_changed.connect(_refresh_progress)
    _refresh_progress()
    _surveillance = SurveillanceReview.new()
    _surveillance.name = "Surveillance"
    _surveillance.size_flags_vertical = SIZE_EXPAND_FILL
    _surveillance.hide()
    _surveillance.process_mode = Node.PROCESS_MODE_DISABLED
    add_child(_surveillance)
    _surveillance.build(session)
    _surveillance.cue.connect(cue.emit)
    _surveillance.feed_selected.connect(_select_monitor)


func _load_case_media() -> void:
    # Retain the case's small image set so reopening a station reuses Godot's
    # resource cache, even after its previous presenter has been freed.
    var paths: Dictionary[String, bool] = {}
    for entry: Dictionary in session.definition.evidence.values():
        if entry.has("frame"):
            paths[entry.frame] = true
    for feed: Dictionary in session.definition.feeds.values():
        for event: Dictionary in feed.events:
            paths[event.frame] = true
    for path: String in paths:
        _media.append(load(path) as Texture2D)


func open_station(id: String, feed: int = 0) -> void:
    station_id = id
    _cross_case.visible = id == "evidence_board"
    _initial_feed = feed
    show()
    _show_station()
    if _fade and _fade.is_valid():
        _fade.kill()
    modulate.a = 0.0
    _fade = create_tween()
    _fade.tween_interval(0.045)
    _fade.tween_property(self, "modulate:a", 1.0, 0.19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func close_station() -> void:
    if _fade and _fade.is_valid():
        _fade.kill()
    hide()
    _clear(_body)
    if is_instance_valid(_parked_station):
        if _parked_station == _surveillance:
            _surveillance.stop_review()
        else:
            _parked_station.queue_free()
        _parked_station = null


func _show_station() -> void:
    _begin_page(Page.STATION, TITLES[station_id])
    if is_instance_valid(_parked_station):
        _parked_station.reparent(_body)
        _parked_station.process_mode = Node.PROCESS_MODE_INHERIT
        _parked_station.show()
        _parked_station = null
        _focus(_station_focus.get_ref() as Control if _station_focus else null)
        return
    match station_id:
        "main_desk", "archive":
            var papers := Papers.new()
            papers.size_flags_vertical = SIZE_EXPAND_FILL
            _body.add_child(papers)
            papers.cue.connect(cue.emit)
            papers.document_gesture.connect(document_gesture.emit)
            papers.report_requested.connect(_show_report)
            papers.result_requested.connect(_show_result)
            papers.build(session, station_id)
            _focus(papers.first_control)
        "evidence_board":
            var board := Board.new()
            board.size_flags_vertical = SIZE_EXPAND_FILL
            _body.add_child(board)
            board.cue.connect(cue.emit)
            board.build(session, _cork_texture)
            _focus(board.first_control)
        "cctv":
            _surveillance.reparent(_body)
            _surveillance.process_mode = Node.PROCESS_MODE_INHERIT
            _surveillance.begin_review(_initial_feed)
            _surveillance.show()
            _focus(_surveillance.first_control)


func _select_monitor(index: int) -> void:
    _initial_feed = index
    monitor_selected.emit(index)


func _show_report() -> void:
    _begin_page(Page.REPORT, "Investigation report   /   " + session.definition.case_number)
    cue.emit("paper")
    var report := InvestigationReportView.new()
    report.size_flags_vertical = SIZE_EXPAND_FILL
    _body.add_child(report)
    report.build(session)
    report.submitted.connect(_show_result)
    _focus(report.first_control)


func _show_result() -> void:
    _begin_page(Page.RESULT, "%s   /   %s" % [DisplayCopy.display("Report returned"), session.definition.case_number])
    cue.emit("paper")
    InvestigationReportView.display_result(_body, session)
    var revise := Widgets.button(_body, "Revise report", _show_report, "ReviseReport")
    revise.size_flags_horizontal = SIZE_SHRINK_BEGIN
    _focus(revise)


func _toggle_journal() -> void:
    cue.emit("paper")
    if _page == Page.JOURNAL:
        match _before_journal:
            Page.REPORT:
                _show_report()
            Page.RESULT:
                _show_result()
            _:
                _show_station()
    else:
        _before_journal = _page
        if _page == Page.STATION:
            var focused := get_viewport().gui_get_focus_owner()
            _station_focus = weakref(focused) if focused else null
            _parked_station = _body.get_child(0) as Control
            _parked_station.hide()
            _parked_station.process_mode = Node.PROCESS_MODE_DISABLED
            _parked_station.reparent(self)
        _show_journal()


func _show_journal() -> void:
    _begin_page(Page.JOURNAL, "Field notes   /   " + session.definition.case_number)
    var split := Widgets.row(_body, 11)
    split.size_flags_vertical = SIZE_EXPAND_FILL
    var index := Widgets.mount(split, "#322720", "#795e43", 11)
    index.custom_minimum_size.x = 283
    var tabs := Widgets.column(index)
    var heading := Widgets.text(tabs, "Filed observations", 20)
    Widgets.typeface(heading)
    var items := Widgets.scroll_column(tabs, 4)
    var page := Widgets.mount(split, "#dec7a2", "#99805a", 18)
    page.size_flags_horizontal = SIZE_EXPAND_FILL
    var notes := Widgets.column(page)
    var detail := Widgets.scroll_column(notes, 6)
    var ids := session.evidence_ids()
    if ids.is_empty():
        Widgets.text(detail, "Your notebook is empty. File an observation to keep it here.", 17, Widgets.INK)
        _focus(_file)
        return
    for id: String in ids:
        var item := Widgets.button(items, session.definition.evidence_name(id), _review_clue.bind(id, detail), "Filed_" + id)
        item.flat = true
        item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        if id == ids[0]:
            _focus(item)
    _review_clue(ids[0], detail)


func _review_clue(id: String, parent: VBoxContainer) -> void:
    _clear(parent)
    var entry: Dictionary = session.definition.evidence[id]
    var title := Widgets.text(parent, entry.name, 25, Widgets.INK)
    Widgets.typeface(title)
    var source: String = entry.location
    if entry.has("time"):
        source += "  /  " + session.definition.clock_text(entry.time)
    var imprint := Widgets.text(parent, source, 13, Widgets.OXBLOOD)
    Widgets.typeface(imprint, true)
    Widgets.rule(parent, Color("#997958"))
    var frame := session.definition.evidence_frame(id)
    if not frame.is_empty():
        var image := TextureRect.new()
        image.texture = load(frame) as Texture2D
        image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        image.custom_minimum_size.y = 112
        parent.add_child(image)
    Widgets.text(parent, session.definition.evidence_text(id, "description"), 16, Widgets.INK)
    Widgets.text(parent, session.definition.evidence_text(id, "significance"), 15, Widgets.OXBLOOD)
    for deduction: String in session.deduction_ids():
        if session.deduction_clues(deduction).has(id):
            Widgets.text(parent, "Thread  /  " + str(session.definition.deductions[deduction].name), 14, Widgets.INK)


func _begin_page(page: Page, heading: String) -> void:
    _lift_log.visible = page == Page.STATION and station_id != "cctv"
    _page = page
    _clear(_body)
    DisplayCopy.set_text(_title, heading)
    DisplayCopy.set_text(_file, "Return to station" if page == Page.JOURNAL else "Case notes")
    _briefing.visible = page == Page.REPORT or page == Page.RESULT
    DisplayCopy.set_text(_exit, "Return to office  ·  Esc")
    _veil.color = Color("#100c08b6")
    var face := "#2d211bf0"
    var edge := "#876241"
    var margin := 36.0
    if page == Page.STATION:
        match station_id:
            "main_desk":
                face = "#32241aee"
                edge = "#755137"
            "archive":
                face = "#37332bf7"
                edge = "#88734d"
            "cctv":
                face = "#171d1fee"
                edge = "#597173"
                margin = 25.0
            "evidence_board":
                face = "#34241cf5"
                edge = "#9b704a"
                margin = 25.0
    _surface.offset_left = margin
    _surface.offset_right = -margin
    _surface.offset_top = 19
    _surface.offset_bottom = -19
    var style := Widgets.surface(face, edge, 1, 12)
    style.shadow_color = Color("#0504038c")
    style.shadow_size = 6
    style.shadow_offset = Vector2(1, 4)
    _surface.add_theme_stylebox_override("panel", style)


func _refresh_progress() -> void:
    DisplayCopy.set_text(_progress, DisplayCopy.display("%d/%d clues   |   %d/%d deductions") % [
        session.evidence_ids().size(), session.definition.evidence.size(),
        session.deduction_ids().size(), session.definition.deductions.size()])


func _focus(control: Control) -> void:
    var candidate := control if control else _file
    _restore_focus.call_deferred(weakref(candidate))


func _restore_focus(previous: WeakRef) -> void:
    var control := previous.get_ref() as Control
    if control and control.is_inside_tree() and control.is_visible_in_tree():
        control.grab_focus()


func _clear(parent: Node) -> void:
    for child in parent.get_children():
        if child == _surveillance:
            _surveillance.stop_review()
            _surveillance.hide()
            _surveillance.process_mode = Node.PROCESS_MODE_DISABLED
            _surveillance.reparent(self)
            continue
        parent.remove_child(child)
        child.queue_free()
