extends RefCounted

const DisplayCopy = preload("res://ui/game_locale.gd")

signal changed

const CASE_ID := "CASE 002"
const TITLE := "The Floor That Wasn’t There"
const BRIEF := "Lift 04 has started stopping on a floor outside the building plan. Compare the landing with the office and workshop records, then trace the circuit that brings it home."
const RECORDS := {
    "plate": ["Duplicate lift plate", "A plate stamped 04 is bolted to a blind wall, with no shaft behind it.",
        "The number appears where a conventional lift could never stop. The marking alone can't identify a shaft."],
    "carbon": ["Impossible carbon copy", "A workshop form carries a BD-17 impression on its reverse, beside a fresh lift inspection stamp.",
        "BD-17 is the workshop prototype in the office file. The stamp puts a familiar record inside the lift survey."],
    "desk": ["Familiar drawer", "The only desk in the hall has the same chipped brass drawer pull as the one in your office.",
        "The matching chip gives you a second point of comparison, independent of the workshop paperwork."],
    "relay": ["Return relay R–04", "The maintenance relay was open. Closing it energized the return lift from the utility floor.",
        "Changing the circuit changed the lift's behavior. The return route can be tested and used again."],
}
const YELLOW := ["plate", "carbon", "desk"]
const LEGACY_CITATIONS := ["plate", "carbon", "relay"]
const THEORIES := {
    "renumbered": "Yellow Halls is a renumbered floor",
    "workshop": "The workshop built a concealed annex",
    "passage": "Lift 04 links an unmapped landing",
}
var observed: Dictionary[String, bool] = {}
var filed: Dictionary[String, bool] = {}
var deduction_confirmed: bool:
    get:
        return not _citations.is_empty()
var completed := false
var _citations: Array[String] = []


func note(id: String) -> bool:
    if not RECORDS.has(id) or observed.has(id) or (id == "relay" and not utility_available()):
        return false
    observed[id] = true
    changed.emit()
    return true


func file_return_notes() -> bool:
    if not has_unfiled_notes():
        return false
    filed.merge(observed)
    changed.emit()
    return true


func compare(theory: String, citations: Array[String]) -> String:
    if not filed.has("relay") or filed.size() != RECORDS.size() or deduction_confirmed:
        return ""
    if theory != "passage":
        return "Recheck the plate against the building plan and the copy against the workshop file."
    if not _accepts(citations, RECORDS.keys()):
        return "Cite the false shaft, the workshop record, the matching office drawer and the working return circuit."
    _citations = citations.duplicate()
    changed.emit()
    return ""


func file_report() -> bool:
    if not deduction_confirmed or completed:
        return false
    completed = true
    changed.emit()
    return true


func report_text() -> String:
    if not deduction_confirmed:
        return ""
    var connection := "The BD-17 carbon copy ties the landing to the workshop."
    if _citations.has("desk"):
        connection = "The BD-17 carbon copy and the matching drawer tie the landing to the workshop and the office."
    return DisplayCopy.display("Lift 04 reaches a repeatable landing outside the building plan. The blind 04 plate rules out a conventional shaft at the marked point. %s Closing R–04 restored the return circuit from Maintenance. Record both landings in the passage ledger and leave the origin of the copies open.") % DisplayCopy.display(connection)


func _accepts(citations: Array, required: Array) -> bool:
    return citations.size() == required.size() and required.all(
        func(id: String) -> bool: return filed.has(id) and citations.has(id))


func profile_state() -> Dictionary:
    return {"observed": observed.keys(), "filed": filed.keys(),
        "deduction": deduction_confirmed, "citations": _citations, "completed": completed}


func restore_profile(state: Dictionary) -> void:
    var notes: Variant = state.get("observed")
    var filed_notes: Variant = state.get("filed")
    if notes is Array and filed_notes is Array:
        for id: String in RECORDS:
            if notes.has(id) and (id != "relay" or utility_available()):
                observed[id] = true
                if filed_notes.has(id):
                    filed[id] = true
    var deduction: Variant = state.get("deduction")
    var closure: Variant = state.get("completed")
    if filed.size() == RECORDS.size() and deduction is bool and deduction:
        var citations: Variant = state.get("citations", LEGACY_CITATIONS)
        if citations is Array and (_accepts(citations, RECORDS.keys()) or _accepts(citations, LEGACY_CITATIONS)):
            _citations.assign(citations)
    completed = deduction_confirmed and closure is bool and closure


func has_unfiled_notes() -> bool:
    return filed.size() < observed.size()


func yellow_count(entries: Dictionary) -> int:
    var count := 0
    for id: String in YELLOW:
        count += int(entries.has(id))
    return count


func utility_available() -> bool:
    return yellow_count(filed) == YELLOW.size()
