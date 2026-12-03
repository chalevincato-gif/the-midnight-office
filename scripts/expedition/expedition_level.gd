extends "res://scripts/expedition/expedition_landing.gd"


const CELL := 4.2
const Dressing = preload("res://scripts/expedition/field_dressing.gd")
const Detail = preload("res://scripts/world_detail.gd")
const CARDINAL := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]

@export var kit: PackedScene
@export var plan: PackedStringArray
@export var industrial := false

var cells: Dictionary
var start_cell: Vector2i
var _kit: Node3D
var _modules: Dictionary
var _batches: Dictionary
var _trim_points: Dictionary[Vector2i, Vector3] = {}
var _height: float
var _relay_lever: Node3D
var _relay_card: Label3D
var _return_card: Label3D
var _pa: AudioStreamPlayer3D


func _ready() -> void:
    _height = 2.63 if industrial else 2.78
    _kit = kit.instantiate() as Node3D
    for prefab in _kit.get_children():
        _modules[prefab.name] = prefab
    for y in plan.size():
        for x in plan[y].length():
            if plan[y][x] == "#":
                continue
            var cell := Vector2i(x, y)
            cells[cell] = true
            if plan[y][x] == "L":
                start_cell = cell

    _shell = StaticBody3D.new()
    _shell.name = "CollisionShell"
    add_child(_shell)
    # A continuous shell keeps the capsule from catching between adjoining tiles.
    var last_cell := Vector2i(plan[0].length() - 1, plan.size() - 1)
    var midpoint := (center(Vector2i.ZERO) + center(last_cell)) * .5
    var slab := Vector3((last_cell.x + 1) * CELL, .21, (last_cell.y + 1) * CELL)
    _collider(midpoint - Vector3.UP * .105, slab)
    _collider(midpoint + Vector3.UP * (_height + .105), slab)
    for cell: Vector2i in cells:
        _assemble_cell(cell)
    _fit_out()
    if industrial:
        Dressing.utility(self)
    else:
        Dressing.yellow(self)
    _flush_batches()
    _fit_corner_trim()
    _kit.free()
    _modules.clear()

    _build_return_lift(Vector3(0, 0, CELL * .5 - .19))
    var indicator := _light(Vector3(-.75, 2.16, 1.32), Color("#edca9a"), .66, 4.4)
    indicator.name = "LiftLight"
    _return_card = _sign(self, "04  /  RETURN", Vector3(-1.32, 1.56, 1.98), PI, Color("#5b4834"), .0029)
    if industrial:
        set_relay(false)


func center(cell: Vector2i) -> Vector3:
    var offset := Vector2(cell - start_cell) * CELL
    return Vector3(offset.x, 0, offset.y)


func _assemble_cell(cell: Vector2i) -> void:
    var point := center(cell)
    var index := cell.x * 13 + cell.y * 19
    var tile := Basis(Vector3.UP, PI * .5 * float(index % 4))
    _batch("Floor", Transform3D(tile, point))
    _batch("Ceiling", Transform3D(tile, point + Vector3.UP * _height))

    var report_fixture := not industrial and cell == Vector2i(6, 10)
    if index % 9 != 2:
        var fixture_pose := Transform3D(tile, point + Vector3.UP * _height)
        if report_fixture:
            var fixture := _prop("Lamp", fixture_pose)
            shift_props["hall_diffuser"] = fixture.get_node("Diffuser")
        else:
            _batch("Lamp", fixture_pose)
    if industrial or index % 4 == 0:
        var tint := Color("#b9cee0") if industrial else Color("#e6e3b7")
        var light := _light(point + Vector3(.07, _height - .28, .12), tint, .8 if industrial else .73, 5.25)
        if report_fixture:
            shift_props["hall_light"] = light
    if not industrial:
        for corner: Vector2i in [Vector2i(-1,-1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(1,1)]:
            var side := Vector2i(corner.x, 0)
            var end := Vector2i(0, corner.y)
            var side_open := cells.has(cell + side)
            var end_open := cells.has(cell + end)
            if (not side_open and not end_open) or (side_open and end_open and not cells.has(cell + corner)):
                _trim_points[cell * 2 + corner] = point + Vector3(corner.x * 2.04, _height * .5, corner.y * 2.04)
    for edge in CARDINAL.size():
        var direction: Vector2i = CARDINAL[edge]
        if cells.has(cell + direction):
            continue
        var wall := _wall(cell, direction)
        _batch("Wall", wall)
        _collider(wall.origin + Vector3.UP * (_height * .5), Vector3(CELL + .09, _height, .24), wall.basis)
        if industrial:
            _batch("PipeRun", _wall(cell, direction, 2.09, .20))
        if (index + edge) % 12 == 1:
            _batch("Vent", _wall(cell, direction, 2.28, .035))


func _fit_out() -> void:
    if industrial:
        _install_lift_feed()
        _install_relay()
        return
    _wall_sign(Vector2i(3, 10), Vector2i(0, 1), "04    /    S E R V I C E", 2.51)
    _wall_sign(Vector2i(8, 10), Vector2i(0, -1), "←   RETURN TO 04", 1.78)
    _wall_sign(Vector2i(5, 9), Vector2i(-1, 0), "←   RETURN TO 04", 1.78)
    _wall_sign(Vector2i(2, 4), Vector2i(1, 0), "RETURN TO 04   →", 1.78)
    _wall_sign(Vector2i(8, 3), Vector2i(0, 1), "RETURN TO 04   →", 1.78)
    var plate := _wall(Vector2i(8, 5), Vector2i(-1, 0), 1.44, .157)
    var marker := _prop("Plate", plate)
    _sign(marker, "04  /  LIFT", Vector3(0, 0, -.024), PI, Color("#302914"), .0017)
    _target("plate", "Examine the duplicate lift plate", "field_observation", plate * Vector3(0, 0, -.045), Vector3(.66, .34, .095), plate.basis)

    var carbon := _wall(Vector2i(3, 1), Vector2i(0, -1), 1.44, .155)
    var record := _prop("Record", carbon)
    _sign(record, "WORKSHOP\nBD-17", Vector3(0, .127, -.097), PI, Color("#403925"), .001)
    _target("carbon", "Read the workshop carbon copy", "field_observation", carbon * Vector3(0, 0, -.11), Vector3(.42, .53, .12), carbon.basis)

    var desk := _wall(Vector2i(10, 1), Vector2i(0, -1), 0.0, .67)
    _prop("DeskEcho", Transform3D(desk.basis.rotated(Vector3.UP, PI), desk.origin))
    _target("desk", "Examine the familiar drawer", "field_observation", desk * Vector3(0, .73, -.19), Vector3(1.23, .38, .49), desk.basis)
    _collider(desk * Vector3(0, .385, 0), Vector3(1.19, .77, .57), desk.basis)
    _light(desk.origin + Vector3.UP * 2.25, Color("#e4dcb0"), .6, 3.2)


func _install_lift_feed() -> void:
    var along_hall := Basis(Vector3.UP, PI / 2)
    var ceiling := Vector3.UP * 2.43
    for cell: Vector2i in [Vector2i(3, 6), Vector2i(3, 5), Vector2i(3, 4), Vector2i(3, 3), Vector2i(4, 1)]:
        _batch("LiftFeed", Transform3D(along_hall, center(cell) + ceiling))
    _batch("LiftFeedTurn", Transform3D(Basis.IDENTITY, center(Vector2i(3, 2)) + ceiling))
    _batch("LiftFeedTurn", Transform3D(Basis(Vector3.UP, PI), center(Vector2i(4, 2)) + ceiling))
    _prop("LiftFeedRiser", _wall(Vector2i(4, 1), Vector2i(0, -1), ceiling.y, .195))


func _install_relay() -> void:
    _wall_sign(Vector2i(3, 5), Vector2i(-1, 0), "R–04    /    LIFT CIRCUIT", 1.53)
    _wall_sign(Vector2i(2, 2), Vector2i(-1, 0), "RELAY BANK   /   NORTH", 1.53)
    var pose := _wall(Vector2i(4, 1), Vector2i(0, -1), 1.40, .195)
    var relay := _prop("Relay", pose)
    _relay_lever = relay.find_child("RelayLever", true, false)
    shift_props["return_relay"] = _relay_lever
    _sign(relay, "R–04", Vector3(0, .083, -.105), PI, Color("#36291d"), .0017)
    _relay_card = _sign(relay, "ISOLATED", Vector3(0, -.41, -.078), PI, Color("#f1a76b"), .002)
    _target("relay", "Close return relay R–04", "utility_relay", pose * Vector3(0, -.055, -.17), Vector3(.64, .65, .21), pose.basis)
    _light(pose * Vector3(.42, .85, -.55), Color("#eec49b"), .73, 4.5)
    var speaker := _prop("Vent", _wall(Vector2i(4, 1), Vector2i(0, -1), 2.32, .07))
    speaker.name = "ServiceSpeaker"
    _pa = AudioStreamPlayer3D.new()
    speaker.add_child(_pa)
    _pa.stream = load("res://assets/audio/expedition/relay_pa.mp3") as AudioStream
    _pa.max_distance = 14.0
    _pa.unit_size = 2.7
    _pa.attenuation_filter_cutoff_hz = 3200.0
    _pa.attenuation_filter_db = -9.0


func set_relay(powered: bool, animate := false) -> void:
    var angle := -1.02 if powered else .18
    if animate:
        create_tween().set_trans(Tween.TRANS_SINE).tween_property(_relay_lever, "rotation:x", angle, .24)
    else:
        _relay_lever.rotation.x = angle
    DisplayCopy.set_text(_relay_card, "ENERGIZED" if powered else "ISOLATED")
    _relay_card.modulate = Color("#cce3b1") if powered else Color("#f1a76b")
    DisplayCopy.set_text(_return_card, "04  /  POWER ON" if powered else "04  /  NO POWER")
    _return_card.modulate = _relay_card.modulate
    targets["relay"].set_meta("caption", "Check return relay R–04" if powered else "Close return relay R–04")


func mark_shift_landing() -> void:
    DisplayCopy.set_text(_return_card, "04  /  RETURN")
    _return_card.modulate = Color("#ffe0ac")
    if industrial:
        # The active lift and the isolated relay are separate during a shift.
        _shift_wayfinding(Vector2i(3, 5), Vector2i(1, 0), "04  /  RETURN   →")
        _shift_wayfinding(Vector2i(3, 2), Vector2i(0, -1), "↓   04  /  RETURN")


func _shift_wayfinding(cell: Vector2i, direction: Vector2i, copy: String) -> void:
    var pose := _wall(cell, direction, 1.28, .134)
    Detail.box(self, pose.origin, Vector3(1.35, .25, .033), Detail.finish(Color("#253c3e"))).basis = pose.basis
    _sign(self, copy, pose * Vector3(0, 0, -.019), pose.basis.get_euler().y + PI, Color("#ffe0ac"), .00225)


func announce_relay(volume: float) -> void:
    _pa.volume_db = linear_to_db(maxf(.0001, volume)) - 12.0
    _pa.play()


func _prop(kind: String, at: Transform3D) -> Node3D:
    var art := (_modules[kind] as Node3D).duplicate() as Node3D
    art.transform = at
    add_child(art)
    return art


func _wall(cell: Vector2i, direction: Vector2i, height := 0.0, inset := 0.0) -> Transform3D:
    var normal := Vector3(direction.x, 0, direction.y)
    var angle := atan2(normal.x, normal.z)
    return Transform3D(Basis(Vector3.UP, angle), center(cell) + normal * (CELL * .5 - inset) + Vector3.UP * height)


func _batch(kind: String, pose: Transform3D) -> void:
    if not _batches.has(kind):
        _batches[kind] = []
    _batches[kind].append(pose)


func _flush_batches() -> void:
    for kind: String in _batches:
        var prefab: Node3D = _modules[kind]
        var poses: Array = _batches[kind]
        for source: MeshInstance3D in prefab.find_children("*", "MeshInstance3D", true, false):
            var repeated := MultiMesh.new()
            repeated.transform_format = MultiMesh.TRANSFORM_3D
            repeated.mesh = source.mesh
            repeated.instance_count = poses.size()
            for index in poses.size():
                repeated.set_instance_transform(index, poses[index] * source.transform)
            var render := MultiMeshInstance3D.new()
            render.multimesh = repeated
            render.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            add_child(render)


func _fit_corner_trim() -> void:
    if _trim_points.is_empty():
        return
    var guard := BoxMesh.new()
    guard.size = Vector3(.072, _height, .072)
    guard.material = Detail.finish(Color("#a09461"))
    var instances := MultiMesh.new()
    instances.transform_format = MultiMesh.TRANSFORM_3D
    instances.mesh = guard
    instances.instance_count = _trim_points.size()
    var index := 0
    for point: Vector3 in _trim_points.values():
        instances.set_instance_transform(index, Transform3D(Basis.IDENTITY, point))
        index += 1
    var trim := MultiMeshInstance3D.new()
    trim.name = "CornerGuards"
    trim.multimesh = instances
    trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(trim)


func _wall_sign(cell: Vector2i, direction: Vector2i, copy: String, height: float) -> void:
    var pose := _wall(cell, direction, height, .138)
    var tint := Color("#b8aea0") if industrial else Color("#5c503c")
    _sign(self, copy, pose.origin, pose.basis.get_euler().y + PI, tint, .00275)
