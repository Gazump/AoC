// Day 3, "Foggy Forest", part two: the scanner.
//
// This one shows how the squares are found. First, slowly, a few tests from one tree:
// take a second tree, turn the line between them through a right angle to find where
// the other two corners would have to be, and look for trees there. Then a scan line
// sweeps the grid doing that for every pair of trees, and every square it finds
// lights up: cyan if lined up with the map, orange if at an angle.
//
// Run from the repository root:
//   odin run viz/2026/day03/scanner
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day03_scanner.gif.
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

DEMO_START :: 1.5
TEST_SECONDS :: 2.3
TESTS :: 6
SWEEP_START :: DEMO_START + TESTS * TEST_SECONDS + 1.2
SWEEP_SECONDS :: 34.0

RED :: rl.Color{255, 60, 90, 255}

// One slow-motion test: trees a and b, and where corners c and d would have to be.
Test :: struct {
	corners:    [4]rl.Vector2,
	c_is_tree:  bool,
	d_is_tree:  bool,
	tilted:     bool,
}

Scene :: struct {
	forest: forest.Forest,
	tests:  [TESTS]Test,
}

build_scene :: proc(text: string) -> Scene {
	scene: Scene
	scene.forest = forest.parse(text)
	woods := scene.forest
	middle := rl.Vector2{f32(woods.width), f32(woods.height)} / 2

	// The demonstration tree: the one nearest the middle that anchors at least three
	// squares of a size that is easy to see.
	easy_to_see :: proc(square: forest.Square) -> bool {
		return square.side >= 9 && square.side <= 45
	}
	anchor := woods.trees[0]
	nearest := max(f32)
	for tree in woods.trees {
		anchored := 0
		for square in woods.squares {
			if square.corners[0] == tree && easy_to_see(square) {
				anchored += 1
			}
		}
		away := rl.Vector2Distance(tree, middle)
		if anchored >= 3 && away < nearest {
			anchor, nearest = tree, away
		}
	}

	// Three tests that find a square, alternating with three that do not.
	hits, misses := 0, 0
	for square in woods.squares {
		if hits < 3 && square.corners[0] == anchor && easy_to_see(square) {
			scene.tests[hits * 2 + 1] = Test{square.corners, true, true, square.tilted}
			hits += 1
		}
	}
	for other, i in woods.trees {
		dx, dy := int(other.x - anchor.x), int(other.y - anchor.y)
		far := math.sqrt(f32(dx * dx + dy * dy))
		// Skip most candidates so the three misses point in different directions.
		if misses >= 3 || dx <= 0 || dy < 0 || far < 12 || far > 40 || i % 7 != misses {
			continue
		}
		c := [2]int{int(other.x) - dy, int(other.y) + dx}
		d := [2]int{int(anchor.x) - dy, int(anchor.y) + dx}
		inside := c.x >= 0 && d.x >= 0 && c.y < woods.height && d.y < woods.height
		c_ok, d_ok := forest.has_tree(woods, c.x, c.y), forest.has_tree(woods, d.x, d.y)
		if inside && !(c_ok && d_ok) {
			corners := [4]rl.Vector2{anchor, other, {f32(c.x), f32(c.y)}, {f32(d.x), f32(d.y)}}
			scene.tests[misses * 2] = Test{corners, c_ok, d_ok, dy != 0}
			misses += 1
		}
	}
	return scene
}

to_screen :: proc(cell: rl.Vector2) -> rl.Vector2 {
	return {MAP_X + (cell.x + 0.5) * CELL, MAP_Y + (cell.y + 0.5) * CELL}
}

// Draws one slow-motion test, `into` seconds after it began. Returns which of the
// three stages it is at, and whether the verdict is a square.
draw_test :: proc(test: Test, into: f32) -> (stage: int, verdict: bool) {
	points: [4]rl.Vector2
	for corner, i in test.corners {
		points[i] = to_screen(corner)
	}
	is_square := test.c_is_tree && test.d_is_tree
	decided := into >= 1.5
	fade := 1 - common.smoothstep(TEST_SECONDS - 0.4, TEST_SECONDS, into) if !is_square else 1
	colour := forest.PALE
	if decided {
		colour = RED if !is_square else (forest.ORANGE if test.tilted else forest.CYAN)
	}

	// The four edges are drawn one after another: a to b, the turn to c, on to d, home.
	edge_begins := [4]f32{0, 0.5, 0.9, 1.2}
	for i in 0 ..< 4 {
		drawn := common.smoothstep(edge_begins[i], edge_begins[i] + 0.35, into)
		if drawn > 0 {
			from, to := points[i], points[(i + 1) % 4]
			forest.neon_line(from, from + (to - from) * drawn, colour, (1.2 if decided else 0.7) * fade)
		}
	}
	if decided && is_square {
		flash := math.exp(-(into - 1.5) * 4)
		glow := rl.Fade(colour, 0.25 * flash)
		rl.DrawTriangle(points[0], points[3], points[2], glow)
		rl.DrawTriangle(points[0], points[2], points[1], glow)
	}

	forest.neon_dot(points[0], 3, forest.PALE, 1)
	forest.neon_dot(points[1], 3, forest.PALE, common.smoothstep(0, 0.3, into))
	// The two corners being looked for: ringed, then marked found or missing.
	found := [2]bool{test.c_is_tree, test.d_is_tree}
	for which in 0 ..< 2 {
		shown := common.smoothstep(0.9, 1.2, into) * fade
		if shown <= 0 {
			continue
		}
		point := points[2 + which]
		mark := forest.PALE
		if decided {
			mark = forest.PALE if found[which] else RED
		}
		rl.DrawRing(point, 7, 9, 0, 360, 24, rl.Fade(mark, shown))
		if decided && !found[which] {
			rl.DrawLineEx(point - {5, 5}, point + {5, 5}, 2, rl.Fade(RED, shown))
			rl.DrawLineEx(point - {5, -5}, point + {5, -5}, 2, rl.Fade(RED, shown))
		}
	}

	stage = 1 if into < 0.5 else (2 if into < 1.5 else 3)
	return stage, is_square
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(forest.VOID)
	woods := scene.forest
	map_width := i32(woods.width * CELL)
	map_height := i32(woods.height * CELL)
	sweeping := t >= SWEEP_START
	swept := f32((t - SWEEP_START) / SWEEP_SECONDS) * f32(woods.width) // in map columns
	done := swept >= f32(woods.width)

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

	// Squares found by the sweep. A square is found when the scan line reaches its
	// anchor corner; within a column they go off from top to bottom.
	found, found_aligned, found_tilted := 0, 0, 0
	if sweeping {
		for square in woods.squares {
			anchor := square.corners[0]
			reached := SWEEP_START + SWEEP_SECONDS * f64(anchor.x + anchor.y / f32(woods.height)) / f64(woods.width)
			age := t - reached
			if age < 0 {
				continue
			}
			found += 1
			if square.tilted {
				found_tilted += 1
			} else {
				found_aligned += 1
			}
			flash := f32(math.exp(-age * 4.5))
			colour := forest.colour_of(square)
			for i in 0 ..< 4 {
				forest.neon_line(to_screen(square.corners[i]), to_screen(square.corners[(i + 1) % 4]), colour, 0.07 + flash)
			}
		}
	}

	// Trees: dim until the scan line has dealt with them, flaring as it passes.
	passed := 0
	for tree in woods.trees {
		brightness: f32 = 0.45
		if sweeping {
			behind := swept - tree.x
			if behind >= 0 {
				passed += 1
				brightness = 0.8
				if behind < 1.5 && !done {
					forest.neon_dot(to_screen(tree), 2, forest.CYAN, 1 - behind / 1.5)
				}
			} else {
				brightness = 0.3
			}
		}
		rl.DrawCircleV(to_screen(tree), 1.3, rl.Fade(forest.PALE, brightness))
	}

	// The scan line, with its afterglow.
	if sweeping && !done {
		x := MAP_X + swept * CELL
		rl.DrawRectangleGradientH(i32(x) - 80, MAP_Y, 80, map_height, rl.Fade(forest.CYAN, 0), rl.Fade(forest.CYAN, 0.16))
		forest.neon_line({x, MAP_Y}, {x, f32(MAP_Y + map_height)}, forest.CYAN, 1.2)
	}

	// The slow-motion tests before the sweep.
	stage, verdict := 0, false
	if t >= DEMO_START && t < SWEEP_START - 1.2 {
		which := min(int((t - DEMO_START) / TEST_SECONDS), TESTS - 1)
		into := f32(t - DEMO_START - f64(which) * TEST_SECONDS)
		// Squares already found in slow motion stay lit until the sweep begins.
		for earlier in 0 ..< which {
			test := scene.tests[earlier]
			if test.c_is_tree && test.d_is_tree {
				for i in 0 ..< 4 {
					colour := forest.ORANGE if test.tilted else forest.CYAN
					forest.neon_line(to_screen(test.corners[i]), to_screen(test.corners[(i + 1) % 4]), colour, 0.5)
				}
			}
		}
		stage, verdict = draw_test(scene.tests[which], into)
	}
	rl.EndBlendMode()

	if stage > 0 {
		// Name the two trees of the pair being tested.
		test := scene.tests[min(int((t - DEMO_START) / TEST_SECONDS), TESTS - 1)]
		a, b := to_screen(test.corners[0]), to_screen(test.corners[1])
		rl.DrawText("A", i32(a.x) - 18, i32(a.y) - 20, 20, forest.PALE)
		rl.DrawText("B", i32(b.x) + 8, i32(b.y) - 20, 20, forest.PALE)
	}

	// The panel.
	x: i32 = PANEL_X
	rl.DrawText(forest.TITLE, x, 24, 30, forest.PALE)
	rl.DrawText("PART TWO  //  THE SCANNER", x, 62, 18, forest.FAINT)

	steps := [3]cstring {
		"1  TAKE TWO TREES, A AND B",
		"2  TURN A RIGHT ANGLE AT B, TWICE",
		"3  TREES AT BOTH NEW CORNERS?",
	}
	rl.DrawText("HOW A SQUARE IS FOUND", x, 112, 16, forest.FAINT)
	for step, i in steps {
		lit := stage == i + 1
		rl.DrawText(step, x, i32(138 + i * 28), 20, forest.PALE if lit else forest.FAINT)
	}
	if stage == 3 {
		rl.DrawText("SQUARE" if verdict else "NO SQUARE", x + 380, 194, 20, forest.PALE if verdict else RED)
	}

	pairs := passed * (len(woods.trees) - 1)
	rl.DrawText("PAIRS OF TREES TESTED", x, 250, 16, forest.FAINT)
	rl.DrawText(fmt.ctprintf("%07d", pairs), x, 272, 56, forest.PALE)

	rl.DrawText("SQUARES FOUND", x, 356, 16, forest.FAINT)
	rl.DrawText(fmt.ctprintf("%04d", found), x, 378, 96, forest.PALE)
	rl.DrawText(fmt.ctprintf("OF %d", len(woods.squares)), x + 300, 440, 24, forest.FAINT)

	forest.draw_meter(x, 506, PANEL_WIDTH, "LINED UP WITH THE MAP", found_aligned, woods.aligned, forest.CYAN)
	forest.draw_meter(x, 562, PANEL_WIDTH, "AT AN ANGLE", found_tilted, woods.tilted, forest.ORANGE)

	status: cstring = "STANDING BY"
	if done {
		status = "SCAN COMPLETE"
	} else if sweeping {
		status = "SCANNING EVERY PAIR"
	} else if stage > 0 {
		status = "SLOW MOTION: ONE TREE, SIX TESTS"
	}
	rl.DrawText(status, x, 676, 24, forest.CYAN)
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 3: the scanner")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	if !ok {
		common.show_missing_input(YEAR, DAY)
		return
	}
	scene := build_scene(text)
	finish := SWEEP_START + SWEEP_SECONDS
	moments := [?]f64{DEMO_START + 1.3, DEMO_START + 2.0, DEMO_START + TEST_SECONDS + 1.9, SWEEP_START - 1.4, SWEEP_START + 12, finish + 3}
	common.run("day03_scanner", finish, moments[:], scene, draw_scene)
}
