<p align="center">
  <img src="docs/images/icon.png" width="128" alt="Breath icon">
</p>

<h1 align="center">Breath</h1>

<p align="center">
  <b>A tiny Mac menu bar app that reminds you to breathe, then paces each breath with a circle that grows and shrinks.</b><br>
  Free and open source. Box breathing, 4-7-8, coherent breathing and the physiological sigh. No account, no tracking.
</p>

<p align="center">
  <a href="https://github.com/abstrekt/breath/releases/latest"><img src="https://img.shields.io/github/v/release/abstrekt/breath" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-lightgrey" alt="Universal">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License"></a>
</p>

## What it does

Breath lives in the menu bar as a small ring with a dot. Every so often it posts a silent
"Time to breathe" notification. Click **Start**, and a soft circle appears on screen: it grows while
you breathe in, holds, and shrinks while you breathe out. Follow it for a minute and carry on.

| You want | Breath does |
|---|---|
| A nudge every 30 minutes | A silent notification with a **Start** button. Nothing starts until you click. |
| No interruptions in the evening | Quiet hours, for example 22:00 to 07:00 (ranges can cross midnight). |
| No circle over your work | "Show on: Menu bar": the dot in the menu bar icon breathes instead. |
| A longer session | Set a length in breaths or minutes, or run until you click Stop. |

## Which Macs

Any Mac with **macOS 14 (Sonoma) or later**, Apple silicon or Intel (one universal app).
Tested on a 16" MacBook Pro (M1 Pro, 2021) with macOS 27. The Intel build compiles but hasn't been run on
an Intel Mac yet; reports welcome.

## Install

1. Download **Breath-x.y.z.zip** from the [latest release](https://github.com/abstrekt/breath/releases/latest) and unzip it.
2. Move **Breath.app** to your **Applications** folder.
3. Open it. The app isn't notarized by Apple (that needs a paid developer account), so macOS blocks the
   first launch. Allow it once:
   - **macOS 15 and later:** System Settings › Privacy & Security › scroll down › **Open Anyway** next to "Breath".
   - **macOS 14:** right-click Breath.app › **Open** › **Open**.
   - Or in Terminal: `xattr -dr com.apple.quarantine /Applications/Breath.app`
4. Breath asks to send notifications. Click **Allow**, or the reminders can't appear.
5. Click the ring in the menu bar to open the settings. Turn on **Start at login** if you want it every day.

Prefer to build it yourself? See [Build from source](#build-from-source).

## Use

Click the menu bar icon to open the popover:

| Setting | What it does |
|---|---|
| Start now / Stop | Starts a session now, or stops it. Clicking the big circle also stops it. |
| Breathing bar | The line under the title fills on the inhale, stays full on a hold and empties on the exhale. |
| Technique | Box 4-4-4-4, 4-7-8, Coherent 5.5 (5.5 s in, 5.5 s out), Physiological sigh (3 s in, 1 s top-up in, 7 s out). |
| Length | A number of breaths or minutes. A minutes session finishes the breath in progress. |
| Run until stopped | Ignores the length; runs until you click Stop. |
| Show on | Circle (on screen), Menu bar (the icon's dot breathes) or Both. |
| Remind me every | The reminder interval, in minutes or hours. |
| Pause reminders | Stops the countdown; unpausing continues from the time that was left. |
| Quiet hours | No reminders inside this time range. |
| Show in Dock | Adds a Dock icon with a Start/Stop menu. |
| Start at login | Adds Breath to System Settings › General › Login Items. |

**Quit:** click **Quit Breath** at the bottom of the popover, or run `pkill Breath`.
**Uninstall:** quit it, delete Breath.app, and remove it from Login Items if you turned that on.

## Privacy

Breath has no network code, no analytics and no account. Settings are stored in macOS's normal
preferences file for the app (`io.github.abstrekt.breath`). Reminders use macOS's own
notification system.

## How it works

1. **Timing** lives in `BreathCore`, a small library with no UI. A technique is a list of phases
   (inhale, hold, exhale…) with durations. `BreathClock` turns "seconds since start" into the current
   phase, the circle's size and whether the session is finished. It is covered by unit tests.
2. **The circle** is a borderless floating panel on every Space, driven by a 30 Hz timer.
   Only the circle and the breathing bar redraw that often; the rest of the popover redraws only
   when the phase changes, so CPU use stays low.
3. **The menu bar icon** is two Core Animation shape layers (a ring and a dot). In menu bar mode only
   the dot's path changes, which avoids redrawing the whole status item.
4. **Reminders** are `UNUserNotificationCenter` notifications with a Start action, scheduled by a
   timer that skips quiet hours, paused periods and running sessions (no catch-up).
5. **Start at login** uses `SMAppService.mainApp`, so no LaunchAgent file is written.

## Troubleshooting

| Problem | Fix |
|---|---|
| No reminders appear | System Settings › Notifications › Breath › turn on **Allow notifications**. Also check quiet hours and "Pause reminders". |
| "Breath can't be opened" | It isn't notarized. See step 3 of [Install](#install). |
| Start at login doesn't stick | System Settings › General › Login Items: make sure Breath is allowed. |
| See what it's doing | `log show --last 10m --predicate 'subsystem == "io.github.abstrekt.breath"' --info` |

## Build from source

Needs only the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/abstrekt/breath.git
cd breath
scripts/build-app.sh
open build/Breath.app
```

- `scripts/build-app.sh --release` also writes `dist/Breath-<version>.zip` and its SHA-256 checksum.
- `scripts/test.sh` runs the unit tests (`swift test` when SwiftPM works, otherwise a plain `swiftc` runner).
- If your compiler is older than the newest installed SDK, `scripts/toolchain.sh` picks the newest SDK
  it can read. Set `BREATH_SDK=/path/to/MacOSX.sdk` to choose one yourself.
- Debug mode: `open -n build/Breath.app --args -BreathDebug YES` writes a log to
  `~/Library/Logs/Breath/debug.log` and accepts test commands from `scripts/debug-send.sh`.

| Path | Role |
|---|---|
| `Sources/BreathCore/` | Techniques, breath clock, quiet hours, reminder rules (no UI, unit-tested) |
| `Sources/Breath/` | The app: menu bar icon, popover, on-screen circle, notifications, login item |
| `Tests/BreathCoreTests/` | Unit tests for `BreathCore` |
| `scripts/` | Build, test and debug scripts |
| `tools/make-icon.swift` | Draws `Resources/AppIcon.icns` |

## Contributing

Bug reports, Mac reports (especially from Intel Macs and macOS 14) and small focused pull requests
are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Breath is an independent project, written from scratch. Not affiliated with Apple.
Breathing exercises are not medical treatment; stop if you feel dizzy.
