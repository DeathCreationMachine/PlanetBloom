#!/usr/bin/env python3
"""Fill the App Store listing for version 1.0 through the App Store Connect API.

    python3 ci/asc_listing.py inspect
    python3 ci/asc_listing.py apply --build 3 --shots-dir shots --ar a,b,c --en a,b,c

Reads ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 from the environment and never prints them.
Never touches price, in-app purchases, testers or review submission."""
import base64, hashlib, io, json, os, sys, time
import jwt, requests
from PIL import Image

API = "https://api.appstoreconnect.apple.com"
APP_ID = os.environ.get("APP_ID", "6843440962")
LOCALES = ["ar-SA", "en-US"]
S = requests.Session()
_tok = {"t": None, "at": 0}
summary = []

def log(msg):
    print(msg, flush=True); summary.append(msg)

def token():
    if time.time() - _tok["at"] > 600:
        raw = os.environ["ASC_KEY_P8"]
        key = raw if "BEGIN PRIVATE KEY" in raw else base64.b64decode(raw).decode()
        now = int(time.time())
        _tok["t"] = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
                               key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})
        _tok["at"] = time.time()
    return _tok["t"]

def call(method, path, ok=(200, 201, 204), **kw):
    url = path if path.startswith("http") else API + path
    r = S.request(method, url, headers={"Authorization": f"Bearer {token()}"}, timeout=60, **kw)
    if r.status_code not in ok:
        detail = ""
        try:
            detail = "; ".join(f"{e.get('title')}: {e.get('detail')}" for e in r.json().get("errors", []))
        except Exception:
            detail = r.text[:300]
        log(f"  ! {method} {path.split('?')[0]} -> {r.status_code} {detail[:600]}")
        return None
    return r.json() if r.content else {}

def get(path): return call("GET", path)

def listing(locale):
    return json.load(open(os.path.join(os.path.dirname(__file__), "..", "store", f"listing-{locale}.json")))

# ---------------------------------------------------------------- read state
def state():
    app = get(f"/v1/apps/{APP_ID}")["data"]
    infos = get(f"/v1/apps/{APP_ID}/appInfos?include=primaryCategory,secondaryCategory")["data"]
    info = next((i for i in infos if i["attributes"].get("appStoreState") not in ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION")), infos[0])
    versions = get(f"/v1/apps/{APP_ID}/appStoreVersions?filter[platform]=IOS&limit=10")["data"]
    version = next((v for v in versions if v["attributes"]["versionString"] == "1.0"), versions[0] if versions else None)
    return app, info, version

def inspect():
    app, info, version = state()
    a = app["attributes"]
    log(f"App: name={a.get('name')!r} primaryLocale={a.get('primaryLocale')} bundleId={a.get('bundleId')} contentRights={a.get('contentRightsDeclaration')}")
    rel = info.get("relationships", {})
    log(f"AppInfo {info['id']}: state={info['attributes'].get('appStoreState') or info['attributes'].get('state')} "
        f"primaryCategory={(rel.get('primaryCategory', {}).get('data') or {}).get('id')} secondary={(rel.get('secondaryCategory', {}).get('data') or {}).get('id')}")
    for l in get(f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"]:
        la = l["attributes"]
        log(f"  info loc {la['locale']}: name={la.get('name')!r} subtitle={la.get('subtitle')!r} privacy={la.get('privacyPolicyUrl')}")
    ar = get(f"/v1/appInfos/{info['id']}/ageRatingDeclaration")
    if ar: log(f"  ageRating attrs: {json.dumps(ar['data']['attributes'])}")
    if not version:
        log("No iOS appStoreVersion yet"); return
    va = version["attributes"]
    log(f"Version {version['id']}: {va['versionString']} state={va.get('appStoreState') or va.get('appVersionState')} copyright={va.get('copyright')!r} releaseType={va.get('releaseType')}")
    b = get(f"/v1/appStoreVersions/{version['id']}/build")
    log(f"  attached build: {(b or {}).get('data') and b['data']['attributes'].get('version')}")
    for l in get(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations")["data"]:
        la = l["attributes"]
        sets = get(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets?include=appScreenshots")
        counts = {s["attributes"]["screenshotDisplayType"]: len(s["relationships"]["appScreenshots"].get("data", [])) for s in sets["data"]}
        log(f"  version loc {la['locale']}: desc={len(la.get('description') or '')} chars, keywords={la.get('keywords')!r}, support={la.get('supportUrl')}, shots={counts}")
    for bld in get(f"/v1/builds?filter[app]={APP_ID}&sort=-uploadedDate&limit=5")["data"]:
        log(f"  build {bld['attributes']['version']}: {bld['attributes']['processingState']}")

# ---------------------------------------------------------------- apply
def upsert(kind, parent_rel, parent_type, parent_id, existing, locale, attrs):
    cur = next((l for l in existing if l["attributes"]["locale"] == locale), None)
    if cur:
        r = call("PATCH", f"/v1/{kind}/{cur['id']}", json={"data": {"type": kind, "id": cur["id"], "attributes": attrs}})
        return cur["id"] if r is not None else None
    r = call("POST", f"/v1/{kind}", json={"data": {"type": kind, "attributes": dict(attrs, locale=locale),
                                                     "relationships": {parent_rel: {"data": {"type": parent_type, "id": parent_id}}}}})
    return r["data"]["id"] if r else None

ENUM_FIELDS = {"alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons",
               "medicalOrTreatmentInformation", "profanityOrCrudeHumor", "sexualContentGraphicAndNudity",
               "sexualContentOrNudity", "horrorOrFearThemes", "matureOrSuggestiveThemes", "violenceCartoonOrFantasy",
               "violenceRealistic", "violenceRealisticProlongedGraphicOrSadistic"}
BOOL_FIELDS = {"gambling", "unrestrictedWebAccess", "lootBox", "messagingAndChat", "parentalControls", "ageAssurance",
               "userGeneratedContent", "advertising", "healthOrWellnessTopics", "seventeenPlus"}
GUESS_FIELDS = {"datingAndRelationships", "sharedLocation", "socialMedia", "socialMediaAgeRestricted"}

def age_rating(info_id):
    ar = get(f"/v1/appInfos/{info_id}/ageRatingDeclaration")
    if not ar: return
    cur = ar["data"]["attributes"]
    attrs = {k: "NONE" for k in cur if k in ENUM_FIELDS}
    attrs.update({k: False for k in cur if k in BOOL_FIELDS})
    unknown = sorted(k for k in cur if k not in ENUM_FIELDS | BOOL_FIELDS)
    # Newer questions whose type isn't documented yet: try "No" (false), switch to "NONE" if refused.
    guess = [k for k in unknown if k in GUESS_FIELDS]
    attrs.update({k: False for k in guess})
    unknown = [k for k in unknown if k not in GUESS_FIELDS]
    r = None
    for attempt in range(len(guess) + 1):
        resp = S.patch(f"{API}/v1/ageRatingDeclarations/{ar['data']['id']}", headers={"Authorization": f"Bearer {token()}"}, timeout=60,
                       json={"data": {"type": "ageRatingDeclarations", "id": ar["data"]["id"], "attributes": attrs}})
        if resp.status_code < 300:
            r = resp; break
        text = resp.text
        flip = [k for k in guess if k in text]
        if not flip:
            log(f"  ! age rating PATCH -> {resp.status_code} {text[:600]}"); break
        for k in flip:
            attrs[k] = "NONE" if attrs[k] is False else False
    log(f"Age rating: {'set all content to NONE / No' if r is not None else 'FAILED'} ({len(attrs)} answers: "
        + ", ".join(f"{k}={attrs[k]}" for k in guess) + f"); left untouched: {unknown}")

def upload_shots(loc_id, locale, files):
    sets = get(f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets?include=appScreenshots")
    st = next((s for s in sets["data"] if s["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None)
    if st and st["relationships"]["appScreenshots"].get("data"):
        log(f"  {locale}: 6.9\" set already has {len(st['relationships']['appScreenshots']['data'])} screenshots, left as is")
        return
    if not st:
        r = call("POST", "/v1/appScreenshotSets", json={"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
                 "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc_id}}}}})
        if not r: return
        st = r["data"]
    ids = []
    for path in files:
        im = Image.open(path).convert("RGB")           # the store refuses alpha channels
        buf = io.BytesIO(); im.save(buf, "PNG"); data = buf.getvalue()
        name = os.path.basename(path)
        r = call("POST", "/v1/appScreenshots", json={"data": {"type": "appScreenshots", "attributes": {"fileName": name, "fileSize": len(data)},
                 "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": st["id"]}}}}})
        if not r: continue
        sid = r["data"]["id"]
        for op in r["data"]["attributes"]["uploadOperations"]:
            h = {x["name"]: x["value"] for x in op.get("requestHeaders", [])}
            part = data[op["offset"]:op["offset"] + op["length"]]
            u = S.request(op["method"], op["url"], headers=h, data=part, timeout=120)
            if u.status_code >= 300: log(f"  ! upload part for {name} -> {u.status_code}")
        call("PATCH", f"/v1/appScreenshots/{sid}", json={"data": {"type": "appScreenshots", "id": sid,
             "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
        ids.append((sid, name))
    for _ in range(30):
        states = []
        for sid, name in ids:
            g = get(f"/v1/appScreenshots/{sid}")
            states.append(((g or {}).get("data", {}).get("attributes", {}).get("assetDeliveryState") or {}).get("state"))
        if all(s in ("COMPLETE", "FAILED") for s in states): break
        time.sleep(5)
    log(f"  {locale}: uploaded {len(ids)} screenshots to the 6.9\" set: " + ", ".join(f"{n}={s}" for (_, n), s in zip(ids, states)))
    call("PATCH", f"/v1/appScreenshotSets/{st['id']}/relationships/appScreenshots",
         json={"data": [{"type": "appScreenshots", "id": sid} for sid, _ in ids]})

def apply(build_number, shots_dir, shots):
    app, info, version = state()
    # 1. App info: names, subtitles, privacy URL (both locales), categories, age rating.
    existing = get(f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"]
    for locale in LOCALES:
        L = listing(locale)
        attrs = {"name": L["name"], "subtitle": L["subtitle"], "privacyPolicyUrl": L["privacy_url"]}
        ok = upsert("appInfoLocalizations", "appInfo", "appInfos", info["id"], existing, locale, attrs)
        if not ok:   # a name can be taken on the store: keep the current one and still set the rest
            attrs.pop("name")
            ok = upsert("appInfoLocalizations", "appInfo", "appInfos", info["id"], existing, locale, attrs)
        log(f"App info {locale}: {'ok' if ok else 'FAILED'} ({', '.join(attrs)})")
    if app["attributes"].get("primaryLocale") != "ar-SA":
        r = call("PATCH", f"/v1/apps/{APP_ID}", json={"data": {"type": "apps", "id": APP_ID, "attributes": {"primaryLocale": "ar-SA"}}})
        log(f"Primary language -> ar-SA: {'ok' if r is not None else 'FAILED'}")
    else:
        log("Primary language already ar-SA")
    r = call("PATCH", f"/v1/appInfos/{info['id']}", json={"data": {"type": "appInfos", "id": info["id"], "relationships": {
        "primaryCategory": {"data": {"type": "appCategories", "id": "EDUCATION"}},
        "secondaryCategory": {"data": {"type": "appCategories", "id": "PRODUCTIVITY"}}}}})
    log(f"Categories Education / Productivity: {'ok' if r is not None else 'FAILED'}")
    age_rating(info["id"])
    # 2. Version 1.0: copyright, localized store text, screenshots, build.
    if not version:
        r = call("POST", "/v1/appStoreVersions", json={"data": {"type": "appStoreVersions", "attributes": {"platform": "IOS", "versionString": "1.0"},
                 "relationships": {"app": {"data": {"type": "apps", "id": APP_ID}}}}})
        version = r["data"]
    r = call("PATCH", f"/v1/appStoreVersions/{version['id']}", json={"data": {"type": "appStoreVersions", "id": version["id"],
             "attributes": {"copyright": "2026 Khalid Saif"}}})
    log(f"Copyright '2026 Khalid Saif': {'ok' if r is not None else 'FAILED'}")
    vlocs = get(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations")["data"]
    for locale in LOCALES:
        L = listing(locale)
        attrs = {"description": L["description"], "keywords": L["keywords"], "promotionalText": L["promotional_text"],
                 "supportUrl": L["support_url"]}
        lid = upsert("appStoreVersionLocalizations", "appStoreVersion", "appStoreVersions", version["id"], vlocs, locale, attrs)
        log(f"Store text {locale}: {'ok' if lid else 'FAILED'} (description, keywords, promotional text, support URL)")
        if lid and shots.get(locale):
            files = [os.path.join(shots_dir, f"{n}.png") for n in shots[locale]]
            missing = [f for f in files if not os.path.exists(f)]
            if missing: log(f"  ! missing screenshots: {missing}")
            upload_shots(lid, locale, [f for f in files if os.path.exists(f)])
    builds = get(f"/v1/builds?filter[app]={APP_ID}&filter[version]={build_number}&limit=5")["data"]
    b = next((x for x in builds if x["attributes"]["processingState"] == "VALID"), None)
    if not b:
        log(f"Build {build_number}: not VALID yet, not attached")
    else:
        r = call("PATCH", f"/v1/appStoreVersions/{version['id']}/relationships/build", json={"data": {"type": "builds", "id": b["id"]}})
        log(f"Attach build {build_number} to version 1.0: {'ok' if r is not None else 'FAILED'}")
    log("Not touched on purpose: price, App Privacy, in-app purchases, testers, review submission.")


def apply_urls():
    """Update only the privacy, support and (if set) marketing URLs. Touches nothing else."""
    app, info, version = state()
    existing = get(f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"]
    for locale in LOCALES:
        L = listing(locale)
        cur = next((l for l in existing if l["attributes"]["locale"] == locale), None)
        if not cur:
            log(f"App info {locale}: missing, not creating in urls mode")
            continue
        r = call("PATCH", f"/v1/appInfoLocalizations/{cur['id']}",
                 json={"data": {"type": "appInfoLocalizations", "id": cur["id"],
                                "attributes": {"privacyPolicyUrl": L["privacy_url"]}}})
        log(f"Privacy URL {locale}: {'ok' if r is not None else 'FAILED'} -> {L['privacy_url']}")
    if not version:
        log("No iOS version 1.0, cannot set support URL"); return
    vlocs = get(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations")["data"]
    for locale in LOCALES:
        L = listing(locale)
        cur = next((l for l in vlocs if l["attributes"]["locale"] == locale), None)
        if not cur:
            log(f"Store text {locale}: missing, not creating in urls mode")
            continue
        attrs = {"supportUrl": L["support_url"]}
        if L.get("marketing_url"):
            attrs["marketingUrl"] = L["marketing_url"]
        r = call("PATCH", f"/v1/appStoreVersionLocalizations/{cur['id']}",
                 json={"data": {"type": "appStoreVersionLocalizations", "id": cur["id"], "attributes": attrs}})
        log(f"Support URL {locale}: {'ok' if r is not None else 'FAILED'} -> {L['support_url']}"
            + (f"; marketing {L['marketing_url']}" if L.get("marketing_url") else "; marketing URL left unset"))
    log("Not touched on purpose: name, text, screenshots, categories, age rating, build, price, App Privacy, review submission.")

if __name__ == "__main__":
    mode = sys.argv[1]
    try:
        if mode == "inspect":
            inspect()
        elif mode == "urls":
            apply_urls()
            print("--- after ---"); inspect()
        else:
            arg = lambda k, d="": sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d
            shots = {"ar-SA": [s for s in arg("--ar").split(",") if s], "en-US": [s for s in arg("--en").split(",") if s]}
            apply(arg("--build", "3"), arg("--shots-dir", "shots"), shots)
            print("--- after ---"); inspect()
    finally:
        if os.environ.get("GITHUB_STEP_SUMMARY"):
            with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as f:
                f.write("### App Store Connect listing\n```\n" + "\n".join(summary) + "\n```\n")
