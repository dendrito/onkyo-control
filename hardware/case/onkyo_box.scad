// Onkyo Control — case for 2× ESP32 dev boards + PCM5102A DAC.
// All cables leave through the back wall. Boards sit on pedestals and are
// held with double-sided foam tape, so jumper wires on the downward pins
// have room underneath. Measure your boards and adjust the parameters.
//
// Render: openscad -D 'part="body"' -o body.stl onkyo_box.scad
//         openscad -D 'part="lid"'  -o lid.stl  onkyo_box.scad

part = "both";          // "body", "lid" or "both" (preview)

// ---- Inside dimensions (mm) ----
inner_w = 100;          // X
inner_d = 72;           // Y (back wall at Y = inner_d)
inner_h = 40;           // Z
wall    = 2.4;
floor_t = 2.0;
lid_t   = 2.0;
fit     = 0.25;         // Lid clearance per side

// ---- Boards ----
esp_w = 28.5;           // ESP32 dev board width (X)
esp_l = 58;             // ESP32 dev board length (Y), USB at the back end
esp_x = [4, 40];        // Left edge of each ESP32 board
dac_w = 19;             // PCM5102A width (X)
dac_l = 32;             // PCM5102A length (Y), jack at the back end
dac_x = 76;
pedestal_h = 20;        // Height of the board tops' underside above the floor
pcb_t = 1.6;

// ---- Openings in the back wall ----
usb_w = 14;  usb_h = 9;           // Fits USB-C and micro-USB plugs
usb_z = pedestal_h + pcb_t + 1.6; // Port centre height above the floor
jack_d = 10;                      // 3.5mm plug barrel + clearance
jack_z = pedestal_h + pcb_t + 3;

$fn = 48;

module rounded_box(w, d, h, r = 3) {
  hull() for (x = [r, w - r], y = [r, d - r]) translate([x, y, 0]) cylinder(r = r, h = h);
}

module body() {
  ow = inner_w + 2 * wall;
  od = inner_d + 2 * wall;
  oh = inner_h + floor_t;
  difference() {
    rounded_box(ow, od, oh);
    translate([wall, wall, floor_t]) rounded_box(inner_w, inner_d, inner_h + 1, 1.5);
    // USB cable openings (one per ESP32)
    for (x = esp_x)
      translate([wall + x + esp_w / 2, od - wall - 1, floor_t + usb_z])
        rotate([-90, 0, 0]) hull() for (dx = [-(usb_w - usb_h) / 2, (usb_w - usb_h) / 2])
          translate([dx, 0, 0]) cylinder(d = usb_h, h = wall + 2);
    // Audio jack opening
    translate([wall + dac_x + dac_w / 2, od - wall - 1, floor_t + jack_z])
      rotate([-90, 0, 0]) cylinder(d = jack_d, h = wall + 2);
    // Side vents
    for (z = [floor_t + 8 : 6 : oh - 10], side = [0, 1])
      translate([side ? ow - wall - 1 : -1, od / 2 - 20, z]) cube([wall + 2, 40, 2.5]);
    // Engraved label on the front
    translate([ow / 2, 0.6, oh / 2]) rotate([90, 0, 0])
      linear_extrude(1) text("ONKYO BRIDGE", size = 6, halign = "center", valign = "center",
                             font = "Liberation Sans:style=Bold");
  }
  // Pedestals: narrow so the pin rows on both edges hang free
  module pedestal(x, w, y, l) translate([wall + x, wall + y, floor_t - 0.01]) cube([w, l, pedestal_h]);
  for (x = esp_x) pedestal(x + esp_w / 2 - 6, 12, inner_d - esp_l + 8, esp_l - 16);
  pedestal(dac_x + dac_w / 2 - 4, 8, inner_d - dac_l + 6, dac_l - 12);
  // Back stops so plugging in a cable doesn't push the boards
  for (x = esp_x) translate([wall + x + esp_w / 2 - 6, wall + inner_d - esp_l - 2, floor_t])
    cube([12, 2, pedestal_h + 3]);
}

module lid() {
  ow = inner_w + 2 * wall;
  od = inner_d + 2 * wall;
  difference() {
    union() {
      rounded_box(ow, od, lid_t);
      // Friction-fit lip that drops inside the walls
      translate([wall + fit, wall + fit, lid_t - 0.01]) difference() {
        rounded_box(inner_w - 2 * fit, inner_d - 2 * fit, 4, 1.5);
        translate([1.6, 1.6, -1]) rounded_box(inner_w - 2 * fit - 3.2, inner_d - 2 * fit - 3.2, 6, 1);
      }
    }
    // Vent slots
    for (i = [0 : 7]) translate([ow / 2 - 35 + i * 10, od / 2 - 15, -1]) cube([3, 30, lid_t + 2]);
  }
}

if (part == "body") body();
else if (part == "lid") lid();
else {
  body();
  translate([0, inner_d + 2 * wall + 10, 0]) lid();
}
