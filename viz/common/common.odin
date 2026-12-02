// Shared helpers for Advent of Code visualizations.
package common

import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

WINDOW_WIDTH :: 1280
WINDOW_HEIGHT :: 720

// A small dark palette so every day looks like part of the same set.
BACKGROUND :: rl.Color{15, 15, 35, 255}
TEXT :: rl.Color{204, 204, 204, 255}
DIM :: rl.Color{90, 90, 120, 255}
GREEN :: rl.Color{0, 204, 0, 255}
GOLD :: rl.Color{255, 255, 102, 255}

// Path of a day's input, relative to the repository root.
input_path :: proc(year, day: int) -> string {
	return fmt.tprintf("inputs/%d/day%02d.txt", year, day)
}

// Reads a day's input as a string. Returns ok = false when the file is missing or
// empty. Programs must be run from the repository root for the path to resolve.
read_input :: proc(year, day: int) -> (text: string, ok: bool) {
	// The second return value is ignored on purpose: it is a bool in older Odin
	// releases and an error value in newer ones, and checking the data works for both.
	data, _ := os.read_entire_file(input_path(year, day), context.allocator)
	if len(data) == 0 {
		return "", false
	}
	return string(data), true
}

// Splits input into lines, tolerating Windows line endings and a trailing newline.
read_lines :: proc(text: string) -> []string {
	cleaned, _ := strings.replace_all(text, "\r", "")
	cleaned = strings.trim_right(cleaned, "\n")
	return strings.split(cleaned, "\n")
}

// Opens the standard window used by every visualization.
open_window :: proc(title: cstring) {
	rl.SetConfigFlags({.MSAA_4X_HINT, .VSYNC_HINT})
	rl.InitWindow(WINDOW_WIDTH, WINDOW_HEIGHT, title)
	rl.SetTargetFPS(60)
}

// Parses one integer per line, skipping blank lines.
parse_ints :: proc(lines: []string) -> []int {
	numbers := make([dynamic]int, 0, len(lines))
	for line in lines {
		trimmed := strings.trim_space(line)
		if trimmed == "" {
			continue
		}
		value, ok := strconv.parse_int(trimmed)
		if ok {
			append(&numbers, value)
		}
	}
	return numbers[:]
}

// Start times for `count` events that begin slowly and speed up: the gap between
// events starts at `first_gap` seconds, shrinks by `decay` each event, and never
// drops below `min_gap`.
arrival_times :: proc(count: int, start, first_gap, decay, min_gap: f64) -> []f64 {
	times := make([]f64, count)
	t := start
	gap := first_gap
	for i in 0 ..< count {
		times[i] = t
		t += gap
		gap = max(min_gap, gap * decay)
	}
	return times
}

smoothstep :: proc(from, to, x: f32) -> f32 {
	u := clamp((x - from) / (to - from), 0, 1)
	return u * u * (3 - 2 * u)
}

// Blends two colours; t = 0 gives a, t = 1 gives b.
mix :: proc(a, b: rl.Color, t: f32) -> rl.Color {
	u := clamp(t, 0, 1)
	blend :: proc(x, y: u8, u: f32) -> u8 {
		return u8(f32(x) + (f32(y) - f32(x)) * u)
	}
	return {blend(a.r, b.r, u), blend(a.g, b.g, u), blend(a.b, b.b, u), blend(a.a, b.a, u)}
}

// Multiplies a colour's brightness, leaving alpha alone.
shade :: proc(color: rl.Color, brightness: f32) -> rl.Color {
	k := max(brightness, 0)
	channel :: proc(x: u8, k: f32) -> u8 {
		return u8(min(f32(x) * k, 255))
	}
	return {channel(color.r, k), channel(color.g, k), channel(color.b, k), color.a}
}

// A repeatable pseudo-random number in [0, 1] for an index, for per-item variation.
hash01 :: proc(n: int) -> f32 {
	x := u32(n) * 2654435761
	x ~= x >> 15
	x *= 2246822519
	x ~= x >> 13
	return f32(x & 0xffff) / 65535
}

// Text drawn so that it ends at `right`.
draw_text_right :: proc(text: cstring, right, y, size: i32, color: rl.Color) {
	rl.DrawText(text, right - rl.MeasureText(text, size), y, size, color)
}

// True when the program was started with --shots: it should save still frames of
// fixed moments into captures/ and exit, which is how visualizations are checked.
shots_requested :: proc() -> bool {
	for arg in os.args[1:] {
		if arg == "--shots" {
			return true
		}
	}
	return false
}

// Saves the most recently presented frame as captures/<name>.png.
save_shot :: proc(name: string) {
	_ = os.make_directory("captures")
	rl.TakeScreenshot(fmt.ctprintf("captures/%s.png", name))
}
