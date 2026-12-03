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
const KETTLE := Vector3(-2.45, .573, 1.18)

var attendant: Staff
var tea_ready := false
var _boiling := false
var _desk_lamp: SpotLight3D
var _lamp_switch: MeshInstance3D
var _radio_dial: MeshInstance3D
var _radio_needle: Node3D
var _radio_turn: Tween
var _kettle_dial: MeshInstance3D
var _rank: Label3D
var _catalogue: Label3D
var _folders: Array[Node3D] = []


func build(stations: Node3D, lamp: SpotLight3D) -> void:
    name = "OfficeAmenities"
    _desk_lamp = lamp
    _make_switch(stations)
    _make_radio(stations)
    _make_tea(stations)
    _make_archive(stations)
    Detail.target(stations, "office_notices", Vector3(-2.018, 1.32, 4.25), Vector3(.125, 1.75, .55))
    _desk_dressing()


func build_after_hours(stations: Node3D) -> void:
    name = "AfterHoursAmenities"
    _make_radio(stations)
    _make_tea(stations)
    _radio_needle = Node3D.new()
    add_child(_radio_needle)
    _radio_needle.position = _radio_dial.position + Vector3(0,0,.015)
    _radio_needle.rotation.z = .82
    Detail.box(_radio_needle, Vector3(0,.010,0), Vector3(.004,.016,.004), Detail.finish(INK))


func _make_switch(stations: Node3D) -> void:
    var foot := Vector3(-3.49, .864, -2.43)
    Detail.box(self, foot, Vector3(.11, .025, .075), Detail.finish(WOOD))
    _lamp_switch = Detail.box(self, foot + Vector3(0, .026, 0), Vector3(.028, .028, .047), Detail.finish(BRASS))
    _lamp_switch.rotation.z = -.30
    Detail.target(stations, "desk_lamp", foot + Vector3(0, .054, 0), Vector3(.17, .13, .16))


func _make_radio(stations: Node3D) -> void:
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


func _make_archive(stations: Node3D) -> void:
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
    attendant.build(stations, Vector3(6.09, 0, -.125), Vector3(6.51, 0, -.125), "Talk to the archive attendant", false)
    Detail.box(self, Vector3(8.978, 1.49, 2.735), Vector3(.15, .27, .77), timber)
    Detail.box(self, Vector3(8.889, 1.49, 2.735), Vector3(.03, .218, .718), brass)
    _rank = Detail.sign(self, Vector3(8.867, 1.49, 2.735), "", INK, .00155, -PI / 2)
    Detail.target(stations, "rank_record", Vector3(8.829, 1.49, 2.735), Vector3(.13, .26, .72))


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
        _kettle_dial.material_override = Detail.finish(Color("#85a878")))
    return true


func kettle_prompt() -> String:
    return "Water is ready · Take the cup" if tea_ready else ("Kettle is warming" if _boiling else "Heat the kettle")


func use_tea() -> void:
    if tea_ready:
        tea_ready = false
        _kettle_dial.material_override = Detail.finish(INK)


func refresh(rank: String, files: int, sleeves: int) -> void:
    DisplayCopy.set_text(_rank, "SERVICE RECORD\n" + rank)
    DisplayCopy.set_text(_catalogue, DisplayCopy.display("FIELD COLLECTION   /   %d FILED · %d SLEEVED") % [files, sleeves])
    for index in _folders.size():
        _folders[index].visible = index < sleeves
