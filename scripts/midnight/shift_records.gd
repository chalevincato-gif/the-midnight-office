extends RefCounted

const Shift = preload("res://scripts/midnight/shift.gd")
const Stops = preload("res://scripts/expedition/destinations.gd")
const RECENT_LIMIT := 24
const MILESTONES := {
    "first_watch": ["First Watch", "Complete a shift."],
    "clean_sheet": ["Clean Sheet", "Complete a shift without a false report."],
    "steady_run": ["Steady Run", "Complete five consecutive shifts."],
    "all_floors": ["All Floors", "Visit all four floors across your shifts."],
    "full_circuit": ["Circuit Filed", "Complete a Full Circuit."],
    "daily_watch": ["Daily Watch", "Complete a Daily Challenge."],
    "catalogued": ["Catalogue Complete", "Correctly report all 27 anomalies."],
}

var recent: Array
var bests: Dictionary
var daily: Dictionary
var earned: Dictionary
var floors: Dictionary
var discoveries: Dictionary
var chain := 0
var best_chain := 0


func _init(local: Dictionary) -> void:
    var source: Dictionary = local.get("shift_archive", {}) if local.get("shift_archive") is Dictionary else {}
    recent = source.get("recent", []) if source.get("recent") is Array else []
    bests = _read_map(source, "bests")
    daily = _read_map(source, "daily")
    earned = _read_map(source, "earned")
    floors = _read_map(source, "floors")
    discoveries = _read_map(source, "discoveries")
    chain = int(source.get("chain", 0))
    best_chain = int(source.get("best_chain", 0))
    if int(local.get("completed", 0)) > 0 and not earned.has("first_watch"):
        earned["first_watch"] = true
    # Recover dates from surviving entries while preserving older undated awards.
    for entry: Dictionary in recent:
        for id: String in entry.get("awards", []):
            if earned.get(id) is bool and not str(entry.get("date", "")).is_empty():
                earned[id] = entry.date


func _read_map(source: Dictionary, key: String) -> Dictionary:
    return source[key] if source.get(key) is Dictionary else {}


func record(shift: Shift) -> Dictionary:
    var completed := shift.outcome == Shift.Outcome.COMPLETE
    var daily_record: Dictionary = daily.get(shift.date, {}) if shift.contract == Shift.DAILY else {}
    var credited := not bool(daily_record.get("credited", false))
    var awards: Array[String] = []
    if credited:
        chain = chain + 1 if completed else 0
        best_chain = maxi(best_chain, chain)
        for stop: String in shift.visited:
            floors[stop] = true
        for id: String in shift.reported:
            discoveries[id] = true
        _award("first_watch", completed, shift.date, awards)
        _award("clean_sheet", completed and shift.mistakes == 0, shift.date, awards)
        _award("steady_run", best_chain >= 5, shift.date, awards)
        _award("all_floors", floors.size() >= Stops.SERVICE_LIFT_STOPS.size(), shift.date, awards)
        _award("full_circuit", completed and shift.contract == Shift.CIRCUIT, shift.date, awards)
        _award("daily_watch", completed and shift.contract == Shift.DAILY, shift.date, awards)
        _award("catalogued", discoveries.size() >= 27, shift.date, awards)
    var entry := {"date": shift.date, "contract": shift.contract, "score": shift.score,
        "accuracy": shift.accuracy(), "correct": shift.detected, "mistakes": shift.mistakes,
        "streak": shift.best_streak, "seconds": shift.elapsed, "floors": shift.visited.duplicate(),
        "awards": awards, "outcome": shift.outcome}
    recent.push_front(entry)
    if recent.size() > RECENT_LIMIT:
        recent.resize(RECENT_LIMIT)
    var contract_best := _beats(entry, bests.get(shift.contract, {}))
    var daily_best := false
    if contract_best:
        bests[shift.contract] = entry
    if shift.contract == Shift.DAILY:
        daily_best = _beats(entry, daily_record.get("best", {}))
        if daily_best:
            daily_record["best"] = entry
        daily_record["credited"] = not credited or completed
        daily[shift.date] = daily_record
    return {"credited": credited, "awards": awards, "contract_best": contract_best,
        "daily_best": daily_best, "first_daily_clear": shift.contract == Shift.DAILY and credited and completed}


func _award(id: String, condition: bool, day: String, awards: Array[String]) -> void:
    if condition and not earned.has(id):
        earned[id] = day if not day.is_empty() else true
        awards.append(id)


func _beats(entry: Dictionary, previous: Dictionary) -> bool:
    if previous.is_empty():
        return true
    var cleared := int(entry.outcome) == Shift.Outcome.COMPLETE
    var previous_cleared := int(previous.outcome) == Shift.Outcome.COMPLETE
    if cleared != previous_cleared:
        return cleared
    if entry.score != previous.score:
        return entry.score > previous.score
    if entry.accuracy != previous.accuracy:
        return entry.accuracy > previous.accuracy
    return entry.seconds < previous.seconds


func snapshot() -> Dictionary:
    return {"recent": recent, "bests": bests, "daily": daily, "earned": earned,
        "floors": floors, "discoveries": discoveries, "chain": chain, "best_chain": best_chain}
