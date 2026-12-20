#!/usr/bin/env python3
"""App Store Connect API for Bilderwald (needs only `cryptography`).

    python3 scripts/asc.py bundleid     # register the bundle id (needed before creating the app in ASC)
    python3 scripts/asc.py check        # app, versions, builds, texts per language
    python3 scripts/asc.py metadata     # name, subtitle, promotional text, description, keywords (de-DE, en-US)
    python3 scripts/asc.py appinfo      # category, Kids age band, age rating, rights, URLs, review notes, build
    python3 scripts/asc.py pricing      # free, in all countries and regions
    python3 scripts/asc.py screenshots  # AppStore/screenshots/<de|en>/<iPhone-6.9|iPad-13> (replaces existing ones)
    python3 scripts/asc.py testinfo     # "What to Test" for the newest build

Texts come from AppStore/texts.de.md and AppStore/texts.en.md. The API key is a team key for all apps:
~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8 and ~/.appstoreconnect/asc.json
({"key_id": …, "issuer_id": …, "review_contact": {"firstName", "lastName", "phone", "email"}}).
ASC_KEY_DIR / ASC_KEY_ID / ASC_ISSUER_ID override this. The review contact deliberately lives only there.
The app record itself must be created once by hand in App Store Connect (the API cannot create apps).
This script never submits anything for review.
"""
import base64, hashlib, json, os, re, sys, time, urllib.error, urllib.request
from pathlib import Path

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature

ROOT = Path(__file__).resolve().parent.parent
KEY_DIR = Path(os.environ.get("ASC_KEY_DIR", Path.home() / ".appstoreconnect"))
_CONF_FILE = KEY_DIR / "asc.json"
_CONF = json.loads(_CONF_FILE.read_text()) if _CONF_FILE.exists() else {}
KEY_ID = os.environ.get("ASC_KEY_ID", _CONF.get("key_id", ""))
ISSUER = os.environ.get("ASC_ISSUER_ID", _CONF.get("issuer_id", ""))
BUNDLE_ID = "de.pluralog.Bilderwald"
COPYRIGHT = "2026 Jona Hölderle"
# App Store locale → folder/file language. German is the primary language.
LOCALES = {"de-DE": "de", "en-US": "en"}
PRIMARY = "de-DE"
API = "https://api.appstoreconnect.apple.com"

LIMITS = {"Name": 30, "Subtitle": 30, "Promotional text": 170, "Keywords": 100, "Description": 4000}
# Folder in AppStore/screenshots/<lang> → display type in App Store Connect
SHOT_SETS = {"iPhone-6.9": "APP_IPHONE_67", "iPad-13": "APP_IPAD_PRO_3GEN_129"}


def b64(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def key_file() -> Path:
    for p in (KEY_DIR / "private_keys" / f"AuthKey_{KEY_ID}.p8", KEY_DIR / f"AuthKey_{KEY_ID}.p8"):
        if p.exists():
            return p
    raise SystemExit(f"No key AuthKey_{KEY_ID}.p8 in {KEY_DIR}")


def token() -> str:
    if not (KEY_ID and ISSUER):
        raise SystemExit(f"key_id / issuer_id missing ({_CONF_FILE})")
    key = serialization.load_pem_private_key(key_file().read_bytes(), None)
    head = b64(json.dumps({"alg": "ES256", "kid": KEY_ID, "typ": "JWT"}).encode())
    now = int(time.time())
    body = b64(json.dumps({"iss": ISSUER, "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"}).encode())
    r, s = decode_dss_signature(key.sign(f"{head}.{body}".encode(), ec.ECDSA(hashes.SHA256())))
    return f"{head}.{body}.{b64(r.to_bytes(32, 'big') + s.to_bytes(32, 'big'))}"


_tok = None


def call(method: str, path: str, body=None):
    global _tok
    _tok = _tok or token()
    req = urllib.request.Request(API + path, data=json.dumps(body).encode() if body is not None else None,
                                 method=method,
                                 headers={"Authorization": f"Bearer {_tok}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raise SystemExit(f"{method} {path} → HTTP {e.code}\n{e.read().decode()}")


def first(path: str):
    data = call("GET", path).get("data")
    return data[0] if isinstance(data, list) and data else data


def texts(lang: str) -> dict:
    """Sections of AppStore/texts.<lang>.md, keyed by heading without the part in brackets."""
    parts = re.split(r"^## ", (ROOT / f"AppStore/texts.{lang}.md").read_text(), flags=re.M)[1:]
    out = {}
    for part in parts:
        title, body = part.split("\n", 1)
        out[re.sub(r"\s*\(.*\)$", "", title.strip())] = body.strip()
    for name, limit in LIMITS.items():
        if len(out.get(name, "")) > limit:
            raise SystemExit(f"{lang} {name}: {len(out[name])} characters, allowed {limit}")
    return out


def app_id() -> str:
    data = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
    if not data:
        raise SystemExit(f"No app with bundle id {BUNDLE_ID} in App Store Connect – create it there first")
    return data[0]["id"]


def editable_version(aid: str):
    for v in call("GET", f"/v1/apps/{aid}/appStoreVersions?filter[platform]=IOS")["data"]:
        if v["attributes"]["appStoreState"] in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED",
                                                 "METADATA_REJECTED"):
            return v
    raise SystemExit("No editable iOS version found")


def editable_app_info(aid: str):
    infos = call("GET", f"/v1/apps/{aid}/appInfos")["data"]
    for info in infos:
        if info["attributes"].get("appStoreState") != "READY_FOR_SALE":
            return info
    return infos[0]


def version_localization(version_id: str, locale: str) -> dict:
    """The version localization for a locale, created if it does not exist yet."""
    for item in call("GET", f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations")["data"]:
        if item["attributes"]["locale"] == locale:
            return item
    return call("POST", "/v1/appStoreVersionLocalizations", {"data": {
        "type": "appStoreVersionLocalizations", "attributes": {"locale": locale},
        "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}}}}})["data"]


def info_localization(info_id: str, locale: str, name: str) -> dict:
    for item in call("GET", f"/v1/appInfos/{info_id}/appInfoLocalizations")["data"]:
        if item["attributes"]["locale"] == locale:
            return item
    return call("POST", "/v1/appInfoLocalizations", {"data": {
        "type": "appInfoLocalizations", "attributes": {"locale": locale, "name": name},
        "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info_id}}}}})["data"]


def cmd_bundleid():
    found = [x for x in call("GET", f"/v1/bundleIds?filter[identifier]={BUNDLE_ID}")["data"]
             if x["attributes"]["identifier"] == BUNDLE_ID]
    if found:
        print(f"Bundle id {BUNDLE_ID} is already registered ({found[0]['id']})")
        return
    d = call("POST", "/v1/bundleIds", {"data": {"type": "bundleIds", "attributes": {
        "identifier": BUNDLE_ID, "name": "Bilderwald", "platform": "IOS"}}})["data"]
    print(f"Bundle id {BUNDLE_ID} registered ({d['id']})")


def cmd_check():
    aid = app_id()
    v = editable_version(aid)
    print(f"App {aid}, version {v['attributes']['versionString']} ({v['attributes']['appStoreState']})")
    info = editable_app_info(aid)
    infolocs = {x["attributes"]["locale"]: x for x in call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"]}
    verlocs = {x["attributes"]["locale"]: x for x in
               call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"]}
    for locale in LOCALES:
        il, vl = infolocs.get(locale), verlocs.get(locale)
        print(f"  {locale}: name {il['attributes'].get('name') if il else None!r}, "
              f"subtitle {il['attributes'].get('subtitle') if il else None!r}, "
              f"description {len((vl or {}).get('attributes', {}).get('description') or '')} characters")
    for b in call("GET", f"/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=5")["data"]:
        a = b["attributes"]
        print(f"  build {a['version']}: {a['processingState']}")


def cmd_metadata():
    aid = app_id()
    v = editable_version(aid)
    info = editable_app_info(aid)
    for locale, lang in LOCALES.items():
        t = texts(lang)
        loc = version_localization(v["id"], locale)
        call("PATCH", f"/v1/appStoreVersionLocalizations/{loc['id']}", {"data": {
            "type": "appStoreVersionLocalizations", "id": loc["id"],
            "attributes": {"description": t["Description"], "keywords": t["Keywords"],
                           "promotionalText": t["Promotional text"], "supportUrl": t["Support URL"]}}})
        iloc = info_localization(info["id"], locale, t["Name"])
        call("PATCH", f"/v1/appInfoLocalizations/{iloc['id']}", {"data": {
            "type": "appInfoLocalizations", "id": iloc["id"],
            "attributes": {"name": t["Name"], "subtitle": t["Subtitle"], "privacyPolicyUrl": t["Privacy URL"]}}})
        print(f"{locale}: name, subtitle, promotional text, description, keywords, URLs set")


def cmd_appinfo():
    review_notes = texts("en")["Review notes"]
    aid = app_id()
    # The animal photos are third-party content (Wikimedia Commons, CC licenses) that we have the right to use.
    call("PATCH", f"/v1/apps/{aid}", {"data": {"type": "apps", "id": aid, "attributes": {
        "contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT"}}})
    print("Content rights: uses third-party content, with the rights to use it")

    info = editable_app_info(aid)
    call("PATCH", f"/v1/appInfos/{info['id']}", {"data": {"type": "appInfos", "id": info["id"], "relationships": {
        "primaryCategory": {"data": {"type": "appCategories", "id": "EDUCATION"}}}}})
    print("Category: Education")

    # Real animal photos, no violence or hunting scenes, no chat, no web access → everything "none".
    none = ["alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons",
            "horrorOrFearThemes", "matureOrSuggestiveThemes", "medicalOrTreatmentInformation",
            "profanityOrCrudeHumor", "sexualContentGraphicAndNudity", "sexualContentOrNudity",
            "violenceCartoonOrFantasy", "violenceRealistic", "violenceRealisticProlongedGraphicOrSadistic"]
    no = ["advertising", "ageAssurance", "datingAndRelationships", "gambling", "healthOrWellnessTopics", "lootBox",
          "messagingAndChat", "sharedLocation", "socialMedia", "socialMediaAgeRestricted", "unrestrictedWebAccess",
          "userGeneratedContent"]
    rating = first(f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
    known = rating["attributes"]
    attrs = {k: "NONE" for k in none if k in known} | {k: False for k in no if k in known}
    if "parentalControls" in known:
        attrs["parentalControls"] = True  # daily play-time limit and parental gate
    attrs["kidsAgeBand"] = "FIVE_AND_UNDER"  # Kids category
    call("PATCH", f"/v1/ageRatingDeclarations/{rating['id']}", {"data": {
        "type": "ageRatingDeclarations", "id": rating["id"], "attributes": attrs}})
    print(f"Age rating: {len(attrs)} answers, Kids category, age band 5 and under")

    v = editable_version(aid)
    call("PATCH", f"/v1/appStoreVersions/{v['id']}", {"data": {"type": "appStoreVersions", "id": v["id"],
         "attributes": {"copyright": COPYRIGHT}}})
    print(f"Copyright: {COPYRIGHT}")
    contact = _CONF.get("review_contact")
    if not contact:
        raise SystemExit(f"review_contact missing in {_CONF_FILE}")
    review = {"contactFirstName": contact["firstName"], "contactLastName": contact["lastName"],
              "contactPhone": contact["phone"], "contactEmail": contact["email"],
              "demoAccountRequired": False, "notes": review_notes}
    detail = call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail").get("data")
    if detail:
        call("PATCH", f"/v1/appStoreReviewDetails/{detail['id']}", {"data": {
            "type": "appStoreReviewDetails", "id": detail["id"], "attributes": review}})
    else:
        call("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": review,
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": v["id"]}}}}})
    print("Review contact and notes set")

    build = first(f"/v1/builds?filter[app]={aid}&filter[processingState]=VALID&sort=-uploadedDate&limit=1")
    if not build:
        print("No processed build yet – run appinfo again after uploading one")
        return
    call("PATCH", f"/v1/appStoreVersions/{v['id']}/relationships/build",
         {"data": {"type": "builds", "id": build["id"]}})
    print(f"Build {build['attributes']['version']} attached to version {v['attributes']['versionString']}")


def cmd_pricing():
    aid = app_id()
    points = call("GET", f"/v1/apps/{aid}/appPricePoints?filter[territory]=USA&limit=200")["data"]
    free = next(p for p in points if float(p["attributes"]["customerPrice"]) == 0)
    call("POST", "/v1/appPriceSchedules", {
        "data": {"type": "appPriceSchedules", "relationships": {
            "app": {"data": {"type": "apps", "id": aid}},
            "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
            "manualPrices": {"data": [{"type": "appPrices", "id": "${free}"}]}}},
        "included": [{"type": "appPrices", "id": "${free}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]})
    print("Price: free")

    territories, path = [], "/v1/territories?limit=200"
    while path:
        r = call("GET", path)
        territories += [x["id"] for x in r["data"]]
        nxt = r.get("links", {}).get("next")
        path = nxt.replace(API, "") if nxt else None
    try:
        call("POST", "/v2/appAvailabilities", {
            "data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True},
                     "relationships": {
                         "app": {"data": {"type": "apps", "id": aid}},
                         "territoryAvailabilities": {"data": [
                             {"type": "territoryAvailabilities", "id": f"${{{t}}}"} for t in territories]}}},
            "included": [{"type": "territoryAvailabilities", "id": f"${{{t}}}", "attributes": {"available": True},
                          "relationships": {"territory": {"data": {"type": "territories", "id": t}}}}
                         for t in territories]})
        print(f"Available in {len(territories)} countries and regions, including new ones")
    except SystemExit as e:
        if "409" in str(e) or "already" in str(e).lower():
            print("Availability was already set")
        else:
            raise


def upload_set(loc_id: str, folder: Path, kind: str, existing: dict):
    files = sorted(folder.glob("*.png"))
    if not files:
        return
    if kind in existing:
        for old in call("GET", f"/v1/appScreenshotSets/{existing[kind]['id']}/appScreenshots")["data"]:
            call("DELETE", f"/v1/appScreenshots/{old['id']}")
        set_id = existing[kind]["id"]
    else:
        set_id = call("POST", "/v1/appScreenshotSets", {"data": {
            "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": kind},
            "relationships": {"appStoreVersionLocalization": {
                "data": {"type": "appStoreVersionLocalizations", "id": loc_id}}}}})["data"]["id"]
    for f in files:
        raw = f.read_bytes()
        shot = call("POST", "/v1/appScreenshots", {"data": {
            "type": "appScreenshots", "attributes": {"fileName": f.name, "fileSize": len(raw)},
            "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}}}})["data"]
        for op in shot["attributes"]["uploadOperations"]:
            part = raw[op["offset"]:op["offset"] + op["length"]]
            req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                         headers={h["name"]: h["value"] for h in op["requestHeaders"]})
            urllib.request.urlopen(req).read()
        call("PATCH", f"/v1/appScreenshots/{shot['id']}", {"data": {
            "type": "appScreenshots", "id": shot["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(raw).hexdigest()}}})
        print(f"{f.relative_to(ROOT)} uploaded")


def cmd_screenshots():
    aid = app_id()
    v = editable_version(aid)
    for locale, lang in LOCALES.items():
        loc = version_localization(v["id"], locale)
        existing = {s["attributes"]["screenshotDisplayType"]: s for s in
                    call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]}
        for folder, kind in SHOT_SETS.items():
            upload_set(loc["id"], ROOT / "AppStore/screenshots" / lang / folder, kind, existing)


def cmd_testinfo():
    aid = app_id()
    builds = call("GET", f"/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=1")["data"]
    if not builds:
        raise SystemExit("No build yet")
    build = builds[0]
    existing = {x["attributes"]["locale"]: x for x in
                call("GET", f"/v1/builds/{build['id']}/betaBuildLocalizations")["data"]}
    for locale, lang in LOCALES.items():
        text = texts(lang)["TestFlight"]
        if locale in existing:
            call("PATCH", f"/v1/betaBuildLocalizations/{existing[locale]['id']}", {"data": {
                "type": "betaBuildLocalizations", "id": existing[locale]["id"], "attributes": {"whatsNew": text}}})
        else:
            call("POST", "/v1/betaBuildLocalizations", {"data": {
                "type": "betaBuildLocalizations", "attributes": {"locale": locale, "whatsNew": text},
                "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}}})
    print(f"\"What to Test\" set for build {build['attributes']['version']}")


if __name__ == "__main__":
    cmds = {"bundleid": cmd_bundleid, "check": cmd_check, "metadata": cmd_metadata, "appinfo": cmd_appinfo, "pricing": cmd_pricing,
            "screenshots": cmd_screenshots, "testinfo": cmd_testinfo}
    if len(sys.argv) < 2 or sys.argv[1] not in cmds:
        raise SystemExit(__doc__)
    cmds[sys.argv[1]]()
