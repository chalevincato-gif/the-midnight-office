extends RefCounted


static func valid(data: Variant) -> bool:
    if not data is Dictionary or not data.get("username") is String or data.username.is_empty():
        return false
    for key: String in ["letters", "logins", "play_seconds"]:
        var value: Variant = data.get(key)
        if not (value is int or value is float) or not is_finite(value) or value < 0 or value != floorf(value):
            return false
    if data.logins < 1 or not data.get("letter_ids") is Array or not data.get("collected") is Array:
        return false
    return data.letters == data.letter_ids.size() and _string_ids(data.letter_ids) and _string_ids(data.collected)


static func _string_ids(values: Array) -> bool:
    for value: Variant in values:
        if not value is String or value.is_empty():
            return false
    return true
