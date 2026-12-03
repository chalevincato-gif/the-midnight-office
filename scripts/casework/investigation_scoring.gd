extends RefCounted
class_name InvestigationScoring


static func evaluate(definition: InvestigationCase, evidence: Array[String],
        deductions: Array[String], answers: Dictionary[String, String],
        order: Array[String], citations: Array[String]) -> Dictionary:
    var rules := definition.scoring
    var solution := definition.solution
    var missing: Array[String] = []
    for id: String in definition.evidence:
        if not evidence.has(id):
            missing.append(id)
    var deduction_count := 0
    for id: String in definition.deductions:
        if deductions.has(id):
            deduction_count += 1

    var question_results: Array[Dictionary] = []
    var correct: Dictionary[String, bool] = {}
    for id: String in solution.questions:
        var question: Dictionary = solution.questions[id]
        var response: String = answers.get(id, "")
        correct[id] = response == question.correct
        question_results.append({
            "label": question.label, "correct": correct[id],
            "selected": question.options.get(response, "Unanswered"),
            "expected": question.options[question.correct],
        })

    var timeline_matches := 0
    var timeline_results: Array[Dictionary] = []
    for position: int in solution.timeline.size():
        var expected: String = solution.timeline[position]
        var selected: String = order[position] if position < order.size() else ""
        var event: Dictionary = solution.timeline_items[expected]
        var is_correct := selected == expected
        timeline_matches += int(is_correct)
        timeline_results.append({
            "correct": is_correct, "expected": event.label,
            "selected": solution.timeline_items.get(selected, {}).get("label", "Unanswered"),
            "time": definition.clock_text(definition.evidence[event.source].time),
        })

    var explanation := int(correct.get("outcome", false)) * int(rules.outcome_answer)
    explanation += int(correct.get("method", false)) * int(rules.method_answer)
    var support_results: Array[Dictionary] = []
    for criterion: Dictionary in solution.support:
        var supported: bool = correct.get(criterion.question, false) and _matches_support(criterion.sets, evidence, citations)
        explanation += int(supported) * int(rules.support_each)
        support_results.append({"label": criterion.label, "correct": supported, "hint": criterion.hint})

    var parts: Array[Dictionary] = [
        _part("Evidence collected", _proportion(definition.evidence.size() - missing.size(), definition.evidence.size(), rules.evidence), rules.evidence),
        _part("Deductions established", _proportion(deduction_count, definition.deductions.size(), rules.deductions), rules.deductions),
        _part("Timeline reconstruction", _proportion(timeline_matches, solution.timeline.size(), rules.timeline), rules.timeline),
        _part("Responsible person", int(correct.get("person", false)) * int(rules.person), rules.person),
        _part("Explanation and citations", mini(explanation, rules.support), rules.support),
    ]
    var score := 0
    for part: Dictionary in parts:
        score += int(part.earned)
    return {
        "score": score, "parts": parts, "missing": missing, "questions": question_results,
        "timeline": timeline_results, "support": support_results, "summary": solution.summary,
    }


static func _matches_support(sets: Array, evidence: Array[String], citations: Array[String]) -> bool:
    for combination: Array in sets:
        var supported := not combination.is_empty()
        for id: String in combination:
            if not evidence.has(id) or not citations.has(id):
                supported = false
                break
        if supported:
            return true
    return false


static func _proportion(earned: int, count: int, maximum: int) -> int:
    return roundi(float(earned) * maximum / maxi(1, count))


static func _part(label: String, earned: int, maximum: int) -> Dictionary:
    return {"label": label, "earned": earned, "maximum": maximum}
