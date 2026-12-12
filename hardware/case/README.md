# Case for the ESP32 bridge + Spotify player

3D-printable box for **2 ESP32 dev boards + the PCM5102A DAC**. All cables (2× USB, 1× audio)
leave through the back. Outside: about **105 × 77 × 46 mm** with the lid.

![preview](preview.png)

## Files
- `body.stl`, `lid.stl` — ready to print
- `onkyo_box.scad` — parametric source (OpenSCAD). Measure your boards and adjust
  `esp_w`, `esp_l`, `dac_w`, `dac_l` and the port heights, then re-export.

## Print settings (for the print shop)
- Material: **PETG** (handles the warmth behind the receiver better than PLA); PLA is fine if
  it's not touching the receiver.
- 0.2 mm layers, 3 walls, 20 % infill, no supports needed (print body open side up, lid flat).
- Lid is a friction fit (0.25 mm clearance); a drop of hot glue or tape holds it if it's loose.

## Assembly
1. Put a strip of double-sided foam tape on each pedestal.
2. Plug the jumper wires onto the boards' pins first (they hang below the boards).
3. Slide each board back until its USB port lines up with its hole, then press down.
4. DAC goes on the right with the 3.5mm jack at its hole.
5. Route the Spotify-trigger wire (GPIO 21 → GPIO 27) and GND between the two ESP32s.

Never put this inside the receiver or on top of its vents.
