# أنمِ عقلك · Anmi Aqlak

A prayer-aware study companion for iPhone. Arabic first, English too. Paid upfront (SAR 3.99), no ads, no subscription, no account, no data collection.

## v1 features

- **Focus sessions** with your own duration (5–240 min), up to 6 breaks and a break length you choose. Sessions **pause automatically at the adhan** (Umm al-Qura times via [Adhan](https://github.com/batoulapps/adhan-swift), from a Saudi city or your location) and resume after prayer. Prayer time never eats your breaks. Lock Screen / Dynamic Island countdown (Live Activity) and local notifications.
- **Subjects** with time per subject, today / this week, 7-day chart, streaks.
- **Daily planner**: lazy list, indexed day query, one-row reordering. Built for long lists.
- **Review cards** per subject with SM-2 spaced repetition.
- **Focus sounds**: 10 loops (rain, ocean waves, morning birds, wind, crackling fire, café murmur, night crickets, sleepy breathing, brown and white noise) with tap-to-preview and volume, plus soft planting/coin/finish sounds. All generated procedurally by `Scripts/make_sounds.py` (our own audio, CC0).
- **Planets**: choose between 7 bright planets (5 unlock with focus hours). Every finished session adds an orbiting sparkle to the planet you are growing; moons and glow come with time.
- **Gardens**: tap a planet to land on it. 12 plots per planet for vegetables, fruit, fruit trees, date palms, flowers and roses. Focus minutes earn seed coins; plants grow with every focus minute after planting and never wilt.
- **Settings**: prayer location, auto-pause/resume, Ramadan Isha, defaults, sound, haptics, privacy, support, erase all data.

## Build

The Xcode project is generated, not committed:

```sh
brew install xcodegen   # or use the CI step
xcodegen generate
open AnmiAqlak.xcodeproj
```

CI (`.github/workflows/ci.yml`) runs on every push to `main`. It generates the project, builds for the iOS simulator, runs the unit and UI tests, and uploads App Store-style screenshots as the `screenshots` artifact.

Core logic (timer engine, prayer schedule, SM-2, stats, planets and garden rules) is plain Swift and also runs on Linux/Windows with `swift test`, via `Package.swift`.

## Regenerating assets

- Strings: edit `Scripts/strings_ar.py`, then run `python3 Scripts/build_strings.py` (it fails on any untranslated key).
- Icon: `python3 Scripts/make_icon.py` (prepares `Scripts/art/icon-source.jpg` as the 1024 px RGB AppIcon)
- Sounds: `python3 Scripts/make_sounds.py` (needs numpy, scipy and ffmpeg)

## Identifiers

- App: `com.khalidsaif.anmiaqlak`
- Live Activity extension: `com.khalidsaif.anmiaqlak.liveactivity`

## Not in v1

- Screen Time app blocking. Needs Apple's Family Controls **distribution** entitlement, requested per bundle ID before it can ship.
- Co-study rooms. Need a backend and moderation.
- Home-screen widgets, iCloud sync, iPad.
