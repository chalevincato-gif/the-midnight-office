extends RefCounted

const Widgets = preload("res://ui/investigation_widgets.gd")
const CREAM := Color("#f3e2c2")
const INK := Color("#30251d")
const MUTED := Color("#655441")
const BRASS := Color("#e5bd83")
const TEAL := Color("#a9d0c1")
const RUST := Color("#ffc099")
const DARK_TEAL := Color("#29594a")
const DARK_RUST := Color("#86472c")

static var _button_faces: Dictionary[Vector2i, Dictionary] = {}


static func paper(inset: int) -> StyleBoxFlat:
    var style := Widgets.surface("#ead7b2", "#ac895a", 1, inset)
    style.shadow_color = Color("#100e13a6")
    style.shadow_size = 9
    style.shadow_offset = Vector2(1, 4)
    style.border_width_top = 3
    return style


static func title_panel(inset: int) -> StyleBoxFlat:
    var style := paper(inset)
    style.bg_color = Color("#211b18f7")
    style.border_color = Color("#866844")
    return style


static func field_panel(inset: int, accent := Color.TRANSPARENT) -> StyleBoxFlat:
    var style := Widgets.surface("#1b2227f5", "#897455", 1, inset)
    if accent.a > 0.0:
        style.border_color = accent
        style.border_width_left = 3
    return style


static func section_panel(inset: int) -> StyleBoxFlat:
    return Widgets.surface("#cba67524", "#9a734b51", 1, inset)


static func style_slider(slider: HSlider) -> void:
    slider.add_theme_stylebox_override("focus", Widgets.surface("#00000000", "#57412b", 2, 2))


static func style_button(button: BaseButton, primary: bool, inset := 8) -> void:
    var key := Vector2i(int(primary), inset)
    if not _button_faces.has(key):
        _button_faces[key] = {
            "normal": Widgets.surface("#314c44" if primary else "#4d3a2e", "#8f724f", 1, inset),
            "hover": Widgets.surface("#416657" if primary else "#684d37", "#c09c6d", 1, inset),
            "pressed": Widgets.surface("#233b35" if primary else "#352720", "#b59062", 1, inset),
            "hover_pressed": Widgets.surface("#3b5d50" if primary else "#604530", "#c09c6d", 1, inset),
            "focus": Widgets.surface("#00000000", "#f0cc91", 2, inset),
            "disabled": Widgets.surface("#3a332e", "#655647", 1, inset),
        }
    for state: String in _button_faces[key]:
        button.add_theme_stylebox_override(state, _button_faces[key][state])
    button.add_theme_color_override("font_color", CREAM)
    button.add_theme_color_override("font_hover_color", CREAM)
    button.add_theme_color_override("font_pressed_color", CREAM)
    button.add_theme_color_override("font_hover_pressed_color", CREAM)
    button.add_theme_color_override("font_focus_color", CREAM)
    button.add_theme_color_override("font_disabled_color", Color("#cbb79a"))
