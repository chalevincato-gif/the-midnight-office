extends SceneTree

const OUTPUT := "res://docs/screenshots/cozy-office"
const CCTV_OUTPUT := "res://docs/screenshots/cctv-art-02"
const ARCHIVE_OUTPUT := "res://docs/screenshots/archive-art-03"
const INTEGRATION_OUTPUT := "res://docs/screenshots/environment-integration"
const LAYOUT_OUTPUT := "res://docs/screenshots/office-layout-04"
const RECORDING_OUTPUT := "res://docs/screenshots/cctv-pass-05"
const BOOK_OUTPUT := "res://docs/screenshots/archive-books-06"
const CCTV_CHAIR_APPROACH := Vector3(0.91, 0.01, -1.35)
const CCTV_CHAIR_TARGET := Vector3(1.67, 0.72, -1.48)
const CCTV_EYE := Vector3(1.673, 1.274, -1.423)
const VIEWS := [
    ["01-full-office", Vector3(0.20, 0.02, 3.88), Vector3(0.66, 1.35, -1.95)],
    ["02-detective-desk", Vector3(-1.74, 0.02, 0.35), Vector3(-3.42, 1.12, -1.64)],
    ["03-city-window", Vector3(2.53, 0.02, 2.39), Vector3(3.15, 1.72, 15.0)],
    ["04-private-archive", Vector3(5.40, 0.02, 2.05), Vector3(8.06, 1.13, 4.19)],
    ["05-surveillance-bay", Vector3(0.04, 0.02, -1.19), Vector3(1.80, 1.22, -2.88)],
]

var office: DetectiveOffice
var failures := 0
var _capture := false
var _output := OUTPUT


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    root.set_meta("casework_profile_path", "")
    _capture = "--capture" in OS.get_cmdline_user_args()
    change_scene_to_file("res://scenes/game/DetectiveOffice.tscn")
    await scene_changed
    office = current_scene as DetectiveOffice
    await process_frame
    if "--cctv-art" in OS.get_cmdline_user_args():
        await _review_cctv_art()
        return
    if "--archive-art" in OS.get_cmdline_user_args():
        await _review_archive_art()
        return
    if "--environment-integration" in OS.get_cmdline_user_args():
        await _review_integration()
        return
    if "--office-layout" in OS.get_cmdline_user_args():
        await _review_layout()
        return
    if "--cctv-recordings" in OS.get_cmdline_user_args():
        await _review_recording_deck()
        return
    if "--archive-books" in OS.get_cmdline_user_args():
        await _review_archive_books()
        return
    _check(office.player != null and office._motion._moving.has_all(["desk_drawer", "coffee"]), "The remodeled desk and coffee are interactive meshes")
    for view: Array in VIEWS:
        await _place(view[1], view[2])
        await _shot(view[0])

    await _aim_and_use(Vector3(-2.03, 0.01, -1.71), Vector3(-2.70, 0.74, -1.91), "desk_seat")
    await create_timer(0.40).timeout
    _check(office.player.seated and office.camera.global_position.distance_to(Vector3(-2.684, 1.285, -1.805)) < 0.05, "Desk seat lowers the eyes without moving the collision capsule")
    await _shot("06-seated-desk")
    _look(Vector3(-3.60, 1.18, -2.035))
    await _use("computer")
    _check(office._reader.visible and office._seat == "desk_seat", "The seated terminal displays case records")
    _key(KEY_ESCAPE)
    _check(not office._reader.visible and office.player.seated, "Closing the terminal retains the seated perspective")
    await _stand()

    await _aim_and_use(Vector3(-2.08, 0.01, -0.96), Vector3(-3.18, 0.57, -0.885), "desk_drawer")
    await create_timer(0.31).timeout
    _check(office._drawer_open and office._motion._moving["desk_drawer"].position.x > -3.08, "Desk drawer slides open")
    await _use("desk_drawer")
    _check(not office._drawer_open, "The same drawer action closes it")

    await _aim_and_use(Vector3(6.36, 0.01, 3.74), Vector3(5.93, 1.353, 4.735), "books")
    _check(office._reading_book != null, "Reference shelf lifts a physical book")
    await _put_book_back()
    await _aim_and_use(Vector3(6.53, 0.01, 3.36), Vector3(7.31, 0.863, 3.80), "ledger")
    _check(office._reading_book != null, "Archive ledger lifts from the table")
    await _put_book_back()

    await _aim_and_use(Vector3(-1.76, 0.01, 1.65), Vector3(-2.422, 0.55, 1.804), "coffee")
    await create_timer(0.31).timeout
    _check(office._presence.holding_cup and office._motion._moving["coffee"].get_parent() == office._presence.hand, "The actual table cup attaches to the first-person grip")
    var click := InputEventMouseButton.new()
    click.button_index = MOUSE_BUTTON_LEFT
    click.pressed = true
    root.push_input(click, true)
    await create_timer(0.34).timeout
    _check(office._presence.hand.position.z > -0.40, "Click lifts the cup to drink")
    await create_timer(0.55).timeout
    await _aim_and_use(Vector3(-2.87, 0.01, 2.22), Vector3(-3.56, 0.67, 1.98), "lounge_seat")
    await create_timer(0.40).timeout
    _look(office.camera.global_position + Vector3(0.9, -0.90, -0.08))
    await _ticks(2)
    await _shot("07-hands-and-body")
    _check(office._presence.body.visible and office._presence.hand.visible and office.player.seated, "Seated view shows the body and the held mug together")
    _key(KEY_Q)
    _check(not office._presence.holding_cup and office._motion._moving["coffee"].get_parent() == office._motion, "The cup returns to its original tabletop")
    await _stand()

    await _aim_and_use(CCTV_CHAIR_APPROACH, CCTV_CHAIR_TARGET, "cctv_seat")
    await create_timer(0.85).timeout
    _check(office._live._active and office._live._glass[2].visible, "Three 3D office feeds start at the seated surveillance console")
    RenderingServer.force_draw(false)
    for feed: SubViewport in office._live._feeds:
        var image := feed.get_texture().get_image()
        _check(image != null and not image.is_empty() and image.get_pixel(30, 24) != image.get_pixel(86, 58), "Live camera renders the office in its viewport")
    await _measure("seated surveillance with live monitors")
    _look(office._live._glass[1].global_position)
    await _use("cctv")
    _check(office._recording_deck.visible, "Seated player can open synchronized CASE 001 review")
    _key(KEY_ESCAPE)
    await _stand()
    _check(not office._live._active, "Standing disables live render updates")
    await _place(Vector3(0.15, 0.02, 3.54), Vector3(0.6, 1.29, -1.6))
    await _measure("office exploration", true)
    print("COZY OFFICE REVIEW failures=", failures)
    quit(int(failures > 0))


func _review_cctv_art() -> void:
    _output = CCTV_OUTPUT
    await _place(Vector3(0.34, 0.02, -0.92), Vector3(1.92, 1.08, -2.74))
    await _shot("01-complete-workstation")
    await _place(Vector3(0.98, 0.01, -1.69), Vector3(1.74, 1.11, -2.78))
    await _shot("02-monitors-and-equipment")

    await _aim_and_use(CCTV_CHAIR_APPROACH, CCTV_CHAIR_TARGET, "cctv_seat")
    await create_timer(0.85).timeout
    _check(office.player.seated and office.camera.global_position.distance_to(CCTV_EYE) < 0.05 and office._presence.hand.visible,
        "E moves from the chair approach into the fixed surveillance view with hands")
    var live := office._live
    _check(live._active and live._glass.size() == 3, "The three physical CRTs go live in the seat")
    var previous := PackedByteArray()
    for feed: SubViewport in live._feeds:
        var image := feed.get_texture().get_image()
        if image == null or image.is_empty():
            _check(false, "Live viewport contains rendered pixels")
            continue
        var pixels := image.get_data()
        _check(image.get_pixel(30, 24) != image.get_pixel(86, 58) and pixels != previous,
            "A distinct live 3D camera reaches its monitor")
        previous = pixels
    await _shot("03-seated-surveillance")
    var seat_fov := office.camera.fov
    office.camera.fov = 55.0
    _look(Vector3(1.71, 1.14, -2.71))
    await _shot("04-live-feeds")
    office.camera.fov = seat_fov
    await _measure("CCTV seat with three live render targets", true)

    _key(KEY_3)
    _check(_case_timecode().begins_with("CAM 03"), "3 selects the third synchronized CASE 001 recording")
    _key(KEY_ESCAPE)
    await _ticks(2)
    _check(office.player.seated and live._active and not office.station_panel.visible, "Escape returns from playback to the live monitors")
    _look(live._glass[0].global_position)
    await _use("cctv")
    _check(_case_timecode().begins_with("CAM 01"), "E on a physical CRT opens its matching case camera")
    _key(KEY_ESCAPE)
    await _stand()
    _check(not live._active, "Standing returns all three cameras to standby")
    print("CCTV ART REVIEW failures=", failures)
    quit(int(failures > 0))


func _case_timecode() -> String:
    if office._recording_deck.visible:
        return office._recording_controls._timecode.text
    var timecode := office.station_panel.find_child("Timecode", true, false) as Label
    return timecode.text if office.station_panel.visible and timecode else ""


func _review_archive_art() -> void:
    _output = ARCHIVE_OUTPUT
    await _place(Vector3(6.49, 0.02, 0.78), Vector3(7.03, 1.41, 4.10))
    await _shot("01-complete-archive")
    await _measure("archive browsing", true)
    await _place(Vector3(6.42, 0.01, 3.37), Vector3(6.05, 1.57, 4.83))
    await _shot("02-bookshelf-close-up")
    await _aim_and_use(Vector3(6.41, 0.01, 3.68), Vector3(6.19, 1.353, 4.735), "books")
    _check(office._reading_book != null and office._reading_book.edition == "investigation",
        "The selected reference book lifts from its shelf")
    await _put_book_back()
    await _aim_and_use(Vector3(6.30, 0.01, 3.62), Vector3(5.93, 1.353, 4.735), "books")
    _check(office._reading_book != null and office._reading_book.edition == "maintenance", "The second volume opens independently")
    await _put_book_back()

    var drawer: Node3D = office._motion._moving["archive"]
    var rest_x := drawer.position.x
    await _aim_and_use(Vector3(7.83, 0.01, 1.66), Vector3(8.554, 1.018, 1.983), "archive")
    await create_timer(0.32).timeout
    _check(office.active_station == "archive" and drawer.position.x < rest_x - 0.28,
        "The CASE 001 drawer moves and opens the original source review")
    office.station_panel.modulate.a = 0.0
    office.camera.look_at(Vector3(8.84, 1.28, 2.385))
    office.player.look_pitch = 0.0
    await _shot("03-filing-cabinet-and-documents")
    office.station_panel.modulate.a = 1.0
    _key(KEY_ESCAPE)

    var history: Node3D = office._motion._moving["old_files"]
    var history_rest := history.position.x
    await _aim_and_use(Vector3(8.02, 0.01, 1.98), Vector3(8.551, 1.017, 2.42), "old_files")
    await create_timer(0.30).timeout
    _check(office._reader.is_reading("old_files") and history.position.x < history_rest - 0.28 and
        office._reader._index.get_child_count() == 4 and office._reader._index.has_node("ClosedRecordsLedger"),
        "Closed records expose three documents and the case ledger")
    _key(KEY_ESCAPE)
    await create_timer(0.25).timeout
    _check(is_equal_approx(history.position.x, history_rest) and office.investigation.evidence_ids().is_empty(),
        "Closed files refile on exit and leave CASE 001 evidence alone")

    await _aim_and_use(Vector3(6.44, 0.01, 2.45), Vector3(7.37, 0.69, 2.72), "archive_seat")
    await create_timer(0.45).timeout
    _check(office.player.seated and office.camera.global_position.distance_to(Vector3(7.37, 1.246, 2.776)) < 0.04,
        "The archive chair places the player at the reading table")
    await _shot("04-seated-reading-table")
    _look(Vector3(7.31, 0.863, 3.80))
    await _use("ledger")
    _check(office._reading_book != null, "The ledger opens from the seated view")
    await _put_book_back()
    _check(office.player.seated and office._reading_book == null, "Putting away the ledger keeps the player seated")
    await _stand()
    print("ARCHIVE ART REVIEW failures=", failures)
    quit(int(failures > 0))


func _review_integration() -> void:
    _output = INTEGRATION_OUTPUT
    var details := office.get_node("IntegrationArt")
    var city := details.find_child("Rain city silhouettes", true, false) as MeshInstance3D
    var original := office.get_node("OfficeArt").find_child("Beside the city", true, false) as MeshInstance3D
    _check(city != null and city.is_visible_in_tree() and not original.is_visible_in_tree(),
        "The refined 3D courtyard renders from the office")
    await _place(Vector3(0.51, 0.02, 3.72), Vector3(0.69, 1.32, -2.24))
    await _shot("01-full-office")
    await _measure("integrated office", true)
    await _place(Vector3(-1.67, 0.02, -0.16), Vector3(-3.32, 1.17, -1.84))
    await _shot("02-main-desk")
    await _aim_and_use(Vector3(-2.03, 0.01, -1.71), Vector3(-2.70, 0.74, -1.91), "desk_seat")
    await create_timer(0.43).timeout
    _look(Vector3(-3.60, 1.18, -2.035))
    await _use("computer")
    _check(office.player.seated and office._reader.is_reading("computer"),
        "The seated terminal and casework reader still open")
    _key(KEY_ESCAPE)
    await _stand()
    await create_timer(0.80).timeout
    var rain_at_desk: float = office._audio._rain.volume_db
    await _place(Vector3(2.57, 0.02, 2.16), Vector3(3.44, 1.87, 18.5))
    await create_timer(1.15).timeout
    _check(office._audio._room.playing and office._audio._rain.volume_db > rain_at_desk + 3.0,
        "Low room tone plays and the existing rain is louder at the window")
    await _shot("05-rainy-city-window")
    await _place(Vector3(6.50, 0.02, 0.79), Vector3(7.04, 1.41, 4.10))
    await _shot("04-private-archive")

    await _aim_and_use(CCTV_CHAIR_APPROACH, CCTV_CHAIR_TARGET, "cctv_seat")
    await create_timer(0.75).timeout
    _check(office.player.seated and office._live._active, "Surveillance still renders its live feeds from the seat")
    await _shot("03-cctv-workstation")
    await _measure("integrated office with live CCTV", true)
    await _ticks(2)
    await _stand()
    print("ENVIRONMENT INTEGRATION failures=", failures)
    quit(int(failures > 0))


func _review_layout() -> void:
    _output = LAYOUT_OUTPUT
    const SHOTS := [
        ["01-entrance", Vector3(-0.62, 0.02, 4.59), Vector3(0.08, 1.24, -1.55)],
        ["02-desk-and-cctv", Vector3(-0.63, 0.02, 2.21), Vector3(-0.33, 1.23, -2.44)],
        ["03-casework-table", Vector3(-1.41, 0.02, 1.28), Vector3(0.22, 0.93, 0.25)],
        ["04-archive-passage", Vector3(3.35, 0.02, 0.81), Vector3(6.54, 1.38, 3.05)],
        ["05-lounge", Vector3(-0.88, 0.02, 2.61), Vector3(-3.50, 1.00, 1.48)],
    ]
    for shot: Array in SHOTS:
        await _place(shot[1], shot[2])
        await _shot(shot[0])
    await _place(SHOTS[0][1], SHOTS[0][2])
    await _measure("office layout from the entrance", true)

    await _walk_route("Entrance to detective desk", [Vector2(-0.62, 3.63), Vector2(-1.45, 2.87),
        Vector2(-1.46, -.25), Vector2(-1.98, -.25), Vector2(-1.98, -1.19)])
    await _walk_route("Desk to surveillance chair", [Vector2(-1.40, -0.63), Vector2(0.88, -0.65), Vector2(0.88, -1.32)])
    _look(CCTV_CHAIR_TARGET)
    await _use("cctv_seat")
    await create_timer(.63).timeout
    _check(office.player.seated and office._live._active and office.camera.global_position.distance_to(CCTV_EYE) < .05,
        "The moved chair and live screens share the seated view")
    _key(KEY_2)
    _check(_case_timecode().begins_with("CAM 02"), "The relocated console still opens synchronized recordings")
    _key(KEY_ESCAPE)
    await _stand()

    await _walk_route("Surveillance to the casework table", [Vector2(0.88,-0.56),Vector2(1.87,-0.57),
        Vector2(1.90,1.52),Vector2(0.04,1.51)])
    _look(Vector3(-.18,.828,.50))
    await _use("workshop_plan")
    _check(office._reader.is_reading("workshop_plan"), "The shared map opens as a readable coverage sketch")
    _key(KEY_ESCAPE)
    _look(Vector3(.55,.845,.70))
    await _use("table_evidence")
    _check(office._reader.is_reading("table_evidence") and office.investigation.evidence_ids().is_empty(),
        "Opening the working folio leaves evidence collection at its original sources")
    _key(KEY_ESCAPE)

    await _walk_route("Casework table to archive drawers", [Vector2(2.15,1.52), Vector2(2.64,.81),
        Vector2(4.96,.81), Vector2(6.03,1.45), Vector2(7.83,1.66)])
    _look(Vector3(8.554,1.018,1.983))
    await _use("archive")
    _check(office.active_station == "archive", "The existing records are accessible from the new passage")
    _key(KEY_ESCAPE)
    await _walk_route("Archive to the lounge", [Vector2(6.03,1.45), Vector2(4.96,.81), Vector2(2.64,.81),
        Vector2(2.15,1.52), Vector2(-1.04,1.63)])
    _look(Vector3(-2.422,.55,1.804))
    await _use("coffee")
    _check(office._presence.holding_cup, "Lounge coffee remains within reach from the aisle")
    _key(KEY_Q)
    _check(not office._presence.holding_cup, "The cup returns to the original coffee table")
    await _walk_route("Coffee table to sofa approach", [Vector2(-1.60, 2.55), Vector2(-2.76, 2.55)])
    _look(Vector3(-3.56,.67,1.98))
    await _use("lounge_seat")
    await create_timer(.45).timeout
    _check(office.player.seated, "The original sofa seat stays usable")
    await _stand()
    print("OFFICE LAYOUT REVIEW failures=", failures)
    quit(int(failures > 0))


func _walk_route(label: String, stops: Array[Vector2]) -> void:
    for stop in stops:
        var key := InputEventKey.new()
        key.keycode = KEY_W
        key.pressed = true
        Input.parse_input_event(key)
        Input.flush_buffered_events()
        var expires := Time.get_ticks_msec() + 2200
        var offset := stop - Vector2(office.player.position.x, office.player.position.z)
        while offset.length() > .12 and Time.get_ticks_msec() < expires:
            office.player.rotation.y = atan2(-offset.x,-offset.y)
            await physics_frame
            offset = stop - Vector2(office.player.position.x, office.player.position.z)
        var release := key.duplicate() as InputEventKey
        release.pressed = false
        Input.parse_input_event(release)
        Input.flush_buffered_events()
        await _ticks(3)
        if offset.length() > .12:
            _check(false, "%s blocked near %s heading to %s" % [label, office.player.position, stop])
            return
    _check(true, label + " by normal walking input")


func _review_archive_books() -> void:
    _output = BOOK_OUTPUT
    var target := office.get_node("OfficeLayout/Stations/PastLedger") as Area3D
    var ledger := office._archive_books[target]
    var desk_pose := ledger.global_transform
    await _place(Vector3(6.53,.02,3.37), Vector3(7.31,.86,3.80))
    office.player.rotation.y = atan2(-.78, -.43)
    _look(Vector3(7.31,.86,3.80))
    office.camera.fov = 59
    await _shot("01-closed-leather-ledger")
    office.camera.fov = 75
    await _use("ledger")
    await create_timer(1.83).timeout
    _check(ledger.ready_to_read and ledger.get_parent() == office.camera and not office._reader.visible,
        "The ledger lifts as a 3D object and opens in the player's hands")
    await _shot("02-held-open-ledger")
    _key(KEY_RIGHT)
    _check(ledger.turning and ledger._turn.visible, "Next page lifts a two-sided mesh at the hinge")
    if "--capture-book-motion" in OS.get_cmdline_user_args():
        await _capture_book_motion()
    else:
        await _shot("04-leaf-in-motion")
    await create_timer(.80).timeout
    _check(ledger.spread == 1 and ledger._sides[0].albedo_texture.resource_path.ends_with("ledger_02.jpg"),
        "The first turn exposes the two closed-case entries")
    await _shot("03-closed-case-spread")
    _key(KEY_D)
    await create_timer(.81).timeout
    _check(ledger.spread == 2 and not ledger._turn.visible, "The ledger advances to the current docket")
    _key(KEY_A)
    await create_timer(.81).timeout
    _check(ledger.spread == 1 and ledger._blocks[0].visible and ledger._blocks[1].visible, "Backwards turn restores the earlier spread and page stacks")
    await _measure("physical archive ledger")
    await _put_book_back()
    _check(ledger.global_transform.is_equal_approx(desk_pose) and not ledger._sheets[0].visible,
        "The ledger closes and returns to its original table transform")
    var last := office.player.position
    var move := InputEventKey.new()
    move.keycode = KEY_S
    move.pressed = true
    Input.parse_input_event(move)
    Input.flush_buffered_events()
    await _ticks(10)
    move = move.duplicate() as InputEventKey
    move.pressed = false
    Input.parse_input_event(move)
    Input.flush_buffered_events()
    _check(last.distance_to(office.player.position) > .10, "Normal movement resumes after reading")
    await _aim_and_use(Vector3(6.30,.01,3.62), Vector3(5.93,1.353,4.735), "books")
    await create_timer(1.79).timeout
    var reference := office._reading_book
    _check(reference != null and reference.ready_to_read and reference.edition == "maintenance", "The shelf's maintenance handbook opens physically")
    await _shot("05-workshop-handbook")
    await _put_book_back()
    await _aim_and_use(Vector3(6.41,.01,3.68), Vector3(6.19,1.353,4.735), "books")
    await create_timer(1.79).timeout
    reference = office._reading_book
    _check(reference != null and reference.ready_to_read and reference.edition == "investigation", "The investigation handbook uses its own printed content")
    await _put_book_back()
    await _aim_and_use(Vector3(7.83,.01,1.66), Vector3(8.554,1.018,1.983), "archive")
    _check(office.active_station == "archive" and office.station_panel.visible, "The existing archive drawer and CASE 001 documents still open")
    print("PHYSICAL ARCHIVE BOOKS failures=", failures)
    quit(int(failures > 0))


func _put_book_back() -> void:
    if office._reading_book:
        _key(KEY_ESCAPE)
        var deadline := Time.get_ticks_msec() + 3400
        while not office.player.controls_enabled and Time.get_ticks_msec() < deadline:
            await process_frame


func _capture_book_motion() -> void:
    var directory := "res://.godot/book06-motion"
    DirAccess.make_dir_recursive_absolute(directory)
    for frame in 23:
        await create_timer(.026).timeout
        await RenderingServer.frame_post_draw
        var pixels := root.get_texture().get_image()
        pixels.save_jpg(directory.path_join("%03d.jpg" % frame), .87)
        if frame == 5:
            _check(pixels.save_png(_output.path_join("04-leaf-in-motion.png")) == OK,
                "Captured the actual turning leaf")


func _review_recording_deck() -> void:
    _output = RECORDING_OUTPUT
    await _aim_and_use(CCTV_CHAIR_APPROACH, CCTV_CHAIR_TARGET, "cctv_seat")
    await create_timer(0.70).timeout
    _check(office.player.seated and office._live._active, "The seat still opens the live office cameras")
    await _shot("01-seated-live-office")
    _key(KEY_2)
    var deck := office._recording_controls
    _check(office._recording_deck.visible and not office.station_panel.visible and _case_timecode().begins_with("CAM 02"),
        "Camera selection opens the compact transport below the physical screens")
    _key(KEY_SPACE)
    await create_timer(0.32).timeout
    _key(KEY_SPACE)
    var paused := deck._cursor
    await create_timer(0.15).timeout
    _check(paused > 0.0 and is_equal_approx(paused, deck._cursor), "Space starts and pauses the common tape clock")
    _key(KEY_RIGHT)
    _key(KEY_BRACKETLEFT)
    _check(deck._cursor > paused and deck._rate == 0, "Arrows seek and brackets change playback rate")
    _key(KEY_1)
    deck._slider.value = 2.0
    _key(KEY_B)
    _check(deck._bookmark.disabled and not office.investigation.has_evidence("display_access"),
        "Missing video cannot file a clue in the physical review")
    deck.reference_requested.emit(0)
    var reference := office.station_panel._surveillance
    reference._jump(2)
    reference._bookmark_event()
    _check(office.investigation.has_evidence("display_access"), "The original case illustrations still support recording a clue")
    await _shot("03-case-illustration-bookmark")
    _key(KEY_ESCAPE)
    await _ticks(2)
    _key(KEY_1)
    deck._revisit(1)
    _check(is_equal_approx(deck._cursor, 2.0) and deck._history.item_count == 2, "Filed moments return to their camera and timestamp")
    await _shot("02-physical-deck-no-export")
    var box := office._recording_deck.get_global_rect()
    _check(box.end.y <= root.size.y, "The compact transport and all controls fit within 960 × 540")
    _key(KEY_ESCAPE)
    await _ticks(2)
    _check(office.player.seated and office._live._active, "Escape restores live surveillance while seated")
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--decoder-fixture="):
            await _check_native_video(arg.trim_prefix("--decoder-fixture="))
    await _stand()
    print("CCTV RECORDING REVIEW failures=", failures)
    quit(int(failures > 0))


func _check_native_video(path: String) -> void:
    var stream := VideoStreamTheora.new()
    stream.file = path
    var fixture := CctvRecordingSet.new()
    fixture.channels = {
        "display": [{"start": 0, "end": 5, "stream": stream}],
        "corridor": [{"start": 3, "end": 8, "stream": stream}],
    }
    office.case_definition.recordings = fixture
    _key(KEY_2)
    var deck := office._recording_controls
    deck._slider.value = 3.15
    await create_timer(0.36).timeout
    var monitor: VideoStreamPlayer = office._live._recordings[1]
    var earlier := _frame_hash(monitor)
    deck._slider.value = 4.14
    await create_timer(0.36).timeout
    _check(earlier != 0 and _frame_hash(monitor) != earlier and absf(monitor.stream_position - 2.28) < 0.23,
        "Theora produces a different decoded frame after a paused seek")
    deck._slider.value = 3.15
    _key(KEY_SPACE)
    await create_timer(0.40).timeout
    var first: VideoStreamPlayer = office._live._recordings[0]
    _check(not monitor.paused and absf(first.stream_position - monitor.stream_position - 6.0) < 0.27,
        "Overlapping recordings use separate decoder offsets on one timeline")
    await _measure("physical CCTV with two synthetic decoder feeds")
    _key(KEY_SPACE)
    var frozen := monitor.stream_position
    await create_timer(0.2).timeout
    _check(monitor.paused and absf(monitor.stream_position - frozen) < 0.05, "Pausing stops native video advancement")
    deck._slider.value = 5.10
    await create_timer(0.35).timeout
    _check(not office.investigation.has_evidence("corridor_trolley"), "Watching the recorded moment leaves it unfiled")
    _key(KEY_B)
    _check(office.investigation.has_evidence("corridor_trolley"), "B files a decoded recording's canonical observation")
    _key(KEY_ESCAPE)
    await _ticks(2)
    _check(not monitor.is_playing() and monitor.stream == null and office._live._active,
        "Returning to live surveillance unloads the recording clips")
    office.case_definition.recordings = null


func _frame_hash(monitor: VideoStreamPlayer) -> int:
    var texture := monitor.get_video_texture()
    if not texture:
        return 0
    var pixels := texture.get_image()
    return hash(pixels.get_data()) if pixels and not pixels.is_empty() else 0


func _place(at: Vector3, aim: Vector3) -> void:
    office.player.position = at
    await _ticks(2)
    _look(aim)
    await _ticks(2)


func _look(at: Vector3) -> void:
    office.camera.look_at(at)
    office.player.look_pitch = office.camera.rotation.x


func _aim_and_use(at: Vector3, aim: Vector3, id: String) -> void:
    await _place(at, aim)
    await _use(id)


func _use(id: String) -> void:
    await _ticks(2)
    var station := "" if not office.current_target else str(office.current_target.get_meta("station_id"))
    _check(station == id, "World interaction ray points at %s (got '%s')" % [id, station])
    if station != id:
        return
    _key(KEY_E)
    await _ticks(2)


func _stand() -> void:
    if office.player.seated:
        _key(KEY_ESCAPE)
        var stop_at := Time.get_ticks_msec() + 750
        while office.player.changing_posture and Time.get_ticks_msec() < stop_at:
            await process_frame
    _check(not office.player.seated, "Escape restores standing controls")


func _key(code: Key) -> void:
    var key := InputEventKey.new()
    key.keycode = code
    key.pressed = true
    root.push_input(key, true)
    var release := key.duplicate() as InputEventKey
    release.pressed = false
    root.push_input(release, true)


func _ticks(count: int) -> void:
    for index in count:
        await physics_frame


func _shot(label: String) -> void:
    if not _capture:
        return
    await create_timer(0.24).timeout
    await RenderingServer.frame_post_draw
    var texture := root.get_texture().get_image()
    _check(texture.save_png(_output.path_join(label + ".png")) == OK, "Captured " + label)


func _measure(label: String, pan: bool = false) -> void:
    await create_timer(0.4).timeout
    var times: Array[float] = []
    var yaw := office.camera.rotation.y
    var start := Time.get_ticks_usec()
    var last := start
    while last - start < 4500000:
        await process_frame
        var now := Time.get_ticks_usec()
        times.append((now - last) * 0.001)
        last = now
        if pan:
            office.camera.rotation.y = yaw + 0.21 * sin((now - start) * 0.0000015)
    times.sort()
    print("PERF %s: %.2f FPS, p95 %.2f ms, worst %.2f ms, %s" % [
        label, times.size() * 1000000.0 / (last - start), times[int((times.size() - 1) * 0.95)],
        times.back(), RenderingServer.get_video_adapter_name(),
    ])


func _check(success: bool, description: String) -> void:
    if success:
        print("PASS ", description)
    else:
        failures += 1
        push_error("FAIL " + description)
