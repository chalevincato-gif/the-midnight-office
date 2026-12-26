extends RefCounted

signal changed

const Survey = preload("res://scripts/expedition/survey_records.gd")
const LINKS := {
    "workshop_copy": {
        "records": ["CASE 001/repair_request", "CASE 002/carbon"], "mark": "BD-17",
        "title": "The workshop copy",
        "finding": "BD-17 identifies the same workshop prototype on the repair request and the carbon found in Yellow Halls. Who copied the paperwork, and how did it reach the landing?",
    },
    "return_docket": {
        "records": ["CASE 002/relay", "CASE 003/platform_ticket"], "mark": "R-04",
        "title": "The return docket",
        "finding": "R-04 is both the working Maintenance relay and part of the printed transfer docket at Marrow Fen. The repeated designation ties the paperwork to the return circuit.",
    },
}

var _case_one: InvestigationSession
var _survey: Survey
var _case_three: InvestigationSession
var _confirmed: Array[String] = []


func bind(case_one: InvestigationSession, survey: Survey, case_three: InvestigationSession) -> void:
    _case_one = case_one
    _survey = survey
    _case_three = case_three


func is_open() -> bool:
    return not _case_three.archived_result.is_empty()


func titles() -> Dictionary:
    var cases := {_case_one.definition.case_number: _case_one.definition.title, Survey.CASE_ID: Survey.TITLE}
    if _survey.completed:
        cases[_case_three.definition.case_number] = _case_three.definition.title
    return cases


func records() -> Dictionary:
    var entries := {}
    for session: InvestigationSession in [_case_one, _case_three]:
        for id: String in session.evidence_ids():
            entries[session.definition.case_number + "/" + id] = session.definition.evidence[id]
    for id: String in _survey.observed:
        var record: Array = Survey.RECORDS[id]
        entries[Survey.CASE_ID + "/" + id] = {
            "name": record[0], "description": record[1],
            "location": "Maintenance / return circuit" if id == "relay" else "Yellow Halls / lift survey",
        }
    return entries


func deductions(case_id: String) -> Dictionary:
    var findings := {}
    for session: InvestigationSession in [_case_one, _case_three]:
        if session.definition.case_number == case_id:
            for id: String in session.deduction_ids():
                var entry: Dictionary = session.definition.deductions[id]
                findings[entry.name] = entry.reason
    if case_id == Survey.CASE_ID and _survey.deduction_confirmed:
        findings["The unmapped landing"] = _survey.report_text()
    return findings


func available_links() -> Array[String]:
    var entries := records()
    var available: Array[String] = []
    for id: String in LINKS:
        if LINKS[id].records.all(func(key: String) -> bool: return entries.has(key)):
            available.append(id)
    return available


func confirmed_links() -> Array[String]:
    return _confirmed.duplicate()


func propose_link(selected: Array[String], marking: String) -> Dictionary:
    var entries := records()
    if selected.size() != 2 or not selected.all(func(key: String) -> bool: return entries.has(key)) or selected[0] == selected[1]:
        return {"ok": false, "message": "Pin two different collected records."}
    if selected[0].get_slice("/", 0) == selected[1].get_slice("/", 0):
        return {"ok": false, "message": "Choose records from two case files. Use the case ledger or original board for deductions within a case."}
    for id: String in LINKS:
        var entry: Dictionary = LINKS[id]
        if not InvestigationSession.matches_recipe(selected, entry.records):
            continue
        if _confirmed.has(id):
            return {"ok": true, "new": false, "message": entry.finding}
        if _normalize(marking) == _normalize(entry.mark):
            _confirmed.append(id)
            changed.emit()
            return {"ok": true, "new": true, "message": entry.finding}
        return {"ok": false, "message": "Read both sources again and transcribe the shared identifier."}
    return {"ok": false, "message": "These two records do not establish a cross-case link. Look for a shared identifier in the source text."}


func restore(ids: Array) -> void:
    _confirmed.clear()
    for id: String in available_links():
        if ids.has(id):
            _confirmed.append(id)


func _normalize(marking: String) -> String:
    return marking.to_upper().replace("–", "-").replace("—", "-").replace("−", "-").replace(" ", "").strip_edges()
