<p align="center"><img src="docs/icon.png" width="160" alt="EyeNeko icon"></p>

# EyeNeko

A small macOS menu bar app that reminds you to rest your eyes. Inspired by EyeLeo for Windows, but with a cat instead of a leopard.

## Screenshots

<p align="center">
  <img src="docs/short-break.png" width="360" alt="Short break with an eye exercise">
  <img src="docs/long-break.png" width="360" alt="Long break">
</p>
<p align="center">
  <img src="docs/settings.png" width="320" alt="Settings">
</p>

## Features

- Short breaks (every 10 min by default) with an eye exercise shown by an animated cat
- Long full-screen breaks (every hour by default) on all displays
- Heads-up before a long break, with an option to postpone
- Strict mode: breaks can't be skipped or postponed
- Idle detection: if you're away from the keyboard for 15 minutes, that counts as a long break. Video and calls don't count as being away
- Doesn't interrupt calls: while an app uses the microphone, the break waits until the call ends
- Weekly schedule: choose days and hours when EyeNeko is active
- Quick pause from the menu: 1 hour, 3 hours, until tomorrow, or until you turn it back on
- Launch at login
- Russian UI

## Requirements

macOS 14 or later.

## Build

1. Open `EyeNeko.xcodeproj` in Xcode
2. Press Run (Cmd+R)

The app lives in the menu bar (cat icon) and has no Dock icon.

To keep it permanently, use Product → Archive → Distribute App → Copy App, and move `EyeNeko.app` to `/Applications`.

## Note on unsigned builds

EyeNeko isn't signed with an Apple Developer ID. If you download a prebuilt copy, macOS will block it on first launch. Open System Settings → Privacy & Security and click "Open Anyway".

## Credits

The code was written by Claude (Anthropic) together with Yuri Sharipov, who came up with the idea and the feature set.

## License

MIT
