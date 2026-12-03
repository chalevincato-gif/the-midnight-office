extends PanelContainer

const DisplayCopy = preload("res://ui/game_locale.gd")

signal dismissed
signal file_notes
signal compare_findings(theory: String, citations: Array[String])
signal file_report
signal connect_station_evidence(clues: Array[String], relation: String)
signal file_station_report
signal career_requested

const Widgets = preload("res://ui/investigation_widgets.gd")
const Survey = preload("res://scripts/expedition/survey_records.gd")
const Profile = preload("res://scripts/casework/detective_profile.gd")
const Destinations = preload("res://scripts/expedition/destinations.gd")
const BROWN := Color("#6e5138")

var _investigation: InvestigationSession
var _survey: Survey
var _station_case: InvestigationSession
var _profile: Profile
var _thresholds: PackedInt32Array
var _case_one_objective: Callable
var _index: VBoxContainer
var _sheet: VBoxContainer
var _footer: HBoxContainer
var _career: Label
var _notice: Label
var _achievements: Label
var _feedback: Label
var _active_case := Survey.CASE_ID
var _close: Button


func build(investigation: InvestigationSession, survey: Survey, station_case: InvestigationSession, profile: Profile,
        thresholds: PackedInt32Array, case_one_objective: Callable) -> void:
    _investigation = investigation
    _survey = survey
    _station_case = station_case
    _profile = profile
    _thresholds = thresholds
    _case_one_objective = case_one_objective
    theme = Widgets.theme_for_panel()
    set_anchors_and_offsets_preset(PRESET_CENTER)
    offset_left = -404
    offset_right = 404
    offset_top = -229
    offset_bottom = 229
    add_theme_stylebox_override("panel", Widgets.surface("#2e241d", "#99805a", 1, 10))
    var spread := Widgets.row(self, 9)
    var spine := Widgets.mount(spread, "#3a2b22", "#795e43", 13)
    spine.custom_minimum_size.x = 196
    _index = Widgets.column(spine, 9)
    var heading := Widgets.text(_index, "Case ledger", 25, Widgets.AMBER)
    Widgets.typeface(heading)
    _career = Widgets.text(_index, "", 14)
    Widgets.rule(_index, Color("#795e43"))
    var case_one := Widgets.button(_index, "", _select.bind(_investigation.definition.case_number), "LedgerCase001")
    var case_two := Widgets.button(_index, "", _select.bind(Survey.CASE_ID), "LedgerCase002")
    var case_three := Widgets.button(_index, "", _select.bind(_station_case.definition.case_number), "LedgerCase003")
    for tab: Button in [case_one, case_two, case_three]:
        tab.toggle_mode = true
    _achievements = Widgets.text(_index, "", 13, Widgets.MUTED)
    _notice = Widgets.text(_index, "", 13, Widgets.RED)
    _notice.size_flags_vertical = Control.SIZE_EXPAND_FILL
    Widgets.button(_index, "Detective progression  ›", career_requested.emit, "CareerRecords")
    _close = Widgets.button(_index, "Close ledger · Esc", dismissed.emit)
    var paper := Widgets.mount(spread, "#e4cfaa", "#a0845d", 17)
    paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var body := Widgets.column(paper, 8)
    _sheet = Widgets.scroll_column(body, 7)
    _footer = Widgets.row(body, 8)
    hide()


func open() -> void:
    show()
    refresh()


func refresh() -> void:
    _refresh_career()
    var one := _index.get_node("LedgerCase001") as Button
    var two := _index.get_node("LedgerCase002") as Button
    var three := _index.get_node("LedgerCase003") as Button
    var one_id := _investigation.definition.case_number
    var three_id := _station_case.definition.case_number
    DisplayCopy.set_text(one, one_id + ("  /  Closed" if not _investigation.archived_result.is_empty() else "  /  Active"))
    DisplayCopy.set_text(two, Survey.CASE_ID + ("  /  Closed" if _survey.completed else "  /  Active"))
    DisplayCopy.set_text(three, three_id + ("  /  Closed" if not _station_case.archived_result.is_empty()
        else ("  /  Active" if _survey.completed else "  /  Locked")))
    one.set_pressed_no_signal(_active_case == one_id)
    two.set_pressed_no_signal(_active_case == Survey.CASE_ID)
    three.set_pressed_no_signal(_active_case == three_id)
    _clear_page()
    if _active_case == Survey.CASE_ID:
        _survey_page()
    elif _active_case == three_id:
        _station_page()
    else:
        _case_one_page()
    var focus: Control = _footer.get_child(0) as Control if _footer.get_child_count() else _close
    focus.grab_focus()


func _refresh_career() -> void:
    var xp := _profile.xp(_investigation, _survey, _station_case)
    var level := _profile.level(xp, _thresholds)
    DisplayCopy.set_text(_career, DisplayCopy.display("%s\nLEVEL %d  /  %d XP") % [DisplayCopy.display(Profile.RANKS[level - 1]), level, xp])
    DisplayCopy.set_text(_notice, _profile.save_notice)
    var earned := _profile.achievements(_investigation, _survey, _station_case)
    _achievements.visible = not earned.is_empty()
    DisplayCopy.set_text(_achievements, "\n".join(earned))


func _select(id: String) -> void:
    _active_case = id
    refresh()


func _survey_page() -> void:
    _heading(Survey.CASE_ID, Survey.TITLE)
    if _survey.completed:
        _copy("Filed report", _survey.report_text())
    elif _survey.deduction_confirmed:
        _copy("III  /  The Deduction", "The evidence supports your conclusion. File the report to close the case.")
        _copy("Report draft", _survey.report_text())
        Widgets.button(_footer, "File investigation report", file_report.emit, "FileSurveyReport")
    elif _survey.filed.has("relay"):
        _copy("III  /  The Deduction", "Compare the records with the physical route. Explain what Lift 04 links and cite the evidence that proves it.")
        Widgets.button(_footer, "Compare findings", _comparison, "CompareFindings")
    elif _survey.observed.has("relay"):
        _copy("II  /  The Connection", "R–04 restored the return lift. File that observation to finish tracing the route.")
    elif _survey.utility_available():
        _copy("II  /  The Connection", "The three field notes identify Maintenance. Take lift 04, trace the conduit to R–04, and file the relay observation when you return.")
    else:
        _copy("I  /  The Anomaly", Survey.BRIEF)
    if _survey.has_unfiled_notes():
        Widgets.button(_footer, "File return notes", file_notes.emit, "FileReturnNotes")
    if _survey.observed.is_empty():
        _copy("Field notes", "No observations logged. Lift 04 is beside the office entrance.")
    for id: String in Survey.RECORDS:
        if _survey.observed.has(id):
            var record: Array = Survey.RECORDS[id]
            var status := "Filed" if _survey.filed.has(id) else "Field note"
            _copy(record[0] + "  /  " + status, record[1] + "\n" + record[2])
    _copy("Passage record", _landing_record())


func _landing_record() -> String:
    var lines := PackedStringArray()
    for id: String in Destinations.ENTRIES:
        var entry: Dictionary = Destinations.ENTRIES[id]
        var status := Destinations.status(id, _profile.discovered, _survey.filed,
            _profile.completed_cases(_investigation, _survey, _station_case))
        lines.append("%s   %s   ·   %s" % [entry.floor, DisplayCopy.display(entry.name), DisplayCopy.display(Destinations.STATUS_LABELS[status])])
    return "\n".join(lines)


func _comparison() -> void:
    _clear_page()
    _heading(Survey.CASE_ID, "Compare findings")
    var choice := Widgets.choice(_sheet, Survey.THEORIES, "", "Choose a conclusion", "SurveyTheory")
    Widgets.text(_sheet, "Cite the shaft marking, the workshop record, the matching office drawer and the return circuit.", 15, Widgets.INK)
    var entries: Dictionary[String, CheckBox] = {}
    for id: String in Survey.RECORDS:
        var box := CheckBox.new()
        box.name = "CiteSurvey_" + id
        DisplayCopy.set_text(box, Survey.RECORDS[id][0])
        Widgets.keycap(box, "#382a21", "#ead6b4")
        _sheet.add_child(box)
        entries[id] = box
        box.toggled.connect(func(_checked: bool) -> void: _feedback.text = "")
    _feedback = Widgets.text(_sheet, "", 15, Color("#763c2d"))
    choice.item_selected.connect(func(_index_selected: int) -> void: _feedback.text = "")
    Widgets.button(_footer, "Check deduction", _submit_comparison.bind(choice, entries), "CheckSurveyDeduction")
    Widgets.button(_footer, "Back to notes", refresh)
    choice.grab_focus()


func _submit_comparison(choice: OptionButton, entries: Dictionary[String, CheckBox]) -> void:
    var citations: Array[String] = []
    for id: String in entries:
        if entries[id].button_pressed:
            citations.append(id)
    compare_findings.emit(str(choice.get_selected_metadata()), citations)


func show_feedback(message: String) -> void:
    DisplayCopy.set_text(_feedback, message)


func _station_page() -> void:
    var definition := _station_case.definition
    _heading(definition.case_number, definition.title)
    if not _survey.completed:
        _copy("Platform 0 · Locked", "File the completed CASE 002 report to open the next landing.")
        return
    var evidence := _station_case.evidence_ids()
    if not _station_case.archived_result.is_empty():
        _copy("Filed report", _station_case.archived_result.summary)
    elif _station_case.can_submit_report():
        _copy("IV  /  The Report", "All three deductions are supported. File the findings and their cited records.")
        Widgets.button(_footer, "File investigation report", file_station_report.emit, "FilePlatformReport")
    else:
        _copy("Briefing", definition.briefing)
        if not _station_case.has_evidence("platform_ticket"):
            _copy("I  /  The Record", "Read the hall’s records, then look along the platform for the clock and passenger ticket.")
        elif not _station_case.has_evidence("signal_register"):
            _copy("II  /  The Signal", "Follow the right-hand wall of the platform to the signal room and read its night register.")
        elif not _station_case.has_evidence("luggage_record"):
            _copy("III  /  The Missing Route", "Use the key from the night register to open the dispatch cabinet.")
        elif evidence.size() < definition.evidence.size():
            _copy("III  /  The Missing Route", "Check the hall’s departure sheet and plan, and the clock under the platform canopy, for any records still missing.")
        else:
            _copy("IV  /  The Report", "Compare the filed records to establish what happened at 02:17.")
        if evidence.size() >= 2:
            Widgets.button(_footer, "Compare station records", _station_comparison.bind(""), "ComparePlatformRecords")
    _copy("Investigation progress", DisplayCopy.display("%d / %d records filed    ·    %d / %d deductions established") % [
        evidence.size(), definition.evidence.size(), _station_case.deduction_ids().size(), definition.deductions.size()])
    for id: String in _station_case.deduction_ids():
        var deduction: Dictionary = definition.deductions[id]
        var sources := PackedStringArray()
        for source: String in _station_case.deduction_clues(id):
            sources.append(definition.evidence_name(source))
        _copy(deduction.name, DisplayCopy.display(deduction.reason) + DisplayCopy.display("\nSources  /  ") + ", ".join(sources))
    for id: String in evidence:
        var record: Dictionary = definition.evidence[id]
        _copy(record.name + "  /  Filed", record.record + "\n" + record.description + "\n" + record.significance)


func _station_comparison(message: String) -> void:
    _clear_page()
    var definition := _station_case.definition
    _heading(definition.case_number, "Compare station records")
    var line := Widgets.row(_sheet)
    var relation := Widgets.choice(line, definition.relations, "", "Choose a relationship", "PlatformRelation")
    Widgets.text(line, DisplayCopy.display("%d / %d deductions") % [_station_case.deduction_ids().size(), definition.deductions.size()], 14, BROWN)
    Widgets.text(_sheet, "Select the filed records that establish the relationship.", 15, Widgets.INK)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 7)
    grid.add_theme_constant_override("v_separation", 7)
    _sheet.add_child(grid)
    var entries: Dictionary[String, CheckBox] = {}
    for id: String in _station_case.evidence_ids():
        var item := CheckBox.new()
        item.name = "CitePlatform_" + id
        DisplayCopy.set_text(item, definition.evidence_name(id))
        item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        Widgets.keycap(item, "#382a21", "#ead6b4")
        grid.add_child(item)
        entries[id] = item
        item.toggled.connect(func(_checked: bool) -> void: _feedback.text = "")
    _feedback = Widgets.text(_sheet, message, 15, BROWN)
    relation.item_selected.connect(func(_selection: int) -> void: _feedback.text = "")
    Widgets.button(_footer, "Check connection", _submit_station_connection.bind(relation, entries), "CheckPlatformDeduction")
    Widgets.button(_footer, "Back to records", refresh)
    relation.grab_focus()


func _submit_station_connection(relation: OptionButton, entries: Dictionary[String, CheckBox]) -> void:
    var clues: Array[String] = []
    for id: String in entries:
        if entries[id].button_pressed:
            clues.append(id)
    connect_station_evidence.emit(clues, str(relation.get_selected_metadata()))


func show_station_connection(result: Dictionary) -> void:
    if not result.ok:
        _feedback.add_theme_color_override("font_color", Color("#763c2d"))
        DisplayCopy.set_text(_feedback, result.message)
    elif _station_case.can_submit_report():
        refresh()
    else:
        _refresh_career()
        _station_comparison(result.message)


func _case_one_page() -> void:
    var definition := _investigation.definition
    _heading(definition.case_number, definition.title)
    var result := _investigation.archived_result
    if not result.is_empty():
        _copy(DisplayCopy.display("Filed report  /  %d of 100") % result.score, result.summary)
        for question: Dictionary in result.questions:
            _copy(question.label, question.selected)
        _copy("Reconstructed timeline", "\n".join(result.timeline.map(
            func(event: Dictionary) -> String: return event.time + "  " + event.selected)))
    else:
        _copy("Current objective", _case_one_objective.call())
        _copy("Briefing", definition.briefing)
        if not _investigation.latest_result.is_empty():
            _copy("Report returned", DisplayCopy.display("Score %d of 100. Reopen the report at the desk to revise it.") % _investigation.latest_result.score)
    _copy("Investigation progress", DisplayCopy.display("%d / %d clues filed    ·    %d / %d deductions established") % [
        _investigation.evidence_ids().size(), definition.evidence.size(),
        _investigation.deduction_ids().size(), definition.deductions.size()])
    for id: String in _investigation.evidence_ids():
        var clue: Dictionary = definition.evidence[id]
        _copy(clue.name, clue.description + "\n" + clue.significance)
    for id: String in _investigation.deduction_ids():
        var deduction: Dictionary = definition.deductions[id]
        _copy(deduction.name, deduction.reason)


func _heading(case_id: String, title: String) -> void:
    Widgets.typeface(Widgets.text(_sheet, case_id, 13, BROWN), true)
    Widgets.typeface(Widgets.text(_sheet, title, 27, Widgets.INK))
    Widgets.rule(_sheet, Color("#aa8d64"))


func _copy(label: String, content: String) -> void:
    Widgets.text(_sheet, label, 15, BROWN)
    Widgets.text(_sheet, content, 15, Widgets.INK)


func _clear_page() -> void:
    for section: Container in [_sheet, _footer]:
        for child: Node in section.get_children():
            section.remove_child(child)
            child.queue_free()
    (_sheet.get_parent() as ScrollContainer).set_deferred("scroll_vertical", 0)
