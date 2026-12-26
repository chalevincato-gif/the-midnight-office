extends Node3D

const Detail = preload("res://scripts/world_detail.gd")
const Production = preload("res://scripts/midnight/production_assets.gd")
const FACADE := preload("res://assets/materials/midnight_facade.gdshader")
const GLOW := preload("res://assets/materials/midnight_street_glow.gdshader")
const SURFACE := preload("res://assets/materials/midnight_courtyard_surface.gdshader")
const STREET := -2.36

var _vehicle: Node3D
var _elapsed := 3.0
var _surfaces: Dictionary[Color, StandardMaterial3D] = {}
var _facades: Array[ShaderMaterial] = []


func build(existing_skyline: MeshInstance3D) -> void:
    existing_skyline.position += Vector3(-1.0, -5.3, 13.5)
    var sky := ShaderMaterial.new()
    sky.shader = SURFACE
    sky.set_shader_parameter("sky", true)
    _quad(self, Vector3(2.8,5.9,36.5), Vector2(73,54), sky).rotation.y = PI
    var horizon := Production.asset("city-panorama", "jpg") as Texture2D
    if horizon:
        _quad(self, Vector3(2.8, 1.3, 32.0), Vector2(48, 13),
            Production.horizon(horizon, Color("#778398"))).rotation.y = PI
    _block(Vector3(2.6, STREET - .11, 11.9), Vector3(27, .2, 23), Color("#283542"))
    var road := ShaderMaterial.new()
    road.shader = SURFACE
    _quad(self, Vector3(2.6, STREET + .036, 7.68), Vector2(27,3.5), road).rotation.x = -PI / 2
    for z: float in [5.82, 9.53]:
        _block(Vector3(2.6, STREET + .068, z), Vector3(27, .09, .11), Color("#515461"))
        _block(Vector3(2.6, STREET + .034, z - .41), Vector3(27, .058, .70), Color("#343944"))
    for x in range(-8, 13, 2):
        _block(Vector3(x, STREET + .039, 7.72), Vector3(.82, .002, .036), Color("#585452"))
    for row: Array in [
        [-.35, 11.42, 4.65, 3.65, 3.25, Vector2(5, 5), Color("#443b46")],
        [6.48, 12.00, 3.45, 4.85, 3.85, Vector2(4, 6), Color("#38434d")],
        [2.65, 17.35, 4.70, 2.87, 4.10, Vector2(6, 4), Color("#3e4354")],
        [-3.85, 15.30, 3.55, 6.48, 3.55, Vector2(4, 7), Color("#343e4d")],
    ]:
        _building(row[0], row[1], row[2], row[3], row[4], row[5], row[6])
    _building(9.2, 21.25, 5.90, 7.20, 3.65, Vector2(6, 8), Color("#303b4a"), false)
    _building(-5.2, 23.35, 5.65, 8.15, 4.25, Vector2(5, 9), Color("#303744"), false)
    _street_lamp(.84, 6.05)
    _street_lamp(4.53, 8.98)
    for shop: Vector2 in [Vector2(1.17,9.77), Vector2(5.61,9.89)]:
        _block(Vector3(shop.x, STREET + .74, shop.y), Vector3(1.30,.063,.34), Color("#4b4146"))
        _block(Vector3(shop.x, STREET + .71, shop.y - .17), Vector3(1.30,.087,.032), Color("#70615d"))
    _vehicle = Node3D.new()
    _vehicle.name = "PassingCar"
    add_child(_vehicle)
    _block(Vector3(0,.16,0), Vector3(.92,.18,.41), Color("#30313b"), _vehicle)
    _block(Vector3(-.08,.285,0), Vector3(.48,.13,.34), Color("#252c37"), _vehicle)
    for z: float in [-.14, .14]:
        _block(Vector3(.467,.163,z), Vector3(.025,.054,.088), Color("#f5dfb6"), _vehicle)
        _block(Vector3(-.467,.163,z), Vector3(.022,.037,.074), Color("#ad5545"), _vehicle)
        _glow(_vehicle, Vector3(1.23,.011,z), Vector2(2.24,.36), Color("#ffe3a7"))
    _glow(_vehicle, Vector3(-.56,.010,0), Vector2(.70,.57), Color("#b55443aa"))
    _process(0.0)


func set_synchronized_lights(enabled: bool) -> void:
    for facade in _facades:
        facade.set_shader_parameter("synchronized_lights", enabled)


func set_formation(frame: Vector2) -> void:
    for facade in _facades:
        facade.set_shader_parameter("formation", frame)


func _building(x: float, z: float, width: float, height: float, depth: float, bays: Vector2,
        color: Color, reacts_to_shift := true) -> void:
    var top := STREET + height
    _block(Vector3(x, STREET + height * .5, z), Vector3(width,height,depth), color.darkened(.22))
    var facade := ShaderMaterial.new()
    facade.shader = FACADE
    facade.set_shader_parameter("brick", color)
    facade.set_shader_parameter("bays", bays)
    facade.set_shader_parameter("variation", x * 18.0)
    var front := _quad(self, Vector3(x, STREET + height * .5, z - depth * .5 - .013), Vector2(width, height), facade)
    front.rotation.y = PI
    var side_material := facade.duplicate() as ShaderMaterial
    side_material.set_shader_parameter("brick", color.darkened(.21))
    side_material.set_shader_parameter("bays", Vector2(maxf(2, roundf(depth / .95)), bays.y))
    side_material.set_shader_parameter("variation", x * 18.0 + 192.0)
    if reacts_to_shift:
        _facades.append(facade)
        _facades.append(side_material)
    var inward := 1.0 if x < 2.6 else -1.0
    var side := _quad(self, Vector3(x + inward * (width * .5 + .024), STREET + height * .5, z),
        Vector2(depth, height), side_material)
    side.rotation.y = inward * PI / 2
    _block(Vector3(x,top,z), Vector3(width + .16,.13,depth + .15), color.lightened(.09))
    _block(Vector3(x - width * .21,top + .205,z + depth * .13), Vector3(width * .28,.40,depth * .34), color.darkened(.25))
    _block(Vector3(x + width * .26,top + .20,z + depth * .25), Vector3(.18,.40,.21), color.darkened(.28))


func _street_lamp(x: float, z: float) -> void:
    var iron := _surface(Color("#454b58"))
    Detail.cylinder(self, Vector3(x, STREET + .68, z), .035, 1.35, iron)
    _block(Vector3(x, STREET + 1.29, z + .089), Vector3(.10,.064,.27), Color("#474957"))
    _block(Vector3(x, STREET + 1.24, z + .18), Vector3(.12,.046,.13), Color("#f1c887"))
    _glow(self, Vector3(x, STREET + .083,z + .33), Vector2(1.65,1.40), Color("#dca15d"))


func _glow(parent: Node3D, at: Vector3, size: Vector2, tint: Color) -> void:
    var glow := ShaderMaterial.new()
    glow.shader = GLOW
    glow.set_shader_parameter("tint", tint)
    _quad(parent, at, size, glow).rotation.x = -PI / 2


func _quad(parent: Node3D, at: Vector3, size: Vector2, material: Material) -> MeshInstance3D:
    var mesh := QuadMesh.new()
    mesh.size = size
    return Detail._mesh(parent, at, mesh, material)


func _block(at: Vector3, size: Vector3, color: Color, parent: Node3D = null) -> void:
    Detail.box(parent if parent else self, at, size, _surface(color))


func _surface(color: Color) -> StandardMaterial3D:
    if not _surfaces.has(color):
        var material := StandardMaterial3D.new()
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.albedo_color = color
        _surfaces[color] = material
    return _surfaces[color]


func _process(delta: float) -> void:
    _elapsed = fposmod(_elapsed + delta, 19.0)
    _vehicle.visible = _elapsed < 5.2
    if _vehicle.visible:
        _vehicle.position = Vector3(lerpf(-6.0, 11.0, _elapsed / 5.2), STREET + .045, 8.36)
