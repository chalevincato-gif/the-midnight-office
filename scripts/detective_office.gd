extends Node3D
class_name DetectiveOffice

const DisplayCopy = preload("res://ui/game_locale.gd")

const DEFAULT_CASE = preload("res://resources/cases/broken_display.tres")
const Motion = preload("res://scripts/office_station_motion.gd")
const OfficeAudio = preload("res://scripts/office_audio.gd")
const Widgets = preload("res://ui/investigation_widgets.gd")
const CaseHud = preload("res://ui/case_objective_hud.gd")
const Presence = preload("res://scripts/detective_presence.gd")
const Handset = preload("res://scripts/telephone_handset.gd")
const LiveMonitors = preload("res://scripts/office_live_monitors.gd")
const Reader = preload("res://ui/office_reader.gd")
const BOOK_SCENE := preload("res://scenes/game/ArchiveBook.tscn")
const Finishes = preload("res://scripts/cozy_office_finishes.gd")
const Expedition = preload("res://scripts/expedition/expedition_flow.gd")
const Profile = preload("res://scripts/casework/detective_profile.gd")
const OfficeProgress = preload("res://scripts/office_progress.gd")
const Architecture = preload("res://scripts/office_architecture.gd")
const Amenities = preload("res://scripts/office_amenities.gd")
const Locale = preload("res://ui/game_locale.gd")
const OfficeCasework = preload("res://ui/office_casework.gd")
const REACH := 2.15
const SEATS := {
    "desk_seat": [Vector3(-2.684, 1.285, -1.805), 1.71, -0.302],
    "cctv_seat": [Vector3(1.673, 1.274, -1.423), 0.0, -0.15],
    "lounge_seat": [Vector3(-3.56, 1.16, 1.98), -PI / 2.0, -0.07],
    "archive_seat": [Vector3(7.37, 1.246, 2.776), PI, -0.30],
}
const PROMPTS := {
    "main_desk": "Open case folder",
    "archive": "Open workshop files",
    "cctv": "Review surveillance",
    "telephone": "Lift receiver",
    "evidence_board": "Examine evidence wall",
    "passage_atlas": "Open the Passage Atlas",
    "desk_seat": "Sit at the desk",
    "cctv_seat": "Sit at the monitors",
    "lounge_seat": "Sit on the sofa",
    "archive_seat": "Sit at the reading table",
    "computer": "Use casework terminal",
    "desk_drawer": "Open desk drawer",
    "books": "Read reference books",
    "ledger": "Pick up Private Case Records",
    "old_files": "Open closed records",
    "workshop_plan": "Examine the workshop plan",
    "table_evidence": "Review filed evidence",
    "coffee": "Pick up coffee",
    "office_notices": "Read office notices",
    "field_archive": "Open the field collection",
    "rank_record": "Read the detective service record",
    "desk_lamp": "Switch the desk lamp",
    "office_radio": "Turn on the radio",
    "kettle": "Heat the kettle",
    "staff": "Talk to staff",
}

@export var case_definition: InvestigationCase = DEFAULT_CASE
@export var detective_xp_thresholds := PackedInt32Array(Profile.DEFAULT_THRESHOLDS)

@onready var player: DetectivePlayer = $Player
var camera: Camera3D
var prompt: Label
var reticle: Control
var station_panel: InvestigationPanel
var investigation: InvestigationSession
var profile: Profile
var active_station: String = ""
var current_target: Node3D
var fieldwork: Expedition

var _interaction_requested := false
var _dot: ColorRect
var _focus_amount := 0.0
var _focus_zoom: Tween
var _motion: Node3D
var _audio: Node
var _audio_save: Timer
var _settings: PanelContainer
var _world_fov := 75.0
var _case_hud: CaseHud
var _presence: Node3D
var _live: Node3D
var _reader: Control
var _seat := ""
var _seat_return: Transform3D
var _posture: Tween
var _drawer_open := false
var _recording_deck: PanelContainer
var _recording_controls: SurveillanceReview
var _archive_books: Dictionary[Area3D, ArchiveBook] = {}
var _reading_book: ArchiveBook
var _reading_hint: Label
var _reading_eye: Transform3D
var _returning_book := false
var _handset: TelephoneHandset
var _call_dock: PanelContainer
var _interview: InterviewView
var _cup_motion: Tween
var _cup_pending := false
var _perspective_notice: Label
var _perspective_fade: Tween
var _office_progress: OfficeProgress
var _amenities: Amenities
var _architecture: Architecture
var _casework: OfficeCasework
var _casework_source: Control
var _casework_focus: Control
const AccountSession = preload("res://scripts/backend/account_session.gd")
const AccountPanel = preload("res://ui/account_panel.gd")
const FieldRecords = preload("res://scripts/casework/field_collection.gd")
var _accounts: AccountSession
var _account_panel: AccountPanel


func _ready() -> void:
    if DisplayServer.get_name() != "headless":
        DisplayServer.window_set_title("DETECTIVE: CASEWORK")
    investigation = InvestigationSession.new(case_definition)
    fieldwork = Expedition.new()
    profile = Profile.new(get_tree().root.get_meta("casework_profile_path", Profile.SAVE_PATH))
    profile.restore(investigation, fieldwork.survey, fieldwork.station_case)
    Locale.select(profile.language)
    if DisplayServer.get_name() != "headless":
        DisplayServer.window_set_title(Locale.display("DETECTIVE: CASEWORK"))
    camera = player.camera
    _world_fov = camera.fov
    _build_station_objects()
    _presence = Presence.new()
    add_child(_presence)
    _presence.build(camera)
    _live = LiveMonitors.new()
    add_child(_live)
    _live.build(get_world_3d(), $CctvArt)
    _audio = OfficeAudio.new()
    add_child(_audio)
    for channel: String in profile.audio_levels:
        _audio.set_level(profile.audio_levels[channel], channel)
    _audio_save = Timer.new()
    _audio_save.one_shot = true
    _audio_save.timeout.connect(_save_profile)
    add_child(_audio_save)
    _audio.follow_listener(camera)
    player.footstep.connect(func() -> void: _audio.play_cue("footstep"))
    _handset = Handset.new()
    add_child(_handset)
    _handset.build(camera, _motion._moving["telephone"])
    _handset.lifted.connect(func() -> void: _audio.play_cue("receiver"))
    _handset.connected.connect(_connect_call)
    _handset.replaced.connect(func() -> void: _audio.play_cue("hangup"))
    _handset.released.connect(_finish_call)
    _build_ui()
    fieldwork.name = "ExpeditionFlow"
    add_child(fieldwork)
    fieldwork.build(self, player)
    _office_progress = OfficeProgress.new()
    add_child(_office_progress)
    _office_progress.build($OfficeLayout/Stations)
    _amenities = Amenities.new()
    add_child(_amenities)
    _amenities.build($OfficeLayout/Stations, $Lighting/DeskTaskLight)
    _refresh_office()
    var hub_layer := CanvasLayer.new()
    hub_layer.layer = 7
    add_child(hub_layer)
    _casework = OfficeCasework.new()
    _casework.name = "OfficeCasework"
    hub_layer.add_child(_casework)
    _casework.build(self, _motion.cork_texture)
    _casework.dismissed.connect(_close_casework)
    _casework.cue.connect(_audio.play_cue)
    investigation.progress_changed.connect(_save_profile)
    fieldwork.survey.changed.connect(_save_profile)
    fieldwork.station_case.progress_changed.connect(_save_profile)
    profile.passage_file.changed.connect(_save_profile)
    station_panel.lift_log_requested.connect(fieldwork.show_log)
    station_panel.cross_case_requested.connect(_open_casework.bind("board", station_panel))
    fieldwork.journal.career_requested.connect(_open_casework.bind("career", fieldwork.journal))
    _reader.ledger_requested.connect(fieldwork.show_log.bind(_reader))
    player.perspective.changed.connect(_announce_perspective)
    _update_status()
    if _account_enabled():
        _build_account()


func _save_profile() -> void:
    _audio_save.stop()
    profile.save(investigation, fieldwork.survey, fieldwork.station_case)
    _refresh_office()


func _refresh_office() -> void:
    _office_progress.refresh(profile, investigation, fieldwork.survey, fieldwork.station_case, detective_xp_thresholds)
    var xp := profile.xp(investigation, fieldwork.survey, fieldwork.station_case)
    var rank := profile.level(xp, detective_xp_thresholds)
    var collection := active_collection()
    _amenities.refresh(Profile.RANKS[rank - 1], collection.files().size(), collection.sleeves().size())


func _process(_delta: float) -> void:
    if _accounts:
        _accounts.tick(player.controls_enabled and not get_tree().paused and not _account_panel.visible)
    _update_close_up()
    if _handset.active:
        _presence.hold_handset(_handset.wrist)
    elif _reading_book:
        _presence.reading_pose(_reading_book.position.z - ArchiveBook.HELD_OPEN.z if _reading_book.turning else 0.0)
    elif _seat.is_empty():
        _presence.standing_pose()
    else:
        var pose: Array = SEATS[_seat]
        var console := Transform3D.IDENTITY
        if _seat == "cctv_seat" and (player.controls_enabled or _recording_deck.visible) and not player.changing_posture:
            console = Transform3D(Basis(Vector3.UP, pose[1]) * Basis(Vector3.RIGHT, pose[2]), pose[0])
        _presence.seated_pose(camera.global_position, pose[1], player.look_pitch, console)
    _live.set_active(_seat == "cctv_seat" and player.seated and not player.changing_posture and player.controls_enabled)
    _update_cup_grip()


func _update_close_up() -> void:
    player.perspective.close_up = player.seated or player.changing_posture or _handset.active \
        or _reading_book != null or _returning_book or _recording_deck.visible


func _physics_process(delta: float) -> void:
    if not player.controls_enabled or player.changing_posture:
        return
    current_target = _find_target()
    var target_feed := -1
    if current_target and current_target.get_meta("station_id") == "cctv":
        target_feed = int(current_target.get_meta("feed_index", 1))
    _live.select_monitor(target_feed)
    if _interaction_requested:
        _interaction_requested = false
        if current_target and not _cup_pending:
            var id: String = current_target.get_meta("station_id")
            _interact(id)
            return
    _focus_amount = move_toward(_focus_amount, float(current_target != null), delta * 12.0)
    _dot.scale = Vector2.ONE * lerpf(1.0, 2.2, _focus_amount)
    _dot.color = Color("#d7c7ac").lerp(Color("#ffc379"), _focus_amount)
    prompt.visible = current_target != null
    if current_target:
        var id: String = current_target.get_meta("station_id")
        var action: String = fieldwork.action(current_target as Area3D) if fieldwork.owns(id) else PROMPTS[id]
        match id:
            "office_radio":
                action = "Turn off the radio" if _audio.radio_on else action
            "desk_lamp":
                action = "Switch off the desk lamp" if $Lighting/DeskTaskLight.visible else "Switch on the desk lamp"
            "kettle":
                action = _amenities.kettle_prompt()
            "staff":
                action = current_target.get_meta("caption", action)
        if id == "cctv" and current_target.has_meta("feed_index"):
            action = DisplayCopy.display("Review case camera %02d") % (int(current_target.get_meta("feed_index")) + 1)
        if id == "books":
            action = Locale.display("Pick up ") + Locale.display("Workshop Maintenance" if current_target == $OfficeLayout/Stations/ReferenceBooks else "Private Investigation")
        if id == "desk_drawer" and _drawer_open:
            action = "Close desk drawer"
        if id == "coffee" and _presence.holding_cup:
            action = "Set down coffee"
        elif id == "coffee" and _amenities.tea_ready:
            action = "Pick up fresh tea"
        var prompt_key := "PROMPT_" + id.to_upper()
        if id in ["office_radio", "desk_lamp", "kettle", "staff", "coffee"]:
            prompt_key = ""
        var copy := _case_hud.action_for(id, action)
        DisplayCopy.set_text(prompt, "E  ·  " + Locale.display(Locale.message(prompt_key if copy == action else "", copy)))


func _input(event: InputEvent) -> void:
    if _account_panel and _account_panel.visible:
        return
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        for window: Window in get_tree().get_nodes_in_group("case_choice_popups"):
            if window.visible:
                return
        if _casework and _casework.visible:
            _close_casework()
            get_viewport().set_input_as_handled()
            return
        if fieldwork and fieldwork.escape():
            get_viewport().set_input_as_handled()
            return
    if event is InputEventKey and event.pressed and not event.echo \
            and (event.physical_keycode == KEY_V or event.keycode == KEY_V):
        _update_close_up()
        player.perspective.toggle()
        get_viewport().set_input_as_handled()
        return
    if _handset and _handset.active and event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE:
            _hang_up()
        elif not _interview.handle_key(event.keycode):
            return
        get_viewport().set_input_as_handled()
        return
    if _reading_book and event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_ESCAPE:
                _reading_book.put_back()
            KEY_A, KEY_LEFT:
                _reading_book.flip(-1)
            KEY_D, KEY_RIGHT:
                _reading_book.flip(1)
            _:
                return
        get_viewport().set_input_as_handled()
        return
    if _recording_deck and _recording_deck.visible and event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE:
            # Let the list close before returning to the live cameras.
            var focused := get_viewport().gui_get_focus_owner()
            if focused is OptionButton and focused.get_popup().visible:
                return
            _close_recording_deck()
            get_viewport().set_input_as_handled()
            return
        if _recording_controls.handle_key(event.keycode):
            get_viewport().set_input_as_handled()
            return
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        if station_panel.visible:
            _close_station()
        elif _reader.visible:
            _close_reader()
        elif not _seat.is_empty():
            _stand()
        elif player.controls_enabled:
            _pause_exploration()
        else:
            _resume_exploration()
        get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_E or event.keycode == KEY_E):
        _interaction_requested = player.controls_enabled and not player.changing_posture
    elif event is InputEventKey and event.pressed and event.keycode == KEY_Q and player.controls_enabled and _presence.holding_cup:
        _return_cup()
    elif event is InputEventKey and event.pressed and not event.echo and _seat == "cctv_seat" and player.controls_enabled and not player.changing_posture:
        if event.keycode in [KEY_1, KEY_2, KEY_3]:
            _open_recording_deck(event.keycode - KEY_1)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        if _settings.visible:
            _resume_exploration()
        elif player.controls_enabled and _presence.holding_cup and not _cup_pending:
            _presence.sip()
            if player.perspective.shows_avatar():
                _sip_in_third_person()


func _find_target() -> Node3D:
    var view := player.perspective.view()
    var view_origin := view.global_position
    var eyes := camera.global_position
    var backward := view.global_basis.z
    var end := view_origin - backward * (REACH + view_origin.distance_to(eyes))
    var space := get_world_3d().direct_space_state
    var query := PhysicsRayQueryParameters3D.create(view_origin, end, 3, [player.get_rid()])
    query.collide_with_areas = true
    query.collide_with_bodies = true
    query.hit_from_inside = true
    var hit := space.intersect_ray(query)
    var collider: Node = hit.get("collider")
    if collider is Area3D and collider.get_meta("interactable", false):
        if not _seat.is_empty() and SEATS.has(collider.get_meta("station_id")):
            return null
        if view != camera:
            var point: Vector3 = hit.position - backward * .035
            if eyes.distance_squared_to(point) > REACH * REACH:
                return null
            query.from = eyes
            query.to = point
            if space.intersect_ray(query).get("collider") != collider:
                return null
        return collider
    return null


func _build_station_objects() -> void:
    _motion = Motion.new()
    add_child(_motion)
    _motion.build($OfficeArt, $DeskArt, $ArchiveArt)
    for old_name: String in ["Surveillance console", "Review chair"]:
        var old_art := $OfficeArt.find_child(old_name, true, false) as Node3D
        old_art.hide()
    var finishes := Finishes.new()
    add_child(finishes)
    finishes.build($OfficeArt, $IntegrationArt, [$DeskArt, $CctvArt, $ArchiveArt])
    _architecture = Architecture.new()
    $OfficeArt.add_child(_architecture)
    _architecture.build($OfficeArt)
    _build_archive_books()
    _fit_target($OfficeLayout/Stations/MainDesk, Motion.LATCH_CENTER + Vector3(0.0, 0.08, 0.0), Vector3(0.44, 0.22, 0.39))
    for id: String in ["archive", "old_files"]:
        var target: Area3D = $OfficeLayout/Stations/Archive if id == "archive" else $OfficeLayout/Stations/ClosedRecords
        var pivot: Node3D = _motion._moving[id]
        _fit_target(target, pivot.global_position + Vector3(-0.12, 0.06, 0), Vector3(0.24, 0.30, 0.35))
    _fit_target($OfficeLayout/Stations/Telephone, Motion.HANDSET_CENTER + Vector3(0.10, 0.0, 0.0), Vector3(0.35, 0.24, 0.42))


func _fit_target(area: Area3D, center: Vector3, dimensions: Vector3) -> void:
    area.position = center
    var shape := BoxShape3D.new()
    shape.size = dimensions
    (area.get_node("TargetShape") as CollisionShape3D).shape = shape


func _build_archive_books() -> void:
    var ledger_pose := Basis(Vector3.UP, PI + .12) * Basis(Vector3.RIGHT, -PI / 2.0)
    _book_at($OfficeLayout/Stations/PastLedger, "ledger", 6, Vector3(7.31, .827, 3.79), ledger_pose)
    _book_at($OfficeLayout/Stations/ReferenceBooks, "maintenance", 4, Vector3(5.93, 1.392, 4.840), Basis(Vector3.UP, PI - .10))
    _book_at($OfficeLayout/Stations/FootageReference, "investigation", 4, Vector3(6.207, 1.392, 4.851), Basis(Vector3.UP, PI + .08))


func _book_at(target: Area3D, id: String, leaves: int, center: Vector3, pose: Basis) -> void:
    var book := BOOK_SCENE.instantiate() as ArchiveBook
    $ArchiveArt.add_child(book)
    book.global_transform = Transform3D(pose, center - pose * Vector3(.125, 0, 0))
    book.configure(id, leaves)
    book.page_sound.connect(func() -> void: _audio.play_cue("paper"))
    book.returned.connect(_end_book)
    _archive_books[target] = book


func _read_book(book: ArchiveBook) -> void:
    _reading_book = book
    _reading_eye = camera.transform
    var focused := _reading_eye
    focused.origin += focused.basis * Vector3(0, -.043, -.09)
    create_tween().set_trans(Tween.TRANS_SINE).tween_property(camera, "transform", focused, .44)
    _lens(52.0)
    player.set_controls_enabled(false)
    reticle.hide()
    prompt.hide()
    _case_hud.hide()
    _reading_hint.show()
    _audio.play_cue("paper")
    book.pick_up(camera)


func _end_book() -> void:
    _reading_book = null
    _returning_book = true
    _reading_hint.hide()
    _presence.release_book()
    _lens(_world_fov)
    var restore := create_tween().set_trans(Tween.TRANS_SINE)
    restore.tween_property(camera, "transform", _reading_eye, .28)
    restore.tween_callback(func() -> void:
        _returning_book = false
        _resume_exploration())


func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    reticle = Control.new()
    reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(reticle)
    reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _dot = ColorRect.new()
    _dot.position = Vector2(-1, -1)
    _dot.size = Vector2(2, 2)
    _dot.pivot_offset = Vector2.ONE
    _dot.color = Color("#d7c7ac")
    _dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    reticle.add_child(_dot)
    prompt = Label.new()
    prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(prompt)
    prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    prompt.offset_left = -165
    prompt.offset_right = 165
    prompt.offset_top = 21
    prompt.offset_bottom = 53
    prompt.add_theme_font_size_override("font_size", 16)
    prompt.add_theme_color_override("font_color", Color("#f5dfb9"))
    prompt.add_theme_color_override("font_outline_color", Color("#1a1510"))
    prompt.add_theme_constant_override("outline_size", 6)
    prompt.hide()
    _case_hud = CaseHud.new()
    _case_hud.name = "CaseObjective"
    layer.add_child(_case_hud)
    _case_hud.build(investigation)

    station_panel = InvestigationPanel.new()
    station_panel.name = "InvestigationPanel"
    layer.add_child(station_panel)
    station_panel.build(investigation, _motion.cork_texture)
    station_panel.dismissed.connect(_close_station)
    station_panel.cue.connect(_audio.play_cue)
    station_panel.document_gesture.connect(_pose_document)
    station_panel.monitor_selected.connect(_live.select_monitor)
    _build_recording_deck(layer)
    _build_call_ui(layer)
    _reader = Reader.new()
    layer.add_child(_reader)
    _reader.build(investigation, station_panel.theme)
    _reader.dismissed.connect(_close_reader)
    _reading_hint = Label.new()
    DisplayCopy.set_text(_reading_hint, "A / ←   Previous       D / →   Next       Esc   Put back")
    _reading_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _reading_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _reading_hint.add_theme_font_size_override("font_size", 15)
    _reading_hint.add_theme_color_override("font_color", Color("#ead7b1"))
    _reading_hint.add_theme_color_override("font_outline_color", Color("#211610"))
    _reading_hint.add_theme_constant_override("outline_size", 6)
    layer.add_child(_reading_hint)
    _reading_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    _reading_hint.offset_top = -36
    _reading_hint.offset_bottom = -10
    _reading_hint.hide()
    _build_settings(layer)
    _perspective_notice = Label.new()
    _perspective_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _perspective_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _perspective_notice.add_theme_font_size_override("font_size", 15)
    _perspective_notice.add_theme_color_override("font_color", Color("#efc887"))
    _perspective_notice.add_theme_color_override("font_outline_color", Color("#1a1510"))
    _perspective_notice.add_theme_constant_override("outline_size", 6)
    layer.add_child(_perspective_notice)
    _perspective_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    _perspective_notice.offset_left = -245
    _perspective_notice.offset_right = -20
    _perspective_notice.offset_top = 16
    _perspective_notice.offset_bottom = 62
    _perspective_notice.hide()


func _announce_perspective() -> void:
    if _perspective_fade and _perspective_fade.is_valid():
        _perspective_fade.kill()
    var third := player.perspective.third_person
    DisplayCopy.set_text(_perspective_notice, "THIRD PERSON" if third else "FIRST PERSON")
    if third and player.perspective.close_up:
        _perspective_notice.text += "\nAfter this close-up"
    _perspective_notice.modulate.a = 0.0
    _perspective_notice.show()
    _perspective_fade = create_tween().set_trans(Tween.TRANS_SINE)
    _perspective_fade.tween_property(_perspective_notice, "modulate:a", 1.0, .16)
    _perspective_fade.tween_interval(1.0)
    _perspective_fade.tween_property(_perspective_notice, "modulate:a", 0.0, .35)
    _perspective_fade.tween_callback(_perspective_notice.hide)


func _build_call_ui(layer: CanvasLayer) -> void:
    var bottom := VBoxContainer.new()
    bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(bottom)
    bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    bottom.offset_left = 108
    bottom.offset_right = -108
    bottom.offset_top = -185
    bottom.offset_bottom = -13
    bottom.alignment = BoxContainer.ALIGNMENT_END
    _call_dock = Widgets.mount(bottom, "#231c16ed", "#735740", 9)
    _call_dock.name = "TelephoneCall"
    _call_dock.theme = station_panel.theme
    _interview = InterviewView.new()
    _call_dock.add_child(_interview)
    _interview.build(investigation, _audio.play_vale)
    _interview.hangup_requested.connect(_hang_up)
    _interview.cue.connect(_audio.play_cue)
    _call_dock.hide()


func _start_call() -> void:
    active_station = "telephone"
    player.set_controls_enabled(false)
    reticle.hide()
    prompt.hide()
    _case_hud.hide()
    _interview.dialing()
    _call_dock.show()
    _lens(_world_fov - 4.0)
    _handset.pick_up()


func _connect_call() -> void:
    _audio.phone(true)
    _interview.answer_call()


func _hang_up() -> void:
    if not _call_dock.visible:
        return
    _call_dock.hide()
    _interview.stop_call()
    _audio.phone(false)
    _handset.hang_up()


func _finish_call() -> void:
    active_station = ""
    current_target = null
    _presence.release_handset()
    _lens(_world_fov)
    _resume_exploration()


func _build_recording_deck(layer: CanvasLayer) -> void:
    _recording_deck = Widgets.mount(layer, "#1a2425f5", "#597173", 10)
    _recording_deck.name = "RecordingDeck"
    _recording_deck.theme = station_panel.theme
    _recording_deck.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    _recording_deck.offset_left = 22
    _recording_deck.offset_right = -22
    _recording_deck.offset_top = -173
    _recording_deck.offset_bottom = -12
    _recording_deck.hide()
    _recording_controls = SurveillanceReview.new()
    _recording_deck.add_child(_recording_controls)
    _recording_controls.build(investigation, true)
    _recording_controls.recording_ready = _live.has_recording_image
    _recording_controls.cue.connect(_audio.play_cue)
    _recording_controls.feed_selected.connect(_live.select_monitor)
    _recording_controls.transport_changed.connect(func(cursor: float, speed: float, playing: bool, seek: bool) -> void:
        _live.show_recordings(case_definition, cursor, speed, playing, seek))
    _recording_controls.return_requested.connect(_close_recording_deck)
    _recording_controls.reference_requested.connect(func(index: int) -> void:
        _close_recording_deck()
        _open_station("cctv", index))


func _open_recording_deck(index: int) -> void:
    player.set_controls_enabled(false)
    reticle.hide()
    prompt.hide()
    _case_hud.hide()
    _live.open_recordings()
    _recording_deck.show()
    _recording_controls.begin_review(index)
    _audio.play_cue("cctv")


func _close_recording_deck() -> void:
    _recording_controls.stop_review()
    _recording_deck.hide()
    _live.close_recordings()
    _resume_exploration()
    _live.set_active(_seat == "cctv_seat" and player.seated and not player.changing_posture)


func _build_settings(layer: CanvasLayer) -> void:
    _settings = PanelContainer.new()
    _settings.theme = station_panel.theme
    _settings.position = Vector2(21, 49)
    _settings.custom_minimum_size.x = 235
    _settings.add_theme_stylebox_override("panel", Widgets.surface("#2d241c", "#78593e", 1, 12))
    layer.add_child(_settings)
    var controls := Widgets.column(_settings, 7)
    var heading := Widgets.text(controls, "Office settings", 21)
    Widgets.typeface(heading)
    Locale.bind(heading, "text", "SETTINGS_TITLE", "Office settings")
    for channel: String in Profile.AUDIO_CHANNELS:
        var row := Widgets.row(controls, 10)
        var english := "Ambience" if channel == "Rain" else channel
        var title := Widgets.text(row, english, 15)
        Locale.bind(title, "text", "SETTINGS_" + channel.to_upper(), english)
        title.custom_minimum_size.x = 73
        title.size_flags_horizontal = Control.SIZE_FILL
        var slider := HSlider.new()
        slider.name = "Volume" + channel
        slider.max_value = 1.0
        slider.step = 0.01
        slider.value = _audio.get_level(channel)
        slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        slider.value_changed.connect(_change_audio.bind(channel))
        row.add_child(slider)
    var language := Widgets.column(controls, 5)
    var label := Widgets.text(language, "Language", 15)
    Locale.bind(label, "text", "SETTINGS_LANGUAGE", "Language")
    var choice := OptionButton.new()
    choice.name = "OfficeLanguage"
    choice.fit_to_longest_item = false
    choice.custom_minimum_size.y = 33
    choice.add_item("English")
    choice.add_item("简体中文")
    choice.add_theme_font_override("font", Locale.chinese_font())
    choice.get_popup().add_theme_font_override("font", Locale.chinese_font())
    choice.set_item_disabled(1, not Locale.supports_chinese())
    choice.select(1 if TranslationServer.get_locale() == "zh_CN" else 0)
    choice.item_selected.connect(_set_language)
    language.add_child(choice)
    choice.get_popup().add_to_group("case_choice_popups")
    Widgets.button(controls, "Controls & credits", _open_help, "ControlsCredits")
    if _account_enabled():
        Widgets.button(controls, "Detective account", _open_account, "OpenAccount")
    var resume := Widgets.button(controls, "Resume  ·  Esc", _resume_exploration)
    Locale.bind(resume, "text", "SETTINGS_RESUME", "Resume  ·  Esc")
    _settings.hide()


func _set_language(index: int) -> void:
    profile.language = "zh_CN" if index == 1 else "en"
    Locale.select(profile.language)
    Locale.refresh(get_tree())
    (_settings.find_child("OfficeLanguage", true, false) as OptionButton).select(index)
    if _account_panel:
        _account_panel.refresh()
    _case_hud.refresh_language()
    station_panel._refresh_progress()
    for book: ArchiveBook in _archive_books.values():
        book.refresh_language()
    _architecture.refresh_language()
    _office_progress._chart.queue_redraw()
    _office_progress._sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
    if DisplayServer.get_name() != "headless":
        DisplayServer.window_set_title(Locale.display("DETECTIVE: CASEWORK"))
    _update_status()
    _save_profile()


func _change_audio(value: float, channel: String) -> void:
    _audio.set_level(value, channel)
    profile.audio_levels[channel] = value
    _audio_save.start(.28)


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        if is_instance_valid(_audio_save) and not _audio_save.is_stopped():
            _save_profile()
        if is_instance_valid(_accounts):
            _accounts.close_game()


func _account_enabled() -> bool:
    var root := get_tree().root
    return root.get_meta("casework_account_test", false) or not root.has_meta("casework_profile_path")


func _build_account() -> void:
    _accounts = AccountSession.new()
    add_child(_accounts)
    _accounts.build(get_tree().root.get_meta("casework_account_directory", "user://casework-account"))
    var layer := CanvasLayer.new()
    layer.layer = 16
    add_child(layer)
    _account_panel = AccountPanel.new()
    layer.add_child(_account_panel)
    _account_panel.build(_accounts, station_panel.theme)
    _account_panel.resume_requested.connect(_resume_exploration)
    _account_panel.language_requested.connect(_set_language)
    _accounts.changed.connect(_refresh_office)
    _accounts.session_expired.connect(_open_expired_account)
    _reader.letter_state = _accounts.progress.has_letter
    _reader.letter_action = _file_letter
    _open_account()
    _account_panel.restore()


func _open_account() -> void:
    _hold_for_travel()
    _settings.hide()
    _account_panel.open()


func _open_expired_account() -> void:
    _open_account()
    _account_panel.report_expiration()


func _file_letter(id: String) -> bool:
    if not _accounts.signed_in():
        return false
    if _accounts.progress.record_letter(id):
        _audio.play_cue("file")
        return true
    return false


func active_collection() -> FieldRecords:
    if _accounts and _accounts.signed_in():
        return _accounts.progress.collection
    return profile.field_collection


func keep_field_copy(id: String, location: String) -> bool:
    if _accounts and _accounts.signed_in():
        return _accounts.progress.record_item(id, location)
    if not profile.field_collection.file_record(id, location):
        return false
    _save_profile()
    return true


func _open_help() -> void:
    _settings.hide()
    var credits := Locale.display("CASEWORK · Version 1.0.0\nBuilt with Godot. Selected environment assets from Poly Haven and Kenney. See the included asset credits for licence details.")
    credits = credits.replace("1.0.0", str(ProjectSettings.get_setting("application/config/version")))
    var pages: Array[Dictionary] = [
        {"title": "Controls", "copy": "WASD move · Shift run · Mouse look\nE interact · V change perspective · Esc back/settings"},
        {"title": "Credits", "copy": credits},
    ]
    _reader.open_records("Controls & credits", pages)

func _open_station(station_id: String, feed: int = 0) -> void:
    if not InvestigationPanel.TITLES.has(station_id) or station_panel.visible:
        return
    active_station = station_id
    _presence.reach()
    if station_id in ["main_desk", "archive"] and current_target:
        player.gesture("Inspect", current_target.global_position)
    reticle.hide()
    prompt.hide()
    _case_hud.hide()
    player.set_controls_enabled(false)
    _motion.pose(station_id, true)
    match station_id:
        "cctv":
            _audio.play_cue("cctv")
        "archive":
            _audio.play_cue("drawer")
        "main_desk":
            _case_hud.read_briefing()
            _audio.play_cue("paper")
        "evidence_board":
            _audio.play_cue("pin")
    _lens(_world_fov - 5.0)
    station_panel.open_station(station_id, feed)


func _close_station() -> void:
    _motion.pose(active_station, false)
    match active_station:
        "cctv":
            _live.select_monitor(-1)
        "archive":
            _audio.play_cue("drawer")
        "main_desk":
            _audio.play_cue("paper")
    station_panel.close_station()
    current_target = null
    active_station = ""
    _lens(_world_fov)
    _resume_exploration()


func _open_casework(page: String, source: Control = null) -> void:
    if fieldwork.busy or not fieldwork.zone.is_empty() or _casework.visible:
        return
    _casework_source = source
    _casework_focus = get_viewport().gui_get_focus_owner()
    if source:
        source.hide()
    else:
        active_station = "passage_atlas"
        _reach_for_target()
        _hold_for_travel()
        _lens(_world_fov - 5.0)
    if source != fieldwork.journal:
        _audio.set_ledger_open(true)
    _casework.open(page)


func _close_casework() -> void:
    _casework.hide()
    if _casework_source != fieldwork.journal:
        _audio.set_ledger_open(false)
    if is_instance_valid(_casework_source):
        _casework_source.show()
        if is_instance_valid(_casework_focus):
            _casework_focus.grab_focus()
    else:
        active_station = ""
        _lens(_world_fov)
        _resume_exploration()
    _casework_source = null
    _casework_focus = null


func _lens(target: float) -> void:
    if _focus_zoom and _focus_zoom.is_valid():
        _focus_zoom.kill()
    _focus_zoom = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    _focus_zoom.tween_property(camera, "fov", target, 0.21)


func _pause_exploration() -> void:
    _interaction_requested = false
    player.set_controls_enabled(false)
    reticle.hide()
    prompt.hide()
    _case_hud.hide()
    fieldwork.hide_field_notes()
    _settings.show()


func _resume_exploration() -> void:
    _settings.hide()
    reticle.show()
    player.set_controls_enabled(true)
    _case_hud.visible = fieldwork == null or fieldwork.zone.is_empty()
    if fieldwork:
        fieldwork.update_field_notes()
    _update_status()


func _hold_for_travel() -> void:
    _interaction_requested = false
    current_target = null
    player.set_controls_enabled(false)
    reticle.hide()
    prompt.hide()
    _case_hud.hide()
    if fieldwork:
        fieldwork.hide_field_notes()


func _set_expedition_visibility(in_office: bool) -> void:
    for room_part: String in ["OfficeArt", "DeskArt", "CctvArt", "ArchiveArt", "IntegrationArt", "Lighting"]:
        (get_node(room_part) as Node3D).visible = in_office
    _motion.visible = in_office
    _office_progress.visible = in_office
    _amenities.visible = in_office
    fieldwork.hub_lift.visible = in_office


func _update_status() -> void:
    var controls := PackedStringArray()
    if _seat == "cctv_seat":
        controls.append("1–3 Case cameras")
    if not _seat.is_empty():
        controls.append("Esc to stand")
    if _presence.holding_cup:
        controls.append("Click to sip · Q at coffee table")
    var survey_guidance := fieldwork != null and fieldwork.zone.is_empty() and controls.is_empty()
    if survey_guidance:
        controls.append(fieldwork.hub_hint())
    _case_hud.set_context("   /   ".join(controls), survey_guidance)


func _interact(id: String) -> void:
    if fieldwork.owns(id):
        fieldwork.use(current_target as Area3D)
        return
    if SEATS.has(id):
        if _seat.is_empty():
            _sit(id)
        return
    match id:
        "passage_atlas", "rank_record":
            _open_casework("atlas" if id == "passage_atlas" else "career")
        "desk_lamp":
            _reach_for_target()
            _amenities.toggle_lamp()
            _audio.play_cue("receiver")
        "office_radio":
            _reach_for_target()
            _amenities.set_radio(_audio.toggle_radio())
            _audio.play_cue("receiver")
        "kettle":
            if _amenities.boil(_audio):
                _reach_for_target()
        "office_notices", "field_archive", "staff":
            _open_office_records(id)
        "telephone":
            _start_call()
        "books", "ledger":
            player.gesture("Pickup", current_target.global_position)
            _read_book(_archive_books[current_target as Area3D])
        "computer", "old_files", "workshop_plan", "table_evidence":
            _reach_for_target()
            _motion.pose(id, true)
            var cue := "cctv" if id == "computer" else ("drawer" if id == "old_files" else "paper")
            _audio.play_cue(cue)
            player.set_controls_enabled(false)
            reticle.hide()
            prompt.hide()
            _case_hud.hide()
            _reader.open(id, str(current_target.get_meta("display_name", "")))
        "desk_drawer":
            _drawer_open = not _drawer_open
            _reach_for_target()
            _motion.pose(id, _drawer_open)
            _audio.play_cue("drawer")
        "coffee":
            if _presence.holding_cup:
                _return_cup()
            elif not _animate_cup_contact(true):
                _take_cup()
        "cctv":
            var index := int(current_target.get_meta("feed_index", 1))
            if _seat == "cctv_seat":
                _open_recording_deck(index)
            else:
                _open_station(id, index)
        _:
            _open_station(id)


func _reach_for_target() -> void:
    _presence.reach()
    if current_target:
        player.gesture("Inspect", current_target.global_position)


func _pose_document(clip: String) -> void:
    if current_target:
        player.gesture(clip, current_target.global_position)


func _take_cup() -> void:
    var world_hand := player.perspective.shows_avatar()
    var grip: Node3D = player.right_hand if world_hand else _presence.hand
    if _motion.carry_cup(grip, world_hand):
        _amenities.use_tea()
        _presence.grip_cup(true)
        _audio.play_cue("receiver")
        _update_status()


func _animate_cup_contact(taking: bool) -> bool:
    var offset := Motion.COFFEE - player.global_position
    var distance := Vector2(offset.x, offset.z).length()
    if player.seated or not player.perspective.shows_avatar() or not player.is_on_floor() or distance > .83:
        return false
    _cup_pending = true
    var extra := .12 if player.hand_reach.active and player.hand_reach.local_target else 0.0
    player.gesture("Pickup" if taking else "PutDown", Motion.COFFEE, .68 + extra)
    var motion := _begin_cup_pose(Motion.COFFEE, 1.20)
    motion.tween_property(player.hand_reach, "influence", 1.0, .56)
    motion.tween_interval(.09)
    motion.tween_callback(func() -> void:
        if taking:
            _take_cup()
        else:
            _put_cup()
        _cup_pending = false)
    motion.tween_property(player.hand_reach, "influence", 0.0, .42)
    motion.tween_callback(func() -> void: player.hand_reach.active = false)
    return true


func _sip_in_third_person() -> void:
    var motion := _begin_cup_pose(Vector3(-.16, 1.49, .28), 0.0, true)
    motion.tween_property(player.hand_reach, "influence", 1.0, .32)
    motion.tween_interval(.20)
    motion.tween_property(player.hand_reach, "influence", 0.0, .31)
    motion.tween_callback(func() -> void: player.hand_reach.active = false)


func _begin_cup_pose(target: Vector3, lean: float, local_target: bool = false) -> Tween:
    if _cup_motion and _cup_motion.is_valid():
        _cup_motion.kill()
    var pose := player.hand_reach
    _cup_motion = create_tween().set_trans(Tween.TRANS_SINE)
    var set_target := func() -> void:
        pose.target = target
        pose.local_target = local_target
        pose.lean = lean
        pose.active = true
    if pose.active and pose.local_target != local_target and pose.influence > 0.0:
        _cup_motion.tween_property(pose, "influence", 0.0, .12)
        _cup_motion.tween_callback(set_target)
    else:
        set_target.call()
    return _cup_motion


func _update_cup_grip() -> void:
    if not _presence.holding_cup:
        return
    var cup: Node3D = _motion._moving["coffee"]
    var using_avatar := player.perspective.shows_avatar()
    var grip: Node3D = player.right_hand if using_avatar else _presence.hand
    if cup.get_parent() != grip:
        _motion.carry_cup(grip, using_avatar)
    if using_avatar:
        cup.global_basis = Basis.IDENTITY


func _close_reader() -> void:
    if _reader.is_reading("old_files"):
        _motion.pose("old_files", false)
        _audio.play_cue("drawer")
    _reader.hide()
    for member: Node in get_tree().get_nodes_in_group("office_staff"):
        member.pause(false)
    _resume_exploration()


func _open_office_records(id: String) -> void:
    var role: String = current_target.get_meta("staff_role", "")
    _hold_for_travel()
    _audio.play_cue("paper")
    var entries: Array[Dictionary] = []
    var title := ""
    match id:
        "office_notices":
            title = Locale.message("NOTICE_TITLE", "Office notices")
            entries = [
                {"title": Locale.message("NOTICE_LATE_SHIFT", "Late shift"), "copy": Locale.message("NOTICE_SHIFT_BODY",
                    "Return the keys to the brass hook. The reading lamp can stay on until the last file is put away.")},
                {"title": Locale.message("NOTICE_FIELD_COPIES", "Field copies"), "copy": Locale.message("NOTICE_COPIES_BODY",
                    "Keep a copy of interesting notices when you revisit a landing. At the archive counter you can read and sleeve the copies you bring back.")},
            ]
        "field_archive":
            title = Locale.message("COLLECTION_TITLE", "Field collection")
            entries = _archive_entries()
        "staff":
            var attendant := role == "attendant"
            title = "Arthur Bell · Archive attendant" if attendant else "Mr. Marsh · Maintenance porter"
            entries = _staff_dialogue(attendant)
            for member: Node in get_tree().get_nodes_in_group("office_staff"):
                member.pause(true)
    _reader.open_records(title, entries)


func _archive_entries() -> Array[Dictionary]:
    var entries: Array[Dictionary] = [{
        "title": Locale.message("COLLECTION_REGISTER", "Collection register"),
        "copy_provider": _collection_summary,
    }]
    for id: String in active_collection().files():
        var source: Array = Profile.FieldCollection.RECORDS[id]
        var entry := {"title": source[1], "copy": source[2]}
        if not active_collection().is_sleeved(id):
            entry.merge({"action": _sleeve_record.bind(id), "action_text": Locale.message("COLLECTION_SLEEVE", "Sleeve this copy"),
                "done_text": Locale.message("COLLECTION_SLEEVED", "Filed in a sleeve")})
        else:
            entry.copy += "\n\n" + Locale.message("COLLECTION_SLEEVED", "Filed in a sleeve")
        entries.append(entry)
    if investigation.has_evidence("latch_photo"):
        entries.append({"title": "Client contact print", "copy": "The original CASE 001 enclosure.",
            "image": "res://assets/textures/broken_display/client_latch.png"})
    if not fieldwork.station_case.archived_result.is_empty():
        entries.append({"title": "Marrow Fen · Platform", "copy": "Trackside under the canopy.",
            "image": "res://assets/textures/passage_atlas/marrow_fen_platform.jpg"})
        entries.append({"title": "Marrow Fen · Signal room", "copy": "The night register was kept at this desk.",
            "image": "res://assets/textures/passage_atlas/marrow_fen_signal.jpg"})
    return entries


func _collection_summary() -> String:
    return Locale.message("COLLECTION_COUNT", "%d of %d field copies filed · %d sleeved") % [
        active_collection().files().size(), Profile.FieldCollection.RECORDS.size(), active_collection().sleeves().size()]


func _sleeve_record(id: String) -> bool:
    var recorded := _accounts.progress.sleeve(id) if _accounts and _accounts.signed_in() else profile.field_collection.sleeve(id)
    if not recorded:
        return false
    _audio.play_cue("file")
    _save_profile()
    return true


func _staff_dialogue(attendant: bool) -> Array[Dictionary]:
    if not attendant:
        return [{"title": "The return relay", "copy": "Marsh: The contact holds now. I’ve put the spare fuses back in their tin. If you’re returning to the office, use the lift before you start looking for another staircase."},
            {"title": "The stores inventory", "copy": "Marsh: I count the parts twice. The stock card and the hardware ought to agree, even when nothing else does."}]
    var passage := "Bell: The Atlas brackets are solid. Bring back a survey note if the lift gives you anywhere to put it."
    if not fieldwork.station_case.archived_result.is_empty():
        passage = "Bell: A station label in the building files. I’ve left the railway prints beside your field copies."
    elif profile.discovered.has("platform_0"):
        passage = "Bell: Marrow Fen was never on the building’s directory. I’ve set aside an envelope for whatever prints come back."
    elif profile.discovered.has("yellow"):
        passage = "Bell: The return bell sounds the same from every stop. That’s the part I can’t get used to."
    var work := "Bell: I leave the reading lamp on late. Leave original photographs in their envelopes, if you would."
    if not investigation.archived_result.is_empty():
        work = "Bell: The accepted workshop report has its own folder. I put the latch photograph with it so the next reader can see what you saw."
    return [{"title": "At the archive counter", "copy": work}, {"title": "Lift 04", "copy": passage}]


func _return_cup() -> void:
    if _cup_pending:
        return
    if Vector2(camera.global_position.x, camera.global_position.z).distance_to(Vector2(Motion.COFFEE.x, Motion.COFFEE.z)) > 1.9:
        _case_hud.set_context("Bring the cup back to the coffee table.")
        return
    if not _animate_cup_contact(false):
        _put_cup()


func _put_cup() -> void:
    _motion.set_cup_down()
    _presence.grip_cup(false)
    _audio.play_cue("receiver")
    _update_status()


func _sit(id: String) -> void:
    _seat = id
    _seat_return = camera.transform
    var pose: Array = SEATS[id]
    var facing := Basis(Vector3.UP, pose[1]) * Basis(Vector3.RIGHT, pose[2])
    player.seated = true
    player.seat_yaw_limit = 0.78 if id == "cctv_seat" else 1.18
    player.seat_pitch_range = Vector2(-0.61, 0.27) if id == "cctv_seat" else Vector2(-1.35, 1.35)
    _move_camera(player.global_transform.affine_inverse() * Transform3D(facing, pose[0]))
    _update_status()


func _stand() -> void:
    _seat = ""
    _presence.reset_legs()
    _move_camera(_seat_return)
    _update_status()


func _move_camera(destination: Transform3D) -> void:
    if _posture and _posture.is_valid():
        _posture.kill()
    player.changing_posture = true
    prompt.hide()
    _posture = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _posture.tween_property(camera, "transform", destination, 0.36)
    _posture.tween_callback(func() -> void:
        player.look_pitch = camera.rotation.x
        player.seat_yaw = camera.rotation.y
        player.seated = not _seat.is_empty()
        player.changing_posture = false
        if _seat == "cctv_seat" and not case_definition.recording_at("display", 0.0).is_empty():
            _open_recording_deck(0)
            _recording_controls.handle_key(KEY_SPACE))


