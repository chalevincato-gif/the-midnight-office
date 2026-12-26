extends Control

signal resume_requested
signal language_requested(index: int)

const Session = preload("res://scripts/backend/account_session.gd")
const Widgets = preload("res://ui/investigation_widgets.gd")
const Locale = preload("res://ui/game_locale.gd")
const Style = preload("res://ui/midnight_style.gd")
const ERRORS := {
    "username_invalid": "Enter a username with 3–32 letters, numbers, dots, dashes, or underscores.",
    "password_length": "Use a password with 8–128 characters.",
    "credentials_invalid": "The username or password is incorrect.",
    "username_taken": "That username is already registered. Sign in with your password.",
    "connection_failed": "Backend unavailable. Start PostgreSQL and run backend/start.ps1, then retry.",
    "session_invalid": "Your session has expired. Sign in again to restore your progress.",
    "local_write_failed": "Account data could not be written to this device.",
}

var _session: Session
var _username: LineEdit
var _password: LineEdit
var _status: Label
var _auth: VBoxContainer
var _summary: VBoxContainer
var _totals: Label
var _login: Button
var _register: Button
var _offline: Button
var _enter: Button
var _logout: Button
var _language: Button
var _busy := false
var _error := ""
var _shift_account := false


func build(session: Session, shared_theme: Theme, shift_account := false) -> void:
    _session = session
    _shift_account = shift_account
    theme = shared_theme
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var shade := ColorRect.new()
    shade.color = Color("#17120db8")
    add_child(shade)
    shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var center := CenterContainer.new()
    add_child(center)
    center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var paper := PanelContainer.new()
    paper.custom_minimum_size.x = 448
    paper.add_theme_stylebox_override("panel", Style.title_panel(23))
    center.add_child(paper)
    var layout := Widgets.column(paper, 12)
    var heading := Widgets.row(layout, 16)
    var title := Widgets.text(heading, "Detective account", 26)
    title.size_flags_horizontal = SIZE_EXPAND_FILL
    _language = Widgets.button(heading, "简体中文", _toggle_language)
    Widgets.rule(layout, Color("#9c764d"))
    _auth = Widgets.column(layout, 9)
    Widgets.text(_auth, "Sign in to sync your completed shifts." if _shift_account else "Sign in to keep your collection and gameplay time.", 15)
    Widgets.text(_auth, "Username", 14)
    _username = LineEdit.new()
    _username.name = "AccountUsername"
    _username.accessibility_name = Locale.display("Username")
    _username.max_length = 32
    _username.custom_minimum_size.y = 37
    _username.add_theme_font_override("font", Locale.chinese_font())
    _auth.add_child(_username)
    Widgets.text(_auth, "Password", 14)
    _password = LineEdit.new()
    _password.name = "AccountPassword"
    _password.accessibility_name = Locale.display("Password")
    _password.secret = true
    _password.max_length = 128
    _password.custom_minimum_size.y = 37
    _auth.add_child(_password)
    for field: LineEdit in [_username, _password]:
        field.add_theme_stylebox_override("focus", Widgets.surface("#00000000", "#f0cc91", 2, 5))
    _username.text_submitted.connect(func(_line: String) -> void: _password.grab_focus())
    _password.text_submitted.connect(func(_line: String) -> void: _sign_in(false))
    var actions := Widgets.row(_auth, 8)
    _login = Widgets.button(actions, "Sign in", _sign_in.bind(false), "AccountLogin")
    _register = Widgets.button(actions, "Register", _sign_in.bind(true), "AccountRegister")
    _offline = Widgets.button(actions, "Play offline", _resume, "AccountOffline")
    _summary = Widgets.column(layout, 10)
    _totals = Widgets.text(_summary, "", 18)
    var account_actions := Widgets.row(_summary, 8)
    _enter = Widgets.button(account_actions, "Back" if _shift_account else "Enter office", _resume, "AccountEnter")
    _logout = Widgets.button(account_actions, "Sign out", _sign_out, "AccountLogout")
    for button: Button in [_login, _register, _offline, _enter, _logout, _language]:
        Style.style_button(button, button == _login or button == _enter)
    _status = Widgets.text(layout, "", 14, Color("#e4bd8d"))
    _status.custom_minimum_size.x = 390
    _status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _session.changed.connect(refresh)
    hide()


func open() -> void:
    _error = ""
    refresh()
    show()
    (_enter if _session.signed_in() else _username).grab_focus()


func restore() -> void:
    _busy = true
    refresh()
    _error = await _session.restore()
    _busy = false
    refresh()
    if _session.signed_in():
        _enter.grab_focus()
    else:
        _username.grab_focus()


func report_expiration() -> void:
    open()
    _error = "session_invalid"
    refresh()


func refresh() -> void:
    var signed_in := _session.signed_in()
    _auth.visible = not signed_in
    _summary.visible = signed_in
    for button: Button in [_login, _register, _offline, _enter, _logout, _language]:
        button.disabled = _busy
    _username.editable = not _busy
    _password.editable = not _busy
    _username.accessibility_name = Locale.display("Username")
    _password.accessibility_name = Locale.display("Password")
    Locale.set_text(_language, "English" if TranslationServer.get_locale() == "zh_CN" else "简体中文")
    if signed_in and _shift_account:
        var stats := _session.progress.stats
        var night: Dictionary = stats.get("midnight", {})
        Locale.set_text(_totals, "\n".join([
            Locale.display("Username") + "  ·  " + str(stats.username),
            Locale.display("Synced shifts") + "  ·  " + str(int(night.get("shifts", 0))),
            Locale.display("High score") + "  ·  " + str(int(night.get("best_score", 0))),
        ]))
    elif signed_in:
        var stats := _session.progress.stats
        var total := int(stats.play_seconds)
        var play_time := "%02d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60]
        Locale.set_text(_totals, "\n".join([
            Locale.display("Username") + "  ·  " + str(stats.username),
            Locale.display("Letters collected") + "  ·  " + str(int(stats.letters)),
            Locale.display("Objects collected") + "  ·  " + str(stats.collected.size()),
            Locale.display("Successful sign-ins") + "  ·  " + str(int(stats.logins)),
            Locale.display("Total gameplay time") + "  ·  " + play_time,
        ]))
    var status := ""
    if _busy:
        status = "Contacting the account service…"
    elif not _error.is_empty():
        var fallback := "The account service could not complete the request. Please retry."
        status = fallback if _shift_account and _error == "connection_failed" else ERRORS.get(_error, fallback)
    elif signed_in and _session.progress.last_sync_error == "local_write_failed":
        status = ERRORS.local_write_failed
    elif signed_in and _session.progress.pending_count() > 0:
        status = "Some progress is waiting to sync."
    Locale.set_text(_status, status)
    _status.visible = not status.is_empty()


func _sign_in(register: bool) -> void:
    if _busy:
        return
    _busy = true
    _error = ""
    refresh()
    _error = await _session.authenticate(_username.text, _password.text, register)
    _password.clear()
    _busy = false
    refresh()
    (_enter if _session.signed_in() else _password).grab_focus()


func _sign_out() -> void:
    _busy = true
    refresh()
    _error = await _session.logout()
    _busy = false
    refresh()
    if not _session.signed_in():
        _username.grab_focus()


func _resume() -> void:
    if not _busy:
        hide()
        resume_requested.emit()


func _toggle_language() -> void:
    language_requested.emit(0 if TranslationServer.get_locale() == "zh_CN" else 1)
    refresh()
