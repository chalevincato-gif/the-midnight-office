# One bounded gameplay route. Run without --headless to audition through speakers.
# Automated success is a runtime check, never proof of listening verification.
extends "res://tests/midnight_multilocation.gd"

var _capture: AudioEffectCapture
var _peak := 0.0
var _energy := Vector2.ZERO
var _samples := 0
var _capture_index := -1

func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = _three_fields_seed()
    office.start_shift()
    if DisplayServer.get_name() != "headless":
        _capture = AudioEffectCapture.new()
        _capture.buffer_length = .5
        _capture_index = AudioServer.get_bus_effect_count(0)
        AudioServer.add_bus_effect(0, _capture)
        process_frame.connect(_monitor)
    await _aim(Vector3(2.78, .025, 2.65), Vector3(2.78, 1.6, 3.35))
    print("G window | exterior rain and interior room tone")
    await _sample_output("Office window", 5.0)
    var window_side := Vector3(1.74, .025, 2.70)
    await _aim(window_side, window_side + Vector3(0.0, 1.62, -1.0))
    await _sample_output("Office window, facing away from the desk", 3.0)
    await _aim(window_side, window_side + Vector3(0.0, 1.62, 1.0))
    await _sample_output("Office window, opposite heading", 3.0)
    await _aim(Vector3(6.61, .025, 1.98), Vector3(6.37, 1.34, -.18))
    print("G archive | footfalls and ledger paper")
    await _sample_output("Office archive", 17.0)
    for stop: String in [Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM, Stops.HUB]:
        print("Lift 04 | close, motor, arrival bell, new ambient bed")
        _reset_meter()
        if not await _trip(stop):
            quit(1)
            return
        _report_output("Lift 04 to " + stop)
        match stop:
            Stops.YELLOW:
                await _aim(flow.landing.to_global(Vector3(8.35, .02, -.33)), flow.landing.to_global(Vector3(8.4, 1.3, -4.3)))
                print("01 service corridor | fluorescent bed and receding carpet steps")
                await _sample_output("Yellow Halls", 17.0)
            Stops.UTILITY:
                await _aim(flow.landing.to_global(Vector3(11.5, .02, -19.6)), flow.landing.to_global(Vector3(12.5, 1.2, -21.7)))
                print("02 work bay | porter footfalls, contact click, extractor ramp and release")
                await _sample_output("Maintenance", 50.0)
            Stops.PLATFORM:
                await _aim(flow.landing.to_global(Vector3(-3.0, .02, -1.9)), flow.landing.to_global(Vector3(.4, 1.2, -6.4)))
                print("P0 platform | two PA chimes and captions, moving rail sound, quiet between services")
                await _sample_output("Marrow Fen", 43.0)
            Stops.HUB:
                print("G return | rain and room tone resume without landing audio")
                await _sample_output("Return to G", 4.0)
    if _capture:
        process_frame.disconnect(_monitor)
        AudioServer.remove_bus_effect(0, _capture_index)
    print("Audio route G -> 01 -> 02 -> P0 -> G: %d runtime failures; listening requires a human monitor" % failures)
    office.queue_free()
    await process_frame
    quit(1 if failures else 0)


func _sample_output(label: String, seconds: float) -> void:
    _reset_meter()
    await create_timer(seconds).timeout
    _report_output(label)


func _reset_meter() -> void:
    _peak = 0.0
    _energy = Vector2.ZERO
    _samples = 0


func _report_output(label: String) -> void:
    if not _capture:
        return
    _check(_samples > 0 and _peak > 0.0 and _peak < .99, "master output is active and unclipped at " + label)
    var mean := _energy / maxf(1, _samples)
    print("%s | %.1f dBFS peak | %.1f dBFS RMS L / %.1f dBFS RMS R | %d frames" % [label,
        linear_to_db(maxf(.00001, _peak)), linear_to_db(maxf(.00001, sqrt(mean.x))),
        linear_to_db(maxf(.00001, sqrt(mean.y))), _samples])


func _monitor() -> void:
    var available := _capture.get_frames_available()
    if available == 0:
        return
    var samples := _capture.get_buffer(available)
    for sample: Vector2 in samples:
        _peak = maxf(_peak, maxf(absf(sample.x), absf(sample.y)))
        _energy += sample * sample
    _samples += samples.size()
