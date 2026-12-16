# CrowSight-Dynamic-Island-Mac
Native macOS Dynamic Island for the MacBook notch. Swift 5.10 package mode / SwiftUI + AppKit, macOS 14+.
Target users: general consumers. Free, open source (MIT). No database: settings in UserDefaults.
Build: `swift build`; release app + DMG: `scripts/build-app.sh <version>` -> dist/.
Media: vendored ThirdParty/mediaremote-adapter (BSD-3) run via /usr/bin/perl for any app; fallback Music/Spotify notifications + AppleScript.
Don't copy code from boring.notch/Atoll (GPL-3); this project is MIT.

# AI strategy
Use Haiku for simple tasks; Sonnet for main dev; Opus for complex arch or if Sonnet fails 2x.
Keep context low: Grep before Read, targeted reads only.

# Rules
Concise responses. No overengineering. No unrequested extras.
