extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")

const Detail = preload("res://scripts/world_detail.gd")
const Staff = preload("res://scripts/amenity_staff.gd")
const Collection = preload("res://scripts/casework/field_collection.gd")
const PAPER := Color("#decb9f")
const BRASS := Color("#a38351")
const WOOD := Color("#604031")
const OLIVE := Color("#40564a")
const INK := Color("#3a3128")
const RADIO := Vector3(-2.075, .925, -2.974)
const Production = preload("res://scripts/midnight/production_assets.gd")
const KETTLE := Vector3(-2.45, .573, 1.18)

var attendant: Staff
var tea_ready := false
var _boiling := false
var _desk_lamp: Light3D
var _lamp_switch: MeshInstance3D
var _radio_dial: MeshInstance3D
var _radio_needle: Node3D
var _radio_turn: Tween
var _kettle_dial: MeshInstance3D
var _tea_liquid: MeshInstance3D
var _rank: Label3D
var _catalogue: Label3D
var _folders: Array[Node3D] = []
var _ledger_leaf: MeshInstance3D
var _paper_sound: AudioStreamPlayer3D
var _archive_step: AudioStreamPlayer3D
var _archive_audio: Node
var _archive_motion: Tween
var _watch_plaque: Node3D
var _circuit_photo: Node3D


func build(stations: Node3D, lamp: SpotLight3D) -> void:
    name = "OfficeAmenities"
    _desk_lamp = lamp
    _make_switch(stations)
    _make_radio(stations)
    _make_tea(stations)
    _make_archive(stations)
    Detail.target(stations, "office_notices", Vector3(-2.018, 1.32, 4.25), Vector3(.125, 1.75, .55))
    _desk_dressing()


func build_after_hours(stations: Node3D, lamp: Light3D) -> void:
    name = "AfterHoursAmenities"
    _desk_lamp = lamp
    _make_switch(stations, Vector3(.89, .818, .65))
    _make_radio(stations, true)
    _make_tea(stations)
    _make_teacup()
    _radio_needle = Node3D.new()
    add_child(_radio_needle)
    _radio_needle.position = _radio_dial.position + Vector3(0,0,.015)
    _radio_needle.rotation.z = .82
    Detail.box(_radio_needle, Vector3(0,.010,0), Vector3(.004,.016,.004), Detail.finish(INK))


func build_shift_archive(stations: Node3D, player: Node3D, audio: Node, target_layer: int) -> void:
    _make_archive(stations, player, target_layer)
    _archive_audio = audio
    _paper_sound = audio.world_voice(self, Vector3(6.80, 1.21, .27),
        preload("res://assets/audio/paper.wav"), 4.6, 1.6)
    _archive_step = audio.world_voice(attendant, Vector3.UP * .12, preload("res://assets/audio/footstep.wav"), 5.0, 1.45)
    attendant.foot_planted.connect(func() -> void:
        audio.level_world_voice(_archive_step, -19.0, "Effects")
        _archive_step.pitch_scale = randf_range(.94, 1.04)
        _archive_step.play())
    DisplayCopy.set_text(_catalogue, "ARCHIVE  /  NIGHT DESK")
    attendant.activity_started.connect(_shift_archive_activity)
    _make_shift_ledger(stations, target_layer)


func _make_shift_ledger(stations: Node3D, target_layer: int) -> void:
    var at := Vector3(6.40, 1.177, .33)
    Detail.box(self, at, Vector3(.29, .052, .21), Detail.finish(Color("#503629")))
    Detail.box(self, at + Vector3(0, .007, .103), Vector3(.247, .031, .008), Detail.finish(PAPER))
    Detail.box(self, at + Vector3(0, .028, .009), Vector3(.163, .004, .039), Detail.finish(BRASS))
    var title := Detail.sign(self, at + Vector3(0, .031, .008), "SHIFT LEDGER", INK, .00052)
    title.rotation.x = -PI / 2
    for end: float in [-.099, .099]:
        Detail.box(self, at + Vector3(-.118, .027, end), Vector3(.043, .007, .015), Detail.finish(BRASS))
        Detail.box(self, at + Vector3(.125, .027, end), Vector3(.031, .007, .015), Detail.finish(BRASS))
    for row: float in [-.003, .005, .014]:
        Detail.box(self, at + Vector3(-.010, row, .108), Vector3(.231, .001, .003), Detail.finish(Color("#ac9167")))
    Detail.box(self, at + Vector3(.072, .021, .112),
        Vector3(.015, .005, .032), Detail.finish(Color("#795042"))).rotation.y = -.13
    var target := Detail.target(stations, "shift_archive", at + Vector3(0, .03, .02), Vector3(.33, .12, .25))
    target.collision_layer = target_layer

    _watch_plaque = Node3D.new()
    add_child(_watch_plaque)
    _watch_plaque.position = Vector3(7.35, 1.58, -.444)
    Detail.box(_watch_plaque, Vector3.ZERO, Vector3(.37, .115, .024), Detail.finish(WOOD))
    Detail.box(_watch_plaque, Vector3(0, 0, .013), Vector3(.337, .082, .006), Detail.finish(BRASS))
    Detail.sign(_watch_plaque, Vector3(0, 0, .018), "First Watch", INK, .00108)

    _circuit_photo = Node3D.new()
    add_child(_circuit_photo)
    _circuit_photo.position = Vector3(7.35, 1.91, -.45)
    Detail.box(_circuit_photo, Vector3.ZERO, Vector3(.54, .39, .026), Detail.finish(WOOD))
    Detail.box(_circuit_photo, Vector3(0, 0, .017), Vector3(.496, .348, .008), Detail.finish(PAPER))
    var photo := MeshInstance3D.new()
    var print_mesh := QuadMesh.new()
    print_mesh.size = Vector2(.447, .279)
    photo.mesh = print_mesh
    photo.position.z = .024
    var finish := Detail.finish(Color("#ddc7a3"))
    finish.albedo_texture = preload("res://assets/textures/passage_atlas/marrow_fen_platform.jpg")
    photo.material_override = finish
    _circuit_photo.add_child(photo)


func refresh_shift_awards(earned: Dictionary) -> void:
    _watch_plaque.visible = earned.has("first_watch")
    _circuit_photo.visible = earned.has("full_circuit")


func suspend_shift_archive() -> void:
    if _archive_motion and _archive_motion.is_valid():
        _archive_motion.kill()
        _ledger_leaf.rotation.z = 0.0
        _folders[1].position.z = .21
    _paper_sound.stop()
    _archive_step.stop()


func _make_switch(stations: Node3D, foot := Vector3(-3.49, .864, -2.43)) -> void:
    Detail.box(self, foot, Vector3(.11, .025, .075), Detail.finish(WOOD))
    _lamp_switch = Detail.box(self, foot + Vector3(0, .026, 0), Vector3(.028, .028, .047), Detail.finish(BRASS))
    _lamp_switch.rotation.z = -.30
    Detail.target(stations, "desk_lamp", foot + Vector3(0, .054, 0), Vector3(.17, .13, .16))


func _make_radio(stations: Node3D, after_hours := false) -> void:
    var cabinet := Production.prop(self, "office-radio", RADIO - Vector3.UP * .105) if after_hours else null
    if not cabinet:
        Detail.box(self, RADIO, Vector3(.30, .21, .20), Detail.finish(WOOD))
        Detail.box(self, RADIO + Vector3(0, 0, .106), Vector3(.264, .169, .015), Detail.finish(Color("#886a4a")))
        for y: float in [-.038, -.019, 0, .019, .038]:
            Detail.box(self, RADIO + Vector3(-.054, y, .118), Vector3(.108, .007, .009), Detail.finish(INK))
        Detail.box(self, RADIO + Vector3(.071, .044, .119), Vector3(.078, .035, .011), Detail.finish(PAPER))
    _radio_dial = Detail.cylinder(self, RADIO + Vector3(.075, -.041, .124), .023, .025, Detail.finish(BRASS))
    _radio_dial.rotation.x = PI / 2
    Detail.target(stations, "office_radio", RADIO + Vector3(0, 0, .107), Vector3(.30, .21, .19))


func _make_tea(stations: Node3D) -> void:
    var enamel := Detail.finish(Color("#52655b"))
    var steel := Detail.finish(Color("#4d4a42"))
    Detail.box(self, KETTLE - Vector3(0, .073, 0), Vector3(.22, .027, .19), Detail.finish(WOOD))
    Detail.cylinder(self, KETTLE, .085, .142, enamel)
    Detail.cylinder(self, KETTLE + Vector3(0,.079,0), .071, .019, steel)
    Detail.cylinder(self, KETTLE + Vector3(0,.095,0), .024, .018, Detail.finish(BRASS))
    var spout := Detail.cylinder(self, KETTLE + Vector3(-.093, .028, .003), .022, .113, enamel)
    spout.rotation.z = 1.04
    Detail.box(self, KETTLE + Vector3(.096, .043, 0), Vector3(.068, .025, .028), steel)
    Detail.box(self, KETTLE + Vector3(.127, .004, 0), Vector3(.025, .080, .028), steel)
    _kettle_dial = Detail.box(self, KETTLE + Vector3(.069, -.043, .055), Vector3(.020, .012, .015), Detail.finish(INK))
    Detail.target(stations, "kettle", KETTLE, Vector3(.27, .23, .23))


func _make_teacup() -> void:
    var cup := Vector3(-2.09, .494, 1.15)
    var china := Detail.finish(Color("#e8d6ad"))
    Detail.cylinder(self, cup, .063, .008, china)
    var ceramic := TorusMesh.new()
    ceramic.inner_radius = .033
    ceramic.outer_radius = .040
    ceramic.rings = 16
    ceramic.ring_segments = 8
    Detail.cylinder(self, cup + Vector3.UP * .019, .038, .030, china)
    Detail._mesh(self, cup + Vector3.UP * .038, ceramic, china)
    _tea_liquid = Detail.cylinder(self, cup + Vector3.UP * .036, .033, .003,
        Detail.finish(Color("#87472b")))
    _tea_liquid.hide()


func _make_archive(stations: Node3D, player: Node3D = null, target_layer := 2) -> void:
    var timber := StandardMaterial3D.new()
    timber.albedo_texture = preload("res://assets/models/office_integration_wooden_table_02_diff_1k.jpg")
    timber.albedo_color = Color("#caaa91")
    timber.roughness = .72
    var brass := Detail.finish(BRASS)
    var stock := Detail.finish(PAPER)
    var base := StaticBody3D.new()
    base.name = "SortingCounter"
    add_child(base)
    Detail.box(base, Vector3(6.39, .548, .267), Vector3(1.66, 1.096, .342), timber)
    Detail.box(base, Vector3(6.39, 1.12, .268), Vector3(1.74, .056, .415), timber)
    Detail.box(base, Vector3(6.39, .814, .45), Vector3(1.62, .039, .025), brass)
    for x: float in [5.99, 6.78]:
        Detail.box(base, Vector3(x, .426, .445), Vector3(.71, .58, .022), Detail.finish(WOOD))
        Detail.box(base, Vector3(x, .426, .458), Vector3(.61, .47, .014), timber)
    Detail.collider(base, Vector3(6.39, .572, .268), Vector3(1.74, 1.144, .415))
    Detail.box(base, Vector3(6.80, 1.17, .272), Vector3(.39, .047, .233), Detail.finish(OLIVE))
    Detail.box(base, Vector3(6.80, 1.199, .272), Vector3(.25, .009, .158), stock)
    Detail.cylinder(base, Vector3(7.07, 1.195, .22), .047, .091, Detail.finish(OLIVE))
    Detail.box(base, Vector3(7.061, 1.251, .22), Vector3(.008, .105, .009), brass).rotation.z = -.21
    _catalogue = Detail.sign(base, Vector3(6.39, .936, .465), "", PAPER, .00162)
    if player == null:
        Detail.target(stations, "field_archive", Vector3(6.80, 1.214, .325), Vector3(.41, .16, .25))
    for index in 3:
        var sleeve := Node3D.new()
        sleeve.position = Vector3(5.76 + index * .128, 1.20, .21)
        base.add_child(sleeve)
        Detail.box(sleeve, Vector3.ZERO, Vector3(.11,.089,.22), Detail.finish([OLIVE, PAPER, Color("#79483c")][index]))
        Detail.box(sleeve, Vector3(0,.006,.113), Vector3(.079,.029,.008), stock)
        _folders.append(sleeve)
    attendant = Staff.new()
    add_child(attendant)
    if player:
        _ledger_leaf = Detail.box(base, Vector3(6.861, 1.206, .272), Vector3(.119, .003, .141), stock)
        Detail.box(base, Vector3(6.622, 1.176, .458), Vector3(.240, .040, .018), brass)
        Detail.sign(base, Vector3(6.622, 1.177, .469), "Arthur Bell", INK, .00110)
        attendant.configure(Staff.Role.ATTENDANT, [
            Staff.station(Vector3(5.97, 0, -.18), .08, "sorting", 12.0, "Inspect"),
            Staff.station(Vector3(6.76, 0, -.18), .02, "ledger", 11.0, "Inspect"),
            Staff.station(Vector3(7.06, 0, -.18), PI, "shelves", 7.5),
            Staff.station(Vector3(6.76, 0, -.18), .08, "resting", 15.0),
        ], player, target_layer)
        return
    attendant.build(stations, Vector3(6.09, 0, -.125), Vector3(6.51, 0, -.125), "Talk to the archive attendant", false)
    Detail.box(self, Vector3(8.978, 1.49, 2.735), Vector3(.15, .27, .77), timber)
    Detail.box(self, Vector3(8.889, 1.49, 2.735), Vector3(.03, .218, .718), brass)
    _rank = Detail.sign(self, Vector3(8.867, 1.49, 2.735), "", INK, .00155, -PI / 2)
    Detail.target(stations, "rank_record", Vector3(8.829, 1.49, 2.735), Vector3(.13, .26, .72))


func _shift_archive_activity(activity: String) -> void:
    if activity != "ledger" and activity != "sorting":
        return
    _paper_sound.position = Vector3(6.80 if activity == "ledger" else 5.94, 1.21, .27)
    _archive_motion = create_tween().set_trans(Tween.TRANS_SINE)
    _archive_motion.tween_interval(.95)
    _archive_motion.tween_callback(func() -> void:
        _archive_audio.level_world_voice(_paper_sound, -13.0, "Effects")
        _paper_sound.play())
    if activity == "ledger":
        _archive_motion.tween_property(_ledger_leaf, "rotation:z", .44, .30)
        _archive_motion.tween_property(_ledger_leaf, "rotation:z", 0.0, .38)
    else:
        _archive_motion.tween_property(_folders[1], "position:z", .24, .32)
        _archive_motion.tween_property(_folders[1], "position:z", .21, .42)


func _desk_dressing() -> void:
    var book := Detail.finish(OLIVE)
    var stock := Detail.finish(PAPER)
    Detail.box(self, Vector3(-3.547, .873, -1.53), Vector3(.145,.031,.157), Detail.finish(WOOD))
    Detail.box(self, Vector3(-3.547, .893, -1.53), Vector3(.117,.013,.125), Detail.finish(Color("#473a35")))
    Detail.box(self, Vector3(-3.70, .871, -1.92), Vector3(.13,.036,.191), book)
    Detail.box(self, Vector3(-3.70, .890, -1.92), Vector3(.113,.008,.169), stock)


func toggle_lamp() -> void:
    _desk_lamp.visible = not _desk_lamp.visible
    _lamp_switch.rotation.z = -.30 if _desk_lamp.visible else .30


func desk_lamp_on() -> bool:
    return _desk_lamp.visible


func set_radio(playing: bool) -> void:
    if _radio_needle:
        if _radio_turn:
            _radio_turn.kill()
        _radio_turn = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _radio_turn.tween_property(_radio_needle, "rotation:z", -.62 if playing else .82, .23)
    else:
        _radio_dial.rotation.y = .7 if playing else 0.0
    _radio_dial.material_override = Detail.finish(Color("#e2ab6d") if playing else BRASS)


func kettle_warming() -> bool:
    return _boiling


func boil(audio: Node) -> bool:
    if _boiling or tea_ready:
        return false
    _boiling = true
    _kettle_dial.material_override = Detail.finish(Color("#b66d38"))
    audio.heat_kettle()
    var timer := create_tween()
    timer.tween_interval(2.8)
    timer.tween_callback(func() -> void:
        tea_ready = true
        _boiling = false
        _kettle_dial.material_override = Detail.finish(Color("#85a878"))
        if _tea_liquid:
            _tea_liquid.show())
    return true


func kettle_prompt() -> String:
    return "Water is ready · Take the cup" if tea_ready else ("Kettle is warming" if _boiling else "Heat the kettle")


func use_tea() -> void:
    if tea_ready:
        tea_ready = false
        _kettle_dial.material_override = Detail.finish(INK)
        if _tea_liquid:
            _tea_liquid.hide()


func refresh(rank: String, files: int, sleeves: int) -> void:
    DisplayCopy.set_text(_rank, "SERVICE RECORD\n" + rank)
    DisplayCopy.set_text(_catalogue, DisplayCopy.display("FIELD COLLECTION   /   %d FILED · %d SLEEVED") % [files, sleeves])
    for index in _folders.size():
        _folders[index].visible = index < sleeves
