extends "res://tests/midnight_shift_experience.gd"

const Staff = preload("res://scripts/amenity_staff.gd")
const Life = preload("res://scripts/midnight/landing_life.gd")
var _capture: AudioEffectCapture
var _capture_index := -1
var _peak := 0.0
var _audio_frames := 0
var _audio_energy := 0.0
var _frame_start := 0
var _frames: Array[float] = []
var _cabin_frames: Array[float] = []
var _lift_shots: Dictionary = {}


func _run() -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--screens="):
            screen_dir = argument.trim_prefix("--screens=")
    if rendered and not screen_dir.is_empty():
        DirAccess.make_dir_recursive_absolute(screen_dir)
    if rendered:
        _capture = AudioEffectCapture.new()
        _capture.buffer_length = .5
        _capture_index = AudioServer.get_bus_effect_count(0)
        AudioServer.add_bus_effect(0, _capture)
        process_frame.connect(_monitor_audio)
        process_frame.connect(_monitor_frame)
    root.set_meta("midnight_save", store_dir)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    office._seed_override = 7
    await create_timer(.35).timeout
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    if "--check-settings" in OS.get_cmdline_user_args():
        await _check_settings()
    await _button("Review shift briefing")
    _check(office.mode == Office.Mode.TUTORIAL, "briefing opens before the timed shift")
    await _shot("00-briefing")
    await _button("Start Shift")
    _check(office.mode == Office.Mode.SHIFT, "physical shift is running")
    if "--presentation-only" in OS.get_cmdline_user_args():
        if await _ride(Stops.PLATFORM):
            _place(Vector3(236.40, .02, -2.62))
            await _look(Vector3(235.62, 1.58, -.26))
            await _shot("station-waiting-sign")
            var sign := office.fieldwork.landing.find_children("*", "Label3D", true, false)
            _check(sign.any(func(label: Label3D) -> bool: return label.text == "WAITING AREA"),
                "waiting area has an ordinary sign")
        office.queue_free()
        await process_frame
        print("Settings and station presentation | %d failures | %s" % [failures, str(root.size)])
        quit(1 if failures else 0)
        return
    var original_shift := office.shift
    var arthur := office._dressing.amenities.attendant
    if not _check(arthur != null, "archive attendant is available"):
        quit(1)
        return

    _place(Vector3(6.13, .025, 1.96))
    await _talk(arthur, "Arthur Bell")
    _check(arthur._pose.active and arthur._talking, "Arthur acknowledges the detective with a live pose")
    var first_line := office.desk._staff_line.text
    await _tap(KEY_F)
    _check(office.desk._staff_line.text == first_line, "F waits for the current line")
    await _shot("01-archive-attendant")
    await _tap(KEY_E)
    _check(office.shift.mistakes == 0, "E while addressing staff leaves the report unchanged")
    await _measure("G archive")
    # Let the work timer fire at its normal cadence with the character in view.
    _place(Vector3(6.67, .025, 2.15))
    await _look(arthur.global_position + Vector3.UP * 1.22)
    _check(await _until(func() -> bool: return arthur.activity == "walking", 16.0), "attendant walks after a natural dwell")
    await _shot("02-archive-round")
    _check(await _until(func() -> bool: return arthur.activity == "ledger", 4.0), "attendant settles at the ledger")
    _check(arthur._animation.current_animation == "Inspect", "attendant inspects the ledger")
    await _look(arthur.global_position + Vector3.UP * 1.20)
    await create_timer(.58).timeout
    await _shot("03-archive-ledger")
    var left_off := arthur.position
    if not await _ride(Stops.YELLOW):
        quit(1)
        return

    var hall := office.landing_life
    _check(hall.staff == null and hall._lamp != office.fieldwork.landing.shift_props.hall_light, "hall round uses an ordinary fixture")
    _place(Vector3(246.8, .02, .17))
    await _look(hall._lamp.global_position - Vector3.UP * .40)
    await _measure("01 service corridor")
    _check(await _until(func() -> bool: return hall._lamp.light_energy < hall._lamp_level * .985, 14.0), "hall fixture drifts gently")
    await _shot("04-yellow-halls")
    _check(arthur.position.is_equal_approx(left_off) and not arthur.can_process(), "office staff suspended off floor")
    if not await _ride(Stops.UTILITY):
        quit(1)
        return

    var utility := office.landing_life
    var marsh := utility.staff
    _place(Vector3(252.3, .02, -19.85))
    await _talk(marsh, "Mr. Marsh")
    await _shot("05-maintenance-porter")
    await _measure("02 work bay")
    _check(not utility._motor_running, "the checklist does not start the extractor")
    _check(await _until(func() -> bool: return marsh.activity == "walking", 16.0), "porter begins his equipment round")
    _check(await _until(func() -> bool: return marsh.activity == "relay", 14.0), "porter reaches the relay bay")
    _place(Vector3(246.68, .02, -19.15))
    await _look(Vector3(244.67, 1.24, -21.89))
    await _shot("06-maintenance-relay")
    _place(Vector3(251.0, .02, -19.92))
    _check(await _until(func() -> bool: return marsh.activity == "equipment", 25.0), "porter reaches the extractor on his round")
    _check(utility._motor_running and utility._cue.playing, "equipment check starts the extractor loop")
    _check(await _until(func() -> bool: return utility._pilot.albedo_color.is_equal_approx(utility.PILOT_ACTIVE), 1.5),
        "pilot brightens with the motor")
    await _look(marsh.global_position + Vector3.UP * 1.24)
    await _shot("06a-maintenance-extractor")
    var utility_voices := get_nodes_in_group("midnight_world_voices").size()
    if not await _ride(Stops.PLATFORM):
        quit(1)
        return
    _check(not is_instance_valid(marsh), "porter and work timers are freed with their landing")

    var station := office.landing_life
    var passenger := station.staff
    _check(station._coach.get_child_count() >= 8 and not station._coach.visible, "existing coach starts beyond the platform")
    await _open_and_cancel_lift()
    _place(Vector3(236.73, .02, -1.74))
    office.set_language("zh_CN")
    await _tap(KEY_V)
    await _talk(passenger, Locale.display("Waiting passenger"))
    _check(root.get_camera_3d() != office.player.camera and Locale.has_han(office.desk._staff_line.text),
        "third-person interaction displays Simplified Chinese")
    await _shot("07-passenger-zh")
    await _measure("P0 platform", 3.0)
    _check(await _until(func() -> bool: return station.service == Life.Service.APPROACHING, 12.0), "train approaches naturally")
    _check(office.desk._station_caption.visible and Locale.has_han(office.desk._station_caption.text), "station announcement is localized")
    _check(station._rail.playing and station._cue.playing and not office._audio._train.playing,
        "one spatial rail voice starts with the PA chime")
    office._audio.set_level(0.0, "Master")
    _check(station._rail.volume_db < -90.0 and station._cue.volume_db < -90.0, "master mute reaches active world cues")
    office._audio.set_level(float(office.local.get("volume", .85)), "Master")
    _check(await _until(func() -> bool: return passenger.activity == "watching train", 7.0), "passenger turns out to watch the service")
    _place(Vector3(237.3, .02, -1.75))
    await _look(Vector3(237.8, 1.20, -5.6))
    await _shot("08-train-approaching")
    _check(await _until(func() -> bool: return station.service == Life.Service.AT_PLATFORM, 8.0), "train reaches its berth")
    _check(absf(station._coach.position.x) < .04, "coach reaches the platform without overshooting")
    _place(Vector3(236.77, .02, -2.48))
    _check(await _walk(Vector3(234.85, .02, -2.48)), "player can walk through passenger space")
    _place(Vector3(236.94, .02, -2.90))
    await _look(Vector3(239.6, 1.10, -5.6))
    await _shot("09-train-at-platform")
    await _measure("P0 with coach")
    _check(await _until(func() -> bool: return station.service == Life.Service.DEPARTING, 14.0), "service departs")
    await create_timer(2.7).timeout
    await _shot("10-train-departing")
    _check(await _until(func() -> bool: return station.service == Life.Service.BETWEEN_TRAINS, 12.0), "train clears the platform")
    _check(await _until(func() -> bool: return passenger.activity == "waiting", 5.0), "passenger resumes waiting")
    if not await _ride(Stops.HUB):
        quit(1)
        return
    _check(not is_instance_valid(passenger) and arthur.can_process(), "station frees its passenger and Arthur resumes at G")
    office.set_language("en")
    await _tap(KEY_V)
    _place(Vector3(6.88, .02, 1.7))
    await _talk(arthur, "Arthur Bell")
    _check("keep the desk lamp" not in office.desk._staff_line.text, "repeat visits give a different line")
    await _shot("11-archive-return")
    for stop: String in [Stops.UTILITY, Stops.PLATFORM, Stops.HUB]:
        if not await _ride(stop):
            quit(1)
            return
        _check(get_nodes_in_group("office_staff").size() == (1 if stop == Stops.HUB else 2),
            "revisit restores a single resident at " + stop)
        if stop == Stops.PLATFORM:
            _check(office.landing_life.service == Life.Service.BETWEEN_TRAINS and office.landing_life._cycle.time_left > 23.0,
                "revisited station resumes the inter-service wait")
            _check(not office.landing_life._cue.playing and not office.desk._station_caption.visible, "revisit does not replay a PA")
        if stop == Stops.UTILITY:
            _check(office.landing_life.staff.activity == "equipment" and office.landing_life._motor_running,
                "maintenance resumes the same activity and fan state")
            _check(get_nodes_in_group("midnight_world_voices").size() == utility_voices, "utility voice count is stable across revisits")
    if not await _ride(Stops.PLATFORM):
        quit(1)
        return
    station = office.landing_life
    _check(await _until(func() -> bool: return station.service == Life.Service.APPROACHING, 36.0), "next train begins after the resumed interval")
    await create_timer(2.0).timeout
    if not await _ride(Stops.YELLOW) or not await _ride(Stops.PLATFORM):
        quit(1)
        return
    station = office.landing_life
    _check(station.service == Life.Service.APPROACHING and station._coach_elapsed() > 2.0,
        "an interrupted train resumes partway through its approach")
    _check(station._rail.playing and not station._cue.playing and not office.desk._station_caption.visible,
        "resumed train seeks rail audio without replaying the announcement")
    _check(office.shift == original_shift and original_shift.score == 0 and original_shift.mistakes == 0
        and original_shift.detected == 0, "world interactions leave reports and score untouched")
    _check(root.get_camera_3d() == office.player.camera, "first-person view restores")
    office.queue_free()
    await process_frame
    if _capture:
        process_frame.disconnect(_monitor_audio)
        process_frame.disconnect(_monitor_frame)
        AudioServer.remove_bus_effect(0, _capture_index)
        _check(_audio_frames > 0 and _peak > 0.0 and _peak < .99, "master bus supplies non-clipping audio during the captured run")
        print("Master bus | %d frames | peak %.1f dBFS | RMS %.1f dBFS" % [_audio_frames,
            linear_to_db(maxf(.00001, _peak)), linear_to_db(sqrt(_audio_energy / maxf(1, _audio_frames)))])
        _print_sustained("Shift including lift travel", _frames)
        _print_sustained("Lift travel only", _cabin_frames)
    print("Character and atmosphere | %d failures | %s | %s" % [failures, RenderingServer.get_video_adapter_name(), str(root.size)])
    quit(1 if failures else 0)


func _check_settings() -> void:
    await _shot("00-main-menu")
    await _button("Settings")
    var sliders := office.desk._column.find_children("*", "HSlider", true, false)
    if not _check(sliders.size() == 5, "settings offer four gains and mouse sensitivity"):
        return
    const CHANNELS := ["Master", "Rain", "Effects", "Music"]
    var values: Array[float] = []
    for index in CHANNELS.size():
        var slider := sliders[index] as HSlider
        values.append(slider.value)
        slider.value = 0.0
        _check(is_zero_approx(office.audio_level(CHANNELS[index])), "live mute for " + CHANNELS[index])
    _check(office._audio._room.volume_db <= -80.0 and office._audio._radio.volume_db <= -80.0,
        "mixer output falls below the floor at zero gain")
    for index in CHANNELS.size():
        (sliders[index] as HSlider).value = values[index]
    var sensitivity := sliders[4] as HSlider
    var previous := sensitivity.value
    sensitivity.value = 0.75
    _check(is_equal_approx(office.player.mouse_sensitivity, .0035), "sensitivity updates the live camera controller")
    sensitivity.value = previous
    var switches := office.desk._column.find_children("*", "CheckButton", true, false)
    if _check(switches.size() == 1, "reduced motion is available"):
        var motion := switches.front() as CheckButton
        motion.button_pressed = true
        _check(office.reduced_motion(), "reduced UI motion applies immediately")
        motion.button_pressed = false
    if rendered:
        var mode := office.desk._column.find_children("*", "OptionButton", true, false).front() as OptionButton
        mode.select(1)
        mode.item_selected.emit(1)
        await process_frame
        _check(office.fullscreen_enabled(), "fullscreen applies through the selector")
        mode.select(0)
        mode.item_selected.emit(0)
        await process_frame
        _check(not office.fullscreen_enabled(), "windowed mode returns through the selector")
    await _check_sheet("00-settings-en")
    await _button("English / 简体中文")
    _check(Locale.has_han((office.desk._column.find_children("*", "HSlider", true, false)[0] as HSlider).tooltip_text),
        "Chinese settings use localized names")
    await _check_sheet("00-settings-zh")
    await _button("English / 简体中文")
    await _button("Back")
    if rendered:
        var audio: Node = office._audio
        audio.toggle_radio()
        await create_timer(.75).timeout
        audio.set_ledger_open(true)
        await create_timer(.75).timeout
        _check(audio._radio.stream_paused and audio._ledger_music.playing, "ledger crossfade takes over from the office radio")
        audio.set_ledger_open(false)
        await create_timer(.75).timeout
        _check(not audio._radio.stream_paused and not audio._ledger_music.playing, "radio resumes and ledger audio stops")
        audio.toggle_radio()


func _place(at: Vector3) -> void:
    office.player.velocity = Vector3.ZERO
    office.player.global_position = at
    office.player.perspective.reset_follow()


func _turn(yaw: float, pitch: float, strength: float) -> void:
    if rendered:
        super._turn(yaw, pitch, strength)
        return
    office.player.rotation.y = lerp_angle(office.player.rotation.y, yaw, strength)
    office.player.look_pitch = lerpf(office.player.look_pitch, pitch, strength)
    office.player.camera.rotation.x = office.player.look_pitch


func _talk(staff: Staff, speaker: String) -> void:
    await _look(staff.trigger.global_position)
    _check(office.staff_target == staff, "can aim at " + speaker)
    await _tap(KEY_F)
    await create_timer(.44).timeout
    _check(office.desk._staff_panel.visible and office.desk._staff_speaker.text == speaker, "F speaks to " + speaker)


func _ride(stop: String) -> bool:
    var flow := office.fieldwork
    var lift := flow.hub_lift if flow.landing == null else flow.landing.lift
    var trigger := lift.trigger
    _place(lift.to_global(Vector3(0, .025, -1.46)))
    await _look(trigger.global_position)
    await _tap(KEY_E)
    await create_timer(.16).timeout
    if not _check(flow._menu.visible, "E opens Lift 04 from " + office.current_stop()):
        return false
    var button := flow._menu.find_child("Destination_" + stop, true, false) as Button
    var language := TranslationServer.get_locale()
    if "--check-settings" in OS.get_cmdline_user_args() and not _lift_shots.has(language):
        _lift_shots[language] = true
        await _shot("lift-selector-" + language)
    button.grab_focus()
    await _tap(KEY_ENTER)
    var cabin_seen := await _until(func() -> bool: return flow._in_transit.visible, 4.0)
    _check(cabin_seen and root.get_camera_3d() == flow._cabin.camera, "cabin camera on ride to " + stop)
    if cabin_seen and stop == Stops.YELLOW:
        await create_timer(.20).timeout
        await _shot("04a-lift-cabin")
        if rendered and not screen_dir.is_empty():
            var floor_code: String = Stops.ENTRIES[stop].floor
            _check(await _until(func() -> bool: return flow._cabin.floor_indicator.text == floor_code, 1.0),
                "cabin indicator reaches the destination code")
            _check(office._audio._lift["bell"].playing and root.get_camera_3d() == flow._cabin.camera,
                "the arrival bell starts with the cabin indicator")
            await _shot("04b-lift-arrival")
    var arrived := await _until(func() -> bool: return not flow.busy and office.current_stop() == stop, 5.0)
    if arrived:
        _check(not office._audio._lift.motor.playing and not office._audio._lift.cabin.playing,
            "lift loops fade to a stop at " + stop)
    return _check(arrived, "lift reaches " + stop)


func _open_and_cancel_lift() -> void:
    var lift := office.fieldwork.landing.lift
    var life := office.landing_life
    var before := life._cycle.time_left
    _place(lift.to_global(Vector3(0, .025, -1.46)))
    await _look(lift.trigger.global_position)
    await _tap(KEY_E)
    _check(office.fieldwork._menu.visible, "physical selector opens before cancel")
    await _tap(KEY_ESCAPE)
    _check(life.can_process() and life._cycle.time_left < before and office.player.controls_enabled,
        "canceling the selector leaves station activity running")


func _until(condition: Callable, seconds: float) -> bool:
    var timer := create_timer(seconds)
    while not condition.call() and timer.time_left > 0.0:
        await process_frame
    return condition.call()


func _measure(floor: String, seconds := 5.0) -> void:
    if not rendered:
        return
    var start := Time.get_ticks_usec()
    var previous := start
    var frames: Array[float] = []
    var draws := 0
    while previous - start < seconds * 1_000_000:
        await process_frame
        var now := Time.get_ticks_usec()
        frames.append(float(now - previous) / 1000.0)
        previous = now
        draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
    frames.sort()
    print("%s | %.1f FPS | %.1f ms p95 | %.0f draws | %d nodes" % [
        floor, frames.size() * 1_000_000.0 / (previous - start), frames[int(frames.size() * .95)],
        float(draws) / frames.size(), get_node_count()])


func _monitor_audio() -> void:
    var available := _capture.get_frames_available()
    if available == 0:
        return
    var samples := _capture.get_buffer(available)
    for sample: Vector2 in samples:
        _peak = maxf(_peak, maxf(absf(sample.x), absf(sample.y)))
        _audio_energy += sample.length_squared() * .5
    _audio_frames += samples.size()


func _monitor_frame() -> void:
    var now := Time.get_ticks_usec()
    if is_instance_valid(office) and office.mode == Office.Mode.SHIFT and _frame_start > 0:
        var milliseconds := float(now - _frame_start) / 1000.0
        _frames.append(milliseconds)
        if office.fieldwork.busy:
            _cabin_frames.append(milliseconds)
    _frame_start = now


func _print_sustained(label: String, frames: Array[float]) -> void:
    if frames.is_empty():
        return
    var total := 0.0
    for time: float in frames:
        total += time
    frames.sort()
    print("%s | %.1f s | %.1f FPS | %.1f ms p95 | %.1f ms max" % [
        label, total / 1000.0, frames.size() * 1000.0 / total, frames[int(frames.size() * .95)], frames.back()])
