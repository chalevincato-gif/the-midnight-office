extends RefCounted

const Survey = preload("res://scripts/expedition/survey_records.gd")

enum Status { LOCKED, AVAILABLE, DISCOVERED, COMPLETED }

const HUB := "office"
const YELLOW := "yellow"
const UTILITY := "utility"
const PLATFORM := "platform_0"
const SERVICE_LIFT_STOPS := [HUB, YELLOW, UTILITY, PLATFORM]
const YELLOW_FINDINGS := preload("res://scripts/expedition/survey_records.gd").YELLOW
const STATUS_LABELS := ["Locked", "Available", "Discovered", "Completed"]
const ENTRIES := {
    HUB: {
        "name": "Detective Office", "floor": "G",
        "description": "The foyer light is always on. Review and file your findings here.",
        "scene": "res://scenes/game/DetectiveOffice.tscn",
        "cases": ["CASE 001", "CASE 002", "CASE 003"], "return": HUB, "unlock": [], "findings": [],
        "atlas_position": Vector2(.22, .48),
        "links": ["yellow", "utility", PLATFORM],
    },
    "yellow": {
        "name": "Yellow Halls", "floor": "01",
        "description": "A yellow corridor answers lift 04. Its floor is missing from the building plan.",
        "scene": "res://scenes/expedition/YellowHalls.tscn",
        "cases": ["CASE 002"], "return": HUB, "unlock": [],
        "findings": YELLOW_FINDINGS, "links": [HUB],
        "atlas_position": Vector2(.62, .22), "atlas_mark": "LIFT 04",
        "atlas_pending": "Check the blind lift plate against the office records.",
        "atlas_open": "How does Lift 04 reach a landing outside the building plan?",
    },
    "utility": {
        "name": "Maintenance", "floor": "02",
        "description": "Follow the overhead conduit to the return circuit.",
        "locked_description": "File all three Yellow Halls observations to identify this landing.",
        "scene": "res://scenes/expedition/Utility.tscn",
        "cases": ["CASE 002"], "return": HUB, "unlock": YELLOW_FINDINGS,
        "findings": ["relay"], "return_requires": ["relay"], "links": [HUB],
        "atlas_position": Vector2(.71, .47), "atlas_mark": "RELAY R-04",
        "atlas_pending": "The return circuit still needs a field test.",
        "atlas_open": "Who installed the return circuit?",
    },
    PLATFORM: {
        "name": "Platform 0", "floor": "P0",
        "description": "Marrow Fen station. A departure was stamped at 02:17.",
        "locked_description": "File the completed CASE 002 report to open this route.",
        "scene": "res://scenes/expedition/PlatformZero.tscn",
        "cases": ["CASE 003"], "return": HUB, "unlock": [], "findings": [],
        "requires_case": "CASE 002", "completion_case": "CASE 003", "links": [HUB],
        "atlas_name": "Marrow Fen", "atlas_position": Vector2(.62, .72), "atlas_mark": "PLATFORM 0",
        "atlas_pending": "The station records still need to be reconciled.",
        "atlas_open": "Where did the passenger and the recorded luggage end up?",
    },
}


static func shift_name(id: String) -> String:
    return "Marrow Fen Station" if id == PLATFORM else ENTRIES[id].name


static func status(id: String, discoveries: Array[String], filed: Dictionary,
        completed_cases: Array[String] = []) -> Status:
    var entry: Dictionary = ENTRIES.get(id, {})
    if entry.is_empty() or not entry.unlock.all(func(required: String) -> bool: return filed.has(required)):
        return Status.LOCKED
    if entry.has("requires_case") and not completed_cases.has(entry.requires_case):
        return Status.LOCKED
    if id == HUB or discoveries.has(id):
        if entry.has("completion_case") and completed_cases.has(entry.completion_case):
            return Status.COMPLETED
        if not entry.findings.is_empty() and entry.findings.all(func(finding: String) -> bool: return filed.has(finding)):
            return Status.COMPLETED
        return Status.DISCOVERED
    return Status.AVAILABLE


static func can_travel(from: String, to: String, discoveries: Array[String],
        filed: Dictionary, observed: Dictionary, completed_cases: Array[String] = []) -> bool:
    var origin: Dictionary = ENTRIES.get(from, {})
    if origin.is_empty() or not origin.links.has(to) \
            or status(to, discoveries, filed, completed_cases) == Status.LOCKED:
        return false
    return to != origin.return or origin.get("return_requires", []).all(func(id: String) -> bool: return observed.has(id))


static func atlas_routes(discoveries: Array[String], survey: Survey, closed_cases: Array[String]) -> Array[Dictionary]:
    var routes: Array[Dictionary] = []
    var seen := {}
    for from: String in discoveries:
        for to: String in ENTRIES[from].links:
            if not discoveries.has(to) or seen.has([to, from]):
                continue
            seen[[from, to]] = true
            var landing: String = to if from == HUB else from
            var confirmed := false
            match landing:
                "yellow":
                    confirmed = survey.deduction_confirmed
                "utility":
                    confirmed = survey.observed.has("relay")
                PLATFORM:
                    confirmed = closed_cases.has(ENTRIES[PLATFORM].completion_case)
            routes.append({"from": from, "to": to, "confirmed": confirmed})
    return routes
