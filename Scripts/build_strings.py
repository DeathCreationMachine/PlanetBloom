#!/usr/bin/env python3
"""Builds PlanetBloom/Resources/Localizable.xcstrings and InfoPlist.xcstrings from Scripts/strings_ar.py,
and fails if any loc("…") key in the Swift sources has no Arabic translation."""
import glob, json, re, sys, os
sys.path.insert(0, os.path.dirname(__file__))
from strings_ar import AR, AR_PLURAL, EN_PLURAL, INFOPLIST

root = os.path.join(os.path.dirname(__file__), "..")
keys = set()
for f in glob.glob(os.path.join(root, "PlanetBloom/**/*.swift"), recursive=True):
    for m in re.finditer(r'loc\("((?:[^"\\]|\\.)*)"', open(f, encoding="utf-8").read()):
        keys.add(m.group(1))
missing = sorted(k for k in keys if k not in AR and k not in AR_PLURAL)
unused = sorted(k for k in list(AR) + list(AR_PLURAL) if k not in keys)
if missing:
    print("Missing Arabic for:", *missing, sep="\n  ")
    sys.exit(1)
if unused:
    print("Unused translations (fine, but consider removing):", *unused, sep="\n  ")

def unit(v):
    return {"stringUnit": {"state": "translated", "value": v}}

def spec_count(s):
    return len(re.findall(r"%(lld|@|d)", s))

strings = {}
for k in sorted(keys):
    if k in AR_PLURAL:
        strings[k] = {"extractionState": "manual", "localizations": {
            "ar": {"variations": {"plural": {f: unit(v) for f, v in AR_PLURAL[k].items()}}},
            "en": {"variations": {"plural": {f: unit(v) for f, v in EN_PLURAL[k].items()}}}}}
    else:
        if spec_count(AR[k]) != spec_count(k):
            print("Placeholder mismatch:", k, "→", AR[k]); sys.exit(1)
        strings[k] = {"extractionState": "manual", "localizations": {"ar": unit(AR[k])}}
catalog = {"sourceLanguage": "en", "strings": strings, "version": "1.0"}
json.dump(catalog, open(os.path.join(root, "PlanetBloom/Resources/Localizable.xcstrings"), "w", encoding="utf-8"), ensure_ascii=False, indent=2, sort_keys=True)

info = {"sourceLanguage": "en", "version": "1.0", "strings": {
    k: {"extractionState": "manual", "localizations": {lang: unit(v) for lang, v in vals.items()}} for k, vals in INFOPLIST.items()}}
json.dump(info, open(os.path.join(root, "PlanetBloom/Resources/InfoPlist.xcstrings"), "w", encoding="utf-8"), ensure_ascii=False, indent=2, sort_keys=True)
print(f"OK: {len(keys)} keys, all translated to Arabic.")
