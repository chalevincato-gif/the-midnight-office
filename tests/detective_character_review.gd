extends Node

const TestRoom = preload("res://scenes/character/DetectiveCharacterTest.tscn")
const Character = preload("res://scripts/character/detective_character.gd")
const OUTPUT := "res://docs/screenshots/detective-character-10"

var _room: Node3D
var _player: Character
var _failures := 0


func _ready() -> void:
    _review.call_deferred()


func _review() -> void:
    get_window().set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
    Engine.max_fps = 60
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
    _room = TestRoom.instantiate() as Node3D
    add_child(_room)
    _player = _room.get_node("DetectiveCharacter") as Character
    await get_tree().create_timer(.5).timeout
    _check(_player.is_on_floor() and absf(_player.position.y) < .03, "Capsule rests on the ground")
    var animation := _player._animation as AnimationPlayer
    _check(animation != null and animation.has_animation("Idle") and animation.has_animation("Walk")
        and animation.has_animation("Run") and animation.has_animation("Inspect")
        and animation.has_animation("Pickup"), "All five Blender clips are available")
    _check(_player._tree.active, "AnimationTree drives the rig")
    await _shot("02-third-person")

    var start := _player.position
    _key(KEY_W, true)
    await get_tree().create_timer(.72).timeout
    _check(_player.position.distance_to(start) > .65 and absf(_player.walking_speed - Character.WALK_SPEED) < .18,
        "W walks at the authored locomotion speed")
    _key(KEY_W, false)
    await get_tree().create_timer(.38).timeout
    _check(_player._orbit.global_position.distance_to(_player.global_position + Vector3(0, 1.27, 0)) < .06,
        "The follow camera settles behind the character")

    var yaw: float = _player._yaw
    var look := InputEventMouseMotion.new()
    look.screen_relative = Vector2(145, 23)
    Input.parse_input_event(look)
    Input.flush_buffered_events()
    await get_tree().create_timer(.26).timeout
    _check(absf(_player._orbit.rotation.y - yaw) > .2, "Mouse motion orbits the follow camera")
    _key(KEY_SHIFT, true)
    _key(KEY_D, true)
    await get_tree().create_timer(.65).timeout
    _check(_player.walking_speed > 3.8, "Shift and D reach the run blend")
    await _shot("03-running")
    _key(KEY_D, false)
    _key(KEY_SHIFT, false)
    await get_tree().create_timer(.38).timeout

    _player._yaw = 0.0
    _player.position = Vector3(0, .02, 5.69)
    await get_tree().create_timer(.6).timeout
    _check(_player._arm.get_hit_length() < .65, "Spring arm retracts against the rear wall")
    _player.position = Vector3(-.52, .02, -.8)
    _player._yaw = 1.0
    await get_tree().create_timer(.54).timeout
    _check(_player._arm.get_hit_length() > 3.0, "Spring arm restores its length in clear space")
    _tap(KEY_E)
    await get_tree().create_timer(.14).timeout
    _check(_player._tree.get("parameters/InspectShot/active"), "E plays the photograph inspection")
    await get_tree().create_timer(2.7).timeout
    _player.position = Vector3(.52, .02, -.8)
    _player._yaw = 1.22
    await get_tree().create_timer(.6).timeout
    _tap(KEY_E)
    await get_tree().create_timer(.94).timeout
    _check(_player._tree.get("parameters/PickupShot/active"), "E plays the evidence pickup")
    _check(_room._envelope.get_parent() == _player.pickup_socket, "The evidence sleeve follows the right hand")
    await _shot("04-evidence-pickup")
    await get_tree().create_timer(1.42).timeout
    _check(_room.evidence_recovered and not _room._envelope.visible,
        "The pickup collects the scene's evidence sleeve")

    _tap(KEY_ESCAPE)
    start = _player.global_position
    _key(KEY_W, true)
    await get_tree().create_timer(.3).timeout
    _check(_player.paused and _player.global_position.is_equal_approx(start), "Esc pauses movement")
    _key(KEY_W, false)
    _tap(KEY_ESCAPE)
    _check(not _player.paused and _player._tree.active, "Esc resumes movement and animation")

    _player._yaw = 2.66
    _player._pitch = -.15
    _player.position = Vector3(0, .02, 3.4)
    await get_tree().create_timer(.8).timeout
    await _shot("01-detective-front")
    await _benchmark()
    print("DETECTIVE CHARACTER failures=%d" % _failures)
    get_tree().quit(int(_failures > 0))


func _benchmark() -> void:
    var started := Time.get_ticks_usec()
    var now := started
    var last := started
    var frames := 0
    var slowest := 0.0
    _key(KEY_A, true)
    while now - started < 15000000:
        await get_tree().process_frame
        now = Time.get_ticks_usec()
        slowest = maxf(slowest, (now - last) / 1000.0)
        last = now
        frames += 1
        if frames % 132 == 0:
            var left := frames % 264 == 0
            _key(KEY_A, left)
            _key(KEY_D, not left)
    _key(KEY_A, false)
    _key(KEY_D, false)
    var fps := frames * 1000000.0 / (now - started)
    print("PERF %s | %s | %.2f FPS average, %.2f ms worst frame" % [
        RenderingServer.get_video_adapter_name(), get_window().get_texture().get_size(), fps, slowest])
    _check(get_window().get_texture().get_size() == Vector2(960, 540) and fps >= 30.0,
        "Character demo meets 30 FPS at 960 × 540")


func _shot(filename: String) -> void:
    await RenderingServer.frame_post_draw
    var image := get_window().get_texture().get_image()
    _check(image.save_png(OUTPUT.path_join(filename + ".png")) == OK, "Captured " + filename)


func _tap(code: Key) -> void:
    _key(code, true)
    _key(code, false)


func _key(code: Key, pressed: bool) -> void:
    var input := InputEventKey.new()
    input.keycode = code
    input.physical_keycode = code
    input.pressed = pressed
    Input.parse_input_event(input)
    Input.flush_buffered_events()


func _check(condition: bool, description: String) -> void:
    if condition:
        print("PASS ", description)
    else:
        _failures += 1
        push_error("FAIL " + description)
