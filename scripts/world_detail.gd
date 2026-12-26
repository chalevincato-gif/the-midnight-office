extends RefCounted

const DisplayCopy = preload("res://ui/game_locale.gd")

static var _finishes: Dictionary[Color, StandardMaterial3D] = {}
# Mesh dimensions are immutable. Per-prop transforms and materials live on each instance.
static var _boxes: Dictionary[Vector3, BoxMesh] = {}
static var _cylinders: Dictionary[Vector2, CylinderMesh] = {}


static func finish(color: Color) -> StandardMaterial3D:
    if not _finishes.has(color):
        var material := StandardMaterial3D.new()
        material.albedo_color = color
        material.roughness = .84
        _finishes[color] = material
    return _finishes[color]


static func box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
    if not _boxes.has(dimensions):
        var mesh := BoxMesh.new()
        mesh.size = dimensions
        _boxes[dimensions] = mesh
    return _mesh(parent, at, _boxes[dimensions], material)


static func cylinder(parent: Node3D, at: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
    var dimensions := Vector2(radius, height)
    if not _cylinders.has(dimensions):
        var mesh := CylinderMesh.new()
        mesh.top_radius = radius
        mesh.bottom_radius = radius
        mesh.height = height
        mesh.radial_segments = 16
        mesh.rings = 0
        _cylinders[dimensions] = mesh
    return _mesh(parent, at, _cylinders[dimensions], material)


static func _mesh(parent: Node3D, at: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = material
    visual.position = at
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)
    return visual


static func sign(parent: Node3D, at: Vector3, copy: String, color: Color, scale_pixels: float,
        yaw := 0.0) -> Label3D:
    var label := Label3D.new()
    DisplayCopy.set_text(label, copy)
    label.position = at
    label.rotation.y = yaw
    label.modulate = color
    label.font_size = 28
    label.pixel_size = scale_pixels
    label.outline_size = 0
    parent.add_child(label)
    return label


static func collider(body: CollisionObject3D, at: Vector3, dimensions: Vector3) -> void:
    var shape := BoxShape3D.new()
    shape.size = dimensions
    var member := CollisionShape3D.new()
    member.shape = shape
    member.position = at
    body.add_child(member)


static func target(parent: Node3D, id: String, at: Vector3, dimensions: Vector3) -> Area3D:
    var area := Area3D.new()
    area.name = id
    area.position = at
    area.collision_layer = 2
    area.collision_mask = 0
    area.monitoring = false
    area.monitorable = false
    area.set_meta("interactable", true)
    area.set_meta("station_id", id)
    collider(area, Vector3.ZERO, dimensions)
    parent.add_child(area)
    return area
