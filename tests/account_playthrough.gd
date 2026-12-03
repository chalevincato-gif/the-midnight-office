extends "res://tests/office_hub_playthrough.gd"

const Tracker = preload("res://scripts/progress/play_time_tracker.gd")
const AccountLocale = preload("res://ui/game_locale.gd")
var _directory := "user://casework-account-test"
var _disconnect_signal := ""


func _run() -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--directory="):
            _directory = argument.trim_prefix("--directory=")
        elif argument.begins_with("--disconnect-signal="):
            _disconnect_signal = argument.trim_prefix("--disconnect-signal=")
    root.set_meta("casework_profile_path", "")
    root.set_meta("casework_account_test", true)
    root.set_meta("casework_account_directory", _directory)
    rendered = DisplayServer.get_name() != "headless"
    if rendered:
        root.size = Vector2i(960, 540)
        root.set_flag(Window.FLAG_ALWAYS_ON_TOP, true)
        root.grab_focus()
    change_scene_to_file(OFFICE)
    await scene_changed
    office = current_scene as DetectiveOffice
    hero = office.player
    var panel := office._account_panel
    await _idle()
    _clock_rules()
    if "--offline" in OS.get_cmdline_user_args():
        panel._username.text = "qa_offline"
        panel._password.text = "disposable-password"
        panel._login.pressed.emit()
        await _idle()
        _check(panel._error == "connection_failed" and not office._accounts.signed_in(), "Disconnected login reports failure without granting an account")
        panel._language.pressed.emit()
        _check("无法连接后端" in panel._status.text, "Disconnected login displays Chinese recovery instructions")
        panel._offline.pressed.emit()
        _check(hero.controls_enabled, "Explicit offline mode enters the existing local game")
    elif not _disconnect_signal.is_empty():
        await _queue_disconnected_letter()
    elif "--verify-replay" in OS.get_cmdline_user_args():
        await _drain()
        _check(office._accounts.signed_in() and office._accounts.progress.stats.get("letters") == 3,
            "The fresh process replayed the third letter into PostgreSQL")
        _check(office._accounts.progress.pending_count() == 0 and office.active_collection().has_record("cleaning_round"),
            "The acknowledged queue is empty and the earlier collection still exists")
    elif "--restore" in OS.get_cmdline_user_args():
        var stats := office._accounts.progress.stats
        _check(office._accounts.signed_in() and stats.get("letters", 0) == 2, "Fresh game process restores the saved authenticated session and both letters")
        _check(office.active_collection().has_record("cleaning_round"), "Fresh game process restores the recorded object")
        _check(stats.get("play_seconds", 0) >= 2, "Fresh process restores normally flushed playtime")
    else:
        await _play_account()
        if rendered and failures == 0:
            panel._enter.pressed.emit()
            await _wait(2.6)
            print("GAME ACCOUNT: %d passed, %d failed; requesting normal window shutdown" % [checks - failures, failures])
            root.close_requested.emit()
            return
    AccountLocale.select("en")
    print("GAME ACCOUNT: %d passed, %d failed" % [checks - failures, failures])
    quit(int(failures > 0))


func _play_account() -> void:
    var panel := office._account_panel
    var account := office._accounts
    var username := "qa_game_" + Crypto.new().generate_random_bytes(6).hex_encode()
    var password := Crypto.new().generate_random_bytes(16).hex_encode()
    _check(panel.visible and not hero.controls_enabled, "Login screen suspends the playable world")
    _check(panel._password.secret and panel._login.text == "Sign in", "English account UI masks passwords")
    panel._language.pressed.emit()
    _check(panel._login.text == "登录" and panel._register.text == "注册", "Chinese account buttons update in the same process")
    panel._username.text = username
    panel._password.text = "short"
    panel._register.pressed.emit()
    await _idle()
    _check(panel._error == "password_length", "Godot validates a short registration password")
    panel._password.text = password
    panel._register.pressed.emit()
    await _idle()
    _check(account.signed_in() and panel._password.text.is_empty() and "累计游玩时长" in panel._totals.text,
        "Real registration opens Chinese statistics and clears the password field (%s)" % panel._error)
    if not account.signed_in():
        return
    _check(account.progress.stats.logins == 1 and account.progress.stats.play_seconds == 0,
        "Registration starts a session and excludes login screen time")
    panel._enter.pressed.emit()
    if not await _visit_correspondence():
        return
    await _wait(.2)
    _button(office._reader, "FileAccountLetter").pressed.emit()
    _check(_button(office._reader, "FileAccountLetter").disabled, "The collected letter can no longer be filed again")
    (office._reader._index.get_child(1) as Button).pressed.emit()
    _button(office._reader, "FileAccountLetter").pressed.emit()
    office._close_reader()
    office.fieldwork._travel("yellow")
    await _wait(1.15)
    office.fieldwork._inspect_collection("cleaning_round")
    _button(office.fieldwork._inspection, "KeepFieldCopy").pressed.emit()
    office.fieldwork._inspect_collection("cleaning_round")
    _check(_button(office.fieldwork._inspection, "KeepFieldCopy").disabled, "The original field interaction reflects the account collection")
    office.fieldwork._close_inspection()
    office.fieldwork._travel("office")
    await _wait(1.1)
    await _drain()
    var stats := account.progress.stats
    _check(stats.letters == 2 and stats.collected == ["cleaning_round"], "Letter and field UI write actual server collection IDs")
    _check(office.profile.field_collection.files().is_empty(), "Signed-in collection leaves the local profile untouched")
    office._pause_exploration()
    var previous := account.progress._tracker.seconds_to_send()
    await _wait(1.1)
    _check(account.progress._tracker.seconds_to_send() == previous, "Office settings pause the active timer")
    if rendered:
        office._resume_exploration()
        root.grab_focus()
        var accounted := float(account.progress.stats.play_seconds) + account.progress._tracker._elapsed / 1000.0
        await _wait(1.4)
        var elapsed := float(account.progress.stats.play_seconds) + account.progress._tracker._elapsed / 1000.0
        _check(elapsed > accounted and root.has_focus(),
            "Foreground gameplay resumes the active timer (window focus %s, mode %s, controls %s)" % [root.has_focus(), root.mode, hero.controls_enabled])
    office._open_account()
    panel._logout.pressed.emit()
    await _idle()
    _check(not account.signed_in(), "Godot sign-out revokes its live session")
    panel._password.text = password
    panel._login.pressed.emit()
    await _idle()
    _check(account.signed_in() and account.progress.stats.get("logins", 0) == 2, "Godot signs back into the same account")
    _check(account.progress.stats.get("letters", 0) == 2 and office.active_collection().has_record("cleaning_round"),
        "Godot sign-in restores both letters and the recorded object")


func _clock_rules() -> void:
    var clock := Tracker.new()
    clock.sample(false, 1000)
    clock.sample(true, 21000)
    clock.sample(true, 23000)
    clock.sample(true, 25000)
    clock.interrupt()
    clock.sample(false, 85000)
    clock.sample(true, 105000)
    clock.sample(true, 107000)
    clock.sample(true, 109000)
    clock.sample(true, 111000)
    _check(clock.heartbeat_due() and clock.seconds_to_send() == 10,
        "Monotonic timer excludes menu and unfocused gaps and accumulates across them")
    clock.acknowledge(10)
    _check(not clock.heartbeat_due() and clock.seconds_to_send() == 0, "A checkpoint consumes precisely one interval")


func _visit_correspondence() -> bool:
    await _place(Vector3(8.02, .02, 1.98))
    await _aim(Vector3(8.551, 1.017, 2.42))
    var target := office.get_node("OfficeLayout/Stations/ClosedRecords") as Area3D
    await _interact(target)
    var opened: bool = office._reader.is_reading("old_files")
    _check(opened, "The physical drawer opens the account letter interface")
    return opened


func _queue_disconnected_letter() -> void:
    _check(office._accounts.signed_in(), "The test begins with a live account")
    if not office._accounts.signed_in():
        return
    print("READY TO DISCONNECT")
    var ready := FileAccess.open(_disconnect_signal + ".ready", FileAccess.WRITE)
    ready.store_string("ready")
    ready.close()
    for attempt: int in 400:
        if FileAccess.file_exists(_disconnect_signal):
            break
        await _wait(.05)
    _check(FileAccess.file_exists(_disconnect_signal), "The verifier stopped the live backend")
    if not FileAccess.file_exists(_disconnect_signal):
        return
    office._account_panel._enter.pressed.emit()
    if not await _visit_correspondence():
        return
    (office._reader._index.get_child(2) as Button).pressed.emit()
    _button(office._reader, "FileAccountLetter").pressed.emit()
    var pending := office._accounts.progress
    for attempt: int in 100:
        if not pending.last_sync_error.is_empty():
            break
        await _wait(.06)
    _check(pending.last_sync_error == "connection_failed" and pending.pending_count() == 1,
        "The real disconnected request stays in the outbox")
    var stored := pending._storage.read(pending._key())
    _check(stored.get("events", []).size() == 1 and stored.events[0].id == "address_confirmation",
        "The pending letter is durable on disk before closing")


func _idle() -> void:
    for attempt: int in 170:
        if not office._account_panel._busy:
            return
        await _wait(.06)


func _drain() -> void:
    for attempt: int in 100:
        if office._accounts.progress.pending_count() == 0:
            return
        await _wait(.06)
