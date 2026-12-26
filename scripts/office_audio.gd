extends Node

const Production = preload("res://scripts/midnight/production_assets.gd")
const CLIPS := {
    "paper": preload("res://assets/audio/paper.wav"),
    "drawer": preload("res://assets/audio/drawer.wav"),
    "receiver": preload("res://assets/audio/receiver.wav"),
    "hangup": preload("res://assets/audio/hangup.wav"),
    "connect": preload("res://assets/audio/connect.wav"),
    "line": preload("res://assets/audio/line.wav"),
    "cctv": preload("res://assets/audio/cctv.wav"),
    "file": preload("res://assets/audio/file.wav"),
    "pin": preload("res://assets/audio/pin.wav"),
    "deduction": preload("res://assets/audio/deduction.wav"),
    "footstep": preload("res://assets/audio/footstep.wav"),
}
const RAIN := preload("res://assets/audio/rain.wav")
const LINE := preload("res://assets/audio/line_loop.wav")
const ROOM := preload("res://assets/audio/room_tone.wav")
const BALLAST := preload("res://assets/audio/expedition/ballast.wav")
const DUCTS := preload("res://assets/audio/expedition/ducts.wav")
const CARPET_STEP := preload("res://assets/audio/expedition/carpet_step.wav")
const CONCRETE_STEP := preload("res://assets/audio/expedition/concrete_step.wav")
const WINDOW := Vector3(2.78, 1.7, 3.47)
const LEDGER = "res://assets/audio/expedition/passage_ledger.mp3"
const LIFT_TRIM := {"door": -6.0, "motor": -7.0, "cabin": -13.0, "bell": -7.0, "floor": -14.0}
const FLOOR_TRIM := {"yellow": -10.0, "utility": -13.0, "platform_0": -6.0}
const FLOOR_FADE := {"yellow": .69, "utility": .56, "platform_0": .85}
const WORLD_VOICES := &"midnight_world_voices"
const PLATFORM_AIR := preload("res://assets/audio/world/platform_air.wav")

var _voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _rain: AudioStreamPlayer3D
var _room: AudioStreamPlayer
var _line: AudioStreamPlayer
var _ballast: AudioStreamPlayer
var _ducts: AudioStreamPlayer
var _field := ""
var _shift_mix := false
var _speech: AudioStreamPlayer
var _ledger_music: AudioStreamPlayer
var _title_music: AudioStreamPlayer
var _at_title := false
var _on_shift := false
var _showing_result := false
var _score_layers: Dictionary[String, AudioStreamPlayer]
var _listener: Camera3D
var _rain_level := 0.0
var _rain_distance := 0.0
var _master := 0.85
var _ambience := 0.65
var _effects := 0.8
var _music := 0.55
var _radio: AudioStreamPlayer3D
var _clock: AudioStreamPlayer3D
var _kettle: AudioStreamPlayer3D
var _street: AudioStreamPlayer3D
var _extra: Dictionary[String, AudioStreamPlayer] = {}
var radio_on := false
var _gains: Dictionary = {}
var _targets: Dictionary = {}
var _fade_in: Dictionary[Node, float] = {}
var _lift: Dictionary[String, Node] = {}
var _crt: AudioStreamPlayer3D
var _train: AudioStreamPlayer
var _train_wait := 24.0
var _in_lift := false
var _blend_changed := true
var _mix_ramping := false
var _ledger_open := false


func _ready() -> void:
    for index in 4:
        var voice := AudioStreamPlayer.new()
        add_child(voice)
        _voices.append(voice)
    _rain = _spatial(WINDOW, "", 0.0, false)
    _rain.stream = _loop_clip(RAIN)
    _rain.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
    _rain.panning_strength = .48
    _rain.attenuation_filter_cutoff_hz = 3200.0
    _rain.attenuation_filter_db = -10.0
    _rain.unit_size = 4.5
    _room = _add_loop(ROOM)
    _line = _add_loop(LINE)
    _ballast = _add_loop(BALLAST)
    _ducts = _add_loop(DUCTS)
    _speech = AudioStreamPlayer.new()
    add_child(_speech)
    _ledger_music = AudioStreamPlayer.new()
    add_child(_ledger_music)
    _clock = _spatial(Vector3(9.27, 2.12, .73), "tick", 4.9, true)
    _kettle = _spatial(Vector3(-2.45, .57, 1.18), "kettle", 5.0, false)
    _radio = _spatial(Vector3(-2.075, .925, -2.89), "", 8.1, false)
    for layer: Array in [["yellow", "duct_creak"], ["utility", "transformer"]]:
        var clip := load("res://assets/audio/world/%s.wav" % layer[1]) as AudioStreamWAV
        if clip:
            _extra[layer[0]] = _add_loop(clip)
    _extra["platform_0"] = _add_loop(PLATFORM_AIR)
    for stop: String in _extra:
        _fade_in[_extra[stop]] = FLOOR_FADE[stop]
    _fade_in[_ledger_music] = .72
    _crt = _spatial(Vector3(-1.6, 1.1, -2.0), "", 5.0, false)
    _crt.stream = _atmosphere("crt", true)
    _train = AudioStreamPlayer.new()
    _train.stream = _atmosphere("train")
    add_child(_train)
    for kind: String in ["motor", "cabin"]:
        var player := AudioStreamPlayer.new()
        player.stream = _atmosphere(kind, true)
        add_child(player)
        _lift[kind] = player
    for kind: String in ["door", "bell", "floor"]:
        var emitter := _spatial(Vector3.ZERO, "", 6.0, false)
        emitter.stream = _atmosphere(kind)
        emitter.unit_size = 2.5
        emitter.panning_strength = .65
        emitter.attenuation_filter_cutoff_hz = 4100.0
        emitter.attenuation_filter_db = -10.0
        _lift[kind] = emitter
    _select_mix()
    for player: Node in _targets:
        _gains[player] = 0.0
    _apply_levels()


func follow_listener(camera: Camera3D) -> void:
    _listener = camera
    _rain_distance = _distance_at_listener()


func place_crt_hum(point: Vector3) -> void:
    _crt.global_position = point
    _crt.unit_size = 1.35
    _crt.panning_strength = .65
    _crt.attenuation_filter_cutoff_hz = 2400.0
    _crt.attenuation_filter_db = -12.0


func add_window_ambience() -> void:
    if is_instance_valid(_street):
        return
    _street = _spatial(Vector3(2.78, .55, 3.65), "", 5.0, false)
    var station := _extra.get("platform_0") as AudioStreamPlayer
    if station:
        _street.stream = station.stream
    _street.unit_size = 1.15
    _street.panning_strength = .55
    _street.attenuation_filter_cutoff_hz = 1800.0
    _street.attenuation_filter_db = -12.0
    _street.max_polyphony = 1
    _street.volume_db = _rain_level - 17.0
    _select_mix()
    _gains[_street] = 0.0
    _apply_levels()


func _process(delta: float) -> void:
    var previous_rain := _rain_distance
    if _listener and _field.is_empty() and not _in_lift:
        _rain_distance = lerpf(_rain_distance, _distance_at_listener(), 1.0 - exp(-2.2 * delta))
    if _blend_changed or _mix_ramping:
        _update_mix(delta)
    elif not is_equal_approx(previous_rain, _rain_distance):
        _rain.volume_db = _rain_level + _rain_distance + linear_to_db(maxf(.00001, _gains[_rain]))
    if _field == "platform_0" and not _in_lift and not _shift_mix:
        _train_wait -= delta
        if _train_wait <= 0.0:
            _train.pitch_scale = randf_range(.94, 1.04)
            _train.play()
            _train_wait = randf_range(31.0, 57.0)


func _update_mix(delta: float) -> void:
    _blend_changed = false
    _mix_ramping = false
    for player: Node in _targets:
        var target: float = _targets[player]
        var seconds := float(_fade_in.get(player, .58)) if target > 0.0 else (.46 if _in_lift else .35)
        if player == _lift["motor"]:
            seconds = .15 if target > 0.0 else .22
        elif player == _lift["cabin"]:
            # Finish the tail before the .39-second landing reveal releases the controls.
            seconds = .22 if target > 0.0 else .32
        elif player == _ledger_music and not _ledger_open:
            seconds = .12
        elif player == _radio and _ledger_open:
            seconds = .21
        var previous := float(_gains.get(player, 0.0))
        var gain := move_toward(previous, target, delta / seconds)
        _mix_ramping = _mix_ramping or gain != target
        _gains[player] = gain
        if player == _lift["motor"]:
            player.pitch_scale = lerpf(.80, .98, gain)
    # Set gain before starting a voice, including the first frame and settings edits.
    _apply_levels()
    for player: Node in _targets:
        var target: float = _targets[player]
        var gain: float = _gains[player]
        if target > 0.0 and player.stream_paused:
            player.stream_paused = false
        var waits_for_trigger: bool = player == _train or player == _kettle or player == _ledger_music or player == _score_layers.get("results")
        if target > 0.0 and player.stream != null and not player.playing and not waits_for_trigger:
            player.play()
        elif gain == 0.0 and player.playing:
            var shifting_score := player is AudioStreamPlayer and player in _score_layers.values()
            if waits_for_trigger or player == _title_music or shifting_score or player == _lift["motor"] or player == _lift["cabin"]:
                player.stop()
            else:
                player.stream_paused = true


func world_voice(parent: Node3D, at: Vector3, clip: AudioStream, reach: float, unit: float) -> AudioStreamPlayer3D:
    var voice := AudioStreamPlayer3D.new()
    voice.position = at
    voice.stream = clip
    voice.max_distance = reach
    voice.unit_size = unit
    voice.panning_strength = .8
    parent.add_child(voice)
    voice.add_to_group(WORLD_VOICES)
    return voice


func level_world_voice(voice: AudioStreamPlayer3D, trim: float, channel: String) -> void:
    voice.set_meta("world_mix", [trim, channel])
    voice.volume_db = linear_to_db(maxf(.00001, _master * get_level(channel))) + trim


func _select_mix() -> void:
    _blend_changed = true
    var home := _field.is_empty() and not _in_lift
    for player: Node in [_rain, _room, _clock, _crt, _radio, _kettle, _street]:
        if player != null:
            _targets[player] = 1.0 if home else 0.0
    # Fade interaction sounds with the office without automatically triggering them.
    _targets[_radio] = 1.0 if home and radio_on and not _ledger_open else 0.0
    _targets[_ledger_music] = 1.0 if _ledger_open and not _in_lift else 0.0
    if _title_music:
        _targets[_title_music] = 1.0 if _at_title and _music > .001 and home else 0.0
    var underscore := _on_shift and _music > .001 and not _in_lift and not _ledger_open
    for layer: String in _score_layers:
        var wanted := false
        match layer:
            "office":
                wanted = underscore and home and not radio_on
            "exploration":
                wanted = underscore and not home
            "results":
                wanted = _showing_result and _music > .001
        _targets[_score_layers[layer]] = 1.0 if wanted else 0.0
    _targets[_ballast] = 1.0 if _field == "yellow" and not _in_lift else 0.0
    _targets[_ducts] = 1.0 if _field == "utility" and not _in_lift else 0.0
    for zone: String in _extra:
        _targets[_extra[zone]] = 1.0 if zone == _field and not _in_lift else 0.0
    _targets[_train] = 1.0 if _field == "platform_0" and not _in_lift and not _shift_mix else 0.0
    # The mixer fades this intermittent one-shot without restarting it.


func lift_sound(phase: String, point := Vector3.INF) -> void:
    match phase:
        "door":
            _play_lift_cue("door", point, 1.06)
        "door_close":
            _play_lift_cue("door", point, .92)
        "depart":
            _in_lift = true
            _select_mix()
            _targets[_lift["cabin"]] = 1.0
        "travel":
            _targets[_lift["motor"]] = 1.0
            _blend_changed = true
            _play_lift_cue("floor", point)
        "arrive":
            _targets[_lift["motor"]] = 0.0
            _blend_changed = true
            _play_lift_cue("bell", point)
        "exit":
            _in_lift = false
            _targets[_lift["motor"]] = 0.0
            _targets[_lift["cabin"]] = 0.0
            var bell := _lift["bell"] as AudioStreamPlayer3D
            if bell.playing:
                bell.global_position = _lift_cue_point(point)
            _select_mix()


func _play_lift_cue(kind: String, point: Vector3, pitch := 1.0) -> void:
    var cue := _lift[kind] as AudioStreamPlayer3D
    cue.global_position = _lift_cue_point(point)
    cue.pitch_scale = pitch
    cue.play()


func _lift_cue_point(point: Vector3) -> Vector3:
    if point.is_finite():
        return point
    var camera := get_viewport().get_camera_3d()
    return camera.to_global(Vector3(.25, .50, -1.55)) if camera else Vector3.ZERO


func _atmosphere(kind: String, loop := false) -> AudioStreamWAV:
    var clip := load("res://assets/audio/atmosphere/%s.wav" % kind) as AudioStreamWAV
    return _loop_clip(clip) if loop else clip


func _distance_at_listener() -> float:
    var camera := _listener.get_viewport().get_camera_3d()
    var at := camera.global_position if camera else _listener.global_position
    return -11.0 * smoothstep(1.1, 8.3, WINDOW.distance_to(at))


func _exit_tree() -> void:
    _rain.stop()
    _room.stop()
    _line.stop()
    _ballast.stop()
    _ducts.stop()
    _speech.stop()
    _ledger_music.stop()
    _clock.stop()
    _radio.stop()
    _kettle.stop()
    _crt.stop()
    _train.stop()
    for cue: Node in _lift.values():
        cue.stop()
    if _street:
        _street.stop()
    for layer: AudioStreamPlayer in _extra.values():
        layer.stop()
    for voice: AudioStreamPlayer in _voices:
        voice.stop()


func play_cue(kind: String, pitch := 1.0) -> void:
    if not CLIPS.has(kind) or _voices.is_empty():
        return
    var voice := _voices[_voice]
    _voice = (_voice + 1) % _voices.size()
    voice.stream = CLIPS[kind]
    if kind == "footstep" and not _field.is_empty():
        voice.stream = CARPET_STEP if _field == "yellow" else CONCRETE_STEP
    var step := kind == "footstep"
    voice.set_meta("cue_trim_db", (-4.5 if _field == "yellow" else -2.5) if step else 0.0)
    voice.volume_db = _effects_level() - 6.0 + float(voice.get_meta("cue_trim_db"))
    voice.pitch_scale = randf_range(.95, 1.05) if step else clampf(pitch, .75, 1.25)
    voice.play()


func set_expedition(zone: String, shift_mix := false) -> void:
    _field = zone
    _shift_mix = shift_mix
    _select_mix()


func phone(connected: bool) -> void:
    if connected:
        play_cue("connect")
        _line.play()
    else:
        _line.stop()
        _speech.stop()


func set_ledger_open(open: bool) -> void:
    if _ledger_open == open:
        return
    _ledger_open = open
    _select_mix()
    if open and DisplayServer.get_name() != "headless":
        if _ledger_music.stream == null:
            _ledger_music.stream = load(LEDGER) as AudioStream
        if _ledger_music.stream:
            if not _ledger_music.playing:
                _apply_levels()
                _ledger_music.play()


func set_title_music(enabled: bool) -> void:
    _at_title = enabled
    if enabled and not _title_music:
        _title_music = AudioStreamPlayer.new()
        _title_music.name = "TitleMusic"
        var theme := Production.asset("title-theme", "ogg") as AudioStream
        if theme is AudioStreamOggVorbis:
            theme = theme.duplicate() as AudioStreamOggVorbis
            (theme as AudioStreamOggVorbis).loop = true
        else:
            theme = (load(LEDGER) as AudioStreamMP3).duplicate() as AudioStreamMP3
            (theme as AudioStreamMP3).loop = true
        _title_music.stream = theme
        add_child(_title_music)
        _fade_in[_title_music] = 1.4
    _select_mix()


func set_shift_score(running: bool, results: bool) -> void:
    var entering_results := results and not _showing_result
    _on_shift = running
    _showing_result = results
    if _score_layers.is_empty() and (running or results):
        for layer: String in ["office", "exploration", "results"]:
            var file := "results-score" if layer == "results" else layer + "-score"
            var source := Production.asset(file, "ogg") as AudioStreamOggVorbis
            if not source:
                continue
            var player := AudioStreamPlayer.new()
            player.name = layer.capitalize() + "Score"
            var clip := source.duplicate() as AudioStreamOggVorbis
            clip.loop = layer != "results"
            player.stream = clip
            add_child(player)
            _score_layers[layer] = player
            _fade_in[player] = 1.3
    _select_mix()
    var result := _score_layers.get("results") as AudioStreamPlayer
    if entering_results and result and _music > .001:
        _apply_levels()
        result.play()


func toggle_radio() -> bool:
    radio_on = not radio_on
    if radio_on and DisplayServer.get_name() != "headless":
        if not _radio.stream:
            var recording := load(LEDGER).duplicate() as AudioStreamMP3
            recording.loop = true
            _radio.stream = recording
    _select_mix()
    return radio_on


func heat_kettle() -> void:
    if DisplayServer.get_name() != "headless" and not _in_lift and _field.is_empty() and not _kettle.playing:
        _kettle.play()


func play_vale(question: String, sentence: int) -> float:
    _speech.stop()
    if question.is_empty():
        return 0.0
    var path := "res://assets/audio/vale/%s_%02d.ogg" % [question, sentence]
    if not ResourceLoader.exists(path, "AudioStream"):
        return 0.0
    _speech.stream = load(path) as AudioStream
    _speech.play()
    return _speech.stream.get_length()


func set_level(value: float, channel: String) -> void:
    match channel:
        "Master":
            _master = value
            AudioServer.set_bus_mute(0, is_zero_approx(_master))
        "Rain":
            _ambience = value
        "Effects":
            _effects = value
        "Music":
            _music = value
            _select_mix()
    _apply_levels()
    for voice: AudioStreamPlayer3D in get_tree().get_nodes_in_group(WORLD_VOICES):
        if voice.has_meta("world_mix"):
            var mix: Array = voice.get_meta("world_mix")
            level_world_voice(voice, mix[0], mix[1])


func get_level(channel: String) -> float:
    match channel:
        "Rain":
            return _ambience
        "Effects":
            return _effects
        "Music":
            return _music
        _:
            return _master


func _apply_levels() -> void:
    var effects := _effects_level()
    for voice: AudioStreamPlayer in _voices:
        voice.volume_db = effects - 6.0 + float(voice.get_meta("cue_trim_db", 0.0))
    _rain_level = linear_to_db(maxf(0.0001, _ambience * _master)) - 7.0
    _rain.volume_db = _rain_level + _rain_distance
    _room.volume_db = _rain_level - 3.0
    _ballast.volume_db = _rain_level - (7.0 if _shift_mix else 5.0)
    _ducts.volume_db = _rain_level - (7.0 if _shift_mix else 5.0)
    _line.volume_db = effects - 13.0
    _speech.volume_db = effects - 2.0
    _crt.volume_db = _rain_level - 9.0
    _train.volume_db = _rain_level - 4.0
    for kind: String in _lift:
        var ambience := kind in ["motor", "cabin"]
        _lift[kind].volume_db = linear_to_db(maxf(.00001, _master * (_ambience if ambience else _effects))) + float(LIFT_TRIM[kind])
    var music_volume := linear_to_db(maxf(.0001, _music * _master))
    _ledger_music.volume_db = music_volume - 20.0
    if _title_music:
        _title_music.volume_db = music_volume - 17.0
    for layer: String in _score_layers:
        var trim := -13.0 if layer == "results" else -26.0
        if layer == "exploration":
            # Make room for the extractor and platform announcements.
            if _field == "utility":
                trim -= 3.0
            elif _field == "platform_0":
                trim -= 5.0
        _score_layers[layer].volume_db = music_volume + trim
    _radio.volume_db = music_volume - 15.0
    _clock.volume_db = _rain_level - 11.0
    _kettle.volume_db = linear_to_db(maxf(.0001, _master * _effects)) - 12.0
    if _street:
        _street.volume_db = _rain_level - 17.0
    for stop: String in _extra:
        var layer := _extra[stop]
        layer.volume_db = _rain_level + float(FLOOR_TRIM[stop] if _shift_mix else -12.0)
    for player: Node in _gains:
        player.volume_db += linear_to_db(maxf(.00001, _gains[player]))


func _effects_level() -> float:
    return linear_to_db(maxf(.0001, _effects * _master))


func _add_loop(source: AudioStreamWAV) -> AudioStreamPlayer:
    var player := AudioStreamPlayer.new()
    player.stream = _loop_clip(source)
    add_child(player)
    return player


func _loop_clip(source: AudioStreamWAV) -> AudioStreamWAV:
    var clip := source.duplicate() as AudioStreamWAV
    clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
    clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
    return clip


func _spatial(at: Vector3, file: String, distance: float, loop: bool) -> AudioStreamPlayer3D:
    var player := AudioStreamPlayer3D.new()
    player.position = at
    player.max_distance = distance
    player.unit_size = 2.4
    if not file.is_empty():
        var source := load("res://assets/audio/world/%s.wav" % file) as AudioStreamWAV
        if source:
            player.stream = _loop_clip(source) if loop else source
    add_child(player)
    return player
