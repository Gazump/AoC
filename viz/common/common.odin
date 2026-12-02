// Shared helpers for Advent of Code visualizations.
package common

import "core:fmt"
import "core:os"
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
