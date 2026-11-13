# pray.bh for Mac

A menu bar app that counts down to the next prayer in Bahrain.

- **No location permission.** The Ministry of Awqaf publishes one timetable for the whole country. `Sources/PrayerCore/PrayerTimesCalculator.swift` is a symlink to the iOS app's copy, so every platform reads the same table. Times are computed in Asia/Bahrain whatever timezone the Mac is set to.
- **Menu bar:** shows the next prayer's symbol and `Asr 1h 05m`. Inside the countdown window (10 min by default) it switches to a draining ring and `9:42` ticking in seconds. When the adhan arrives, a gold pill with the prayer's name stays for 20 minutes, or until you open the panel.
- **At the adhan:** confetti bursts from the menu bar item (gilded paper, eight-point stars, crescents), a "حيّ على الصلاة" banner drops down, and a synthesised two-note bell plays. With Reduce Motion on, only the banner shows.
- **Panel:** a sky that follows the real time of day, the sun's arc with every prayer pinned to it, and the full timetable including Sunrise. Fridays show Jumuʿah and Ramadan shows Iftar. Use the arrows to see other days, ⌘, for settings, and Esc to close.

## Build

```bash
swift test
./scripts/build_app.sh                  # dist/pray.bh.app, signed with your Developer ID
ENV_FILE=~/ai/projects/paste-clear/.env ./scripts/make_dmg.sh   # signed, notarized, stapled DMG
```

The app is sandboxed and needs no entitlements beyond that.

## QA flags

- `--now 2026-11-13T14:26:40+03:00` runs the clock from that moment
- `--celebrate` plays the adhan moment
- `--open` opens the panel
- `--capture` saves PNGs of the live windows to the app container's `tmp/capture`
- `PrayBH --snapshots <dir>` renders the panel at ten times of day, in light and dark
