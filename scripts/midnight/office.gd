extends Node3D

const Shift = preload("res://scripts/midnight/shift.gd")
const Anomalies = preload("res://scripts/midnight/anomalies.gd")
const DeskUI = preload("res://ui/midnight_desk.gd")
const Locale = preload("res://ui/game_locale.gd")
const Motion = preload("res://scripts/office_station_motion.gd")
const Finishes = preload("res://scripts/cozy_office_finishes.gd")
const Architecture = preload("res://scripts/office_architecture.gd")
const OfficeAudio = preload("res://scripts/office_audio.gd")
const Dressing = preload("res://scripts/midnight/office_dressing.gd")
const Courtyard = preload("res://scripts/midnight/courtyard.gd")
const AccountSession = preload("res://scripts/backend/account_session.gd")
const AccountPanel = preload("res://ui/account_panel.gd")
const Storage = preload("res://scripts/backend/account_storage.gd")
const Stops = preload("res://scripts/expedition/destinations.gd")
const LiftFlow = preload("res://scripts/expedition/expedition_flow.gd")
const Field = preload("res://scripts/midnight/field_anomalies.gd")
const START := Vector3(-.62, .025, 4.70)
const PRACTICE := Vector3(-1.36, .025, 2.82)

enum Mode { MENU, TUTORIAL, PRACTICE, SHIFT, PAUSED, RESULTS, STATS, SETTINGS, ACCOUNT }

@onready var player: DetectivePlayer = $Player
var mode := Mode.MENU
var return_mode := Mode.MENU
var shift: Shift
var anomalies: Anomalies
var desk: DeskUI
var seed_value := 0
var level := 0
var target := ""
var amenity_target := ""
var lift_target := false
var fieldwork: LiftFlow
var local: Dictionary
var save_error := false
var _store: Storage
var _audio: Node
var _dressing: Dressing
var _architecture: Architecture
var _hub_parts: Array[Node3D] = []
var _accounts: AccountSession
var _account_panel: AccountPanel
var _report := false
var _use_amenity := false
var _feedback_until := 0.0
var _practice_time := 0.0
var _cooldown := 0.0
var _clock := 0.0
var _last_seed := -1
var _seed_override: Variant = null
var _shift_sequence := 0
var _arrival_caption := ""


func _ready() -> void:
    var root := get_tree().root
    _store = Storage.new(root.get_meta("midnight_save", "user://midnight-office"))
    local = _store.read("office")
    Locale.select(str(local.get("language", "en")))
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--seed=") and argument.trim_prefix("--seed=").is_valid_int():
            _seed_override = int(argument.trim_prefix("--seed="))
    var motion := Motion.new()
    add_child(motion)
    motion.build($OfficeArt, $DeskArt, $ArchiveArt)
    (motion.rain_glass.material_override as ShaderMaterial).set_shader_parameter("layered_weather", true)
    for old_name: String in ["Surveillance console", "Review chair"]:
        ($OfficeArt.find_child(old_name, true, false) as Node3D).hide()
    var finishes := Finishes.new()
    add_child(finishes)
    finishes.build($OfficeArt, $IntegrationArt, [$DeskArt, $CctvArt, $ArchiveArt])
    var city := Courtyard.new()
    city.name = "Courtyard"
    add_child(city)
    city.build($IntegrationArt.find_child("Rain city silhouettes", true, false))
    _balance_lighting()
    _architecture = Architecture.new()
    $OfficeArt.add_child(_architecture)
    _architecture.build($OfficeArt)
    _audio = OfficeAudio.new()
    add_child(_audio)
    _audio.follow_listener(player.camera)
    _audio.set_level(float(local.get("volume", .85)), "Master")
    _audio.add_window_ambience()
    player.mouse_sensitivity = float(local.get("sensitivity", .5)) * .004 + .0005
    player.footstep.connect(func() -> void: _audio.play_cue("footstep"))
    _dressing = Dressing.new()
    add_child(_dressing)
    _dressing.build(self, _audio)
    anomalies = Anomalies.new()
    add_child(anomalies)
    anomalies.build(self, motion, _dressing, city)
    var layer := CanvasLayer.new()
    add_child(layer)
    desk = DeskUI.new()
    layer.add_child(desk)
    desk.build(self)
    fieldwork = LiftFlow.new()
    add_child(fieldwork)
    fieldwork.build(self, player, true)
    _hub_parts.assign([$OfficeArt, $DeskArt, $CctvArt, $ArchiveArt, $IntegrationArt, $Lighting,
        $OfficeLayout, motion, finishes, city, _dressing, anomalies, fieldwork.hub_lift])
    if not root.has_meta("midnight_no_account"):
        _accounts = AccountSession.new()
        add_child(_accounts)
        _accounts.build(root.get_meta("casework_account_directory", "user://casework-account"))
        _account_panel = AccountPanel.new()
        layer.add_child(_account_panel)
        _account_panel.build(_accounts, desk.theme, true)
        _account_panel.resume_requested.connect(show_mode.bind(Mode.SETTINGS))
        _account_panel.language_requested.connect(func(index: int) -> void: set_language("en" if index == 0 else "zh_CN"))
        _accounts.changed.connect(_refresh_stats)
        _accounts.restore(true)
    _pose(Vector3(-.9,.025,3.86), .27, -.06)
    show_mode(Mode.MENU)


func show_mode(next: Mode) -> void:
    mode = next
    _report = false
    _use_amenity = false
    amenity_target = ""
    lift_target = false
    player.set_controls_enabled(mode in [Mode.PRACTICE, Mode.SHIFT])
    if is_instance_valid(_account_panel) and next != Mode.ACCOUNT:
        _account_panel.hide()
    desk.show_mode(mode)


func start() -> void:
    if bool(local.get("briefed", false)):
        start_shift()
    else:
        show_mode(Mode.TUTORIAL)


func start_practice() -> void:
    fieldwork.reset_shift_location()
    anomalies.reset()
    _pose(PRACTICE, .81, -.30)
    _practice_time = 0.0
    anomalies.activate("mug_float", 0.0)
    show_mode(Mode.PRACTICE)


func start_office_shift() -> void:
    start_shift(false)


func replay() -> void:
    start_shift(shift.multi_location)


func start_shift(multi := true) -> void:
    fieldwork.reset_shift_location()
    anomalies.reset()
    _pose(START, -.209, 0.0)
    local["briefed"] = true
    _save()
    var chosen := int(_seed_override) + _shift_sequence if _seed_override != null else int(randi())
    _shift_sequence += 1
    level = 1 + int(local.get("completed", 0))
    var catalogue := Anomalies.CATALOGUE.duplicate()
    if multi:
        catalogue.append_array(Field.CATALOGUE)
    shift = Shift.new()
    shift.begin(catalogue, chosen, level, multi)
    while chosen == _last_seed or (not _previous_order.is_empty() and _previous_order == _order()):
        chosen += 1
        shift = Shift.new()
        shift.begin(catalogue, chosen, level, multi)
    _previous_order = _order()
    _last_seed = chosen
    seed_value = chosen
    _feedback_until = 0.0
    _cooldown = 0.0
    desk.clear_feedback()
    show_mode(Mode.SHIFT)
    if multi:
        _feedback("Review your assignment and take Lift 04.", false, true)


var _previous_order := PackedStringArray()


func _order() -> PackedStringArray:
    var result := PackedStringArray()
    for event: Dictionary in shift.schedule:
        result.append(event.id)
    return result


func _pose(at: Vector3, yaw: float, pitch: float) -> void:
    player.arrive(at, at, 40.0)
    player.rotation.y = yaw
    player.look_pitch = pitch
    player.camera.rotation.x = pitch


func _balance_lighting() -> void:
    get_viewport().msaa_3d = Viewport.MSAA_2X
    var world := $WorldEnvironment as WorldEnvironment
    world.environment = world.environment.duplicate()
    world.environment.background_color = Color("#1e2b3d")
    world.environment.ambient_light_energy = .37
    ($Lighting/DeskPendant as SpotLight3D).light_energy = .80
    ($Lighting/DeskTaskLight as SpotLight3D).light_energy = 1.08
    ($Lighting/BoardLeft as SpotLight3D).light_energy = .43
    ($Lighting/BoardRight as SpotLight3D).light_energy = .45
    ($Lighting/WindowBounce as OmniLight3D).light_energy = .44
    ($Lighting/SurveillanceTaskLamp as OmniLight3D).light_energy = .57
    ($Lighting/ArchiveBankerLamp as OmniLight3D).light_energy = .64


func _physics_process(delta: float) -> void:
    if is_instance_valid(_accounts):
        _accounts.tick(false)
    _clock += delta
    if _feedback_until > 0.0 and _clock >= _feedback_until:
        _feedback_until = 0.0
        desk.clear_feedback()
    if mode == Mode.PRACTICE:
        _practice_time += delta
        anomalies.update(_practice_time)
    elif mode == Mode.SHIFT:
        if fieldwork.busy or fieldwork._menu.visible:
            return
        var next := shift.advance(delta, anomalies.active.size())
        if not next.is_empty():
            var same_stop: bool = not shift.multi_location or shift.schedule[shift.next_index - 1].location == current_stop()
            if same_stop and anomalies.activate(next, shift.released[next]):
                _audio.play_cue("line")
        anomalies.update(shift.elapsed)
        if shift.outcome in [Shift.Outcome.STRIKES, Shift.Outcome.TIME]:
            _finish()
            return
    else:
        return
    target = anomalies.aimed_prop(player.camera)
    if mode == Mode.SHIFT:
        lift_target = shift.multi_location and fieldwork.lift_in_reach(player.camera)
        amenity_target = _dressing.aimed_at(player) if current_stop() == Stops.HUB else ""
    if _report and _clock >= _cooldown:
        _cooldown = _clock + .45
        if lift_target:
            fieldwork._show_lift()
        else:
            _report_target()
    elif _use_amenity and not amenity_target.is_empty():
        _feedback(_dressing.use(amenity_target), false, true)
    _report = false
    _use_amenity = false
    if mode in [Mode.PRACTICE, Mode.SHIFT]:
        desk.update_hud()


func _unhandled_input(event: InputEvent) -> void:
    var key := event as InputEventKey
    if key == null or not key.pressed or key.echo:
        return
    if mode == Mode.SHIFT and fieldwork.busy:
        return
    if mode == Mode.SHIFT and fieldwork._menu.visible:
        if key.physical_keycode == KEY_ESCAPE or key.keycode == KEY_ESCAPE:
            fieldwork.escape()
        return
    if key.physical_keycode == KEY_E or key.keycode == KEY_E:
        if mode in [Mode.SHIFT, Mode.PRACTICE]:
            _report = true
    if (key.physical_keycode == KEY_F or key.keycode == KEY_F) and mode == Mode.SHIFT:
        _use_amenity = true
    if key.physical_keycode == KEY_ESCAPE or key.keycode == KEY_ESCAPE:
        match mode:
            Mode.SHIFT, Mode.PRACTICE:
                return_mode = mode
                show_mode(Mode.PAUSED)
            Mode.PAUSED:
                show_mode(return_mode)
            Mode.SETTINGS:
                close_settings()
            Mode.ACCOUNT:
                show_mode(Mode.SETTINGS)
            Mode.STATS, Mode.TUTORIAL, Mode.RESULTS:
                to_menu()


func _report_target() -> void:
    var found := anomalies.active.has(target)
    if mode == Mode.PRACTICE:
        if found:
            anomalies.reset()
            _audio.play_cue("deduction")
            local["briefed"] = true
            _save()
            desk.practice_passed = true
            show_mode(Mode.TUTORIAL)
        else:
            _feedback("Aim at the floating mug and press E.", true)
        return
    if shift.outcome != Shift.Outcome.RUNNING:
        return
    if target.is_empty():
        _feedback("Aim at a nearby object to file a report.", false)
        return
    if found and shift.multi_location:
        found = shift.can_report(anomalies.active[target].entry.id, current_stop())
    if found:
        var record: Dictionary = anomalies.active[target]
        var points := (shift.report_scheduled(record.entry.id, current_stop()) if shift.multi_location
            else shift.report(shift.elapsed - record.since))
        _feedback("+%d  ·  %s" % [points, Locale.display(record.entry.name)], false)
        anomalies.restore(target)
        _audio.play_cue("deduction")
    else:
        shift.report(-1)
        _feedback(Locale.display("−30  ·  Object is behaving normally."), true)
        _audio.play_cue("receiver")
    if shift.outcome in [Shift.Outcome.COMPLETE, Shift.Outcome.STRIKES, Shift.Outcome.TIME]:
        _finish()


func current_stop() -> String:
    return fieldwork.current_stop()


func shift_stop_label(stop: String) -> String:
    if shift.assignment.has(stop):
        return "Assigned" if shift.remaining_at(stop) > 0 else "Inspected"
    return "Hub" if stop == Stops.HUB else "Available"


func shift_allows_travel(stop: String) -> bool:
    return (mode == Mode.SHIFT and shift.multi_location and (shift.outcome == Shift.Outcome.RUNNING
        or (shift.outcome == Shift.Outcome.RETURN_TO_OFFICE and stop == Stops.HUB)))


func _hold_for_travel() -> void:
    player.set_controls_enabled(false)
    _dressing.settle_handover()
    target = ""
    amenity_target = ""
    lift_target = false
    _report = false
    _use_amenity = false
    desk.set_travel_locked(true)


func _landing_will_change() -> void:
    anomalies.release_landing()


func _landing_did_change(landing: Field.Landing, stop: String) -> void:
    _arrival_caption = Locale.display("Arrived at %s.") % Locale.display(Stops.shift_name(stop))
    anomalies.prepare_landing(landing, stop)
    for id: String in shift.anomalies_at(stop):
        anomalies.activate(id, shift.released[id])
    anomalies.update(shift.elapsed)


func _resume_exploration() -> void:
    if shift.outcome == Shift.Outcome.RETURN_TO_OFFICE and current_stop() == Stops.HUB:
        shift.outcome = Shift.Outcome.COMPLETE
        _finish()
        return
    player.set_controls_enabled(true)
    desk.set_travel_locked(false)
    if not _arrival_caption.is_empty():
        _feedback(_arrival_caption, false, true)
        _arrival_caption = ""


func _set_expedition_visibility(in_office: bool) -> void:
    for part: Node3D in _hub_parts:
        part.visible = in_office
        part.process_mode = Node.PROCESS_MODE_INHERIT if in_office else Node.PROCESS_MODE_DISABLED


func _feedback(message: String, mistake: bool, ambient := false) -> void:
    desk.feedback(Locale.display(message), mistake, ambient)
    _feedback_until = _clock + 3.0


func _finish() -> void:
    anomalies.reset()
    fieldwork.reset_shift_location()
    local["shifts"] = int(local.get("shifts", 0)) + 1
    local["detected"] = int(local.get("detected", 0)) + shift.detected
    local["mistakes"] = int(local.get("mistakes", 0)) + shift.mistakes
    local["best"] = maxi(int(local.get("best", 0)), shift.score)
    local["streak"] = maxi(int(local.get("streak", 0)), shift.best_streak)
    local["seconds"] = int(local.get("seconds", 0)) + int(shift.elapsed)
    local["last_played"] = Time.get_datetime_string_from_system()
    if shift.outcome == Shift.Outcome.COMPLETE:
        local["completed"] = int(local.get("completed", 0)) + 1
    _save()
    if is_instance_valid(_accounts):
        _accounts.record_shift(shift.detected, shift.mistakes, shift.score, shift.best_streak, int(shift.elapsed))
    _audio.play_cue("file" if shift.outcome == Shift.Outcome.COMPLETE else "hangup")
    show_mode(Mode.RESULTS)


func to_menu() -> void:
    anomalies.reset()
    fieldwork.reset_shift_location()
    desk.clear_feedback()
    _pose(Vector3(-.9,.025,3.86), .27, -.06)
    show_mode(Mode.MENU)


func close_settings() -> void:
    show_mode(Mode.PAUSED if return_mode in [Mode.PRACTICE, Mode.SHIFT] else Mode.MENU)


func open_account() -> void:
    if is_instance_valid(_account_panel):
        show_mode(Mode.ACCOUNT)
        _account_panel.open()


func account_stats() -> Dictionary:
    return _accounts.progress.stats if is_instance_valid(_accounts) else {}


func _refresh_stats() -> void:
    if mode == Mode.STATS:
        desk.show_mode(mode)


func set_language(locale: String) -> void:
    Locale.select(locale)
    local["language"] = locale
    _save()
    anomalies.refresh_language()
    _architecture.refresh_language()
    Locale.refresh(get_tree())
    desk.show_mode(mode)
    if mode == Mode.ACCOUNT:
        _account_panel.refresh()


func set_volume(value: float) -> void:
    local["volume"] = value
    _audio.set_level(value, "Master")
    _save()


func set_sensitivity(value: float) -> void:
    local["sensitivity"] = value
    player.mouse_sensitivity = .0005 + value * .004
    _save()


func exit_game() -> void:
    anomalies.reset()
    if is_instance_valid(_accounts):
        _accounts.close_game()
    else:
        get_tree().quit()


func _save() -> void:
    save_error = not _store.write("office", local)
