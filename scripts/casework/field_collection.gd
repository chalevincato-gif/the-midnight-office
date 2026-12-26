extends RefCounted

const RECORDS := {
    "cleaning_round": ["yellow", "Cleaning round card",
        "Evening round · service corridor\n\nVent grilles brushed. Skirting lifted for treatment. Keep the trolley off the carpet until dry.\n\nThe last three boxes were initialled in the same hand. The location box was left blank."],
    "service_inventory": ["utility", "Electrical stores inventory",
        "Stores issue · return circuit\n\nTwo porcelain fuses, one coil of insulated wire and an oil pencil. Place spent fuses in the marked tin for collection.\n\nA second count in the margin corrects the quantity. The entry has no issue date."],
    "booking_notice": ["platform_0", "Booking office closing notice",
        "Marrow Fen · Booking office\n\nAfter the last advertised train, secure the ticket drawer and leave the platform lamp on until the line is clear. Forward unclaimed luggage to the station clerk against a receipt."],
}

var _filed: Array[String] = []
var _sleeved: Array[String] = []


func file_record(id: String, location: String) -> bool:
    if not RECORDS.has(id) or RECORDS[id][0] != location or _filed.has(id):
        return false
    _filed.append(id)
    return true


func sleeve(id: String) -> bool:
    if not _filed.has(id) or _sleeved.has(id):
        return false
    _sleeved.append(id)
    return true


func has_record(id: String) -> bool:
    return _filed.has(id)


func is_sleeved(id: String) -> bool:
    return _sleeved.has(id)


func files() -> Array[String]:
    return _filed.duplicate()


func sleeves() -> Array[String]:
    return _sleeved.duplicate()


func restore(state: Dictionary, discoveries: Array[String]) -> void:
    var found: Variant = state.get("files", [])
    var catalogued: Variant = state.get("sleeves", [])
    if found is Array and catalogued is Array:
        for id: String in RECORDS:
            if found.has(id) and discoveries.has(RECORDS[id][0]):
                file_record(id, RECORDS[id][0])
            if catalogued.has(id):
                sleeve(id)
