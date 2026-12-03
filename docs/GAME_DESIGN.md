# DETECTIVE: CASEWORK - Final game design

Final direction, 2026-11-23. Documentation only; gameplay is not implemented.
This baseline supersedes the earlier workshop exploration and manipulation design.

## Experience

A first-person, cinematic realistic noir detective investigation simulator. The
player works in one detective office, reviewing surveillance, recordings, documents,
and photographs to expose contradictions and submit supported conclusions.
Target players enjoy observation, reasoning, and short narrative mysteries.

Walk between five stations: computer, telephone, filing cabinet, evidence board,
and desk review area. Movement gives the office presence; investigation and decisions
provide the challenge. No exterior playable space, combat, advanced NPC AI, freeform
prop manipulation, or extensive crime-scene exploration in the MVP.

## Core loop and stations

1. Receive an assignment at the computer and review its questions.
2. Retrieve the file from the cabinet and examine documents/photos at the desk.
3. Review three CCTV feeds at the computer; pause, scrub, and bookmark key moments.
4. Receive or make authored telephone calls; compare testimony against records.
5. Pin evidence and connect supported or contradictory claims on the board.
6. Submit a report through the computer, then receive payment and reputation.

| Station | Meaningful action |
|---|---|
| Computer | Briefing, three feed selection, timeline playback, report and results |
| Telephone | Incoming call notification, outbound contact choice, short dialogue/recording |
| Filing cabinet | Select the current case file through a simple panel; optional fixed drawer animation |
| Desk review | Read/zoom photographs, documents, and recording transcripts |
| Evidence board | Select two entries and a relation; validate authored deduction recipes |

Station panels support keyboard/mouse navigation, readable enlarged text, and an
obvious exit. Entering one disables movement; leaving restores control. No required
3D document rotation or manual pin placement. Evidence is recorded by explicit
bookmark/collect actions rather than merely opening a panel. Bad links give useful
feedback without punishment. No arbitrary free-text or AI report interpretation.

## One-week case: The Broken Display

Retain the fictional prototype disappearance, adapted entirely to remote casework.
A workshop caretaker moved the prototype for an unauthorized repair, then damaged
the empty display and reported theft. The player never visits the workshop.

Three simulated feeds show display area, corridor, and repair bay. Use short timed
2D still sequences with simple transitions and a shared case clock, not live 3D
cameras or external environments. Pause, play, scrub, and bookmark are sufficient;
no video editor, computer vision, or required video codec dependency.

Eight evidence entries:

1. Initial incident report claiming an outside thief entered at 21:10.
2. Display feed: caretaker opens the cabinet at 20:52.
3. Corridor feed: distinctive trolley moves toward repair bay at 20:55.
4. Repair feed: prototype is placed on repair bench at 20:57.
5. Later display feed: caretaker damages the empty bracket at 21:04.
6. Supplied close-up photograph: intact cabinet latch.
7. Dated repair request naming the caretaker and prototype.
8. Follow-up call admission explaining relocation and the false report.

All feed clocks are explicitly synchronized; disclose coverage and gaps in the file.
Shots must visibly support the stated actions. The initial account and repair request
are available immediately. All physical/recorded evidence is reachable without a
correct deduction. The follow-up call unlocks after recording relocation and damage
observations, not after submitting a report. A transcript is always available.

Three deductions: authorized cabinet access contradicts forced entry; matched
surveillance establishes relocation before the alleged theft; later damage plus
admission supports staging. Do not infer motive from footage alone. Report asks
what happened, the event order, and who staged the report and why. Target 15-25
minutes, subject to fresh-player testing. These are authoring specifications, not
already-produced footage or content.

Earlier alternatives remain deferred concepts: The Missing Envelope (office filing
mix-up, low production cost) and After-Hours Spill (remote review of studio damage,
medium visual/story cost). Neither adds an MVP environment.

## Evaluation, failure, progression

Score: conclusions 40, relevant support 40, reconstruction 20. Author explicit
acceptable answers and support sets; award criteria once. Extra unrelated citations
add nothing; contradictory citations remove that answer's support credit. Explain
errors and allow practice revision. Submission becomes available after briefing;
missing evidence produces a weaker result rather than a softlock.

Demo payment: 100 credits plus score, maximum 200. Reputation: +0 below 40,
+1 at 40-69, +2 at 70-89, +3 at 90-100. Only first finalization of an assignment
awards money/reputation. Practice revisions and restarts do not farm rewards.
Hints are optional and unpenalized. No countdown, bankruptcy, or permanent failure.

Future cases add witness profiles, recordings, CCTV packs, case types, equipment,
and career unlocks. Equipment improves review convenience; required information
must remain available with issued tools. Difficulty grows through competing accounts
and chronology, not illegible footage. A fixed first mystery has limited replay value;
reviewed variants and additional authored cases provide future replayability.

## Scope and visual direction

P0: office movement, five stations, three simulated feeds, eight evidence entries,
one witness call chain, three deductions, report, result, credits/reputation, basic
save/load/restart, Windows delivery. P1: optional hints, audio/lighting polish and
additional accessibility controls. P2: more cases, purchases, voices, AI authoring.

Cinematic realistic noir: charcoal/brown interior, amber desk light, cool blue window
light, rainy glass, dark wood, leather, glass, and metal. Concentrate detail on the
work surface and evidence; restrained professional UI. See VISUAL_BIBLE.md for
production constraints and the prioritized asset list.
