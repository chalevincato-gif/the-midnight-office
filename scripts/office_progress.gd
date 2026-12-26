extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")

const Atlas = preload("res://ui/passage_atlas.gd")
const Destinations = preload("res://scripts/expedition/destinations.gd")
const Profile = preload("res://scripts/casework/detective_profile.gd")
const Survey = preload("res://scripts/expedition/survey_records.gd")
const ATLAS_CENTER := Vector3(.42, 2.47, -3.165)
const ATLAS_SIZE := Vector2(.89, .64)

var _chart: Atlas
var _sheet: SubViewport
var _last_chart: Array = []
var _case_dressing: Array[Node3D] = []
var _rank_dressing: Dictionary[int, Node3D] = {}


func build(stations: Node3D) -> void:
    name = "OfficeProgress"
    var frame := _material("#3e2920")
    var brass := _material("#a9864e")
    var ivory := _material("#e8cfa7")
    var cloth := _material("#40574b")
    var leather := _material("#704339")
    _box(self, ATLAS_CENTER, Vector3(ATLAS_SIZE.x + .05, ATLAS_SIZE.y + .05, .043), frame)
    _box(self, ATLAS_CENTER + Vector3(0, 0, .023), Vector3(ATLAS_SIZE.x + .015, ATLAS_SIZE.y + .015, .006), brass)
    _sheet = SubViewport.new()
    _sheet.size = Vector2i(528, 380)
    _sheet.disable_3d = true
    _sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(_sheet)
    _chart = Atlas.new()
    _sheet.add_child(_chart)
    _chart.size = Vector2(_sheet.size)
    var print := _material("#ffffff")
    print.albedo_texture = _sheet.get_texture()
    print.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _print(self, ATLAS_CENTER + Vector3(0, 0, .028), ATLAS_SIZE, print)
    for x: float in [-1.0, 1.0]:
        for y: float in [-1.0, 1.0]:
            var corner := (ATLAS_SIZE * .5 - Vector2(.011, .011)) * Vector2(x, y)
            _box(self, ATLAS_CENTER + Vector3(corner.x, corner.y, .035), Vector3(.023, .023, .013), brass)
    var target := Area3D.new()
    target.name = "PassageAtlas"
    target.position = ATLAS_CENTER + Vector3(0, 0, .045)
    target.collision_layer = 2
    target.collision_mask = 0
    target.monitoring = false
    target.monitorable = false
    target.set_meta("station_id", "passage_atlas")
    target.set_meta("interactable", true)
    var collision := CollisionShape3D.new()
    var bounds := BoxShape3D.new()
    bounds.size = Vector3(ATLAS_SIZE.x, ATLAS_SIZE.y, .072)
    collision.shape = bounds
    target.add_child(collision)
    stations.add_child(target)

    var closed := _group("ClosedDisplay")
    _photo(closed, Vector3(-2.018, 1.266, -3.125), Vector2(.28, .18), ivory,
        "res://assets/textures/broken_display/client_latch.png")
    _box(closed, Vector3(7.93, .817, 3.77), Vector3(.29, .034, .21), leather)
    _box(closed, Vector3(7.93, .838, 3.77), Vector3(.25, .01, .17), ivory)
    var archive_label := _label(closed, Vector3(7.93, .846, 3.77), "CASE 001", .00155)
    archive_label.rotation_degrees.x = -90
    _case_dressing.append(closed)
    var survey := _group("FiledSurvey")
    _note(survey, Vector3(-1.66, 1.27, -3.12), Vector2(.30, .185), ivory, "LIFT 04\nFIELD SURVEY\nReturn tested")
    _case_dressing.append(survey)
    var station := _group("FiledDeparture")
    _photo(station, Vector3(-1.29, 1.269, -3.12), Vector2(.28, .17), ivory,
        "res://assets/textures/passage_atlas/marrow_fen_platform.jpg")
    _photo(station, Vector3(-.97, 1.249, -3.12), Vector2(.28, .17), ivory,
        "res://assets/textures/passage_atlas/marrow_fen_signal.jpg")
    _note(station, Vector3(-.53, 1.272, -3.12), Vector2(.40, .19), ivory, "MARROW FEN · P0\n17 NOV 1956\n02:17  /  TRANSFER")
    _case_dressing.append(station)

    var references := _group("DeskReferences")
    _box(references, Vector3(-1.53, .844, -2.975), Vector3(.27, .052, .19), leather)
    _box(references, Vector3(-1.53, .879, -2.98), Vector3(.24, .027, .17), cloth)
    _box(references, Vector3(-1.53, .847, -2.878), Vector3(.225, .029, .008), ivory)
    _rank_dressing[2] = references
    var kit := _group("SurveyKit")
    _note(kit, Vector3(.47, 1.365, -3.148), Vector2(.69, .13), ivory, "FIELD SURVEY KIT  ·  LIFT 04")
    _box(kit, Vector3(.47, 1.278, -3.12), Vector3(.76, .044, .16), frame)
    _box(kit, Vector3(.27, 1.307, -3.08), Vector3(.27, .013, .046), brass)
    _box(kit, Vector3(.68, 1.320, -3.097), Vector3(.147, .041, .090), cloth)
    _rank_dressing[3] = kit
    var binders := _group("FieldBinders")
    for n in 3:
        var center := Vector3(7.97 + .061 * n, .903, 4.025)
        _box(binders, center, Vector3(.053, .198, .16), [cloth, leather, frame][n])
        _box(binders, center - Vector3(0, -.026, .082), Vector3(.034, .035, .004), ivory)
    _rank_dressing[5] = binders


func refresh(profile: Profile, case_one: InvestigationSession, survey: Survey,
        case_three: InvestigationSession, thresholds: PackedInt32Array) -> void:
    var closed := profile.completed_cases(case_one, survey, case_three)
    var rank := profile.level(profile.xp(case_one, survey, case_three), thresholds)
    for index in _case_dressing.size():
        _case_dressing[index].visible = closed.has("CASE %03d" % (index + 1))
    for level: int in _rank_dressing:
        _rank_dressing[level].visible = rank >= level
    var routes := Destinations.atlas_routes(profile.discovered, survey, closed)
    var chart := [profile.discovered.duplicate(), routes, rank >= 4]
    if chart != _last_chart:
        _last_chart = chart
        _chart.chart(profile.discovered, routes, Destinations.HUB, rank >= 4, false)
        _sheet.render_target_update_mode = SubViewport.UPDATE_ONCE


func _group(id: String) -> Node3D:
    var group := Node3D.new()
    group.name = id
    add_child(group)
    return group


func _material(color: String) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(color)
    material.roughness = .88
    return material


func _box(parent: Node3D, center: Vector3, dimensions: Vector3, material: StandardMaterial3D) -> void:
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    _mesh(parent, center, mesh, material)


func _print(parent: Node3D, center: Vector3, dimensions: Vector2, material: StandardMaterial3D) -> void:
    var mesh := QuadMesh.new()
    mesh.size = dimensions
    _mesh(parent, center, mesh, material)


func _mesh(parent: Node3D, center: Vector3, mesh: Mesh, material: StandardMaterial3D) -> void:
    var instance := MeshInstance3D.new()
    instance.mesh = mesh
    instance.position = center
    instance.material_override = material
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(instance)


func _label(parent: Node3D, center: Vector3, copy: String, scale_pixels: float) -> Label3D:
    var label := Label3D.new()
    label.position = center
    DisplayCopy.set_text(label, copy)
    label.pixel_size = scale_pixels
    label.font_size = 23
    label.outline_size = 0
    label.modulate = Color("#362619")
    parent.add_child(label)
    return label


func _note(parent: Node3D, center: Vector3, dimensions: Vector2, stock: StandardMaterial3D, copy: String) -> void:
    _print(parent, center, dimensions, stock)
    _label(parent, center + Vector3(0, 0, .003), copy, .00175)


func _photo(parent: Node3D, center: Vector3, dimensions: Vector2, stock: StandardMaterial3D, path: String) -> void:
    _print(parent, center, dimensions, stock)
    var photo := _material("#fcf3e6")
    photo.albedo_texture = load(path)
    _print(parent, center + Vector3(0, .006, .003), dimensions - Vector2(.023, .027), photo)
