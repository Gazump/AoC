// Day 4, part two: the stack. Every column must be one colour.
//
// The code is cut into strips one pattern length long and the strips are stacked,
// so each column holds the stripes that would share a slot of the pattern. Under the
// stack is the barcode that length would print: a slot gets a full bar only if every
// readable stripe in its column, all the way down the code, is the same colour.
// Otherwise it gets a stub, and its column in the stack is dimmed. Each new length
// shears the stack by one more stripe per strip. At the right length every column
// agrees and the whole barcode prints at once; it is then laid out complete, in
// lines, and read through from start to end.
//
// Run from the repository root:
//   odin run viz/2026/day04/stack
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day04_stack.gif.
package main

import "core:math"
import rl "vendor:raylib"

import "../../../common"
import "../barcode"

YEAR :: 2026
DAY :: 4

LEFT :: 55
USABLE :: 1170
MIN_PITCH :: 9
MAX_PITCH :: 48
GRID_TOP :: 36
ROW_HEIGHT :: 25
STRIP_TOP :: 384
STRIP_HEIGHT :: 150
STUB :: 7
COUNTER_Y :: 588

// The ending, in seconds after the length that works starts its test.
PRINT_START :: 0.5
PRINT_END :: 3.0
DROP_START :: 3.6
DROP_END :: 5.4
SHEET_START :: 5.6
SHEET_END :: 7.0
READ_START :: 7.4
READ_END :: 12.0
FINALE :: 13.0

// The finished barcode, laid out whole in a few lines.
SHEET_LEFT :: 40
SHEET_PITCH :: 3
PER_LINE :: 400
SHEET_TOP :: 48
LINE_HEIGHT :: 104
LINE_STEP :: 128

Scene :: struct {
	code:     barcode.Code,
	pattern:  []u8, // the finished pattern: one verdict per slot
	verdicts: []u8, // scratch: the verdicts for the length being drawn
	rows:     int,
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(barcode.VOID)
	code := scene.code
	test := barcode.current(code, t)
	length := test.length
	after := f32(t - code.found)
	barcode.verdicts(code, length, scene.verdicts)

	// Each new length shears the stack: strip r slips along by r stripes.
	slide: f32 = 1
	if test.index > 0 && test.lasts >= 0.15 {
		slide = common.smoothstep(0, f32(min(0.6 * test.lasts, 0.5)), f32(test.age))
	}
	width_in_slots := f32(length) - 1 + slide
	pitch := clamp(USABLE / width_in_slots, MIN_PITCH, MAX_PITCH)
	x0 := max(LEFT, common.WINDOW_WIDTH / 2 - width_in_slots * pitch / 2)
	shown := min(int(common.WINDOW_WIDTH / pitch) + 2, length)

	settled := common.smoothstep(PRINT_END - 0.3, PRINT_END + 0.3, after) if test.success else 0
	sheet := common.smoothstep(SHEET_START, SHEET_END, after) if test.success else 0
	drop := common.smoothstep(DROP_START, DROP_END, after) if test.success else 0

	// The stack. Columns that clash anywhere in the code are dimmed.
	if drop < 1 {
		for r in 0 ..< scene.rows {
			y := GRID_TOP + f32(r) * ROW_HEIGHT * (1 - drop) + drop * (STRIP_TOP - GRID_TOP - ROW_HEIGHT)
			shift := f32(r) * (1 - slide)
			for s in 0 ..< shown {
				p := r * length + s
				if p >= len(code.stripes) {
					break
				}
				brightness: f32 = 0.6 if scene.verdicts[s] == barcode.CLASH else 1
				barcode.draw_bar(x0 + (f32(s) + shift) * pitch, y + 0.5, pitch, ROW_HEIGHT - 1, code.stripes[p], brightness, 1 - drop)
			}
		}
	}

	// The barcode this length would print, slot by slot.
	strip_alpha := 1 - sheet
	printed_to := f32(shown) * clamp((after - PRINT_START) / (PRINT_END - PRINT_START), 0, 1)
	if strip_alpha > 0 {
		base: f32 = STRIP_TOP + STRIP_HEIGHT
		for s in 0 ..< shown {
			x := x0 + f32(s) * pitch
			verdict := scene.verdicts[s]
			switch {
			case verdict == barcode.CLASH:
				rl.DrawRectangleRec({x + 1, base - STUB, pitch - 2, STUB}, rl.Fade(barcode.FAINT, strip_alpha))
			case verdict != barcode.UNKNOWN:
				rise: f32 = 1
				if test.success {
					rise = common.smoothstep(0, 4, printed_to - f32(s))
				}
				height := STRIP_HEIGHT * rise
				barcode.draw_bar(x, base - height, pitch, height, verdict, 1, strip_alpha)
			}
		}
		guard := rl.Fade(barcode.PALE, 0.85 * strip_alpha)
		barcode.draw_guard(x0 - 13, STRIP_TOP, base + 26, guard)
		barcode.draw_guard(x0 + width_in_slots * pitch + 6, STRIP_TOP, base + 26, guard)

		if test.success && after > PRINT_START {
			rl.BeginBlendMode(.ADDITIVE)
			y: f32 = STRIP_TOP + STRIP_HEIGHT / 2
			glow := strip_alpha * (0.85 + 0.15 * math.sin(f32(t) * 40))
			barcode.draw_laser({x0 - 13, y}, {min(x0 + printed_to * pitch, common.WINDOW_WIDTH), y}, glow)
			rl.EndBlendMode()
		}
	}

	// The finished barcode, whole.
	if sheet > 0 {
		lines := (length + PER_LINE - 1) / PER_LINE
		read := f32(lines) * clamp((after - READ_START) / (READ_END - READ_START), 0, 1)
		for s in 0 ..< length {
			if scene.pattern[s] == barcode.UNKNOWN {
				continue
			}
			x := SHEET_LEFT + f32(s % PER_LINE) * SHEET_PITCH
			y := SHEET_TOP + f32(s / PER_LINE) * LINE_STEP
			barcode.draw_bar(x, y, SHEET_PITCH, LINE_HEIGHT, scene.pattern[s], 1, sheet)
		}
		guard := rl.Fade(barcode.PALE, 0.85 * sheet)
		last_line := f32(lines - 1)
		barcode.draw_guard(SHEET_LEFT - 13, SHEET_TOP, SHEET_TOP + LINE_HEIGHT + 14, guard)
		end_x := SHEET_LEFT + f32((length - 1) % PER_LINE + 1) * SHEET_PITCH + 6
		barcode.draw_guard(end_x, SHEET_TOP + last_line * LINE_STEP, SHEET_TOP + last_line * LINE_STEP + LINE_HEIGHT + 14, guard)

		rl.BeginBlendMode(.ADDITIVE)
		for line in 0 ..< lines {
			reach := clamp(read - f32(line), 0, 1)
			if reach <= 0 {
				continue
			}
			in_line := min(length - line * PER_LINE, PER_LINE)
			y := SHEET_TOP + f32(line) * LINE_STEP + LINE_HEIGHT / 2
			barcode.draw_laser({SHEET_LEFT, y}, {SHEET_LEFT + reach * f32(in_line) * SHEET_PITCH, y}, 0.9)
		}
		rl.EndBlendMode()
	}

	barcode.draw_counter(length, common.WINDOW_WIDTH / 2, COUNTER_Y, 90, common.mix(barcode.PALE, barcode.MATCH, settled))
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 4: the stack")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	if !ok {
		common.show_missing_input(YEAR, DAY)
		return
	}
	scene: Scene
	scene.code = barcode.load(text)
	barcode.schedule(&scene.code, 1, 1.6, 0.8, 0.01)
	code := scene.code
	scene.pattern = make([]u8, code.answer)
	barcode.verdicts(code, code.answer, scene.pattern)
	scene.verdicts = make([]u8, len(code.stripes) + 1)
	scene.rows = (len(code.stripes) + code.answer - 1) / code.answer

	last := len(code.times) - 1
	moments := [?]f64 {
		code.times[0] + 0.5,
		code.times[3] + 0.2,
		code.times[last / 3],
		code.times[last - 4] + 0.05,
		code.times[last - 1] + 0.8,
		code.found + 1.8,
		code.found + 3.4,
		code.found + 4.5,
		code.found + 9.5,
		code.found + FINALE,
	}
	common.run("day04_stack", code.found + FINALE, moments[:], scene, draw_scene)
}
