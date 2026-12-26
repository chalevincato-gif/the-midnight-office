extends Node3D

const Detail = preload("res://scripts/world_detail.gd")
const Production = preload("res://scripts/midnight/production_assets.gd")
const Staff = preload("res://scripts/amenity_staff.gd")
const Stops = preload("res://scripts/expedition/destinations.gd")
const Level = preload("res://scripts/expedition/expedition_level.gd")
const FOOTSTEP := preload("res://assets/audio/expedition/carpet_step.wav")
const MOTOR := preload("res://assets/audio/atmosphere/motor.wav")
const CLICK := preload("res://assets/audio/receiver.wav")
const CHIME := preload("res://assets/audio/atmosphere/bell.wav")
const TRAIN := preload("res://assets/audio/atmosphere/train.wav")
const HARD_STEP := preload("res://assets/audio/expedition/concrete_step.wav")
const COACH_MATERIALS := ["brass", "carriage_cream", "claret", "dark", "roof", "smoked_glass", "window_glint"]
const APPROACH := 8.0
const DEPARTURE := 9.0
const TRAIN_DISTANCE := 34.0
const PILOT_IDLE := Color("#59553a")
const PILOT_ACTIVE := Color("#b6a25c")

static var _extractor_loop: AudioStreamWAV
static var _extractor_mesh: ArrayMesh

signal station_announcement(copy: String, duration: float)

enum Service { BETWEEN_TRAINS, APPROACHING, AT_PLATFORM, DEPARTING }
var service := Service.BETWEEN_TRAINS
var staff: Staff
var _audio: Node
var _player: Node3D
var _cycle: Timer
var _coach: Node3D
var _cue: AudioStreamPlayer3D
var _secondary: AudioStreamPlayer3D
var _step: AudioStreamPlayer3D
var _lamp: Light3D
var _lamp_level := 0.0
var _motor_running := false
var _pilot: StandardMaterial3D
var _fan: MeshInstance3D
var _fan_speed := 0.0
var _fan_trim := -37.0
var _motor_offset := 0.0
var _rail: AudioStreamPlayer3D
var _pa_voice: AudioStreamPlayer3D
var _rail_pool: OmniLight3D
var _rail_energy := 0.0
var _coach_glass: StandardMaterial3D
var _travel: Tween
var _phase_elapsed := 0.0
var _fan_fade: Tween
var _rail_fade: Tween
var _live := false


func build(stop: String, landing: Node3D, player: Node3D, audio: Node, use_layer: int, state := {}) -> void:
    name = "LandingLife"
    set_process(false)
    _audio = audio
    _player = player
    _cycle = Timer.new()
    _cycle.one_shot = true
    add_child(_cycle)
    match stop:
        Stops.YELLOW:
            var level := landing as Level
            var point := level.center(Vector2i(5, 9))
            _lamp = level.get_node("ServiceFluorescent")
            _lamp_level = _lamp.light_energy
            _cue = _make_cue(point + Vector3(.65, .1, -2.5), FOOTSTEP, 8.5, 1.5)
            _cue.attenuation_filter_cutoff_hz = 1650.0
            _cue.attenuation_filter_db = -14.0
            _cycle.timeout.connect(_hall_round)
            _cycle.start(maxf(.05, state.get("remaining", 13.0)))
            if state.has("lamp"):
                _lamp.light_energy = state.lamp
                if _lamp.light_energy < _lamp_level:
                    create_tween().tween_property(_lamp, "light_energy", _lamp_level, 2.6)
        Stops.UTILITY:
            var level := landing as Level
            var bench := level.center(Vector2i(6, 1)) + Vector3(0, 0, -.68)
            var relay := level.center(Vector2i(4, 1)) + Vector3(.62, 0, -.64)
            _add_staff(Staff.Role.PORTER, [
                Staff.station(bench, PI, "checklist", 10.0, "Inspect"),
                Staff.station(relay, PI, "relay", 8.5, "Inspect"),
                Staff.station(bench - Vector3(.66, 0, 0), 2.36, "equipment", 10.0, "Inspect"),
                Staff.station(bench, -.65, "resting", 15.0),
            ], use_layer)
            _build_extractor(bench + Vector3(.55, 0, -1.18))
            _build_checklist(landing, bench + Vector3(0, 0, -.83))
            staff.activity_started.connect(_work_started)
        Stops.PLATFORM:
            _rail_pool = landing.get_node_or_null("RailArrivalPool")
            if _rail_pool:
                _rail_energy = _rail_pool.light_energy
            _add_staff(Staff.Role.PASSENGER, [
                Staff.station(Vector3(-4.91, 0, -1.17), 2.33, "waiting", 1.0),
                Staff.station(Vector3(-4.59, 0, -2.48), PI, "watching train", 1.0),
            ], use_layer)
            _build_service(landing.get_node("StationArt"))
            _cycle.timeout.connect(_next_service)
            service = state.get("service", Service.BETWEEN_TRAINS)
            if service in [Service.APPROACHING, Service.DEPARTING]:
                _move_coach(state.get("elapsed", 0.0))
            else:
                _coach.visible = service == Service.AT_PLATFORM
                _coach.position.x = 0.0 if _coach.visible else -TRAIN_DISTANCE
                _light_rails()
                _cycle.start(maxf(.05, state.get("remaining", 10.0)))
    if staff and state.has("staff"):
        staff.restore_activity(state.staff)
    if stop == Stops.UTILITY:
        _motor_running = state.get("motor", staff.activity == "equipment")
        _pilot.albedo_color = PILOT_ACTIVE if _motor_running else PILOT_IDLE
        if _motor_running:
            _motor_offset = state.get("motor_offset", 0.0)
            _fan.rotation.z = state.get("fan_angle", 0.0)
            _fan_speed = state.get("fan_speed", 0.0)
            _fan_trim = state.get("fan_trim", -37.0)
            _cue.pitch_scale = state.get("motor_pitch", .68)


func resume_audio() -> void:
    if _live:
        return
    _live = true
    if _rail and service in [Service.APPROACHING, Service.DEPARTING]:
        _play_rail(true)
    if _pilot and _motor_running:
        _set_extractor(true, false, true)


func suspend() -> Dictionary:
    var state := {"remaining": _cycle.time_left, "service": service, "elapsed": _coach_elapsed(), "motor": _motor_running}
    if staff:
        state["staff"] = staff.activity_state()
    if _lamp:
        state["lamp"] = _lamp.light_energy
    if _fan and _motor_running:
        if _cue.playing:
            _motor_offset = fposmod(_cue.get_playback_position(), _cue.stream.get_length())
        state["motor_offset"] = _motor_offset
        state["fan_angle"] = _fan.rotation.z
        state["fan_speed"] = _fan_speed
        state["fan_trim"] = _fan_trim
        state["motor_pitch"] = _cue.pitch_scale
    _live = false
    for cue: AudioStreamPlayer3D in [_cue, _secondary, _rail, _step, _pa_voice]:
        if cue:
            cue.stop()
    process_mode = Node.PROCESS_MODE_DISABLED
    return state


func _add_staff(role: Staff.Role, stations: Array[Dictionary], layer: int) -> void:
    staff = Staff.new()
    add_child(staff)
    staff.configure(role, stations, _player, layer)
    _step = _audio.world_voice(staff, Vector3.UP * .10, HARD_STEP, 7.0, 1.35)
    _step.panning_strength = .68
    _step.attenuation_filter_cutoff_hz = 2800.0
    _step.attenuation_filter_db = -12.0
    staff.foot_planted.connect(func() -> void:
        if _live:
            _step.pitch_scale = randf_range(.91, 1.06)
            _play(_step, -17.0 if role == Staff.Role.PORTER else -20.0, "Effects"))


func _make_cue(at: Vector3, stream: AudioStream, reach: float, unit := 2.1) -> AudioStreamPlayer3D:
    return _audio.world_voice(self, at, stream, reach, unit)


func _play(cue: AudioStreamPlayer3D, trim: float, channel := "Rain", from := 0.0) -> void:
    _audio.level_world_voice(cue, trim, channel)
    cue.play(from)


func _hall_round() -> void:
    var drift := create_tween().set_trans(Tween.TRANS_SINE)
    drift.tween_property(_lamp, "light_energy", _lamp_level * .94, 2.6)
    drift.tween_property(_lamp, "light_energy", _lamp_level, 3.8)
    if _live and _player.global_position.distance_squared_to(_cue.global_position) < 72.0:
        var steps := create_tween()
        var origin := _cue.position
        # The sound recedes around the service bend rather than straight down the center line.
        var path := [Vector3.ZERO, Vector3(.24, 0, -.61), Vector3(.83, 0, -.94)]
        for i in 3:
            steps.tween_callback(func() -> void:
                _cue.position = origin + path[i]
                _cue.attenuation_filter_cutoff_hz = [1650.0, 1375.0, 1120.0][i]
                _cue.pitch_scale = [.93, .99, .91][i]
                _play(_cue, -18.0 - float(i) * 2.0, "Effects"))
            steps.tween_interval([.56, .70, .67][i])
        steps.tween_callback(func() -> void: _cue.position = origin)
    _cycle.start(31.0)


func _build_extractor(at: Vector3) -> void:
    Detail.box(self, at + Vector3.UP * 1.74, Vector3(.49, .25, .13), Detail.finish(Color("#465455")))
    var intake := at + Vector3(-.035, 1.74, .070)
    _fan = Detail._mesh(self, intake, _fan_blades(), Detail.finish(Color("#a7ada1")))
    var vent := Detail.finish(Color("#252f31"))
    for height: float in [1.69, 1.73, 1.77]:
        Detail.box(self, at + Vector3(-.035, height, .083), Vector3(.30, .014, .018), vent)
    _pilot = StandardMaterial3D.new()
    # The tiny status lens only needs to change its visible face color.
    _pilot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _pilot.albedo_color = PILOT_IDLE
    Detail.box(self, at + Vector3(.185, 1.76, .071), Vector3(.036, .037, .017), vent)
    Detail.box(self, at + Vector3(.185, 1.76, .076), Vector3(.019, .021, .015), _pilot)
    Detail.sign(self, at + Vector3(.157, 1.818, .070), "EXTRACT", Color("#c7bf9b"), .00065)
    if not _extractor_loop:
        _extractor_loop = MOTOR.duplicate() as AudioStreamWAV
        _extractor_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
        _extractor_loop.loop_end = roundi(_extractor_loop.get_length() * _extractor_loop.mix_rate)
    _cue = _make_cue(intake, _extractor_loop, 12.0, 2.5)
    _cue.attenuation_filter_cutoff_hz = 1500.0
    _cue.attenuation_filter_db = -13.0
    _secondary = _make_cue(_cue.position, CLICK, 7.0, 1.8)


static func _fan_blades() -> ArrayMesh:
    if _extractor_mesh:
        return _extractor_mesh
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for blade in 4:
        var turn := Basis(Vector3.BACK, float(blade) * TAU / 4.0)
        for point: Vector3 in [Vector3(-.014, -.012, 0), Vector3(.031, .086, 0), Vector3(.058, .051, 0)]:
            surface.set_normal(Vector3.BACK)
            surface.add_vertex(turn * point)
    _extractor_mesh = surface.commit()
    return _extractor_mesh


func _process(delta: float) -> void:
    _fan.rotate_z(_fan_speed * delta)


func _build_checklist(landing: Node3D, at: Vector3) -> void:
    var steel := Detail.finish(Color("#4c5552"))
    var timber := Detail.finish(Color("#755d4b"))
    var paper := Detail.finish(Color("#cfbf9f"))
    Detail.box(self, at + Vector3.UP * .91, Vector3(.98, .07, .51), timber)
    for x: float in [-.38, .38]:
        Detail.box(self, at + Vector3(x, .44, 0), Vector3(.062, .88, .39), steel)
    Detail.box(self, at + Vector3.UP * .951, Vector3(.20, .015, .29), steel)
    Detail.box(self, at + Vector3.UP * .962, Vector3(.165, .006, .24), paper)
    for z: float in [-.069, -.024, .022, .067]:
        Detail.box(self, at + Vector3(0, .967, z), Vector3(.117, .002, .003), steel)
    Detail.collider(landing._shell, at + Vector3.UP * .47, Vector3(.98, .94, .51))


func _work_started(activity: String) -> void:
    var running := activity == "equipment"
    if _live and running != _motor_running:
        _set_extractor(running, true)


func _set_extractor(running: bool, click: bool, restore_playback := false) -> void:
    _motor_running = running
    if click:
        _play(_secondary, -12.0, "Effects")
    if _fan_fade:
        _fan_fade.kill()
    set_process(true)
    _fan_fade = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
    _fan_fade.tween_property(_pilot, "albedo_color", PILOT_ACTIVE if running else PILOT_IDLE, .64)
    _fan_fade.tween_property(self, "_fan_speed", 15.0 if running else 0.0, .85)
    if running:
        if restore_playback:
            _fan_trim -= 6.0
            _play(_cue, _fan_trim, "Rain", _motor_offset)
        elif not _cue.playing:
            _cue.pitch_scale = .68
            _fan_trim = -37.0
            _play(_cue, _fan_trim)
        _fan_fade.tween_property(_cue, "pitch_scale", .82, .90)
        _fan_fade.tween_method(_fade_extractor, _fan_trim, -16.0, .9)
    else:
        if _cue.playing:
            _fan_fade.tween_property(_cue, "pitch_scale", .66, .78)
            _fan_fade.tween_method(_fade_extractor, _fan_trim, -46.0, .78)
        _fan_fade.chain().tween_callback(func() -> void:
            _cue.stop()
            _motor_offset = 0.0
            set_process(false))


func _fade_extractor(trim: float) -> void:
    _fan_trim = trim
    _audio.level_world_voice(_cue, trim, "Rain")


func _build_service(art: Node3D) -> void:
    _coach = Node3D.new()
    _coach.name = "ServiceCoach"
    add_child(_coach)
    # Track meshes use material batches. These batches contain only coach geometry.
    for mesh: Node in art.find_children("Track_*", "MeshInstance3D", true, false):
        var batch := str(mesh.name).trim_prefix("Track_")
        if batch.begins_with("Carriage") or batch in COACH_MATERIALS:
            mesh.reparent(_coach)
            if batch == "smoked_glass":
                var glass := mesh.get_active_material(0) as StandardMaterial3D
                if glass:
                    _coach_glass = glass.duplicate() as StandardMaterial3D
                    _coach_glass.emission_enabled = true
                    _coach_glass.emission = Color("#d79d5c")
                    mesh.material_override = _coach_glass
    _coach.position.x = -TRAIN_DISTANCE
    _coach.hide()
    _cue = _make_cue(Vector3(-1.25, 2.6, -2.15), CHIME, 14.0, 3.8)
    _cue.rotation.x = -.58
    _cue.emission_angle_enabled = true
    _cue.emission_angle_degrees = 85.0
    _cue.emission_angle_filter_attenuation_db = -9.0
    _cue.panning_strength = .70
    _cue.attenuation_filter_cutoff_hz = 2250.0
    _cue.attenuation_filter_db = -10.0
    _pa_voice = _make_cue(_cue.position, null, 14.0, 3.8)
    _pa_voice.rotation = _cue.rotation
    _pa_voice.emission_angle_enabled = _cue.emission_angle_enabled
    _pa_voice.emission_angle_degrees = _cue.emission_angle_degrees
    _pa_voice.emission_angle_filter_attenuation_db = _cue.emission_angle_filter_attenuation_db
    _pa_voice.panning_strength = _cue.panning_strength
    _pa_voice.attenuation_filter_cutoff_hz = 2800.0
    _pa_voice.attenuation_filter_db = -8.0
    _rail = _audio.world_voice(_coach, Vector3(6.2, .30, -6.49), TRAIN, 54.0, 8.5)
    _rail.panning_strength = .88
    _rail.attenuation_filter_cutoff_hz = 2700.0
    _rail.attenuation_filter_db = -11.0


func _next_service() -> void:
    match service:
        Service.BETWEEN_TRAINS:
            service = Service.APPROACHING
            _pa("Stand clear of the platform edge. A train is approaching.", true)
            staff.react_to_train(true)
            _move_coach()
        Service.APPROACHING:
            _travel = null
            service = Service.AT_PLATFORM
            staff.react_to_train(true)
            _cycle.start(12.0)
        Service.AT_PLATFORM:
            service = Service.DEPARTING
            _pa("The through service is departing.", false)
            _move_coach()
        Service.DEPARTING:
            _travel = null
            service = Service.BETWEEN_TRAINS
            _coach.hide()
            _coach.position.x = -TRAIN_DISTANCE
            staff.react_to_train(false)
            _cycle.start(34.0)


func _move_coach(elapsed := 0.0) -> void:
    _phase_elapsed = elapsed
    var duration := APPROACH if service == Service.APPROACHING else DEPARTURE
    _coach.show()
    _place_coach(elapsed / duration)
    _travel = create_tween()
    _travel.tween_method(_place_coach, elapsed / duration, 1.0, maxf(.01, duration - elapsed))
    _travel.tween_callback(_next_service)
    if _live:
        _play_rail()


func _place_coach(progress: float) -> void:
    if service == Service.APPROACHING:
        _coach.position.x = -TRAIN_DISTANCE * pow(1.0 - progress, 3.0)
    else:
        _coach.position.x = TRAIN_DISTANCE * pow(progress, 3.0)
    _light_rails()


func _light_rails() -> void:
    var proximity := 1.0 - smoothstep(0.0, 24.0, absf(_coach.position.x))
    if _rail_pool:
        _rail_pool.light_energy = _rail_energy + .22 * proximity
    if _coach_glass:
        _coach_glass.emission_energy_multiplier = .22 + .32 * proximity


func _coach_elapsed() -> float:
    return _phase_elapsed + _travel.get_total_elapsed_time() if _travel and _travel.is_valid() else 0.0


func _play_rail(resuming := false) -> void:
    var duration := APPROACH if service == Service.APPROACHING else DEPARTURE
    _rail.pitch_scale = TRAIN.get_length() / duration
    var elapsed := _coach_elapsed()
    var position_in_clip := elapsed * _rail.pitch_scale
    if position_in_clip < TRAIN.get_length() - .05:
        if _rail_fade:
            _rail_fade.kill()
        # Leave room for the directional chime when the movement starts.
        var trim := lerpf(-16.0, -7.0, smoothstep(0.0, 1.5, elapsed))
        var start_trim := trim - 9.0 if resuming else trim
        _play(_rail, start_trim, "Rain", position_in_clip)
        var ramp := maxf(1.5 - elapsed, .28 if resuming else 0.0)
        if ramp > 0.0:
            _rail_fade = create_tween().set_trans(Tween.TRANS_SINE)
            _rail_fade.tween_method(func(level: float) -> void: _audio.level_world_voice(_rail, level, "Rain"), start_trim, -7.0, ramp)


func train_at_platform() -> bool:
    return service != Service.BETWEEN_TRAINS


func dialogue_context() -> String:
    if _motor_running:
        return "extractor running"
    if service == Service.DEPARTING:
        return "train departing"
    return "train present" if _coach and train_at_platform() else ""


func _pa(copy: String, approaching: bool) -> void:
    _play(_cue, -10.0, "Effects")
    var phase := "approach" if approaching else "depart"
    var locale := "zh" if TranslationServer.get_locale() == "zh_CN" else "en"
    var clip := Production.asset("pa-%s-%s" % [phase, locale], "ogg") as AudioStream
    if clip:
        _pa_voice.stream = clip
        _play(_pa_voice, -8.0, "Effects")
    if _player.global_position.distance_squared_to(_cue.global_position) <= _cue.max_distance * _cue.max_distance:
        station_announcement.emit(copy, clip.get_length() if clip else 0.0)
