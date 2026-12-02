// Day 1, "Dusty Shed": a torch in the dark.
//
// The crates sit in the dark in input order, snaking row by row. A torch sweeps over
// them, counting. A counted crate keeps a glow whose colour shows how many crates
// with its ID have been found so far, and every crate of an ID flashes when another
// one turns up. At the end only the three most common IDs (part one) stay lit in
// gold, then the three rarest (part two) light up in blue.
//
// Run from the repository root:
//   odin run viz/2026/day01/torch
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day01_torch.gif.
package main

import "core:fmt"
import "core:math"
import "core:slice"
import rl "vendor:raylib"

import "../../../common"

YEAR :: 2026
DAY :: 1

COLUMNS :: 60
CELL :: 18
GRID_X :: (common.WINDOW_WIDTH - COLUMNS * CELL) / 2
GRID_Y :: 62
TORCH_RADIUS :: 190
MOTES :: 160

DARK :: rl.Color{6, 6, 14, 255}
SILHOUETTE :: rl.Color{175, 150, 120, 255}
BLUE :: rl.Color{90, 180, 255, 255}
TORCHLIGHT :: rl.Color{255, 225, 160, 255}

// Glow colours from "seen once" up to "the most common ID".
HEAT :: [4]rl.Color{{120, 82, 52, 255}, {214, 112, 40, 255}, {255, 205, 70, 255}, {255, 250, 215, 255}}

Scene :: struct {
	ids:      []int, // each crate's ID, in input order
	found_at: []f64, // when the torch counts each crate
	highest:  int, // the largest number of crates sharing one ID
	top:      [3]int, // the three most common IDs
	bottom:   [3]int, // the three rarest IDs
	end_time: f64,
}

build_scene :: proc(numbers: []int) -> Scene {
	scene: Scene
	scene.ids = numbers
	scene.found_at = common.arrival_times(len(numbers), 1.2, 0.3, 0.97, 1.0 / 110.0)
	scene.end_time = scene.found_at[len(numbers) - 1]

	Tally :: struct {
		id, count: int,
	}
	counts := make(map[int]int)
	for id in numbers {
		counts[id] += 1
	}
	tallies := make([dynamic]Tally)
	for id, count in counts {
		append(&tallies, Tally{id, count})
		scene.highest = max(scene.highest, count)
	}

	// Ties go to the lower ID so the result is the same on every run.
	slice.sort_by(tallies[:], proc(a, b: Tally) -> bool {
		return a.count > b.count if a.count != b.count else a.id < b.id
	})
	last := len(tallies) - 1
	for i in 0 ..< 3 {
		scene.top[i] = tallies[min(i, last)].id
		scene.bottom[i] = tallies[max(last - i, 0)].id
	}
	return scene
}

// Centre of a crate. Rows alternate direction so the torch never has to jump back.
crate_centre :: proc(index: int) -> rl.Vector2 {
	row := index / COLUMNS
	column := index % COLUMNS
	if row % 2 == 1 {
		column = COLUMNS - 1 - column
	}
	return {f32(GRID_X + column * CELL) + CELL / 2, f32(GRID_Y + row * CELL) + CELL / 2}
}

// Where the torch points: gliding from the last counted crate towards the next.
torch_position :: proc(scene: Scene, counted: int, t: f64) -> rl.Vector2 {
	if counted == 0 {
		// Walking in from the left before the first crate.
		first := crate_centre(0)
		approach := f32(clamp(t / scene.found_at[0], 0, 1))
		return {first.x - 260 * (1 - approach), first.y}
	}
	from := crate_centre(counted - 1)
	if counted >= len(scene.ids) {
		return from
	}
	to := crate_centre(counted)
	span := scene.found_at[counted] - scene.found_at[counted - 1]
	along := f32((t - scene.found_at[counted - 1]) / span)
	return from + (to - from) * along
}

// How strongly the torch lights a point: 1 at its centre, 0 beyond its radius.
torchlight :: proc(point, torch: rl.Vector2) -> f32 {
	offset := point - torch
	distance := math.sqrt(offset.x * offset.x + offset.y * offset.y)
	reach := clamp(1 - distance / TORCH_RADIUS, 0, 1)
	return reach * reach
}

heat_colour :: proc(count, highest: int) -> rl.Color {
	stops := HEAT
	position := f32(count - 1) / f32(max(highest - 1, 1)) * f32(len(stops) - 1)
	lower := clamp(int(position), 0, len(stops) - 2)
	return common.mix(stops[lower], stops[lower + 1], position - f32(lower))
}

draw_scene :: proc(scene: Scene, t: f64) {
	scene := scene // a local copy, so its fixed arrays can be sliced
	rl.ClearBackground(DARK)

	// What the torch has counted so far, and when each ID was last seen.
	counted := 0
	so_far := make(map[int]int, context.temp_allocator)
	last_seen := make(map[int]f64, context.temp_allocator)
	for id, i in scene.ids {
		if t < scene.found_at[i] {
			break
		}
		counted += 1
		so_far[id] += 1
		last_seen[id] = scene.found_at[i]
	}

	after := f32(t - scene.end_time) // seconds since the last crate was counted
	torch_power := 1 - common.smoothstep(0.3, 1.6, after)
	gold_reveal := common.smoothstep(1.4, 3.0, after)
	blue_reveal := common.smoothstep(6.0, 7.6, after)
	torch := torch_position(scene, counted, t)

	// The pool of light on the floor.
	rl.BeginBlendMode(.ADDITIVE)
	rl.DrawCircleGradient(torch, TORCH_RADIUS, rl.Fade(TORCHLIGHT, 0.32 * torch_power), rl.Fade(TORCHLIGHT, 0))
	rl.EndBlendMode()

	for id, i in scene.ids {
		centre := crate_centre(i)
		light := torchlight(centre, torch) * torch_power
		colour: rl.Color
		brightness: f32

		if i < counted {
			flash := f32(math.exp(-(t - last_seen[id]) * 4.5))
			colour = common.mix(heat_colour(so_far[id], scene.highest), rl.WHITE, flash * 0.7)
			brightness = 0.55 + 0.45 * max(light, flash)
		} else {
			colour = SILHOUETTE
			brightness = 0.03 + 0.97 * light
		}

		// The ending: everything sinks into the dark except the answers.
		is_top := slice.contains(scene.top[:], id)
		is_bottom := slice.contains(scene.bottom[:], id)
		brightness *= 1 - 0.78 * gold_reveal
		highlight: rl.Color
		reveal: f32
		if is_top {
			highlight, reveal = common.GOLD, gold_reveal
		} else if is_bottom {
			highlight, reveal = BLUE, blue_reveal
		}
		if reveal > 0 {
			pulse := 0.88 + 0.12 * f32(math.sin(t * 3 + f64(i)))
			colour = common.mix(colour, highlight, reveal)
			brightness = brightness + (pulse - brightness) * reveal
		}

		size := f32(CELL - 3)
		corner := rl.Vector2{centre.x - size / 2, centre.y - size / 2}
		rl.DrawRectangleV(corner, {size, size}, common.shade(colour, brightness))
		rl.DrawRectangleV({corner.x, corner.y + size - 3}, {size, 3}, common.shade(colour, brightness * 0.6))
		if reveal > 0 {
			ring := rl.Rectangle{corner.x - 3, corner.y - 3, size + 6, size + 6}
			rl.DrawRectangleLinesEx(ring, 2, rl.Fade(highlight, reveal))
		}
	}

	// Dust hanging in the beam.
	rl.BeginBlendMode(.ADDITIVE)
	for mote in 0 ..< MOTES {
		drift := f32(t) * (4 + 8 * common.hash01(mote * 7 + 3))
		position := rl.Vector2 {
			common.hash01(mote * 7) * common.WINDOW_WIDTH + 22 * f32(math.sin(t * 0.4 + f64(mote))),
			math.mod(common.hash01(mote * 7 + 1) * common.WINDOW_HEIGHT + drift, common.WINDOW_HEIGHT),
		}
		glow := torchlight(position, torch) * torch_power
		if glow > 0.01 {
			rl.DrawCircleV(position, 1.5, rl.Fade(TORCHLIGHT, 0.75 * glow))
		}
	}
	rl.EndBlendMode()

	rl.DrawText("Day 1: Dusty Shed", GRID_X, 18, 28, common.TEXT)
	common.draw_text_right(
		fmt.ctprintf("crates counted  %d / %d", counted, len(scene.ids)),
		GRID_X + COLUMNS * CELL,
		24,
		20,
		common.DIM,
	)

	caption_y := i32(common.WINDOW_HEIGHT - 34)
	if gold_reveal > 0 {
		product := scene.top[0] * scene.top[1] * scene.top[2]
		text := fmt.ctprintf("most common  %d x %d x %d = %d", scene.top[0], scene.top[1], scene.top[2], product)
		rl.DrawText(text, GRID_X, caption_y, 20, rl.Fade(common.GOLD, gold_reveal))
	}
	if blue_reveal > 0 {
		product := scene.bottom[0] * scene.bottom[1] * scene.bottom[2]
		text := fmt.ctprintf("rarest  %d x %d x %d = %d", scene.bottom[0], scene.bottom[1], scene.bottom[2], product)
		common.draw_text_right(text, GRID_X + COLUMNS * CELL, caption_y, 20, rl.Fade(BLUE, blue_reveal))
	}
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 1: a torch in the dark")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	scene: Scene
	if ok {
		numbers := common.parse_ints(common.read_lines(text))
		ok = len(numbers) > 0
		if ok {
			scene = build_scene(numbers)
		}
	}

	if ok && common.record_requested() {
		common.record_gif("day01_torch", scene.end_time + 12, scene, draw_scene)
		return
	}

	if ok && common.shots_requested() {
		moments := [?]f64{4, 12, 20, scene.end_time + 4.5, scene.end_time + 9}
		for moment, i in moments {
			// Present the same frame a few times so the saved buffer is this one.
			for _ in 0 ..< 3 {
				rl.BeginDrawing()
				draw_scene(scene, moment)
				rl.EndDrawing()
				free_all(context.temp_allocator)
			}
			common.save_shot(fmt.tprintf("day01_torch_%d", i + 1))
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
			t = scene.end_time
		}
		if rl.IsKeyPressed(.P) {
			paused = !paused
		}
		if !paused {
			t += f64(rl.GetFrameTime())
		}

		rl.BeginDrawing()
		if ok {
			draw_scene(scene, t)
			rl.DrawText("SPACE restart   ENTER skip to end   P pause", GRID_X, common.WINDOW_HEIGHT - 12, 10, common.shade(common.DIM, 0.6))
		} else {
			rl.ClearBackground(DARK)
			rl.DrawText(fmt.ctprintf("Missing input: %s", common.input_path(YEAR, DAY)), 40, 40, 24, common.GOLD)
			rl.DrawText("Run from the repository root.", 40, 76, 20, common.DIM)
		}
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}
