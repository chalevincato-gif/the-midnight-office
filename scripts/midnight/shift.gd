extends RefCounted

const Stops = preload("res://scripts/expedition/destinations.gd")
enum Outcome { RUNNING, COMPLETE, STRIKES, TIME, RETURN_TO_OFFICE }

const QUOTA := 5
const STRIKES := 3
const DURATION := 270.0

var schedule: Array[Dictionary] = []
var elapsed := 0.0
var detected := 0
var mistakes := 0
var score := 0
var streak := 0
var best_streak := 0
var outcome := Outcome.RUNNING
var next_index := 0
var overlap := 1
var multi_location := false
var assignment: Array[String] = []
var released: Dictionary[String, float] = {}
var reported: Dictionary[String, bool] = {}
var _stops: Dictionary[String, String] = {}


func begin(catalogue: Array[Dictionary], seed_value: int, level: int, multi := false) -> void:
    var random := RandomNumberGenerator.new()
    random.seed = seed_value
    multi_location = multi
    if multi_location:
        _plan_route(catalogue, random)
        return
    assignment.append(Stops.HUB)
    var by_prop := {}
    for entry: Dictionary in catalogue:
        if not by_prop.has(entry.prop):
            by_prop[entry.prop] = []
        by_prop[entry.prop].append(entry)
    var candidates := by_prop.keys()
    overlap = mini(3, 1 + level / 2)
    for index in QUOTA:
        var prop: String = candidates.pop_at(random.randi_range(0, candidates.size() - 1))
        var variants: Array = by_prop[prop]
        var entry: Dictionary = variants[random.randi_range(0, variants.size() - 1)]
        schedule.append({"id": entry.id, "at": 18.0 + index * 42.0 + random.randf_range(-4, 4)})


func _plan_route(catalogue: Array[Dictionary], random: RandomNumberGenerator) -> void:
    var stops := Stops.SERVICE_LIFT_STOPS.duplicate()
    var count := random.randi_range(2, 3)
    for i in count:
        assignment.append(stops.pop_at(random.randi_range(0, stops.size() - 1)))
    for index in count:
        var stop := assignment[index]
        var targets := {}
        for entry: Dictionary in catalogue:
            if entry.get("location", Stops.HUB) == stop:
                if not targets.has(entry.prop):
                    targets[entry.prop] = []
                targets[entry.prop].append(entry.id)
        var choices := targets.keys()
        var quantity := QUOTA / count + int(index < QUOTA % count)
        for visit_index in quantity:
            var prop: String = choices.pop_at(random.randi_range(0, choices.size() - 1))
            var variants: Array = targets[prop]
            var id: String = variants[random.randi_range(0, variants.size() - 1)]
            _stops[id] = stop
            schedule.append({"id":id, "location":stop, "at":1.5 + visit_index * 5.0 + random.randf_range(0, 3)})
    schedule.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
    assignment.sort_custom(func(a: String, b: String) -> bool:
        return Stops.SERVICE_LIFT_STOPS.find(a) < Stops.SERVICE_LIFT_STOPS.find(b))


func advance(delta: float, active_count: int) -> String:
    if outcome != Outcome.RUNNING:
        return ""
    elapsed += delta
    if elapsed >= DURATION:
        elapsed = DURATION
        outcome = Outcome.TIME
    if outcome != Outcome.RUNNING or next_index >= schedule.size() or (not multi_location and active_count >= overlap):
        return ""
    var event := schedule[next_index]
    if elapsed < event.at:
        return ""
    event["released"] = elapsed
    released[event.id] = float(event.at) if multi_location else elapsed
    next_index += 1
    return event.id


func anomalies_at(stop: String) -> Array[String]:
    var result: Array[String] = []
    for id: String in released:
        if _stops.get(id, "") == stop and not reported.has(id):
            result.append(id)
    return result


func remaining_at(stop: String) -> int:
    var count := 0
    for id: String in _stops:
        if _stops[id] == stop and not reported.has(id):
            count += 1
    return count


func can_report(id: String, stop: String) -> bool:
    return outcome == Outcome.RUNNING and _stops.get(id, "") == stop and released.has(id) and not reported.has(id)


func report_scheduled(id: String, stop: String) -> int:
    if outcome != Outcome.RUNNING:
        return 0
    if not can_report(id, stop):
        return report(-1.0)
    reported[id] = true
    var points := report(elapsed - released[id])
    if outcome == Outcome.COMPLETE and stop != Stops.HUB:
        outcome = Outcome.RETURN_TO_OFFICE
    return points


func report(age: float) -> int:
    if age < 0.0:
        mistakes += 1
        streak = 0
        score -= 30
        if mistakes >= STRIKES:
            outcome = Outcome.STRIKES
        return -30
    detected += 1
    streak += 1
    best_streak = maxi(best_streak, streak)
    var points := 100 + maxi(0, 30 - int(age * 2.0)) + (streak - 1) * 15
    score += points
    if detected == QUOTA:
        outcome = Outcome.COMPLETE
    return points
