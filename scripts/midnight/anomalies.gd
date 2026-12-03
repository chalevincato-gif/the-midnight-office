extends Node3D

const Locale = preload("res://ui/game_locale.gd")
const Detail = preload("res://scripts/world_detail.gd")
const Motion = preload("res://scripts/office_station_motion.gd")
const Dressing = preload("res://scripts/midnight/office_dressing.gd")
const Courtyard = preload("res://scripts/midnight/courtyard.gd")
const Stops = preload("res://scripts/expedition/destinations.gd")
const Field = preload("res://scripts/midnight/field_anomalies.gd")
const DESK := "Detective’s desk"
const LOUNGE := "Lounge"
const CRT := "Surveillance bay"
const ARCHIVE := "Archive"
const WINDOW := "City window"
enum Effect { CLOCK_REVERSE, CRT_INVERTED, RAIN_UPWARD, CITY_PATTERN }
const CATALOGUE: Array[Dictionary] = [
    {"id":"chair_turn", "prop":"chair", "zone":DESK, "name":"The chair has turned around.", "turn":2.35},
    {"id":"supply_drawer", "prop":"drawer", "zone":DESK, "name":"The supply drawer opened itself.", "offset":Vector3(.29,0,0)},
    {"id":"mug_float", "prop":"mug", "zone":LOUNGE, "name":"The coffee has achieved lift-off.", "offset":Vector3(0,.66,0), "bob":.11},
    {"id":"mug_slide", "prop":"mug", "zone":LOUNGE, "name":"The coffee crossed the table.", "offset":Vector3(-.07,0,-.515)},
    {"id":"folder_float", "prop":"folder", "zone":DESK, "name":"A case file is hovering.", "offset":Vector3(.04,.54,0), "bob":.08, "turn":.35},
    {"id":"archive_drawer", "prop":"cabinet", "zone":ARCHIVE, "name":"The archive drawer is filing itself.", "offset":Vector3(-.36,0,0), "slide":.10},
    {"id":"book_missing", "prop":"book", "zone":ARCHIVE, "name":"The green handbook is missing.", "hide":true},
    {"id":"book_double", "prop":"book", "zone":ARCHIVE, "name":"The handbook brought a copy.", "extra":"book_copy"},
    {"id":"screen_memo", "prop":"screen", "zone":CRT, "name":"The monitors are requesting leave.", "extra":"screen_memo", "hide":true},
    {"id":"phone_hover", "prop":"phone", "zone":DESK, "name":"The receiver answered itself.", "offset":Vector3(0,.28,0), "bob":.08, "turn":.50},
    {"id":"lamp_breathe", "prop":"lamp", "zone":LOUNGE, "name":"The lounge lamp is breathing.", "pulse":true, "color":Color("#b97cff")},
    {"id":"board_memo", "prop":"board", "zone":DESK, "name":"The board posted a very unusual memo.", "extra":"board_memo"},
    {"id":"review_giant", "prop":"review_chair", "zone":CRT, "name":"The review chair got a promotion.", "scale":1.75},
    {"id":"archive_clerk", "prop":"clerk", "zone":ARCHIVE, "name":"The clerk is working upside down.", "extra":"clerk"},
    {"id":"clock_reverse", "prop":"clock", "zone":ARCHIVE, "name":"The archive clock is giving time back.", "effect":Effect.CLOCK_REVERSE},
    {"id":"crt_inverted", "prop":"screen", "zone":CRT, "name":"Channel 02 is broadcasting upside down.", "effect":Effect.CRT_INVERTED},
    {"id":"rain_upward", "prop":"window", "zone":WINDOW, "name":"The rain is falling into the sky.", "effect":Effect.RAIN_UPWARD},
    {"id":"city_pattern", "prop":"window", "zone":WINDOW, "name":"The city has put its windows in formation.", "effect":Effect.CITY_PATTERN},
]

var props: Dictionary = {}
var extras: Dictionary = {}
var active: Dictionary = {}
var _baseline: Dictionary = {}
var _definitions: Dictionary = {}
var _player: DetectivePlayer
var _memo: Label3D
var _screen_memo: Label3D
var _dressing: Dressing
var _city: Courtyard
var _rain: ShaderMaterial
var location := Stops.HUB
var _field_props: Array[String] = []
var _field_extras: Array[String] = []
var _extra_rest: Dictionary[String, Vector3] = {}


func build(office: Node3D, motion: Motion, dressing: Dressing, city: Courtyard) -> void:
    _player = office.get_node("Player")
    _dressing = dressing
    _city = city
    _rain = motion.rain_glass.material_override
    var moving := motion._moving
    _bind("clock", dressing.clock_face, Vector3.ZERO, .24)
    _bind("window", motion.rain_glass, Vector3.ZERO, 1.05)
    _bind("chair", office.get_node("DeskArt").find_child("Tufted chair", true, false), Vector3(0,.65,0), .46)
    _bind("drawer", moving.desk_drawer, Vector3(.09,0,0), .22)
    _bind("mug", moving.coffee, Vector3(0,.065,0), .16)
    _bind("folder", moving.main_desk, Vector3(.16,.025,0), .22)
    _bind("cabinet", moving.archive, Vector3(-.14,.07,0), .24)
    _bind("phone", moving.telephone, Vector3(0,.05,0), .18)
    _bind("review_chair", office.get_node("CctvArt").find_child("dining_chair_02", true, false), Vector3(0,.60,0), .42)
    _bind("lamp", office.get_node("Lighting/LoungeLamp"), Vector3.ZERO, .42)
    var book := preload("res://scenes/game/ArchiveBook.tscn").instantiate() as ArchiveBook
    add_child(book)
    book.position = Vector3(5.93, 1.392, 4.84)
    book.rotation.y = PI - .10
    book.configure("maintenance", 4)
    _bind("book", book, Vector3(.115,0,0), .24)
    Detail.sign(self, Vector3(6.02,1.255,4.705), "HANDBOOK", Color("#efcd91"), .00105, PI)
    var copy := book.duplicate() as Node3D
    add_child(copy)
    copy.position.x += .30
    extras["book_copy"] = copy
    var screen := office.get_node("CctvArt").find_child("FeedScreen2", true, false) as MeshInstance3D
    _bind("screen", screen, screen.get_aabb().get_center(), .32)
    var screen_point: Vector3 = screen.to_global(screen.get_aabb().get_center())
    var screen_sign := Node3D.new()
    add_child(screen_sign)
    screen_sign.position = screen_point + Vector3(0,0,.032)
    Detail.box(screen_sign, Vector3.ZERO, Vector3(.39,.23,.012), Detail.finish(Color("#1b4d37")))
    _screen_memo = Detail.sign(screen_sign, Vector3(0,0,.017), "", Color("#f1e8ac"), .00145)
    _screen_memo.font_size = 34
    extras["screen_memo"] = screen_sign
    var board := Node3D.new()
    add_child(board)
    board.position = Vector3(-1.36,1.77,-3.06)
    _bind("board", board, Vector3.ZERO, .58)
    var sign := Node3D.new()
    board.add_child(sign)
    Detail.box(sign, Vector3.ZERO, Vector3(1.07,.47,.022), Detail.finish(Color("#dab477")))
    _memo = Detail.sign(sign, Vector3(0,0,.016), "", Color("#312319"), .00215)
    extras["board_memo"] = sign
    var clerk := preload("res://assets/characters/detective/detective-rigged.glb").instantiate() as Node3D
    add_child(clerk)
    clerk.position = Vector3(7.95,2.78,4.25)
    clerk.rotation = Vector3(0,0,PI)
    clerk.scale = Vector3.ONE * .88
    _bind("clerk", clerk, Vector3(0,1.1,0), .48)
    extras["clerk"] = clerk
    refresh_language()
    for entry in CATALOGUE:
        _definitions[entry.id] = entry
    for entry in Field.CATALOGUE:
        _definitions[entry.id] = entry
    for extra: Node3D in extras.values():
        extra.hide()


func refresh_language() -> void:
    for label: Label3D in [_memo, _screen_memo]:
        label.font = Locale.chinese_font()
    _memo.text = Locale.display("MEMO") + "\n" + Locale.display("The building has requested") + "\n" + Locale.display("its own office.")
    _screen_memo.text = Locale.display("OUT TO LUNCH") + "\n" + Locale.display("— Monitor 02")


func _bind(id: String, node: Node3D, offset: Vector3, radius: float) -> void:
    props[id] = {"node":node, "offset":offset, "radius":radius, "location":location}
    if location != Stops.HUB:
        _field_props.append(id)
    _baseline[id] = {"pose":node.transform, "visible":node.visible, "point":node.to_global(offset)}
    if node is Light3D:
        _baseline[id]["energy"] = node.light_energy
        _baseline[id]["color"] = node.light_color


func activate(id: String, elapsed: float) -> bool:
    var entry: Dictionary = _definitions.get(id, {})
    if (entry.is_empty() or entry.get("location", Stops.HUB) != location
            or not props.has(entry.prop) or active.has(entry.prop)):
        return false
    active[entry.prop] = {"entry":entry, "since":elapsed}
    if entry.has("extra"):
        extras[entry.extra].show()
    if entry.get("hide", false):
        props[entry.prop].node.hide()
    var surface: Dictionary = props[entry.prop].get("surface", {})
    if not surface.is_empty():
        surface.node.material_override = surface.alternate
    _toggle_effect(entry.get("effect", -1), true)
    _apply(entry, 0.0)
    return true


func update(elapsed: float) -> void:
    for state: Dictionary in active.values():
        _apply(state.entry, elapsed - state.since)


func _apply(entry: Dictionary, age: float) -> void:
    if entry.has("effect"):
        if entry.effect == Effect.CLOCK_REVERSE:
            _dressing.rewind_clock(maxf(0.0, age))
        return
    var node: Node3D = props[entry.prop].node
    var rest: Dictionary = _baseline[entry.prop]
    var ease_in := smoothstep(0.0, .55, age)
    var pose: Transform3D = rest.pose
    var turn: float = entry.get("turn", 0.0)
    var pitch: float = entry.get("pitch", 0.0)
    var size: float = entry.get("scale", 1.0)
    pose.basis = pose.basis.rotated(Vector3.UP, turn * ease_in).rotated(pose.basis.x.normalized(), pitch * ease_in)
    pose.basis = pose.basis.scaled(Vector3.ONE * lerpf(1.0, size, ease_in))
    var offset: Vector3 = entry.get("offset", Vector3.ZERO)
    offset.y += sin(age * 2.1) * float(entry.get("bob", 0.0))
    offset.x += sin(age * 2.4) * float(entry.get("slide", 0.0))
    pose.origin += offset * ease_in
    node.transform = pose
    if entry.has("travel"):
        var strip: Node3D = extras[entry.extra]
        strip.position = _extra_rest[entry.extra] + entry.travel * lerpf(-.5,.5,fposmod(age * 1.25, 1.0))
    if entry.get("pulse", false):
        var light := node as Light3D
        light.light_color = entry.color
        light.light_energy = rest.energy * (1.2 + .65 * sin(age * 2.1))


func restore(prop: String) -> void:
    var state: Dictionary = active[prop]
    var node: Node3D = props[prop].node
    var rest: Dictionary = _baseline[prop]
    node.transform = rest.pose
    node.visible = rest.visible
    if node is Light3D:
        node.light_color = rest.color
        node.light_energy = rest.energy
    var surface: Dictionary = props[prop].get("surface", {})
    if not surface.is_empty():
        surface.node.material_override = surface.original
    if state.entry.has("extra"):
        extras[state.entry.extra].hide()
    if state.entry.has("travel"):
        extras[state.entry.extra].position = _extra_rest[state.entry.extra]
    _toggle_effect(state.entry.get("effect", -1), false)
    active.erase(prop)


func _toggle_effect(effect: int, enabled: bool) -> void:
    match effect:
        Effect.CLOCK_REVERSE:
            _dressing.set_clock_reverse(enabled)
        Effect.CRT_INVERTED:
            _dressing.set_feed_inverted(enabled)
        Effect.RAIN_UPWARD:
            _rain.set_shader_parameter("upward", enabled)
        Effect.CITY_PATTERN:
            _city.set_synchronized_lights(enabled)


func reset() -> void:
    for prop: String in active.keys():
        restore(prop)


func prepare_landing(landing: Field.Landing, stop: String) -> void:
    location = stop
    if landing:
        Field.bind(self, landing, stop)


func release_landing() -> void:
    reset()
    for id: String in _field_props:
        props.erase(id)
        _baseline.erase(id)
    for id: String in _field_extras:
        extras.erase(id)
        _extra_rest.erase(id)
    _field_props.clear()
    _field_extras.clear()
    location = Stops.HUB


func add_field_extra(id: String, node: Node3D) -> void:
    extras[id] = node
    _field_extras.append(id)
    _extra_rest[id] = node.position
    node.hide()


func bind_field_surface(prop: String, mesh: MeshInstance3D, alternate: Material) -> void:
    props[prop]["surface"] = {"node":mesh, "original":mesh.material_override, "alternate":alternate}


func point(prop: String) -> Vector3:
    return props[prop].node.to_global(props[prop].offset)


func aimed_prop(camera: Camera3D) -> String:
    var eye := camera.global_position
    var forward := -camera.global_basis.z
    var best := INF
    var selected := ""
    for prop: String in props:
        if props[prop].location != location:
            continue
        if prop == "clerk" and not active.has(prop):
            continue
        var points: Array[Vector3] = [point(prop)]
        if active.has(prop) and active[prop].entry.get("hide", false):
            points.append(_baseline[prop].point)
        if active.has(prop) and active[prop].entry.get("extra") == "book_copy":
            points.append(extras.book_copy.to_global(props.book.offset))
        for at in points:
            var offset := at - eye
            var depth := offset.dot(forward)
            var miss := (offset - depth * forward).length()
            if depth < .05 or depth > 4.2 or miss > props[prop].radius:
                continue
            var rank := miss / depth + depth * .009
            if rank >= best:
                continue
            var ray := PhysicsRayQueryParameters3D.create(eye, at, 1, [_player.get_rid()])
            var hit := get_world_3d().direct_space_state.intersect_ray(ray)
            if not hit.is_empty() and hit.position.distance_to(at) > maxf(.32, props[prop].radius):
                continue
            best = rank
            selected = prop
    return selected
