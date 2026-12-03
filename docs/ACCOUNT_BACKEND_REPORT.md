# CASEWORK 1.1.0 account integration

DETECTIVE: CASEWORK is a bilingual Godot detective game with three authored
cases. The Windows desktop client and its local case profile are retained.
The local Scala 3 backend adds authenticated per-account correspondence,
field collection records, sign-ins, and active playtime.

## Course materials and ownership

The implementation follows the supplied `rules.txt`,
`software_project_architecture_playbook.md`, and the Scala backend in
`sample.zip`. The individual lecture slide decks were unavailable during
the project search. The game uses its original Godot Compatibility renderer.

- `services/identity` owns normalized usernames, salted password hashes,
  successful sign-ins, sessions, and token revocation.
- `services/progress` owns the collections, time events, and statistics.
- `services/system` owns JDBC sessions and transaction handling.
- Each business operation lives in its own `Message` file and supplies
  `plan(connection): IO[Response]`. Service route registries identify
  messages by their Scala classes. The shared router performs Circe decoding,
  bearer-token resolution, dispatch, and JSON encoding.
- The backend stores only hashes for random session tokens. Password hashing
  uses PBKDF2-HMAC-SHA256 with 600,000 iterations and independent random salts.
  Successful registration counts as the first sign-in. Tokens expire after
  seven days and are revoked on sign-out.

## PostgreSQL schema

| Owner | Table | Main fields and constraints |
| --- | --- | --- |
| Identity | users | id, unique normalized username, password hash, successful sign-ins |
| Identity | user_sessions | token hash primary key, user foreign key, expiration, revocation |
| Progress | user_letters | user and letter composite primary key, collection timestamp |
| Progress | user_collectibles | user and item composite primary key, collection timestamp |
| Progress | player_stats | user primary and foreign key, cumulative play seconds |
| Progress | play_time_events | user and UUID composite primary key, seconds between 1 and 15 |

Each table owns its initialization, queries, parameters, and row decoding.
Registration creates the account, initial statistics, and session in one
transaction. Time submission inserts the event and adds the seconds in
one transaction. Replayed event IDs leave the cumulative total unchanged.

## Game integration

The archived letters are the existing landlord key inventory, insurance claim
photographs, and address confirmation. Their account IDs are `key_inventory`,
`claim_photographs`, and `address_confirmation`. The existing optional field
records use their original IDs `cleaning_round`, `service_inventory`, and
`booking_notice`. These are checked against an allowlist on the server.

The account bridge uses Godot HTTPRequest and stores the bearer token under
`user://casework-account`. The game keeps unsent collection and time operations
in two alternating local snapshots per username. After reconnection or relogin,
those operations are replayed. Case evidence, deductions, case XP, and reports
use the existing local profile. Offline field collection remains available
through the local profile. Signed-in field collection reflects the account.

The monotonic clock advances with the playable world in the foreground.
Login, pause, loading, and unfocused intervals are excluded. The client
checkpoints time about every ten active seconds, at collection, and on normal
window close. Whole seconds that were checkpointed survive reconnection and
restart. The final fractional second and the unsent interval before a crash
can be lost.

See the [backend setup and API table](../backend/README.md).

## Verification

The backend compiled with sbt 1.12.11 and Java 21. HTTP checks ran against
PostgreSQL 18 in a new loopback-only verification database. The checks covered
registration, password validation, duplicate usernames, incorrect passwords,
token expiry and revocation, cross-account isolation, the authored collection
allowlist, duplicate collections, rejected time increments, and idempotent
time events. Restarting the backend recovered the same account with two letters,
one item, three sign-ins, and 17 recorded seconds.

| Godot check | Result |
| --- | --- |
| CASE 001 rules and office workflow | Both passed |
| CASE 002, CASE 003 | 68 and 72 checks passed |
| Office hub and world workflow | 42 and 59 checks passed |
| Localization and save regression | 41 checks passed |
| Live bilingual account workflow | 19 checks passed, including physical collection, foreground timing, pause, and relogin |
| Fresh game process | 5 checks passed, including time flushed on normal window close |
| Backend unavailable | 5 checks passed, including Chinese recovery text and explicit offline play |
| Disconnected outbox and fresh-process replay | 8 and 4 checks passed. The third letter was saved locally during a real outage, then published once after restart. |

The Godot project imported from a clean extraction of the source ZIP and
passed its bilingual localization and case workflow. The extracted Scala
project also compiled. Docker Compose validated its configuration. Runtime
database verification used the installed native PostgreSQL because Docker
Engine was unavailable in the test environment.

## Submission attachments

- `Detective-Casework-Gameplay-Demo.mp4` is a 2:31 walkthrough of the running
  game at 960 × 540 and 30 FPS. It uses local Microsoft Huihui Mandarin
  narration and Simplified Chinese captions. The isolated demo database
  recorded two letters, one field item, two sign-ins, and 39 seconds by the
  final account screen.
- `Detective-Casework-Source.zip` contains both source projects, tests,
  translations, fonts and asset credits. The package excludes old builds
  and recordings, authoring-only Blender files and generation job inputs,
  and texture copies that Godot regenerates byte-for-byte from embedded GLB
  images on import. Original runtime asset quality is preserved.

The service is designed for local use. Guest mode retains the local case
profile. Account collection resumes from the server when the player signs
in, and a previously signed-in session can queue progress during a temporary
outage. Existing English voice recordings and small baked English artwork
follow the game's previous localization policy. Some Godot fixtures still
emit resource cleanup warnings after successful exit. The older phase-one
office fixture also still encounters superseded interaction waypoints. The
current office workflow and all three case regressions passed.
