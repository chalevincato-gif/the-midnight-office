extends VBoxContainer
class_name InterviewView

const DisplayCopy = preload("res://ui/game_locale.gd")

const Widgets = preload("res://ui/investigation_widgets.gd")

signal cue(kind: String)
signal hangup_requested

var _session: InvestigationSession
var _voice: Callable
var _speaker: Label
var _subtitle: Label
var _hint: Label
var _question: Button
var _selector: HBoxContainer
var _file: Button
var _timer: Timer
var _ids: Array
var _selected := 0
var _connected := false
var _sentences: PackedStringArray
var _question_id := ""
var _statement := ""
var _beat := -1
var speaking := false


func build(session: InvestigationSession, voice: Callable) -> void:
    _session = session
    _voice = voice
    _ids = session.definition.witness.questions.keys()
    add_theme_constant_override("separation", 5)
    var header := Widgets.row(self, 10)
    var lamp := ColorRect.new()
    lamp.color = Color("#bc8b57")
    lamp.custom_minimum_size = Vector2(6, 6)
    lamp.size_flags_vertical = SIZE_SHRINK_CENTER
    header.add_child(lamp)
    _speaker = Widgets.text(header, "", 13, Color("#d2ac77"))
    Widgets.typeface(_speaker, true)
    var end_call := Widgets.button(header, "Hang up · Esc", hangup_requested.emit, "Hangup")
    end_call.flat = true
    end_call.add_theme_font_size_override("font_size", 13)
    _subtitle = Widgets.text(self, "", 20, Color("#f5e9d6"))
    Widgets.typeface(_subtitle)
    _subtitle.custom_minimum_size.y = 48
    _subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

    _selector = Widgets.row(self, 6)
    Widgets.button(_selector, "‹", _browse.bind(-1)).custom_minimum_size.x = 30
    _question = Widgets.button(_selector, "", _ask, "AskSelectedQuestion")
    _question.size_flags_horizontal = SIZE_EXPAND_FILL
    _question.alignment = HORIZONTAL_ALIGNMENT_LEFT
    Widgets.button(_selector, "›", _browse.bind(1)).custom_minimum_size.x = 30
    _file = Widgets.button(_selector, "File admission · B", _file_admission, "Collect_witness_admission")
    Widgets.keycap(_file, "#f2d6ae", "#54402e")
    _file.hide()
    _hint = Widgets.text(self, "", 13, Color("#c5b4a0"))
    _hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _timer = Timer.new()
    _timer.one_shot = true
    _timer.timeout.connect(_next_beat)
    add_child(_timer)


func dialing() -> void:
    _connected = false
    speaking = false
    _statement = ""
    _selected = 0
    _file.hide()
    _selector.hide()
    DisplayCopy.set_text(_speaker, "WORKSHOP LINE")
    DisplayCopy.set_text(_subtitle, "Connecting…")
    DisplayCopy.set_text(_hint, "")


func answer_call() -> void:
    _connected = true
    DisplayCopy.set_text(_speaker, _session.definition.witness.name.to_upper() + "  ·  WORKSHOP LINE")
    DisplayCopy.set_text(_subtitle, "Workshop. Rowan Vale speaking.")
    _voice.call("greeting", 0)
    _selector.show()
    _update_question()
    _question.grab_focus()


func stop_call() -> void:
    _timer.stop()
    _connected = false
    speaking = false


func handle_key(key: Key) -> bool:
    match key:
        KEY_LEFT, KEY_UP:
            _browse(-1)
        KEY_RIGHT, KEY_DOWN:
            _browse(1)
        KEY_E, KEY_ENTER, KEY_KP_ENTER:
            _ask()
        KEY_SPACE:
            if speaking:
                _timer.stop()
                _next_beat()
        KEY_B:
            _file_admission()
        _:
            return false
    return true


func _browse(step: int) -> void:
    if not _connected or speaking:
        return
    _selected = posmod(_selected + step, _ids.size())
    _update_question()


func _update_question() -> void:
    var id: String = _ids[_selected]
    var entry: Dictionary = _session.definition.witness.questions[id]
    DisplayCopy.set_text(_question, _session.definition.witness_text(id, "prompt", entry.prompt))
    _question.disabled = not _session.question_available(id)
    DisplayCopy.set_text(_hint, _session.definition.witness_text(id, "hint", entry.hint) if _question.disabled else "←/→  Choose question    E  Ask")


func _ask() -> void:
    if not _connected or speaking or _question.disabled:
        return
    var id: String = _ids[_selected]
    var answer := _session.ask(id)
    if answer.is_empty():
        return
    speaking = true
    _question_id = id
    _sentences = answer.split(". ", false)
    for i in _sentences.size() - 1:
        _sentences[i] += "."
    _beat = -1
    _selector.hide()
    DisplayCopy.set_text(_speaker, "DETECTIVE")
    DisplayCopy.set_text(_subtitle, _session.definition.witness_text(id, "prompt", _session.definition.witness.questions[id].prompt))
    DisplayCopy.set_text(_hint, "Space  Advance subtitle")
    _voice.call("", 0)
    cue.emit("line")
    _timer.start(.91)


func _next_beat() -> void:
    _beat += 1
    if _beat >= _sentences.size():
        speaking = false
        var evidence: String = _session.definition.witness.questions[_question_id].get("evidence", "")
        if not evidence.is_empty():
            _statement = _question_id
            _show_admission_status()
        _selector.show()
        _update_question()
        return
    DisplayCopy.set_text(_speaker, _session.definition.witness.name.to_upper())
    DisplayCopy.set_text(_subtitle, _session.definition.witness_text(_question_id, "beat_%d" % _beat, _sentences[_beat]))
    if Widgets.Locale.has_han(_subtitle.text):
        _subtitle.add_theme_font_override("font", Widgets.Locale.chinese_font())
    else:
        Widgets.typeface(_subtitle)
    var spoken_duration: float = _voice.call(_question_id, _beat)
    var reading_time := clampf(float(_subtitle.text.length()) / 23.0 + .32, 1.18, 4.8)
    _timer.start(spoken_duration + .23 if spoken_duration > 0.0 else reading_time)


func _show_admission_status() -> void:
    var evidence: String = _session.definition.witness.questions[_statement].evidence
    var filed := _session.has_evidence(evidence)
    DisplayCopy.set_text(_file, "Admission filed" if filed else "File admission · B")
    _file.disabled = filed
    _file.show()


func _file_admission() -> void:
    if not _connected or speaking or _statement.is_empty() or _file.disabled:
        return
    if _session.record_testimony(_statement):
        _show_admission_status()
        cue.emit("file")
