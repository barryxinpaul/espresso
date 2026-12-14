# Espresso

A tiny menu bar app that keeps your Mac awake. Click the cup to turn it on, click again to turn it off.

## What it does

- **One click.** Left-click the cup in the menu bar to keep your Mac and display awake. The cup fills in while it's on.
- **Timed or indefinite.** Right-click (or Option-click) for the menu: 5 min, 15 min, 30 min, 1 hour, 2 hours, 5 hours, indefinitely, or any length from 5 minutes to 12 hours on the slider. Time left shows in the menu and when you hover over the cup.
- **Let the screen sleep.** "Allow Display to Sleep" keeps the Mac running (downloads, renders, backups) but lets the display turn off.
- **Turns on for certain apps.** In Settings → Apps, add Zoom, Keynote, or anything else. Espresso switches on while one of them is running and off when they've all quit. If you switch it off by hand, it stays off until that app is opened again.
- **Launch at login**, and an option to turn on as soon as Espresso launches.
- No screensaver or screen dimming while the display is being kept on.

Espresso uses the same macOS power assertions as the built-in `caffeinate` command, so it doesn't change any system settings. Quit it and your Mac goes back to normal.

**Note:** closing a MacBook's lid still puts it to sleep. That's a macOS safety rule.

## Install

1. Download `Espresso.zip` from the [latest release](../../releases/latest) (or from the latest run under the Actions tab).
2. Unzip it and drag `Espresso.app` into Applications.
3. The app isn't notarized, so the first time macOS will block it. Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to the Espresso message.

## Build from source

Needs macOS 13+ and Xcode (or the Xcode command line tools).

```bash
./scripts/build-app.sh
open dist/Espresso.app
```

For quick runs while editing: `swift run`.

## Releasing

Push a tag like `v1.0.0` and GitHub Actions builds a universal `Espresso.zip` and attaches it to a release.

## Project layout

| File | What's in it |
|---|---|
| `AwakeController.swift` | Creates and releases the power assertion, runs the countdown |
| `StatusItemController.swift` | Menu bar cup, click handling, the menu and duration slider |
| `AppWatcher.swift` | Switches on and off as watched apps launch and quit |
| `Preferences.swift` | Saved settings and launch at login |
| `SettingsView.swift` | The Settings window |

---

Inspired by anti-sleep apps like Caffeine and Caffeinated. Not affiliated with either.
