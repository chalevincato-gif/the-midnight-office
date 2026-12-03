extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")

const RASTER := preload("res://assets/materials/cctv_raster.gdshader")
const NAMES: Array[String] = ["ENTRANCE", "MAIN DESK", "ARCHIVE"]
const REFRESH_STEP := 0.055
const VIEWS := [
    [Vector3(-1.95, 2.52, 5.12), Vector3(0.39, 1.02, 1.07)],
    [Vector3(-0.68, 2.60, -2.69), Vector3(-3.4, 0.75, -1.40)],
    [Vector3(8.94, 2.61, 0.25), Vector3(7.1, 0.72, 4.7)],
]

var _feeds: Array[SubViewport] = []
var _glass: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _channels: Array[Label3D] = []
var _timestamps: Array[Label3D] = []
var _activity: Array[Label3D] = []
var _next := 0
var _delay := 0.0
var _active := false
var _selected := -1
var _clock := ""
var _mono: SystemFont
var _recordings: Array[VideoStreamPlayer] = []
var _reviewing := false


func build(world: World3D, cabinets: Node3D) -> void:
    _mono = SystemFont.new()
    _mono.font_names = PackedStringArray(["Consolas", "Liberation Mono", "DejaVu Sans Mono"])
    for index in VIEWS.size():
        var viewport := SubViewport.new()
        viewport.size = Vector2i(144, 108)
        # A zero atlas drops opaque pixels in Compatibility on the target UHD 620.
        viewport.positional_shadow_atlas_size = 512
        viewport.world_3d = world
        viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
        add_child(viewport)
        var camera := Camera3D.new()
        camera.cull_mask = 1
        camera.fov = 68.0
        camera.near = 0.085
        camera.far = 60.0
        viewport.add_child(camera)
        camera.make_current()
        camera.global_position = VIEWS[index][0]
        camera.look_at(VIEWS[index][1])
        _feeds.append(viewport)

        var screen := cabinets.find_child("FeedScreen%d" % (index + 1), true, false) as MeshInstance3D
        screen.layers = 2
        screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        var raster := ShaderMaterial.new()
        raster.shader = RASTER
        raster.set_shader_parameter("camera_feed", viewport.get_texture())
        var bounds := screen.get_aabb().size
        raster.set_shader_parameter("glass_ratio", bounds.x / bounds.y)
        screen.material_override = raster
        _glass.append(screen)
        _materials.append(raster)
        _bind_controls(screen, index)
    set_process(false)


func _bind_controls(screen: MeshInstance3D, index: int) -> void:
    var bounds := screen.get_aabb().size
    var area := Area3D.new()
    area.name = "CctvInput%d" % (index + 1)
    area.collision_layer = 2
    area.collision_mask = 0
    area.monitorable = false
    area.monitoring = false
    area.set_meta("interactable", true)
    area.set_meta("station_id", "cctv")
    area.set_meta("feed_index", index)
    screen.add_child(area)
    var shape := CollisionShape3D.new()
    var face := BoxShape3D.new()
    face.size = Vector3(bounds.x + 0.025, bounds.y + 0.02, 0.12)
    shape.shape = face
    area.add_child(shape)
    var channel := _text_on_glass(screen, bounds, Vector2(-0.439, 0.393), HORIZONTAL_ALIGNMENT_LEFT)
    DisplayCopy.set_text(channel, DisplayCopy.display("CH %02d  ·  STANDBY") % (index + 1))
    _channels.append(channel)
    var timestamp := _text_on_glass(screen, bounds, Vector2(0.438, -0.388), HORIZONTAL_ALIGNMENT_RIGHT)
    timestamp.hide()
    _timestamps.append(timestamp)
    var activity := _text_on_glass(screen, bounds, Vector2(0.435, 0.395), HORIZONTAL_ALIGNMENT_RIGHT)
    DisplayCopy.set_text(activity, "●")
    activity.modulate = Color("#e18468")
    activity.hide()
    _activity.append(activity)


func _text_on_glass(screen: MeshInstance3D, bounds: Vector3, corner: Vector2, align: HorizontalAlignment) -> Label3D:
    var label := Label3D.new()
    label.font = _mono
    label.font_size = 48
    label.pixel_size = bounds.x / 840.0
    label.horizontal_alignment = align
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.modulate = Color("#d8ecce")
    label.outline_modulate = Color("#12231b")
    label.outline_size = 7
    label.layers = 2
    label.position = Vector3(corner.x * bounds.x, corner.y * bounds.y, 0.003)
    screen.add_child(label)
    return label


func select_monitor(feed: int) -> void:
    if feed == _selected:
        return
    if _selected >= 0:
        _materials[_selected].set_shader_parameter("selected", false)
    _selected = feed
    if _selected >= 0:
        _materials[_selected].set_shader_parameter("selected", true)


func set_active(active: bool) -> void:
    if active == _active:
        return
    _active = active
    for index in _feeds.size():
        _feeds[index].render_target_update_mode = SubViewport.UPDATE_DISABLED
        _materials[index].set_shader_parameter("camera_feed", _feeds[index].get_texture())
        _materials[index].set_shader_parameter("recorded", false)
        _materials[index].set_shader_parameter("live", false)
        DisplayCopy.set_text(_channels[index], DisplayCopy.display("CH %02d  ·  STANDBY") % (index + 1))
        _timestamps[index].hide()
        _activity[index].hide()
    set_process(active)
    _next = 0
    _delay = 0.0


func open_recordings() -> void:
    set_active(false)
    _reviewing = true


func close_recordings() -> void:
    _reviewing = false
    for index in _feeds.size():
        _clear_recording(index)
        DisplayCopy.set_text(_channels[index], DisplayCopy.display("CH %02d  ·  STANDBY") % (index + 1))
        _timestamps[index].hide()
    select_monitor(-1)


func show_recordings(case_file: InvestigationCase, cursor: float, speed: float, playing: bool, seek: bool) -> void:
    if not _reviewing:
        return
    var bundle := case_file.recordings
    var ids := case_file.feeds.keys()
    var clock := case_file.recording_time(cursor)
    for index in _feeds.size():
        var id: String = ids[index]
        var segment := case_file.recording_at(id, cursor)
        var location: String = case_file.feeds[id].location
        var status := "NO EXPORT"
        if segment.is_empty():
            _clear_recording(index)
        else:
            var player := _video_player(index)
            var start: float = segment.start
            var position := (cursor - start) * bundle.seconds_per_case_minute
            var switched: bool = player.stream != segment.stream
            if switched:
                player.stream = segment.stream
                player.play()
            player.speed_scale = speed
            if switched or seek or absf(player.stream_position - position) > 0.28:
                player.stream_position = position
            player.paused = not playing
            var texture := player.get_video_texture()
            if texture and texture.get_height() > 0:
                _materials[index].set_shader_parameter("camera_feed", texture)
                _materials[index].set_shader_parameter("picture_ratio", float(texture.get_width()) / texture.get_height())
                _materials[index].set_shader_parameter("recorded", true)
                _materials[index].set_shader_parameter("live", true)
            status = "PLAY" if playing else "PAUSE"
        DisplayCopy.set_text(_channels[index], DisplayCopy.display("CAM %02d  %s\n%s") % [index + 1, location.to_upper(), status])
        DisplayCopy.set_text(_timestamps[index], (bundle.recorded_date + "  " if bundle and not bundle.recorded_date.is_empty() else "") + clock)
        _timestamps[index].show()
        _activity[index].visible = playing and has_recording_image(index)


func has_recording_image(index: int) -> bool:
    if index < 0 or index >= _recordings.size():
        return false
    var player := _recordings[index]
    var texture := player.get_video_texture()
    return player.is_playing() and texture != null and texture.get_width() > 0


func _video_player(index: int) -> VideoStreamPlayer:
    while _recordings.size() <= index:
        var player := VideoStreamPlayer.new()
        player.expand = true
        player.mouse_filter = Control.MOUSE_FILTER_IGNORE
        player.self_modulate.a = 0.0
        player.volume = 0.0
        add_child(player)
        _recordings.append(player)
    return _recordings[index]


func _clear_recording(index: int) -> void:
    if index < _recordings.size() and _recordings[index].stream:
        _recordings[index].stop()
        _recordings[index].stream = null
        _materials[index].set_shader_parameter("camera_feed", _feeds[index].get_texture())
    _materials[index].set_shader_parameter("live", false)
    _activity[index].hide()


func _process(delta: float) -> void:
    _delay -= delta
    if _delay > 0:
        return
    _delay = maxf(0.0, _delay + REFRESH_STEP)
    _feeds[_next].render_target_update_mode = SubViewport.UPDATE_ONCE
    _materials[_next].set_shader_parameter("live", true)
    if not _timestamps[_next].visible:
        DisplayCopy.set_text(_channels[_next], DisplayCopy.display("LIVE %02d  %s") % [_next + 1, NAMES[_next]])
        _timestamps[_next].show()
    _next = (_next + 1) % _feeds.size()
    var now := Time.get_time_string_from_system()
    if now != _clock:
        _clock = now
        for label in _timestamps:
            label.text = _clock
