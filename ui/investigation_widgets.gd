extends RefCounted
class_name InvestigationWidgets

const Locale = preload("res://ui/game_locale.gd")

const CREAM := Color("#ebdfc8")
const MUTED := Color("#bcb09d")
const AMBER := Color("#d8ad73")
const RED := Color("#e2a397")
const INK := Color("#312521")
const PAPER := Color("#e2cba5")
const OXBLOOD := Color("#743e32")

static var _serif: SystemFont
static var _mono: SystemFont


static func typeface(label: Control, mono: bool = false) -> void:
    if label is Label and Locale.has_han(label.text):
        label.add_theme_font_override("font", Locale.chinese_font())
        return
    if _serif == null:
        _serif = SystemFont.new()
        _serif.font_names = PackedStringArray(["Georgia", "Liberation Serif", "DejaVu Serif"])
        _mono = SystemFont.new()
        _mono.font_names = PackedStringArray(["Consolas", "Liberation Mono", "DejaVu Sans Mono"])
    label.add_theme_font_override("font", _mono if mono else _serif)


static func mount(parent: Node, color: String, edge: String, inset: int = 16) -> PanelContainer:
    var panel := PanelContainer.new()
    var face := surface(color, edge, 1, inset)
    face.shadow_color = Color("#09070580")
    face.shadow_size = 5
    face.shadow_offset = Vector2(2, 4)
    panel.add_theme_stylebox_override("panel", face)
    parent.add_child(panel)
    return panel


static func keycap(control: Button, ink: String = "#ead9b7", face: String = "#39302a") -> void:
    control.add_theme_color_override("font_color", Color(ink))
    control.add_theme_color_override("font_hover_color", Color(ink))
    control.add_theme_color_override("font_focus_color", Color(ink))
    control.add_theme_color_override("font_pressed_color", Color(ink))
    control.add_theme_color_override("font_disabled_color", Color(ink).lerp(Color(face), 0.30))
    control.add_theme_stylebox_override("normal", surface(face, "#776047", 1, 7))
    control.add_theme_stylebox_override("hover", surface(face, "#c99d66", 2, 6))
    control.add_theme_stylebox_override("pressed", surface(face, "#f5bb73", 2, 6))
    control.add_theme_stylebox_override("disabled", surface(face, "#776047", 1, 7))
    control.add_theme_stylebox_override("focus", surface("#00000000", "#f2c385", 2))


static func rule(parent: Node, color: Color) -> void:
    var line := HSeparator.new()
    var bar := StyleBoxLine.new()
    bar.color = color
    bar.thickness = 1
    line.add_theme_stylebox_override("separator", bar)
    parent.add_child(line)


static func reveal(control: Control, seconds: float = 0.18) -> void:
    control.modulate.a = 0.25
    control.create_tween().tween_property(control, "modulate:a", 1.0, seconds)


static func theme_for_panel() -> Theme:
    var result := Theme.new()
    result.default_font_size = 16
    for type: String in ["Label", "Button", "OptionButton", "CheckBox", "PopupMenu", "CheckButton"]:
        result.set_color("font_color", type, CREAM)
        result.set_color("font_hover_color", type, Color("#fff0d8"))
        result.set_color("font_focus_color", type, Color("#fff0d8"))
        result.set_color("font_pressed_color", type, CREAM)
        result.set_color("font_disabled_color", type, Color("#8e8478"))
    for type: String in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
        result.set_stylebox("normal", type, surface("#332a23", "#5e4935", 1))
        result.set_stylebox("hover", type, surface("#46372a", "#957048", 1))
        result.set_stylebox("pressed", type, surface("#583f2e", "#c89360", 1))
        result.set_stylebox("disabled", type, surface("#292522", "#4d4034", 1))
        result.set_stylebox("focus", type, surface("#00000000", "#e3b47b", 2))
    result.set_stylebox("panel", "PopupMenu", surface("#2e261f", "#896745", 1))
    result.set_stylebox("hover", "PopupMenu", surface("#503a2a", "#896745", 1))
    result.set_stylebox("slider", "HSlider", surface("#3e3128", "#6c513c", 1, 3))
    result.set_stylebox("grabber_area", "HSlider", surface("#94653d", "#bc8e5b", 1, 3))
    result.set_stylebox("grabber_area_highlight", "HSlider", surface("#b88350", "#d0a06b", 1, 3))
    var grabber := GradientTexture2D.new()
    var gradient := Gradient.new()
    gradient.colors = PackedColorArray([AMBER, AMBER])
    grabber.gradient = gradient
    grabber.width = 12
    grabber.height = 18
    result.set_icon("grabber", "HSlider", grabber)
    result.set_icon("grabber_highlight", "HSlider", grabber)
    return result


static func surface(color: String, border: String, width: int, inset: int = 6) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(color)
    style.border_color = Color(border)
    style.set_border_width_all(width)
    style.set_corner_radius_all(1)
    for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        style.set_content_margin(side, inset)
    return style


static func column(parent: Node, gap: int = 9) -> VBoxContainer:
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", gap)
    parent.add_child(box)
    return box


static func row(parent: Node, gap: int = 12) -> HBoxContainer:
    var box := HBoxContainer.new()
    box.add_theme_constant_override("separation", gap)
    parent.add_child(box)
    return box


static func scroll_column(parent: Control, gap: int = 9) -> VBoxContainer:
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.follow_focus = true
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    parent.add_child(scroll)
    var box := column(scroll, gap)
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return box


static func text(parent: Node, content: String, size: int = 16, color: Color = CREAM) -> Label:
    var label := Label.new()
    Locale.set_text(label, content)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(label)
    return label


static func button(parent: Node, content: String, action: Callable, key: String = "") -> Button:
    var control := Button.new()
    if not key.is_empty():
        control.name = key
    Locale.set_text(control, content)
    control.alignment = HORIZONTAL_ALIGNMENT_LEFT
    if action.is_valid():
        control.pressed.connect(action)
    parent.add_child(control)
    return control


static func choice(parent: Node, choices: Dictionary, selected: String, placeholder: String, key: String) -> OptionButton:
    var control := OptionButton.new()
    control.name = key
    control.fit_to_longest_item = false
    control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if not placeholder.is_empty():
        Locale.add_item(control, placeholder)
        control.set_item_metadata(0, "")
    for id: String in choices:
        Locale.add_item(control, choices[id])
        var index := control.item_count - 1
        control.set_item_metadata(index, id)
        if selected == id:
            control.select(index)
    parent.add_child(control)
    control.get_popup().add_to_group("case_choice_popups")
    return control


static func divider(parent: Node) -> void:
    rule(parent, Color("#63503d"))
