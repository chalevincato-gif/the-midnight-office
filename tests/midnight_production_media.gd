extends "res://tests/midnight_travel_performance.gd"

const CRT_VANTAGE := Vector3(.98, .025, -1.14)
const VOICE_LINES := [
    "Back on rounds? I'll keep the desk lamp on.",
    "I check the contacts before I touch the cabinet.",
    "I'm waiting for the stopping service. It takes its time this late.",
]


func _run() -> void:
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = 7
    await create_timer(.50).timeout
    _check(office._audio._title_music.playing, "existing soundtrack plays at title")
    office._audio.set_level(0.0, "Music")
    await create_timer(.42).timeout
    _check(not office._audio._title_music.playing, "music off stops title player")
    office._audio.set_level(.55, "Music")
    office.start_shift()
    await create_timer(.42).timeout
    _check(not office._audio._title_music.playing, "title score fades entering shift")
    var dressing := office._dressing
    for index: int in [0, 2]:
        var screen := dressing._watch_screens[index]
        var point := screen.to_global(screen.get_aabb().get_center())
        await _aim(CRT_VANTAGE, point)
        await create_timer(.44).timeout
        var player := dressing._watch_video
        var position := player.stream_position
        await create_timer(.35).timeout
        var other := dressing._watch_screens[2 - index].material_override as ShaderMaterial
        _check(dressing._watch_channel == index and player.is_playing() and player.stream_position > position,
            "channel %d advances its video decoder" % (index + 1))
        var current := screen.material_override as ShaderMaterial
        _check(current.get_shader_parameter("camera_feed") == player.get_video_texture()
            and other.get_shader_parameter("camera_feed") == dressing.PICTURES[2 - index],
            "only the selected CRT decodes")
        await _shot("cctv-channel-%d" % (index + 1))
    var arthur := dressing.amenities.attendant
    await _aim(Vector3(6.13, .025, 1.96), arthur.global_position + Vector3.UP * 1.30)
    for frame in 6:
        await physics_frame
    _key(KEY_F)
    await _steps(5)
    _check(office.desk._staff_line.text == VOICE_LINES[0] and is_instance_valid(office._staff_voice),
        "Arthur's F interaction starts voice with the matching subtitle")
    if is_instance_valid(office._staff_voice):
        office._audio.set_level(0.0, "Effects")
        _check(office._staff_voice.volume_db < -90.0, "effects mute controls dialogue")
        office._audio.set_level(.8, "Effects")
    await _shot("arthur-spoken")
    office._end_conversation()
    _check(not is_instance_valid(office._staff_voice) and not office.desk._staff_panel.visible,
        "cancel stops speech and subtitle")
    for index: int in [1, 2]:
        if not await _trip(Stops.UTILITY if index == 1 else Stops.PLATFORM):
            quit(1)
            return
        office._conversation = office.landing_life.staff
        var duration := office._play_staff_voice(VOICE_LINES[index])
        _check(duration > 2.0 and is_instance_valid(office._staff_voice)
            and office._staff_voice.get_parent() == office._conversation,
            "field voice follows resident %d" % index)
        office.set_language("zh_CN")
        _check(office._play_staff_voice(VOICE_LINES[index]) == 0.0, "Chinese text has no mismatched English voice")
        office.set_language("en")
        office._end_conversation()
    _check(not dressing._watch_video.is_playing(), "decoder stops while out of office")
    print("Production media | %d failures" % failures)
    quit(1 if failures else 0)
