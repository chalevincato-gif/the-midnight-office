extends RefCounted

const Stops = preload("res://scripts/expedition/destinations.gd")
const Landing = preload("res://scripts/expedition/expedition_landing.gd")
const FalseLift = preload("res://scripts/midnight/false_lift.gd")
const DepartureCorrection = preload("res://scripts/midnight/departure_correction.gd")
const ConduitFlow = preload("res://scripts/midnight/conduit_flow.gd")
const RelayThrow = preload("res://scripts/midnight/relay_throw.gd")
const HallDirectionSign = preload("res://scripts/midnight/hall_direction_sign.gd")
const DispatchCabinet = preload("res://scripts/midnight/dispatch_cabinet.gd")
const Level = preload("res://scripts/expedition/expedition_level.gd")
const CATALOGUE: Array[Dictionary] = [
    {"id":"hall_wrong_turn", "location":Stops.YELLOW, "prop":"hall_sign", "name":"The corridor sign points below the building."},
    {"id":"hall_second_lift", "location":Stops.YELLOW, "prop":"hall_wall", "name":"A second Lift 04 has appeared in a solid wall.", "extra":"hall_false_lift"},
    {"id":"hall_violet_light", "location":Stops.YELLOW, "prop":"hall_light", "name":"A fluorescent fixture is breathing violet.", "color":Color("#b36dff")},
    {"id":"maintenance_return_flow", "location":Stops.UTILITY, "prop":"lift_conduit", "name":"The return feed is carrying power backwards."},
    {"id":"maintenance_live_relay", "location":Stops.UTILITY, "prop":"return_relay", "name":"The isolated relay is throwing itself.", "extra":"relay_live"},
    {"id":"maintenance_cart_float", "location":Stops.UTILITY, "prop":"stores_cart", "name":"The stores trolley has left the floor.", "offset":Vector3(0,.68,0), "bob":.09, "turn":.42},
    {"id":"station_departures", "location":Stops.PLATFORM, "prop":"departure_board", "name":"Every train is now arriving yesterday.", "extra":"departure_copy"},
    {"id":"station_ticket_float", "location":Stops.PLATFORM, "prop":"platform_ticket", "name":"The platform ticket is floating above the bench.", "offset":Vector3(0,.83,-.32), "bob":.12, "turn":.18, "pitch":.96},
    {"id":"station_open_dispatch", "location":Stops.PLATFORM, "prop":"dispatch_door", "name":"The locked dispatch cabinet is opening itself.", "extra":"dispatch_motion"},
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
    var original: Node3D = level.shift_props.hall_sign
    var sign := HallDirectionSign.new()
    sign.transform = original.transform
    original.get_parent().add_child(sign)
    sign.build(original)
    manager._bind("hall_sign", sign, Vector3(0,0,-.05), .65)

    var wall_pose := level._wall(Vector2i(8,10), Vector2i(0,-1), 0.0, .21)
    var wall := _at(level, wall_pose.origin, wall_pose.basis.get_euler().y)
    manager._bind("hall_wall", wall, Vector3(0,1.30,-.14), .68)
    var phantom := FalseLift.new()
    wall.add_child(phantom)
    phantom.build(level.shift_props.hall_return_sign, wall.basis.z)
    manager.add_field_extra("hall_false_lift", phantom)

    var lamp: Light3D = level.shift_props.hall_light
    manager._bind("hall_light", lamp, Vector3(0,.09,0), .69)
    manager.bind_light_surface("hall_light", level.shift_props.hall_diffuser)


static func _utility(manager: Node3D, level: Level) -> void:
    var lever: Node3D = level.shift_props.return_relay
    var mount := lever.get_parent().find_child("Switch bed", false, false) as MeshInstance3D
    var conduit := ConduitFlow.new()
    conduit.position = level.center(Vector2i(3,5)) + Vector3(0,2.39,0)
    level.add_child(conduit)
    conduit.build(mount)
    manager._bind("lift_conduit", conduit, Vector3.ZERO, .74)

    manager._bind("return_relay", lever, Vector3.ZERO, .43)
    var live := RelayThrow.new()
    lever.get_parent().add_child(live)
    live.bind(lever, level._relay_card)
    manager.add_field_extra("relay_live", live)

    manager._bind("stores_cart", level.shift_props.stores_cart, Vector3(0,.54,0), .40)


static func _station(manager: Node3D, landing: Landing) -> void:
    var board: Node3D = landing.shift_props.departure_board
    manager._bind("departure_board", board, Vector3.ZERO, .88)
    var correction := DepartureCorrection.new()
    board.add_child(correction)
    correction.position.y = .59
    var station_art := landing.get_node("StationArt")
    var stock := station_art.find_child("TicketHall_paper", true, false) as MeshInstance3D
    correction.build(stock.get_active_material(0))
    manager.add_field_extra("departure_copy", correction)

    manager._bind("platform_ticket", landing.shift_props.platform_ticket, Vector3.ZERO, .29)
    var door: Node3D = landing.shift_props.dispatch_door
    manager._bind("dispatch_door", door, Vector3(-.26,.94,.63), .62)
    var dispatch := DispatchCabinet.new()
    door.get_parent().add_child(dispatch)
    dispatch.bind(door)
    manager.add_field_extra("dispatch_motion", dispatch)


static func _at(parent: Node3D, position: Vector3, yaw := 0.0) -> Node3D:
    var node := Node3D.new()
    node.position = position
    node.rotation.y = yaw
    parent.add_child(node)
    return node
