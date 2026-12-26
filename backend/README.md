# Office account backend

This Scala 3 modular monolith listens at `http://127.0.0.1:8084`.
Use Java 21, sbt, and a PostgreSQL database. The Godot game handles the
office shifts and their local saves. The backend handles account sign-in,
shift statistics and the existing Casework collection and playtime records.

## Start PostgreSQL

From the `backend` directory in PowerShell, copy the configuration template
and set a password that is unique to this local database.

```powershell
Copy-Item .env.example .env
notepad .env
docker compose up -d
docker compose ps
```

Docker publishes PostgreSQL only on loopback, using port 55432 by default.
For native PostgreSQL, create a fresh database and a login role that owns
it. Set the four variables in `.env` to match the native PostgreSQL
port, database name, role, and password. The backend creates its tables
and indexes on startup. Initialization is repeatable.

To run a dedicated native PostgreSQL instance, use the installed
`bin` directory and a new, empty data directory. Use the same locally
chosen database password in `.env`.

```powershell
$pg = 'C:\Program Files\PostgreSQL\18\bin'
$data = Join-Path (Get-Location) '.pgdata'
& "$pg\initdb.exe" -D $data -U casework --auth=scram-sha-256 -W
& "$pg\pg_ctl.exe" -D $data -l (Join-Path (Get-Location) 'postgres.log') -o '-h 127.0.0.1 -p 55432' -w start
& "$pg\createdb.exe" -h 127.0.0.1 -p 55432 -U casework casework
```

Run these initialization commands once per new isolated instance.
To start it again, rerun only the `pg_ctl` command.

## Start the service and game

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\start.ps1
Invoke-RestMethod http://127.0.0.1:8084/health
```

The second command runs in a separate PowerShell window. Use
`-JavaHome 'D:\path\to\jdk-21'` with `start.ps1` if multiple JDKs
are installed. To compile independently, run `sbt compile` from `backend`.
With the environment variables already set, `sbt run` starts the server.

Open the root `project.godot` with Godot 4.7.2 Standard. Let resources
import and press F5. Open Settings → Account to register or sign in.
The main menu and all gameplay are available offline.

If health fails, check that PostgreSQL is running, the supplied role
owns the configured database, and nothing else is using port 8084.
The game displays a connection error if the server is unavailable.
Start the service and press Sign in again.

## HTTP operations

Send JSON to `POST /api/<message name without Message, lowercased>`.
Send an `Authorization: Bearer <token>` header for authenticated requests.

| Message | Body | Response |
| --- | --- | --- |
| RegisterUserMessage | username, password | token and stats |
| LoginUserMessage | username, password | token and stats |
| GetPlayerStatsMessage | empty object | stats |
| CollectLetterMessage | letterId | stats |
| CollectItemMessage | itemId | stats |
| RecordPlayTimeMessage | eventId UUID, seconds | stats |
| RecordShiftMessage | eventId UUID, detected, mistakes, score, streak, seconds, playedAt epoch seconds, optional contract | stats including midnight totals |
| LogoutUserMessage | empty object | revoked |
| GET /health | none | server and database status |

Only non-sensitive error codes are returned. See the
[backend architecture and API inventory](../docs/BACKEND_ARCHITECTURE.md) for
module ownership, schema, and verification.
