extends Control

const DisplayCopy = preload("res://ui/game_locale.gd")

signal destination_selected(id: String)

const Destinations = preload("res://scripts/expedition/destinations.gd")
const Widgets = preload("res://ui/investigation_widgets.gd")
const INK := Color("#433728")
const BRASS := Color("#926631")
const SURVEY := Color("#31554e")

var _nodes: Array[String] = []
var _routes: Array[Dictionary] = []
var _selected := ""
var _annotated := false
var _points: Dictionary[String, Button] = {}


func chart(nodes: Array[String], routes: Array[Dictionary], selected: String, annotated: bool,
        interactive := true) -> void:
    _nodes = nodes.duplicate()
    _routes = routes
    _selected = selected
    _annotated = annotated
    for point: Button in _points.values():
        remove_child(point)
        point.queue_free()
    _points.clear()
    if interactive:
        for id: String in _nodes:
            var entry: Dictionary = Destinations.ENTRIES[id]
            var pin := Widgets.button(self, "", destination_selected.emit.bind(id), "Atlas_" + id)
            DisplayCopy.set_text(pin, entry.get("atlas_name", entry.name), "tooltip_text")
            DisplayCopy.set_text(pin, entry.floor + " — " + pin.tooltip_text, "accessibility_name")
            pin.mouse_default_cursor_shape = CURSOR_POINTING_HAND
            for state: String in ["normal", "hover", "pressed"]:
                pin.add_theme_stylebox_override(state, StyleBoxEmpty.new())
            pin.add_theme_stylebox_override("focus", Widgets.surface("#00000000", "#90653b", 2, 0))
            _points[id] = pin
    _place_buttons()
    queue_redraw()


func select_pin(id: String) -> void:
    _selected = id
    queue_redraw()


func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED:
        _place_buttons()
        queue_redraw()


func _place_buttons() -> void:
    for id: String in _points:
        _points[id].position = _point(id) - Vector2(21, 19)
        _points[id].size = Vector2(42, 38)


func _point(id: String) -> Vector2:
    return Vector2(0, 34) + (size - Vector2(0, 58)) * Destinations.ENTRIES[id].atlas_position


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color("#e7d2a5"))
    draw_rect(Rect2(Vector2(8, 8), size - Vector2(16, 16)), BRASS, false)
    draw_rect(Rect2(Vector2(12, 12), size - Vector2(24, 24)), Color("#aa8b5e"), false)
    var grid := Color("#82644321")
    for x in range(24, int(size.x) - 16, 23):
        draw_line(Vector2(x, 53), Vector2(x, size.y - 35), grid)
    for y in range(54, int(size.y) - 35, 23):
        draw_line(Vector2(23, y), Vector2(size.x - 23, y), grid)
    var font: Font = DisplayCopy.chinese_font() if TranslationServer.get_locale() == "zh_CN" else ThemeDB.fallback_font
    draw_string(font, Vector2(23, 35), DisplayCopy.display("PASSAGE ATLAS   /   LIFT 04"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
    var origin := Vector2(size.x - 36, 35)
    draw_line(origin - Vector2(11, 0), origin + Vector2(11, 0), BRASS, 1.0, true)
    draw_line(origin - Vector2(0, 11), origin + Vector2(0, 11), BRASS, 1.0, true)
    draw_circle(origin, 7, BRASS, false, 1.0, true)
    for route: Dictionary in _routes:
        var start := _point(route.from)
        var finish := _point(route.to)
        var elbow := Vector2(lerpf(start.x, finish.x, .48), finish.y)
        var joint := Vector2(elbow.x, start.y)
        var ink := SURVEY if route.confirmed else BRASS
        for segment: Array in [[start, joint], [joint, elbow], [elbow, finish]]:
            if segment[0].distance_squared_to(segment[1]) < 1:
                continue
            if route.confirmed:
                draw_line(segment[0], segment[1], ink, 2.5, true)
            else:
                draw_dashed_line(segment[0], segment[1], ink, 2.0, 7.0, true, true)
    for id: String in _nodes:
        var entry: Dictionary = Destinations.ENTRIES[id]
        var pin := _point(id)
        var selected := id == _selected
        draw_circle(pin, 18, Color("#e7d2a5"), true, -1.0, true)
        draw_circle(pin, 17, SURVEY if selected else INK, true, -1.0, true)
        draw_circle(pin, 19, BRASS, false, 1.3, true)
        draw_string(font, pin + Vector2(-16, 5), entry.floor, HORIZONTAL_ALIGNMENT_CENTER, 32, 14, Color("#fff0cf"))
        draw_string(font, pin + Vector2(-76, 37), DisplayCopy.display(entry.get("atlas_name", entry.name)),
            HORIZONTAL_ALIGNMENT_CENTER, 152, 16, INK)
        if _annotated and _routes.any(func(route: Dictionary) -> bool:
                return route.confirmed and id in [route.from, route.to]) and entry.has("atlas_mark"):
            draw_string(font, pin + Vector2(-76, 52), DisplayCopy.display(entry.atlas_mark), HORIZONTAL_ALIGNMENT_CENTER, 152, 11, SURVEY)
    var key := size.y - 23
    draw_line(Vector2(24, key - 4), Vector2(51, key - 4), SURVEY, 2.5, true)
    draw_string(font, Vector2(58, key), Widgets.Locale.message("UI_LOCATION_CONFIRMED", "Confirmed"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
    draw_dashed_line(Vector2(155, key - 4), Vector2(182, key - 4), BRASS, 2.0, 6.0)
    draw_string(font, Vector2(191, key), Widgets.Locale.message("UI_LOCATION_UNRESOLVED", "Unresolved"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
