extends Node3D

const DisplayCopy = preload("res://ui/game_locale.gd")

const BRICK := preload("res://assets/materials/courtyard_brick.gdshader")
const CITY := preload("res://assets/materials/distant_city.gdshader")
const CONTACTS := preload("res://assets/materials/office_contacts.gdshader")
const FINISHES := {
    "Worn herringbone parquet": [Color("#e1d9d3"), 0.81],
    "Olive plaster": [Color("#f3ebdf"), 0.94],
    "Burgundy wool": [Color("#e4dbd2"), 0.96],
    "Walnut": [Color("#e9e1db"), 0.54],
    "Oiled walnut": [Color("#e6ddd7"), 0.53],
    "Satin mahogany": [Color("#f0e6e0"), 0.54],
    "Dark walnut surveillance bench": [Color("#eee4de"), 0.59],
    "Old oiled walnut": [Color("#f1e9e0"), 0.60],
    "Oxblood leather": [Color("#e9ded8"), 0.64],
    "dining_chair_02": [Color("#f2e7db"), 0.62],
    "Armchair_01": [Color("#ece4d7"), 0.71],
    "wooden_table_02": [Color("#eadad0"), 0.64],
    "vintage_wooden_drawer_01": [Color("#e3d2c7"), 0.61],
    "Slate powder-coated steel": [Color("#eee9df"), 0.53],
    "Warm grey ABS case": [Color("#eee8e0"), 0.62],
    "Aged archive leaf": [Color("#f6efe4"), 0.92],
    "Office paper": [Color("#f2e8da"), 0.91],
}
const WINDOWS := [
    Color("#253542"), Color("#a9c0c5"), Color("#ba965d"),
    Color("#e8c388"), Color("#698e9f"), Color("#43596b"),
]
const FACADES := [
    Color("#2a3c4a"), Color("#344553"), Color("#4a4849"), Color("#3a424c"), Color("#413f49"),
]


func build(art: Node3D, integration: Node3D, furnishings: Array[Node3D]) -> void:
    var sets: Array[Node3D] = [art, integration]
    sets.append_array(furnishings)
    _match_surfaces(sets)
    var old_city := art.find_child("Beside the city", true, false) as MeshInstance3D
    old_city.hide()
    _coat_city(integration.find_child("Rain city silhouettes", true, false) as MeshInstance3D)
    var contacts := integration.find_child("Office contacts", true, false) as MeshInstance3D
    var soft_shadow := ShaderMaterial.new()
    soft_shadow.shader = CONTACTS
    contacts.material_override = soft_shadow
    contacts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var detailing := art.find_child("Personal details", true, false) as MeshInstance3D
    if detailing:
        for index in detailing.mesh.get_surface_count():
            var source := detailing.mesh.surface_get_material(index) as StandardMaterial3D
            if source and source.resource_name == "Banker's glass":
                var leaf := source.duplicate() as StandardMaterial3D
                leaf.emission_enabled = false
                leaf.albedo_color = Color("#3e5939")
                leaf.roughness = 0.68
                detailing.set_surface_override_material(index, leaf)
    var masonry := ShaderMaterial.new()
    masonry.shader = BRICK
    _surface(Vector3(4.032, 1.475, 4.31), Vector2(1.99, 2.94), -PI / 2, masonry)
    _surface(Vector3(1.516, 1.475, 4.39), Vector2(2.15, 2.94), PI / 2, masonry)

    var cathode := StandardMaterial3D.new()
    cathode.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    cathode.albedo_color = Color("#1b2b22")
    _surface(Vector3(-3.619, 1.172, -2.035), Vector2(0.432, 0.263), PI / 2, cathode)
    var terminal := Label3D.new()
    DisplayCopy.set_text(terminal, "CASEWORK\n> FILES READY")
    terminal.font_size = 23
    terminal.pixel_size = 0.00224
    terminal.modulate = Color("#9bbf9d")
    terminal.outline_size = 0
    terminal.position = Vector3(-3.618, 1.182, -2.035)
    terminal.rotation.y = PI / 2
    add_child(terminal)


func _match_surfaces(sets: Array[Node3D]) -> void:
    var finishes: Dictionary[Material, Material] = {}
    for root in sets:
        for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
            for index in mesh.mesh.get_surface_count():
                var source := mesh.get_active_material(index) as StandardMaterial3D
                if not source:
                    continue
                if not finishes.has(source):
                    var name_key := source.resource_name.get_slice(".", 0)
                    if FINISHES.has(name_key):
                        var rule: Array = FINISHES[name_key]
                        var finish := source.duplicate() as StandardMaterial3D
                        finish.albedo_color *= rule[0]
                        finish.roughness = maxf(finish.roughness, rule[1])
                        finishes[source] = finish
                    elif name_key in ["Lamp diffuser", "Warm opal diffuser", "Amber parchment"]:
                        var diffuser := source.duplicate() as StandardMaterial3D
                        diffuser.emission_energy_multiplier *= 0.76
                        finishes[source] = diffuser
                if finishes.has(source):
                    mesh.set_surface_override_material(index, finishes[source])


func _coat_city(city: MeshInstance3D) -> void:
    city.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for index in city.mesh.get_surface_count():
        var label := city.mesh.surface_get_material(index).resource_name
        var coat := ShaderMaterial.new()
        coat.shader = CITY
        var variant := int(label.get_slice(" ", 2))
        if label.begins_with("City window"):
            coat.set_shader_parameter("window_pane", true)
            coat.set_shader_parameter("illuminated", variant != 0 and variant != 5)
            coat.set_shader_parameter("tone", WINDOWS[variant])
        elif label.begins_with("Night facade"):
            coat.set_shader_parameter("tone", FACADES[variant])
        else:
            coat.set_shader_parameter("tone", Color("#374654"))
        city.set_surface_override_material(index, coat)


func _surface(at: Vector3, dimensions: Vector2, yaw: float, material: Material) -> void:
    var layer := MeshInstance3D.new()
    var plane := QuadMesh.new()
    plane.size = dimensions
    layer.mesh = plane
    layer.material_override = material
    layer.position = at
    layer.rotation.y = yaw
    layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(layer)
