extends RefCounted

const FOLDER := "res://assets/production_31/"
const HORIZON := preload("res://assets/materials/production_horizon.gdshader")
const FIELD_PROPS := ["hall-junction", "hall-phone", "hall-trolley", "maintenance-gauge",
    "maintenance-motor", "station-lantern", "station-valise"]
static var _pending: Dictionary[String, bool]
static var _warmed: Dictionary[String, Resource]


static func asset(id: String, extension: String) -> Resource:
    var path := FOLDER + id + "." + extension
    if _pending.erase(path):
        var result := ResourceLoader.load_threaded_get(path)
        if result:
            _warmed[path] = result
    if _warmed.has(path):
        return _warmed[path]
    return load(path) if ResourceLoader.exists(path) else null


static func warm_field_props() -> void:
    for id: String in FIELD_PROPS:
        var path := FOLDER + id + ".glb"
        if not _pending.has(path) and not _warmed.has(path) and ResourceLoader.exists(path):
            if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
                _pending[path] = true


static func prop(parent: Node3D, id: String, at: Vector3, yaw := 0.0) -> Node3D:
    var scene := asset(id, "glb") as PackedScene
    if not scene:
        return null
    var model := scene.instantiate() as Node3D
    model.name = id
    model.position = at
    model.rotation.y = yaw
    for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(model)
    return model


static func horizon(texture: Texture2D, tint: Color) -> ShaderMaterial:
    var material := ShaderMaterial.new()
    material.shader = HORIZON
    material.set_shader_parameter("panorama", texture)
    material.set_shader_parameter("tint", tint)
    return material
