"""Sends the newest Uzbek Keys build from TestFlight to App Store review.

  python tools/asc_submit.py status   # only shows the App Store versions and the latest builds
  python tools/asc_submit.py submit   # creates/updates the version, attaches the build, sets "what's new", submits
  python tools/asc_submit.py replace  # same, but first cancels a version still waiting for review (newer build replaces it)

Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, BUNDLE_ID (default uz.uzbekkeys.app),
     WHATS_NEW_RU / WHATS_NEW_UZ / WHATS_NEW_EN (texts for "What's new").
Needs pyjwt and cryptography.
"""
import json
import os
import re
import unicodedata
import sys
import time
import urllib.error
import urllib.request

import jwt

BASE = "https://api.appstoreconnect.apple.com"
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}
IN_REVIEW = {"WAITING_FOR_REVIEW", "IN_REVIEW", "PENDING_APPLE_RELEASE", "PROCESSING_FOR_APP_STORE"}


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
                      os.environ["ASC_KEY_P8"], algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def call(method, path, body=None, ok=(200, 201, 204)):
    req = urllib.request.Request(BASE + path, method=method, data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            code, data = r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        code, data = e.code, json.loads(e.read() or b"{}")
    if ok and code not in ok:
        raise SystemExit("%s %s -> %s\n%s" % (method, path, code, json.dumps(data, indent=1, ensure_ascii=False)))
    return code, data


def notes_from_file(path=None):
    if path is None:
        path = "whatsnew-appstore.txt" if os.path.exists("whatsnew-appstore.txt") else "whatsnew-ios.txt"
    """whatsnew-ios.txt: '- Uzbek line' followed by '  Russian line'."""
    uz, ru = [], []
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            if line.startswith("- "):
                uz.append("• " + line[2:].strip())
            elif line.strip():
                ru.append("• " + line.strip())
    return clean("\n".join(uz)), clean("\n".join(ru))


def clean(text):
    """App Store refuses symbols like ⚙ in "What's new"."""
    text = "".join(ch for ch in text if unicodedata.category(ch) != "So")
    text = re.sub(r"\s*\((?:рядом с)?\s*(?:yonida)?\s*\)", "", text)
    return text[:4000]


def main():
    uz_notes, ru_notes = notes_from_file()
    os.environ.setdefault("WHATS_NEW_UZ", uz_notes)
    os.environ.setdefault("WHATS_NEW_RU", ru_notes)
    os.environ.setdefault("WHATS_NEW_EN", "Happy New Year! A festive app icon for the holidays, a Paste button in the top bar, "
                                          "key brightness setting, smoother typing on 120 Hz iPhones and fixes for missed key presses.")
    mode = sys.argv[1] if len(sys.argv) > 1 else "status"
    bundle = os.environ.get("BUNDLE_ID", "uz.uzbekkeys.app")
    _, apps = call("GET", "/v1/apps?filter[bundleId]=%s" % bundle)
    app = apps["data"][0]
    aid = app["id"]
    print("App:", app["attributes"]["name"], aid)

    _, vers = call("GET", "/v1/apps/%s/appStoreVersions?filter[platform]=IOS&limit=10&include=build" % aid)
    builds_by_id = {b["id"]: b["attributes"].get("version") for b in vers.get("included", []) if b["type"] == "builds"}
    for v in vers["data"]:
        a = v["attributes"]
        rel = (v.get("relationships", {}).get("build", {}) or {}).get("data") or {}
        print("  version %s: %s (build %s, created %s)" % (a["versionString"], a.get("appStoreState") or a.get("appVersionState"),
                                                        builds_by_id.get(rel.get("id"), "-"), a.get("createdDate")))

    _, builds = call("GET", "/v1/builds?filter[app]=%s&sort=-uploadedDate&limit=5&include=preReleaseVersion" % aid)
    pre = {p["id"]: p["attributes"]["version"] for p in builds.get("included", []) if p["type"] == "preReleaseVersions"}
    for b in builds["data"]:
        a = b["attributes"]
        b["marketing"] = pre.get(b["relationships"]["preReleaseVersion"]["data"]["id"])
        print("  build %s (%s): %s, uploaded %s" % (a["version"], b["marketing"], a["processingState"], a["uploadedDate"]))

    _, subs = call("GET", "/v1/reviewSubmissions?filter[app]=%s&filter[platform]=IOS&limit=5" % aid)
    for s in subs["data"]:
        print("  review submission %s: %s, submitted %s" % (s["id"], s["attributes"]["state"], s["attributes"].get("submittedDate")))

    if mode not in ("submit", "replace"):
        return

    if mode == "replace":
        waiting = [x for x in subs["data"] if x["attributes"]["state"] in ("WAITING_FOR_REVIEW", "READY_FOR_REVIEW")]
        for x in waiting:
            if x["attributes"]["state"] == "WAITING_FOR_REVIEW":
                call("PATCH", "/v1/reviewSubmissions/" + x["id"],
                     {"data": {"type": "reviewSubmissions", "id": x["id"], "attributes": {"canceled": True}}})
                print("Cancelled waiting review submission", x["id"])
        # wait until Apple has taken the old version out of review
        for _ in range(40):
            _, vers = call("GET", "/v1/apps/%s/appStoreVersions?filter[platform]=IOS&limit=10" % aid)
            st = [(v["attributes"]["versionString"], v["attributes"].get("appStoreState")) for v in vers["data"]]
            if not any(x[1] in IN_REVIEW for x in st):
                print("Versions now:", st)
                break
            time.sleep(10)
        _, subs = call("GET", "/v1/reviewSubmissions?filter[app]=%s&filter[platform]=IOS&limit=5" % aid)

    # newest processed build
    build = next((b for b in builds["data"] if b["attributes"]["processingState"] == "VALID"), None)
    if not build:
        raise SystemExit("No processed build yet - wait until TestFlight finishes processing and run again.")
    marketing = build["marketing"]
    print("\nSubmitting build %s (%s)" % (build["attributes"]["version"], marketing))
    if build["attributes"].get("usesNonExemptEncryption") is None:
        call("PATCH", "/v1/builds/" + build["id"],
             {"data": {"type": "builds", "id": build["id"], "attributes": {"usesNonExemptEncryption": False}}})

    states = {v["id"]: (v["attributes"].get("appStoreState") or "") for v in vers["data"]}
    busy = [v for v in vers["data"] if states[v["id"]] in IN_REVIEW]
    if busy:
        raise SystemExit("Version %s is still %s. Apple allows only one version in review at a time - "
                         "wait for the decision (or cancel that review in App Store Connect) and run again."
                         % (busy[0]["attributes"]["versionString"], states[busy[0]["id"]]))

    version = next((v for v in vers["data"] if states[v["id"]] in EDITABLE), None)
    if version:
        if version["attributes"]["versionString"] != marketing:
            call("PATCH", "/v1/appStoreVersions/" + version["id"],
                 {"data": {"type": "appStoreVersions", "id": version["id"], "attributes": {"versionString": marketing}}})
        print("Using editable version", version["id"], "->", marketing)
    else:
        _, created = call("POST", "/v1/appStoreVersions", {"data": {
            "type": "appStoreVersions",
            "attributes": {"platform": "IOS", "versionString": marketing},
            "relationships": {"app": {"data": {"type": "apps", "id": aid}}}}})
        version = created["data"]
        print("Created version", marketing, version["id"])
    vid = version["id"]

    call("PATCH", "/v1/appStoreVersions/%s/relationships/build" % vid, {"data": {"type": "builds", "id": build["id"]}})
    print("Build attached")

    # "What's new" is required for every update, in every language of the listing
    first = not any(states[v["id"]] == "READY_FOR_SALE" for v in vers["data"])
    _, locs = call("GET", "/v1/appStoreVersions/%s/appStoreVersionLocalizations" % vid)
    for loc in locs["data"]:
        lang = loc["attributes"]["locale"]
        text = os.environ.get("WHATS_NEW_RU") if lang.startswith("ru") else \
            os.environ.get("WHATS_NEW_UZ") if lang.startswith("uz") else os.environ.get("WHATS_NEW_EN")
        if text and not first:
            call("PATCH", "/v1/appStoreVersionLocalizations/" + loc["id"], {"data": {
                "type": "appStoreVersionLocalizations", "id": loc["id"], "attributes": {"whatsNew": text}}})
            print("What's new set for", lang)

    # one open review submission per app: reuse it if it exists
    sub = next((x for x in subs["data"] if x["attributes"]["state"] in ("READY_FOR_REVIEW", "UNRESOLVED_ISSUES")), None)
    if not sub:
        _, created = call("POST", "/v1/reviewSubmissions", {"data": {
            "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": aid}}}}})
        sub = created["data"]
    _, items = call("GET", "/v1/reviewSubmissions/%s/items?include=appStoreVersion" % sub["id"])
    has = any(((i.get("relationships", {}).get("appStoreVersion", {}) or {}).get("data") or {}).get("id") == vid
              for i in items.get("data", []))
    if not has:
        call("POST", "/v1/reviewSubmissionItems", {"data": {
            "type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                              "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
    call("PATCH", "/v1/reviewSubmissions/" + sub["id"],
         {"data": {"type": "reviewSubmissions", "id": sub["id"], "attributes": {"submitted": True}}})
    print("\nSubmitted for App Store review: version %s, build %s." % (marketing, build["attributes"]["version"]))


if __name__ == "__main__":
    main()
