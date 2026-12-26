extends Control

const DisplayCopy = preload("res://ui/game_locale.gd")

signal dismissed
signal cue(kind: String)

const Widgets = preload("res://ui/investigation_widgets.gd")
const Locale = preload("res://ui/game_locale.gd")
const Destinations = preload("res://scripts/expedition/destinations.gd")
const Atlas = preload("res://ui/passage_atlas.gd")
const Profile = preload("res://scripts/casework/detective_profile.gd")
const PassageFile = preload("res://scripts/casework/passage_file.gd")
const Survey = preload("res://scripts/expedition/survey_records.gd")
const SURVEY_INK := Color("#31554e")
const BROWN := Color("#6e5138")

var _office: DetectiveOffice
var _file: PassageFile
var _cork: Texture2D
var _body: VBoxContainer
var _tabs: Dictionary[String, Button] = {}
var _detail: VBoxContainer
var _atlas: Atlas
var _destination := Destinations.HUB
var _pins: Dictionary[String, Button] = {}
var _selected: Array[String] = []
var _comparison: VBoxContainer
var _feedback: Label
var _board_status: Label
var _mark: LineEdit
var _show_findings := false
var _case_filter := ""
var _case_tabs: Dictionary[String, Button] = {}
var _record_list: VBoxContainer
var _book: PanelContainer
var _reveal: Tween


func build(office: DetectiveOffice, cork: Texture2D) -> void:
    _office = office
    _cork = cork
    _file = office.profile.passage_file
    theme = Widgets.theme_for_panel()
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var shade := ColorRect.new()
    shade.color = Color("#18140ee8")
    add_child(shade)
    shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _book = Widgets.mount(self, "#30241b", "#97764c", 13)
    _book.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _book.offset_left = 22
    _book.offset_right = -22
    _book.offset_top = 17
    _book.offset_bottom = -17
    var shell := Widgets.column(_book, 10)
    var shelf := Widgets.row(shell, 8)
    for tab: Array in [["atlas", "Passage Atlas"], ["board", "Evidence wall"],
            ["file", "The Passage File"], ["career", "Detective progression"]]:
        var button := Widgets.button(shelf, tab[1], _page.bind(tab[0]), "Hub_" + tab[0])
        Locale.bind(button, "text", "UI_" + str(tab[0]).to_upper(), tab[1])
        button.toggle_mode = true
        _tabs[tab[0]] = button
    var spacer := Control.new()
    spacer.size_flags_horizontal = SIZE_EXPAND_FILL
    shelf.add_child(spacer)
    var close := Widgets.button(shelf, "Close · Esc", dismissed.emit, "CloseCasework")
    Locale.bind(close, "text", "UI_CLOSE", "Close · Esc")
    _body = Widgets.column(shell, 8)
    _body.size_flags_vertical = SIZE_EXPAND_FILL
    hide()


func open(page: String) -> void:
    _tabs.file.disabled = not _file.is_open()
    DisplayCopy.set_text(_tabs.file, "Opens after CASE 003 is filed" if _tabs.file.disabled else "", "tooltip_text")
    show()
    _page(page)
    _tabs[page].grab_focus()
    if _reveal and _reveal.is_valid():
        _reveal.kill()
    _book.modulate.a = .56
    _reveal = create_tween()
    _reveal.tween_property(_book, "modulate:a", 1.0, .18)


func _page(id: String) -> void:
    if id == "file" and not _file.is_open():
        return
    _clear(_body)
    for tab: String in _tabs:
        _tabs[tab].set_pressed_no_signal(tab == id)
    match id:
        "atlas":
            _draw_atlas()
        "board":
            _draw_board()
        "file":
            _draw_file()
        "career":
            _draw_career()
    cue.emit("paper")


func _draw_atlas() -> void:
    var spread := Widgets.row(_body, 11)
    spread.size_flags_vertical = SIZE_EXPAND_FILL
    _atlas = Atlas.new()
    _atlas.name = "LandingSurvey"
    _atlas.size_flags_vertical = SIZE_EXPAND_FILL
    _atlas.size_flags_horizontal = SIZE_EXPAND_FILL
    _atlas.custom_minimum_size.x = 502
    spread.add_child(_atlas)
    var sheet := Widgets.mount(spread, "#edd9b3", "#a0845d", 17)
    sheet.custom_minimum_size.x = 355
    _detail = Widgets.scroll_column(sheet, 8)
    var discoveries := _office.profile.discovered
    var routes := Destinations.atlas_routes(discoveries, _office.fieldwork.survey, _closed_cases())
    _atlas.chart(discoveries, routes, _destination, _rank() >= 4)
    _atlas.destination_selected.connect(_select_destination)
    _select_destination(_destination, false)


func _select_destination(id: String, play_sound := true) -> void:
    _destination = id
    _atlas.select_pin(id)
    _clear(_detail)
    var entry: Dictionary = Destinations.ENTRIES[id]
    var closed := _closed_cases()
    var status := Destinations.status(id, _office.profile.discovered, _office.fieldwork.survey.filed, closed)
    var name: String = entry.get("atlas_name", entry.name)
    _caption(_detail, entry.floor + "  /  " + ("HUB" if id == Destinations.HUB else "LANDING"))
    _headline(_detail, name)
    var investigation := "Investigation complete" if status == Destinations.Status.COMPLETED else "Investigation open"
    if id == Destinations.HUB:
        investigation = "Office casework filed" if entry.cases.all(closed.has) else "Active casework"
    Widgets.text(_detail, investigation, 14, SURVEY_INK)
    Widgets.text(_detail, entry.description, 16, Widgets.INK)
    Widgets.rule(_detail, BROWN)
    _caption(_detail, "CASE RECORDS")
    var titles := _file.titles()
    for case_id: String in entry.cases:
        if titles.has(case_id):
            Widgets.text(_detail, "%s  ·  %s\n%s" % [case_id, "Filed" if closed.has(case_id) else "Open",
                titles[case_id]], 14, Widgets.INK)
    _caption(_detail, "KNOWN CONNECTIONS")
    var connections := 0
    for route: Dictionary in Destinations.atlas_routes(_office.profile.discovered, _office.fieldwork.survey, closed):
        if id not in [route.from, route.to]:
            continue
        connections += 1
        var other_id: String = route.to if id == route.from else route.from
        var other: Dictionary = Destinations.ENTRIES[other_id]
        Widgets.text(_detail, "%s  ·  %s" % [other.get("atlas_name", other.name),
            "Confirmed" if route.confirmed else "Unresolved"], 14, Widgets.INK)
        if id != Destinations.HUB:
            Widgets.text(_detail, entry.atlas_open if route.confirmed else entry.atlas_pending, 14, BROWN)
    if connections == 0:
        Widgets.text(_detail, "Further stops are added as you visit them.", 14, BROWN)
    _caption(_detail, "DISCOVERED EVIDENCE")
    var records := _file.records()
    var found := 0
    for key: String in records:
        var office_record := id == Destinations.HUB and key.begins_with(_office.investigation.definition.case_number + "/")
        var survey_record: bool = key.begins_with(Survey.CASE_ID + "/") and key.get_slice("/", 1) in entry.findings
        if office_record or survey_record or records[key].get("station") == id:
            found += 1
            var review := Widgets.button(_detail, records[key].name + "  ›", _open_record.bind(key))
            Widgets.keycap(review, "#392b20", "#ddc397")
    if found == 0:
        Widgets.text(_detail, "No records collected here yet.", 14, BROWN)
    if play_sound:
        cue.emit("pin")


func _open_record(key: String) -> void:
    _selected.assign([key])
    _case_filter = key.get_slice("/", 0)
    _show_findings = false
    _page("board")
    _pins[key].grab_focus()


func _draw_board() -> void:
    var spread := Widgets.row(_body, 10)
    spread.size_flags_vertical = SIZE_EXPAND_FILL
    var index := Widgets.mount(spread, "#453022", "#987247", 10)
    index.custom_minimum_size.x = 254
    var rail := Widgets.column(index, 8)
    var heading := Widgets.text(rail, "Pinned records", 23, Widgets.CREAM)
    Widgets.typeface(heading)
    var tabs := Widgets.row(rail, 4)
    var titles := _file.titles()
    if not titles.has(_case_filter):
        _case_filter = titles.keys().front()
    _case_tabs.clear()
    for id: String in titles:
        var tab := Widgets.button(tabs, id, _show_records.bind(id), "Records" + id.get_slice(" ", 1))
        tab.add_theme_font_size_override("font_size", 12)
        tab.toggle_mode = true
        tab.size_flags_horizontal = SIZE_EXPAND_FILL
        _case_tabs[id] = tab
    _record_list = Widgets.scroll_column(rail, 5)
    _show_records(_case_filter)
    var wall := Widgets.mount(spread, "#775236", "#987247", 11)
    wall.size_flags_horizontal = SIZE_EXPAND_FILL
    if _cork:
        var cork := StyleBoxTexture.new()
        cork.texture = _cork
        cork.modulate_color = Color("#b49275")
        for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
            cork.set_content_margin(side, 11)
        wall.add_theme_stylebox_override("panel", cork)
    var workspace := Widgets.column(wall, 8)
    var bar := Widgets.row(workspace)
    _board_status = Widgets.text(bar, "", 14, Color("#ffebc8"))
    _board_status.add_theme_color_override("font_outline_color", Color("#442b1c"))
    _board_status.add_theme_constant_override("outline_size", 4)
    Widgets.button(bar, "Review deductions", _toggle_findings, "ReviewDeductions")
    _comparison = Widgets.column(workspace, 8)
    _comparison.size_flags_vertical = SIZE_EXPAND_FILL
    _refresh_comparison()


func _show_records(id: String) -> void:
    _case_filter = id
    _clear(_record_list)
    _pins.clear()
    for case_id: String in _case_tabs:
        _case_tabs[case_id].set_pressed_no_signal(case_id == id)
    Widgets.text(_record_list, _file.titles()[id], 16, Widgets.CREAM)
    var entries := _file.records()
    for key: String in entries:
        if key.get_slice("/", 0) != id:
            continue
        var pin := Widgets.button(_record_list, entries[key].name, _pin.bind(key), "Pin_" + key.get_slice("/", 1))
        pin.toggle_mode = true
        pin.set_pressed_no_signal(_selected.has(key))
        pin.clip_text = true
        DisplayCopy.set_text(pin, entries[key].name, "tooltip_text")
        pin.custom_minimum_size.y = 31
        pin.add_theme_font_size_override("font_size", 14)
        Widgets.keycap(pin, "#33231b", "#e1caa2")
        _pins[key] = pin
    if _pins.is_empty():
        Widgets.text(_record_list, "No records collected", 13, Widgets.MUTED)


func _pin(key: String) -> void:
    if _selected.has(key):
        _selected.erase(key)
    else:
        if _selected.size() == 2:
            _selected.pop_back()
        _selected.append(key)
    _show_findings = false
    cue.emit("pin")
    _refresh_comparison()


func _toggle_findings() -> void:
    _show_findings = not _show_findings
    _refresh_comparison()


func _refresh_comparison() -> void:
    _clear(_comparison)
    for key: String in _pins:
        _pins[key].set_pressed_no_signal(_selected.has(key))
    var linked := _file.confirmed_links()
    DisplayCopy.set_text(_board_status, DisplayCopy.display("%d tied  ·  %d unresolved comparisons") % [linked.size(), _file.available_links().size() - linked.size()])
    if _show_findings:
        var sheet := Widgets.mount(_comparison, "#ecd7af", "#a0845d", 16)
        sheet.size_flags_vertical = SIZE_EXPAND_FILL
        var notes := Widgets.scroll_column(sheet, 8)
        _headline(notes, "Established deductions")
        _linked_notes(notes)
        for case_id: String in _file.titles():
            for title: String in _file.deductions(case_id):
                _caption(notes, case_id + "  /  " + title)
                Widgets.text(notes, _file.deductions(case_id)[title], 15, Widgets.INK)
        return
    var tied: Dictionary = {}
    for id: String in linked:
        var link: Dictionary = PassageFile.LINKS[id]
        if InvestigationSession.matches_recipe(_selected, link.records):
            tied = link
    if not tied.is_empty():
        var thread_strip := Control.new()
        thread_strip.custom_minimum_size.y = 13
        thread_strip.mouse_filter = MOUSE_FILTER_IGNORE
        _comparison.add_child(thread_strip)
        thread_strip.draw.connect(func() -> void:
            var left := Vector2(thread_strip.size.x * .22, 4)
            var right := Vector2(thread_strip.size.x * .78, 4)
            thread_strip.draw_polyline(PackedVector2Array([left, Vector2(thread_strip.size.x * .5, 11), right]),
                Color("#772c25"), 2.5, true)
            thread_strip.draw_circle(left, 4, Color("#f0c38c"))
            thread_strip.draw_circle(right, 4, Color("#f0c38c")))
    var spread := Widgets.row(_comparison, 8)
    spread.size_flags_vertical = SIZE_EXPAND_FILL
    var records := _file.records()
    for index in 2:
        var sheet := Widgets.mount(spread, "#eddbb9", "#ac8b60", 13)
        sheet.custom_minimum_size.x = 263
        sheet.size_flags_horizontal = SIZE_EXPAND_FILL
        var paper := Widgets.scroll_column(sheet, 8)
        if index >= _selected.size():
            _caption(paper, "FIRST RECORD" if index == 0 else "SECOND RECORD")
            _headline(paper, "Pin a record")
            Widgets.text(paper, "Choose a collected record from the index." if index == 0 else
                "Choose a record from another case, then transcribe the marking shared by both.", 16, BROWN)
            continue
        var key := _selected[index]
        var record: Dictionary = records[key]
        _caption(paper, key.get_slice("/", 0))
        _headline(paper, record.name, 22)
        Widgets.text(paper, record.get("location", ""), 13, BROWN)
        Widgets.rule(paper, BROWN)
        if record.has("frame"):
            var photo := TextureRect.new()
            photo.texture = load(record.frame)
            photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            photo.custom_minimum_size.y = 110
            paper.add_child(photo)
        Widgets.text(paper, record.get("record", record.description), 16, Widgets.INK)
        if record.has("record"):
            Widgets.text(paper, record.description, 14, BROWN)
    var thread := Widgets.mount(_comparison, "#422c22", "#a67b51", 9)
    var work := Widgets.column(thread, 5)
    var match_row := Widgets.row(work, 7)
    _mark = LineEdit.new()
    _mark.name = "SharedMark"
    DisplayCopy.set_text(_mark, "Transcribe the shared marking", "placeholder_text")
    _mark.max_length = 40
    _mark.editable = _selected.size() == 2
    _mark.size_flags_horizontal = SIZE_EXPAND_FILL
    _mark.text_submitted.connect(func(_submitted: String) -> void: _tie())
    match_row.add_child(_mark)
    var tie := Widgets.button(match_row, "Tie thread", _tie, "TieThread")
    tie.disabled = _selected.size() != 2
    _feedback = Widgets.text(work, "Compare the original records before tying a thread.", 14, Widgets.CREAM)
    if not tied.is_empty():
        DisplayCopy.set_text(_feedback, DisplayCopy.display("THREAD TIED  ·  ") + DisplayCopy.display(tied.finding))
        DisplayCopy.set_text(_mark, tied.mark)
        _mark.editable = false
        tie.disabled = true


func _tie() -> void:
    var result := _file.propose_link(_selected, _mark.text)
    if result.ok:
        if result.new:
            cue.emit("deduction")
        _refresh_comparison()
        _case_tabs[_case_filter].grab_focus()
    else:
        DisplayCopy.set_text(_feedback, result.message)
        cue.emit("paper")


func _draw_file() -> void:
    var spread := Widgets.row(_body, 11)
    spread.size_flags_vertical = SIZE_EXPAND_FILL
    var folio := Widgets.mount(spread, "#e9d0a8", "#a78054", 22)
    folio.size_flags_horizontal = SIZE_EXPAND_FILL
    var paper := Widgets.scroll_column(folio, 11)
    _caption(paper, "PRIVATE INVESTIGATION  /  OPEN")
    _headline(paper, "The Passage File", 36)
    Widgets.rule(paper, BROWN)
    _caption(paper, "ON THE RECORD")
    Widgets.text(paper, "Lift 04 reaches landings outside the building plan. Closing the Maintenance relay restored its return circuit.", 17, Widgets.INK)
    Widgets.text(paper, "At Marrow Fen, the station stamped a departure at 02:17 while the signal register recorded the line blocked. The transfer ledger records a valise.", 17, Widgets.INK)
    _caption(paper, "CROSS-CASE FINDINGS")
    _linked_notes(paper)
    var margin := Widgets.mount(spread, "#392b22", "#8c6847", 17)
    margin.custom_minimum_size.x = 325
    var notes := Widgets.scroll_column(margin, 12)
    var heading := Widgets.text(notes, "Still open", 26, Widgets.AMBER)
    Widgets.typeface(heading)
    for question: String in ["Why does Lift 04 reach rooms outside the building plan?",
            "Who copied the maintenance records, and why do route marks recur?",
            "Who designed the network?", "What happened to the passengers and objects in transit?"]:
        Widgets.rule(notes, Color("#76543a"))
        Widgets.text(notes, question, 16)
    Widgets.button(notes, "Compare the source records  ›", _page.bind("board"), "FileToBoard")


func _linked_notes(paper: VBoxContainer) -> void:
    var linked := _file.confirmed_links()
    if linked.is_empty():
        Widgets.text(paper, "Cross-case findings appear here after you tie a thread on the evidence wall.", 15, BROWN)
    for id: String in linked:
        var link: Dictionary = PassageFile.LINKS[id]
        _caption(paper, link.mark + "  /  " + link.title)
        Widgets.text(paper, link.finding, 15, Widgets.INK)
        Widgets.button(paper, "Compare these sources  ›", _open_pair.bind(link.records))


func _open_pair(keys: Array) -> void:
    _selected.assign(keys)
    _case_filter = _selected.front().get_slice("/", 0)
    _show_findings = false
    _page("board")
    _pins[_selected.front()].grab_focus()


func _draw_career() -> void:
    var spread := Widgets.row(_body, 11)
    spread.size_flags_vertical = SIZE_EXPAND_FILL
    var left := Widgets.mount(spread, "#e6cd9f", "#a57c4e", 22)
    left.custom_minimum_size.x = 340
    var career := Widgets.column(left, 11)
    var xp := _xp()
    var rank := _rank()
    var thresholds := _office.detective_xp_thresholds
    var ranks := mini(thresholds.size(), Profile.RANKS.size())
    _caption(career, "DETECTIVE SERVICE RECORD")
    _headline(career, Profile.RANKS[rank - 1], 34)
    Widgets.text(career, DisplayCopy.display("RANK %d  /  %d XP") % [rank, xp], 19, SURVEY_INK)
    Widgets.text(career, "Unique findings and closed cases earn XP.", 13, SURVEY_INK).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    Widgets.rule(career, BROWN)
    if rank < ranks:
        var progress := ProgressBar.new()
        progress.min_value = thresholds[rank - 1]
        progress.max_value = thresholds[rank]
        progress.value = xp
        progress.show_percentage = false
        progress.custom_minimum_size.y = 9
        progress.add_theme_stylebox_override("background", Widgets.surface("#c0a176", "#90714b", 1, 0))
        progress.add_theme_stylebox_override("fill", Widgets.surface("#36594e", "#36594e", 1, 0))
        career.add_child(progress)
        Widgets.text(career, DisplayCopy.display("%d XP to %s") % [thresholds[rank] - xp, DisplayCopy.display(Profile.RANKS[rank])], 15, Widgets.INK)
    else:
        Widgets.text(career, "Highest office rank attained", 15, SURVEY_INK)
    Widgets.text(career, DisplayCopy.display("%d cases filed") % _closed_cases().size(), 16, Widgets.INK)
    for achievement: String in _office.profile.achievements(_office.investigation, _office.fieldwork.survey, _office.fieldwork.station_case):
        Widgets.text(career, achievement, 15, BROWN)
    var right := Widgets.mount(spread, "#eeddba", "#a0845d", 20)
    right.size_flags_horizontal = SIZE_EXPAND_FILL
    var ledger := Widgets.scroll_column(right, 10)
    _headline(ledger, "Office privileges")
    for index in ranks:
        Widgets.rule(ledger, BROWN)
        _caption(ledger, DisplayCopy.display("%s  ·  %d XP") % [DisplayCopy.display(Profile.RANKS[index]), thresholds[index]])
        Widgets.text(ledger, "%s%s" % [Profile.OFFICE_REWARDS[index], "  /  Issued" if index < rank else ""], 16, Widgets.INK)


func _xp() -> int:
    return _office.profile.xp(_office.investigation, _office.fieldwork.survey, _office.fieldwork.station_case)


func _rank() -> int:
    return _office.profile.level(_xp(), _office.detective_xp_thresholds)


func _closed_cases() -> Array[String]:
    return _office.profile.completed_cases(_office.investigation, _office.fieldwork.survey, _office.fieldwork.station_case)


func _headline(parent: Node, copy: String, font_size := 27) -> void:
    Widgets.typeface(Widgets.text(parent, copy, font_size, Widgets.INK))


func _caption(parent: Node, copy: String) -> void:
    Widgets.typeface(Widgets.text(parent, copy, 13, BROWN), true)


func _clear(parent: Node) -> void:
    for child: Node in parent.get_children():
        parent.remove_child(child)
        child.queue_free()
