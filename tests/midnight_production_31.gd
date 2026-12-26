extends "res://tests/midnight_travel_performance.gd"

const CRT_VANTAGE := Vector3(.98, .025, -1.14)


func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = 7
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    await create_timer(.55).timeout
    _check(office._audio._title_music.playing and office._audio._title_music.stream is AudioStreamOggVorbis,
        "new title cue plays as a local Vorbis loop")
    await _shot("title")
    office.start_shift()
    await create_timer(.5).timeout
    _check(office._audio._score_layers["office"].playing, "office underscore plays")
    _props(office, ["office-phone", "office-radio", "office-trays"])
    var phone := office.find_child("night_desk_phone", true, false) as Area3D
    await _aim(Vector3(.77, .025, 1.84), phone.global_position)
    await _steps(3)
    _check(office.amenity_target == "night_desk_phone", "desk phone is reachable via aiming")
    _key(KEY_F)
    await _steps(4)
    _check(office._phone_anchor == phone and is_instance_valid(office._staff_voice)
        and office._staff_voice.playing, "F starts the spatial telephone conversation")
    await _shot("office-phone")
    for index: int in [1, 2]:
        if not is_instance_valid(office._staff_voice):
            break
        await create_timer(maxf(Locale.reading_time(Locale.display(office.PHONE_EXCHANGE[index - 1][1])),
            office._staff_voice.stream.get_length() + .32) + .04).timeout
        _check(office.desk._staff_line.text == office.PHONE_EXCHANGE[index][1]
            and is_instance_valid(office._staff_voice) and office._staff_voice.playing, "telephone line %d advances" % (index + 1))
    await _aim(Vector3(.77, .025, 1.84), Vector3(.77, 1.50, 3.1))
    _check(office.amenity_instruction() == "Hang up", "receiver keeps focus while looking away")
    _key(KEY_F)
    await _steps(4)
    _check(not is_instance_valid(office._staff_voice) and office._phone_anchor == null, "F puts down the receiver")
    var dressing := office._dressing
    var screen := dressing._watch_screens[0]
    await _aim(CRT_VANTAGE, screen.to_global(screen.get_aabb().get_center()))
    await create_timer(3.65).timeout
    _check(dressing._watch_channel == 0 and dressing._watch_video.stream.resource_path.ends_with("maintenance-cctv.ogv"),
        "left CRT advances to the maintenance camera")
    await _shot("maintenance-cctv")
    await create_timer(3.0).timeout
    _check(dressing._watch_video.stream.resource_path.ends_with("entrance-cctv.ogv"), "left CRT advances to the lift camera")
    screen = dressing._watch_screens[2]
    await _aim(CRT_VANTAGE, screen.to_global(screen.get_aabb().get_center()))
    await create_timer(3.65).timeout
    _check(dressing._watch_channel == 2 and dressing._watch_video.stream.resource_path.ends_with("booking-cctv.ogv"),
        "right CRT advances to the booking camera")
    await _shot("booking-cctv")
    for stop: String in [Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM, Stops.HUB]:
        if not await _trip(stop):
            quit(1)
            return
        match stop:
            Stops.YELLOW:
                _props(flow.landing, ["hall-junction", "hall-phone", "hall-trolley"])
                _check(office._audio._score_layers["exploration"].playing, "field underscore starts after lift")
                await _aim(flow.landing.to_global(Vector3(4.0, .025, .55)), flow.landing.to_global(Vector3(4.2, 1.36, -1.90)))
                await _shot("yellow-halls")
            Stops.UTILITY:
                _props(flow.landing, ["maintenance-motor", "maintenance-gauge"])
                await _aim(flow.landing.to_global(Vector3(5.73, .025, -19.18)), flow.landing.to_global(Vector3(4.34, 1.34, -22.8)))
                await _shot("maintenance")
            Stops.PLATFORM:
                _props(flow.landing, ["station-valise", "station-lantern"])
                await _aim(flow.landing.to_global(Vector3(-3.06, .025, -2.9)), flow.landing.to_global(Vector3(.4, 1.15, -6.4)))
                var life := office.landing_life
                for language: String in ["en", "zh_CN"]:
                    office.set_language(language)
                    life._pa("Stand clear of the platform edge. A train is approaching.", true)
                    var suffix := "zh" if language == "zh_CN" else "en"
                    _check(life._pa_voice.playing and life._pa_voice.stream.resource_path.ends_with("pa-approach-%s.ogg" % suffix),
                        "station announcement uses " + language)
                    _check(Locale.has_han(office.desk._station_caption.text) == (language == "zh_CN"),
                        "station subtitle language " + language)
                    await process_frame
                    await _shot("station-" + suffix)
                office.set_language("en")
    office.shift.outcome = Shift.Outcome.COMPLETE
    office.show_mode(Office.Mode.RESULTS)
    _check(office._audio._score_layers["results"].playing, "results cue fires on completion")
    print("Production 3.1 media and placement | %d failures" % failures)
    quit(1 if failures else 0)


func _props(parent: Node3D, expected: Array[String]) -> void:
    for id: String in expected:
        _check(parent.find_child(id, true, false) != null, "integrated prop " + id)
