extends Resource
class_name CctvRecordingSet

@export var recorded_date := ""
@export_range(0.5, 60.0, 0.5) var seconds_per_case_minute := 2.0
# Each channel has chronological segment dictionaries with start, end and stream.
@export var channels: Dictionary = {}


func segment_at(feed: String, cursor: float) -> Dictionary:
    for segment: Dictionary in channels.get(feed, []):
        if cursor >= float(segment.start) and cursor < float(segment.end) and segment.stream is VideoStreamTheora:
            return segment
    return {}
