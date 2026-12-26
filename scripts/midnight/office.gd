extends Node3D

const Shift = preload("res://scripts/midnight/shift.gd")
const Records = preload("res://scripts/midnight/shift_records.gd")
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
const LandingLife = preload("res://scripts/midnight/landing_life.gd")
const Staff = preload("res://scripts/amenity_staff.gd")
const Production = preload("res://scripts/midnight/production_assets.gd")
const EXTRA_STAFF_RECORDINGS := {
    "I put the old ledgers by the shelves. They go back further than I do.": "arthur-ledgers",
    "Rain again. At least it's quiet enough to hear the pages turn.": "arthur-rain",
    "That's the extractor winding up. It settles in a moment.": "marsh-extractor",
    "Lift 04 has a separate feed. I'll finish my checks here.": "marsh-feed",
    "I used to wait inside. Out here you can hear the trains coming.": "passenger-inside",
    "That's the through service. Mine stops here a little later.": "passenger-through",
}
const PHONE_EXCHANGE := [
    ["Arthur Bell", "Night desk. Arthur Bell speaking. Did the station send its copy?", "phone-arthur"],
    ["Detective", "Their copy is here. I'll bring it back with the shift ledger.", "phone-detective"],
    ["Arthur Bell", "Put it on top of the morning papers. I'll be here until the rain lets up.", "phone-arthur-close"],
]
const STAFF_RECORDINGS := {
    "Back on rounds? I'll keep the desk lamp on.": "arthur-bell-en",
    "I check the contacts before I touch the cabinet.": "mr-marsh-en",
    "I'm waiting for the stopping service. It takes its time this late.": "station-passenger-en",
}
const START := Vector3(-.62, .025, 4.70)
const PRACTICE := Vector3(-1.36, .025, 2.82)

enum Mode { MENU, TUTORIAL, PRACTICE, SHIFT, PAUSED, RESULTS, STATS, SETTINGS, ACCOUNT, ARCHIVE }

@onready var player: DetectivePlayer = $Player
var mode := Mode.MENU
var return_mode := Mode.MENU
var shift: Shift
var briefing: Shift
var anomalies: Anomalies
var desk: DeskUI
var seed_value := 0
var level := 0
var target := ""
var amenity_target := ""
var staff_target: Staff
var landing_life: LandingLife
var _conversation: Staff
var _staff_voice: AudioStreamPlayer3D
var _phone_anchor: Node3D
var _phone_generation := 0
var _floor_activity: Dictionary[String, Dictionary]
var lift_target := false
var fieldwork: LiftFlow
var local: Dictionary
var records: Records
var last_awards: Array[String] = []
var daily_replay := false
var filing: Dictionary = {}
var daily_date_changed := false
var _archive_return := Mode.MENU
var _date_override := ""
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
var _practice_time := 0.0
var _practice_focus_distance := 0.0
var _cooldown := 0.0
var _clock := 0.0
var _last_seed := -1
var _briefing_seed := 0
var _seed_override: Variant = null
var _shift_sequence := 0
var _settings_timer: Timer
const AUDIO_SETTINGS := {"Master": "volume", "Rain": "volume_ambience",
    "Effects": "volume_effects", "Music": "volume_music"}


func _ready() -> void:
    var root := get_tree().root
    _warm_field_props_after_first_draw()
    get_tree().auto_accept_quit = false
    get_window().close_requested.connect(exit_game)
    _store = Storage.new(root.get_meta("midnight_save", "user://midnight-office"))
    local = _store.read("office")
    _settings_timer = Timer.new()
    _settings_timer.one_shot = true
    _settings_timer.wait_time = .40
    add_child(_settings_timer)
    _settings_timer.timeout.connect(_save)
    if bool(local.get("fullscreen", false)):
        _apply_display_mode(true)
    records = Records.new(local)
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
    for channel: String in AUDIO_SETTINGS:
        _audio.set_level(float(local.get(AUDIO_SETTINGS[channel], _audio.get_level(channel))), channel)
    _audio.add_window_ambience()
    player.mouse_sensitivity = float(local.get("sensitivity", .5)) * .004 + .0005
    player.process_physics_priority = -1
    player.footstep.connect(func() -> void: _audio.play_cue("footstep"))
    _dressing = Dressing.new()
    add_child(_dressing)
    _dressing.build(self, _audio)
    _dressing.amenities.refresh_shift_awards(records.earned)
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
        _accounts.build(root.get_meta("casework_account_directory", "user://casework-account"), false)
        _accounts.changed.connect(_refresh_stats)
        _accounts.restore(true)
    _pose(Vector3(-.9,.025,3.86), .27, -.06)
    show_mode(Mode.MENU)


func show_mode(next: Mode) -> void:
    if next == Mode.TUTORIAL and briefing == null:
        _prepare_briefing(true)
    mode = next
    _audio.set_title_music(mode == Mode.MENU)
    _audio.set_shift_score(mode == Mode.SHIFT, mode == Mode.RESULTS and shift != null and shift.outcome == Shift.Outcome.COMPLETE)
    player.perspective.close_up = mode in [Mode.TUTORIAL, Mode.RESULTS, Mode.ARCHIVE]
    player.perspective.aim_distance = _practice_focus_distance if mode == Mode.PRACTICE else player.perspective.AIM_DISTANCE
    _report = false
    _use_amenity = false
    amenity_target = ""
    staff_target = null
    _end_conversation()
    lift_target = false
    player.set_controls_enabled(mode in [Mode.PRACTICE, Mode.SHIFT])
    if is_instance_valid(_account_panel) and next != Mode.ACCOUNT:
        _account_panel.hide()
    desk.show_mode(mode)


func start() -> void:
    open_briefing()


func open_briefing(multi := true, kind := Shift.STANDARD) -> void:
    var requested := kind if multi else Shift.OFFICE
    daily_date_changed = false
    if briefing == null or briefing.contract != requested or (requested == Shift.DAILY and briefing.date != local_day()):
        _prepare_briefing(multi, kind)
    _face_handover()
    _dressing.use("shift_note")
    show_mode(Mode.TUTORIAL)
    fieldwork.prepare_first_stop(briefing.assignment)


func select_contract(kind: String) -> void:
    if mode == Mode.TUTORIAL and kind in Shift.CONTRACTS and briefing.contract != kind:
        daily_date_changed = false
        _prepare_briefing(true, kind)
        desk.show_mode(mode)


func local_day() -> String:
    return _date_override if not _date_override.is_empty() else Time.get_date_string_from_system()


func _face_handover() -> void:
    _pose(Vector3(1.50, .025, 1.19), 1.32, -.46)


func start_practice() -> void:
    fieldwork.reset_shift_location()
    anomalies.reset()
    var settled := anomalies.point("mug")
    _practice_time = 0.0
    anomalies.activate("mug_float", 0.0)
    var rise: Vector3 = anomalies.active["mug"].entry.offset
    var toward := settled + rise - (PRACTICE + Vector3.UP * player.eye_height)
    _practice_focus_distance = toward.length()
    _pose(PRACTICE, atan2(-toward.x, -toward.z), atan2(toward.y, Vector2(toward.x, toward.z).length()))
    show_mode(Mode.PRACTICE)


func start_office_shift() -> void:
    start_shift(false)


func replay() -> void:
    _prepare_briefing(shift.multi_location, shift.contract)
    start_shift(shift.multi_location)


func start_shift(multi := true) -> void:
    if briefing == null or briefing.multi_location != multi:
        _prepare_briefing(multi)
    if briefing.contract == Shift.DAILY and briefing.date != local_day():
        _prepare_briefing(true, Shift.DAILY)
        daily_date_changed = true
        show_mode(Mode.TUTORIAL)
        return
    fieldwork.reset_shift_location()
    _floor_activity.clear()
    anomalies.reset()
    _dressing.settle_handover()
    _pose(START, -.209, 0.0)
    local["briefed"] = true
    _save()
    _shift_sequence += 1
    level = 1 + int(local.get("completed", 0))
    shift = briefing
    briefing = null
    desk.practice_passed = false
    if shift.contract != Shift.DAILY:
        shift.date = local_day()
    last_awards.clear()
    daily_replay = false
    filing = {}
    _previous_order = _order()
    _last_seed = _briefing_seed
    seed_value = _briefing_seed
    _cooldown = 0.0
    target = ""
    desk.clear_feedback()
    show_mode(Mode.SHIFT)
    if _shift_sequence == 1:
        fieldwork.reveal_first_patrol()
    fieldwork.prepare_first_stop(shift.assignment)


func _prepare_briefing(multi: bool, kind := Shift.STANDARD) -> void:
    var day := local_day()
    var chosen := int(_seed_override) + _shift_sequence if _seed_override != null else int(randi())
    var catalogue := Anomalies.CATALOGUE.duplicate()
    if multi:
        catalogue.append_array(Field.CATALOGUE)
    var next_level := 1 + int(local.get("completed", 0))
    if kind == Shift.DAILY:
        _briefing_seed = Shift.daily_seed(day)
        briefing = Shift.new()
        briefing.begin(catalogue, _briefing_seed, 1, true, kind, day)
        return
    while true:
        briefing = Shift.new()
        briefing.begin(catalogue, chosen, next_level, multi, kind, day)
        if chosen != _last_seed and _previous_order != _order(briefing):
            break
        chosen += 1
    _briefing_seed = chosen


var _previous_order := PackedStringArray()


func _order(plan: Shift = null) -> PackedStringArray:
    var result := PackedStringArray()
    for event: Dictionary in (plan if plan else shift).schedule:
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
    target = anomalies.aimed_prop(player.perspective.view())
    var interaction: Area3D
    if mode == Mode.SHIFT:
        lift_target = shift.multi_location and fieldwork.lift_in_reach()
        interaction = Dressing.aim_interaction(player)
        staff_target = interaction.get_parent() as Staff if interaction else null
        amenity_target = ""
        if staff_target:
            if player.global_position.distance_squared_to(staff_target.global_position) > Staff.TALK_DISTANCE ** 2:
                staff_target = null
            elif not anomalies.active.has(target):
                target = ""
        elif interaction and current_stop() == Stops.HUB:
            amenity_target = str(interaction.get_meta("station_id", ""))
        if is_instance_valid(_conversation):
            if player.global_position.distance_squared_to(_conversation.global_position) > 10.6:
                _end_conversation()
        if is_instance_valid(_phone_anchor):
            if player.global_position.distance_squared_to(_phone_anchor.global_position) > 9.0:
                _end_conversation()
            else:
                staff_target = null
                amenity_target = "night_desk_phone"
    if _report and lift_target:
        fieldwork._show_lift()
    elif _report and _clock >= _cooldown:
        if staff_target and not anomalies.active.has(target):
            var prompt := Locale.display("Talk to %s") % Locale.display(staff_name())
            _feedback("F  " + prompt, false, true)
        elif target.is_empty() and not amenity_target.is_empty():
            _feedback("F  " + Locale.display(amenity_instruction()), false, true)
        else:
            if not target.is_empty() and (mode == Mode.PRACTICE or shift.outcome != Shift.Outcome.RETURN_TO_OFFICE):
                _cooldown = _clock + .45
            _report_target()
    elif _use_amenity:
        # The receiver is in hand until the exchange ends, even if the aim drifts.
        if is_instance_valid(_phone_anchor):
            _end_conversation()
            _audio.play_cue("hangup")
        elif staff_target:
            if is_instance_valid(_conversation) and _conversation != staff_target:
                _end_conversation()
            var context := landing_life.dialogue_context() if landing_life else ""
            var line := staff_target.dialogue(shift.detected, context)
            if not line.is_empty():
                _conversation = staff_target
                var voice_duration := _play_staff_voice(line)
                staff_target.hold_spoken_attention(maxf(
                    Locale.reading_time(Locale.display(line)), voice_duration + .30))
                desk.staff_feedback(staff_name(), line, voice_duration)
        elif amenity_target == "shift_archive":
            open_archive()
        elif amenity_target == "night_desk_phone":
            _start_phone_exchange(interaction)
        elif not amenity_target.is_empty():
            _feedback(_dressing.use(amenity_target), false, true)
            if player.perspective.shows_avatar():
                player.gesture("Inspect", interaction.global_position)
    _report = false
    _use_amenity = false
    if mode in [Mode.PRACTICE, Mode.SHIFT]:
        desk.update_hud()


func _warm_field_props_after_first_draw() -> void:
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
    Production.warm_field_props()


func staff_name() -> String:
    return ["Arthur Bell", "Mr. Marsh", "Waiting passenger"][staff_target.role]


func amenity_instruction() -> String:
    if amenity_target == "night_desk_phone" and is_instance_valid(_phone_anchor):
        return "Hang up"
    return _dressing.instruction(amenity_target)


func _end_conversation() -> void:
    if is_instance_valid(_conversation):
        _conversation.end_attention()
    _conversation = null
    _phone_anchor = null
    _phone_generation += 1
    _stop_staff_voice()
    desk.clear_staff()


func _play_staff_voice(line: String) -> float:
    _stop_staff_voice()
    if TranslationServer.get_locale() != "en":
        return 0.0
    var recording: String = EXTRA_STAFF_RECORDINGS.get(line, "")
    var clip := Production.asset(recording, "ogg") as AudioStream if not recording.is_empty() else null
    if not clip and STAFF_RECORDINGS.has(line):
        clip = load("res://assets/production_30/%s.ogg" % STAFF_RECORDINGS[line]) as AudioStream
    if not clip:
        return 0.0
    _staff_voice = _audio.world_voice(_conversation, Vector3.UP * 1.55, clip, 6.5, 2.0)
    _audio.level_world_voice(_staff_voice, -4.0, "Effects")
    _staff_voice.finished.connect(_stop_staff_voice, CONNECT_ONE_SHOT)
    _staff_voice.play()
    return clip.get_length()


func _start_phone_exchange(anchor: Node3D) -> void:
    _end_conversation()
    _phone_anchor = anchor
    var generation := _phone_generation
    _audio.play_cue("connect")
    for line: Array in PHONE_EXCHANGE:
        if generation != _phone_generation:
            return
        var duration := 0.0
        if TranslationServer.get_locale() == "en":
            var clip := Production.asset(line[2], "ogg") as AudioStream
            if clip:
                _staff_voice = _audio.world_voice(anchor, Vector3.ZERO, clip, 4.5, 2.6)
                _audio.level_world_voice(_staff_voice, -4.0, "Effects")
                _staff_voice.play()
                duration = clip.get_length()
        desk.staff_feedback(line[0], line[1], duration)
        await get_tree().create_timer(maxf(duration + .32, Locale.reading_time(Locale.display(line[1])))).timeout
        if generation != _phone_generation:
            return
        _stop_staff_voice()
    _audio.play_cue("hangup")
    _end_conversation()


func _stop_staff_voice() -> void:
    if is_instance_valid(_staff_voice):
        _staff_voice.stop()
        _staff_voice.queue_free()
        _staff_voice = null


func _unhandled_input(event: InputEvent) -> void:
    var key := event as InputEventKey
    if key == null or not key.pressed or key.echo:
        return
    if mode == Mode.SHIFT and fieldwork.busy:
        return
    if mode == Mode.SHIFT and fieldwork._menu.visible:
        if key.physical_keycode == KEY_ESCAPE or key.keycode == KEY_ESCAPE:
            fieldwork.escape()
            get_viewport().set_input_as_handled()
        return
    if key.physical_keycode == KEY_E or key.keycode == KEY_E:
        if mode in [Mode.SHIFT, Mode.PRACTICE]:
            _report = true
    if (key.physical_keycode == KEY_V or key.keycode == KEY_V) and mode in [Mode.SHIFT, Mode.PRACTICE]:
        player.perspective.toggle()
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
            Mode.ARCHIVE:
                close_archive()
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
            _face_handover()
            show_mode(Mode.TUTORIAL)
        else:
            _feedback("Aim at the floating mug and press E.", true)
        return
    if shift.outcome == Shift.Outcome.RETURN_TO_OFFICE:
        _feedback("Take Lift 04 back to the office to file the shift.", false, true)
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
        if player.perspective.shows_avatar():
            player.gesture("Inspect", anomalies.point(target))
        var points := (shift.report_scheduled(record.entry.id, current_stop()) if shift.multi_location
            else shift.report(shift.elapsed - record.since))
        if not shift.multi_location:
            shift.reported[record.entry.id] = true
        shift.filed_targets[target] = current_stop()
        desk.report_feedback(points, record.entry.name)
        anomalies.restore(target)
        _audio.play_cue("deduction")
    else:
        var duplicate: bool = shift.filed_targets.get(target) == current_stop()
        if duplicate and shift.contract == Shift.PRECISION:
            _feedback("Already filed. No strike added.", false, true)
            return
        var points := shift.report(-1)
        desk.report_feedback(points, "This anomaly was already filed." if duplicate else "Object is behaving normally.")
        _audio.play_cue("receiver")
    if shift.outcome in [Shift.Outcome.COMPLETE, Shift.Outcome.STRIKES, Shift.Outcome.TIME]:
        _finish()


func current_stop() -> String:
    return fieldwork.current_stop()


func shift_stop_label(stop: String) -> String:
    if shift.outcome == Shift.Outcome.RETURN_TO_OFFICE and stop == Stops.HUB:
        return Locale.display("File shift here")
    var remaining := shift.remaining_at(stop)
    if remaining > 0:
        return Locale.display("%d open") % remaining
    if shift.assignment.has(stop):
        return Locale.display("Cleared")
    return Locale.display("Filing desk" if stop == Stops.HUB else "Off assignment")


func shift_allows_travel(stop: String) -> bool:
    return (mode == Mode.SHIFT and shift.multi_location and (shift.outcome == Shift.Outcome.RUNNING
        or (shift.outcome == Shift.Outcome.RETURN_TO_OFFICE and stop == Stops.HUB)))


func _hold_for_travel() -> void:
    player.set_controls_enabled(false)
    _dressing.settle_handover()
    target = ""
    amenity_target = ""
    staff_target = null
    lift_target = false
    _report = false
    _use_amenity = false
    desk.clear_feedback()
    desk.set_travel_locked(true)
    _end_conversation()
    if not fieldwork.busy:
        return
    if landing_life:
        _floor_activity[current_stop()] = landing_life.suspend()
    else:
        _dressing.amenities.suspend_shift_archive()


func _landing_will_change() -> void:
    landing_life = null
    anomalies.release_landing()


func _landing_did_change(landing: Field.Landing, stop: String) -> void:
    shift.visit(stop)
    anomalies.prepare_landing(landing, stop)
    for id: String in shift.anomalies_at(stop):
        anomalies.activate(id, shift.released[id])
    anomalies.update(shift.elapsed)
    if landing:
        landing_life = LandingLife.new()
        landing_life.process_mode = Node.PROCESS_MODE_DISABLED
        landing.add_child(landing_life)
        landing_life.build(stop, landing, player, _audio, Dressing.TARGET_LAYER, _floor_activity.get(stop, {}))
        landing_life.station_announcement.connect(desk.station_announcement)


func _resume_exploration() -> void:
    if shift.outcome == Shift.Outcome.RETURN_TO_OFFICE and current_stop() == Stops.HUB:
        shift.outcome = Shift.Outcome.COMPLETE
        _finish()
        return
    player.set_controls_enabled(true)
    desk.set_travel_locked(false)


func _arrived_by_lift(announce := true) -> void:
    _resume_exploration()
    if mode == Mode.SHIFT:
        if landing_life:
            landing_life.process_mode = Node.PROCESS_MODE_INHERIT
            landing_life.resume_audio()
        if announce:
            desk.announce_arrival()


func _set_expedition_visibility(in_office: bool) -> void:
    for part: Node3D in _hub_parts:
        part.visible = in_office
        part.process_mode = Node.PROCESS_MODE_INHERIT if in_office else Node.PROCESS_MODE_DISABLED


func _feedback(message: String, mistake: bool, ambient := false) -> void:
    desk.feedback(Locale.display(message), mistake, ambient)


func _finish() -> void:
    if mode != Mode.SHIFT or shift.finalized or shift.outcome in [Shift.Outcome.RUNNING, Shift.Outcome.RETURN_TO_OFFICE]:
        return
    shift.finalized = true
    anomalies.reset()
    fieldwork.reset_shift_location()
    _face_handover()
    filing = records.record(shift)
    last_awards.assign(filing.awards)
    daily_replay = not filing.credited
    local["shift_archive"] = records.snapshot()
    _dressing.amenities.refresh_shift_awards(records.earned)
    if filing.credited:
        _credit_shift()
    _save()
    if filing.credited and is_instance_valid(_accounts) and (shift.contract != Shift.DAILY or not save_error):
        _accounts.record_shift(shift.detected, shift.mistakes, shift.score, shift.best_streak, int(shift.elapsed), shift.contract)
    _audio.play_cue("file" if shift.outcome == Shift.Outcome.COMPLETE else "hangup")
    show_mode(Mode.RESULTS)


func _credit_shift() -> void:
    local["shifts"] = int(local.get("shifts", 0)) + 1
    local["detected"] = int(local.get("detected", 0)) + shift.detected
    local["mistakes"] = int(local.get("mistakes", 0)) + shift.mistakes
    local["best"] = maxi(int(local.get("best", 0)), shift.score)
    local["streak"] = maxi(int(local.get("streak", 0)), shift.best_streak)
    local["seconds"] = int(local.get("seconds", 0)) + int(shift.elapsed)
    local["last_played"] = Time.get_datetime_string_from_system()
    if shift.outcome == Shift.Outcome.COMPLETE:
        local["completed"] = int(local.get("completed", 0)) + 1


func open_archive() -> void:
    if mode not in [Mode.MENU, Mode.SHIFT, Mode.RESULTS] or current_stop() != Stops.HUB:
        return
    _archive_return = mode
    if mode != Mode.SHIFT:
        _pose(Vector3(6.72, .025, 1.82), .10, -.20)
    desk.reset_archive()
    _audio.play_cue("paper")
    show_mode(Mode.ARCHIVE)


func close_archive() -> void:
    if _archive_return == Mode.MENU:
        to_menu()
    else:
        if _archive_return == Mode.RESULTS:
            _face_handover()
        show_mode(_archive_return)


func to_menu() -> void:
    anomalies.reset()
    fieldwork.reset_shift_location()
    briefing = null
    desk.clear_feedback()
    _pose(Vector3(-.9,.025,3.86), .27, -.06)
    show_mode(Mode.MENU)


func close_settings() -> void:
    if not _settings_timer.is_stopped():
        _save()
    show_mode(Mode.PAUSED if return_mode in [Mode.PRACTICE, Mode.SHIFT] else Mode.MENU)


func open_account() -> void:
    if not is_instance_valid(_accounts):
        return
    if not is_instance_valid(_account_panel):
        _account_panel = AccountPanel.new()
        desk.get_parent().add_child(_account_panel)
        _account_panel.build(_accounts, desk.theme, true)
        _account_panel.resume_requested.connect(show_mode.bind(Mode.SETTINGS))
        _account_panel.language_requested.connect(func(index: int) -> void: set_language("en" if index == 0 else "zh_CN"))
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
    set_audio_level(value, "Master")


func audio_level(channel: String) -> float:
    return _audio.get_level(channel)


func set_audio_level(value: float, channel: String) -> void:
    local[AUDIO_SETTINGS[channel]] = value
    _audio.set_level(value, channel)
    _settings_timer.start()


func set_sensitivity(value: float) -> void:
    local["sensitivity"] = value
    player.mouse_sensitivity = .0005 + value * .004
    _settings_timer.start()


func fullscreen_enabled() -> bool:
    return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


func _apply_display_mode(fullscreen: bool) -> void:
    if DisplayServer.get_name() != "headless":
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func set_fullscreen(fullscreen: bool) -> void:
    local["fullscreen"] = fullscreen
    _apply_display_mode(fullscreen)
    _save()


func reduced_motion() -> bool:
    return bool(local.get("reduced_motion", false))


func set_reduced_motion(enabled: bool) -> void:
    local["reduced_motion"] = enabled
    _save()


func exit_game() -> void:
    if not _settings_timer.is_stopped():
        _save()
    anomalies.reset()
    if is_instance_valid(_accounts):
        _accounts.close_game()
    else:
        get_tree().quit()


func _save() -> void:
    _settings_timer.stop()
    save_error = not _store.write("office", local)
