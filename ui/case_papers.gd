extends VBoxContainer

const DisplayCopy = preload("res://ui/game_locale.gd")

const Widgets = preload("res://ui/investigation_widgets.gd")
const Photo = preload("res://ui/case_photo.gd")

signal cue(kind: String)
signal document_gesture(clip: String)
signal report_requested
signal result_requested

var first_control: Control
var session: InvestigationSession
var station_id: String
var _workspace: VBoxContainer
var _folder: PanelContainer
var _briefing: Label
var _case_title: Label
var _selected := ""
var _compare := false
var _ids: Array[String]
var _tabs: Dictionary[String, Button] = {}
var _compare_button: Button


func build(data: InvestigationSession, station: String) -> void:
    session = data
    station_id = station
    _ids = session.definition.documents_at(station)
    add_theme_constant_override("separation", 10)
    if station == "main_desk":
        _desk()
    else:
        _archive()


func _desk() -> void:
    var split := Widgets.row(self, 16)
    split.size_flags_vertical = SIZE_EXPAND_FILL
    _folder = Widgets.mount(split, "#a7804f", "#c5a16d", 21)
    _folder.size_flags_horizontal = SIZE_EXPAND_FILL
    var cover := Widgets.column(_folder, 11)
    var stamp := Widgets.text(cover, DisplayCopy.display(session.definition.case_number) + "    /    " + DisplayCopy.display("ASSIGNMENT"), 15, Widgets.INK)
    Widgets.typeface(stamp, true)
    Widgets.rule(cover, Color("#674d35"))
    _case_title = Widgets.text(cover, session.definition.title, 37, Widgets.INK)
    Widgets.typeface(_case_title)
    _briefing = Widgets.text(cover, session.definition.briefing, 18, Widgets.INK)
    Widgets.typeface(_briefing)
    _workspace = _paper_workspace(split, "#35251e", "#74533b", 15)
    var spacer := Control.new()
    spacer.size_flags_vertical = SIZE_EXPAND_FILL
    cover.add_child(spacer)
    Widgets.rule(cover, Color("#674d35"))
    var actions := Widgets.row(cover, 8)
    var report := Widgets.button(actions, "Write report", report_requested.emit, "WriteReport")
    Widgets.keycap(report, "#2b2119", "#d6b784")
    first_control = report
    if not session.latest_result.is_empty():
        var result := Widgets.button(actions, "Last result", result_requested.emit, "LastResult")
        Widgets.keycap(result, "#2b2119", "#d6b784")
    _desk_enclosure()


func _desk_enclosure() -> void:
    _clear_workspace()
    _folder.size_flags_stretch_ratio = 1.0
    _case_title.add_theme_font_size_override("font_size", 37)
    _briefing.add_theme_font_size_override("font_size", 18)
    if _ids.is_empty():
        return
    var id := _ids[0]
    var entry: Dictionary = session.definition.evidence[id]
    var print_mount := Widgets.mount(_workspace, "#d6bd95", "#e1cfae", 11)
    print_mount.size_flags_vertical = SIZE_EXPAND_FILL
    var layout := Widgets.column(print_mount, 9)
    var heading := Widgets.text(layout, "CLIENT ENCLOSURE", 13, Widgets.OXBLOOD)
    Widgets.typeface(heading, true)
    if entry.has("frame"):
        var picture := TextureRect.new()
        picture.texture = load(entry.frame) as Texture2D
        picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        picture.size_flags_vertical = SIZE_EXPAND_FILL
        layout.add_child(picture)
    var name_label := Widgets.text(layout, entry.name, 22, Widgets.INK)
    Widgets.typeface(name_label)
    var lift := Widgets.button(layout, "Lift print  →", _open_photo.bind(id), "Document_" + id)
    Widgets.keycap(lift, "#2e221b", "#e5c79b")
    first_control = lift
    for index in range(1, _ids.size()):
        var other := _ids[index]
        Widgets.keycap(Widgets.button(layout, session.definition.evidence_name(other), _open_photo.bind(other), "Document_" + other), "#2e221b", "#e5c79b")


func _open_photo(id: String) -> void:
    cue.emit("paper")
    document_gesture.emit("Pickup")
    _clear_workspace()
    _folder.size_flags_stretch_ratio = 0.67
    _case_title.add_theme_font_size_override("font_size", 30)
    _briefing.add_theme_font_size_override("font_size", 17)
    var entry: Dictionary = session.definition.evidence[id]
    var mat := Widgets.mount(_workspace, "#dcc4a0", "#e9d6b4", 9)
    mat.size_flags_vertical = SIZE_EXPAND_FILL
    var layout := Widgets.column(mat, 6)
    var caption := Widgets.text(layout, session.definition.evidence_name(id), 23, Widgets.INK)
    Widgets.typeface(caption)
    if entry.has("frame"):
        var photo := Photo.new()
        photo.picture = load(entry.frame) as Texture2D
        photo.custom_minimum_size.y = 110
        photo.size_flags_vertical = SIZE_EXPAND_FILL
        layout.add_child(photo)
        var controls := Widgets.row(layout, 6)
        for step: float in [-0.35, 0.35]:
            Widgets.keycap(Widgets.button(controls, "−" if step < 0 else "+", photo.change_zoom.bind(step)), "#30251e", "#e9d0a6")
        Widgets.keycap(Widgets.button(controls, "Mark detail", func() -> void:
            photo.mark_detail()
            document_gesture.emit("Inspect"), "InspectPhotoDetail"), "#30251e", "#e9d0a6")
        Widgets.text(controls, "Wheel zoom · Drag to pan", 13, Widgets.INK)
    var note := Widgets.text(layout, session.definition.evidence_text(id, "description"), 16, Widgets.INK)
    Widgets.typeface(note)
    var actions := Widgets.row(layout, 7)
    _record(actions, id)
    Widgets.keycap(Widgets.button(actions, "Set print down", _put_down), "#30251e", "#dcc4a0")
    Widgets.reveal(mat)


func _put_down() -> void:
    cue.emit("paper")
    document_gesture.emit("PutDown")
    _desk_enclosure()
    first_control.grab_focus()


func _archive() -> void:
    var rail := Widgets.mount(self, "#443c31", "#8b7659", 8)
    var tabs := Widgets.row(rail, 8)
    for id: String in _ids:
        var tab := Widgets.button(tabs, session.definition.evidence_name(id), _lift_record.bind(id), "Document_" + id)
        Widgets.keycap(tab, "#30251c", "#cfb083")
        _tabs[id] = tab
        if first_control == null:
            first_control = tab
    _compare_button = Widgets.button(tabs, "Compare records", _toggle_compare, "CompareRecords")
    _compare_button.disabled = _ids.size() < 2
    _workspace = _paper_workspace(self, "#272522", "#6b624e", 18)
    if _ids.is_empty():
        Widgets.text(_workspace, "This drawer is empty.", 18)
        return
    var unopened := Widgets.mount(_workspace, "#b49161", "#ccb286", 24)
    unopened.size_flags_vertical = SIZE_EXPAND_FILL
    var index := Widgets.column(unopened, 12)
    var spine := Widgets.text(index, "WORKSHOP FILES", 16, Widgets.INK)
    Widgets.typeface(spine, true)
    Widgets.rule(index, Color("#725137"))
    var hint := Widgets.text(index, "Pull a folder by its tab.", 28, Widgets.INK)
    Widgets.typeface(hint)
    for id: String in _ids:
        Widgets.text(index, "—  " + session.definition.evidence_name(id), 18, Widgets.INK)


func _lift_record(id: String) -> void:
    cue.emit("paper")
    document_gesture.emit("Inspect")
    _selected = id
    _show_records()


func _toggle_compare() -> void:
    cue.emit("paper")
    _compare = not _compare
    if _selected.is_empty():
        _selected = _ids[0]
    _show_records()


func _show_records() -> void:
    _clear_workspace()
    var spread := Widgets.row(_workspace, 14)
    spread.size_flags_vertical = SIZE_EXPAND_FILL
    for id: String in _tabs:
        Widgets.keycap(_tabs[id], "#30251c", "#f0d6a7" if id == _selected else "#b9986e")
    DisplayCopy.set_text(_compare_button, "Single record" if _compare else "Compare records")
    if _compare:
        var companion := _ids[1] if _selected == _ids[0] else _ids[0]
        for id: String in _ids:
            if id == _selected or id == companion:
                _record_sheet(spread, id)
    else:
        _record_sheet(spread, _selected)
    Widgets.reveal(spread)


func _record_sheet(parent: Node, id: String) -> void:
    var entry: Dictionary = session.definition.evidence[id]
    var paper := Widgets.mount(parent, "#e3cfaa", "#bca078", 17)
    paper.size_flags_horizontal = SIZE_EXPAND_FILL
    var sheet := Widgets.column(paper, 8)
    var location: String = entry.location.get_slice(" / ", 1)
    var date := session.definition.clock_text(entry.time) if entry.has("time") else ""
    var line := Widgets.text(sheet, "%s     %s" % [location.to_upper(), date], 14, Widgets.OXBLOOD)
    Widgets.typeface(line, true)
    Widgets.rule(sheet, Color("#ae8e68"))
    var title := Widgets.text(sheet, session.definition.evidence_name(id), 29, Widgets.INK)
    Widgets.typeface(title)
    var page := Widgets.scroll_column(sheet, 7)
    var body := Widgets.text(page, session.definition.evidence_text(id, "description"), 17, Widgets.INK)
    Widgets.typeface(body)
    if entry.has("frame"):
        var picture := TextureRect.new()
        picture.texture = load(entry.frame) as Texture2D
        picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        picture.custom_minimum_size.y = 135
        page.add_child(picture)
    Widgets.rule(sheet, Color("#ae8e68"))
    _record(sheet, id)


func _record(parent: Node, id: String) -> void:
    var action := Widgets.button(parent, "File as evidence", Callable(), "Collect_" + id)
    Widgets.keycap(action, "#f3ddba", "#774538")
    if session.has_evidence(id):
        DisplayCopy.set_text(action, "Filed in case notes")
        action.disabled = true
    action.pressed.connect(func() -> void:
        if session.collect_document(station_id, id):
            DisplayCopy.set_text(action, "Filed in case notes")
            action.disabled = true
            cue.emit("file"))


func _paper_workspace(parent: Node, color: String, edge: String, inset: int) -> VBoxContainer:
    var surface := Widgets.mount(parent, color, edge, inset)
    surface.size_flags_horizontal = SIZE_EXPAND_FILL
    surface.size_flags_vertical = SIZE_EXPAND_FILL
    return Widgets.column(surface, 8)


func _clear_workspace() -> void:
    for child in _workspace.get_children():
        _workspace.remove_child(child)
        child.queue_free()
