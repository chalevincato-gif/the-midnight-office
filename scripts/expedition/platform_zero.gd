extends "res://scripts/expedition/expedition_landing.gd"

const WARM := Color("#ffd6a4")
const Dressing = preload("res://scripts/expedition/field_dressing.gd")
const Detail = preload("res://scripts/world_detail.gd")
const PLATFORM_LAMP := Color("#ffd39b")
const PALE := Color("#f2dbaa")
const INK := Color("#4c4135")
const SEALED_BARRIERS := [
    [Vector3(0,-.141,3.75), Vector3(11.2,.282,7.5)],
    [Vector3(4.3,-.29,-2.47), Vector3(19.8,.58,4.94)],
    [Vector3(10.4,-.14,2.2), Vector3(6.4,.28,4.4)],
    [Vector3(0,1.68,7.5), Vector3(11.2,3.36,.22)],
    [Vector3(-5.6,1.68,3.75), Vector3(.22,3.36,7.5)],
    [Vector3(5.6,1.68,3.75), Vector3(.22,3.36,7.5)],
    [Vector3(-3.55,1.67,0), Vector3(4.2,3.34,.22)],
    [Vector3(3.55,1.67,0), Vector3(4.2,3.34,.22)],
    [Vector3(6.4,1.55,0), Vector3(1.6,3.1,.28)],
    [Vector3(7.2,1.5,2.2), Vector3(.22,3,4.4)],
    [Vector3(13.6,1.5,2.2), Vector3(.22,3,4.4)],
    [Vector3(10.4,1.5,4.4), Vector3(6.4,3,.22)],
    [Vector3(7.68,1.5,0), Vector3(.96,3,.22)],
    [Vector3(11.68,1.5,0), Vector3(3.86,3,.22)],
    [Vector3(-5.6,.63,-2.45), Vector3(.28,1.26,4.94)],
    [Vector3(14.2,.63,-2.45), Vector3(.28,1.26,4.94)],
    [Vector3(4.3,.35,-4.97), Vector3(19.8,1.20,.15)],
    [Vector3(3.53,.55,1.47), Vector3(3.19,1.1,.86)],
    [Vector3(-3.58,.42,1.05), Vector3(1.82,.85,.45)],
    [Vector3(-3.48,.42,6.45), Vector3(1.82,.85,.45)],
    [Vector3(3.7,.43,-.47), Vector3(1.83,.86,.49)],
    [Vector3(-3.85,.43,-.47), Vector3(1.83,.86,.49)],
    [Vector3(9.37,.39,3.49), Vector3(2.45,.78,.84)],
    [Vector3(11.83,.60,3.89), Vector3(2.33,1.20,.75)],
    [Vector3(13.05,.905,2.26), Vector3(.74,1.81,1.29)],
]

var _cabinet_door: Node3D


func prepare_layout() -> void:
    if _shell:
        return
    _shell = StaticBody3D.new()
    _shell.name = "StationCollision"
    add_child(_shell)
    for part: Array in SEALED_BARRIERS:
        _collider(part[0], part[1])
    for x: float in [-4.8, -1.7, 1.75, 5.35, 8.45, 11.87, 13.6]:
        _collider(Vector3(x, 1.49, -3.46), Vector3(.18, 2.98, .18))
    _build_return_lift(Vector3(0, 0, 7.28))
    _cabinet_door = $StationArt.find_child("CabinetDoor", true, false)
    shift_props["platform_ticket"] = $StationArt.find_child("Platform_ticket", true, false)
    shift_props["dispatch_door"] = _cabinet_door
    _place_signs()
    _place_targets()
    _place_lights()
    Dressing.station(self)


func starting_point() -> Vector3:
    return to_global(Vector3(0, .023, 5.82))


func open_cabinet() -> void:
    _cabinet_door.rotation.y = -1.52
    targets["luggage_record"].set_meta("caption", "Read the dispatch ledger")


func _place_signs() -> void:
    _sign(self, "MARROW FEN", Vector3(0, 2.846, .213), 0, PALE, .0062)
    _sign(self, "N I G H T   D E P A R T U R E S", Vector3(-3.51, 2.458, .287), 0, PALE, .0035)
    shift_props["departure_board"] = _sign(self, "01:46     GOODS RELIEF         P. 2\n02:17     SPECIAL                  P. 0\n05:36     FIRST UP                  P. 1",
        Vector3(-3.51, 1.979, .293), 0, PALE, .0035)
    _sign(self, "DEPARTED", Vector3(-2.62, 1.54, .287), 0, Color("#f58d77"), .0027)
    _sign(self, "BOOKING OFFICE", Vector3(3.53, 2.19, 1.208), 0, PALE, .0044)
    _sign(self, "OFFICIAL PLAN", Vector3(-5.354, 2.10, 3.58), PI / 2, INK, .0034)
    _sign(self, "1   UP LINE\n2   DOWN LINE", Vector3(-5.348, 1.54, 3.59), PI / 2, INK, .0027)
    _sign(self, "STATION NOTICES", Vector3(5.388, 2.13, 5.25), -PI / 2, PALE, .0026)
    _sign(self, "04   /   OFFICE RETURN", Vector3(0, 2.69, 7.354), PI, PALE, .004)
    _sign(self, "PLATFORM 0", Vector3(1.06, 2.811, -.237), PI, PALE, .0045)
    _sign(self, "PLATFORM 0", Vector3(5.316,2.67,-2.61), -PI / 2, PALE, .0039)
    _sign(self, "PLATFORM 0", Vector3(5.384,2.67,-2.61), PI / 2, PALE, .0039)
    _sign(self, "SIGNAL ROOM   →", Vector3(10.84, 2.62, -.231), PI, PALE, .0037)
    _sign(self, "STARTER  /  DANGER", Vector3(11.91, 1.411, 4.088), PI, PALE, .0031)
    _sign(self, "D I S P A T C H", Vector3(12.676, 1.765, 2.26), -PI / 2, PALE, .0019)
    var return_card := Detail.box(self, Vector3(13.445, 1.93, 3.10),
        Vector3(.035, .24, 1.35), Detail.finish(Color("#253c3e")))
    _sign(return_card, "←   04  /  RETURN", Vector3(-.019, 0, 0), -PI / 2, PALE, .00225)
    _sign(self, "B R A K E   /   T H I R D", Vector3(6.23, .775, -5.014), 0, PALE, .0038)


func _place_targets() -> void:
    _target("timetable", "Read the departure sheet", "field_observation",
        Vector3(-3.51, 1.98, .35), Vector3(2.88, 1.21, .19))
    _target("station_map", "Inspect the official station plan", "field_observation",
        Vector3(-5.311, 1.76, 3.58), Vector3(.16, .91, 1.55))
    _target("stopped_clock", "Inspect the stopped clock", "field_observation",
        Vector3(-.51, 2.69, -.49), Vector3(.88, .93, .18))
    _target("platform_ticket", "Inspect the Platform 0 ticket", "field_observation",
        Vector3(3.69, .535, -.63), Vector3(.42, .24, .31))
    _target("signal_register", "Read the signal register", "field_observation",
        Vector3(9.39, .899, 3.05), Vector3(.69, .23, .39))
    _target("luggage_record", "Check the dispatch cabinet", "field_observation",
        Vector3(12.404, 1.18, 2.30), Vector3(.24, .69, .83))


func _place_lights() -> void:
    for point: Vector3 in [Vector3(-2.8, 2.76, 2.42), Vector3(2.84, 2.76, 2.42), Vector3(0, 2.76, 5.6)]:
        _light(point, WARM, 2.15, 7.5)
    for x: float in [-3.42, 0.0, 3.81, 7.41, 11.36]:
        _light(Vector3(x, 2.53, -2.03), PLATFORM_LAMP, 1.49, 5.15)
    _light(Vector3(9.9, 2.6, -5.7), Color("#8da5d8"), .59, 10.1)
    var rail_pool := _light(Vector3(1.8, 2.8, -5.7), Color("#9bafda"), .68, 10.1)
    rail_pool.name = "RailArrivalPool"
    _light(Vector3(10.3, 2.48, 2.2), WARM, 2.45, 6.2)
    _light(Vector3(10.26, 1.20, 3.55), Color("#ffc88e"), .62, 2.7)
