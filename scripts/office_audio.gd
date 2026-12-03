extends Node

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
const WINDOW := Vector2(2.78, 3.3)
const LEDGER = "res://assets/audio/expedition/passage_ledger.mp3"

var _voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _rain: AudioStreamPlayer
var _room: AudioStreamPlayer
var _line: AudioStreamPlayer
var _ballast: AudioStreamPlayer
var _ducts: AudioStreamPlayer
var _field := ""
var _shift_mix := false
var _speech: AudioStreamPlayer
var _ledger_music: AudioStreamPlayer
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


func _ready() -> void:
    for index in 4:
        var voice := AudioStreamPlayer.new()
        add_child(voice)
        _voices.append(voice)
    _rain = _add_loop(RAIN)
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
    for layer: Array in [["yellow", "duct_creak"], ["utility", "transformer"], ["platform_0", "station_night"]]:
        var clip := load("res://assets/audio/world/%s.wav" % layer[1]) as AudioStreamWAV
        if clip:
            _extra[layer[0]] = _add_loop(clip)
    _apply_levels()
    if DisplayServer.get_name() != "headless":
        _rain.play()
        _room.play()
        _clock.play()


func follow_listener(camera: Camera3D) -> void:
    _listener = camera
    _rain_distance = _distance_at_listener()
    _rain.volume_db = _rain_level + _rain_distance


func add_window_ambience() -> void:
    _street = _spatial(Vector3(2.78, .55, 3.65), "station_night", 5.0, true)
    _street.unit_size = 1.15
    _street.max_polyphony = 1
    _street.volume_db = _rain_level - 17.0
    if DisplayServer.get_name() != "headless":
        _street.play()


func _process(delta: float) -> void:
    if _listener == null or not _rain.playing:
        return
    _rain_distance = lerpf(_rain_distance, _distance_at_listener(), minf(1.0, 2.2 * delta))
    _rain.volume_db = _rain_level + _rain_distance


func _distance_at_listener() -> float:
    var at := _listener.global_position
    return -11.0 * smoothstep(1.1, 8.3, WINDOW.distance_to(Vector2(at.x, at.z)))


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
    if _street:
        _street.stop()
    for layer: AudioStreamPlayer in _extra.values():
        layer.stop()
    for voice: AudioStreamPlayer in _voices:
        voice.stop()


func play_cue(kind: String, pitch := 1.0) -> void:
    var voice := _voices[_voice]
    _voice = (_voice + 1) % _voices.size()
    voice.stream = CLIPS[kind]
    if kind == "footstep" and not _field.is_empty():
        voice.stream = CARPET_STEP if _field == "yellow" else CONCRETE_STEP
    voice.pitch_scale = randf_range(0.90, 1.07) if kind == "footstep" else pitch
    voice.play()


func set_expedition(zone: String, shift_mix := false) -> void:
    _field = zone
    _shift_mix = shift_mix
    if DisplayServer.get_name() == "headless":
        return
    _rain.stop()
    _room.stop()
    _ballast.stop()
    _ducts.stop()
    _clock.stop()
    _radio.stop()
    _kettle.stop()
    if _street:
        _street.stop()
    for layer: AudioStreamPlayer in _extra.values():
        layer.stop()
    _apply_levels()
    if _extra.has(zone):
        _extra[zone].play()
    match zone:
        "yellow":
            _ballast.play()
        "utility":
            _ducts.play()
        "platform_0":
            pass
        _:
            _rain.play()
            _room.play()
            _clock.play()
            if _street:
                _street.play()
            if radio_on:
                _radio.play()


func phone(connected: bool) -> void:
    if connected:
        play_cue("connect")
        _line.play()
    else:
        _line.stop()
        _speech.stop()


func set_ledger_open(open: bool) -> void:
    _radio.stream_paused = open
    if not open:
        _ledger_music.stop()
    elif DisplayServer.get_name() != "headless":
        if _ledger_music.stream == null:
            _ledger_music.stream = load(LEDGER) as AudioStream
        if _ledger_music.stream:
            _ledger_music.play()


func toggle_radio() -> bool:
    radio_on = not radio_on
    if radio_on and DisplayServer.get_name() != "headless":
        if not _radio.stream:
            var recording := load(LEDGER).duplicate() as AudioStreamMP3
            recording.loop = true
            _radio.stream = recording
        if _radio.stream:
            _radio.play()
    else:
        _radio.stop()
    return radio_on


func heat_kettle() -> void:
    if DisplayServer.get_name() != "headless":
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
        "Rain":
            _ambience = value
        "Effects":
            _effects = value
        "Music":
            _music = value
    _apply_levels()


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
    for voice: AudioStreamPlayer in _voices:
        voice.volume_db = linear_to_db(maxf(0.0001, _effects * _master)) - 6.0
    _rain_level = linear_to_db(maxf(0.0001, _ambience * _master)) - 4.0
    _rain.volume_db = _rain_level + _rain_distance
    _room.volume_db = _rain_level - 10.0
    _ballast.volume_db = _rain_level - (9.0 if _shift_mix else 5.0)
    _ducts.volume_db = _rain_level - (8.0 if _shift_mix else 5.0)
    _line.volume_db = linear_to_db(maxf(0.0001, _effects * _master)) - 13.0
    _speech.volume_db = linear_to_db(maxf(0.0001, _master)) - 2.0
    var music_volume := linear_to_db(maxf(.0001, _music * _master))
    _ledger_music.volume_db = music_volume - 20.0
    _radio.volume_db = music_volume - 15.0
    _clock.volume_db = _rain_level - 11.0
    _kettle.volume_db = linear_to_db(maxf(.0001, _master * _effects)) - 12.0
    if _street:
        _street.volume_db = _rain_level - 17.0
    for stop: String in _extra:
        var layer := _extra[stop]
        layer.volume_db = _rain_level - (8.0 if _shift_mix and stop in ["utility", "platform_0"] else 12.0)


func _add_loop(source: AudioStreamWAV) -> AudioStreamPlayer:
    var player := AudioStreamPlayer.new()
    var clip := source.duplicate() as AudioStreamWAV
    clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
    clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
    player.stream = clip
    add_child(player)
    return player


func _spatial(at: Vector3, file: String, distance: float, loop: bool) -> AudioStreamPlayer3D:
    var player := AudioStreamPlayer3D.new()
    player.position = at
    player.max_distance = distance
    player.unit_size = 2.4
    if not file.is_empty():
        var source := load("res://assets/audio/world/%s.wav" % file) as AudioStreamWAV
        if source:
            player.stream = source
            if loop:
                source.loop_mode = AudioStreamWAV.LOOP_FORWARD
                source.loop_end = roundi(source.get_length() * source.mix_rate)
    add_child(player)
    return player
