extends VBoxContainer

const DisplayCopy = preload("res://ui/game_locale.gd")

const Widgets = preload("res://ui/investigation_widgets.gd")
const THREADS := [Color("#902e2a"), Color("#683733"), Color("#a5452f")]

signal cue(kind: String)
var first_control: Control
var _session: InvestigationSession
var _cork: Control
var _cork_texture: Texture2D
var _cards: Dictionary[String, Button] = {}
var _selection: Array[String] = []
var _relation := ""
var _tie: Button
var _feedback: Label
var _notes: VBoxContainer
var _thread_length := 1.0
var _animated_id := ""
var _animation: Tween


func build(session: InvestigationSession, cork_texture: Texture2D) -> void:
    _session = session
    _cork_texture = cork_texture
    add_theme_constant_override("separation", 8)
    var split := Widgets.row(self, 14)
    split.size_flags_vertical = SIZE_EXPAND_FILL
    var frame := Widgets.mount(split, "#493228", "#986e4a", 8)
    frame.size_flags_horizontal = SIZE_EXPAND_FILL
    _cork = Control.new()
    _cork.clip_contents = true
    _cork.custom_minimum_size.y = 250
    frame.add_child(_cork)
    _cork.draw.connect(_draw_cork)
    _cork.resized.connect(_layout_cards)
    var findings := Widgets.mount(split, "#382820", "#705038", 12)
    findings.custom_minimum_size.x = 214
    var strip := Widgets.column(findings, 8)
    var title := Widgets.text(strip, "Working deductions", 19)
    Widgets.typeface(title)
    Widgets.divider(strip)
    _notes = Widgets.scroll_column(strip, 8)
    _refresh_findings()

    var transport := Widgets.row(self, 8)
    var relationship := Widgets.choice(transport, session.definition.relations, "", "How are these clues linked?", "RelationChoice")
    relationship.item_selected.connect(func(index: int) -> void:
        _relation = relationship.get_item_metadata(index)
        _update_tie())
    _tie = Widgets.button(transport, "Tie thread", _attempt, "TestDeduction")
    Widgets.keycap(_tie, "#f2dfc1", "#754333")
    _tie.disabled = true
    _feedback = Widgets.text(self, "Select two or more pinned clues, then choose what connects them.", 14, Widgets.MUTED)
    _feedback.name = "DeductionFeedback"
    _feedback.custom_minimum_size.y = 36
    for id: String in session.evidence_ids():
        _add_clue(id)
    if _cards.is_empty():
        var empty := Widgets.text(_cork, "File evidence to pin it here.", 23, Color("#2e1d14"))
        empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        empty.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _layout_cards()


func _add_clue(id: String) -> void:
    var entry: Dictionary = _session.definition.evidence[id]
    var card := Widgets.button(_cork, "", Callable(), "Clue_" + id)
    card.toggle_mode = true
    card.clip_contents = true
    card.toggled.connect(_select_clue.bind(id))
    DisplayCopy.set_text(card, entry.description, "tooltip_text")
    _cards[id] = card
    if first_control == null:
        first_control = card
    var source: String = entry.location.get_slice(" / ", 0).to_upper()
    if entry.has("time"):
        source = _session.definition.clock_text(entry.time) + "  " + source
    var copy := MarginContainer.new()
    copy.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    copy.add_theme_constant_override("margin_top", 14)
    copy.add_theme_constant_override("margin_left", 9)
    copy.add_theme_constant_override("margin_right", 7)
    copy.mouse_filter = MOUSE_FILTER_IGNORE
    card.add_child(copy)
    var content := Widgets.column(copy, 4)
    content.mouse_filter = MOUSE_FILTER_IGNORE
    var slug := Widgets.text(content, source, 12, Widgets.OXBLOOD)
    Widgets.typeface(slug, true)
    slug.mouse_filter = MOUSE_FILTER_IGNORE
    var caption := Widgets.text(content, entry.name, 16, Widgets.INK)
    Widgets.typeface(caption)
    caption.mouse_filter = MOUSE_FILTER_IGNORE
    var thumb_path := _session.definition.evidence_frame(id)
    if not thumb_path.is_empty():
        var thumbnail := TextureRect.new()
        thumbnail.texture = load(thumb_path) as Texture2D
        thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        thumbnail.mouse_filter = MOUSE_FILTER_IGNORE
        thumbnail.custom_minimum_size = Vector2(44, 27)
        thumbnail.size_flags_horizontal = SIZE_SHRINK_END
        content.add_child(thumbnail)
    var tack := Panel.new()
    var enamel := Widgets.surface("#934936", "#633124", 1)
    enamel.set_corner_radius_all(4)
    enamel.shadow_color = Color("#3c2219a0")
    enamel.shadow_size = 2
    enamel.shadow_offset = Vector2(1, 2)
    tack.add_theme_stylebox_override("panel", enamel)
    tack.mouse_filter = MOUSE_FILTER_IGNORE
    card.add_child(tack)
    tack.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
    tack.offset_left = -4
    tack.offset_right = 4
    tack.offset_top = 4
    tack.offset_bottom = 12
    _style_card(id)


func _style_card(id: String) -> void:
    var card := _cards[id]
    var sources := {"document": "#e2c7a0", "bookmark": "#bed0c7", "testimony": "#d6b688"}
    var source: String = _session.definition.evidence[id].source
    var color: String = "#f2d18b" if card.button_pressed else sources.get(source, "#e0c59d")
    var stock := Widgets.surface(color, "#826141", 1)
    stock.shadow_color = Color("#2e1a1380")
    stock.shadow_size = 3
    stock.shadow_offset = Vector2(2, 3)
    card.add_theme_stylebox_override("normal", stock)
    card.add_theme_stylebox_override("pressed", Widgets.surface(color, "#682e24", 2))
    card.add_theme_stylebox_override("hover_pressed", Widgets.surface(color, "#682e24", 2))
    card.add_theme_stylebox_override("hover", Widgets.surface(color, "#fff0cf", 2))
    card.add_theme_stylebox_override("focus", Widgets.surface("#00000000", "#fff2c9", 2))


func _layout_cards() -> void:
    var cell := Vector2(_cork.size.x * 0.25, _cork.size.y * 0.5)
    var index := 0
    for card: Button in _cards.values():
        var column := index % 4
        var row := floori(index / 4.0)
        card.size = Vector2(cell.x - 18.0, minf(cell.y - 29.0, 111.0))
        card.position = Vector2(column * cell.x + 9.0, row * cell.y + 20.0 + 9.0 * (column % 2))
        card.rotation = deg_to_rad(-2.0 if index % 3 == 0 else 1.2)
        index += 1
    _cork.queue_redraw()


func _select_clue(selected: bool, id: String) -> void:
    if selected:
        _selection.append(id)
    else:
        _selection.erase(id)
    cue.emit("pin")
    _style_card(id)
    _update_tie()
    _cork.queue_redraw()


func _update_tie() -> void:
    _tie.disabled = _selection.size() < 2 or _relation.is_empty()


func _attempt() -> void:
    var before := _session.deduction_ids().size()
    var attempt := _session.propose_deduction(_selection, _relation)
    DisplayCopy.set_text(_feedback, attempt.message)
    _feedback.add_theme_color_override("font_color", Widgets.CREAM if attempt.ok else Widgets.RED)
    if not attempt.ok:
        cue.emit("pin")
        return
    if _session.deduction_ids().size() > before:
        cue.emit("deduction")
        _animated_id = attempt.id
        _thread_length = 0.0
        if _animation and _animation.is_valid():
            _animation.kill()
        _animation = create_tween()
        _animation.tween_method(_draw_progress, 0.0, 1.0, 0.38)
    for id: String in _selection.duplicate():
        _cards[id].set_pressed_no_signal(false)
        _style_card(id)
    _selection.clear()
    _update_tie()
    _refresh_findings()
    _cork.queue_redraw()


func _draw_progress(value: float) -> void:
    _thread_length = value
    _cork.queue_redraw()


func _refresh_findings() -> void:
    for control in _notes.get_children():
        _notes.remove_child(control)
        control.queue_free()
    if _session.deduction_ids().is_empty():
        Widgets.text(_notes, "Tied threads will leave a note here.", 15, Widgets.MUTED)
    for id: String in _session.deduction_ids():
        var deduction: Dictionary = _session.definition.deductions[id]
        var note := Widgets.button(_notes, deduction.name, _read_note.bind(deduction.reason))
        note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        Widgets.keycap(note, "#2e211d", "#d6bb8d")
        if id == _animated_id:
            Widgets.reveal(note, 0.38)


func _read_note(reason: String) -> void:
    DisplayCopy.set_text(_feedback, reason)
    _feedback.add_theme_color_override("font_color", Widgets.CREAM)


func _draw_cork() -> void:
    var area := Rect2(Vector2.ZERO, _cork.size)
    if _cork_texture:
        _cork.draw_texture_rect(_cork_texture, area, true)
        _cork.draw_rect(area, Color("#8e65372b"))
    else:
        _cork.draw_rect(area, Color("#ae8055"))
    var index := 0
    for id: String in _session.deduction_ids():
        var length := _thread_length if id == _animated_id else 1.0
        _draw_thread(_session.deduction_clues(id), THREADS[index % THREADS.size()], length, 2.3)
        index += 1
    _draw_thread(_selection, Color("#f7dc9c"), 1.0, 1.8)


func _draw_thread(ids: Array, color: Color, length: float, width: float) -> void:
    for index in range(1, ids.size()):
        var previous: Button = _cards[ids[index - 1]]
        var next: Button = _cards[ids[index]]
        var from := previous.get_transform() * Vector2(previous.size.x * 0.5, 8)
        var to := next.get_transform() * Vector2(next.size.x * 0.5, 8)
        var lane := minf(from.y, to.y) - 14.0 - width * 1.5
        var points := PackedVector2Array([from, Vector2(from.x, lane), Vector2(to.x, lane), to])
        var travel := (absf(from.y - lane) + absf(to.x - from.x) + absf(to.y - lane)) * length
        for segment in range(1, points.size()):
            var start := points[segment - 1]
            var run := start.distance_to(points[segment])
            var end := start.move_toward(points[segment], travel)
            _cork.draw_line(start + Vector2(1, 2), end + Vector2(1, 2), Color("#48282266"), width + 1, true)
            _cork.draw_line(start, end, color, width, true)
            travel -= run
            if travel <= 0.0:
                break
