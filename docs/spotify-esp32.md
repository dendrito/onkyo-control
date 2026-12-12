# Spotify on the TX-NR709 with an ESP32

Spotify switched off its service for 2011 Onkyo receivers (TX-NR709 included) in July 2017,
on Spotify's servers, so no receiver firmware can bring it back. This adds a tiny
**Spotify Connect** player (it also does **AirPlay** and **Bluetooth**) that plugs into an
analog input. It needs **Spotify Premium**.

## Parts

| Part | Notes |
|---|---|
| ESP32 **WROVER** dev board | Must be WROVER / "with PSRAM", with USB port and pin headers (e.g. *ESP32-DevKitC-VE*). A bare "module" or plain *WROOM* won't work. |
| PCM5102A DAC module (purple, with 3.5mm jack) | |
| Female-female jumper wires | Usually included with the DAC |
| USB power adapter + cable | Keep it powered all the time |
| 3.5mm → 2×RCA cable | Into a free analog input, e.g. **TV/CD** or **AUX** |

Don't put it inside the receiver (mains voltage, heat, and the metal case blocks Wi-Fi).
Stick it to the back of the receiver or the shelf.

> Want digital (coax/optical) output too, or Spotify in Zone 2? See [audio-outputs.md](audio-outputs.md).

## 1. Wire the DAC

| PCM5102A pin | ESP32 pin |
|---|---|
| VIN (or VCC) | 3V3 |
| GND | GND |
| SCK | GND |
| BCK | GPIO 26 |
| DIN | GPIO 22 |
| LCK | GPIO 25 |

Purple boards have 4 solder pads on the back marked 1–4 with H/L. They must be:
**1 = L, 2 = L, 3 = H, 4 = L** (filter, de-emphasis, soft-mute off, I2S format). Most come
pre-bridged; if you get silence, this is the usual cause — put a small solder blob joining
the middle pad to the L or H side as listed.

## 2. Flash squeezelite-esp32

1. Plug the ESP32 into your Mac with a USB **data** cable.
2. Open the official web installer in **Chrome or Edge**: <https://sle118.github.io/squeezelite-esp32-installer>
3. Choose platform **I2S-4MFlash** (16-bit), click **Connect**, pick the USB serial port, flash.
   (If no port shows up, install the CP210x or CH340 USB driver for your board.)
4. After a minute or two it creates a Wi-Fi network named **squeezelite-xxxx**. Join it, pick
   your home Wi-Fi and enter the password.

## 3. Configure it

Open its web page (the address is shown at the end of the Wi-Fi setup, or try
`http://squeezelite.local`):

- **Hardware → DAC**: model **I2S**, BCK **26**, WS **25**, DO **22**.
- **Name**: e.g. `Sala` — this is what you'll see in Spotify.
- **Spotify (cspot)**: enabled. **AirPlay**: enabled if you want it.
- For the **auto-switch** (next section) set **GPIO** (`set_GPIO`) to `21=amp`.
- Save and reboot.

Open Spotify on your phone → speaker icon → pick `Sala`. The first time, it must be on the
same Wi-Fi as the phone; after that it stays registered.

## 4. Auto power-on and input switch (needs the ESP32 bridge)

With `21=amp` set, GPIO 21 on the Spotify board goes high while music plays.
Connect it to the bridge board (see [esp32-bridge.md](esp32-bridge.md)):

| Spotify ESP32 | Bridge ESP32 |
|---|---|
| GPIO 21 | GPIO 27 |
| GND | GND |

Then on the bridge's setup page (`http://onkyo-bridge.local/setup`) choose the input the DAC
is plugged into. Pressing play in Spotify now turns the receiver on and switches input. You
can also have it put the receiver in standby 10 minutes after the music stops.

Without the bridge, set **Spotify button** in the app's Settings to that input to get a
one-tap button instead.

Sources: [squeezelite-esp32 README](https://github.com/sle118/squeezelite-esp32),
[installer](https://sle118.github.io/squeezelite-esp32-installer).
