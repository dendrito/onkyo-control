# Alexa and Google Assistant

Works through the **ESP32 bridge** and [Sinric Pro](https://sinric.pro), a service made for
connecting ESP32 devices to Alexa and Google Home. The free plan covers 3 devices; we use 1.

## Setup (10 minutes)

1. Create a free account at <https://sinric.pro>.
2. **Devices → Add device**: name `Receiver` (this is what you'll say), type **Speaker**. Save.
   Copy its **Device ID**.
3. **Credentials**: copy the **App Key** and **App Secret**.
4. Open `http://onkyo-bridge.local/setup`, paste the three values, set a voice volume limit,
   and Save. The bridge restarts; the status line shows "Alexa/Google: connected".
5. **Alexa app** → Skills → enable **Sinric Pro** and sign in → "Discover devices".
   **Google Home app** → + → Set up device → Works with Google → **Sinric Pro** → sign in.

## What you can say

| Alexa | Google |
|---|---|
| "Alexa, turn on the receiver" | "Hey Google, turn on the receiver" |
| "Alexa, set the receiver volume to 30" | "Hey Google, set receiver volume to 30" |
| "Alexa, turn the receiver up / down" | "Hey Google, turn up the receiver" |
| "Alexa, mute the receiver" | "Hey Google, mute the receiver" |
| "Alexa, change the input to TV on the receiver" | "Hey Google, switch receiver to TV" |
| "Alexa, pause the receiver" (NET/USB) | "Hey Google, pause on the receiver" |

Input names understood: TV, CD, Blu-ray/DVD, Cable/Satellite, Game, Aux, PC, Phono,
Tuner/FM/Radio, AM, Network, USB, and **Spotify/Music** (the input set as the Spotify input).
Alexa only offers its own list of input names, so for Spotify use one of those (e.g. "Aux" if
the DAC is on AUX), or create an Alexa Routine: "Alexa, Spotify" → set Receiver input to Aux.

Changes made with the physical remote or the app are reported back, so the Alexa and Google
Home apps show the real power state and volume.
