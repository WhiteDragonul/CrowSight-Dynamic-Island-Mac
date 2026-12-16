# CrowSight Island

A free, open source Dynamic Island for the MacBook notch, written in Swift and SwiftUI.

The island sits on the notch, a little wider than it, and opens with spring animations like the
iPhone's Dynamic Island. It is a native app with no Electron and no web views. It uses no CPU
when idle, even the music bars run in Core Animation, and it sends no data anywhere. Its only
network request is a daily check of this repository's latest release.

## Features

- **Lives on the notch.** It matches the notch size on every notched MacBook. On Macs and
  displays without a notch, it draws a virtual notch at the top center.
- **iPhone-style motion.** Spring animations, blur-and-scale content transitions, artwork that
  morphs from the compact view to the expanded view, and a light trackpad haptic on open.
- **Now Playing from any app**: Music, Spotify, YouTube in Safari or Chrome, podcasts and more.
  The compact view shows the artwork and a waveform tinted with the artwork color. The expanded
  view adds title, artist, a scrubber you can drag to seek, and play/pause/skip.
- **Timer** with one-click presets, a countdown ring in the notch, and a chime when it ends.
- **File shelf.** Drop files on the island to keep them there, then drag them out or AirDrop them.
- **Calendar.** Your next event, a reminder 10 minutes before it starts, and a Join button for
  Zoom, Meet, Teams, Webex and FaceTime links.
- **Bluetooth.** A short animation when AirPods and other devices connect or disconnect.
- **Unlock animation.** A padlock springs open when you unlock your Mac.
- **Charging and battery.** A live activity when you plug in or unplug the charger, and
  warnings at 20%, 10% and 5%.
- **Clock and battery ring** when nothing is playing.
- **Fits your MacBook.** Air 13″ and 15″, Pro 14″ and 16″: the island scales with the notch.
- **Hide button.** The eye in the expanded island, the menu bar or ⌃⌥H tucks the island behind
  the notch, for example while you watch a video full screen. Click the notch and press the eye
  again, or press ⌃⌥H, to bring it back.
- **Automatic updates** from GitHub Releases: one click installs the new version and restarts.
- Works on every Space and over full-screen apps, and opens at login. A menu bar icon has the
  settings and Quit.

## Install

1. Download `CrowSight-Island-x.y.z.dmg` from [Releases](../../releases).
2. Open it and drag **CrowSight Island** to **Applications**.
3. The app is not notarized by Apple yet. The first time you open it, right-click the app and
   choose **Open**, then confirm. You can also run:
   ```bash
   xattr -dr com.apple.quarantine "/Applications/CrowSight Island.app"
   ```
4. When you first use the media controls, macOS asks for permission to control Music or
   Spotify. Allow it so the island can show artwork and play, pause or skip.

Requires macOS 14 Sonoma or later. Apple silicon and Intel are both supported.

## Usage

| Action | Result |
| --- | --- |
| Move the pointer onto the island | It grows slightly, then opens |
| Click the island | Opens it (when Expand on Hover is off) |
| Move the pointer away | It closes |
| Click the artwork | Opens Music or Spotify |
| Drag the progress bar | Seeks in the track |

Use the menu bar capsule icon for **Expand on Hover**, **Haptic Feedback**, **Open at Login**,
and **Quit**.

## Build from source

You need Xcode 15 or later, or the Swift 5.10+ toolchain.

```bash
git clone <this repo>
cd CrowSight-Dynamic-Island-Mac
swift build                    # debug build
scripts/build-app.sh 1.0.0     # dist/CrowSight Island.app + dist/CrowSight-Island-1.0.0.dmg
```

The script builds a universal binary, generates the icon, signs the app ad hoc, and packages
the DMG.

## How it works

- `IslandWindowController`: a borderless, non-activating `NSPanel` above the menu bar
  (`.mainMenu + 3`) on all Spaces. The panel has a fixed size, so every animation runs in
  SwiftUI. Clicks pass through everywhere except the island itself.
- `NotchShape`: the outline, with concave top "ears" that blend into the bezel and smooth bottom
  corners. Both radii animate.
- `MediaController`: track changes come from the distributed notifications that Music and
  Spotify post, which need no permission. Artwork, the playback position and the controls use
  AppleScript, and only while the player is already open.
- `BatteryMonitor`: IOKit power source notifications.

### Now Playing on macOS 15.4 and later

Apple blocks third-party apps from the system-wide Now Playing API since macOS 15.4. The app
bundles [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD 3-Clause,
vendored in `ThirdParty/`), which reads it through the system Perl. If a future macOS breaks
that, the island falls back to Music and Spotify only.

## Credits and inspiration

These open source notch apps showed what is possible:
[boring.notch](https://github.com/TheBoredTeam/boring.notch),
[NotchDrop](https://github.com/Lakr233/NotchDrop) and
[Atoll](https://github.com/Ebullioscopic/Atoll).
CrowSight Island is an independent implementation and contains none of their code.

"Dynamic Island" is a trademark of Apple Inc. This project is not affiliated with or endorsed by Apple.

## License

[MIT](LICENSE)
