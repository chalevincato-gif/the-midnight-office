extends SceneTree

const Office = preload("res://scripts/midnight/office.gd")
const Scene = preload("res://scenes/game/MidnightOffice.tscn")
const Shift = preload("res://scripts/midnight/shift.gd")
const Anomalies = preload("res://scripts/midnight/anomalies.gd")
const Locale = preload("res://ui/game_locale.gd")
const VANTAGE := {
    "chair":Vector3(-2.40,.025,-.90), "drawer":Vector3(-2.0,.025,-.68),
    "mug":Vector3(-1.18,.025,1.60), "folder":Vector3(-2.0,.025,-.57),
    "cabinet":Vector3(7.72,.025,1.12), "book":Vector3(6.28,.025,3.88),
    "screen":Vector3(1.68,.025,-.12), "phone":Vector3(-2.0,.025,-.57),
    "lamp":Vector3(-2.57,.025,-.15), "board":Vector3(-.92,.025,-1.30),
    "review_chair":Vector3(1.64,.025,-.10), "clerk":Vector3(6.70,.025,3.35),
    "clock":Vector3(7.18,.025,.75), "window":Vector3(2.79,.025,2.36),
}

var _failures := 0
var _path := "res://.godot/midnight-test-%d" % Time.get_ticks_usec()
var _office: Office


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    root.set_meta("midnight_save", _path)
    root.set_meta("midnight_no_account", true)
    _office = Scene.instantiate()
    root.add_child(_office)
    await physics_frame
    _check(_office.mode == Office.Mode.MENU and _office.desk.visible, "main menu")
    _office.start()
    _check(_office.mode == Office.Mode.TUTORIAL, "first-shift briefing")
    _office.start_practice()
    await create_timer(1.1).timeout
    _check(_office.target == "mug", "practice mug is aimed at spawn")
    _key(KEY_E)
    await _settle()
    _check(_office.desk.practice_passed, "practice filed using E")
    _office.start_office_shift()
    var initial := _office.player.position
    _key(KEY_W)
    await create_timer(.4).timeout
    _key(KEY_W, false)
    _check(_office.player.position.distance_to(initial) > .25, "WASD moves actual player")
    _key(KEY_ESCAPE)
    await _settle()
    var paused_at := _office.shift.elapsed
    await create_timer(.15).timeout
    _check(_office.mode == Office.Mode.PAUSED and _office.shift.elapsed == paused_at, "Esc freezes shift clock")
    _key(KEY_ESCAPE)
    await _settle()
    _check(_office.mode == Office.Mode.SHIFT, "Esc resumes shift")
    await _exercise_office_details()

    var baseline := {}
    for prop: String in _office.anomalies.props:
        var node: Node3D = _office.anomalies.props[prop].node
        baseline[prop] = [node.transform, node.visible]
    var unique := {}
    for entry in Anomalies.CATALOGUE:
        _check(not unique.has(entry.id), "unique ID " + entry.id)
        unique[entry.id] = true
        _check(_office.anomalies.activate(entry.id, 0), "activate " + entry.id)
        _check(not _office.anomalies.activate(entry.id, 0), "prevent conflict " + entry.id)
        _office.anomalies.update(1.3)
        var node: Node3D = _office.anomalies.props[entry.prop].node
        _check(node.transform != baseline[entry.prop][0] or node.visible != baseline[entry.prop][1]
            or entry.has("extra") or entry.has("pulse") or _effect_enabled(entry), "alternate state " + entry.id)
        var at: Vector3 = VANTAGE[entry.prop]
        var offset := _office.anomalies.point(entry.prop) - (at + Vector3.UP * _office.player.eye_height)
        _office._pose(at, atan2(-offset.x, -offset.z), atan2(offset.y, Vector2(offset.x, offset.z).length()))
        await _settle()
        _check(_office.target == entry.prop, "reachable target " + entry.id + " (aimed " + _office.target + ")")
        _office.anomalies.reset()
        _check(node.transform == baseline[entry.prop][0] and node.visible == baseline[entry.prop][1], "restore " + entry.id)
        _check(not _effect_enabled(entry), "restore environment effect " + entry.id)
    _check(_office.anomalies.active.is_empty(), "clean office after all variants")
    await _exercise_environment_reports()
    _check_distribution()

    var patterns := {}
    for seed_value: int in [7, 21, 88, 230, 9182]:
        var first := Shift.new()
        var duplicate := Shift.new()
        first.begin(Anomalies.CATALOGUE, seed_value, 1)
        duplicate.begin(Anomalies.CATALOGUE, seed_value, 1)
        _check(first.schedule == duplicate.schedule, "deterministic seed %d" % seed_value)
        patterns[str(first.schedule)] = true
        _check(first.schedule[4].at >= 180 and first.schedule[4].at < 200, "normal shift pacing")
    _check(patterns.size() == 5, "seed variety")
    var starting_order := _office._order()
    for index in Shift.QUOTA:
        _office.shift.elapsed = _office.shift.schedule[index].at
        await _settle()
        var prop: String = _office.anomalies.active.keys().front()
        _office.target = prop
        _office._report_target()
        _check(_office.shift.score >= (index + 1) * 100, "report awarded " + prop)
    _check(_office.shift.outcome == Shift.Outcome.COMPLETE and _office.mode == Office.Mode.RESULTS, "results")
    _office.start_office_shift()
    _check(_office.level == 2 and _office.shift.overlap == 2, "difficulty after clearance")
    _check(_office._order() != starting_order and _office.anomalies.active.is_empty(), "replay resets and changes arrangement")
    for index in Shift.STRIKES:
        _office.target = "mug"
        _office._report_target()
        _check(_office.shift.score == -30 * (index + 1), "penalty")
    _check(_office.shift.outcome == Shift.Outcome.STRIKES, "strike failure")
    _office.start_office_shift()
    _office.shift.elapsed = Shift.DURATION - .01
    await _settle()
    _check(_office.shift.outcome == Shift.Outcome.TIME, "timeout failure")

    _office.set_language("zh_CN")
    _check(TranslationServer.get_locale() == "zh_CN" and Locale.display("Start Shift") == "开始值班", "Chinese catalogue")
    _check(Locale.display(Anomalies.CATALOGUE[2].name) != Anomalies.CATALOGUE[2].name, "Chinese anomaly copy")
    _check(Locale.display("Read the handover note") == "查看交班便笺", "Chinese environment copy")
    for entry in Anomalies.CATALOGUE:
        if entry.has("effect"):
            _check(Locale.display(entry.name) != entry.name, "Chinese anomaly copy " + entry.id)
    _office.queue_free()
    await process_frame
    await process_frame
    _office = Scene.instantiate()
    root.add_child(_office)
    _check(int(_office.local.get("shifts", -1)) == 3 and int(_office.local.get("detected", -1)) == 5, "offline totals persisted across scene reload")
    _check(TranslationServer.get_locale() == "zh_CN", "language persisted")
    _office.set_language("en")
    _check(Locale.display("Start Shift") == "Start Shift", "English catalogue")
    print("Midnight office: %d failures" % _failures)
    quit(1 if _failures else 0)


func _effect_enabled(entry: Dictionary) -> bool:
    var manager := _office.anomalies
    match entry.get("effect", -1):
        Anomalies.Effect.CLOCK_REVERSE:
            return _office._dressing._reversing
        Anomalies.Effect.CRT_INVERTED:
            return bool(_office._dressing._center_raster.get_shader_parameter("impossible_feed"))
        Anomalies.Effect.RAIN_UPWARD:
            return bool(manager._rain.get_shader_parameter("upward"))
        Anomalies.Effect.CITY_PATTERN:
            return manager._city._facades.all(func(mat: ShaderMaterial) -> bool:
                return bool(mat.get_shader_parameter("synchronized_lights")))
    return false


func _exercise_environment_reports() -> void:
    for entry in Anomalies.CATALOGUE:
        if not entry.has("effect"):
            continue
        _office.start_office_shift()
        var manager := _office.anomalies
        _check(manager.activate(entry.id, 0), "release environment anomaly " + entry.id)
        if entry.prop == "screen":
            _check(not manager.activate("screen_memo", 0), "CRT variants exclude one another")
        elif entry.prop == "window":
            var other := "city_pattern" if entry.id == "rain_upward" else "rain_upward"
            _check(not manager.activate(other, 0), "window variants exclude one another")
        else:
            var dressing := _office._dressing
            var reverse_at: float = dressing.CLOCK_REVERSE_AT + dressing.CLOCK_RAMP_TIME
            manager.update(reverse_at)
            var before := dressing._second.rotation.z
            manager.update(reverse_at + .5)
            _check(wrapf(dressing._second.rotation.z - before, -PI, PI) > 0.0,
                "clock hands travel counterclockwise after the stall")
        await _aim(VANTAGE[entry.prop], manager.point(entry.prop))
        _key(KEY_E)
        await _settle()
        _check(_office.shift.detected == 1 and _office.shift.score >= 100, "E reports " + entry.id)
        _check(not _effect_enabled(entry), "report restores " + entry.id)
        manager.activate(entry.id, 0)
        _office.start_office_shift()
        _check(not _effect_enabled(entry), "restart restores " + entry.id)


func _check_distribution() -> void:
    var catalogue := {}
    var occurrences := {}
    for entry in Anomalies.CATALOGUE:
        catalogue[entry.id] = entry.prop
    for seed_value in 256:
        var plan := Shift.new()
        plan.begin(Anomalies.CATALOGUE, seed_value, 1)
        var targets := {}
        for event: Dictionary in plan.schedule:
            targets[catalogue[event.id]] = true
            occurrences[event.id] = true
        _check(targets.size() == Shift.QUOTA, "seed %d has five distinct targets" % seed_value)
    _check(occurrences.size() == Anomalies.CATALOGUE.size(), "seed sweep schedules every anomaly")


func _exercise_office_details() -> void:
    var dressing := _office._dressing
    var starting_score := _office.shift.score
    var starting_strikes := _office.shift.mistakes
    _office.set_volume(.35)
    _check(is_equal_approx(_office._audio.get_level("Master"), .35), "master volume changes the audio mix")
    _office.set_volume(.85)
    await _aim(Vector3(-1.87,.025,-1.44), Vector3(-2.075,.925,-2.865))
    _check(_office.amenity_target == "office_radio", "radio is reachable")
    _key(KEY_F)
    await _settle()
    _check(_office._audio.radio_on, "F switches on radio")
    var needle := dressing.amenities._radio_needle
    await create_timer(.27).timeout
    _check(is_equal_approx(needle.rotation.z, -.62), "radio needle tunes in")
    _key(KEY_F)
    await _settle()
    _check(not _office._audio.radio_on, "F switches off radio")

    await _aim(Vector3(-1.34,.025,1.15), Vector3(-2.45,.573,1.18))
    _check(_office.amenity_target == "kettle", "kettle is reachable")
    var before := dressing._second.rotation.z
    _key(KEY_F)
    await _settle()
    _check(dressing.instruction("kettle") == "Kettle is warming", "F starts kettle")
    _check(dressing._steam.visible, "the kettle steams while warming")
    await create_timer(3.0).timeout
    _check(dressing.amenities.tea_ready and dressing._second.rotation.z != before, "kettle and wall clock advance")
    _key(KEY_F)
    await _settle()
    _check(not dressing.amenities.tea_ready, "F pours the cup")
    _check(not dressing._steam.visible, "steam stops after pouring")

    await _aim(Vector3(1.50,.025,1.19), Vector3(.54,.869,.70))
    _check(_office.amenity_target == "shift_note", "handover note is reachable")
    _key(KEY_F)
    await _settle()
    _check("Spare key" in _office.desk._receipt.text, "F reads the handover note")
    await create_timer(.13).timeout
    _check(dressing._note.rotation.x < -.02, "handover note lifts")
    if dressing._paper_motion.is_running():
        await dressing._paper_motion.finished
    _check(is_zero_approx(dressing._note.rotation.x), "handover note returns flat")
    _check(_office.shift.score == starting_score and _office.shift.mistakes == starting_strikes, "ambient interactions leave scoring alone")


func _aim(at: Vector3, look_at: Vector3) -> void:
    var offset := look_at - (at + Vector3.UP * _office.player.eye_height)
    _office._pose(at, atan2(-offset.x, -offset.z), atan2(offset.y, Vector2(offset.x, offset.z).length()))
    await _settle()


func _key(code: Key, pressed := true) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func _settle() -> void:
    await physics_frame
    await physics_frame
    await physics_frame


func _check(ok: bool, description: String) -> void:
    if not ok:
        _failures += 1
        push_error(description)
