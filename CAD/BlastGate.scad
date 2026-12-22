// Ball-style blast gate: housing halves and ball
// Ported from the Fusion 360 designs BlastGate and BlastGateThreaded.
//
// All units are mm. The pipe axis is Z and the ball pivots about X.
// Each housing half is modelled as it prints: parting face on the bed,
// pipe pointing up. Clearances match the Fusion originals.

/* [Part] */
part = "assembly"; // [assembly, flared, straight, threaded, ball]
// In the assembly view, which half goes opposite the flared one
assembly_half = "straight"; // [straight, threaded]
// Cut the assembly open to show the ball
section_view = false;

/* [Main sizes] */
// Inside diameter of the pipe connection and bore
pipe_diam = 160;
// Pipe wall thickness
wall = 4;
// How much wider the flared pipe end is than pipe_diam
pipe_taper = 1.5;

/* [Threaded hose end] */
// Inside diameter of the hose connector
hose_id = 144;
// Length of the hose connector (15 mm is added for the transition)
hose_len = 30;
thread_pitch = 17;
thread_turns = 2;
// Diameter of the round bead the thread is built from
thread_bead = 3.5;
// Width of the sloped flank on each side of the bead
thread_flank = 2;
// Length of the ramp at each end of the thread
thread_ramp = 2.2;
// Clockwise like an ordinary screw. Turn off for the opposite spiral.
right_handed = true;

/* [Hardware] */
// Holes for M5 screws and heat-set inserts
m5_hole = 6.21;
// Holes through the pipe wall
pipe_hole = 4;
// Hole for the pivot hinge
pivot_hole = 20.5;
// Side of the square hinge pocket in the ball
hinge_square = 30;
hinge_depth = 3;

/* [Quality] */
$fn = 180; // [60:12:360]

/* [Hidden] */
e = 0.01;

// ---- Derived sizes ----
pipe_r     = pipe_diam / 2;
shell_ri   = pipe_diam * 0.75;        // spherical cavity
shell_ro   = shell_ri + 10;           // outside of the dome
ball_r     = shell_ri + 0.5;
ball_bore  = pipe_r + 1.5;
cavity_r   = shell_ri + 1;
ball_flat  = pipe_r + 6;              // half-width across the ball's flats
cavity_x   = ball_flat + 1;           // half-width of the cavity
flat_x     = cavity_x + 4;            // half-width of the housing
flange_y   = shell_ro;                // half-length of the flange
flange_t   = 10;
corner_r   = 5;
screw_x    = flat_x - 8;
screw_y    = flange_y - 8;

// Motor mounting pad on the +X side
pad_t = 5;
pad_y = 30;
pad_z = 50;
pad_hole_y = 25;
pad_hole_z = 45;

z0        = sqrt(pow(cavity_r, 2) - pow(ball_bore, 2)); // where cavity meets bore
pipe_end  = z0 + 45;                  // end of the plain and flared pipes
hose_end  = pipe_end + hose_len + 15;
hose_r    = hose_id / 2;

assert(m5_hole / 2 < 8, "m5_hole is too big for the flange corners");

// ---- Helpers ----

function arc(c, r, a0, a1, n = 24) =
    [for (i = [0:n]) let (a = a0 + (a1 - a0) * i / n) c + r * [cos(a), sin(a)]];

// Round vertex b of the path a-b-c, reducing r if the straights are too short
function round_vertex(a, b, c, r, room) =
    let (u = (a - b) / norm(a - b), v = (c - b) / norm(c - b),
         half = acos(max(-1, min(1, u * v))) / 2)
    half > 89.99 ? [b] :
    let (rr = min(r, room * tan(half)),
         t  = rr / tan(half),
         m  = b + (u + v) / norm(u + v) * rr / sin(half),
         p = b + u * t - m, q = b + v * t - m,
         a0 = atan2(p[1], p[0]),
         da = (atan2(q[1], q[0]) - a0 + 540) % 360 - 180)
    arc(m, rr, a0, a0 + da);

// Cone used to chamfer the parting face: w wide at the face, h deep
module edge_cone(w, h) {
    translate([0, 0, -1]) cylinder(h = 1, r = w, $fn = 32);
    cylinder(h = h, r1 = w, r2 = e / 10, $fn = 32);
}

module chamfer_loop(pts, w, h) {
    for (i = [0:len(pts) - 1])
        hull() {
            translate(pts[i]) edge_cone(w, h);
            translate(pts[(i + 1) % len(pts)]) edge_cone(w, h);
        }
}

// ---- Pipe profiles, as [radius, z] running up from the cavity ----
// off is 0 for the bore and wall for the outside

function straight_path(off) =
    [[pipe_r + off, pipe_end]];

function flared_path(off) =
    [[pipe_r + off, z0 + 15], [pipe_r + pipe_taper / 2 + off, pipe_end]];

function threaded_path(off) =
    let (a = [pipe_r + off, z0], b = [pipe_r + off, z0 + 20],
         c = [hose_r + off, pipe_end], d = [hose_r + off, hose_end])
    concat(round_vertex(a, b, c, 35, 6.5), round_vertex(b, c, d, 35, 12.5), [d]);

function pipe_path(kind, off) =
    kind == "threaded" ? threaded_path(off) :
    kind == "flared"   ? flared_path(off) : straight_path(off);

// Swap the last point for a 0.5 mm end chamfer (s = -1 outside, +1 bore)
function end_chamfer(p, s) =
    let (n = len(p) - 1, q = p[n])
    concat([for (i = [0:1:n - 1]) p[i]], [q - [0, 0.5], q + [s * 0.5, 0]]);

// ---- Housing ----

module pipe_outside(kind) {
    ro = pipe_r + wall;
    f  = 8;                                              // dome-to-pipe fillet
    c  = [ro + f, sqrt(pow(shell_ro + f, 2) - pow(ro + f, 2))];
    p  = concat(arc(c, f, 180 + atan2(c[1], c[0]), 180),
                end_chamfer(pipe_path(kind, wall), -1));
    rotate_extrude()
        polygon(concat([[0, p[0][1] - 20]], p, [[0, p[len(p) - 1][1]]]));
}

module pipe_bore(kind) {
    f = 5;                                               // rounded bore entry
    c = [pipe_r + f, z0 + sqrt(f * f - pow(f - 1.5, 2))];
    p = concat(arc(c, f, 180 + acos((f - 1.5) / f), 180),
               end_chamfer(pipe_path(kind, 0), 1));
    n = len(p) - 1;
    rotate_extrude()
        polygon(concat([[0, z0 - 10], [ball_bore, z0 - 10]], p,
                       [[p[n][0] + 1, p[n][1] + 1],
                        // carry on past the top of the dome, which is taller
                        // than the pipe on large sizes
                        [p[n][0] + 1, p[n][1] + shell_ro],
                        [0, p[n][1] + shell_ro]]));
}

// Dome or cavity: a sphere trimmed to flat sides
module flat_sphere(r, half_x) {
    intersection() {
        rotate_extrude() intersection() {
            circle(r);
            translate([0, -r]) square([r, 2 * r]);
        }
        cube([2 * half_x, 3 * r, 3 * r], center = true);
    }
}

module flange() {
    module plate(inset, h)
        linear_extrude(h) offset(corner_r - inset)
            square([2 * (flat_x - corner_r), 2 * (flange_y - corner_r)], center = true);
    hull() {
        plate(0, flange_t - 1);
        plate(1, flange_t);
    }
}

module motor_pad() {
    translate([flat_x - 1, 0, 0]) rotate([90, 0, 90]) linear_extrude(pad_t + 1)
        hull() {
            translate([-pad_y, 0]) square([2 * pad_y, 1]);
            for (s = [-1, 1])
                translate([s * (pad_y - 5), pad_z - 5]) circle(5, $fn = 64);
        }
}

// Outline of the parting face on the +Y side of the pivot
function parting_outline() =
    let (py = pivot_hole / 2, a = acos(cavity_x / cavity_r),
         cx = flat_x - corner_r, cy = flange_y - corner_r)
    concat([[-flat_x, py]],
           arc([-cx, cy], corner_r, 180, 90, 16),
           arc([cx, cy], corner_r, 90, 0, 16),
           [[flat_x, pad_y], [flat_x + pad_t, pad_y], [flat_x + pad_t, py], [cavity_x, py]],
           arc([0, 0], cavity_r, a, 180 - a, 60),
           [[-cavity_x, py]]);

module parting_chamfer(w, h) {
    chamfer_loop(parting_outline(), w, h);
    for (s = [-1, 1]) translate([s * screw_x, screw_y, 0]) {
        translate([0, 0, -1]) cylinder(h = 1, d = m5_hole + 2 * w);
        cylinder(h = h, d1 = m5_hole + 2 * w, d2 = m5_hole);
    }
}

// Three holes through the pipe wall, optionally peaked so they print cleanly
module pipe_holes(z, start, peaked) {
    r = pipe_hole / 2;
    for (a = [0, 120, 240])
        rotate([0, 0, start + a]) translate([pipe_r - 10, 0, z]) rotate([90, 0, 90])
            linear_extrude(wall + 20) {
                circle(r, $fn = 48);
                if (peaked) rotate(45) square(r);
            }
}

// Hose thread: a round bead sunk into the pipe wall, with sloped flanks
module hose_thread() {
    ro    = hose_r + wall;
    b     = thread_bead / 2;
    sink  = 0.5;                                  // bead centre above the wall
    a0    = -asin(sink / b);                      // where the bead meets the wall
    a1    = a0 + 2 * asin(min(1, thread_flank / thread_bead));
    foot  = b * cos(a0) + thread_flank;
    // half profile as [height above wall, distance along pipe]
    side  = [for (i = [0:8]) let (a = a1 + (90 - a1) * i / 8)
                [sink + b * sin(a), b * cos(a)]];
    prof  = concat([[-1, -foot], [0, -foot]],
                   [for (p = side) [p[0], -p[1]]],
                   [for (i = [7:-1:0]) side[i]],
                   [[0, foot], [-1, foot]]);
    n     = len(prof);
    steps = ceil(thread_turns * $fn);
    ramp  = atan(thread_ramp / ro);
    zs    = hose_end - thread_pitch * thread_turns;
    s     = right_handed ? 1 : -1;

    // stations are [angle, height scale]; the ramps fall to the wall at both ends
    st = concat([[-ramp, 0]],
                [for (i = [0:steps]) [360 * thread_turns * i / steps, 1]],
                [[360 * thread_turns + ramp, 0]]);
    pts = [for (t = st, p = prof)
            let (r = ro + (p[0] > 0 ? p[0] * t[1] : p[0]), a = 180 + s * t[0],
                 z = zs + thread_pitch * max(0, min(360 * thread_turns, t[0])) / 360 + p[1])
            [r * cos(a), r * sin(a), z]];
    m = len(st);
    side_faces = [for (i = [0:m - 2], j = [0:n - 1])
                    let (k = (j + 1) % n)
                    each [[i * n + j, i * n + k, (i + 1) * n + k],
                          [i * n + j, (i + 1) * n + k, (i + 1) * n + j]]];
    faces = concat(side_faces,
                   [[for (j = [n - 1:-1:0]) j]],
                   [[for (j = [0:n - 1]) (m - 1) * n + j]]);

    intersection() {
        polyhedron(right_handed ? [for (p = pts) p] : pts,
                   right_handed ? [for (f = faces) [for (i = [len(f) - 1:-1:0]) f[i]]] : faces,
                   convexity = 10);
        cylinder(h = hose_end, r = ro + 20);      // trim flush with the pipe end
    }
}

module housing(kind) {
    flared = kind == "flared";
    difference() {
        union() {
            flat_sphere(shell_ro, flat_x);
            pipe_outside(kind);
            flange();
            motor_pad();
        }
        // everything below the parting face
        translate([-500, -500, -1000]) cube(1000);

        flat_sphere(cavity_r, cavity_x);
        pipe_bore(kind);
        rotate([0, 90, 0]) cylinder(h = 4 * flat_x, d = pivot_hole, center = true);

        // flange screws; the flared half takes the countersunk heads
        for (x = [-1, 1], y = [-1, 1]) translate([x * screw_x, y * screw_y, 0]) {
            translate([0, 0, -1]) cylinder(h = flange_t + 2, d = m5_hole);
            if (flared) translate([0, 0, flange_t - 2.5])
                cylinder(h = 2.5 + e, d1 = m5_hole, d2 = m5_hole + 5);
        }

        // blind holes in the motor pad
        for (y = [-1, 1]) translate([flat_x, y * pad_hole_y, pad_hole_z])
            rotate([0, 90, 0]) cylinder(h = pad_t + 1, d = m5_hole);

        if (flared)
            pipe_holes(z0 + 30, 90, true);
        else if (kind == "straight")
            pipe_holes(sqrt(pow(shell_ro, 2) - pow(pipe_r + wall, 2)) + 15, -90, false);

        // chamfers on the parting face, as in the original: one side of the
        // straight and threaded halves, both sides of the flared half
        if (flared) {
            parting_chamfer(0.5, 0.5);
            mirror([0, 1, 0]) {
                parting_chamfer(0.5, 0.5);
                parting_chamfer(1, 1 / tan(67.5));
            }
        } else
            parting_chamfer(0.5, 0.5);
    }
    if (kind == "threaded") hose_thread();
}

// ---- Ball ----

module ball() {
    difference() {
        flat_sphere(ball_r, ball_flat);
        cylinder(h = 3 * ball_r, r = ball_bore, center = true);
        for (s = [-1, 1]) translate([s * ball_flat, 0, 0]) rotate([45, 0, 0])
            cube([2 * hinge_depth, hinge_square, hinge_square], center = true);
    }
}

// ---- Output ----
// render() is needed: without it the quick preview (F5) gives up on the
// number of chamfer pieces and shows nothing.

module cut_open() {
    render(convexity = 10) difference() {
        children();
        if (section_view) translate([-500, -1000, -500]) cube(1000);
    }
}

module assembly() {
    color("SteelBlue") cut_open() rotate([180, 0, 0]) housing("flared");
    color("SeaGreen") cut_open() housing(assembly_half);
    color("Goldenrod") cut_open() ball();
}

if (part == "assembly") assembly();
else render(convexity = 10) {
    if (part == "ball") ball();
    else housing(part);
}
