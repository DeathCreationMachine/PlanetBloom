#!/usr/bin/env python3
"""Download each build's iconAssetToken image. Prints no secrets."""
import base64, hashlib, os, time
from pathlib import Path
import jwt, requests

API = "https://api.appstoreconnect.apple.com"
APP_ID = os.environ.get("APP_ID", "6843440962")
OUT = Path("build-icons")
OUT.mkdir(exist_ok=True)

def token():
    raw = os.environ["ASC_KEY_P8"]
    key = raw if "BEGIN PRIVATE KEY" in raw else base64.b64decode(raw).decode()
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
                      key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})

auth = {"Authorization": f"Bearer {token()}"}
r = requests.get(f"{API}/v1/builds", params={
    "filter[app]": APP_ID, "sort": "-uploadedDate", "limit": 10,
    "include": "preReleaseVersion",
    "fields[builds]": "version,processingState,uploadedDate,iconAssetToken,usesNonExemptEncryption,expired",
    "fields[preReleaseVersions]": "version",
}, headers=auth, timeout=60)
print("HTTP", r.status_code)
r.raise_for_status()
data = r.json()
versions = {i["id"]: i["attributes"].get("version") for i in data.get("included", []) if i["type"] == "preReleaseVersions"}
lines = []
for b in data["data"]:
    a = b["attributes"]
    pv = versions.get(((b.get("relationships") or {}).get("preReleaseVersion") or {}).get("data", {}).get("id"), "?")
    token_info = a.get("iconAssetToken") or {}
    width, height = token_info.get("width"), token_info.get("height")
    tmpl = token_info.get("templateUrl") or ""
    print(f"build {pv} ({a.get('version')}): {a.get('processingState')} uploaded {a.get('uploadedDate')} icon={width}x{height} token={'yes' if tmpl else 'no'}")
    if not tmpl:
        lines.append(f"- build {a.get('version')}: no iconAssetToken")
        continue
    url = tmpl.replace("{w}", str(width or 1024)).replace("{h}", str(height or 1024)).replace("{f}", "png")
    # Do not print the signed URL; just fetch it.
    img = requests.get(url, timeout=60)
    path = OUT / f"build-{a.get('version')}.png"
    path.write_bytes(img.content)
    digest = hashlib.md5(img.content).hexdigest()
    kind = "ok" if img.headers.get("content-type", "").startswith("image/") and img.status_code == 200 else f"HTTP {img.status_code} {img.headers.get('content-type')}"
    print(f"  saved {path.name} {len(img.content)} bytes md5={digest} ({kind})")
    lines.append(f"- build {a.get('version')}: {a.get('processingState')}, icon {width}x{height}, {len(img.content)} bytes, md5 {digest}")

if os.environ.get("GITHUB_STEP_SUMMARY"):
    Path(os.environ["GITHUB_STEP_SUMMARY"]).open("a").write("### Build icons\n" + "\n".join(lines) + "\n")
