extends RefCounted

const Stops = preload("res://scripts/expedition/destinations.gd")
const Detail = preload("res://scripts/world_detail.gd")
const Landing = preload("res://scripts/expedition/expedition_landing.gd")
const Lift = preload("res://scripts/expedition/service_lift.gd")
const Level = preload("res://scripts/expedition/expedition_level.gd")
const CATALOGUE: Array[Dictionary] = [
    {"id":"hall_wrong_turn", "location":Stops.YELLOW, "prop":"hall_sign", "name":"The corridor sign points below the building.", "extra":"hall_sign_copy"},
    {"id":"hall_second_lift", "location":Stops.YELLOW, "prop":"hall_wall", "name":"A second Lift 04 has appeared in a solid wall.", "extra":"hall_false_lift"},
    {"id":"hall_violet_light", "location":Stops.YELLOW, "prop":"hall_light", "name":"A fluorescent fixture is breathing violet.", "pulse":true, "color":Color("#b36dff")},
    {"id":"maintenance_return_flow", "location":Stops.UTILITY, "prop":"lift_conduit", "name":"The return feed is carrying power backwards.", "extra":"conduit_flow", "travel":Vector3(0,0,-1.55)},
    {"id":"maintenance_live_relay", "location":Stops.UTILITY, "prop":"return_relay", "name":"The isolated relay is throwing itself.", "pitch":-1.18, "extra":"relay_live"},
    {"id":"maintenance_cart_float", "location":Stops.UTILITY, "prop":"stores_cart", "name":"The stores trolley has left the floor.", "offset":Vector3(0,.68,0), "bob":.09, "turn":.42},
    {"id":"station_departures", "location":Stops.PLATFORM, "prop":"departure_board", "name":"Every train is now arriving yesterday.", "extra":"departure_copy"},
    {"id":"station_ticket_float", "location":Stops.PLATFORM, "prop":"platform_ticket", "name":"The platform ticket is floating above the bench.", "offset":Vector3(0,.83,-.32), "bob":.12, "turn":.18, "pitch":.96},
    {"id":"station_open_dispatch", "location":Stops.PLATFORM, "prop":"dispatch_door", "name":"The locked dispatch cabinet is opening itself.", "turn":-1.48},
]


static func bind(manager: Node3D, landing: Landing, stop: String) -> void:
    match stop:
        Stops.YELLOW:
            _yellow(manager, landing as Level)
        Stops.UTILITY:
            _utility(manager, landing as Level)
        Stops.PLATFORM:
            _station(manager, landing)


static func _yellow(manager: Node3D, level: Level) -> void:
    var sign: Node3D = level.shift_props.hall_sign
    manager._bind("hall_sign", sign, Vector3(0,0,-.05), .65)
    var copy := _at(sign, Vector3(0,0,-.078), PI)
    _notice(copy, Vector2(1.19,.24), "B1   ↓   BELOW THIS FLOOR", Color("#85392b"), .00175)
    manager.add_field_extra("hall_sign_copy", copy)

    var wall_pose := level._wall(Vector2i(8,10), Vector2i(0,-1), 0.0, .21)
    var wall := _at(level, wall_pose.origin, wall_pose.basis.get_euler().y)
    manager._bind("hall_wall", wall, Vector3(0,1.30,-.14), .68)
    var phantom := Lift.ART.instantiate() as Node3D
    wall.add_child(phantom)
    Detail.sign(phantom, Vector3(0,2.26,-.082), "04", Color("#392b17"), .0021, PI)
    manager.add_field_extra("hall_false_lift", phantom)

    var lamp: Light3D = level.shift_props.hall_light
    manager._bind("hall_light", lamp, Vector3(0,.09,0), .69)
    manager.bind_field_surface("hall_light", level.shift_props.hall_diffuser, _glow(Color("#d68dff")))


static func _utility(manager: Node3D, level: Level) -> void:
    var pipe := _at(level, level.center(Vector2i(3,5)) + Vector3(0,2.39,0))
    manager._bind("lift_conduit", pipe, Vector3.ZERO, .74)
    var flow := _at(pipe, Vector3.ZERO)
    var cyan := _glow(Color("#6af6da"))
    # Arrowheads sit flush with the underside and make the direction legible.
    for index in 3:
        for side: float in [-1.0, 1.0]:
            var arm := Detail.box(flow, Vector3(side * .035,-.048,index * .43 - .36), Vector3(.027,.015,.15), cyan)
            arm.rotation.y = side * .61
    manager.add_field_extra("conduit_flow", flow)

    var lever: Node3D = level.shift_props.return_relay
    manager._bind("return_relay", lever, Vector3.ZERO, .43)
    var live := _at(lever.get_parent(), Vector3(0,-.36,-.126), PI)
    _notice(live, Vector2(.49,.17), "LIVE\nBREAKER OPEN", Color("#ab3f25"), .00165)
    manager.add_field_extra("relay_live", live)

    manager._bind("stores_cart", level.shift_props.stores_cart, Vector3(0,.54,0), .40)


static func _station(manager: Node3D, landing: Landing) -> void:
    var board: Node3D = landing.shift_props.departure_board
    manager._bind("departure_board", board, Vector3.ZERO, .88)
    var copy := _at(board, Vector3(0,.012,.075))
    _notice(copy, Vector2(2.72,1.14), "ALL TRAINS ARRIVE\nYESTERDAY", Color("#7c3241"), .0043)
    manager.add_field_extra("departure_copy", copy)

    manager._bind("platform_ticket", landing.shift_props.platform_ticket, Vector3.ZERO, .29)
    manager._bind("dispatch_door", landing.shift_props.dispatch_door, Vector3(-.26,.94,.63), .62)


static func _at(parent: Node3D, position: Vector3, yaw := 0.0) -> Node3D:
    var node := Node3D.new()
    node.position = position
    node.rotation.y = yaw
    parent.add_child(node)
    return node


static func _notice(parent: Node3D, size: Vector2, text: String, color: Color, font_size: float) -> void:
    Detail.box(parent, Vector3.ZERO, Vector3(size.x,size.y,.026), _glow(color))
    Detail.sign(parent, Vector3(0,0,.018), text, Color("#ffdfab"), font_size)


static func _glow(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = color
    return material
