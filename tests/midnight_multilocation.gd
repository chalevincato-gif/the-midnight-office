extends SceneTree

const Office = preload("res://scripts/midnight/office.gd")
const Scene = preload("res://scenes/game/MidnightOffice.tscn")
const Shift = preload("res://scripts/midnight/shift.gd")
const Anomalies = preload("res://scripts/midnight/anomalies.gd")
const Field = preload("res://scripts/midnight/field_anomalies.gd")
const Stops = preload("res://scripts/expedition/destinations.gd")
const Flow = preload("res://scripts/expedition/expedition_flow.gd")
const Locale = preload("res://ui/game_locale.gd")
const FIELD_VIEWS := {
    "hall_sign":Vector3(-4.2,.025,-4.2), "hall_wall":Vector3(21,.025,.80),
    "hall_light":Vector3(12.6,.025,.90), "lift_conduit":Vector3(0,.025,-3.0),
    "return_relay":Vector3(4.2,.025,-20.55), "stores_cart":Vector3(5.45,.025,-20.6),
    "departure_board":Vector3(-3.51,.025,2.5), "platform_ticket":Vector3(3.69,.025,-1.78),
    "dispatch_door":Vector3(10.83,.025,1.82),
}

var office: Office
var flow: Flow
var failures := 0
var trip_count := 0
var landing_sizes := {}
var hub_memory: Array[int] = []
var audio_node_count := -1
var directory := "res://.godot/route-test-%d" % Time.get_ticks_usec()
var catalogue := Anomalies.CATALOGUE + Field.CATALOGUE
var entries := {}


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    for entry: Dictionary in catalogue:
        entries[entry.id] = entry
    _check(entries.size() == 27, "27 unique anomaly IDs")
    var routes := {}
    var seen := {}
    for seed_value in 256:
        var plan := _plan(seed_value)
        var mirror := _plan(seed_value)
        _check(plan.schedule == mirror.schedule and plan.assignment == mirror.assignment, "seed reproduction")
        _check(plan.schedule.size() == 5 and plan.assignment.size() in [2,3], "five reports and two or three stops")
        routes[str(plan.assignment)] = true
        var targets := {}
        for event: Dictionary in plan.schedule:
            var entry: Dictionary = entries[event.id]
            targets[[event.location, entry.prop]] = true
            seen[event.id] = true
        _check(targets.size() == 5, "target exclusion")
        for stop in plan.assignment:
            _check(plan.remaining_at(stop) > 0, "assignment includes local report")
    _check(routes.size() == 10 and seen.size() == entries.size(), "all routes and variants can occur")

    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()
    var session := office.shift
    _check(office.current_stop() == Stops.HUB and session.assignment.size() == 3, "start at G with a field assignment")
    _check(office.desk._route.visible and "Yellow Halls" in office.desk._route.text, "HUD lists assigned floors")
    _check(not flow._can_travel("wrong") and not flow._can_travel(Stops.HUB), "invalid and current buttons rejected")
    var unopened: Dictionary = session.schedule.front()
    _check(not session.can_report(unopened.id, unopened.location), "unreleased report rejected")
    session.elapsed = 18.0
    await _steps(10)
    _check(session.released.size() == 5, "scheduled effects release independent of visited floor")

    if not await _trip(Stops.YELLOW):
        quit(1)
        return
    var active_id: String = session.anomalies_at(Stops.YELLOW)[0]
    _check(not session.can_report(active_id, Stops.UTILITY), "report cannot be filed on another floor")
    if not await _trip(Stops.UTILITY):
        quit(1)
        return
    await _check_landing_recovery()
    if not await _trip(Stops.YELLOW):
        quit(1)
        return
    var resumed: Dictionary = office.anomalies.active.get(entries[active_id].prop, {})
    _check(resumed.get("since") == session.released[active_id], "anomaly and age rehydrate after revisiting a floor")
    var time_before := session.elapsed

    for stop: String in session.assignment:
        if office.current_stop() != stop and not await _trip(stop):
            quit(1)
            return
        var pending := session.anomalies_at(stop)
        for id: String in pending:
            await _report(id)
            if session.detected == 1 and session.mistakes == 0:
                await _report(id)
                _check(session.detected == 1 and session.score < 130 and session.mistakes == 1,
                    "duplicate is an incorrect report and cannot score twice")
        _check(session.remaining_at(stop) == 0, "floor cleared")
    _check((session == office.shift and session.detected == 5 and session.reported.size() == 5
        and session.outcome == Shift.Outcome.RETURN_TO_OFFICE), "five reports require a physical return")
    _check(session.elapsed >= time_before and not flow._can_travel(Stops.YELLOW), "return trip only")
    if not await _trip(Stops.HUB):
        quit(1)
        return
    _check(office.mode == Office.Mode.RESULTS and session.outcome == Shift.Outcome.COMPLETE, "return clears shift and opens results")
    _check(office.local.shifts == 1 and office.local.detected == 5 and session.best_streak == 4, "existing totals and streak")

    for stop: String in [Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM]:
        office._seed_override = null
        office.start_shift()
        if not await _trip(stop):
            quit(1)
            return
        for entry in Field.CATALOGUE:
            if entry.location != stop:
                continue
            var variant: String = entry.id
            var prop: String = entry.prop
            office.anomalies.reset()
            var original: Transform3D = office.anomalies.props[prop].node.transform
            var since := office.shift.elapsed - 3.0
            _check(office.anomalies.activate(variant, since), "activate " + variant)
            _check(not office.anomalies.activate(variant, since), "reject duplicate activation " + variant)
            office.anomalies.update(office.shift.elapsed)
            await _aim_prop(prop)
            _check(office.target == prop, "E target for " + variant + " (aimed " + office.target + ")")
            office.anomalies.reset()
            _check(office.anomalies.props[prop].node.transform == original, "restore normal prop " + variant)
            if entry.has("extra"):
                _check(not office.anomalies.extras[entry.extra].visible, "restore normal overlay " + variant)
            office.anomalies.activate(variant, office.shift.elapsed)
            office.anomalies.reset()
        if not await _trip(Stops.HUB):
            quit(1)
            return
    _check(office.anomalies.props.size() == 14 and office.anomalies._field_extras.is_empty(), "no retained anomaly bindings")

    office.start_shift()
    if not await _trip(Stops.UTILITY):
        quit(1)
        return
    office.anomalies.reset()
    for i in 3:
        await _report("maintenance_return_flow")
    _check(office.mode == Office.Mode.RESULTS and office.shift.outcome == Shift.Outcome.STRIKES, "three strikes end a field shift")
    _check(office.current_stop() == Stops.HUB and flow.landing == null, "failure cleans up and returns to G")
    office.replay()
    if not await _trip(Stops.PLATFORM):
        quit(1)
        return
    office.shift.elapsed = Shift.DURATION - .01
    await _steps(5)
    _check(office.shift.outcome == Shift.Outcome.TIME and office.mode == Office.Mode.RESULTS, "timeout on a landing")
    _check(office.current_stop() == Stops.HUB and flow.landing == null, "timeout clears the landing")

    office.set_language("zh_CN")
    _check(Locale.display("Marrow Fen Station") == "马罗芬站"
        and Locale.display("The stores trolley has left the floor.") == "物料推车离开了地面。", "Chinese route and anomaly copy")
    office.queue_free()
    await _steps(3)
    office = Scene.instantiate()
    root.add_child(office)
    _check(office.local.shifts == 3 and office.local.detected == 5 and office.local.language == "zh_CN", "offline totals and language reload")
    office.set_language("en")
    _check(Locale.display("Marrow Fen Station") == "Marrow Fen Station", "English route copy")
    print("Multi-location: %d failures across %d physical lift trips" % [failures, trip_count])
    print("Landing descendants: ", landing_sizes, " | session audio children: ", audio_node_count)
    if not hub_memory.is_empty():
        print("Returned office static memory (bytes): ", hub_memory)
    office.queue_free()
    await _steps(3)
    quit(1 if failures else 0)


func _check_landing_recovery() -> void:
    var origin := flow.landing
    var porter := office.landing_life.staff
    var voices := get_nodes_in_group("midnight_world_voices").size()
    flow._show_lift()
    _key(KEY_ESCAPE)
    await _steps(4)
    _check(not flow._menu.visible and office.landing_life.can_process(), "canceling selection keeps the landing live")
    # Inject the state at the end of a failed load without altering project resources.
    flow.busy = true
    office._hold_for_travel()
    flow._cabin.board("02")
    flow._veil.show()
    flow._veil.modulate.a = 1.0
    flow._in_transit.show()
    office._audio.lift_sound("depart")
    await flow._restore_failed_ride()
    _check(flow.landing == origin and office.landing_life.staff == porter and office.landing_life.can_process(),
        "failed load preserves the current floor and resumes the same porter")
    _check(not flow.busy and not flow._veil.visible and office.player.controls_enabled
        and get_nodes_in_group("midnight_world_voices").size() == voices,
        "failed load releases the cabin and retains only the current floor's voices")


func _three_fields_seed() -> int:
    for candidate in 256:
        var plan := _plan(candidate)
        if plan.assignment == [Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM]:
            return candidate
    return -1


func _plan(seed_value: int) -> Shift:
    var plan := Shift.new()
    plan.begin(catalogue, seed_value, 1, true)
    return plan


func _trip(stop: String) -> bool:
    var start := office.current_stop()
    var previous := flow.landing
    var trigger := flow.hub_lift.trigger if previous == null else previous.lift.trigger
    var at := Flow.RETURN_POSITION if start == Stops.HUB else previous.starting_point()
    await _aim(at, trigger.global_position)
    office._cooldown = office._clock + .25
    _key(KEY_E)
    await _steps(4)
    if not _check(flow._menu.visible, "physical lift opens independently of the report cooldown on " + start):
        return false
    var button := flow._menu.find_child("Destination_" + stop, true, false) as Button
    if not _check(button and not button.disabled, "available lift button " + stop):
        return false
    var timer := office.shift.elapsed
    var score := office.shift.score
    button.pressed.emit()
    _check(flow.busy, "transition owns the lift")
    var other: String = Stops.HUB if stop != Stops.HUB and start != Stops.HUB else Stops.UTILITY
    flow._travel(other)
    _key(KEY_E)
    _check(not office.player.controls_enabled, "travel locks input before the doors move")
    var saw_cabin := false
    # Loading uses wall-clock I/O even when the headless duty clock runs at fixed FPS.
    var deadline := Time.get_ticks_msec() + 8000
    while flow.busy and Time.get_ticks_msec() < deadline:
        if flow._in_transit.visible and not saw_cabin:
            saw_cabin = true
            _check(flow._cabin.visible and root.get_camera_3d() == flow._cabin.camera,
                "the cabin camera stays active during travel")
        await create_timer(.02).timeout
    await _steps(5)
    if not _check(not flow.busy and office.current_stop() == stop, "arrive at " + stop):
        return false
    _check(office.player.is_on_floor(), "grounded at " + stop)
    if office.mode == Office.Mode.RESULTS:
        _check(office.player.perspective.close_up and office.player.look_pitch < 0.0,
            "final return faces the handover desk")
    else:
        _check(is_zero_approx(office.player.rotation.y) and is_zero_approx(office.player.look_pitch),
            "arrives facing the landing route")
    var arrival_lift := flow.hub_lift if flow.landing == null else flow.landing.lift
    _check(arrival_lift._floor_lamp.text == Stops.ENTRIES[stop].floor, "physical indicator matches the stop")
    _check(saw_cabin and not flow._cabin.visible and office.player.perspective.view().current,
        "arrival hands the view back to the player")
    _check(office.shift.elapsed >= timer and office.shift.elapsed - timer < .5
        and office.shift.score == score, "timer and score carried through transition")
    _check(not is_instance_valid(previous), "previous landing freed")
    var landings := 0
    for child: Node in flow.get_children():
        if child is Field.Landing:
            landings += 1
    _check(landings == (0 if stop == Stops.HUB else 1), "only one field scene is resident")
    var sound_nodes: int = office._audio.get_child_count()
    if audio_node_count < 0:
        audio_node_count = sound_nodes
    _check(sound_nodes == audio_node_count, "travel reuses the same session audio nodes")
    if flow.landing:
        var size := flow.landing.find_children("*", "Node", true, false).size()
        _check(size == landing_sizes.get(stop, size), "node count is stable when reloading " + stop)
        landing_sizes[stop] = size
    else:
        hub_memory.append(int(Performance.get_monitor(Performance.MEMORY_STATIC)))
    trip_count += 1
    return true


func _report(id: String) -> void:
    await _aim_prop(entries[id].prop)
    office._cooldown = 0
    _key(KEY_E)
    await _steps(4)


func _aim_prop(prop: String) -> void:
    await _aim(flow.landing.to_global(FIELD_VIEWS[prop]), office.anomalies.point(prop))


func _aim(at: Vector3, point: Vector3) -> void:
    var direction := point - (at + Vector3.UP * office.player.eye_height)
    office._pose(at, atan2(-direction.x,-direction.z), atan2(direction.y,Vector2(direction.x,direction.z).length()))
    await _steps(5)


func _key(code: Key) -> void:
    var event := InputEventKey.new()
    event.keycode = code
    event.physical_keycode = code
    event.pressed = true
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    event = event.duplicate()
    event.pressed = false
    Input.parse_input_event(event)
    Input.flush_buffered_events()


func _steps(count: int) -> void:
    for step in count:
        await physics_frame


func _check(ok: bool, message: String) -> bool:
    if not ok:
        failures += 1
        push_error(message)
    return ok
