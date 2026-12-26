"""Exercise the real HTTP server and its disposable PostgreSQL database."""
import argparse
import hashlib
import json
import subprocess
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, urlopen

BASE = "http://127.0.0.1:8084"
LETTERS = {"key_inventory", "address_confirmation"}
ITEM = "cleaning_round"


def call(message, data=None, token=None, status=200):
    path = "/api/" + message.removesuffix("Message").lower()
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    request = Request(BASE + path, json.dumps(data or {}).encode(), headers)
    try:
        response = urlopen(request, timeout=10)
    except HTTPError as error:
        response = error
    with response:
        payload = json.load(response)
        assert response.status == status, (message, response.status, status, payload.get("error"))
        return payload


def verify(psql, port, state, database="casework", database_user="casework"):
    with urlopen(BASE + "/health", timeout=5) as response:
        assert json.load(response) == {"status": "ok"}
    name = "qa_" + uuid.uuid4().hex[:12]
    credentials = {"username": name, "password": uuid.uuid4().hex}
    assert call("MissingMessage", status=404) == {"error": "operation_unknown"}
    assert call("RegisterUserMessage", {"username": name}, status=400) == {"error": "invalid_request"}
    call("RegisterUserMessage", dict(credentials, password="short"), status=400)
    registered = call("RegisterUserMessage", credentials)
    assert registered["stats"]["logins"] == 1
    call("RegisterUserMessage", dict(credentials, username=name.upper()), status=409)
    call("LoginUserMessage", dict(credentials, password="wrong password"), status=401)
    session = call("LoginUserMessage", credentials)
    token = session["token"]
    assert session["stats"]["logins"] == 2
    assert call("GetPlayerStatsMessage", token=token)["username"] == name
    assert call("GetPlayerStatsMessage", ["not an object"], token, 400) == {"error": "invalid_request"}
    call("GetPlayerStatsMessage", {"userId": 1}, status=401)
    call("GetPlayerStatsMessage", token="x" * 43, status=401)
    call("CollectLetterMessage", {"letterId": "unknown"}, token, 400)

    for letter in (*sorted(LETTERS), "address_confirmation"):
        stats = call("CollectLetterMessage", {"letterId": letter, "userId": -1}, token)
    assert stats["letters"] == 2 and set(stats["letter_ids"]) == LETTERS
    call("CollectItemMessage", {"itemId": "another_item"}, token, 400)
    for _ in range(2):
        stats = call("CollectItemMessage", {"itemId": ITEM}, token)
    assert stats["collected"] == [ITEM]
    event = str(uuid.uuid4())
    call("RecordPlayTimeMessage", {"eventId": event, "seconds": 36000}, token, 400)
    call("RecordPlayTimeMessage", {"eventId": "invalid", "seconds": 10}, token, 400)
    for _ in range(2):
        stats = call("RecordPlayTimeMessage", {"eventId": event, "seconds": 10}, token)
    assert stats["play_seconds"] == 10
    stats = call("RecordPlayTimeMessage", {"eventId": str(uuid.uuid4()), "seconds": 7}, token)
    assert stats["play_seconds"] == 17

    played_at = int(time.time())
    shift = {"eventId": str(uuid.uuid4()), "detected": 5, "mistakes": 1,
             "score": 620, "streak": 4, "seconds": 201, "playedAt": played_at}
    call("RecordShiftMessage", shift, status=401)
    call("RecordShiftMessage", dict(shift, detected=6), token, 400)
    for _ in range(2):
        night = call("RecordShiftMessage", dict(shift, userId=-1), token)["midnight"]
    assert night | {"last_played": None} == {
        "shifts": 1, "detected": 5, "mistakes": 1, "best_score": 620,
        "best_streak": 4, "play_seconds": 201, "last_played": None,
    }
    assert night["last_played"].endswith("Z")
    failed = dict(shift, eventId=str(uuid.uuid4()), detected=0, mistakes=3,
                  score=-90, streak=0, seconds=31, playedAt=played_at - 60)
    combined = call("RecordShiftMessage", failed, token)["midnight"]
    assert (combined["shifts"], combined["play_seconds"], combined["mistakes"]) == (2, 232, 4)
    assert combined["best_score"] == 620 and combined["last_played"] == night["last_played"]

    separate = call("RegisterUserMessage", {"username": name + "_two", "password": credentials["password"]})
    isolate = call("GetPlayerStatsMessage", {"userId": 1}, separate["token"])
    assert isolate["letters"] == 0 and isolate["collected"] == [] and isolate["play_seconds"] == 0
    assert isolate["midnight"]["shifts"] == 0
    other = separate["token"]
    precision = dict(shift, eventId=str(uuid.uuid4()), contract="precision",
                     detected=0, mistakes=2, score=-90, streak=0)
    extended = dict(shift, eventId=str(uuid.uuid4()), contract="extended",
                    detected=0, mistakes=0, score=0, streak=0, seconds=420)
    call("RecordShiftMessage", dict(precision, contract="standard"), other, 400)
    call("RecordShiftMessage", dict(extended, contract="unknown"), other, 400)
    call("RecordShiftMessage", dict(extended, seconds=421), other, 400)
    call("RecordShiftMessage", precision, other)
    assert call("RecordShiftMessage", extended, other)["midnight"]["shifts"] == 2
    legacy = dict(extended, eventId=str(uuid.uuid4()))
    del legacy["contract"]
    assert call("RecordShiftMessage", legacy, other)["midnight"]["shifts"] == 3
    same_event = {"eventId": str(uuid.uuid4()), "seconds": 8}
    with ThreadPoolExecutor(max_workers=4) as executor:
        replies = list(executor.map(lambda _: call("RecordPlayTimeMessage", same_event, other), range(4)))
    assert all(reply["play_seconds"] == 8 for reply in replies)
    assert call("RecordPlayTimeMessage", dict(same_event, seconds=9), other)["play_seconds"] == 8
    assert call("GetPlayerStatsMessage", token=token)["play_seconds"] == 17
    assert call("LogoutUserMessage", token=token)["revoked"]
    call("GetPlayerStatsMessage", token=token, status=401)

    # Set only the first disposable session's clock backwards to check expiry without waiting seven days.
    expired_hash = hashlib.sha256(registered["token"].encode("ascii")).hexdigest()
    update = f"UPDATE user_sessions SET expires_at = CURRENT_TIMESTAMP - INTERVAL '1 second' WHERE token_hash = '{expired_hash}'"
    subprocess.run([psql, "-w", "-h", "127.0.0.1", "-p", str(port), "-U", database_user, "-d", database,
                    "-v", "ON_ERROR_STOP=1", "-c", update], check=True, stdout=subprocess.DEVNULL)
    call("GetPlayerStatsMessage", token=registered["token"], status=401)
    state.write_text(json.dumps(credentials), encoding="utf-8")
    print("HTTP and PostgreSQL identity, expiry, revocation, collection, isolation, time and shift checks passed.")


def restore(state):
    credentials = json.loads(state.read_text(encoding="utf-8"))
    result = call("LoginUserMessage", credentials)
    stats = result["stats"]
    assert stats["username"] == credentials["username"]
    assert stats["logins"] == 3 and stats["play_seconds"] == 17
    assert stats["letters"] == 2 and set(stats["letter_ids"]) == LETTERS and stats["collected"] == [ITEM]
    assert stats["midnight"]["shifts"] == 2 and stats["midnight"]["best_score"] == 620
    call("LogoutUserMessage", token=result["token"])
    print("Fresh backend process restored the previous account exactly.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--psql", default="psql")
    parser.add_argument("--database-port", type=int, default=55432)
    parser.add_argument("--database", default="casework")
    parser.add_argument("--database-user", default="casework")
    parser.add_argument("--state", type=Path, required=True, help="Temporary credential fixture outside the source tree")
    parser.add_argument("--restore", action="store_true")
    args = parser.parse_args()
    if args.restore:
        restore(args.state)
    else:
        verify(args.psql, args.database_port, args.state, args.database, args.database_user)
