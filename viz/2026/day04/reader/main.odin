// Day 4, part two: the reader. How one length is tested, close up.
//
// The top row is the start of the code. The row under it is the same code one
// pattern length further on, and the row under that one length further again, so
// stripes that would share a slot of the pattern sit in the same column. A reading
// head runs along the columns until two stripes in one column disagree, which rules
// the length out; the lower rows then slip along by a stripe to try the next length.
// When a length survives, every repeat of the pattern is stacked up and the columns
// fuse into the finished barcode, which the view then runs along from end to end.
//
// Run from the repository root:
//   odin run viz/2026/day04/reader
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day04_reader.gif.
package main

import "core:math"
import rl "vendor:raylib"

import "../../../common"
import "../barcode"

YEAR :: 2026
DAY :: 4

LEFT :: 59 // where the code starts once it is wider than the window
USABLE :: 1162
MIN_PITCH :: 14 // pixels from one stripe to the next
MAX_PITCH :: 60
TOP :: 96
BAND :: 372 // height shared by however many rows are showing
CLOSE_ROWS :: 3
DIMMED :: 0.4 // stripes the head has not reached

// The ending, in seconds after the length that works starts its test.
SWEEP_END :: 3.0
SQUASH_START :: 3.4
SQUASH_END :: 5.6
FUSE_START :: 6.2
FUSE_END :: 7.6
ZOOM_START :: 8.4
ZOOM_END :: 10.0
PAN_START :: 9.6
PAN_END :: 19.0
FINALE :: 20.0
END_PITCH :: 5

Scene :: struct {
	code:    barcode.Code,
	pattern: []u8, // the finished pattern: one verdict per slot
	rows:    int, // how many repeats of the pattern the code holds, rounded up
}

View :: struct {
	x0, pitch, scroll: f32,
}

slot_x :: proc(view: View, slot: f32) -> f32 {
	return view.x0 + slot * view.pitch - view.scroll
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(barcode.VOID)
	code := scene.code
	test := barcode.current(code, t)
	length := test.length
	age := f32(test.age)
	after := f32(t - code.found)

	// The lower rows slip along by one stripe at the start of each test.
	slide_time := f32(min(0.35 * test.lasts, 0.4))
	slide: f32 = 1
	if test.index > 0 && test.lasts >= 0.15 {
		slide = common.smoothstep(0, slide_time, age)
	}
	width_in_slots := f32(length) - 1 + slide

	view: View
	view.pitch = clamp(USABLE / width_in_slots, MIN_PITCH, MAX_PITCH)
	rows: f32 = CLOSE_ROWS
	fuse: f32
	if test.success {
		rows += (f32(scene.rows) - CLOSE_ROWS) * common.smoothstep(SQUASH_START, SQUASH_END, after)
		fuse = common.smoothstep(FUSE_START, FUSE_END, after)
		view.pitch += (END_PITCH - view.pitch) * common.smoothstep(ZOOM_START, ZOOM_END, after)
		far_end := max(f32(length) * view.pitch - USABLE, 0)
		view.scroll = far_end * common.smoothstep(PAN_START, PAN_END, after)
	}
	view.x0 = max(LEFT, common.WINDOW_WIDTH / 2 - width_in_slots * view.pitch / 2)
	row_height := BAND / rows

	// Where the reading head is, in slots, and whether it has hit a clash.
	head: f32
	clash_shown := false
	clash_age: f32
	everything_lit := false
	if test.success {
		head = USABLE / MIN_PITCH * clamp((after - slide_time) / (SWEEP_END - slide_time), 0, 1)
		everything_lit = after >= SWEEP_END
	} else {
		clash_slot := f32(test.clash.at % length)
		if test.lasts < 0.15 {
			head = clash_slot
			clash_shown = true
			clash_age = 1
		} else {
			sweep_end := 0.7 * f32(test.lasts)
			head = clash_slot * clamp((age - slide_time) / (sweep_end - slide_time), 0, 1)
			clash_shown = age >= sweep_end
			clash_age = age - sweep_end
		}
	}

	first_slot := max(int((view.scroll - view.x0) / view.pitch) - 1, 0)
	last_slot := min(first_slot + int(common.WINDOW_WIDTH / view.pitch) + 3, length)

	// The rows of stripes.
	rl.BeginScissorMode(0, TOP, common.WINDOW_WIDTH, BAND)
	for r in 0 ..< min(int(math.ceil(rows)), scene.rows) {
		shift := f32(r) * (1 - slide)
		row_alpha := clamp(rows - f32(r), 0, 1)
		y := TOP + f32(r) * row_height
		for s in first_slot - r ..< last_slot {
			p := r * length + s
			if p < 0 || p >= len(code.stripes) {
				continue
			}
			alpha := row_alpha
			if s < 0 {
				alpha *= 1 - slide // on its way out to the end of the row above
			}
			brightness: f32 = 1 if everything_lit || f32(s) < head || (clash_shown && f32(s) == head) else DIMMED
			barcode.draw_bar(slot_x(view, f32(s) + shift), y + 0.5, view.pitch, row_height - 1, code.stripes[p], brightness, alpha)
		}
	}
	// The columns fuse: each slot of the pattern takes the one colour it ever saw.
	if fuse > 0 {
		for s in first_slot ..< last_slot {
			if scene.pattern[s] != barcode.UNKNOWN {
				barcode.draw_bar(slot_x(view, f32(s)), TOP, view.pitch, BAND, scene.pattern[s], 1, fuse)
			}
		}
	}
	rl.EndScissorMode()

	// A pip under each column the head has passed where two stripes agreed.
	settled := common.smoothstep(SWEEP_END - 0.3, SWEEP_END + 0.3, after) if test.success else 0
	pip_colour := common.mix(barcode.PALE, barcode.MATCH, settled)
	for s in first_slot ..< last_slot {
		agreed := false
		if everything_lit {
			agreed = scene.pattern[s] != barcode.UNKNOWN
		} else if f32(s) < head {
			seen: u8 = barcode.UNKNOWN
			for r in 0 ..< CLOSE_ROWS {
				p := r * length + s
				if p >= len(code.stripes) || code.stripes[p] == barcode.UNKNOWN {
					continue
				}
				if seen == code.stripes[p] {
					agreed = true
				}
				seen = code.stripes[p]
			}
		}
		if agreed {
			rl.DrawRectangleRec({slot_x(view, f32(s)) + 1, TOP + BAND + 8, view.pitch - 2, 5}, pip_colour)
		}
	}

	// Guard lines at each end of the pattern, as on a real barcode.
	guard := rl.Fade(barcode.PALE, 0.85)
	barcode.draw_guard(slot_x(view, 0) - 13, TOP, TOP + BAND + 34, guard)
	barcode.draw_guard(slot_x(view, width_in_slots) + 6, TOP, TOP + BAND + 34, guard)

	// The beam, across the stripes as far as the head has read.
	rl.BeginBlendMode(.ADDITIVE)
	head_x := slot_x(view, head)
	if !everything_lit {
		y: f32 = TOP + BAND / 2
		barcode.draw_laser({slot_x(view, 0) - 13, y}, {head_x + view.pitch / 2, y}, 0.9)
	} else {
		y: f32 = TOP + BAND / 2
		flicker := 0.85 + 0.15 * math.sin(f32(t) * 40)
		barcode.draw_laser({0, y}, {common.WINDOW_WIDTH, y}, fuse * flicker)
	}
	rl.EndBlendMode()

	// The head itself: a frame round the column being compared.
	head_alpha := 1 - common.smoothstep(SWEEP_END, SWEEP_END + 0.4, after) if test.success else 1
	if head_alpha > 0 && !clash_shown {
		rl.DrawRectangleLinesEx({head_x - 1, TOP - 8, view.pitch + 2, BAND + 16}, 2, rl.Fade(rl.WHITE, head_alpha))
	}

	// The clash: the two stripes that disagree, boxed in white and crossed out.
	if clash_shown {
		flash := math.exp(-clash_age * 5)
		centres: [2]rl.Vector2
		for p, i in ([2]int{test.clash.with, test.clash.at}) {
			box := rl.Rectangle{slot_x(view, f32(p % length)), TOP + f32(p / length) * row_height, view.pitch, row_height}
			rl.DrawRectangleRec(box, rl.Fade(rl.WHITE, 0.75 * flash))
			rl.DrawRectangleLinesEx({box.x - 2, box.y - 2, box.width + 4, box.height + 4}, 3, rl.WHITE)
			centres[i] = {box.x + box.width / 2, box.y + box.height / 2}
		}
		middle := (centres[0] + centres[1]) / 2
		arm := 8 + 10 * flash
		for width, i in ([2]f32{9, 4}) {
			colour := barcode.VOID if i == 0 else rl.WHITE
			rl.DrawLineEx(middle - {arm, arm}, middle + {arm, arm}, width, colour)
			rl.DrawLineEx(middle - {arm, -arm}, middle + {arm, -arm}, width, colour)
		}
	}

	barcode.draw_counter(length, common.WINDOW_WIDTH / 2, TOP + BAND + 62, 110, pip_colour)
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 4: the reader")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	if !ok {
		common.show_missing_input(YEAR, DAY)
		return
	}
	scene: Scene
	scene.code = barcode.load(text)
	barcode.schedule(&scene.code, 1, 4, 0.72, 0.01)
	code := scene.code
	scene.pattern = make([]u8, code.answer)
	barcode.verdicts(code, code.answer, scene.pattern)
	scene.rows = (len(code.stripes) + code.answer - 1) / code.answer

	last := len(code.times) - 1
	moments := [?]f64 {
		code.times[0] + 1.8,
		code.times[0] + 3.2,
		code.times[4] + 0.9,
		code.times[last / 3],
		code.times[last - 1] + 0.8,
		code.found + 2,
		code.found + 5,
		code.found + 8,
		code.found + 14,
		code.found + FINALE,
	}
	common.run("day04_reader", code.found + FINALE, moments[:], scene, draw_scene)
}
