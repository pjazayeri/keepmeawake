# KeepMeAwake ☕️

A tiny, free macOS **menu-bar app** that keeps your Mac awake for a set duration —
15 minutes to 8 hours, or until you turn it off — then quietly restores normal
sleep behavior. Built with AppKit + IOKit, no dependencies.

**Download page:** https://keepmeawake-kappa.vercel.app

## Features

- Pick a duration from the menu bar: 15 min, 30 min, 1–4 h, 8 h, or "until turned off"
- Live countdown shown right in the menu bar
- Auto-restores sleep when the timer ends
- No accounts, no network, no tracking — uses Apple's IOKit power assertions
  (the same mechanism behind the built-in `caffeinate` tool)
- Menu-bar only (no Dock icon)

## Project layout

```
.
├── Sources/main.swift   # the app (AppKit + IOKit)
├── Info.plist           # bundle config (LSUIElement = menu-bar only)
├── AppIcon.icns         # app icon
├── build.sh             # compiles → KeepMeAwake.app
└── site/                # static download/landing page (deployed to Vercel)
    ├── index.html
    ├── icon.png
    ├── KeepMeAwake.zip  # packaged app served for download
    └── vercel.json
```

## Building from source

Requires the Xcode Command Line Tools (`xcode-select --install`).

```sh
./build.sh                          # produces KeepMeAwake.app
open KeepMeAwake.app                # run it
cp -r KeepMeAwake.app /Applications # install
```

## Packaging for distribution

```sh
ditto -c -k --sequesterRsrc --keepParent KeepMeAwake.app site/KeepMeAwake.zip
```

## Deploying the download page

```sh
cd site && vercel deploy --prod
```

## Note on Gatekeeper

The app is ad-hoc signed (not notarized through Apple's paid Developer Program),
so first launch requires **right-click → Open**. If macOS still blocks it:

```sh
xattr -dr com.apple.quarantine /Applications/KeepMeAwake.app
```

## License

MIT
