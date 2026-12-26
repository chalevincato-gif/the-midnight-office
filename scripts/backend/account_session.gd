extends Node

signal changed
signal session_expired

const Statistics = preload("res://scripts/backend/player_statistics.gd")
const Client = preload("res://scripts/backend/backend_client.gd")
const Storage = preload("res://scripts/backend/account_storage.gd")
const Progress = preload("res://scripts/progress/account_progress.gd")

var progress := Progress.new()
var _client := Client.new()
var _storage: Storage
var _closing := false


func build(directory: String, manage_window_close := true) -> void:
    _storage = Storage.new(directory)
    add_child(_client)
    add_child(progress)
    progress.build(_client, _storage)
    progress.changed.connect(changed.emit)
    progress.session_expired.connect(_expire)
    if manage_window_close:
        get_tree().auto_accept_quit = false
        get_window().close_requested.connect(close_game)


func signed_in() -> bool:
    return not progress.stats.is_empty()


func restore(allow_cached := false) -> String:
    var saved := _storage.read("session")
    var token: Variant = saved.get("token")
    if not token is String or token.length() != 43:
        return ""
    _client.token = token
    var answer := await _client.get_player_stats()
    if _client.token != token:
        return ""
    if not answer.ok:
        if allow_cached and answer.error == "connection_failed" and saved.get("username") is String:
            var cached: Dictionary = _storage.read("progress-" + saved.username.sha256_text()).get("stats", {})
            if Statistics.valid(cached) and cached.username == saved.username:
                progress.open(cached)
                progress.last_sync_error = "connection_failed"
                return ""
        _client.token = ""
        if answer.error == "session_invalid":
            _storage.clear("session")
        return str(answer.error)
    if not Statistics.valid(answer.data):
        _client.token = ""
        return "invalid_response"
    progress.open(answer.data)
    _storage.write("session", {"token": token, "username": answer.data.username})
    progress.checkpoint()
    progress.sync()
    return ""


func authenticate(username: String, password: String, register: bool) -> String:
    if username.strip_edges().length() < 3:
        return "username_invalid"
    if register and (password.length() < 8 or password.length() > 128):
        return "password_length"
    if password.is_empty():
        return "credentials_invalid"
    var answer: Dictionary
    if register:
        answer = await _client.register_user(username, password)
    else:
        answer = await _client.login_user(username, password)
    if not answer.ok:
        return str(answer.error)
    var token: Variant = answer.data.get("token")
    if not token is String or token.length() != 43 or not Statistics.valid(answer.data.get("stats")):
        return "invalid_response"
    _client.token = token
    var stored := _storage.write("session", {"token": token, "username": answer.data.stats.username})
    progress.open(answer.data.stats)
    progress.checkpoint()
    if not stored:
        progress.last_sync_error = "local_write_failed"
    progress.sync()
    return ""


func logout() -> String:
    progress.checkpoint()
    await _flush()
    if not signed_in():
        return ""
    var answer := await _client.logout_user()
    if not answer.ok and answer.error != "session_invalid":
        return str(answer.error)
    _expire(false)
    return ""


func tick(playing: bool) -> void:
    var window := get_window()
    progress.tick(playing and not _closing and window.has_focus() and window.mode != Window.MODE_MINIMIZED)


func record_shift(detected: int, mistakes: int, score: int, streak: int, seconds: int, contract := "") -> void:
    progress.record_shift(detected, mistakes, score, streak, seconds, contract)


func close_game() -> void:
    if _closing:
        return
    _closing = true
    progress.interrupt()
    progress.checkpoint()
    await _flush()
    get_tree().quit()


func _flush() -> void:
    progress.sync()
    var deadline := Time.get_ticks_msec() + 3500
    while progress.pending_count() > 0 and Time.get_ticks_msec() < deadline:
        await get_tree().create_timer(0.06).timeout


func _expire(show_login := true) -> void:
    _client.token = ""
    _storage.clear("session")
    progress.leave()
    if show_login:
        session_expired.emit()


func _notification(what: int) -> void:
    if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED] and is_instance_valid(progress):
        progress.interrupt()
