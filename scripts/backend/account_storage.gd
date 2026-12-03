extends RefCounted

var _directory: String


func _init(directory: String) -> void:
    _directory = directory


func read(key: String) -> Dictionary:
    return _latest(key).data


func write(key: String, data: Dictionary) -> bool:
    if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_directory)) != OK:
        return false
    var previous := _latest(key)
    var path := _path(key, 1 - int(previous.slot))
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        return false
    var value := JSON.stringify({"revision": int(previous.revision) + 1, "data": data})
    var written := file.store_string(value)
    file.flush()
    file.close()
    return written and FileAccess.get_file_as_string(path) == value


func clear(key: String) -> void:
    for slot: int in 2:
        var path := _path(key, slot)
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _latest(key: String) -> Dictionary:
    var best := {"revision": 0, "slot": 1, "data": {}}
    for slot: int in 2:
        var path := _path(key, slot)
        if not FileAccess.file_exists(path):
            continue
        var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if value is Dictionary and value.get("data") is Dictionary and (value.get("revision") is float or value.get("revision") is int) and value.revision > best.revision:
            best = {"revision": int(value.revision), "slot": slot, "data": value.data}
    return best


func _path(key: String, slot: int) -> String:
    return _directory.path_join("%s-%d.json" % [key, slot])
