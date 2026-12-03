# CASE 001 workshop recordings

No human video files are included. The Pexels examples and the Pexels and
Pixabay workshop searches did not provide a verified three-angle take of this
workshop and the four required events. The existing SVGs remain available from
**Case illustrations** and are credited in [ASSET_SOURCES.md](ASSET_SOURCES.md).
The physical recording deck shows **No export** while footage is missing.

- [Pexels workshop search](https://www.pexels.com/search/videos/workshop/)
  and [Pexels license](https://www.pexels.com/license/)
- [Pixabay workshop search](https://pixabay.com/videos/search/workshops/)
  and [Pixabay license](https://pixabay.com/service/license-summary/)

For each accepted take, record the camera/channel, creator, original filename,
source URL or production owner, and redistribution license or signed release.

## Missing shots and handoff

Record one actor as Vale in one workshop with an occupied cabinet, a prototype
tagged **BD-17**, white-chevron trolley **W-3**, and a repair bench. Lock three
cameras to fixed positions and use the same outfit and lighting throughout.
Run all cameras for at least 34 seconds and slate them together just before the
take. Review against the slate and trim the exports to the same origin.

| Case time | At 2 recorded seconds per case minute | Required image |
| --- | --- | --- |
| 20:50 | 0 s | CAM 01 shows BD-17 in the display. Start with the cabinet closed. |
| 20:52 | 4 s | CAM 01 shows Vale use a key on the occupied display. Its bracket is straight. |
| 20:55 | 10 s | CAM 02 shows Vale push W-3 toward the repair bay. White chevrons and the BD-17 tag must be visible. |
| 20:57 | 14 s | CAM 03 shows Vale put that same tagged object onto the repair bench. |
| 21:02 | 24 s | CAM 01 shows the empty display and its still-straight bracket. |
| 21:04 | 28 s | CAM 01 shows Vale use a hand tool on the bracket in the already-empty display. Use a harmless prop that reads clearly on camera. |
| 21:05 | 30 s | CAM 01 shows the bend after Vale leaves the aisle. |

Mount CAM 01 high enough to read the latch and bracket, CAM 02 high and wide
in the service corridor with the repair door in frame, and CAM 03 high across
the bench. Preview clothing, labels, the trolley marking, and the cabinet at
640 × 360 before finalizing placement. Record silent exports.

## Integration

Encode real camera exports as Ogg Theora at 15 FPS. Use 640 × 360 for CAM 01,
and begin with 320 × 180 for CAM 02/03. An FFmpeg build with the `libtheora`
encoder can use `-vf scale=640:-2,fps=15 -an -c:v libtheora -g 15 -q:v 7`.
Blender's existing Ogg/Theora export is also usable. Keep every clip at least
as long as its listed interval.

In `resources/cases/broken_display.tres`, assign a **CctvRecordingSet** to
**Recordings**. Set the actual diegetic date and the chosen
`seconds_per_case_minute`. In its `channels` dictionary, assign an array of
segment dictionaries per channel. Each dictionary has `start` and `end` in
case minutes from 20:50, and `stream` as an imported VideoStreamTheora resource.

| Key | Start | End, exclusive | Clip start in shared take at 2 s/min |
| --- | --- | --- | --- |
| `display` | 0 | 5 | 0 s |
| `display` | 12 | 17 | 24 s |
| `corridor` | 3 | 8 | 6 s |
| `repair` | 5 | 12 | 10 s |

The existing usable exports yield at most two live playback pictures at once.
Apparent gaps are part of the case and should stay blank on their CRT. The
authoring intervals preserve `display_access`, `corridor_trolley`,
`repair_bench`, and `display_damage` and the existing deductions.
