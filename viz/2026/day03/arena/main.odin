// Day 3, "Foggy Forest", part two: the arena.
//
// The forest as a game grid seen in three dimensions, with the camera circling it.
// Every tree is a pylon of light. Each square with a tree at all four corners throws
// up walls of light along its edges, smallest squares first, and the bigger the
// square the taller its walls. The walls sink back and leave an outline on the floor. Cyan squares are lined up with the map; orange ones
// are at an angle.
//
// Run from the repository root:
//   odin run viz/2026/day03/arena
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day03_arena.gif.
package main

import "core:fmt"
import "core:math"
import "core:slice"
import rl "vendor:raylib"
import "vendor:raylib/rlgl"

import "../../../common"
import "../forest"

YEAR :: 2026
DAY :: 3

RISE_SECONDS :: 0.5

Wall :: struct {
	square: forest.Square,
	start:  f64, // when it rises
	height: f32, // at full height
}

Scene :: struct {
	forest: forest.Forest,
	walls:  []Wall, // smallest square first
	finish: f64,
}

build_scene :: proc(text: string) -> Scene {
	scene: Scene
	scene.forest = forest.parse(text)
	squares := slice.clone(scene.forest.squares)
	slice.sort_by(squares, proc(a, b: forest.Square) -> bool {
		return a.side < b.side
	})

	starts := common.arrival_times(len(squares), 3.0, 0.5, 0.94, 0.017)
	scene.walls = make([]Wall, len(squares))
	for square, i in squares {
		scene.walls[i] = Wall{square, starts[i], 1.5 + square.side * 0.22}
		scene.finish = starts[i] + RISE_SECONDS
	}
	return scene
}

// Map cells to the arena floor: x across, z down the map, y up.
on_floor :: proc(cell: rl.Vector2, height: f32) -> rl.Vector3 {
	return {cell.x, height, cell.y}
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(forest.VOID)
	woods := scene.forest
	width, depth := f32(woods.width), f32(woods.height)
	centre := rl.Vector3{width / 2, 0, depth / 2}

	// The camera starts low and close, then climbs and circles.
	settle := common.smoothstep(0, 9, f32(t))
	angle := f32(t) * 0.11 + 0.6
	distance := 95 + 60 * settle
	camera := rl.Camera3D {
		position   = centre + {math.cos(angle) * distance, 22 + 62 * settle, math.sin(angle) * distance},
		target     = centre + {0, 4, 0},
		up         = {0, 1, 0},
		fovy       = 48,
		projection = .PERSPECTIVE,
	}

	rl.BeginMode3D(camera)
	// Everything is light, so nothing hides anything: it all adds up.
	rlgl.DisableDepthTest()
	rlgl.DisableBackfaceCulling()
	rl.BeginBlendMode(.ADDITIVE)

	// The floor grid.
	for line: f32 = 0; line <= width; line += 10 {
		rl.DrawLine3D({line, 0, 0}, {line, 0, depth}, forest.GRIDLINE)
	}
	for line: f32 = 0; line <= depth; line += 10 {
		rl.DrawLine3D({0, 0, line}, {width, 0, line}, forest.GRIDLINE)
	}
	border := [4]rl.Vector3{{0, 0, 0}, {width, 0, 0}, {width, 0, depth}, {0, 0, depth}}
	for corner, i in border {
		rl.DrawLine3D(corner, border[(i + 1) % 4], rl.Fade(forest.CYAN, 0.5))
	}

	// Trees: pylons that light up one after another as the scene opens.
	for tree, i in woods.trees {
		lit := common.smoothstep(0, 0.4, f32(t) - 0.3 - 2.2 * f32(i) / f32(len(woods.trees)))
		if lit > 0 {
			rl.DrawLine3D(on_floor(tree, 0), on_floor(tree, 1.6 * lit), rl.Fade(forest.PALE, 0.5 * lit))
		}
	}

	found, found_aligned, found_tilted := 0, 0, 0
	tallest: f32
	for wall in scene.walls {
		age := f32(t - wall.start)
		if age < 0 {
			break // walls are in rising order
		}
		found += 1
		if wall.square.tilted {
			found_tilted += 1
		} else {
			found_aligned += 1
		}
		tallest = max(tallest, wall.square.side)

		// Up fast, a bright moment at full height, then it sinks back into the floor
		// and leaves its outline behind.
		rise := common.smoothstep(0, RISE_SECONDS, age)
		fresh := math.exp(-max(age - RISE_SECONDS, 0) * 2.4)
		height := wall.height * rise * fresh
		colour := forest.colour_of(wall.square)

		for i in 0 ..< 4 {
			from := wall.square.corners[i]
			to := wall.square.corners[(i + 1) % 4]
			low_from, low_to := on_floor(from, 0), on_floor(to, 0)
			rl.DrawLine3D(low_from, low_to, rl.Fade(colour, 0.05 + 0.4 * fresh))
			if fresh < 0.02 {
				continue
			}
			high_from, high_to := on_floor(from, height), on_floor(to, height)
			face := rl.Fade(colour, 0.05 * fresh)
			rl.DrawTriangle3D(low_from, low_to, high_to, face)
			rl.DrawTriangle3D(low_from, high_to, high_from, face)
			rl.DrawLine3D(high_from, high_to, rl.Fade(colour, fresh))
			rl.DrawLine3D(low_from, high_from, rl.Fade(colour, 0.6 * fresh))
		}
	}

	rl.EndBlendMode()
	rlgl.EnableBackfaceCulling()
	rlgl.EnableDepthTest()
	rl.EndMode3D()

	// Readouts over the top.
	rl.DrawText(forest.TITLE, 30, 22, 30, forest.PALE)
	rl.DrawText("PART TWO  //  THE ARENA", 30, 60, 18, forest.FAINT)

	right: i32 = common.WINDOW_WIDTH - 30
	common.draw_text_right("SQUARES FOUND", right, 22, 18, forest.FAINT)
	common.draw_text_right(fmt.ctprintf("%04d", found), right, 44, 72, forest.PALE)
	common.draw_text_right(fmt.ctprintf("OF %d", len(scene.walls)), right, 118, 20, forest.FAINT)

	forest.draw_meter(30, 612, 380, "LINED UP WITH THE MAP", found_aligned, woods.aligned, forest.CYAN)
	forest.draw_meter(30, 662, 380, "AT AN ANGLE", found_tilted, woods.tilted, forest.ORANGE)

	common.draw_text_right("smallest squares first: the longer the side, the taller the walls", right, 668, 16, forest.FAINT)
	if found > 0 {
		common.draw_text_right(fmt.ctprintf("SIDE NOW RISING  %.1f", tallest), right, 640, 20, forest.PALE)
	}
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 3: the arena")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	if !ok {
		common.show_missing_input(YEAR, DAY)
		return
	}
	scene := build_scene(text)
	moments := [?]f64{1.5, 6, 14, 26, scene.finish - 0.3, scene.finish + 4}
	common.run("day03_arena", scene.finish, moments[:], scene, draw_scene)
}
