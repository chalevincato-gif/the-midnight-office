extends Node3D

const Locale = preload("res://ui/game_locale.gd")
const Detail = preload("res://scripts/world_detail.gd")
const Motion = preload("res://scripts/office_station_motion.gd")
const Dressing = preload("res://scripts/midnight/office_dressing.gd")
const Courtyard = preload("res://scripts/midnight/courtyard.gd")
const WindowWeather = preload("res://scripts/midnight/window_weather.gd")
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
var _returns: Dictionary[String, Tween] = {}
var _insert_amount: Dictionary[String, float] = {}
var _player: DetectivePlayer
var _aim_ray := PhysicsRayQueryParameters3D.new()
var _memo: Label3D
var _screen_memo: Label3D
var _dressing: Dressing
var _city: Courtyard
var _rain: ShaderMaterial
var _window_weather: WindowWeather
var location := Stops.HUB
var _field_props: Array[String] = []
var _field_extras: Array[String] = []


func build(office: Node3D, motion: Motion, dressing: Dressing, city: Courtyard) -> void:
    _player = office.get_node("Player")
    _aim_ray.collision_mask = 1
    _aim_ray.exclude = [_player.get_rid()]
    _dressing = dressing
    _city = city
    _rain = motion.rain_glass.material_override
    _window_weather = WindowWeather.new()
    _window_weather.bind(_rain, city, office.get_node("Lighting/WindowBounce") as OmniLight3D)
    city.add_child(_window_weather)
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
    var lounge := office.get_node("OfficeArt").find_child("Lounge", true, false) as MeshInstance3D
    if lounge:
        for surface_index in lounge.mesh.get_surface_count():
            var imported := lounge.mesh.surface_get_material(surface_index)
            if imported and imported.resource_name == "Amber parchment":
                bind_light_surface("lamp", lounge, surface_index)
                break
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
    _bind_insert("book", "book_copy")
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
    sign.position.y = .235
    Detail.box(sign, Vector3(0,-.235,0), Vector3(1.07,.47,.022), Detail.finish(Color("#dab477")))
    _memo = Detail.sign(sign, Vector3(0,-.235,.016), "", Color("#312319"), .00215)
    extras["board_memo"] = sign
    _bind_insert("board", "board_memo")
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


func _bind_insert(prop: String, extra_id: String) -> void:
    var insert: Node3D = extras[extra_id]
    _baseline[prop]["insert"] = insert
    _baseline[prop]["insert_pose"] = insert.transform
    _insert_amount[prop] = -1.0
    _place_insert(0.0, prop)


func activate(id: String, elapsed: float) -> bool:
    var entry: Dictionary = _definitions.get(id, {})
    if (entry.is_empty() or entry.get("location", Stops.HUB) != location
            or not props.has(entry.prop) or active.has(entry.prop)):
        return false
    if _returns.has(entry.prop):
        _finish_return(entry.prop)
    active[entry.prop] = {"entry":entry, "since":elapsed}
    if entry.has("extra") and not _insert_amount.has(entry.prop):
        extras[entry.extra].show()
    if entry.get("hide", false):
        props[entry.prop].node.hide()
    var surface: Dictionary = props[entry.prop].get("surface", {})
    if not surface.is_empty():
        _set_light_surface(surface, surface.alternate)
    _toggle_effect(entry.get("effect", -1), true)
    _apply(entry, 0.0, elapsed)
    return true


func update(elapsed: float) -> void:
    if props.has("lift_conduit") and not active.has("lift_conduit"):
        (props.lift_conduit.node as Field.ConduitFlow).show_normal(elapsed)
    for prop: String in active:
        var state: Dictionary = active[prop]
        _apply(state.entry, elapsed - state.since, elapsed)


func _apply(entry: Dictionary, age: float, elapsed: float) -> void:
    if entry.has("effect"):
        if entry.effect == Effect.CLOCK_REVERSE:
            _dressing.rewind_clock(maxf(0.0, age))
        elif entry.effect == Effect.CRT_INVERTED:
            _dressing.update_feed_inversion(maxf(0.0, age))
        elif entry.effect == Effect.RAIN_UPWARD:
            _window_weather.apply_rain_age(age)
        elif entry.effect == Effect.CITY_PATTERN:
            _window_weather.apply_city_age(age)
        return
    if entry.id == "station_open_dispatch":
        (extras[entry.extra] as Field.DispatchCabinet).apply_age(age)
        return
    if entry.id == "hall_second_lift":
        (extras[entry.extra] as Field.FalseLift).apply_age(age)
        return
    if entry.id == "station_departures":
        (extras[entry.extra] as Field.DepartureCorrection).apply_age(age)
        return
    if entry.id == "maintenance_live_relay":
        (extras[entry.extra] as Field.RelayThrow).apply_age(age)
        return
    if entry.id in ["board_memo", "book_double"]:
        _place_insert(smoothstep(.10, 1.04, age), entry.prop)
        return
    var node: Node3D = props[entry.prop].node
    if entry.id == "hall_wrong_turn":
        (node as Field.HallDirectionSign).apply_age(age)
        return
    if entry.id == "maintenance_return_flow":
        (node as Field.ConduitFlow).apply_age(age, elapsed)
        return
    var rest: Dictionary = _baseline[entry.prop]
    if entry.id == "hall_violet_light":
        _apply_fluorescent(node as Light3D, rest, props[entry.prop].surface, entry.color, age)
        return
    if entry.get("pulse", false):
        _apply_lounge_lamp(node as Light3D, rest, entry.color, age)
        return
    if float(entry.get("bob", 0.0)) > 0.0:
        node.transform = _levitating_pose(entry, rest.pose, maxf(age, 0.0))
        return
    if entry.has("extra") or entry.get("hide", false):
        return
    var ease_in := _prop_motion(entry, age)
    var pose: Transform3D = rest.pose
    var turn: float = entry.get("turn", 0.0)
    var size: float = entry.get("scale", 1.0)
    pose.basis = pose.basis.rotated(Vector3.UP, turn * ease_in)
    pose.basis = pose.basis.scaled(Vector3.ONE * lerpf(1.0, size, ease_in))
    var offset: Vector3 = entry.get("offset", Vector3.ZERO)
    pose.origin += offset * ease_in
    if node.transform != pose:
        node.transform = pose


func _prop_motion(entry: Dictionary, age: float) -> float:
    if entry.has("slide"):
        # A loaded drawer pulls against its runners, then cycles with a rest at each end.
        var cycle := fposmod(maxf(0.0, age - 1.0), 3.3)
        var pull := smoothstep(.30, 1.08, cycle) * (1.0 - smoothstep(1.65, 2.65, cycle))
        return smoothstep(.10, 1.0, age) * lerpf(.71, 1.28, pull)
    if entry.id == "supply_drawer":
        var catch := .12 * smoothstep(.06, .26, age)
        var open := smoothstep(.39, .94, age)
        return lerpf(catch, 1.03, open) - .03 * smoothstep(.94, 1.10, age)
    if entry.id == "mug_slide":
        # A short movement with a clean stop leaves the mug on the table edge.
        return smoothstep(.12, .82, age)
    var travel := smoothstep(.09, 1.02, age)
    var settle := smoothstep(.77, 1.02, age) * (1.0 - smoothstep(1.02, 1.34, age))
    return travel + .035 * settle


func _place_insert(amount: float, prop: String) -> void:
    if _insert_amount[prop] == amount:
        return
    _insert_amount[prop] = amount
    var node: Node3D = _baseline[prop].insert
    var pose: Transform3D = _baseline[prop].insert_pose
    if prop == "board":
        # The upper edge stays pinned while the memo falls flush with the cork.
        pose.basis = Basis(Vector3.RIGHT, lerpf(-1.43, 0.0, amount)) * pose.basis
    else:
        # The duplicate backs out of the shelf beside the handbook.
        var hidden_depth := .20 * (1.0 - amount)
        pose.origin.z += hidden_depth
        pose.basis = Basis(Vector3.UP, .26 * sin(PI * amount)) * pose.basis
    node.transform = pose
    node.visible = amount > .02


func _apply_lounge_lamp(light: Light3D, rest: Dictionary, violet: Color, age: float) -> void:
    # The warm bulb loses power before the shade begins breathing in violet.
    var sag := smoothstep(.05, .57, age) * (1.0 - smoothstep(.72, 1.65, age))
    var tint := smoothstep(.48, 1.76, age)
    var swell := smoothstep(.92, 2.36, age)
    var phase := maxf(0.0, age - 2.36)
    var breath := 1.0 + .54 * cos(phase * 1.34) + .09 * cos(phase * .57)
    var warm: Color = rest.color
    light.light_color = warm.lerp(violet, tint)
    var output := lerpf(1.0 - .68 * sag, breath, swell)
    light.light_energy = float(rest.energy) * output
    _apply_light_surface(props.lamp.get("surface", {}), violet, tint, output)


func _apply_fluorescent(light: Light3D, rest: Dictionary, surface: Dictionary, violet: Color, age: float) -> void:
    # The tube loses power, catches once, then recovers into a slower violet swell.
    var output := 1.0 - .84 * smoothstep(.12, .73, age)
    output += .53 * smoothstep(.82, 1.14, age)
    output -= .26 * (smoothstep(1.25, 1.38, age) - smoothstep(1.49, 1.74, age))
    var phase := age - 3.25
    var swell := 1.12 + .54 * cos(phase * 1.18) + .24 * cos(phase * .71)
    output = lerpf(output, swell, smoothstep(1.45, 2.70, age))
    var tint := smoothstep(.75, 2.25, age) * lerpf(.72, 1.0, smoothstep(.5, 1.7, output))

    var warm: Color = rest.color
    light.light_color = warm.lerp(violet, tint)
    light.light_energy = float(rest.energy) * output
    _apply_light_surface(surface, violet, tint, output)


func _apply_light_surface(surface: Dictionary, violet: Color, tint: float, output: float) -> void:
    if surface.is_empty():
        return
    # Keep the original shading and use the same power envelope for the fixture and its spill.
    var source: StandardMaterial3D = surface.source
    var diffuser: StandardMaterial3D = surface.alternate
    diffuser.albedo_color = source.albedo_color.lerp(violet, tint * .65).darkened(.68 * (1.0 - minf(output, 1.0)))
    diffuser.emission = source.emission.lerp(violet, tint)
    diffuser.emission_energy_multiplier = source.emission_energy_multiplier * minf(output, 1.35)


func _levitating_pose(entry: Dictionary, rest: Transform3D, age: float) -> Transform3D:
    # Absolute age keeps the event continuous when a landing is revisited.
    # Animate only the existing five hovering props; reporting/restoration stays shared.
    var heavy: bool = entry.prop == "stores_cart"
    var paper: bool = entry.prop in ["folder", "platform_ticket"]
    var duration := 1.85 if heavy else 1.30
    var rise := smoothstep(.20, duration, age)
    var suspended := smoothstep(.45, duration + .5, age)
    var settle := maxf(0.0, age - duration)
    var speed := .85 if heavy else (1.45 if paper else 1.15)
    var phase := .7 if entry.prop == "phone" else (.35 if paper else 0.0)
    var offset: Vector3 = entry.offset * rise
    # A restrained tremor precedes lift; nothing sinks through the supporting surface.
    var tension := sin(PI * clampf(age / .20, 0.0, 1.0))
    offset.x += sin(age * 47.0) * tension * (.0015 if heavy else .003)
    # One damped settling motion, then slow asymmetric drift rather than a uniform bob.
    offset.y += (.024 if heavy else .045) * sin(settle * 6.0) * exp(-settle * 2.4)
    offset.y += float(entry.bob) * (.65 * sin(age * speed) + .20 * sin(age * speed * 1.73)) * suspended
    var sway := .006 if heavy else (.025 if paper else .014)
    offset.x += sway * sin(age * speed * .69) * suspended
    offset.z += sway * .65 * sin(age * speed * .91) * suspended
    var roll := (.012 if heavy else (.12 if paper else .045)) * sin(age * speed + phase) * suspended
    var pitch: float = float(entry.get("pitch", 0.0)) * rise
    pitch += (.008 if heavy else .035) * sin(age * speed * .83) * suspended
    var yaw: float = float(entry.get("turn", 0.0)) * rise
    yaw += (.012 if heavy else .055) * sin(age * speed * .57) * suspended
    # Rotate around the bound object's centre, preserving imported basis/scale.
    var pivot: Vector3 = props[entry.prop].offset
    var rotation_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, roll)
    var pose := rest
    pose.basis = rotation_basis * rest.basis
    pose.origin += offset + rest.basis * pivot - pose.basis * pivot
    return pose


func restore(prop: String, animate := true) -> void:
    var state: Dictionary = active[prop]
    if state.entry.id in ["board_memo", "book_double"]:
        if animate:
            var motion := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
            _returns[prop] = motion
            motion.tween_method(_place_insert.bind(prop), _insert_amount[prop], 0.0, .54) \
                .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
            motion.tween_callback(_finish_return.bind(prop))
        else:
            _finish_return(prop)
        active.erase(prop)
        return
    if state.entry.id == "station_open_dispatch":
        var dispatch := extras[state.entry.extra] as Field.DispatchCabinet
        if animate:
            dispatch.withdraw()
        else:
            dispatch.reset_visual()
        active.erase(prop)
        return
    if state.entry.id == "hall_wrong_turn":
        var sign := props[prop].node as Field.HallDirectionSign
        if animate:
            sign.withdraw()
        else:
            sign.reset_visual()
        active.erase(prop)
        return
    if state.entry.id == "maintenance_live_relay":
        var relay := extras[state.entry.extra] as Field.RelayThrow
        if animate:
            relay.withdraw()
        else:
            relay.reset_visual()
        active.erase(prop)
        return
    var node: Node3D = props[prop].node
    if animate and (state.entry.has("bob") or state.entry.has("offset") or state.entry.has("turn")
            or state.entry.has("scale") or node is Light3D):
        _return_to_baseline(prop, node, .34 if state.entry.id == "mug_slide" else .50)
    else:
        _finish_return(prop)
    if state.entry.has("extra"):
        if animate and state.entry.id == "hall_second_lift":
            (extras[state.entry.extra] as Field.FalseLift).withdraw()
        elif animate and state.entry.id == "station_departures":
            (extras[state.entry.extra] as Field.DepartureCorrection).withdraw()
        else:
            extras[state.entry.extra].hide()
    if state.entry.id == "maintenance_return_flow":
        var conduit := node as Field.ConduitFlow
        if animate:
            conduit.withdraw()
        else:
            conduit.reset_visual()
    var effect: int = state.entry.get("effect", -1)
    _toggle_effect(effect, false)
    if effect == Effect.RAIN_UPWARD:
        _window_weather.restore_rain(animate)
    elif effect == Effect.CITY_PATTERN:
        _window_weather.restore_city(animate)
    active.erase(prop)


func _return_to_baseline(prop: String, node: Node3D, duration: float) -> void:
    var rest: Dictionary = _baseline[prop]
    var motion := node.create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
        .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _returns[prop] = motion
    if node is Light3D:
        motion.tween_property(node, "light_energy", rest.energy, duration)
        motion.tween_property(node, "light_color", rest.color, duration)
        var surface: Dictionary = props[prop].get("surface", {})
        if not surface.is_empty():
            var source: StandardMaterial3D = surface.source
            motion.tween_property(surface.alternate, "albedo_color", source.albedo_color, duration)
            motion.tween_property(surface.alternate, "emission", source.emission, duration)
            motion.tween_property(surface.alternate, "emission_energy_multiplier", source.emission_energy_multiplier, duration)
    else:
        motion.tween_property(node, "transform", rest.pose, duration)
    motion.chain().tween_callback(_finish_return.bind(prop))


func _finish_return(prop: String) -> void:
    if _returns.has(prop):
        _returns[prop].kill()
        _returns.erase(prop)
    var node: Node3D = props[prop].node
    var rest: Dictionary = _baseline[prop]
    if rest.has("insert"):
        _place_insert(0.0, prop)
        (rest.insert as Node3D).hide()
    node.transform = rest.pose
    node.visible = rest.visible
    if node is Light3D:
        node.light_color = rest.color
        node.light_energy = rest.energy
    var surface: Dictionary = props[prop].get("surface", {})
    if not surface.is_empty():
        _set_light_surface(surface, surface.original)


func _set_light_surface(surface: Dictionary, material: Material) -> void:
    var mesh: MeshInstance3D = surface.node
    if surface.index >= 0:
        mesh.set_surface_override_material(surface.index, material)
    else:
        mesh.material_override = material


func _toggle_effect(effect: int, enabled: bool) -> void:
    match effect:
        Effect.CLOCK_REVERSE:
            _dressing.set_clock_reverse(enabled)
        Effect.CRT_INVERTED:
            _dressing.set_feed_inverted(enabled)
        Effect.RAIN_UPWARD:
            if enabled:
                _window_weather.reset_visual()
            _rain.set_shader_parameter("upward", enabled)
        Effect.CITY_PATTERN:
            if enabled:
                _window_weather.reset_visual()
            _city.set_synchronized_lights(enabled)


func reset() -> void:
    for prop: String in active.keys():
        restore(prop, false)
    for prop: String in _returns.keys():
        _finish_return(prop)
    _window_weather.reset_visual()
    if props.has("lift_conduit"):
        (props.lift_conduit.node as Field.ConduitFlow).reset_visual()
    if props.has("hall_sign"):
        (props.hall_sign.node as Field.HallDirectionSign).reset_visual()
    var dispatch := extras.get("dispatch_motion") as Field.DispatchCabinet
    if dispatch:
        dispatch.reset_visual()
    var phantom := extras.get("hall_false_lift") as Field.FalseLift
    if phantom:
        phantom.reset_visual()
    var correction := extras.get("departure_copy") as Field.DepartureCorrection
    if correction:
        correction.reset_visual()
    var relay := extras.get("relay_live") as Field.RelayThrow
    if relay:
        relay.reset_visual()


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
    _field_props.clear()
    _field_extras.clear()
    location = Stops.HUB


func add_field_extra(id: String, node: Node3D) -> void:
    extras[id] = node
    _field_extras.append(id)
    node.hide()


func bind_light_surface(prop: String, mesh: MeshInstance3D, surface_index := -1) -> void:
    var source := mesh.get_active_material(maxi(0, surface_index)) as StandardMaterial3D
    if not source:
        return
    var original := mesh.get_surface_override_material(surface_index) if surface_index >= 0 else mesh.material_override
    props[prop]["surface"] = {
        "node": mesh, "index": surface_index, "original": original, "source": source, "alternate": source.duplicate(),
    }


func point(prop: String) -> Vector3:
    return props[prop].node.to_global(props[prop].offset)


func aimed_prop(camera: Camera3D) -> String:
    var origin := camera.global_position
    var eye := _player.camera.global_position
    var forward := -camera.global_basis.z
    var orbit := camera != _player.camera
    var reach := 4.2
    var max_depth := reach + origin.distance_to(eye)
    var space := get_world_3d().direct_space_state
    var best := INF
    var selected := ""
    for prop: String in props:
        if props[prop].location != location:
            continue
        if prop == "clerk" and not active.has(prop):
            continue
        var current := point(prop)
        var alternate := current
        if active.has(prop):
            var entry: Dictionary = active[prop].entry
            if entry.get("extra") == "book_copy":
                alternate = extras.book_copy.to_global(props.book.offset)
            elif prop == "dispatch_door" or entry.get("hide", false):
                alternate = _baseline[prop].point
        for index in (1 if current == alternate else 2):
            var at := current if index == 0 else alternate
            if orbit and eye.distance_squared_to(at) > reach * reach:
                continue
            var offset := at - origin
            var depth := offset.dot(forward)
            var miss := (offset - depth * forward).length()
            if depth < .05 or depth > max_depth or miss > props[prop].radius:
                continue
            var rank := miss / depth + depth * .009
            if rank >= best:
                continue
            var surface_margin: float = maxf(.32, props[prop].radius)
            _aim_ray.from = origin
            _aim_ray.to = at
            var hit := space.intersect_ray(_aim_ray)
            if not hit.is_empty() and hit.position.distance_to(at) > surface_margin:
                continue
            if orbit:
                _aim_ray.from = eye
                hit = space.intersect_ray(_aim_ray)
                if not hit.is_empty() and hit.position.distance_to(at) > surface_margin:
                    continue
            best = rank
            selected = prop
    return selected
