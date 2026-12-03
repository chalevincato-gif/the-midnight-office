extends SceneTree

const OUTPUT := "res://docs/screenshots/desk-art-01"
const SEAT := Vector3(-2.684, 1.285, -1.805)

var office: DetectiveOffice
var failures := 0
var _capture := false


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    root.set_meta("casework_profile_path", "")
    _capture = "--capture" in OS.get_cmdline_user_args()
    change_scene_to_file("res://scenes/game/DetectiveOffice.tscn")
    await scene_changed
    office = current_scene as DetectiveOffice
    await _physics(2)
    _check(office._motion._moving.has_all(["main_desk", "desk_drawer", "telephone"]), "Three authored desk pivots are bound")
    await _place(Vector3(-1.78, .02, -.12), Vector3(-3.50, 1.03, -1.67))
    await _shot("01-complete-desk")
    await _place(Vector3(-.65, .02, .04), Vector3(-2.59, 1.31, -2.38))
    await _shot("03-desk-and-evidence-wall")

    var at := Vector3(-2.03, .01, -1.69)
    await _place(at, Vector3(-2.69, .75, -1.805))
    if not await _use("desk_seat"):
        quit(1)
        return
    await create_timer(.42).timeout
    _check(office.player.seated and office.camera.global_position.distance_to(SEAT) < .045, "Seating interpolates to the new desk view")
    await _shot("02-seated-perspective")
    if "--shots-only" in OS.get_cmdline_user_args():
        quit(int(failures > 0))
        return
    await _sample_frames()

    _look(Vector3(-3.61, 1.18, -2.035))
    await _use("computer")
    _check(office._reader.visible and office.player.seated, "Terminal works from the chair")
    _key(KEY_ESCAPE)
    _check(office.player.seated and not office._reader.visible, "Closing the terminal returns to the seat")

    _look(Vector3(-3.43, .877, -1.246))
    await _use("main_desk")
    await create_timer(.3).timeout
    _check(office.active_station == "main_desk" and office._motion._moving["main_desk"].rotation.z > .7, "The physical file opens at its hinge")
    var lift := office.station_panel.find_child("Document_latch_photo", true, false) as Button
    if lift:
        lift.pressed.emit()
        var collect := office.station_panel.find_child("Collect_latch_photo", true, false) as Button
        if collect:
            collect.pressed.emit()
    _check(office.investigation.has_evidence("latch_photo"), "The original CASE 001 desk clue can be filed")
    _key(KEY_ESCAPE)

    _look(Vector3(-3.44, 1.006, -.855))
    await _use("telephone")
    await create_timer(.43).timeout
    _check(office.active_station == "telephone" and office._handset.is_holding(), "The telephone opens and lifts its handset from the seat")
    _key(KEY_ESCAPE)
    await create_timer(.89).timeout
    _check(office.player.seated and not office._handset.active and not office._audio._line.playing, "Hang-up returns to the chair and stops the line")
    _key(KEY_ESCAPE)
    await create_timer(.42).timeout
    _check(not office.player.seated and office.player.controls_enabled, "Escape stands the player back up")

    await _place(Vector3(-2.08,.01,-.96), Vector3(-3.18,.565,-.885))
    await _use("desk_drawer")
    await create_timer(.3).timeout
    _check(office._drawer_open and office._motion._moving["desk_drawer"].position.x > -3.08, "The brass-handled supply drawer pulls out")
    await _use("desk_drawer")
    _check(not office._drawer_open, "The same interaction closes the supply drawer")

    await _place(Vector3(-.80,.01,-1.95), Vector3(-1.29,1.69,-3.14))
    await _use("evidence_board")
    _check(office.active_station == "evidence_board" and office.station_panel.visible, "The relocated case wall still opens the existing board")
    _key(KEY_ESCAPE)
    print("DESK ART failures=", failures)
    quit(int(failures > 0))


func _place(at: Vector3, target: Vector3) -> void:
    office.player.position = at
    await _physics(2)
    _look(target)


func _look(target: Vector3) -> void:
    office.camera.look_at(target)
    office.player.look_pitch = office.camera.rotation.x


func _use(wanted: String) -> bool:
    await _physics(2)
    var id := "" if not office.current_target else str(office.current_target.get_meta("station_id"))
    _check(id == wanted, "World ray reaches %s (got '%s')" % [wanted, id])
    if id == wanted:
        _key(KEY_E)
        await _physics(2)
    return id == wanted


func _key(code: Key) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.pressed = true
    root.push_input(event, true)


func _physics(count: int) -> void:
    for _tick: int in count:
        await physics_frame


func _shot(name: String) -> void:
    if not _capture:
        return
    await create_timer(.24).timeout
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    _check(image.save_png(OUTPUT.path_join(name + ".png")) == OK, "Captured " + name)


func _sample_frames() -> void:
    var started := Time.get_ticks_usec()
    var last := started
    var times: Array[float] = []
    while last - started < 4100000:
        await process_frame
        var now := Time.get_ticks_usec()
        times.append((now - last) * .001)
        last = now
    times.sort()
    print("DESK PERF %s %.2f FPS p95 %.2f ms worst %.2f ms at %s" % [
        RenderingServer.get_video_adapter_name(), times.size() * 1000000.0 / (last - started),
        times[int((times.size()-1)*.95)], times.back(), root.get_texture().get_size()])


func _check(condition: bool, description: String) -> void:
    if condition:
        print("PASS ", description)
    else:
        failures += 1
        push_error("FAIL " + description)
