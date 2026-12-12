# Case for the ESP32 bridge + Spotify player

## v2 "Bota Som" (Hi-Fi Link design, recommended)

![v2](preview_v2.png)

A tiny vintage hi-fi component: soft rounded body, fluted amp-style front, honeycomb grille,
volume-scale ticks and a knurled knob on the lid (decorative; it can spin freely).
Files: `body_v2.stl`, `lid_v2.stl`, `knob_v2.stl`, source `onkyo_box_v2.scad`.
Suggested colours: matte black body and lid, gold/brass PLA or PETG for the knob.
Print the lid top-face down; the knob upright. About 90 g of filament in total.

Back panel ("both" audio build, ~15.1 × 8.1 × 4.6 cm): 2 USB openings, the DAC's 3.5 mm jack, 2 holes for panel-mount
RCA sockets (analog L/R) and a window for the S/PDIF module's coax + optical jacks. Set
`out_rca = false` for the simple 3.5 mm-only build. Measure the transmitter module before printing
and adjust `tx_*`.

![back](preview_v2_back.png)

## v1 (plain)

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
