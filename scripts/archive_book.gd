extends Node3D
class_name ArchiveBook

signal returned
signal page_sound

const PAGE_W := 0.233
const PAGE_H := 0.327
const HELD_CLOSED := Vector3(-0.125, -0.018, -0.47)
const HELD_OPEN := Vector3(0.0, -0.018, -0.47)
const CLOSED_DEPTH := 0.031
const OPEN_DEPTH := -0.016
const TEXTURES := "res://assets/textures/archive_books/"

var edition: String
var spread := 0
var ready_to_read := false
var turning := false
var _busy := false
var _return_requested := false
var _pages: Array[Texture2D] = []
var _leaf_total: int
var _front_pivot: Node3D
var _backbone: Node3D
var _front_print: MeshInstance3D
var _blocks: Array[MeshInstance3D] = []
var _sheets: Array[MeshInstance3D] = []
var _sides: Array[StandardMaterial3D] = []
var _turn: MeshInstance3D
var _turn_materials: Array[StandardMaterial3D] = []
var _home: Node3D
var _home_pose: Transform3D
var _motion: Tween


func configure(id: String, leaves: int) -> void:
    edition = id
    _leaf_total = leaves
    var binding := $Binding
    _backbone = Node3D.new()
    binding.add_child(_backbone)
    for part: Node3D in binding.find_children("Raised stitching rib*", "MeshInstance3D", false, false):
        part.reparent(_backbone, false)
    binding.get_node("Spine").reparent(_backbone, false)
    var ribbon := binding.get_node("ClothMarker") as MeshInstance3D
    ribbon.position = Vector3(.032, -.179, -.002)
    ribbon.scale = Vector3(.71, .72, 1)
    var front := binding.get_node("FrontBoard") as MeshInstance3D
    _front_pivot = Node3D.new()
    binding.add_child(_front_pivot)
    front.reparent(_front_pivot, false)
    var plate := QuadMesh.new()
    plate.size = Vector2(0.251, 0.336)
    _front_print = _surface(_front_pivot, plate)
    _front_print.position = Vector3(0.125, 0, 0.0058)
    var foil := StandardMaterial3D.new()
    foil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _front_print.material_override = foil
    refresh_language()

    var block := binding.get_node("PaperBlock") as MeshInstance3D
    var left_block := block.duplicate() as MeshInstance3D
    binding.add_child(left_block)
    left_block.position.x *= -1.0
    left_block.scale.x *= -1.0
    _blocks = [left_block, block]
    for side in [-1, 1]:
        var paper := _surface(binding, _leaf(side, false))
        var print_stock := _paper_material()
        paper.material_override = print_stock
        _sheets.append(paper)
        _sides.append(print_stock)
    _turn = _surface(binding, _leaf(1, true))
    for surface in 2:
        var print_stock := _paper_material()
        _turn.set_surface_override_material(surface, print_stock)
        _turn_materials.append(print_stock)
    for mesh: MeshInstance3D in binding.find_children("*", "MeshInstance3D", true, false):
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _reset_binding()


func pick_up(camera: Camera3D) -> void:
    _home = get_parent() as Node3D
    _home_pose = transform
    reparent(camera, true)
    _busy = true
    _return_requested = false
    spread = 0
    _pages.clear()
    for i in _leaf_total:
        _pages.append(load(_edition_path() + edition + "_%02d.jpg" % i) as Texture2D)
    _motion = _tween()
    _motion.tween_property(self, "transform", Transform3D(Basis.IDENTITY, HELD_CLOSED), 0.49)
    _motion.tween_interval(0.52)
    _motion.tween_callback(_open)


func refresh_language() -> void:
    var foil := _front_print.material_override as StandardMaterial3D
    foil.albedo_texture = load(_edition_path() + edition + "_cover.jpg") as Texture2D


func _edition_path() -> String:
    return TEXTURES + ("zh_CN/" if TranslationServer.get_locale() == "zh_CN" else "")


func _open() -> void:
    if _return_requested:
        _return_book()
        return
    _show_spread()
    _sheets[0].hide()
    _blocks[0].hide()
    page_sound.emit()
    _motion = _tween()
    _motion.tween_property(_front_pivot, "rotation:y", -PI, 0.69)
    _motion.parallel().tween_property(_front_pivot, "position:z", OPEN_DEPTH, 0.69)
    _motion.parallel().tween_property(_backbone, "position:z", -.027, 0.69)
    _motion.parallel().tween_property(_backbone, "scale:x", .65, 0.69)
    _motion.parallel().tween_property(self, "position", HELD_OPEN, 0.69)
    _motion.tween_callback(func() -> void:
        _show_spread()
        ready_to_read = true
        _finish_motion())


func flip(direction: int) -> void:
    if _busy or not ready_to_read:
        return
    var next := spread + direction
    if next < 0 or next * 2 >= _pages.size():
        return
    _busy = true
    turning = true
    var forward := direction > 0
    var origin := 1 if forward else 0
    var destination := 1 - origin
    _turn_materials[0].albedo_texture = _pages[spread * 2 + 1 if forward else next * 2 + 1]
    _turn_materials[1].albedo_texture = _pages[next * 2 if forward else spread * 2]
    _sides[origin].albedo_texture = _pages[next * 2 + origin]
    _turn.position.z = _sheets[origin].position.z + 0.001
    _turn.rotation.y = 0.0 if forward else -PI
    _turn.show()
    page_sound.emit()
    _motion = _tween()
    _motion.tween_property(_turn, "rotation:y", -PI if forward else 0.0, 0.75)
    _motion.parallel().tween_property(_turn, "position:z", _depth(next, destination), 0.75)
    var steady := _tween()
    steady.tween_property(self, "position:z", HELD_OPEN.z - .066, .35)
    steady.tween_property(self, "position:z", HELD_OPEN.z, .39)
    _motion.tween_callback(func() -> void:
        spread = next
        _turn.hide()
        turning = false
        _show_spread()
        _finish_motion())


func put_back() -> void:
    _return_requested = true
    if not _busy:
        _return_book()


func _return_book() -> void:
    _busy = true
    if ready_to_read:
        _blocks[0].reparent(_front_pivot, true)
        _sheets[0].reparent(_front_pivot, true)
    ready_to_read = false
    page_sound.emit()
    _motion = _tween()
    _motion.tween_property(_front_pivot, "rotation:y", 0.0, 0.53)
    _motion.parallel().tween_property(_front_pivot, "position:z", CLOSED_DEPTH, 0.53)
    _motion.parallel().tween_property(_backbone, "position:z", 0.0, 0.53)
    _motion.parallel().tween_property(_backbone, "scale:x", 1.0, 0.53)
    _motion.parallel().tween_property(self, "position", HELD_CLOSED, 0.53)
    _motion.tween_callback(_lower_to_shelf)


func _lower_to_shelf() -> void:
    if _blocks[0].get_parent() == _front_pivot:
        _blocks[0].reparent($Binding, false)
        _sheets[0].reparent($Binding, false)
    _reset_binding()
    var target := get_parent_node_3d().global_transform.affine_inverse() * (_home.global_transform * _home_pose)
    _motion = _tween()
    _motion.tween_property(self, "transform", target, 0.44)
    _motion.tween_callback(func() -> void:
        reparent(_home, false)
        transform = _home_pose
        _return_requested = false
        _busy = false
        _pages.clear()
        for face in _sides + _turn_materials:
            face.albedo_texture = null
        returned.emit())


func _finish_motion() -> void:
    _busy = false
    if _return_requested:
        _return_book()


func _show_spread() -> void:
    for side in 2:
        var top := _depth(spread, side)
        _sides[side].albedo_texture = _pages[spread * 2 + side]
        _blocks[side].scale.z = (top - OPEN_DEPTH - 0.002) / 0.030
        _blocks[side].position.z = (top + OPEN_DEPTH - 0.002) * 0.5
        _sheets[side].position.z = top
        _blocks[side].show()
        _sheets[side].show()


func _depth(at_spread: int, side: int) -> float:
    var fraction := float(at_spread) / maxf(1.0, float(_leaf_total) * 0.5 - 1.0)
    return OPEN_DEPTH + lerpf(0.006, 0.026, fraction if side == 0 else 1.0 - fraction)


func _reset_binding() -> void:
    _front_pivot.rotation.y = 0.0
    _front_pivot.position.z = CLOSED_DEPTH
    _backbone.position.z = 0.0
    _backbone.scale.x = 1.0
    _blocks[0].position = Vector3(-0.129, 0, 0)
    _blocks[0].rotation = Vector3.ZERO
    _blocks[0].scale = Vector3(-1, 1, 1)
    _sheets[0].transform = Transform3D.IDENTITY
    _blocks[0].hide()
    _blocks[1].scale.z = 1.0
    _blocks[1].position.z = 0.010
    for paper in _sheets:
        paper.hide()
    _turn.hide()


func _tween() -> Tween:
    return create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _paper_material() -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.vertex_color_use_as_albedo = true
    return material


func _surface(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
    var part := MeshInstance3D.new()
    part.mesh = mesh
    parent.add_child(part)
    return part


func _leaf(side: int, double_sided: bool) -> ArrayMesh:
    var sheet := ArrayMesh.new()
    for back in (2 if double_sided else 1):
        var strip := SurfaceTool.new()
        strip.begin(Mesh.PRIMITIVE_TRIANGLES)
        for division in 12:
            var u := float(division) / 12.0
            var v := float(division + 1) / 12.0
            var corners := [Vector2(u, 0), Vector2(v, 0), Vector2(v, 1), Vector2(u, 1)]
            var order := [0, 3, 2, 0, 2, 1] if back else [0, 1, 2, 0, 2, 3]
            for corner: int in order:
                var uv: Vector2 = corners[corner]
                var from_spine := uv.x if side > 0 else 1.0 - uv.x
                var lift := sin(from_spine * PI) * (0.029 if double_sided else 0.007)
                var shade := 0.86 + 0.14 * smoothstep(0.0, 0.24, from_spine)
                strip.set_uv(Vector2(1.0 - uv.x if back else uv.x, uv.y))
                strip.set_color(Color(shade, shade, shade))
                strip.set_normal(Vector3.BACK if not back else Vector3.FORWARD)
                strip.add_vertex(Vector3(side * (0.010 + from_spine * PAGE_W),
                    (0.5 - uv.y) * PAGE_H, lift - 0.0004 * back))
        strip.commit(sheet)
    return sheet
