extends RefCounted

const Detail = preload("res://scripts/world_detail.gd")


static func yellow(level: Node3D) -> void:
    var green := Detail.finish(Color("#444a39"))
    var enamel := Detail.finish(Color("#bfb18c"))
    var brass := Detail.finish(Color("#817152"))
    var west: Transform3D = level._wall(Vector2i(3, 8), Vector2i(-1, 0), 1.52, .144)
    _plate(level, west, "CLEANING ROUND\nSERVICE CORRIDOR", Vector2(.64, .39), green, enamel)
    _collection(level, "cleaning_round", "Read the cleaning round card", west * Vector3(0, -.015, -.045),
        Vector3(.10, .46, .70))
    var north: Transform3D = level._wall(Vector2i(2, 9), Vector2i(0,-1), 1.92, .146)
    level.shift_props["hall_sign"] = _plate(level, north, "01   /   SERVICE CORRIDOR", Vector2(1.18, .22), green, enamel)
    var kick := Detail.box(level, north * Vector3(0, -1.60, 0), Vector3(1.70, .20, .047), brass)
    kick.basis = north.basis
    var northeast: Transform3D = level._wall(Vector2i(10, 1), Vector2i(0,-1), 1.92, .146)
    _plate(level, northeast, "STAFF WORK POINT", Vector2(.94, .19), green, enamel)


static func utility(level: Node3D) -> void:
    var steel := Detail.finish(Color("#4c5552"))
    var enamel := Detail.finish(Color("#b49a63"))
    var wood := Detail.finish(Color("#6e5542"))
    var north: Transform3D = level._wall(Vector2i(4, 1), Vector2i(0,-1), 1.44, .152)
    _plate(level, north.translated_local(Vector3(1.15, 0, 0)), "STORES ISSUE\nFUSES  /  INSULATED WIRE", Vector2(.71, .42), steel, enamel)
    _collection(level, "service_inventory", "Read the electrical stores inventory",
        north * Vector3(1.15, 0, -.076), Vector3(.70, .46, .14))
    var point: Vector3 = north * Vector3(-1.28, -1.44, -.35)
    _cart(level, point, steel, wood)
    for cell: Vector2i in [Vector2i(3, 5), Vector2i(3, 3)]:
        var wall: Transform3D = level._wall(cell, Vector2i(1, 0), 1.70, .145)
        _plate(level, wall, "R-04   /   RETURN FEED", Vector2(.80, .20), steel, enamel)


static func station(landing: Node3D) -> void:
    var wood := Detail.finish(Color("#57382c"))
    var green := Detail.finish(Color("#4c6053"))
    var paper := Detail.finish(Color("#dfc99d"))
    for post: Array in [[3.08, "MARROW FEN\nMarket day services"], [6.39, "LUGGAGE\nPlease keep your receipt"]]:
        var pose := Transform3D(Basis.IDENTITY, Vector3(post[0], 1.86, -.177))
        _plate(landing, pose, post[1], Vector2(.83, .60), wood, paper)
    var board := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(5.378, 1.58, 5.23))
    _plate(landing, board, "BOOKING OFFICE\nCLOSING NOTICE", Vector2(.64, .42), green, paper)
    _collection(landing, "booking_notice", "Read the booking office notice",
        board * Vector3(0, 0, -.063), Vector3(.13, .45, .68))
    var crates := Node3D.new()
    crates.position = Vector3(12.68, 0, -.40)
    landing.add_child(crates)
    for x: float in [0.0, .45]:
        Detail.box(crates, Vector3(x, .205, 0), Vector3(.39, .41, .45), wood)
        for offset: float in [-.158, .158]:
            Detail.box(crates, Vector3(x + offset, .211, -.238), Vector3(.047, .41, .022), green)
    Detail.collider(landing._shell, Vector3(12.90, .205, -.40), Vector3(.86, .41, .45))


static func _plate(parent: Node3D, pose: Transform3D, copy: String, size: Vector2,
        frame: Material, paper: Material) -> Node3D:
    var plate := Node3D.new()
    plate.transform = pose
    parent.add_child(plate)
    Detail.box(plate, Vector3.ZERO, Vector3(size.x, size.y, .035), frame)
    Detail.box(plate, Vector3(0, 0, -.025), Vector3(size.x - .034, size.y - .025, .015), paper)
    if size.y > .29:
        for y: float in [-1, 1]:
            Detail.box(plate, Vector3(0, y * (size.y * .5 - .052), -.035), Vector3(size.x - .055, .013, .012), frame)
    Detail.sign(plate, Vector3(0, 0, -.049), copy, Color("#342e25"), .00175, PI)
    return plate


static func _collection(parent: Node3D, id: String, prompt: String, position: Vector3, size: Vector3) -> void:
    var target := Detail.target(parent, "field_collection", position, size)
    target.set_meta("caption", prompt)
    target.set_meta("observation", id)
    parent.targets[id] = target


static func _cart(level: Node3D, at: Vector3, steel: Material, wood: Material) -> void:
    var cart := Node3D.new()
    cart.position = at
    level.add_child(cart)
    level.shift_props["stores_cart"] = cart
    for y: float in [.23, .76]:
        Detail.box(cart, Vector3(0, y, 0), Vector3(.71, .067, .42), steel)
    for x: float in [-.30, .30]:
        for z: float in [-.17, .17]:
            Detail.box(cart, Vector3(x, .422, z), Vector3(.027, .68, .027), steel)
            Detail.cylinder(cart, Vector3(x, .077, z), .065, .035, steel).rotation.z = PI / 2
    Detail.box(cart, Vector3(-.14, .855, 0), Vector3(.31, .125, .26), wood)
    Detail.box(cart, Vector3(.213, .817, -.034), Vector3(.16, .045, .25), steel)
    Detail.collider(level._shell, at + Vector3(0, .39, 0), Vector3(.73, .78, .45))
