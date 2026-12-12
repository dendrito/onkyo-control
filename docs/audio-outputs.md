# Spotify player: analog + digital outputs ("both" build)

Plays Spotify into the receiver's **digital input** (best quality in the main room) and its
**analog RCA input** at the same time, so Zone 2 (analog-only on the TX-NR709) gets it too.
The same outputs work with almost any amplifier, receiver, soundbar or TV.

```
                ┌──────────── BCK 26 ─┬──────────► PCM5102A DAC ── L/G/R pads ─► panel RCA L/R ─► receiver analog in (Zone 2 ok)
 ESP32-WROVER ──┼──────────── WS  25 ─┤
 (squeezelite)  ├──────────── DO  22 ─┤
                └──────────── MCLK 0 ─┴──────────► I2S→S/PDIF module ── coax + optical ─► receiver digital in (main zone)
```

## Extra parts (on top of the standard Spotify parts)
| Part | Notes | Est. |
|---|---|---|
| I2S → S/PDIF transmitter module | WM8804- or CS8406-based, "I2S input, coaxial + optical output", 3.3 V logic | R$ 60–100 |
| 2× panel-mount RCA female sockets | red + white, 8 mm mounting hole | R$ 10 |
| Coax (RCA) or optical (Toslink) cable | | R$ 15–30 |

## Wiring
| ESP32 | PCM5102A | Transmitter module |
|---|---|---|
| GPIO 26 | BCK | BCK / BCLK |
| GPIO 25 | LCK | LRCK / WS |
| GPIO 22 | DIN | DATA / SDIN |
| GPIO 0 | — (SCK to GND) | MCLK (if the module has an MCLK pin) |
| 3V3 | VIN | 3.3 V (or 5 V pin if the module wants 5 V) |
| GND | GND | GND |

Keep the 4 audio wires short (under 10 cm) since they feed two boards.

DAC analog out → panel RCA: solder **L** to the white RCA centre, **R** to the red RCA centre,
**G** to both RCA outer rings.

## squeezelite-esp32 settings
- `dac_config`: `model=I2S,bck=26,ws=25,do=22,mck=0` (drop `,mck=0` if the module has no MCLK pin).
- Leave `spdif_config` empty (the module creates the S/PDIF signal).
- Sample rate: limit to 48 kHz (`-r 44100-48000`) — both chips are happy with that.

## Receiver (TX-NR709) setup
1. Plug coax **or** optical into a free digital input, and the RCA pair into a free analog input
   (e.g. **TV/CD** analog).
2. **Setup → Input/Output Assign → Digital Audio Input**: assign that coax/optical input to the
   same selector (TV/CD). The main zone then uses digital, while **Zone 2 automatically uses the
   analog pair** of that selector.
3. In Onkyo Control's settings, set **Spotify button** to TV/CD; on the ESP32 bridge's setup page,
   set the Spotify trigger input to TV/CD.

## Digital-only alternative (cheapest)
Skip the DAC and the module: set squeezelite's `spdif_config` to `bck=26,ws=25,do=22` and
**disable "stats"** (required on the original ESP32 with Spotify, otherwise audio stutters).
- Coax: GPIO 22 → 100 nF capacitor → 240 Ω → RCA centre; 110 Ω from RCA centre to GND; RCA ring to GND.
- Optical: Toslink transmitter module (3.3 V, GND, data ← GPIO 22).
