// Day 1, "Dusty Shed": crates onto shelves.
//
// Every container ID gets its own stack on the shelves. Crates arrive in input order
// and drop onto their ID's stack, so a histogram builds itself. The three tallest
// stacks (part one) glow gold and the three shortest (part two) glow blue.
//
// Run from the repository root:
//   odin run viz/2026/day01/shelves
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day01_shelves.gif.
package main

import "core:fmt"
import "core:math"
import "core:slice"
import rl "vendor:raylib"

import "../../../common"

YEAR :: 2026
DAY :: 1

SHELF_COUNT :: 5
SHELF_X :: 30
SHELF_WIDTH :: 900
SHELF_TOP :: 84 // top of the first shelf's stacking space
SHELF_PITCH :: 126 // distance from one shelf to the next
STACK_HEIGHT :: 92 // room above each plank for crates
FLIGHT_SECONDS :: 0.55
PANEL_X :: 965

WOOD :: rl.Color{150, 105, 60, 255}
PLANK :: rl.Color{84, 62, 44, 255}
BLUE :: rl.Color{90, 180, 255, 255}

Crate :: struct {
	column: int, // index of its ID's stack
	level:  int, // how many crates are already under it
	launch: f64, // when it leaves the hatch
}

Stack :: struct {
	column: int,
	count:  int,
}

Scene :: struct {
	ids:          []int, // distinct IDs, ascending; index = column
	crates:       []Crate, // in input order
	per_shelf:    int,
	column_width: f32,
	crate_height: f32,
	end_time:     f64, // when the last crate has landed
}

build_scene :: proc(numbers: []int) -> Scene {
	scene: Scene

	sorted := slice.clone(numbers)
	slice.sort(sorted)
	ids := make([dynamic]int)
	column_of := make(map[int]int)
	for id in sorted {
		if len(ids) == 0 || ids[len(ids) - 1] != id {
			column_of[id] = len(ids)
			append(&ids, id)
		}
	}
	scene.ids = ids[:]

	launches := common.arrival_times(len(numbers), 0.6, 0.25, 0.97, 1.0 / 150.0)
	levels := make([]int, len(ids))
	tallest := 1
	scene.crates = make([]Crate, len(numbers))
	for id, i in numbers {
		column := column_of[id]
		scene.crates[i] = Crate{column, levels[column], launches[i]}
		levels[column] += 1
		tallest = max(tallest, levels[column])
	}

	scene.per_shelf = (len(ids) + SHELF_COUNT - 1) / SHELF_COUNT
	scene.column_width = f32(SHELF_WIDTH) / f32(scene.per_shelf)
	scene.crate_height = min(13, f32(STACK_HEIGHT) / f32(tallest))
	if len(launches) > 0 {
		scene.end_time = launches[len(launches) - 1] + FLIGHT_SECONDS
	}
	return scene
}

// Y of the plank a column's crates stand on.
plank_y :: proc(scene: Scene, column: int) -> f32 {
	shelf := column / scene.per_shelf
	return f32(SHELF_TOP + shelf * SHELF_PITCH + STACK_HEIGHT)
}

// Top-left corner of a crate resting at `level` in a column.
slot_position :: proc(scene: Scene, column, level: int) -> rl.Vector2 {
	slot := column % scene.per_shelf
	return {
		f32(SHELF_X) + f32(slot) * scene.column_width,
		plank_y(scene, column) - f32(level + 1) * scene.crate_height,
	}
}

draw_crate :: proc(scene: Scene, position: rl.Vector2, color: rl.Color) {
	width := max(scene.column_width - 1, 2)
	height := max(scene.crate_height - 1, 2)
	rl.DrawRectangleV(position, {width, height}, color)
	rl.DrawRectangleV({position.x, position.y + height - 2}, {width, 2}, common.shade(color, 0.65))
}

// The three fullest and three emptiest stacks among those with any crates.
// Ties go to the lower ID so the choice does not flicker.
extremes :: proc(counts: []int) -> (top, bottom: []Stack) {
	stacks := make([dynamic]Stack, context.temp_allocator)
	for count, column in counts {
		if count > 0 {
			append(&stacks, Stack{column, count})
		}
	}

	fullest := slice.clone(stacks[:], context.temp_allocator)
	slice.sort_by(fullest, proc(a, b: Stack) -> bool {
		return a.count > b.count if a.count != b.count else a.column < b.column
	})
	emptiest := slice.clone(stacks[:], context.temp_allocator)
	slice.sort_by(emptiest, proc(a, b: Stack) -> bool {
		return a.count < b.count if a.count != b.count else a.column < b.column
	})
	return fullest[:min(3, len(fullest))], emptiest[:min(3, len(emptiest))]
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(common.BACKGROUND)
	rl.DrawText("Day 1: Dusty Shed", SHELF_X, 18, 28, common.TEXT)
	rl.DrawText("every container ID gets its own stack", SHELF_X + 290, 26, 18, common.DIM)

	// Which crates have landed, and so how tall each stack is right now.
	counts := make([]int, len(scene.ids), context.temp_allocator)
	launched := 0
	for crate in scene.crates {
		if t < crate.launch {
			break
		}
		launched += 1
		if t >= crate.launch + FLIGHT_SECONDS {
			counts[crate.column] += 1
		}
	}
	landed := 0
	for count in counts {
		landed += count
	}

	top, bottom := extremes(counts)
	Role :: enum {
		Plain,
		Rarest,
		Commonest,
	}
	roles := make([]Role, len(scene.ids), context.temp_allocator)
	for stack in bottom {
		roles[stack.column] = .Rarest
	}
	for stack in top {
		roles[stack.column] = .Commonest
	}

	// Shelves: a plank per row, labelled with the IDs it holds.
	for shelf in 0 ..< SHELF_COUNT {
		first := shelf * scene.per_shelf
		if first >= len(scene.ids) {
			break
		}
		last := min(first + scene.per_shelf, len(scene.ids)) - 1
		y := i32(plank_y(scene, first))
		rl.DrawRectangle(SHELF_X - 6, y, SHELF_WIDTH + 12, 5, PLANK)
		rl.DrawText(fmt.ctprintf("IDs %d to %d", scene.ids[first], scene.ids[last]), SHELF_X, y + 10, 10, common.DIM)
	}
	// Rarest stacks are named under their plank, where there is room.
	for stack in bottom {
		slot := slot_position(scene, stack.column, 0)
		text := fmt.ctprintf("%d", scene.ids[stack.column])
		x := i32(slot.x + scene.column_width / 2) - rl.MeasureText(text, 10) / 2
		rl.DrawText(text, max(x, SHELF_X + 80), i32(plank_y(scene, stack.column)) + 10, 10, BLUE)
	}

	// Landed crates, then crates still in the air on top of them.
	hatch := rl.Vector2{f32(SHELF_X) + f32(SHELF_WIDTH) / 2, 62}
	for crate in scene.crates[:launched] {
		progress := f32((t - crate.launch) / FLIGHT_SECONDS)
		target := slot_position(scene, crate.column, crate.level)
		wood := common.shade(WOOD, 0.8 + 0.4 * common.hash01(crate.column * 31 + crate.level))

		if progress >= 1 {
			color := wood
			switch roles[crate.column] {
			case .Commonest:
				color = common.GOLD
			case .Rarest:
				color = BLUE
			case .Plain:
			}
			draw_crate(scene, target, color)
		}
	}
	for crate in scene.crates[:launched] {
		progress := f32((t - crate.launch) / FLIGHT_SECONDS)
		if progress < 1 {
			// Ease out sideways while accelerating downwards, like a thrown crate.
			sideways := 1 - math.pow(1 - progress, 3)
			target := slot_position(scene, crate.column, crate.level)
			position := rl.Vector2 {
				hatch.x + (target.x - hatch.x) * sideways,
				hatch.y + (target.y - hatch.y) * progress * progress,
			}
			draw_crate(scene, position, common.TEXT)
		}
	}

	// Name the highlighted stacks.
	label_stacks :: proc(scene: Scene, stacks: []Stack, color: rl.Color) {
		for stack in stacks {
			top_slot := slot_position(scene, stack.column, stack.count - 1)
			text := fmt.ctprintf("%d", scene.ids[stack.column])
			x := i32(top_slot.x + scene.column_width / 2) - rl.MeasureText(text, 10) / 2
			rl.DrawText(text, x, i32(top_slot.y) - 13, 10, color)
		}
	}
	// A short stack is buried among its neighbours, so light up the gap above it.
	for stack in bottom {
		top_slot := slot_position(scene, stack.column, stack.count - 1)
		ceiling := plank_y(scene, stack.column) - STACK_HEIGHT
		rl.DrawRectangleV(
			{top_slot.x, ceiling},
			{max(scene.column_width - 1, 2), top_slot.y - ceiling},
			rl.Fade(BLUE, 0.28),
		)
	}
	label_stacks(scene, top, common.GOLD)

	draw_panel(scene, t, landed, top, bottom)
}

// Side panel: progress, the current leaders at both ends, and the final products.
draw_panel :: proc(scene: Scene, t: f64, landed: int, top, bottom: []Stack) {
	rl.DrawRectangle(PANEL_X - 18, 70, 2, 620, PLANK)
	rl.DrawText("CRATES SHELVED", PANEL_X, 84, 16, common.DIM)
	rl.DrawText(fmt.ctprintf("%d / %d", landed, len(scene.crates)), PANEL_X, 106, 30, common.TEXT)

	done := f32(t - scene.end_time)
	draw_ranking(scene, "MOST COMMON", top, common.GOLD, 170, done)
	draw_ranking(scene, "RAREST", bottom, BLUE, 430, done)
}

draw_ranking :: proc(scene: Scene, title: cstring, stacks: []Stack, color: rl.Color, y: i32, done: f32) {
	rl.DrawText(title, PANEL_X, y, 16, common.DIM)

	product := 1
	for stack, rank in stacks {
		row := y + 30 + i32(rank) * 38
		id := scene.ids[stack.column]
		product *= id
		rl.DrawText(fmt.ctprintf("%d", id), PANEL_X, row, 30, color)
		// One small crate per container found so far.
		for n in 0 ..< stack.count {
			rl.DrawRectangle(PANEL_X + 80 + i32(n) * 16, row + 6, 13, 18, common.shade(color, 0.85))
		}
		rl.DrawText(fmt.ctprintf("x%d", stack.count), PANEL_X + 88 + i32(stack.count) * 16, row + 8, 16, common.DIM)
	}

	// The answer fades in once every crate is on its shelf.
	reveal := common.smoothstep(0.2, 1.4, done)
	if reveal > 0 && len(stacks) == 3 {
		row := y + 30 + 3 * 38 + 6
		rl.DrawText("multiplied together", PANEL_X, row, 16, rl.Fade(common.DIM, reveal))
		rl.DrawText(fmt.ctprintf("%d", product), PANEL_X, row + 22, 34, rl.Fade(color, reveal))
	}
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 1: crates onto shelves")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	scene: Scene
	if ok {
		scene = build_scene(common.parse_ints(common.read_lines(text)))
	}

	if ok && common.record_requested() {
		common.record_gif("day01_shelves", scene.end_time + 5, scene, draw_scene)
		return
	}

	if ok && common.shots_requested() {
		moments := [?]f64{3.5, 9, 15, scene.end_time + 3}
		for moment, i in moments {
			// Present the same frame a few times so the saved buffer is this one.
			for _ in 0 ..< 3 {
				rl.BeginDrawing()
				draw_scene(scene, moment)
				rl.EndDrawing()
				free_all(context.temp_allocator)
			}
			common.save_shot(fmt.tprintf("day01_shelves_%d", i + 1))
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
			t = scene.end_time + 2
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
			rl.DrawText("SPACE restart   ENTER skip to end   P pause", SHELF_X, common.WINDOW_HEIGHT - 20, 10, common.DIM)
		} else {
			rl.ClearBackground(common.BACKGROUND)
			rl.DrawText(fmt.ctprintf("Missing input: %s", common.input_path(YEAR, DAY)), 40, 40, 24, common.GOLD)
			rl.DrawText("Run from the repository root.", 40, 76, 20, common.DIM)
		}
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}
