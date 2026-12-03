extends RefCounted
class_name InvestigationSession

signal progress_changed

var definition: InvestigationCase
var report_answers: Dictionary[String, String] = {}
var report_timeline: Array[String] = []
var report_citations: Array[String] = []
var latest_result: Dictionary = {}
var archived_result: Dictionary = {}

var _evidence: Dictionary[String, bool] = {}
var _deductions: Dictionary[String, Array] = {}
var _heard: Dictionary[String, bool] = {}
var _submitted: Dictionary = {}
var _archived: Dictionary = {}


func _init(case_definition: InvestigationCase) -> void:
    definition = case_definition
    report_timeline.resize(definition.solution.timeline.size())


func evidence_ids() -> Array[String]:
    return _evidence.keys()


func deduction_ids() -> Array[String]:
    return _deductions.keys()


func deduction_clues(id: String) -> Array:
    return _deductions.get(id, []).duplicate()


func has_evidence(id: String) -> bool:
    return _evidence.has(id)


func collect_document(station_id: String, id: String) -> bool:
    var entry: Dictionary = definition.evidence.get(id, {})
    if entry.is_empty() or entry.station != station_id or entry.source != "document":
        return false
    return _discover(id, "document")


func collect_field_evidence(destination: String, id: String) -> bool:
    var entry: Dictionary = definition.evidence.get(id, {})
    return entry.get("station") == destination and _has_all(entry.get("requires", [])) and _discover(id, "field")


func bookmark(feed_id: String, minute: int) -> bool:
    var event := definition.event_at(feed_id, minute)
    return _discover(event.get("evidence", ""), "bookmark")


func question_available(id: String) -> bool:
    var question: Dictionary = definition.witness.questions.get(id, {})
    return not question.is_empty() and _has_all(question.requires)


func ask(id: String) -> String:
    if not question_available(id):
        return ""
    _heard[id] = true
    return definition.witness.questions[id].response


func record_testimony(id: String) -> bool:
    if not _heard.has(id):
        return false
    return _discover(definition.witness.questions[id].get("evidence", ""), "testimony")


func propose_deduction(selected: Array[String], relation: String) -> Dictionary:
    if selected.size() < 2 or not definition.relations.has(relation):
        return {"ok": false, "message": "Select at least two filed clues and choose a relationship."}
    var chosen: Dictionary[String, bool] = {}
    for id: String in selected:
        if not has_evidence(id) or chosen.has(id):
            return {"ok": false, "message": "Use distinct clues from your evidence file."}
        chosen[id] = true

    var best_overlap := 0
    var hint := "Look for a shared object, a conflicting claim, or a statement about the same event."
    for id: String in definition.deductions:
        var deduction: Dictionary = definition.deductions[id]
        for recipe: Array in deduction.recipes:
            if matches_recipe(selected, recipe):
                if deduction.relation != relation:
                    return {"ok": false, "message": "These clues belong together. Reconsider what kind of relationship they establish."}
                if not _deductions.has(id):
                    _deductions[id] = selected.duplicate()
                    progress_changed.emit()
                return {"ok": true, "id": id, "message": deduction.reason}
            var overlap := 0
            for evidence_id: String in recipe:
                if chosen.has(evidence_id):
                    overlap += 1
            if overlap > best_overlap:
                best_overlap = overlap
                hint = deduction.hint
    return {"ok": false, "message": "That combination is incomplete or includes an unrelated clue. " + hint}


static func matches_recipe(selected: Array, recipe: Array) -> bool:
    return selected.size() == recipe.size() and selected.all(recipe.has) and recipe.all(selected.has)


func can_submit_report() -> bool:
    if definition.solution.get("require_all_deductions", false) and (
            _deductions.size() != definition.deductions.size() or _evidence.size() != definition.evidence.size()):
        return false
    for id: String in definition.solution.questions:
        if not definition.solution.questions[id].options.has(report_answers.get(id, "")):
            return false
    var used := {}
    for item: String in report_timeline:
        if used.has(item) or not definition.solution.timeline_items.has(item):
            return false
        used[item] = true
    return used.size() == definition.solution.timeline.size()


func submit_report() -> Dictionary:
    if not can_submit_report():
        return {}
    if definition.solution.get("require_all_deductions", false):
        report_citations = _deduction_citations(deduction_ids())
    latest_result = InvestigationScoring.evaluate(
        definition, evidence_ids(), deduction_ids(), report_answers, report_timeline, report_citations)
    _submitted = {"answers": report_answers.duplicate(), "timeline": report_timeline.duplicate(),
        "citations": report_citations.duplicate(), "evidence": evidence_ids(), "deductions": deduction_ids()}
    if latest_result.score == 100 and _archived.is_empty():
        _archived = _submitted
        archived_result = latest_result
    progress_changed.emit()
    return latest_result


func profile_state() -> Dictionary:
    return {"evidence": evidence_ids(), "deductions": _deductions, "latest": _submitted, "closed": _archived}


func restore_profile(state: Dictionary) -> void:
    for id: Variant in _saved_array(state, "evidence"):
        if id is String and definition.evidence.has(id) and _has_all(definition.evidence[id].get("requires", [])):
            _evidence[id] = true
    var deductions: Variant = state.get("deductions")
    if deductions is Dictionary:
        for id: String in definition.deductions:
            var clues: Array[String] = []
            for clue: Variant in _saved_array(deductions, id):
                if clue is String:
                    clues.append(clue)
            for recipe: Array in definition.deductions[id].recipes:
                if clues.size() == recipe.size() and _has_all(recipe) and recipe.all(clues.has):
                    _deductions[id] = clues
                    break
    _archived = _restore_report(state.get("closed"))
    if not _archived.is_empty():
        archived_result = _evaluate_saved(_archived)
        if archived_result.score != 100:
            archived_result = {}
            _archived = {}
    _submitted = _restore_report(state.get("latest"))
    if _submitted.is_empty():
        _submitted = _archived
    if not _submitted.is_empty():
        report_answers.assign(_submitted.answers)
        report_timeline.assign(_submitted.timeline)
        report_citations.assign(_submitted.citations)
        latest_result = _evaluate_saved(_submitted)


func _restore_report(data: Variant) -> Dictionary:
    if not data is Dictionary or not data.get("answers") is Dictionary:
        return {}
    var answers: Dictionary[String, String] = {}
    for id: String in definition.solution.questions:
        var option: Variant = data.answers.get(id)
        if not option is String or not definition.solution.questions[id].options.has(option):
            return {}
        answers[id] = option
    var timeline: Array[String] = []
    for id: Variant in _saved_array(data, "timeline"):
        if not id is String or timeline.has(id) or not definition.solution.timeline_items.has(id):
            return {}
        timeline.append(id)
    if timeline.size() != definition.solution.timeline.size():
        return {}
    var citations: Array[String] = []
    for id: Variant in _saved_array(data, "citations"):
        if id is String and has_evidence(id) and not citations.has(id):
            citations.append(id)
    var evidence: Array[String] = []
    for id: Variant in _saved_array(data, "evidence"):
        if id is String and has_evidence(id) and not evidence.has(id):
            evidence.append(id)
    var deductions: Array[String] = []
    for id: Variant in _saved_array(data, "deductions"):
        if id is String and _deductions.has(id) and not deductions.has(id) \
                and _deductions[id].all(evidence.has):
            deductions.append(id)
    if definition.solution.get("require_all_deductions", false):
        var required := _deduction_citations(deductions)
        if citations.size() != required.size() or not required.all(citations.has):
            return {}
    return {"answers": answers, "timeline": timeline, "citations": citations,
        "evidence": evidence, "deductions": deductions}


func _evaluate_saved(report: Dictionary) -> Dictionary:
    return InvestigationScoring.evaluate(
        definition, report.evidence, report.deductions, report.answers, report.timeline, report.citations)


func _deduction_citations(deductions: Array[String]) -> Array[String]:
    var citations: Array[String] = []
    for deduction: String in deductions:
        for id: String in _deductions[deduction]:
            if not citations.has(id):
                citations.append(id)
    return citations


func _saved_array(data: Dictionary, key: String) -> Array:
    var entries: Variant = data.get(key)
    return entries if entries is Array else []


func _discover(id: String, source: String) -> bool:
    var entry: Dictionary = definition.evidence.get(id, {})
    if entry.is_empty() or entry.source != source or has_evidence(id):
        return false
    _evidence[id] = true
    progress_changed.emit()
    return true


func _has_all(required: Array) -> bool:
    for id: String in required:
        if not has_evidence(id):
            return false
    return true
