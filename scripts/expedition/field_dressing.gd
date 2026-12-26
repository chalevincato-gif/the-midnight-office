extends RefCounted

const Detail = preload("res://scripts/world_detail.gd")
const Production = preload("res://scripts/midnight/production_assets.gd")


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
    var return_bay: Transform3D = level._wall(Vector2i(3, 10), Vector2i(0, 1), 1.04, .15)
    var trim := Detail.box(level, return_bay * Vector3(0, -.89, 0), Vector3(1.56, .14, .035), brass)
    trim.basis = return_bay.basis
    var tray := Detail.box(level, west * Vector3(0, -.29, -.07), Vector3(.45, .055, .14), green)
    tray.basis = west.basis
    Detail.box(tray, Vector3(-.08, .031, -.012), Vector3(.20, .009, .089), enamel)
    Detail.box(tray, Vector3(.129, .035, -.014), Vector3(.107, .009, .009), brass).rotation.y = -.22
    # Mount the notice beside the lift approach, on the wall of a walkable cell.
    var notice: Transform3D = level._wall(Vector2i(4, 10), Vector2i(0, -1), 1.48, .15)
    var cleaning := _plate(level, notice, "NIGHT CLEANING\nSIGN AFTER ROUND",
        Vector2(.72, .43), green, enamel, .00265)
    Detail.box(cleaning, Vector3(0, .175, -.044), Vector3(.13, .025, .018), brass)
    if not Production.prop(cleaning, "hall-phone", Vector3(-.62, -.24, -.11), PI):
        _service_phone(cleaning, green, brass)
    Production.prop(cleaning, "hall-junction", Vector3(.64, -.13, -.095), PI)
    var conduit := Detail.finish(Color("#77785f"))
    Detail.box(cleaning, Vector3(.64, .38, -.048), Vector3(.029, .74, .030), conduit)
    for y: float in [.13, .47, .72]:
        Detail.box(cleaning, Vector3(.64, y, -.055), Vector3(.071, .025, .029), green)
    Detail.box(cleaning, Vector3(.64, .76, -.049), Vector3(.19, .039, .04), conduit)
    _plate(level, notice.translated_local(Vector3(0, -.39, 0)), "04 / NIGHT SERVICE",
        Vector2(.56, .105), green, enamel, .00140)
    var trolley_at := northeast * Vector3(-.70, -1.92, -.41)
    var trolley := Production.prop(level, "hall-trolley", trolley_at, northeast.basis.get_euler().y + PI)
    if trolley:
        trolley.scale = Vector3.ONE * .74
        Detail.collider(level._shell, trolley_at + Vector3.UP * .51, Vector3(.47, 1.02, .51))


static func utility(level: Node3D) -> void:
    var steel := Detail.finish(Color("#4c5552"))
    var enamel := Detail.finish(Color("#b49a63"))
    var north: Transform3D = level._wall(Vector2i(4, 1), Vector2i(0,-1), 1.44, .152)
    _plate(level, north.translated_local(Vector3(1.15, 0, 0)), "STORES ISSUE\nFUSES  /  INSULATED WIRE", Vector2(.71, .42), steel, enamel)
    _collection(level, "service_inventory", "Read the electrical stores inventory",
        north * Vector3(1.15, 0, -.076), Vector3(.70, .46, .14))
    var point: Vector3 = north * Vector3(-1.28, -1.44, -.35)
    var cart := _cart(level, point, steel)
    _test_meter(cart, steel, enamel)
    var cable := Detail.finish(Color("#8b553b"))
    for offset: float in [.043, .153, .263]:
        var spool := Detail.cylinder(cart, Vector3(offset, .842, .145),
            .042, .074, cable)
        spool.rotation.z = PI / 2
        for end: float in [-.033, .033]:
            Detail.cylinder(spool, Vector3(0, end, 0), .049, .012, steel)
    for cell: Vector2i in [Vector2i(3, 5), Vector2i(3, 3)]:
        var wall: Transform3D = level._wall(cell, Vector2i(1, 0), 1.70, .145)
        _plate(level, wall, "←   R-04 RELAY BAY", Vector2(.88, .20), steel, enamel)
    var meter_wall := _plate(level, north.translated_local(Vector3(.38, -.24, 0)),
        "R-04", Vector2(.32, .18), steel, enamel)
    Production.prop(meter_wall, "maintenance-gauge", Vector3(0, .10, -.11), PI)
    var motor_at := north * Vector3(1.04, -1.44, -.43)
    if Production.prop(level, "maintenance-motor", motor_at, north.basis.get_euler().y + PI):
        Detail.collider(level._shell, motor_at + Vector3.UP * .18, Vector3(.42, .36, .34))
    _wiring_diagram(level, north.translated_local(Vector3(1.16, -.52, 0)), steel, enamel)
    var isolator := _plate(level, north.translated_local(Vector3(-.42, .17, 0)),
        "R-04   /   440 V", Vector2(.38, .29), steel, Detail.finish(Color("#726e58")))
    var rubber := Detail.finish(Color("#302d29"))
    var handle := Detail.finish(Color("#9e573e"))
    Detail.box(isolator, Vector3(0, -.046, -.062), Vector3(.095, .090, .05), rubber)
    Detail.box(isolator, Vector3(0, -.071, -.10), Vector3(.058, .084, .035), handle).rotation.x = -.32
    for x: float in [-.11, .11]:
        Detail.box(isolator, Vector3(x, -.29, -.042), Vector3(.027, .31, .029), rubber)
        Detail.box(isolator, Vector3(x, -.16, -.047), Vector3(.059, .035, .043), steel)
    Detail.box(isolator, Vector3(0, -.467, -.041), Vector3(.31, .041, .068), steel)
    Detail.box(isolator, Vector3(.30, -.467, -.038), Vector3(.29, .032, .040), rubber)


static func station(landing: Node3D) -> void:
    var wood := Detail.finish(Color("#57382c"))
    var green := Detail.finish(Color("#4c6053"))
    var paper := Detail.finish(Color("#dfc99d"))
    _platform_poster(landing, wood, paper)
    _station_print(landing, wood, paper)
    var board := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(5.378, 1.58, 5.23))
    _plate(landing, board, "BOOKING OFFICE\nCLOSING NOTICE", Vector2(.64, .42), green, paper)
    _collection(landing, "booking_notice", "Read the booking office notice",
        board * Vector3(0, 0, -.063), Vector3(.13, .45, .68))
    var waiting := Transform3D(Basis.IDENTITY, Vector3(-3.85, 1.78, -.205))
    _plate(landing, waiting, "WAITING AREA", Vector2(.58, .19), green, paper)
    _plate(landing, waiting.translated_local(Vector3(0, -.25, 0)), "KEEP THE PLATFORM CLEAR",
        Vector2(.58, .11), wood, paper, .00130)
    # The printed sheet lists regular services from the departure board.
    # Leave the doorway clear and keep the two displays visually distinct.
    var timetable := Transform3D(Basis.IDENTITY, Vector3(2.08, 1.72, -.177))
    _plate(landing, timetable, "NIGHT SERVICES\n02:17  SPECIAL\n05:36  FIRST UP",
        Vector2(.88, .60), green, paper, .00265)
    var luggage := Vector3(-4.20, .18, -.82)
    var valise := Production.prop(landing, "station-valise", luggage - Vector3.UP * .16, -.12)
    if valise:
        valise.scale = Vector3.ONE * .76
        Detail.collider(landing._shell, luggage + Vector3.UP * .07, Vector3(.31, .47, .21))
    else:
        Detail.box(landing, luggage, Vector3(.38, .32, .20), wood)
        for x: float in [-.12, .12]:
            Detail.box(landing, luggage + Vector3(x, .004, -.004), Vector3(.026, .329, .214), green)
        Detail.box(landing, luggage + Vector3(0, .193, 0), Vector3(.096, .020, .024), wood)
        Detail.collider(landing._shell, luggage, Vector3(.38, .33, .21))
    var crates := Node3D.new()
    crates.position = Vector3(12.68, 0, -.40)
    landing.add_child(crates)
    for x: float in [0.0, .45]:
        Detail.box(crates, Vector3(x, .205, 0), Vector3(.39, .41, .45), wood)
        for offset: float in [-.158, .158]:
            Detail.box(crates, Vector3(x + offset, .211, -.238), Vector3(.047, .41, .022), green)
    Detail.collider(landing._shell, Vector3(12.90, .205, -.40), Vector3(.86, .41, .45))
    Production.prop(crates, "station-lantern", Vector3(.45, .411, -.02), PI)
    _railway_background(landing)


static func _wiring_diagram(parent: Node3D, at: Transform3D, steel: Material, enamel: Material) -> void:
    var panel := Node3D.new()
    panel.transform = at
    parent.add_child(panel)
    Detail.box(panel, Vector3.ZERO, Vector3(.62, .40, .027), steel)
    Detail.box(panel, Vector3(0, 0, -.019), Vector3(.579, .36, .013), enamel)
    Detail.sign(panel, Vector3(0, .127, -.028), "RELAY FEED", Color("#342e25"), .00137, PI)
    var ink := Detail.finish(Color("#514942"))
    Detail.box(panel, Vector3(0, -.015, -.029), Vector3(.44, .006, .002), ink)
    for x: float in [-.16, .0, .16]:
        Detail.box(panel, Vector3(x, -.04, -.031), Vector3(.006, .125, .003), ink)
        Detail.cylinder(panel, Vector3(x, -.097, -.033), .013, .005, ink).rotation.x = PI / 2
    Detail.sign(panel, Vector3(0, -.139, -.031), "R-04     /     04", Color("#342e25"), .00098, PI)


static func _platform_poster(landing: Node3D, frame: Material, paper: Material) -> void:
    var pose := Transform3D(Basis.IDENTITY, Vector3(6.39, 1.86, -.177))
    var poster := _plate(landing, pose, "", Vector2(.83, .60), frame, paper)
    var rail := Detail.finish(Color("#4e675a"))
    Detail.box(poster, Vector3(0, .068, -.038), Vector3(.70, .24, .004), rail)
    Detail.sign(poster, Vector3(0, .10, -.046), "LUGGAGE", Color("#e5d4b0"), .0032, PI)
    Detail.sign(poster, Vector3(0, -.121, -.044), "Please keep your receipt", Color("#392c25"), .0019, PI)


static func _railway_background(landing: Node3D) -> void:
    var distant := Node3D.new()
    distant.name = "DistantRailway"
    landing.add_child(distant)
    var masonry := StandardMaterial3D.new()
    masonry.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    masonry.albedo_color = Color("#252934")
    var roof := masonry.duplicate() as StandardMaterial3D
    roof.albedo_color = Color("#1a202c")
    var glass := masonry.duplicate() as StandardMaterial3D
    glass.albedo_color = Color("#6a5643")
    var horizon := Production.asset("railway-panorama", "jpg") as Texture2D
    if horizon:
        var card := QuadMesh.new()
        card.size = Vector2(67, 14)
        Detail._mesh(distant, Vector3(4.0, 4.2, -34.0), card, Production.horizon(horizon, Color("#b5bacb")))
    # Buildings sit beyond the track fence, at separate depths.
    for building: Array in [[-5.4, -15.2, 6.2, 5.8], [3.1, -12.7, 5.9, 5.0], [13.0, -18.4, 8.6, 6.6]]:
        var x: float = building[0]
        var z: float = building[1]
        var width: float = building[2]
        var height: float = building[3]
        Detail.box(distant, Vector3(x, height * .5 - .65, z), Vector3(width, height, 3.8), masonry)
        for slope: float in [-1, 1]:
            Detail.box(distant, Vector3(x, height - .24, z + slope), Vector3(width + .32, .15, 2.24), roof).rotation.x = slope * .34
        Detail.box(distant, Vector3(x - width * .29, height + .30, z - .43), Vector3(.48, 1.1, .58), masonry)
        for offset: float in [-1.08, -.12]:
            Detail.box(distant, Vector3(x + offset, height - 1.05, z + 1.91), Vector3(.39, .51, .023), glass)
        Detail.box(distant, Vector3(x, height - .47, z + 1.96), Vector3(width + .15, .14, .12), roof)
        for offset: float in [-.30, .24]:
            var sash := Vector3(x + width * offset, height - 1.12, z + 1.94)
            Detail.box(distant, sash, Vector3(.50, .69, .036), roof)
            Detail.box(distant, sash + Vector3(0, 0, .024), Vector3(.32, .51, .017), masonry)
            Detail.box(distant, sash + Vector3(0, .10, .034), Vector3(.31, .014, .010), roof)
    var signal_post := Vector3(12.1, 0, -12.35)
    Detail.box(distant, signal_post + Vector3(0, 1.36, 0), Vector3(.091, 3.25, .091), roof)
    Detail.box(distant, signal_post + Vector3(-.24, 2.64, 0), Vector3(.56, .11, .12), masonry)
    var lens := glass.duplicate() as StandardMaterial3D
    lens.albedo_color = Color("#a24f34")
    Detail.box(distant, signal_post + Vector3(-.49, 2.64, .067), Vector3(.082, .073, .02), lens)


static func _service_phone(notice: Node3D, green: Material, brass: Material) -> void:
    var phone := Node3D.new()
    phone.name = "ServiceTelephone"
    phone.position = Vector3(-.62, -.03, -.040)
    notice.add_child(phone)
    var bakelite := Detail.finish(Color("#292b24"))
    Detail.box(phone, Vector3.ZERO, Vector3(.28, .40, .12), bakelite)
    Detail.box(phone, Vector3(0, 0, -.064), Vector3(.245, .36, .021), green)
    for x: float in [-.066, .066]:
        Detail.cylinder(phone, Vector3(x, .121, -.082), .049, .035, brass).rotation.x = PI / 2
    Detail.cylinder(phone, Vector3(.035, -.024, -.083), .078, .024, bakelite).rotation.x = PI / 2
    Detail.cylinder(phone, Vector3(.035, -.024, -.099), .068, .009, brass).rotation.x = PI / 2
    for digit: int in range(10):
        var angle := digit * TAU / 10.0
        var point := Vector3(.035 + cos(angle) * .052, -.024 + sin(angle) * .052, -.105)
        Detail.cylinder(phone, point, .009, .008, bakelite).rotation.x = PI / 2
    Detail.box(phone, Vector3(-.15, -.024, -.113), Vector3(.036, .205, .047), bakelite)
    for y: float in [-.134, .089]:
        Detail.cylinder(phone, Vector3(-.15, y, -.112), .033, .045, bakelite).rotation.x = PI / 2
    Detail.sign(phone, Vector3(.014, -.143, -.083), "LIFT 04", Color("#ded0a2"), .00090, PI)


static func _test_meter(cart: Node3D, steel: Material, enamel: Material) -> void:
    var meter := Node3D.new()
    meter.name = "RelayTestMeter"
    meter.position = Vector3(-.15, .792, .006)
    meter.rotation.y = .12
    cart.add_child(meter)
    var rubber := Detail.finish(Color("#38302a"))
    Detail.box(meter, Vector3(0, .066, 0), Vector3(.30, .132, .236), rubber)
    Detail.box(meter, Vector3(0, .079, .121), Vector3(.274, .098, .008), steel)
    Detail.box(meter, Vector3(-.045, .089, .128), Vector3(.125, .055, .005), enamel)
    for tick: int in range(7):
        var x := -.095 + .016 * tick
        Detail.box(meter, Vector3(x, .101, .132), Vector3(.003, .011, .002), rubber)
    Detail.box(meter, Vector3(-.043, .088, .133), Vector3(.002, .048, .002), rubber).rotation.z = -.49
    Detail.cylinder(meter, Vector3(.075, .085, .132), .025, .016, rubber).rotation.x = PI / 2
    Detail.sign(meter, Vector3(0, .143, .052), "R-04", Color("#e4cca0"), .001).rotation.x = -PI / 2
    for x: float in [-.05, .05]:
        Detail.box(meter, Vector3(x, .148, -.059), Vector3(.016, .037, .021), steel)
    Detail.box(meter, Vector3(0, .167, -.059), Vector3(.106, .017, .021), rubber)


static func _station_print(landing: Node3D, wood: Material, paper: Material) -> void:
    var frame := Node3D.new()
    frame.position = Vector3(3.08, 1.86, -.177)
    landing.add_child(frame)
    Detail.box(frame, Vector3.ZERO, Vector3(.83, .60, .035), wood)
    Detail.box(frame, Vector3(0, 0, -.025), Vector3(.77, .54, .015), paper)
    var photo := MeshInstance3D.new()
    var card := QuadMesh.new()
    card.size = Vector2(.702, .408)
    photo.mesh = card
    var emulsion := StandardMaterial3D.new()
    var photograph := Production.asset("station-print", "jpg") as Texture2D
    emulsion.albedo_texture = photograph if photograph else preload("res://assets/textures/passage_atlas/marrow_fen_platform.jpg")
    emulsion.albedo_color = Color("#d0af85")
    emulsion.roughness = 1.0
    photo.material_override = emulsion
    photo.position = Vector3(0, .039, -.036)
    photo.rotation.y = PI
    photo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    frame.add_child(photo)
    Detail.sign(frame, Vector3(0, -.218, -.043), "Marrow Fen Station", Color("#392c25"), .0021, PI)


static func _plate(parent: Node3D, pose: Transform3D, copy: String, size: Vector2,
        frame: Material, paper: Material, text_size := .00175) -> Node3D:
    var plate := Node3D.new()
    plate.transform = pose
    parent.add_child(plate)
    Detail.box(plate, Vector3.ZERO, Vector3(size.x, size.y, .035), frame)
    Detail.box(plate, Vector3(0, 0, -.025), Vector3(size.x - .034, size.y - .025, .015), paper)
    if size.y > .29:
        for y: float in [-1, 1]:
            Detail.box(plate, Vector3(0, y * (size.y * .5 - .052), -.035), Vector3(size.x - .055, .013, .012), frame)
    Detail.sign(plate, Vector3(0, 0, -.049), copy, Color("#342e25"), text_size, PI)
    return plate


static func _collection(parent: Node3D, id: String, prompt: String, position: Vector3, size: Vector3) -> void:
    var target := Detail.target(parent, "field_collection", position, size)
    target.set_meta("caption", prompt)
    target.set_meta("observation", id)
    parent.targets[id] = target


static func _cart(level: Node3D, at: Vector3, steel: Material) -> Node3D:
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
    Detail.box(cart, Vector3(.213, .817, -.034), Vector3(.16, .045, .25), steel)
    Detail.collider(level._shell, at + Vector3(0, .39, 0), Vector3(.73, .78, .45))
    return cart
