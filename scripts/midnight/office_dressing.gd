extends Node3D

const Detail = preload("res://scripts/world_detail.gd")
const Production = preload("res://scripts/midnight/production_assets.gd")
const Locale = preload("res://ui/game_locale.gd")
const Amenities = preload("res://scripts/office_amenities.gd")
const RASTER := preload("res://assets/materials/cctv_raster.gdshader")
const PICTURES := [
    preload("res://assets/textures/broken_display/corridor_clear.svg"),
    preload("res://assets/textures/broken_display/display_closed.svg"),
    preload("res://assets/textures/broken_display/repair_clear.svg"),
]
const WATCH_CLIPS := {
    0: preload("res://assets/production_30/hall-cctv.ogv"),
    2: preload("res://assets/production_30/station-cctv.ogv"),
}
const TYPEWRITER := preload("res://assets/production_30/office-typewriter.glb")
const TARGET_LAYER := 1 << 6
const PAPER := Color("#e4d0a6")
const INK := Color("#392f2b")
const WALNUT := Color("#544034")
const BRASS := Color("#b09257")
const CLOTH := Color("#52614e")
const RED := Color("#775042")
const NOTE_POINT := Vector3(.54,.869,.70)
const CRT_NORMAL_SIGNAL := Vector4(0.0, 0.0, 0.0, 1.0)
const CLOCK_STALL_AT := 1.15
const CLOCK_REVERSE_AT := 1.80
const CLOCK_RAMP_TIME := 1.35
const CLOCK_REVERSE_RATE := 1.65

var amenities: Amenities
var _audio: Node
var _hour: Node3D
var _minute: Node3D
var _second: Node3D
var clock_face: Node3D
var _elapsed := 43098.0
var _displayed_clock_time := -1.0
var _reversing := false
var _rewind_origin := 0.0
var _center_raster: ShaderMaterial
var _watch_video: VideoStreamPlayer
var _watch_screens: Array[MeshInstance3D]
var _watch_channel := -1
var _watch_check := 0.0
var _watch_take: Dictionary[int, int]
var _watch_alternates: Dictionary[int, Array]
var _crt_signal := CRT_NORMAL_SIGNAL
var _shelf_lamp: Light3D
var _shelf_energy := 0.0
var _note: MeshInstance3D
var _paper_motion: Tween
var _steam: Node3D
var _wisps: Array[MeshInstance3D] = []


func build(office: Node3D, audio: Node) -> void:
    _audio = audio
    _shelf_lamp = office.get_node("Lighting/SurveillanceShelfLight")
    _shelf_lamp.light_color = Color("#b9ded5")
    _shelf_energy = _shelf_lamp.light_energy
    # Put the brightest part of the filing lamp on its papers and leather blotter.
    var filing_lamp := office.get_node("Lighting/CaseworkTableLamp") as OmniLight3D
    filing_lamp.position += Vector3(-.076, -.095, .057)
    filing_lamp.light_color = Color("#ffe0a4")
    filing_lamp.light_energy = .84
    filing_lamp.omni_range = 1.71
    var stations := Node3D.new()
    stations.name = "AfterHoursTargets"
    add_child(stations)
    amenities = Amenities.new()
    add_child(amenities)
    amenities.build_after_hours(stations, filing_lamp)
    _paperwork(stations)
    _lounge()
    _reception()
    var archive_fill := OmniLight3D.new()
    archive_fill.name = "ArchiveCounterFill"
    archive_fill.position = Vector3(7.66, 2.33, 2.35)
    archive_fill.light_color = Color("#f5c999")
    archive_fill.light_energy = .56
    archive_fill.omni_range = 3.5
    add_child(archive_fill)
    _curtains(office.get_node("OfficeArt"))
    _catalogue(stations)
    _clock_face()
    _monitoring(office.get_node("CctvArt"))
    for area: Area3D in stations.get_children():
        area.collision_layer = TARGET_LAYER
    amenities.build_shift_archive(stations, office.player, _audio, TARGET_LAYER)


static func aim_interaction(player: DetectivePlayer) -> Area3D:
    return player.aimed_area(TARGET_LAYER, 2.55)


func instruction(id: String) -> String:
    match id:
        "night_desk_phone":
            return "Call the night desk"
        "office_radio":
            return "Switch off the radio" if _audio.radio_on else "Switch on the radio"
        "kettle":
            return amenities.kettle_prompt()
        "desk_lamp":
            return "Switch off the desk lamp" if amenities.desk_lamp_on() else "Switch on the desk lamp"
        "shift_note":
            return "Read the handover note"
        "courtyard_survey":
            return "Read the courtyard survey"
        "shift_archive":
            return "Open the shift ledger"
    return ""


func use(id: String) -> String:
    match id:
        "office_radio":
            _audio.play_cue("receiver")
            var enabled: bool = _audio.toggle_radio()
            amenities.set_radio(enabled)
            return "The late broadcast is on." if enabled else "The radio is quiet."
        "kettle":
            if amenities.tea_ready:
                amenities.use_tea()
                _audio.play_cue("pin")
                return "A cup for the night shift."
            amenities.boil(_audio)
            return "Kettle is warming"
        "desk_lamp":
            amenities.toggle_lamp()
            _audio.play_cue("pin", .88)
            return "The desk lamp is on." if amenities.desk_lamp_on() else "The desk lamp is off."
        "shift_note":
            _audio.play_cue("paper")
            if _paper_motion:
                _paper_motion.kill()
            _paper_motion = create_tween().set_trans(Tween.TRANS_SINE)
            _paper_motion.tween_property(_note, "rotation:x", -.22, .14)
            _paper_motion.tween_property(_note, "rotation:x", 0.0, .28)
            return "Spare key on the hook. I left the kettle full."
        "courtyard_survey":
            _audio.play_cue("paper")
            return "Survey file 04. The courtyard photograph is a reference for normal window lights."
    return ""


func settle_handover() -> void:
    if _paper_motion and _paper_motion.is_valid():
        _paper_motion.kill()
    _note.rotation.x = 0.0


func _paperwork(stations: Node3D) -> void:
    var folio := Vector3(.53,.851,.69)
    var card := Detail.box(self, folio, Vector3(.246,.003,.151), Detail.finish(PAPER))
    _note = card
    card.rotation.y = -.085
    var writing := Detail.sign(card, Vector3(0,.003,0), "NIGHT HANDOVER", INK, .00056)
    writing.rotation.x = -PI / 2
    writing.position.z = -.041
    for offset: float in [.002, .027, .052]:
        Detail.box(card, Vector3(-.016,.002,offset), Vector3(.155,.001,.002), Detail.finish(Color("#aa916e")))
    Detail.target(stations, "shift_note", NOTE_POINT, Vector3(.30,.075,.21))
    var machine := TYPEWRITER.instantiate() as Node3D
    machine.name = "HandoverTypewriter"
    machine.position = Vector3(-.20, .848, .48)
    machine.rotation.y = .22
    add_child(machine)
    for part: MeshInstance3D in machine.find_children("*", "MeshInstance3D", true, false):
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var phone := Production.prop(self, "office-phone", Vector3(.07, .851, .89), .30)
    if phone:
        Detail.target(stations, "night_desk_phone", phone.position + Vector3.UP * .10, Vector3(.25, .20, .20))
    Production.prop(self, "office-trays", Vector3(6.63, 1.151, .24), .10)

    var calendar := Node3D.new()
    add_child(calendar)
    calendar.position = Vector3(-4.157,1.54,-1.49)
    calendar.rotation.y = PI / 2
    Detail.box(calendar, Vector3.ZERO, Vector3(.254,.34,.012), Detail.finish(WALNUT))
    Detail.box(calendar, Vector3(0,-.008,.008), Vector3(.232,.303,.007), Detail.finish(PAPER))
    Detail.box(calendar, Vector3(0,.123,.015), Vector3(.232,.042,.006), Detail.finish(RED))
    Detail.sign(calendar, Vector3(0,.124,.020), "DECEMBER", PAPER, .00071)
    Detail.sign(calendar, Vector3(0,-.019,.017), "·   ·   ·   ·   ·   1   2\n 3   4   5   6   7   8   9\n10  11  12  13  14  15  16\n17  18  19  20  21  22  23\n24  25  26  27  28  29  30\n31   ·   ·   ·   ·   ·   ·", INK, .00049)
    Detail.cylinder(calendar, Vector3(0,.157,.018), .007, .007, Detail.finish(BRASS)).rotation.x = PI / 2


func _lounge() -> void:
    var palette := [Color("#656959"), Color("#555a4b"), Color("#737564")]
    var cloth := SurfaceTool.new()
    cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
    # A stitched throw follows the arm, then drapes over the front.
    var folds := [Vector2(-3.78,.744), Vector2(-3.55,.75), Vector2(-3.37,.721),
        Vector2(-3.30,.637), Vector2(-3.29,.47)]
    for strip in 12:
        var near := 2.275 + strip * .023
        for section in folds.size() - 1:
            var a: Vector2 = folds[section]
            var b: Vector2 = folds[section + 1]
            var rise := sin(strip * 1.6) * .013
            var next_rise := sin((strip + 1) * 1.6) * .013
            var points := [Vector3(a.x,a.y + rise,near), Vector3(b.x,b.y + rise,near),
                Vector3(a.x,a.y + next_rise,near + .023), Vector3(b.x,b.y + next_rise,near + .023)]
            for corner: int in [0,1,2,1,3,2]:
                cloth.set_color(palette[strip % palette.size()])
                cloth.add_vertex(points[corner])
    cloth.generate_normals()
    var textile := StandardMaterial3D.new()
    textile.cull_mode = BaseMaterial3D.CULL_DISABLED
    textile.vertex_color_use_as_albedo = true
    textile.roughness = .97
    Detail._mesh(self, Vector3.ZERO, cloth.commit(), textile)


func _reception() -> void:
    var marker := Node3D.new()
    add_child(marker)
    marker.position = Vector3(-2.16,1.74,3.76)
    marker.rotation.y = PI / 2
    Detail.box(marker, Vector3.ZERO, Vector3(.305,.134,.024), Detail.finish(WALNUT))
    Detail.box(marker, Vector3(0,0,.014), Vector3(.281,.111,.008), Detail.finish(BRASS))
    Detail.sign(marker, Vector3(0,.022,.021), "NIGHT OFFICE", INK, .00077)
    Detail.sign(marker, Vector3(0,-.030,.021), "RING ONCE", INK, .00051)
    var hook := Vector3(-2.105,1.223,4.68)
    Detail.box(self, hook, Vector3(.018,.23,.21), Detail.finish(WALNUT))
    for z: float in [-.052,.053]:
        Detail.box(self, hook + Vector3(.03,.036,z), Vector3(.062,.018,.028), Detail.finish(BRASS))
    var key := Detail.cylinder(self, hook + Vector3(.067,.007,.053), .023,.009, Detail.finish(BRASS))
    key.rotation.z = PI / 2
    Detail.box(self, hook + Vector3(.071,-.038,.056), Vector3(.012,.061,.014), Detail.finish(BRASS))
    Detail.box(self, hook + Vector3(.071,-.065,.069), Vector3(.014,.015,.027), Detail.finish(BRASS))
    var walnut := Detail.finish(WALNUT)
    var paper := Detail.finish(Color("#d6c6a1"))
    Detail.box(self, hook + Vector3(.10, -.214, .10), Vector3(.22, .034, .49), walnut)
    for i in 3:
        var sheet := Detail.box(self, hook + Vector3(.11, -.187 + i * .006, .12),
            Vector3(.14, .006, .19), paper)
        sheet.rotation.y = (i - 1) * .12
    var tag := Detail.box(self, hook + Vector3(.077, -.093, .058),
        Vector3(.015, .04, .067), Detail.finish(RED))
    tag.rotation.x = -.18
    Detail.sign(tag, Vector3(.008, 0, 0), "04", PAPER, .00066, PI / 2)
    Detail.cylinder(self, hook + Vector3(.157, -.161, -.032), .033, .038, Detail.finish(INK))
    Detail.cylinder(self, hook + Vector3(.157, -.132, -.032), .025, .027, walnut)


func _catalogue(stations: Node3D) -> void:
    var photograph := Production.asset("city-evidence", "jpg") as Texture2D
    if photograph:
        var mount := Node3D.new()
        mount.position = Vector3(8.866, 1.79, 2.35)
        mount.rotation.y = -PI / 2
        add_child(mount)
        Detail.box(mount, Vector3.ZERO, Vector3(.54, .40, .024), Detail.finish(WALNUT))
        Detail.box(mount, Vector3(0, 0, .014), Vector3(.495, .359, .006), Detail.finish(PAPER))
        var print_card := QuadMesh.new()
        print_card.size = Vector2(.453, .268)
        var emulsion := StandardMaterial3D.new()
        emulsion.albedo_texture = photograph
        emulsion.roughness = .95
        Detail._mesh(mount, Vector3(0, .024, .021), print_card, emulsion)
        Detail.sign(mount, Vector3(0, -.132, .022), "COURTYARD SURVEY", INK, .0012)
        Detail.target(stations, "courtyard_survey", mount.position + Vector3(-.23, 0, 0),
            Vector3(.16, .46, .71))
        var cork := Detail.finish(Color("#6e5035"))
        var pin := Detail.finish(BRASS)
        var evidence := Node3D.new()
        evidence.name = "EvidenceBoardDressing"
        mount.add_child(evidence)
        Detail.box(evidence, Vector3(.03, .037, -.026), Vector3(1.12, .72, .022), Detail.finish(WALNUT))
        Detail.box(evidence, Vector3(.03, .037, -.014), Vector3(1.08, .685, .015), cork)
        for slip: Vector3 in [Vector3(-.372, .122, .003), Vector3(.389, -.059, .004)]:
            var paper := Detail.box(evidence, slip, Vector3(.184, .237, .009), Detail.finish(PAPER))
            paper.rotation.z = signf(slip.x) * .11
            Detail.cylinder(paper, Vector3(0, .094, .011), .009, .009, pin).rotation.x = PI / 2
            for line: int in range(3):
                Detail.box(paper, Vector3(0, .027 - line * .032, .006),
                    Vector3(.128 - .014 * line, .003, .0015), cork)
    for i in 3:
        var spine := Vector3(8.875,1.29,1.91 + .43 * i)
        Detail.box(self, spine, Vector3(.014,.088,.224), Detail.finish(BRASS))
        Detail.box(self, spine + Vector3(-.009,0,0), Vector3(.006,.058,.182), Detail.finish(PAPER))
        Detail.sign(self, spine + Vector3(-.014,0,0), ["A–F", "G–M", "N–Z"][i], INK, .00105, -PI / 2)
    var heel := Vector3(7.92,.816,3.91)
    for i in 3:
        var file := Detail.box(self, heel + Vector3(.018 * i,.009 * i,-.042 * i),
            Vector3(.229,.009,.29), Detail.finish([RED, CLOTH, PAPER][i]))
        file.rotation.y = -.15 + .08 * i


func _curtains(art: Node3D) -> void:
    var architecture := art.find_child("Office architecture", true, false) as MeshInstance3D
    var hidden := StandardMaterial3D.new()
    hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    hidden.albedo_color = Color.TRANSPARENT
    for index in architecture.mesh.get_surface_count():
        if architecture.mesh.surface_get_material(index).resource_name == "Burgundy cloth":
            architecture.set_surface_override_material(index, hidden)
    var fabric := StandardMaterial3D.new()
    fabric.albedo_color = Color("#6d4546")
    fabric.vertex_color_use_as_albedo = true
    fabric.roughness = .96
    fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
    var folds := SurfaceTool.new()
    folds.begin(Mesh.PRIMITIVE_TRIANGLES)
    var sections := [Vector2(2.67,.122), Vector2(2.25,.097), Vector2(1.57,.059),
        Vector2(1.16,.085), Vector2(.86,.103)]
    for edge in [1.574,3.987]:
        for row: int in range(sections.size() - 1):
            for strip in 12:
                for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
                    var profile: Vector2 = sections[row + corner.x]
                    var across := float(strip + corner.y) / 6.0 - 1.0
                    var ridge := cos(across * TAU * 1.45)
                    # The existing tie sits in front of this pinch.
                    var depth := 3.006 if row + corner.x == 2 else 2.981
                    folds.set_color(Color.WHITE.darkened(.16 - ridge * .11))
                    folds.add_vertex(Vector3(edge + across * profile.y,profile.x,depth - ridge * .017))
    folds.generate_normals()
    Detail._mesh(self, Vector3.ZERO, folds.commit(), fabric)


func _clock_face() -> void:
    var face := Node3D.new()
    clock_face = face
    add_child(face)
    face.position = Vector3(9.390,2.155,.73)
    face.rotation.y = -PI / 2
    Detail.cylinder(face, Vector3.ZERO, .170, .009, Detail.finish(PAPER)).rotation.x = PI / 2
    for hour in 12:
        var angle := hour * TAU / 12.0
        var at := Vector3(sin(angle),cos(angle),.006)
        at.x *= .139
        at.y *= .139
        var mark := Detail.box(face, at, Vector3(.005,.015 if hour % 3 == 0 else .009,.004), Detail.finish(INK))
        mark.rotation.z = -angle
    _hour = _hand(face, .078,.012,.012, INK)
    _minute = _hand(face, .119,.008,.017, INK)
    _second = _hand(face, .137,.005,.022, Color("#a44d37"))
    Detail.cylinder(face, Vector3(0,0,.024), .009,.006, Detail.finish(BRASS)).rotation.x = PI / 2


func _hand(face: Node3D, length: float, width: float, depth: float, color: Color) -> Node3D:
    var hub := Node3D.new()
    face.add_child(hub)
    Detail.box(hub, Vector3(0,length * .41,depth), Vector3(width,length,.005), Detail.finish(color))
    return hub


func _monitoring(cabinets: Node3D) -> void:
    _watch_video = VideoStreamPlayer.new()
    _watch_video.name = "NightWatchVideo"
    _watch_video.hide()
    _watch_video.loop = false
    _watch_video.finished.connect(_advance_watch_video)
    add_child(_watch_video)
    _watch_alternates[0] = [WATCH_CLIPS[0]]
    _watch_alternates[2] = [WATCH_CLIPS[2]]
    for entry: Array in [[0, "maintenance-cctv"], [0, "entrance-cctv"], [2, "booking-cctv"]]:
        var clip := Production.asset(entry[1], "ogv") as VideoStream
        if clip:
            _watch_alternates[entry[0]].append(clip)
    var slate := Node3D.new()
    add_child(slate)
    slate.position = Vector3(4.154,1.61,-2.31)
    slate.rotation.y = -PI / 2
    Detail.box(slate, Vector3.ZERO, Vector3(.76,.39,.035), Detail.finish(WALNUT))
    Detail.box(slate, Vector3(0,0,.020), Vector3(.71,.34,.012), Detail.finish(Color("#3f5050")))
    Detail.sign(slate, Vector3(0,.108,.029), "NIGHT WATCH", PAPER, .00190)
    Detail.box(slate, Vector3(0,.062,.028), Vector3(.57,.003,.004), Detail.finish(BRASS))
    for index in 3:
        var y := .023 - index * .065
        Detail.sign(slate, Vector3(-.203,y,.029), "%02d" % (index + 1), PAPER, .00132)
        Detail.sign(slate, Vector3(.051,y,.029), ["SERVICE CAMERAS","SHOWROOM","MARROW FEN"][index],
            Color("#d5c8aa"), .00132)
    for index in PICTURES.size():
        var screen := cabinets.find_child("FeedScreen%d" % (index + 1), true, false) as MeshInstance3D
        _watch_screens.append(screen)
        var shader := ShaderMaterial.new()
        shader.shader = RASTER
        shader.set_shader_parameter("live", true)
        shader.set_shader_parameter("standby_phase", index * .32)
        shader.set_shader_parameter("camera_feed", PICTURES[index])
        if index == 1:
            _center_raster = shader
            _center_raster.set_shader_parameter("crt_signal", CRT_NORMAL_SIGNAL)
            _audio.place_crt_hum(screen.to_global(screen.get_aabb().get_center()))
        screen.material_override = shader
        screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        var bounds := screen.get_aabb()
        var face := bounds.get_center() + Vector3(0,0,bounds.size.z * .5 + .004)
        var channel := Detail.sign(screen, face + Vector3(-bounds.size.x * .31,bounds.size.y * .31,0),
            "CH %02d" % (index + 1), Color("#d9d9aa"), bounds.size.x / 850.0)
        channel.outline_size = 4


func _process(delta: float) -> void:
    _elapsed += delta
    _watch_check -= delta
    if _watch_check <= 0.0:
        _watch_check = .20
        _update_watch_video()
    # The rack picks up the soft phosphor spill from the existing screens.
    var energy := _shelf_energy * (.98 + .035 * sin(_elapsed * .84))
    if absf(energy - _shelf_lamp.light_energy) > .002:
        _shelf_lamp.light_energy = energy
    if not _reversing:
        _show_clock(floorf(_elapsed))
    _animate_steam()


func _update_watch_video() -> void:
    var camera := get_viewport().get_camera_3d()
    var best := -1
    var rating := .37
    if camera and is_visible_in_tree():
        for index: int in WATCH_CLIPS:
            var screen := _watch_screens[index]
            var center := screen.to_global(screen.get_aabb().get_center())
            if not camera.is_position_in_frustum(center):
                continue
            var offset := center - camera.global_position
            if offset.length_squared() > 15.0:
                continue
            var alignment := -camera.global_basis.z.dot(offset.normalized())
            if index == _watch_channel:
                alignment += .055
            if alignment > rating:
                best = index
                rating = alignment
    if best == _watch_channel:
        return
    if _watch_channel >= 0:
        var previous := _watch_screens[_watch_channel].material_override as ShaderMaterial
        previous.set_shader_parameter("camera_feed", PICTURES[_watch_channel])
        _watch_video.stop()
        _watch_video.stream = null
    _watch_channel = best
    if best >= 0:
        _play_watch_take()


func _advance_watch_video() -> void:
    if _watch_channel < 0:
        return
    _watch_take[_watch_channel] = (int(_watch_take.get(_watch_channel, 0)) + 1) % _watch_alternates[_watch_channel].size()
    _play_watch_take()


func _play_watch_take() -> void:
    var index: int = _watch_take.get(_watch_channel, 0)
    _watch_video.stream = _watch_alternates[_watch_channel][index]
    _watch_video.play()
    var active := _watch_screens[_watch_channel].material_override as ShaderMaterial
    active.set_shader_parameter("camera_feed", _watch_video.get_video_texture())


func _make_steam() -> void:
    _steam = Node3D.new()
    add_child(_steam)
    _steam.position = Amenities.KETTLE + Vector3(-.138,.089,0)
    _steam.hide()
    var gradient := Gradient.new()
    gradient.colors = PackedColorArray([Color("#e1e9de39"), Color("#e1e9de00")])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.width = 32
    texture.height = 32
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(.5,.5)
    texture.fill_to = Vector2(.5,0)
    var vapor := StandardMaterial3D.new()
    vapor.albedo_texture = texture
    vapor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    vapor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    vapor.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    var puff := QuadMesh.new()
    puff.size = Vector2(.09,.13)
    for i in 3:
        _wisps.append(Detail._mesh(_steam, Vector3.ZERO, puff, vapor))


func _animate_steam() -> void:
    var steaming := amenities.kettle_warming() or amenities.tea_ready
    if not steaming:
        if _steam:
            _steam.hide()
        return
    if not _steam:
        _make_steam()
    _steam.show()
    for index in _wisps.size():
        var rise := fposmod(_elapsed * .72 + index / 3.0, 1.0)
        var drift := sin(_elapsed * 1.5 - rise * 2.0)
        _wisps[index].position = Vector3(-.056 * rise, .27 * rise, .043 * rise * drift)
        _wisps[index].scale = Vector3.ONE * sin(PI * rise) * (.49 + rise * .88)


func set_clock_reverse(enabled: bool) -> void:
    _reversing = enabled
    if enabled:
        _rewind_origin = _elapsed
    else:
        _show_clock(floorf(_elapsed))


func rewind_clock(age: float) -> void:
    if age < CLOCK_STALL_AT:
        _show_clock(floorf(_rewind_origin + age))
        return

    var stalled_time := floorf(_rewind_origin + CLOCK_STALL_AT)
    if age < CLOCK_REVERSE_AT:
        # A partial forward tick slips back onto the stopped gear tooth.
        var hesitation := smoothstep(CLOCK_STALL_AT, CLOCK_REVERSE_AT, age)
        _show_clock(stalled_time + .24 * sin(PI * hesitation))
        return

    # Integrate a smooth speed ramp so the reversal starts at zero velocity.
    var reverse_age := age - CLOCK_REVERSE_AT
    var ramp := minf(reverse_age / CLOCK_RAMP_TIME, 1.0)
    var eased_seconds := CLOCK_RAMP_TIME * ramp * ramp * ramp * (1.0 - .5 * ramp)
    var travel := CLOCK_REVERSE_RATE * (eased_seconds + maxf(0.0, reverse_age - CLOCK_RAMP_TIME))
    # Vary the rate slightly while keeping all three hands on the same timebase.
    travel += .14 * sin(travel * .83) + .055 * sin(travel * 1.91)
    _show_clock(stalled_time - travel)


func set_feed_inverted(enabled: bool) -> void:
    _center_raster.set_shader_parameter("impossible_feed", enabled)
    if not enabled:
        _set_crt_signal(CRT_NORMAL_SIGNAL)


func update_feed_inversion(age: float) -> void:
    # The picture rolls once and locks upside down while the beam is dim.
    var locked := age >= .88
    var vertical_roll := 0.0 if locked else .58 * smoothstep(.29, .88, age)
    var loss := _signal_pulse(age, .26, .85, 1.20)
    var tracking := .10 * _signal_pulse(age, .08, .24, .44)
    tracking -= .13 * _signal_pulse(age, .43, .64, .89)

    # Two brief, asymmetric disturbances separated by long stretches of a steady image.
    var interval := fposmod(age, 43.0)
    var dropout := _signal_pulse(interval, 7.76, 8.08, 8.43)
    var echo := _signal_pulse(interval, 24.50, 24.68, 25.13)
    tracking += .052 * dropout - .035 * echo
    var brightness := 1.0 - .68 * loss - .08 * smoothstep(1.0, 1.6, age) - .15 * (dropout + echo)
    _set_crt_signal(Vector4(1.0 if locked else 0.0, vertical_roll, tracking, brightness))


func _set_crt_signal(signal_state: Vector4) -> void:
    if _crt_signal != signal_state:
        _crt_signal = signal_state
        _center_raster.set_shader_parameter("crt_signal", _crt_signal)


func _signal_pulse(age: float, start: float, peak: float, end: float) -> float:
    return smoothstep(start, peak, age) * (1.0 - smoothstep(peak, end, age))


func _show_clock(at: float) -> void:
    if at == _displayed_clock_time:
        return
    _displayed_clock_time = at
    _hour.rotation.z = -TAU * fposmod(at, 43200.0) / 43200.0
    _minute.rotation.z = -TAU * fposmod(at, 3600.0) / 3600.0
    _second.rotation.z = -TAU * fposmod(at, 60.0) / 60.0
