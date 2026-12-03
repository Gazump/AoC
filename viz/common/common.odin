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

// True when the program was started with the given command-line flag.
flag_given :: proc(flag: string) -> bool {
	for arg in os.args[1:] {
		if arg == flag {
			return true
		}
	}
	return false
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

RECORD_FPS :: 25 // GIF frame delays are whole hundredths of a second, so 25 is exact

// True when the program was started with --record: it should render the whole
// animation to captures/<name>.gif (or .mp4, with --mp4 as well) and exit.
record_requested :: proc() -> bool {
	for arg in os.args[1:] {
		if arg == "--record" {
			return true
		}
	}
	return false
}

// Renders `seconds` of an animation frame by frame, off screen, and turns the frames
// into captures/<name>.gif with ffmpeg (which must be on the PATH). Because it steps
// time itself, the result is smooth however long each frame takes to draw.
record_gif :: proc(name: string, seconds: f64, scene: $T, draw: proc(scene: T, t: f64)) {
	// Heap-allocated: the temporary allocator is emptied after every frame.
	frames_folder := fmt.aprintf("captures/%s_frames", name)
	_ = os.make_directory("captures")
	_ = os.make_directory(frames_folder)

	target := rl.LoadRenderTexture(WINDOW_WIDTH, WINDOW_HEIGHT)
	defer rl.UnloadRenderTexture(target)
	total := int(seconds * RECORD_FPS) + 1

	for frame in 0 ..< total {
		if rl.WindowShouldClose() {
			fmt.println("Recording cancelled.")
			return
		}

		rl.BeginTextureMode(target)
		draw(scene, f64(frame) / RECORD_FPS)
		rl.EndTextureMode()

		// Render textures are stored upside down, and their alpha is not meaningful.
		image := rl.LoadImageFromTexture(target.texture)
		rl.ImageFlipVertical(&image)
		rl.ImageFormat(&image, .UNCOMPRESSED_R8G8B8)
		rl.ExportImage(image, fmt.ctprintf("%s/%04d.png", frames_folder, frame))
		rl.UnloadImage(image)

		// Show the frame just rendered, with progress, in the window.
		rl.BeginDrawing()
		source := rl.Rectangle{0, 0, WINDOW_WIDTH, -WINDOW_HEIGHT}
		rl.DrawTextureRec(target.texture, source, {0, 0}, rl.WHITE)
		rl.DrawRectangle(0, WINDOW_HEIGHT - 6, i32(WINDOW_WIDTH * (frame + 1) / total), 6, GREEN)
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}

	// A GIF by default. With --mp4, a video instead: far smaller for busy scenes,
	// which GIF compresses badly.
	output := fmt.tprintf("captures/%s.gif", name)
	ffmpeg := os.Process_Desc {
		command = {
			"ffmpeg", "-y", "-loglevel", "error",
			"-framerate", fmt.tprint(RECORD_FPS),
			"-i", fmt.tprintf("%s/%%04d.png", frames_folder),
			// Two passes in one command: build a palette from the frames, then apply it.
			"-vf", "split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle",
			output,
		},
	}
	if flag_given("--mp4") {
		output = fmt.tprintf("captures/%s.mp4", name)
		ffmpeg.command = {
			"ffmpeg", "-y", "-loglevel", "error",
			"-framerate", fmt.tprint(RECORD_FPS),
			"-i", fmt.tprintf("%s/%%04d.png", frames_folder),
			"-c:v", "libx264", "-crf", "24", "-preset", "slow", "-pix_fmt", "yuv420p",
			"-movflags", "+faststart",
			output,
		}
	}
	state, _, errors, err := os.process_exec(ffmpeg, context.allocator)
	if err != nil || state.exit_code != 0 {
		fmt.printfln("ffmpeg failed or is not installed. The frames are in %s.", frames_folder)
		fmt.println(string(errors))
		return
	}

	for frame in 0 ..< total {
		_ = os.remove(fmt.tprintf("%s/%04d.png", frames_folder, frame))
	}
	_ = os.remove(frames_folder)
	fmt.printfln("Saved %s (%d frames at %d fps).", output, total, RECORD_FPS)
}

// The standard way to show a scene whose every moment can be drawn from a time value:
// plays it in the window (SPACE restart, ENTER skip to the end, P pause), or with
// --shots saves the given moments as stills, or with --record saves a GIF. `name`
// names the files written to captures/; `finish` is when the animation's action ends.
run :: proc(name: string, finish: f64, shot_moments: []f64, scene: $T, draw: proc(scene: T, t: f64)) {
	if record_requested() {
		record_gif(name, finish + 5, scene, draw)
		return
	}
	if shots_requested() {
		for moment, i in shot_moments {
			// Present the same frame a few times so the saved buffer is this one.
			for _ in 0 ..< 3 {
				rl.BeginDrawing()
				draw(scene, moment)
				rl.EndDrawing()
				free_all(context.temp_allocator)
			}
			save_shot(fmt.tprintf("%s_%d", name, i + 1))
		}
		return
	}

	t: f64
	paused := false
	for !rl.WindowShouldClose() {
		if rl.IsKeyPressed(.SPACE) {
			t = 0
		}
		if rl.IsKeyPressed(.ENTER) {
			t = finish
		}
		if rl.IsKeyPressed(.P) {
			paused = !paused
		}
		if !paused {
			t += f64(rl.GetFrameTime())
		}
		rl.BeginDrawing()
		draw(scene, t)
		draw_text_right("SPACE restart   ENTER skip to end   P pause", WINDOW_WIDTH - 12, WINDOW_HEIGHT - 14, 10, DIM)
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}

// Shown instead of a scene when the day's input file is not there.
show_missing_input :: proc(year, day: int) {
	for !rl.WindowShouldClose() {
		rl.BeginDrawing()
		rl.ClearBackground(BACKGROUND)
		rl.DrawText(fmt.ctprintf("Missing input: %s", input_path(year, day)), 40, 40, 24, GOLD)
		rl.DrawText("Run from the repository root.", 40, 76, 20, DIM)
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}
