extends Node3D

const Detail = preload("res://scripts/world_detail.gd")
var _localized_prints: Node3D


func build(art: Node3D) -> void:
    name = "OfficeArchitecture"
    var details := art.find_child("Personal details", true, false) as MeshInstance3D
    var walnut := _finish(details, "Dark walnut", Color("#493026"))
    var timber := _finish(details, "Oiled walnut", Color("#714329"))
    var plaster := _finish(art.find_child("Office architecture", true, false), "Olive plaster", Color("#565747"))
    var brass := Detail.finish(Color("#9a794f"))
    var iron := Detail.finish(Color("#413e38"))
    _close_archive(plaster, timber, walnut)
    _dress_foyer(details, plaster, walnut, brass, iron)
    _localize_archive_signs()


func _localize_archive_signs() -> void:
    _localized_prints = Node3D.new()
    _localized_prints.name = "ChineseArchiveSigns"
    add_child(_localized_prints)
    var enamel := Detail.finish(Color("#343f35"))
    var lettering := Color("#f0ddb0")
    Detail.box(_localized_prints, Vector3(4.054, 2.716, .46), Vector3(.012, .192, 1.86), enamel)
    Detail.sign(_localized_prints, Vector3(4.046, 2.72, .46), "私人档案室", lettering, .0041, -PI / 2)
    Detail.box(_localized_prints, Vector3(7.29, 2.732, 4.660), Vector3(1.866, .166, .010), enamel)
    Detail.sign(_localized_prints, Vector3(7.29, 2.754, 4.642), "私人档案室", lettering, .0036, PI)
    Detail.sign(_localized_prints, Vector3(7.29, 2.694, 4.642), "参考资料  /  往来函件  /  现场记录", lettering, .002, PI)
    Detail.box(_localized_prints, Vector3(9.399, 1.735, .73), Vector3(.012, .262, .706), enamel)
    Detail.sign(_localized_prints, Vector3(9.389, 1.735, .73), "档案室 →\n沿通道返回", lettering, .00228, -PI / 2)
    refresh_language()


func refresh_language() -> void:
    _localized_prints.visible = TranslationServer.get_locale() == "zh_CN"


func _close_archive(plaster: Material, timber: Material, walnut: Material) -> void:
    # The north pier stopped short of the archive return, leaving a passage into
    # the blank space behind the partition. Join both structures at full height.
    var backing := StaticBody3D.new()
    backing.name = "ArchiveBacking"
    add_child(backing)
    Detail.box(backing, Vector3(4.26, 1.475, -.978), Vector3(.18, 2.95, .894), plaster)
    Detail.collider(backing, Vector3(4.26, 1.475, -.978), Vector3(.18, 2.95, .894))
    for x: float in [4.156, 4.364]:
        Detail.box(backing, Vector3(x, .48, -.978), Vector3(.028, .96, .894), timber)
        Detail.box(backing, Vector3(x, .99, -.978), Vector3(.053, .074, .894), walnut)
        Detail.box(backing, Vector3(x, .061, -.978), Vector3(.054, .12, .894), walnut)
    Detail.box(backing, Vector3(4.26, 1.46, -.54), Vector3(.244, 2.92, .078), walnut)
    Detail.box(backing, Vector3(7.86, 2.722, -.586), Vector3(3.17, .457, .155), plaster)
    Detail.collider(backing, Vector3(7.86, 2.722, -.586), Vector3(3.17, .457, .155))
    Detail.box(backing, Vector3(7.86, 2.54, -.49), Vector3(3.17, .106, .094), walnut)
    Detail.box(backing, Vector3(7.86, 2.86, -.49), Vector3(3.17, .084, .094), walnut)
    var inset := Detail.finish(Color("#465247"))
    for x: float in [6.76, 7.83, 8.90]:
        Detail.box(backing, Vector3(x, 1.985, -.502), Vector3(.984, .73, .035), inset)
        Detail.box(backing, Vector3(x, 1.295, -.501), Vector3(.984, .53, .035), inset)
    Detail.sign(backing, Vector3(7.87, 2.696, -.473), "ARCHIVE  /  STAFF STORAGE", Color("#d5be8f"), .00172)


func _dress_foyer(details: MeshInstance3D, plaster: Material, wood: Material, brass: Material,
        iron: Material) -> void:
    for index in details.mesh.get_surface_count():
        if details.mesh.surface_get_material(index).resource_name.begins_with("Smoked dressing mirror"):
            details.set_surface_override_material(index, Detail.finish(Color("#524739")))
    var backing := Detail.finish(Color("#58533e"))
    Detail.box(self, Vector3(-2.092, 1.215, 4.25), Vector3(.024, 1.82, .594), backing)
    for item: Array in [[1.89, .24, "OFFICE\nNOTICES", Color("#e3caa0")],
            [1.51, .383, "LATE SHIFT\n\nReturn keys to\nthe brass hook.", Color("#d9c9ac")],
            [.94, .39, "PRIVATE\nINVESTIGATIONS\n\nBy appointment", Color("#b9b69a")]]:
        var paper := Detail.box(self, Vector3(-2.070, item[0], 4.25), Vector3(.011, item[1], .47), Detail.finish(item[3]))
        paper.rotation.x = .035 if item[0] > 1.7 else -.027
        Detail.sign(self, Vector3(-2.061, item[0], 4.25), item[2], Color("#3e3229"), .00191, PI / 2)
        Detail.cylinder(self, Vector3(-2.054, item[0] + item[1] * .45, 4.25), .012, .009, brass).rotation.z = PI / 2
    # Door and lift occupy opposite planes. The original east wall backs the shallow lift reveal.
    for z: float in [3.415, 4.782]:
        Detail.box(self, Vector3(1.235, 1.195, z), Vector3(.237, 2.39, .105), wood)
        Detail.box(self, Vector3(1.112, 1.185, z), Vector3(.017, 2.37, .023), brass)
    Detail.box(self, Vector3(1.235, 2.435, 4.10), Vector3(.237, .19, 1.472), wood)
    Detail.box(self, Vector3(1.177, 2.341, 4.10), Vector3(.076, .059, 1.31), iron)
    Detail.box(self, Vector3(1.282, 2.72, 4.10), Vector3(.13, .39, 1.472), plaster)
    Detail.box(self, Vector3(1.215, 2.443, 4.10), Vector3(.283, .059, .36), iron)
    Detail.sign(self, Vector3(1.068, 2.445, 4.10), "G   /   04", Color("#f2c07f"), .00158, -PI / 2)
    Detail.box(self, Vector3(-.68, 2.416, 5.36), Vector3(1.10, .13, .11), wood)
    Detail.sign(self, Vector3(-.68, 1.877, 5.252), "PRIVATE INVESTIGATIONS", Color("#38291e"), .00102, PI)
    var lining := StaticBody3D.new()
    lining.name = "LiftRevealCollision"
    add_child(lining)
    Detail.collider(lining, Vector3(1.304, 1.20, 4.10), Vector3(.14, 2.4, 1.49))


func _finish(mesh: MeshInstance3D, label: String, fallback: Color) -> Material:
    for index in mesh.mesh.get_surface_count():
        var material := mesh.get_active_material(index)
        if material.resource_name.begins_with(label):
            return material
    return Detail.finish(fallback)
