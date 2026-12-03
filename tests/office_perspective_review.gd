extends SceneTree

const OFFICE := "res://scenes/game/DetectiveOffice.tscn"
const OUTPUT := "res://docs/screenshots/dual-perspective-11"
const POLISH_OUTPUT := "res://docs/screenshots/interaction-polish-12"
const Reach = preload("res://scripts/character/detective_reach.gd")

var office: DetectiveOffice
var actor: DetectivePlayer
var failures := 0
var capture := false
var output := OUTPUT


func _initialize() -> void:
    _run.call_deferred()


func _run() -> void:
    root.set_meta("casework_profile_path", "")
    capture = "--capture" in OS.get_cmdline_user_args()
    if "--interaction-polish" in OS.get_cmdline_user_args():
        output = POLISH_OUTPUT
    Engine.max_fps = 60
    root.set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
    change_scene_to_file(OFFICE)
    await scene_changed
    office = current_scene as DetectiveOffice
    actor = office.player
    await _wait(.25)
    var session := office.investigation
    var skin := actor.avatar
    _check(office.camera.current and not actor.perspective.third_person
        and is_equal_approx(office.camera.position.y, 1.65), "Fresh office uses the 1.65 m first-person eye")
    _check(is_zero_approx(float(actor.animation_tree.get("parameters/Locomotion/blend_position"))),
        "Stationary detective starts in Idle")
    await _place(actor.spawn_position, -.2)
    var initial_yaw := actor.rotation.y
    var initial_pitch := actor.look_pitch
    _mouse(Vector2(94, 34))
    var moved_yaw := angle_difference(initial_yaw, actor.rotation.y)
    var moved_pitch := actor.look_pitch - initial_pitch
    _check(absf(moved_yaw + .235) < .025 and absf(moved_pitch + .085) < .025,
        "First-person mouse look changes yaw and pitch (%.3f, %.3f)" % [moved_yaw, moved_pitch])

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    await _place(Vector3(-.62, .025, 4.97), 0.0)
    _key(KEY_S, true)
    await _wait(.45)
    _key(KEY_S, false)
    _check(actor.position.z < 5.13 and actor.is_on_floor() and office.camera.current,
        "Player capsule blocks movement through the entry wall")
    await _mode(true)
    _check(actor.perspective.clearance < .75 and not actor.perspective.shows_avatar(),
        "Third-person sweep retracts at the entry wall and keeps the mesh clear of the lens")
    await _mode(false)

    await _place(Vector3(-.62, .025, 4.15), 0.0)
    _key(KEY_W, true)
    await _wait(.30)
    var speed := actor.walking_speed
    _check(absf(speed - 1.50) < .06, "Office walk reaches 1.50 m/s")
    await _check_foot_plants()
    speed = actor.walking_speed
    var old_position := actor.position
    _tap(KEY_V)
    _check(office.camera.current and actor.position.is_equal_approx(old_position) and is_equal_approx(actor.walking_speed, speed),
        "V changes the camera request without replacing or moving the active player")
    await _wait(.14)
    _check(actor.perspective._blend > 0.0 and actor.perspective._blend < 1.0
        and absf(actor.walking_speed - speed) < .08, "Camera blends while walking velocity continues")
    await _wait(.68)
    _key(KEY_W, false)
    await _wait(.20)
    _check(actor.perspective.shows_avatar() and actor.avatar == skin and office.investigation == session,
        "The same rig and investigation are active in the third-person office view")

    actor.set_controls_enabled(true)
    await _place(Vector3(.25, .02, 1.98), .35)
    await _wait(.40)
    var yaw := actor.rotation.y
    var facing := actor.avatar.global_rotation.y
    _mouse(Vector2(119, 18))
    var orbit_turn := angle_difference(yaw, actor.rotation.y)
    await physics_frame
    var body_turn := angle_difference(facing, actor.avatar.global_rotation.y)
    _check(absf(orbit_turn + .2975) < .04 and absf(body_turn) < .08,
        "Mouse orbits the avatar without making an idle detective spin (camera %.3f, body %.3f)" % [orbit_turn, body_turn])
    _check(actor.perspective.view().global_position.distance_to(office.camera.global_position) > 1.2,
        "Follow camera keeps a readable distance in the open office")
    await _shot("02-third-person-office")
    # The remaining lane check drives keyboard movement. Keep desktop mouse
    # motion from turning that straight line into nearby office furniture.
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    await _place(Vector3(.05, .02, 2.27), 0.0)
    _key(KEY_SHIFT, true)
    _key(KEY_D, true)
    await _wait(.51)
    _check(actor.walking_speed > 3.6 and float(actor.animation_tree.get("parameters/Locomotion/blend_position")) > 3.6,
        "Shift reaches running speed and drives the run blend")
    _check(actor.avatar.global_basis.z.dot(Vector3(actor.velocity.x, 0, actor.velocity.z).normalized()) > .77,
        "The avatar turns toward its movement direction")
    _key(KEY_D, false)
    _key(KEY_SHIFT, false)
    await _wait(.42)
    actor.set_controls_enabled(true)
    _check(is_zero_approx(actor.walking_speed), "Releasing movement returns the character to idle")
    _check(is_zero_approx(float(actor.animation_tree.get("parameters/Locomotion/blend_position"))),
        "Standing still has no walk or run blend")

    var drawer_approach := Vector3(-2.08, .015, -.96)
    var drawer := Vector3(-3.18, .57, -.885)
    if await _use(drawer_approach, drawer, "desk_drawer"):
        await _wait(.28)
        _check(office._drawer_open and actor.animation_tree.get("parameters/InspectShot/active"),
            "Third-person drawer interaction plays the inspection gesture")
        var facing_drawer := drawer - actor.global_position
        facing_drawer.y = 0
        _check(actor.avatar.global_basis.z.dot(facing_drawer.normalized()) > .9,
            "The detective turns toward the drawer instead of reaching across the desk")
        await _shot("03-third-person-desk")
        _tap(KEY_E)
        await _wait(.22)

    if await _use(Vector3(-1.76, .015, 1.65), Vector3(-2.422, .55, 1.804), "coffee"):
        var cup: Node3D = office._motion._moving["coffee"]
        var cradle := cup.global_transform
        await _wait(.39)
        _check(office._cup_pending and not office._presence.holding_cup and cup.global_transform.is_equal_approx(cradle),
            "Third-person cup stays on the table while the arm approaches")
        await _wait(.12)
        var gap := (actor.right_hand.global_transform * Reach.CUP_GRIP).distance_to(cradle.origin)
        _check(gap < .14, "Hand reaches the cup before attachment (%.3f m)" % gap)
        await _shot("08-coffee-contact")
        await _wait(.18)
        _check(office._presence.holding_cup and office._motion._moving["coffee"].get_parent() == actor.right_hand
            and actor.animation_tree.get("parameters/PickupShot/active"), "The shared pickup clip lifts the actual cup onto the rig's hand")
        await _wait(.29)
        await _shot("04-third-person-pickup")
        await _wait(1.36)
        _check(not actor.animation_tree.get("parameters/PickupShot/active") and actor._gesture.is_empty(),
            "Pickup releases cleanly back to Idle")
        var click := InputEventMouseButton.new()
        click.button_index = MOUSE_BUTTON_LEFT
        click.pressed = true
        root.push_input(click, true)
        await _wait(.37)
        _check(actor.hand_reach.local_target and actor.hand_reach.influence > .9,
            "Sipping raises the held cup without replaying Pickup")
        var sip_hand := actor.right_hand.global_position
        _tap(KEY_Q)
        _check(actor.hand_reach.local_target and actor.right_hand.global_position.distance_to(sip_hand) < .02,
            "A set-down request during a sip starts from the current pose")
        await _wait(.36)
        _check(office._presence.holding_cup and actor.animation_tree.get("parameters/PutDownShot/active"),
            "Set-down plays the pickup clip in reverse and holds the cup until contact")
        await _wait(.44)
        _check(not office._presence.holding_cup and cup.global_transform.is_equal_approx(cradle)
            and cup.get_parent() == office._motion, "Set-down releases the cup at its original tabletop transform")
        await _shot("09-coffee-return")
        _tap(KEY_E)
        await _wait(.74)
        await _mode(false)
        _check(office._motion._moving["coffee"].get_parent() == office._presence.hand,
            "Switching to first person transfers the same cup to the interaction hand")
        _tap(KEY_Q)
        _check(not office._presence.holding_cup, "The carried cup returns to the tabletop")
    await _mode(false)

    if await _use(Vector3(-1.93, .015, -1.78), Vector3(-3.446, .87, -1.248), "main_desk"):
        await _wait(.31)
        _check(office.station_panel.visible, "The physical case folder opens in first person")
        _press("Document_latch_photo")
        await _wait(.20)
        _check(actor.animation_tree.get("parameters/PickupShot/active"), "Lifting the case photograph cues the evidence pickup")
        _press("InspectPhotoDetail")
        await _wait(.23)
        _check(actor.animation_tree.get("parameters/InspectShot/active"), "Marking the photo detail cues Inspect")
        _press("Collect_latch_photo")
        await _mode(true)
        _check(office.station_panel.visible and office.active_station == "main_desk"
            and session.has_evidence("latch_photo"), "V during document inspection preserves the open page and filed clue")
        _tap(KEY_ESCAPE)
        await _wait(.24)

    if await _use(Vector3(-2.03, .015, -.85), Vector3(-3.34, 1.0, -.855), "telephone"):
        await _wait(1.10)
        _check(office._handset.is_holding() and office._interview._connected and office.camera.current,
            "Starting a call from third person preserves the held first-person receiver")
        _tap(KEY_V)
        _tap(KEY_V)
        _check(office._call_dock.visible and office._handset.is_holding() and actor.perspective.third_person
            and "After this close-up" in office._perspective_notice.text, "Two V presses during the call keep it live and select the return view")
        await _shot("05-telephone-close-up")
        _tap(KEY_ESCAPE)
        await _wait(1.25)
        _check(actor.controls_enabled and actor.perspective.view() != office.camera,
            "Hanging up restores the selected third-person view")

    if await _use(Vector3(6.53, .015, 3.36), Vector3(7.31, .863, 3.80), "ledger"):
        await _wait(1.82)
        var book := office._reading_book
        _check(book != null and book.ready_to_read and office.camera.current, "The world ledger still opens and is readable from third-person approach")
        _tap(KEY_RIGHT)
        _check(book != null and book.turning, "The archive book still turns a physical page")
        await _wait(.62)
        _tap(KEY_ESCAPE)
        await _wait(1.45)
        _check(office._reading_book == null and actor.controls_enabled, "Closing the book restores shared movement")

    if await _use(Vector3(.91, .015, -1.35), Vector3(1.67, .72, -1.48), "cctv_seat"):
        await _wait(.63)
        _check(actor.seated and office.camera.current and office._live._active,
            "The CRT chair retains its physical first-person view and live monitors")
        await _shot("06-seated-cctv")
        _tap(KEY_1)
        await _wait(.19)
        _check(office._recording_deck.visible, "The seated CRT transport opens normally")
        _tap(KEY_ESCAPE)
        _tap(KEY_ESCAPE)
        await _wait(.83)
        _check(not actor.seated and actor.perspective.view() != office.camera, "Standing from CCTV returns to third-person exploration")

    await _mode(false)
    await _place(Vector3(-1.90, .015, -1.58), 1.26, -.20)
    await _shot("01-first-person-office")
    actor.look_pitch = -1.24
    office.camera.rotation.x = actor.look_pitch
    await _wait(.2)
    _check(actor._eye_body.visible and actor._eye_body.mesh.get_surface_count() > 0,
        "Looking down uses the same animated skin for the lower body without the head")
    await _shot("07-first-person-body")
    _check(office.investigation == session and session.has_evidence("latch_photo") and actor.avatar == skin,
        "One investigation and avatar survive every perspective change")
    await _benchmark(false)
    await _benchmark(true)
    print("DUAL PERSPECTIVE failures=%d" % failures)
    office.queue_free()
    await process_frame
    quit(int(failures != 0))


func _place(at: Vector3, yaw: float, pitch: float = 0.0) -> void:
    actor.position = at
    actor.rotation.y = yaw
    actor.look_pitch = pitch
    office.camera.rotation = Vector3(pitch, 0, 0)
    await _wait(.12)


func _use(at: Vector3, point: Vector3, id: String) -> bool:
    await _place(at, 0.0)
    office.camera.look_at(point)
    actor.look_pitch = office.camera.rotation.x
    if actor.perspective.third_person:
        await _wait(.37)
        # Bring the visible reticle over the same world prop as a player would with the mouse.
        for pass_index in 12:
            var view := actor.perspective.view()
            var wanted := (view.global_position - point).normalized()
            var correction := Quaternion(view.global_basis.z, wanted)
            office.camera.global_basis = Basis(correction) * office.camera.global_basis
            await physics_frame
            await process_frame
    await _wait(.09)
    var target := str(office.current_target.get_meta("station_id")) if office.current_target else ""
    _check(target == id, "%s aims at %s (got %s)" % [
        "Third person" if actor.perspective.third_person else "First person", id, target])
    if target != id:
        return false
    _tap(KEY_E)
    await _wait(.07)
    return true


func _mode(third: bool) -> void:
    if actor.perspective.third_person != third:
        _tap(KEY_V)
    await _wait(.39)


func _press(label: String) -> void:
    var button := office.station_panel.find_child(label, true, false) as Button
    _check(button != null and not button.disabled, "%s is actionable" % label)
    if button and not button.disabled:
        button.pressed.emit()


func _benchmark(third: bool) -> void:
    await _place(Vector3(-.8, .015, 2.2), .1, -.13)
    await _mode(third)
    for step in 75:
        await process_frame
        _mouse(Vector2(.86, 0))
    actor.rotation.y = .1
    var start := Time.get_ticks_usec()
    var now := start
    var last := start
    var window_start := start
    var window_frames := 0
    var frames := 0
    var minimum := INF
    var worst := 0.0
    while now - start < 9000000:
        await process_frame
        now = Time.get_ticks_usec()
        worst = maxf(worst, (now - last) / 1000.0)
        last = now
        frames += 1
        window_frames += 1
        _mouse(Vector2(.86, 0))
        if now - window_start >= 1000000:
            minimum = minf(minimum, window_frames * 1000000.0 / (now - window_start))
            window_frames = 0
            window_start = now
    var average := frames * 1000000.0 / (now - start)
    print("PERF %s | %s | %s | avg %.2f FPS | min 1-second %.2f FPS | worst %.2f ms | %.2f seconds" % [
        "THIRD PERSON" if third else "FIRST PERSON", RenderingServer.get_video_adapter_name(),
        root.get_texture().get_size(), average, minimum, worst, (now - start) / 1000000.0])
    _check(root.get_texture().get_size() == Vector2(960, 540) and minimum >= 30, "Perspective sustains 30 FPS at 960 × 540")


func _check_foot_plants() -> void:
    var rig := actor.right_hand.get_parent() as Skeleton3D
    var feet := [rig.find_bone("Foot_L"), rig.find_bone("Foot_R")]
    var prior: Array[Vector3] = []
    var distance := 0.0
    var seconds := 0.0
    for sample in 24:
        await process_frame
        var points: Array[Vector3] = []
        for foot: int in feet:
            points.append(rig.to_global(rig.get_bone_global_pose(foot).origin))
        if not prior.is_empty():
            for i in feet.size():
                if absf(points[i].y - .115) < .011 and absf(points[i].y - prior[i].y) < .0015:
                    distance += Vector2(points[i].x - prior[i].x, points[i].z - prior[i].z).length()
                    seconds += actor.get_process_delta_time()
        prior = points
    var drift := distance / maxf(seconds, .001)
    _check(seconds > .12 and drift < .50, "Planted walk ankle drift averages %.2f m/s" % drift)


func _shot(name: String) -> void:
    if not capture:
        return
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
    await process_frame
    RenderingServer.force_draw(false)
    _check(root.get_texture().get_image().save_png(output.path_join(name + ".png")) == OK, "Captured " + name)


func _wait(seconds: float) -> void:
    await create_timer(seconds).timeout


func _mouse(relative: Vector2) -> void:
    var event := InputEventMouseMotion.new()
    event.screen_relative = relative
    event.relative = relative
    root.push_input(event, true)


func _tap(code: Key) -> void:
    _key(code, true)
    _key(code, false)


func _key(code: Key, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func _check(ok: bool, message: String) -> void:
    if ok:
        print("PASS ", message)
    else:
        failures += 1
        push_error("FAIL " + message)
