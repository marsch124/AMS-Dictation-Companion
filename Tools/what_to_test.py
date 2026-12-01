#!/usr/bin/env python3
"""Waits until the iPhone and Mac builds of <build number> are processed, then writes the What to Test text.
Apple makes an EMPTY en-US note for each new build by itself, so the text is written with PATCH
on that note (a POST is refused with 409). Usage: what_to_test.py <build> <text file> [<Mac text file>]
With a second file the Mac build gets its own note (the Mac note never talks about the iPhone, and the other way round)."""
import json, subprocess, sys, time, os
ASC = os.environ["ASC_PY"]   # the path of the App Store Connect helper script; kept outside this repository
APP = os.environ["ASC_APP_ID"]   # this app's App Store Connect id; kept in the environment, not in this repository
def asc(*a):
    out = subprocess.run(["python3", ASC, *a], capture_output=True, text=True).stdout
    i = out.find("{"); return (out.splitlines()[0] if out else "", json.loads(out[i:]) if i >= 0 else {})
build, phone_text = sys.argv[1], open(sys.argv[2]).read().strip()
mac_text = open(sys.argv[3]).read().strip() if len(sys.argv) > 3 else phone_text
done = set()
for _ in range(80):
    _, d = asc("GET", f"/v1/builds?filter[app]={APP}&filter[version]={build}&fields[builds]=processingState,preReleaseVersion&include=preReleaseVersion")
    platforms = {v["id"]: v["attributes"].get("platform") for v in d.get("included", []) if v["type"] == "preReleaseVersions"}
    for b in d.get("data", []):
        if b["attributes"]["processingState"] != "VALID" or b["id"] in done: continue
        version = ((b.get("relationships") or {}).get("preReleaseVersion") or {}).get("data") or {}
        text = mac_text if platforms.get(version.get("id")) == "MAC_OS" else phone_text
        _, locs = asc("GET", f"/v1/builds/{b['id']}/betaBuildLocalizations")
        en = [l for l in locs.get("data", []) if l["attributes"]["locale"] == "en-US"]
        if en:
            code, _ = asc("PATCH", f"/v1/betaBuildLocalizations/{en[0]['id']}", json.dumps({"data": {"type": "betaBuildLocalizations", "id": en[0]["id"], "attributes": {"whatsNew": text}}}))
        else:
            code, _ = asc("POST", "/v1/betaBuildLocalizations", json.dumps({"data": {"type": "betaBuildLocalizations", "attributes": {"locale": "en-US", "whatsNew": text}, "relationships": {"build": {"data": {"type": "builds", "id": b["id"]}}}}}))
        _, check = asc("GET", f"/v1/builds/{b['id']}/betaBuildLocalizations")
        ok = any((l["attributes"]["whatsNew"] or "").strip() == text for l in check.get("data", []))
        print(b["id"], platforms.get(version.get("id")), code, "TEXT SET" if ok else "TEXT MISSING", flush=True)
        if ok: done.add(b["id"])
    if len(done) >= int(os.environ.get("BUILDS", "2")): print("DONE"); sys.exit(0)
    time.sleep(30)
print("TIMEOUT", done); sys.exit(1)
