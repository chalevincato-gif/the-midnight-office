extends Control

const Locale = preload("res://ui/game_locale.gd")
const Widgets = preload("res://ui/investigation_widgets.gd")
const Style = preload("res://ui/midnight_style.gd")
const Shift = preload("res://scripts/midnight/shift.gd")
const Records = preload("res://scripts/midnight/shift_records.gd")
const Stops = preload("res://scripts/expedition/destinations.gd")
const INK := Style.INK
const MUTED := Style.MUTED
const PAPER := Style.CREAM
const GOLD := Style.BRASS
const GREEN := Style.TEAL
const STRIKE := Style.RUST

var practice_passed := false
var _office: Node3D
var _sheet: PanelContainer
var _paper: StyleBoxFlat
var _title_panel: StyleBoxFlat
var _column: VBoxContainer
var _shade: ColorRect
var _hud: Control
var _message_stack: VBoxContainer
var _floor_code: Label
var _status: Label
var _route: Label
var _metrics: PanelContainer
var _timer: Label
var _reports: Label
var _score: Label
var _strikes: Label
var _pips: Array[ColorRect] = []
var _prompt_panel: PanelContainer
var _hint: Label
var _reticle: Label
var _receipt: Label
var _receipt_panel: PanelContainer
var _receipt_style: StyleBoxFlat
var _receipt_title: Label
var _staff_panel: PanelContainer
var _staff_speaker: Label
var _staff_line: Label
var _staff_tween: Tween
var _station_caption: Label
var _station_caption_timer: Timer
var _first_focus: Control
var _transition: Tween
var _shown_mode := -1
var _travel_locked := false
var _feedback_tween: Tween
var _score_tween: Tween
var _metric_tween: Tween
var _arrival_tween: Tween
var _hud_snapshot := Vector3i(-1, -1, -1)
var _route_stop := ""
var _route_shift: Shift
var _route_reports := -1
var _archive_tab := 0
var _archive_page := 0
var _archive_pages := [0, 0, 0, 0]
var _headline_font := SystemFont.new()


func build(office: Node3D) -> void:
    _office = office
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    mouse_filter = MOUSE_FILTER_IGNORE
    theme = Widgets.theme_for_panel()
    theme.default_font = Locale.chinese_font()
    _headline_font.font_names = PackedStringArray(["Georgia", "Times New Roman"])
    _shade = ColorRect.new()
    _shade.color = Color("#140f0a64")
    add_child(_shade)
    _shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _sheet = PanelContainer.new()
    _sheet.position = Vector2(35, 31)
    _sheet.custom_minimum_size.x = 420
    _paper = Style.paper(21)
    _title_panel = Style.title_panel(24)
    _sheet.add_theme_stylebox_override("panel", _paper)
    add_child(_sheet)
    _column = VBoxContainer.new()
    _column.add_theme_constant_override("separation", 9)
    _sheet.add_child(_column)

    _hud = Control.new()
    _hud.mouse_filter = MOUSE_FILTER_IGNORE
    add_child(_hud)
    _hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var strip := _hud_panel(9, null, GOLD.darkened(.33))
    strip.position = Vector2(16, 15)
    var location := Widgets.column(strip, 2)
    location.mouse_filter = MOUSE_FILTER_IGNORE
    var location_line := Widgets.row(location, 8)
    location_line.mouse_filter = MOUSE_FILTER_IGNORE
    _floor_code = _text(location_line, "", 15, GOLD)
    _floor_code.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    Widgets.typeface(_floor_code, true)
    _status = _text(location_line, "", 17, PAPER)
    _route = _text(location, "", 13, GREEN)

    _metrics = _hud_panel(8)
    _metrics.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
    _metrics.grow_horizontal = GROW_DIRECTION_BEGIN
    _metrics.offset_right = -16
    _metrics.offset_left = -329
    _metrics.offset_top = 15
    var metrics := Widgets.row(_metrics, 10)
    metrics.mouse_filter = MOUSE_FILTER_IGNORE
    _timer = _metric(metrics, "Time left", 65)
    _reports = _metric(metrics, "Reports", 68)
    var pips := Widgets.row(_reports.get_parent(), 3)
    pips.alignment = BoxContainer.ALIGNMENT_CENTER
    pips.mouse_filter = MOUSE_FILTER_IGNORE
    for index in Shift.QUOTA:
        var pip := ColorRect.new()
        pip.custom_minimum_size = Vector2(8, 3)
        pip.mouse_filter = MOUSE_FILTER_IGNORE
        pips.add_child(pip)
        _pips.append(pip)
    _score = _metric(metrics, "Score", 57)
    _strikes = _metric(metrics, "Strikes left", 70)

    _reticle = _centered(.50, 19)
    _message_stack = Widgets.column(_hud, 8)
    _message_stack.mouse_filter = MOUSE_FILTER_IGNORE
    _message_stack.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
    _message_stack.grow_horizontal = GROW_DIRECTION_BOTH
    _message_stack.grow_vertical = GROW_DIRECTION_BEGIN
    _message_stack.offset_left = -258
    _message_stack.offset_right = 258
    _message_stack.offset_top = -49
    _message_stack.offset_bottom = -49
    _receipt_panel = _hud_panel(10, _message_stack)
    _receipt_style = Style.field_panel(10, GOLD.darkened(.3))
    _receipt_panel.add_theme_stylebox_override("panel", _receipt_style)
    var receipt_body := Widgets.column(_receipt_panel, 2)
    receipt_body.mouse_filter = MOUSE_FILTER_IGNORE
    _receipt_title = _text(receipt_body, "", 13, GOLD)
    _receipt = _text(receipt_body, "", 16, PAPER)
    _receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _receipt_panel.hide()
    _staff_panel = _hud_panel(10, _message_stack, GOLD.darkened(.3))
    var speech := Widgets.column(_staff_panel, 3)
    speech.mouse_filter = MOUSE_FILTER_IGNORE
    _staff_speaker = _text(speech, "", 14, GOLD)
    _staff_line = _text(speech, "", 17, PAPER)
    _staff_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _staff_panel.hide()
    _prompt_panel = _hud_panel(4, _message_stack)
    _prompt_panel.size_flags_horizontal = SIZE_SHRINK_CENTER
    _prompt_panel.hide()
    _hint = _text(_prompt_panel, "", 15, PAPER)
    _hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _station_caption = _centered(.955, 14)
    _station_caption.hide()
    _station_caption_timer = Timer.new()
    _station_caption_timer.one_shot = true
    add_child(_station_caption_timer)
    _station_caption_timer.timeout.connect(_station_caption.hide)


func _hud_panel(inset: int, parent: Control = null, accent := Color.TRANSPARENT) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", Style.field_panel(inset, accent))
    panel.mouse_filter = MOUSE_FILTER_IGNORE
    (parent if parent else _hud).add_child(panel)
    return panel


func _metric(parent: Control, copy: String, width: float) -> Label:
    var cell := Widgets.column(parent, 1)
    cell.custom_minimum_size.x = width
    cell.mouse_filter = MOUSE_FILTER_IGNORE
    var label := _text(cell, copy, 12, Color("#cfbaa0"))
    Locale.set_text(label, copy)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var value := _text(cell, "", 21, PAPER)
    Widgets.typeface(value, true)
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return value


func _centered(y: float, font_size: int) -> Label:
    var label := _text(_hud, "", font_size, PAPER)
    label.set_anchor(SIDE_TOP, y)
    label.set_anchor(SIDE_BOTTOM, y)
    label.set_anchor(SIDE_RIGHT, 1.0)
    label.offset_left = 0
    label.offset_right = 0
    label.offset_top = -19
    label.offset_bottom = 19
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _outline(label)
    return label


func _outline(label: Label) -> void:
    label.add_theme_color_override("font_shadow_color", Color("#110d0b"))
    label.add_theme_constant_override("shadow_offset_y", 2)
    label.add_theme_constant_override("outline_size", 5)
    label.add_theme_color_override("font_outline_color", Color("#17110cbb"))


func show_mode(mode: int) -> void:
    var modes: Dictionary = _office.Mode
    var entering := _shown_mode != mode
    _shown_mode = mode
    if _score_tween:
        _score_tween.kill()
    _hud.visible = mode in [modes.SHIFT, modes.PRACTICE]
    _sheet.visible = not _hud.visible and mode != modes.ACCOUNT
    _shade.visible = _sheet.visible
    _shade.color.a = .21 if mode in [modes.TUTORIAL, modes.RESULTS] else (.25 if mode == modes.MENU else .39)
    if _hud.visible:
        _hud_snapshot = Vector3i(-1, -1, -1)
        _route_shift = null
        set_travel_locked(false)
        update_hud()
        return
    if not _sheet.visible:
        return
    _sheet.add_theme_stylebox_override("panel", _title_panel if mode == modes.MENU else _paper)
    _sheet.custom_minimum_size.x = 552 if mode == modes.ARCHIVE else (490 if mode == modes.SETTINGS else 438)
    var compact: bool = mode in [modes.TUTORIAL, modes.RESULTS, modes.ARCHIVE, modes.SETTINGS]
    _sheet.position.y = 19.0 if compact else 31.0
    _paper.content_margin_top = 13.0 if compact else 21.0
    _paper.content_margin_bottom = 13.0 if compact else 21.0
    _column.add_theme_constant_override("separation", 3 if compact else 9)
    for child: Node in _column.get_children():
        _column.remove_child(child)
        child.queue_free()
    _sheet.size = Vector2.ZERO
    _first_focus = null
    match mode:
        modes.MENU:
            _heading("THE MIDNIGHT\nOFFICE", 45, PAPER, GOLD.darkened(.3))
            var chinese := TranslationServer.get_locale() == "zh_CN"
            _text(_column, "夜班值守  ·  营业至清晨" if chinese else "NIGHT DESK  •  OPEN UNTIL MORNING", 12, GOLD)
            _text(_column, "每一层都有故事。留意哪里变了。" if chinese else
                "Every floor has a story. Notice what changed.", 15, Color("#ccba9f"))
            _button("Review shift briefing", _office.start)
            var records := Widgets.row(_column, 8)
            _button("Office Shift", _office.open_briefing.bind(false), records, true)
            _button("Shift ledger", _office.open_archive, records, true)
            var options := Widgets.row(_column, 8)
            _button("Statistics", _office.show_mode.bind(modes.STATS), options, true)
            _button("Settings", _open_settings.bind(modes.MENU), options, true)
            _button("Exit", _office.exit_game, _column, true)
        modes.TUTORIAL:
            _briefing()
        modes.PAUSED:
            _heading("On a break")
            _button("Resume", _office.show_mode.bind(_office.return_mode))
            _button("Settings", _open_settings.bind(_office.return_mode))
            _button("Main menu", _office.to_menu)
        modes.SETTINGS:
            _settings()
        modes.RESULTS:
            _results()
        modes.STATS:
            _stats()
        modes.ARCHIVE:
            _archive()
    if is_instance_valid(_first_focus):
        _first_focus.grab_focus()
    if _transition:
        _transition.kill()
    if _office.reduced_motion() or not entering:
        _sheet.modulate.a = 1.0
        _sheet.position.x = 35.0
        return
    _sheet.modulate.a = .48
    _sheet.position.x = 27
    _transition = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _transition.tween_property(_sheet, "modulate:a", 1.0, .22)
    _transition.tween_property(_sheet, "position:x", 35.0, .22)


func _briefing() -> void:
    var plan: Shift = _office.briefing
    _column.add_theme_constant_override("separation", 2)
    _heading("Night shift briefing", 30)
    if plan.multi_location:
        var contract := Widgets.row(_column, 10)
        var caption := _text(contract, "Shift contract", 14, MUTED)
        caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        var selector := OptionButton.new()
        selector.name = "ContractSelector"
        selector.accessibility_name = caption.text
        selector.size_flags_horizontal = SIZE_EXPAND_FILL
        contract.add_child(selector)
        Style.style_button(selector, false, 6)
        for kind: String in Shift.CONTRACTS:
            Locale.add_item(selector, Shift.TITLES[kind])
        selector.select(Shift.CONTRACTS.find(plan.contract))
        selector.item_selected.connect(func(index: int) -> void:
            _office.select_contract(Shift.CONTRACTS[index])
            var selected := _column.find_child("ContractSelector", true, false) as OptionButton
            if selected:
                selected.grab_focus())
    match plan.contract:
        Shift.CIRCUIT:
            _text(_column, "File reports on all four floors.", 14)
        Shift.PRECISION:
            _text(_column, "Two strikes end the shift. Correct reports pay more.", 14)
        Shift.EXTENDED:
            _text(_column, "Seven minutes to explore. Standard scoring.", 14)
        Shift.DAILY:
            _text(_column, Locale.display("Local challenge date") + "   " + plan.date, 14)
            _text(_column, "The date changed. Review the new assignment." if _office.daily_date_changed
                else "The same date gives the same route. First clear earns credit.", 13, MUTED)
    _text(_column, "Spot a change. Aim at it and press E to report.", 14)
    var terms := Widgets.row(_inset(_column, 4), 14)
    _sheet_metric(terms, "Reports to file", str(Shift.QUOTA))
    _sheet_metric(terms, "Time limit", _time(plan.duration))
    _sheet_metric(terms, "Strike limit", str(plan.strike_limit))
    Widgets.rule(_column, Color("#b29469"))
    var floors := Widgets.column(_column, 0)
    for stop: String in plan.assignment:
        var row := Widgets.row(floors)
        var floor := _text(row, Stops.ENTRIES[stop].floor, 14, Style.DARK_TEAL)
        Widgets.typeface(floor, true)
        floor.custom_minimum_size.x = 26
        var title := _text(row, Stops.shift_name(stop), 16)
        title.size_flags_horizontal = SIZE_EXPAND_FILL
        var quota := plan.remaining_at(stop) if plan.multi_location else Shift.QUOTA
        _text(row, Locale.display("%d to file") % quota, 14, MUTED)
    _text(_column, plan.scoring_rule(), 14)
    _text(_column, "Up to +30 for speed. +15 per prior report in a streak.", 13, MUTED)
    _text(_column, "Only false reports cost a strike. Filed reports are safe to recheck."
        if plan.contract == Shift.PRECISION else "A false or repeat report costs one strike.", 13, MUTED)
    _text(_column, "Practice filed. The coffee has landed." if practice_passed
        else "E report · F interact · V view · WASD move · Esc pause", 13, MUTED)
    if plan.multi_location:
        _text(_column, "E at Lift 04 selects a floor. After 5 reports return to G.", 13, MUTED)
    _button("Start Shift", _office.start_shift.bind(plan.multi_location))
    var options := Widgets.row(_column, 8)
    _button("Try the practice report", _office.start_practice, options, true)
    _button("Main menu", _office.to_menu, options, true)


func _results() -> void:
    var shift: Shift = _office.shift
    var titles := {Shift.Outcome.COMPLETE:"Shift cleared", Shift.Outcome.STRIKES:"Strike limit reached", Shift.Outcome.TIME:"Time ran out"}
    var docket := Locale.display(Shift.TITLES[shift.contract])
    var cleared := shift.outcome == Shift.Outcome.COMPLETE
    var tone := Style.DARK_TEAL if cleared else Style.DARK_RUST
    _text(_column, docket + ("   " + shift.date if shift.contract == Shift.DAILY else ""), 13, tone)
    _heading(titles.get(shift.outcome, "Shift report"), 38, tone)
    match shift.outcome:
        Shift.Outcome.COMPLETE:
            _text(_column, "All five reports filed at the office." if shift.multi_location else "All five reports filed.", 15, MUTED)
        Shift.Outcome.STRIKES:
            _text(_column, "Two false reports ended this shift." if shift.contract == Shift.PRECISION
                else "A false or repeat report costs one strike.", 15, MUTED)
        Shift.Outcome.TIME:
            _text(_column, "The clock expired before the fifth report.", 15, MUTED)
    var tally := _inset(_column, 8)
    var totals := Widgets.row(tally, 20)
    _sheet_metric(totals, "Final score", str(shift.score), 29, tone)
    totals.tooltip_text = Locale.display("Shift score is separate from investigation XP.")
    _sheet_metric(totals, "Correct reports", "%d / %d" % [shift.detected, Shift.QUOTA])
    _sheet_metric(totals, "Duty time", _time(shift.elapsed))
    var accuracy := Widgets.row(tally, 20)
    _sheet_metric(accuracy, "False reports", str(shift.mistakes))
    _sheet_metric(accuracy, "Strikes left", str(shift.strike_limit - shift.mistakes))
    _sheet_metric(accuracy, "Best streak", str(shift.best_streak))
    _sheet_metric(accuracy, "Accuracy", "%d%%" % shift.accuracy() if shift.detected + shift.mistakes > 0 else "—")
    _text(tally, Locale.display("Base %d · speed +%d · streak +%d · strikes −%d") % [
        shift.detected * shift.base_points, shift.speed_points, shift.streak_points, shift.mistakes * shift.penalty], 13, MUTED)
    Widgets.rule(_column, Color("#b29469"))
    var floors := PackedStringArray()
    for stop: String in shift.visited:
        floors.append(Stops.ENTRIES[stop].floor)
    _text(_column, "%s   %s" % [Locale.display("Floors visited"), "  ·  ".join(floors)], 15)
    if not _office.last_awards.is_empty():
        _text(_column, Locale.display("Milestones earned") + "   " + _milestone_names(_office.last_awards), 13, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var filing: Dictionary = _office.filing
    var notes := PackedStringArray()
    if filing.get("contract_best", false):
        notes.append(Locale.display("New contract best"))
    if filing.get("first_daily_clear", false):
        notes.append(Locale.display("Daily completion credited"))
    elif filing.get("daily_best", false):
        notes.append(Locale.display("Daily best updated"))
    if _office.daily_replay:
        notes.append(Locale.display("Daily credit already filed"))
    if "first_watch" in _office.last_awards or "full_circuit" in _office.last_awards:
        notes.append(Locale.display("New display in the archive"))
    if not notes.is_empty():
        _text(_column, "  ·  ".join(notes), 13, Color("#745023")).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    if _office.save_error:
        _text(_column, "This device could not save your progress.", 14)
    _button("Start another shift", _office.open_briefing.bind(shift.multi_location, shift.contract))
    var actions := Widgets.row(_column, 8)
    _button("Shift ledger", _office.open_archive, actions, true)
    _button("Return to office", _office.to_menu, actions, true)


func reset_archive() -> void:
    _archive_tab = 0
    _archive_page = 0
    _archive_pages.fill(0)


func _archive() -> void:
    var records: Records = _office.records
    _heading("Shift ledger", 34)
    var tabs := Widgets.row(_column, 6)
    for index in 4:
        var tab := _button(["Recent shifts", "Personal bests", "Daily records", "Milestones"][index],
            _select_archive.bind(index), tabs, index != _archive_tab)
        tab.alignment = HORIZONTAL_ALIGNMENT_CENTER
        tab.custom_minimum_size.y = 34.0
        if index == _archive_tab:
            tab.toggle_mode = true
            tab.set_pressed_no_signal(true)
            tab.add_theme_stylebox_override("pressed", tab.get_theme_stylebox("normal"))
            _first_focus = tab
    Widgets.rule(_column, Color("#b29469"))
    match _archive_tab:
        0:
            _archive_entries(records.recent)
        1:
            var best_rows: Array = []
            for kind: String in Shift.CONTRACTS + [Shift.OFFICE]:
                if records.bests.has(kind):
                    best_rows.append(records.bests[kind])
            _archive_entries(best_rows)
        2:
            var days := records.daily.keys()
            days.sort()
            days.reverse()
            var daily_rows: Array = []
            for day: String in days:
                if records.daily[day].has("best"):
                    daily_rows.append(records.daily[day].best)
            _archive_entries(daily_rows)
        3:
            for id: String in Records.MILESTONES:
                var progress := Locale.display("Earned" if records.earned.has(id) else "In progress")
                var earned_on: Variant = records.earned.get(id)
                if earned_on is String:
                    progress += "   " + earned_on
                elif not records.earned.has(id):
                    match id:
                        "steady_run":
                            progress += "   %d / 5" % mini(records.best_chain, 5)
                        "all_floors":
                            progress += "   %d / 4" % records.floors.size()
                        "catalogued":
                            progress += "   %d / 27" % records.discoveries.size()
                var row := Widgets.row(_column, 8)
                var title := _text(row, Records.MILESTONES[id][0], 15)
                title.custom_minimum_size.x = 138
                _text(row, Records.MILESTONES[id][1], 13, MUTED).size_flags_horizontal = SIZE_EXPAND_FILL
                _text(row, progress, 13, MUTED)
    _button("Close ledger", _office.close_archive, _column, true)


func _select_archive(tab: int, page := -1, focus_name := "") -> void:
    _archive_pages[_archive_tab] = _archive_page
    _archive_tab = tab
    _archive_page = int(_archive_pages[tab]) if page < 0 else page
    show_mode(_office.Mode.ARCHIVE)
    if not focus_name.is_empty():
        var control := _column.find_child(focus_name, true, false) as BaseButton
        if not control or control.disabled:
            control = _column.get_node_or_null("LedgerRecord") as OptionButton
        if control:
            control.grab_focus()


func _archive_entries(entries: Array) -> void:
    if entries.is_empty():
        _text(_column, "No shifts filed in this section yet.", 16, MUTED)
        return
    _archive_page = clampi(_archive_page, 0, entries.size() - 1)
    var entry: Dictionary = entries[_archive_page]
    var status: String = {Shift.Outcome.COMPLETE: "Shift cleared", Shift.Outcome.STRIKES: "Strike limit reached",
        Shift.Outcome.TIME: "Time ran out"}.get(int(entry.outcome), "Shift report")
    var picker := OptionButton.new()
    picker.name = "LedgerRecord"
    picker.tooltip_text = Locale.display("Jump to a shift record")
    picker.accessibility_name = picker.tooltip_text
    _column.add_child(picker)
    Style.style_button(picker, false, 6)
    picker.get_popup().max_size = Vector2i(0, 300)
    for row: Dictionary in entries:
        var contract := Locale.display(Shift.TITLES.get(row.contract, "Shift report"))
        picker.add_item("%s   ·   %s   ·   %d" % [row.date, contract, row.score])
    picker.select(_archive_page)
    picker.item_selected.connect(func(index: int) -> void: _select_archive(_archive_tab, index, "LedgerRecord"))
    var tone := Style.DARK_TEAL if int(entry.outcome) == Shift.Outcome.COMPLETE else Style.DARK_RUST
    var tally := _inset(_column, 8)
    _text(tally, status, 14, tone)
    var headline := Widgets.row(tally, 18)
    _sheet_metric(headline, "Final score", str(entry.score), 23, tone)
    _sheet_metric(headline, "Accuracy", "%d%%" % entry.accuracy if int(entry.correct) + int(entry.mistakes) > 0 else "—")
    _sheet_metric(headline, "Duty time", _time(entry.seconds))
    var details := Widgets.row(tally, 18)
    _sheet_metric(details, "Correct reports", str(entry.correct))
    _sheet_metric(details, "False reports", str(entry.mistakes))
    _sheet_metric(details, "Best streak", str(entry.streak))
    var floors := PackedStringArray()
    for stop: String in entry.floors:
        if Stops.ENTRIES.has(stop):
            floors.append(Stops.ENTRIES[stop].floor)
    _text(_column, Locale.display("Floors visited") + "   " + "  ·  ".join(floors), 14)
    var awards := _milestone_names(entry.awards) if not entry.awards.is_empty() else Locale.display("None this shift")
    _text(_column, Locale.display("Milestones earned") + "   " + awards, 13, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var pager := Widgets.row(_column, 8)
    var previous := _button("Previous", _select_archive.bind(_archive_tab, _archive_page - 1, "LedgerPrevious"), pager, true)
    previous.name = "LedgerPrevious"
    previous.disabled = _archive_page == 0
    _text(pager, "%d / %d" % [_archive_page + 1, entries.size()], 14, MUTED)
    var following := _button("Next", _select_archive.bind(_archive_tab, _archive_page + 1, "LedgerNext"), pager, true)
    following.name = "LedgerNext"
    following.disabled = _archive_page + 1 == entries.size()


func _milestone_names(awards: Array) -> String:
    var titles := PackedStringArray()
    for id: String in awards:
        if Records.MILESTONES.has(id):
            titles.append(Locale.display(Records.MILESTONES[id][0]))
    return "  ·  ".join(titles)


func _sheet_metric(row: Control, caption: String, value: String, size := 23, ink := INK) -> void:
    var cell := Widgets.column(row, 0)
    cell.size_flags_horizontal = SIZE_EXPAND_FILL
    _text(cell, caption, 13, MUTED)
    Widgets.typeface(_text(cell, value, size, ink), true)


func _stats() -> void:
    _heading("Shift statistics")
    var stats: Dictionary = _office.local
    _text(_column, "This device", 16, MUTED)
    _stats_row(stats, "shifts", "detected", "mistakes", "best", "streak", "seconds")
    var online: Dictionary = _office.account_stats()
    if online.has("midnight"):
        _text(_column, str(online.username), 16, MUTED)
        var totals: Dictionary = online.midnight
        _stats_row(totals, "shifts", "detected", "mistakes", "best_score", "best_streak", "play_seconds")
    _button("Main menu", _office.to_menu)


func _stats_row(stats: Dictionary, shifts: String, detected: String, mistakes: String, best: String, streak: String, seconds: String) -> void:
    _text(_column, "%s %d    %s %d    %s %d\n%s %d    %s %d    %s %s" % [
        Locale.display("Shifts"), stats.get(shifts, 0), Locale.display("Reports"), stats.get(detected, 0),
        Locale.display("Strikes"), stats.get(mistakes, 0), Locale.display("High score"), stats.get(best, 0),
        Locale.display("Best streak"), stats.get(streak, 0), Locale.display("Time"), _time(float(stats.get(seconds, 0)))], 15)
    var last := str(stats.get("last_played", ""))
    if not last.is_empty() and last != "<null>":
        _text(_column, "%s  %s" % [Locale.display("Last played"), last.left(16).replace("T", " ")], 13, MUTED)


func update_hud() -> void:
    var practice: bool = _office.mode == _office.Mode.PRACTICE
    var already_filed := false
    var hint := ""
    _metrics.visible = not practice
    _floor_code.visible = not practice
    if practice:
        _status.text = Locale.display("Practice report")
        _route.hide()
        hint = Locale.display("Aim at the floating mug and press E.")
    else:
        var shift: Shift = _office.shift
        already_filed = shift.filed_targets.get(_office.target) == _office.current_stop()
        _update_metrics(shift)
        if shift.multi_location:
            _update_route(shift)
        else:
            _floor_code.text = "G"
            _status.text = Locale.display(Stops.shift_name(Stops.HUB))
            _route.hide()
            hint = Locale.display("Observe the office")
            if not _office.anomalies.active.is_empty():
                hint = Locale.display("Something has changed")
            for state: Dictionary in _office.anomalies.active.values():
                if shift.elapsed - state.since >= 11.0 + mini(18, _office.level * 3):
                    hint = "%s  ·  %s" % [Locale.display("Check"), Locale.display(state.entry.zone)]
                    break
        if _office.lift_target:
            hint = Locale.display("E  Return to G" if shift.outcome == Shift.Outcome.RETURN_TO_OFFICE else "E  Open Lift 04")
        elif already_filed and shift.outcome == Shift.Outcome.RUNNING:
            hint = Locale.display("Already filed")
        elif not _office.target.is_empty() and shift.outcome == Shift.Outcome.RUNNING:
            hint = Locale.display("E  File report")
        if not _office.amenity_target.is_empty():
            var instruction: String = _office.amenity_instruction()
            var prompt := ("" if instruction == "Kettle is warming" else "F  ") + Locale.display(instruction)
            hint = prompt if hint.is_empty() else hint + "   ·   " + prompt
        if _office.staff_target and not _staff_panel.visible:
            var prompt := "F  " + (Locale.display("Talk to %s") % Locale.display(_office.staff_name()))
            hint = prompt if hint.is_empty() else hint + "   ·   " + prompt
    if _hint.text != hint:
        _hint.text = hint
        var font := _hint.get_theme_font("font")
        var size := _hint.get_theme_font_size("font_size")
        var length := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
        _hint.custom_minimum_size.x = minf(488.0, ceilf(length) + 10.0)
        _prompt_panel.visible = not _travel_locked and not hint.is_empty()
    var filing_trip: bool = not practice and _office.shift.outcome == Shift.Outcome.RETURN_TO_OFFICE
    var can_aim: bool = _office.lift_target or (not filing_trip and not _office.target.is_empty())
    var mark := "+" if can_aim else "·"
    var can_use: bool = not _office.amenity_target.is_empty() or _office.staff_target != null
    var tint := GOLD if can_aim or can_use else PAPER
    if already_filed and can_aim and not _office.lift_target:
        tint = GREEN
    if not can_aim and can_use:
        mark = "○"
    if _reticle.modulate != tint:
        _reticle.modulate = tint
    if _reticle.text != mark:
        _reticle.text = mark


func _update_metrics(shift: Shift) -> void:
    var seconds := int(ceilf(maxf(0.0, shift.duration - shift.elapsed)))
    if _hud_snapshot.x != seconds:
        _timer.text = _time(seconds)
        _timer.modulate = STRIKE if seconds <= 30 else PAPER
    if _hud_snapshot.y != shift.detected:
        _reports.text = "%d/%d" % [shift.detected, Shift.QUOTA]
        for index in _pips.size():
            _pips[index].color = GREEN if index < shift.detected else Color("#725b44")
    if _hud_snapshot.z != shift.mistakes:
        _strikes.text = "%d/%d" % [shift.strike_limit - shift.mistakes, shift.strike_limit]
        _strikes.modulate = STRIKE if shift.mistakes >= shift.strike_limit - 1 else PAPER
    _hud_snapshot = Vector3i(seconds, shift.detected, shift.mistakes)
    if _score_tween == null or not _score_tween.is_running():
        _show_score(shift.score)


func _update_route(shift: Shift) -> void:
    var here: String = _office.current_stop()
    if shift == _route_shift and here == _route_stop and shift.detected == _route_reports:
        return
    _route_shift = shift
    _route_stop = here
    _route_reports = shift.detected
    _floor_code.text = Stops.ENTRIES[here].floor
    _status.text = Locale.display(Stops.shift_name(here))
    _route.show()
    if shift.outcome == Shift.Outcome.RETURN_TO_OFFICE:
        _route.text = Locale.display("Return to G") + "  ·  " + Locale.display("Lift 04")
        return
    var open := shift.remaining_at(here)
    if open > 0:
        _route.text = Locale.display("%d open on this floor") % open
        return
    for stop: String in shift.assignment:
        if shift.remaining_at(stop) > 0:
            _route.text = "%s  ·  %s  %s" % [Locale.display("Lift 04"), Stops.ENTRIES[stop].floor,
                Locale.display(Stops.shift_name(stop))]
            return
    _route.text = Locale.display("Take Lift 04 to an assigned floor")


func set_travel_locked(locked: bool) -> void:
    _travel_locked = locked
    _prompt_panel.visible = not locked and not _hint.text.is_empty()
    _reticle.visible = not locked
    if locked:
        clear_feedback()


func announce_arrival() -> void:
    update_hud()
    if _office.reduced_motion():
        return
    if _arrival_tween:
        _arrival_tween.kill()
    _status.modulate = GOLD
    _arrival_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    _arrival_tween.tween_property(_status, "modulate", Color.WHITE, .70)


func feedback(copy: String, mistake: bool, ambient := false) -> void:
    _show_receipt("", copy, STRIKE if mistake else (PAPER if ambient else GREEN),
        Locale.reading_time(copy, 1.90))


func staff_feedback(speaker: String, copy: String, voice_duration := 0.0) -> void:
    clear_staff()
    Locale.set_text(_staff_speaker, speaker)
    Locale.set_text(_staff_line, copy)
    var reduced: bool = _office.reduced_motion()
    _staff_panel.modulate.a = 1.0 if reduced else .85
    _staff_panel.show()
    _staff_tween = create_tween().set_trans(Tween.TRANS_SINE)
    var duration := maxf(Locale.reading_time(Locale.display(copy)), voice_duration + .30)
    if reduced:
        _staff_tween.tween_interval(duration)
    else:
        _staff_tween.tween_property(_staff_panel, "modulate:a", 1.0, .12)
        _staff_tween.tween_property(_staff_panel, "modulate:a", 0.0, .26).set_delay(duration - .38)
    _staff_tween.tween_callback(_hide_staff)


func clear_staff() -> void:
    if _staff_tween:
        _staff_tween.kill()
    _hide_staff()


func _hide_staff() -> void:
    _staff_panel.hide()


func station_announcement(copy: String, duration := 0.0) -> void:
    if _office.fieldwork.busy or _office.mode != _office.Mode.SHIFT:
        return
    Locale.set_text(_station_caption, "PA  ·  " + copy)
    _station_caption.show()
    _station_caption_timer.start(maxf(Locale.reading_time(_station_caption.text), duration + .25))


func report_feedback(points: int, copy: String) -> void:
    var shift: Shift = _office.shift
    var caption := Locale.display("Report filed" if points > 0 else "Strike recorded")
    if points > 0 and shift.streak > 1:
        caption += "  ·  " + Locale.display("Streak ×%d") % shift.streak
    var change := "+%d" % points if points > 0 else "−%d" % absi(points)
    var line := "%s  ·  %s" % [change, Locale.display(copy)]
    var hold := Locale.reading_time(line, 2.4)
    _show_receipt(caption, line, GREEN if points > 0 else STRIKE, hold)
    if _score_tween:
        _score_tween.kill()
    if _office.reduced_motion():
        _show_score(shift.score)
        return
    _score_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _score_tween.tween_method(_show_score, float(shift.score - points), float(shift.score), .29)
    if _metric_tween:
        _metric_tween.kill()
    _reports.scale = Vector2.ONE
    _strikes.scale = Vector2.ONE
    var metric := _reports if points > 0 else _strikes
    metric.scale = Vector2.ONE * 1.13
    metric.pivot_offset = metric.size * .5
    _metric_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _metric_tween.tween_property(metric, "scale", Vector2.ONE, .27)


func _show_score(score: float) -> void:
    var value := str(roundi(score))
    if _score.text != value:
        _score.text = value


func _show_receipt(caption: String, copy: String, color: Color, hold := 1.90) -> void:
    _receipt_title.text = caption
    _receipt_title.visible = not caption.is_empty()
    _receipt_title.add_theme_color_override("font_color", color)
    _receipt_style.border_color = color.darkened(.34)
    _receipt.text = copy
    _receipt.add_theme_color_override("font_color", PAPER if not caption.is_empty() else color)
    _receipt_panel.show()
    if _feedback_tween:
        _feedback_tween.kill()
    _feedback_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    if _office.reduced_motion():
        _receipt_panel.modulate.a = 1.0
        _feedback_tween.tween_interval(hold)
    else:
        _receipt_panel.modulate.a = .85
        _feedback_tween.tween_property(_receipt_panel, "modulate:a", 1.0, .12)
        _feedback_tween.tween_property(_receipt_panel, "modulate:a", 0.0, .30).set_delay(hold)
    _feedback_tween.tween_callback(_receipt_panel.hide)


func clear_feedback() -> void:
    if _feedback_tween:
        _feedback_tween.kill()
    _receipt_panel.hide()
    _receipt.text = ""
    _station_caption.hide()
    _station_caption_timer.stop()
    clear_staff()


func _heading(copy: String, size := 38, ink := INK, rule := Color("#9a734b")) -> void:
    var title := _text(_column, copy, size, ink)
    if TranslationServer.get_locale() == "en":
        title.add_theme_font_override("font", _headline_font)
    Widgets.rule(_column, rule)


func _inset(parent: Container, margin: int) -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", Style.section_panel(margin))
    parent.add_child(panel)
    return Widgets.column(panel, 3)


func _text(parent: Control, copy: String, size: int, color := INK) -> Label:
    var label := Label.new()
    label.text = Locale.display(copy)
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.mouse_filter = MOUSE_FILTER_IGNORE
    parent.add_child(label)
    return label


func _button(copy: String, action: Callable, parent: Control = null, secondary := false) -> Button:
    var button := Button.new()
    button.text = Locale.display(copy)
    button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    button.custom_minimum_size.y = 31 if secondary else 38
    button.size_flags_horizontal = SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 16)
    Style.style_button(button, not secondary, 5 if secondary else 8)
    (parent if parent else _column).add_child(button)
    button.pressed.connect(action)
    if _first_focus == null and not button.disabled:
        _first_focus = button
    return button


func _settings() -> void:
    _heading("Settings", 34)
    var audio := _inset(_column, 8)
    _text(audio, "Audio", 14, Style.DARK_TEAL)
    _slider(audio, "Master volume", _office.audio_level("Master"), _office.set_audio_level.bind("Master"))
    _slider(audio, "Ambience volume", _office.audio_level("Rain"), _office.set_audio_level.bind("Rain"))
    _slider(audio, "Effects volume", _office.audio_level("Effects"), _office.set_audio_level.bind("Effects"))
    _slider(audio, "Music volume", _office.audio_level("Music"), _office.set_audio_level.bind("Music"))
    var comfort := _inset(_column, 8)
    _text(comfort, "Controls and display", 14, Style.DARK_TEAL)
    _slider(comfort, "Mouse sensitivity", float(_office.local.get("sensitivity", .5)), _office.set_sensitivity)
    var display := Widgets.row(comfort, 10)
    _text(display, "Display mode", 15).custom_minimum_size.x = 142
    var display_mode := OptionButton.new()
    display_mode.size_flags_horizontal = SIZE_EXPAND_FILL
    display_mode.accessibility_name = Locale.display("Display mode")
    display.add_child(display_mode)
    Style.style_button(display_mode, false, 5)
    Locale.add_item(display_mode, "Windowed")
    Locale.add_item(display_mode, "Fullscreen")
    display_mode.select(int(_office.fullscreen_enabled()))
    display_mode.item_selected.connect(func(index: int) -> void: _office.set_fullscreen(index == 1))
    var motion := CheckButton.new()
    motion.text = Locale.display("Reduce UI motion")
    motion.tooltip_text = Locale.display("Keep lift travel and camera controls. Reduce interface movement.")
    Style.style_button(motion, false, 5)
    motion.button_pressed = _office.reduced_motion()
    motion.toggled.connect(_office.set_reduced_motion)
    comfort.add_child(motion)
    var options := Widgets.row(_column, 8)
    _button("English / 简体中文", _toggle_language, options, true)
    _button("Account", _office.open_account, options, true)
    var actions := Widgets.row(_column, 8)
    _button("Back", _office.close_settings, actions)
    if _office.return_mode == _office.Mode.MENU:
        _button("Night shift briefing", _office.open_briefing, actions, true)


func _slider(parent: Control, copy: String, value: float, action: Callable) -> void:
    var row := Widgets.row(parent, 10)
    var label := _text(row, copy, 15)
    label.custom_minimum_size.x = 142
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    var slider := HSlider.new()
    slider.tooltip_text = Locale.display(copy)
    slider.accessibility_name = slider.tooltip_text
    slider.size_flags_horizontal = SIZE_EXPAND_FILL
    slider.custom_minimum_size.y = 24
    slider.max_value = 1.0
    slider.step = .01
    slider.value = value
    Style.style_slider(slider)
    row.add_child(slider)
    if _first_focus == null:
        _first_focus = slider
    var percent := _text(row, "%d%%" % roundi(value * 100), 14, MUTED)
    Widgets.typeface(percent, true)
    percent.custom_minimum_size.x = 38
    percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    slider.value_changed.connect(action)
    slider.value_changed.connect(func(gain: float) -> void: percent.text = "%d%%" % roundi(gain * 100))


func _toggle_language() -> void:
    _office.set_language("zh_CN" if TranslationServer.get_locale() == "en" else "en")


func _open_settings(from: int) -> void:
    _office.return_mode = from
    _office.show_mode(_office.Mode.SETTINGS)


func _time(seconds: float) -> String:
    return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]
