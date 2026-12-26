extends Node

signal changed
signal session_expired

const Catalog = preload("res://scripts/casework/field_collection.gd")
const Statistics = preload("res://scripts/backend/player_statistics.gd")
const Client = preload("res://scripts/backend/backend_client.gd")
const Storage = preload("res://scripts/backend/account_storage.gd")
const Tracker = preload("res://scripts/progress/play_time_tracker.gd")

enum Event { LETTER, ITEM, TIME, SHIFT }

var collection := Catalog.new()
var stats: Dictionary = {}
var last_sync_error := ""
var _client: Client
var _storage: Storage
var _events: Array = []
var _sleeves: Array = []
var _letters: Array = []
var _tracker := Tracker.new()
var _syncing := false
var _revision := 0
var _next_attempt := 0


func build(client: Client, storage: Storage) -> void:
    _client = client
    _storage = storage


func open(data: Dictionary) -> void:
    _revision += 1
    _syncing = false
    _tracker.reset()
    stats = data
    var cached := _storage.read(_key())
    _events = cached.get("events", []) if cached.get("events") is Array else []
    _sleeves = cached.get("sleeves", []) if cached.get("sleeves") is Array else []
    _rebuild_collections()
    _next_attempt = 0
    last_sync_error = ""
    changed.emit()


func leave() -> void:
    _revision += 1
    _tracker.reset()
    _syncing = false
    stats.clear()
    _events = []
    _sleeves = []
    _letters = []
    collection = Catalog.new()
    last_sync_error = ""
    changed.emit()


func tick(active: bool) -> void:
    if stats.is_empty():
        return
    var now := Time.get_ticks_msec()
    _tracker.sample(active, now)
    if _tracker.heartbeat_due():
        checkpoint()
    if not _events.is_empty() and now >= _next_attempt:
        sync()


func interrupt() -> void:
    _tracker.interrupt()


func checkpoint() -> void:
    if stats.is_empty():
        return
    var seconds := _tracker.seconds_to_send()
    while seconds > 0:
        _events.append({"kind": Event.TIME, "event_id": _event_id(), "seconds": seconds})
        _tracker.acknowledge(seconds)
        seconds = _tracker.seconds_to_send()
    _persist()


func has_letter(id: String) -> bool:
    return _letters.has(id)


func record_letter(id: String) -> bool:
    if has_letter(id) or stats.is_empty():
        return false
    _letters.append(id)
    _record(Event.LETTER, id)
    return true


func record_item(id: String, location: String) -> bool:
    if stats.is_empty() or not collection.file_record(id, location):
        return false
    _record(Event.ITEM, id)
    return true


func sleeve(id: String) -> bool:
    if not collection.sleeve(id):
        return false
    _sleeves = collection.sleeves()
    _persist()
    changed.emit()
    return true


func pending_count() -> int:
    return _events.size()


func record_shift(detected: int, mistakes: int, score: int, streak: int, seconds: int, contract := "") -> void:
    if stats.is_empty():
        return
    _events.append({"kind":Event.SHIFT, "event_id":_event_id(), "detected":detected,
        "mistakes":mistakes, "score":score, "streak":streak, "seconds":seconds,
        "played_at":int(Time.get_unix_time_from_system()), "contract":contract})
    _persist()
    _next_attempt = 0
    changed.emit()
    sync()


func _record(kind: Event, id: String) -> void:
    _events.append({"kind": kind, "id": id})
    checkpoint()
    _next_attempt = 0
    changed.emit()
    sync()


func sync() -> void:
    if _syncing or _events.is_empty() or stats.is_empty() or _client.token.is_empty():
        return
    _syncing = true
    var revision := _revision
    while not _events.is_empty() and revision == _revision:
        var answer := await _send_event(_events.front())
        if revision != _revision:
            return
        if not answer.ok or not Statistics.valid(answer.get("data")) or answer.data.username != stats.username:
            _syncing = false
            last_sync_error = str(answer.get("error", "invalid_response"))
            _next_attempt = Time.get_ticks_msec() + 3500
            changed.emit()
            if last_sync_error == "session_invalid":
                session_expired.emit()
            return
        _events.pop_front()
        stats = answer.data
        _rebuild_collections()
        last_sync_error = ""
        _persist()
        changed.emit()
    _syncing = false


func _send_event(event: Dictionary) -> Dictionary:
    match int(event.get("kind", -1)):
        Event.LETTER:
            return await _client.collect_letter(str(event.get("id", "")))
        Event.ITEM:
            return await _client.collect_item(str(event.get("id", "")))
        Event.TIME:
            return await _client.record_play_time(str(event.get("event_id", "")), int(event.get("seconds", 0)))
        Event.SHIFT:
            return await _client.record_shift(event)
    return {"ok": false, "error": "invalid_request"}


func _rebuild_collections() -> void:
    collection = Catalog.new()
    _letters = stats.letter_ids.duplicate()
    var item_ids: Array = stats.collected.duplicate()
    for entry: Dictionary in _events:
        if entry.kind == Event.LETTER and not _letters.has(entry.id):
            _letters.append(entry.id)
        elif entry.kind == Event.ITEM and not item_ids.has(entry.id):
            item_ids.append(entry.id)
    for id: String in item_ids:
        if Catalog.RECORDS.has(id):
            collection.file_record(id, Catalog.RECORDS[id][0])
    for id: String in _sleeves:
        collection.sleeve(id)


func _persist() -> void:
    if not _storage.write(_key(), {"events": _events, "sleeves": _sleeves, "stats": stats}):
        last_sync_error = "local_write_failed"


func _key() -> String:
    return "progress-" + str(stats.username).sha256_text()


func _event_id() -> String:
    var bytes := Crypto.new().generate_random_bytes(16)
    bytes[6] = (bytes[6] & 15) | 64
    bytes[8] = (bytes[8] & 63) | 128
    var hex := bytes.hex_encode()
    return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20)]
