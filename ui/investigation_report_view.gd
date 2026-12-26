extends HBoxContainer
class_name InvestigationReportView

const DisplayCopy = preload("res://ui/game_locale.gd")

signal submitted

const Widgets = preload("res://ui/investigation_widgets.gd")

var session: InvestigationSession
var first_control: Control
var _submit: Button
var _readiness: Label


func build(investigation: InvestigationSession) -> void:
    session = investigation
    add_theme_constant_override("separation", 22)
    var fields := Widgets.column(self, 5)
    fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var scroll := Widgets.scroll_column(fields, 4)
    _build_conclusions(scroll)
    _build_timeline(scroll)

    var supporting := Widgets.column(self, 6)
    supporting.custom_minimum_size.x = 342
    Widgets.text(supporting, "Supporting evidence", 18, Widgets.AMBER)
    Widgets.text(supporting, "Cite the filed clues that support your answers.", 15, Widgets.MUTED)
    var citations := Widgets.scroll_column(supporting, 4)
    if session.evidence_ids().is_empty():
        Widgets.text(citations, "Your evidence file is empty.", 15, Widgets.MUTED)
    for id: String in session.evidence_ids():
        var check := CheckBox.new()
        check.name = "Citation_" + id
        DisplayCopy.set_text(check, session.definition.evidence_name(id))
        check.button_pressed = session.report_citations.has(id)
        check.toggled.connect(_set_citation.bind(id))
        citations.add_child(check)
    Widgets.divider(supporting)
    _readiness = Widgets.text(supporting, "", 14, Widgets.MUTED)
    _submit = Widgets.button(supporting, "Submit investigation report", _on_submit, "SubmitReport")
    _refresh_submit()


func _build_conclusions(parent: VBoxContainer) -> void:
    for id: String in session.definition.solution.questions:
        var question: Dictionary = session.definition.solution.questions[id]
        Widgets.text(parent, question.label, 15, Widgets.AMBER)
        var choice := Widgets.choice(parent, question.options, session.report_answers.get(id, ""), "Choose an answer", "Answer_" + id)
        if first_control == null:
            first_control = choice
        choice.item_selected.connect(_answer_selected.bind(choice, id))


func _build_timeline(parent: VBoxContainer) -> void:
    Widgets.text(parent, "Reconstruct the sequence from earliest to latest", 15, Widgets.AMBER)
    var labels := {}
    for id: String in session.definition.solution.timeline_items:
        labels[id] = session.definition.solution.timeline_items[id].label
    for index: int in session.report_timeline.size():
        var choice := Widgets.choice(parent, labels, session.report_timeline[index],
            DisplayCopy.display("%d. Choose an event") % (index + 1), "Timeline_%d" % index)
        choice.item_selected.connect(_timeline_selected.bind(choice, index))


func _answer_selected(index: int, choice: OptionButton, id: String) -> void:
    session.report_answers[id] = choice.get_item_metadata(index)
    _refresh_submit()


func _timeline_selected(index: int, choice: OptionButton, slot: int) -> void:
    session.report_timeline[slot] = choice.get_item_metadata(index)
    _refresh_submit()


func _set_citation(selected: bool, id: String) -> void:
    if selected:
        if not session.report_citations.has(id):
            session.report_citations.append(id)
    else:
        session.report_citations.erase(id)


func _refresh_submit() -> void:
    _submit.disabled = not session.can_submit_report()
    DisplayCopy.set_text(_readiness, "Submitting reveals the solution. You can review and revise your report.")
    if _submit.disabled:
        DisplayCopy.set_text(_readiness, "Answer all three questions and use each event once to enable submission.")


func _on_submit() -> void:
    if not session.submit_report().is_empty():
        submitted.emit()


static func display_result(parent: VBoxContainer, session_data: InvestigationSession) -> void:
    var result := session_data.latest_result
    var docket := Widgets.mount(parent, "#ddc7a1", "#a58963", 13)
    docket.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var split := Widgets.row(docket, 18)
    var ledger := Widgets.mount(split, "#c4a77f", "#a0825c", 13)
    var summary := Widgets.column(ledger, 7)
    summary.custom_minimum_size.x = 258
    var mark := Widgets.text(summary, "REVIEWED  /  CASE RECORD", 13, Widgets.OXBLOOD)
    Widgets.typeface(mark, true)
    var score := Widgets.text(summary, "%d / 100" % result.score, 43, Widgets.INK)
    Widgets.typeface(score)
    Widgets.rule(summary, Color("#92734f"))
    for part: Dictionary in result.parts:
        Widgets.text(summary, "%s   %d / %d" % [DisplayCopy.display(part.label), part.earned, part.maximum], 15, Widgets.INK)
    Widgets.rule(summary, Color("#92734f"))
    if result.missing.is_empty():
        Widgets.text(summary, "All evidence filed.", 15, Widgets.INK)
    else:
        Widgets.text(summary, "Unfiled evidence", 15, Widgets.OXBLOOD)
        var missing := Widgets.scroll_column(summary, 5)
        for id: String in result.missing:
            var entry: Dictionary = session_data.definition.evidence[id]
            Widgets.text(missing, "%s  /  %s" % [entry.name, entry.location], 14, Widgets.OXBLOOD)

    var detail := Widgets.scroll_column(split, 6)
    var heading := Widgets.text(detail, "Findings", 28, Widgets.INK)
    Widgets.typeface(heading)
    var account := Widgets.text(detail, result.summary, 18, Widgets.INK)
    Widgets.typeface(account)
    Widgets.rule(detail, Color("#a68c64"))
    Widgets.text(detail, "Submitted conclusions", 17, Widgets.OXBLOOD)
    for item: Dictionary in result.questions:
        var text := "%s  %s\n%s" % [DisplayCopy.display("Correct." if item.correct else "Incorrect."),
            DisplayCopy.display(item.label), DisplayCopy.display(item.selected)]
        if not item.correct:
            text += "\n" + DisplayCopy.display("Expected: ") + DisplayCopy.display(str(item.expected))
        Widgets.text(detail, text, 15, Widgets.INK if item.correct else Widgets.OXBLOOD)
    Widgets.text(detail, "Actual sequence", 17, Widgets.OXBLOOD)
    for index: int in result.timeline.size():
        var slot: Dictionary = result.timeline[index]
        var text := "%s  %s" % [slot.time, DisplayCopy.display(slot.expected)]
        text += DisplayCopy.display("  /  Correct") if slot.correct else DisplayCopy.display("\nYour slot %d: %s") % [index + 1, DisplayCopy.display(slot.selected)]
        Widgets.text(detail, text, 15, Widgets.INK if slot.correct else Widgets.OXBLOOD)
    Widgets.text(detail, "Evidence support", 17, Widgets.OXBLOOD)
    for item: Dictionary in result.support:
        var text := "%s  %s" % [DisplayCopy.display("Supported." if item.correct else "Needs support."),
            DisplayCopy.display(item.label)]
        if not item.correct:
            text += " " + DisplayCopy.display(str(item.hint))
        Widgets.text(detail, text, 15, Widgets.INK if item.correct else Widgets.OXBLOOD)
