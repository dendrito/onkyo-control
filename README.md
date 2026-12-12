# Onkyo Control

Remote control for the **Onkyo TX-NR709** receiver (and most 2010–2013 Onkyo/Integra
network receivers) on **Android, iOS, macOS and the web**, plus an ESP32 add-on that
brings back **Spotify** (Spotify Connect + AirPlay) with automatic input switching.

## What's here

| Folder | What it is |
|---|---|
| `app/` | Flutter app (Android, iOS, macOS, web) |
| `packages/eiscp/` | Onkyo eISCP protocol library in pure Dart (framing, commands, state, discovery) |
| `bridge/` | Computer bridge: lets the webapp reach the receiver; serves the webapp; HTTP API |
| `firmware/esp32-bridge/` | Same bridge as firmware for a ~R$40 ESP32, plus the Spotify auto-switch trigger |
| `docs/` | Setup guides |

## Features

- Finds the receiver automatically on your network (or enter its IP)
- Power, volume (slider and +/−), mute, with a configurable **volume limit**
- All inputs, listening modes (full list plus Movie / Music / Game)
- **Zone 2**: power, volume, mute, input
- **Tuner**: FM/AM, tune up/down, direct frequency, presets 1–40
- **Spotify panel** (Android, iOS, macOS): what's playing with cover art, play/pause/skip, and
  "Play on Sala" which moves playback to the ESP32 player and switches the receiver input.
  Uses your own Spotify developer app: add `onkyocontrol://spotify-auth` to its Redirect URIs in
  the [Spotify dashboard](https://developer.spotify.com/dashboard). Client ID defaults to the
  Quando app's; override with `--dart-define=SPOTIFY_CLIENT_ID=...`.
- **Media**: now playing (title/artist/album) and play/pause/next for NET and USB
- **Spotify button**: one tap powers on and switches to the ESP32 Spotify player's input
- Live status: changes made with the physical remote show up instantly
- Light/dark mode, works on phones, tablets and desktop

## Voice control

- **Siri / Shortcuts (iPhone, iPad, Mac):** built into the app, no setup. Say e.g.
  "Turn on the receiver with Onkyo Control", "Switch to Spotify with Onkyo Control",
  "Set the volume with Onkyo Control", "Turn it down with Onkyo Control". All actions also
  appear in the Shortcuts app for automations. Requires iOS 16 / macOS 13.
- **Alexa and Google Assistant:** through the ESP32 bridge and a free
  [Sinric Pro](https://sinric.pro) account — see [docs/voice-assistants.md](docs/voice-assistants.md).

## Receiver setup

On the TX-NR709: **Setup → Hardware Setup → Network** — make sure it has an IP address, and
turn **Network Standby = On** so it can be powered on from the app.

## How the pieces connect

```
 Phone / Mac app ── TCP 60128 (eISCP) ───────────────────────────┐
                                                                 ▼
 Browser ── WebSocket ──► Bridge (ESP32 or computer) ── TCP ──► TX-NR709 ◄── audio ── Spotify ESP32
                                    ▲                                                     │
                                    └──────────── "playing" wire (auto power-on + input) ─┘
```

Browsers can't open raw TCP connections, so the **web version needs a bridge**. The native
apps talk to the receiver directly and don't need one.

## Getting the apps

Every push builds everything in GitHub Actions (**Actions → latest run → Artifacts**); tagging
`v1.0.0` publishes a Release with all files.

- **Android**: install `onkyo-control.apk` (allow "install unknown apps").
- **macOS**: unzip `onkyo-control-macos.zip`, move to Applications, right-click → Open the first time.
- **iOS**: needs signing with your Apple ID (free account works, re-sign every 7 days):
  ```sh
  cd app && flutter pub get && open ios/Runner.xcworkspace
  ```
  In Xcode select **Runner → Signing & Capabilities → Team = your Apple ID**, plug in the
  iPhone, press ▶. Automatic discovery on iOS needs an Apple multicast entitlement, so on iOS
  type the receiver's IP in Settings (shown on the receiver's Network setup screen).
- **Web**: served by the bridge — open `http://onkyo-bridge.local` (ESP32) or
  `http://<computer>:8080` (computer bridge).

## Building yourself

Requires Flutter 3.50+.

```sh
cd app && flutter run -d macos        # or: -d chrome, an Android/iOS device
```

### Computer bridge

```sh
tools/build_web_for_bridge.sh
cd bridge && dart run bin/bridge.dart            # auto-discovers the receiver
dart run bin/bridge.dart --receiver 192.168.1.50 --port 8080
```

HTTP API (for Shortcuts, Home Assistant, etc.):
`GET /api/cmd/PWR01` (power on), `/api/cmd/MVL28` (volume 40), `/api/cmd/SLI10` (BD/DVD), `GET /api/discover`.

### ESP32 bridge

See [docs/esp32-bridge.md](docs/esp32-bridge.md).

### Spotify

See [docs/spotify-esp32.md](docs/spotify-esp32.md).

## Tests

```sh
(cd packages/eiscp && dart test) && (cd bridge && dart test) && (cd app && flutter test)
```

The tests include a fake receiver that speaks real eISCP over TCP.
