extends SceneTree

var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var audio := load("res://scripts/office_audio.gd").new() as Node
    root.add_child(audio)
    var count := audio.get_child_count()
    await create_timer(.60).timeout
    # Start the voice directly because the kettle's input skips playback on Dummy audio.
    audio._kettle.play()
    audio.lift_sound("depart")
    await create_timer(.52).timeout
    if audio._kettle.playing:
        failures += 1
        push_error("Kettle one-shot survived the lift fade")
    audio.lift_sound("exit")
    for zone: String in ["yellow", "utility", "platform_0", "", "yellow", ""]:
        audio.lift_sound("door")
        audio.lift_sound("depart")
        audio.lift_sound("travel")
        await create_timer(.15).timeout
        audio.lift_sound("arrive")
        audio.set_expedition(zone, true)
        audio.lift_sound("exit")
        await create_timer(.7).timeout
        if audio.get_child_count() != count or audio._lift["motor"].playing or audio._lift["cabin"].playing:
            failures += 1
            push_error("Lift voices accumulated or failed to stop")
    audio.set_level(0.0, "Master")
    if not AudioServer.is_bus_mute(0) or audio._lift["bell"].volume_db > -75 or audio._crt.volume_db > -75:
        failures += 1
        push_error("Master mute did not take effect immediately")
    audio.set_level(.85, "Master")
    if AudioServer.is_bus_mute(0):
        failures += 1
        push_error("Master bus did not unmute")
    audio.queue_free()
    # Allow the mixer to retire stopped playback before shutting down the tree.
    await create_timer(.10).timeout
    print("Audio atmosphere: kettle fade, repeated trips and mute: %d failures" % failures)
    quit(1 if failures else 0)
