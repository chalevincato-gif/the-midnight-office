extends VBoxContainer

const DisplayCopy = preload("res://ui/game_locale.gd")

enum Stage { BRIEFING, RECORDS, SURVEILLANCE, INTERVIEW, DEDUCTIONS, REPORT, CLOSED }

var stage := Stage.BRIEFING

var _session: InvestigationSession
var _briefing_opened := false
var _objective: Label
var _title: Label
var _evidence: Label
var _context: Label
var _notice: Label
var _notice_fade: Tween
var _pending_notice := ""
var _filed_count := 0
var _focus_station := ""
var _focus_action := ""


func build(session: InvestigationSession) -> void:
    _session = session
    position = Vector2(21, 17)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_theme_constant_override("separation", 3)
    var header := HBoxContainer.new()
    header.mouse_filter = Control.MOUSE_FILTER_IGNORE
    header.add_theme_constant_override("separation", 16)
    add_child(header)
    _title = _label(header, 15, "#d8b483")
    _evidence = _label(header, 13, "#c5b29b")
    _objective = _label(self, 16, "#f5dfb9")
    _context = _label(self, 13, "#c5b29b")
    _context.hide()
    _notice = _label(self, 13, "#e7bc80")
    _notice.hide()
    visibility_changed.connect(_reveal_notice)
    session.progress_changed.connect(_refresh)
    refresh_language()


func read_briefing() -> void:
    if not _briefing_opened:
        _briefing_opened = true
        _refresh()


func action_for(station: String, default_action: String) -> String:
    return _focus_action if station == _focus_station else default_action


func objective_text() -> String:
    return _objective.text


func refresh_language() -> void:
    DisplayCopy.set_text(_title, "%s · %s" % [_session.definition.case_number, _session.definition.title.to_upper()])
    _refresh()


func set_context(text: String, prominent := false) -> void:
    move_child(_context, 0 if prominent else 2)
    _context.add_theme_color_override("font_color", Color("#f5dfb9") if prominent else Color("#c5b29b"))
    DisplayCopy.set_text(_context, text)
    _context.visible = not text.is_empty()


func _refresh() -> void:
    var previous := _objective.text
    var count := _session.evidence_ids().size()
    DisplayCopy.set_text(_evidence, DisplayCopy.display("%d/%d clues filed") % [count, _session.definition.evidence.size()])
    _select_objective()
    if not previous.is_empty():
        if previous != _objective.text:
            _pending_notice = "Objective updated"
        elif count > _filed_count and _pending_notice.is_empty():
            _pending_notice = "Case notes updated"
    _filed_count = count
    _reveal_notice()


func _select_objective() -> void:
    if stage == Stage.CLOSED or not _session.archived_result.is_empty():
        _set_objective(Stage.CLOSED, "Investigation complete. Review the filed report in the case ledger.")
    elif not _briefing_opened:
        _set_objective(Stage.BRIEFING, "Read the case folder on your desk.", "main_desk", "Read the case briefing")
    elif _has_unfiled("document", "archive"):
        var instruction := "Review the workshop records in the archive."
        if _has_unfiled("document", "main_desk"):
            instruction = "Examine the desk photograph and the workshop records."
        _set_objective(Stage.RECORDS, instruction, "archive", "Review workshop records")
    elif _has_unfiled("document", "main_desk"):
        _set_objective(Stage.RECORDS, "Examine and file the photograph in the case folder.",
            "main_desk", "Examine the case photograph")
    elif _has_unfiled("bookmark"):
        _set_objective(Stage.SURVEILLANCE, "Review the three CCTV feeds and file significant observations.",
            "cctv_seat", "Sit down to review the recordings")
    elif _has_unfiled("testimony"):
        _set_objective(Stage.INTERVIEW, "Call Rowan Vale, press him on the recordings, and file his admission.",
            "telephone", "Lift the receiver to call Vale")
    elif _session.deduction_ids().size() < _session.definition.deductions.size():
        _set_objective(Stage.DEDUCTIONS, "Connect the filed clues at the evidence wall.",
            "evidence_board", "Connect the filed clues")
    elif _session.latest_result.is_empty():
        _set_objective(Stage.REPORT, "Write and submit the investigation report at your desk.",
            "main_desk", "Open the case folder to write your report")
    else:
        _set_objective(Stage.REPORT, "Review the returned report and revise it at your desk.",
            "main_desk", "Open the case folder to revise your report")


func _has_unfiled(source: String, station: String = "") -> bool:
    for id: String in _session.definition.evidence:
        var entry: Dictionary = _session.definition.evidence[id]
        if entry.source == source and (station.is_empty() or entry.station == station) and not _session.has_evidence(id):
            return true
    return false


func _set_objective(next: Stage, instruction: String, station: String = "", action: String = "") -> void:
    stage = next
    _focus_station = station
    _focus_action = action
    DisplayCopy.set_text(_objective, DisplayCopy.display("Current objective: ") + DisplayCopy.display(instruction))


func _reveal_notice() -> void:
    if not is_visible_in_tree() or _pending_notice.is_empty():
        return
    if _notice_fade and _notice_fade.is_valid():
        _notice_fade.kill()
    DisplayCopy.set_text(_notice, _pending_notice)
    _pending_notice = ""
    _notice.modulate.a = 0.0
    _notice.show()
    _notice_fade = create_tween().set_trans(Tween.TRANS_SINE)
    _notice_fade.tween_property(_notice, "modulate:a", 1.0, .21)
    _notice_fade.tween_interval(1.4)
    _notice_fade.tween_property(_notice, "modulate:a", 0.0, .42)
    _notice_fade.tween_callback(_notice.hide)


func _label(parent: Control, font_size: int, ink: String) -> Label:
    var label := Label.new()
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(ink))
    label.add_theme_color_override("font_outline_color", Color("#1a1510"))
    label.add_theme_constant_override("outline_size", 4)
    parent.add_child(label)
    return label
