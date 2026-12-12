// "Bota Som" case v2 (Hi-Fi Link design) — a tiny retro hi-fi component for the ESP32 bridge,
// the Spotify ESP32 and the PCM5102A DAC.
//
// Look: soft rounded slab, fluted front fascia like a vintage amplifier,
// a big knurled decorative knob on the honeycomb lid, a light window for the
// board LED, a two-tone printable accent ring, and little feet.
// Inside it's the same proven layout as v1 (pedestals, rear cable exits).
//
//   openscad -D 'part="body"'  -o body_v2.stl  onkyo_box_v2.scad
//   openscad -D 'part="lid"'   -o lid_v2.stl   onkyo_box_v2.scad
//   openscad -D 'part="knob"'  -o knob_v2.stl  onkyo_box_v2.scad
//
// Back panel (left to right, seen from behind is mirrored): USB (Spotify ESP32),
// USB (bridge), RCA L, RCA R (analog, also feeds Zone 2), digital window
// (coax + optical from the transmitter module).

part = "preview";   // body | lid | knob | preview

// ---- Inside (same as v1) ----
inner_w = 146; inner_d = 76; inner_h = 40;
wall = 2.6; floor_t = 2.2; lid_t = 3; fit = 0.25;
esp_w = 28.5; esp_l = 58; esp_x = [4, 40];
// The bridge slot (2nd board) also fits an ESP32-S3-DevKitC-1 (~69 x 26 mm) for a
// later voice-assistant upgrade: its pedestal is longer and has no front stop.
bridge_l = 70;
mic = [14.5, 14.5];    // INMP441 module pocket under the lid's grille
dac_w = 19; dac_l = 32; dac_x = 72;  // 3.5 mm jack centre at x = 81.5
pedestal_h = 20; pcb_t = 1.6;
usb_w = 14; usb_h = 9; usb_z = pedestal_h + pcb_t + 1.6;
jack_d = 10; jack_z = pedestal_h + pcb_t + 3;

// ---- Audio outputs ("both" build) ----
// Analog: 2 panel-mount RCA sockets (L/R) wired to the DAC's L/G/R pads.
rca_hole = 8.2;        // Typical panel RCA thread; measure yours
rca_z = 22;            // Height of the RCA centres above the floor
rca_x = [99, 111];     // Centres (inside X), white/red
// Digital: I2S->S/PDIF transmitter module with its own coax + optical
// connectors on one edge, poking through a window in the back wall.
tx_x = 116; tx_w = 30; tx_l = 45;      // Module footprint (measure yours)
tx_window = [29, 15];                  // Opening for its coax + optical jacks
out_jack = true;                       // DAC's own 3.5 mm jack through the back
out_rca = true;                        // 2 panel RCA sockets wired to the DAC pads

// ---- Style ----
r_corner = 9;          // Big soft corners
fascia_depth = 1.6;    // Depth of the front flutes
led_window = [8, 3];   // Slot to see the bridge's LED (fill with clear tape)
label = "BOTA SOM";

$fn = 64;
ow = inner_w + 2 * wall;
od = inner_d + 2 * wall;
oh = inner_h + floor_t;

module slab(w, d, h, r) {
  hull() for (x = [r, w - r], y = [r, d - r]) translate([x, y, 0]) cylinder(r = r, h = h);
}

// Slab with a soft 2mm round-over on the top edge
module soft_slab(w, d, h, r, top_r = 2) {
  hull() {
    slab(w, d, h - top_r, r);
    for (x = [r, w - r], y = [r, d - r])
      translate([x, y, h - top_r]) rotate_extrude() translate([r - top_r, 0]) circle(r = top_r);
  }
}

module body() {
  difference() {
    soft_slab(ow, od, oh, r_corner, 1.2);
    // Cavity
    translate([wall, wall, floor_t]) slab(inner_w, inner_d, inner_h + 5, r_corner - wall);
    // Fluted fascia: vertical grooves across the front, like a vintage amp
    for (x = [r_corner + 4 : 3.2 : ow - r_corner - 4])
      translate([x, -0.01, floor_t + 6]) hull() {
        translate([0, 0, 0]) rotate([-90, 0, 0]) cylinder(d = 1.6, h = fascia_depth, $fn = 16);
        translate([0, 0, oh - floor_t - 14]) rotate([-90, 0, 0]) cylinder(d = 1.6, h = fascia_depth, $fn = 16);
      }
    // Recessed label band below the flutes
    translate([ow / 2, 0.5, floor_t + 2.6]) rotate([90, 0, 0])
      linear_extrude(1) text(label, size = 4.2, halign = "center", valign = "center",
                             font = "Liberation Sans:style=Bold", spacing = 1.3);
    // LED window, top-left of the fascia
    translate([r_corner + 2, -1, oh - 6]) cube([led_window[0], wall + 2, led_window[1]]);
    // USB openings
    for (x = esp_x)
      translate([wall + x + esp_w / 2, od - wall - 1, floor_t + usb_z]) rotate([-90, 0, 0])
        hull() for (dx = [-(usb_w - usb_h) / 2, (usb_w - usb_h) / 2]) translate([dx, 0, 0]) cylinder(d = usb_h, h = wall + 2);
    // Audio: 3.5 mm jack (simple build) or 2 analog RCA sockets ("both" build)
    if (out_jack)
      translate([wall + dac_x + dac_w / 2, od - wall - 1, floor_t + jack_z]) rotate([-90, 0, 0]) cylinder(d = jack_d, h = wall + 2);
    if (out_rca)
      for (x = rca_x) translate([wall + x, od - wall - 1, floor_t + rca_z]) rotate([-90, 0, 0]) cylinder(d = rca_hole, h = wall + 2);
    // Digital transmitter window
    translate([wall + tx_x + (tx_w - tx_window[0]) / 2, od - wall - 1, floor_t + pedestal_h - 1])
      cube([tx_window[0], wall + 2, tx_window[1]]);
    // Side vents: a stack of rounded pills
    for (z = [floor_t + 10 : 5 : oh - 10], side = [0, 1])
      translate([side ? ow - wall - 1 : -1, od / 2, z]) rotate([0, 90, 0])
        hull() for (dy = [-14, 14]) translate([0, dy, 0]) cylinder(d = 2.4, h = wall + 2, $fn = 16);
    // Feet recesses (for 8mm rubber bumpers) — optional
    for (x = [r_corner, ow - r_corner], y = [r_corner, od - r_corner]) translate([x, y, -0.01]) cylinder(d = 8.4, h = 0.8);
  }
  // Pedestals and back-stops (as v1)
  // Spotify board: pedestal + front stop
  let (x = esp_x[0]) {
    translate([wall + x + esp_w / 2 - 6, wall + inner_d - esp_l + 8, floor_t - 0.01]) cube([12, esp_l - 16, pedestal_h]);
    translate([wall + x + esp_w / 2 - 6, wall + inner_d - esp_l - 2, floor_t - 0.01]) cube([12, 2, pedestal_h + 3]);
  }
  // Bridge board: long pedestal fits WROOM (58 mm) or ESP32-S3 (69 mm)
  let (x = esp_x[1])
    translate([wall + x + esp_w / 2 - 6, wall + inner_d - esp_l + 8, floor_t - 0.01]) cube([12, esp_l - 16, pedestal_h]);
  // DAC sits further forward when wired to panel RCAs (its jack isn't used)
  translate([wall + dac_x + dac_w / 2 - 4, wall + inner_d - dac_l + (out_jack ? 0 : -10) + 6, floor_t - 0.01]) cube([8, dac_l - 12, pedestal_h]);
  // Transmitter module pedestal (connectors at the back wall)
  translate([wall + tx_x + tx_w / 2 - 6, wall + inner_d - tx_l + 6, floor_t - 0.01]) cube([12, tx_l - 12, pedestal_h]);
}

knob_x = ow * 0.72;
knob_y = od * 0.5;

module hex_grille(area_w, area_d, cell = 6, rib = 1.4) {
  step_x = cell * 1.5 + rib * 0.866;
  step_y = (cell + rib) * 0.866 * 2;
  for (i = [0 : ceil(area_w / step_x)], j = [0 : ceil(area_d / step_y)])
    translate([i * step_x, j * step_y + (i % 2) * step_y / 2, 0]) cylinder(d = cell * 1.15, h = 10, $fn = 6);
}

module lid() {
  difference() {
    union() {
      slab(ow, od, lid_t, r_corner);
      // Friction lip
      translate([wall + fit, wall + fit, lid_t - 0.01]) difference() {
        slab(inner_w - 2 * fit, inner_d - 2 * fit, 4, r_corner - wall);
        translate([1.6, 1.6, -1]) slab(inner_w - 2 * fit - 3.2, inner_d - 2 * fit - 3.2, 6, r_corner - wall - 1.6);
      }
    }
    // Honeycomb speaker-style grille on the left 55 %
    intersection() {
      translate([r_corner, r_corner, -1]) slab(ow * 0.52, od - 2 * r_corner, lid_t + 2, 4);
      translate([r_corner - 3, r_corner - 3, -1]) hex_grille(ow * 0.55, od, 4.2, 1.3);
    }
    // Shallow accent ring around the knob (print in a 2nd colour or leave as a groove)
    translate([knob_x, knob_y, -0.01]) difference() {
      cylinder(d = 40, h = 0.8);
      translate([0, 0, -1]) cylinder(d = 36, h = 3);
    }
    // Tick marks around the knob, like a volume scale (on the top face = z 0 side
    // when printed; the lid prints top-down)
    for (a = [-135 : 27 : 135]) translate([knob_x, knob_y, -0.01]) rotate([0, 0, a + 90])
      translate([23, -0.6, 0]) cube([4, 1.2, 0.6]);
    // Peg hole for the knob
    translate([knob_x, knob_y, -1]) cylinder(d = 6.3, h = lid_t + 2);
  }
}

// Mic pocket: a little frame on the inside of the lid, under the grille.
// The INMP441 sits in it with its sound hole facing the grille; a dab of hot glue holds it.
module mic_pocket() {
  cx = r_corner + ow * 0.26; cy = od / 2;
  translate([cx - mic[0] / 2 - 1.2, cy - mic[1] / 2 - 1.2, lid_t - 0.01]) difference() {
    cube([mic[0] + 2.4, mic[1] + 2.4, 3]);
    translate([1.2, 1.2, -1]) cube([mic[0], mic[1], 5]);
    translate([-1, mic[1] / 2 - 2, 1]) cube([3, 6.4, 5]);  // wire exit
  }
}

module knob() {
  // Knurled knob with a pointer dimple and a peg that snaps into the lid
  difference() {
    union() {
      cylinder(d = 32, h = 12, $fn = 96);
      translate([0, 0, 12]) cylinder(d1 = 32, d2 = 28, h = 2, $fn = 96);
    }
    // Knurling
    for (a = [0 : 6 : 359]) rotate([0, 0, a]) translate([16.3, 0, -1]) cylinder(d = 1.6, h = 12.5, $fn = 12);
    // Concave top
    translate([0, 0, 14 + 40]) sphere(r = 41, $fn = 96);
    // Pointer line
    translate([-0.8, 6, 12]) cube([1.6, 9, 3]);
  }
  // Peg (goes through the lid; a dab of glue holds it, or leave it free to spin)
  translate([0, 0, -lid_t - 1]) cylinder(d = 6, h = lid_t + 1.01);
}

if (part == "body") body();
else if (part == "lid") { lid(); mic_pocket(); }
else if (part == "knob") knob();
else {
  color("#1d1f24") body();
  // Lid shown in place (flipped right side up)
  color("#2a2d34") translate([0, od, oh + lid_t + 0.2]) mirror([0, 1, 0]) mirror([0, 0, 1]) { lid(); mic_pocket(); }
  color("#c9a227") translate([knob_x, od - knob_y, oh + lid_t + 0.2]) knob();
}
