extends Node

const BASE_URL := "http://127.0.0.1:8084"
const REGISTER := "RegisterUserMessage"
const LOGIN := "LoginUserMessage"
const STATS := "GetPlayerStatsMessage"
const LETTER := "CollectLetterMessage"
const ITEM := "CollectItemMessage"
const TIME := "RecordPlayTimeMessage"
const SHIFT := "RecordShiftMessage"
const LOGOUT := "LogoutUserMessage"

var token := ""
var base_url := BASE_URL


func register_user(username: String, password: String) -> Dictionary:
    return await _send(REGISTER, {"username": username, "password": password})


func login_user(username: String, password: String) -> Dictionary:
    return await _send(LOGIN, {"username": username, "password": password})


func logout_user() -> Dictionary:
    return await _send(LOGOUT)


func get_player_stats() -> Dictionary:
    return await _send(STATS)


func collect_letter(id: String) -> Dictionary:
    return await _send(LETTER, {"letterId": id})


func collect_item(id: String) -> Dictionary:
    return await _send(ITEM, {"itemId": id})


func record_play_time(event_id: String, seconds: int) -> Dictionary:
    return await _send(TIME, {"eventId": event_id, "seconds": seconds})


func record_shift(event: Dictionary) -> Dictionary:
    var payload := {
        "eventId": event.event_id, "detected": int(event.detected), "mistakes": int(event.mistakes),
        "score": int(event.score), "streak": int(event.streak), "seconds": int(event.seconds),
        "playedAt": int(event.played_at),
    }
    var contract := str(event.get("contract", ""))
    if not contract.is_empty():
        payload["contract"] = contract
    return await _send(SHIFT, payload)


func _send(operation: String, payload := {}) -> Dictionary:
    var node := HTTPRequest.new()
    node.timeout = 8.0 if operation in [REGISTER, LOGIN] else 3.0
    node.body_size_limit = 8192
    node.max_redirects = 0
    add_child(node)
    var headers := PackedStringArray(["Content-Type: application/json"])
    if not token.is_empty() and operation not in [REGISTER, LOGIN]:
        headers.append("Authorization: Bearer " + token)
    var path := "/api/" + operation.trim_suffix("Message").to_lower()
    var result := node.request(base_url + path, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
    if result != OK:
        node.queue_free()
        return {"ok": false, "error": "connection_failed"}
    var reply: Array = await node.request_completed
    node.queue_free()
    if reply[0] != HTTPRequest.RESULT_SUCCESS:
        return {"ok": false, "error": "connection_failed"}
    var data: Variant = JSON.parse_string(reply[3].get_string_from_utf8())
    if not data is Dictionary:
        return {"ok": false, "error": "invalid_response"}
    if reply[1] != 200:
        return {"ok": false, "error": str(data.get("error", "invalid_response"))}
    return {"ok": true, "data": data}
