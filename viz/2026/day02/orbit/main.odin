// Day 2, "Fulminating Farmland": the orbit.
//
// The waypoints repeat every six, so the endless line is wound into a ring of six
// stations and the robot orbits it clockwise; a full lap is six steps. The program is
// a spiral of beads around the ring. Reordering sends the beads sliding along the
// spiral into bands of colour, then each bead in turn fires at its station as the
// robot gets there, and the station's crop grows.
//
// Run from the repository root:
//   odin run viz/2026/day02/orbit
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day02_orbit.gif.
// Add `-- --part1` to run the program as written, with no reordering (part one);
// that records to captures/day02_orbit_part1.gif.
package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

import "../../../common"
import "../farm"

YEAR :: 2026
DAY :: 2

SORT_BEGIN :: 1.5
SORT_FINISH :: 9.0
RUN_START :: 10.5
PART_ONE_RUN_START :: 3.0 // with nothing to reorder, the run can begin sooner

// Set from the command line: run the program as written instead of reordering it.
part_one := false
FASTEST_GAP :: 0.03

CENTRE :: rl.Vector2{400, 372}
ORBIT_RADIUS :: 118
CROP_INNER :: 146
CROP_OUTER :: 204
SPIRAL_INNER :: 222
SPIRAL_OUTER :: 336
BEADS_PER_TURN :: 160
PANEL_X :: 800

SPACE :: rl.Color{9, 9, 22, 255}

// A point at `radius` from the centre; turns are clockwise from the top.
polar :: proc(turns, radius: f32) -> rl.Vector2 {
	angle := turns * math.TAU - math.PI / 2
	return CENTRE + rl.Vector2{math.cos(angle), math.sin(angle)} * radius
}

// Where a bead sits on the spiral. `place` may be fractional while a bead slides.
bead_position :: proc(place: f32, count: int) -> rl.Vector2 {
	radius := SPIRAL_INNER + (SPIRAL_OUTER - SPIRAL_INNER) * place / f32(max(count - 1, 1))
	return polar(place / BEADS_PER_TURN, radius)
}

station_position :: proc(colour: int, radius: f32) -> rl.Vector2 {
	return polar(f32(colour) / farm.COLOURS, radius)
}

draw_scene :: proc(scene: farm.Farm, t: f64) {
	rl.ClearBackground(SPACE)
	count := len(scene.original)
	moment := farm.moment_at(scene, t)
	done := farm.jobs_done(scene, moment)
	running := moment.step >= 0 && moment.step < count

	// The orbit track and the crops growing out of each station.
	rl.DrawRing(CENTRE, ORBIT_RADIUS - 1, ORBIT_RADIUS + 1, 0, 360, 96, rl.Fade(common.DIM, 0.6))
	most := 1
	for n in scene.counts {
		most = max(most, n)
	}
	for colour in 0 ..< farm.COLOURS {
		paint := farm.PALETTE[colour]
		rl.DrawLineEx(station_position(colour, CROP_INNER), station_position(colour, CROP_OUTER), 16, common.shade(paint, 0.16))
		grown := CROP_INNER + (CROP_OUTER - CROP_INNER) * f32(done[colour]) / f32(most)
		if done[colour] > 0 {
			rl.DrawLineEx(station_position(colour, CROP_INNER), station_position(colour, grown), 16, paint)
		}
	}

	// The program: a spiral of beads, sliding to their sorted places.
	for colour, i in scene.original {
		target := scene.destination[i]
		slide := farm.stagger(target, count, t, SORT_BEGIN, SORT_FINISH, 3.0)
		place := f32(i) + f32(target - i) * slide
		position := bead_position(place, count)
		paint := farm.PALETTE[colour]
		radius: f32 = 4
		if moment.step > target {
			paint, radius = common.shade(paint, 0.25), 2.5 // spent
		} else if moment.step == target {
			paint, radius = rl.WHITE, 7
		}
		rl.DrawCircleV(position, radius, paint)
	}

	// Each recent instruction is a shot from its bead to its station.
	for i := min(moment.step, count - 1); i >= 0; i -= 1 {
		since := f32(t - farm.arrival(scene, i))
		if since < 0 {
			continue
		}
		if since > 0.45 {
			break
		}
		step := scene.steps[i]
		fade := 1 - since / 0.45
		station := station_position(step.colour, ORBIT_RADIUS)
		rl.DrawLineEx(bead_position(f32(i), count), station, 1.5, rl.Fade(farm.PALETTE[step.colour], fade * 0.7))
		rl.DrawCircleV(station, 22 + 26 * (1 - fade), rl.Fade(farm.PALETTE[step.colour], fade * 0.35))
		if step.colour == 2 && since < 0.14 {
			// Catching thunder: a bolt from the eye of the storm.
			farm.draw_bolt(CENTRE, station, i, 2.5, rl.Fade(rl.WHITE, 0.9))
		}
	}

	// Stations.
	for colour in 0 ..< farm.COLOURS {
		position := station_position(colour, ORBIT_RADIUS)
		rl.DrawCircleV(position, 21, SPACE)
		rl.DrawCircleV(position, 18, farm.PALETTE[colour])
		letter := fmt.ctprintf("%c", rune(farm.LETTERS[colour]))
		rl.DrawText(letter, i32(position.x) - rl.MeasureText(letter, 24) / 2, i32(position.y) - 12, 24, rl.BLACK)
	}

	// The robot, with a comet tail of where it has just been.
	if moment.step >= 0 {
		TAIL :: 24
		for k := TAIL; k >= 1; k -= 1 {
			earlier := farm.moment_at(scene, t - f64(k) * 0.012)
			if earlier.step < 0 {
				continue
			}
			strength := 1 - f32(k) / TAIL
			rl.DrawCircleV(polar(earlier.position / farm.COLOURS, ORBIT_RADIUS), 3 + 6 * strength, rl.Fade(rl.WHITE, 0.10 * strength))
		}
		robot := polar(moment.position / farm.COLOURS, ORBIT_RADIUS)
		rl.DrawCircleV(robot, 13, rl.Fade(rl.WHITE, 0.25))
		rl.DrawCircleV(robot, 8, rl.WHITE)
	}

	// The middle: distance and laps.
	distance := fmt.ctprintf("%d", int(moment.position))
	rl.DrawText(distance, i32(CENTRE.x) - rl.MeasureText(distance, 44) / 2, i32(CENTRE.y) - 34, 44, common.TEXT)
	laps := fmt.ctprintf("steps   %d laps", int(moment.position) / farm.COLOURS)
	rl.DrawText(laps, i32(CENTRE.x) - rl.MeasureText(laps, 16) / 2, i32(CENTRE.y) + 14, 16, common.DIM)

	// Side panel.
	rl.DrawText(farm.TITLE, PANEL_X, 40, 28, common.TEXT)
	phase: cstring = "The program, as written, coiled around the farm."
	if moment.step >= count {
		phase = "Program complete."
	} else if part_one {
		if running {
			phase = "Part one: running it exactly as written."
		}
	} else if t >= SORT_BEGIN && t < SORT_FINISH {
		phase = "Reordering: r first, then v, b, g, y, o."
	} else if running {
		phase = "Part two: running the reordered program."
	} else if t >= SORT_FINISH {
		phase = "Reordered. Ready to run."
	}
	rl.DrawText(phase, PANEL_X, 84, 18, common.DIM)

	rl.DrawText("One lap of the ring is six steps.", PANEL_X, 130, 16, common.DIM)
	rl.DrawText("Each bead sends the robot on to", PANEL_X, 152, 16, common.DIM)
	rl.DrawText("the next station of its colour.", PANEL_X, 174, 16, common.DIM)

	for colour in 0 ..< farm.COLOURS {
		y := i32(240 + colour * 46)
		rl.DrawRectangle(PANEL_X, y, 30, 30, farm.PALETTE[colour])
		rl.DrawText(fmt.ctprintf("%c", rune(farm.LETTERS[colour])), PANEL_X + 9, y + 3, 24, rl.BLACK)
		rl.DrawText(farm.ACTIONS[colour], PANEL_X + 46, y + 4, 22, common.TEXT)
		common.draw_text_right(fmt.ctprintf("%d / %d", done[colour], scene.counts[colour]), common.WINDOW_WIDTH - 50, y + 6, 18, common.DIM)
	}

	if running {
		step := scene.steps[moment.step]
		rl.DrawText(fmt.ctprintf("step %d of %d", moment.step + 1, count), PANEL_X, 548, 18, common.DIM)
		rl.DrawText(fmt.ctprintf("%s  +%d", farm.ACTIONS[step.colour], step.distance), PANEL_X, 574, 30, farm.PALETTE[step.colour])
	} else if moment.step >= count {
		rl.DrawText("total distance", PANEL_X, 548, 18, common.DIM)
		rl.DrawText(fmt.ctprintf("%d", scene.total), PANEL_X, 574, 44, common.GOLD)
	}
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 2: the orbit")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	scene: farm.Farm
	if ok {
		part_one = common.flag_given("--part1")
		scene = farm.build(text, PART_ONE_RUN_START if part_one else RUN_START, FASTEST_GAP, !part_one)
		ok = len(scene.steps) > 0
	}
	finish := farm.end_time(scene) if ok else 0

	if ok && common.record_requested() {
		common.record_gif("day02_orbit_part1" if part_one else "day02_orbit", finish + 5, scene, draw_scene)
		return
	}
	if ok && common.shots_requested() {
		moments := [?]f64{0.5, 5.5, 12.5, 24, finish + 3}
		name := "day02_orbit_part1" if part_one else "day02_orbit"
		for moment, i in moments {
			// Present the same frame a few times so the saved buffer is this one.
			for _ in 0 ..< 3 {
				rl.BeginDrawing()
				draw_scene(scene, moment)
				rl.EndDrawing()
				free_all(context.temp_allocator)
			}
			common.save_shot(fmt.tprintf("%s_%d", name, i + 1))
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
			rl.DrawText("SPACE restart   ENTER skip to end   P pause", PANEL_X, common.WINDOW_HEIGHT - 30, 10, common.DIM)
		} else {
			rl.ClearBackground(SPACE)
			rl.DrawText(fmt.ctprintf("Missing input: %s", common.input_path(YEAR, DAY)), 40, 40, 24, common.GOLD)
			rl.DrawText("Run from the repository root.", 40, 76, 20, common.DIM)
		}
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}
