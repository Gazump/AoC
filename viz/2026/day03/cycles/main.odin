// Day 3, "Foggy Forest", part two: light cycles.
//
// The forest is a dark game grid with a point of light for every tree. Each square
// that has a tree at all four corners gets a light cycle, which rides round it leaving
// a wall of light: cyan for squares lined up with the map, orange for squares at an
// angle. A finished square flashes and stays on as a faint trace.
//
// Run from the repository root:
//   odin run viz/2026/day03/cycles
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day03_cycles.gif.
package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

import "../../../common"
import "../forest"

YEAR :: 2026
DAY :: 3

CELL :: 5
MAP_X :: 12
MAP_Y :: 7
PANEL_X :: 752
PANEL_WIDTH :: 496

Ride :: struct {
	square:  forest.Square,
	start:   f64, // when its light cycle sets off
	seconds: f64, // how long the lap takes
}

Scene :: struct {
	forest: forest.Forest,
	rides:  []Ride, // in the order they set off
	finish: f64,
}

build_scene :: proc(text: string) -> Scene {
	scene: Scene
	scene.forest = forest.parse(text)
	count := len(scene.forest.squares)

	// Shuffle, so cycles appear all over the grid and not in reading order.
	order := make([]int, count)
	for i in 0 ..< count {
		order[i] = i
	}
	seed: u32 = 2026
	for i := count - 1; i > 0; i -= 1 {
		seed = seed * 1664525 + 1013904223
		j := int(seed >> 8) % (i + 1)
		order[i], order[j] = order[j], order[i]
	}

	starts := common.arrival_times(count, 1.5, 0.9, 0.93, 0.016)
	scene.rides = make([]Ride, count)
	for which, i in order {
		square := scene.forest.squares[which]
		// The first few ride slowly enough to follow; after that, laps are quick.
		unhurried := 1 + 1.5 * math.exp(-f64(i) / 10)
		seconds := (0.6 + f64(square.side) * 4 / 260) * unhurried
		scene.rides[i] = Ride{square, starts[i], seconds}
		scene.finish = max(scene.finish, starts[i] + seconds)
	}
	return scene
}

to_screen :: proc(cell: rl.Vector2) -> rl.Vector2 {
	return {MAP_X + (cell.x + 0.5) * CELL, MAP_Y + (cell.y + 0.5) * CELL}
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(forest.VOID)
	woods := scene.forest
	map_width := i32(woods.width * CELL)
	map_height := i32(woods.height * CELL)

	// The game grid.
	for line := 0; line <= woods.width; line += 10 {
		x := i32(MAP_X + line * CELL)
		rl.DrawLine(x, MAP_Y, x, MAP_Y + map_height, rl.Fade(forest.GRIDLINE, 0.6))
	}
	for line := 0; line <= woods.height; line += 10 {
		y := i32(MAP_Y + line * CELL)
		rl.DrawLine(MAP_X, y, MAP_X + map_width, y, rl.Fade(forest.GRIDLINE, 0.6))
	}
	rl.DrawRectangleLines(MAP_X, MAP_Y, map_width, map_height, forest.GRIDLINE)

	rl.BeginBlendMode(.ADDITIVE)

	found, found_aligned, found_tilted, riding := 0, 0, 0, 0
	longest: f32
	for ride in scene.rides {
		age := t - ride.start
		if age < 0 {
			break // rides are in starting order
		}
		colour := forest.colour_of(ride.square)
		lap := f32(age / ride.seconds)
		corners: [4]rl.Vector2
		for corner, i in ride.square.corners {
			corners[i] = to_screen(corner)
		}

		if lap >= 1 {
			// Finished: a flash, then a faint trace that stays.
			found += 1
			if ride.square.tilted {
				found_tilted += 1
			} else {
				found_aligned += 1
			}
			longest = max(longest, ride.square.side)
			flash := f32(math.exp(-(age - ride.seconds) * 5))
			for i in 0 ..< 4 {
				forest.neon_line(corners[i], corners[(i + 1) % 4], colour, 0.07 + flash)
			}
			if flash > 0.03 {
				glow := rl.Fade(colour, 0.22 * flash)
				rl.DrawTriangle(corners[0], corners[3], corners[2], glow)
				rl.DrawTriangle(corners[0], corners[2], corners[1], glow)
			}
			continue
		}

		// Still riding: the wall of light so far, and the cycle at its head.
		riding += 1
		edges := lap * 4
		for i in 0 ..< 4 {
			if edges <= f32(i) {
				break
			}
			from := corners[i]
			to := corners[(i + 1) % 4]
			forest.neon_line(from, from + (to - from) * min(edges - f32(i), 1), colour, 1)
		}
		forest.neon_dot(to_screen(forest.point_on(ride.square, lap)), 2.5, colour, 1)
	}

	// Trees, on top so they read as the corners everything hangs from.
	for tree in woods.trees {
		rl.DrawCircleV(to_screen(tree), 1.3, rl.Fade(forest.PALE, 0.55))
	}
	rl.EndBlendMode()

	// The panel.
	x: i32 = PANEL_X
	rl.DrawText(forest.TITLE, x, 24, 30, forest.PALE)
	rl.DrawText("PART TWO  //  LIGHT CYCLES", x, 62, 18, forest.FAINT)

	rl.DrawText("SQUARES FOUND", x, 118, 18, forest.FAINT)
	rl.DrawText(fmt.ctprintf("%04d", found), x, 142, 96, forest.PALE)
	total := fmt.ctprintf("OF %d", len(scene.rides))
	rl.DrawText(total, x + 300, 204, 24, forest.FAINT)

	forest.draw_meter(x, 270, PANEL_WIDTH, "LINED UP WITH THE MAP", found_aligned, woods.aligned, forest.CYAN)
	forest.draw_meter(x, 326, PANEL_WIDTH, "AT AN ANGLE", found_tilted, woods.tilted, forest.ORANGE)

	rl.DrawText("CYCLES ON THE GRID", x, 402, 16, forest.FAINT)
	rl.DrawText(fmt.ctprintf("%d", riding), x, 424, 40, forest.PALE)
	rl.DrawText("LONGEST SIDE SO FAR", x + 250, 402, 16, forest.FAINT)
	rl.DrawText(fmt.ctprintf("%.1f", longest), x + 250, 424, 40, forest.PALE)

	notes := [?]cstring {
		"Every point of light is a tree.",
		"Wherever four trees mark the corners of a",
		"square, a light cycle rides round it.",
		"",
		"Part one only counts the cyan ones.",
		"Part two counts the orange ones as well.",
	}
	for note, i in notes {
		rl.DrawText(note, x, i32(520 + i * 24), 18, forest.FAINT)
	}
	if t > scene.finish + 0.5 {
		rl.DrawText("GRID COMPLETE", x, 676, 24, forest.CYAN)
	}
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 3: light cycles")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	if !ok {
		common.show_missing_input(YEAR, DAY)
		return
	}
	scene := build_scene(text)
	moments := [?]f64{1, 5, 12, 25, scene.finish + 3}
	common.run("day03_cycles", scene.finish, moments[:], scene, draw_scene)
}
