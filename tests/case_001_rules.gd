extends SceneTree

const CASE = preload("res://resources/cases/broken_display.tres")

var failures: int = 0


func _initialize() -> void:
    _check_content()
    _solve_and_score()
    print("CASE RULES failures=%d" % failures)
    quit(int(failures > 0))


func _check_content() -> void:
    _check(CASE.evidence.size() == 8 and CASE.deductions.size() == 3 and CASE.feeds.size() == 3, "Expected case scope")
    var seen := {}
    var frames := {}
    for id: String in CASE.evidence:
        var entry: Dictionary = CASE.evidence[id]
        _check(DetectiveOffice.PROMPTS.has(entry.station) and not entry.location.is_empty()
            and not entry.description.is_empty() and not entry.significance.is_empty(), "Complete evidence definition: " + id)
        if entry.has("frame"):
            _check(ResourceLoader.exists(entry.frame), "Document image resolves: " + id)
    for feed_id: String in CASE.feeds:
        var before := 0
        for event: Dictionary in CASE.feeds[feed_id].events:
            var start: int = event.start
            var end: int = event.end
            _check(start >= before and start < end and end <= CASE.clock_duration, "Ordered nonoverlapping window: " + event.title)
            _check(CASE.event_at(feed_id, start) == event and CASE.event_at(feed_id, end - 1) == event
                and CASE.event_at(feed_id, end) != event, "Inclusive start and exclusive end: " + event.title)
            _check(ResourceLoader.exists(event.frame) and not frames.has(event.frame), "Distinct frame resolves: " + event.title)
            frames[event.frame] = true
            if event.has("evidence"):
                var id: String = event.evidence
                _check(not seen.has(id) and CASE.evidence[id].source == "bookmark"
                    and CASE.evidence[id].time == start, "Bookmark agrees with evidence timestamp: " + id)
                seen[id] = true
            before = end
    _check(seen.size() == 4 and CASE.event_at("display", 9).is_empty()
        and CASE.event_at("corridor", 0).is_empty(), "Four bookmark observations and actual gaps")
    var actual_times: Array[String] = []
    for event_id: String in CASE.solution.timeline:
        var event: Dictionary = CASE.solution.timeline_items[event_id]
        actual_times.append(CASE.clock_text(CASE.evidence[event.source].time))
    _check(actual_times == ["20:52", "20:55", "20:57", "21:04"]
        and CASE.clock_text(CASE.evidence.incident_report.time) == "21:10"
        and CASE.clock_text(CASE.evidence.repair_request.time) == "20:45", "Canonical order and archive clock")
    for question: Dictionary in CASE.witness.questions.values():
        _check(_known_evidence(question.requires) and not question.response.is_empty(), "Witness condition resolves: " + question.prompt)
        if question.has("evidence"):
            _check(CASE.evidence[question.evidence].source == "testimony", "Witness source type")
    for deduction: Dictionary in CASE.deductions.values():
        for recipe: Array in deduction.recipes:
            _check(recipe.size() >= 2 and _known_evidence(recipe) and CASE.relations.has(deduction.relation),
                "Deduction recipe resolves: " + deduction.name)
    for support: Dictionary in CASE.solution.support:
        for recipe: Array in support.sets:
            _check(_known_evidence(recipe) and CASE.solution.questions.has(support.question), "Scoring support resolves: " + support.label)


func _solve_and_score() -> void:
    var session := InvestigationSession.new(CASE)
    _check(session.evidence_ids().is_empty() and session.deduction_ids().is_empty(), "Fresh session starts empty")
    _check(not session.can_submit_report() and session.submit_report().is_empty(), "Unfilled draft cannot submit")
    session.report_answers = {"outcome": "stolen", "person": "outsider", "method": "forced"}
    session.report_timeline.assign(["damage", "bench", "trolley", "access"])
    _check(session.can_submit_report(), "Complete incorrect report is allowed")
    var weak := session.submit_report()
    _check(weak.score == 0 and weak.missing.size() == 8 and not weak.questions[0].correct, "Weak report explains omissions and errors")
    session.report_timeline[0] = "bench"
    _check(not session.can_submit_report(), "Duplicate timeline choice cannot submit")

    _check(not session.collect_document("main_desk", "incident_report") and not session.collect_document("cctv", "display_access"), "Source and station required")
    _check(session.collect_document("archive", "incident_report") and not session.collect_document("archive", "incident_report"), "Document filing is idempotent")
    _check(session.collect_document("archive", "repair_request") and session.collect_document("main_desk", "latch_photo"), "Archive and desk documents reachable")
    _check(not session.bookmark("display", 0) and not session.bookmark("display", 3)
        and not session.bookmark("repair", 2) and not session.bookmark("display", 9), "Neutral clips, gaps and wrong cameras cannot file evidence")
    _check(not session.ask("initial_account").is_empty() and not session.ask("ask_request").is_empty()
        and session.ask("ask_transfer").is_empty() and not session.record_testimony("confront"), "Witness initially provides only available answers")
    _check(session.bookmark("display", 2) and not session.bookmark("display", 2) and session.bookmark("corridor", 5),
        "Key access and trolley only file once")
    _check(not session.question_available("ask_transfer") and not session.question_available("confront"), "A single transfer clue is insufficient")
    _check(session.bookmark("repair", 7) and session.question_available("ask_transfer")
        and not session.question_available("confront"), "Transfer question unlocks before confrontation")
    _check(session.bookmark("display", 14) and session.question_available("confront")
        and not session.record_testimony("confront"), "Confrontation needs all clues and must be heard first")
    var admission := session.ask("confront")
    _check(not admission.is_empty() and not session.has_evidence("witness_admission"), "Hearing a statement leaves it unfiled")
    _check(session.record_testimony("confront") and session.ask("confront") == admission
        and not session.record_testimony("confront") and session.evidence_ids().size() == 8, "All eight clues file once and testimony remains replayable")

    _check(not session.propose_deduction(["corridor_trolley", "repair_bench"], "contradicts").ok
        and not session.propose_deduction(["repair_bench", "repair_bench"], "sequence").ok
        and not session.propose_deduction(["fake_id", "repair_bench"], "sequence").ok,
        "Wrong relationship, duplicated clues and unknown IDs are rejected")
    _check(session.propose_deduction(["latch_photo", "display_access", "incident_report"], "contradicts").ok,
        "Forced entry recipe accepts order-independent selections")
    _check(session.propose_deduction(["corridor_trolley", "repair_bench"], "sequence").ok
        and session.propose_deduction(["display_access", "corridor_trolley", "repair_bench"], "sequence").ok,
        "Alternate relocation recipes grant one deduction")
    _check(session.propose_deduction(["witness_admission", "display_damage"], "corroborates").ok
        and session.deduction_ids().size() == 3, "All three deductions are reachable with retries")

    session.report_answers = {"outcome": "relocated", "person": "caretaker", "method": "staged"}
    session.report_timeline.assign(["access", "trolley", "bench", "damage"])
    _check(session.submit_report().score == 94, "Unsupported correct answers earn 94 with full evidence and deductions")
    session.report_citations.assign(["corridor_trolley", "repair_bench", "witness_admission", "display_damage", "unrelated"])
    var full := session.submit_report()
    _check(full.score == 100 and full.missing.is_empty() and full.timeline[3].correct, "Correct complete report earns 100")
    _check(weak.score == 0 and weak.missing.size() == 8, "Prior report feedback is a snapshot")
    var forged := InvestigationScoring.evaluate(CASE, [], [], session.report_answers, session.report_timeline, session.report_citations)
    _check(forged.score == 39 and not forged.support[0].correct, "Citations must have been collected")
    session.report_timeline.assign(["access", "bench", "trolley", "damage"])
    _check(session.submit_report().score == 90, "Timeline slots are scored individually")
    _check(InvestigationSession.new(CASE).evidence_ids().is_empty(), "Shared case definition stays separate from session progress")


func _known_evidence(ids: Array) -> bool:
    for id: String in ids:
        if not CASE.evidence.has(id):
            return false
    return true


func _check(condition: bool, description: String) -> void:
    if condition:
        print("PASS ", description)
    else:
        failures += 1
        push_error("FAIL " + description)
