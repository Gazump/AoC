// Day 4, part two: the drum. The code wound onto a reel, one pattern length per turn.
//
// Each turn of the tape sits under the one before, so stripes that would share a slot
// of the pattern line up down the side of the drum. The wide band under the turns is
// the barcode that length would print: a full bar where every readable stripe in the
// column, through the whole code, is one colour, and a stub where they clash. Each new
// length makes the drum one stripe bigger round and the tape is wound again. At the
// right length every bar prints, the turns fuse into the band, and the drum makes one
// full turn under the scanner's beam to show the pattern holds all the way round.
//
// Run from the repository root:
//   odin run viz/2026/day04/drum
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day04_drum.gif.
package main

import "core:math"
import rl "vendor:raylib"
import "vendor:raylib/rlgl"

import "../../../common"
import "../barcode"

YEAR :: 2026
DAY :: 4

// Lengths are in stripe widths: one stripe is 1 wide on the drum's surface.
SEAM :: 3 // blank surface between the end of a turn and its start
TURN_HEIGHT :: 2.6
BAND_GAP :: 1.2
BAND_HEIGHT :: 10
STUB :: 0.5
FRONT :: 16 // how far round from the seam faces the camera during the search

CAP :: rl.Color{12, 14, 32, 255}
SPOKE :: rl.Color{34, 38, 70, 255}

// The ending, in seconds after the length that works starts its test.
PRINT_START :: 0.5
PRINT_END :: 2.6
FUSE_START :: 3.0
FUSE_END :: 4.4
SPIN_START :: 4.8
SPIN_END :: 19.0
FINALE :: 20.0

Scene :: struct {
	code:     barcode.Code,
	pattern:  []u8,
	verdicts: []u8, // scratch: the verdicts for the length being drawn
	rows:     int,
}

Drum :: struct {
	round:  f32, // the distance round the drum
	radius: f32,
	turn:   f32, // how far round from the seam is facing the camera
	eye:    rl.Vector3,
}

// A point on the drum's surface: `along` is the distance round from the seam, `y` the
// height (0 is the top edge, down is negative). The nearest point is always at z = 0.
surface :: proc(drum: Drum, along, y: f32, lift: f32 = 0) -> rl.Vector3 {
	angle := (along - drum.turn) / drum.radius
	r := drum.radius + lift
	return {r * math.sin(angle), y, r * math.cos(angle) - drum.radius}
}

// Whether that part of the surface is turned towards the camera.
faces_camera :: proc(drum: Drum, along: f32) -> bool {
	angle := (along - drum.turn) / drum.radius
	normal := rl.Vector3{math.sin(angle), 0, math.cos(angle)}
	to_eye := drum.eye - surface(drum, along, 0)
	return normal.x * to_eye.x + normal.z * to_eye.z > 0
}

patch :: proc(drum: Drum, from, to, top, bottom: f32, colour: rl.Color, lift: f32 = 0) {
	a := surface(drum, from, top, lift)
	b := surface(drum, to, top, lift)
	c := surface(drum, to, bottom, lift)
	d := surface(drum, from, bottom, lift)
	rl.DrawTriangle3D(a, b, c, colour)
	rl.DrawTriangle3D(a, c, d, colour)
}

bar :: proc(drum: Drum, slot, top, height: f32, stripe: u8, brightness: f32 = 1, alpha: f32 = 1) {
	colour := barcode.colour_of(stripe)
	if stripe != barcode.UNKNOWN {
		colour = common.shade(colour, brightness)
	}
	patch(drum, SEAM + slot + 0.08, SEAM + slot + 0.92, top, top - height, rl.Fade(colour, alpha))
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(barcode.VOID)
	code := scene.code
	test := barcode.current(code, t)
	length := test.length
	after := f32(t - code.found)
	barcode.verdicts(code, length, scene.verdicts)

	// The drum grows by one stripe round at the start of each test.
	slide: f32 = 1
	if test.index > 0 && test.lasts >= 0.15 {
		slide = common.smoothstep(0, f32(min(0.6 * test.lasts, 0.5)), f32(test.age))
	}
	drum: Drum
	drum.round = f32(length) - 1 + slide + SEAM
	drum.radius = drum.round / math.TAU
	drum.turn = min(FRONT, drum.round * 0.3)
	printed, fuse, spin: f32
	if test.success {
		printed = clamp((after - PRINT_START) / (PRINT_END - PRINT_START), 0, 1)
		fuse = common.smoothstep(FUSE_START, FUSE_END, after)
		spin = common.smoothstep(SPIN_START, SPIN_END, after)
		drum.turn += drum.round * spin
	}
	settled := common.smoothstep(PRINT_END - 0.3, PRINT_END + 0.3, after) if test.success else 0

	rows_bottom := -f32(scene.rows) * TURN_HEIGHT
	band_top := rows_bottom - BAND_GAP
	band_bottom := band_top - BAND_HEIGHT

	drum.eye = {9 * math.sin(f32(t) * 0.3), 15, 78}
	camera := rl.Camera3D {
		position   = drum.eye,
		target     = {0, band_bottom * 0.56, 0},
		up         = {0, 1, 0},
		fovy       = 45,
		projection = .PERSPECTIVE,
	}
	rl.BeginMode3D(camera)
	rlgl.DisableDepthTest()
	rlgl.DisableBackfaceCulling()

	// The top of the reel, with spokes.
	centre := rl.Vector3{0, 0, -drum.radius}
	SEGMENTS :: 256
	for i in 0 ..< SEGMENTS {
		from := surface(drum, drum.round * f32(i) / SEGMENTS, 0)
		to := surface(drum, drum.round * f32(i + 1) / SEGMENTS, 0)
		rl.DrawTriangle3D(centre, from, to, CAP)
	}
	for i in 0 ..< 12 {
		rl.DrawLine3D(centre, surface(drum, drum.round * f32(i) / 12, 0), SPOKE)
	}

	// The dark body of the drum behind the stripes.
	STEP :: 4
	for along: f32 = 0; along < drum.round; along += STEP {
		if faces_camera(drum, along) || faces_camera(drum, along + STEP) {
			patch(drum, along, min(along + STEP, drum.round), 0, band_bottom, barcode.VOID)
		}
	}

	// Where the printing has reached on the band, in stripes right of the point facing
	// the camera. It starts off to the left.
	printed_to := -60 + 125 * printed

	for s in 0 ..< length {
		along := SEAM + f32(s) + 0.5
		if !faces_camera(drum, along) {
			continue
		}
		verdict := scene.verdicts[s]
		brightness: f32 = 0.5 if verdict == barcode.CLASH else 1

		// The turns of tape. Turn r slips along by r stripes as the drum grows.
		for r in 0 ..< scene.rows {
			p := r * length + s
			if p >= len(code.stripes) {
				break
			}
			bar(drum, f32(s) + f32(r) * (1 - slide), -f32(r) * TURN_HEIGHT - 0.06, TURN_HEIGHT - 0.12, code.stripes[p], brightness)
		}

		// The band: what this slot of the pattern would print.
		switch {
		case verdict == barcode.CLASH:
			patch(drum, SEAM + f32(s) + 0.1, SEAM + f32(s) + 0.9, band_bottom + STUB, band_bottom, barcode.FAINT)
		case verdict != barcode.UNKNOWN:
			rise: f32 = 1
			if test.success && printed < 1 {
				ahead := along - drum.turn // how far right of centre, the short way round
				if ahead > drum.round / 2 {
					ahead -= drum.round
				}
				rise = common.smoothstep(0, 5, printed_to - ahead)
			}
			bar(drum, f32(s), band_bottom + BAND_HEIGHT * rise, BAND_HEIGHT * rise, verdict)
			if fuse > 0 {
				// The turns fuse: the whole column takes the one colour it ever saw.
				bar(drum, f32(s), 0, -rows_bottom + BAND_GAP, verdict, 1, fuse)
			}
		}
	}

	// Guard lines in the seam, running below the band.
	guard := rl.Fade(barcode.PALE, 0.85)
	if faces_camera(drum, 1.5) {
		patch(drum, 1.0, 1.25, 0, band_bottom - 2.2, guard)
		patch(drum, 1.75, 2.0, 0, band_bottom - 2.2, guard)
	}

	// The scanner's beam, round the band.
	if test.success && after > PRINT_START {
		rl.BeginBlendMode(.ADDITIVE)
		y := band_top - BAND_HEIGHT / 2
		flicker := 0.85 + 0.15 * math.sin(f32(t) * 40)
		reach := drum.turn + (90 if printed >= 1 else printed_to)
		for along := drum.turn - (90 if printed >= 1 else 60); along < reach; along += 2 {
			to := min(along + 2, reach)
			patch(drum, along, to, y + 0.7, y - 0.7, rl.Fade(barcode.LASER, 0.2 * flicker), 0.1)
			patch(drum, along, to, y + 0.14, y - 0.14, rl.Fade(barcode.LASER, flicker), 0.1)
			patch(drum, along, to, y + 0.05, y - 0.05, rl.Fade(rl.WHITE, 0.7 * flicker), 0.1)
		}
		rl.EndBlendMode()
	}

	// Everything is drawn back to front with no depth test, so send it to the screen
	// before the depth test comes back on.
	rlgl.DrawRenderBatchActive()
	rlgl.EnableBackfaceCulling()
	rlgl.EnableDepthTest()
	rl.EndMode3D()

	barcode.draw_counter(length, common.WINDOW_WIDTH / 2, 612, 80, common.mix(barcode.PALE, barcode.MATCH, settled))
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 4: the drum")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	if !ok {
		common.show_missing_input(YEAR, DAY)
		return
	}
	scene: Scene
	scene.code = barcode.load(text)
	barcode.schedule(&scene.code, 1, 0.35, 0.85, 0.01)
	code := scene.code
	scene.pattern = make([]u8, code.answer)
	barcode.verdicts(code, code.answer, scene.pattern)
	scene.verdicts = make([]u8, len(code.stripes) + 1)
	scene.rows = (len(code.stripes) + code.answer - 1) / code.answer

	last := len(code.times) - 1
	moments := [?]f64 {
		code.times[0] + 0.3,
		code.times[20],
		code.times[120],
		code.times[last / 2],
		code.times[last - 1] + 0.8,
		code.found + 1.6,
		code.found + 4.6,
		code.found + 11,
		code.found + FINALE,
	}
	common.run("day04_drum", code.found + FINALE, moments[:], scene, draw_scene)
}
