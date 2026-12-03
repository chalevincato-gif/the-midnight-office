extends Resource
class_name InvestigationCase

const Locale = preload("res://ui/game_locale.gd")

@export var case_number: String
@export var title: String
@export_multiline var briefing: String
@export var evidence: Dictionary
@export var clock_start: int
@export var clock_duration: int
@export var feeds: Dictionary
@export var recordings: CctvRecordingSet
@export var witness: Dictionary
@export var relations: Dictionary
@export var deductions: Dictionary
@export var solution: Dictionary
@export var scoring: Dictionary


func clock_text(minute: int) -> String:
    var absolute := clock_start + minute
    return "%02d:%02d" % [floori(float(absolute) / 60.0), absolute % 60]


func recording_time(cursor: float) -> String:
    return "%s:%02d" % [clock_text(floori(cursor)), floori(fposmod(cursor, 1.0) * 60.0)]


func recording_at(feed_id: String, cursor: float) -> Dictionary:
    if not recordings or event_at(feed_id, floori(cursor)).is_empty():
        return {}
    return recordings.segment_at(feed_id, cursor)


func event_at(feed_id: String, minute: int) -> Dictionary:
    var feed: Dictionary = feeds.get(feed_id, {})
    for event: Dictionary in feed.get("events", []):
        if minute >= int(event.start) and minute < int(event.end):
            return event
    return {}


func documents_at(station_id: String) -> Array[String]:
    var ids: Array[String] = []
    for id: String in evidence:
        var entry: Dictionary = evidence[id]
        if entry.station == station_id and entry.source == "document":
            ids.append(id)
    return ids


func evidence_name(id: String) -> String:
    return evidence_text(id, "name")


func evidence_text(id: String, field: String) -> String:
    return Locale.message(copy_key("EVIDENCE", id, field), evidence[id].get(field, ""))


func witness_text(id: String, field: String, english: String) -> String:
    return Locale.message(copy_key("WITNESS", id, field), english)


func copy_key(kind: String, id: String, field: String) -> String:
    return "%s_%s_%s_%s" % [case_number.replace(" ", "_"), kind, id.to_upper(), field.to_upper()]


func evidence_frame(id: String) -> String:
    var entry: Dictionary = evidence[id]
    if entry.has("frame"):
        return entry.frame
    if entry.source == "bookmark":
        for feed: String in feeds:
            var event := event_at(feed, entry.time)
            if event.get("evidence", "") == id:
                return event.frame
    return ""
