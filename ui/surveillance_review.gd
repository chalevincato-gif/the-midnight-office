extends VBoxContainer
class_name SurveillanceReview

const DisplayCopy = preload("res://ui/game_locale.gd")

const Widgets = preload("res://ui/investigation_widgets.gd")

signal cue(kind: String)
signal feed_selected(index: int)
signal transport_changed(cursor: float, speed: float, playing: bool, seek: bool)
signal reference_requested(index: int)
signal return_requested

const SPEEDS := [0.5, 1.0, 2.0]
var session: InvestigationSession
var first_control: Control
var _feed_id: String
var _minute: int
var _slider: HSlider
var _play: Button
var _bookmark: Button
var _coverage: Label
var _timecode: Label
var _picture: TextureRect
var _no_signal: Label
var _description: Label
var _events: VBoxContainer
var _timer: Timer
var _raster: Control
var _tracks: Control
var _switcher: Dictionary[String, Button] = {}
var _previews: Dictionary[String, TextureRect] = {}
var _physical := false
var _cursor := 0.0
var _running := false
var _rate := 1
var _rate_label: Label
var _history: OptionButton
var _history_count := -1
var recording_ready: Callable


func build(investigation: InvestigationSession, physical: bool = false) -> void:
    session = investigation
    _physical = physical
    set_process(false)
    add_theme_constant_override("separation", 6)
    _feed_id = session.definition.feeds.keys()[0]
    if _physical:
        _build_deck()
        return
    var split := Widgets.row(self, 12)
    split.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var screen := Widgets.mount(split, "#0f1a1e", "#426068", 8)
    screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var screen_layout := Widgets.column(screen, 4)
    _timecode = Widgets.text(screen_layout, "", 15, Color("#acd7da"))
    Widgets.typeface(_timecode, true)
    _timecode.name = "Timecode"
    var frame := Control.new()
    frame.custom_minimum_size.y = 150
    frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
    screen_layout.add_child(frame)
    _picture = _texture(frame)
    _picture.name = "CameraFrame"
    _no_signal = Widgets.text(frame, "—   NO RECORDING   —", 19, Color("#86abaf"))
    Widgets.typeface(_no_signal, true)
    _no_signal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _no_signal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _no_signal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _raster = Control.new()
    _raster.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_child(_raster)
    _raster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _raster.draw.connect(_draw_raster)
    _raster.resized.connect(_raster.queue_redraw)
    _description = Widgets.text(screen_layout, "", 15, Color("#d2e6df"))
    _description.name = "EventDescription"
    _description.custom_minimum_size.y = 40

    var console := Widgets.column(split, 5)
    console.custom_minimum_size.x = 303
    var monitors := Widgets.row(console, 5)
    for id: String in session.definition.feeds:
        var feed: Dictionary = session.definition.feeds[id]
        var camera := Widgets.button(monitors, "", _switch_feed.bind(id), "Feed_" + id)
        camera.custom_minimum_size = Vector2(92, 67)
        camera.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        DisplayCopy.set_text(camera, feed.location, "tooltip_text")
        var preview := _texture(camera)
        preview.offset_left = 5
        preview.offset_top = 4
        preview.offset_right = -5
        preview.offset_bottom = -20
        var label := Widgets.text(camera, feed.name, 13, Color("#add8d8"))
        Widgets.typeface(label, true)
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        label.offset_top = -21
        _switcher[id] = camera
        _previews[id] = preview
    first_control = _switcher[_feed_id]
    _coverage = Widgets.text(console, "", 13, Color("#9db9b8"))
    Widgets.typeface(_coverage, true)
    var title := Widgets.text(console, "EXPORT INDEX", 13, Color("#acd7da"))
    Widgets.typeface(title, true)
    _events = Widgets.scroll_column(console, 2)
    _bookmark = Widgets.button(console, "", _bookmark_event, "Bookmark")
    Widgets.keycap(_bookmark, "#caf1eb", "#24434a")
    _build_transport()
    _select_feed(_feed_id)


func _build_deck() -> void:
    var header := Widgets.row(self, 7)
    for id: String in session.definition.feeds:
        var feed: Dictionary = session.definition.feeds[id]
        _switcher[id] = Widgets.button(header, feed.name, _switch_feed.bind(id), "Feed_" + id)
    _timecode = Widgets.text(header, "", 15, Color("#c5e1da"))
    _timecode.autowrap_mode = TextServer.AUTOWRAP_OFF
    Widgets.typeface(_timecode, true)
    _timecode.name = "RecordingTimecode"
    Widgets.button(header, "Case illustrations", func() -> void:
        reference_requested.emit(session.definition.feeds.keys().find(_feed_id)))
    Widgets.button(header, "Live · Esc", return_requested.emit)
    _build_transport()
    var notes := Widgets.row(self, 7)
    _description = Widgets.text(notes, "", 14, Color("#d4d1bd"))
    _description.name = "RecordingStatus"
    _description.autowrap_mode = TextServer.AUTOWRAP_OFF
    _history = OptionButton.new()
    _history.custom_minimum_size.x = 142
    _history.item_selected.connect(_revisit)
    notes.add_child(_history)
    _bookmark = Widgets.button(notes, "File observation · B", _bookmark_event, "RecordingBookmark")
    Widgets.keycap(_bookmark, "#caf1eb", "#24434a")
    _select_feed(_feed_id)


func _build_transport() -> void:

    var transport := Widgets.row(self, 8)
    _play = Widgets.button(transport, "Play", _toggle_play, "Playback")
    Widgets.keycap(_play, "#caf1eb", "#24434a")
    _play.custom_minimum_size.x = 85
    if _physical:
        Widgets.button(transport, "−", _change_rate.bind(-1))
        _rate_label = Widgets.text(transport, "1×", 14)
        _rate_label.size_flags_horizontal = SIZE_SHRINK_CENTER
        _rate_label.custom_minimum_size.x = 29
        Widgets.button(transport, "+", _change_rate.bind(1))
    var timeline := Widgets.column(transport, 0)
    timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _slider = HSlider.new()
    _slider.name = "CaseTimeline"
    _slider.max_value = session.definition.clock_duration - (0.01 if _physical else 1.0)
    _slider.step = 0.01 if _physical else 1.0
    _slider.custom_minimum_size.y = 25
    _slider.value_changed.connect(func(value: float) -> void:
        if _physical:
            _pause()
        _cursor = value
        _minute = floori(value)
        _draw_frame())
    timeline.add_child(_slider)
    _tracks = Control.new()
    _tracks.custom_minimum_size.y = 12
    _tracks.mouse_filter = Control.MOUSE_FILTER_IGNORE
    timeline.add_child(_tracks)
    _tracks.draw.connect(_draw_tracks)
    _tracks.resized.connect(_tracks.queue_redraw)
    var extremes := Widgets.row(timeline)
    var start := Widgets.text(extremes, session.definition.clock_text(0), 12, Color("#acd7da"))
    var end := Widgets.text(extremes, session.definition.clock_text(int(_slider.max_value)), 12, Color("#acd7da"))
    end.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    Widgets.typeface(start, true)
    Widgets.typeface(end, true)
    if not _physical:
        _timer = Timer.new()
        _timer.wait_time = 1.0
        _timer.timeout.connect(_tick)
        add_child(_timer)


func begin_review(index: int) -> void:
    var feeds := session.definition.feeds.keys()
    _slider.set_value_no_signal(0)
    _cursor = 0.0
    _minute = 0
    _pause()
    var feed: String = feeds[clampi(index, 0, feeds.size() - 1)]
    if feed != _feed_id:
        _select_feed(feed)
    else:
        _pause()
        feed_selected.emit(feeds.find(feed))
        _draw_frame()
    first_control = _switcher[feed]


func stop_review() -> void:
    _pause()


func _texture(parent: Control) -> TextureRect:
    var picture := TextureRect.new()
    picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(picture)
    picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    return picture


func _switch_feed(id: String) -> void:
    if _feed_id != id:
        cue.emit("cctv")
        _select_feed(id)
        if not _physical:
            Widgets.reveal(_picture, 0.14)


func _select_feed(id: String) -> void:
    if not _physical:
        _pause()
    _feed_id = id
    feed_selected.emit(session.definition.feeds.keys().find(id))
    var feed: Dictionary = session.definition.feeds[id]
    for key: String in _switcher:
        Widgets.keycap(_switcher[key], "#c2e6e8", "#37545a" if id == key else "#152628")
    if _physical:
        _draw_frame(false)
        return
    DisplayCopy.set_text(_coverage, feed.coverage)
    for child in _events.get_children():
        _events.remove_child(child)
        child.queue_free()
    for event: Dictionary in feed.events:
        var minute: int = event.start
        var title: String = "%s    %s" % [session.definition.clock_text(minute), event.title]
        var excerpt := Widgets.button(_events, title, _jump.bind(minute), "Excerpt_%d" % minute)
        excerpt.flat = true
        excerpt.add_theme_font_size_override("font_size", 14)
        excerpt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _draw_frame()


func _draw_frame(seek: bool = true) -> void:
    var feed: Dictionary = session.definition.feeds[_feed_id]
    if _physical:
        _draw_deck(feed, seek)
        return
    DisplayCopy.set_text(_timecode, "%s    %s    /    %s" % [DisplayCopy.display(feed.name), session.definition.clock_text(_minute),
        DisplayCopy.display(feed.location.to_upper())])
    var event := session.definition.event_at(_feed_id, _minute)
    var id: String = event.get("evidence", "")
    var archived := session.has_evidence(id)
    _no_signal.visible = event.is_empty()
    _picture.texture = _image(event)
    if event.is_empty():
        DisplayCopy.set_text(_description, "This minute falls outside the usable export.")
    else:
        DisplayCopy.set_text(_description, "%s. %s" % [DisplayCopy.display(event.title), DisplayCopy.display(event.description)])
    for key: String in _previews:
        _previews[key].texture = _image(session.definition.event_at(key, _minute))
    _bookmark.disabled = id.is_empty() or archived
    if archived:
        DisplayCopy.set_text(_bookmark, "◆   Observation filed")
    elif id.is_empty():
        DisplayCopy.set_text(_bookmark, "◇   No observation to file")
    else:
        DisplayCopy.set_text(_bookmark, "◇   Bookmark observation")
    _tracks.queue_redraw()


func _draw_deck(feed: Dictionary, seek: bool) -> void:
    var event := session.definition.event_at(_feed_id, _minute)
    var id: String = event.get("evidence", "")
    var bundle := session.definition.recordings
    var covered := not session.definition.recording_at(_feed_id, _cursor).is_empty()
    DisplayCopy.set_text(_timecode, "%s   %s   /   %s" % [feed.name, session.definition.recording_time(_cursor), feed.location])
    DisplayCopy.set_text(_description, "Workshop export missing. Open Case illustrations to continue." if bundle == null else "No recording at this time.")
    if covered:
        DisplayCopy.set_text(_description, "Playback" if _running else "Paused")
        if session.has_evidence(id):
            DisplayCopy.set_text(_description, event.title)
    DisplayCopy.set_text(_description, event.description if covered and session.has_evidence(id) else "", "tooltip_text")
    _bookmark.disabled = not covered or id.is_empty() or session.has_evidence(id)
    DisplayCopy.set_text(_bookmark, "Observation filed" if session.has_evidence(id) else "File observation · B")
    _refresh_history()
    _tracks.queue_redraw()
    transport_changed.emit(_cursor, SPEEDS[_rate], _running, seek)
    if covered and recording_ready.is_valid() and not recording_ready.call(session.definition.feeds.keys().find(_feed_id)):
        _bookmark.disabled = true


func _refresh_history() -> void:
    var count := session.evidence_ids().size()
    if count == _history_count:
        return
    _history_count = count
    _history.clear()
    DisplayCopy.add_item(_history, "Filed moments")
    _history.set_item_disabled(0, true)
    var ids := session.definition.feeds.keys()
    for index in ids.size():
        var feed: Dictionary = session.definition.feeds[ids[index]]
        for event: Dictionary in feed.events:
            if session.has_evidence(event.get("evidence", "")):
                DisplayCopy.add_item(_history, "%s · %s" % [feed.name, session.definition.clock_text(event.start)])
                _history.set_item_metadata(_history.item_count - 1, Vector2i(index, event.start))
    _history.select(0)
    _history.disabled = _history.item_count == 1


func _revisit(item: int) -> void:
    var point: Vector2i = _history.get_item_metadata(item)
    _pause()
    _cursor = point.y
    _minute = point.y
    _slider.set_value_no_signal(_cursor)
    _select_feed(session.definition.feeds.keys()[point.x])
    _draw_frame()
    _history.select(0)


func _image(event: Dictionary) -> Texture2D:
    if event.is_empty():
        return null
    return load(event.frame) as Texture2D


func _draw_raster() -> void:
    for y in range(0, int(_raster.size.y), 4):
        _raster.draw_line(Vector2(0, y), Vector2(_raster.size.x, y), Color("#00000020"))


func _draw_tracks() -> void:
    var width := _tracks.size.x - 12.0
    var step := width / session.definition.clock_duration
    _tracks.draw_rect(Rect2(6, 1, width, 10), Color("#352f2d"))
    for event: Dictionary in session.definition.feeds[_feed_id].events:
        var x: float = 6.0 + event.start * step
        var length: float = (event.end - event.start) * step - 1.0
        var coverage := not _physical or not session.definition.recording_at(_feed_id, event.start).is_empty()
        _tracks.draw_rect(Rect2(x, 1, length, 10), Color("#608586" if coverage else "#64564a"))
        var id: String = event.get("evidence", "")
        if session.has_evidence(id):
            _tracks.draw_circle(Vector2(x + step * 0.5, 6), 3, Widgets.AMBER)
    var marker := 6.0 + (_cursor if _physical else _minute + 0.5) * step
    _tracks.draw_line(Vector2(marker, 0), Vector2(marker, 12), Color("#d9f7ef"), 2)


func _bookmark_event() -> void:
    if _physical:
        _draw_frame(false)
    if _bookmark.disabled:
        return
    _pause()
    if session.bookmark(_feed_id, _minute):
        cue.emit("file")
    _draw_frame(false)


func _jump(minute: int) -> void:
    _pause()
    _slider.value = minute


func _toggle_play() -> void:
    cue.emit("cctv")
    if _physical:
        if _running:
            _pause()
        else:
            if _cursor >= _slider.max_value:
                _slider.value = 0
            _running = true
            DisplayCopy.set_text(_play, "Pause")
            set_process(true)
        _draw_frame(false)
        return
    if not _timer.is_stopped():
        _pause()
        return
    if _minute >= int(_slider.max_value):
        _slider.value = 0
    DisplayCopy.set_text(_play, "Pause")
    _timer.start()


func _pause() -> void:
    if _physical:
        _running = false
        set_process(false)
    else:
        _timer.stop()
    DisplayCopy.set_text(_play, "Play")


func _process(delta: float) -> void:
    _cursor = minf(_cursor + delta * SPEEDS[_rate] / _seconds_per_minute(), _slider.max_value)
    _minute = floori(_cursor)
    _slider.set_value_no_signal(_cursor)
    if _cursor >= _slider.max_value:
        _pause()
    _draw_frame(false)


func _seconds_per_minute() -> float:
    var bundle := session.definition.recordings
    return bundle.seconds_per_case_minute if bundle else 2.0


func _change_rate(change: int) -> void:
    var adjusted := clampi(_rate + change, 0, SPEEDS.size() - 1)
    if adjusted == _rate:
        return
    _rate = adjusted
    DisplayCopy.set_text(_rate_label, "%s×" % SPEEDS[_rate])
    _draw_frame(false)


func handle_key(key: Key) -> bool:
    match key:
        KEY_1, KEY_2, KEY_3:
            _switch_feed(session.definition.feeds.keys()[key - KEY_1])
        KEY_SPACE:
            _toggle_play()
        KEY_LEFT, KEY_RIGHT:
            _slider.value = _cursor + (-1.0 if key == KEY_LEFT else 1.0) / _seconds_per_minute()
        KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
            _change_rate(-1 if key == KEY_BRACKETLEFT else 1)
        KEY_B:
            _bookmark_event()
        _:
            return false
    return true


func _tick() -> void:
    if _minute >= int(_slider.max_value):
        _pause()
    else:
        _slider.value += 1
