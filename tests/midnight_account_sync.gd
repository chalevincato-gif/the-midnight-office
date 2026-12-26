extends SceneTree

const Session = preload("res://scripts/backend/account_session.gd")
const Client = preload("res://scripts/backend/backend_client.gd")
const OFFLINE := "http://127.0.0.1:1"
var _directory := "res://.godot/midnight-sync-%d" % Time.get_ticks_usec()


func _initialize() -> void:
    call_deferred("_test")


func _test() -> void:
    var first := _new_session()
    var username := "midnight_" + Crypto.new().generate_random_bytes(6).hex_encode()
    var password := Crypto.new().generate_random_bytes(14).hex_encode()
    var error := await first.authenticate(username, password, true)
    if not _check(error.is_empty() and first.signed_in(), "Godot registration"):
        return
    first._client.base_url = OFFLINE
    first.record_shift(5, 1, 620, 4, 201)
    if not _check(await _until(first, 1, "connection_failed"), "offline receipt retained"):
        return
    first.queue_free()
    await process_frame
    await process_frame

    var second := _new_session()
    second._client.base_url = OFFLINE
    error = await second.restore(true)
    if not _check(error.is_empty() and second.signed_in() and second.progress.pending_count() == 1,
            "offline account and outbox restored from disk"):
        return
    second.record_shift(0, 2, -90, 0, 24, "precision")
    if not _check(await _until(second, 2, "connection_failed"), "second offline receipt retained"):
        return
    second._client.base_url = Client.BASE_URL
    if not _check(await _until(second, 0, ""), "Godot sync on reconnection"):
        print("Pending receipts: ", second.progress.pending_count(), ", sync status: ", second.progress.last_sync_error)
        return
    var stats: Dictionary = second.progress.stats.midnight
    if not _check(stats.shifts == 2 and stats.best_score == 620 and stats.play_seconds == 225, "server totals"):
        return
    second.record_shift(0, 0, 0, 0, 420, "extended")
    if not _check(await _until(second, 0, "") and second.progress.stats.midnight.play_seconds == 645,
            "extended timeout syncs through the real client"):
        return
    error = await second.logout()
    if not _check(error.is_empty() and not second.signed_in(), "Godot logout"):
        return
    error = await second.authenticate(username, password, false)
    if not _check(error.is_empty() and second.progress.stats.midnight.shifts == 3, "Godot login restores synced shifts"):
        return
    await second.logout()
    print("Midnight account: offline restart, reconnect, logout and login passed.")
    quit()


func _new_session() -> Session:
    var session := Session.new()
    root.add_child(session)
    session.build(_directory)
    return session


func _until(session: Session, pending: int, error: String) -> bool:
    for i in 160:
        session.tick(false)
        if session.progress.pending_count() == pending and session.progress.last_sync_error == error:
            return true
        await create_timer(.05).timeout
    return false


func _check(ok: bool, stage: String) -> bool:
    if not ok:
        push_error("Midnight account test failed at " + stage)
        quit(1)
    return ok
