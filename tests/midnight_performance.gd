extends SceneTree

const Office = preload("res://scripts/midnight/office.gd")
const Scene = preload("res://scenes/game/MidnightOffice.tscn")


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    root.set_meta("midnight_no_account", true)
    root.set_meta("midnight_save", "res://.godot/midnight-bench-%d" % Time.get_ticks_usec())
    var office: Office = Scene.instantiate()
    root.add_child(office)
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    office.start_office_shift()
    office.anomalies.activate("mug_float", 0)
    office.anomalies.activate("review_giant", 0)
    office.anomalies.activate("archive_clerk", 0)
    var rooms := {
        "reception": [Vector3(-.65,.025,4.76), .23, -.04],
        "investigation": [Vector3(-1.20,.025,.30), .81, -.13],
        "surveillance": [Vector3(1.33,.025,.26), -.13, -.14],
        "lounge": [Vector3(-1.0,.025,1.73), 1.41, -.20],
        "archive": [Vector3(6.72,.025,1.63), 2.84, -.12],
        "city window": [Vector3(2.79,.025,2.36), PI, -.13],
        "angled window": [Vector3(1.80,.025,2.15), -2.47, -.18],
        "archive clock": [Vector3(7.18,.025,.75), -PI / 2, .12],
    }
    var minimum := INF
    for room: String in rooms:
        office._pose(rooms[room][0], rooms[room][1], rooms[room][2])
        await create_timer(1.5).timeout
        var start := Time.get_ticks_usec()
        var samples: Array[float] = []
        var last := start
        while Time.get_ticks_usec() - start < 3_000_000:
            await process_frame
            var now := Time.get_ticks_usec()
            samples.append(float(now - last) / 1000.0)
            last = now
            office.player.rotation.y += .002
        samples.sort()
        var fps := float(samples.size()) * 1_000_000.0 / (last - start)
        minimum = minf(minimum, fps)
        print("%s | %.1f average FPS | %.1f ms p95 frame" % [room, fps, samples[int(samples.size() * .95)]])
    print("Window: ", root.size, " | GPU: ", RenderingServer.get_video_adapter_name())
    quit(0 if minimum >= 30.0 else 1)
