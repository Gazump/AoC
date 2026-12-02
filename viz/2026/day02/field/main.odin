// Day 2, "Fulminating Farmland": the whole field from above.
//
// The program is a strip of colour across the top; it is reordered by sliding every
// instruction to its new place. Below, the line of waypoints is folded back and forth
// into a field. The robot runs along it and each waypoint it stops at lights up with
// a ripple, so the reordered program paints the field in bands.
//
// Run from the repository root:
//   odin run viz/2026/day02/field
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day02_field.gif.
package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

import "../../../common"
import "../farm"

YEAR :: 2026
DAY :: 2

SORT_BEGIN :: 1.5
SORT_FINISH :: 8.5
RUN_START :: 10.0
FASTEST_GAP :: 0.028

FIELD_COLUMNS :: 120
CELL :: 10
FIELD_X :: (common.WINDOW_WIDTH - FIELD_COLUMNS * CELL) / 2
FIELD_Y :: 164
STRIP_Y :: 100
STRIP_HEIGHT :: 34
RIPPLE_SECONDS :: 0.7

NIGHT :: rl.Color{8, 10, 20, 255}

// Centre of a waypoint's cell. Rows alternate direction, like ploughing a field.
cell_centre :: proc(waypoint: int) -> rl.Vector2 {
	row := waypoint / FIELD_COLUMNS
	column := waypoint % FIELD_COLUMNS
	if row % 2 == 1 {
		column = FIELD_COLUMNS - 1 - column
	}
	return {f32(FIELD_X + column * CELL) + CELL / 2, f32(FIELD_Y + row * CELL) + CELL / 2}
}

draw_scene :: proc(scene: farm.Farm, t: f64) {
	rl.ClearBackground(NIGHT)
	count := len(scene.original)
	moment := farm.moment_at(scene, t)

	rl.DrawText(farm.TITLE, FIELD_X, 18, 28, common.TEXT)

	// The program strip: one thin bar per instruction, sliding to its sorted place.
	strip_x := f32(common.WINDOW_WIDTH - count) / 2
	sorting := t >= SORT_BEGIN && t < SORT_FINISH
	caption: cstring = "the program as written"
	if sorting {
		caption = "reordering: r first, then v, b, g, y, o"
	} else if t >= SORT_FINISH {
		caption = "the reordered program"
	}
	rl.DrawText(caption, i32(strip_x), STRIP_Y - 44, 16, common.DIM)
	for colour, i in scene.original {
		slide := farm.stagger(scene.destination[i], count, t, SORT_BEGIN, SORT_FINISH, 2.2)
		x := strip_x + f32(i) + f32(scene.destination[i] - i) * slide
		// Bars lift out of the strip while they travel, each to its own height.
		lift := math.sin(slide * math.PI) * (4 + 18 * common.hash01(i))
		bar := farm.PALETTE[colour]
		if moment.step > scene.destination[i] {
			bar = common.shade(bar, 0.3) // already carried out
		}
		rl.DrawRectangleV({x, STRIP_Y - lift}, {1, STRIP_HEIGHT}, bar)
	}
	if moment.step >= 0 && moment.step < count {
		x := strip_x + f32(moment.step)
		rl.DrawRectangleV({x - 1, STRIP_Y - 5}, {3, STRIP_HEIGHT + 10}, rl.WHITE)
	}

	// The field. Waypoints behind the robot stay a little brighter than those ahead.
	visited := make([]f32, scene.total + 1, context.temp_allocator) // 0, or time since arrival
	for step, i in scene.steps {
		if i > moment.step {
			break
		}
		since := f32(t - farm.arrival(scene, i))
		if since >= 0 {
			visited[step.to] = max(since, 0.0001)
		}
	}
	for waypoint in 0 ..= scene.total {
		centre := cell_centre(waypoint)
		colour := farm.PALETTE[waypoint % farm.COLOURS]
		brightness: f32 = 0.13
		if f32(waypoint) <= moment.position {
			brightness = 0.26
		}
		if visited[waypoint] > 0 {
			flash := math.exp(-visited[waypoint] * 5)
			colour = common.mix(colour, rl.WHITE, flash * 0.8)
			brightness = 1
		}
		rl.DrawRectangleV({centre.x - CELL / 2 + 1, centre.y - CELL / 2 + 1}, {CELL - 2, CELL - 2}, common.shade(colour, brightness))
	}

	// Ripples spreading from the waypoints just worked on.
	for i := min(moment.step, count - 1); i >= 0; i -= 1 {
		since := f32(t - farm.arrival(scene, i))
		if since < 0 {
			continue
		}
		if since > RIPPLE_SECONDS {
			break
		}
		step := scene.steps[i]
		centre := cell_centre(step.to)
		spread := since / RIPPLE_SECONDS
		size := CELL + 44 * spread
		ring := rl.Rectangle{centre.x - size / 2, centre.y - size / 2, size, size}
		rl.DrawRectangleLinesEx(ring, 2, rl.Fade(farm.PALETTE[step.colour], (1 - spread) * 0.8))
		if step.colour == 2 && since < 0.12 {
			// Catching thunder: a bolt comes down from the top of the field.
			farm.draw_bolt({centre.x + 30, FIELD_Y - 30}, centre, i, 2, rl.Fade(rl.WHITE, 0.85))
		}
	}

	// The robot.
	if moment.step >= 0 {
		whole := min(int(moment.position), scene.total - 1)
		here := cell_centre(whole)
		there := cell_centre(whole + 1)
		robot := here + (there - here) * (moment.position - f32(whole))
		rl.DrawCircleV(robot, 16, rl.Fade(rl.WHITE, 0.12))
		rl.DrawCircleV(robot, 10, rl.Fade(rl.WHITE, 0.22))
		rl.DrawRectangleV({robot.x - 5, robot.y - 5}, {10, 10}, rl.WHITE)
	}

	// Readouts.
	right := i32(FIELD_X + FIELD_COLUMNS * CELL)
	travelled := int(moment.position)
	common.draw_text_right(fmt.ctprintf("distance  %d", travelled), right, 14, 30, common.TEXT)
	if moment.step >= 0 && moment.step < count {
		step := scene.steps[moment.step]
		text := fmt.ctprintf("step %d of %d:  %c  %s  +%d", moment.step + 1, count, rune(farm.LETTERS[step.colour]), farm.ACTIONS[step.colour], step.distance)
		common.draw_text_right(text, right, 50, 16, farm.PALETTE[step.colour])
	} else if moment.step >= count {
		common.draw_text_right("program complete", right, 50, 16, common.GREEN)
	}
	farm.draw_legend(scene, farm.jobs_done(scene, moment), common.WINDOW_HEIGHT - 44)
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 2: the field from above")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	scene: farm.Farm
	if ok {
		scene = farm.build(text, RUN_START, FASTEST_GAP)
		ok = len(scene.steps) > 0
	}
	finish := farm.end_time(scene) if ok else 0

	if ok && common.record_requested() {
		common.record_gif("day02_field", finish + 5, scene, draw_scene)
		return
	}
	if ok && common.shots_requested() {
		moments := [?]f64{0.5, 5, 12, 22, finish + 3}
		for moment, i in moments {
			// Present the same frame a few times so the saved buffer is this one.
			for _ in 0 ..< 3 {
				rl.BeginDrawing()
				draw_scene(scene, moment)
				rl.EndDrawing()
				free_all(context.temp_allocator)
			}
			common.save_shot(fmt.tprintf("day02_field_%d", i + 1))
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
		if ok {
			draw_scene(scene, t)
			rl.DrawText("SPACE restart   ENTER skip to end   P pause", FIELD_X, common.WINDOW_HEIGHT - 16, 10, common.DIM)
		} else {
			rl.ClearBackground(NIGHT)
			rl.DrawText(fmt.ctprintf("Missing input: %s", common.input_path(YEAR, DAY)), 40, 40, 24, common.GOLD)
			rl.DrawText("Run from the repository root.", 40, 76, 20, common.DIM)
		}
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}
