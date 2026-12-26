extends Control

var picture: Texture2D
var detail_visible := false
var _zoom := 1.0
var _offset := Vector2.ZERO
var _dragging := false
var _press_position := Vector2.ZERO


func _ready() -> void:
    name = "DocumentFrame"
    clip_contents = true
    mouse_default_cursor_shape = CURSOR_DRAG
    focus_mode = FOCUS_ALL
    resized.connect(_update)


func change_zoom(delta: float, center: Vector2 = Vector2.INF) -> void:
    if center == Vector2.INF:
        center = size * 0.5
    var next := clampf(_zoom + delta, 1.0, 2.8)
    _offset = (_offset + size * 0.5 - center) * (next / _zoom) + center - size * 0.5
    _zoom = next
    _update()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        match event.button_index:
            MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
                if event.pressed:
                    change_zoom(0.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.25, event.position)
            MOUSE_BUTTON_LEFT:
                _dragging = event.pressed
                if event.pressed:
                    _press_position = event.position
                    grab_focus()
                elif _press_position.distance_to(event.position) < 5.0:
                    mark_detail()
            _:
                return
        accept_event()
    elif event is InputEventMouseMotion and _dragging:
        _offset += event.relative
        _update()
        accept_event()
    elif event is InputEventKey and event.pressed:
        var motion := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
        if motion != Vector2.ZERO:
            _offset -= motion * 20.0
            _update()
            accept_event()
        elif event.is_action_pressed("ui_accept"):
            mark_detail()
            accept_event()


func mark_detail() -> void:
    detail_visible = not detail_visible
    queue_redraw()


func _image_size() -> Vector2:
    var source := picture.get_size()
    return source * minf(size.x / source.x, size.y / source.y) * _zoom


func _update() -> void:
    if picture:
        var limit := ((_image_size() - size) * 0.5).max(Vector2.ZERO)
        _offset = _offset.clamp(-limit, limit)
    queue_redraw()


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color("#211f1c"))
    if picture == null:
        return
    var dimensions := _image_size()
    var image := Rect2((size - dimensions) * 0.5 + _offset, dimensions)
    draw_texture_rect(picture, image, false)
    if detail_visible:
        var mark := image.position + image.size * Vector2(0.50, 0.51)
        draw_arc(mark, dimensions.x * 0.101, 0.12, TAU - 0.22, 40, Color("#f6cf7c"), 2.0, true)
    if has_focus():
        draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("#e8ac59"), false, 2)


func _notification(what: int) -> void:
    if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
        queue_redraw()
