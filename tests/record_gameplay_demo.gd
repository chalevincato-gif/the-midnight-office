extends "res://tests/account_playthrough.gd"

var _caption: Label
var _next_frame := 0


func _run() -> void:
    for option: String in OS.get_cmdline_user_args():
        if option.begins_with("--directory="):
            _directory = option.trim_prefix("--directory=")
    root.set_meta("casework_profile_path", "")
    root.set_meta("casework_account_test", true)
    root.set_meta("casework_account_directory", _directory)
    root.set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
    root.size = Vector2i(960, 540)
    root.grab_focus()
    process_frame.connect(_pace_frame)
    change_scene_to_file(OFFICE)
    await scene_changed
    office = current_scene as DetectiveOffice
    hero = office.player
    _build_captions()
    await _idle()
    var panel := office._account_panel
    var flow := office.fieldwork
    if TranslationServer.get_locale() != "zh_CN":
        panel._language.pressed.emit()
    await _view(Vector3(.12, .02, 2.32), Vector3(-1.89, 1.35, -2.82))
    _say("欢迎来到《侦探档案》。你将在自己的办公室里调查三起彼此关联的案件。")
    await _wait(6.0)
    _say("首次游玩可以用用户名和至少八位密码注册。注册成功后，系统会直接登录。")
    panel._username.text = "demo_inspector_" + Crypto.new().generate_random_bytes(2).hex_encode()
    var password := Crypto.new().generate_random_bytes(16).hex_encode()
    panel._password.text = password
    await _wait(2.1)
    panel._register.pressed.emit()
    await _idle()
    if not _verified(office._accounts.signed_in(), "Registration failed (%s)" % panel._error):
        return
    await _wait(6.5)
    _say("进入办公室后，案卷、档案室和监控台分别提供不同线索。地图记录你已经探访的停靠层。")
    panel._enter.pressed.emit()
    root.grab_focus()
    await _view(Vector3(.21, .02, 2.24), Vector3(-1.96, 1.35, -2.78))
    await _wait(3.2)
    await _drive(Vector3(-.87, .02, 1.82), false)
    await _aim(Vector3(-3.40, 1.19, -1.73))
    await _wait(7.2)

    _say("第一案从失踪的原型开始。阅读委托说明，再从档案中调出维修申请并将它归档。")
    await _view(Vector3(-1.93, .02, -1.78), Vector3(-3.446, .87, -1.248))
    office._interact("main_desk")
    await _wait(4.0)
    office._close_station()
    await _view(Vector3(7.83, .02, 1.66), Vector3(8.55, 1.02, 1.98))
    office._interact("archive")
    await _wait(1.0)
    _button(office.station_panel, "Document_repair_request").pressed.emit()
    await _wait(3.2)
    _button(office.station_panel, "Collect_repair_request").pressed.emit()
    await _wait(3.0)
    office._close_station()

    _say("私人档案室保存着旧往来函件。归档后，信件会计入这个账户，同一封信只记一次。")
    if not _verified(await _visit_correspondence(), "Closed correspondence did not open"):
        return
    await _wait(2.5)
    _button(office._reader, "FileAccountLetter").pressed.emit()
    await _wait(3.2)
    (office._reader._index.get_child(1) as Button).pressed.emit()
    await _wait(2.5)
    _button(office._reader, "FileAccountLetter").pressed.emit()
    await _wait(3.0)
    office._close_reader()

    _say("四号电梯通向建筑图上没有的停靠层。黄厅的现场资料可单独收进收藏。")
    await _view(Vector3(-.88, .02, 3.76), Vector3(1.23, 1.35, 4.34))
    flow.use(flow.hub_lift.trigger)
    await _wait(2.4)
    flow._travel("yellow")
    await _wait(1.35)
    var level := flow.landing as Level
    var hall := level.center(Vector2i(3, 9))
    await _view(level.to_global(hall + Vector3(.9,.02,.7)), level.to_global(hall + Vector3(-1.5,1.35,-2.1)))
    await _wait(3.4)
    flow._inspect_collection("cleaning_round")
    await _wait(3.0)
    _button(flow._inspection, "KeepFieldCopy").pressed.emit()
    await _wait(2.9)

    _say("找到黄厅的三份调查线索后，回办公室提交笔记。通道图册会随着调查标出新路线。")
    for id: String in flow.survey.YELLOW:
        flow.survey.note(id)
    flow._travel("office")
    await _wait(1.2)
    flow.survey.file_return_notes()
    office._open_casework("atlas")
    await _wait(10.5)
    office._close_casework()

    _say("维修区的返程继电器是第二案的关键。找到它并恢复电路，就能安全返回。")
    flow._travel("utility")
    await _wait(1.25)
    level = flow.landing as Level
    var relay := level.center(Vector2i(4, 1))
    await _view(level.to_global(relay + Vector3(-1.15,.02,1.45)), level.to_global(relay + Vector3(.20,1.4,-1.9)))
    await _wait(5.5)
    flow._restore_relay()
    await _wait(2.5)
    if not flow.survey.observed.has("relay"):
        flow.survey.note("relay")
    flow._travel("office")
    await _wait(1.1)
    flow.survey.file_return_notes()
    flow.survey.compare("passage", ["plate", "carbon", "desk", "relay"])
    flow.survey.file_report()

    _say("证据墙能把不同案件的记录并排放在一起。核对相同的编号，再确认跨案关联。")
    office._open_casework("board")
    await _wait(1.0)
    office._casework._open_pair(["CASE 001/repair_request", "CASE 002/carbon"])
    await _wait(4.2)
    _mark("BD-17")
    await _wait(7.0)
    office._close_casework()

    _say("第三案来到马罗芬车站。比对时刻表、站台和信号记录，就能继续追查最后一班车。")
    flow._travel("platform_0")
    await _wait(1.25)
    var station := flow.landing
    if not _verified(station != null and flow.zone == "platform_0", "Platform 0 did not unlock"):
        return
    await _view(station.to_global(Vector3(-.4,.02,5.37)), station.to_global(Vector3(-2.85,1.77,.28)))
    await _wait(3.7)
    await _view(station.to_global(Vector3(-1.65,.02,-1.96)), station.to_global(Vector3(8.25,1.32,-2.45)))
    await _wait(3.5)
    flow._inspect_station_record("timetable")
    await _wait(4.5)
    flow._close_inspection()

    _say("账户页显示已归档信件、收集物件和成功登录次数。只有窗口在前台且正在游玩时，才累计时长。")
    flow._travel("office")
    await _wait(1.3)
    office._open_account()
    await _drain()
    var stats := office._accounts.progress.stats
    if not _verified(stats.letters == 2 and stats.collected == ["cleaning_round"] and stats.play_seconds > 0,
        "Live account statistics did not arrive"):
        return
    print("DEMO_STATS letters=", int(stats.letters), " items=", stats.collected.size(),
        " logins=", int(stats.logins), " seconds=", int(stats.play_seconds))
    await _wait(10.5)

    _say("现在退出，再用同一个账户登录。服务器会恢复刚才的两封信、现场资料和已累计的游玩时间。")
    panel._logout.pressed.emit()
    await _idle()
    await _wait(2.6)
    panel._password.text = password
    await _wait(1.5)
    panel._login.pressed.emit()
    await _idle()
    if not _verified(office._accounts.signed_in() and office._accounts.progress.stats.logins == 2 and
        office._accounts.progress.stats.letters == 2, "Relogin did not restore statistics"):
        return
    print("DEMO_RELOGIN logins=", int(office._accounts.progress.stats.logins),
        " seconds=", int(office._accounts.progress.stats.play_seconds))
    await _wait(8.3)
    _say("游戏通过本机的 Scala 服务，把账户收藏和时长写入 PostgreSQL。案件进度依然保存在游戏本地。")
    await _wait(10.6)
    print("DEMO_COMPLETE\t", Engine.get_frames_drawn())
    root.close_requested.emit()


func _build_captions() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 24
    root.add_child(layer)
    var strip := PanelContainer.new()
    layer.add_child(strip)
    strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    strip.offset_left = -403
    strip.offset_right = 403
    strip.offset_top = -56
    strip.offset_bottom = -6
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#17120de6")
    style.border_color = Color("#a3845b")
    style.border_width_top = 1
    style.content_margin_left = 13
    style.content_margin_right = 13
    style.content_margin_top = 5
    style.content_margin_bottom = 5
    strip.add_theme_stylebox_override("panel", style)
    _caption = Label.new()
    _caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _caption.add_theme_font_override("font", AccountLocale.chinese_font())
    _caption.add_theme_font_size_override("font_size", 17)
    _caption.add_theme_color_override("font_color", Color("#fff0d1"))
    strip.add_child(_caption)


func _say(copy: String) -> void:
    _caption.text = copy
    print("DEMO_CUE\t", Engine.get_frames_drawn(), "\t", copy)


func _pace_frame() -> void:
    # MovieWriter uses a fixed simulation step and can render faster than wall time.
    # Keep real HTTP deadlines and the monotonic gameplay timer aligned with the capture.
    var now := Time.get_ticks_usec()
    if now < _next_frame:
        OS.delay_usec(_next_frame - now)
    _next_frame = Time.get_ticks_usec() + 33333


func _view(position: Vector3, target: Vector3) -> void:
    await _place(position)
    await _aim(target)


func _verified(ok: bool, reason: String) -> bool:
    if not ok:
        push_error(reason)
        quit(1)
    return ok
