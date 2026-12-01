# spellthings for iOS

A native iPhone and iPad app that wraps the web app in this repo. It bundles
`../index.html` and `../speech-worker.js` directly, so any change to the web app
is picked up the next time you build. No copying needed.

## Run it

1. Open `ios/Spellthings.xcodeproj` in Xcode (15 or later).
2. Select the **Spellthings** target, go to **Signing & Capabilities**, and pick your Team.
   If Xcode complains about the bundle ID, change `site.danwalker.spellthings` to something unique.
3. Choose a simulator or your connected iPhone, then press **Run** (⌘R).

## How it works

- The app shows the web app's own header rather than an iOS navigation bar, with a few native touches:
  - The status bar text turns light or dark to match whatever is under it.
  - Swiping in from the left edge presses the screen's own Back, Close or Cancel button, with a round arrow and a haptic tap.
  - Taps, right answers and misses give haptic feedback alongside the sound effects.

- The files are served from a private `spellthings://app/` address rather than `file://`,
  so progress saved in localStorage persists and the speech engine can load.
- It works offline. The Google Fonts load when online, with system fonts as a fallback.
- Sound plays even when the silent switch is on.
- The Paper Test answer sheet opens the share sheet, where you can Print or Save to Files.
- Links to other sites open in Safari.
- Classes and list scanning stay hidden, just like on the website.
- In Debug builds, you can inspect the page from Safari's **Develop** menu.
