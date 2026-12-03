extends RefCounted

const INTERVAL_MS := 10000

var _last := -1
var _active := false
var _elapsed := 0


func sample(eligible: bool, now: int) -> void:
    var span := now - _last
    if _active and eligible and _last >= 0 and span >= 0 and span <= 2500:
        _elapsed += span
    _last = now
    _active = eligible


func interrupt() -> void:
    _active = false


func heartbeat_due() -> bool:
    return _elapsed >= INTERVAL_MS


func seconds_to_send() -> int:
    return mini(_elapsed / 1000, 15)


func acknowledge(seconds: int) -> void:
    _elapsed -= seconds * 1000


func reset() -> void:
    _last = -1
    _active = false
    _elapsed = 0
