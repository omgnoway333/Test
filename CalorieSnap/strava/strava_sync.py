#!/usr/bin/env python3
"""Fetch recent Strava runs for CalorieSnap's daily cloud sync.

Reads STRAVA_CLIENT_ID and STRAVA_CLIENT_SECRET from the environment and a
state file holding {"refresh_token": ...} or, on the first run,
{"auth_code": ...} (falls back to STRAVA_AUTH_CODE). Writes to the output file:

  {"refresh_token": "...", "runs": [{"strava_id", "date", "time", "name",
   "km", "mins", "hr"}], "after": <epoch>}

Never prints tokens. Usage: strava_sync.py STATE_IN OUT [DAYS_BACK]
"""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request

API = os.environ.get("STRAVA_API_BASE", "https://www.strava.com")
RUN_TYPES = {"Run", "TrailRun", "VirtualRun"}


def post_token(fields):
    body = urllib.parse.urlencode({
        "client_id": os.environ["STRAVA_CLIENT_ID"],
        "client_secret": os.environ["STRAVA_CLIENT_SECRET"], **fields}).encode()
    try:
        with urllib.request.urlopen(urllib.request.Request(f"{API}/oauth/token", data=body), timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:  # Strava answers 400/401 with a JSON reason
        try:
            return json.load(e)
        except ValueError:
            return {"message": f"HTTP {e.code}"}


def to_run(a):
    """Strava activity -> CalorieSnap run, or None if it isn't a run."""
    if (a.get("sport_type") or a.get("type")) not in RUN_TYPES or not a.get("distance"):
        return None
    local = a.get("start_date_local", "")  # e.g. 2026-12-06T07:10:00Z (local clock time)
    return {
        "strava_id": a["id"], "date": local[:10], "time": local[11:16], "name": a.get("name", ""),
        "km": round(a["distance"] / 1000, 2),
        "mins": round(a.get("moving_time", 0) / 60, 1) or None,
        "hr": round(a["average_heartrate"]) if a.get("average_heartrate") else None,
    }


def main(state_in, out, days_back=7):
    for k in ("STRAVA_CLIENT_ID", "STRAVA_CLIENT_SECRET"):
        if not os.environ.get(k):
            sys.exit(f"missing environment variable {k}")
    state = json.load(open(state_in)) if os.path.exists(state_in) else {}
    if state.get("refresh_token"):
        tok = post_token({"grant_type": "refresh_token", "refresh_token": state["refresh_token"]})
    else:
        code = state.get("auth_code") or os.environ.get("STRAVA_AUTH_CODE")
        if not code:
            sys.exit("no refresh token stored and no STRAVA_AUTH_CODE set")
        tok = post_token({"grant_type": "authorization_code", "code": code})
    if "access_token" not in tok:
        sys.exit("Strava refused the token request: " + json.dumps({k: v for k, v in tok.items() if "token" not in k}))
    after = int(time.time()) - int(days_back) * 86400
    runs, page = [], 1
    while True:
        q = urllib.parse.urlencode({"after": after, "per_page": 100, "page": page})
        req = urllib.request.Request(f"{API}/api/v3/athlete/activities?{q}",
                                     headers={"Authorization": f"Bearer {tok['access_token']}"})
        with urllib.request.urlopen(req, timeout=30) as r:
            batch = json.load(r)
        runs += [x for x in map(to_run, batch) if x]
        if len(batch) < 100:
            break
        page += 1
    json.dump({"refresh_token": tok["refresh_token"], "runs": runs, "after": after}, open(out, "w"))
    print(f"ok: {len(runs)} run(s) since {time.strftime('%Y-%m-%d', time.gmtime(after))}")


if __name__ == "__main__":
    main(*sys.argv[1:4])
