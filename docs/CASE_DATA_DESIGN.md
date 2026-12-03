# Case data design - Final office direction

The implemented Resource format and CASE 002 authoring steps are recorded in [Phase 2 Investigation](PHASE_2_INVESTIGATION.md).

Design only, 2026-11-23. No parser, Resource classes, provider, or generator is built.

## Format and separation

Typed Godot Resources hold trusted case definitions and media references: convenient
editor authoring and asset linking, but engine-specific and still requiring validation.
JSON holds saves and future external drafts: portable but requiring schema checks
and asset mapping. No database/custom language is justified.

Keep definitions immutable, session progress separate, and office station bindings
stable. Rules use IDs/enums/collections; presenters handle Godot assets and playback.
Use namespaced IDs such as broken_display.relocation. No fragile absolute Node paths.

## Definition contract

| Section | Contents |
|---|---|
| Identity | Case ID, schema version, content revision, title, briefing |
| Assignment/objectives | Assignment identity, report questions, submission eligibility |
| Locations | Remote location descriptions; existing office station bindings, no required exterior scenes |
| Characters | Profiles, portrait, contact ID and authored call availability |
| Documents/photos | Asset ID, readable text, zoom image, originating source |
| CCTV feeds | Three feed IDs, titles, duration, common clock offset, coverage/gaps, timed still frames |
| Recordings/statements | Asset or text, transcript, speaker, dialogue beats, prerequisites |
| Evidence | ID, source type/ID, discovery window or explicit action, journal text/thumbnail |
| Timeline | Authoritative events and ordering; explicit clock synchronization |
| Relationships | Required evidence pair, relation enum, resulting deduction |
| Conditions | Evidence present, statement heard, deduction established; bounded all/any |
| Solution/evaluation | Canonical answers, accepted support sets, weights, feedback |
| Hints/completion | Ordered optional hints, eligibility, ending behavior |

MVP media is timed still imagery rather than live camera rendering. Evidence windows
use case-relative seconds with a documented inclusive start/exclusive end convention.
At the final timestamp show the last frame, but clamp bookmarks to valid windows.
Provide an explicit unavailable state for coverage gaps, never a misleading frozen frame.
Do not infer discovery from total playback time or opening a document alone.

## Broken Display authoring trace

1. Cabinet opens at 20:52, trolley travels at 20:55, prototype reaches repair bay at
   20:57, staged damage occurs at 21:04; the report alleges outside theft at 21:10.
2. The three feeds share synchronized timestamps. Each visible action has a generous
   bookmark window and unambiguous identifying details, not a one-frame hotspot.
3. Eight evidence IDs map to the incident report, four footage observations, latch
   photo, repair request, and follow-up admission listed in GAME_DESIGN.md.
4. Recording relocation and later damage unlocks the follow-up call. The admission
   supplies motive; physical/recorded evidence remains independently accessible.
5. Explicit recipes derive access contradiction, relocation, and staging. The report
   cites accepted support sets; extra citations cannot farm points.

## Validation and save contract

Reject duplicate/unresolved IDs, unknown enums, missing assets/transcripts, invalid
frame order/duration/windows, contradictory clock mappings, missing station bindings,
invalid score totals, blocking prerequisite cycles, and unreachable required support.
Check every canonical answer has obtainable supporting evidence and that submission
is possible without perfect deductions. Simulate finite condition reachability.

Structural validation cannot prove narrative truth: review shots, statements, timeline,
and alternative explanations manually, then use a fresh-player playtest. Each footage
observation must actually be depicted and each claim must have fair support.

Save schema/case revision, assignment ID, acquired IDs, statement progress, deductions,
hints, report draft, optional feed positions, player transform, phase, career, and
completion receipts. Do not mutate shared Resources or serialize live scenes. Validate
before load; MVP revision mismatches offer an explained restart, not guessed migration.

## Future content and AI boundary

Additional cases replace evidence/media/dialogue/truth, using the same office and
presenters. New case types and equipment can extend definitions when actual content
requires them; avoid speculative fields and plugin hierarchies.

Future developer tool -> provider adapter/protected backend -> untrusted draft JSON
-> schema/reachability validation -> human review/playtest -> trusted packaged case.
Tencent or other providers may supply drafts, profiles, descriptions, hints, dialogue,
and variations. Establish canonical truth first and derive consistent evidence from it.
Never promote schema-valid output automatically. Keep drafts separate, reject code
and arbitrary asset paths, and resolve assets through an approved manifest.

Credentials stay outside the Godot client. No backend, SDK, API call, or runtime AI
belongs in the MVP. Ordinary gameplay and packaged hints work offline; generated
hints cannot change truth or scores. Every published variant needs a consistent
solution and its own reviewed revision.
