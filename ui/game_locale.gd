extends RefCounted

const BINDINGS := "locale_controls"
const DISPLAY := "localized_display"
const OPTIONS := "localized_options"
const CHINESE_FONT: FontFile = preload("res://assets/fonts/NotoSansSC.ttf")
static var _regular: FontVariation


static func select(locale: String) -> void:
    TranslationServer.set_locale("zh_CN" if locale == "zh_CN" and supports_chinese() else "en")


static func message(key: String, english: String) -> String:
    if key.is_empty():
        return english
    var translated := str(TranslationServer.translate(key))
    return english if translated == key or translated.is_empty() else translated


static func bind(control: Control, property: String, key: String, english: String) -> void:
    var original := control.get_theme_font("font") if control.has_theme_font_override("font") else null
    control.set_meta("locale_binding", [property, key, english, original])
    control.add_to_group(BINDINGS)
    _apply(control, control.get_meta("locale_binding"))


static func refresh(tree: SceneTree) -> void:
    for node: Node in tree.get_nodes_in_group(DISPLAY):
        var sources: Dictionary = node.get_meta("display_source")
        for property: String in sources:
            _apply_display(node, property, sources[property])
    for control: Control in tree.get_nodes_in_group(BINDINGS):
        _apply(control, control.get_meta("locale_binding"))
    for option: OptionButton in tree.get_nodes_in_group(OPTIONS):
        var options: Dictionary = option.get_meta("option_sources")
        for index: int in options:
            if index < option.item_count:
                option.set_item_text(index, display(options[index]))
        _option_font(option)


static func display(copy: String) -> String:
    if copy.is_empty() or TranslationServer.get_locale() != "zh_CN":
        return copy
    var text := str(TranslationServer.translate(copy))
    if text != copy and not text.is_empty():
        return text
    # Report and ledger presenters assemble independent catalogue entries.
    for separator: String in ["\n", "   ·   ", "  ·  ", " · ", "  /  ", " / "]:
        if separator in copy:
            var blocks := copy.split(separator)
            for index in blocks.size():
                blocks[index] = display(blocks[index])
            return separator.join(blocks)
    return copy


static func reading_time(rendered: String, minimum := 4.05) -> float:
    var rate := 9.0 if has_han(rendered) else 18.0
    return clampf(.65 + rendered.length() / rate, minimum, 7.5)


static func set_text(node: Node, copy: String, property := "text") -> void:
    var sources: Dictionary = node.get_meta("display_source", {}) if node.has_meta("display_source") else {}
    if sources.get(property) == copy and node.get(property) == display(copy):
        return
    sources[property] = copy
    node.set_meta("display_source", sources)
    if not node.is_in_group(DISPLAY):
        node.add_to_group(DISPLAY)
    _apply_display(node, property, copy)


static func _apply_display(node: Node, property: String, copy: String) -> void:
    var rendered := display(copy)
    node.set(property, rendered)
    if node is Label3D:
        if has_han(rendered):
            if node.font != chinese_font():
                node.set_meta("display_font", node.font)
            node.font = chinese_font()
        elif node.font == chinese_font():
            node.font = node.get_meta("display_font") if node.has_meta("display_font") else null
    elif node is Control:
        if has_han(rendered):
            if node.has_theme_font_override("font") and node.get_theme_font("font") != chinese_font():
                node.set_meta("display_font", node.get_theme_font("font"))
            node.add_theme_font_override("font", chinese_font())
        elif node.has_theme_font_override("font") and node.get_theme_font("font") == chinese_font():
            if node.has_meta("display_font"):
                node.add_theme_font_override("font", node.get_meta("display_font"))
            else:
                node.remove_theme_font_override("font")


static func add_item(option: OptionButton, copy: String) -> void:
    var sources: Dictionary = option.get_meta("option_sources", {}) if option.has_meta("option_sources") else {}
    if option.item_count == 0:
        sources.clear()
    sources[option.item_count] = copy
    option.set_meta("option_sources", sources)
    option.add_item(display(copy))
    if not option.is_in_group(OPTIONS):
        option.add_to_group(OPTIONS)
    _option_font(option)


static func _option_font(option: OptionButton) -> void:
    if TranslationServer.get_locale() == "zh_CN":
        option.add_theme_font_override("font", chinese_font())
        option.get_popup().add_theme_font_override("font", chinese_font())
    else:
        option.remove_theme_font_override("font")
        option.get_popup().remove_theme_font_override("font")


static func _apply(control: Control, entry: Array) -> void:
    var copy := message(entry[1], entry[2])
    control.set(entry[0], copy)
    if has_han(copy):
        control.add_theme_font_override("font", chinese_font())
    elif entry[3]:
        control.add_theme_font_override("font", entry[3])
    else:
        control.remove_theme_font_override("font")


static func has_han(copy: String) -> bool:
    for index in copy.length():
        var glyph := copy.unicode_at(index)
        if glyph >= 0x3400 and glyph <= 0x9fff:
            return true
    return false


static func chinese_font() -> Font:
    if _regular == null:
        _regular = FontVariation.new()
        _regular.base_font = CHINESE_FONT
        _regular.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 425}
    return _regular


static func supports_chinese() -> bool:
    return CHINESE_FONT.has_char(0x4fa6) and CHINESE_FONT.has_char(0x8bed) and CHINESE_FONT.has_char(0x6863)
