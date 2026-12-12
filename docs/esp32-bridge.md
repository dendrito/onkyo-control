# ESP32 bridge

A second ESP32 (any dev board with 4 MB flash; a cheap WROOM is fine) that:

- serves the **webapp** at `http://onkyo-bridge.local` to any browser on your Wi-Fi,
- relays the app's commands to the receiver over eISCP,
- offers an HTTP API (`/api/cmd/PWR01` etc.) for Shortcuts / Home Assistant,
- powers on the receiver and switches input when the Spotify ESP32 starts playing.

The webapp's rendering engine is loaded from Google's CDN, so browsers need internet access
(the native apps don't use the bridge at all).

## Flash it (no tools to install)

1. Download `onkyo-bridge-esp32.bin` from the latest GitHub Actions run (Artifacts) or Release.
2. Open <https://espressif.github.io/esptool-js/> in Chrome or Edge, click **Connect**, pick the
   ESP32's USB port.
3. Flash address **0x0**, choose the `.bin`, click **Program**. Then press the board's EN/RST button.

## First start

1. It opens a Wi-Fi network called **Onkyo-Bridge**. Join it with your phone; a setup page
   appears (if not, open `http://192.168.4.1`). Pick your home Wi-Fi.
2. Open `http://onkyo-bridge.local/setup` (on Android use the IP shown in your router, as
   `.local` names don't always work there). Click **Find receivers**, choose the TX-NR709, save.
3. Open `http://onkyo-bridge.local` — that's the remote. Add it to your home screen.

## Spotify trigger wiring

| Spotify ESP32 | Bridge ESP32 |
|---|---|
| GPIO 21 (`set_GPIO` = `21=amp`) | GPIO 27 (configurable on /setup) |
| GND | GND |

## Building from source

```sh
tools/build_web_for_esp32.sh                # gzips the webapp into firmware/esp32-bridge/data
cd firmware/esp32-bridge
pio run -t upload && pio run -t uploadfs    # needs PlatformIO
```
