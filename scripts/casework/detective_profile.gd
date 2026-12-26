extends RefCounted

const SAVE_PATH := "user://detective-profile.json"
const Survey = preload("res://scripts/expedition/survey_records.gd")
const Destinations = preload("res://scripts/expedition/destinations.gd")
const PassageFile = preload("res://scripts/casework/passage_file.gd")
const FieldCollection = preload("res://scripts/casework/field_collection.gd")
const VERSION := 5
const AUDIO_CHANNELS := ["Master", "Rain", "Effects", "Music"]
const RANKS := ["Trainee Detective", "Junior Investigator", "Field Investigator",
    "Senior Detective", "Chief Investigator"]
const DEFAULT_THRESHOLDS := [0, 60, 140, 260, 420]
const OFFICE_REWARDS := ["Office and case archive", "Reference volumes on the desk",
    "Survey kit at the Atlas", "Citation annotations in the Atlas",
    "Chief Investigator’s field binders"]
const EVIDENCE_XP := 10
const FINDING_XP := 15
const CASE_XP := 60

var discovered: Array[String] = [Destinations.HUB]
var passage_file := PassageFile.new()
var field_collection := FieldCollection.new()
var language := "en"
var audio_levels: Dictionary[String, float] = {}
var save_notice := ""
var _path: String
var _slot := -1
var _revision := 0
var _read_only := false
var _restored: Dictionary = {}


func _init(path: String = SAVE_PATH) -> void:
    _path = path
    if _path.is_empty():
        return
    var damaged_slot := false
    for slot in 2:
        var candidate := _slot_path(slot)
        if not FileAccess.file_exists(candidate):
            continue
        var data := _read(candidate)
        if data.is_empty():
            damaged_slot = true
        elif int(data.revision) > _revision:
            _restored = data
            _slot = slot
            _revision = int(data.revision)
    if _read_only:
        save_notice = "This profile was written by a newer version. Saving is paused."
    elif _restored.is_empty() and damaged_slot:
        _read_only = true
        save_notice = "Profile could not be read. This session is running without saves."
    elif damaged_slot:
        save_notice = "The profile was restored from its last readable copy."


func restore(investigation: InvestigationSession, survey: Survey, station_case: InvestigationSession) -> void:
    passage_file.bind(investigation, survey, station_case)
    if _restored.is_empty():
        return
    investigation.restore_profile(_restored.case_one)
    survey.restore_profile(_restored.survey)
    if survey.completed:
        station_case.restore_profile(_restored.get("case_three", {}))
    for destination: Variant in _restored.discovered:
        if destination is String and Destinations.ENTRIES.has(destination) and not discovered.has(destination) \
                and (destination != Destinations.PLATFORM or survey.completed):
            discovered.append(destination)
    passage_file.restore(_restored.get("passage_links", []))
    field_collection.restore(_restored.get("field_collection", {}), discovered)
    if _restored.get("language") == "zh_CN":
        language = "zh_CN"
    var saved_audio: Dictionary = _restored.get("audio_levels", {})
    for channel: String in AUDIO_CHANNELS:
        var value: Variant = saved_audio.get(channel)
        if (value is float or value is int) and is_finite(value):
            audio_levels[channel] = clampf(value, 0.0, 1.0)
    _restored.clear()


func save(investigation: InvestigationSession, survey: Survey, station_case: InvestigationSession) -> void:
    if _path.is_empty() or _read_only:
        return
    var data := {"version": VERSION, "revision": _revision + 1, "discovered": discovered,
        "case_one": investigation.profile_state(), "survey": survey.profile_state(),
        "case_three": station_case.profile_state(), "passage_links": passage_file.confirmed_links(),
        "field_collection": {"files": field_collection.files(), "sleeves": field_collection.sleeves()},
        "language": language, "audio_levels": audio_levels}
    var contents := JSON.stringify(data)
    var slot := 1 if _slot == 0 else 0
    var destination := _slot_path(slot)
    var temporary := destination + ".tmp"
    var file := FileAccess.open(temporary, FileAccess.WRITE)
    if file == null:
        _write_failed()
        return
    var written := file.store_string(contents)
    file.flush()
    file.close()
    if not written or FileAccess.get_file_as_string(temporary) != contents:
        _write_failed()
        return
    # Replace the older slot only. The newest verified snapshot survives an interrupted write.
    if FileAccess.file_exists(destination) and DirAccess.remove_absolute(destination) != OK:
        _write_failed()
        return
    if DirAccess.rename_absolute(temporary, destination) != OK:
        _write_failed()
        return
    _slot = slot
    _revision += 1
    save_notice = ""


func xp(investigation: InvestigationSession, survey: Survey, station_case: InvestigationSession = null) -> int:
    var evidence := investigation.evidence_ids().size()
    var deductions := investigation.deduction_ids().size()
    if station_case:
        evidence += station_case.evidence_ids().size()
        deductions += station_case.deduction_ids().size()
    return EVIDENCE_XP * (evidence + survey.observed.size()) \
        + FINDING_XP * (deductions + survey.filed.size()
            + int(survey.deduction_confirmed)) \
        + CASE_XP * completed_cases(investigation, survey, station_case).size()


func level(total: int, thresholds: PackedInt32Array) -> int:
    var index := 0
    while index + 1 < mini(thresholds.size(), RANKS.size()) and total >= thresholds[index + 1]:
        index += 1
    return index + 1


func completed_cases(investigation: InvestigationSession, survey: Survey,
        station_case: InvestigationSession) -> Array[String]:
    var cases: Array[String] = []
    if not investigation.archived_result.is_empty():
        cases.append(investigation.definition.case_number)
    if survey.completed:
        cases.append(Survey.CASE_ID)
    if station_case and not station_case.archived_result.is_empty():
        cases.append(station_case.definition.case_number)
    return cases


func achievements(investigation: InvestigationSession, survey: Survey,
        station_case: InvestigationSession) -> PackedStringArray:
    var earned := PackedStringArray()
    if not investigation.evidence_ids().is_empty() or not survey.observed.is_empty():
        earned.append("First evidence logged")
    if survey.filed.has("relay"):
        earned.append("Both landings surveyed")
    for id: String in completed_cases(investigation, survey, station_case):
        earned.append(id + " solved")
    return earned


func _slot_path(slot: int) -> String:
    return _path if slot == 0 else _path + ".backup"


func _read(path: String) -> Dictionary:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null or file.get_length() > 1024 * 1024:
        return {}
    var json := JSON.new()
    if json.parse(file.get_as_text()) != OK:
        return {}
    var data: Variant = json.data
    if not data is Dictionary:
        return {}
    var version: Variant = data.get("version")
    if not (version is float or version is int):
        return {}
    if version > VERSION:
        _read_only = true
    if version != floorf(version) or version < 1 or version > VERSION:
        return {}
    var revision: Variant = data.get("revision")
    if not (revision is float or revision is int) or revision < 1 or revision > 9007199254740991 \
            or revision != floorf(revision):
        return {}
    if not data.get("case_one") is Dictionary or not data.get("survey") is Dictionary \
            or not data.get("discovered") is Array:
        return {}
    if (version >= 2 or data.has("case_three")) and not data.get("case_three") is Dictionary:
        return {}
    if data.has("passage_links") and not data.passage_links is Array:
        return {}
    if data.has("field_collection") and not data.field_collection is Dictionary:
        return {}
    if data.has("audio_levels") and not data.audio_levels is Dictionary:
        return {}
    return data


func _write_failed() -> void:
    save_notice = "Profile could not be saved. Progress is still available in this session."
    push_warning(save_notice)
