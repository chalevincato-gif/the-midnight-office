extends "res://tests/midnight_multilocation.gd"

const VIEWS := {
    Stops.HUB: [Vector3(6.13, .025, 1.96), Vector3(6.10, 1.29, -.12)],
    Stops.YELLOW: [Vector3(6.8, .02, .17), Vector3(8.4, 1.75, -4.2)],
    Stops.UTILITY: [Vector3(5.73, .02, -19.18), Vector3(4.34, 1.34, -22.8)],
    Stops.PLATFORM: [Vector3(-3.06, .02, -2.9), Vector3(.4, 1.15, -6.4)],
}
var _previous := 0
var _frames: Array[float] = []
var _ride_frames: Array[float] = []
var _last_voices: Dictionary = {}
var _long_frames: Array[String] = []
var _destination := ""
var _render_timers := "--render-timers" in OS.get_cmdline_user_args()
var _render_cpu := 0.0
var _render_gpu := 0.0
var _frame_context := "startup"
var _viewport: RID


func _run() -> void:
    _viewport = root.get_viewport_rid()
    if _render_timers:
        RenderingServer.viewport_set_measure_render_time(_viewport, true)
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    if "--first-interaction" in OS.get_cmdline_user_args():
        await _profile_first_interaction()
        return
    if "--launch-only" in OS.get_cmdline_user_args():
        await _compare_launches()
        return
    var started := Time.get_ticks_usec()
    _launch_office()
    print("Launch scene and shift setup | %.2f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
    _previous = Time.get_ticks_usec()
    process_frame.connect(_sample_frame)
    await create_timer(.7).timeout
    print("Soak | %s | viewport %s | %s" % [DisplayServer.window_get_size(), root.get_visible_rect().size,
        RenderingServer.get_video_adapter_name()])
    if not _frames.is_empty():
        _summarize("Startup settling", _frames)
    _frames.clear()
    for cycle in 4:
        for stop: String in [Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM, Stops.HUB]:
            _destination = stop
            _render_cpu = 0.0
            _render_gpu = 0.0
            var ride_start := _ride_frames.size()
            var cached: Dictionary = office._floor_activity.get(stop, {})
            if not await _trip(stop):
                quit(1)
                return
            if cached.has("staff") and not cached.staff.walking and float(cached.staff.remaining) > .30:
                var resident := office.landing_life.staff
                _check(resident.position.distance_to(cached.staff.position) < .12, "resident restores its workstation")
            _summarize("Ride %d %s" % [cycle + 1, stop], _ride_frames.slice(ride_start))
            if _render_timers:
                print("Ride render %d %s | CPU %.2f ms peak | GPU %.2f ms peak" % [cycle + 1, stop, _render_cpu, _render_gpu])
            await _observe(stop, cycle)
    process_frame.disconnect(_sample_frame)
    _summarize("Whole route", _frames)
    _summarize("Lift travel", _ride_frames)
    for sample: String in _long_frames:
        print(sample)
    print("Soak | %d trips | %d failures | G static memory %s" % [trip_count, failures, hub_memory])
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _launch_office() -> void:
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()


func _compare_launches() -> void:
    for label: String in ["Fresh process", "Warm scene restart"]:
        var started := Time.get_ticks_usec()
        _launch_office()
        var setup_ms := (Time.get_ticks_usec() - started) / 1000.0
        await RenderingServer.frame_post_draw
        print("%s | %s | %.2f ms scene setup | %.2f ms through first draw" % [
            label, DisplayServer.window_get_size(), setup_ms, (Time.get_ticks_usec() - started) / 1000.0])
        await create_timer(.9).timeout
        office.queue_free()
        await process_frame
    quit()


func _profile_first_interaction() -> void:
    var started := Time.get_ticks_usec()
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    if "--ui-only" in OS.get_cmdline_user_args():
        root.disable_3d = true
    await _first_draw("Title", started)
    await create_timer(.5).timeout
    started = Time.get_ticks_usec()
    office.open_briefing()
    await _first_draw("Briefing", started)
    await create_timer(.5).timeout
    started = Time.get_ticks_usec()
    office.start_shift()
    await _first_draw("First playable Office", started)
    await create_timer(.5).timeout
    started = Time.get_ticks_usec()
    office._pose(VIEWS[Stops.HUB][0], -PI, -.08)
    await _first_draw("First office camera reposition", started)
    await _steps(5)
    var point := flow.hub_lift.trigger.global_position
    var direction := point - (Flow.RETURN_POSITION + Vector3.UP * office.player.eye_height)
    started = Time.get_ticks_usec()
    office._pose(Flow.RETURN_POSITION, atan2(-direction.x,-direction.z), atan2(direction.y,Vector2(direction.x,direction.z).length()))
    await _first_draw("First view of Lift 04", started)
    await _steps(5)
    started = Time.get_ticks_usec()
    _key(KEY_E)
    await _first_draw("First E interaction, lift selector", started)
    _check(flow._menu.visible, "first physical interaction opens the selector")
    await _steps(5)
    flow._dismiss()
    await _steps(5)
    started = Time.get_ticks_usec()
    _key(KEY_E)
    await _first_draw("Second E interaction, lift selector", started)
    _check(flow._menu.visible, "second physical interaction opens the selector")
    if "--profile-arrival" in OS.get_cmdline_user_args():
        flow._dismiss()
        _previous = Time.get_ticks_usec()
        _destination = Stops.YELLOW
        process_frame.connect(_sample_frame)
        await _trip(Stops.YELLOW)
        process_frame.disconnect(_sample_frame)
        if not _ride_frames.is_empty():
            _summarize("First arrival ride", _ride_frames)
        for sample: String in _long_frames:
            print(sample)
    quit(1 if failures else 0)


func _first_draw(label: String, started: int) -> void:
    var ready := Time.get_ticks_usec()
    await RenderingServer.frame_pre_draw
    var drawing := Time.get_ticks_usec()
    await RenderingServer.frame_post_draw
    var draw_ms := (Time.get_ticks_usec() - drawing) / 1000.0
    print("%s | %.1f ms synchronous setup | %.1f ms before draw | %.1f ms inside draw" % [
        label, (ready - started) / 1000.0, (drawing - ready) / 1000.0, draw_ms])
    if _render_timers:
        print("  Viewport counters at draw completion | CPU %.1f ms | GPU %.1f ms" % [
            RenderingServer.viewport_get_measured_render_time_cpu(_viewport),
            RenderingServer.viewport_get_measured_render_time_gpu(_viewport)])


func _observe(stop: String, cycle: int) -> void:
    var offset := Vector3.ZERO if flow.landing == null else flow.landing.global_position
    await _aim(offset + VIEWS[stop][0], offset + VIEWS[stop][1])
    await create_timer(1.15).timeout
    var count := get_nodes_in_group("midnight_world_voices").size()
    _check(count == int(_last_voices.get(stop, count)), "world voices stabilize on " + stop)
    _last_voices[stop] = count
    var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
    print("Cycle %d | %s | %d nodes | %d draws | %d world voices | %d texture bytes | %d buffer bytes" % [
        cycle + 1, stop, get_node_count(), draws, count,
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)])


func _sample_frame() -> void:
    var now := Time.get_ticks_usec()
    var milliseconds := (now - _previous) / 1000.0
    _previous = now
    _frames.append(milliseconds)
    if flow.busy:
        _ride_frames.append(milliseconds)
        if _render_timers:
            _render_cpu = maxf(_render_cpu, RenderingServer.viewport_get_measured_render_time_cpu(_viewport))
            _render_gpu = maxf(_render_gpu, RenderingServer.viewport_get_measured_render_time_gpu(_viewport))
    if milliseconds > 33.33:
        _long_frames.append("Long frame %.1f ms | floor %s | destination %s | cabin visible %s | %s | %s | renderer CPU %.1f ms GPU %.1f ms" % [
            milliseconds, office.current_stop(), _destination, flow._in_transit.visible, flow._travel_phase,
            _frame_context, RenderingServer.viewport_get_measured_render_time_cpu(_viewport) if _render_timers else 0.0,
            RenderingServer.viewport_get_measured_render_time_gpu(_viewport) if _render_timers else 0.0])


func _aim(at: Vector3, point: Vector3) -> void:
    _frame_context = "camera reposition"
    await super._aim(at, point)
    _frame_context = "after camera reposition"


func _key(code: Key) -> void:
    _frame_context = "interaction input" if code == KEY_E else "other input"
    super._key(code)


func _summarize(label: String, samples: Array[float]) -> void:
    var sum := 0.0
    var slow := 0
    for value: float in samples:
        sum += value
        if value > 33.33:
            slow += 1
    samples.sort()
    print("%s | %.1f s | %.1f FPS | %.1f ms p95 | %.1f ms max | %d frames over 33 ms" % [
        label, sum / 1000.0, samples.size() * 1000.0 / sum,
        samples[int(samples.size() * .95)], samples.back(), slow])
