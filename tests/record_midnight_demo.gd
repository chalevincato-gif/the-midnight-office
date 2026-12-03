extends SceneTree
## MovieWriter driver. Camera and movement run through the live office scene.

const Office = preload("res://scripts/midnight/office.gd")
const Shift = preload("res://scripts/midnight/shift.gd")
const Anomalies = preload("res://scripts/midnight/anomalies.gd")
const Scene = preload("res://scenes/game/MidnightOffice.tscn")
const POINTS := {
    "mug":Vector2(-1.23,1.55), "folder":Vector2(-2.00,-.57),
    "phone":Vector2(-2.00,-.57), "board":Vector2(-.92,-1.30),
    "review_chair":Vector2(1.64,-.10), "screen":Vector2(1.70,-.12),
    "chair":Vector2(-1.75,-1.34),
}
const WANTED := ["mug_float", "folder_float", "board_memo", "phone_hover", "review_giant"]
const CENTRE := Vector2(-.70,.55)

var office: Office
var _frames := 0
var _subtitle: Label
var _frame_directory := ""


func _initialize() -> void:
    call_deferred("_record")


func _record() -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--frames="):
            _frame_directory = argument.trim_prefix("--frames=")
            DirAccess.make_dir_recursive_absolute(_frame_directory)
    root.set_meta("midnight_save", "res://.godot/midnight-demo-%d" % Time.get_ticks_usec())
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    office.set_language("zh_CN")
    var canvas := CanvasLayer.new()
    canvas.layer = 19
    office.add_child(canvas)
    _subtitle = Label.new()
    _subtitle.add_theme_font_override("font", preload("res://ui/game_locale.gd").chinese_font())
    _subtitle.add_theme_font_size_override("font_size", 17)
    _subtitle.add_theme_color_override("font_outline_color", Color("#26170e"))
    _subtitle.add_theme_constant_override("outline_size", 8)
    _subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    canvas.add_child(_subtitle)
    _subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    _subtitle.offset_top = -38
    _subtitle.offset_bottom = -8
    await _wait(2.0)
    _say("欢迎来到《午夜事务所》。今晚，办公室里有些东西不太对劲。")
    await _wait(6.0)
    _button("开始值班")
    _say("用键盘移动，鼠标观察。对准异常物品，按 E 上报。")
    await _wait(6.0)
    _button("练习上报")
    await _aim("mug", 2.8)
    _key(KEY_E)
    await _wait(2.2)
    var seed_for_demo := _find_seed()
    if seed_for_demo < 0:
        push_error("No seed matched the walkthrough route.")
        quit(1)
        return
    office._seed_override = seed_for_demo
    _button("主菜单")
    _button("仅巡查事务所")
    _say("一班要查出五处异常。及时上报和连续答对都有加分。")
    await _walk(Vector2(-.62,2.75))
    await _walk(CENTRE)
    await _wait(2.0)
    print("Demo seed: ", seed_for_demo, " ", office._order())
    for index in Shift.QUOTA:
        var event := office.shift.schedule[index]
        var entry := _definition(event.id)
        if not await _show_report(event, entry, index == 0):
            quit(1)
            return
        if index + 1 < Shift.QUOTA:
            await _walk(CENTRE)
    _say("五份报告全部归档。结算显示总分、连续正确次数和用时。")
    await _wait(6.5)
    _button("再值一班")
    _say("再值一班，异常的顺序和内容都会变。")
    await _walk(Vector2(-.62,2.75))
    await _walk(CENTRE)
    var first := office.shift.schedule[0]
    if not await _show_report(first, _definition(first.id), false):
        quit(1)
        return
    await _wait(2.0)
    print("Demo checked two live shifts, ", _frames, " frames at 30 fps.")
    quit()


func _find_seed() -> int:
    for value in range(1, 350000):
        var shift := Shift.new()
        shift.begin(Anomalies.CATALOGUE, value, 1)
        var ids := shift.schedule.map(func(event: Dictionary) -> String: return event.id)
        if ids[0] != "mug_float" or not ids.all(func(id: String) -> bool: return id in WANTED):
            continue
        var replay := Shift.new()
        replay.begin(Anomalies.CATALOGUE, value + 1, 2)
        var new_first := _definition(replay.schedule[0].id)
        if new_first.prop != "mug" and POINTS.has(new_first.prop):
            return value
    return -1


func _definition(id: String) -> Dictionary:
    for entry in Anomalies.CATALOGUE:
        if entry.id == id:
            return entry
    return {}


func _show_report(event: Dictionary, entry: Dictionary, first: bool) -> bool:
    if office.shift.elapsed < event.at - 6.0:
        _say("稍后")
        await _wait(.65)
        office.shift.elapsed = event.at - 3.0
        await _wait(.85)
        _subtitle.text = ""
    await _walk(POINTS[entry.prop])
    await _aim(entry.prop, 1.0)
    while office.shift.elapsed < event.at + 1.1:
        await _aim(entry.prop, .5)
    if first:
        _say("咖啡杯浮了起来。对准它，提交第一份报告。")
    await _aim(entry.prop, 2.6)
    if office.target != entry.prop:
        push_error("Demo view missed %s from %s. Viewed %s." % [entry.prop, office.player.position, office.target])
        return false
    _key(KEY_E)
    await _wait(3.1)
    return not office.anomalies.active.has(entry.prop)


func _walk(at: Vector2) -> void:
    _key(KEY_W, true)
    for frame in 150:
        var position := Vector2(office.player.position.x, office.player.position.z)
        var offset := at - position
        if offset.length() < .24:
            break
        var yaw := atan2(-offset.x, -offset.y)
        office.player.rotation.y = lerp_angle(office.player.rotation.y, yaw, .24 if frame < 8 else .5)
        _pitch(lerpf(office.player.look_pitch, -.045, .15))
        await _wait_frames(1)
    _key(KEY_W, false)
    await _wait(.28)


func _aim(prop: String, seconds: float) -> void:
    for frame in maxi(1, int(seconds * 30)):
        var aim := office.anomalies.point(prop) - office.player.camera.global_position
        office.player.rotation.y = lerp_angle(office.player.rotation.y, atan2(-aim.x, -aim.z), .19)
        _pitch(lerpf(office.player.look_pitch, atan2(aim.y, Vector2(aim.x, aim.z).length()), .19))
        await _wait_frames(1)


func _pitch(pitch: float) -> void:
    office.player.look_pitch = pitch
    office.player.camera.rotation.x = pitch


func _button(copy: String) -> void:
    for button: Button in office.desk.find_children("*", "Button", true, false):
        if button.text == copy and button.is_visible_in_tree():
            button.pressed.emit()
            return
    push_error("No visible demo button: " + copy)
    quit(1)


func _key(code: Key, pressed := true) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    if code == KEY_E:
        event = event.duplicate()
        event.pressed = false
        Input.parse_input_event(event)


func _wait(seconds: float) -> void:
    await _wait_frames(int(seconds * 30))


func _wait_frames(count: int) -> void:
    for index in count:
        await process_frame
        if not _frame_directory.is_empty():
            RenderingServer.force_draw(false)
            var frame := root.get_texture().get_image()
            if frame == null or frame.save_jpg(_frame_directory.path_join("%05d.jpg" % _frames), .88) != OK:
                push_error("Gameplay frame %d could not be captured." % _frames)
                quit(1)
                return
        _frames += 1


func _say(copy: String) -> void:
    _subtitle.text = copy
    if copy != "稍后":
        print("DEMO_CUE\t%.3f\t%s" % [float(_frames) / 30.0, copy])
