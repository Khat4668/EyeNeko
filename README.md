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
- Doesn't interrupt calls and videos: while an app uses the microphone or a video is playing, the break waits until it ends
- Sleep counts as rest: if your Mac sleeps long enough, the timers start over
- Weekly schedule: choose days and hours when EyeNeko is active
- Quick pause from the menu: 1 hour, 3 hours, until tomorrow, or until you turn it back on
- Launch at login
- English and Russian UI (follows your macOS language)

## Download

1. Grab `EyeNeko.zip` from the [latest release](../../releases/latest) and unzip it
2. Move `EyeNeko.app` to the Applications folder
3. Open it. macOS will block the first launch because the app isn't signed with an Apple Developer ID: go to System Settings → Privacy & Security and click "Open Anyway"

The app lives in the menu bar (cat icon) and has no Dock icon. Turn on "Open at login" in Settings to keep it running.

Requires macOS 14 or later.

## Build from source

Open `EyeNeko.xcodeproj` in Xcode and press Run (Cmd+R).

## Credits

The code was written by Claude (Anthropic) together with Yuri Sharipov, who came up with the idea and the feature set.

## License

MIT
