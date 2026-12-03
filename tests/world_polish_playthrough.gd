extends "res://tests/expedition_playthrough.gd"

const Gallery := "res://docs/screenshots/world-polish-17"
const Locale = preload("res://ui/game_locale.gd")
const Profile = preload("res://scripts/casework/detective_profile.gd")


func _run() -> void:
    var profile_path := ""
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--profile="):
            profile_path = argument.trim_prefix("--profile=")
    root.set_meta("casework_profile_path", profile_path)
    rendered = DisplayServer.get_name() != "headless"
    capture_path = Gallery
    Engine.max_fps = 60 if rendered else 0
    if rendered:
        root.size = Vector2i(960, 540)
        DirAccess.make_dir_recursive_absolute(capture_path)
    var start := Time.get_ticks_msec()
    change_scene_to_file(OFFICE)
    await scene_changed
    office = current_scene as DetectiveOffice
    hero = office.player
    print("OFFICE READY | ms=", Time.get_ticks_msec() - start, " | static bytes=", OS.get_static_memory_usage())
    await _wait(.25)
    if "--verify-saved" in OS.get_cmdline_user_args():
        _verify_saved()
    else:
        await _play_office()
        await _play_landings()
        await _review_collection()
    Locale.select("en")
    await _wait(.12)
    office.queue_free()
    await process_frame
    await process_frame
    print("WORLD POLISH: %d passed, %d failed" % [checks - failures, failures])
    quit(int(failures > 0))


func _play_office() -> void:
    var shell := office.get_node("OfficeArt/OfficeArchitecture/ArchiveBacking")
    await physics_frame
    var seam := PhysicsRayQueryParameters3D.create(Vector3(3.73, 1.4, -.98), Vector3(4.83, 1.4, -.98), 1)
    _check(office.get_world_3d().direct_space_state.intersect_ray(seam).get("collider") == shell,
        "The archive backing physically seals the former seam")
    _check(is_equal_approx(office.fieldwork.hub_lift.rotation.y, PI / 2), "Lift opens to the foyer from the east wall")
    await _place(Vector3(.20, .021, 4.13))
    var lift := office.fieldwork.hub_lift.trigger
    await _aim(lift.global_position)
    await _interact(lift)
    _check(office.fieldwork._menu.visible, "Recessed lift still responds to its physical trigger")
    await _escape()

    await _use("office_notices", Vector3(-.68,.02,4.22))
    _check(office._reader.visible and office._reader._title.text == "Office notices", "The former mirror frame is a readable notice board")
    await _shot("activity-office-notices")
    await _escape()

    await _use("desk_lamp", Vector3(-2.70,.02,-2.39))
    _check(not office.get_node("Lighting/DeskTaskLight").visible, "The desk switch cuts its task light")
    await _interact(_station("desk_lamp"))
    _check(office.get_node("Lighting/DeskTaskLight").visible, "The same switch restores the desk light")
    await _use("office_radio", Vector3(-1.76,.02,-1.83))
    _check(office._audio.radio_on and (not rendered or office._audio._radio.playing), "Radio starts its local music")
    office._audio.set_level(.0, "Music")
    _check(office._audio._radio.volume_db < -75.0, "Music slider attenuates radio playback")
    office._audio.set_level(.55, "Music")
    await _interact(_station("office_radio"))
    _check(not office._audio.radio_on and not office._audio._radio.playing, "Radio can be switched off")

    await _use("kettle", Vector3(-1.96,.02,1.02))
    await _wait(2.97)
    _check(office._amenities.tea_ready, "Kettle reaches its ready state")
    await _use("Coffee", Vector3(-1.89,.02,1.90))
    _check(office._presence.holding_cup and not office._amenities.tea_ready, "Taking the cup uses the prepared tea")
    office._return_cup()
    await _wait(.20)

    var staff := office._amenities.attendant
    staff._time = 10.6
    staff._advance()
    _check(staff.position.x > 6.09 and staff.position.x < 6.51 and staff._animation.current_animation == "Walk",
        "Archive attendant walks within the work bay")
    staff._time = 0.0
    staff._advance()
    await _use("staff", Vector3(6.0,.02,1.19))
    _check(office._reader.visible and "Arthur Bell" in office._reader._title.text and staff._paused,
        "Talking to Bell pauses his schedule and opens contextual dialogue")
    await _shot("activity-archive-attendant")
    await _escape()
    _check(not staff._paused, "Closing the dialogue resumes his schedule")

    office._pause_exploration()
    var chooser := office._settings.find_children("*", "OptionButton", true, false).front() as OptionButton
    chooser.select(1)
    chooser.item_selected.emit(1)
    await process_frame
    _check(Locale.message("SETTINGS_TITLE", "") == "办公室设置" and Locale.chinese_font().has_char("侦".unicode_at(0)),
        "Simplified Chinese keys resolve and the host font has detective glyphs")
    _check(root.get_visible_rect().encloses(office._settings.get_global_rect()), "Chinese settings fit within 960 × 540")
    var language_caption := chooser.get_parent().get_child(0) as Label
    _check(language_caption.get_global_rect().end.y < chooser.get_global_rect().position.y, "Chinese language label and selector have separate rows")
    await _shot("activity-chinese-settings")
    chooser.select(0)
    chooser.item_selected.emit(0)
    _check(Locale.message("SETTINGS_TITLE", "") == "Office settings", "English switches back at runtime")
    office._resume_exploration()
    if rendered:
        await _benchmark("Polished office")


func _play_landings() -> void:
    var flow := office.fieldwork
    await _travel("yellow")
    var hall := flow.landing as Level
    await _field_copy("cleaning_round", hall.to_global(hall.center(Vector2i(3, 8)) + Vector3(-.74,.02,0)))
    _check(not rendered or flow.office._audio._extra["yellow"].playing, "Yellow Halls uses its ventilation layer")
    for id: String in flow.survey.YELLOW:
        flow.survey.note(id)
    flow.survey.file_return_notes()
    await _travel("office")
    await _travel("utility")
    var utility := flow.landing as Level
    await _field_copy("service_inventory", utility.to_global(utility.center(Vector2i(4, 1)) + Vector3(-1.15,.02,-.45)))
    flow.survey.note("relay")
    flow.survey.file_return_notes()
    flow.survey.compare("passage", ["plate","carbon","desk","relay"])
    flow.survey.file_report()
    await _travel("office")
    await _travel("utility")
    utility = flow.landing as Level
    var porter := utility.get_node_or_null("staff") as Area3D
    _check(porter != null, "The maintenance porter is present on the powered revisit")
    if porter:
        await _place(utility.to_global(utility.center(Vector2i(6,1)) + Vector3(-.16,.02,.53)))
        await _aim(porter.global_position)
        await _interact(porter)
        _check(office._reader.visible and "Mr. Marsh" in office._reader._title.text, "The porter recognizes the restored relay")
        await _shot("activity-maintenance-porter")
        await _escape()
    await _travel("office")
    await _travel("platform_0")
    await _field_copy("booking_notice", flow.landing.to_global(Vector3(4.27,.02,5.17)))
    _check(not rendered or office._audio._extra["platform_0"].playing, "Marrow Fen uses the dedicated station soundscape")
    await _travel("office")
    print("RETURNED OFFICE | static bytes=", OS.get_static_memory_usage())
    await _travel("platform_0")
    await _travel("office")
    await _wait(.35)
    print("SECOND STATION RETURN | static bytes=", OS.get_static_memory_usage())


func _review_collection() -> void:
    var flow := office.fieldwork
    var total := office.profile.xp(office.investigation, flow.survey, flow.station_case)
    var collection := office.profile.field_collection
    _check(collection.files().size() == 3, "Each landing exposes one optional field copy")
    office.investigation.collect_document("main_desk", "latch_photo")
    await _use("field_archive", Vector3(6.76,.02,1.43))
    if not office._reader.visible:
        return
    var card := office._reader._index.get_child(1) as Button
    card.pressed.emit()
    var action := _button(office._reader, "RecordAction")
    _check(action != null, "A collected field record can be sleeved at the archive counter")
    if action:
        action.pressed.emit()
        _check(action.disabled and collection.is_sleeved(collection.files().front()), "Sleeving updates archive state")
        await _shot("activity-field-collection")
    var print_entry := office._reader._index.get_child(office._reader._index.get_child_count() - 1) as Button
    print_entry.pressed.emit()
    _check(not office._reader.find_children("*", "TextureRect", true, false).is_empty(), "The archive can display collected case photography")
    _check(office.profile.xp(office.investigation, flow.survey, flow.station_case) == total + 10,
        "Only the existing latch evidence grants XP")
    await _escape()
    await _use("rank_record", Vector3(7.88,.02,2.27))
    _check(office._casework.visible and _button(office._casework, "Hub_career").button_pressed,
        "The physical service record opens detective progression")
    await _escape()
    office._set_language(1)


func _field_copy(id: String, point: Vector3) -> void:
    var flow := office.fieldwork
    var target: Area3D = flow.landing.targets[id]
    var before := office.profile.xp(office.investigation, flow.survey, flow.station_case)
    await _place(point)
    await _aim(target.global_position)
    await _interact(target)
    var save := _button(flow._inspection, "KeepFieldCopy")
    _check(flow._inspection.visible and save != null and not save.disabled, "Optional record %s can be read and filed" % id)
    if save and flow._inspection.visible:
        save.pressed.emit()
        await _wait(.14)
        _check(office.profile.field_collection.has_record(id)
            and office.profile.xp(office.investigation, flow.survey, flow.station_case) == before, "Optional filing preserves case XP")


func _verify_saved() -> void:
    var files := office.profile.field_collection
    _check(files.files().size() == 3 and files.sleeves().size() == 1, "Fresh process restores filed and sleeved copies")
    _check(office.profile.language == "zh_CN" and Locale.message("SETTINGS_LANGUAGE", "") == "语言",
        "Fresh process restores the selected UI language")
    _check(office._amenities._folders[0].visible, "Physical archive dressing follows restored records")


func _travel(id: String) -> void:
    office.fieldwork._travel(id)
    await _wait(1.05)
    _check(office.fieldwork.zone == ("" if id == "office" else id), "Travel reaches " + id)


func _station(id: String) -> Area3D:
    return office.get_node("OfficeLayout/Stations/" + id) as Area3D


func _use(id: String, point: Vector3) -> void:
    var target := _station(id)
    await _place(point)
    await _aim(target.global_position)
    await _interact(target)


func _escape() -> void:
    _tap(KEY_ESCAPE)
    await _wait(.19)
