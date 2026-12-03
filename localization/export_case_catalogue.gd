extends SceneTree

const SOURCES := [
    preload("res://resources/cases/broken_display.tres"),
    preload("res://resources/cases/last_departure.tres"),
]


func _initialize() -> void:
    var path := "res://localization/case_copy.csv"
    var translated := {}
    if FileAccess.file_exists(path):
        var previous := FileAccess.open(path, FileAccess.READ)
        previous.get_csv_line()
        while previous.get_position() < previous.get_length():
            var row := previous.get_csv_line()
            if row.size() >= 3:
                translated[row[0]] = row[2]
    var output := FileAccess.open(path, FileAccess.WRITE)
    if output == null:
        push_error("Cannot write " + path)
        quit(1)
        return
    output.store_csv_line(["keys", "en", "zh_CN", "_context"])
    for definition: InvestigationCase in SOURCES:
        for id: String in definition.evidence:
            for field: String in ["name", "description", "significance", "record"]:
                var copy: String = definition.evidence[id].get(field, "")
                if not copy.is_empty():
                    _row(output, translated, definition.copy_key("EVIDENCE", id, field), copy,
                        definition.case_number + " source " + id + " / " + field)
        for id: String in definition.witness.get("questions", {}):
            var question: Dictionary = definition.witness.questions[id]
            for field: String in ["prompt", "hint"]:
                if question.has(field):
                    _row(output, translated, definition.copy_key("WITNESS", id, field), question[field],
                        definition.case_number + " interview " + id + " / " + field)
            var beats: PackedStringArray = question.response.split(". ", false)
            for index in beats.size():
                var copy := beats[index] + ("." if index < beats.size() - 1 else "")
                _row(output, translated, definition.copy_key("WITNESS", id, "beat_%d" % index), copy,
                    definition.case_number + " interview " + id + " / timed subtitle")
    output.close()
    quit()


func _row(output: FileAccess, translations: Dictionary, key: String, copy: String, context: String) -> void:
    output.store_csv_line([key, copy, translations.get(key, ""), context])
