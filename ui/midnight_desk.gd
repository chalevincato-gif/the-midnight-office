extends Control

const Locale = preload("res://ui/game_locale.gd")
const Widgets = preload("res://ui/investigation_widgets.gd")
const Shift = preload("res://scripts/midnight/shift.gd")
const Stops = preload("res://scripts/expedition/destinations.gd")
const INK := Color("#2f2419")
const MUTED := Color("#776247")
const PAPER := Color("#f0d9aa")
const GOLD := Color("#f5c780")
const GREEN := Color("#cddf9e")

var practice_passed := false
var _office: Node3D
var _sheet: PanelContainer
var _column: VBoxContainer
var _shade: ColorRect
var _hud: Control
var _status: Label
var _route: Label
var _hint: Label
var _reticle: Label
var _receipt: Label
var _first_button: Button
var _transition: Tween
var _feedback_tween: Tween


func build(office: Node3D) -> void:
    _office = office
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    mouse_filter = MOUSE_FILTER_IGNORE
    theme = Widgets.theme_for_panel()
    theme.default_font = Locale.chinese_font()
    _shade = ColorRect.new()
    _shade.color = Color("#140f0a64")
    add_child(_shade)
    _shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _sheet = PanelContainer.new()
    _sheet.position = Vector2(35, 31)
    _sheet.custom_minimum_size.x = 401
    var paper := Widgets.surface("#ead3a6", "#8b643d", 2, 21)
    paper.corner_radius_top_left = 3
    paper.corner_radius_top_right = 3
    paper.corner_radius_bottom_left = 3
    paper.corner_radius_bottom_right = 3
    paper.shadow_color = Color("#160e09aa")
    paper.shadow_size = 12
    _sheet.add_theme_stylebox_override("panel", paper)
    add_child(_sheet)
    _column = VBoxContainer.new()
    _column.add_theme_constant_override("separation", 9)
    _sheet.add_child(_column)

    _hud = Control.new()
    _hud.mouse_filter = MOUSE_FILTER_IGNORE
    add_child(_hud)
    _hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var strip := PanelContainer.new()
    strip.add_theme_stylebox_override("panel", Widgets.surface("#20170fdd", "#9b7344", 1, 9))
    strip.position = Vector2(16, 15)
    strip.mouse_filter = MOUSE_FILTER_IGNORE
    _hud.add_child(strip)
    var metrics := VBoxContainer.new()
    metrics.add_theme_constant_override("separation", 2)
    strip.add_child(metrics)
    _status = _text(metrics, "", 15, PAPER)
    _route = _text(metrics, "", 14, GOLD)
    _hint = _centered(.90, 15)
    _reticle = _centered(.50, 19)
    _receipt = _centered(.74, 19)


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
    label.add_theme_color_override("font_shadow_color", Color("#110d0b"))
    label.add_theme_constant_override("shadow_offset_y", 2)
    label.add_theme_constant_override("outline_size", 5)
    label.add_theme_color_override("font_outline_color", Color("#17110cbb"))
    return label


func show_mode(mode: int) -> void:
    var modes: Dictionary = _office.Mode
    _hud.visible = mode in [modes.SHIFT, modes.PRACTICE]
    _sheet.visible = not _hud.visible and mode != modes.ACCOUNT
    _shade.visible = _sheet.visible
    if _hud.visible:
        set_travel_locked(false)
        update_hud()
        return
    if not _sheet.visible:
        return
    _column.add_theme_constant_override("separation", 6 if mode == modes.TUTORIAL else 9)
    for child: Node in _column.get_children():
        _column.remove_child(child)
        child.queue_free()
    _sheet.size = Vector2.ZERO
    _first_button = null
    match mode:
        modes.MENU:
            _heading("THE MIDNIGHT\nOFFICE")
            _text(_column, "The office is open. It should be empty.", 15, MUTED)
            _button("Start Shift", _office.start)
            _button("Office Shift", _office.start_office_shift)
            _button("Statistics", _office.show_mode.bind(modes.STATS))
            _button("Settings", _open_settings.bind(modes.MENU))
            _button("Exit", _office.exit_game)
        modes.TUTORIAL:
            _heading("Night shift briefing")
            _text(_column, "WASD to move  ·  Mouse to look\nShift to walk faster  ·  Esc to pause", 15)
            _text(_column, "Aim at an unusual object and press E.\nFile five reports before the clock runs out.\nThree false reports end the shift.", 15)
            _text(_column, "F uses the radio, kettle and handover note.", 14, MUTED)
            _text(_column, "Press E at Lift 04 to visit your assigned floors.\nReturn to G after filing all five reports.", 14, MUTED)
            if practice_passed:
                _text(_column, "Practice filed. The coffee has landed.", 15, MUTED)
            _button("Start Shift", _office.start_shift)
            _button("Try the practice report", _office.start_practice)
            _button("Main menu", _office.to_menu)
        modes.PAUSED:
            _heading("On a break")
            _button("Resume", _office.show_mode.bind(_office.return_mode))
            _button("Settings", _open_settings.bind(_office.return_mode))
            _button("Main menu", _office.to_menu)
        modes.SETTINGS:
            _heading("Settings")
            _slider("Master volume", float(_office.local.get("volume", .85)), _office.set_volume)
            _slider("Mouse sensitivity", float(_office.local.get("sensitivity", .5)), _office.set_sensitivity)
            _button("English / 简体中文", _toggle_language)
            _button("Account", _office.open_account)
            if _office.return_mode == modes.MENU:
                _button("Night shift briefing", _office.show_mode.bind(modes.TUTORIAL))
            _button("Back", _office.close_settings)
        modes.RESULTS:
            _results()
        modes.STATS:
            _stats()
    if is_instance_valid(_first_button):
        _first_button.grab_focus()
    if _transition:
        _transition.kill()
    _sheet.modulate.a = .48
    _sheet.position.x = 27
    _transition = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _transition.tween_property(_sheet, "modulate:a", 1.0, .22)
    _transition.tween_property(_sheet, "position:x", 35.0, .22)


func _results() -> void:
    var shift: Shift = _office.shift
    var titles := {Shift.Outcome.COMPLETE:"Shift cleared", Shift.Outcome.STRIKES:"Too many false reports", Shift.Outcome.TIME:"Time ran out"}
    _heading(titles[shift.outcome])
    if shift.multi_location and shift.outcome == Shift.Outcome.COMPLETE:
        _text(_column, "All five reports filed at the office.", 15, MUTED)
    _text(_column, "%s  %d" % [Locale.display("Score"), shift.score], 32)
    _text(_column, "%s  %d / 5    %s  %d / 3" % [Locale.display("Reports"), shift.detected,
        Locale.display("Strikes"), shift.mistakes], 15)
    _text(_column, "%s  %d    %s  %s" % [Locale.display("Best streak"), shift.best_streak,
        Locale.display("Time"), _time(shift.elapsed)], 15)
    _text(_column, "%s %d   ·   %s %d" % [Locale.display("Shift level"), _office.level,
        Locale.display("Seed"), _office.seed_value], 13, MUTED)
    if _office.save_error:
        _text(_column, "This device could not save your progress.", 14)
    _button("Start another shift", _office.replay)
    _button("Main menu", _office.to_menu)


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
    _route.hide()
    if _office.mode == _office.Mode.PRACTICE:
        _status.text = Locale.display("Practice report")
        _hint.text = Locale.display("Aim at the floating mug and press E.")
    else:
        var shift: Shift = _office.shift
        _status.text = "%s   ·   %s %d   ·   %s %d / 3   ·   %s %d" % [
            _time(ceilf(Shift.DURATION - shift.elapsed)), Locale.display("Remaining"), Shift.QUOTA - shift.detected,
            Locale.display("Strikes"), shift.mistakes, Locale.display("Score"), shift.score]
        _hint.text = Locale.display("Observe the office")
        if shift.multi_location:
            _update_route(shift)
        else:
            if not _office.anomalies.active.is_empty():
                _hint.text = Locale.display("Something has changed")
            for state: Dictionary in _office.anomalies.active.values():
                if shift.elapsed - state.since >= 11.0 + mini(18, _office.level * 3):
                    _hint.text = "%s  ·  %s" % [Locale.display("Check"), Locale.display(state.entry.zone)]
                    break
        if _office.lift_target:
            _hint.text = Locale.display("E  Open Lift 04")
        elif (not _office.target.is_empty() and shift.outcome == Shift.Outcome.RUNNING
                and (not shift.multi_location or shift.remaining_at(_office.current_stop()) > 0)):
            _hint.text += "   /   " + Locale.display("E  File report")
        if not _office.amenity_target.is_empty():
            var instruction: String = _office._dressing.instruction(_office.amenity_target)
            _hint.text += "   /   " + ("" if instruction == "Kettle is warming" else "F  ") + Locale.display(instruction)
    var can_aim: bool = not _office.target.is_empty() or _office.lift_target
    _reticle.text = "+" if can_aim else "·"
    _reticle.modulate = GOLD if can_aim else PAPER
    if _office.target.is_empty() and not _office.amenity_target.is_empty():
        _reticle.text = "○"


func _update_route(shift: Shift) -> void:
    var here: String = _office.current_stop()
    var waiting := PackedStringArray()
    for stop: String in shift.assignment:
        if shift.remaining_at(stop) > 0:
            waiting.append(str(Stops.ENTRIES[stop].floor) + " " + Locale.display(Stops.shift_name(stop)))
    _route.text = "%s %s   /   %s" % [
        Stops.ENTRIES[here].floor, Locale.display(Stops.shift_name(here)),
        Locale.display("To inspect: %s") % " · ".join(waiting) if not waiting.is_empty() else Locale.display("Return to G")]
    _route.show()
    if shift.outcome == Shift.Outcome.RETURN_TO_OFFICE:
        _hint.text = Locale.display("Five reports filed. Return to G via Lift 04.")
    elif shift.remaining_at(here) > 0:
        _hint.text = Locale.display("Inspect this floor")
    elif shift.assignment.has(here):
        _hint.text = Locale.display("Floor clear · Take Lift 04")
    else:
        _hint.text = Locale.display("Take Lift 04 to an assigned floor")


func set_travel_locked(locked: bool) -> void:
    _hint.visible = not locked
    _reticle.visible = not locked
    _receipt.visible = not locked


func feedback(copy: String, mistake: bool, ambient := false) -> void:
    _receipt.text = copy
    _receipt.modulate = PAPER if ambient else (Color("#ffb58d") if mistake else GREEN)
    if _feedback_tween:
        _feedback_tween.kill()
    _receipt.offset_top = -5
    _feedback_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _feedback_tween.tween_property(_receipt, "offset_top", -19.0, .2)
    _feedback_tween.tween_property(_receipt, "modulate:a", 0.0, .45).set_delay(2.15)


func clear_feedback() -> void:
    _receipt.text = ""


func _heading(copy: String) -> void:
    var title := _text(_column, copy, 38)
    if TranslationServer.get_locale() == "en":
        var typeface := SystemFont.new()
        typeface.font_names = PackedStringArray(["Georgia", "Times New Roman"])
        title.add_theme_font_override("font", typeface)
    Widgets.rule(_column, Color("#9a734b"))


func _text(parent: Control, copy: String, size: int, color := INK) -> Label:
    var label := Label.new()
    label.text = Locale.display(copy)
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.mouse_filter = MOUSE_FILTER_IGNORE
    parent.add_child(label)
    return label


func _button(copy: String, action: Callable) -> void:
    var button := Button.new()
    button.text = Locale.display(copy)
    button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    button.custom_minimum_size.y = 38
    button.add_theme_font_size_override("font_size", 16)
    button.add_theme_color_override("font_color", PAPER)
    button.add_theme_stylebox_override("normal", Widgets.surface("#473424", "#795535", 1, 8))
    button.add_theme_stylebox_override("hover", Widgets.surface("#644729", "#a47849", 1, 8))
    button.add_theme_stylebox_override("pressed", Widgets.surface("#2d2219", "#a47849", 1, 8))
    button.add_theme_stylebox_override("focus", Widgets.surface("#00000000", "#d5a958", 2, 8))
    _column.add_child(button)
    button.pressed.connect(action)
    if _first_button == null:
        _first_button = button


func _slider(copy: String, value: float, action: Callable) -> void:
    _text(_column, copy, 15)
    var slider := HSlider.new()
    slider.max_value = 1.0
    slider.step = .01
    slider.value = value
    _column.add_child(slider)
    slider.value_changed.connect(action)


func _toggle_language() -> void:
    _office.set_language("zh_CN" if TranslationServer.get_locale() == "en" else "en")


func _open_settings(from: int) -> void:
    _office.return_mode = from
    _office.show_mode(_office.Mode.SETTINGS)


func _time(seconds: float) -> String:
    return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]
