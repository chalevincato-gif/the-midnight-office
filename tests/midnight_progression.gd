extends "res://tests/midnight_multilocation.gd"

const OfficeViews = preload("res://tests/midnight_playthrough.gd").VANTAGE
const Records = preload("res://scripts/midnight/shift_records.gd")
const Storage = preload("res://scripts/backend/account_storage.gd")
const AccountProgress = preload("res://scripts/progress/account_progress.gd")
var _shots := ""

class ReconnectingClient extends "res://scripts/backend/backend_client.gd":
    var sent_ids: Array[String] = []
    var accepted: Dictionary = {}
    var reply: Dictionary

    func record_shift(event: Dictionary) -> Dictionary:
        sent_ids.append(event.event_id)
        await get_tree().create_timer(.10).timeout
        accepted[event.event_id] = true
        return {"ok": true, "data": reply.duplicate(true)}


func _run() -> void:
    if "--audit-contracts" in OS.get_cmdline_user_args():
        _audit_contracts()
        return
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--screens="):
            _shots = argument.trim_prefix("--screens=")
        if argument.begins_with("--test-save="):
            directory = argument.trim_prefix("--test-save=")
    if not _shots.is_empty():
        DirAccess.make_dir_recursive_absolute(_shots)
    root.set_meta("midnight_save", directory)
    root.set_meta("midnight_no_account", true)
    if "--restore-only" in OS.get_cmdline_user_args():
        _restore_in_fresh_process()
        return
    var store := Storage.new(directory)
    _check(store.write("office", {"volume": .39, "language": "en", "shifts": 4, "completed": 1, "best": 510}), "legacy profile fixture saved")
    for entry: Dictionary in catalogue:
        entries[entry.id] = entry
    _check(entries.size() == 27, "27 existing anomalies")
    _mount_office()
    _check(office.records.recent.is_empty() and office.records.earned.has("first_watch"), "legacy totals migrate without inventing history")
    _check(office._dressing.amenities._watch_plaque.visible and is_equal_approx(float(office.local.volume), .39), "earned legacy plaque and settings restored")
    await _shot("00-main-menu")
    await _activate("Review shift briefing")
    _check(office.briefing.contract == Shift.STANDARD and office.briefing.penalty == 30
        and office.briefing.duration == 270.0, "standard rules remain")
    await _choose(Shift.CIRCUIT)
    _check(office.briefing.assignment == [Stops.HUB, Stops.YELLOW, Stops.UTILITY, Stops.PLATFORM], "circuit assigns all four floors")
    await _shot("01-circuit-briefing")
    await _activate("Start Shift")
    var attendant := office._dressing.amenities.attendant
    await _aim(Vector3(6.13, .025, 1.96), attendant.trigger.global_position)
    _key(KEY_F)
    await create_timer(.45).timeout
    _check(office.desk._staff_panel.visible, "optional Arthur conversation is reachable during patrol")
    await _shot("01b-archive-conversation")
    if not await _clear_current_shift(true):
        quit(1)
        return
    _check(office.records.earned.has("full_circuit") and office.records.earned.has("clean_sheet")
        and office.records.earned.has("all_floors"), "clean circuit unlocks its milestones")
    _check(office._dressing.amenities._circuit_photo.visible, "circuit photo is placed in the archive")
    _check(office.shift.score == office.shift.base_points * 5 + office.shift.speed_points + office.shift.streak_points,
        "score breakdown reconciles after a clean circuit")
    var filed_count: int = office.records.recent.size()
    office._finish()
    _check(office.records.recent.size() == filed_count, "a finalized shift cannot file twice")
    await _shot("04-circuit-results")

    await _activate("Start another shift")
    await _choose(Shift.PRECISION)
    _check(office.briefing.strike_limit == 2 and office.briefing.base_points == 120, "precision rules displayed")
    await _shot("05-precision-briefing")
    await _activate("Start Shift")
    office.shift.elapsed = 18.0
    await _steps(9)
    var first: String = office.shift.assignment.front()
    if first != Stops.HUB and not await _trip(first):
        quit(1)
        return
    var precision_id: String = office.shift.anomalies_at(first).front()
    await _aim_report(precision_id, first)
    _key(KEY_E)
    await _steps(5)
    var credited_points := office.shift.score
    await create_timer(.70).timeout
    await _aim_report(precision_id, first)
    office._cooldown = 0
    _key(KEY_E)
    await _steps(4)
    _check(office.shift.detected == 1 and office.shift.score == credited_points and office.shift.mistakes == 0
        and "No strike added" in office.desk._receipt.text, "precision rechecking a filed report is neutral")
    await _shot("05b-precision-recheck")
    if first != Stops.HUB and not await _trip(Stops.HUB):
        quit(1)
        return
    var false_prop := "mug"
    for candidate: String in ["mug", "phone", "window"]:
        if not office.anomalies.active.has(candidate) and not office.shift.filed_targets.has(candidate):
            false_prop = candidate
            break
    await _aim(OfficeViews[false_prop], office.anomalies.point(false_prop))
    office._cooldown = 0
    _key(KEY_E)
    await _steps(4)
    _check(office.shift.score == credited_points - 45 and office.shift.mistakes == 1, "precision false reports cost 45 and one strike")
    office._cooldown = 0
    _key(KEY_E)
    await _steps(4)
    _check(office.mode == Office.Mode.RESULTS and office.shift.score == credited_points - 90, "second precision strike finalizes")

    await _activate("Start another shift")
    await _choose(Shift.EXTENDED)
    _check(office.briefing.duration == 420.0 and office.briefing.base_points == 100, "extended preserves scoring")
    await _shot("06-extended-briefing")
    await _activate("Start Shift")
    office.shift.elapsed = 271.0
    await _steps(4)
    _check(office.mode == Office.Mode.SHIFT, "extended remains playable past Standard deadline")
    if not await _clear_current_shift(false, 271.0):
        quit(1)
        return
    _check(office.shift.speed_points == 0 and office.shift.base_points == 100, "extended uses normal scoring after the Standard deadline")

    await _activate("Start another shift")
    await _choose(Shift.DAILY)
    var old := office.briefing
    office._date_override = "2026-12-19"
    await _activate("Start Shift")
    _check(office.mode == Office.Mode.TUTORIAL and office.daily_date_changed and office.briefing != old,
        "midnight refreshes the briefing before starting")
    var daily_events := office.briefing.schedule.duplicate(true)
    office.set_language("zh_CN")
    await _shot("07-daily-chinese-briefing")
    await _activate("Start Shift")
    var credited_date := office.shift.date
    office._date_override = "2026-12-20"
    if not await _clear_current_shift(false):
        quit(1)
        return
    _check(office.records.daily.has(credited_date) and not office.records.daily.has(office.local_day())
        and office.records.earned.has("daily_watch"), "completion uses the date when play started")
    var credits := int(office.local.completed)
    var credited_shifts := int(office.local.shifts)
    var first_daily: Dictionary = office.records.daily[credited_date].best.duplicate(true)
    office._date_override = credited_date
    await _activate("Start another shift")
    _check(office.briefing.schedule == daily_events, "same day replay recreates the route and release schedule")
    await _activate("Start Shift")
    if not await _clear_current_shift(false):
        quit(1)
        return
    _check(office.daily_replay and office.last_awards.is_empty()
        and int(office.local.completed) == credits and int(office.local.shifts) == credited_shifts,
        "second clear earns no duplicate completion or synced-shift credit")
    _check(office.records.daily.size() == 1 and office.records.daily[credited_date].best.score >= first_daily.score,
        "replay leaves the best result filed for that date")
    await _shot("08-daily-replay-results")

    office.to_menu()
    office.start_shift()
    var ledger := office._dressing.find_child("shift_archive", true, false) as Area3D
    await _aim(Vector3(6.46, .025, 1.68), ledger.global_position)
    _check(office.amenity_target == "shift_archive", "player can aim at physical ledger")
    await _shot("09-physical-ledger")
    _key(KEY_F)
    await _steps(6)
    _check(office.mode == Office.Mode.ARCHIVE, "F opens the world ledger")
    var paused_time := office.shift.elapsed
    await _shot("10-recent-shifts")
    var jump := office.desk.find_child("LedgerRecord", true, false) as OptionButton
    _check(jump.item_count == 5, "ledger exposes all recent entries for direct access")
    jump.item_selected.emit(4)
    await _steps(4)
    _check(office.desk._archive_page == 4, "direct ledger selection lands on the older circuit")
    await _activate("Personal bests")
    await _shot("11-personal-bests")
    await _activate("Daily records")
    await _shot("12-daily-archive")
    await _activate("Recent shifts")
    _check(office.desk._archive_page == 4, "tab switching restores its previous record")
    await _activate("Milestones")
    await _shot("13-milestones")
    _check(is_equal_approx(office.shift.elapsed, paused_time), "ledger pauses the duty clock")
    _key(KEY_ESCAPE)
    await _steps(4)
    _check(office.mode == Office.Mode.SHIFT and office.player.controls_enabled, "closing ledger resumes patrol")
    office.queue_free()
    await process_frame
    await process_frame
    _mount_office()
    _check(office.records.recent.size() == 5 and office.records.earned.has("daily_watch")
        and office.records.daily[credited_date].credited and office.local.language == "zh_CN",
        "history, daily credit, milestones and language survive a scene restart")
    _check(office._dressing.amenities._circuit_photo.visible and is_equal_approx(float(office.local.volume), .39),
        "reward and old settings survive reload")
    office.open_briefing(true, Shift.DAILY)
    _check(office.briefing.schedule == daily_events, "same day assignment survives restart")
    await _check_longest_briefing()
    _check_milestones()
    await _check_reconnect()
    office.queue_free()
    await process_frame
    print("Progression gameplay | %d failures | %d physical rides | archive persisted" % [failures, trip_count])
    quit(1 if failures else 0)


func _mount_office() -> void:
    office = Scene.instantiate()
    root.add_child(office)
    flow = office.fieldwork
    office._seed_override = 7
    office._date_override = "2026-12-18" if office.records.recent.is_empty() else "2026-12-19"


func _choose(kind: String) -> void:
    var picker := office.desk.find_child("ContractSelector", true, false) as OptionButton
    var index := Shift.CONTRACTS.find(kind)
    picker.select(index)
    picker.item_selected.emit(index)
    await _steps(4)
    _check(office.briefing.contract == kind, "briefing selects " + kind)


func _activate(label: String) -> void:
    for button: Button in office.desk.find_children("*", "Button", true, false):
        if button.is_visible_in_tree() and button.text == Locale.display(label):
            button.pressed.emit()
            await _steps(5)
            return
    _check(false, "button available " + label)


func _clear_current_shift(capture: bool, release_time := 18.0) -> bool:
    var plan := office.shift
    plan.elapsed = release_time
    await _steps(10)
    for stop: String in plan.assignment:
        if office.current_stop() != stop and not await _trip(stop):
            return false
        if capture and stop == Stops.PLATFORM:
            _key(KEY_V)
            await create_timer(.45).timeout
        for id: String in plan.anomalies_at(stop):
            var prop: String = entries[id].prop
            await _aim_report(id, stop)
            if not _check(office.target == prop, "aim at assigned prop " + prop):
                return false
            office._cooldown = 0.0
            _key(KEY_E)
            await _steps(6)
            if not _check(plan.reported.has(id), "E files " + id):
                return false
            if capture and stop == Stops.PLATFORM:
                await _shot("03-circuit-platform-report")
        if capture and stop == Stops.UTILITY:
            await _shot("02-circuit-maintenance")
    if plan.outcome == Shift.Outcome.RETURN_TO_OFFICE and not await _trip(Stops.HUB):
        return false
    return _check(office.mode == Office.Mode.RESULTS and plan.detected == 5 and plan.mistakes == 0,
        "normal reports complete " + plan.contract)


func _aim_report(id: String, stop: String) -> void:
    var prop: String = entries[id].prop
    if stop == Stops.HUB:
        await _aim(OfficeViews[prop], office.anomalies.point(prop))
    else:
        await _aim_prop(prop)


func _restore_in_fresh_process() -> void:
    _mount_office()
    var day := "2026-12-19"
    _check(office.records.recent.size() == 5 and office.records.earned.get("full_circuit") is String
        and office.records.daily.get(day, {}).get("credited", false), "fresh process restores history and dated awards")
    _check(int(office.local.completed) == 4 and is_equal_approx(float(office.local.volume), .39),
        "fresh process retains original preferences and single Daily credit")
    office.open_briefing(true, Shift.DAILY)
    var mirror := Shift.new()
    mirror.begin(catalogue, Shift.daily_seed(day), 1, true, Shift.DAILY, day)
    _check(office.briefing.schedule == mirror.schedule and office.briefing.assignment == mirror.assignment,
        "fresh process reproduces the saved day's assignment")
    print("Fresh process restore | %d failures" % failures)
    # The briefing plays a paper cue. Let it complete before stopping the headless mixer.
    await create_timer(.45).timeout
    office.queue_free()
    await process_frame
    await create_timer(.10).timeout
    quit(1 if failures else 0)


func _check_reconnect() -> void:
    var account := AccountProgress.new()
    var client := ReconnectingClient.new()
    root.add_child(client)
    root.add_child(account)
    client.token = "offline-test"
    client.reply = {"username": "fixture", "letters": 0, "logins": 1, "play_seconds": 0, "letter_ids": [], "collected": []}
    account.build(client, Storage.new(directory.path_join("offline-account")))
    account.open(client.reply.duplicate(true))
    account.record_shift(5, 0, 600, 5, 30)
    account.open(client.reply.duplicate(true))
    account.sync()
    await create_timer(.22).timeout
    _check(client.sent_ids.size() == 2 and client.accepted.size() == 1 and account.pending_count() == 0,
        "offline reconnect retries the persisted ID and drains the queue once")
    account.queue_free()
    client.queue_free()


func _check_milestones() -> void:
    var archive := Records.new({})
    for index in 5:
        var plan := Shift.new()
        plan.date = "2026-12-19"
        plan.outcome = Shift.Outcome.COMPLETE
        for item in range(index * 6, mini((index + 1) * 6, catalogue.size())):
            plan.reported[catalogue[item].id] = true
        archive.record(plan)
    _check(archive.best_chain == 5 and archive.earned.has("steady_run") and archive.earned.has("catalogued"),
        "chain and unique catalogue coverage cross their milestones")
    var day := "2026-12-20"
    for attempt in 31:
        var run := Shift.new()
        run.begin(catalogue, Shift.daily_seed(day), 1, true, Shift.DAILY, day)
        for report in Shift.QUOTA:
            run.report(18.0 if attempt != 1 else 0.0)
        var filed := archive.record(run)
        _check(bool(filed.credited) == (attempt == 0), "one daily clear carries completion credit")
        if attempt == 1:
            _check(filed.daily_best, "a faster daily replay updates its best")
    _check(archive.recent.size() == Records.RECENT_LIMIT and archive.daily[day].best.score == 800,
        "recent history stays bounded while the best replay survives")


func _audit_contracts() -> void:
    for kind: String in Shift.CONTRACTS:
        var floors_per_route := {}
        var floor_load := {}
        var covered := {}
        var release_min := 1000.0
        var release_max := 0.0
        var runs := 336 if kind == Shift.DAILY else 512
        for index in runs:
            var date := "2026-%02d-%02d" % [index / 28 + 1, index % 28 + 1] if kind == Shift.DAILY else ""
            var seed_value := Shift.daily_seed(date) if kind == Shift.DAILY else index
            var plan := Shift.new()
            plan.begin(catalogue, seed_value, 1, true, kind, date)
            var count := plan.assignment.size()
            floors_per_route[count] = int(floors_per_route.get(count, 0)) + 1
            _check(plan.schedule.size() == 5 and (count == 4 if kind == Shift.CIRCUIT else count in [2, 3]),
                "quota and floor count fit " + kind)
            for event: Dictionary in plan.schedule:
                floor_load[event.location] = int(floor_load.get(event.location, 0)) + 1
                covered[event.id] = true
                release_min = minf(release_min, event.at)
                release_max = maxf(release_max, event.at)
            for stop: String in plan.assignment:
                _check(plan.remaining_at(stop) in [1, 2, 3], "a report is assigned on each listed floor")
        _check(covered.size() == 27, "all catalogue entries appear in " + kind)
        print("%s | %d seeds | route sizes %s | reports by floor %s | %.2f–%.2f s releases" % [
            kind, runs, floors_per_route, floor_load, release_min, release_max])
    quit(1 if failures else 0)


func _check_longest_briefing() -> void:
    for day in range(20, 29):
        office._date_override = "2026-12-%02d" % day
        office.open_briefing(true, Shift.DAILY)
        if office.briefing.assignment.size() == 3:
            office.daily_date_changed = true
            office.desk.practice_passed = true
            for language: String in ["en", "zh_CN"]:
                office.set_language(language)
                await _shot("14-long-daily-" + language)
            return
    _check(false, "three-floor daily fixture found")


func _shot(name: String) -> void:
    if _shots.is_empty() or DisplayServer.get_name() == "headless":
        return
    await create_timer(.24).timeout
    if office.desk._sheet.visible:
        _check(root.get_visible_rect().encloses(office.desk._sheet.get_global_rect()), "paper view fits " + name)
    RenderingServer.force_draw(false)
    _check(root.get_texture().get_image().save_png(_shots.path_join(name + ".png")) == OK, "screenshot " + name)
