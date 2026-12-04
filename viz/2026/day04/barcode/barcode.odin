// Day 4: puzzle logic, timing and the barcode look shared by its visualizations.
//
// The input is one long barcode of coloured stripes, many of them unreadable ('?').
// Part two joins every line into a single code and asks for the shortest pattern
// that, repeated, could have printed it. A length works when every slot of the
// pattern only ever sees one colour among the stripes that can be read.
package barcode

import "core:fmt"
import "core:math"
import "core:slice"
import rl "vendor:raylib"

import "../../../common"

VOID :: rl.Color{5, 6, 14, 255}
EMPTY :: rl.Color{22, 25, 46, 255} // an unreadable stripe: an empty slot
FAINT :: rl.Color{80, 86, 120, 255}
PALE :: rl.Color{225, 232, 245, 255}
LASER :: rl.Color{255, 30, 50, 255}
MATCH :: rl.Color{120, 255, 170, 255}

UNKNOWN :: 0 // stripes are 0 for unreadable, or 1 to 6 for a colour
CLASH :: 255 // in a list of verdicts: this slot saw two different colours

// The first pair of readable stripes that land in the same slot with different
// colours, as positions in the code. `with` is the earlier one.
Clash :: struct {
	at, with: int,
}

Code :: struct {
	stripes: []u8,
	first:   int, // the first length tested: the number of different colours
	answer:  int, // the first length with no clash
	clashes: []Clash, // one per length that failed, starting from `first`
	times:   []f64, // when each test starts; the last one is the test that passes
	found:   f64, // when the test that passes starts
}

// Which test is running at some moment.
Test :: struct {
	index:   int,
	length:  int,
	age:     f64, // seconds since it started
	lasts:   f64, // seconds until the next one starts
	success: bool,
	clash:   Clash, // meaningless when `success`
}

parse :: proc(text: string) -> []u8 {
	stripes := make([dynamic]u8, 0, len(text))
	for ch in text {
		switch ch {
		case '?':
			append(&stripes, UNKNOWN)
		case 'r':
			append(&stripes, 1)
		case 'o':
			append(&stripes, 2)
		case 'y':
			append(&stripes, 3)
		case 'g':
			append(&stripes, 4)
		case 'b':
			append(&stripes, 5)
		case 'v':
			append(&stripes, 6)
		}
	}
	return stripes[:]
}

colour_of :: proc(stripe: u8) -> rl.Color {
	switch stripe {
	case 1:
		return {255, 70, 85, 255}
	case 2:
		return {255, 150, 40, 255}
	case 3:
		return {255, 232, 90, 255}
	case 4:
		return {50, 215, 110, 255}
	case 5:
		return {70, 140, 255, 255}
	case 6:
		return {185, 105, 255, 255}
	}
	return EMPTY
}

// Reads the code in order, remembering the first readable stripe to land in each
// slot. `seen` is scratch space at least `length` long.
first_clash :: proc(stripes: []u8, length: int, seen: []int) -> (clash: Clash, found: bool) {
	slice.fill(seen[:length], -1)
	for stripe, i in stripes {
		if stripe == UNKNOWN {
			continue
		}
		slot := i % length
		if seen[slot] < 0 {
			seen[slot] = i
		} else if stripes[seen[slot]] != stripe {
			return {i, seen[slot]}, true
		}
	}
	return {}, false
}

// Runs the whole search: lengths upwards from the number of different colours,
// stopping at the first one with no clash.
load :: proc(text: string) -> Code {
	code: Code
	code.stripes = parse(text)

	present: [7]bool
	for stripe in code.stripes {
		present[stripe] = true
	}
	for colour in 1 ..= 6 {
		if present[colour] {
			code.first += 1
		}
	}
	code.first = max(code.first, 1)

	seen := make([]int, len(code.stripes) + 1)
	defer delete(seen)
	clashes := make([dynamic]Clash)
	code.answer = code.first
	for code.answer < len(code.stripes) {
		clash, found := first_clash(code.stripes, code.answer, seen)
		if !found {
			break
		}
		append(&clashes, clash)
		code.answer += 1
	}
	code.clashes = clashes[:]
	return code
}

// Sets when each test starts. The gap between tests starts at `first_gap` seconds
// and shrinks by `decay` each test down to `min_gap`, then opens out again for the
// last few so the one that passes is not lost in the rush.
schedule :: proc(code: ^Code, start, first_gap, decay, min_gap: f64) {
	count := len(code.clashes) + 1
	code.times = make([]f64, count)
	t := start
	gap := first_gap
	for i in 0 ..< count {
		code.times[i] = t
		left := count - 1 - i // tests still to come after this one
		tail := 0.9 * math.pow(0.55, f64(left - 1))
		t += max(gap, tail)
		gap = max(min_gap, gap * decay)
	}
	code.found = code.times[count - 1]
}

current :: proc(code: Code, t: f64) -> Test {
	index := 0
	for index + 1 < len(code.times) && code.times[index + 1] <= t {
		index += 1
	}
	test := Test {
		index  = index,
		length = code.first + index,
		age    = max(t - code.times[index], 0),
	}
	if index == len(code.clashes) {
		test.success = true
		test.lasts = 1e9
	} else {
		test.clash = code.clashes[index]
		test.lasts = code.times[index + 1] - code.times[index]
	}
	return test
}

// What each slot of a pattern of this length would have to be: UNKNOWN if no
// readable stripe lands there, a colour if they all agree, CLASH if they do not.
// `out` must be at least `length` long.
verdicts :: proc(code: Code, length: int, out: []u8) {
	slice.fill(out[:length], UNKNOWN)
	for stripe, i in code.stripes {
		if stripe == UNKNOWN {
			continue
		}
		slot := i % length
		if out[slot] == UNKNOWN {
			out[slot] = stripe
		} else if out[slot] != stripe {
			out[slot] = CLASH
		}
	}
}

// One stripe. An unreadable one is an empty slot.
draw_bar :: proc(x, y, width, height: f32, stripe: u8, brightness: f32 = 1, alpha: f32 = 1) {
	gap: f32 = 1 if width >= 8 else 0.5
	colour := colour_of(stripe)
	if stripe != UNKNOWN {
		colour = common.shade(colour, brightness)
	}
	rl.DrawRectangleRec({x + gap, y, width - 2 * gap, height}, rl.Fade(colour, alpha))
}

// A pair of thin lines that run below the stripes, as at the ends of a real barcode.
draw_guard :: proc(x, top, bottom: f32, colour: rl.Color) {
	rl.DrawRectangleRec({x, top, 2, bottom - top}, colour)
	rl.DrawRectangleRec({x + 5, top, 2, bottom - top}, colour)
}

// The scanner's beam: a line across the stripes, never along them, so it cannot be
// taken for a stripe. Draw with additive blending.
draw_laser :: proc(from, to: rl.Vector2, strength: f32) {
	rl.DrawLineEx(from, to, 13, rl.Fade(LASER, 0.10 * strength))
	rl.DrawLineEx(from, to, 6, rl.Fade(LASER, 0.25 * strength))
	rl.DrawLineEx(from, to, 2, rl.Fade(LASER, strength))
	rl.DrawLineEx(from, to, 1, rl.Fade(rl.WHITE, 0.7 * strength))
}

// The length being tested, spaced out like the digits under a barcode.
draw_counter :: proc(length: int, centre_x, y, size: f32, colour: rl.Color) {
	text := fmt.ctprintf("%04d", length)
	font := rl.GetFontDefault()
	spacing := size * 0.45
	width := rl.MeasureTextEx(font, text, size, spacing).x
	rl.DrawTextEx(font, text, {centre_x - width / 2, y}, size, spacing, colour)
}
