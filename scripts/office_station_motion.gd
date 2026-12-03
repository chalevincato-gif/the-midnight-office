extends Node3D

const Reach = preload("res://scripts/character/detective_reach.gd")
const LATCH_CENTER := Vector3(-3.446, 0.875, -1.248)
const HANDSET_CENTER := Vector3(-3.53, 1.003, -0.855)
const COFFEE := Vector3(-2.422, 0.528, 1.804)
const OLD_ARCHIVE_TABLE := AABB(Vector3(6.87, -0.01, 3.86), Vector3(1.42, 0.95, 0.70))

var _moving: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Transform3D] = {}
var _motions: Dictionary[String, Tween] = {}
var cork_texture: Texture2D
var rain_glass: MeshInstance3D


func build(art: Node3D, desk: Node3D, archive: Node3D) -> void:
    for old_name: String in ["Main desk", "Desk chair", "Telephone", "Evidence board"]:
        _mesh(art, old_name).hide()
    _bind_pivot(desk, "main_desk", "CaseFolderPivot")
    _bind_pivot(desk, "desk_drawer", "SupplyDrawerPivot")
    _bind_pivot(desk, "telephone", "ReceiverPivot")
    for old_name: String in ["Filing cabinets", "Bookcase", "Archive shelves"]:
        _mesh(art, old_name).hide()
    _split(art, "Personal details", "old_archive_table", Vector3.ZERO, true)
    _bind_pivot(archive, "archive", "ArchiveDrawerPivot")
    _bind_pivot(archive, "old_files", "ArchiveHistoryPivot")
    _split(art, "Lounge", "coffee", COFFEE)
    if _moving.has("coffee"):
        var drink := MeshInstance3D.new()
        var coffee := CylinderMesh.new()
        coffee.top_radius = 0.035
        coffee.bottom_radius = 0.035
        coffee.height = 0.003
        coffee.radial_segments = 18
        drink.mesh = coffee
        var brewed := StandardMaterial3D.new()
        brewed.albedo_color = Color("#3e2216")
        brewed.roughness = 0.48
        drink.material_override = brewed
        drink.position.y = 0.023
        _moving["coffee"].add_child(drink)
    var wall := _mesh(desk, "Case board art")
    if wall:
        for index in wall.mesh.get_surface_count():
            var material := wall.mesh.surface_get_material(index) as StandardMaterial3D
            if material and material.resource_name == "Cork":
                cork_texture = material.albedo_texture
                break
    _window_rain()


func _bind_pivot(desk: Node3D, id: String, part: String) -> void:
    var pivot := desk.find_child(part, true, false) as Node3D
    _moving[id] = pivot
    _rest[id] = pivot.transform


func pose(id: String, opened: bool) -> void:
    if not _moving.has(id):
        return
    var prop := _moving[id]
    var target := _rest[id]
    if opened:
        match id:
            "main_desk":
                target.basis = target.basis.rotated(Vector3.BACK, deg_to_rad(65.0))
            "archive", "old_files":
                target.origin.x -= 0.30
            "desk_drawer":
                target.origin.x += 0.22
    if _motions.has(id):
        _motions[id].kill()
    var motion := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    motion.tween_property(prop, "transform", target, 0.26 if opened else 0.19)
    _motions[id] = motion


func carry_cup(grip: Node3D, world_hand: bool = false) -> bool:
    if not _moving.has("coffee"):
        return false
    var cup := _moving["coffee"]
    cup.reparent(grip, false)
    var offset := Reach.CUP_GRIP if world_hand else Vector3(.029, .062, -.186)
    cup.transform = Transform3D(Basis.IDENTITY, offset)
    return true


func set_cup_down() -> void:
    var cup := _moving["coffee"]
    cup.reparent(self, false)
    cup.transform = _rest["coffee"]


func _split(art: Node3D, prop_name: String, id: String, pivot: Vector3, discard: bool = false) -> void:
    # The approved GLB groups static art by furniture. Split just the moving
    # triangles so the prop can use its original materials and stay in place.
    var source := _mesh(art, prop_name)
    if not source:
        return
    var stationary := ArrayMesh.new()
    var mobile := ArrayMesh.new()
    for index in source.mesh.get_surface_count():
        var arrays := source.mesh.surface_get_arrays(index)
        var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
        if indices.is_empty():
            return
        var held := PackedInt32Array()
        var remaining := PackedInt32Array()
        for start in range(0, indices.size(), 3):
            var a := source.transform * verts[indices[start]]
            var b := source.transform * verts[indices[start + 1]]
            var c := source.transform * verts[indices[start + 2]]
            if _is_mobile(id, a) and _is_mobile(id, b) and _is_mobile(id, c):
                for corner in 3:
                    held.append(indices[start + corner])
            else:
                for corner in 3:
                    remaining.append(indices[start + corner])
        var material := source.mesh.surface_get_material(index)
        _add_surface(stationary, arrays, remaining, material)
        if not discard:
            _add_surface(mobile, arrays, held, material)
    if discard:
        source.mesh = stationary
        return
    if mobile.get_surface_count() == 0:
        return
    source.mesh = stationary
    var joint := Node3D.new()
    joint.position = pivot
    add_child(joint)
    var part := MeshInstance3D.new()
    part.mesh = mobile
    part.transform = Transform3D(Basis.IDENTITY, -pivot) * source.transform
    joint.add_child(part)
    _moving[id] = joint
    _rest[id] = joint.transform


func _is_mobile(id: String, point: Vector3) -> bool:
    match id:
        "old_archive_table":
            return OLD_ARCHIVE_TABLE.has_point(point)
        "coffee":
            return point.y > 0.484 and point.y < 0.567 and absf(point.x - COFFEE.x) < 0.051 and absf(point.z - COFFEE.z) < 0.051
    return false


func _mesh(art: Node3D, prop_name: String) -> MeshInstance3D:
    return art.find_child(prop_name, true, false) as MeshInstance3D


func _add_surface(mesh: ArrayMesh, arrays: Array, indices: PackedInt32Array, material: Material) -> void:
    if indices.is_empty():
        return
    var split := arrays.duplicate()
    split[Mesh.ARRAY_INDEX] = indices
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, split)
    mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func _window_rain() -> void:
    rain_glass = MeshInstance3D.new()
    var quad := QuadMesh.new()
    quad.size = Vector2(2.52, 1.88)
    rain_glass.mesh = quad
    var rain := ShaderMaterial.new()
    rain.shader = preload("res://assets/materials/window_rain.gdshader")
    rain_glass.material_override = rain
    rain_glass.position = Vector3(2.78, 1.71, 3.30)
    rain_glass.rotation.y = PI
    rain_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(rain_glass)
