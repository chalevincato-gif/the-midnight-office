extends Control

const DisplayCopy = preload("res://ui/game_locale.gd")

signal dismissed
signal ledger_requested

const Widgets = preload("res://ui/investigation_widgets.gd")
const Locale = preload("res://ui/game_locale.gd")
const WORKSHOP_PLAN := preload("res://assets/textures/workshop_route_plan.png")
const CLOSED_RECORDS := {
    "03 Nov · Key inventory": "LANDLORD CORRESPONDENCE\n\nThe landlord signed for the duplicate keys. The inventory and signatures went into the same envelope.\n\nRetention note\nKeep access records by date. A person named in a register may have received a key without using it.",
    "08 Nov · Claim photographs": "INSURANCE CORRESPONDENCE\n\nOriginal negatives returned by hand. The contact sheet stays with the signed receipt.\n\nRetention note\nDescribe what each angle actually shows. A wide shot can place an object without showing the damage.",
    "12 Nov · Address confirmation": "GENERAL CORRESPONDENCE\n\nAddress verified against the directory and confirmed in writing. Copy filed, inquiry closed.\n\nRetention note\nFile the source document alongside the follow-up rather than copying only the conclusion.",
}
const LETTER_IDS := {
    "03 Nov · Key inventory": "key_inventory",
    "08 Nov · Claim photographs": "claim_photographs",
    "12 Nov · Address confirmation": "address_confirmation",
}

var letter_action: Callable
var letter_state: Callable

var _session: InvestigationSession
var _sheet: VBoxContainer
var _index: VBoxContainer
var _title: Label
var _document_mount: PanelContainer
var _screen_face: StyleBox
var _paper_face: StyleBoxFlat
var _paper := true
var _kind := ""


func build(session: InvestigationSession, shared_theme: Theme) -> void:
    _session = session
    theme = shared_theme
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var dim := ColorRect.new()
    dim.color = Color("#100c09b0")
    add_child(dim)
    dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var panel := Widgets.mount(self, "#2c231b", "#856346", 14)
    panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    panel.offset_left = 122
    panel.offset_right = -122
    panel.offset_top = 62
    panel.offset_bottom = -62
    var shell := Widgets.column(panel, 8)
    _title = Widgets.text(shell, "", 24)
    Widgets.typeface(_title)
    var split := Widgets.row(shell, 12)
    split.size_flags_vertical = SIZE_EXPAND_FILL
    _index = Widgets.column(split, 6)
    _index.custom_minimum_size.x = 170
    _document_mount = Widgets.mount(split, "#141d1b", "#55706a", 13)
    _document_mount.size_flags_horizontal = SIZE_EXPAND_FILL
    _screen_face = _document_mount.get_theme_stylebox("panel")
    _paper_face = Widgets.surface("#e4d2ad", "#a88a60", 1, 17)
    _paper_face.border_width_left = 6
    _sheet = Widgets.scroll_column(_document_mount, 8)
    var close := Widgets.button(shell, "Put away  ·  Esc", dismissed.emit)
    close.size_flags_horizontal = SIZE_SHRINK_BEGIN
    Locale.bind(close, "text", "UI_READER_PUT_AWAY", "Put away  ·  Esc")
    hide()


func open(kind: String, selection: String = "") -> void:
    _clear(_index)
    _kind = kind
    _paper = kind != "computer"
    _document_mount.add_theme_stylebox_override("panel", _paper_face if _paper else _screen_face)
    match kind:
        "computer":
            DisplayCopy.set_text(_title, "Casework terminal")
            _option("Assignment", _session.definition.briefing)
            Widgets.button(_index, "Filed evidence", _filed)
        "old_files":
            DisplayCopy.set_text(_title, "Closed correspondence")
            for title: String in CLOSED_RECORDS:
                Widgets.button(_index, title, _closed_letter.bind(title))
            Widgets.button(_index, "Case ledger", ledger_requested.emit, "ClosedRecordsLedger")
        "workshop_plan":
            DisplayCopy.set_text(_title, "Workshop plan")
            Widgets.button(_index, "Camera coverage", _workshop_plan)
        "table_evidence":
            DisplayCopy.set_text(_title, "Working evidence folio")
            Widgets.button(_index, "Filed evidence", _filed)
    var selected := _index.get_child(0) as Button
    for button: Button in _index.get_children():
        if button.text == selection:
            selected = button
            break
    show()
    selected.pressed.emit()
    selected.grab_focus()


func is_reading(kind: String) -> bool:
    return visible and _kind == kind


func _closed_letter(title: String) -> void:
    _document(title, CLOSED_RECORDS[title])
    if not letter_action.is_valid():
        return
    var id: String = LETTER_IDS[title]
    var saved := bool(letter_state.call(id))
    var file := Widgets.button(_sheet, "Letter filed" if saved else "File letter to account",
        _file_letter.bind(title, id), "FileAccountLetter")
    file.disabled = saved


func _file_letter(title: String, id: String) -> void:
    if letter_action.call(id):
        _closed_letter(title)
    else:
        Widgets.text(_sheet, "Sign in from Office settings to file this letter.", 15, Widgets.INK)


func open_records(title: String, entries: Array[Dictionary]) -> void:
    _clear(_index)
    _kind = "office_records"
    _paper = true
    DisplayCopy.set_text(_title, title)
    _document_mount.add_theme_stylebox_override("panel", _paper_face)
    for entry: Dictionary in entries:
        var button := Widgets.button(_index, entry.title, _record.bind(entry))
        button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    show()
    var first := _index.get_child(0) as Button
    first.pressed.emit()
    first.grab_focus()


func _record(entry: Dictionary) -> void:
    var copy: String = entry.copy_provider.call() if entry.has("copy_provider") else entry.get("copy", "")
    _document(entry.get("heading", entry.title), copy)
    if entry.has("image"):
        var mount := TextureRect.new()
        mount.texture = load(entry.image)
        mount.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        mount.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        mount.custom_minimum_size.y = 196
        _sheet.add_child(mount)
    if entry.has("action"):
        var action: Callable = entry.action
        var sleeve := Widgets.button(_sheet, entry.action_text, Callable(), "RecordAction")
        sleeve.pressed.connect(func() -> void:
            if action.call():
                DisplayCopy.set_text(sleeve, entry.done_text)
                sleeve.disabled = true
                entry.copy += "\n\n" + entry.done_text
                entry.erase("action"))


func _option(title: String, copy: String) -> void:
    var button := Widgets.button(_index, title, _document.bind(title, copy))
    button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _document(title: String, copy: String) -> void:
    _clear(_sheet)
    var heading := Widgets.text(_sheet, title, 21, Color("#38291d") if _paper else Color("#aad7bd"))
    Widgets.typeface(heading, not _paper)
    Widgets.rule(_sheet, Color("#a98a61") if _paper else Color("#54645a"))
    if not copy.is_empty():
        var text := Widgets.text(_sheet, copy, 17, Color("#3d3025") if _paper else Color("#bbdbc9"))
        Widgets.typeface(text, not _paper)


func _workshop_plan() -> void:
    _document("Security export locations", "")
    var printout := TextureRect.new()
    printout.texture = WORKSHOP_PLAN
    printout.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    printout.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    printout.custom_minimum_size.y = 226.0
    _sheet.add_child(printout)
    Widgets.text(_sheet, "Use the camera numbers to orient the three workshop exports.", 16, Color("#3d3025"))


func _filed() -> void:
    _document("Filed evidence", "No observations filed yet." if _session.evidence_ids().is_empty() else "")
    for id: String in _session.evidence_ids():
        var evidence: Dictionary = _session.definition.evidence[id]
        Widgets.text(_sheet, evidence.name, 17, Color("#38291d") if _paper else Color("#add8bf"))
        Widgets.text(_sheet, evidence.description, 15, Color("#3d3025") if _paper else Color("#c5d8cf"))
        Widgets.rule(_sheet, Color("#a98a61") if _paper else Color("#4b5d54"))


func _clear(node: Node) -> void:
    for child in node.get_children():
        node.remove_child(child)
        child.queue_free()
