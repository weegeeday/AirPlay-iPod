# AirPlay-iPod

Turn a jailbroken **iPod Touch 1st Gen (`armv6`, iOS 3.1.3)** into an always-on **AirPlay 1 (`_raop._tcp`)** receiver for a 30-pin speaker dock, complete with a native UIKit companion app (`iPodDock.app`) showing album art, track info, and playback controls.

## Features

- **Always-on AirPlay 1 daemon (`shairport-sync`)**:
  - Cross-compiled for `armv6` / iOS 3.1.3 (`--with-os=darwin --with-dns_sd --with-ssl=mbedtls --with-coreaudio --with-metadata --with-hammerton`).
  - Custom iOS `RemoteIO` + `AudioSession` (`kAudioSessionCategory_MediaPlayback`) backend in `patches/shairport-sync-ios313.patch`.
  - Tuned for 412 MHz ARMv6 + 802.11g Wi-Fi (`interpolation = "basic"`, `drift_tolerance_in_seconds = 0.015`, 1024-frame hardware I/O buffer).
  - Hybrid hardware + boost volume mapping:
    - **0%–80%** on iPhone/Mac drives the real iPod/dock speaker volume via `AVSystemController` (`Celestial.framework`) with unity `1.0x` audio gain.
    - **80%–100%** holds speaker volume at `100%` and applies software boost up to `+6 dB`.
  - Managed by `launchd` (`/Library/LaunchDaemons/com.ipodairplay.shairport.plist`).
- **Companion UI App (`iPodDock.app`)**:
  - Native iOS 3.1.3 `UIKit` app (`app/`) reading live metadata & cover art from `/tmp/shairport-sync-metadata`.
  - Hero `252×252` album art, centered title/artist/album, and DACP transport controls (`|<`, `Play/Pause`, `>|`) via `dns_sd` (`_dacp._tcp`).
  - Automatic screen power management: wakes/brightens on playback, auto-dims after 15 seconds (tap anywhere to brighten), and re-enables auto-lock when AirPlay disconnects.
  - Interactive 320×480 HTML UI preview in `ui-preview/index.html`.

## Repository Layout

- `app/` — Objective-C source and `Info.plist` for `iPodDock.app`
- `config/` — `shairport-sync.conf` and `com.ipodairplay.shairport.plist`
- `patches/` — `shairport-sync-ios313.patch` (iOS 3.1.3 `RemoteIO` + `AVSystemController` backend)
- `scripts/` — WSL cross-compilation scripts (`build_deps.sh`, `build_shairport.sh`, `build_app.sh`, `ios_compat.h`)
- `ui-preview/` — 320×480 HTML mockup used to iterate on the UI

## Building (WSL Ubuntu + `cctools-port` ARMv6 Toolchain)

1. Build dependencies (`mbedtls`, `popt`, `libconfig`):
   ```bash
   bash scripts/build_deps.sh
   ```
2. Build `shairport-sync` for `armv6`:
   ```bash
   bash scripts/build_shairport.sh
   ```
3. Build `iPodDock.app`:
   ```bash
   bash scripts/build_app.sh
   ```

## Deploying to iPod (SSH)

- Copy `build/shairport-sync` -> `/usr/local/bin/shairport-sync`
- Copy `config/shairport-sync.conf` -> `/usr/local/etc/shairport-sync.conf`
- Copy `config/com.ipodairplay.shairport.plist` -> `/Library/LaunchDaemons/com.ipodairplay.shairport.plist` and load via `launchctl load /Library/LaunchDaemons/com.ipodairplay.shairport.plist`
- Copy `build/iPodDock.app` -> `/Applications/iPodDock.app` and run `su mobile -c uicache`
